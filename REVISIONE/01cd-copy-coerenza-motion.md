# 01cd — Copy, coerenza trasversale e motion (Fase 1c+1d)

> Audit in sola lettura, branch `revisione-redesign`. Nessun codice modificato.
> Fonti: `REDESIGN/03-direzione-finale.md` (fonte #1), `REDESIGN-WEB/02-modalita.md`,
> skill `charles-unslop` (pass 1 Copy) e `charles-ux-animation` (inventario +
> severità broken/friction/polish) lette via skill tool (base dir reale:
> `C:\Users\alefare\scuba\.agents\skills\…`; il path `.agents\skills` sotto
> `C:\Users\alefare\` indicato nel brief non esiste). Nessuno script delle skill eseguito.
>
> **Lingua del prodotto (verificata dai file): inglese** in tutte e tre le
> superfici — landing (`apps/landing/index.html`), dashboard
> (`apps/dashboard/src/pages/Login.tsx` ecc.), app mobile
> (`apps/mobile/lib/…`, es. `gear_list_screen.dart:61`). I documenti di
> direzione sono in italiano, la UI no.

Pattern grep dichiarati (conteggi reali, ripgrep su `apps/…`):

- A1: `seamless|all-in-one|all in one|effortless|powerful|ultimate|revolutionary|world-class|cutting-edge|game-chang|supercharge|elevate|unlock|harness|leverage` (case-insensitive)
- Tipografia: `Barlow|Fraunces|Plus Jakarta|JetBrains|font-family`
- Raggi: `border-radius:\s*[0-9]+px|rounded-\[|Radius\.circular\(`
- Hex: `#[0-9a-fA-F]{6}\b` (conteggi `-o`), mobile anche `Color\(0x[0-9a-fA-F]+\)`
- Motion: `transition|animation:|@keyframes|duration-`, `prefers-reduced-motion|disableAnimations|useReducedMotion`, `Duration\(milliseconds:\s*\d+`
- Unità/date: `toStringAsFixed|DateFormat\(|NumberFormat\(`

---

## A) Copy

### A.1 Frasi generiche_scambiabili

Buona notizia prima: il grep A1 non trova `seamless`/`all-in-one`/`powerful`
nella copy reale (i match sono nomi propri nei JSON dati e `ElevatedButton`
Flutter). L'H1 è specifico e supera il test del concorrente:
`Know the dive before the boat leaves.` (`apps/landing/index.html:105`).
Restano poche chiusure generiche:

| # | Severità | File:riga | Frase | Proposta (1 riga, non applicata) |
|---|---|---|---|---|
| A1.1 | bassa | `apps/landing/index.html:107-109` | «Find the site, read how to get in, and book your seat on the boat, **all in one app**.» | Tagliare «all in one app»: la frase ha già i tre lavori specifici; aggiungere «Map, booking and logbook, no group chat, no paper logbook.» |
| A1.2 | bassa | `apps/mobile/lib/features/gear/gear_list_screen.dart:61` | subtitle «Service intervals, hydro and VIP — **all in one place**.» | «Service intervals, hydro and VIP, with the next date on each line.» |
| A1.3 | bassa | `apps/mobile/lib/features/profile/settings_screen.dart:509` | subtitle «**Everything** you can unlock, and what you have» | Nominare ciò che la schermata elenca già sotto, es. «Badges, levels and what you have earned.» |
| A1.4 | media | `apps/dashboard/src/pages/Login.tsx:235` | «**Every** dive, **every** site, on one chart.» — assoluto non verificabile + ritmo da template | «Roster the day's boats, then read the season on one chart.» (i fatti sono nelle due righe sotto, `:238-239`) |
| A1.5 | media | `apps/landing/index.html:293` | «Log a dive **in under a minute**» | Numero o niente: «Log a dive on the boat ride home.» (claim vedi A.3) |

### A.2 Ripetizioni

| # | Severità | File:riga | Evidenza | Proposta |
|---|---|---|---|---|
| A2.1 | media | `index.html:134` vs `:152` vs `:161` | Gli stessi tre numeri (`{{sites}}`, `{{wrecks}}`, `{{centres}}`) sono detti **tre volte in ~30 righe**: link hero-explore (`:134`), nota campione (`:152`, solo `{{records}}`), proof band (`:161`). Il concetto «records on the chart» è già completo alla prima occorrenza. | Tenere la proof band (`:161`), tagliare la riga hero-explore (`:134`) o ridurla a un link «Explore the chart» senza numeri. |
| A2.2 | bassa | `index.html:104` vs `:107-109` | Eyebrow «dive map, booking and logbook» poi lede che ristata gli stessi tre lavori («Find the site… book your seat… Your logbook comes along»). | Eyebrow con il mondo, non l'elenco: «Benthyo» secco, o «For divers, centres and clubs». |
| A2.3 | bassa | `index.html:357-358` | Eyebrow «Questions, answered» + H2 «The short answers.»: sinonimo della stessa frase. | Un solo dei due: H2 «Domande frequenti» → in EN «Questions, answered.» e via l'eyebrow. |
| A2.4 | bassa | `apps/landing/scripts/pages.mjs:81` vs `index.html:205-207` | Meta description della pagina dive-sites quasi identica al testo in pagina («depth, level, entry and mooring where a centre has written them down»): stessa frase in due posti, una invisibile. | Meta con la fonte («compiled from public datasets», già a `pages.mjs:122`), corpo invariato. |

### A.3 Claim non verificabili e numeri hardcoded vs calcolati

Verificato positivo: i numeri della landing **sono calcolati**, non scritti a
mano — `apps/landing/build.mjs:57-59` inietta `{{sites}}`/`{{wrecks}}`/
`{{records}}` da `meta.sites.*`. Nessun numero inventato trovato nei conteggi
hero/proof.

| # | Severità | File:riga | Evidenza | Proposta |
|---|---|---|---|---|
| A3.1 | media | `index.html:293` | «in under a minute»: tempo non misurato né dichiarato altrove. | Vedi A1.5. |
| A3.2 | bassa | `index.html:140` + `:143` | «38.4 m» hardcoded nella sounding demo; è dichiarato campione («Logged max depth of the last dive» `:143`), quindi onesto — ma resta un numero scritto a mano in pagina. | Etichettare «Sample» nel testo visibile vicino al marchio, o generarlo dagli stessi dati della chart. |
| A3.3 | info | `index.html:130` | «Free for divers. No ads.» — claim di business, non verificabile da codice in scope. | Verificare col proprietario; se vero, resta. |
| A3.4 | info | `index.html:225-226` | «when someone cancels, the first diver in line gets the seat» — claim comportamentale (waitlist FIFO) non verificato in questa fase. | Verificare sul comportamento prodotto prima di tenerla come promessa. |

### A.4 Incoerenze di tono, unità, formati

| # | Severità | File:riga | Evidenza | Proposta |
|---|---|---|---|---|
| A4.1 | media | `Login.tsx:81` vs `index.html:140` vs `apps/mobile/lib/core/settings/units.dart:93-94` | Stesso concetto (sounding/profondità) in tre forme: «**38 M**» (maiuscolo, 0 decimali, Login) · «38.4 m» (minuscolo, 1 decimale, landing) · mobile centralizzato `toStringAsFixed(1)` m/ft (`units.dart:93-94`). | Una forma sola ovunque: `38 m` o `38.4 m`, minuscolo. |
| A4.2 | bassa | `apps/mobile/lib/features/sightings/sightings_feed_screen.dart:406`, `challenges_screen.dart:24`, `profile/cert_card_scan_screen.dart:141` | Date UI in tre formati: `d MMM yyyy` maiuscolo, `MMMM yyyy` maiuscolo, `yyyy-MM-dd` grezzo in stringa UI («Expiry: 2026-…»). | Un helper data-formatter UI unico (lo stile leggibile maiuscolo dei primi due); `yyyy-MM-dd` solo in export/CSV (`dive_csv.dart:87`, corretto lì). |
| A4.3 | bassa | `apps/mobile/lib/features/dive_logs/dive_log_create_screen.dart:825,848,1641` | Regola «0 decimali se intero, altrimenti 1» duplicata 3 volte inline, fuori da `units.dart:85` che la centralizza per i litri. | Spostare la regola in `units.dart` e riusarla. |
| A4.4 | info | `dive_export_service.dart:172,261` | Export GPX a 2 decimali (`depthM.toStringAsFixed(2)`): formato dati, accettabile, ma diverso dall'UI (1 decimale). | Nessuna azione; annotato per non confonderlo con A4.1. |

Nota tono: sentence case rispettato nelle superfici lette; il maiuscolo è
confinato a micro-label (es. `badge.tsx:6`, `tabs.tsx:29`, ambedue 11px) —
conforme a `03 §2`. Nessun finding.

---

## B) Coerenza trasversale

### B.1 Token letterali (conteggi grep)

Pattern `#[0-9a-fA-F]{6}\b` su `apps/`: **landing assets 146** · **dashboard
src 74** · **mobile lib 13** hex letterali ma **204** `Color(0x…)` ·
**mobile `app_theme.dart` 92** di quei 204 (casa-token, atteso).

| Area | Totale | Concentrazione | Residuo fuori dai token |
|---|---|---|---|
| Landing `assets/` | 146 | `styles.css` 49, `app-demo.css` 47 (file-token/demo) | `relief.js` 15, `explore.css` 9, `explore.js` 6, `catalog.js` 5 |
| Dashboard `src/` | 74 | `index.css` 30 (token `:root` atteso) | `QrPoster.tsx` 14 (hex inline + stack font inline, `:81-85`), `useChartTheme.ts` 9 (palette chart, atteso), `SlotsPage.tsx` 8 |
| Mobile `lib/` | 13 hex + 204 `Color(0x)` | `app_theme.dart` 92 | `benthyo_mascot.dart` 16 (illustrazione, atteso), `map_explore_sheet.dart` 9, `site_thumb.dart` 7, `species_thumb.dart` 6 |

Lettura: i token veri esistono e concentrano il colore; i residui sono in
file-componente (`QrPoster`, `SlotsPage`, sheet/thumbnail mobile) — severità
**bassa-media**, sono i punti dove un cambio token non arriverebbe.

### B.2 Alias duplicati

| Severità | File:riga | Evidenza |
|---|---|---|
| bassa | `apps/landing/assets/styles.css:69-71` | `--display: var(--sans); --body: var(--sans);` — tre nomi, un valore. Dichiarato nel commento, ma è un alias morto: chi cerca il ruolo «display» non trova una regola diversa. |
| bassa | `apps/dashboard/tailwind.config.js:93-95` | `sans`, `serif` e `display` = stack Plus Jakarta identici. L'alias `serif` è fuorviante (nessun serif) e rischia riusi sbagliati. |

### B.3 Raggi fuori scala approvata (8 / 14 / 20 / full — `03 §3`)

Conteggio letterali `border-radius` in landing (`styles.css`+`explore.css`+
`app-demo.css`): `999px` ×15 e `9999px` ×3 (full, ok) · `8px` ×5 (ok) ·
**fuori scala ×20**: `10px` ×6, `12px` ×3, `6px` ×3, `2px` ×3, `7px` ×2,
`42px`,`32px`,`24px`,`13px`,`9px`,`3px` ×1 cad.

Esempi: `styles.css:205` (7px), `:372` (24px, search-pill mobile),
`:468` (42px), `:483` (32px), `explore.css:120` (13px), `:133` (9px).
Mobile: token `AppRadius` prevalente, residui letterali
`trip_list_screen.dart:439` (`circular(13)`), `species_quiz_screen.dart:116`
(`circular(15)`). Severità **media** (la scala approvata esiste già:
`--radius-control/card/sheet` a `styles.css:75-77`, largamente ignorata).

### B.4 Componenti duplicati / anatomie divergenti

| Severità | Componente | Evidenza |
|---|---|---|
| media | Skeleton ×3 sistemi (mobile) | `AppSkeleton` via skeletonizer (`lib/core/widgets/ui_kit.dart:89-103`, usato es. `trip_detail_screen.dart:389,691`) · `ShimmerSkeleton`+`SkeletonBox` (`shimmer_skeleton.dart:9`; `dive_log_list_screen.dart:201`, `trip_list_screen.dart:81`, `sightings_feed_screen.dart:134`, `species_browser_screen.dart:902`) · `ListSkeleton` (`global_search_screen.dart:212,359,554`). Tre anatomie di caricamento, tre rese. |
| bassa | Back button (mobile) | Condiviso in `app_scaffold.dart:63` e `ui_kit.dart:207,943`, ma ad-hoc `Icons.arrow_back` in `medical_form_screen.dart:174` e `challenges_screen.dart:45`. |
| bassa | Back button (dashboard) | Nessun componente back condiviso trovato: `ArrowLeft` inline ×2 in `SpeciesDetail.tsx:41,61` e `CustomerDetail.tsx:73,109`. |
| media | Press (mobile) — vedi anche C | `PressScale` dedicato (`press_scale.dart:12-58`, default 0.97) **e** scale inline divergenti in `ui_kit.dart`: 0.985 (`:164`), 0.92 (`:234`), 0.97 (`:311,389`), 0.95 (`:489`), 0.96 (`:665,688`), 0.99 (`:838`); più `ocean_card.dart:54`, `main_navigation.dart:661` (0.96). |
| ok | EmptyState | Condiviso ampiamente (`gear_list`, `life_list`, sieve, bookings album…): nessun finding. Chip: nessuna duplicazione evidente nei pattern cercati. |

### B.5 Tipografia — famiglie residue

| Severità | File:riga | Evidenza |
|---|---|---|
| media-bassa | `apps/landing/relief.html:16,26-27`, `og.html:8,15,23,26` | **Barlow / Barlow Condensed** ancora caricati e usati nelle pagine utility/OG, mentre le superfici principali sono su Plus Jakarta (`styles.css:16`, `dashboard/src/index.css:6`). L'immagine di condivisione (OG) è un primo sguardo pubblico: brand mismatch visibile. |
| info | `apps/landing/shoot-landing.mjs:48` | Lo script di cattura cerca ancora «Barlow» nei font caricati: residuo di tooling. |
| bassa | Dashboard H1 a taglie miste | `Login.tsx:262` 22px · `EmbedSite.tsx:252` 26px · `EmbedBooking.tsx:33` 28px · `TopBar.tsx:71` 22→26px responsive: quattro resa per lo stesso ruolo «titolo pagina» (scala `03 §2`: display 28 / section 22). |
| ok | Mobile | `fontFamily: monoFont` da token nei punti campionati (es. `global_search_screen.dart:261,752,962`): nessun letterale di famiglia trovato. |

---

## C) Motion

Metodo `charles-ux-animation`: inventario primo (trigger, frequenza stimata,
durata/curva da codice), poi finding ordinati broken → friction → polish.
I valori numerici della skill **non vincolano**: sotto sono quelli del
prodotto; gli scostamenti sono proposte.

### C.1 Inventario interazioni per superficie

**Landing** (`styles.css`, `home.js`, `catalog.js`) — frequenza: 1 visita, motion una-tantum:

| Interazione | Trigger | Durata / curva da codice | Reduced-motion |
|---|---|---|---|
| Reveal on-scroll sezioni | scroll (IntersectionObserver) | 700ms `cubic-bezier(0.22,1,0.36,1)`, translateY 20px (`styles.css:904-909`) | Sì: blocco CSS `:894-899` + early-return JS `home.js:11-13` |
| Hero rise a cascata | load | 700ms, delay 60/120/180ms per figlio (`styles.css:911-914`) | Sì (stesso blocco CSS) |
| Parallasse phone | scroll rAF | `home.js:35-57` | Sì (`home.js:13` return preventivo) |
| Smooth scroll a target | click nav | `catalog.js:188` | Sì (gate inline nella stessa riga) |
| Press bottoni | pointer | `.btn:active` transform (`styles.css:898`) | Sì: `transform: none` a `:898` |

**Dashboard** (`src/`, framer-motion + CSS) — frequenza: strumento d'uso quotidiano:

| Interazione | Trigger | Durata / curva da codice | Reduced-motion |
|---|---|---|---|
| Page enter (ogni navigazione) | route change | `AnimatedPage.tsx:19-31`: stagger 0.06, delayChildren 0.05, figlio 360ms `ease[0.21,0.47,0.32,0.98]`, y+12 | Parziale: container gate `:53-56`; `AnimatedItem` (`:72-78`) non ha gate proprio |
| Stagger righe tabella | paint lista | `DataTable.tsx:94` delay `i*0.025`, 220ms easeOut — **senza cap** | No (nessun `useReducedMotion` nel file) |
| Stagger righe Today/Dashboard | paint lista | `Dashboard.tsx:276` delay `i*0.03`, 220ms — senza cap; `MetricStrip.tsx:25` `i*0.04`, 200ms | No (idem) |
| Count-up KPI | paint/InView | `KpiCard.tsx:106` 0.9s easeOut delay 0.1 · sibling `AnimatedNumber.tsx:79` 320ms **con** gate `:40` | KpiCard: **no** (zero match `useReducedMotion` nel file) · AnimatedNumber: sì |
| Toast | evento app | spring stiffness 320 damping 26 (`Toast.tsx:108`) | No (file fuori dai 5 con gate) |
| Pulse stato live | persistente | 2.4s `repeat: Infinity` easeInOut (`StatusPill.tsx:77`) | **No** (nessun gate nel file; il kill CSS `index.css:237-246` non copre motion JS) |
| Dialog open/close | click | 200ms, zoom-in/out-95 (`ui/dialog.tsx:35`) | Sì via CSS (animazione Tailwind, coperta da `index.css:237-246`) |
| Sidebar mobile | toggle | 200ms ease-out (`Sidebar.tsx:207,216`) | Sì via CSS transition (idem) |
| Chart rule-in / fade-in | paint | 520ms (`index.css:225`) / 200ms (`:234`) | Sì via CSS (idem) |
| Progress bar Today | cambio dato | 500ms `transition-all` (`Today.tsx:74`) | Sì via CSS, ma `all` vedi friction |
| Login contour draw | load login | pathLength 1.6s + delay `i*0.08`; totale ultima fase 1.5s+0.4s (`Login.tsx:41-79`) | Sì: gate `:114,222` |
| Hover righe/card | pointer sweep | `transition-colors` (durata default Tailwind, non dichiarata nei file letti) | N/A colore; gating touch non verificato (vedi §Verifica) |

`useReducedMotion` è presente solo in 5 file dashboard: `TopBar.tsx:42`,
`DashboardLayout.tsx:26`, `AnimatedNumber.tsx:40`, `Login.tsx:114`,
`AnimatedPage.tsx:53`. Tutti gli altri siti motion JS sopra sono fuori gate.

**Mobile** (`AppDurations`/`AppCurves` in `app_theme.dart:311-314`:
fast 150ms · base 250ms · slow 400ms) — frequenza: app quotidiana:

| Interazione | Trigger | Durata / curva da codice | Reduced-motion |
|---|---|---|---|
| List enter stagger | paint/navigazione | `ui_kit.dart:48-61`: 280ms easeOutCubic, stagger 45ms **cappato** order≤8 (max ~640ms settle) | Sì: `:49` no-op |
| Press (touch surface) | pointer down/up | `press_scale.dart:46-54`: scala default 0.97, durata fast/base, curve standard/spring token | Sì: `:41` dimezzamento → fade opacity 0.72 invece di scala |
| Pulse pin live | persistente | 1200ms loop (`ui_kit.dart:66-71`) | Sì: `:65` |
| Bob mascotte auth | persistente | 1900ms loop reverse (`ui_kit.dart:76-85`) | Sì: `:77` |
| Sheet/search/trip timings | vari | 52 siti `Duration(milliseconds:)`, valori 50→2600ms (200×7, 300×5, 220×5, 350×4, 150×3…); gate puntuali in `map_explore_sheet.dart:184,431`, `map_screen.dart:362`, `global_search_screen.dart:139`, `register_screen.dart:472`, `trip_detail_screen.dart:143` | Misto: i siti campionati hanno gate; copertura totale non verificata riga per riga |

Mobile è la superficie più disciplinata: token durata/curve nominati
(`AppDurations`, `AppCurves`), stagger cappato, gate diffuso. Il problema
mobile è la **dispersione dei valori press** (B.4), non il gating.

### C.2 Finding — broken (reduced-motion ignorato; input/tastiera/SR)

| # | Severità | File:riga | Finding | Proposta |
|---|---|---|---|---|
| C1 | **broken** | `StatusPill.tsx:77` | Loop infinito 2.4s senza gate: `repeat: Infinity` guidato da JS, il blocco CSS `index.css:237-246` non lo ferma. Reduced-motion ignorato su un elemento persistente di stato. | `useReducedMotion` nel componente: con reduce, punto statico (niente pulse), come `AnimatedNumber`. |
| C2 | **broken** | `KpiCard.tsx:106` | Count-up 0.9s senza gate, mentre il sibling `AnimatedNumber.tsx:40` lo ha: stessa funzione, due discipline. | Riutilizzare `AnimatedNumber` in `KpiCard` (un solo count-up gated in codebase). |
| C3 | **broken** | `Toast.tsx:108` | Spring toast senza gate; idem per gli stagger lista `DataTable.tsx:94`, `Dashboard.tsx:276`, `MetricStrip.tsx:25` (nessun `useReducedMotion` in quei file). | `MotionConfig reducedMotion="user"` a monte (chiude la classe intera in un punto) + rimozione dei gate manuali duplicati. |

**Conteggio broken: 3 classi certe** (pulse infinito, count-up, toast) **+
3 siti stagger** dello stesso pattern = **6 siti** da chiudere con un solo
intervento a monte. Nessun caso di input perso-bloccato o tastiera/SR
raggiunta dai file letti, oltre a C5 sotto (friction).

### C.3 Finding — friction

| # | Severità | File:riga | Finding | Proposta |
|---|---|---|---|---|
| C4 | media | `AnimatedPage.tsx:18-31` | Page-enter a ogni navigazione (360ms + stagger) in uno strumento aperto e navigato molte volte al giorno, anche da tastiera: per Q1 dovrebbe essere istantaneo o quasi. | Solo primo paint del giorno/sessione; navigazioni successive: fade 120ms o nessun movimento. |
| C5 | media | `DataTable.tsx:94`, `Dashboard.tsx:276`, `MetricStrip.tsx:25` | Stagger senza cap: delay `i*30ms` su 100 righe = ultima riga ~3s dopo. Su tabelle lunghe è attesa, non orientamento. | Cap come mobile (`ui_kit.dart:51`, order≤8): oltre la 8ª riga, arrivo immediato. |
| C6 | media-bassa | `Login.tsx:41-79` | Login quotidiano degli operatori: sequenza completa ~1.9s (1.6s draw + delay fino a 1.5s). Gated, ma ogni login paga l'attesa. | Prima visita: piena; visite successive (sessione nota): versione ridotta 300ms. |
| C7 | bassa | `Today.tsx:74` | `transition-all` 500ms sulla barra dato: anima ogni proprietà cambiata (incluse non volute) e dura più del cambio-dato tipico (200-300ms). | `transition-[width,background-color] duration-300`. |
| C8 | bassa | `Login.tsx:137-138` | `switchMode` svuota password e conferma: un toggle accidentale signin↔signup perde ciò che hai appena digitato. | Conservare la password nel toggle intrasessione (è la stessa persona, stessa schermata). |
| C9 | bassa | `ui_kit.dart:52-60` | Enter lista mobile: 280ms + fino a 360ms di stagger = ~640ms di settle su liste aperte decine di volte al giorno. Gated e cappato (bene), ma lungo per la frequenza. | 180ms di durata, stagger 30ms cap 6 (proposta; valori skill non vincolanti). |

### C.4 Finding — polish

| # | Severità | File:riga | Finding | Proposta |
|---|---|---|---|---|
| C10 | bassa | `ui_kit.dart:164,234,311,389,489,665,688,838`; `press_scale.dart:16` | Sette scale press diverse (0.92–0.99) vs target unico `03 §5` = 0.92 ≤150ms. Il widget esiste già (`PressScale`) ma le scale inline lo bypassano. | Un valore solo: default `PressScale` a 0.92, cancellare gli inline. |
| C11 | bassa | `styles.css:907,911` | Reveal/hero landing 700ms: sopra la tabella prodotto (300ms), ma è superficie marketing one-shot — ammesso dalla skill fino a 1.5× con carattere calmo. | Nessuna azione obbligata; se si alleggerisce, 500ms. |
| C12 | bassa | Dashboard dispersa | Numeri motion senza token unico: CSS 200/520ms (`index.css:225,234`), JS 0.18/0.2/0.22/0.32/0.36/0.52/0.9s — due sistemi, nessun nome condiviso (passo 4 skill, ultimo in ordinamento). | Pochi token nominati (enter/exit/page) in un modulo; i valori attuali come base. |
| C13 | info | Mobile | 52 siti `Duration(milliseconds:)` con 25 valori distinti (50–2600ms) fuori dai token `AppDurations` laddove non passano da lì. | Audit puntuale dei siti >400ms non di sistema; tokenizzare i frequenti. |

---

## Verifica — cosa non ho potuto controllare in questo audit (solo codice)

- Nessun render/browser/teclado reale: scrub 10%, hammer tastiera, slow-network
  e tenth-use della skill richiedono esecuzione; qui sono **non verificati**.
- Durata effettiva di `transition-colors` dashboard (default framework, non
  dichiarata nei file letti) e gating hover-touch (`hover:hover`): non letti
  da config/build, da verificare a runtime.
- Copertura reduced-motion mobile riga-per-riga sui 52 siti durata: verificati
  i punti con gate evidente; gli altri sono «non confermati», non «rotti».
- Claim `index.html:130` («Free… No ads») e `:225-226` (waitlist FIFO):
  non verificabili dal codice in scope — segnalati, non giudicati falsi.
- `build.mjs` letto alle righe 51-59: la provenienza `meta.sites.*` è
  verificata; il contenuto di `meta.json` non è stato ricontrollato.

## Sintesi conteggi

- **Copy**: 5 generiche (2 medie), 4 ripetizioni (1 media), 2 claim (1 media),
  3 incoerenze formato (1 media). Numeri hero/proof: calcolati, non hardcoded.
- **Coerenza**: hex landing 146 / dashboard 74 / mobile 204 `Color(0x)` —
  concentrati nei token; residui in `QrPoster`, `SlotsPage`, sheet mobile.
  Alias morti ×2. Raggi fuori scala ×20 in landing. Skeleton ×3 sistemi.
  Barlow residuo solo su `relief.html`/`og.html`.
- **Motion broken: 3 classi (6 siti)** — tutti reduced-motion JS non gated
  in dashboard. **Friction: 6** (C4–C9). **Polish: 3** (C10–C12) + 1 info.
  Landing e mobile: gating presente e corretto nei punti verificati.
