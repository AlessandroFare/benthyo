# 01 — Audit completo (sintesi Fase 1)

Fonti: `00-inventario.md` (59 route mobile, 14 sezioni landing, 17 viste dashboard + 9 pubbliche, baseline 17 screenshot in `baseline/`), `01a-unslop.md` (72 segni + lenti tips/laws), `01b-polish.md` (punteggi e dettagli misurati), `01cd-copy-coerenza-motion.md` (copy, coerenza, motion). Sola lettura: nessun codice toccato. Dashboard autenticata non renderizzabile senza credenziali operatore (solo login giudicato).

## Punteggi polish (ancoraggi skill: 3 funziona-ma-generico · 5 progettato a riposo · 7 stati+motion corretti · 8 memorabile senza difetti)

| Area | Superficie | Score | Più debole |
|---|---|---:|---|
| App | Welcome/login | 6 | 4 bottoni pieni concorrenti; hit "Browse…" ≈32dp |
| App | Explore mappa+sheet+preview | 5 | Maniglia sheet ≈14dp; errore confuso con vuoto |
| App | Directory | 5 | Nomi sito tronchi (pill+salva+chevron) |
| App | Dettaglio sito | 5 | Credito satellite assente dall'hero |
| App | My Dives | 6 | Dettaglio: campi vuoti con "—" |
| App | Sea life | 5 | Dettaglio specie: spinner a 5s |
| App | Trips | 6 | Empty senza CTA |
| App | Profile | 6 | Stat a 0 durante loading |
| Landing | Hero+sezioni | 6 | Vuoti scuri sticky + dock su testo |
| Dashboard | Login (solo superficie verificabile) | 4 | Token vecchi: bordo 1.24:1, errore 2.45:1 |

**Media: app 5.5 · landing 6.0 · dashboard 4.0 (solo login) · totale 5.4**

## Problemi trasversali (in testa, per impatto)

