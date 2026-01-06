# URL Shortener - Project Overview

## Purpose

A public URL shortener that allows users to instantly generate readable, permanent short links with zero friction.

## Core Requirements

- Users can paste a URL and immediately receive a short URL
- Same long URL always produces the same short URL (canonicalization)
- Short URLs are permanent by default
- Minimal analytics: track click count and last clicked timestamp
- Validate URLs (syntax, DNS, HTTP response) at creation time
- Single domain for all short links
- Frontend provides immediate feedback and link copy functionality
- System must be deployable on a single server

## Non-Requirements (Explicit boundaries)

- No user authentication (all links are anonymous)
- No advanced abuse mitigation (CAPTCHAs, blacklists, content scanning)
- No multi-region deployment
- No custom short domains (v1)
- No detailed analytics beyond click count and timestamp
- No A/B testing or expiration of links
- No high-availability guarantees beyond single-server resilience

## Success Criteria

- User can create a short URL by pasting a long URL
- Same long URL always returns identical short URL
- Short URLs redirect correctly
- Click counts increment accurately
- System handles 100+ link creations per day
- URL validation rejects malformed or unreachable URLs
