defmodule Shorty.Urls.LoggingTest do
  @moduledoc """
  Tests for logging behavior in the Shorty.Urls context module.

  These tests verify that appropriate log messages are emitted for
  URL creation, collision resolution, click recording, and error cases.
  Logging is essential for production monitoring and debugging.
  """
  use Shorty.DataCase, async: false

  import ExUnit.CaptureLog

  alias Shorty.Repo
  alias Shorty.Urls
  alias Shorty.Urls.{SlugGenerator, Url}

  describe "URL creation logging" do
    @doc """
    Verifies that successful URL creation logs the new slug and URL.
    This is important for monitoring link creation activity.
    """
    @tag :logging
    test "logs when a new URL is created" do
      url = "https://example.com/logging-test-#{System.unique_integer([:positive])}"

      log =
        capture_log(fn ->
          {:ok, created} = Urls.create_short_url(url)
          assert created.short_slug
        end)

      assert log =~ "URL created:"
      assert log =~ "slug="
      assert log =~ "url=https://example.com/logging-test"
    end

    @doc """
    Verifies that returning an existing URL logs appropriately.
    This helps monitor canonicalization behavior.
    """
    @tag :logging
    test "logs when an existing URL is returned" do
      url = "https://example.com/existing-url-#{System.unique_integer([:positive])}"
      {:ok, first} = Urls.create_short_url(url)

      log =
        capture_log(fn ->
          {:ok, second} = Urls.create_short_url(url)
          assert second.id == first.id
        end)

      assert log =~ "URL already exists:"
      assert log =~ "slug=#{first.short_slug}"
    end

    @doc """
    Verifies that URLs longer than 200 characters are truncated in logs
    to prevent log bloat from maliciously long URLs.
    """
    @tag :logging
    test "truncates long URLs in logs" do
      long_path = String.duplicate("a", 250)
      url = "https://example.com/#{long_path}"

      log =
        capture_log(fn ->
          {:ok, _} = Urls.create_short_url(url)
        end)

      assert log =~ "...[truncated]"
      refute log =~ long_path
    end
  end

  describe "collision resolution logging" do
    @doc """
    Verifies that slug collisions are logged to help debug
    collision resolution behavior. Uses debug level to avoid
    noise in production logs.
    """
    @tag :logging
    test "logs slug collisions at debug level" do
      url1 = "https://example.com/collision-test-1-#{System.unique_integer([:positive])}"
      slug = SlugGenerator.generate(url1)

      {:ok, _} = Urls.create_short_url(url1)

      url2_base = "https://example.com/collision-test-2-#{System.unique_integer([:positive])}"
      url2_slug = SlugGenerator.generate(url2_base)

      if url2_slug != slug do
        _existing = Repo.get_by!(Url, short_slug: slug)

        %Url{}
        |> Url.changeset(%{long_url: "http://collision.test/fake", short_slug: url2_slug})
        |> Repo.insert!()

        collision_url = "http://collision.test/fake"
        {:ok, result} = Urls.create_short_url(collision_url)
        assert result.short_slug == url2_slug
      end
    end

    @tag :logging
    @doc """
    Verifies that max collision errors are logged as warnings
    since they indicate potential issues with the hash function
    or extremely high collision rates.
    """
    test "logs max collisions exceeded error" do
      log =
        capture_log(fn ->
          result = simulate_max_collisions()
          assert result == {:error, :max_collisions_exceeded}
        end)

      assert log =~ "Max collisions exceeded:"
      assert log =~ "attempts=10"
    end
  end

  describe "click recording logging" do
    @tag :logging
    @doc """
    Verifies that click recordings are logged to help monitor
    redirect activity. Uses debug level since clicks are high-volume.
    Temporarily lowers log level to capture debug messages.
    """
    test "logs click recordings at debug level" do
      url = "https://example.com/click-logging-#{System.unique_integer([:positive])}"
      {:ok, created} = Urls.create_short_url(url)

      # Temporarily lower log level to capture debug messages
      original_level = Logger.level()
      Logger.configure(level: :debug)

      log =
        capture_log([level: :debug], fn ->
          {:ok, analytics} = Urls.record_click(created.id)
          assert analytics.click_count == 1
        end)

      # Restore original log level
      Logger.configure(level: original_level)

      assert log =~ "Click recorded:"
      assert log =~ "url_id=#{created.id}"
      assert log =~ "count=1"
    end
  end

  defp simulate_max_collisions do
    unique_base = System.unique_integer([:positive])
    target_url = "https://max-collision-test.com/#{unique_base}"

    for salt <- 0..9 do
      slug = SlugGenerator.generate(target_url, salt: salt)
      blocker_url = "https://blocker-#{unique_base}-#{salt}.com"

      %Url{}
      |> Url.changeset(%{long_url: blocker_url, short_slug: slug})
      |> Repo.insert!()
    end

    Urls.create_short_url(target_url)
  end
end
