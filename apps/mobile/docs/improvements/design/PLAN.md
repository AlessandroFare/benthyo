# Benthyo mobile — improvement plan, second round (2026-12-05)

Read-only audit. No source was changed to produce this plan. Everything lives
under `docs/improvements/design/`; the first round's 35 plans are archived in
`plans-implemented-2026-12-04/` (all implemented, `strip-material-tap-effects`
closed by decision — the ink ripple stays).

Direction is fixed by `DIRECTION.md`: evolve inside the chart/salt/signal
style, crisp feel. Nothing below changes colours, type or the layout language.

## Order

### Phase 1 — quick, safe wins

| Plan | What the diver gets | Risk |
|---|---|---|
| `plans/format-date-times.md` | The last raw dates use the shared helper | Low |
| `plans/format-numbers-for-humans.md` | Remaining counts/measurements group by locale | Low |
| `plans/text-input-action.md` | Login walks email → password → sign-in from the keyboard | Low |
| `plans/gesture-detector-hit-area.md` | Profile tabs and trip day chips take a tap anywhere in their box | Low |
| `plans/web-page-transitions.md` | Drill-down pages also switch instantly on web | Low |

### Phase 2 — surfaces

| Plan | What the diver gets | Risk |
|---|---|---|
| `plans/smooth-image-loading.md` | No spinners inside photos; flat tiles everywhere | Low |
| `plans/essentials-image-cache.md` | Photos stay on the phone (mobile) instead of re-downloading | Medium (web CORS branch) |
| `plans/essentials-name-guardrails.md` | Register name refuses digits/double spaces like the claim does | Low |

### Phase 3 — feel coherence (one motion language)

| Plan | What the diver gets | Risk |
|---|---|---|
| `plans/smooth-draggable-bottom-sheets.md` | Every small sheet follows the finger and springs | Medium |
| `plans/adaptive-sheet-route.md` | Full-height pickers close with a pull, like the filter sheet | Medium |
| `plans/feel-dialogs.md` | Confirmations look and move like the rest of the app | Medium |
| `plans/feel-toasts.md` | Results read friendly, can be dismissed, destructive ones can be undone | Medium |
| `plans/feel-press-consistency.md` | Every tappable surface sinks the same way | Medium |

### Phase 4 — system and discoverability

| Plan | What the diver gets | Risk |
|---|---|---|
| `plans/flutter-slidable-controller.md` | Hidden long-press actions are discoverable first time | Low |
| `plans/design-token-drift.md` | Screens stop inventing sizes/radii per file | Medium (sweep) |
| `plans/design-icon-system.md` | One drawn hand on primary surfaces | Low |
| `plans/design-dense-screens.md` | Dive-log creation and the map overlay get a clearer rhythm | Medium |
| `plans/design-state-patterns.md` | Loading/empty/error look the same everywhere, failures say so | Medium |
| `plans/essentials-semantics.md` | Screen readers can name every icon-only control | Low |

## Rules for execution

- One plan per session, in order. Each plan is self-contained and says STOP
  conditions; obey them instead of improvising.
- After each plan: `flutter analyze` must show no new issues above the
  21-issue baseline (0 errors), `flutter test` must stay green. Plans that
  touch web (`web-page-transitions`, image cache) also need
  `flutter build web --release`.
- Haptics/sound/spring feel cannot be proven without a device: note it,
  do not claim it.
- No new dependencies except where a plan explicitly declares one (none of
  this round's plans require one; see `adaptive-sheet-route.md` for why the
  article's package is deliberately not used).
- Do not re-open `strip-material-tap-effects`: the ripple stays by decision.

## Verified clean (checked, no plan needed)

Changelog after update, selection colours, font preload, bottom padding on
detail/form pages, horizontal-list fades, page scrollbars, status-bar tap,
text-scale cap, browser tab titles, web boot splash, OG preview, friendly
error view, phone formatting, app version, tabular figures on changing
numbers, notification timezone (no local notifications are scheduled),
analytics screen names (no analytics observer exists).
