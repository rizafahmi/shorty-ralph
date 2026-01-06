defmodule ShortyWeb.HealthController do
  @moduledoc """
  Health check controller for container orchestration and monitoring.

  Provides lightweight endpoints that container orchestrators (Docker, Kubernetes,
  Podman) can use to determine if the application is ready to receive traffic.
  This is essential for zero-downtime deployments and automatic restarts.

  ## Endpoints

  - `GET /health` - Basic liveness check (app is running)
  - `GET /health/ready` - Readiness check (app can serve requests, DB is connected)
  """
  use ShortyWeb, :controller

  alias Ecto.Adapters.SQL

  @doc """
  Basic liveness probe - returns 200 if the application is running.

  This endpoint does not check database connectivity, making it fast and
  suitable for frequent polling. Use `/health/ready` for full readiness checks.
  """
  @spec index(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def index(conn, _params) do
    json(conn, %{status: "ok", timestamp: DateTime.utc_now()})
  end

  @doc """
  Readiness probe - verifies the application can serve requests.

  Checks database connectivity to ensure the application is fully operational.
  Returns 503 Service Unavailable if the database is not accessible.
  """
  @spec ready(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def ready(conn, _params) do
    case check_database() do
      :ok ->
        json(conn, %{
          status: "ready",
          database: "connected",
          timestamp: DateTime.utc_now()
        })

      {:error, reason} ->
        conn
        |> put_status(:service_unavailable)
        |> json(%{
          status: "unavailable",
          database: "disconnected",
          error: to_string(reason),
          timestamp: DateTime.utc_now()
        })
    end
  end

  @spec check_database() :: :ok | {:error, term()}
  defp check_database do
    case SQL.query(Shorty.Repo, "SELECT 1", []) do
      {:ok, _result} -> :ok
      {:error, reason} -> {:error, reason}
    end
  end
end
