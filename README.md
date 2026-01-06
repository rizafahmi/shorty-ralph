# Shorty - URL Shortener

A public, zero-friction URL shortener built with Elixir, Phoenix LiveView, and PostgreSQL. Paste a URL, get a permanent short link instantly.

## Features

- **Instant URL shortening** - Paste and shorten in one click
- **Canonicalization** - Same long URL always produces the same short URL
- **Permanent links** - Short URLs never expire
- **URL validation** - Validates syntax, DNS resolution, and HTTP response
- **Click analytics** - Tracks click count and last clicked timestamp
- **Real-time feedback** - Live validation as you type
- **Copy to clipboard** - One-click copy functionality
- **Rate limiting** - ETS-based protection against abuse
- **Responsive design** - Mobile-friendly UI with Tailwind CSS

## Tech Stack

- **Elixir 1.18** + **Phoenix 1.8** + **Phoenix LiveView**
- **PostgreSQL** for data persistence
- **Tailwind CSS** for styling
- **Bandit** as the HTTP server

## Quick Start

### Prerequisites

- Elixir 1.18+
- PostgreSQL 14+
- Node.js (for asset compilation)

### Development Setup

```bash
# Clone and setup
git clone <repo-url>
cd shorty
mix setup

# Start the server
mix phx.server
```

Visit [localhost:4000](http://localhost:4000) to use the application.

### Running Tests

```bash
# Run all tests
mix test

# Run with coverage
mix test --cover

# Run a specific test file
mix test test/shorty/urls_test.exs
```

### Code Quality

```bash
# Format code
mix format

# Static analysis
mix credo

# Type checking
mix dialyzer

# Run all checks (recommended before committing)
mix precommit
```

## Docker/Podman Deployment

### Using Podman Compose

```bash
# Start PostgreSQL first
podman-compose up -d postgres

# Run database migrations
podman-compose run --rm app mix ecto.setup

# Start all services
podman-compose up -d

# View logs
podman-compose logs -f

# Stop services
podman-compose down
```

The application will be available at [localhost:4000](http://localhost:4000).

### Environment Variables

| Variable | Description | Default |
|----------|-------------|---------|
| `DATABASE_URL` | PostgreSQL connection URL | Required in production |
| `SECRET_KEY_BASE` | Secret for signing (min 64 bytes) | Required in production |
| `PHX_HOST` | Hostname for URL generation | `localhost` |
| `PORT` | HTTP port | `4000` |
| `POOL_SIZE` | Database connection pool size | `10` |

Generate a secret key:

```bash
mix phx.gen.secret
```

## Project Structure

```
lib/
├── shorty/                    # Business logic
│   ├── urls/                  # URL domain
│   │   ├── analytics.ex       # Analytics schema
│   │   ├── slug_generator.ex  # Deterministic slug generation
│   │   ├── url.ex             # URL schema
│   │   └── validator.ex       # URL validation (syntax, DNS, HTTP)
│   ├── urls.ex                # URLs context (public API)
│   └── rate_limiter.ex        # ETS-based rate limiting
├── shorty_web/                # Web layer
│   ├── controllers/           # HTTP controllers
│   │   └── redirect_controller.ex  # Short URL redirects
│   └── live/
│       └── home_live.ex       # Main LiveView page
└── shorty.ex
```

## How It Works

1. **URL Validation**: When a user submits a URL, the system validates:
   - Syntax (valid URL structure, http/https scheme)
   - DNS resolution (domain exists)
   - HTTP response (returns 2xx or 3xx status)

2. **Slug Generation**: Uses SHA-256 hash of the URL, encoded in Base62, producing 8-character slugs. Same URL always produces the same slug (canonicalization).

3. **Collision Handling**: If two different URLs produce the same slug (extremely rare), the system appends deterministic salts and regenerates.

4. **Redirects**: `GET /:slug` looks up the URL, increments analytics, and issues a 302 redirect.

## API Endpoints

| Method | Path | Description |
|--------|------|-------------|
| `GET` | `/` | Main page (LiveView) |
| `GET` | `/:slug` | Redirect to long URL |

## Rate Limiting

- Default: 60 requests per minute per IP
- Configurable via application config:

```elixir
config :shorty,
  rate_limit_max_requests: 60,
  rate_limit_window_seconds: 60
```

## Database Schema

### urls

| Column | Type | Description |
|--------|------|-------------|
| `id` | `SERIAL` | Primary key |
| `long_url` | `TEXT` | Original URL (unique) |
| `short_slug` | `VARCHAR(10)` | Short identifier (unique, indexed) |
| `inserted_at` | `TIMESTAMP` | Creation time |

### analytics

| Column | Type | Description |
|--------|------|-------------|
| `url_id` | `INT` | Foreign key to urls (primary key) |
| `click_count` | `INT` | Total redirects |
| `last_clicked_at` | `TIMESTAMP` | Last redirect time |

## License

MIT
