defmodule ShortyWeb.Api.UrlController do
  @moduledoc """
  JSON API controller for retrieving shortened URL information.

  Provides a programmatic interface for external tools and automation
  to query shortened URLs and their analytics. This enables:
  - Integration with monitoring systems
  - Bulk URL status checking
  - Analytics dashboards
  - CLI tools and scripts

  Unlike the redirect endpoint which issues HTTP redirects, this API
  returns JSON data about the URL including its destination and usage stats.

  All API requests are logged for monitoring and debugging.
  """

  use ShortyWeb, :controller

  require Logger

  alias Shorty.Urls

  @doc """
  Returns JSON data for a shortened URL including its long URL and analytics.

  Returns 200 with URL data if found, 404 if the slug doesn't exist.

  ## Response Format

  Success (200):
      {
        "data": {
          "short_slug": "abc123XY",
          "long_url": "https://example.com/...",
          "created_at": "2026-01-06T12:00:00Z",
          "analytics": {
            "click_count": 42,
            "last_clicked_at": "2026-01-06T14:30:00Z"
          }
        }
      }

  Not Found (404):
      {
        "errors": {
          "detail": "Not Found"
        }
      }
  """
  @spec show(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def show(conn, %{"slug" => slug}) do
    case Urls.get_by_slug(slug) do
      nil ->
        Logger.debug("API 404: slug=#{slug} ip=#{format_ip(conn)}")

        conn
        |> put_status(:not_found)
        |> put_view(json: ShortyWeb.ErrorJSON)
        |> render(:"404")

      url ->
        analytics = Urls.get_analytics(url.id)
        Logger.debug("API request: slug=#{slug} url_id=#{url.id} ip=#{format_ip(conn)}")

        conn
        |> put_status(:ok)
        |> json(%{
          data: %{
            short_slug: url.short_slug,
            long_url: url.long_url,
            created_at: url.inserted_at,
            analytics: format_analytics(analytics)
          }
        })
    end
  end

  @spec format_analytics(Shorty.Urls.Analytics.t() | nil) :: map()
  defp format_analytics(nil) do
    %{
      click_count: 0,
      last_clicked_at: nil
    }
  end

  defp format_analytics(analytics) do
    %{
      click_count: analytics.click_count,
      last_clicked_at: analytics.last_clicked_at
    }
  end

  @spec format_ip(Plug.Conn.t()) :: String.t()
  defp format_ip(conn) do
    %{address: address} = Plug.Conn.get_peer_data(conn)
    address |> Tuple.to_list() |> Enum.join(".")
  end
end
