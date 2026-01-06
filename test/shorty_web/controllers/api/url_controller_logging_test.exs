defmodule ShortyWeb.Api.UrlControllerLoggingTest do
  @moduledoc """
  Tests for logging behavior in the API UrlController.

  These tests verify that API requests (both successful and 404)
  are logged appropriately for monitoring and debugging purposes.
  The API uses debug-level logging since it's less critical than
  redirect tracking.
  """
  use ShortyWeb.ConnCase, async: false

  import ExUnit.CaptureLog

  require Logger

  alias Shorty.Repo
  alias Shorty.Urls.Url

  describe "API logging" do
    @doc """
    Verifies that successful API requests are logged with the slug,
    URL ID, and client IP. This helps track API usage patterns and
    enables debugging of integration issues.
    """
    @tag :logging
    test "logs successful API requests", %{conn: conn} do
      slug = "apilog1"

      {:ok, url} =
        %Url{}
        |> Url.changeset(%{long_url: "https://example.com/api-log-test", short_slug: slug})
        |> Repo.insert()

      original_level = Logger.level()
      Logger.configure(level: :debug)

      log =
        capture_log([level: :debug], fn ->
          conn = get(conn, ~p"/api/urls/#{slug}")
          assert json_response(conn, 200)
        end)

      Logger.configure(level: original_level)

      assert log =~ "API request:"
      assert log =~ "slug=#{slug}"
      assert log =~ "url_id=#{url.id}"
      assert log =~ "ip="
    end

    @doc """
    Verifies that 404 API responses are logged with the attempted slug
    and client IP. This helps identify potential issues with integrations
    requesting non-existent URLs.
    """
    @tag :logging
    test "logs 404 API requests for non-existent slugs", %{conn: conn} do
      non_existent_slug = "apinofound"

      original_level = Logger.level()
      Logger.configure(level: :debug)

      log =
        capture_log([level: :debug], fn ->
          conn = get(conn, ~p"/api/urls/#{non_existent_slug}")
          assert json_response(conn, 404)
        end)

      Logger.configure(level: original_level)

      assert log =~ "API 404:"
      assert log =~ "slug=#{non_existent_slug}"
      assert log =~ "ip="
    end
  end
end
