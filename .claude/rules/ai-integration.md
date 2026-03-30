# AI Integration — Ollama

## Overview

**Nihongo Checker** uses **Ollama** to run Japanese grammar checking locally on the user's machine. The backend does not host AI models; instead, it proxies requests to the user's Ollama instance via the Phoenix application.

### Why Ollama?
- Fully local — no API keys, no cloud dependency, complete privacy
- User-controlled — can run any open-source model they want
- Free — zero inference costs
- Offline-capable — once model is cached, works without internet

---

## Architecture

```
User's Browser
    ↓ (LiveView event)
Phoenix Web Server (Elixir)
    ↓ (HTTP request)
Ollama (localhost:11434, user's machine)
    ↓ (inference)
JSON response (corrections)
    ↑ (back to Phoenix)
LiveView JavaScript Hook
    ↓ (store in IndexedDB)
Browser IndexedDB
```

### Key Points
- Ollama runs on the **user's machine**, not on the Fly.io server
- Phoenix app is **stateless** — it just proxies requests, does not store AI data
- All corrections are stored in browser-side IndexedDB, not on a backend server
- Users may be offline or have misconfigured Ollama; always handle connection errors gracefully

---

## Configuration

### Default Ollama Endpoint
```
http://localhost:11434
```

### User-Configurable Settings
Via the Settings UI in Nihongo Checker:
- **Ollama URL**: e.g. `http://localhost:11434` or `http://192.168.1.100:11434`
- **Model Name**: e.g. `qwen3:8b`, `qwen3:14b`, `gemma3:9b` (user must already have pulled the model in Ollama)

Both settings are stored in IndexedDB (`db.settings` table, `id: 'default'`).

---

## Tone System (5 Tones)

| Tone atom | Style | Use case | Characteristic |
|---|---|---|---|
| `:email_keigo` | 〜申し上げます | Client emails, superiors, external partners | 謙譲語 + 尊敬語 — highest register |
| `:polite` | 〜致します | Internal business, official announcements | 丁重語 — formal but not ceremonial |
| `:formal` | 〜ます/です | School, first meetings, everyday workplace | Standard polite — safest choice |
| `:casual` | 〜だ/普通体 | Friends, family, SNS, text messages | Plain form, natural contractions ok |
| `:kansai` | 〜やで/関西弁 | Osaka/Kyoto/Kobe dialect, manga characters | や、ねん、ちゃう、めっちゃ、あかん |

**Rules:**
- `tone` must be exactly one of these atoms: `:email_keigo`, `:polite`, `:formal`, `:casual`, `:kansai`
- UI validates tone before submission — no free-text tone input
- Tone is stored in IndexedDB history as a string: `"email_keigo"`, `"polite"`, `"formal"`, `"casual"`, `"kansai"`
- Update `db.history` index if adding new tones (schema migration required)

---

## Elixir/Phoenix Implementation

### Modules

| File | Responsibility |
|---|---|
| `lib/nihongo_check/grammar_checker.ex` | Dispatch function — builds prompt, calls Ollama, returns result |
| `lib/nihongo_check/prompts.ex` | Tone-specific prompt builders (one `prompt/2` clause per tone) |
| `lib/nihongo_check/ollama.ex` | Low-level HTTP client for Ollama API |

### Dispatch Pattern (`grammar_checker.ex`)

```elixir
def check(text, tone, ollama_url, model) do
  body = Jason.encode!(%{
    model: model,
    messages: [%{role: "user", content: build_prompt(tone, text)}],
    stream: false
  })

  case HTTPoison.post("#{ollama_url}/api/chat", body, headers(), timeout: 60_000) do
    {:ok, %{status_code: 200, body: resp}} ->
      resp
      |> Jason.decode!()
      |> get_in(["message", "content"])
      |> parse_response()
    {:error, reason} ->
      {:error, reason}
  end
end

defp build_prompt(tone, text)
    when tone in [:email_keigo, :polite, :formal, :casual, :kansai] do
  NihongoCheck.Prompts.prompt(tone, text)
end
```

### Ollama API Endpoint
- Use `/api/chat` (chat completion format) — **not** `/api/generate`
- Message role: `"user"`
- `stream: false`

### LiveView Integration (`checker_live.ex`)

```elixir
def handle_event("check", %{"input" => input, "tone" => tone}, socket) do
  settings = socket.assigns.settings

  unless settings.setup_complete do
    {:noreply, put_flash(socket, :error, "Please complete setup first")}
  end

  tone_atom = String.to_existing_atom(tone)

  case NihongoCheck.GrammarChecker.check(
    input,
    tone_atom,
    settings.ollama_url,
    settings.model_name
  ) do
    {:ok, result} ->
      push_event(socket, "db:save_history", %{
        input: input,
        corrected: result["corrected"],
        corrections: result["corrections"],
        tone: tone,
        model: settings.model_name,
        no_errors: result["no_errors"]
      })
      {:noreply, assign(socket, result: result)}

    {:error, reason} ->
      {:noreply, put_flash(socket, :error, "Grammar check failed: #{reason}")}
  end
end
```

---

## Request / Response Format

