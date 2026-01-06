defmodule Shorty.Urls do
  @moduledoc """
  Context module for URL shortening operations.

  Provides the public API for creating and retrieving shortened URLs.
  Handles deterministic collision resolution when multiple different URLs
  happen to hash to the same slug.

  The collision resolution strategy uses incrementing salts (0, 1, 2, ...)
  which are appended to the URL before hashing. This ensures:
  - Same URL always produces the same slug (canonicalization)
  - Different URLs that collide get deterministic alternate slugs
  - The process is reproducible across restarts

  All operations are logged to aid in debugging and monitoring:
  - URL creation (new vs existing)
  - Slug collisions and resolution
  - Max collision errors
  - Redirect clicks
  """

  require Logger

  import Ecto.Query

  alias Shorty.Repo
  alias Shorty.Urls.{Analytics, SlugGenerator, Url}

  @max_collision_attempts 10

  @type create_result :: {:ok, Url.t()} | {:error, :max_collisions_exceeded | Ecto.Changeset.t()}

  @doc """
  Creates or retrieves a shortened URL.

  If the long_url already exists, returns the existing record.
  If not, generates a slug and inserts a new record, handling
  any slug collisions by regenerating with incrementing salts.

  Returns `{:ok, url}` on success, or `{:error, reason}` on failure.

  ## Examples

      iex> create_short_url("https://example.com/long/path")
      {:ok, %Url{short_slug: "abc123XY", long_url: "https://example.com/long/path"}}

      iex> create_short_url("https://example.com/long/path")
      {:ok, %Url{short_slug: "abc123XY", ...}} # Same slug for same URL

  """
  @spec create_short_url(String.t()) :: create_result()
  def create_short_url(long_url) do
    case get_by_long_url(long_url) do
      %Url{} = existing ->
        Logger.warning(
          "URL already exists: slug=#{existing.short_slug} url=#{truncate_url(long_url)}"
        )

        {:ok, existing}

      nil ->
        insert_with_collision_handling(long_url, 0)
    end
  end

  @doc """
  Retrieves a URL record by its short slug.

  Returns the URL struct if found, nil otherwise.

  ## Examples

      iex> get_by_slug("abc123XY")
      %Url{short_slug: "abc123XY", long_url: "https://example.com"}

      iex> get_by_slug("nonexistent")
      nil

  """
  @spec get_by_slug(String.t()) :: Url.t() | nil
  def get_by_slug(slug) do
    Repo.get_by(Url, short_slug: slug)
  end

  @doc """
  Retrieves a URL record by its long URL.

  Returns the URL struct if found, nil otherwise.
  Used to check for existing entries before creating new ones.

  ## Examples

      iex> get_by_long_url("https://example.com")
      %Url{short_slug: "abc123XY", long_url: "https://example.com"}

      iex> get_by_long_url("https://new-url.com")
      nil

  """
  @spec get_by_long_url(String.t()) :: Url.t() | nil
  def get_by_long_url(long_url) do
    Repo.get_by(Url, long_url: long_url)
  end

  @doc """
  Retrieves analytics for a URL by its ID.

  Returns the Analytics struct if found, nil otherwise.
  """
  @spec get_analytics(integer()) :: Analytics.t() | nil
  def get_analytics(url_id) do
    Repo.get_by(Analytics, url_id: url_id)
  end

  @doc """
  Increments the click count and updates last_clicked_at for a URL.

  Creates an analytics record if one doesn't exist yet.
  Uses atomic increment to avoid race conditions.

  Returns `{:ok, analytics}` on success.
  """
  @spec record_click(integer()) :: {:ok, Analytics.t()}
  def record_click(url_id) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    result =
      case get_analytics(url_id) do
        nil ->
          %Analytics{}
          |> Analytics.changeset(%{url_id: url_id, click_count: 1, last_clicked_at: now})
          |> Repo.insert()

        _analytics ->
          {1, [updated]} =
            from(a in Analytics,
              where: a.url_id == ^url_id,
              select: a
            )
            |> Repo.update_all(
              inc: [click_count: 1],
              set: [last_clicked_at: now]
            )

          {:ok, updated}
      end

    case result do
      {:ok, analytics} ->
        Logger.debug("Click recorded: url_id=#{url_id} count=#{analytics.click_count}")
        result

      _ ->
        result
    end
  end

  # Private Functions

  @spec insert_with_collision_handling(String.t(), non_neg_integer()) :: create_result()
  defp insert_with_collision_handling(long_url, salt) when salt >= @max_collision_attempts do
    Logger.warning(
      "Max collisions exceeded: attempts=#{@max_collision_attempts} url=#{truncate_url(long_url)}"
    )

    {:error, :max_collisions_exceeded}
  end

  defp insert_with_collision_handling(long_url, salt) do
    slug = SlugGenerator.generate(long_url, salt: salt)
    attrs = %{long_url: long_url, short_slug: slug}

    %Url{}
    |> Url.changeset(attrs)
    |> Repo.insert()
    |> handle_insert_result(long_url, salt, slug)
  end

  @spec handle_insert_result(
          {:ok, Url.t()} | {:error, Ecto.Changeset.t()},
          String.t(),
          non_neg_integer(),
          String.t()
        ) ::
          create_result()
  defp handle_insert_result({:ok, url}, long_url, _salt, slug) do
    Logger.warning("URL created: slug=#{slug} url=#{truncate_url(long_url)}")
    {:ok, url}
  end

  defp handle_insert_result({:error, changeset}, long_url, salt, slug) do
    cond do
      has_constraint_error?(changeset, :long_url) ->
        handle_long_url_conflict(long_url, changeset)

      has_constraint_error?(changeset, :short_slug) ->
        Logger.debug("Slug collision: slug=#{slug} salt=#{salt} url=#{truncate_url(long_url)}")
        insert_with_collision_handling(long_url, salt + 1)

      true ->
        Logger.warning(
          "URL insert failed: errors=#{inspect(changeset.errors)} url=#{truncate_url(long_url)}"
        )

        {:error, changeset}
    end
  end

  @spec handle_long_url_conflict(String.t(), Ecto.Changeset.t()) :: create_result()
  defp handle_long_url_conflict(long_url, changeset) do
    case get_by_long_url(long_url) do
      %Url{} = existing -> {:ok, existing}
      nil -> {:error, changeset}
    end
  end

  @spec has_constraint_error?(Ecto.Changeset.t(), atom()) :: boolean()
  defp has_constraint_error?(changeset, field) do
    Keyword.has_key?(changeset.errors, field) and
      match?({_, [constraint: :unique, constraint_name: _]}, changeset.errors[field])
  end

  @spec truncate_url(String.t()) :: String.t()
  defp truncate_url(url) when byte_size(url) > 200 do
    String.slice(url, 0, 200) <> "...[truncated]"
  end

  defp truncate_url(url), do: url
end
