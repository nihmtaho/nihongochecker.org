defmodule NihongoCheckWeb.HistoryLive do
  use NihongoCheckWeb, :live_view

  @impl true
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:page_title, "History — Nihongo Checker")
     |> assign(:history, [])
     |> assign(:filter_tone, "")
     |> assign(:expanded_id, nil)
     |> assign(:confirm_clear, false)}
  end

  @impl true
  def handle_event("db:history_loaded", %{"history" => history}, socket) do
    {:noreply, assign(socket, :history, history)}
  end

  def handle_event("db:deleted", _params, socket) do
    socket = push_event(socket, "db:load_history", %{})
    {:noreply, socket}
  end

  def handle_event("db:error", %{"message" => msg}, socket) do
    {:noreply, put_flash(socket, :error, "Storage error: #{msg}")}
  end

  def handle_event("filter_tone", %{"tone" => tone}, socket) do
    params = if tone == "", do: %{}, else: %{tone: tone}
    socket =
      socket
      |> assign(:filter_tone, tone)
      |> push_event("db:load_history", params)
    {:noreply, socket}
  end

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
