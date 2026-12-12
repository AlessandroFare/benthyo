# 03 — Correzioni trasversali (Fase 3, step 1)

> Scope eseguito: solo punti 1–6 del brief trasversali (componenti/token
> condivisi). Nessun commit, branch `revisione-redesign` invariato.
> Fonti: `01-audit.md`, `01a-unslop.md`, `01b-polish.md`,
> `01cd-copy-coerenza-motion.md`, `REDESIGN/03-direzione-finale.md`.
> Valori dei token esistenti non cambiati (regola di fase): dove il valore
> token è il problema, è in «Proposte di sistema (non applicate)».

## 1. Loading disciplinato — `AsyncValueWidget`

**Fix applicato.** `apps/mobile/lib/core/widgets/async_value_widget.dart`:
da `StatelessWidget` a `StatefulWidget` con **firma pubblica invariata**
(stessi parametri: `value`, `data`, `loading`, `error`, `empty`, `isEmpty`,
`onRetry`). Solo il ramo spinner di default è ritardato:

- delay 300 ms prima di mostrare lo spinner (`SizedBox.shrink()` finché il
  timer non scade: un load da cache <300 ms non lampeggia più);
- min-display 500 ms una volta mostrato (se i dati arrivano prima, lo
  spinner resta fino a scadenza e solo dopo passa al contenuto);
- timer annullati in `dispose`/`didUpdateWidget`.

**Contratto skeleton verificato**: se il chiamante passa `loading:` (skeleton
tipizzato o qualsiasi placeholder), i timer non vengono mai armati e il
placeholder è mostrato subito — nessun sito skeleton passa dallo spinner.
Stessa cosa se `loading:` viene aggiunto a runtime (stato spinner azzerato).

**Test**: aggiunti 2 test in `test/async_value_widget_test.dart`
(ritardo+tenuta dello spinner di default; skeleton custom immediato).
I 5 test preesistenti passano invariati → il comportamento nuovo non rompe
il contratto esistente. Suite completa: vedi «Verifica».

## 2. Un sistema skeleton — `AppSkeleton`

**Fix applicato ovunque mappabile 1:1.** `ShimmerSkeleton` e `ListSkeleton`
non esistono più come widget; resta solo `SkeletonBox` (la forma) in
`lib/core/widgets/shimmer_skeleton.dart`, da avvolgere in `AppSkeleton`
(`ui_kit`, skeletonizer) come già facevano i siti esemplari
(`_DirectorySkeleton`, `_TripDetailSkeleton`). Dimensioni dei layout
invariate: stessi `SkeletonBox`, stessi contenitori/altezze.

Siti sostituiti (wrapper `ShimmerSkeleton(child:)` →
`AppSkeleton(enabled: true, child:)`, forme intatte):

| File | Forma |
|---|---|
| `lib/features/trips/trip_list_screen.dart` | card h88 (stamp 56×52, righe 140×16/170×12/80×10, 28×28) |
| `lib/features/bookings/booking_list_screen.dart` | blocco h92 (+ import shimmer rimosso, inutilizzato) |
| `lib/features/sightings/sightings_feed_screen.dart` | blocco h120 (+ import rimosso) |
| `lib/features/operators/operator_list_screen.dart` | blocco h64 (+ import rimosso) |
| `lib/features/dive_logs/dive_log_list_screen.dart` | riga h92 (84×11, 150×23, 110×11, 54×40) |
| `lib/features/species/species_browser_screen.dart` | tile 190 (foto 116 + 110×15/76×11) |

`ListSkeleton` (3 usi in `lib/features/search/global_search_screen.dart`):
sostituito con `_SearchRowsSkeleton` locale — stesse righe di prima
(leading 40×40, 160×16, 100×12, trailing 56×24, stessi padding/bordo),
avvolte in `AppSkeleton(enabled: true, ...)`.

