defmodule Shorty.Urls.Analytics do
  @moduledoc """
  Schema for analytics records.

  Tracks click counts and last clicked timestamps for each short URL.
  Maintains a 1:1 relationship with the urls table.
  """

  use Ecto.Schema
  import Ecto.Changeset

  @type t :: %__MODULE__{
          url_id: integer() | nil,
          click_count: integer() | nil,
          last_clicked_at: DateTime.t() | nil,
          inserted_at: DateTime.t() | nil
        }

  schema "analytics" do
    field :url_id, :id
    field :click_count, :integer
    field :last_clicked_at, :utc_datetime

    timestamps(type: :utc_datetime, updated_at: false)
  end

  @doc """
  Builds a changeset for creating a new analytics record.

  Validates that url_id and click_count are present.
  Enforces the one-to-one relationship between analytics and urls.
  """
  def changeset(analytics, attrs) do
    analytics
    |> cast(attrs, [:url_id, :click_count, :last_clicked_at])
    |> validate_required([:url_id, :click_count])
    |> unique_constraint(:url_id)
  end
end
