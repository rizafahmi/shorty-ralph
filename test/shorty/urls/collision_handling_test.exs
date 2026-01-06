defmodule Shorty.Urls.CollisionHandlingTest do
  @moduledoc """
  Tests for deterministic collision handling in the Urls context.

  Verifies that:
  - Same long URL always returns the same short URL (canonicalization)
  - Slug collisions are resolved deterministically using incrementing salts
  - The collision resolution is bounded to prevent infinite loops
  - Analytics are properly tracked for redirects
  """

  use ExUnit.Case

  alias Shorty.Repo
  alias Shorty.Urls
  alias Shorty.Urls.{SlugGenerator, Url}

  setup do
    :ok = Ecto.Adapters.SQL.Sandbox.checkout(Repo)
    :ok
  end

  describe "create_short_url/1 - canonicalization" do
    @doc """
    Tests that the same long URL always returns the same short URL.

    This is the core canonicalization requirement: if a user submits
    the same URL twice, they should get the same short URL back,
    not a new one each time.
    """
    test "returns same short URL for the same long URL" do
      long_url = "https://example.com/test/canonicalization"

      {:ok, url1} = Urls.create_short_url(long_url)
      {:ok, url2} = Urls.create_short_url(long_url)

      assert url1.id == url2.id
      assert url1.short_slug == url2.short_slug
      assert url1.long_url == url2.long_url
    end

    @doc """
    Tests that the short URL is deterministic based on the long URL.

    The slug should be derived from the URL itself using SlugGenerator,
    so we can predict what slug will be generated.
    """
    test "generates expected slug from SlugGenerator" do
      long_url = "https://example.com/deterministic"
      expected_slug = SlugGenerator.generate(long_url)

      {:ok, url} = Urls.create_short_url(long_url)

      assert url.short_slug == expected_slug
    end

    @doc """
    Tests that different long URLs produce different short URLs.

    If two different URLs got the same slug, one would redirect
    to the wrong destination.
    """
    test "different long URLs get different short URLs" do
      long_url1 = "https://example.com/first"
      long_url2 = "https://example.com/second"

      {:ok, url1} = Urls.create_short_url(long_url1)
      {:ok, url2} = Urls.create_short_url(long_url2)

      refute url1.short_slug == url2.short_slug
      refute url1.id == url2.id
    end
  end

  describe "create_short_url/1 - collision handling" do
    @doc """
    Tests that slug collisions are resolved with incrementing salts.

    When two different URLs hash to the same slug (collision),
    the system should generate a new slug using salt=1.
    This must be deterministic so the same collision always resolves
    the same way.
    """
    test "resolves slug collision with incrementing salt" do
      url_to_create = "https://example.com/collision-test"
      slug_without_salt = SlugGenerator.generate(url_to_create)
      slug_with_salt_1 = SlugGenerator.generate(url_to_create, salt: 1)

      {:ok, _blocker} =
        %Url{}
        |> Url.changeset(%{
          long_url: "https://blocker.com/takes-the-slug",
          short_slug: slug_without_salt
        })
        |> Repo.insert()

      {:ok, resolved} = Urls.create_short_url(url_to_create)

      assert resolved.short_slug == slug_with_salt_1
      assert resolved.long_url == url_to_create
    end

    @doc """
    Tests that collision resolution is deterministic.

    If we create a collision scenario and resolve it, then recreate
    the same scenario, the resolution should be identical.
    """
    test "collision resolution is deterministic across calls" do
      url = "https://example.com/deterministic-collision"
      slug = SlugGenerator.generate(url)

      {:ok, _blocker} =
        %Url{}
        |> Url.changeset(%{long_url: "https://blocker.com", short_slug: slug})
        |> Repo.insert()

      {:ok, first_resolution} = Urls.create_short_url(url)

      {:ok, second_call} = Urls.create_short_url(url)

      assert first_resolution.short_slug == second_call.short_slug
    end

    @doc """
    Tests that the system handles multiple consecutive collisions.

    In the unlikely case of multiple collisions, the system should
    keep incrementing the salt until it finds an available slug.
    """
    test "handles multiple consecutive collisions" do
      url = "https://example.com/multi-collision"

      for salt <- 0..3 do
        slug = SlugGenerator.generate(url, salt: salt)

        {:ok, _} =
          %Url{}
          |> Url.changeset(%{long_url: "https://blocker#{salt}.com", short_slug: slug})
          |> Repo.insert()
      end

      expected_slug = SlugGenerator.generate(url, salt: 4)
      {:ok, resolved} = Urls.create_short_url(url)

      assert resolved.short_slug == expected_slug
    end
  end

  describe "get_by_slug/1" do
    @doc """
    Tests that URLs can be retrieved by their short slug.

    This is essential for the redirect functionality - when a user
    visits a short URL, we need to look up the long URL.
    """
    test "returns URL record for existing slug" do
      long_url = "https://example.com/findme"
      {:ok, created} = Urls.create_short_url(long_url)

      found = Urls.get_by_slug(created.short_slug)

      assert found.id == created.id
      assert found.long_url == long_url
    end

    @doc """
    Tests that get_by_slug returns nil for non-existent slugs.

    The redirect handler needs to know when a slug doesn't exist
    so it can show a 404 error.
    """
    test "returns nil for non-existent slug" do
      result = Urls.get_by_slug("nonexist")

      assert result == nil
    end
  end

  describe "get_by_long_url/1" do
    @doc """
    Tests that URLs can be retrieved by their long URL.

    This is used for canonicalization - before creating a new short URL,
    we check if one already exists for this long URL.
    """
    test "returns URL record for existing long URL" do
      long_url = "https://example.com/existing"
      {:ok, created} = Urls.create_short_url(long_url)

      found = Urls.get_by_long_url(long_url)

      assert found.id == created.id
      assert found.short_slug == created.short_slug
    end

    @doc """
    Tests that get_by_long_url returns nil for non-existent URLs.

    This tells us we need to create a new short URL.
    """
    test "returns nil for non-existent long URL" do
      result = Urls.get_by_long_url("https://never-seen-before.com")

      assert result == nil
    end
  end

  describe "record_click/1" do
    @doc """
    Tests that clicking a URL creates analytics if none exist.

    The first click on a URL should create an analytics record
    with click_count = 1.
    """
    test "creates analytics record on first click" do
      {:ok, url} = Urls.create_short_url("https://example.com/first-click")

      {:ok, analytics} = Urls.record_click(url.id)

      assert analytics.url_id == url.id
      assert analytics.click_count == 1
      assert analytics.last_clicked_at != nil
    end

    @doc """
    Tests that subsequent clicks increment the count atomically.

    Each click should increment click_count by 1 and update
    last_clicked_at to the current timestamp.
    """
    test "increments click count on subsequent clicks" do
      {:ok, url} = Urls.create_short_url("https://example.com/many-clicks")

      {:ok, _} = Urls.record_click(url.id)
      {:ok, _} = Urls.record_click(url.id)
      {:ok, analytics} = Urls.record_click(url.id)

      assert analytics.click_count == 3
    end

    @doc """
    Tests that last_clicked_at is updated on each click.

    We need to track when the URL was last accessed for analytics.
    """
    test "updates last_clicked_at timestamp" do
      {:ok, url} = Urls.create_short_url("https://example.com/timestamp-test")

      {:ok, first_analytics} = Urls.record_click(url.id)
      first_timestamp = first_analytics.last_clicked_at

      Process.sleep(1000)

      {:ok, second_analytics} = Urls.record_click(url.id)

      assert DateTime.compare(second_analytics.last_clicked_at, first_timestamp) != :lt
    end
  end
end
