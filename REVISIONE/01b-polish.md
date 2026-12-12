# 01b — Audit polish (charles-polish, sola lettura)

> Fase 1b revisione redesign, branch `revisione-redesign`. Skill letta per intero
> (`scuba\.agents\skills\charles-polish\SKILL.md` + `references/critique.md`); **nessuno
> script della skill eseguito**. Evidenze: screenshot Playwright propri
> (`%TEMP%\shoot-polish1b.mjs`, `shoot-polish1b2.mjs`, `contrast-polish1b.mjs`) in
> `%TEMP%\polish1b-shots\`, codice e token ricalcolati dai hex reali.
> Precedenza: `REDESIGN/03-direzione-finale.md` > WCAG AA > pattern > skill; override
> utente bordi ≥3:1, target ≥48dp app / ≥40px web, focus ≥3:1.
> Dashboard: **solo login** (nessuna credenziale fornita per quella superficie).
> App: login demo `showcase@benthyo.com` su `localhost:8090`; landing `127.0.0.1:8091`;
> dashboard `127.0.0.1:4173/login`. Nessun fix, nessun commit.

## Punteggi (ancoraggi skill: 3=funziona ma generico · 5=progettato a riposo, stati/motion default · 7=stati+motion corretti, niente di memorabile · 8=una cosa da screenshot senza difetti visibili)

| Area | Superficie | Score | Cosa più debole (una frase) |
|---|---|---:|---|
| App | Welcome / login | 6 | Quattro bottoni pieni concorrenti (Apple, Google, corallo, ghost) e il link "Browse…" con hit ≈32dp. |
| App | Explore (mappa) + sheet + preview | 5 | Maniglia dello sheet con hit ≈14dp e stato errore confuso con "nessun sito vicino". |
| App | Directory (`/explore`) | 5 | Righe sito: nome troncato/roto ("Adelaid e Scuba", "Provenc…") per pill contatore + salva + chevron che stringono il titolo. |
| App | Dettaglio sito | 5 | Credito satellite non sull'hero (solo tab About) e sezioni secondarie che spariscono in silenzio in errore. |
| App | My Dives lista + dettaglio | 6 | Dettaglio: campi vuoti resi con "—" (temperatura/visibilità/buddy) indistinguibili da dato mancante. |
| App | Sea life browser + dettaglio + feed | 5 | Dettaglio specie: spinner a tutto schermo ancora presente a 5s (screenshot), niente skeleton dimensionato. |
| App | Trips lista + dettaglio | 6 | Dettaglio: "No divers added yet." senza CTA (tips #19). |
| App | Profile | 6 | Statistiche secondarie a 0 mentre caricano (primi frame con valori falsi). |
| Landing | Hero + sezioni principali | 6 | A metà scroll il telefono sticky lascia vuoti scuri enormi e il dock copre il testo di sezione/footer. |
| Dashboard | Login (solo login) | 4 | Sistema token vecchio: bordo input `#D7EAF0` a 1.24:1 e testo errore corallo a 2.45:1. |

**Media per area:** app **5.5** (6+5+5+5+6+5+6+6)/8 · landing **6.0** · dashboard **4.0**.
**Media complessiva: 5.4/10.**

**Le 5 superfici più deboli:** dashboard login (4) · explore+sheet+preview (5) ·
directory (5) · dettaglio sito (5) · sea life browser+dettaglio+feed (5).

Cosa più debole trasversale: il **loading**. `AsyncValueWidget` mostra subito lo
spinner di default (`async_value_widget.dart:34-40`) senza ritardo né durata minima;
le superfici esemplari (My Dives, Trips, Directory, browser specie) passano invece
subito a skeleton dimensionati. Dove non c'è skeleton — dettaglio specie/sito/dive —
il fallback è lo spinner immediato che lampeggia sotto i 300ms e resta, senza
skeleton, ben oltre 1s.

---

## 1) Mappa stati per superficie

Legenda: **sì** = stato progettato con evidenza · **parziale** = presente ma
incompleto/muto · **no** = assente. `—` = non applicabile.

