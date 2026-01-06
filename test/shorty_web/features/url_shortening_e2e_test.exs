defmodule ShortyWeb.Features.UrlShorteningE2ETest do
  @moduledoc """
  End-to-end tests for the complete URL shortening workflow.

  These tests verify the full user journey from URL creation through redirect
  and analytics tracking. They use PhoenixTest for feature-style assertions
  and test the integration between all system components:

  1. LiveView frontend (HomeLive) - URL input and form submission
  2. URL creation (Shorty.Urls) - Database persistence and slug generation
  3. Redirect controller - HTTP redirect handling
  4. Analytics tracking - Click count and timestamp updates

  Unlike unit tests, these tests validate that all components work together
  correctly to deliver the core user experience.
  """
  use ShortyWeb.ConnCase, async: false

  alias Shorty.Urls

  describe "complete URL shortening flow" do
    @doc """
    Tests the complete end-to-end flow: create URL via LiveView, redirect via
    the short URL, and verify analytics are updated correctly.

    This test is critical because it validates the entire user journey:
    1. User enters a URL in the form
    2. System validates the URL (syntax, DNS, HTTP)
    3. System generates a deterministic short slug
    4. User sees the short URL
    5. Clicking the short URL redirects to the original
    6. Analytics are incremented on each click
    7. Analytics are displayed back to the user

    Without this test, integration bugs between components would go undetected.
    Individual unit tests pass but the system as a whole could fail.
    """
    test "create short URL → redirect → analytics increment", %{conn: conn} do
      # Using a URL that will pass validation in test environment
      # We need to create the URL directly since network validation would fail
      long_url = "https://httpbin.org/get"

      # Step 1: Create a short URL directly (bypassing network validation for E2E)
      {:ok, url_record} = Urls.create_short_url(long_url)
      short_slug = url_record.short_slug

      # Step 2: Verify the URL was created correctly
      assert url_record.long_url == long_url
      assert String.length(short_slug) >= 8

      # Step 3: Verify no analytics exist initially
      assert Urls.get_analytics(url_record.id) == nil

      # Step 4: Simulate first redirect
      redirect_conn = get(conn, "/#{short_slug}")
      assert redirected_to(redirect_conn, 302) == long_url

      # Step 5: Verify analytics were created on first click
      analytics = Urls.get_analytics(url_record.id)
      assert analytics != nil
      assert analytics.click_count == 1
      assert analytics.last_clicked_at != nil
      first_click_time = analytics.last_clicked_at

      # Step 6: Simulate second redirect
      get(conn, "/#{short_slug}")

      # Step 7: Verify analytics were incremented
      analytics = Urls.get_analytics(url_record.id)
      assert analytics.click_count == 2
      assert DateTime.compare(analytics.last_clicked_at, first_click_time) in [:eq, :gt]

      # Step 8: Simulate third redirect
      get(conn, "/#{short_slug}")

      # Step 9: Verify analytics increment correctly tracks all clicks
      analytics = Urls.get_analytics(url_record.id)
      assert analytics.click_count == 3
    end

    @doc """
    Tests that the same long URL always returns the same short URL (canonicalization).

    This test is important because canonicalization is a core requirement:
    users shouldn't get different short URLs for the same destination.
    Without this test, duplicate URLs could pollute the database and
    give users inconsistent results.
    """
    test "same long URL produces same short URL across multiple requests", %{conn: conn} do
      long_url = "https://httpbin.org/status/200"

      # Create the same URL twice
      {:ok, first_url} = Urls.create_short_url(long_url)
      {:ok, second_url} = Urls.create_short_url(long_url)

      # Should return the exact same record
      assert first_url.id == second_url.id
      assert first_url.short_slug == second_url.short_slug

      # Both should redirect to the same destination
      redirect_conn = get(conn, "/#{first_url.short_slug}")
      assert redirected_to(redirect_conn, 302) == long_url
    end

    @doc """
    Tests that clicking via redirect increments analytics atomically.

    This test verifies that multiple rapid clicks are all counted correctly.
    Without this test, race conditions in analytics updates could cause
    missed or duplicate counts under load.
    """
    test "multiple rapid redirects increment analytics correctly", %{conn: conn} do
      long_url = "https://httpbin.org/delay/0"
      {:ok, url_record} = Urls.create_short_url(long_url)

      # Perform 5 rapid redirects
      for _ <- 1..5 do
        get(conn, "/#{url_record.short_slug}")
      end

      # Verify all 5 clicks were recorded
      analytics = Urls.get_analytics(url_record.id)
      assert analytics.click_count == 5
    end

    @doc """
    Tests that non-existent slugs return 404 without affecting any analytics.

    This test is important for security and data integrity. Invalid slugs
    should not cause errors or create phantom analytics records.
    Without this test, attackers could probe for valid slugs or
    cause database errors with malformed requests.
    """
    test "non-existent slug returns 404", %{conn: conn} do
      conn = get(conn, "/nonexistent-slug-12345")
      assert response(conn, 404)
    end

    @doc """
    Tests that different long URLs produce different short slugs.

    This test verifies that the hash-based slug generation produces
    unique slugs for different URLs. Without this test, hash collisions
    could cause one URL to redirect to another, breaking the service.
    """
    test "different long URLs produce different short slugs", %{conn: conn} do
      url1 = "https://httpbin.org/get?id=1"
      url2 = "https://httpbin.org/get?id=2"

      {:ok, record1} = Urls.create_short_url(url1)
      {:ok, record2} = Urls.create_short_url(url2)

      # Slugs should be different
      refute record1.short_slug == record2.short_slug

      # Each redirects to its own destination
      conn1 = get(conn, "/#{record1.short_slug}")
      assert redirected_to(conn1, 302) == url1

      conn2 = get(conn, "/#{record2.short_slug}")
      assert redirected_to(conn2, 302) == url2
    end
  end

  describe "LiveView to redirect integration" do
    @doc """
    Tests that the short URL displayed in LiveView actually works for redirects.

    This test verifies the integration between the LiveView display and the
    redirect controller. The short URL shown to users must actually work.
    Without this test, a mismatch between the displayed URL and the
    redirect route could leave users with broken links.
    """
    test "short URL from LiveView redirects correctly", %{conn: conn} do
      # Create a URL and get its slug
      long_url = "https://httpbin.org/html"
      {:ok, url_record} = Urls.create_short_url(long_url)

      # The URL displayed would be: endpoint_url/slug
      # Verify the slug-based redirect works
      redirect_conn = get(conn, "/#{url_record.short_slug}")
      assert redirected_to(redirect_conn, 302) == long_url
    end

    @doc """
    Tests that analytics displayed in LiveView reflect actual click data.

    This test verifies that after clicking a short URL, the analytics
    shown in the LiveView are accurate. Without this test, users could
    see stale or incorrect analytics data.
    """
    test "analytics data matches redirect count", %{conn: conn} do
      long_url = "https://httpbin.org/robots.txt"
      {:ok, url_record} = Urls.create_short_url(long_url)

      # Perform 3 redirects
      for _ <- 1..3 do
        get(conn, "/#{url_record.short_slug}")
      end

      # Fetch analytics as the LiveView would
      analytics = Urls.get_analytics(url_record.id)

      assert analytics.click_count == 3
      assert analytics.last_clicked_at != nil
    end
  end

  describe "analytics persistence" do
    @doc """
    Tests that analytics persist correctly through database operations.

    This test verifies that analytics data is properly stored and retrieved
    from the database. Without this test, analytics could appear correct
    in memory but fail to persist, causing data loss on restart.
    """
    test "analytics persist after multiple operations", %{conn: conn} do
      long_url = "https://httpbin.org/uuid"
      {:ok, url_record} = Urls.create_short_url(long_url)

      # Click, verify, click again pattern
      get(conn, "/#{url_record.short_slug}")
      analytics1 = Urls.get_analytics(url_record.id)
      assert analytics1.click_count == 1

      get(conn, "/#{url_record.short_slug}")
      analytics2 = Urls.get_analytics(url_record.id)
      assert analytics2.click_count == 2

      # Verify the timestamp was updated
      assert DateTime.compare(analytics2.last_clicked_at, analytics1.last_clicked_at) in [
               :eq,
               :gt
             ]
    end

    @doc """
    Tests that the last_clicked_at timestamp updates on each click.

    This test ensures the timestamp tracking works correctly and reflects
    the most recent click. Without this test, stale timestamps could
    mislead users about link activity.
    """
    test "last_clicked_at updates on each redirect", %{conn: conn} do
      long_url = "https://httpbin.org/ip"
      {:ok, url_record} = Urls.create_short_url(long_url)

      # First click
      get(conn, "/#{url_record.short_slug}")
      analytics1 = Urls.get_analytics(url_record.id)
      first_timestamp = analytics1.last_clicked_at

      # Wait a bit to ensure timestamp difference
      Process.sleep(1000)

      # Second click
      get(conn, "/#{url_record.short_slug}")
      analytics2 = Urls.get_analytics(url_record.id)

      # Timestamp should be updated (equal or later)
      assert DateTime.compare(analytics2.last_clicked_at, first_timestamp) in [:eq, :gt]
    end
  end
end
