defmodule ShortyWeb.HealthControllerTest do
  @moduledoc """
  Tests for the health check endpoints used by container orchestration.

  These tests verify that the health check system works correctly for:
  - Docker/Podman container health checks
  - Kubernetes liveness and readiness probes
  - Load balancer health monitoring

  The health check system is critical for:
  - Zero-downtime deployments (only route traffic to healthy instances)
  - Automatic restart of crashed containers
  - Database connectivity monitoring
  """
  use ShortyWeb.ConnCase, async: true

  describe "GET /health" do
    @doc """
    Tests that the basic liveness probe returns 200 OK.

    This is the primary health check endpoint used by container orchestrators.
    If this fails, the container will be restarted, so it must be reliable.
    """
    test "returns 200 OK with status json", %{conn: conn} do
      conn = get(conn, ~p"/health")

      assert json_response(conn, 200)["status"] == "ok"
    end

    @doc """
    Tests that the response includes a timestamp for debugging.

    Timestamps help operators diagnose caching issues and verify the
    health check is actually being executed fresh each time.
    """
    test "includes timestamp in response", %{conn: conn} do
      conn = get(conn, ~p"/health")

      response = json_response(conn, 200)
      assert response["timestamp"]
      assert {:ok, _, _} = DateTime.from_iso8601(response["timestamp"])
    end

    @doc """
    Tests that the health endpoint returns JSON content type.

    Container orchestrators and monitoring systems expect JSON responses
    for structured health check data.
    """
    test "returns application/json content type", %{conn: conn} do
      conn = get(conn, ~p"/health")

      assert get_resp_header(conn, "content-type") |> hd() =~ "application/json"
    end
  end

  describe "GET /health/ready" do
    @doc """
    Tests that the readiness probe returns 200 OK when database is connected.

    This is used by orchestrators to determine if the app can receive traffic.
    A failing readiness probe means the app is running but not ready to serve.
    """
    test "returns 200 OK with ready status when database is connected", %{conn: conn} do
      conn = get(conn, ~p"/health/ready")

      response = json_response(conn, 200)
      assert response["status"] == "ready"
      assert response["database"] == "connected"
    end

    @doc """
    Tests that the readiness response includes database connection status.

    Operators need to know specifically what component is failing when
    the app is not ready. This helps with debugging connection issues.
    """
    test "includes database status in response", %{conn: conn} do
      conn = get(conn, ~p"/health/ready")

      response = json_response(conn, 200)
      assert Map.has_key?(response, "database")
    end

    @doc """
    Tests that the readiness endpoint includes a timestamp.

    Timestamps help operators verify the check is fresh and diagnose
    any caching or stale response issues.
    """
    test "includes timestamp in response", %{conn: conn} do
      conn = get(conn, ~p"/health/ready")

      response = json_response(conn, 200)
      assert response["timestamp"]
      assert {:ok, _, _} = DateTime.from_iso8601(response["timestamp"])
    end

    @doc """
    Tests that the readiness endpoint returns JSON content type.

    Consistent JSON responses are essential for automated monitoring
    and alerting systems to parse health check data.
    """
    test "returns application/json content type", %{conn: conn} do
      conn = get(conn, ~p"/health/ready")

      assert get_resp_header(conn, "content-type") |> hd() =~ "application/json"
    end
  end
end
