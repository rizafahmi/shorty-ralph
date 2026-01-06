defmodule ShortyWeb.HomeLive do
  @moduledoc """
  Main page LiveView for the URL shortener.

  Provides a zero-friction interface for users to shorten URLs. The LiveView
  handles URL validation, slug generation, and displays the resulting short URL
  with a copy-to-clipboard button.

  This is the primary user-facing interface and must be fast, responsive, and
  accessible. Error states are shown inline for immediate feedback.

  Live validation provides real-time syntax feedback as the user types, using
  debouncing to avoid excessive validation calls. Full validation (including
  DNS and HTTP checks) only runs on form submission.

  Rate limiting and validation errors are logged to help identify abuse patterns.
  """
  use ShortyWeb, :live_view

  require Logger

  alias Shorty.RateLimiter
  alias Shorty.Urls
  alias Shorty.Urls.Validator

  @type state :: :idle | :loading | :success | :error

  @doc false
  @impl true
  @spec mount(map(), map(), Phoenix.LiveView.Socket.t()) :: {:ok, Phoenix.LiveView.Socket.t()}
  def mount(_params, _session, socket) do
    form = to_form(%{"url" => ""}, as: :shorten)
    client_ip = get_connect_info(socket, :peer_data)[:address] || {127, 0, 0, 1}

    {:ok,
     socket
     |> assign(:page_title, "Shorty - URL Shortener")
     |> assign(:form, form)
     |> assign(:state, :idle)
     |> assign(:short_url, nil)
     |> assign(:error_message, nil)
     |> assign(:analytics, nil)
     |> assign(:validation_error, nil)
     |> assign(:url_valid, false)
     |> assign(:client_ip, client_ip)}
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
            class={input_class(@validation_error, @url_valid)}
            autocomplete="off"
            aria-label="URL to shorten"
            aria-invalid={@validation_error != nil}
            aria-describedby={@validation_error && "validation-hint"}
            phx-debounce="300"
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
        <p
          :if={@validation_error}
          id="validation-hint"
          class="text-error text-sm mt-1"
          role="alert"
        >
          <.icon name="hero-exclamation-triangle-mini" class="size-4 inline-block mr-1" />
          {@validation_error}
        </p>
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

  @doc """
  Handles live validation as the user types.

  Only performs syntax validation (no network calls) for fast feedback.
  Debounced via phx-debounce on the input to avoid excessive calls.
  """
  @impl true
  @spec handle_event(String.t(), map(), Phoenix.LiveView.Socket.t()) ::
          {:noreply, Phoenix.LiveView.Socket.t()}
  def handle_event("validate", %{"shorten" => %{"url" => url}}, socket) do
    socket = validate_url_syntax(socket, url)
    {:noreply, socket}
  end

  @doc false
  @impl true
  def handle_event("shorten", %{"shorten" => %{"url" => url}}, socket) do
    case RateLimiter.check_rate(socket.assigns.client_ip) do
      :ok ->
        socket =
          socket
          |> assign(:state, :loading)
          |> assign(:validation_error, nil)

        send(self(), {:shorten_url, url})
        {:noreply, socket}

      {:error, :rate_limited} ->
        Logger.warning(
          "Rate limit exceeded: client_ip=#{format_ip(socket.assigns.client_ip)} url=#{truncate_url(url)}"
        )

        {:noreply,
         socket
         |> assign(:state, :error)
         |> assign(:error_message, "Too many requests. Please wait a moment and try again.")
         |> assign(:short_url, nil)
         |> assign(:analytics, nil)}
    end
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

  @spec input_class(String.t() | nil, boolean()) :: String.t()
  defp input_class(validation_error, url_valid) do
    base = "input input-bordered join-item flex-1 w-full"

    cond do
      validation_error != nil -> base <> " input-error"
      url_valid -> base <> " input-success"
      true -> base
    end
  end

  @spec validate_url_syntax(Phoenix.LiveView.Socket.t(), String.t()) ::
          Phoenix.LiveView.Socket.t()
  defp validate_url_syntax(socket, url) when byte_size(url) == 0 do
    socket
    |> assign(:validation_error, nil)
    |> assign(:url_valid, false)
  end

  defp validate_url_syntax(socket, url) do
    case Validator.validate_syntax(url) do
      :ok ->
        socket
        |> assign(:validation_error, nil)
        |> assign(:url_valid, true)

      {:error, _reason} = error ->
        socket
        |> assign(:validation_error, Validator.error_message(error))
        |> assign(:url_valid, false)
    end
  end

  @spec format_ip(tuple() | String.t()) :: String.t()
  defp format_ip(ip) when is_tuple(ip) do
    ip
    |> Tuple.to_list()
    |> Enum.join(".")
  end

  defp format_ip(ip) when is_binary(ip), do: ip
  defp format_ip(_), do: "unknown"

  @spec truncate_url(String.t()) :: String.t()
  defp truncate_url(url) when byte_size(url) > 100 do
    String.slice(url, 0, 100) <> "...[truncated]"
  end

  defp truncate_url(url), do: url
end