1. **Loading senza disciplina temporale** (tutti): `AsyncValueWidget` mostra subito lo spinner (flash <300ms) e oltre 1s resta spinner dove mancano skeleton (dettaglio specie/sito/dive). Le liste migliori hanno già skeleton dimensionati + error-retry + empty con CTA: il pattern esiste, va applicato ovunque.
2. **Sheet mappa: errore = vuoto** (`map_explore_sheet.dart:292`) e maniglia ≈14dp intoccabile (`:231-241`) — stato errore indistinguibile e affordance quasi inutilizzabile.
3. **Primario a tre anatomie** (pieno corallo / ghost-teal / outline): viola la legge di similarità; welcome con 4 bottoni pieni (Von Restorff perso).
4. **Copy generica e ripetuta**: numeri hero detti 3× in ~30 righe (landing), claim non verificabili ("in under a minute"), profondità in 3 formati diversi (38 M / 38.4 m / units.dart) per lo stesso concetto.
5. **Reduced-motion non gated in dashboard (JS)**: 3 finding *broken* (pulse infinito StatusPill, count-up KpiCard, spring toast + stagger liste) chiudibili con un solo `MotionConfig reducedMotion="user"`. In app: transizioni pagina 300/260ms e fade foto 200ms non gated.
6. **Token/dettagli**: raggi fuori scala in landing (20 letterali, es. 42px), 3 sistemi skeleton in app, 7 scale press diverse (target unico 0.92), dashboard con hex vecchi sotto soglia (bordo input 1.24:1, testo errore 2.45:1).
7. **Ricerca senza label** (tips #11): placeholder usati come label in app; niente recenti (Recognition over recall).

## Top 20 correzioni (ordinate per impatto)

| # | Correzione | Dove | Gravità fonte |
|---|---|---|---|
| 1 | Loading disciplinato: skeleton tipizzato ovunque manca, niente spinner immediato (delay 300ms/min-display) | AsyncValueWidget + dettagli specie/sito/dive, sheet | polish high + unslop |
| 2 | Sheet mappa: errore ≠ vuoto (EmptyState con retry sul provider del tab) | `map_explore_sheet.dart:292` | polish high |
| 3 | Maniglia sheet: hit area ≥48dp senza cambiare il peek (padding invisibile) | `map_explore_sheet.dart:231-241` | polish high |
| 4 | Dashboard: `MotionConfig reducedMotion="user"` unico in radice | dashboard app root | motion broken ×3 |
| 5 | Dashboard login: token bordi/errore a coppie misurate ≥soglia (1.24→≥3, 2.45→≥4.5) | `Login.tsx:318`, `index.css:64-65` | polish high |
| 6 | Primario unico: una sola anatomia (corallo pieno), ghost solo secondario quieto | ui_kit + welcome (4 pieni → 1) | laws broken |
| 7 | Credito satellite/licenza sull'hero dettaglio sito (non solo tab About) | `dive_site_detail_screen.dart:720-726` | polish high |
| 8 | Ricerca con label vera (labelText) in app; recenti se già disponibili dai provider | campi search app | tips broken |
| 9 | Empty Trips con CTA ("Plan a trip" già esistente in lista) | trips empty states | tips broken |
| 10 | Contrasto CTA "Log a dive" su teal (coppia corretta nei token) | my dives hero | tips broken |
| 11 | Formati profondità unificati (un solo formatter units.dart ovunque) | landing + app | copy medium |
| 12 | Copy hero landing: numeri detti una volta; claim non verificabili via | `index.html:134,152,161,293` | copy medium |
| 13 | Un sistema skeleton (AppSkeleton): via ShimmerSkeleton/ListSkeleton duplicati | core/widgets | coerenza |
| 14 | Press scale unico 0.92 (via 0.96–0.99 residui) | componenti app | coerenza |
| 15 | Raggi landing ai token (via 42px e letterali fuori scala) | styles.css | coerenza |
| 16 | Welcome: gerarchia bottoni (1 primario, social secondari, guest text-link 48dp) | welcome_screen | polish |
| 17 | Dettaglio specie: skeleton al posto dello spinner pieno | species_detail | polish |
| 18 | Directory: nomi sito interi (pill in riga badge, fix già parziale da verificare ovunque) | explore_directory | polish |
| 19 | Empty/loading con copy esistente coerente (niente frasi nuove inventate) | stati vuoti app/web | copy |
| 20 | Gating reduced-motion transizioni pagina app (300/260ms) | page_transitions.dart | motion friction |

## Scope approvato (utente, 2026-12-12)

**Tutte** le correzioni dei finding Fase 1 (01a/01b/01cd), non solo la top 20. La top 20 resta l'ordinamento per impatto. Unità a rischio alto (strutturali: rebuild scope mappa/My Dives/Profile) restano documentate come proposte se il fix tocca provider/logica.

## Motion (sintesi broken/friction/polish)

- **Broken 3 classi/6 siti** (dashboard JS senza gate ridotto): vedi trasversale 4.
- **Friction 6**: page-enter a ogni navigazione web, stagger tabelle senza cap (~3s/100 righe), login ~1.9s, `transition-all` 500ms, password azzerata al toggle signin/signup, enter lista mobile ~640ms.
- **Polish 3** (+1 info). Landing e app mobile: gating presente e corretto nei punti verificati (parallax JS landing da confermare a runtime).

## Scope proposto per Fase 3 (se approvato)

Unità in ordine d'impatto (dall'inventario): trasversali prima (1, 4, 6, 13, 14), poi Explore/sheet (2, 3, 18), auth/welcome (16), dettagli (7, 17), Sea life, My Dives, Trips (9), landing copy/raggi (11, 12, 15), dashboard token login (5). Dettaglio per-superficie nei file 01a/01b/01cd.

## Limiti di verifica

Nessun device reale (TalkBack/VoiceOver, tastiera, slow-network non esercitati); dashboard autenticata non giudicabile senza credenziali; contrasti ricalcolati dai token, non pixel-sampled su foto. I claim "Free/No ads" e la waitlist FIFO non sono giudicabili dal codice.
