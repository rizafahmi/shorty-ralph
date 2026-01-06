defmodule ShortyWeb.RedirectControllerLoggingTest do
  @moduledoc """
  Tests for logging behavior in the RedirectController.

  These tests verify that redirect attempts (both successful and 404)
  are logged appropriately for monitoring and debugging purposes.
  """
  use ShortyWeb.ConnCase, async: false

  import ExUnit.CaptureLog

  alias Shorty.Urls

  describe "redirect logging" do
    @doc """
    Verifies that successful redirects are logged with the slug,
    URL ID, and client IP. This is essential for traffic monitoring.
    """
    @tag :logging
    test "logs successful redirects", %{conn: conn} do
      {:ok, url} = Urls.create_short_url("https://example.com/redirect-log-test")

      log =
        capture_log(fn ->
          conn = get(conn, ~p"/#{url.short_slug}")
          assert redirected_to(conn) == url.long_url
        end)

      assert log =~ "Redirect:"
      assert log =~ "slug=#{url.short_slug}"
      assert log =~ "url_id=#{url.id}"
      assert log =~ "ip="
    end

    @doc """
    Verifies that 404 errors are logged with the attempted slug
    and client IP. This helps identify potential abuse or broken links.
    """
    @tag :logging
    test "logs 404 redirects for non-existent slugs", %{conn: conn} do
      non_existent_slug = "notfound"

      log =
        capture_log(fn ->
          conn = get(conn, ~p"/#{non_existent_slug}")
          assert conn.status == 404
        end)

      assert log =~ "Redirect 404:"
      assert log =~ "slug=#{non_existent_slug}"
      assert log =~ "ip="
    end
  end
end