| Superficie | Empty | Loading | Error | Success | Offline | Permessi |
|---|---|---|---|---|---|---|
| Welcome/login | — | sì, spinner nel CTA (`login_screen.dart:329-336`, risponde subito al press) | sì, banner animato + retry implicito (`login_screen.dart:273-312`); resend conferma (`:313-322`) | parziale: navigazione post-login, nessun "che succede ora" dedicato | parziale: errore generico di connessione (stesso banner) | — |
| Explore mappa + sheet + preview | parziale: sheet vuoto = testo hint (`map_explore_sheet.dart:292-297`), nessun CTA | parziale: sheet = solo testo "Finding dive sites…" (`:287-291`), niente skeleton card; mappa usa cache offline prima della rete (`map_screen.dart:402-429`) | **no (confuso)**: sheet tratta errore come vuoto (`entries==0` senza check `hasError`, `map_explore_sheet.dart:181-183,292`); ricerca mappa invece distingue: "Search is unavailable right now." (`map_screen.dart:2340-2342`) | sì: punti/card renderizzati, chip "Offline · cached chart" (`map_screen.dart:1376`) | sì: catalogo offline + tile cache, toggle (`map_screen.dart:48,140,839`) | parziale: geolocalizzazione concessa in cattura; stato di diniego non esercitato |
| Directory | sì: `EmptyState` con mascot + "Clear filter" (`explore_directory_screen.dart:444-452`) | sì: `_DirectorySkeleton` foto 4:3 + righe (`:465`, uso `:273-281`) | sì: card "Couldn't load the catalogue" + Try again (`:229-270`, condizione `:136-139`) | sì | sì: copy offline esplicita nel card errore (`:254-255`) | — |
| Dettaglio sito | sì: "Site not found" + Go back (`dive_site_detail_screen.dart:59-65`) | parziale: corpo = spinner default `AsyncValueWidget` (`:54`, default `async_value_widget.dart:36-40`); hero = spinner centrato in area fissa 320 (`parallax_hero_photo.dart:54-61`) — screenshot a 6s ancora spinner sull'hero | parziale: retry sul corpo (`:56`); tab/sezioni secondarie in errore → `SizedBox.shrink()` (`:892-893`, preview `site_preview_sheet.dart:282-303`) | sì: a riposo completo (screenshot 17) | parziale: catalogo cache lato mappa; dettaglio specifico non verificato offline | — |
| My Dives lista | sì: mascot hello + CTA "Log your first dive" (`dive_log_list_screen.dart:251-265`); no-matches con clear (`:268-275`) | sì: skeleton righe h92 a misura (`:186-237`) | sì: `_LogbookError` + retry invalidate (`:239-249`) | sì | parziale: cache locale draft (`core/offline/`) presente nel repo; stato UI offline non esercitato | — |
| My Dives dettaglio | parziale: sezioni con testi vuoti ("No depth profile…", foto/marine-life con CTA `+Add/+Spot`, screenshot 18) ma campi con "—" | **no**: nessun `loading:` passato → spinner default (`dive_log_detail_screen.dart:102-104`) | sì: retry via `AsyncValueWidget.onRetry` (`:104`); null → EmptyState (`:107-113`) | sì | non verificato | — |
| Sea life browser | sì: empty dedicati per tab/filtro (`species_browser_screen.dart:173,271-277`) | sì: `_LoadingGrid` shimmer (`:171`, `:902`) | sì: via `AsyncValueWidget` con retry (`:168`) | sì | parziale | — (camera per identify: fuori catture) |
| Sea life dettaglio | sì: "Species not found" + Go back (`species_detail_screen.dart:85-91`) | **no**: nessun `loading:` → spinner default a tutto schermo; screenshot a 5s = solo spinner, contenuto presente a 14s | sì: retry (`:82`); sottosezioni mappa/sighting con testi quieti dedicati (`:665-666,678-679`) | sì: hero foto+credito CC, stat card, chart stagioni (screenshot 16) | parziale: "Sites unavailable offline." (`:666`) | — |
| Sea life feed (sightings) | sì: empty dedicati (`sightings_feed_screen.dart:147-152`) | sì: skeleton shimmer (`:124-134`) | sì: via `AsyncValueWidget` (`:119`) | sì | parziale | — |
| Trips lista | sì: mascot + CTA "Plan a trip" (`trip_list_screen.dart:145-156`) | sì: skeleton card h88 (`:67-121`) | sì: "Trips unavailable" + Retry (`:122-144`) | sì | non verificato | — |
| Trips dettaglio | parziale: "Trip not found" (`trip_detail_screen.dart:57-63`); divers vuoto senza CTA (`:179-189`) | sì: `_TripDetailSkeleton` dedicato (`:53`); tab Timeline con flag loading (`:168`) | sì: retry (`:54`) | sì: route map + itinerary (screenshot 19) | non verificato | — |
| Profile | parziale: null → EmptyState senza azione (`profile_screen.dart:141-145`) | parziale: hero via spinner default (`:136`); badges skeleton (`:348`), recent dives skeleton (`:182-189`); **ma** conteggi secondari default 0 (`:148-152,170-179`) | sì: retry (`:138`) | sì | non verificato | — |
| Landing | n/a (statica) | n/a (contenuto senza JS visibile, `styles.css:902-903`) | n/a | sì | n/a | n/a |
| Dashboard login | n/a | parziale: testo bottone "Signing in…" senza spinner (`Login.tsx:339-347`), nessun disable visivo oltre `disabled` | sì: errore `role=alert`, info `role=status`, resend se email non confermata (`Login.tsx:317-337`) — ma contrasto errore FAIL (vedi §3) | sì: info post-signup + redirect sessione (`Login.tsx:180-194`) | non verificato (form senza handling offline dedicato) | n/a |