Bonus stessa classe: `sighting_photo_gallery.dart` aveva `SkeletonBox`
nudi senza alcun wrapper (nessuna animazione, fuori sistema): avvolti in
`AppSkeleton(enabled: true, ...)` — stesse misure 110×110.

**Rimandati**: nessuno dei punti 2. Resta `SkeletonBox` come primitiva di
forma dentro `AppSkeleton` (scelta dichiarata: è la forma, non un secondo
sistema di animazione).

## 3. Press scale unico 0.92 (solo componenti core)

**Fix applicato** — tutte le scale press in `lib/core/widgets/` a `0.92`:

| File | Prima | Dopo |
|---|---|---|
| `press_scale.dart` (default del token `PressScale`) | 0.97 | **0.92** |
| `ui_kit.dart` `AppCard` | 0.985 | 0.92 |
| `ui_kit.dart` `AppCta` | 0.97 | 0.92 |
| `ui_kit.dart` `AppGhostButton` | 0.97 | 0.92 |
| `ui_kit.dart` `AppChip` | 0.95 | 0.92 |
| `ui_kit.dart` `AppSegmented` (×2) | 0.96 | 0.92 |
| `ui_kit.dart` `AppField` | 0.99 | 0.92 |
| `main_navigation.dart` (tab item) | 0.96 | 0.92 |
| `ocean_card.dart` (`AnimatedScale` proprio, non `PressScale`) | 0.98 | 0.92 |

Già a 0.92 e invariati: `AppIconButton` (`ui_kit.dart`), `photo_carousel.dart`.
Non-press lasciati stare: `AnimatedScale` di selezione in `main_navigation`
(1.06) ed entrance di `empty_state` (0.92→1) — non sono feedback di pressione.
I due usi di `PressScale` senza `scale:` in `choice_cards.dart` prendono il
nuovo default 0.92 (era 0.97).

**Rimandati (fuori scope core, step per-superficie)**: scale esplicite in
feature — `marker_cluster_layer.dart:422` (0.94), `:487` (0.9),
`social_feed_screen.dart:147,221` (0.98 ×2). Da portare a 0.92 negli step
per-superficie, non qui.

## 4. Dashboard reduced-motion (`framer-motion` 11)

Libreria motion verificata da `apps/dashboard/package.json`: `framer-motion`.
**Verifica dell'effetto reale** (sorgente framer-motion 11.18.2 in
`node_modules`): `MotionConfig reducedMotion="user"` spegne solo le chiavi
**posizionali** (transform/layout: `x/y/scale/...` → istantanee); NON spegne
opacità, `pathLength`, delay di stagger, né il count-up manuale (RAF).
Quindi la sola config non chiude i finding: servono i gate puntuali sotto,
solo nei componenti condivisi dove la config non basta.

**Fix applicati:**

- `src/main.tsx`: `<MotionConfig reducedMotion="user">` in radice (non
  esisteva). Chiude la classe transform ovunque (toast x/scale, righe `y`,
  page-enter `y`, layout animations).
- `src/components/shared/StatusPill.tsx`: il pulse è **opacità in loop**
  (2.4 s, `repeat: Infinity`) → `useReducedMotion()`: con reduced-motion il
  punto resta statico (niente `motion.span` pulsante, resta il dot pieno).
- `src/components/dashboard/KpiCard.tsx`: il **count-up era già gated**
  (delega a `AnimatedNumber`, che ha `useReducedMotion` — il finding grep di
  01cd non vedeva la delega): nessun duplicato. Gate aggiunto solo allo
  sparkline `motion.polyline` (draw `pathLength` 0.9 s, non posizionale):
  `initial={reduceMotion ? false : { pathLength: 0 }}`.
- `src/components/shared/Toast.tsx`: spring — la parte transform è chiusa
  da `MotionConfig`; la gamba opacità springerebbe ancora → con
  reduced-motion `transition={{ duration: 0 }}`.
- `src/components/shared/DataTable.tsx`: stagger righe — `MotionConfig`
  toglie `y` ma il delay `i*0.025` resterebbe sulla fadina di opacità →
  con reduced-motion `initial={false}` (righe già visibili, niente delay).
