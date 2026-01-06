defmodule Shorty.Repo.Migrations.CreateUrlsTable do
  use Ecto.Migration

  def change do
    create table(:urls) do
      add :long_url, :text, null: false
      add :short_slug, :string, size: 10, null: false

      timestamps(type: :utc_datetime, updated_at: false)
    end

    create unique_index(:urls, [:long_url])
    create unique_index(:urls, [:short_slug])

    create table(:analytics) do
      add :url_id, references(:urls, on_delete: :delete_all), null: false
      add :click_count, :integer, null: false, default: 0
      add :last_clicked_at, :utc_datetime

      timestamps(type: :utc_datetime, updated_at: false)
    end

    create unique_index(:analytics, [:url_id])
  end
end