**Lampeggio loading <300ms (skill: spinner solo dopo 300ms, poi ≥500ms):**
nessun ritardo né durata minima nel codice delle superfici app — `AsyncValueWidget`
passa subito a spinner/skeleton (`async_value_widget.dart:34-40`) e gli skeleton
custom sono condizionati solo a `isLoading && empty` (es. `dive_log_list_screen.dart:186`,
`trip_list_screen.dart:67`). Risposte cache <300ms → flash di spinner/skeleton poi
fade 220ms. Landing/dashboard: `networkidle` nelle catture non mostra flash; nessun
meccanismo di ritardo applicabile a pagine statiche/login.

---

## 2) Tabella dettagli (solo finding reali)

Severità: **high** = stato rotto/promessa mancata · **medium** = visibile ·
**low** = solo designer.

| Sev. | Finding | Evidenza | Costo / fix (perché) |
|---|---|---|---|
| high | Dashboard: bordo input unico confine a 1.24:1 (≥3 override) | `--input/--border #D7EAF0` (`apps/dashboard/src/index.css:64-65`) su bianco (input) = **1.24**, su fondo `#F1FBFF` = **1.18** (ricalcolo `contrast-polish1b.mjs`) | Campo quasi invisibile su fondo chiaro (screenshot 14). Fix: bordo `outlineInteractive #6A8B90` (3.68) — è il token misurato di 03, non un abbellimento. |
| high | Dashboard: testo errore 13px in corallo a 2.45:1 | `text-signal` su `#F1FBFF` (`Login.tsx:318`, token `index.css:50`) = **2.45 FAIL AA** | L'errore di login — il momento in cui la persona ha più bisogno di leggere — è illeggibile. Fix: coppia status err 03 (`#B3261E` su `#FBE2DF` = 5.31) o `accentText #D62F00` (4.68 su `#F1FBFF`). |
| high | Dettaglio specie: loading = spinner a tutto schermo oltre 1s (visto a 5s) | nessun `loading:` in `species_detail_screen.dart:80-100`; default spinner `async_value_widget.dart:36-40`; screenshot `08-…` a 5s solo spinner, `16-…` a 14s contenuto | Viola la regola skeleton >1s: pagina vuota per secondi = sembra rotta. Fix: skeleton con hero+stat card a misura (forma già nota dal contenuto finale). |
| high | Sheet mappa: errore confuso con vuoto | `map_explore_sheet.dart:181-183,286-297` (nessun check `hasError` su `nearbyAsync/feed`) | Rete morta dice "No dive sites near this spot yet." — promessa falsa. La ricerca mappa giusta esiste già (`map_screen.dart:2340-2342`): riusarla. |
| high | Sheet mappa: maniglia hit ≈14dp (<48) | handle `Padding(top:6,bottom:4)` + barra h4 (`map_explore_sheet.dart:231-241`) | Target di scoperta principale della mappa è quasi intoccabile con precisione. La preview fa già bene: hit 96×48 (`site_preview_sheet.dart:129-131`). |
| high | Dettaglio sito: credito satellite assente dall'hero | caption mostrata solo nel tab About (`dive_site_detail_screen.dart:720-726`); hero satellite senza credito (screenshot 17); regola 03 §4: credito imagery sempre visibile | Licenza/attribuzione non visibile dove l'immagine è. Fix: credito sull'hero in basso (come i tile lista, `explore_directory_screen.dart:730,934`). |
| medium | Loading immediato senza soglia <300ms (trasversale app) | `async_value_widget.dart:34-40`; skeleton condizionati solo a `isLoading` | Flash su cache veloci. Fix: ritardo 300ms prima dello spinner / min-display 500ms — singolo punto in `AsyncValueWidget`. |
| medium | Transizioni pagina non gated da reduced-motion | durate fisse 300/240ms e 260/200ms senza check (`page_transitions.dart:126-127,149-150`); usate in `app_router.dart:217…486` | Con `disableAnimations` la slide resta. Fix: durata 0 quando `MediaQuery.disableAnimationsOf` (pattern già usato in `press_scale.dart:41`). |
| medium | Directory: titoli riga tronchi/rotti | screenshot 04 ("Adelaid / e Scuba", "Provenc…"); riga = thumb+titolo max2 righe+pill contatore+salva+chevron (`explore_directory_screen.dart:1017-1092`) | Il nome del sito è l'informazione primaria ed è illeggibile. Fix: pill contatore sotto il sottotitolo o salva solo-icona più stretta: restituire larghezza al titolo. |
| medium | Profile: zeri falsi al primo paint | `whenOrNull(...) ?? 0` per specie/depth/ore (`profile_screen.dart:148-152,170-179`) | Primi frame dichiarano "0 specie, 0 m" a un utente con dati: stato sbagliato mostrato come vero. Fix: skeleton anche per lo stats grid (esiste già per badges/recent). |
| medium | Welcome: "Browse the chart…" hit ≈32dp (<48) | `Padding(vertical:8)` + testo 13px (`welcome_screen.dart:117-132`) | Uscita guest è il percorso chiave del primo avvio, con target sotto soglia. Fix: minHeight 48 come gli altri controlli. |
| medium | Landing: dock sticky copre testo sezione/footer | screenshot `21-landing-desktop-s1/bottom`: dock sovrapposto a paragrafo e riga legale footer | Contenuto nascosto sotto UI fissa = promessa rotta ("si legge tutto"). Lo è anche la lente laws (Proximity). Fix: spazio riservato in coda alle sezioni / dock che si ritira sul footer. |
| medium | Landing mid-scroll: vuoti scuri dominanti | screenshot s1/s2: colonna sinistra ~60% vuota mentre il telefono sticky è a destra/tagliato | Densità sbagliata per una pagina che si scorre: sembra contenuto mancante, non layout. Fix: ridurre la lunghezza della sezione sticky o ancorare il testo in vista. |
| medium | Dashboard: token di sistema non migrati a 03 | fondo `#F1FBFF` non canvas (`index.css:39`), `--radius:10px` (`:89`, target 8), titolo 44px (`Login.tsx:234`, target display 28) | Login è fuori-sistema rispetto ad app/landing già migrati: stessa marca, tre sistemi. Fix: migrazione token (canvas `#FFFFFF`, radius 8, display 28). |
| medium | Sea life browser: card senza foto piatte con iniziali | screenshot 07: riquadri grigi/teal con "AS"/"AL" + lucchetto | Placeholder generico dove 03 chiede foto-first o fallback tipografico dichiarato; il lucchetto non si spiega da sé. Fix: fallback tipografico nome+specie o icona di gruppo coerente. |
| medium | Sea life feed/browser: titoli troncati | "Mosaic Longarm Oct…" (07), "Longspined Porcup…", "Pacific chupare whi…" (09) | Nome specie è l'oggetto della ricerca: troncarlo a mezza parola ostacola il riconoscimento. Fix: 2 righe o altezza card fissa con titolo intero. |
| medium | Dettaglio sito/preview: sezioni secondarie spariscono mute in errore | `SizedBox.shrink()` su loading/error (`site_preview_sheet.dart:278-303`; `dive_site_detail_screen.dart:892-893`) | Contenuto che appare dopo sembra layout shift; l'errore si legge come campo vuoto. Fix: riga quieta "Unavailable" (pattern già in `species_detail_screen.dart:665-666`). |
| low | Raggi annidati non concentrici (directory) | thumb 64×64 `AppRadius.md`=14 dentro card raggio 14 con padding 12/10 (`explore_directory_screen.dart:1017-1028`; scala `app_theme.dart:294-302`) | Inner dovrebbe essere outer−padding−bordo (≈0-2): due raggi 14 paralleli a 10px leggono come "doppi angoli". Fix: thumb 8 (campo) o 4. |
| low | Allineamento directory: >3 linee verticali in riga | thumb (x≈28) · titolo (x≈104) · pill contatore · cerchio salva · chevron (screenshot 04) | La riga ha 5 interruzioni verticali: l'occhio non ha una spina. Parte dello stesso fix del titolo. |
| low | Nav landing: freccia split senza min-height | `.nav-split-arrow{padding:0 4px}` (`styles.css:950-959`), nessun `min-height:40px` | Target web sotto i 40px richiesti (override). Fix: min-height 40 con padding verticale. |
| low | Dashboard login: bottoni testuali <40px | switch modo e resend `h-auto p-0` (`Login.tsx:331,361-369`) | Stesso discorso target web. Fix: min-height 40 su quei due bottoni. |

