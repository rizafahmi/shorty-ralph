defmodule ShortyWeb.HomeLive do
  @moduledoc """
  Main page LiveView for the URL shortener.

  Provides a zero-friction interface for users to shorten URLs. The LiveView
  handles URL validation, slug generation, and displays the resulting short URL
  with a copy-to-clipboard button.

  This is the primary user-facing interface and must be fast, responsive, and
  accessible. Error states are shown inline for immediate feedback.
  """
  use ShortyWeb, :live_view

  alias Shorty.Urls
  alias Shorty.Urls.Validator

  @type state :: :idle | :loading | :success | :error

  @doc false
  @impl true
  @spec mount(map(), map(), Phoenix.LiveView.Socket.t()) :: {:ok, Phoenix.LiveView.Socket.t()}
  def mount(_params, _session, socket) do
    form = to_form(%{"url" => ""}, as: :shorten)

    {:ok,
     socket
     |> assign(:page_title, "Shorty - URL Shortener")
     |> assign(:form, form)
     |> assign(:state, :idle)
     |> assign(:short_url, nil)
     |> assign(:error_message, nil)
     |> assign(:analytics, nil)}
  end

  @doc false
  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash}>
      <div class="text-center mb-8">
        <h1 class="text-4xl font-bold mb-2">Shorty</h1>
        <p class="text-base-content/70">Paste a URL to create a permanent short link</p>
      </div>

      <.form
        for={@form}
        id="shorten-form"
        phx-submit="shorten"
        phx-change="validate"
        class="space-y-4"
      >
        <div class="join w-full">
          <.input
            field={@form[:url]}
            type="url"
            placeholder="https://example.com/your/long/url"
            class="input input-bordered join-item flex-1 w-full"
            autocomplete="off"
            aria-label="URL to shorten"
            required
          />
          <button
            type="submit"
            id="shorten-button"
            class={["btn btn-primary join-item", @state == :loading && "loading"]}
            disabled={@state == :loading}
            aria-label="Shorten URL"
          >
            <%= if @state == :loading do %>
              <span class="loading loading-spinner loading-sm"></span> Shortening...
            <% else %>
              Shorten
            <% end %>
          </button>
        </div>
      </.form>

      <div
        :if={@state == :error && @error_message}
        id="error-message"
        class="alert alert-error mt-4"
        role="alert"
      >
        <.icon name="hero-exclamation-circle" class="size-5" />
        <span>{@error_message}</span>
      </div>

      <div
        :if={@state == :success && @short_url}
        id="result-container"
        class="card bg-base-200 mt-6 p-6"
      >
        <h2 class="text-lg font-semibold mb-4">Your short URL is ready!</h2>

        <div class="flex items-center gap-2 mb-4">
          <input
            type="text"
            id="short-url-display"
            value={@short_url}
            readonly
            class="input input-bordered flex-1 font-mono text-primary"
            aria-label="Shortened URL"
          />
          <button
            type="button"
            id="copy-button"
            phx-hook="Clipboard"
            data-clipboard-text={@short_url}
            class="btn btn-primary"
            aria-label="Copy short URL to clipboard"
          >
            <.icon name="hero-clipboard-document" class="size-5" /> Copy
          </button>
        </div>

        <div :if={@analytics} class="stats stats-vertical sm:stats-horizontal shadow w-full">
          <div class="stat">
            <div class="stat-title">Total Clicks</div>
            <div id="click-count" class="stat-value">{@analytics.click_count}</div>
          </div>
          <div class="stat">
            <div class="stat-title">Last Clicked</div>
            <div id="last-clicked" class="stat-value text-sm">
              <%= if @analytics.last_clicked_at do %>
                {format_timestamp(@analytics.last_clicked_at)}
              <% else %>
                Never
              <% end %>
            </div>
          </div>
        </div>
      </div>
    </Layouts.app>
    """
  end

  @doc false
  @impl true
  def handle_event("validate", %{"shorten" => %{"url" => _url}}, socket) do
    {:noreply, socket}
  end

  @doc false
  @impl true
  def handle_event("shorten", %{"shorten" => %{"url" => url}}, socket) do
    socket = assign(socket, :state, :loading)
    send(self(), {:shorten_url, url})
    {:noreply, socket}
  end

  @doc false
  @impl true
  def handle_info({:shorten_url, url}, socket) do
    case validate_and_shorten(url) do
      {:ok, short_url, analytics} ->
        {:noreply,
         socket
         |> assign(:state, :success)
         |> assign(:short_url, short_url)
         |> assign(:analytics, analytics)
         |> assign(:error_message, nil)}

      {:error, message} ->
        {:noreply,
         socket
         |> assign(:state, :error)
         |> assign(:error_message, message)
         |> assign(:short_url, nil)
         |> assign(:analytics, nil)}
    end
  end

  @spec validate_and_shorten(String.t()) ::
          {:ok, String.t(), Shorty.Urls.Analytics.t() | nil} | {:error, String.t()}
  defp validate_and_shorten(url) do
    with :ok <- Validator.validate(url),
         {:ok, url_record} <- Urls.create_short_url(url) do
      short_url = build_short_url(url_record.short_slug)
      analytics = Urls.get_analytics(url_record.id)
      {:ok, short_url, analytics}
    else
      {:error, :max_collisions_exceeded} ->
        {:error, "Unable to generate a unique short URL. Please try again."}

      {:error, error_atom} when is_atom(error_atom) ->
        {:error, Validator.error_message({:error, error_atom})}

      {:error, %Ecto.Changeset{}} ->
        {:error, "An unexpected error occurred. Please try again."}
    end
  end

  @spec build_short_url(String.t()) :: String.t()
  defp build_short_url(slug) do
    ShortyWeb.Endpoint.url() <> "/" <> slug
  end

  @spec format_timestamp(DateTime.t()) :: String.t()
  defp format_timestamp(datetime) do
    Calendar.strftime(datetime, "%b %d, %Y %H:%M")
  end
end
