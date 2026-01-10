defmodule Shorty.Repo.Migrations.CreateUrlsAndAnalyticsTables do
  use Ecto.Migration

  def change do
    create table(:urls, primary_key: true) do
      add :long_url, :text, null: false
      add :short_slug, :string, size: 10, null: false
      timestamps(updated_at: false, type: :utc_datetime)
    end

    create unique_index(:urls, [:long_url])
    create index(:urls, [:short_slug], unique: true)

    create table(:analytics, primary_key: false) do
      add :url_id, references(:urls, on_delete: :delete_all), primary_key: true
      add :click_count, :integer, null: false, default: 0
      add :last_clicked_at, :utc_datetime
    end
  end
end
