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
- **Ollama URL**: e.g. `http://localhost:11434` or `http://192.168.1.100:11434` (if Ollama is on another machine on the same network)
- **Model Name**: e.g. `qwen3:8b`, `mistral`, `llama2`, etc. (user must already have pulled the model in Ollama)

Both settings are stored in IndexedDB (`db.settings` table, `id: 'default'`).

---

## Request Format

When user submits text for grammar checking, the Phoenix backend must:

1. Read settings from the request (passed by LiveView)
2. Construct a JSON request to Ollama with:
   - The user's input text
   - The tone preference (formal, casual, keigo)
   - The selected model name
3. Send to Ollama API endpoint: `POST /api/generate` or similar
4. Parse the response (JSON with corrections)
5. Return to LiveView

### Prompt Format

The prompt sent to Ollama **must**:
- Specify the tone: `formal`, `casual`, or `keigo`
- Request structured JSON output with a specific schema
- Be concise and in English (Ollama models typically respond better to English prompts)

**Example prompt:**
```
You are a Japanese grammar checker.
Check the following Japanese text for grammar, politeness, and word choice errors.
Return results as JSON only, no other text.

Text: [USER INPUT]
Tone: [TONE: formal/casual/keigo]

Return JSON in this format:
{
  "corrected_text": "...",
  "corrections": [
    {
      "original": "...",
      "fixed": "...",
      "reason": "...",
      "type": "grammar|politeness|word_choice|kanji"
    }
  ],
  "no_errors": false
}
```

### Response Format

Ollama returns a JSON object; the backend must extract and validate:

```json
{
  "corrected_text": "これは本だ。",
  "corrections": [
    {
      "original": "これは本です。",
      "fixed": "これは本だ。",
      "reason": "Sai hoàn thành thì",
      "type": "grammar"
    }
  ],
  "no_errors": false
}
```

