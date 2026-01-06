# Implementation Plan (Updated)

## Phase 1: Database Layer
- [x] Implement `urls` table schema with unique constraints
- [x] Implement `analytics` table schema
- [x] Add database migration scripts (Ecto migrations)
- [x] Write unit tests for DB operations (insert, fetch, update analytics)
- [x] Implement indexing on `short_slug` for fast redirect lookups
- [x] Verify WAL mode and single-node setup (PostgreSQL uses WAL by default; added queue/timeout configuration)

## Phase 2: URL Logic
- [x] Implement URL validation module:
      - Syntax check
      - DNS resolution
      - HTTP response verification
- [x] Implement deterministic slug generation (hash + base62 encoding)
- [x] Handle collisions deterministically
- [x] Implement canonicalization: same long URL → same short slug
- [x] Write unit tests for validation and slug generation

## Phase 3: Redirect Handling & Minimal Routes
- [x] Implement `GET /:short_slug` route to redirect to long URL
- [x] Increment `click_count` and update `last_clicked_at` in `analytics`
- [x] Add error handling for missing or invalid slugs
- [x] (Optional) Minimal JSON endpoints for future automation:
      - GET /api/urls/:short_slug → returns long_url + stats
- [x] Write integration tests for redirect and optional endpoints

## Phase 4: Frontend (LiveView + Tailwind)
- [x] Implement main page with input field, submit button, and result display
- [x] Add live feedback for URL validation
- [x] Add copy-to-clipboard functionality
- [x] Display minimal analytics (click count, last clicked)
- [x] Ensure responsive layout and accessibility
- [x] Write integration tests for LiveView interactions

## Phase 5: Abuse & Rate Limiting
- [x] Implement basic rate-limiting per IP on URL creation
- [x] Add logging for rejected/invalid URLs
- [ ] Monitor potential abuse scenarios manually in v1

## Phase 6: Local Deployment with Podman/Docker Compose
- [x] Create Dockerfile for Phoenix + PostgreSQL
- [x] Create Podman Compose file to run both containers on localhost
- [x] Configure environment variables for DB connection
- [x] Add health check endpoints for container orchestration (GET /health, GET /health/ready)
- [x] Fix Dockerfile to install curl in runner stage for healthcheck
- [ ] Test local deployment: LiveView page, redirects, analytics
- [ ] Verify DB persistence across container restarts

## Phase 7: Testing & Polish
- [x] Write unit tests for all modules (URL logic, DB operations, analytics) - RateLimiter coverage improved from 68% to 91%
- [x] Write end-to-end tests: create → redirect → analytics increment
- [x] Ensure >=90% test coverage
- [x] Add logging throughout
- [x] Update README with usage instructions and project overview
- [ ] Manual testing: create short URL, redirect, check analytics
