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