**Rules:**
- `corrected_text`: full corrected version (required)
- `corrections`: array of objects (may be empty if `no_errors: true`)
- Each correction object **must** have: `original`, `fixed`, `reason`, `type`
- `type` **must** be one of: `'grammar'`, `'politeness'`, `'word_choice'`, `'kanji'` (exactly)
- `reason`: explanation in Vietnamese or Japanese (user's primary language is Vietnamese)
- `no_errors`: boolean indicating if any corrections were made

---

## Elixir/Phoenix Implementation

### Module: `lib/nihongo_check/ollama.ex`

Handles all Ollama communication.

```elixir
defmodule NihongoCheck.Ollama do
  @doc """
  Check Japanese text for grammar, politeness, and word choice errors.

  Returns {:ok, corrected_text, corrections} or {:error, reason}
  """
  def check_grammar(text, tone, model_name, ollama_url \\ nil) do
    url = ollama_url || "http://localhost:11434"

    prompt = build_prompt(text, tone)

    case send_request(url, model_name, prompt) do
      {:ok, response} ->
        {:ok, response["corrected_text"], response["corrections"]}
      {:error, reason} ->
        {:error, reason}
    end
  end

  defp build_prompt(text, tone) do
    """
    You are a Japanese grammar checker.
    Check the following Japanese text for grammar, politeness, and word choice errors.
    Return results as JSON only, no other text.

    Text: #{text}
    Tone: #{tone}

    Return JSON in this format:
    {
      "corrected_text": "...",
      "corrections": [
        {
          "original": "...",
          "fixed": "...",
          "reason": "...",
          "type": "grammar|politeness|word_choice|kanji"
        }
      ],
      "no_errors": false
    }
    """
  end

  defp send_request(url, model_name, prompt) do
    body = Jason.encode!(%{
      "model" => model_name,
      "prompt" => prompt,
      "stream" => false
    })

    headers = [{"Content-Type", "application/json"}]

    case HTTPoison.post("#{url}/api/generate", body, headers, timeout: 30_000) do
      {:ok, %HTTPoison.Response{status_code: 200, body: response_body}} ->
        # Ollama returns text, try to parse JSON
        case parse_response(response_body) do
          {:ok, parsed} -> {:ok, parsed}
          {:error, reason} -> {:error, "Failed to parse Ollama response: #{reason}"}
        end
      {:ok, %HTTPoison.Response{status_code: status}} ->
        {:error, "Ollama returned status #{status}"}
      {:error, reason} ->
        {:error, "Connection to Ollama failed: #{inspect(reason)}"}
    end
  end

  defp parse_response(body) do
    # Ollama may wrap JSON in markdown code blocks; try to extract
    case Jason.decode(body) do
      {:ok, data} ->
        validate_response(data)
      {:error, _} ->
        # Try extracting JSON from markdown blocks
        case extract_json(body) do
          {:ok, json} -> {:ok, json}
          {:error, reason} -> {:error, reason}
        end
    end
  end

  defp extract_json(text) do
    # Look for ```json ... ``` or just {...}
    case Regex.run(~r/```json\s*(.*?)\s*```/s, text) do
      [_, json_text] -> Jason.decode(json_text)
      nil ->
        case Regex.run(~r/\{.*\}/s, text) do
          [json_text] -> Jason.decode(json_text)
          nil -> {:error, "No JSON found in response"}
        end
    end
  end

  defp validate_response(data) do
    # Ensure all required fields are present and correct type
    with true <- is_map(data),
         corrected <- data["corrected_text"],
         true <- is_binary(corrected),
         corrections <- data["corrections"],
         true <- is_list(corrections),
         true <- Enum.all?(corrections, &valid_correction?/1),
         no_errors <- data["no_errors"],
         true <- is_boolean(no_errors) do
      {:ok, data}
    else
      _ -> {:error, "Response does not match expected schema"}
    end
  end

  defp valid_correction?(correction) do
    is_map(correction) and
      is_binary(correction["original"]) and
      is_binary(correction["fixed"]) and
      is_binary(correction["reason"]) and
      correction["type"] in ["grammar", "politeness", "word_choice", "kanji"]
  end
end
```

### LiveView Integration: `lib/nihongo_check_web/live/checker_live.ex`

```elixir
def handle_event("check", %{"input" => input, "tone" => tone}, socket) do
  settings = socket.assigns.settings

  # Validate setup_complete
  unless settings.setup_complete do
    {:noreply, put_flash(socket, :error, "Please complete setup first")}
  end

  # Call Ollama
  case NihongoCheck.Ollama.check_grammar(
    input,
    tone,
    settings.model_name,
    settings.ollama_url
  ) do
    {:ok, corrected, corrections} ->
      # Push to IndexedDB via hook
      push_event(socket, "db:save_history", %{
        input: input,
        corrected: corrected,
        corrections: corrections,
        tone: tone,
        model: settings.model_name,
        no_errors: Enum.empty?(corrections)
      })

      {:noreply, assign(socket,
        corrected_text: corrected,
        corrections: corrections
      )}

    {:error, reason} ->
      {:noreply, put_flash(socket, :error, "Grammar check failed: #{reason}")}
  end
end
```

---

## Error Handling

### Connection Errors
If Ollama is not running or misconfigured:
- Phoenix will timeout or get a connection error
- Show user: "Cannot connect to Ollama. Check your settings and ensure Ollama is running at [URL]."

### Response Parsing Errors
If Ollama returns malformed JSON:
- Attempt to extract JSON from markdown code blocks (Ollama sometimes wraps output)
- If still invalid, show user: "Ollama returned an unexpected response format."

### Validation Errors
If response fields are missing or wrong type:
- Log the malformed response
- Show user: "Grammar check result is incomplete. Please try again or contact support."

### Timeout
- If request takes longer than 30 seconds: "Ollama took too long. Try with a smaller text or a faster model."

---

## Tone Handling

The `tone` parameter determines the style of corrections:

| Tone | Description | Example |
|---|---|---|
| `'formal'` | Business/polite Japanese (敬語、丁寧語) | `ご説明ありがとうございます` |
| `'casual'` | Everyday, friendly Japanese (普通語) | `ありがとうね` |
| `'keigo'` | Ultra-polite, honorific Japanese (敬語) | `かしこまりました` |

**Rules:**
- The prompt must include the tone so Ollama adjusts its suggestions
- UI should validate that tone is one of these three (no free text)
- User selects tone before submitting text

---

## Model Selection

Users can select any model they have already pulled in Ollama.

**Recommended models for Japanese:**
- `qwen3:8b` — Multilingual, good Japanese support
- `mistral` — Fast, works well for simple grammar
- `llama2` — Popular, capable
- `elyza` — Japanese-specialized (if available)

**Rules:**
- Do **not** auto-download models (user must have already run `ollama pull <model>`)
- Display a list of available models if possible (query `/api/tags` endpoint)
- Warn if model has never been used before (first inference may take longer to load from disk)
- Remember selected model in IndexedDB settings for next session

### Model Suggestions Feature
When user enters Ollama setup, suggest models based on available RAM:
- < 4 GB: `mistral:7b`
- 4–8 GB: `qwen3:8b`
- 8+ GB: `qwen3:72b` or `llama2:13b`

---

## Testing

### Unit Test (Elixir)
```elixir
test "check_grammar validates response schema" do
  {:ok, corrected, corrections} = NihongoCheck.Ollama.check_grammar(
    "これは本です",
    "formal",
    "qwen3:8b"
  )

  assert is_binary(corrected)
  assert is_list(corrections)
  assert Enum.all?(corrections, fn c ->
    c["type"] in ["grammar", "politeness", "word_choice", "kanji"]
  end)
end
```

### Integration Test (with real Ollama)
- Requires Ollama running locally on CI
- Call actual `/api/generate` endpoint
- Verify response structure matches schema

### Manual Testing
1. Start Ollama: `ollama serve`
2. Pull a model: `ollama pull qwen3:8b`
3. Run Nihongo Checker: `mix phx.server`
4. Test grammar check in UI

---

## Rules for Ollama Integration

### ✅ DO
- Always validate settings (URL, model, setup_complete) before sending requests
- Return structured corrections in the defined schema
- Handle connection errors gracefully — show user-friendly messages
- Log Ollama errors for debugging
- Timeout requests after 30 seconds
- Extract JSON from markdown code blocks if Ollama wraps output
- Store `reason` in user's language (Vietnamese or Japanese)

### ❌ DO NOT
- Assume Ollama is always available (users may be offline)
- Store raw Ollama responses without normalizing to schema
- Send requests if `setup_complete` is false
- Change the corrections schema without migrating stored history
- Hard-code model names — let user select
- Assume internet connectivity (Ollama is local-only)
- Modify user input before sending to Ollama (send exactly what they wrote)
