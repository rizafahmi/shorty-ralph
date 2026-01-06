defmodule Shorty.UrlsTest do
  @moduledoc """
  Tests for URL schema and database operations.

  These tests verify:
  - URL schema can be created and stored with proper constraints
  - Long URL uniqueness is enforced (canonicalization)
  - Short slug uniqueness is enforced
  - Analytics records can be created and queried
  """

  use ExUnit.Case

  alias Shorty.Repo
  alias Shorty.Urls.Url
  alias Shorty.Urls.Analytics

  setup do
    :ok = Ecto.Adapters.SQL.Sandbox.checkout(Repo)
    :ok
  end

  describe "Url schema" do
    test "creates a URL with all required fields" do
      attrs = %{
        long_url: "https://example.com/very/long/url",
        short_slug: "abc123de"
      }

      {:ok, created_url} =
        %Url{}
        |> Url.changeset(attrs)
        |> Repo.insert()

      assert created_url.long_url == "https://example.com/very/long/url"
      assert created_url.short_slug == "abc123de"
      assert created_url.id != nil
      assert created_url.inserted_at != nil
    end

    test "rejects duplicate long_url (enforces canonicalization)" do
      long_url = "https://example.com/canonical"

      attrs1 = %{long_url: long_url, short_slug: "slug0001"}

      {:ok, _} =
        %Url{}
        |> Url.changeset(attrs1)
        |> Repo.insert()

      attrs2 = %{long_url: long_url, short_slug: "slug0002"}

      {:error, _} =
        %Url{}
        |> Url.changeset(attrs2)
        |> Repo.insert()
    end

    test "rejects duplicate short_slug" do
      attrs1 = %{long_url: "https://example1.com", short_slug: "sameslug"}

      {:ok, _} =
        %Url{}
        |> Url.changeset(attrs1)
        |> Repo.insert()

      attrs2 = %{long_url: "https://example2.com", short_slug: "sameslug"}

      {:error, _} =
        %Url{}
        |> Url.changeset(attrs2)
        |> Repo.insert()
    end

    test "can retrieve a URL by short_slug" do
      long_url = "https://example.com"
      short_slug = "findme00"

      attrs = %{long_url: long_url, short_slug: short_slug}

      %Url{}
      |> Url.changeset(attrs)
      |> Repo.insert!()

      result = Repo.get_by(Url, short_slug: short_slug)
      assert result.long_url == long_url
    end

    test "can retrieve a URL by long_url" do
      long_url = "https://example.com/canonical"
      short_slug = "canonical"

      attrs = %{long_url: long_url, short_slug: short_slug}

      %Url{}
      |> Url.changeset(attrs)
      |> Repo.insert!()

      result = Repo.get_by(Url, long_url: long_url)
      assert result.short_slug == short_slug
    end
  end

  describe "Analytics schema" do
    test "creates an analytics record for a URL" do
      url_attrs = %{
        long_url: "https://example.com/track",
        short_slug: "track00"
      }

      {:ok, url} =
        %Url{}
        |> Url.changeset(url_attrs)
        |> Repo.insert()

      analytics_attrs = %{
        url_id: url.id,
        click_count: 0
      }

      {:ok, analytics} =
        %Analytics{}
        |> Analytics.changeset(analytics_attrs)
        |> Repo.insert()

      assert analytics.url_id == url.id
      assert analytics.click_count == 0
      assert analytics.inserted_at != nil
    end

    test "increments click count for a URL" do
      url_attrs = %{
        long_url: "https://example.com/clicks",
        short_slug: "clicks0"
      }

      {:ok, url} =
        %Url{}
        |> Url.changeset(url_attrs)
        |> Repo.insert()

      analytics_attrs = %{
        url_id: url.id,
        click_count: 0
      }

      {:ok, analytics} =
        %Analytics{}
        |> Analytics.changeset(analytics_attrs)
        |> Repo.insert()

      # Simulate incrementing click count
      updated_analytics =
        analytics
        |> Analytics.changeset(%{click_count: analytics.click_count + 1})
        |> Repo.update!()

      assert updated_analytics.click_count == 1
    end

    test "updates last_clicked_at timestamp" do
      url_attrs = %{
        long_url: "https://example.com/timestamp",
        short_slug: "timest0"
      }

      {:ok, url} =
        %Url{}
        |> Url.changeset(url_attrs)
        |> Repo.insert()

      analytics_attrs = %{
        url_id: url.id,
        click_count: 0
      }

      {:ok, analytics} =
        %Analytics{}
        |> Analytics.changeset(analytics_attrs)
        |> Repo.insert()

      now = DateTime.utc_now()

      # Simulate updating last_clicked_at
      updated_analytics =
        analytics
        |> Analytics.changeset(%{
          last_clicked_at: now,
          click_count: analytics.click_count + 1
        })
        |> Repo.update!()

      assert updated_analytics.last_clicked_at != nil
      assert updated_analytics.click_count == 1
    end

    test "enforces one-to-one relationship: url_id is unique" do
      url_attrs = %{
        long_url: "https://example.com/unique",
        short_slug: "unique0"
      }

      {:ok, url} =
        %Url{}
        |> Url.changeset(url_attrs)
        |> Repo.insert()

      analytics_attrs = %{url_id: url.id, click_count: 0}

      {:ok, _} =
        %Analytics{}
        |> Analytics.changeset(analytics_attrs)
        |> Repo.insert()

      # Try to create another analytics record for the same URL
      {:error, _} =
        %Analytics{}
        |> Analytics.changeset(analytics_attrs)
        |> Repo.insert()
    end
  end
end