- `src/components/analytics/MetricStrip.tsx`: idem — delay/duration a 0 con
  reduced-motion.

**Già gated, non duplicato (dichiarato)**: `AnimatedNumber` (count-up),
`AnimatedPage` container (`initial` spento con `useReducedMotion`; il
`y` dei figli è coperto da `MotionConfig`), `Login`, `TopBar`,
`DashboardLayout` (hanno già `useReducedMotion`).

**Rimandato**: `src/pages/Dashboard.tsx:276` (stagger attività,
`delay: i*0.03`) — è una pagina, fuori scope di questo step («niente
schermate»): `MotionConfig` spegne già lo `y`, restano opacità+delay.
Chiuderlo nello step per-superficie Dashboard.

## 5. App reduced-motion — transizioni e fade foto

**Fix applicato** (solo gating, nessuna curva/durata nominale cambiata):

- `lib/core/router/page_transitions.dart`: gate
  `MediaQuery.disableAnimationsOf(context)` → `return child` (contenuto
  istantaneo) in tutti e quattro i builder: `FadeUpPageTransitionsBuilder`,
  `_sharedAxisHorizontal` (copre `SharedAxisHorizontalTransitionsBuilder` e
  `drillDownPage` 300/240 ms), `modalPage` (260/200 ms),
  `ScaleFadeTransitionsBuilder`. Pattern coerente con `press_scale.dart` e
  `shimmer_skeleton.dart` già presenti.
- `lib/core/widgets/app_network_image.dart`: `reduceMotion` da
  `disableAnimationsOf` → fade 200 ms a `Duration.zero` in entrambi i
  rami (`CachedNetworkImage.fadeInDuration` e `AnimatedOpacity` del ramo
  `Image.network`/`frameBuilder`).

Nota: `CustomTransitionPage` conserva la durata di route dichiarata
(300/260 ms) perché non è leggibile dal contesto alla creazione della
pagina; con reduced-motion il contenuto è però reso subito e senza
slide/scale/fade (il gate è nel `transitionsBuilder`).

## 6. Raggi landing ai token

Token esistenti in `apps/landing/assets/styles.css:75-77`:
`--radius-sheet: 20px`, `--radius-card: 14px`, `--radius-control: 8px`
(invariati). Mapping applicato (solo sostituzioni letterale→token, nessuna
ristrutturazione) in `styles.css` (12) e `explore.css` (8):

| Letterale | Token | Dove (ruolo) |
|---:|---|---|
| 8px ×4 + ×1 | `--radius-control` | valore già uguale al token (styles ×4, explore ×1) |
| 7px | `--radius-control` | `.brand-icon` 26px; chip explore |
| 6px ×2 + ×1 | `--radius-control` | footer brand-icon 22px; chip 11px (styles), chip explore |
| 9px | `--radius-control` | bottleneck explore (padding 8px 2px) |
| 10px ×3 + ×3 | `--radius-control` | nav-menu link, nav-toggle 48px, base-toggle; explore-search-btn 44px, legend, basemap |
| 12px | `--radius-card` | `.leaflet-popup-tip` (pannello piccolo) |
| 13px | `--radius-card` | `.explore-tabs` (contenitore segmentato) |
| 24px | `--radius-sheet` | `.search-pill` mobile in colonna (pannello) |

**Rimandati (non mappabili 1:1 senza distorcere la geometria)** —
`styles.css`: `42px` (:468, cornice telefono `.phone`) e `32px` (:483,
schermo `.win`, concentrico alla cornice meno padding 12px): sono un mock
di device, non una superficie UI della scala 8/14/20; `2px` ×3 (:431 tick
sounding 3×58, :477 pulsante laterale telefono 3px, :1004 span nav-toggle
h2px) e `3px` (:1711 barra rev-bars h6px): raggi di micro-geometrie più
piccoli del token minimo 8px. `app-demo.css` intero **non toccato**: i
valori frazionari (14.5px, 15.8px, …) sono la replica dell'app in scala nel
mock telefono; mapparli su 8/14/20 romperebbe le proporzioni del mock.
Restano letterali approvati `999px/9999px/50%` (full/cerchio): non esiste
un token `--radius-full` (vedi Proposte).

