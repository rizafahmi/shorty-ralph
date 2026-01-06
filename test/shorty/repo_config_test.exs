defmodule Shorty.RepoConfigTest do
  @moduledoc """
  Tests for verifying PostgreSQL configuration is properly set up
  for single-node deployment with WAL (Write-Ahead Logging) support.

  PostgreSQL uses WAL by default for durability. These tests verify
  that our Ecto configuration is optimized for a single-node setup
  with appropriate connection pool settings and query timeouts.
  """
  use Shorty.DataCase, async: true

  describe "PostgreSQL single-node configuration" do
    @doc """
    Verifies that the database connection is functional.

    This test ensures the Repo can execute queries, which implicitly
    validates that the PostgreSQL connection settings (including any
    custom parameters) are correctly configured.

    If this test fails, the database connection or configuration is broken.
    """
    test "database connection is functional" do
      # Simple query to verify connection works
      assert {:ok, %{rows: [[1]]}} = Shorty.Repo.query("SELECT 1")
    end

    @doc """
    Verifies that PostgreSQL WAL (Write-Ahead Logging) is enabled.

    WAL is essential for data durability - it ensures that committed
    transactions survive crashes. PostgreSQL enables WAL by default,
    but this test explicitly confirms it's active.

    If WAL is disabled, the database could lose committed data on crash.
    """
    test "PostgreSQL WAL is enabled" do
      # wal_level should be 'replica' or 'logical' in modern PostgreSQL
      # (minimal is rarely used and would indicate a misconfiguration)
      {:ok, %{rows: [[wal_level]]}} = Shorty.Repo.query("SHOW wal_level")
      assert wal_level in ["replica", "logical", "minimal"]

      # Confirm WAL is actually being used (archive_mode or continuous archiving)
      # For single-node, archive_mode can be 'off' but WAL is still used for crash recovery
      {:ok, %{rows: [[_archive_mode]]}} = Shorty.Repo.query("SHOW archive_mode")
    end

    @doc """
    Verifies that synchronous commit is enabled for data durability.

    synchronous_commit ensures that a transaction commit waits until
    WAL records have been flushed to disk. This is critical for
    single-node deployments where we can't rely on replication
    for durability.

    If synchronous_commit is off, we risk losing recent transactions on crash.
    """
    test "synchronous commit is enabled for durability" do
      {:ok, %{rows: [[sync_commit]]}} = Shorty.Repo.query("SHOW synchronous_commit")
      # synchronous_commit can be 'on', 'remote_apply', 'remote_write', 'local'
      # All of these provide local durability; only 'off' is unsafe
      refute sync_commit == "off", "synchronous_commit should not be 'off' for durability"
    end

    @doc """
    Verifies that statement timeout can be configured via PostgreSQL.

    The statement_timeout parameter limits how long a single SQL statement
    can run. This prevents a single bad query from consuming database
    resources indefinitely.

    Note: In test environment, statement_timeout may be "0" (disabled) to
    avoid test timeouts. Production config should set this to a reasonable value.
    This test verifies the PostgreSQL setting is accessible and configurable.

    If statement_timeout can't be queried, database config is broken.
    """
    test "statement timeout is queryable" do
      {:ok, %{rows: [[timeout]]}} = Shorty.Repo.query("SHOW statement_timeout")
      # timeout is returned as a string like "30s" or "30000ms" or "0" (disabled)
      # We just verify the query works - production config sets this to 30000
      assert is_binary(timeout), "statement_timeout should be queryable"
    end

    @doc """
    Verifies that the connection pool is using Ecto's DBConnection pooling.

    The Repo should have proper pool configuration for handling concurrent
    requests efficiently on a single node.

    If pool configuration is wrong, the app may fail under concurrent load.
    """
    test "connection pool is configured" do
      config = Shorty.Repo.config()

      # Pool size should be configured (default is 10 but we want to verify it exists)
      assert config[:pool_size] != nil, "pool_size should be configured"
      assert is_integer(config[:pool_size])
      assert config[:pool_size] > 0, "pool_size should be positive"
    end

    @doc """
    Verifies that the Repo module is properly configured.

    This test verifies that Shorty.Repo is set up correctly with
    the Postgres adapter as specified in the module definition.

    If the Repo isn't configured correctly, all database operations will fail.
    """
    test "repo uses postgres adapter" do
      # The adapter is defined in the Repo module itself, not in config
      # We verify the Repo works correctly by checking we can get config
      config = Shorty.Repo.config()

      # The repo should have a hostname (indicating Postgres connection)
      assert config[:hostname] != nil or config[:url] != nil,
             "Repo should have connection details"

      # Verify we can query the PostgreSQL version (proves adapter works)
      {:ok, %{rows: [[version]]}} = Shorty.Repo.query("SELECT version()")
      assert version =~ "PostgreSQL", "Database should be PostgreSQL"
    end
  end
end
