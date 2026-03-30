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
      "format" => "json"
    }

    case Req.post("#{ollama_url}/api/generate", json: body, receive_timeout: @timeout) do
      {:ok, %{status: 200, body: %{"response" => response_text}}} ->
        parse_response(response_text)

      {:ok, %{status: status}} ->
        {:error, "Ollama returned status #{status}"}

      {:error, %{reason: :timeout}} ->
        {:error, "Ollama took too long. Try with a smaller text or a faster model."}

      {:error, reason} ->
        {:error, "Cannot connect to Ollama at #{ollama_url}. Ensure Ollama is running. (#{inspect(reason)})"}
    end
  end

  defp build_prompt(text, tone) do
    """
    You are a Japanese grammar checker. Check the following Japanese text for grammar, politeness, and word choice errors.
    Return ONLY valid JSON — no markdown, no code blocks, no extra text.

    Text: #{text}
    Tone: #{tone}

    Return JSON in exactly this format:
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

    If there are no errors, set no_errors to true and return an empty corrections array with corrected_text equal to the input.
    """
  end

  defp parse_response(text) when is_binary(text) do
    cleaned = extract_json(text)

    case Jason.decode(cleaned) do
      {:ok, data} ->
        validate_response(data)

      {:error, _} ->
        Logger.warning("Failed to parse Ollama response: #{inspect(text)}")
        {:error, "Ollama returned an unexpected response format. Please try again."}
    end
  end

  defp extract_json(text) do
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
         true <- Enum.all?(corrections, &valid_correction?/1),
         no_errors when is_boolean(no_errors) <- data["no_errors"] do
      {:ok, corrected, corrections}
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
      is_binary(c["reason"]) and
      c["type"] in ["grammar", "politeness", "word_choice", "kanji"]
  end
end
