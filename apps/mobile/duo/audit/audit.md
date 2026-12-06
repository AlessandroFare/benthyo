# iPhone Duo audit

Repo: `C:\Users\alefare\scuba\oceanlog\apps\mobile`  ·  stack: flutter  ·  2026-12-06

**0 blocker(s), 0 risk(s), 2 check(s).** Static evidence only: finish with the Device Hub walk (compliance.md §6).

## CHECK · Layout · Hero images filled into a phone-shaped box

- `lib/features/trips/trip_detail_screen.dart:733  "fit: BoxFit.cover,"`
- `lib/features/trips/trip_route_map.dart:89  "fit: BoxFit.cover,"`
- `lib/features/species/species_browser_screen.dart:290  "fit: BoxFit.cover,"`
- `lib/features/species/species_detail_screen.dart:79  "fit: BoxFit.cover,"`
- `lib/features/species/species_identify_screen.dart:612  "fit: BoxFit.cover,"`
- `lib/features/species/species_identify_screen.dart:678  "fit: BoxFit.cover,"`
- …and 28 more

**Fix:** On the wide inner display, aspect-fill crops the subject. Keep the focal point safe, or let art extend under the bars with backgroundExtensionEffect() / UIBackgroundExtensionView.

## CHECK · SDK · Could not read the Xcode version on this machine

**Fix:** Build with Xcode 27.1 or later (iOS 27.1 SDK). CI images too.

## Already adopted

- no · Hinge (onHingeChange / UIHingeInteraction)
- no · Reserved regions (fold, camera)
- no · Arrangement views
- no · Vertical bar edge / behaviour
- no · Sidebar tabs on the inner display
- no · Camera capture accessory
- no · Split view
