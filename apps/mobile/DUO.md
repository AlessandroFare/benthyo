# Benthyo on iPhone Duo

Brief self-authored on 2026-12-06 (the person asked for a Duo-ready layout, not a
redesign). App: Flutter, `apps/mobile`. Core loop: find a dive site on the chart,
read the briefing, log the dive or book a seat.

## The Duo story

- **The glance (outer, 466 × 678):** the chart, complete. Search, filters, the
  site sheet and the five tabs all work without opening the phone.
- **The spread (inner, 951 × 669):** the chart leads on the left page; selecting
  a site opens its preview as the right page, full height. The fold falls in the
  gutter between them (panel starts ~21 pt right of the fold at 951 pt).
- **The unfold:** the chart stays anchored; the site panel appears beside it
  instead of sliding over it. Same selection, same state.
- **Poses:** inner portrait/tabletop keep the bottom bar (horizontal bars are
  correct there). The page never gates a feature: every tab and action exists on
  both displays.
- **Hinge:** none. The fold is not an interaction.

## Audit (2026-12-06)

`node <skill>/scripts/audit.mjs apps/mobile` → 0 blockers, 0 risks, 2 checks.

| Finding | Verdict |
|---|---|
| `BoxFit.cover` on 30+ images (trip hero, species, maps) | **fine** — they fill flexible containers, not a phone-shaped fixed box. No width/height tied to the outer display. |
| Xcode version unreadable on this Windows machine | **ask** — the iOS build must use Xcode 27.1 / iOS 27.1 SDK. Not verifiable here; see Unverified. |

### Code review against compliance.md §4 (Flutter)

| Area | State |
|---|---|
| Size | `MediaQuery.sizeOf`/`LayoutBuilder` only; no `PlatformDispatcher.views.first.physicalSize` at startup. **fine**. |
| Orientation | `Info.plist` allows portrait + landscape; no `setPreferredOrientations`. **fine**. |
| Bars | Flutter draws its own bar. On a wide window (≥ 700 pt) with the system column (right inset ≥ 60 pt) the tabs render as a trailing vertical rail beside the column (`MainNavigationBar.useRail`). The outer display (466 pt, compact width) keeps the bottom tab bar: it is thumb-reachable there, and a rail would take a third of a one-hand screen. **fixed**. |
| Fold | The inner-display map spread docks the site panel right of the fold; the fold falls on the chart/gutter, not on a control or a word. **fixed for the core pair**; other screens are single-column and must be checked in the Device Hub. |
| State across the fold | State lives in Riverpod providers and the screen `State`; the wide/narrow branches only rearrange children, and no size change navigates. **fine at code level**. |
| Sheets | Site preview is docked on wide; other sheets stay modal and are centred by the system. **verify on device**. |

## Changes

- `core/widgets/main_navigation.dart`: `useRail`, `railWidth`, vertical rail.
- `core/widgets/app_scaffold.dart`: tab screens put the bar in a trailing rail
  on wide windows with the column.
- `features/dive_sites/map_screen.dart`: rail overlays the chart; site preview
  docks as the right page; top overlays and FABs stay left of the rail.
- `features/dive_sites/widgets/site_preview_sheet.dart`: `docked` presentation
  (full height, left-rounded, no drag handle, no column inset).
- `test/duo_layout_test.dart`: rail threshold (wide + column vs phone vs narrow)
  and the wide scaffold geometry (body ends at the column, bar fills it).

## Measured against layout.md

Inner landscape 951 × 669, insets 22 / 78 / 22 / 24 (top / right / bottom /
left), fold gutter 24–32 pt:

- Rail: 166 pt column block (78 inset + 88 for the pill), pill 70 pt.
- Site panel: 280 pt wide at x = 505, i.e. starts 30 pt right of the fold
  (475.5), clear of the 24 pt gutter.
- With the spread closed, chart controls and the search bar stop at x = 769,
  left of the rail at 785. With the site page open they stop at x = 489,
  16 pt left of the page.

## Unverified (needs Xcode 27.1 + iPhone Duo simulator)

- The Device Hub walk: closed/open/close-again, partial angles, tent, Split View,
  keyboard while folding, largest Dynamic Type.
- The real column width and camera occlusion (simulator only partially).
- The iOS 27.1 SDK build. This machine is Windows and has no Xcode.
- Store items: Duo screenshots and the "optimized for iPhone Duo" note.

## Notes

- Text scale is capped at 1.1 in `main.dart` (deliberate product decision, not a
  Duo change). The largest Dynamic Type therefore does not scale fully; flagged
  here because the Duo walk checks it.
