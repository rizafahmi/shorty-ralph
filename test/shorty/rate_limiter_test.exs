defmodule Shorty.RateLimiterTest do
  @moduledoc """
  Tests for the rate limiter module.

  These tests ensure that the rate limiter correctly protects against
  spam and abuse by limiting requests per IP address within a time window.
  Rate limiting is critical for preventing resource exhaustion and
  maintaining service quality for all users.
  """

  use ExUnit.Case, async: false

  alias Shorty.RateLimiter

  setup do
    Application.put_env(:shorty, :rate_limit_max_requests, 60)
    Application.put_env(:shorty, :rate_limit_window_seconds, 60)
    RateLimiter.reset_all()
    :ok
  end

  describe "check_rate/1" do
    @doc """
    Tests that the first request from an IP is always allowed.

    This is the happy path - new users should be able to create URLs
    without any delay or error.
    """
    test "allows first request from an IP" do
      assert RateLimiter.check_rate("192.168.1.1") == :ok
    end

    @doc """
    Tests that multiple requests within the limit are allowed.

    Users should be able to create multiple URLs in quick succession
    as long as they stay within the configured limit.
    """
    test "allows multiple requests within the limit" do
      ip = "192.168.1.2"

      for _ <- 1..10 do
        assert RateLimiter.check_rate(ip) == :ok
      end
    end

    @doc """
    Tests that requests are blocked when the limit is exceeded.

    This is the core rate limiting behavior - after too many requests,
    additional requests should be rejected to prevent abuse.
    """
    test "blocks requests when limit is exceeded" do
      ip = "192.168.1.3"

      Application.put_env(:shorty, :rate_limit_max_requests, 5)

      for _ <- 1..5 do
        assert RateLimiter.check_rate(ip) == :ok
      end

      assert RateLimiter.check_rate(ip) == {:error, :rate_limited}
      assert RateLimiter.check_rate(ip) == {:error, :rate_limited}

      Application.delete_env(:shorty, :rate_limit_max_requests)
    end

    @doc """
    Tests that different IPs have independent rate limits.

    One user hitting their rate limit should not affect other users.
    This isolation is essential for fair usage.
    """
    test "tracks different IPs independently" do
      ip1 = "192.168.1.4"
      ip2 = "192.168.1.5"

      Application.put_env(:shorty, :rate_limit_max_requests, 3)

      for _ <- 1..3 do
        assert RateLimiter.check_rate(ip1) == :ok
      end

      assert RateLimiter.check_rate(ip1) == {:error, :rate_limited}

      assert RateLimiter.check_rate(ip2) == :ok
      assert RateLimiter.check_rate(ip2) == :ok

      Application.delete_env(:shorty, :rate_limit_max_requests)
    end

    @doc """
    Tests that tuple IP addresses (from :inet) are handled correctly.

    Phoenix passes IP addresses as tuples from the socket connection,
    so the rate limiter must handle this format.
    """
    test "handles tuple IP address format (IPv4)" do
      ip_tuple = {192, 168, 1, 6}

      assert RateLimiter.check_rate(ip_tuple) == :ok
    end

    @doc """
    Tests that IPv6 tuple addresses are handled correctly.

    IPv6 support ensures the rate limiter works for all users.
    """
    test "handles tuple IP address format (IPv6)" do
      ip_tuple = {8193, 3512, 0, 0, 0, 0, 0, 1}

      assert RateLimiter.check_rate(ip_tuple) == :ok
    end
  end

  describe "get_count/1" do
    @doc """
    Tests that the counter correctly tracks the number of requests.

    This is useful for debugging and monitoring rate limit usage.
    """
    test "returns current request count for an IP" do
      ip = "192.168.1.7"

      assert RateLimiter.get_count(ip) == 0

      RateLimiter.check_rate(ip)
      assert RateLimiter.get_count(ip) == 1

      RateLimiter.check_rate(ip)
      RateLimiter.check_rate(ip)
      assert RateLimiter.get_count(ip) == 3
    end

    @doc """
    Tests that unknown IPs return zero count.

    This is the expected behavior for new users who haven't made
    any requests yet.
    """
    test "returns 0 for unknown IP" do
      assert RateLimiter.get_count("10.0.0.1") == 0
    end
  end

  describe "reset/1" do
    @doc """
    Tests that resetting an IP clears its counter.

    This is useful for administrative purposes and allows rate-limited
    users to be unblocked if needed.
    """
    test "clears the counter for a specific IP" do
      ip = "192.168.1.8"

      Application.put_env(:shorty, :rate_limit_max_requests, 3)

      for _ <- 1..3 do
        RateLimiter.check_rate(ip)
      end

      assert RateLimiter.check_rate(ip) == {:error, :rate_limited}

      RateLimiter.reset(ip)

      assert RateLimiter.check_rate(ip) == :ok
      assert RateLimiter.get_count(ip) == 1

      Application.delete_env(:shorty, :rate_limit_max_requests)
    end

    @doc """
    Tests that resetting one IP doesn't affect others.

    Administrative actions should be targeted and not have side effects.
    """
    test "does not affect other IPs" do
      ip1 = "192.168.1.9"
      ip2 = "192.168.1.10"

      RateLimiter.check_rate(ip1)
      RateLimiter.check_rate(ip1)
      RateLimiter.check_rate(ip2)
      RateLimiter.check_rate(ip2)
      RateLimiter.check_rate(ip2)

      RateLimiter.reset(ip1)

      assert RateLimiter.get_count(ip1) == 0
      assert RateLimiter.get_count(ip2) == 3
    end
  end

  describe "reset_all/0" do
    @doc """
    Tests that reset_all clears all rate limit entries.

    This is primarily used for testing setup/teardown.
    """
    test "clears all entries" do
      RateLimiter.check_rate("192.168.1.11")
      RateLimiter.check_rate("192.168.1.12")
      RateLimiter.check_rate("192.168.1.13")

      RateLimiter.reset_all()

      assert RateLimiter.get_count("192.168.1.11") == 0
      assert RateLimiter.get_count("192.168.1.12") == 0
      assert RateLimiter.get_count("192.168.1.13") == 0
    end
  end

  describe "configurable limits" do
    @doc """
    Tests that the rate limit can be configured via application environment.

    This allows operators to adjust limits based on their specific needs
    without changing code.
    """
    test "respects rate_limit_max_requests config" do
      ip = "192.168.1.14"

      Application.put_env(:shorty, :rate_limit_max_requests, 2)

      assert RateLimiter.check_rate(ip) == :ok
      assert RateLimiter.check_rate(ip) == :ok
      assert RateLimiter.check_rate(ip) == {:error, :rate_limited}

      Application.delete_env(:shorty, :rate_limit_max_requests)
    end

    @doc """
    Tests that the window duration can be configured via application environment.

    This allows operators to adjust the time window based on their specific needs.
    A shorter window means faster recovery from rate limiting.
    """
    test "respects rate_limit_window_seconds config" do
      ip = "window-config-test-#{System.unique_integer([:positive])}"

      Application.put_env(:shorty, :rate_limit_max_requests, 2)
      Application.put_env(:shorty, :rate_limit_window_seconds, 1)

      assert RateLimiter.check_rate(ip) == :ok
      assert RateLimiter.check_rate(ip) == :ok
      assert RateLimiter.check_rate(ip) == {:error, :rate_limited}

      Process.sleep(2100)

      assert RateLimiter.check_rate(ip) == :ok
    end
  end

  describe "window expiry" do
    @doc """
    Tests that rate limit entries expire after the configured window.

    After the window expires, a previously rate-limited IP should be
    allowed to make requests again. This ensures users aren't permanently
    blocked after a brief spike in activity.
    """
    test "allows requests again after window expires" do
      ip = "window-expiry-test-#{System.unique_integer([:positive])}"

      Application.put_env(:shorty, :rate_limit_max_requests, 2)
      Application.put_env(:shorty, :rate_limit_window_seconds, 1)

      assert RateLimiter.check_rate(ip) == :ok
      assert RateLimiter.check_rate(ip) == :ok
      assert RateLimiter.check_rate(ip) == {:error, :rate_limited}

      Process.sleep(2100)

      assert RateLimiter.check_rate(ip) == :ok
      assert RateLimiter.get_count(ip) == 1
    end

    @doc """
    Tests that expired entries are reset, not incremented.

    When a window expires, the counter should start fresh at 1,
    not continue from the previous count. Without this test,
    stale counter values could accumulate incorrectly.
    """
    test "resets counter after window expiry" do
      ip = "counter-reset-test-#{System.unique_integer([:positive])}"

      Application.put_env(:shorty, :rate_limit_window_seconds, 1)

      RateLimiter.check_rate(ip)
      RateLimiter.check_rate(ip)
      RateLimiter.check_rate(ip)
      assert RateLimiter.get_count(ip) == 3

      Process.sleep(2100)

      RateLimiter.check_rate(ip)
      assert RateLimiter.get_count(ip) == 1
    end
  end

  describe "cleanup mechanism" do
    @doc """
    Tests that the GenServer can handle the cleanup message without crashing.

    The cleanup mechanism runs periodically to remove expired entries.
    If it crashes, the entire rate limiter would go down. Without this test,
    bugs in the cleanup logic could cause service disruption.
    """
    test "handles cleanup message without error" do
      send(RateLimiter, :cleanup)

      Process.sleep(50)

      assert Process.alive?(Process.whereis(RateLimiter))
    end

    @doc """
    Tests that cleanup doesn't affect unexpired entries.

    Active rate limits should not be cleared by the cleanup process.
    Without this test, legitimate rate limits could be bypassed by
    triggering a cleanup.
    """
    test "cleanup preserves unexpired entries" do
      ip = "192.168.1.30"

      RateLimiter.check_rate(ip)
      RateLimiter.check_rate(ip)
      assert RateLimiter.get_count(ip) == 2

      send(RateLimiter, :cleanup)
      Process.sleep(50)

      assert RateLimiter.get_count(ip) == 2
    end
  end
end
