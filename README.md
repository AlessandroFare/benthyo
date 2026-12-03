# Benthyo

> The dive map, the booking, and the logbook in one place.

Benthyo is how a diver finds a dive and how a centre fills the boat.
Divers open a map of dive sites — the way they open Google Maps — see the
sea conditions, and book a seat on a departure in a few taps instead of
chasing a WhatsApp group. The dive centre publishes departures from its
dashboard and gets a clean roster: who is on the boat, what they need,
who is certified, and who has not shown up.

After the dive, the logbook writes itself: the centre enters the dive in
its own name or verifies the diver's entry, the dive lands on the map at
the site, and the species seen feed both the diver's life list and the
centre's data.

No paperwork. The waiver, the medical statement and the certification
check live in the app, and the centre sees the same flags the diver sees
before the seat is held.

**Stack:** Flutter (mobile) · NestJS (API) · Supabase (PostgreSQL +
PostGIS + RLS + Edge Functions) · Cloudflare R2 (media) · GitHub
Actions (ETL cron) · Stripe (each centre's own account) · Resend
(transactional email).

**$0/month launch target** on free tiers; production-grade path
documented in [`docs/configuration.md`](docs/configuration.md).

### Bookings, readiness and money

A departure is a `booking_slots` row (site, date, departure time, price,
capacity). A diver books through `book_slot`, which holds the seats, refuses a
second seat on the same departure, and applies a package or voucher credit in
the same transaction.

Before the boat leaves, `slot_readiness` lines up each booked diver against the
site: certification, nitrox, insurance, medical statement and how long since
the last logged dive. The diver sees the same warnings in the app before
confirming, so nothing is a surprise at the dock.

Money never passes through Benthyo. A centre either takes payment at the desk —
the default, and the only thing a pilot needs — or pastes the secret key of its
own Stripe account in **Settings → Payments**; bookings are then charged through
Stripe Checkout on that account. The key is tested against Stripe before it is
stored, encrypted at rest, and only ever read by the API.

### Daily Roster (Today)

The dashboard's default landing page (`/`) is **Today**: the operator's
daily roster of scheduled trips with boat, guide, dive site, and
booked / checked-in counts. It is backed by the `operator_today_roster()`
RPC (migrations 041/042) exposed through the `GET /operators/me/roster`
API route and consumed by the `useTodayRoster` hook. A date picker lets
staff look ahead or back; the analytics overview moved to `/overview`.

---

## Table of contents

- [Quick start](#quick-start)
- [Architecture](#architecture)
- [Repository layout](#repository-layout)
- [Local development](#local-development)
- [ETL pipeline](#etl-pipeline)
- [Security model](#security-model)
- [Subscriptions & billing](#subscriptions--billing)
- [GDPR compliance](#gdpr-compliance)
- [Testing](#testing)
- [Deployment](#deployment)
- [Contributing](#contributing)

---

## Quick start

```bash
git clone <repo-url> && cd benthyo
pnpm install
cp .env.example .env                # hosted Supabase URL + keys, R2, Groq
npx supabase link --project-ref <ref>
# Apply supabase/migrations/*.sql OUT OF BAND (psql on the pooler, recording each
# in supabase_migrations.schema_migrations). Never `supabase db push` — see
# docs/deploy.md. Then run supabase/seed.sql in the SQL editor.
pnpm build
pnpm dev:api                         # http://localhost:3000
pnpm dev:dashboard                   # http://localhost:5173

# mobile web, defines read from the root .env
pwsh scripts/generate-dart-defines.ps1
cd apps/mobile
flutter run -d chrome --web-port=8080 --dart-define-from-file=dart_defines.local.json
```

A local Supabase stack (`supabase start`, needs Docker) is optional. The API
does not use Redis.

See [`docs/setup.md`](docs/setup.md) for full setup details and
[`docs/testing.md`](docs/testing.md) for the local test checklist.
[`docs/configuration.md`](docs/configuration.md) for production env
vars.

## Architecture

```
┌─────────────┐     ┌──────────────┐     ┌─────────────────┐
│ Flutter App │────▶│  NestJS API  │────▶│ Supabase (PG)   │
│  (mobile)   │     │  + R2 media  │     │ PostGIS + RLS   │
└─────────────┘     └──────────────┘     └────────┬────────┘
       │                    ▲                     │
       │ offline sqflite    │                     ▼
       └────────────────────┘            ┌─────────────────┐
┌─────────────┐                          │ Edge Functions  │
│  Dashboard  │─────────────────────────▶│ badges, digest  │
│   (React)   │                          └─────────────────┘
└─────────────┘
       ▲
       │ GitHub Actions cron
┌──────┴──────┐
│ ETL: GBIF   │
│ OBIS WoRMS  │
│ + more     │
└─────────────┘
```

| Layer        | Tech                                                                                  |
|--------------|---------------------------------------------------------------------------------------|
| Mobile       | Flutter, Riverpod, GoRouter, flutter_map, sqflite                                     |
| Backend      | NestJS, Supabase JS, Sentry, Pino                                                     |
| Database     | Supabase PostgreSQL + PostGIS + RLS                                                  |
| Media        | Cloudflare R2 (presigned uploads; no server-side streaming)                          |
| Dashboard    | React, Vite, Tailwind, shadcn/ui, Recharts, Framer Motion                             |
| ETL          | TypeScript, tsx, Vitest, GitHub Actions                                               |
| Billing      | Stripe (subscriptions + webhooks)                                                      |
| Auth         | Supabase Auth (JWT)                                                                  |
| Email        | Resend (transactional)                                                                |
| Errors       | Sentry (mobile + API + dashboard)                                                     |
| Analytics    | PostHog (opt-in)                                                                     |

## Repository layout

```
benthyo/
├── apps/
│   ├── api/            # NestJS backend
│   ├── dashboard/      # React B2B dashboard
│   ├── landing/        # static site (marketing + public chart explorer)
│   ├── mcp-server/     # MCP integration (Claude / Cursor)
│   └── mobile/         # Flutter consumer app
├── packages/
│   └── types/          # @benthyo/types — shared DTOs
├── supabase/
│   ├── migrations/     # every migration, in numeric order
│   ├── functions/      # Edge Functions (Deno)
│   ├── seed.sql        # 50 Mediterranean sites, 200 species, 5 operators
│   └── config.toml     # Supabase local stack config
├── etl/                # GBIF, OBIS, WoRMS, OpenDiveMap, Overpass, etc.
├── docs/                # Architecture, API, decisions, configuration
├── scripts/             # Sanitization, dev tooling
└── .github/workflows/   # CI + deploy + ETL cron
```

## Local development

```bash
# Run all services in dev mode
pnpm dev:api          # NestJS on :3000 with hot reload
pnpm dev:dashboard    # Vite on :5173
flutter run -d chrome # mobile (after cd apps/mobile)

# Type-check everything
pnpm -r typecheck

# Run all unit tests
pnpm -r test

# Run the ETL dry-run for a single source
pnpm --filter @benthyo/etl gbif

# Run the full data pipeline
pnpm --filter @benthyo/etl all-data

# Refresh the public explore snapshot (apps/landing/assets/explore/*.json)
pnpm explore:data
```

`SUPABASE_URL` can point at a hosted project or a local stack. The API talks to
Supabase over HTTP; `DATABASE_URL` is only used by the Supabase CLI, psql and
the ETL scripts.

The landing's **Explore** page reads build-time snapshots, not the API:
PostgREST caps a response at 1000 rows, so the browser cannot page the 50k-site
catalogue on every visit. Run `pnpm explore:data` after an import that changed
dive sites, operators or species, then rebuild the landing.

The catalogue pages (`/dive-sites`, `/pages`, `/species`) also carry a **sample
community layer** — invented reviewers, ratings, replies, photos and a clip — so
a record reads like a populated one before Benthyo has public users. It is
generated from the record's uid in `apps/landing/assets/demo.js`, drawn from
`apps/landing/assets/demo/` (one CC BY clip plus public-domain stills, credited
on the page), and every block is tagged **Sample** on the page it appears on. To
ship without it, remove the demo `<script>` from the three catalogue shells, or
set `window.__demo = false` where the shell sets `window.__catalog`.

## ETL pipeline

The ETL pipeline runs in dependency order. The executed order lives in
[`etl/run-all-data.ts`](etl/run-all-data.ts), which is the single source
of truth; see [`docs/decisions.md`](docs/decisions.md) (ADR-015) for the
rationale.

```
1. species-seed                       ─ iconic species with real taxon IDs + it/es names + photo
2. dive sites (parallel):             ─ opendivemap & overpass & wikidata & wikivoyage (+ divenumber when ETL_ENABLE_DIVENUMBER=true)
3. dive-site-discovery                ─ LLM enumeration + Nominatim, dedups against the map sources
4. dive-map-vision                    ─ image search + local OCR of dive maps, walked over a checked-in world destination list
5. apify:google-maps                  ─ Google Maps (slowest; runs last in the site batch)
6. occurrences (parallel):            ─ gbif & obis & seamap & inat:observations (+ rls when RLS_API_URL is set)
7. reconcile_unmatched_occurrences    ─ open-water placeholder sites per source
8. worms                              ─ canonical taxonomy (EN/IT/ES vernaculars) for the imported species
9. fishbase                           ─ FishBase/SeaLifeBase enrichment: depth range, habitat, max length, missing names (fill-when-empty)
10. inat:taxon-lookup                 ─ resolve inat_taxon_id; MUST precede species-enrich
11. species-photos (own weekly cron)  ─ Commons categories → Storage, licence + attribution per row, illustration fallback
12. species-wikipedia                 ─ descriptions + English common names (CC BY-SA, fill-when-empty)
13. species-enrich                    ─ iNaturalist names (en/it/es) + licensed photos, GBIF vernaculars + descriptions
```

Two zero-budget, high-correctness sources were added:

- **wikidata** — a SPARQL query against the Wikidata Query Service pulls
  dive-relevant features (shipwrecks, reefs, cenotes, blue holes,
  seamounts) that carry exact `P625` coordinates. Hand-curated data, so
  coordinates are reliable and each row keeps its `Q…` id for provenance.
- **fishbase** — reads the static FishBase and SeaLifeBase Parquet
  snapshots (hosted on source.coop, no API key) to enrich existing
  species rows with real `depth_min`/`depth_max`, habitat descriptors,
  max length, and any missing English/Italian/Spanish common names. It
  only fills empty columns, so curated seed and WoRMS names are never
  overwritten.

The `all-data` script runs the chain in this order. Each step is
idempotent on its `onConflict` key, so re-runs are safe. Each top-level
step is failure-isolated: a single failing source is logged and the
pipeline continues, exiting non-zero at the end if any step failed.

### Cross-source duplicates

Sources slug their own rows (`odm-<id>`, `<name>`, `<qid>`, `<name>-<region>`),
so the same physical site can land several times. After a full ingest, run:

```bash
pnpm --filter @benthyo/etl dedup:dive-sites             # report only
pnpm --filter @benthyo/etl dedup:dive-sites -- --apply  # merge
```

The report lists each cluster with the row that would survive and the rows that
would be dropped, with their distance in metres. `--apply` calls
`merge_dive_sites()`, which re-links sightings, dive logs, trips, reviews,
operators, schedules and bookings, fills the survivor's empty fields, then
soft-deletes the duplicate (recoverable, hidden from readers) in one
transaction. Matching rules live in
[`etl/shared/dive-site-dedup.ts`](etl/shared/dive-site-dedup.ts): same country,
within 200 m, same normalised name (or a multi-word name contained in a longer
one within 120 m), never two rows from the same source, never two user-created
sites.

## Security model

Benthyo is multi-tenant and security-sensitive. The full audit and
remediation are documented in
[`SECURITY_AUDIT.md`](SECURITY_AUDIT.md). The core invariants:

- **Every table has RLS enabled.** Default deny. Service role bypasses
  for cron jobs only.
- **API requests always go through a per-request RLS-aware Supabase
  client.** No `fallbackUserId` path. The previous "fall back to
  service role if the token is empty" was a privilege escalation bug
  and is now removed.
- **Operator role checks are explicit at the controller layer** AND
  enforced at the RLS layer. Defense in depth.
- **Subscription tier is column-restricted** — only the
  `set_operator_subscription()` SECURITY DEFINER function can change
  `subscription_tier` / `subscription_status`. Operators cannot
  self-upgrade.
- **Sightings verification requires `taxonomy_expert = true`.**
  Self-verify is rejected at the service layer.
- **Medical form answers are encrypted at rest** with a per-operator
  key derived from a platform-managed master key (pgcrypto).
- **Waiver signatures are legally binding under eIDAS** (SES
  compliance): we capture IP, User-Agent, signer email, and a SHA256
  of the signed waiver body.
- **CORS hard-fails in production** if the origin list is unset. No
  `origin: true` reflection.
- **No secrets in client bundles.** The publishable key is meant to be
  public; service role keys never leave the server.

## Subscriptions & billing

Three tiers, configured in the `operators` table. The **Compliance bundle**
(digital waivers + medical questionnaires) is the headline paid hook: it is
a legal/liability need rather than a nice-to-have, so it anchors the Pro
tier and is the primary upgrade driver for dive centers.

| Tier    | Price (target) | Sites | Team | What you get                                                                 |
|---------|----------------|-------|------|------------------------------------------------------------------------------|
| Free    | €0            | 3     | 1    | Dive logs, sightings, life list, public site/species pages                   |
| Starter | €29/mo        | 10    | 5    | + Analytics, customer CRM, daily roster                                      |
| Pro     | €79/mo        | 100   | 20   | + **Compliance bundle (waivers + medical)**, marketplace, rental gear, API keys |

> **Compliance bundle** = digitally signed, eIDAS-binding waivers
> (IP + UA + SHA256 capture) and encrypted medical questionnaires
> (GDPR Art. 9, HMAC-SHA256-derived per-tenant keys). Publishing a waiver
> version is gated by `@RequireTier('pro')` + `TierGuard`; medical signing
> by divers stays free.

The `RequireTier()` decorator on a route enforces the minimum tier.
Subscription state is mutated only by the Stripe webhook
(`/v1/billing/stripe/webhook`) → `set_operator_subscription()`
SQL function. Operators cannot self-upgrade; Stripe is the source of
truth.

Test the webhook locally:

```bash
stripe listen --forward-to localhost:3000/api/v1/billing/stripe/webhook \
  --print-secret
# use the whsec_… value as STRIPE_WEBHOOK_SECRET in your .env
```

## GDPR compliance

- **Right to access:** `GET /v1/users/me/export` returns a JSON dump
  of every table row tied to the caller (profile, dive logs, sightings,
  life list, badges, gear, trips, site reviews, medical submissions,
  waiver signatures, API keys, social posts, buddy messages). Auth
  required.
- **Right to erasure:** `DELETE /v1/users/me` initiates the cascade
  (R2 photo cleanup → iNat observation deletion → `auth.admin.deleteUser`
  which triggers the DB cascade). The Stripe data processor agreement
  is in the project wiki.
- **Medical form encryption:** see the security model above.
- **Waiver signatures:** IP, User-Agent, signer email, and a SHA256 of
  the signed waiver body are captured. The DB trigger
  `prevent_signed_waiver_delete` blocks deletion of any waiver that
  has signatures attached.
- **Default cookie consent:** the only cookie set by Benthyo is the
  Supabase auth token, which is treated as strictly necessary. No
  consent banner is required for that. PostHog is opt-in.

## Testing

- **API unit tests** (`apps/api/src/**/*.spec.ts`): mock the Supabase
  client, exercise the service layer. Run with `pnpm --filter @benthyo/api test`.
- **RLS test suite** (`supabase/tests/rls.sql`): bootstrap test rows
  under `anon`, `authenticated`, and `service_role` contexts and
  assert visibility + write permissions for every table. Run with
  `psql $DATABASE_URL -v ON_ERROR_STOP=1 -f supabase/tests/rls.sql`.
- **ETL tests** (`etl/*/*.test.ts`): mock the upstream API responses,
  verify the upsert payloads. Run with `pnpm --filter @benthyo/etl test`.
- **Flutter widget + integration tests** (`apps/mobile/test/`):
  exercise the auth state machine, the sync queue idempotency, and
  the bottom sheets. Run with `flutter test` from `apps/mobile`.

CI runs the API + ETL tests on every PR; the Flutter tests run on
push to `main`.

## Deployment

Three targets:

| Target  | URL                                          | Deploy  |
|---------|----------------------------------------------|---------|
| API     | https://benthyo-api.onrender.com              | Render (free plan) |
| Dashboard | https://benthyo-dashboard.pages.dev        | Cloudflare Pages |
| Mobile  | (Play Store / App Store)                    | Fastlane |

Live today: the API on Render and the dashboard on Cloudflare Pages. `benthyo.com`
is not registered yet, so the branded `app.benthyo.com` and `api.benthyo.com`
hosts do not resolve — use the URLs above.

Deploys are triggered by the GitHub Actions workflows in
`.github/workflows/`:

- `ci.yml` — lint + typecheck + tests on PR
- `render.yaml` — API on Render (deploy on push to `main`)
- `deploy-dashboard.yml` — Cloudflare Pages deploy on push to `main`
- `etl-species-images.yml` — weekly species-photo refresh (Commons → Storage)
- `etl-gbif.yml` / `etl-obis.yml` — daily cron
- `etl-all-data.yml` — weekly full refresh
- `flutter-build.yml` — mobile build check on PR

Required GitHub Actions secrets: `SUPABASE_URL`,
`SUPABASE_SERVICE_ROLE_KEY`, `CLOUDFLARE_API_TOKEN`,
`CLOUDFLARE_ACCOUNT_ID`, `STRIPE_SECRET_KEY`, `STRIPE_WEBHOOK_SECRET`,
`RESEND_API_KEY`, `SENTRY_DSN`, `APIFY_TOKEN`, `TAVILY_API_KEY`,
`DIVENUMBER_API_KEY`, `CRON_SHARED_SECRET`, `MEDICAL_ENCRYPTION_MASTER_KEY`.

## Contributing

1. Branch from `main`. Open a PR.
2. CI must pass: typecheck, tests, RLS suite, build.
3. New tables need an RLS test in `supabase/tests/rls.sql`.
4. New API routes need a unit test in the relevant `*.spec.ts`.
5. New Edge Functions need a shared-secret gate if they touch user
   data.

## License

MIT — see [LICENSE](LICENSE).
