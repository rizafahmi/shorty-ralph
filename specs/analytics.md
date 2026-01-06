# Analytics Specification

## Data Collected
- click_count: total redirects
- last_clicked_at: timestamp of last redirect

## Metrics
- Links created per day (primary success metric)
- Total redirects per day
- Optional: top URLs by clicks

## Updates
- Increment click_count atomically in DB
- Update last_clicked_at with current timestamp
- No personal information collected
