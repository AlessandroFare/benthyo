# 05 — Gate finale (Fase 5)

> Metodo: verifiche ricalcolate/eseguite in sessione (script usa-e-getta in
> `%TEMP%\gate-finale\`: `contrast.mjs`, `webprobe.mjs`, `pixelprobe*.py`,
> `mobileprobe*.mjs`; screenshot in `%TEMP%\gate-finale\`). Server: landing
> `:8091` e dashboard `:4173` attivi; mobile `:8090` avviato con
> `flutter run -d web-server --web-port 8090 --profile --no-pub
> --dart-define-from-file=dart_defines.local.json` (ricostruito dopo i fix
> gate per il re-probe). Dashboard **solo login** (nessuna credenziale
> operatore): la dashboard autenticata non è verificata. Nessun commit,
> nessun deploy, nessun contenuto inventato.
> Fonti: `REDESIGN/03-direzione-finale.md`, `REVISIONE/01-audit.md`
> (prima: app 5.5, landing 6.0, dashboard login 4.0), `REVISIONE/04-critica.md`.

## Tabella gate

| # | Voce | Verdetto | Evidenza (numeri chiave) |
|---|---|---|---|
| 1 | Contrasti (token) | **PASS** | Ricalcolati WCAG 2.x: light ink 15.82, body 6.44/6.01, muted 5.14/4.80, onAccent/fill 6.47, accentText 4.92/4.60, outlineInteractive 3.68/3.43 (non-testo); dark ink 16.80/14.84, body 10.34/9.14, muted 6.27/5.54, signal 7.21/6.37, outlineDark 3.46/3.06, data 11.63. Minimi PASS per ruolo; vedi eccezioni dichiarate sotto. |
| 1b | Contrasti su render | **PASS con FAIL parziale** | Landing hero (390+1280): fondo dominante `#00161D` → ink 16.80, body 10.34, placeholder 5.14. Dashboard login: bottone corallo reale vs onAccent 6.52, ink/campo 15.82. App onboarding/welcome: ink 15.82, body 6.44, accentText 4.92, onSignal/corallo 6.6–6.82 (mai bianco, che sarebbe 2.44). Login app: titolo large p5 4.46, sottotitolo p5 5.28. Bottom bar: non-selezionata 6.08 (ink2) / 4.86 (muted). Dettaglio specie **post-fix**: titolo p5 6.75, latino 9.38, credito 9.13 (PASS). **Residuo**: card «Species of the Day» nome 24px, p5 locale 2.27 (<3.0), mediana 6.26 — vedi Problemi aperti. |
| 2 | Tastiera/focus | **PASS web · FAIL parziale app (da codice)** | Playwright reale: landing Tab attraversa nav→ricerca→orb→CTA con ring `solid 2px` corallo su dark e ring 2px ink sul contenitore ricerca (`landing-focused-search.png`); dashboard login email→password→sign in→Google→create con ring `boxShadow 0 0 0 2px rgb(8,39,48)` su tutti i controlli. App: bottoni Material nativi OK; `Semantics(button)` espliciti su tab bar (`main_navigation.dart:650`), tile specie, maniglia sheet; **gap**: `AppIconButton`/`OceanCard`/segmented usano `GestureDetector` senza Semantics/focus (da codice, non provato su device). |
| 3 | Target minimi | **PASS app · PASS web (dopo fix di chiusura)** | App da codice/render: bottoni tema ≥48 (Filled h54), `AppCta` minH48, `AppIconButton` hit 48, bottom bar h70, maniglia sheet hit 48h, guest `TextButton` 48×48 — e fix gate segmented expand 42→48. Web misurato: dashboard login tutti h40 (PASS ≥40); landing PASS su CTA/orb/toggle/nav-link (44–48) e dock-x (min 48). Chiusura: brand, chevron split, search-links, hero-explore, link footer-colonne e footer-legal portati a `min-height:40px` e **rimisurati** (probe 1280/390: brand 127×40, chevron 40×44 a 1280 e nascosto a 390 dal nav-toggle, resto 40px, nessun overflow orizzontale). |
| 4 | Text scaling app 2.0 | **PASS (dopo fix)** | Widget test usa-e-getta (creato, eseguito, **eliminato**; 390×844, `TextScaler.linear(2.0)`, 5 tab root). Prima dei fix: Explore +142px right/+13 bottom, MyDives +42/+335 right, Trips +171/+65 right, Profile +280 bottom (SeaLife 0). Dopo i fix: **overflow=0 su 5/5** (`textscale4.log`: «All tests passed!»). Limite: stati di loading/errore (provider assenti nel test), non dati reali. |
| 5 | Reduced motion | **PASS** | App da codice: `page_transitions.dart` gate su tutti e 4 i builder (righe 17/87/157/184), `AppNetworkImage` fade→0 (61–62, 86–87), `PressScale` attenua invece di scalare. Landing: CSS `styles.css:903`, JS `home.js:11`; render Playwright `prefers-reduced-motion`: `matchMedia=true`, animazione hero `none/0s`. Dashboard: `MotionConfig reducedMotion="user"` (`main.tsx:22`), pulse `StatusPill.tsx:76`, count-up `AnimatedNumber.tsx:44`, sparkline `KpiCard.tsx:107`, stagger `DataTable.tsx:247`, toast `Toast.tsx:111`; CSS `index.css:237`. Runtime dashboard provato solo sul login (mq=true). |
| 6 | Responsive web | **PASS** | Playwright a 390/768/1280: landing e dashboard login `scrollWidth == innerWidth` (nessun overflow orizzontale di pagina). Dock landing a fine pagina (scroll forzato): 390px dock y714/h114 vs footer bottom 664; 1280px dock y702 vs footer 668 — nessun overlap (`landing-dock-bottom-*.png`). |
| 7 | Perf/SEO invarianza | **PASS** | Landing `node build.mjs`: **280 file, 25.24 MB** (baseline 280/25.2 MB; delta +499 byte). Title/meta description/OG/Twitter/canonical: 15 righe **identiche** a `34f959c` (diff vuoto). Dashboard: `pnpm typecheck` exit 0, `pnpm build` (tsc+vite) OK 9.63s. |
| 8 | Suite + analyze | **PASS** | `flutter test --no-pub`: **209/209** «All tests passed!» (prima e dopo i fix gate). `dart analyze` 41 file dello scope: **0 warning, 0 error, 13 info** (trailing comma/const/doc-comment; linee campionate anteriori allo scope, es. `main_navigation.dart:579`, `map_screen.dart:800`). Sugli 8 file toccati dal gate: «No issues found!» |

Eccezioni di contrasto **dichiarate nei token** (mai usate in quel ruolo,
confermate coerenti col codice): bianco su fill 2.57 e fill/canvas non-testo
2.57; `outlineInteractive` chiaro come testo 3.68; `#D62F00` su dark 3.77;
`outlineInteractiveDark` su `darkInset` 2.67 (sugli inset va `#A9C7CA`,
7.98); hairline `#DDDDDD` 1.36 solo decorativa. Coppie semantiche pill:
ok 5.62, warn 5.07, err 5.31; errore su canvas 6.54.

## Fix applicati dal gate (non committati)

Documentati perché i probe li hanno trovati sotto soglia. Nessun altro file
è stato modificato (oltre a questo documento).

| File | Fix | Perché (misura) |
|---|---|---|
| `apps/mobile/lib/features/species/species_detail_screen.dart` | Scrim inferiore: `begin: Alignment.center` → `(0,-0.3)`; latino alpha 0.82→0.95; credito 0.62→0.88 | Render pre-fix: latino p5 3.69 e credito p5 3.74 (<4.5) perché il blocco testo partiva dove lo scrim era ≈0. Post-fix (foto diversa, dichiarato): p5 9.38/9.13. |
| `apps/mobile/lib/features/species/species_browser_screen.dart` | Scrim SOTD: `0xCC…` stops `[0.35,1]` → `0xE6…` stops `[0.2,1]` | Eyebrow/nome cadevano a ~0.4 alpha effettiva. Migliora la mediana (6.26) ma il p5 resta 2.27: residuo sotto. |
| `apps/mobile/lib/core/theme/app_theme.dart` | Tema sunlight: `interactiveColor` da `rule` (`#AFCACD`, 1.73/1.60 misurato) a `outlineInteractive` (`#6A8B90`, 3.68/3.40) | Bordo interattivo sunlight sotto il pavimento non-testo 3:1. |
| `apps/mobile/lib/core/widgets/ui_kit.dart` | Segmented espanso `height: 42→48`; `AppGhostButton`: label/child in `Flexible`+ellipsis solo con `expand=true` | Segmented sotto 48dp; ghost button +65px overflow a textScale 2.0. |
| `apps/mobile/lib/features/dive_sites/widgets/map_explore_sheet.dart` | Hint «NEARBY SITES · PULL UP»: `Flexible+FittedBox(scaleDown)`; `height: 1.0` sul testo | Overflow +142px right e +13px bottom (peek) a textScale 2.0. |
| `apps/mobile/lib/features/dive_logs/dive_log_list_screen.dart` | Chip header Import/Export impilate a `textScaler>1.3`; stats `Row→Wrap` (loading e dati) | Overflow +42px (chip) e +335px (stats) a textScale 2.0. |
| `apps/mobile/lib/features/trips/trip_list_screen.dart` | Stats header `Row→Wrap` | Overflow +171px a textScale 2.0. |
| `apps/mobile/lib/core/widgets/async_value_widget.dart` | Dump errore debug: `maxLines: 3` + ellipsis | Overflow +280px bottom a textScale 2.0 (testo debug-only). |

Verifica post-fix: suite 209/209, analyze pulito sugli 8 file, test
textScale 5/5 overflow=0, re-probe render specie PASS (dettaglio).

### Chiusura post-gate (due residui meccanici)

- `species_browser_screen.dart`: scrim SOTD approfondito (`0xE6` stops
  `[0.2,1]` → `0xF2` stops `[0.15,1]`). Migliora il worst-case, ma il
  re-probe pixel del p5 resta da rifare (vedi Problema 1).
- `apps/landing/assets/styles.css`: `min-height:40px` su `a.brand`,
  `.search-links a`, `.hero-explore a`, `.footer-cols nav a` (gap 9→4),
  `.footer-legal a`; `.nav-split-arrow` a `min-width:40px` centrato.
  Rimisura Playwright a 1280/390: tutti 40px, nessun overflow (vedi riga 3).

## Problemi seri aperti

1. **[media] Card «Species of the Day» — nome su foto sotto soglia nei tratti peggiori (migliorato in chiusura, re-probe mancante).**
   `species_browser_screen.dart` (scrim ~r.712, nome ~r.741): nome 24px bianco,
   probe glyph-ring post-fix p5 **2.27** (<3.0 large), p10 2.49, mediana 6.26
   (foto: Red sea octopus). L'eyebrow mint 12px richiede 4.5 (probe indicativo
   ~4.1 p5 con maschera approssimata). In chiusura lo scrim è stato
   approfondito (`0xF2`, stops `[0.15,1]`) senza re-probe pixel: la leva
   residua resta meta sotto la foto come da `03 §4` — scelta di direzione.
