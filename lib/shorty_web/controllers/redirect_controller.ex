defmodule ShortyWeb.RedirectController do
  @moduledoc """
  Handles HTTP redirects for shortened URLs.

  This controller is the core of the URL shortener's redirect functionality.
  When a user visits a short URL (e.g., /abc123XY), this controller:
  1. Looks up the original long URL in the database
  2. Records the click for analytics (increment count, update timestamp)
  3. Issues an HTTP 302 redirect to the original URL

  The redirect uses 302 (Found) rather than 301 (Permanent) because:
  - We want browsers to always check with us for analytics tracking
  - 301s are cached aggressively and would bypass our click counting

  All redirect attempts are logged for monitoring and debugging.
  """

  use ShortyWeb, :controller

  require Logger

  alias Shorty.Urls

  @doc """
  Redirects a short slug to its original long URL.

  Performs a database lookup, records the click for analytics,
  and issues a 302 redirect to the original URL.

  Returns a 404 error if the slug doesn't exist.
  """
  @spec show(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def show(conn, %{"slug" => slug}) do
    case Urls.get_by_slug(slug) do
      nil ->
        Logger.info("Redirect 404: slug=#{slug} ip=#{format_ip(conn)}")

        conn
        |> put_status(:not_found)
        |> put_view(ShortyWeb.ErrorHTML)
        |> render(:"404")

      url ->
        Urls.record_click(url.id)
        Logger.info("Redirect: slug=#{slug} url_id=#{url.id} ip=#{format_ip(conn)}")

        conn
        |> put_status(:found)
        |> redirect(external: url.long_url)
    end
  end

  @spec format_ip(Plug.Conn.t()) :: String.t()
  defp format_ip(conn) do
    case Plug.Conn.get_peer_data(conn) do
      %{address: address} when is_tuple(address) ->
        address |> Tuple.to_list() |> Enum.join(".")

      _ ->
        "unknown"
    end
  end
end
