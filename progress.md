# Progress Log

## 2026-01-06

### Phase 1: Database Layer - COMPLETE

Completed the foundational database layer for the URL shortener:

**Implemented:**
- Created `Shorty.Urls.Url` schema with:
  - `long_url` field (text, unique, required)
  - `short_slug` field (varchar(10), unique, required)
  - Automatic timestamps (created_at only)
  - Unique constraints enforced at schema level

- Created `Shorty.Urls.Analytics` schema with:
  - Foreign key reference to urls table (cascade delete)
  - `click_count` field (integer, default 0)
  - `last_clicked_at` field (optional timestamp)
  - Automatic timestamps (created_at only)
  - One-to-one relationship enforced via unique index on url_id

- Database migrations (`20260106030015_create_urls_table.exs`):
  - urls table with proper indexes on short_slug and long_url
  - analytics table with cascade delete and one-to-one constraint
  - All uniqueness constraints in place

- Comprehensive test suite (9 tests):
  - URL creation and field validation
  - Long URL canonicalization enforcement
  - Short slug uniqueness enforcement
  - URL retrieval by short_slug and long_url
  - Analytics creation and click count updates
  - Last clicked timestamp updates
  - One-to-one relationship enforcement

**Test Results:** All 9 tests passing
**Code Quality:** Credo ✓, Dialyzer ✓, Formatted ✓

**Next Steps:** Implement Phase 2 (URL validation, slug generation, canonicalization)

### Phase 2: URL Validation Module - COMPLETE

Implemented the URL validation module (`Shorty.Urls.Validator`):

**Implemented:**
- Three-stage validation pipeline:
  1. **Syntax check** - Validates URL structure, scheme (http/https only), and host presence
  2. **DNS resolution** - Uses `:inet.gethostbyname/1` to verify domain exists
  3. **HTTP response verification** - Uses Req to confirm URL responds with 200-399 status

- Error handling with human-readable messages for each failure mode:
  - `:invalid_syntax`, `:missing_scheme`, `:missing_host`, `:invalid_scheme`
  - `:dns_failed`, `:http_failed`, `:unreachable`

- Helper functions for partial validation:
  - `validate_syntax/1` - Quick syntax check without network calls
  - `validate_dns/1` - DNS resolution only
  - `validate_http/1` - HTTP response check only
  - `error_message/1` - Human-readable error messages for UI

- Comprehensive test suite (24 tests):
  - Syntax validation for valid/invalid URLs
  - DNS resolution for resolvable/unresolvable hosts
  - HTTP response validation for various status codes
  - Full pipeline integration tests
  - Error message formatting tests

**Test Results:** All 39 tests passing (15 existing + 24 new)
**Code Quality:** Credo ✓, Dialyzer ✓ (dev), Formatted ✓

**Note:** Test environment dialyzer shows false positives for ExUnit internals - pre-existing issue, not related to this implementation.

**Next Steps:** Implement deterministic slug generation (hash + base62 encoding)

### Phase 2: Slug Generation - COMPLETE

Implemented the deterministic slug generator (`Shorty.Urls.SlugGenerator`):

**Implemented:**
- SHA-256 hashing of long URLs for deterministic slug generation
- Base62 encoding (0-9, A-Z, a-z) for URL-safe, readable slugs
- 8-character slug length (~47 bits of entropy, 62^8 possibilities)
- Collision resolution via deterministic salt parameter
- Same URL always produces the same slug (canonicalization requirement)

**API:**
- `generate/1` - Generate slug from URL
- `generate/2` - Generate slug with salt option for collision resolution
- `base62_encode/1` - Convert integer to base62 string (exposed for testing)

**Comprehensive test suite (10 tests):**
- Deterministic: same URL → same slug
- Different URLs → different slugs
- Slug length between 8-10 characters
- Base62 character set validation
- Salted collision resolution produces different slugs
- Salted generation is still deterministic
- Base62 encoding correctness

**Test Results:** All 49 tests passing
**Code Quality:** Credo ✓, Dialyzer ✓, Formatted ✓

**Next Steps:** Handle collisions deterministically, implement canonicalization

### Phase 2: Collision Handling - COMPLETE

Implemented deterministic collision handling via the `Shorty.Urls` context module:

**Implemented:**
- Created `Shorty.Urls` context module as the public API for URL operations
- `create_short_url/1` - Creates or retrieves a shortened URL with collision handling
- `get_by_slug/1` - Retrieves URL by short slug (for redirects)
- `get_by_long_url/1` - Retrieves URL by long URL (for canonicalization checks)
- `get_analytics/1` - Retrieves analytics for a URL
- `record_click/1` - Atomically increments click count and updates last_clicked_at

**Collision Resolution Strategy:**
- Tries to insert URL with slug generated from `SlugGenerator.generate(url)`
- On slug collision (different URL, same slug): retries with `salt: 1`, `salt: 2`, etc.
- On long_url conflict (same URL exists): returns existing record (canonicalization)
- Maximum 10 collision attempts before returning `:max_collisions_exceeded` error

**Type Definitions Added:**
- Added `@type t` to `Shorty.Urls.Url` schema for Dialyzer
- Added `@type t` to `Shorty.Urls.Analytics` schema for Dialyzer

