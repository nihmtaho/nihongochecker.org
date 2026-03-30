defmodule NihongoCheck.Ollama do
  require Logger

  @timeout 30_000

  @doc """
  Test connectivity to the Ollama instance.
  Returns {:ok, models} or {:error, reason}.
  """
  def test_connection(ollama_url) do
    url = "#{ollama_url}/api/tags"

    case Req.get(url, receive_timeout: @timeout) do
      {:ok, %{status: 200, body: body}} ->
        models = get_in(body, ["models"]) || []
        model_names = Enum.map(models, & &1["name"])
        {:ok, model_names}

      {:ok, %{status: status}} ->
        {:error, "Ollama returned status #{status}"}

      {:error, reason} ->
        {:error, "Cannot connect to Ollama: #{inspect(reason)}"}
    end
  end

  @doc """
  Check Japanese text for grammar errors.
  Returns {:ok, corrected_text, corrections} or {:error, reason}.
  """
  def check_grammar(text, tone, model_name, ollama_url \\ "http://localhost:11434") do
    prompt = build_prompt(text, tone)

    body = %{
      "model" => model_name,
      "prompt" => prompt,
      "stream" => false,
      "format" => "json",
      "think" => false,
      "options" => %{"temperature" => 0}
    }

    case Req.post("#{ollama_url}/api/generate", json: body, receive_timeout: @timeout) do
      {:ok, %{status: 200, body: %{"response" => response_text} = full_body}} when response_text != "" ->
        Logger.debug("Full Ollama body keys: #{inspect(Map.keys(full_body))}")
        parse_response(response_text)

      {:ok, %{status: 200, body: %{"thinking" => thinking, "response" => ""}}} ->
        Logger.debug("qwen3 returned empty response, trying thinking field: #{inspect(thinking)}")
        parse_response(thinking)

      {:ok, %{status: 200, body: body}} ->
        Logger.warning("Unexpected Ollama body shape: #{inspect(body)}")
        {:error, "Ollama returned an unexpected response format. Please try again."}

      {:ok, %{status: status}} ->
        {:error, "Ollama returned status #{status}"}

      {:error, %{reason: :timeout}} ->
        {:error, "Ollama took too long. Try with a smaller text or a faster model."}

      {:error, reason} ->
        {:error, "Cannot connect to Ollama at #{ollama_url}. Ensure Ollama is running. (#{inspect(reason)})"}
    end
  end

  defp build_prompt(text, tone) do
    %{label: label, guide: guide, types: types} = NihongoCheck.Prompts.get(tone)

    """
    You are a Japanese grammar checker. Check the Japanese text below for errors.
    Required style: #{label}

    Style guide:
    #{guide}

    Text: #{text}

    LANGUAGE RULE (mandatory): Every "reason" field MUST be written in Vietnamese (tiếng Việt). If Vietnamese is not supported, use English. NEVER use Japanese in any "reason" field.

    Instructions:
    - Fix only what is wrong or inconsistent with the required style.
    - Each correction must cover only the specific changed part, not the full sentence.
    - Skip any words or phrases inside 「」brackets — do not correct them.
    - Be concise in each reason: state what was wrong and why the fix is correct.
    - Return valid JSON only. No markdown, no extra text.

    Output format:
    {"corrected_text":"...","corrections":[{"original":"...","fixed":"...","reason":"...","type":"grammar"}],"no_errors":false}

    Type must be exactly one of: #{types}.
    Always include the "no_errors" boolean field. If no errors: {"corrected_text":"#{text}","corrections":[],"no_errors":true}
    """
  end

  defp parse_response(text) when is_binary(text) do
    Logger.debug("Raw Ollama response: #{inspect(text)}")
    cleaned = extract_json(text)
    Logger.debug("Cleaned for parsing: #{inspect(cleaned)}")

    case Jason.decode(cleaned) do
      {:ok, data} ->
        Logger.debug("Parsed JSON: #{inspect(data)}")
        validate_response(data)

      {:error, reason} ->
        Logger.warning("Failed to parse Ollama response. Reason: #{inspect(reason)}. Raw: #{inspect(text)}")
        {:error, "Ollama returned an unexpected response format. Please try again."}
    end
  end

  defp extract_json(text) do
    # Strip <think>...</think> blocks (qwen3 and other reasoning models)
    text = Regex.replace(~r/<think>.*?<\/think>/s, text, "")

    cond do
      Regex.match?(~r/```json/s, text) ->
        case Regex.run(~r/```json\s*(.*?)\s*```/s, text) do
          [_, json] -> json
          _ -> text
        end

      Regex.match?(~r/\{/s, text) ->
        case Regex.run(~r/(\{.*\})/s, text) do
          [_, json] -> json
          _ -> text
        end

      true ->
        text
    end
  end

  defp validate_response(data) do
    with true <- is_map(data),
         corrected when is_binary(corrected) <- data["corrected_text"],
         corrections when is_list(corrections) <- data["corrections"],
         true <- Enum.all?(corrections, &valid_correction?/1) do
      no_errors = if is_boolean(data["no_errors"]), do: data["no_errors"], else: Enum.empty?(corrections)
      normalized = corrections |> Enum.map(&normalize_correction/1) |> Enum.reject(&(&1["original"] == &1["fixed"]))
      {:ok, corrected, normalized}
    else
      _ ->
        Logger.warning("Ollama response schema mismatch: #{inspect(data)}")
        {:error, "Grammar check result is incomplete. Please try again."}
    end
  end

  defp valid_correction?(c) do
    is_map(c) and
      is_binary(c["original"]) and
      is_binary(c["fixed"]) and
      is_binary(c["reason"])
  end

  defp normalize_correction(c) do
    valid_types = ~w(grammar politeness word_choice kanji honorific particle naturalness contraction dialect expression)
    type = if c["type"] in valid_types, do: c["type"], else: "grammar"
    Map.put(c, "type", type)
  end
end
