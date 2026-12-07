# Changelog & Voting Board

![Demo](docs/demo.gif)

A GitHub-synced changelog and feature-voting board built with **Rails 8, Hotwire and SQLite**. Point it at any public repository (`rails/rails`), and it:

- pulls the repository's **releases** from the GitHub REST API into your own database,
- re-checks them **every 15 minutes in the background** with **Solid Queue**, using **ETag / If-None-Match** caching so unchanged fetches cost almost nothing,
- degrades gracefully when the GitHub **rate limit** is hit (backoff window shown in the UI),
- lets visitors file **feature requests** and **upvote** them instantly — Turbo Streams, no page reloads.

**Live demo:** [https://changelog.syawqy.my.id](https://changelog.syawqy.my.id)

## What / why

Portfolio project #2 of four, proving the Rails side of a small SaaS product: convention over configuration, background jobs without Redis, server-rendered UI with Hotwire, and a test suite that never touches the network. Everything runs with **one command** — no GitHub Actions, no external services beyond the public GitHub API.

## Features

- **Header repo picker** — type `owner/repository` (e.g. `hotwire/turbo`) and the board creates the project and syncs it.
- **Changelog tab** — releases rendered nicely: tag badge, date, Markdown release notes (Kramdown/GFM), link back to GitHub.
- **Feature Requests tab** — create form + upvote button that updates the count and button state via Turbo Stream, without a full reload.
- **Sync Now** — manual sync, also via Turbo Stream: the status banner and release list update in place.
- **Periodic background sync** — Solid Queue job reschedules itself every 15 minutes; the Solid Queue supervisor runs inside Puma, so one container is the whole system.
- **ETag caching + rate-limit backoff** — each project stores its last ETag; a 304 skips parsing; a 403/429 stores a backoff deadline and the UI shows when syncing resumes.

## Architecture

```mermaid
flowchart LR
  Browser["Browser (ERB + Turbo Streams)"]
  subgraph Rails["Rails 8 app (one container)"]
    Puma["Puma + Solid Queue supervisor"]
    Ctrl["Projects / FeatureRequests / Votes controllers"]
    Svc["GithubReleaseSyncService (ETag, rate limit)"]
    Job["SyncProjectReleasesJob (self-rescheduling, 15 min)"]
    DB[("SQLite: projects, releases, feature_requests, votes + solid queue tables")]
  end
  GitHub["GitHub Releases API (public REST)"]

  Browser -- "form / button_to (POST)" --> Ctrl
  Ctrl --> Svc
  Job --> Svc
  Puma --> Job
  Svc -- "GET /repos/{owner}/{repo}/releases\nIf-None-Match: <etag>" --> GitHub
  GitHub -- "200 + ETag / 304 / 403" --> Svc
  Svc --> DB
  Ctrl --> DB
  Puma -- "Turbo Stream responses" --> Browser
```

Data flow in one line: **controllers stay thin; the sync service owns the GitHub interaction; the job only schedules; views are server-rendered ERB that Turbo Streams patch in place.**

## Quick Start

### With Docker (recommended)

```sh
make up          # docker compose up --build -d
open http://localhost:8822
```

The entrypoint runs `bin/rails db:prepare` (migrations + seeds), so the first boot already shows `rails/rails` and three starter feature requests; the first background sync lands within seconds.

### Without Docker

```sh
bundle install
bin/rails db:prepare
make run         # bin/rails server -b 0.0.0.0 -p 8822
```

### Everyday commands

| Command        | What it does                                        |
|----------------|-----------------------------------------------------|
| `make up`      | Build + start the app via Docker Compose            |
| `make test`    | Full RSpec suite (WebMock, no network)              |
| `make check`   | RuboCop (Rails Omakase config)                      |
| `make run`     | Run the app on the host, port 8822                  |
| `make test-live` | Suite + the live GitHub API integration tests    |
| `make down`    | Stop the Docker app                                 |

## Tests

`make test` → `bundle exec rspec`. The whole suite stubs the GitHub API with **WebMock**; nothing hits the network unless tagged `:live` and run with `LIVE=1` (`make test-live`).

```text
$ bundle exec rspec            # make test
.........................................

Finished in 0.51797 seconds (files took 0.76179 seconds to load)
41 examples, 0 failures, 2 pending   # the 2 pending are the :live-tagged specs

$ LIVE=1 bundle exec rspec     # make test-live — real GitHub API
.........................................

Finished in 2.02 seconds (files took 0.75176 seconds to load)
41 examples, 0 failures
```

## Style

`make check` → `bundle exec rubocop` with the Rails Omakase configuration:

```text
$ bundle exec rubocop          # make check
48 files inspected, no offenses detected
```

## Technical Decisions

1. **Rails 8 + SQLite.** Rails 8's own defaults: SQLite is the recommended database for new apps, it needs no service container, and the workload (a handful of projects, ~100 releases each, low write traffic) fits comfortably under SQLite's WAL mode. Swapping to PostgreSQL later is a one-line `database.yml` change — no app code depends on SQLite specifics.
2. **Solid Queue (Rails 8's default job adapter) instead of Sidekiq/Redis.** The periodic sync is a self-rescheduling Active Job: each run enqueues the next one 15 minutes out, so the whole schedule lives in the database. With `SOLID_QUEUE_IN_PUMA=1` the supervisor runs inside the web process — **one container, zero extra services**, which keeps `make up` a true one-command demo.
3. **ETag / If-None-Match caching per project.** The unauthenticated GitHub API allows 60 requests/hour per IP. Every project stores the ETag of its last successful fetch; a 304 response skips parsing entirely and costs the budget almost nothing. A 403/429 stores a backoff deadline (`rate_limited_until`) on the project, the service short-circuits while it's open, and the UI shows when syncing resumes.
4. **ERB + Turbo Streams instead of a JS framework.** The board's only interactivity is "sync now" and "upvote" — both are plain form POSTs answered with Turbo Streams that replace the affected fragment (`#sync_status`, `#releases_list`, `#vote_<id>`). No build step, no client state, instant feedback.
5. **Voting: counter cache + a unique index on `[feature_request_id, visitor_token]`.** One vote per visitor per request (the visitor token lives in the session — no accounts). The index makes double votes impossible at the database level; `votes_count` is a counter cache so lists never pay an aggregation query. The upvote endpoint is idempotent: a repeat vote from the same visitor changes nothing.
6. **Release notes via Kramdown (GFM).** GitHub release bodies are Markdown; rendering them server-side with `kramdown-parser-gfm` keeps the UI readable without shipping a JS markdown renderer. Bodies are truncated to 1500 characters on ingest ("body summary") with a link to the full release on GitHub.
7. **WebMock everywhere; one `:live`-tagged integration test.** The default suite is deterministic and offline. The real-API tests (`make test-live`) sync `rails/rails` and assert the ETag 304 path against the actual GitHub API.
8. **No GitHub Actions.** Every check is a Makefile target (`make test`, `make check`) and the app itself is one `make up` away — the repo verifies itself locally, by design.

## Project layout

```text
app/
  controllers/    ProjectsController (show/sync), FeatureRequestsController, VotesController
  jobs/           SyncProjectReleasesJob — self-rescheduling 15-minute sync
  models/         Project, Release, FeatureRequest, Vote
  services/       GithubReleaseSyncService — ETag caching + rate-limit handling
  views/          ERB + Turbo Stream partials
config/
  importmap.rb    Turbo via importmap (no node, no bundler JS)
db/
  migrate/        projects, releases, feature_requests, votes
  seeds.rb        rails/rails + starter feature requests
spec/
  models/ services/ jobs/ requests/ integration/
Dockerfile        ruby:3.2-slim, Solid Queue inside Puma, non-root user
docker-compose.yml  app service + storage volume on 127.0.0.1:8822
Makefile          up / test / check / run / test-live
```

## License

MIT — see [LICENSE](LICENSE).
## E2E against the live deployment

`make e2e` replays the real user flow against the deployed web app at
<https://changelog.syawqy.my.id> (override with `E2E_BASE_URL`): load the
board, trigger a release sync, and upvote a feature request — CSRF token and
session cookie scraped and replayed exactly like a browser form submit.
Skipped when the variable is unset, so `make test` stays fully offline.

```text
$ make e2e
3 examples, 0 failures
Finished in 1.74 seconds
```
