defmodule ShortyWeb.RedirectControllerTest do
  @moduledoc """
  Tests for the redirect controller which handles GET /:slug requests.

  These tests verify the core redirect functionality of the URL shortener:
  - Successful redirects to the original long URL
  - 404 responses for non-existent slugs
  - Analytics tracking (click count increment, timestamp update)
  """

  use ShortyWeb.ConnCase

  alias Shorty.Repo
  alias Shorty.Urls
  alias Shorty.Urls.{Analytics, Url}

  describe "GET /:slug" do
    @doc """
    Tests that a valid short slug redirects to its original long URL.

    This is the primary happy path for the URL shortener. Without this
    working correctly, the entire service is non-functional. The test
    verifies both the HTTP status (302 Found) and the Location header
    pointing to the correct destination URL.
    """
    test "redirects to long URL when slug exists", %{conn: conn} do
      long_url = "https://example.com/some/long/path"
      slug = "testslug"

      {:ok, _url} =
        %Url{}
        |> Url.changeset(%{long_url: long_url, short_slug: slug})
        |> Repo.insert()

      conn = get(conn, ~p"/#{slug}")

      assert redirected_to(conn, 302) == long_url
    end

    @doc """
    Tests that non-existent slugs return a 404 Not Found response.

    This is critical for user experience and security. Users should
    receive clear feedback when a short URL doesn't exist rather than
    being redirected to an error page or receiving a cryptic response.
    Without this, broken links would behave unpredictably.
    """
    test "returns 404 when slug does not exist", %{conn: conn} do
      conn = get(conn, ~p"/nonexistent-slug")

      assert response(conn, 404)
    end

    @doc """
    Tests that clicking a short URL increments the click counter.

    Analytics tracking is a core feature of the URL shortener.
    This test verifies that each redirect properly increments the
    click count, which is essential for users to understand link
    performance. Without this, analytics would be broken.
    """
    test "increments click count on redirect", %{conn: conn} do
      long_url = "https://example.com/analytics-test"
      slug = "clicktest"

      {:ok, url} =
        %Url{}
        |> Url.changeset(%{long_url: long_url, short_slug: slug})
        |> Repo.insert()

      assert Urls.get_analytics(url.id) == nil

      get(conn, ~p"/#{slug}")

      analytics = Urls.get_analytics(url.id)
      assert analytics.click_count == 1

      get(conn, ~p"/#{slug}")

      analytics = Urls.get_analytics(url.id)
      assert analytics.click_count == 2
    end

    @doc """
    Tests that clicking a short URL updates the last_clicked_at timestamp.

    The last_clicked_at timestamp helps users understand when a link
    was last used. This test verifies the timestamp is set on each
    redirect. Without this, users couldn't tell if links are still
    being actively used.
    """
    test "updates last_clicked_at timestamp on redirect", %{conn: conn} do
      long_url = "https://example.com/timestamp-test"
      slug = "timetest"

      {:ok, url} =
        %Url{}
        |> Url.changeset(%{long_url: long_url, short_slug: slug})
        |> Repo.insert()

      before_click = DateTime.utc_now() |> DateTime.truncate(:second)

      get(conn, ~p"/#{slug}")

      analytics = Urls.get_analytics(url.id)
      assert analytics.last_clicked_at != nil
      assert DateTime.compare(analytics.last_clicked_at, before_click) in [:eq, :gt]
    end

    @doc """
    Tests that analytics are created on first click if they don't exist.

    When a URL is created, it doesn't have analytics yet. The first
    click should create the analytics record with click_count = 1.
    Without this, the first click would fail or not be recorded.
    """
    test "creates analytics record on first click", %{conn: conn} do
      long_url = "https://example.com/first-click"
      slug = "firstclick"

      {:ok, url} =
        %Url{}
        |> Url.changeset(%{long_url: long_url, short_slug: slug})
        |> Repo.insert()

      assert Repo.get_by(Analytics, url_id: url.id) == nil

      get(conn, ~p"/#{slug}")

      analytics = Repo.get_by(Analytics, url_id: url.id)
      assert analytics != nil
      assert analytics.click_count == 1
      assert analytics.last_clicked_at != nil
    end
  end
end
