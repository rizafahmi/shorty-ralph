defmodule Shorty.UrlValidator do
  @moduledoc """
  Provides functionality for validating URLs.

  The validation process includes:
  1. Syntax check to ensure the URL is well-formed.
  2. DNS check to ensure the domain is resolvable.
  3. HTTP check to ensure the URL is reachable and returns a success status.
  """

  @doc """
  Validates a URL through a series of checks.

  ## Parameters
  - `url_string`: The URL to validate.

  ## Returns
  - `{:ok, url_string}` if the URL is valid.
  - `{:error, reason}` if the URL is invalid, where `reason` is an atom
    representing the cause of failure (`:invalid_syntax`, `:invalid_scheme`,
    `:unresolvable_host`, or `:unreachable_url`).
  """
  @spec validate(String.t()) :: {:ok, String.t()} | {:error, atom()}
  def validate(url_string) do
    with {:ok, uri} <- check_syntax(url_string),
         :ok <- check_dns(uri),
         :ok <- check_http_response(uri) do
      {:ok, url_string}
    end
  end

  defp check_syntax(url_string) do
    uri = URI.parse(url_string)

    cond do
      uri.host in [nil, ""] or is_nil(uri.scheme) ->
        {:error, :invalid_syntax}

      uri.scheme not in ["http", "https"] ->
        {:error, :invalid_scheme}

      true ->
        {:ok, %URI{uri | path: url_string}}
    end
  end

  defp check_dns(%URI{host: host}) do
    # Erlang's :inet.gethostbyname/1 returns {:ok, hostent} or {:error, reason}
    case :inet.gethostbyname(to_charlist(host)) do
      {:ok, _} -> :ok
      {:error, :nxdomain} -> {:error, :unresolvable_host}
      # Other DNS errors
      {:error, _} -> {:error, :unresolvable_host}
    end
  end

  defp check_http_response(%URI{path: url}) do
    case Finch.build(:head, url) |> Finch.request(Shorty.Finch) do
      {:ok, %Finch.Response{status: status}} when status in 200..399 ->
        :ok

      _ ->
        # Finch doesn't automatically follow redirects, so we need to handle them.
        # For now, we will consider a redirect as a valid response,
        # without checking the final destination.
        case Finch.build(:head, url) |> Finch.request(Shorty.Finch) do
          {:ok, %Finch.Response{status: status}} when status in 300..399 ->
            :ok

          _ ->
            {:error, :unreachable_url}
        end
    end
  end
end
