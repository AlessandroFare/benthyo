# Benthyo — Deploy Guide

This is the step-by-step recipe for shipping a new release of Benthyo
to production. Read the runbook too — this guide assumes you have
already rotated the secrets listed in `docs/runbook.md`.

## 0. Pre-flight

- [ ] `git status` is clean on `main`.
- [ ] All migrations are committed under `supabase/migrations/`.
- [ ] All ETL scripts have been unit-tested locally with `pnpm --filter @benthyo/etl test`.
- [ ] API `pnpm --filter @benthyo/api test` is green.
- [ ] Flutter `flutter test` is green.
- [ ] Dashboard `pnpm --filter @benthyo/dashboard build` is green.

## 1. Supabase (database + edge functions)

```bash
# 1.1 Link the project (once per machine)
supabase link --project-ref <project-ref>

# 1.2 Apply the migrations OUT OF BAND. Never `supabase db push`: it cannot see
#     the objects created outside our migration files and drifts the remote.
#     Apply each new file with psql against the pooler and record it:
#       psql "$DATABASE_URL" -v ON_ERROR_STOP=1 -f supabase/migrations/<n>.sql
#       INSERT INTO supabase_migrations.schema_migrations (version) VALUES ('<n>');
#     Check first:
supabase db diff --schema public

# 1.3 Apply the pg_cron jobs from migration 034 if pg_cron is enabled.
#    Inside the Supabase SQL editor:
#      SELECT * FROM cron.job;
#    You should see entries: prune-inat-identify-cache-weekly,
#    reconcile-unmatched-nightly, pgvector-reindex-monthly.
#    If pg_cron is not enabled, enable it from the Supabase dashboard
#    and re-run the migration block from 034_dead_letter_and_final_gaps.sql.

# 1.4 Deploy the Edge Functions
supabase functions deploy darwin-core-export
supabase functions deploy weekly-digest
supabase functions deploy on-sighting-created

# 1.5 Set the function secrets (CRON_SHARED_SECRET is the most
#    important; keep it in sync with the API's env).
supabase secrets set CRON_SHARED_SECRET=$(openssl rand -hex 32)
```

## 2. Railway (NestJS API)

The app is a pnpm monorepo and `apps/api` has no internal `@benthyo/*`
deps, so Railway builds best from the **repo root** (that is where
`pnpm-lock.yaml` lives; a fresh `apps/api` root has no lockfile).

```
# 2.1 Service settings (Settings tab)
Root Directory     leave at the repo root (empty / ".")
Build Command      NODE_ENV=development pnpm install --frozen-lockfile && pnpm --filter @benthyo/api build
Start Command      node apps/api/dist/main.js
Healthcheck Path   /health
# If Nixpacks picks an old Node, add a variable NIXPACKS_NODE_VERSION=22.
# The NODE_ENV=development prefix is not decoration: with NODE_ENV=production
# pnpm skips devDependencies and @nestjs/cli (`nest build`) is one of them, so
# the build dies with "nest: not found" (seen on Render). It applies to the
# install only; the service still runs with NODE_ENV=production.
```

