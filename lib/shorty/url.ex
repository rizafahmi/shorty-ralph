defmodule Shorty.Url do
  @moduledoc """
  The schema for a shortened URL.
  """
  use Ecto.Schema
  import Ecto.Changeset

  @type t :: %__MODULE__{
          id: integer() | nil,
          long_url: String.t() | nil,
          short_slug: String.t() | nil,
          analytic: Shorty.Analytic.t() | Ecto.Association.NotLoaded.t() | nil,
          inserted_at: NaiveDateTime.t() | nil
        }

  schema "urls" do
    field :long_url, :string
    field :short_slug, :string
    has_one :analytic, Shorty.Analytic, foreign_key: :url_id

    timestamps(updated_at: false, type: :utc_datetime)
  end

  @doc """
  Builds a changeset for a URL.
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(%Shorty.Url{} = url, attrs) do
    url
    |> cast(attrs, [:long_url, :short_slug])
    |> validate_required([:long_url, :short_slug])
    |> unique_constraint(:long_url)
    |> unique_constraint(:short_slug)
  end
end