## Verifica (esiti esatti)

Baseline dichiarata prima delle modifiche:

- `dart analyze` sui 16 file app da toccare: **1 issue** —
  `info main_navigation.dart:579 require_trailing_commas` (preesistente).
- `flutter test --no-pub` (async_value + press_scale + theme_contrast):
  **16/16 verdi**.

Dopo le modifiche:

- `dart analyze` sugli stessi file + `test/async_value_widget_test.dart`:
  **stessa singola info preesistente** a `main_navigation.dart:579`,
  0 nuovi warning/errori (i 2 `prefer_const` introdotti dal test aggiunto
  sono stati corretti prima della chiusura).
- `flutter test --no-pub test/async_value_widget_test.dart
  test/press_scale_test.dart test/theme_contrast_test.dart
  test/ocean_card_test.dart test/choice_cards_test.dart
  test/widget_test.dart`: **23/23 verdi**.
- `flutter test --no-pub` (suite completa): **209/209 verdi** (include i
  2 nuovi test spinner/skeleton: file async a 7/7).
- Dashboard: `pnpm typecheck` → **pulito**; `pnpm build` → **OK**
  (tsc + vite build, 3036 moduli, built in 20.96s; solo l'avviso
  browserslist-caniuse-lite preesistente).
- Landing: `node build.mjs` → **OK** (`dist/ staged: 280 files, 25.2 MB
  (18 generated pages, 25 urls in sitemap)`; `dist/` è ignorato da git).

Ambiente: `flutter`/`dart` non erano nel PATH di questa shell; usato
`C:\Users\alefare\flutter-sdk\bin\flutter.bat` (Flutter 3.50.0, Dart
3.14.0). Nessun `flutter run` eseguito.

## Rimandati (con motivo)

| Punto | Cosa | Motivo |
|---|---|---|
| 3 | Scale press 0.94/0.9/0.98 in `marker_cluster_layer.dart`, `social_feed_screen.dart` | Fuori dai componenti core: step per-superficie |
| 4 | Stagger `Dashboard.tsx:276` (opacità+delay residui) | File pagina: «niente schermate» in questo step |
| 6 | `42px/32px` cornice telefono, `2px/3px` micro-geometrie, `app-demo.css` scalato | Non mappabili 1:1 sui token 8/14/20 senza distorsione (vedi §6) |
| 1–6 | Finding per-superficie (skeleton mancanti su dettagli specie/sito/dive, token login dashboard, copy, ecc.) | Step per-superficie successivi, fuori scope |

## Proposte di sistema (non applicate)

1. **Token `--radius-full` mancante**: in landing `999px/9999px` restano
   letterali perché `styles.css` dichiara solo sheet/card/control.
   Proposta: aggiungere `--radius-full: 9999px` ai token (valore nuovo,
   nessun token esistente cambiato) e migrare i letterali full.
2. **Raggi device/micro**: proposta di coppie token dedicate —
   `--radius-device: 42px` + schermo concentrico 32px per il mock
   telefono, e `--radius-micro: 2px` (o 3px) per tick/barre — oppure
   accettare esplicitamente il mapping su sheet/control con controllo
   visivo in screenshot. Decisione da prendere prima dello step landing.
3. **`app-demo.css`**: la replica scalata dell'app nel telefono usa raggi
   frazionari coerenti con la scala del mock; proposta: dichiararla
   eccezione documentata (mock, non superficie) invece di normalizzarla.
4. **Press fuori core** (§3 rimandati): portare anche le feature a 0.92
   negli step per-superficie chiude la classe «7 scale press» segnalata
   in 01cd senza toccare questo step.