**Comprehensive test suite (13 tests):**
- Same long URL returns same short URL (canonicalization)
- Generates expected slug from SlugGenerator
- Different long URLs get different short URLs
- Resolves slug collision with incrementing salt
- Collision resolution is deterministic across calls
- Handles multiple consecutive collisions
- get_by_slug returns URL or nil
- get_by_long_url returns URL or nil
- record_click creates analytics on first click
- record_click increments count on subsequent clicks
- record_click updates last_clicked_at timestamp

**Test Results:** All 62 tests passing
**Code Quality:** Credo ✓, Dialyzer ✓ (dev), Formatted ✓

**Next Steps:** Implement canonicalization (same long URL → same short slug) - NOTE: This is now effectively complete via the `create_short_url/1` function which returns existing URLs for duplicate long_urls.

### Phase 3: Redirect Handling - COMPLETE

Implemented the redirect controller (`ShortyWeb.RedirectController`):

**Implemented:**
- Created `GET /:slug` route in the router to handle short URL redirects
- Created `ShortyWeb.RedirectController` with `show/2` action:
  - Looks up URL by slug using `Shorty.Urls.get_by_slug/1`
  - Records click analytics using `Shorty.Urls.record_click/1`
  - Issues HTTP 302 (Found) redirect to the original long URL
  - Returns 404 Not Found for non-existent slugs

**Design Decisions:**
- Uses 302 (Found) instead of 301 (Permanent) redirect because:
  - 301s are cached aggressively by browsers
  - Would bypass click counting since browser wouldn't contact server
  - 302 ensures every click is tracked for accurate analytics

**Comprehensive test suite (5 tests):**
- Redirects to long URL when slug exists (302 status + correct Location header)
- Returns 404 when slug does not exist
- Increments click count on redirect
- Updates last_clicked_at timestamp on redirect
- Creates analytics record on first click

**Test Results:** All 67 tests passing
**Code Quality:** Credo ✓, Dialyzer ✓ (dev), Formatted ✓

**Next Steps:** Implement Phase 4 (LiveView frontend with input, submit, result display)

### Phase 4: Frontend (LiveView + Tailwind) - PARTIAL

Implemented the main LiveView page (`ShortyWeb.HomeLive`):

**Implemented:**
- Created `ShortyWeb.HomeLive` LiveView module:
  - Input field for long URL with placeholder text
  - Submit button with loading state indicator
  - Form handling via `phx-submit` and `phx-change` events
  - Success state showing the generated short URL
  - Error state with human-readable validation messages
  - Copy-to-clipboard button using JavaScript hook
  - Analytics display (click count, last clicked timestamp)
  - Responsive layout with Tailwind CSS
  - ARIA labels for accessibility

- Updated router to serve HomeLive at `/` instead of PageController
- Added Clipboard JavaScript hook in `assets/js/app.js`
- Form state management: idle → loading → success/error

**Design Decisions:**
- Uses `send(self(), ...)` pattern for async URL validation to avoid blocking the LiveView
- Shows loading state during URL validation (which includes DNS and HTTP checks)
- Analytics are fetched immediately after URL creation to show initial counts
- Uses `to_form/2` for proper Phoenix 1.8 form handling

**Integration test suite (8 tests):**
- Page renders with correct UI elements
- No result/error containers initially
- Accessibility attributes present
- Form validation event handling
- Error display for invalid URL syntax
- Error display for missing scheme
- Error display for non-http schemes
- State transitions during submission

**Test Results:** All 75 tests passing
**Code Quality:** Credo ✓, Dialyzer ✓, Formatted ✓

**Remaining Phase 4 Items:**
- [x] Add live feedback for URL validation (real-time validation as user types)

**Next Steps:** Proceed to Phase 5 (Rate Limiting) or Phase 6 (Local Deployment)

### Phase 4: Live URL Validation Feedback - COMPLETE

Implemented real-time syntax validation feedback as the user types:

**Implemented:**
- Added `phx-debounce="300"` to URL input to avoid excessive validation calls
- Updated `handle_event("validate", ...)` to perform syntax-only validation (no network calls)
- Added `:validation_error` and `:url_valid` assigns to track live validation state
- Visual feedback with Tailwind CSS:
  - `input-success` class when URL syntax is valid
  - `input-error` class when URL syntax is invalid
- Inline error message below input with `validation-hint` ID
- ARIA attributes for accessibility:
  - `aria-invalid` when validation error exists
  - `aria-describedby="validation-hint"` for screen reader support

**Design Decisions:**
- Syntax-only validation during typing (no DNS/HTTP checks) for instant feedback
- Full validation (including DNS and HTTP) only on form submission
- 300ms debounce to balance responsiveness with performance
- Clearing input resets to neutral state (no success/error styling)

**New test suite (5 tests):**
- Shows success indicator for valid URL syntax
- Shows error for URL without scheme while typing
- Shows error for invalid scheme while typing
- Clears validation state when input is emptied
- Sets aria-invalid when there is a validation error

**Test Results:** All 80 tests passing (75 existing + 5 new)
**Code Quality:** Credo ✓, Dialyzer ✓, Formatted ✓

**Next Steps:** Implement Phase 5 (Rate Limiting) or Phase 6 (Local Deployment)