2. **[media] App: controlli custom senza Semantics/focus.** `ui_kit.dart`
   `AppIconButton` (GestureDetector+Tooltip, ~r.233), `ocean_card.dart`
   (~r.110), segmented (~r.666): nessun `Semantics(button:true)` né nodo focus
   esplicito. Conteggio scope: 63 `Semantics(`, 33 `GestureDetector(`, 12
   `InkWell(`. Fix corretto = `FocusableActionDetector`/Semantics trasversale +
   prova TalkBack su device: fuori dal fix minimo sicuro senza device.
3. **[risolto in chiusura] Landing: target <40px su navigazione/link.**
   Brand h33, chevron 24×44, link inline hero h19–21, link footer h20:
   portati a 40px (`min-height`, chevron `min-width:40px`) e rimisurati a
   1280/390 senza overflow orizzontale. Nota: le colonne footer sono più
   alte (gap 9→4) — ritmo da confermare a schermo.
4. **[bassa] Dashboard login: fondo `#F1FBFF`** (`index.css:39`) invece del
   canvas `#FFFFFF` di `03 §6` (già segnalato in `04-critica.md`). Contrasti
   comunque PASS (bordo 3.50, errore 6.22 su quel fondo).
5. **[bassa] Landing hero: due fill corallo** in prima viewport (orb ricerca +
   CTA «Open the app» in nav) dopo il fix `f83fb0b`; su mobile 390 l'orb è una
   sbarra a tutta larghezza 326×48 (target OK, forma diversa dalla pill).
   Residuo di direzione (`03 §1.2`, `04-critica.md`), non difetto meccanico.
