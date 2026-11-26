# Benthyo — configuration checklist

Use this checklist to get **mobile (Flutter)**, **web dashboard**, and **API** fully operational locally or on Supabase cloud.

## 1. Infrastructure

| Step | Command / action |
|------|------------------|
| Copy env | `cp .env.example .env` (single root file; delete `apps/api/.env`) |
| Start Docker (optional) | Only for the local stack: `supabase start`. The API does not use Redis. |
| Apply migrations | `npx supabase db push` (001-069) + `supabase/seed.sql` |
| Build packages | `pnpm build` (types + ui) |

## 2. Supabase (local or cloud)

### Local (`supabase start`)
- `SUPABASE_URL=http://127.0.0.1:54321`
- Keys from `supabase status`

### Cloud (your project)
1. **Database → Migrations**: `npx supabase link --project-ref <ref>` then `npx supabase db push` (001-069), then `supabase/seed.sql` in the SQL editor.
2. **Authentication → URL configuration**:
   - **Site URL**: Flutter web origin (`http://localhost:8080`).
   - **Redirect URLs**: `http://localhost:8080/**`, dashboard `http://localhost:5173/**`, native `io.benthyo.com://login-callback`.
3. **Authentication → Providers**: Email + optional Google OAuth.
4. **Storage**: bucket `sighting-photos` (from migration 013).

## 3. NestJS API (`:3000`)

| Variable | Required for |
|----------|----------------|
| `DATABASE_URL` | Supabase CLI, psql and ETL only (the API uses the Supabase HTTP API) |
| `SUPABASE_URL` + `SUPABASE_ANON_KEY` | JWT validation |
| `SUPABASE_SERVICE_ROLE_KEY` | ETL only |
| `R2_*` + `R2_PUBLIC_URL` | Photo upload + species ID |
| `RESEND_API_KEY` | Operator digest emails |
| `SENTRY_DSN` | Error tracking (optional) |
| `API_CORS_ORIGIN` | Dashboard + Flutter web (`http://localhost:5173,http://localhost:8080`, plus the live Pages origin) |

```bash
pnpm --filter @benthyo/api start:dev
```

Verify: `http://localhost:3000/health` and `http://localhost:3000/api/v1/species`.

## 4. Dashboard (web, `:5173`)

Create the `VITE_*` entries in the repository-root `.env` (the Vite config sets
`envDir` to the root, so `apps/dashboard/.env` is ignored):

```env
VITE_SUPABASE_URL=https://YOUR_PROJECT.supabase.co
VITE_SUPABASE_ANON_KEY=your-anon-key
VITE_API_URL=http://localhost:3000/api/v1
VITE_SENTRY_DSN=
VITE_POSTHOG_KEY=
```

```bash
pnpm --filter @benthyo/dashboard dev
```

**Embed booking widget:**  
`http://localhost:5173/embed/{operator-slug}/book`

**Embed site data card:**  
`http://localhost:5173/embed/site/{site-slug}`

**Pre-dive prep card (shareable):**  
`http://localhost:5173/embed/site/{site-slug}/prep`

**MCP server (Claude / Cursor):**
```bash
cd apps/mcp-server && pnpm install
BENTHYO_API_URL=http://localhost:3000/api/v1 pnpm start
```

## 5. Flutter mobile + web

### Dependencies
```bash
cd apps/mobile
flutter pub get
```

### Run on Edge (web)
```powershell
flutter run -d edge `
  --dart-define=SUPABASE_URL=https://YOUR_PROJECT.supabase.co `
  --dart-define=SUPABASE_PUBLISHABLE_KEY=your-publishable-key `
  --dart-define=API_URL=http://localhost:3000/api/v1
```

### Run on Android emulator
Use `API_URL=http://10.0.2.2:3000/api/v1` (host machine from emulator).

### Optional dart-defines
| Flag | Purpose |
|------|---------|
| `SENTRY_DSN` | Crash reporting |
| `PMTILES_TILE_URL` | Custom map tiles on R2 |
| `AUTH_REDIRECT_URL` | OAuth return scheme (default `io.benthyo.com://login-callback`) |
| `WEB_BASE_URL` | Dashboard / embed pages opened from the app |

### Features that need extra config
| Feature | What you need |
|---------|----------------|
| **Photo species ID** | Signed-in user + R2 presign (`R2_*` in API `.env`) |
| **Dive computer import** | API running + `POST /dive-logs/import/uddf` |
| **Pre-dive prep card** | API running; share from site detail |
| **Public logbook** | `/u/{username}` in app; API `/users/{username}/logbook` |
| **Group trips / gear** | Migration `019` + API running |
| **Live map currents** | Internet (Open-Meteo, no key) |
| **Offline map cache** | Mobile/desktop only (not Edge/web) |

### Create an operator waiver (SQL example)
```sql
INSERT INTO operator_waivers (operator_id, title, body, is_active)
SELECT id,
  'Liability waiver',
  'I understand scuba diving involves risks…',
  true
FROM operators WHERE slug = 'your-operator-slug' LIMIT 1;
```

Guest flow: sign in on mobile → open `/waiver/your-operator-slug`.

## 6. Operator B2B dashboard login

1. Create user in Supabase Auth (same as mobile signup, or via Studio).
2. Link to operator with `supabase/seed-dashboard-operator.sql` (edit the email
   inside, then run it in the SQL editor or with psql).
3. Login at dashboard → KPIs at `/operators/me/*` routes.
4. Optional demo content: `supabase/demo-data.sql` adds 16 dives and 10
   sightings to the demo account.

## 7. ETL (optional, scheduled data)

Set in `.env`:
- `ETL_SYSTEM_USER_ID` — UUID of system user
- `SUPABASE_SERVICE_ROLE_KEY`

Dive sites: `opendivemap`, `overpass`, `divenumber`, `dive-site-discovery`, `dive-map-vision`, or `all-data`.  
Dive operators (centres, liveaboards, resorts): `osm:operators` (free, global), `apify:google-maps`.  
Species images: `inaturalist:images`, `tavily:species`.

```bash
pnpm --filter @benthyo/etl all-data
pnpm --filter @benthyo/etl gbif
```

## 8. Production checklist

- [ ] Supabase cloud migrations 001–069 applied
- [ ] `supabase/seed.sql` and (for review) `supabase/demo-data.sql` applied
- [ ] R2 bucket + public URL for photos
- [ ] API deployed (Railway/Fly) with `SENTRY_DSN`
- [ ] Dashboard on Vercel/Cloudflare with `VITE_*` vars
- [ ] Flutter web build with production `SUPABASE_URL` + `API_URL`
- [ ] Supabase redirect URLs include production domains
- [ ] Resend domain verified for digest emails
- [ ] PostHog/Sentry keys (optional)

## Quick smoke test

1. Register → confirm email → login (mobile web).
2. Map → layers → isolines + live currents.
3. Species → camera identify (needs R2 and `GROQ_API_KEY`).
4. Dive logs → a scuba log, then a snorkel log (gas fields hidden).
5. Dive site detail → buddy finder list.
6. Species detail → seasonal forecast chart.
7. Dashboard login → Today roster (needs `operator_users`).
8. `/embed/{slug}/book` loads operator card.
9. Guest check: signed out, the map, a site, species and sightings open.
