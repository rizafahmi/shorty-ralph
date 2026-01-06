defmodule Shorty.Urls.ValidatorTest do
  @moduledoc """
  Tests for the URL validation module.

  These tests ensure that only valid, reachable URLs can be shortened.
  Each test covers a specific validation failure mode to ensure comprehensive
  protection against malformed or unreachable URLs.
  """

  use ExUnit.Case, async: true

  import ExUnit.CaptureLog

  alias Shorty.Urls.Validator

  describe "validate_syntax/1" do
    @doc """
    Tests that URLs with valid http:// scheme pass syntax validation.
    Without this, users couldn't shorten standard HTTP URLs.
    """
    test "accepts valid http URL" do
      assert Validator.validate_syntax("http://example.com") == :ok
    end

    @doc """
    Tests that URLs with valid https:// scheme pass syntax validation.
    Without this, users couldn't shorten secure HTTPS URLs.
    """
    test "accepts valid https URL" do
      assert Validator.validate_syntax("https://example.com") == :ok
    end

    @doc """
    Tests that URLs with paths and query strings pass validation.
    Real-world URLs often have complex paths that must be preserved.
    """
    test "accepts URL with path and query" do
      assert Validator.validate_syntax("https://example.com/path/to/page?foo=bar&baz=qux") == :ok
    end

    @doc """
    Tests that URLs without any scheme are rejected.
    Without scheme validation, we couldn't construct proper redirects.
    """
    test "rejects URL without scheme" do
      assert Validator.validate_syntax("example.com") == {:error, :missing_scheme}
    end

    @doc """
    Tests that non-HTTP schemes (ftp, file, etc) are rejected.
    We only support HTTP/HTTPS to prevent security issues with other protocols.
    """
    test "rejects invalid scheme" do
      assert Validator.validate_syntax("ftp://files.example.com") == {:error, :invalid_scheme}
      assert Validator.validate_syntax("file:///etc/passwd") == {:error, :invalid_scheme}
      assert Validator.validate_syntax("javascript:alert(1)") == {:error, :invalid_scheme}
    end

    @doc """
    Tests that URLs without a host are rejected.
    A URL without a host cannot be redirected to.
    """
    test "rejects URL without host" do
      assert Validator.validate_syntax("http://") == {:error, :missing_host}
      assert Validator.validate_syntax("https://") == {:error, :missing_host}
    end

    @doc """
    Tests that non-string inputs are rejected.
    Prevents type-related crashes when invalid data is passed.
    """
    test "rejects non-string input" do
      assert Validator.validate_syntax(nil) == {:error, :invalid_syntax}
      assert Validator.validate_syntax(123) == {:error, :invalid_syntax}
      assert Validator.validate_syntax(%{}) == {:error, :invalid_syntax}
    end
  end

  describe "validate_dns/1" do
    @doc """
    Tests that known-good domains pass DNS validation.
    This confirms DNS resolution works for legitimate domains.
    """
    test "accepts resolvable hostname" do
      assert Validator.validate_dns("google.com") == :ok
    end

    @doc """
    Tests that localhost is resolvable for development scenarios.
    Developers may need to test with local servers.
    """
    test "accepts localhost" do
      assert Validator.validate_dns("localhost") == :ok
    end

    @doc """
    Tests that domains that don't exist fail DNS validation.
    This prevents storing URLs that can never be reached.
    """
    test "rejects unresolvable hostname" do
      assert Validator.validate_dns("this-domain-definitely-does-not-exist.invalid") ==
               {:error, :dns_failed}
    end

    @doc """
    Tests that non-string hostnames are rejected.
    Prevents crashes when invalid data is passed.
    """
    test "rejects non-string input" do
      assert Validator.validate_dns(nil) == {:error, :invalid_syntax}
    end
  end

  describe "validate_http/1" do
    @doc """
    Tests that URLs returning 200 OK pass HTTP validation.
    This is the happy path for most valid URLs.
    """
    test "accepts URL with 200 response" do
      assert Validator.validate_http("https://httpbin.org/status/200") == :ok
    end

    @doc """
    Tests that redirect responses (3xx) are accepted.
    Many legitimate URLs redirect (e.g., www to non-www).
    """
    test "accepts URL with redirect response" do
      assert Validator.validate_http("https://httpbin.org/status/301") == :ok
    end

    @doc """
    Tests that 404 responses are rejected.
    A URL returning 404 is not a valid destination for a short link.
    """
    test "rejects URL with 404 response" do
      assert Validator.validate_http("https://httpbin.org/status/404") == {:error, :http_failed}
    end

    @doc """
    Tests that 500 responses are rejected.
    Server errors indicate the URL may not be reliable.
    """
    test "rejects URL with 500 response" do
      assert Validator.validate_http("https://httpbin.org/status/500") == {:error, :http_failed}
    end

    @doc """
    Tests that completely unreachable URLs are rejected.
    This catches network-level failures.
    """
    test "rejects unreachable URL" do
      assert Validator.validate_http("https://192.0.2.1/unreachable") == {:error, :unreachable}
    end

    @doc """
    Tests that non-string URLs are rejected.
    Prevents type-related crashes.
    """
    test "rejects non-string input" do
      assert Validator.validate_http(nil) == {:error, :invalid_syntax}
    end
  end

  describe "validate/1" do
    @doc """
    Tests the full validation pipeline with a known-good URL.
    This confirms all three validation stages work together.
    """
    test "accepts fully valid URL" do
      assert Validator.validate("https://httpbin.org/status/200") == :ok
    end

    @doc """
    Tests that syntax errors are caught before network calls.
    This saves time by failing fast on obviously invalid URLs.
    """
    test "returns syntax error for malformed URL" do
      assert Validator.validate("not-a-url") == {:error, :missing_scheme}
    end

    @doc """
    Tests that DNS failures are caught before HTTP checks.
    This provides a clear error message about domain issues.
    """
    test "returns dns error for unresolvable domain" do
      assert Validator.validate("https://this-domain-does-not-exist.invalid/path") ==
               {:error, :dns_failed}
    end

    @doc """
    Tests that HTTP errors are caught and reported.
    This ensures only working URLs are shortened.
    """
    test "returns http error for failing URL" do
      assert Validator.validate("https://httpbin.org/status/500") == {:error, :http_failed}
    end

    @doc """
    Tests that non-string inputs are rejected.
    Provides a consistent interface for invalid input types.
    """
    test "rejects non-string input" do
      assert Validator.validate(nil) == {:error, :invalid_syntax}
    end
  end

  describe "error_message/1" do
    @doc """
    Tests that all error types have human-readable messages.
    These messages are shown to users, so they must be helpful.
    """
    test "returns human-readable messages for all error types" do
      assert Validator.error_message({:error, :invalid_syntax}) ==
               "The URL is not properly formatted"

      assert Validator.error_message({:error, :missing_scheme}) ==
               "URL must start with http:// or https://"

      assert Validator.error_message({:error, :missing_host}) ==
               "URL must include a domain name"

      assert Validator.error_message({:error, :invalid_scheme}) ==
               "Only http:// and https:// URLs are allowed"

      assert Validator.error_message({:error, :dns_failed}) ==
               "Could not find the domain. Check for typos."

      assert Validator.error_message({:error, :http_failed}) ==
               "The URL returned an error response"

      assert Validator.error_message({:error, :unreachable}) ==
               "Could not connect to the URL"
    end

    @doc """
    Tests that unknown errors have a fallback message.
    Prevents cryptic error displays for unexpected cases.
    """
    test "returns fallback message for unknown error" do
      assert Validator.error_message({:error, :unknown}) == "Unknown validation error"
    end
  end

  describe "logging" do
    @doc """
    Tests that successful validations do not produce log output.
    Successful operations should be silent to avoid log noise.
    Without this, logs would be flooded with successful requests.
    """
    @tag :flaky
    test "does not log on successful validation" do
      log =
        capture_log(fn ->
          Validator.validate("https://httpbin.org/status/200")
        end)

      assert log == ""
    end

    @doc """
    Tests that validation failures are logged with the URL and reason.
    Logs help identify abuse patterns and common user errors.
    Without this, operators would have no visibility into failed requests.
    """
    test "logs validation failures with URL and reason" do
      log =
        capture_log(fn ->
          Validator.validate("not-a-valid-url")
        end)

      assert log =~ "URL validation failed"
      assert log =~ "reason=missing_scheme"
      assert log =~ "url=not-a-valid-url"
    end

    @doc """
    Tests that DNS failures are logged.
    DNS failures may indicate typos or malicious domains.
    Without this, we couldn't track patterns in invalid domains.
    """
    test "logs DNS validation failures" do
      log =
        capture_log(fn ->
          Validator.validate("https://this-domain-does-not-exist.invalid")
        end)

      assert log =~ "URL validation failed"
      assert log =~ "reason=dns_failed"
    end

    @doc """
    Tests that very long URLs are truncated in logs.
    Prevents log bloat from extremely long malicious URLs.
    Without this, a single bad request could consume excessive log space.
    """
    test "truncates long URLs in logs" do
      long_url = "https://example.com/" <> String.duplicate("a", 300)

      log =
        capture_log(fn ->
          Validator.validate(long_url)
        end)

      assert log =~ "truncated"
      refute log =~ String.duplicate("a", 250)
    end
  end
end
