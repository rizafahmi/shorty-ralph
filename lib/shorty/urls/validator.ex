defmodule Shorty.Urls.Validator do
  @moduledoc """
  Validates URLs before they can be shortened.

  This module exists to ensure that only legitimate, reachable URLs are stored
  in the system. By validating at creation time, we prevent storing broken links
  and reduce abuse potential from malicious actors submitting invalid URLs.

  Validation is performed in three stages:
  1. Syntax check - ensures the URL is well-formed with a valid scheme and host
  2. DNS resolution - confirms the host actually exists
  3. HTTP response - verifies the URL responds with a success status (200-399)

  All validation failures are logged to help identify abuse patterns and
  common user errors for future UX improvements.
  """

  require Logger

  @type validation_error ::
          {:error, :invalid_syntax}
          | {:error, :missing_scheme}
          | {:error, :missing_host}
          | {:error, :invalid_scheme}
          | {:error, :dns_failed}
          | {:error, :http_failed}
          | {:error, :unreachable}

  @type validation_result :: :ok | validation_error()

  @allowed_schemes ["http", "https"]
  @http_timeout 10_000

  @doc """
  Validates a URL by checking syntax, DNS resolution, and HTTP response.

  Returns `:ok` if the URL is valid and reachable, or an error tuple describing
  what validation step failed.

  ## Examples

      iex> Shorty.Urls.Validator.validate("https://example.com")
      :ok

      iex> Shorty.Urls.Validator.validate("not-a-url")
      {:error, :missing_scheme}

      iex> Shorty.Urls.Validator.validate("https://nonexistent.invalid")
      {:error, :dns_failed}
  """
  @spec validate(String.t()) :: validation_result()
  def validate(url) when is_binary(url) do
    result =
      with :ok <- validate_syntax(url),
           {:ok, parsed} <- parse_url(url),
           :ok <- validate_dns(parsed.host) do
        validate_http(url)
      end

    log_validation_result(url, result)
    result
  end

  def validate(invalid) do
    input_type =
      cond do
        is_nil(invalid) -> nil
        is_map(invalid) and Map.has_key?(invalid, :__struct__) -> invalid.__struct__
        is_map(invalid) -> :map
        is_list(invalid) -> :list
        is_integer(invalid) -> :integer
        true -> :other
      end

    Logger.warning("URL validation attempted with non-string input: type=#{inspect(input_type)}")

    {:error, :invalid_syntax}
  end

  @doc """
  Validates only the URL syntax without network checks.

  Useful for quick client-side validation before attempting network validation.
  """
  @spec validate_syntax(String.t()) :: validation_result()
  def validate_syntax(url) when is_binary(url) do
    case parse_url(url) do
      {:ok, _parsed} -> :ok
      error -> error
    end
  end

  def validate_syntax(_), do: {:error, :invalid_syntax}

  @doc """
  Validates that a hostname can be resolved via DNS.

  This catches typos in domain names and ensures the target server exists.
  """
  @spec validate_dns(String.t()) :: validation_result()
  def validate_dns(host) when is_binary(host) do
    host_charlist = String.to_charlist(host)

    case :inet.gethostbyname(host_charlist) do
      {:ok, _hostent} -> :ok
      {:error, _reason} -> {:error, :dns_failed}
    end
  end

  def validate_dns(_), do: {:error, :invalid_syntax}

  @doc """
  Validates that the URL responds with a success HTTP status (200-399).

  Uses a HEAD request first for efficiency, falling back to GET if HEAD is not
  supported. This confirms the URL is not just DNS-resolvable but actually serves
  content.
  """
  @spec validate_http(String.t()) :: validation_result()
  def validate_http(url) when is_binary(url) do
    request_opts = [
      connect_options: [timeout: @http_timeout],
      receive_timeout: @http_timeout,
      redirect: true,
      max_redirects: 5,
      retry: false
    ]

    case Req.head(url, request_opts) do
      {:ok, %Req.Response{status: status}} when status >= 200 and status < 400 ->
        :ok

      {:ok, %Req.Response{status: 405}} ->
        validate_http_get(url, request_opts)

      {:ok, %Req.Response{}} ->
        {:error, :http_failed}

      {:error, _reason} ->
        {:error, :unreachable}
    end
  end

  def validate_http(_), do: {:error, :invalid_syntax}

  @spec validate_http_get(String.t(), keyword()) :: validation_result()
  defp validate_http_get(url, request_opts) do
    case Req.get(url, request_opts) do
      {:ok, %Req.Response{status: status}} when status >= 200 and status < 400 ->
        :ok

      {:ok, %Req.Response{}} ->
        {:error, :http_failed}

      {:error, _reason} ->
        {:error, :unreachable}
    end
  end

  @spec parse_url(String.t()) :: {:ok, URI.t()} | validation_error()
  defp parse_url(url) do
    uri = URI.parse(url)

    cond do
      is_nil(uri.scheme) or uri.scheme == "" ->
        {:error, :missing_scheme}

      uri.scheme not in @allowed_schemes ->
        {:error, :invalid_scheme}

      is_nil(uri.host) or uri.host == "" ->
        {:error, :missing_host}

      true ->
        {:ok, uri}
    end
  end

  @doc """
  Returns a human-readable error message for a validation error.

  Used for displaying validation failures to users in the UI.
  """
  @spec error_message(validation_error()) :: String.t()
  def error_message({:error, :invalid_syntax}), do: "The URL is not properly formatted"
  def error_message({:error, :missing_scheme}), do: "URL must start with http:// or https://"
  def error_message({:error, :missing_host}), do: "URL must include a domain name"
  def error_message({:error, :invalid_scheme}), do: "Only http:// and https:// URLs are allowed"
  def error_message({:error, :dns_failed}), do: "Could not find the domain. Check for typos."
  def error_message({:error, :http_failed}), do: "The URL returned an error response"
  def error_message({:error, :unreachable}), do: "Could not connect to the URL"
  def error_message(_), do: "Unknown validation error"

  # Private helper to log validation results for monitoring and abuse detection

  @spec log_validation_result(String.t(), validation_result()) :: :ok
  defp log_validation_result(_url, :ok), do: :ok

  defp log_validation_result(url, {:error, reason}) do
    truncated_url = truncate_url(url)

    Logger.warning("URL validation failed: reason=#{reason} url=#{truncated_url}")

    :ok
  end

  @spec truncate_url(String.t()) :: String.t()
  defp truncate_url(url) when byte_size(url) > 200 do
    String.slice(url, 0, 200) <> "...[truncated]"
  end

  defp truncate_url(url), do: url
end
