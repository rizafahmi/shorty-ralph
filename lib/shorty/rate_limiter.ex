defmodule Shorty.RateLimiter do
  @moduledoc """
  ETS-based rate limiter for URL creation requests.

  This module provides protection against spam and abuse by limiting
  the number of URL shortening requests per IP address within a time window.
  The limiter uses ETS for fast, concurrent access without bottlenecking
  on a single GenServer process.

  Design decisions:
  - Uses ETS for O(1) lookups and atomic counter updates
  - Sliding window approach with automatic cleanup via periodic sweeps
  - Configurable limits via application config for flexibility
  - False positives tolerated (per spec) in favor of simplicity
  """

  use GenServer

  require Logger

  @type ip_address :: String.t() | :inet.ip_address()
  @type check_result :: :ok | {:error, :rate_limited}

  @table_name :shorty_rate_limiter
  @default_max_requests 60
  @default_window_seconds 60
  @cleanup_interval_ms 60_000

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Starts the rate limiter GenServer.

  The GenServer owns the ETS table and performs periodic cleanup of expired
  entries. All rate checking is done directly against ETS for performance.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Checks if a request from the given IP address should be allowed.

  Atomically increments the request counter for the IP and checks against
  the configured limit. If the limit is exceeded, returns `{:error, :rate_limited}`.

  ## Examples

      iex> Shorty.RateLimiter.check_rate("192.168.1.1")
      :ok

      iex> # After many requests...
      iex> Shorty.RateLimiter.check_rate("192.168.1.1")
      {:error, :rate_limited}
  """
  @spec check_rate(ip_address()) :: check_result()
  def check_rate(ip) do
    ip_key = normalize_ip(ip)
    now = System.system_time(:second)
    window_start = now - window_seconds()
    max = max_requests()

    case :ets.lookup(@table_name, ip_key) do
      [{^ip_key, count, timestamp}] when timestamp >= window_start ->
        if count >= max do
          {:error, :rate_limited}
        else
          :ets.update_counter(@table_name, ip_key, {2, 1})
          :ok
        end

      _ ->
        :ets.insert(@table_name, {ip_key, 1, now})
        :ok
    end
  end

  @doc """
  Resets the rate limit counter for a specific IP address.

  Useful for testing and administrative purposes.
  """
  @spec reset(ip_address()) :: :ok
  def reset(ip) do
    ip_key = normalize_ip(ip)
    :ets.delete(@table_name, ip_key)
    :ok
  end

  @doc """
  Clears all rate limit entries.

  Primarily used for testing.
  """
  @spec reset_all() :: :ok
  def reset_all do
    :ets.delete_all_objects(@table_name)
    :ok
  end

  @doc """
  Returns the current request count for an IP address.

  Returns 0 if no requests have been recorded.
  """
  @spec get_count(ip_address()) :: non_neg_integer()
  def get_count(ip) do
    ip_key = normalize_ip(ip)

    case :ets.lookup(@table_name, ip_key) do
      [{^ip_key, count, _timestamp}] -> count
      [] -> 0
    end
  end

  # ============================================================================
  # GenServer Callbacks
  # ============================================================================

  @impl true
  @spec init(keyword()) :: {:ok, map()}
  def init(_opts) do
    table =
      :ets.new(@table_name, [
        :named_table,
        :public,
        :set,
        read_concurrency: true,
        write_concurrency: true
      ])

    schedule_cleanup()

    {:ok, %{table: table}}
  end

  @impl true
  def handle_info(:cleanup, state) do
    cleanup_expired_entries()
    schedule_cleanup()
    {:noreply, state}
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  @spec schedule_cleanup() :: reference()
  defp schedule_cleanup do
    Process.send_after(self(), :cleanup, @cleanup_interval_ms)
  end

  @spec cleanup_expired_entries() :: :ok
  defp cleanup_expired_entries do
    now = System.system_time(:second)
    window_start = now - window_seconds()

    match_spec = [{{:"$1", :"$2", :"$3"}, [{:<, :"$3", window_start}], [:"$1"]}]

    expired_keys = :ets.select(@table_name, match_spec)

    Enum.each(expired_keys, fn key ->
      :ets.delete(@table_name, key)
    end)

    if expired_keys != [] do
      Logger.debug("Rate limiter cleaned up #{length(expired_keys)} expired entries")
    end

    :ok
  end

  @spec normalize_ip(ip_address()) :: String.t()
  defp normalize_ip(ip) when is_binary(ip), do: ip

  defp normalize_ip({a, b, c, d}) do
    "#{a}.#{b}.#{c}.#{d}"
  end

  defp normalize_ip({a, b, c, d, e, f, g, h}) do
    Enum.map_join([a, b, c, d, e, f, g, h], ":", &Integer.to_string(&1, 16))
  end

  @spec max_requests() :: pos_integer()
  defp max_requests do
    Application.get_env(:shorty, :rate_limit_max_requests, @default_max_requests)
  end

  @spec window_seconds() :: pos_integer()
  defp window_seconds do
    Application.get_env(:shorty, :rate_limit_window_seconds, @default_window_seconds)
  end
end
