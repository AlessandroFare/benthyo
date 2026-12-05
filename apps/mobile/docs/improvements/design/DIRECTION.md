# DIRECTION — Benthyo mobile (evolution, not a redesign)

Self-authored from the codebase, 2026-12-05. The owner asked for improvement
*inside* the current style, so this is not a replacement direction and no
three-direction exploration was run. The current look is the contract.

## Brief (from the code and the product)

- **What it is:** a dive logbook and chart for scuba divers. Explore dive
  sites on a nautical chart, log dives with marine life, follow species and
  sightings, plan trips and bookings, claim a dive centre.
- **Core action in ten seconds:** open the chart and find a dive site; or, after
  surfacing, log the dive you just did.
- **What must not change:** calm, instrument-like, offline-first. No paywall,
  no ads, no invented gamification.

## Current app — audit (keep / lose / unknown)

### Keep (contract — every plan preserves these)

1. **The chart metaphor.** Salt ground `#F2F7F8`, ink `#08262E`, dark chart
   ground `#041820`, deep teal `#0E7C86`, one coral signal `#FF7A55`. Soundings,
   contour lines and ruled sections are the richness source, not decoration.
2. **Type.** Barlow Condensed for display and numerals, Barlow for the
   interface. Negative tracking on display sizes stays.
3. **The dark glass bottom bar** with Benthyo's own glyphs, pinned to the dark
   chart material in both themes.
4. **Stamped controls:** square-ish chips/tags with letterspaced labels, hairline
   rules, `SectionHeader` with a full-width rule.
5. **Sound + haptics as one language** (`AppSound` moments), including the
   reduced-motion respect already in `PressScale` and `CountUp`.
6. **Designed emptiness:** `SpeciesThumb` bubbles and `ContourPainter` instead
   of broken-image boxes; the spring sheet for the review sheet.
7. **Data honesty:** sources stay on the row (`metadata.source`), unverified
   registry wrecks are labelled unverified, estimates are flagged, never
   presented as measurements.

### Lose (what the plans below remove)

- Mechanical Material sheets/dialogs where a small modal should move with the
  finger; spinner placeholders where a flat tile belongs.
- Raw technical error text (`'$e'`) in snackbars.
- Token drift: one-off `fontSize`, radii and colours invented per screen
  instead of the shared scales.
- Two icon hands on primary surfaces (custom glyphs on the bar and log form,
  stock Material icons elsewhere).

### Unknown (decisions for the owner, listed — not decided here)

- Whether a "Reefs" layer should follow the Wrecks layer, or reefs should be
  promoted to dive sites individually. (The registry now distinguishes kinds,
  so either is cheap to add later.)
- Whether destructive deletes (dive, photo, booking) should gain swipe actions
  at all. The plan below teaches the existing long-press instead of adding
  swipes.
- Whether the ink ripple stays. **Decided 2026-12-04: it stays.** The plan
  `plans-implemented-2026-12-04/strip-material-tap-effects.md` is closed as
  kept-on-purpose and must not be executed.

## Category default refused

Dive apps default to a blue-gradient hero, a card grid of stock underwater
photos, and a generic "Good morning, diver" home. Benthyo refuses all three:
the home is a working nautical chart, the ground is salt/paper with ink rules,
and richness comes from soundings and the chart itself, not stock photography.

## Tokens (current, to be enforced — not changed)

- Colour roles: `ground #F2F7F8`, `raised #FFFFFF`, `ink #08262E`,
  `ink2 #42646A`, `ink3 #6A8B90`, `rule #D5E4E6`, `signal #FF7A55`,
  `deep #0E7C86`, `water #E4EFF1`; dark chart `#041820/#07242F/#0A2E3A` with
  ink `#EAF6F7` and data teal `#67E0D2`. One accent (signal), one data hue
  (teal), semantic error only.
- Type: Barlow Condensed 38/30 (600, −1.2/−0.8 tracking), Barlow 20 (700),
  17 (600), 15/13 body, 11 labels (500/600, +0.2/+0.9 tracking).
- Spacing: 4 / 8 / 16 / 24 / 32 / 48. Radius: 10 / 14 / 18 / 26 / full.
- Motion: fast 150 ms, base 250 ms, slow 400 ms; press sinks fast and springs
  back slower. Reduced motion is respected in the shared widgets.

## Signature interactions already in the app (keep, extend consistently)

- The chart: one catalogue download, on-device clustering, pan is free.
- `PressScale`: sinks on press, springs back slower.
- The spring review sheet: follows the finger, fling velocity carries over.
- Count-up profile totals with tabular figures.
- The sound+haptic pair on taps, submits and errors.

## Feel tone (for the `feel` plans)

**Crisp, with a soft edge.** It is a logbook instrument divers use with wet
hands between dives: feedback must be instant and legible, never playful
bouncy. Tone lives where it already lives: `AppDurations`/`AppCurves` in
`lib/core/theme/app_theme.dart`. Changing the feel later is a token change,
not a sweep.
