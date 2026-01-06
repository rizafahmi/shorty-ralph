defmodule Shorty.Release do
  @moduledoc """
  Provides release tasks for running migrations in production.

  Phoenix releases don't have Mix available, so this module provides
  equivalent functionality that can be invoked via:

      bin/shorty eval "Shorty.Release.migrate"
      bin/shorty eval "Shorty.Release.rollback(Shorty.Repo, 20260106030015)"

  This is the standard pattern for running Ecto migrations in a
  containerized or production release environment.
  """

  @app :shorty

  @doc """
  Runs all pending Ecto migrations.

  This is the primary migration function used during deployment.
  It ensures the application is loaded and then runs all pending
  migrations for the configured Ecto repos.

  ## Examples

      bin/shorty eval "Shorty.Release.migrate"

  """
  @spec migrate() :: :ok
  def migrate do
    load_app()

    for repo <- repos() do
      {:ok, _, _} = Ecto.Migrator.with_repo(repo, &Ecto.Migrator.run(&1, :up, all: true))
    end

    :ok
  end

  @doc """
  Rolls back the specified migration.

  Use this to undo a specific migration by providing its version number.
  The version is the timestamp prefix of the migration file.

  ## Examples

      bin/shorty eval "Shorty.Release.rollback(Shorty.Repo, 20260106030015)"

  """
  @spec rollback(module(), non_neg_integer()) :: :ok
  def rollback(repo, version) do
    load_app()
    {:ok, _, _} = Ecto.Migrator.with_repo(repo, &Ecto.Migrator.run(&1, :down, to: version))
    :ok
  end

  @spec repos() :: [module()]
  defp repos do
    Application.fetch_env!(@app, :ecto_repos)
  end

  @spec load_app() :: :ok | {:error, term()}
  defp load_app do
    Application.load(@app)
  end
end
