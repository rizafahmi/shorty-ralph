defmodule Shorty.UrlManagerTest do
  use Shorty.DataCase, async: true

  alias Shorty.UrlManager
  alias Shorty.Url
  alias Shorty.Analytic
  alias Shorty.Repo

  @long_url "https://www.example.com/very/long/url"
  @short_slug "exmpl"
  @long_url_2 "https://www.another.com/path"
  @short_slug_2 "anothr"

  @doc """
  Test that `create_url` successfully creates a URL and its associated analytic entry.
  This test is important to ensure the foundational functionality of URL creation and
  its corresponding analytics tracking is working correctly from the start.
  If this test didn't exist, we might introduce bugs where URLs are created but analytics
  are not, or vice versa, leading to data inconsistencies.
  """
  test "create_url successfully creates a URL and an associated analytic entry" do
    assert {:ok, %Url{id: url_id, long_url: @long_url, short_slug: @short_slug}} =
             UrlManager.create_url(@long_url, @short_slug)

    assert %Url{id: ^url_id} = Repo.get_by!(Url, short_slug: @short_slug)
    assert %Analytic{url_id: ^url_id, click_count: 0} = Repo.get_by!(Analytic, url_id: url_id)
  end

  @doc """
  Test that `create_url` handles duplicate `long_url` gracefully.
  This test ensures the system enforces the canonicalization requirement, meaning the
  same long URL always results in the same short URL, and prevents duplicate entries
  in the database for the same long URL. Without this, we could have multiple short
  links pointing to the same long URL, violating a core project requirement.
  """
  test "create_url handles duplicate long_url" do
    {:ok, _url} = UrlManager.create_url(@long_url, @short_slug)
    assert {:error, %Ecto.Changeset{}} = UrlManager.create_url(@long_url, "new_slug")
  end

  @doc """
  Test that `create_url` handles duplicate `short_slug` gracefully.
  This test is crucial for ensuring the uniqueness of short slugs, which is fundamental
  for correct redirection. If this test didn't exist, multiple long URLs could
  potentially be assigned the same short slug, leading to unpredictable redirect behavior.
  """
  test "create_url handles duplicate short_slug" do
    {:ok, _url} = UrlManager.create_url(@long_url, @short_slug)
    assert {:error, %Ecto.Changeset{}} = UrlManager.create_url(@long_url_2, @short_slug)
  end

  @doc """
  Test that `get_url_by_short_slug` successfully fetches an existing URL and its analytic data.
  This test validates the retrieval mechanism for short URLs, which is essential for the
  redirection process and displaying analytics. A failure here would mean short URLs
  cannot be resolved, breaking the core functionality of the shortener.
  """
  test "get_url_by_short_slug successfully fetches an existing URL and its analytic data" do
    {:ok, %Url{id: url_id}} = UrlManager.create_url(@long_url, @short_slug)

    assert {:ok,
            %Url{
              id: ^url_id,
              long_url: @long_url,
              short_slug: @short_slug,
              analytic: %Analytic{click_count: 0}
            }} =
             UrlManager.get_url_by_short_slug(@short_slug)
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
    {:ok, %Url{id: url_id}} = UrlManager.create_url(@long_url, @short_slug)
    initial_analytic = Repo.get_by!(Analytic, url_id: url_id)
    assert initial_analytic.click_count == 0

    # First increment
    Process.sleep(10)
    {:ok, _analytic_after_first_increment} = UrlManager.increment_click_count(url_id)
    analytic_after_first_increment = Repo.get_by!(Analytic, url_id: url_id)
    assert analytic_after_first_increment.click_count == 1
    assert analytic_after_first_increment.last_clicked_at != nil
    assert analytic_after_first_increment.last_clicked_at != initial_analytic.last_clicked_at

    # Second increment
    Process.sleep(10)
    {:ok, _analytic_after_second_increment} = UrlManager.increment_click_count(url_id)
    analytic_after_second_increment = Repo.get_by!(Analytic, url_id: url_id)
    assert analytic_after_second_increment.click_count == 2
    assert analytic_after_second_increment.last_clicked_at != nil

    assert analytic_after_second_increment.last_clicked_at !=
             analytic_after_first_increment.last_clicked_at
  end

  @doc """
  Test that `increment_click_count` handles the case where an analytic entry might not exist.
  While `create_url` is designed to always create an analytic entry, this test acts as a
  defensive measure to ensure robustness in unexpected scenarios or during future refactoring.
  If an analytic entry is missing for some reason, the system should still be able to create
  and increment it without crashing.
  """
  test "increment_click_count handles missing analytic entry by creating it" do
    # Create URL directly without manager to simulate missing analytic
    url =
      %Url{long_url: @long_url_2, short_slug: @short_slug_2}
      |> Url.changeset(%{})
      |> Repo.insert!()

    url_id = url.id

    # Ensure no analytic exists initially
    assert Repo.get_by(Analytic, url_id: url.id) == nil

    assert {:ok, %Analytic{url_id: ^url_id, click_count: 1, last_clicked_at: _last_clicked_at}} =
             UrlManager.increment_click_count(url_id)

    assert %Analytic{url_id: ^url_id, click_count: 1} = Repo.get_by!(Analytic, url_id: url_id)
  end
end
