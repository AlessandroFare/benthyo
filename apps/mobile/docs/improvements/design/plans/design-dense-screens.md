# Fix: The two densest screens compete with themselves

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Source**: `app-designer` audit — hierarchy on dense screens (style itself unchanged)
- **Needs new dependency**: none

## Why

Two screens carry the whole product and both crowd their own primary action. The dive-log form is a six-step climb (Basics → The dive → Conditions → More detail → Your take) with no visible sense of progress, and the chart stacks search, type chips, a centres/wrecks toggle, filters, layers, scale bar and attribution over the same water. The diver's eye has to re-find the primary action on every visit.

## Where

```dart
// lib/features/dive_logs/dive_log_create_screen.dart:104 and :1189-1796 — current shape
  int _step = 0;
...
          if (_step == 0)
          if (_step == 1) ...[
            const SectionHeader(title: 'Basics'),
          if (_step == 2) ...[
            const SectionHeader(title: 'The dive'),
          if (_step == 3) ...[
            const SectionHeader(title: 'Conditions'),
          if (_step == 4) ...[
            const SectionHeader(title: 'More detail'),
          if (_step == 5) ...[
            const SectionHeader(title: 'Your take'),
```

```dart
// lib/features/dive_sites/map_screen.dart:758-981 — current shape
      body: Stack(
        children: [
          // map, clusters, search overlay, chip row, status chips,
          // scale bar, attribution, floating nav
```

## The fix

No visual redesign. Three hierarchy moves, all inside the existing language:

1. **Form progress:** add a slim step rail under the app bar in the create/edit form: six short rule segments (existing `rule`/`deep` colours), filled to the current step, labels from the existing section titles. Tapping a completed segment returns to it (steps before current only). The primary button stays where it is.
2. **One primary per screen:** in the form, exactly one filled button per step (the existing advance/save); demote secondary actions on the same step to outlined/text without changing their handlers.
3. **Map overlay order:** group the top overlay into two rows max — search row, then one chip row (types + Wrecks + Centres as a segmented pair, not separate toggles) — and move the map-type/layer button into the existing layer sheet entry point. Attribution and scale bar stay pinned bottom-left/bottom-right as today.

## Steps

1. Add the step rail (state already exists: `_step`); wire back-navigation to earlier steps only.
2. Demote secondary buttons on multi-action steps.
3. Reorganize the map overlay rows; keep every control and callback.

## Check it

- `dart analyze` shows no new issues above baseline; `flutter test` green.
- `grep -c "_step" lib/features/dive_logs/dive_log_create_screen.dart` → increases by the rail's uses only.
- Manual: start a dive log, advance two steps — the rail shows where you are and tapping step 1 returns. On the map, the top has two tidy rows and every control still does its job.

## Don't touch

- Colours, type, glyphs, the chart rendering, filters/layers behaviour.
- Form fields, validators, save logic.
- No new dependency.

## STOP if

- The step state cannot go backwards safely (unsaved-step semantics differ; report).
- A map control has no discoverable home in the two-row layout (report it instead of hiding it).
- A check fails twice.

## When you're done

The form shows its progress and the chart's controls stop competing. Start a dive log and open the chart to compare.
