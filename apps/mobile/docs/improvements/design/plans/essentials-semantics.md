# Fix: Icon-only controls have no name for screen readers

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Source**: flutter-ui-essentials applied as an audit (accessibility semantics)
- **Needs new dependency**: none

## Why

The app has zero `semanticLabel:`s. Icon buttons mostly carry tooltips (which screen readers do read), but custom surfaces do not: drawn glyphs, map markers, chip toggles and the photo remove button announce nothing. A VoiceOver/TalkBack diver meets a row of unnamed buttons.

## Where

Counts at plan time: `semanticLabel:` = 0 in `lib/`, `Semantics(` = 16.

Highest-value unnamed surfaces:

- Map markers and clusters (`marker_cluster_layer.dart`) — clusters already build a text label; single markers have none.
- Photo remove buttons (`add_sighting_screen.dart` close icon, `trip_album_screen.dart` delete path).
- Custom glyph toggles (`SoundToggleRegion` children, `ChoiceCards` answers).
- Icon-only header actions without `tooltip:` (audit per screen; `IconButton` without tooltip is the tell).

## The fix

Add labels at the interactive root, using the visible text as the label source:

```dart
// marker (single) — semantics label next to the existing cluster label
Semantics(
  label: marker.label ?? 'Dive site',
  button: true,
  child: <existing stamp>,
)

// icon-only button with a known action
IconButton(
  tooltip: 'Remove photo',
  icon: const Icon(Icons.close, size: 14),
  ...
)
```

Rules: reuse the visible label/hint text verbatim; decorative icons get `ExcludeSemantics`; toggles announce state via `toggled:`/`selected:` on `Semantics` where the widget is custom.

## Steps

1. Inventory `IconButton` without `tooltip`, `GestureDetector(onTap:)` roots, and custom toggles in `lib/features`.
2. Label them per the pattern above, screen by screen (map, auth, bookings, dive log, species, profile, social).
3. Wrap purely decorative glyphs in `ExcludeSemantics` only where they sit inside an already-labelled button.

## Check it

- `dart analyze` shows no new issues above baseline; `flutter test` green.
- `grep -rc "semanticLabel:\|tooltip:" lib/features --include=*.dart` increases; spot-check the map file.
- Manual with TalkBack/VoiceOver: the chart announces a cluster ("12 dive sites"), a site marker announces its name, photo-remove announces "Remove photo", and chip toggles announce selected/unselected.

## Don't touch

- Visuals, sizes, handlers. Labels only.
- Sites that already announce through button text.

## STOP if

- A surface's action has no honest one-line name (report it; do not invent copy).
- A check fails twice.

## When you're done

Every icon-only control says its name out loud. Run TalkBack over the map and the add-sighting photo strip.
