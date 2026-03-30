defmodule NihongoCheckWeb.CheckerLive do
  use NihongoCheckWeb, :live_view

  alias NihongoCheck.Ollama

  @default_ollama_url "http://localhost:11434"

  # @view values: "loading" | "setup" | "settings" | "checker"

  @impl true
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:page_title, "Nihongo Checker")
     |> assign(:view, "loading")
     |> assign(:settings, nil)
     |> assign(:settings_form, %{"ollama_url" => @default_ollama_url, "model_name" => ""})
     |> assign(:connection_status, nil)
     |> assign(:testing_connection, false)
     |> assign(:ram_gb, "")
     |> assign(:model_suggestion, nil)
     |> assign(:tone, "formal")
     |> assign(:input, "")
     |> assign(:checking, false)
     |> assign(:result, nil)
     |> assign(:error, nil)}
  end

  # ── IndexedDB bridge events ──────────────────────────────────────────────────

  @impl true
  def handle_event("db:settings_loaded", %{"settings" => nil}, socket) do
    # No settings in DB → first-time user, show setup
    {:noreply, assign(socket, view: "setup", settings: nil)}
  end

  def handle_event("db:settings_loaded", %{"settings" => settings}, socket) do
    view = if settings["setup_complete"], do: "checker", else: "setup"

    form = %{
      "ollama_url" => settings["ollama_url"] || @default_ollama_url,
      "model_name" => settings["model_name"] || ""
    }

    {:noreply,
     socket
     |> assign(:settings, settings)
     |> assign(:settings_form, form)
     |> assign(:view, view)}
  end

  def handle_event("db:settings_saved", _params, socket) do
    {:noreply, socket}
  end

  def handle_event("db:history_saved", _params, socket) do
    {:noreply, socket}
  end

  def handle_event("db:deleted", _params, socket) do
    {:noreply, socket}
  end

  def handle_event("db:error", %{"message" => msg}, socket) do
    {:noreply, assign(socket, :error, "Storage error: #{msg}")}
  end

  # ── Navigation ───────────────────────────────────────────────────────────────

  def handle_event("go_to_settings", _params, socket) do
    {:noreply,
     socket
     |> assign(:view, "settings")
     |> assign(:connection_status, nil)}
  end

  def handle_event("go_to_checker", _params, socket) do
    {:noreply, assign(socket, :view, "checker")}
  end

  def handle_event("go_to_setup", _params, socket) do
    {:noreply,
     socket
     |> assign(:view, "setup")
     |> assign(:connection_status, nil)}
  end

  # ── Settings ─────────────────────────────────────────────────────────────────

  def handle_event("settings_change", %{"settings" => params}, socket) do
    {:noreply, assign(socket, :settings_form, params)}
  end

  def handle_event("save_settings", %{"settings" => params}, socket) do
    payload = %{
      "ollama_url" => String.trim(params["ollama_url"] || "") |> then(&(if &1 == "", do: @default_ollama_url, else: &1)),
      "model_name" => String.trim(params["model_name"] || ""),
      "setup_complete" => get_in(socket.assigns.settings, ["setup_complete"]) || false,
      "last_tested" => get_in(socket.assigns.settings, ["last_tested"])
    }

    {:noreply,
     socket
     |> assign(:settings_form, Map.take(payload, ["ollama_url", "model_name"]))
     |> push_event("db:save_settings", payload)}
  end

  def handle_event("test_connection", _params, socket) do
    url = String.trim(socket.assigns.settings_form["ollama_url"] || "") |> then(&(if &1 == "", do: @default_ollama_url, else: &1))
    model = String.trim(socket.assigns.settings_form["model_name"] || "")

    socket = assign(socket, testing_connection: true, connection_status: nil, error: nil)

    case Ollama.test_connection(url) do
      {:ok, models} ->
        now = DateTime.utc_now() |> DateTime.to_iso8601()

        payload = %{
          "ollama_url" => url,
          "model_name" => model,
          "setup_complete" => true,
          "last_tested" => now
        }

        updated_settings = Map.merge(socket.assigns.settings || %{}, payload)

        {:noreply,
         socket
         |> assign(:testing_connection, false)
         |> assign(:connection_status, {:ok, models})
         |> assign(:settings, updated_settings)
         |> assign(:settings_form, %{"ollama_url" => url, "model_name" => model})
         |> push_event("db:save_settings", payload)}

      {:error, reason} ->
        {:noreply,
         socket
         |> assign(:testing_connection, false)
         |> assign(:connection_status, {:error, reason})}
    end
  end

  def handle_event("go_to_checker_after_setup", _params, socket) do
    {:noreply, assign(socket, :view, "checker")}
  end

  def handle_event("ram_change", %{"ram_gb" => ram_str}, socket) do
    suggestion =
      case Integer.parse(String.trim(ram_str)) do
        {ram, _} when ram > 0 and ram < 4 -> %{model: "mistral:7b", command: "ollama pull mistral:7b"}
        {ram, _} when ram < 8 -> %{model: "qwen3:8b", command: "ollama pull qwen3:8b"}
        {ram, _} when ram >= 8 -> %{model: "qwen3:72b", command: "ollama pull qwen3:72b"}
        _ -> nil
      end

    {:noreply, socket |> assign(:ram_gb, ram_str) |> assign(:model_suggestion, suggestion)}
  end

  # ── Grammar check ─────────────────────────────────────────────────────────────

  def handle_event("tone_change", %{"tone" => tone}, socket) when tone in ["formal", "casual", "keigo"] do
    {:noreply, assign(socket, :tone, tone)}
  end

  def handle_event("check", %{"input" => input}, socket) do
    cond do
      String.trim(input) == "" ->
        {:noreply, assign(socket, :error, "Please enter some Japanese text.")}

      true ->
        send(self(), {:do_check, String.trim(input)})

        {:noreply,
         socket
         |> assign(:checking, true)
         |> assign(:error, nil)
         |> assign(:result, nil)
         |> assign(:input, input)}
    end
  end

  def handle_event("dismiss_error", _params, socket) do
    {:noreply, assign(socket, :error, nil)}
  end

  # ── Internal messages ─────────────────────────────────────────────────────────

  @impl true
  def handle_info({:do_check, input}, socket) do
    settings = socket.assigns.settings
    url = settings["ollama_url"] || @default_ollama_url
    model = settings["model_name"]
    tone = socket.assigns.tone

    case Ollama.check_grammar(input, tone, model, url) do
      {:ok, corrected, corrections} ->
        result = %{corrected: corrected, corrections: corrections, no_errors: Enum.empty?(corrections)}

        {:noreply,
         socket
         |> assign(:checking, false)
         |> assign(:result, result)
         |> push_event("db:save_history", %{
           input: input,
           corrected: corrected,
           corrections: corrections,
           tone: tone,
           model: model,
           no_errors: result.no_errors
         })}

      {:error, reason} ->
        {:noreply,
         socket
         |> assign(:checking, false)
         |> assign(:error, reason)}
    end
  end

  # ── Helpers ───────────────────────────────────────────────────────────────────

  def correction_badge_class("grammar"), do: "badge-error"
  def correction_badge_class("politeness"), do: "badge-warning"
  def correction_badge_class("word_choice"), do: "badge-info"
  def correction_badge_class("kanji"), do: "badge-secondary"
  def correction_badge_class(_), do: "badge-neutral"
end
