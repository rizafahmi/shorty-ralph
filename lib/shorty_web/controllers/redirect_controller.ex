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
  """

  use ShortyWeb, :controller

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
        conn
        |> put_status(:not_found)
        |> put_view(ShortyWeb.ErrorHTML)
        |> render(:"404")

      url ->
        Urls.record_click(url.id)

        conn
        |> put_status(:found)
        |> redirect(external: url.long_url)
    end
  end
end
