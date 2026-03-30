defmodule NihongoCheckWeb.PageControllerTest do
  use NihongoCheckWeb.ConnCase

  test "GET / renders checker LiveView", %{conn: conn} do
    conn = get(conn, ~p"/")
    assert html_response(conn, 200) =~ "Nihongo Checker"
  end
end
