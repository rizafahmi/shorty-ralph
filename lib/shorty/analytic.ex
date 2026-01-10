defmodule Shorty.Analytic do
  @moduledoc """
  The schema for URL analytics.
  """
  use Ecto.Schema
  import Ecto.Changeset

  @type t :: %__MODULE__{
          url_id: integer() | nil,
          click_count: integer() | nil,
          last_clicked_at: NaiveDateTime.t() | nil,
          url: Shorty.Url.t() | Ecto.Association.NotLoaded.t() | nil
        }

  @primary_key false
  schema "analytics" do
    field :click_count, :integer, default: 0
    field :last_clicked_at, :utc_datetime
    belongs_to :url, Shorty.Url, primary_key: true, foreign_key: :url_id
  end

  @doc """
  Builds a changeset for an analytic entry.
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(analytic, attrs) do
    analytic
    |> cast(attrs, [:click_count, :last_clicked_at])
    |> validate_required([:click_count])
  end
end