```bash
# 2.2 Environment variables (Variables tab). "REQUIRED" = the API
#     fails fast at boot without it in NODE_ENV=production.
#
#   NODE_ENV=production                      REQUIRED
#   CORS_ORIGIN=https://benthyo-dashboard.pages.dev   REQUIRED
#     (comma-separated allow-list; production refuses to boot without it.
#      Add the future app origin when benthyo.com exists.)
#   SUPABASE_URL=https://qegekqgpfrqxcayivsgu.supabase.co   REQUIRED
#   SUPABASE_ANON_KEY=<publishable key>      REQUIRED (see .env.production)
#   SUPABASE_SERVICE_ROLE_KEY=<secret key>   REQUIRED
#   MEDICAL_ENCRYPTION_MASTER_KEY=<32-byte-hex>  REQUIRED (>=16 chars)
#   MEDICAL_ENCRYPTION_KEY_SALT=<32-byte-hex>
#
#   PORT         do NOT set it: Railway injects $PORT and the code reads it.
#   R2_ACCOUNT_ID / R2_ACCESS_KEY_ID / R2_SECRET_ACCESS_KEY
#   R2_BUCKET (or R2_BUCKET_NAME) / R2_PUBLIC_URL / R2_REGION=auto
#   RESEND_API_KEY                       (fromEmail defaults to hello@benthyo.com)
#   STRIPE_SECRET_KEY / STRIPE_WEBHOOK_SECRET
#   INTERNAL_API_KEY                     (internal cron/notification calls)
#   ADMIN_API_KEY                        (moderation routes)
#   API_BASE_URL=<railway public url>/api/v1   (sync dead-letter retry)
#   GROQ_API_KEY                         (optional: AI photo species id)
#   SENTRY_DSN                           (optional)
#   APPLE_TEAM_ID / APPLE_KEY_ID / APPLE_CLIENT_ID / APPLE_PRIVATE_KEY
#     (optional: revokes Sign in with Apple tokens on account deletion)
#
#   Redis is NOT needed: the API does not connect to it.

# CRON_SHARED_SECRET stays on Supabase only (edge functions), not the API.

# 2.3 Networking → Generate Domain, then copy the https://...up.railway.app
#     URL. It feeds two other places:
#       - Cloudflare Pages secret VITE_API_URL = <url>/api/v1
#       - mobile release       --dart-define=API_URL=<url>/api/v1
#     Repo-side defaults now point at the live host (Render, §2b), so a build
#     without defines still works; api.benthyo.com takes over when the domain
#     is registered.

# 2.4 Deploy. Connect the repo (or use the CLI from the repo root):
railway up

# 2.5 Tail the logs for the first 10 minutes:
railway logs --follow

# 2.6 Smoke test (only /health: the global prefix excludes it, so
#     /api/v1/health is a 404 by design):
curl https://<url>/health
curl https://<url>/api/v1/operators?limit=1
```

## 2b. Render free (the alternative to §2)

The API is a plain NestJS process that listens on `$PORT`, with no cron,
websocket, Redis or local disk, so any Node host runs it. Render's free web
service costs nothing and needs no code change; pick this over Railway if the
$5/month Hobby plan matters.

```bash
# 2b.1 New + > Blueprint, point Render at this repository. It reads
#      render.yaml at the root: build, start, healthcheck, region (frankfurt)
#      and NODE_ENV=production come from there, and the four secrets
#      (SUPABASE_ANON_KEY, SUPABASE_SERVICE_ROLE_KEY, and the two
#      MEDICAL_ENCRYPTION_* values) are prompted at creation.

# 2b.2 The trade for free: the instance sleeps after ~15 min without traffic,
#      so the first request after a pause takes ~30-60 s. Render's free plan
#      also caps the monthly instance hours — one service kept warm 24/7 fits,
#      a second free service does not. Keep it warm with a free external
#      monitor on /health every 5-10 min (UptimeRobot), or accept the cold
#      start. Nothing else changes.

# 2b.3 Optional variables, same names as §2.2, are added in the dashboard
#      later: GROQ_API_KEY (photo species id), RESEND_API_KEY (email),
#      SENTRY_DSN, INTERNAL_API_KEY, ADMIN_API_KEY, API_BASE_URL,
#      R2_* (presigned uploads), and the medical salt must MATCH whatever the
#      existing rows were encrypted with.

# 2b.4 Smoke test: the same two curls as §2.6. The URL feeds the same two
#      places: VITE_API_URL for the dashboard (§3.3) and API_URL for the
#      Flutter web build (§4.3). Until benthyo.com exists it is
#      https://<name>.onrender.com/api/v1.
```

## 3. Cloudflare Pages (Dashboard)

```bash
# 3.1 The dashboard is a Vite SPA. Build it from the dashboard folder.
pnpm --filter @benthyo/dashboard build
#    The output goes to apps/dashboard/dist/.

# 3.2 Cloudflare Pages is wired to the GitHub repo; a push to main
#    triggers a build via the wrangler.toml at the dashboard root.
#    For a manual deploy:
pnpm --filter @benthyo/dashboard exec wrangler pages deploy dist --project-name=benthyo-dashboard

# 3.3 Set the dashboard env vars in the Cloudflare Pages dashboard:
#      VITE_API_URL=<api host>/api/v1   (§2 or §2b until benthyo.com exists)
#      VITE_SUPABASE_URL
#      VITE_SUPABASE_ANON_KEY
#      VITE_SENTRY_DSN
#      VITE_POSTHOG_KEY
#      VITE_MAP_TILES_TOKEN
#      VITE_STRIPE_PUBLISHABLE_KEY
```

