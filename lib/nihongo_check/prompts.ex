defmodule NihongoCheck.Prompts do
  @moduledoc """
  Loads per-tone grammar rules from `priv/prompts/tone_*.txt` at compile time.

  Each file has the format:
    line 1  — tone label (used in the prompt header)
    lines 2+ — style guide rules (one rule per line)

  The module attribute `@tone_data` is a plain map compiled into the BEAM binary,
  so there is zero file I/O at runtime.
  """

  @prompts_dir Path.expand("../../priv/prompts", __DIR__)

  @tones ~w(email_keigo polite formal casual kansai)

  # Per-tone valid correction types (used in output format instruction)
  @tone_types %{
    "email_keigo" => "grammar, politeness, word_choice, kanji, honorific",
    "polite"      => "grammar, politeness, word_choice, kanji, honorific",
    "formal"      => "grammar, politeness, word_choice, kanji, particle",
    "casual"      => "grammar, naturalness, word_choice, kanji, contraction",
    "kansai"      => "grammar, dialect, word_choice, kanji, expression"
  }

  # Tell the Elixir compiler to recompile this module whenever a prompt file changes.
  for tone <- @tones do
    @external_resource Path.join(@prompts_dir, "tone_#{tone}.txt")
  end

  @tone_data (for tone <- @tones, into: %{} do
    path = Path.join(@prompts_dir, "tone_#{tone}.txt")
    [label | guide_lines] = path |> File.read!() |> String.split("\n", trim: true)
    types = Map.fetch!(@tone_types, tone)
    {tone, %{label: label, guide: Enum.join(guide_lines, "\n"), types: types}}
  end)

  @doc """
  Returns `%{label: string, guide: string, types: string}` for the given tone key.
  Falls back to `"formal"` for unknown tones.
  """
  def get(tone) when is_binary(tone), do: Map.get(@tone_data, tone, @tone_data["formal"])
end
