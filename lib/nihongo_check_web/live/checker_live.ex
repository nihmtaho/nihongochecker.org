defmodule NihongoCheckWeb.CheckerLive do
  use NihongoCheckWeb, :live_view

  alias NihongoCheck.Ollama

  @default_ollama_url "http://localhost:11434"

  @impl true
  def mount(_params, _session, socket) do
    socket =
      socket
      |> assign(:page_title, "Nihongo Checker")
      |> assign(:settings, nil)
      |> assign(:input, "")
      |> assign(:tone, "formal")
      |> assign(:checking, false)
      |> assign(:result, nil)
      |> assign(:error, nil)
      |> assign(:show_settings, false)
      |> assign(:settings_form, %{
        "ollama_url" => @default_ollama_url,
        "model_name" => ""
      })
      |> assign(:connection_status, nil)
      |> assign(:testing_connection, false)
      |> assign(:ram_gb, nil)
      |> assign(:model_suggestion, nil)

    {:ok, socket}
  end

  @impl true
  def handle_event("db:settings_loaded", %{"settings" => nil}, socket) do
    {:noreply, assign(socket, :settings, nil)}
  end

  def handle_event("db:settings_loaded", %{"settings" => settings}, socket) do
    form = %{
      "ollama_url" => settings["ollama_url"] || @default_ollama_url,
      "model_name" => settings["model_name"] || ""
    }

    {:noreply,
     socket
     |> assign(:settings, settings)
     |> assign(:settings_form, form)}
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

  def handle_event("toggle_settings", _params, socket) do
    {:noreply, assign(socket, :show_settings, !socket.assigns.show_settings)}
  end

  def handle_event("settings_change", %{"settings" => params}, socket) do
    {:noreply, assign(socket, :settings_form, params)}
  end

  def handle_event("save_settings", %{"settings" => params}, socket) do
    payload = %{
      "ollama_url" => params["ollama_url"] || @default_ollama_url,
      "model_name" => params["model_name"] || "",
      "setup_complete" => get_in(socket.assigns.settings, ["setup_complete"]) || false,
      "last_tested" => get_in(socket.assigns.settings, ["last_tested"])
    }

    {:noreply,
     socket
     |> assign(:settings_form, Map.take(payload, ["ollama_url", "model_name"]))
     |> push_event("db:save_settings", payload)}
  end

  def handle_event("test_connection", _params, socket) do
    settings = socket.assigns.settings_form
    url = settings["ollama_url"] || @default_ollama_url

    socket = assign(socket, testing_connection: true, connection_status: nil)

    case Ollama.test_connection(url) do
      {:ok, models} ->
        now = DateTime.utc_now() |> DateTime.to_iso8601()

        payload = %{
          "ollama_url" => url,
          "model_name" => settings["model_name"] || "",
          "setup_complete" => true,
          "last_tested" => now
        }

        updated_settings = Map.merge(socket.assigns.settings || %{}, payload)

        {:noreply,
         socket
         |> assign(:testing_connection, false)
         |> assign(:connection_status, {:ok, models})
         |> assign(:settings, updated_settings)
         |> push_event("db:save_settings", payload)}

      {:error, reason} ->
        {:noreply,
         socket
         |> assign(:testing_connection, false)
         |> assign(:connection_status, {:error, reason})}
    end
  end

  def handle_event("tone_change", %{"tone" => tone}, socket) when tone in ["formal", "casual", "keigo"] do
    {:noreply, assign(socket, :tone, tone)}
  end

  def handle_event("check", %{"input" => input}, socket) do
    settings = socket.assigns.settings

    cond do
      is_nil(settings) or not settings["setup_complete"] ->
        {:noreply, assign(socket, :error, "Please complete Ollama setup first.")}

      String.trim(input) == "" ->
        {:noreply, assign(socket, :error, "Please enter some Japanese text to check.")}

      true ->
        socket =
          socket
          |> assign(:checking, true)
          |> assign(:error, nil)
          |> assign(:result, nil)
          |> assign(:input, input)

        send(self(), {:do_check, input})
        {:noreply, socket}
    end
  end

  def handle_event("ram_change", %{"ram_gb" => ram_str}, socket) do
    suggestion =
      case Integer.parse(ram_str) do
        {ram, _} when ram < 4 -> %{model: "mistral:7b", command: "ollama pull mistral:7b"}
        {ram, _} when ram < 8 -> %{model: "qwen3:8b", command: "ollama pull qwen3:8b"}
        {ram, _} when ram >= 8 -> %{model: "qwen3:72b", command: "ollama pull qwen3:72b"}
        :error -> nil
      end

    {:noreply, socket |> assign(:ram_gb, ram_str) |> assign(:model_suggestion, suggestion)}
  end

  def handle_event("dismiss_error", _params, socket) do
    {:noreply, assign(socket, :error, nil)}
  end

  @impl true
  def handle_info({:do_check, input}, socket) do
    settings = socket.assigns.settings
    url = settings["ollama_url"] || @default_ollama_url
    model = settings["model_name"]
    tone = socket.assigns.tone

    case Ollama.check_grammar(input, tone, model, url) do
      {:ok, corrected, corrections} ->
        result = %{corrected: corrected, corrections: corrections, no_errors: Enum.empty?(corrections)}

        socket =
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
          })

        {:noreply, socket}

      {:error, reason} ->
        {:noreply,
         socket
         |> assign(:checking, false)
         |> assign(:error, reason)}
    end
  end

  def correction_badge_class("grammar"), do: "badge-error"
  def correction_badge_class("politeness"), do: "badge-warning"
  def correction_badge_class("word_choice"), do: "badge-info"
  def correction_badge_class("kanji"), do: "badge-secondary"
  def correction_badge_class(_), do: "badge-neutral"
end
