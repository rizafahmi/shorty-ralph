defmodule ShortyWeb.PageControllerTest do
  @moduledoc """
  Tests for the page controller and root route.

  The root route now serves the HomeLive LiveView for URL shortening.
  """
  use ShortyWeb.ConnCase

  @doc """
  Tests that the root route returns a successful response with the Shorty heading.

  This test is important because it verifies the main landing page is accessible.
  Without this test, routing issues would go undetected.
  """
  test "GET /", %{conn: conn} do
    conn = get(conn, ~p"/")
    assert html_response(conn, 200) =~ "Shorty"
  end
end