**Controlli passati (nessun finding):**
- Contrasto testo piccolo app (ricalcolati, combaciano con 03 §1): ink/canvas **15.82**,
  ink2 **6.44**, muted `#527378` **5.14** (soft 4.80), `accentText #D62F00` **4.92**
  (soft 4.60), onSignal/signal **6.47**; bordi interattivi `outlineInteractive` **3.68**,
  dark `#3E7280` su raised **3.06** (su inset 2.67 FAIL — limite dichiarato in 03, da
  usare `darkInk2` 7.98 lì). Pill stato ok/warn/err **5.62/5.07/5.31**. Bianco su signal
  2.57 esiste come coppia ma 03 ne vieta l'uso testuale — nessuna occorrenza trovata
  sulle superfici catturate (pill tab usano bianco su deep `0E7C86` = **4.95** PASS).
- Landing: focus `:focus-visible` 2px signal su dark (**7.21**) e ink su bande chiare
  (**15.82**) (`styles.css:116-121`); `tabular-nums` globale (`:94`); press `scale(0.92)`
  140ms (`:159-162`).
- Dashboard: `tnum` globale (`index.css:159`), ring ink su chiaro / data su dark (`:66,121`).
- App: `CountUp` usa `FontFeature.tabularFigures()` (`count_up.dart:29-31`); numeri
  tecnici in JetBrains Mono sulle righe (es. `explore_directory_screen.dart:1064-1068`).
