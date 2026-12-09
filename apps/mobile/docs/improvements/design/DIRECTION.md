# DIRECTION — Benthyo mobile (premium field guide)

Adopted 2026-12-07 from the owner's two mockups (`benthyo-light.html`,
`Benthyo Premium Redesign.html`). It replaces the earlier "hydrographic chart"
direction: the chart is still the product, but the interface around it is now a
warm, photographic field guide rather than an instrument panel. Every screen is
measured against the light mockup; the dark mockup fixes the night language.

## Brief

- **What it is:** a dive logbook and field guide. Find a site, log the dive,
  keep a life list of what you saw, plan the next trip.
- **Core action in ten seconds:** open Explore and tap a site; or, after
  surfacing, log the dive you just did.
- **What must not change:** calm, offline-first, honest data. No paywall, no
  ads, no invented gamification. Nudi (the mascot) stays.

## Contract (every screen preserves these)

1. **Waves are the signature.** Headers open with a layered wave band (three
   slow layers, 8–12 s), the front layer always the page ground. Waves are
   still under reduced motion and in the sunlight theme.
2. **Depth, not flatness.** The page has a ground (`ground`) and raised cards
   (`card`); the header is the water above it. A rounded sheet may overlap the
   hero by ~28 pt.
3. **Three card weights.** Hero 28, data 20, list 16 (`AppRadius.hero/data/list`).
   Cards carry a hairline rule and a soft shadow, never a heavy border.
4. **Glass only where the world shows through:** over the map, over photos, and
   on the hero controls. Never on body cards.
5. **A number gets a chart.** Trend numbers use `Sparkline`; distributions use
   bars; depth uses the vertical water column; climate uses twelve monthly bars.
6. **Photos tell the truth.** Full-bleed hero photos get a two-stop scrim and a
   licence credit where the source requires it. Missing photos fall back to
   drawn `SpeciesThumb` bubbles, never a broken-image box.
7. **Nudi belongs to the water.** The mascot sits on the wave crest in the
   Profile header and beside the collection progress in Sea life. It is drawn,
   not emoji, and respects reduced motion.
8. **Data honesty.** Sources stay on the row; model values are labelled as
   models; estimates carry `~`; unverified wrecks are labelled unverified.

## Tokens

- Light: `ground #F3FAFA`, `card #FFFFFF`, `ink #0B2733`, `ink2 #4C6B76`,
  `ink3 #6F8B92`, `rule #DCE9EC`, `deep #0B7A75`, `signal #CE421D` (white on
  signal), `mint #BFEDE6`, `mintInk #063B3B`, `navy #07494F`, `abyss #052F3A`,
  `sun #F2B632`.
- Dark: `ground #051C24`, `card #0A2A33`, ink lightened to mint-white, rule
  dimmed; the same deep teal and coral signal.
- Sunlight: flat, maximum contrast, no blur, no animation; the same roles.
- Gradients: `seaHeaderGradient`, `deepHeaderGradient`, `darkHeaderGradient`;
  `oceanGradient` for the downward water column; `depthScale` for rulers.
- Type: Barlow Condensed 40/34/28/24/22 display and numerals; Barlow 20/17/15/13
  for the interface; 11 labels, +0.9–1.2 tracking.
- Spacing: 4 / 8 / 12 / 16 / 24 / 32. Radii: 16 list, 20 data, 28 hero, full.
- Motion: 200–350 ms, `easeOutCubic`; reduced motion is respected in the shared
  widgets (`WaveHeader`, `Sparkline`, `CountUp`, `PressScale`).

## Navigation

Floating, theme-aware: white surface with a teal edge in light, deep teal in
dark, a pill behind the active item. On iPhone Duo the bar becomes a side rail.
Settings live in the Profile header, not in the bar.

## Keep

- The chart: one catalogue download, on-device clustering, free pan.
- `PressScale`, the spring review sheet, count-up totals.
- Sound + haptics as one language (`AppSound`), including its reduced-motion
  respect.
- `SectionHeader` for long reference pages; premium pages compose cards instead.

## Lose

- The dark "instrument panel" cards on public pages (site detail, preview).
- One-off radii, fonts and colours per screen; use the three card weights.
- Blur on body cards; glass is for the map, photos and hero controls only.
- Emoji or stock glyphs standing in for Nudi or a species photo.

## References

- Light mockup, 13 screens: `benthyo-light.html` at the repo root.
- Dark/light premium views: `Benthyo Premium Redesign.html` at the repo root.
- Direction of record for code: `lib/core/theme/app_theme.dart`.

## Audit 2026-12-09 (app-designer pass)

Screenshot audit of the shipped app (guest + logged-in demo) with a
fresh-eyes critic over three rounds; full log in CRITIQUE.md next to this
file. Scores final: Concept/Richness/Signature/Fidelity 4, rest 3.

Kept and defended: hydrographic chart as home surface, teal = data /
coral = action, mono telemetry, Nudi mascot, the Sounding save moment.
Category default refused again: stock-photo dive apps.

Fixed from pixels this pass: welcome logo lockup unified
(`BenthyoLockup`, hero flight welcome->login), avatar initials fallback
on broken photo URLs, stretched hero pills, PageHeader subtitle collision,
best-season label derived from monthly counts, junk-prefix site names,
"0 cm" -> em dash, floating toasts docked above CTAs, sounding contour
rings + mono numeral + bigger bubbles, press feedback + staggered list
entrances + drill-down/modal route motion on web, medical form requiring
every answer, confirm dialogs on destructive actions.

