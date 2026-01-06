# Implementation Plan (Updated)

## Phase 1: Database Layer
- [x] Implement `urls` table schema with unique constraints
- [x] Implement `analytics` table schema
- [x] Add database migration scripts (Ecto migrations)
- [x] Write unit tests for DB operations (insert, fetch, update analytics)
- [x] Implement indexing on `short_slug` for fast redirect lookups
- [ ] Verify WAL mode and single-node setup

## Phase 2: URL Logic
- [x] Implement URL validation module:
      - Syntax check
      - DNS resolution
      - HTTP response verification
- [x] Implement deterministic slug generation (hash + base62 encoding)
- [x] Handle collisions deterministically
- [x] Implement canonicalization: same long URL → same short slug
- [ ] Write unit tests for validation and slug generation

## Phase 3: Redirect Handling & Minimal Routes
- [ ] Implement `GET /:short_slug` route to redirect to long URL
- [ ] Increment `click_count` and update `last_clicked_at` in `analytics`
- [ ] Add error handling for missing or invalid slugs
- [ ] (Optional) Minimal JSON endpoints for future automation:
      - GET /api/urls/:short_slug → returns long_url + stats
- [ ] Write integration tests for redirect and optional endpoints

## Phase 4: Frontend (LiveView + Tailwind)
- [ ] Implement main page with input field, submit button, and result display
- [ ] Add live feedback for URL validation
- [ ] Add copy-to-clipboard functionality
- [ ] Display minimal analytics (click count, last clicked)
- [ ] Ensure responsive layout and accessibility
- [ ] Write integration tests for LiveView interactions

## Phase 5: Abuse & Rate Limiting
- [ ] Implement basic rate-limiting per IP on URL creation
- [ ] Add logging for rejected/invalid URLs
- [ ] Monitor potential abuse scenarios manually in v1

## Phase 6: Local Deployment with Podman/Docker Compose
- [ ] Create Dockerfile for Phoenix + PostgreSQL
- [ ] Create Podman Compose file to run both containers on localhost
- [ ] Configure environment variables for DB connection
- [ ] Test local deployment: LiveView page, redirects, analytics
- [ ] Verify DB persistence across container restarts

## Phase 7: Testing & Polish
- [ ] Write unit tests for all modules (URL logic, DB operations, analytics)
- [ ] Write end-to-end tests: create → redirect → analytics increment
- [ ] Ensure >=90% test coverage
- [ ] Add logging throughout
- [ ] Update README with usage instructions and project overview
- [ ] Manual testing: create short URL, redirect, check analytics