- Layout shift: skeleton dimensionati a misura del contenuto (righe h92 My Dives,
  card h88 Trips, foto 4:3 directory `explore_directory_screen.dart:485-488`,
  hero sito in area fissa 320). Nessun salto misurabile tra stills prima/dopo.
- Focus ring app mobile/web (Flutter): **non esercitato** — nessuna prova da tastiera
  nelle catture; dichiarato non verificato, non assente.

---

## 3) Inventario motion

Durate/curve da codice. Token app: `AppDurations` 150/250/400ms
(`app_theme.dart:311-316`), curve `easeOutCubic/easeOutQuart/easeOutBack` (`:318-322`).

**App**

| Animazione | Durata/curva | Reduced-motion | Layout? |
|---|---|---|---|
| Fade stato `AsyncValueWidget` | 220ms easeOutCubic (`async_value_widget.dart:109-114`) | gated (`:103`) | no (opacity) — **flash <300ms** |
| EmptyState scale .92→1 + fade | 400ms emphasized (`empty_state.dart:39-50`) | gated, durata 0 (`:41`) | no |
| PressScale (nav/card/bottoni custom) | 150ms giù / 250ms su, easeOutCubic→easeOutBack (`press_scale.dart:46-55`) | gated: opacity .72 (`:41,51`) | no (scale) |
| Entrance `.enter()` (welcome/login header/list) | 280ms + stagger 45ms×order cap 360 (`ui_kit.dart:48-61`) | gated (`:49`) | no (fade+slideY) |
| Mascot bob / idle / tickle | bob 1900ms loop, idle 4s, tickle 560ms (`ui_kit.dart:76-85`; `benthyo_mascot.dart:149-156`) | gated (`benthyo_mascot.dart:172-178,194-195`) | no |
| `CountUp` statistiche | 650ms emphasized, tabular (`count_up.dart:17,42-45`) | gated, valore finale (`:32-37`) | no |
| StaggeredList | 360ms, delay 50ms/item cap 12 (`staggered_list_animation.dart:14,33`) | gated (`:90,107`) | no |
| Shimmer skeleton | 1100ms repeat-reverse easeInOut (`shimmer_skeleton.dart:25-28,55`) | gated: fermo a .35 (`:41-46`) | no (opacity) |
| Transizione drill-down (dettagli) | 300ms entrata / 240ms uscita, slide+fade easeOutCubic (`page_transitions.dart:126-127`) | **NON gated** | no (transform/opacity) |
| Transizione modal (create/quick) | 260/200ms scale .94+fade (`page_transitions.dart:149-150`) | **NON gated** | no |
| Sheet mappa (snap altezze) | 260ms easeOutCubic (`map_explore_sheet.dart:189-194`) | gated a 0 (`:190-192`, anche in drag) | **SÌ: anima `height`** |
| Tab pill sheet / segmented | 220ms (`map_explore_sheet.dart:452-456`) / 250ms AnimatedAlign (`ui_kit.dart:635-641`) | gated (durata 0) | no |
| Errore login `AnimatedSize` | 250ms (`login_screen.dart:275-276`) | **NON gated** | **SÌ: anima la size** (sposta il CTA) |
| Fade-in foto | 200ms easeOut (`app_network_image.dart:60-62,82-87`) | **NON gated** | no (opacity) — **<300ms per immagine** |
| Parallax hero (dettaglio sito) | scroll-linked `CollapseMode.parallax` (`dive_site_detail_screen.dart:111`) | non gated nel punto d'uso | no (transform) |
| Switch tab trip Plan/Timeline | 250ms entrambi i sensi (`trip_detail_screen.dart:142-147`) | gated (`:143-145`) | no |

