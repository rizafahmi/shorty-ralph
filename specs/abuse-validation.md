# Abuse and Validation Specification

## URL Validation
- Syntax check
- DNS resolution
- HTTP response check (status 200–399)

## Rate Limiting
- Limit number of link creations per IP per minute/hour
- Prevent massive spam, but false positives tolerated

## Security Considerations
- No CAPTCHA or authentication in v1
- Permanent links mean malicious content may persist
- Manual takedown process recommended for abuse
