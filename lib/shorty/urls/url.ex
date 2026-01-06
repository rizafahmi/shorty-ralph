defmodule Shorty.Urls.Url do
  @moduledoc """
  Schema for URL records.

  Stores the mapping between long URLs and short slugs.
  Enforces that the same long_url always produces the same short_slug
  through the unique constraint on long_url.
  """

  use Ecto.Schema
  import Ecto.Changeset

  @type t :: %__MODULE__{
          id: integer() | nil,
          long_url: String.t() | nil,
          short_slug: String.t() | nil,
          inserted_at: DateTime.t() | nil
        }

  schema "urls" do
    field :long_url, :string
    field :short_slug, :string

    timestamps(type: :utc_datetime, updated_at: false)
  end

  @doc """
  Builds a changeset for creating a new URL record.

  Validates that long_url and short_slug are present.
  Enforces uniqueness constraints on long_url and short_slug.
  """
  def changeset(url, attrs) do
    url
    |> cast(attrs, [:long_url, :short_slug])
    |> validate_required([:long_url, :short_slug])
    |> unique_constraint(:long_url)
    |> unique_constraint(:short_slug)
  end
end
