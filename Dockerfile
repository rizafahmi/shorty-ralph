# Dockerfile for Shorty URL Shortener
#
# Multi-stage build for a production-ready Phoenix application.
# Stage 1 (builder): Compiles the Elixir release with all dependencies
# Stage 2 (runner): Minimal runtime image with only the compiled release
#
# This approach minimizes the final image size and attack surface while
# ensuring all build tools are available during compilation.

# =============================================================================
# Stage 1: Builder
# =============================================================================
FROM docker.io/hexpm/elixir:1.18.4-erlang-27.3.4-debian-bookworm-20250407-slim AS builder

# Install build dependencies
RUN apt-get update -y && apt-get install -y \
    build-essential \
    git \
    curl \
    && apt-get clean && rm -rf /var/lib/apt/lists/*

# Set build environment
ENV MIX_ENV=prod

WORKDIR /app

# Install hex and rebar
RUN mix local.hex --force && \
    mix local.rebar --force

# Copy dependency files first for better layer caching
COPY mix.exs mix.lock ./
RUN mix deps.get --only $MIX_ENV
RUN mkdir config

# Copy config files needed at compile time
COPY config/config.exs config/${MIX_ENV}.exs config/
RUN mix deps.compile

# Copy application source code
COPY lib lib
COPY priv priv
COPY assets assets

# Build assets (Tailwind CSS and esbuild)
RUN mix assets.deploy

# Compile the application
RUN mix compile

# Copy runtime config (needed for release)
COPY config/runtime.exs config/

# Build the release
RUN mix release

# =============================================================================
# Stage 2: Runner
# =============================================================================
FROM docker.io/debian:bookworm-slim AS runner

# Install runtime dependencies
# - libssl3: Required for HTTPS connections
# - libncurses6: Required for Erlang runtime
# - locales: Proper UTF-8 support
# - curl: Required for container health checks
RUN apt-get update -y && apt-get install -y \
    libssl3 \
    libncurses6 \
    locales \
    curl \
    && apt-get clean && rm -rf /var/lib/apt/lists/*

# Set locale to UTF-8
RUN sed -i '/en_US.UTF-8/s/^# //g' /etc/locale.gen && locale-gen
ENV LANG=en_US.UTF-8
ENV LANGUAGE=en_US:en
ENV LC_ALL=en_US.UTF-8

# Create non-root user for security
RUN useradd --create-home app
USER app

WORKDIR /home/app

# Copy the release from builder stage
COPY --from=builder --chown=app:app /app/_build/prod/rel/shorty ./

# Set runtime environment
ENV HOME=/home/app
ENV MIX_ENV=prod
ENV PHX_SERVER=true
ENV PORT=4000

# Expose the Phoenix port
EXPOSE 4000

# Health check for container orchestration
# Uses dedicated /health endpoint for lightweight liveness checks
HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
    CMD curl -f http://localhost:4000/health || exit 1

# Start the Phoenix server
CMD ["bin/shorty", "start"]
