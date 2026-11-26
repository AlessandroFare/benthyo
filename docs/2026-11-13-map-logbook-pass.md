# Map & logbook pass — 2026-11-13

Status: code landed, uncommitted. Static verification only.

## Dive-site map

- Keeps the map mounted across filter/search reloads (`skipLoadingOnReload` /
  `skipLoadingOnRefresh`); a spinner shows only on first load.
- Search is debounced 300 ms and seeded from `diveSiteFiltersProvider.query`,
  so it survives tab switches.
- Camera and zoom are restored from `mapViewStateProvider`; the zoom badge is
  live.
- Locate-me (geolocator): permission flow, 10 s medium-accuracy fix, move to
  zoom 11, snackbar on failure. Android fine/coarse permissions and iOS
  `NSLocationWhenInUseUsageDescription` added.
- Screen-space clustering (64 px cells, O(n)) replaces the 80 m haversine pair
  scan; selected marker ring and semantics labels.
- Currents: half-degree snapped bounds, 450 ms debounce, model time shown.
  Sea state (SST, wave height, wind) from Open-Meteo Marine + Forecast.
- One memoized FMTC tile provider for basemap, contours and seamarks; offline
  badge; corrected layer copy.
- Scale bar, tap-to-clear, marker panned above the sheet, drag/close dismiss,
  distance from the diver, ETL facts (`travel_time_minutes`, `depth_hint`,
  `coords_precision`, `notable_species`).
- Esri World Street Map replaces OSM's public tiles for the standard basemap
  (OSM tile policy forbids app-scale use).
- Error and empty states with Retry / Reset filters.

## Logbook

- Edit and delete: online writes, or queued as `update` / `delete`. The sync
  manager now honours PATCH and DELETE instead of always POSTing.
- Form collects dive number, average depth, entry/exit time, tank size,
  start/end pressure and surface/bottom temperature. Edit mode peels the
  stored `Feel:` line back out of notes.
- List: local search (site, buddy, notes, year), sort (newest, oldest, deepest,
  longest), site names, filtered count.
- Detail: entry/exit, tank size, SAC/RMV.
- Offline creates now stay PENDING SYNC (no premature `synced_at`).
- Offline reading: the last successful list is cached per user in
  SharedPreferences (`core/offline/dive_log_cache.dart`). When the device is
  offline (or the fetch fails) the logbook merges the cache with the sync
  queue: queued inserts appear, updates replace the row, deletes disappear.
  An empty cache is never shown as an empty logbook — the screen says
  "Logbook unavailable" with Retry instead. The list shows an
  `OFFLINE · SHOWING SAVED DIVES` strip and a Retry state.
- After a queue drain (`syncEpochProvider`) the logbook refetches, so PENDING
  SYNC badges clear without a manual pull-to-refresh.

## Saved sites & certifications

- Local bookmarks (`saved_site_ids` in SharedPreferences) and `/saved-sites`
  linked from Profile.
- `GET /cert-cards` endpoint added; `/certifications` shows expiry status and a
  60-day warning.

## Measurement system (metric / imperial)

- `core/settings/units.dart`: `UnitSystem` persisted in SharedPreferences,
  `Units` formats and picker conversions. Storage stays metric; only display
  and picker values convert.
- Settings → Appearance → Measurement system (Metric · m, bar, °C /
  Imperial · ft, psi, °F).
- Converted: log form pickers (depth, visibility, avg depth, tank size,
  pressures, temps; presets in the active system), quick-log slider, sounding,
  log list and detail, profile stats and recent dives, public profile, saved
  sites, site preview (depth, visibility, distance, sea state, drift hint),
  site detail depth range, map filter depth slider, map scale bar (custom,
  because flutter_map's is metric-only), species depth range, sighting depth,
  review visibility and trip recap.
- Imperial tank sizes follow the diver convention: nominal gas capacity at
  200 bar (11.33 L → "80 cu ft"), not water volume.

## Verified

- `flutter analyze --no-fatal-infos`: 0 errors, 0 warnings (138 infos, all
  pre-existing deprecation notices).
- `flutter test`: 44 pass, including 3 clustering tests, 4 logbook/SAC tests,
  4 offline-merge tests, 3 sounding tests and 4 units tests.
- `npm run typecheck` and `npm run build` in `apps/api`: clean.

## Not verified / blocked

- No device or emulator: map camera, permission dialogs, haptics and the tile
  cache are static-analysis only.
- No local Supabase/Docker: RLS, the offline drain, update/delete against the
  real API and the cert-card listing are unverified. Migrations 064/065 remain
  unapplied.
- Windows Developer Mode is off: plugin symlink builds are blocked;
  `flutter pub get` resolves but exits 1.
- Dashboard ESLint is still blocked by the ajv mismatch. The dashboard was not
  touched in this pass.

## Deliberately skipped

- Onboarding's illustrated depth label stays in metres: it is a static chart
  drawing, not a measurement the diver entered.
- The map layer note says the current model is an ~8 km grid; that is a model
  resolution, not a dive measurement.
- Dashboard operator map: would add a map dependency to the dashboard; the app
  remains the map surface.
- Manual cert expiry editing: expiry comes from the scanned card; there is no
  edit UI yet.
- Clearing the local log cache on sign-out: it is keyed per user id, like the
  existing sync queue, but both survive a sign-out on the same device.
