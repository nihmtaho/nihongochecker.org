defmodule NihongoCheckWeb.PageController do
  use NihongoCheckWeb, :controller

  def home(conn, _params) do
    render(conn, :home)
  end
end
