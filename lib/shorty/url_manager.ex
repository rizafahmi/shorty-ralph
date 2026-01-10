defmodule Shorty.UrlManager do
  @moduledoc """
  Manages URL and Analytic database operations.
  """

  import Ecto.Query, warn: false
  alias Shorty.Repo
  alias Shorty.Url
  alias Shorty.Analytic

  @doc """
  Creates a new URL and its associated analytic entry.

  ## Parameters
    - `long_url`: The original long URL.
    - `short_slug`: The generated short slug for the URL.

  ## Returns
    - `{:ok, url}` if the URL and analytic entry were successfully created.
    - `{:error, changeset}` if there was a validation error.
  """
  @spec create_url(String.t(), String.t()) :: {:ok, Url.t()} | {:error, Ecto.Changeset.t()}
      def create_url(long_url, short_slug) do
        Repo.transaction(fn ->
          url =
            %Url{}
            |> Url.changeset(%{long_url: long_url, short_slug: short_slug})
            |> Repo.insert!()
    
          url
          |> Ecto.build_assoc(:analytic)
          |> Repo.insert!()
    
          url
        end)
      end
  @doc """
  Fetches a URL by its short slug, along with its analytic data.

  ## Parameters
    - `short_slug`: The short slug of the URL to fetch.

  ## Returns
    - `{:ok, url}` if the URL was found.
    - `:error` if the URL was not found.
  """
  @spec get_url_by_short_slug(String.t()) :: {:ok, Url.t()} | :error
  def get_url_by_short_slug(short_slug) do
    case Repo.get_by(Url, short_slug: short_slug) do
      nil -> :error
      url -> {:ok, Repo.preload(url, :analytic)}
    end
  end

  @doc """
  Increments the click count for a given URL and updates the last clicked timestamp.

  ## Parameters
    - `url_id`: The ID of the URL whose click count should be incremented.

  ## Returns
    - `{:ok, analytic}` if the analytic entry was successfully updated.
    - `{:error, changeset}` if there was a validation error.
  """
  @spec increment_click_count(integer()) :: {:ok, Analytic.t()} | {:error, Ecto.Changeset.t()}
  def increment_click_count(url_id) do
    case Repo.get_by(Analytic, url_id: url_id) do
      nil ->
        # Fetch the Url struct to build the association
        case Repo.get(Url, url_id) do
          nil ->
            # This should ideally not happen if url_id is valid
            {:error, :url_not_found}

          url ->
            Analytic.changeset(Ecto.build_assoc(url, :analytic), %{
              click_count: 1,
              last_clicked_at: NaiveDateTime.utc_now()
            })
            |> Repo.insert()
        end

      analytic ->
        changeset =
          Analytic.changeset(analytic, %{
            click_count: analytic.click_count + 1,
            last_clicked_at: NaiveDateTime.utc_now()
          })

        Repo.update(changeset)
    end
  end
end
