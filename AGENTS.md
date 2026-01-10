# Agent Instructions

## Building and Testing

To setup the project, run the following commands:

1.  Start the database: `podman-compose up -d`
2.  Install dependencies and run migrations: `mix setup`

To run tests:

- `mix test`

To check for code quality:

- `mix format`
- `mix credo`
- `mix dialyzer`