defmodule Shorty.UrlValidatorTest do
  use ExUnit.Case, async: true
  alias Shorty.UrlValidator

  @doc """
  Tests that a valid and reachable URL passes all validation steps.
  This is the happy-path test, ensuring that legitimate URLs from users
  are correctly accepted. Without this test, we can't be confident that
  the basic functionality of the validator is working.
  """
  test "validate/1 with a valid URL" do
    assert UrlValidator.validate("http://example.com") == {:ok, "http://example.com"}
  end

  @doc """
  Tests that a URL with invalid syntax is rejected.
  This test is important to prevent malformed URLs from entering the system,
  which could cause errors in later processing or redirection. It ensures
  our initial syntax check is effective.
  """
  test "validate/1 with invalid URL syntax" do
    assert UrlValidator.validate("not a url") == {:error, :invalid_syntax}
    assert UrlValidator.validate("http://") == {:error, :invalid_syntax}
  end

  @doc """
  Tests that a URL with an unsupported scheme (e.g., FTP) is rejected.
  This test enforces the business rule that only HTTP and HTTPS URLs are
  allowed. If this test didn't exist, users could potentially create short
  links to resources that our system is not designed to handle.
  """
  test "validate/1 with an invalid scheme" do
    assert UrlValidator.validate("ftp://example.com") == {:error, :invalid_scheme}
  end

  @doc """
  Tests that a URL with a domain that cannot be resolved is rejected.
  This test is crucial for ensuring that we only shorten URLs that point
  to real, existing servers. Without it, we might accept and store links
  that are dead on arrival, providing a poor user experience.
  """
  test "validate/1 with an unresolvable host" do
    assert UrlValidator.validate("http://unresolvable-domain-that-does-not-exist.local") ==
             {:error, :unresolvable_host}
  end

  @doc """
  Tests that a URL that points to a non-existent page (404) is rejected.
  This test ensures that we are not just validating the domain, but also that
  the specific resource exists and is accessible. It prevents users from
  shortening broken links, improving the quality of the service.
  """
  test "validate/1 with an unreachable URL (404 Not Found)" do
    assert UrlValidator.validate("http://example.com/non-existent-page") ==
             {:error, :unreachable_url}
  end

  @doc """
  Tests that a URL that results in a server error (500) is rejected.
  Similar to the 404 test, this ensures that the resource is not only present
  but also served correctly. It prevents linking to pages that are currently
  experiencing server-side issues.
  """
  test "validate/1 with an unreachable URL (500 Internal Server Error)" do
    # This URL is known to return a 500 status code
    assert UrlValidator.validate("http://httpstat.us/500") == {:error, :unreachable_url}
  end

  @doc """
  Tests that a URL that redirects is considered valid.
  Many valid web pages use redirects. This test ensures we follow them and
  correctly validate the final destination, which is a common and important
  use case on the web.
  """
  test "validate/1 with a URL that redirects" do
    # httpbin.org/redirect-to redirects to the given URL
    assert UrlValidator.validate("http://httpbin.org/redirect-to?url=http://example.com") ==
             {:ok, "http://httpbin.org/redirect-to?url=http://example.com"}
  end
end
