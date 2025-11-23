# AI News Pusher

Daily AI frontier digest for macOS. The project combines a SwiftUI desktop companion with a Python-powered collector that gathers announcements from flagship labs, open-source leaders, benchmark trackers, and semiconductor blogs.

## Architecture Overview

- **SwiftUI macOS app** (`AI News Pusher/`)
  - SwiftData cache of `NewsArticle` models with offline capability
  - `ContentView` provides category chips, impact scores, read-state, and deep linking
  - `NewsFeedViewModel` orchestrates refreshes, deduplication, and sync states
  - `NotificationScheduler` registers a daily local notification (default 09:00)
  - `RESTNewsService` pulls JSON digests from your backend (or uses `MockNewsService` during preview/testing)
- **Python backend** (`backend/`)
  - `news_collector.py` aggregates RSS, Hugging Face APIs, and optional OpenAI summaries
  - Results persist either to an HTTP ingest endpoint (`DIGEST_API_BASE`) or directly into Supabase
  - Designed to run on a cron job / GitHub Actions nightly workflow
  - `requirements.txt` captures the minimal dependency set; install into a virtualenv

```
┌───────────────┐     fetchLatestDigest()      ┌──────────────────────┐
│ SwiftUI App   │ ───────────────────────────▶ │ FastAPI/Supabase API │
└───────────────┘     JSON digest (24h)        └──────┬───────────────┘
        ▲                                            ingest ▲
        │ refreshIfNeeded()                            │ cron job
┌───────┴────────┐                           ┌──────────┴──────────┐
│ SwiftData cache│◀── offline read ───────── │ news_collector.py   │
└────────────────┘                           └──────────────────────┘
```

## Swift App Setup

1. **Install tools**: Xcode 16.1 or later and macOS 15 SDK (per `project.pbxproj`).
2. **Provide API endpoints**:
   - Duplicate `AI News Pusher/NewsServiceConfig.example.plist` to `NewsServiceConfig.plist` in the same folder.
   - Fill in:
     | Key     | Description                                  |
     |---------|----------------------------------------------|
     | `baseURL` | HTTPS host serving `/v1/digest?date=YYYY-MM-DD&locale=global` |
     | `apiKey`  | Bearer token attached to the `Authorization` header            |
     | `locale`  | Optional locale string; defaults to `global`                   |
3. **Run the app** from Xcode (Scheme: *AI News Pusher*). The UI automatically loads cached data and triggers `NewsFeedViewModel.refreshIfNeeded`.
4. **Local notifications**: tap the bell icon to grant permission, which schedules the 9 AM digest reminder via `NotificationScheduler`.

## Backend Collector Setup

```bash
cd backend
python3 -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
```

Create `.env` inside `backend/` with at least:

```
OPENAI_API_KEY=sk-...
SUPABASE_URL=https://xyzcompany.supabase.co
SUPABASE_SERVICE_KEY=service_role_key
SUPABASE_TABLE=ai_news_digest  # optional, defaults provided
# Alternative HTTP ingest target instead of Supabase
DIGEST_API_BASE=https://digest.yourdomain.com
```

Run manually:

```bash
python news_collector.py
```

### Scheduling Ideas

- **GitHub Actions**: daily cron job invoking `python news_collector.py`
- **AWS Lambda / Cloud Run**: package script with `requirements.txt`
- **Self-hosted cron**: `0 7 * * * /usr/bin/env bash -lc 'cd /srv/ai-news/backend && .venv/bin/python news_collector.py'`

### Expected API Contract

`RESTNewsService` expects a JSON array shaped like:

```json
[
  {
    "id": "openai-o4-mini",
    "title": "OpenAI 推出 O4 Mini",
    "summary": "两句话摘要…",
    "url": "https://openai.com/blog/o4-mini",
    "category": "Flagship Labs",
    "publishedAt": "2025-11-23T01:23:45Z",
    "tags": ["OpenAI", "Agent"],
    "sourceName": "OpenAI Research",
    "impactScore": 0.92
  }
]
```

If you persist to Supabase, you can expose a PostgREST function to return this shape, or create a lightweight FastAPI proxy that queries Supabase and enforces authentication.

## Testing & Verification

- Swift: open the Xcode workspace and run `⌘+U` for unit/UI tests (the default template targets are untouched but compile with the new models).
- Python: add unit tests for `news_collector` once the backend endpoints are stable; sample data sources can be mocked with `pytest` + `respx`.

## Next Steps

- Add a FastAPI microservice (`backend/api.py`) to read from Supabase and expose `/v1/digest` for the app.
- Expand notification options (multiple time slots, critical alerts).
- Persist read-state to iCloud via CloudKit for multi-device sync.
- Introduce widgets/menu-bar glance summaries on macOS.

Happy shipping! 🚀
