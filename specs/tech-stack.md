# Technical Stack Specification

## Language

Elixir 1.18.4

## Framework

Phoenix 1.18 (Backend + LiveView frontend)

## Frontend

- Phoenix LiveView for reactive UI
- Tailwind CSS for responsive styling

## Storage

PostgreSQL

- `urls` table for long → short mappings
- `analytics` table for click counts and last clicked timestamps
- Index on `short_slug` for fast redirect lookups
- Unique constraint on `long_url` to enforce canonicalization

## Testing

- ExUnit for unit tests
- Wallaby or similar for LiveView integration tests
- Coverage requirement: 90%+ for backend core logic

## Code Standards

- Elixir formatter (`mix format`)
- Dialyzer for type checking
- Functions must have explicit @spec types
- All DB queries parameterized to prevent SQL injection

## Project Structure

```
.
├── _build
├── assets
│   ├── css
│   ├── js
│   ├── tsconfig.json
│   └── vendor
├── config
│   ├── config.exs
│   ├── dev.exs
│   ├── prod.exs
│   ├── runtime.exs
│   └── test.exs
├── deps
├── lib
│   ├── shorty
│   ├── shorty.ex
│   ├── shorty_web
│   └── shorty_web.ex
├── mix.exs
├── mix.lock
├── podman-compose.yml
├── priv
│   ├── repo
│   └── static
├── README.md
└── test
    ├── shorty_web
    ├── support
    └── test_helper.exs

```

## Dependencies

```elixir
{:phoenix, "~> 1.8.1"},
{:phoenix_live_view, "~> 1.1.0"},
{:postgrex, ">= 0.0.0"},
{:ecto_sql, "~> 3.13"},
{:lazy_html, ">= 0.1.0", only: :test},
{:bandit, "~> 1.5"}
```