## 4. Flutter (iOS, Android, Web)

```bash
# 4.1 Build the Android App Bundle (Play Store)
cd apps/mobile
flutter build appbundle --release \
  --dart-define=API_URL=https://benthyo-api.onrender.com/api/v1 \
  --dart-define=SUPABASE_URL=$SUPABASE_URL \
  --dart-define=SUPABASE_ANON_KEY=$SUPABASE_ANON_KEY

# 4.2 Build the iOS archive (App Store)
flutter build ipa --release \
  --dart-define=API_URL=https://benthyo-api.onrender.com/api/v1

# 4.3 Build + deploy the Web release (Cloudflare Pages)
#   `scripts/deploy-web.mjs` builds, strips the engine source maps the Flutter
#   tool copies in (`flutter.js.map`), refuses to deploy if any survive, then
#   uploads. It is the installable PWA the landing links to at
#   https://benthyo-app.pages.dev. Rebuild and redeploy whenever API_URL changes.
#   Reads SUPABASE_URL and SUPABASE_ANON_KEY from the environment or .env.
pnpm deploy:web
#    Output served from: apps/mobile/build/web/

# 4.4 Tag the release in git.
git tag -a v1.x.y -m "Release v1.x.y"
git push origin v1.x.y
```

## 5. Stripe webhook

```bash
# 5.1 In the Stripe dashboard, point the webhook to:
#      https://benthyo-api.onrender.com/api/v1/billing/stripe/webhook

# 5.2 Subscribe to the events:
#      invoice.paid
#      customer.subscription.created
#      customer.subscription.updated
#      customer.subscription.deleted

# 5.3 Test locally before you push:
stripe listen --forward-to localhost:3000/api/v1/billing/stripe/webhook
#    Stripe prints a `whsec_...` secret — set STRIPE_WEBHOOK_SECRET to it
#    in your local .env.
```

## 6. ETL first-run

The first time the ETL runs against a fresh database, the order matters:

```bash
# 6.1 Taxonomy
pnpm --filter @benthyo/etl worms          # ~3 min
pnpm --filter @benthyo/etl inat:taxon-lookup   # ~5 min (fills inat_taxon_id)

# 6.2 Dive sites (3 sources in parallel via the run-all-data script)
pnpm --filter @benthyo/etl all-data       # ~30 min on first run

# 6.3 Image backfill (heavy)
pnpm --filter @benthyo/etl wikimedia:images    # ~1 hour
pnpm --filter @benthyo/etl inaturalist:images  # ~30 min
pnpm --filter @benthyo/etl tavily:species       # ~10 min
```

The github workflow at `.github/workflows/etl-all-data.yml` runs
`all-data` weekly. For a one-off run, the script is idempotent — it
upserts on `(source, external_id)` for occurrences and on
`scientific_name` for species.

## 7. Post-deploy verification

```bash
# 7.1 Health probes (should return 200; the global prefix excludes both, so
#     there is no /api/v1/health)
curl https://benthyo-api.onrender.com/health
curl https://benthyo-api.onrender.com/ready

# 7.2 RLS test suite
psql $DATABASE_URL -v ON_ERROR_STOP=1 -f supabase/tests/rls.sql

# 7.3 Dashboard smoke
#    - Open the dashboard.
#    - Log in as the seed operator.
#    - Verify the KPI cards animate, the sightings chart renders, the
#      sites table sorts.

# 7.4 Mobile smoke
#    - Open the app on a real device.
#    - Verify the map loads, the sightings feed renders, the settings
#      banner shows the dead-letter count (should be 0 on a fresh
#      install).
#    - Trigger an account deletion from Settings and confirm the
#      auth.users row is gone.
```
