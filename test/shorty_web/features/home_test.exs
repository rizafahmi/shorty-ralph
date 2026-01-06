defmodule ShortyWeb.HomeTest do
  @moduledoc """
  Feature tests for the home page LiveView.

  Uses PhoenixTest for integration testing of the URL shortener's main interface.
  These tests verify the user-facing behavior without testing implementation details.
  """
  use ShortyWeb.ConnCase, async: true

  @doc """
  Tests that the home page renders with the correct heading and form elements.

  This test is important because it verifies the basic page structure is intact.
  Without this test, we wouldn't catch regressions in the main landing page layout.
  """
  test "renders the home page with form", %{conn: conn} do
    conn
    |> visit("/")
    |> assert_has("h1", text: "Shorty")
    |> assert_has("form#shorten-form")
    |> assert_has("button#shorten-button", text: "Shorten")
  end
end