### Prompt Rules (applies to all tones)
- Written in English — models respond more reliably to English instructions
- Requests **raw JSON output only** — no markdown, no code blocks, no explanation outside JSON
- Each tone prompt is a separate `defp prompt/2` clause in `lib/nihongo_check/prompts.ex`

### Response Schema

Ollama must return (and the app must validate):

```json
{
  "corrected": "<full corrected text>",
  "no_errors": false,
  "corrections": [
    {
      "original": "<original phrase>",
      "fixed": "<corrected phrase>",
      "reason": "<explanation in Vietnamese or Japanese>",
      "type": "<see valid types per tone below>"
    }
  ]
}
```

**Note:** Response field is `"corrected"` (not `"corrected_text"` — updated from v1.2).

### Valid `type` values per tone

| Tone | Valid `type` values |
|---|---|
| `:email_keigo` | `grammar`, `politeness`, `word_choice`, `kanji`, `honorific` |
| `:polite` | `grammar`, `politeness`, `word_choice`, `kanji`, `honorific` |
| `:formal` | `grammar`, `politeness`, `word_choice`, `kanji`, `particle` |
| `:casual` | `grammar`, `naturalness`, `word_choice`, `kanji`, `contraction` |
| `:kansai` | `grammar`, `dialect`, `word_choice`, `kanji`, `expression` |

**Rules:**
- `corrected`: full corrected text (required, never truncated)
- `corrections`: array — may be empty when `no_errors: true`
- `reason`: explanation in **Vietnamese** (primary) or Japanese
- `no_errors`: boolean — `true` only when zero corrections needed

---

## Response Parsing

```elixir
defp parse_response(raw) do
  # Some smaller models wrap JSON in ```json ... ```
  cleaned = raw
    |> String.replace(~r/```json\s*/i, "")
    |> String.replace(~r/```\s*/, "")
    |> String.trim()

  case Jason.decode(cleaned) do
    {:ok, result} -> validate_response(result)
    {:error, _}   -> {:error, "Model returned invalid JSON — try again or switch model"}
  end
end
```

Validation must check:
- `"corrected"` is a non-empty binary
- `"corrections"` is a list
- `"no_errors"` is a boolean
- Each correction has `original`, `fixed`, `reason`, `type` as binaries

---

## Error Handling

### Connection Errors
- Phoenix timeout or connection refused → "Cannot connect to Ollama. Check your settings and ensure Ollama is running at [URL]."

### Response Parsing Errors
- Malformed JSON after strip → "Ollama returned an unexpected response format."

### Validation Errors
- Schema mismatch → log the raw response, show "Grammar check result is incomplete. Please try again or contact support."

### Timeout
- Requests timeout after **60 seconds** (increased from 30s for larger models)
- User message: "Ollama took too long. Try with a smaller text or a faster model."

---

## Model Selection

**Recommended models by tone:**

| Tone | Qwen3:8b | Qwen3:14b | Gemma3:9b |
|---|---|---|---|
| Formal | Good | Very good | Good |
| Casual | Good | Very good | Good |
| Polite | Good | Very good | Fair |
| Email Keigo | Fair | Good | Fair |
| Kansai | Needs few-shot | Good | Needs few-shot |

**Model selection rules:**
- Do **not** auto-download models — user must have already run `ollama pull <model>`
- Query `/api/tags` to show available models in UI
- Remember selected model in IndexedDB settings

**Model suggestions by RAM:**
- < 4 GB: `mistral:7b`
- 4–8 GB: `qwen3:8b` or `gemma3:9b`
- 8+ GB: `qwen3:14b`

**Note:** Email Keigo and Kansai tones require ≥14B models for reliable quality. Warn users when selecting these tones with a smaller model.

---

## Testing

### Unit Test (Elixir)
```elixir
test "check validates response schema" do
  {:ok, result} = NihongoCheck.GrammarChecker.check(
    "これは本です",
    :formal,
    "http://localhost:11434",
    "qwen3:8b"
  )

  assert is_binary(result["corrected"])
  assert is_list(result["corrections"])
  assert is_boolean(result["no_errors"])
end
```

### Manual Testing
1. Start Ollama: `ollama serve`
2. Pull a model: `ollama pull qwen3:8b`
3. Run Nihongo Checker: `mix phx.server`
4. Test each tone in the UI

---

## Rules for Ollama Integration

### ✅ DO
- Always validate `setup_complete` before sending requests
- Use `/api/chat` endpoint with `messages` format (not `/api/generate`)
- Keep tone-specific prompts in `lib/nihongo_check/prompts.ex`, one clause per tone
- Strip markdown code blocks before parsing JSON response
- Return `reason` in Vietnamese (or Japanese if Vietnamese not available)
- Use 60-second timeout (models like Kansai/Email Keigo need more time)
- Warn user when using small model (< 14B) with Email Keigo or Kansai tones

### ❌ DO NOT
- Assume Ollama is always available (users may be offline)
- Use `/api/generate` — use `/api/chat` instead
- Store raw Ollama responses without normalizing to schema
- Send requests if `setup_complete` is false
- Hard-code model names — let user select
- Modify user input before sending to Ollama (send exactly what they wrote)
- Accept free-text tone values — always validate against the 5 known tone atoms
- Change the corrections schema without planning a storage migration