**Landing** (gate globale: `styles.css:894-899` uccide transition/animation e press)

| Animazione | Durata/curva | Reduced-motion | Layout? |
|---|---|---|---|
| Hero rise a cascata | 700ms, delay 60ms×n (`styles.css:911-920`) | gated (`:896`) | no (translateY/opacity) |
| Reveal sezioni on-scroll | 700ms translateY 20px (`styles.css:904-909`) | gated (`:897`) | no |
| Press bottoni/orb | 140ms `cubic-bezier(.22,1,.36,1)` + bg ease (`styles.css:159-162,367`) | gated (`:898`) | no (scale .92) |
| Parallax `[data-parallax]` | JS-driven (`styles.css:922` `will-change`) | **non garantito dal gate CSS** (transform inline JS non è transition/animation) — non verificato nel JS | no |
| Smooth scroll ancore | `scroll-behavior:smooth` (`styles.css:84`) | gated (`:895`) | n/a |

**Dashboard (solo login)**

| Animazione | Durata/curva | Reduced-motion | Layout? |
|---|---|---|---|
| Contour draw SVG | pathLength 1.6s + delay .08×i, sounding delay 1.1s (`Login.tsx:36-82`) | gated: `animate={!reduceMotion}` (`:114,222`) via `useReducedMotion` | no (pathLength) |
| Chart rule / fade-in (utility) | 520ms / 0.2s ease-out (`index.css:223-235`) | gated: durata .01ms (`:237-246`) | no (scaleX/opacity) |
| Submit | cambio testo bottone, nessun fade (`Login.tsx:339-347`) | n/a | no |

