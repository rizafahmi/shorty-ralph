# Progress Log

## 2026-01-06

## 2026-01-10
- Implemented the database schema for `urls` and `analytics` tables.
- Created the Ecto migration and schema modules.
- Set up the database and ran the initial migration.
- Added instructions on how to set up the development environment to AGENTS.md.
- Implemented URL validation logic, including syntax, DNS, and HTTP checks.
- Wrote unit tests for the URL validation.
- Refactored database and manager modules to pass linter checks.
- Configured Finch as the HTTP client.
- Updated the project plan to reflect the completed work.
- Noted persistent Dialyzer issues to be addressed later.
- Implemented deterministic slug generation with Base62 encoding.
- Added unit tests for slug generation covering determinism, length, and uniqueness.
- Fixed `create_url` function return value and error handling.
- Resolved timestamp comparison issues in `increment_click_count` test.
- Corrected `@type t` inconsistencies in `Shorty.Url` and `Shorty.Analytic` schemas.
- Addressed Credo warning by refactoring `create_url` from `with` to `case`.
- Implemented URL canonicalization to ensure the same long URL always maps to the same short URL.
- Added deterministic collision handling for short slugs by using a salted hashing approach.
- Refactored `UrlManager` to use a `find_or_create_url` pattern, improving logic and testability.
- Updated `UrlManagerTest` to validate new canonicalization and collision handling features.
- Fixed a bug in changeset error inspection that was causing test failures.