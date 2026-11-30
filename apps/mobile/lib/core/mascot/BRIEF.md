# Nudi — the Benthyo mascot

A nudibranch, drawn in code so it stays sharp at 32 px and can move.

| | |
|---|---|
| **Name** | Nudi |
| **Represents** | A dive companion: curious, unhurried, at home in the water. It is the diver who notices things — which is what a logbook and a sighting are. |
| **Conformation** | The wide, flat Spanish-dancer body: one low mantle with a pointed tail, a pale cyan rim along the foot, two tall clubbed rhinophores at the front, and the gill plume along the back. |
| **Signature feature** | The coral gill plume on its back. It opens when Nudi is pleased and droops when it is not. One feature, never three. |
| **Palette** | outline `#08262E` (ink) · body `#0E7C86` (deep) · rim `#67E0D2` (data) · plume + spots `#FF7A55` (signal) |
| **Personality** | calm, quietly proud, a little nerdy |
| **Moves** | idle (float, sway, blink), hello (lift and open the plume), think (tilt, plume half-closed), celebrate (two hops, stretch and squash), oops (squash, plume droops, squint), sleep (eyes closed, slow breath) |
| **Never** | text or logos on the body, a second signature feature, teeth, more than the three brand colours |

Why it fits: the app is a *nudibranch* ("nudi" = naked gill) logbook — divers hunt them,
photograph them, argue about them. The character says what the product is without a word.

## Where it lives in the app

- onboarding (the promise and the first win)
- empty states (`EmptyState`, small)
- the log-saved celebration and the "oops" state
- never on the chart itself: the chart is data.

## Geometry

The paths are absolute, in a `1170 × 715` box offset to `Rect.fromLTWH(200, 155, 1170, 715)`.
A mood only changes the group transform (lift, lean, squash), the plume rotation and the
lid — never the shape — so the animal is the same at every size and in every state.

## Deviation from the skill

`mascot-designer` ships Xcode + web kits and needs an OpenAI account for a one-of-a-kind
character. This app is Flutter and the account is absent, so the character is drawn with
`CustomPainter` (`lib/core/mascot/benthyo_mascot.dart`): same brief discipline, same rules,
and it animates in Flutter at any size with no image assets.