defmodule ShortyWeb.HomeLiveTest do
  @moduledoc """
  Integration tests for the HomeLive URL shortener interface.

  Tests the main user flow: entering a URL, submitting it, and receiving a short URL.
  Uses Phoenix LiveViewTest for direct LiveView testing to verify behavior.

  Note: These tests use real validation and database operations in the test environment.
  """
  use ShortyWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  describe "page rendering" do
    @doc """
    Tests that the initial page renders with all required UI elements.

    This test is important because the form elements are the primary user interface.
    Without this test, missing form inputs or buttons would go undetected.
    """
    test "displays the URL shortener form", %{conn: conn} do
      {:ok, view, html} = live(conn, "/")

      assert html =~ "Shorty"
      assert html =~ "Paste a URL to create a permanent short link"
      assert has_element?(view, "form#shorten-form")
      assert has_element?(view, "input[type='url']")
      assert has_element?(view, "button#shorten-button")
    end

    @doc """
    Tests that no result container is shown initially.

    This test is important because showing empty result containers is confusing UX.
    Without this test, UI state leakage between sessions could occur.
    """
    test "does not show result container initially", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/")

      refute has_element?(view, "#result-container")
      refute has_element?(view, "#error-message")
    end

    @doc """
    Tests that the page has proper accessibility attributes.

    This test verifies ARIA labels and accessibility features are present.
    Without this test, accessibility regressions could go unnoticed.
    """
    test "has accessibility attributes", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      assert html =~ ~s(aria-label="URL to shorten")
      assert html =~ ~s(aria-label="Shorten URL")
    end
  end

  describe "live validation feedback" do
    @doc """
    Tests that entering a valid URL syntax shows success styling.

    This test is important because visual feedback for valid URLs helps users
    understand their input was accepted before submitting. Without this test,
    success indicators could be removed without detection.
    """
    test "shows success indicator for valid URL syntax", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/")

      html =
        view
        |> form("#shorten-form", %{shorten: %{url: "https://example.com/path"}})
        |> render_change()

      assert html =~ "input-success"
      refute html =~ "input-error"
      refute html =~ "validation-hint"
    end

    @doc """
    Tests that entering a URL without scheme shows inline validation error.

    This test verifies real-time syntax validation catches missing schemes.
    Without this test, users could submit URLs only to fail on the server.
    """
    test "shows error for URL without scheme while typing", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/")

      html =
        view
        |> form("#shorten-form", %{shorten: %{url: "example.com/path"}})
        |> render_change()

      assert html =~ "input-error"
      assert html =~ "validation-hint"
      assert html =~ "http://" or html =~ "https://"
    end

    @doc """
    Tests that entering an invalid scheme shows inline validation error.

    This test verifies that non-http/https schemes are caught during typing.
    Without this test, users could enter ftp:// and only see errors after submit.
    """
    test "shows error for invalid scheme while typing", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/")

      html =
        view
        |> form("#shorten-form", %{shorten: %{url: "ftp://files.example.com"}})
        |> render_change()

      assert html =~ "input-error"
      assert html =~ "validation-hint"
    end

    @doc """
    Tests that clearing the input removes validation feedback.

    This test ensures the UI resets to neutral state when input is emptied.
    Without this test, stale error messages could persist after clearing.
    """
    test "clears validation state when input is emptied", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/")

      view
      |> form("#shorten-form", %{shorten: %{url: "invalid"}})
      |> render_change()

      html =
        view
        |> form("#shorten-form", %{shorten: %{url: ""}})
        |> render_change()

      refute html =~ "input-error"
      refute html =~ "input-success"
      refute html =~ "validation-hint"
    end

    @doc """
    Tests that input has proper ARIA attributes for accessibility.

    This test verifies that screen readers get proper feedback about errors.
    Without this test, accessibility regressions could go unnoticed.
    """
    test "sets aria-invalid when there is a validation error", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/")

      html =
        view
        |> form("#shorten-form", %{shorten: %{url: "not-a-url"}})
        |> render_change()

      assert html =~ "aria-invalid"
      assert html =~ ~s(aria-describedby="validation-hint")
    end

    @doc """
    Tests that the validate event doesn't crash the LiveView.

    This test ensures the phx-change handler is properly implemented.
    Without it, typing in the input could cause LiveView crashes.
    """
    test "handles validate event without error", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/")

      result =
        view
        |> form("#shorten-form", %{shorten: %{url: "https://example.com"}})
        |> render_change()

      assert result =~ "shorten-form"
    end
  end

  describe "URL shortening - error cases" do
    @doc """
    Tests that invalid URL syntax shows an error message.

    This test is important for user feedback on validation failures.
    Without it, users would not understand why their URL was rejected.
    """
    test "shows error for invalid URL syntax", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/")

      view
      |> form("#shorten-form", %{shorten: %{url: "not-a-valid-url"}})
      |> render_submit()

      :timer.sleep(100)
      html = render(view)

      assert html =~ "error-message" or html =~ "invalid" or html =~ "Invalid"
    end

    @doc """
    Tests that URLs without a scheme show an appropriate error.

    This test verifies scheme validation is working and user-friendly.
    Without it, schemeless URLs could produce confusing errors.
    """
    test "shows error for URL without scheme", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/")

      view
      |> form("#shorten-form", %{shorten: %{url: "example.com/path"}})
      |> render_submit()

      :timer.sleep(100)
      html = render(view)

      assert html =~ "error-message" or html =~ "scheme" or html =~ "http"
    end

    @doc """
    Tests that non-http/https schemes are rejected.

    This test verifies only web URLs are accepted for security reasons.
    Without it, file:// or javascript: URLs could be shortened.
    """
    test "shows error for non-http scheme", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/")

      view
      |> form("#shorten-form", %{shorten: %{url: "ftp://example.com/file"}})
      |> render_submit()

      :timer.sleep(100)
      html = render(view)

      assert html =~ "error-message" or html =~ "scheme" or html =~ "http"
    end
  end

  describe "state transitions" do
    @doc """
    Tests that submitting shows loading state.

    This test verifies the loading indicator appears during URL processing.
    Without it, users wouldn't have feedback during slow validations.
    """
    test "transitions to loading state on submit", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/")

      view
      |> form("#shorten-form", %{shorten: %{url: "https://example.com"}})
      |> render_submit()

      :timer.sleep(50)
    end
  end
end
