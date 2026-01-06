# URL Generation Specification

## Slug Generation
- Deterministic hash function (e.g., SHA-256) on `long_url`
- Base62 or similar encoding for 8–10 character readable slug
- Ensure collisions are handled deterministically (append small salt if necessary)
- Same long URL always maps to same short slug

## Operations

### Create Link
1. Validate URL:
   - Syntax check
   - DNS resolution
   - HTTP response verification (200-level)
2. Generate slug
3. Insert into `urls` table if not already present
4. Return short URL to user

### Redirect Link
1. Lookup slug in `urls` table
2. Increment `click_count` and update `last_clicked_at` in `analytics`
3. Perform HTTP redirect to `long_url`

## Error Handling
- Invalid URLs rejected with inline error message
- Collision detected: append deterministic salt and regenerate