6. **[bassa] `outlineInteractiveDark` su inset = 2.67** (dichiarato in
   `03 §1.3`): resta da confermare a schermo che nessun bordo interattivo su
   `darkInset` lo usi come unico confine (lì va `darkInk2`, 7.98).

## Cosa NON è stato possibile verificare

- **Device reale**: TalkBack/VoiceOver, tastiera fisica sull'app,
  reduced-motion del sistema operativo in app, scaling font di sistema oltre
  il test a 2.0 già fatto.
- **Dashboard autenticata**: solo la pagina di login (nessuna credenziale
  operatore); pulse/count-up/stagger verificati da codice + login, non a
  schermo con dati.
- **Dettaglio sito (app)**: screenshot non catturato — tap guest sulle card
  dello sheet inaffidabile in questa sessione e un errore provider
  intermittente («Couldn't load sites near this spot») in una run. Verificato
  da codice: titolo sotto la foto (`dive_site_detail_screen.dart:190`),
  scrim foto `parallax_hero_photo.dart:96` (stops `[0.4,1]`, alpha 0.85),
  caption credito bianca 0.88 a 11px in basso (zona a scrim massimo).
- **Stati con dati veri a textScale 2.0**: il test gira in stati
  loading/errore (Supabase non inizializzato nel test; eccezioni
  «You must initialize the supabase instance» attese e separate dagli
  overflow). Liste popolate a 2.0 restano da provare su device/browser.
- **Skeleton/empty app con backend**: non osservati in questa sessione
  (dati arrivati prima delle catture o errore provider intermittente).
- **Re-probe specie**: la «Species of the Day» ruota — pre-fix (Mosaic
  Longarm Octopus, foto sabbiosa chiara) e post-fix (Red sea octopus, foto
  più scura) sono foto diverse; il confronto è indicativo, non A/B sulla
  stessa foto. I numeri pre-fix restano nei log in `%TEMP%\gate-finale\`.
- **Contrasto eyebrow SOTD**: maschera glyph approssimata (bianco, non mint
  esatto) — valore indicativo, non misura piena.

## Evidenza (path)

- Screenshot e log: `%TEMP%\gate-finale\` — `landing-{390,768,1280}.png`,
  `landing-tab-*.png`, `landing-focused-search.png`,
  `landing-dock-bottom-{390,1280}.png`, `landing-reduced.png`,
  `dashboard-login-{390,768,1280}.png`, `dashboard-tab-*.png`,
  `dashboard-reduced-login.png`, `m-35-explore-settled.png`,
  `m-46-sealife-settled.png`, `m-56-species-of-day-card.png` (pre-fix),
  `m-95-sea-life-tab.png`, `m-96-species-of-day-card.png` (post-fix),
  `m-01-onboarding.png`, `m-24-welcome.png`, `m-86-browse.png` (login app),
  log `webprobe.log`, `pixelprobe*.py` output, `textscale2/3/4.log`
  (utf-16), `flutter-test-final.log`, `dash-build.log`, `seo-*.txt`.
- Baseline punteggi: `REVISIONE/01-audit.md` (app 5.5 · landing 6.0 ·
  dashboard login 4.0); dopo: `REVISIONE/04-critica.md` (explore 6.5,
  sea life 5.5, auth/welcome 7, landing hero 7).
