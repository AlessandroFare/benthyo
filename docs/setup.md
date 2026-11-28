# Setup Guide

Benthyo runs against a **hosted Supabase project**. Docker is not required and
Redis is not used by the API. The local stack is optional (section 7).

## Prerequisites

- Node.js 20+, pnpm 9+
- Flutter 3.x only if you run the mobile app
- Supabase CLI through `npx` (no global install)
- Windows only: Developer Mode on, or `flutter pub get` fails on plugin symlinks
  (`start ms-settings:developers`)

## 1. Supabase project (free plan, no card)

Create a project at [supabase.com](https://supabase.com). Copy from Project
Settings:

- Project URL
- publishable (anon) key
- service_role key
- database password

## 2. Environment

There is **one** `.env`, at the repository root. Two traps:

- `apps/api/.env` is loaded before the root file and wins. Delete it (or rename
  it) so the API uses the root values.
- `apps/dashboard/vite.config.ts` sets `envDir` to the repository root, so
  `apps/dashboard/.env` is ignored. The `VITE_*` values belong in the root file.

```dotenv
SUPABASE_URL=https://<ref>.supabase.co
SUPABASE_ANON_KEY=sb_publishable_...
SUPABASE_SERVICE_ROLE_KEY=...
DATABASE_URL=postgresql://postgres.<ref>:<password>@aws-0-eu-central-1.pooler.supabase.com:5432/postgres

VITE_SUPABASE_URL=https://<ref>.supabase.co
VITE_SUPABASE_ANON_KEY=sb_publishable_...
VITE_API_URL=http://localhost:3000/api/v1

NODE_ENV=development
API_CORS_ORIGIN=http://localhost:5173,http://localhost:8080,http://127.0.0.1:8080,https://benthyo-dashboard.pages.dev,https://app.benthyo.com
```

Optional for the features named:

| Variable | Needed by |
|----------|-----------|
| `R2_ACCOUNT_ID`, `R2_ACCESS_KEY_ID`, `R2_SECRET_ACCESS_KEY`, `R2_BUCKET`, `R2_PUBLIC_URL` | Photo upload and photo species ID |
| `GROQ_API_KEY` | AI species identification (free tier, no card) |
| `ADMIN_API_KEY` | Admin/moderation routes |
| `RESEND_API_KEY` | Operator digest email |
| `SENTRY_DSN` | Error tracking |
| `APPLE_TEAM_ID`, `APPLE_KEY_ID`, `APPLE_CLIENT_ID`, `APPLE_PRIVATE_KEY` | Apple token revocation on account deletion |

Production only: `CORS_ORIGIN` must list the live dashboard origin or the API
refuses to boot, and `MEDICAL_ENCRYPTION_MASTER_KEY` must be set.

## 3. Schema and seed

```bash
npx supabase login
npx supabase link --project-ref <ref>
npx supabase db push          # migrations 001-069
```

Then, in the Supabase SQL editor:

1. Run `supabase/seed.sql` (50 Mediterranean sites, 200 species, 5 operators,
   10 badges). It is idempotent.
2. Create the demo user: Authentication -> Users -> Add user,
   `demo@benthyo.com`, auto-confirm on.
3. Run `supabase/demo-data.sql` (16 dives, 10 sightings, profile).
4. Run `supabase/seed-dashboard-operator.sql` to give the demo user owner access
   to the Ustica operator.

Demo photos are not seeded: sightings photos need real files in R2. Add one from
the app once the upload path is verified.

## 4. Build and run

```bash
pnpm install
pnpm build            # shared types + ui packages
pnpm dev:api          # http://localhost:3000
pnpm dev:dashboard    # http://localhost:5173
```

Smoke test:

```bash
curl http://localhost:3000/health
curl "http://localhost:3000/api/v1/dive-sites?limit=3"
curl "http://localhost:3000/api/v1/species?limit=3"
```

The API has no Redis connection at boot; `REDIS_URL` in `.env.example` is only
used by ETL tooling.

## 5. Mobile app

```bash
cd apps/mobile
flutter pub get
flutter run -d chrome --web-port=8080 \
  --dart-define=SUPABASE_URL=https://<ref>.supabase.co \
  --dart-define=SUPABASE_PUBLISHABLE_KEY=sb_publishable_... \
  --dart-define=API_URL=http://localhost:3000/api/v1 \
  --dart-define=WEB_BASE_URL=http://localhost:5173
```

Android emulator: `API_URL=http://10.0.2.2:3000/api/v1`.

Optional defines: `AUTH_REDIRECT_URL` (default
`io.benthyo.com://login-callback`), `PMTILES_TILE_URL`, `SENTRY_DSN`.

`apps/mobile/.env` is inert: the app reads `--dart-define` values only.

## 6. Supabase Auth URL configuration

Authentication -> URL Configuration:

- **Site URL**: `http://localhost:8080`
- **Redirect URLs**:
  - `http://localhost:8080/**`
  - `http://localhost:5173/**`
  - `io.benthyo.com://login-callback`
  - `https://benthyo-dashboard.pages.dev/**`
  - `https://benthyo-app.pages.dev/**`
  - later: `https://app.benthyo.com/**`

Authentication -> Providers -> Email: turn **Confirm email** off while testing;
the free tier sends very few emails per hour.

Google is free (Cloud Console OAuth client + Supabase provider). Apple sign-in
needs the paid Apple Developer account.

The native apps register `io.benthyo.com` as a URL scheme, so the OAuth redirect
returns to the app.

## 7. Local Supabase instead (optional)

Requires Docker Desktop.

```bash
supabase start
supabase db reset     # migrations + supabase/seed.sql
```

`docker compose up -d` still starts the older PostGIS/Redis/Mailpit stack if you
need it for ETL; the API itself does not connect to Redis.

## 8. Operator dashboard login

A dashboard account needs a row in `operator_users`. After the demo user exists,
`supabase/seed-dashboard-operator.sql` links it to the seeded Ustica operator as
`owner`; log in at `http://localhost:5173`.

## 9. ETL (optional)

Set `SUPABASE_URL` and `SUPABASE_SERVICE_ROLE_KEY` in the root `.env`, plus
`ETL_SYSTEM_USER_ID` for imported sightings.

| Command | Source |
|---------|--------|
| `pnpm --filter @benthyo/etl opendivemap` | OpenDiveMap GeoJSON (~3k sites) |
| `pnpm --filter @benthyo/etl overpass` | OpenStreetMap, 9 regions |
| `pnpm --filter @benthyo/etl divenumber` | Dive Number API, needs `DIVENUMBER_API_KEY` |
| `pnpm --filter @benthyo/etl dive-site-discovery` | LLM enumeration + Nominatim |
| `pnpm --filter @benthyo/etl dive-map-vision` | Local Tesseract OCR of dive-map images |
| `pnpm --filter @benthyo/etl osm:operators` | Dive centres/liveaboards from OpenStreetMap → `operators` |
| `pnpm --filter @benthyo/etl apify:google-maps` | Dive centres/liveaboards via Apify → `operators` |
| `pnpm --filter @benthyo/etl all-data` | All site and species-image jobs |
| `pnpm --filter @benthyo/etl gbif` / `obis` | Occurrence imports |
| `pnpm --filter @benthyo/etl worms` | WoRMS taxonomy |
| `pnpm --filter @benthyo/etl inaturalist:images` | Species images |

## 10. Checks

```bash
flutter analyze --no-fatal-infos     # apps/mobile
flutter test                         # apps/mobile
pnpm --filter @benthyo/api typecheck
pnpm --filter @benthyo/api test
pnpm --filter @benthyo/dashboard lint
pnpm --filter @benthyo/dashboard build
```

## Troubleshooting

- **A migration fails on hosted**: paste the failing file and its error; hosted
  Supabase differs from a local stack.
- **API exits at boot**: in production, `CORS_ORIGIN` and
  `MEDICAL_ENCRYPTION_MASTER_KEY` are required.
- **Photo upload 403**: check `R2_BUCKET`, its public URL and the bucket's CORS
  rules.
- **Flutter `pub get` exits 1 on Windows**: enable Developer Mode.
- **Login works but dashboard is empty**: the account is not in
  `operator_users`.
