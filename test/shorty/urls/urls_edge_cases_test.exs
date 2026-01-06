defmodule Shorty.Urls.EdgeCasesTest do
  @moduledoc """
  Tests for edge cases and error handling in the Urls context.

  These tests cover scenarios that are unlikely in normal operation
  but important for robustness:
  - Maximum collision attempts exceeded
  - Race conditions in URL creation
  - Unexpected changeset errors
  """

  use ExUnit.Case

  alias Shorty.Repo
  alias Shorty.Urls
  alias Shorty.Urls.{SlugGenerator, Url}

  setup do
    :ok = Ecto.Adapters.SQL.Sandbox.checkout(Repo)
    :ok
  end

  describe "max collisions handling" do
    @doc """
    Tests that after maximum collision attempts, the system returns an error.

    This prevents infinite loops when (hypothetically) all possible slugs
    for a URL are taken. In practice this is extremely unlikely with 62^8
    possible slugs, but we need bounded behavior.
    """
    test "returns error when max collisions exceeded" do
      url_to_create = "https://example.com/max-collisions-test"

      # Block all slugs from salt 0 to 9 (10 total = max_collision_attempts)
      for salt <- 0..9 do
        slug = SlugGenerator.generate(url_to_create, salt: salt)

        {:ok, _} =
          %Url{}
          |> Url.changeset(%{long_url: "https://blocker#{salt}.example.com/", short_slug: slug})
          |> Repo.insert()
      end

      # Now try to create the URL - should fail with max_collisions_exceeded
      result = Urls.create_short_url(url_to_create)

      assert result == {:error, :max_collisions_exceeded}
    end
  end

  describe "race condition handling" do
    @doc """
    Tests that concurrent creation of the same URL returns the existing record.

    When two requests try to create the same URL simultaneously, one will
    succeed and one will hit a unique constraint violation. The second
    request should return the existing record, not an error.
    """
    test "handles concurrent creation of same long URL" do
      long_url = "https://example.com/concurrent-#{System.unique_integer([:positive])}"

      # Simulate a race condition by creating the URL twice rapidly
      # In real scenarios, this would be truly concurrent
      task1 = Task.async(fn -> Urls.create_short_url(long_url) end)
      task2 = Task.async(fn -> Urls.create_short_url(long_url) end)

      {:ok, url1} = Task.await(task1)
      {:ok, url2} = Task.await(task2)

      # Both should succeed and return the same record
      assert url1.id == url2.id
      assert url1.short_slug == url2.short_slug
    end

    @doc """
    Tests that the long_url constraint error handler fetches the existing record.

    When a long_url unique constraint violation occurs, the system should
    look up and return the existing record rather than failing.
    """
    test "recovers from long_url constraint violation" do
      long_url = "https://example.com/constraint-recovery"

      # Create the URL first
      {:ok, original} = Urls.create_short_url(long_url)

      # Try to create it again (simulates constraint violation recovery)
      {:ok, recovered} = Urls.create_short_url(long_url)

      assert recovered.id == original.id
    end
  end

  describe "get_analytics edge cases" do
    @doc """
    Tests that get_analytics returns nil for URLs without analytics.

    Not all URLs have been clicked, so their analytics record won't exist.
    """
    test "returns nil for URL with no analytics" do
      {:ok, url} = Urls.create_short_url("https://example.com/no-clicks")

      analytics = Urls.get_analytics(url.id)

      assert analytics == nil
    end

    @doc """
    Tests that get_analytics returns nil for non-existent URL IDs.

    Handles the case where someone tries to get analytics for an ID
    that doesn't exist in the database.
    """
    test "returns nil for non-existent URL ID" do
      analytics = Urls.get_analytics(999_999_999)

      assert analytics == nil
    end
  end

  describe "record_click edge cases" do
    @doc """
    Tests that record_click handles rapid consecutive clicks.

    Multiple clicks in quick succession should all be recorded correctly
    without race conditions causing missed counts.
    """
    test "handles rapid consecutive clicks" do
      {:ok, url} = Urls.create_short_url("https://example.com/rapid-clicks")

      # Record 10 clicks rapidly
      results =
        for _i <- 1..10 do
          Urls.record_click(url.id)
        end

      # All should succeed
      assert Enum.all?(results, fn {status, _} -> status == :ok end)

      # Final count should be 10
      {:ok, final_analytics} = List.last(results)
      assert final_analytics.click_count == 10
    end
  end

  describe "changeset error handling" do
    @doc """
    Tests that URL creation with invalid data returns changeset error.

    Missing required fields should result in a changeset error,
    not a crash or unexpected behavior.
    """
    test "returns changeset error for invalid URL data" do
      # Try to insert a URL directly with missing fields
      result =
        %Url{}
        |> Url.changeset(%{})
        |> Repo.insert()

      assert {:error, changeset} = result
      assert changeset.valid? == false
      assert Keyword.has_key?(changeset.errors, :long_url)
      assert Keyword.has_key?(changeset.errors, :short_slug)
    end
  end
end
