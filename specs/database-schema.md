# Database Schema

## Tables

### urls

```sql
CREATE TABLE IF NOT EXISTS urls (
  id SERIAL PRIMARY KEY,
  long_url TEXT UNIQUE NOT NULL,
  short_slug VARCHAR(10) UNIQUE NOT NULL,
  created_at TIMESTAMP NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_urls_short_slug ON urls(short_slug);

CREATE TABLE IF NOT EXISTS analytics (
  url_id INT REFERENCES urls(id) ON DELETE CASCADE,
  click_count INT NOT NULL DEFAULT 0,
  last_clicked_at TIMESTAMP,
  PRIMARY KEY (url_id)
);
```
