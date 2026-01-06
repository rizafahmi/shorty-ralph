defmodule ShortyWeb.Api.UrlControllerTest do
  @moduledoc """
  Tests for the JSON API endpoint GET /api/urls/:slug.

  These tests verify the programmatic API for retrieving URL information,
  which enables external tools and automation to query shortened URLs
  and their analytics without following redirects.
  """

  use ShortyWeb.ConnCase

  alias Shorty.Repo
  alias Shorty.Urls
  alias Shorty.Urls.{Analytics, Url}

  describe "GET /api/urls/:slug" do
    @doc """
    Tests that a valid slug returns JSON with URL data and analytics.

    This is the primary happy path for the API. External tools need
    to be able to fetch URL metadata programmatically. Without this
    working correctly, integrations and automation would fail.
    """
    test "returns URL data with analytics when slug exists", %{conn: conn} do
      long_url = "https://example.com/api-test-url"
      slug = "apitest1"

      {:ok, url} =
        %Url{}
        |> Url.changeset(%{long_url: long_url, short_slug: slug})
        |> Repo.insert()

      {:ok, _analytics} =
        %Analytics{}
        |> Analytics.changeset(%{
          url_id: url.id,
          click_count: 42,
          last_clicked_at: ~U[2026-01-06 12:30:00Z]
        })
        |> Repo.insert()

      conn = get(conn, ~p"/api/urls/#{slug}")

      assert json_response(conn, 200) == %{
               "data" => %{
                 "short_slug" => slug,
                 "long_url" => long_url,
                 "created_at" => DateTime.to_iso8601(url.inserted_at),
                 "analytics" => %{
                   "click_count" => 42,
                   "last_clicked_at" => "2026-01-06T12:30:00Z"
                 }
               }
             }
    end

    @doc """
    Tests that a URL without analytics returns zero click count.

    When a URL is created but never clicked, it has no analytics record.
    The API should return default values (click_count: 0, last_clicked_at: nil)
    rather than failing or returning incomplete data.
    """
    test "returns zero analytics for URL with no clicks", %{conn: conn} do
      long_url = "https://example.com/never-clicked"
      slug = "noclicks"

      {:ok, _url} =
        %Url{}
        |> Url.changeset(%{long_url: long_url, short_slug: slug})
        |> Repo.insert()

      conn = get(conn, ~p"/api/urls/#{slug}")

      response = json_response(conn, 200)
      assert response["data"]["short_slug"] == slug
      assert response["data"]["long_url"] == long_url
      assert response["data"]["analytics"]["click_count"] == 0
      assert response["data"]["analytics"]["last_clicked_at"] == nil
    end

    @doc """
    Tests that non-existent slugs return 404 with proper JSON error.

    External tools need clear error responses to handle missing URLs
    gracefully. Without this, clients would have to handle ambiguous
    responses or unexpected status codes.
    """
    test "returns 404 JSON error when slug does not exist", %{conn: conn} do
      conn = get(conn, ~p"/api/urls/nonexistent-api-slug")

      assert json_response(conn, 404) == %{
               "errors" => %{
                 "detail" => "Not Found"
               }
             }
    end

    @doc """
    Tests that the API returns the correct created_at timestamp.

    The created_at field is important for auditing and understanding
    when a URL was originally shortened. Without this, users can't
    determine the age of a short link.
    """
    test "returns correct created_at timestamp", %{conn: conn} do
      long_url = "https://example.com/timestamp-check"
      slug = "tscheck"

      {:ok, url} =
        %Url{}
        |> Url.changeset(%{long_url: long_url, short_slug: slug})
        |> Repo.insert()

      conn = get(conn, ~p"/api/urls/#{slug}")

      response = json_response(conn, 200)
      assert response["data"]["created_at"] == DateTime.to_iso8601(url.inserted_at)
    end

    @doc """
    Tests that the API does not increment click count.

    Unlike the redirect endpoint, the API should NOT count as a click.
    This ensures analytics reflect actual user visits, not API queries
    from monitoring systems or automation tools.
    """
    test "does not increment click count when queried", %{conn: conn} do
      long_url = "https://example.com/no-click-increment"
      slug = "noinc"

      {:ok, url} =
        %Url{}
        |> Url.changeset(%{long_url: long_url, short_slug: slug})
        |> Repo.insert()

      {:ok, _analytics} =
        %Analytics{}
        |> Analytics.changeset(%{url_id: url.id, click_count: 5})
        |> Repo.insert()

      get(conn, ~p"/api/urls/#{slug}")
      get(conn, ~p"/api/urls/#{slug}")
      get(conn, ~p"/api/urls/#{slug}")

      analytics = Urls.get_analytics(url.id)
      assert analytics.click_count == 5
    end

    @doc """
    Tests that the API endpoint uses correct content-type header.

    JSON APIs must return the correct Content-Type header for clients
    to properly parse the response. Without this, some HTTP clients
    may fail to deserialize the response correctly.
    """
    test "returns application/json content type", %{conn: conn} do
      long_url = "https://example.com/content-type-test"
      slug = "ctype"

      {:ok, _url} =
        %Url{}
        |> Url.changeset(%{long_url: long_url, short_slug: slug})
        |> Repo.insert()

      conn = get(conn, ~p"/api/urls/#{slug}")

      assert get_resp_header(conn, "content-type") |> List.first() =~ "application/json"
    end
  end
end
