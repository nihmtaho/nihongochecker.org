defmodule NihongoCheckWeb.HistoryLive do
  use NihongoCheckWeb, :live_view

  @impl true
  def mount(_params, _session, socket) do
    socket =
      socket
      |> assign(:page_title, "History — Nihongo Checker")
      |> assign(:history, [])
      |> assign(:filter_tone, "")
      |> assign(:filter_model, "")
      |> assign(:filter_date, "")
      |> assign(:models_in_history, [])
      |> assign(:expanded_id, nil)
      |> assign(:confirm_clear, false)

    socket = if connected?(socket), do: push_event(socket, "db:load_history", %{}), else: socket

    {:ok, socket}
  end

  @impl true
  def handle_event("db:history_loaded", %{"history" => history}, socket) do
    models = history |> Enum.map(& &1["model"]) |> Enum.reject(&is_nil/1) |> Enum.uniq() |> Enum.sort()
    {:noreply, socket |> assign(:history, history) |> assign(:models_in_history, models)}
  end

  def handle_event("db:deleted", _params, socket) do
    socket = push_event(socket, "db:load_history", %{})
    {:noreply, socket}
  end

  def handle_event("db:error", %{"message" => msg}, socket) do
    {:noreply, put_flash(socket, :error, "Storage error: #{msg}")}
  end

  def handle_event("filter_tone", %{"tone" => tone}, socket) do
    socket = assign(socket, :filter_tone, tone)
    {:noreply, push_event(socket, "db:load_history", build_filter_params(socket.assigns))}
  end

  def handle_event("filter_model", %{"model" => model}, socket) do
    socket = assign(socket, :filter_model, model)
    {:noreply, push_event(socket, "db:load_history", build_filter_params(socket.assigns))}
  end

  def handle_event("filter_date", %{"range" => range}, socket) do
    socket = assign(socket, :filter_date, range)
    {:noreply, push_event(socket, "db:load_history", build_filter_params(socket.assigns))}
  end

  defp build_filter_params(assigns) do
    %{}
    |> maybe_put(:tone, assigns.filter_tone)
    |> maybe_put(:model, assigns.filter_model)
    |> maybe_put(:date_range, assigns.filter_date)
  end

  defp maybe_put(map, _key, ""), do: map
  defp maybe_put(map, key, value), do: Map.put(map, key, value)

  def handle_event("toggle_expand", %{"id" => id_str}, socket) do
    id = String.to_integer(id_str)
    expanded = if socket.assigns.expanded_id == id, do: nil, else: id
    {:noreply, assign(socket, :expanded_id, expanded)}
  end

  def handle_event("delete_record", %{"id" => id_str}, socket) do
    id = String.to_integer(id_str)
    {:noreply, push_event(socket, "db:delete_history", %{id: id})}
  end

  def handle_event("confirm_clear_all", _params, socket) do
    {:noreply, assign(socket, :confirm_clear, true)}
  end

  def handle_event("cancel_clear", _params, socket) do
    {:noreply, assign(socket, :confirm_clear, false)}
  end

  def handle_event("clear_all", _params, socket) do
    socket =
      socket
      |> assign(:confirm_clear, false)
      |> push_event("db:delete_history", %{})
    {:noreply, socket}
  end

  def handle_event("export_history", _params, socket) do
    {:noreply, push_event(socket, "db:export_history", %{})}
  end
end
