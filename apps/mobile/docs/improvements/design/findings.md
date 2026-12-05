# Design findings — mobile, second review 2026-12-05

Reviewed against the live catalog (fetched verbatim 2026-12-05) after the first
round was implemented. Only what still matches is listed, in catalog order.
Each block is the finding as presented, with its article link in the file only.

**1. Load network images smoothly**

images in Flutter load with no transition, no placeholder and no failure state. They just pop in. Make it calmer: Show a plain grey box until each picture is ready and fade it in. If fails show a subtle broken image icon, never a technical message.

Link: https://flutterpro.design/details/md/smooth-image-loading

**2. Teach users swiping an item right and left for actions**

users who don't have muscle memory to look for actions behind items by swiping left and right, never find out those actions exist. Programmatically open and close those actions for the first time user opens that page to teach them the gesture.

Link: https://flutterpro.design/details/md/flutter-slidable-controller

**3. Format numbers for user's locale**

a raw `1234567` is hard to read. Users expect numbers the way their region writes them: `1,234,567` in the US, `1.234.567` in Germany. Every count, price and big number should be displayed that way.

Link: https://flutterpro.design/details/md/format-numbers-for-humans

**4. Don't use mobile page transitions on web and desktop**

web and desktop are click and open. Mobile slide and zoom transitions between pages look cheap there, so pages should switch with no transition.

Link: https://flutterpro.design/details/md/web-page-transitions

**5. Give full-screen modals the modern sheet look**

full-screen modals that open from the bottom either use the iOS 13 sheet style, which looks dated now, or just slide up mechanically. Make them modern and smooth, closing with a pull down from the top.

Link: https://flutterpro.design/details/md/adaptive-sheet-route

**6. Make the whole GestureDetector area tappable**

by default `GestureDetector` only takes taps on what its child paints, so the padding and the gaps between an icon and a text do nothing. The user taps the row and misses. The whole box should take the tap.

Link: https://flutterpro.design/details/md/gesture-detector-hit-area

**7. Format dates for user's locale**

`2016-06-24 14:44:00.000` is what `DateTime` prints, and no user should read a date like that. Show `24 July 2016, 14:44` instead, in the user's language.

Link: https://flutterpro.design/details/md/format-date-times

**8. Make bottom sheets smooth and draggable**

Material's `showModalBottomSheet` opens and closes with a mechanical, soulless motion. Bottom sheets should respond to drags smoothly.

Link: https://flutterpro.design/details/md/smooth-draggable-bottom-sheets

**9. Give every text field the right keyboard action**

users should be able to fill a form and submit it with the keyboard's action key alone: it moves them to the next field, and on the last one, submits. No tapping each field by hand.

Link: https://flutterpro.design/details/md/text-input-action
