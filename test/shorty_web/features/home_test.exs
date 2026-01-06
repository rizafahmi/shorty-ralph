defmodule ShortyWeb.HomeTest do
  use ShortyWeb.ConnCase, async: true
  
  test "renders the home page", %{conn: conn} do
    conn
    |> visit("/")
    |> assert_has("h1", text: "Phoenix Framework")
  end

end