Nota skill vs sistema: la skill vieta le keyword `easeOut*` a favore di
`cubic-bezier(0.32,0.72,0,1)`; 03 §5 conserva le durate app e il press ease-out —
**vince 03**, quindi non segnalato come difetto, solo registrato qui.

---

## 4) Lenti aggiunte (trasfusione da 01a-unslop §§11–12)

### charles-design-tips — conteggi 01a: broken 3 · friction 6 · polish 3 (+ proposte/scarto-vs-03)
| Sev. | Tip | Evidenza (confermata in questa fase) |
|---|---|---|
| broken | #11 Label sopra i campi | Ricerche app con placeholder come unica label: directory (`explore_directory_screen.dart:198`), mappa. Dashboard login conforme (`Login.tsx:273,285`). |
| broken | #19 Empty state con CTA | Trips dettaglio: "No divers added yet." senza bottone (`trip_detail_screen.dart:179-189`, screenshot 19). |
| broken | #9 Testo su colore ≥4.5 | CTA ghost "Log a dive" su header teal My Dives (screenshot 06; misura pixel non ripresa qui — evidenza 01a rev1/05). |
| friction | #8 Sentence case | "My Dives" (titolo tab) vs "Sea life": convenzione mista. |
| friction | #14 Label bottoni | "Open the app" ×3 su landing (nav/hero/dock) senza dire l'esito. |
| friction | #17 Numeri a destra/tabular | Dettaglio dive: coppie chiave/valore con valore a colonna centrale (screenshot 18). |
| proposta (vince 03) | #20 CTA landing ≥1.7× / #3 body 400 | 03 impone bottone 16px e body 500: scarto dichiarato, non difetto. |

Top 3 tips: **#11 placeholder-label** · **#19 empty trips senza CTA** · **#9 contrasto CTA My Dives**.

### charles-design-laws — conteggi 01a: broken 1 · friction 5 · polish 3
| Sev. | Legge | Evidenza (confermata in questa fase) |
|---|---|---|
| broken | Similarity | Primario app con tre anatomie (corallo pieno / ghost su teal / outline) — screenshot 01, 06, 10. |
| friction | Von Restorff | Welcome: 4 bottoni pieni concorrenti (screenshot 01). |
| friction | Recognition over recall | Ricerche vuote senza recenti/suggerimenti all'apertura (mappa, directory). |
| friction | Proximity | Dock landing incollato sopra il testo di sezione (screenshot landing s1/bottom). |
| friction | Paradox of the active user | Avvio: slide bloccante "Start" senza skip visibile (baseline 01a). |
| polish | Prägnanz / Cognitive load / Peak-end | Card bordo+ombra; dettaglio specie denso; login dashboard con due finali equivalenti. |

Top 3 laws: **Similarity (3 anatomie del primario)** · **Von Restorff (welcome)** ·
**Recognition over recall (ricerche)**.
**Worst moment:** primo avvio app — slide → welcome (4 bottoni) → login: tre schermi
prima del primo valore (la mappa).

---

## Limiti / blocchi

- Dashboard auditata **solo al login** (brief: nessuna credenziale): pagine interne,
  tabelle, stati hover/focus/disabled non valutati.
- Ridotta motion e percorso tastiera **letti da codice**, non eseguiti in browser:
  focus ring Flutter e parallax JS landing restano non verificati.
- Permessi (geolocalizzazione diniego, camera) e rete tagliata **non simulati**:
  catture con permesso concesso e rete attiva; stati offline = evidenza da codice/cache.
- Nessun dato inventato: ogni punteggio è ancorato a still/codice sopra citati.
