defmodule Shorty.UrlManagerTest do
  use Shorty.DataCase, async: true

  alias Shorty.UrlManager
  alias Shorty.Url
  alias Shorty.Analytic
  alias Shorty.Repo

  @long_url "https://www.example.com/very/long/url"
  @another_long_url "https://www.example.com/another/very/long/url"

  @doc """
  Test that `find_or_create_url` successfully creates a URL and its associated analytic entry for a new URL.
  This test is important to ensure the foundational functionality of URL creation and
  its corresponding analytics tracking is working correctly from the start.
  If this test didn't exist, we might introduce bugs where URLs are created but analytics
  are not, or vice versa, leading to data inconsistencies.
  """
  test "find_or_create_url successfully creates a URL and an associated analytic entry for a new URL" do
    assert {:ok, %Url{id: url_id, long_url: @long_url, analytic: %Analytic{}}} =
             UrlManager.find_or_create_url(@long_url)

    refute url_id == nil
    assert %Analytic{url_id: ^url_id, click_count: 0} = Repo.get_by!(Analytic, url_id: url_id)
  end

  @doc """
  Test that `find_or_create_url` returns the same short URL for the same long URL when called multiple times.
  This test ensures the system enforces the canonicalization requirement, meaning the
  same long URL always results in the same short URL, and prevents duplicate entries
  in the database for the same long URL. Without this, we could have multiple short
  links pointing to the same long URL, violating a core project requirement.
  """
  test "find_or_create_url implements canonicalization for duplicate long_url" do
    {:ok, first_call_result} = UrlManager.find_or_create_url(@long_url)
    {:ok, second_call_result} = UrlManager.find_or_create_url(@long_url)

    assert first_call_result.id == second_call_result.id
    assert first_call_result.short_slug == second_call_result.short_slug

    urls = Repo.all(from u in Url, where: u.long_url == @long_url)
    assert length(urls) == 1
  end

  @doc """
  Test that `find_or_create_url` handles slug collisions by generating a new slug.
  This test is crucial for ensuring the uniqueness of short slugs even when two different
  long URLs produce the same initial hash. It verifies our collision resolution strategy.
  If this failed, a new URL creation could fail or overwrite an existing one,
  leading to incorrect redirects.
  """
  test "find_or_create_url handles slug collisions by generating a new slug" do
    # Manually generate a slug that we know will collide.
    colliding_slug = UrlManager.generate_short_slug(@long_url)

    # Manually insert a record with a *different* long_url but the *same* slug.
    # This simulates a hash collision.
    {:ok, _colliding_url} =
      Repo.insert(%Url{
        long_url: @another_long_url,
        short_slug: colliding_slug
      })

    # Now, when we try to create a URL for the original long_url, it should detect
    # the slug collision and generate a *new* slug.
    {:ok, result_url} = UrlManager.find_or_create_url(@long_url)

    # The new slug should be different from the one that collided.
    refute result_url.short_slug == colliding_slug
    assert result_url.long_url == @long_url
  end

  @doc """
  Test that `get_url_by_short_slug` successfully fetches an existing URL and its analytic data.
  This test validates the retrieval mechanism for short URLs, which is essential for the
  redirection process and displaying analytics. A failure here would mean short URLs
  cannot be resolved, breaking the core functionality of the shortener.
  """
  test "get_url_by_short_slug successfully fetches an existing URL" do
    {:ok, %Url{id: url_id, short_slug: short_slug}} = UrlManager.find_or_create_url(@long_url)

    assert {:ok,
            %Url{
              id: ^url_id,
              long_url: @long_url,
              short_slug: ^short_slug,
              analytic: %Analytic{click_count: 0}
            }} =
             UrlManager.get_url_by_short_slug(short_slug)
  end

  @doc """
  Test that `get_url_by_short_slug` returns `:error` for a non-existent `short_slug`.
  This test ensures that requests for invalid or non-existent short URLs are handled
  correctly by returning an error, preventing unexpected behavior or crashes.
  Without this, the system might try to redirect to a non-existent resource or fail
  in an uncontrolled manner.
  """
  test "get_url_by_short_slug returns :error for a non-existent short_slug" do
    assert :error = UrlManager.get_url_by_short_slug("nonexistent")
  end

  @doc """
  Test that `increment_click_count` successfully increments the `click_count` and updates `last_clicked_at`.
  This test verifies the analytics tracking mechanism, ensuring that every time a short URL
  is clicked, its click count is accurately updated and the last clicked timestamp is recorded.
  Accurate analytics are a core requirement, and a failure here would lead to unreliable data.
  """
  test "increment_click_count successfully increments the click_count and updates last_clicked_at" do
    {:ok, %Url{id: url_id}} = UrlManager.find_or_create_url(@long_url)
    initial_analytic = Repo.get_by!(Analytic, url_id: url_id)
    assert initial_analytic.click_count == 0
    assert initial_analytic.last_clicked_at == nil

    # First increment
    Process.sleep(100)
    {:ok, _analytic_after_first_increment} = UrlManager.increment_click_count(url_id)
    analytic_after_first_increment = Repo.get_by!(Analytic, url_id: url_id)
    assert analytic_after_first_increment.click_count == 1
    assert analytic_after_first_increment.last_clicked_at != nil

    # Second increment
    Process.sleep(100)
    {:ok, _analytic_after_second_increment} = UrlManager.increment_click_count(url_id)
    analytic_after_second_increment = Repo.get_by!(Analytic, url_id: url_id)
    assert analytic_after_second_increment.click_count == 2
    assert analytic_after_second_increment.last_clicked_at != nil

    assert NaiveDateTime.compare(
             analytic_after_second_increment.last_clicked_at,
             analytic_after_first_increment.last_clicked_at
           ) != :lt
  end

  @doc """
  Tests that generate_short_slug produces a deterministic slug for a given URL without salt.
  This test is important to ensure that the canonicalization requirement is met:
  the same long URL must always map to the same short slug. If this test failed,
  it would mean our shortener would create multiple short links for the same
  destination, which is against the core requirements.
  """
  test "generate_short_slug produces a deterministic slug" do
    url1 = "https://www.google.com"
    url2 = "https://www.google.com"
    url3 = "https://www.elixir-lang.org"

    slug1 = UrlManager.generate_short_slug(url1)
    slug2 = UrlManager.generate_short_slug(url2)
    slug3 = UrlManager.generate_short_slug(url3)

    assert slug1 == slug2
    refute slug1 == slug3
  end

  @doc """
  Tests that generate_short_slug with a salt produces a different slug.
  This is critical for our collision resolution strategy. When a slug collision
  is detected, we rely on re-generating the slug with a salt to produce a new,
  unique slug. If this failed, we would be unable to resolve collisions.
  """
  test "generate_short_slug with salt produces a different slug" do
    url = "https://www.google.com"
    slug1 = UrlManager.generate_short_slug(url, salt: 0)
    slug2 = UrlManager.generate_short_slug(url, salt: 1)
    slug3 = UrlManager.generate_short_slug(url, salt: 2)
    # Should be same as salt: 0
    slug4 = UrlManager.generate_short_slug(url)

    assert slug1 == slug4
    refute slug1 == slug2
    refute slug1 == slug3
    refute slug2 == slug3
  end

  @doc """
  Tests that generate_short_slug produces a slug with a length between 8 and 10 characters.
  This test ensures that the generated slugs adhere to the specified length constraints,
  which is important for readability and consistency of the short URLs. If this test
  failed, slugs might be too long or too short, impacting user experience or
  violating design specifications.
  """
  test "generate_short_slug produces a slug of length between 8 and 10" do
    long_urls = [
      "https://www.example.com",
      "http://short.url",
      "https://very.very.long.domain.name/with/a/very/long/path/and/query/parameters?param1=value1&param2=value2&param3=value3"
    ]

    for url <- long_urls do
      slug = UrlManager.generate_short_slug(url)
      assert String.length(slug) >= 8
      assert String.length(slug) <= 10
    end
  end

  @doc """
  Tests that generate_short_slug produces different slugs for different URLs.
  This test verifies that the hashing and encoding process is sufficiently robust
  to generate distinct slugs for distinct input URLs, minimizing the chance of
  collisions for different long URLs (though true collision handling is a separate step).
  A failure here would indicate a weakness in the slug generation algorithm,
  potentially leading to unintentional overwrites or incorrect redirects.
  """
  test "generate_short_slug produces different slugs for different URLs" do
    slug1 = UrlManager.generate_short_slug("https://www.google.com")
    slug2 = UrlManager.generate_short_slug("https://www.bing.com")
    slug3 = UrlManager.generate_short_slug("https://www.duckduckgo.com")

    refute slug1 == slug2
    refute slug1 == slug3
    refute slug2 == slug3
  end

  @doc """
  Test that `increment_click_count` handles the case where an analytic entry might not exist.
  While `find_or_create_url` is designed to always create an analytic entry, this test acts as a
  defensive measure to ensure robustness in unexpected scenarios or during future refactoring.
  If an analytic entry is missing for some reason, the system should still be able to create
  and increment it without crashing.
  """
  test "increment_click_count handles missing analytic entry by creating it" do
    # Create URL directly without manager to simulate missing analytic
    {:ok, url} =
      %Url{}
      |> Url.changeset(%{long_url: "https://a.new.url", short_slug: "anewslug"})
      |> Repo.insert()

    url_id = url.id

    # Ensure no analytic exists initially
    assert Repo.get_by(Analytic, url_id: url.id) == nil

    assert {:ok, %Analytic{url_id: ^url_id, click_count: 1, last_clicked_at: _last_clicked_at}} =
             UrlManager.increment_click_count(url_id)

    assert %Analytic{url_id: ^url_id, click_count: 1} = Repo.get_by!(Analytic, url_id: url_id)
  end
end
