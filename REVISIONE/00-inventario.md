# 00 — Inventario superfici Benthyo (Fase 1, step 0)

> Solo inventario fattuale, nessuna valutazione di qualità. Branch verificato:
> `revisione-redesign`. Nessun codice modificato, nessun commit in questo step.
> Fonti: `apps/mobile/lib/core/router/app_router.dart` (route reali),
> `apps/mobile/lib/core/widgets/main_navigation.dart` (tab),
> `apps/landing/index.html` + `partials/` + `build.mjs` + `dist/` (26 HTML),
> `apps/dashboard/src/App.tsx` + `components/layout/Sidebar.tsx` (route/viste),
> file schermata/vista di ciascuna superficie (scansione stati, v. legenda),
> docs di stato `REDESIGN/03-direzione-finale.md`, `REDESIGN/04-*.md`,
> `REDESIGN-WEB/02-modalita.md`, `04A-landing.md`, `04B-dashboard.md`,
> `05-confronto-riferimenti.md`. Metodo skill letto (solo lettura file):
> `charles-unslop/SKILL.md`, `charles-polish/SKILL.md`, `charles-ux-animation/SKILL.md`
> (sezione Verify) in `C:\Users\alefare\scuba\.agents\skills\` — nessun loro script eseguito.
> Preview usati per baseline: mobile `http://localhost:8090`, landing
> `http://127.0.0.1:8091`, dashboard `http://127.0.0.1:4173`.

## Legenda stati (evidenza da codice, non prova runtime di ogni stato)

`L` loading · `E` errore · `V` vuota/empty · `S` successo/feedback (snackbar/toast/messaggio) ·
`O` offline/sync · `P` permessi/ruolo/gate (incluso redirect guest→login del router).
`●` ramo presente nel file della schermata/vista (pattern `.when`, spinner/skeleton,
ramo error, EmptyState/`isEmpty`, feedback, menzione offline/sync, gate).
`◐` presente per via indiretta (router, wrapper/embedded, provider condiviso) o solo menzione testuale.
`—` nessuna evidenza nel file esaminato. Per dashboard gli stati coincidono anche con la
tabella «Stati reali» di `REDESIGN-WEB/04B-dashboard.md` §1.

## Legenda impatto d'ordine (1–5, per la Fase 3)

Stima da evidenza di navigazione, non da analytics (nessuna analytics consultata):
mobile: tab root firmato (5) > dettaglio/creazione da tab (4–3) > secondarie da profilo/liste (3–2)
> transitorie/nicchia (2–1); atterraggio post-login = `/map` (redirect router), guest tab = 3.
Landing: sopra la piega prima (nav/hero 5), poi proof/why/reasons, poi discendenti; pagine
catalogo collegate da nav/hero (3–4), legali/generate (1–2).
Dashboard: root `/` Today = 5; ordine gruppi Sidebar (Operations > Catalog > Compliance >
Settings) e ruolo di gate di `/login` (4); dettaglio da lista = −1 rispetto alla lista;
embed pubblici = visibilità esterna ma superficie widget (2–3); code moderazione con gate
ruolo (2). Ogni riga motiva in una riga.

Screenshot: `sì` = file in `REVISIONE/baseline/` (elenco §5). `no` = non catturata in baseline
(motivo in tabella o §5: login richiesto senza credenziali operatore, dettaglio con `:id`
non aperto in baseline, o fuori dalle catture richieste).

---

## 1) Mobile — `apps/mobile` (Flutter web, hash routing)

Route dichiarate in `app_router.dart`: **59 `GoRoute`** (incluso nested `claim`).
File `*_screen.dart` in `features/`: 57. Classi schermata non in file `*_screen.dart`:
`DiveLogEditScreen` (in `dive_log_create_screen.dart`), `SubmitForVerificationScreen`
(in `training_verification_flow.dart`), `FeedPostScreen` (in `social_feed_screen.dart`).
Schermata embedded non-route: `SpeciesBrowserScreen` (tab 0 di `/species`, via
`MarineLifeScreen` con `IndexedStack` insieme a `SightingsFeedScreen(embedded: true)`).
Tab firmati (`main_navigation.dart`): `/map` Explore · `/dive-logs` My Dives · `/trips` Trips ·
`/species` Sea life · `/profile` Profile. Tab guest: `/map` · `/species` · `/welcome` (Sign in).
Route pubbliche per guest (`isPublicRoute`): `/map`, `/species`, `/species/:id` (non identify/quiz),
`/sightings`, `/dive-sites/:id`, `/u/*`, `/feed/post/*`, `/album/*`, `/dive-logs/:id` condiviso.

| # | Superficie (route → classe) | Route/file | Stati | Impatto | Screenshot |
|---|---|---|---|---|---|
| 1 | Onboarding | `/onboarding` → `onboarding/onboarding_screen.dart` | L— E— V— S— O◐ P◐ | 2 — pre-auth una tantum, solo primo accesso guest | sì 01 |
| 2 | Splash | `/` → `auth/splash_screen.dart` | L● E— V— S— O◐ P◐ | 1 — attesa auth transitoria a ogni lancio | no — transitoria, redirect a onboarding/welcome/map |
| 3 | Welcome | `/welcome` → `auth/welcome_screen.dart` | L— E— V— S— O— P● | 4 — ingresso guest e tab Sign-in guest | sì 02 |
| 4 | Login | `/login` → `auth/login_screen.dart` | L● E◐ V— S◐ O— P● | 5 — gate di tutte le route protette, anche i redirect baseline 06–08 | sì 03 (+06/07/08) |
| 5 | Register | `/register` → `auth/register_screen.dart` | L● E◐ V— S◐ O— P● | 3 — secondo passo di ingresso, solo nuovi account | no — non nelle superfici principali catturate |
| 6 | Check-email | `/check-email` → `auth/check_email_screen.dart` | L● E— V— S— O— P◐ | 1 — esito post-registrazione, singolo passaggio | no — richiede flusso register |
| 7 | Profile setup | `/profile-setup` → `auth/profile_setup_screen.dart` | L● E◐ V◐ S◐ O◐ P● | 3 — forzata dal router finché profilo incompleto (solo a profilo noto) | no — richiede account con profilo incompleto |
| 8 | Mappa (tab Explore) | `/map` → `dive_sites/map_screen.dart` | L● E● V● S● O◐ P● | 5 — tab root, default post-login, pubblica guest, prima superficie vista | sì 04 |
| 9 | Directory esplora | `/explore` → `dive_sites/explore_directory_screen.dart` | L● E● V● S— O◐ P● | 4 — scoperta siti, ma guest-redirect a login osservato in baseline | no — 06 mostra login `?next=/explore` (guest) |
| 10 | Ricerca globale | `/search` → `search/global_search_screen.dart` | L● E● V● S— O— P◐ | 3 — strumento trasversale richiamato da mappa/liste | no — non catturata in baseline |
| 11 | Suggerisci sito | `/suggest-site` → `dive_sites/suggest_site_screen.dart` | L● E● V● S● O— P● | 2 — azione secondaria da mappa/dettaglio, con geoloc. | no — richiede login |
| 12 | Dettaglio sito | `/dive-sites/:id` → `dive_sites/dive_site_detail_screen.dart` | L● E● V● S— O◐ P◐ | 4 — dettaglio principale della mappa, pubblica guest | no — richiede `:id`; non aperto in baseline |
| 13 | Siti salvati | `/saved-sites` → `dive_sites/saved_sites_screen.dart` | L◐ E● V● S— O— P◐ | 2 — lista secondaria da mappa/profilo | no — richiede login |
| 14 | Sea life (wrapper tab) | `/species` → `species/marine_life_screen.dart` | L◐ E◐ V◐ — delega a embedded | 5 — tab root e tab guest, contiene browser+feed | sì 05 (segmento Species) |
| 15 | Browser specie (embedded) | (in `/species` tab 0) → `species/species_browser_screen.dart` | L● E● V● S— O— P◐ | 5 — è il contenuto reale del tab root `/species` | sì 05 |
| 16 | Quiz specie | `/species/quiz` → `species/species_quiz_screen.dart` | L◐ E◐ V● S— O— P◐ | 2 — attività secondaria dentro Sea life | no — non catturata |
| 17 | Identifica specie | `/species/identify` → `species/species_identify_screen.dart` | L● E● V● S— O— P◐ | 3 — strumento daied browser specie (foto/query) | no — non catturata |
| 18 | Dettaglio specie | `/species/:id` → `species/species_detail_screen.dart` | L◐ E● V● S— O◐ P◐ | 4 — dettaglio principale di Sea life, pubblica guest | no — richiede `:id`; non aperto in baseline |
| 19 | Feed avvistamenti | `/sightings` e embedded in `/species` → `sightings/sightings_feed_screen.dart` | L● E● V● S◐ O— P◐ | 4 — secondo segmento del tab root Sea life; rotta pubblica | no — baseline 05 ferma al segmento Species |
| 20 | Aggiungi avvistamento | `/sightings/add` → `sightings/add_sighting_screen.dart` | L● E● V● S● O◐ P◐ | 3 — creazione da feed/dettagli, modale | no — richiede login |
| 21 | Log immersioni (tab My Dives) | `/dive-logs` → `dive_logs/dive_log_list_screen.dart` | L● E● V● S● O◐ P◐ | 5 — tab root firmato; guest→login ?next osservato | no — 07 mostra login (guest) |
| 22 | Quick log | `/dive-logs/quick` → `dive_logs/quick_log_screen.dart` | L● E◐ V◐ S● O◐ P◐ | 4 — creazione rapida, modale, richiamata da dettaglio sito | no — richiede login |
| 23 | Import log | `/dive-logs/import` → `dive_logs/dive_log_import_screen.dart` | L● E◐ V● S◐ O◐ P◐ | 2 — import una tantum da file/BLE collegato | no — richiede login |
| 24 | Crea log | `/dive-logs/create` → `dive_logs/dive_log_create_screen.dart` | L● E● V● S● O◐ P● | 4 — creazione completa, modale, file più grande (2526 righe) | no — richiede login |
| 25 | Modifica log | `/dive-logs/:id/edit` → `DiveLogEditScreen` in `dive_log_create_screen.dart` | L● E● V● S● O◐ P● | 3 — modifica dal dettaglio log, stessa schermata di creazione | no — richiede `:id` + login |
| 26 | Invia a verifica | `/dive-logs/:id/submit` → `SubmitForVerificationScreen` in `training_verification_flow.dart` | L◐ E◐ V● S● O— P◐ | 2 — passo certificazione da dettaglio log | no — richiede `:id` + login |
| 27 | Dettaglio log | `/dive-logs/:id` → `dive_logs/dive_log_detail_screen.dart` | L● E● V● S● O◐ P◐ | 4 — dettaglio principale di My Dives, condivisibile pubblico | no — richiede `:id`; non aperto in baseline |
| 28 | Verifica immersione (scanner/QR lato diver) | `/verify` → `dive_logs/verify_dive_screen.dart` | L● E● V● S● O— P◐ | 2 — strumento puntuale collegato a log/centro | no — richiede login/contesto verifica |
| 29 | Sync BLE computer | `/dive-logs/ble` → `dive_logs/ble_sync_screen.dart` | L● E● V● S● O— P◐ | 2 — device-bound, solo proprietari computer compatibili | no — richiede login + hardware |
| 30 | Life list | `/life-list` → `life_list/life_list_screen.dart` | L◐ E● V● S— O— P◐ | 3 — sezione profilo/Sea life, obiettivo personale | no — richiede login |
| 31 | Elenco operatori | `/operators` → `operators/operator_list_screen.dart` | L● E● V● S— O— P◐ | 3 — scoperta centri, da mappa (tab Centres)/ricerca | no — non catturata in baseline |
| 32 | Dettaglio operatore | `/operators/:id` → `operators/operator_detail_screen.dart` | L● E● V● S● O— P◐ | 4 — dettaglio transazionale (slot/booking/chat partono qui o da mappa) | no — richiede `:id`; non aperto |
| 33 | Claim operatore | `/operators/:id/claim` → `operators/operator_claim_screen.dart` | L◐ E◐ V◐ S● O— P◐ | 1 — nicchia proprietari centro, da dettaglio | no — richiede `:id` + login |
| 34 | Firma waiver | `/waiver/:slug` → `operators/waiver_sign_screen.dart` | L● E◐ V— S● O— P◐ | 2 — passaggio obbligato pre-booking da link centro | no — richiede `:slug` |
| 35 | Profilo (tab) | `/profile` → `profile/profile_screen.dart` | L● E● V● S◐ O◐ P◐ | 5 — tab root firmato; guest→login ?next osservato | no — 08 mostra login (guest) |
| 36 | Badge | `/badges` → `profile/badges_screen.dart` | L● E● V● S— O— P◐ | 2 — collezione da profilo | no — richiede login |
| 37 | Dettaglio badge | `/badges/:id` → `profile/badge_detail_screen.dart` | L◐ E● V● S— O— P◐ | 1 — dettaglio di collezione, da lista badge | no — richiede `:id` + login |
| 38 | Segnali immersione | `/signals` → `profile/dive_signals_screen.dart` | L◐ E◐ V● S— O— P◐ | 2 — pannello informativo da profilo | no — richiede login |
| 39 | Feed sociale | `/feed` → `social/social_feed_screen.dart` | L● E● V● S● O— P◐ | 3 — superficie sociale fuori tab root, da profilo/notifiche | no — richiede login |
| 40 | Post feed | `/feed/post/:id` → `FeedPostScreen` in `social/social_feed_screen.dart` | L● E● V● S● O— P◐ | 2 — dettaglio/condivisione post, pubblico da link | no — richiede `:id`; non aperto |
| 41 | Notifiche | `/notifications` → `social/notifications_screen.dart` | L◐ E● V● S— O— P◐ | 3 — campanello/header ricorrente, solo autenticati | no — richiede login |
| 42 | Messaggi (lista) | `/messages` → `social/messages_screen.dart` | L◐ E● V● S— O— P◐ | 3 — lista conversazioni da profilo/dettaglio operatore | no — richiede login |
| 43 | Chat con operatore | `/messages/op/:operatorId` → `social/chat_screen.dart` | L● E◐ V● S● O◐ P◐ | 3 — filo transazionale booking, da dettaglio operatore | no — richiede `:operatorId` + login |
| 44 | Chat con diver | `/messages/:recipientId` → `social/chat_screen.dart` | L● E◐ V● S● O◐ P◐ | 2 — filo sociale peer-to-peer, meno transazionale | no — richiede `:recipientId` + login |
| 45 | Marketplace | `/marketplace` → `operators/marketplace_screen.dart` | L◐ E● V● S— O— P◐ | 2 — catalogo secondario collegato a operatori | no — richiede login |
| 46 | Scansione carta brevetto | `/cert-card` → `profile/cert_card_scan_screen.dart` | L● E◐ V◐ S● O— P◐ | 2 — onboarding brevetto da checklist profilo, camera | no — richiede login + camera |
| 47 | Certificazioni | `/certifications` → `profile/certifications_screen.dart` | L◐ E● V● S— O— P◐ | 3 — credenziali lette dai centri (roster), da profilo | no — richiede login |
| 48 | Slot disponibili | `/slots` → `bookings/slot_browser_screen.dart` | L◐ E● V● S● O— P◐ | 3 — passo booking da sito/operatore (?siteId) | no — richiede contesto sito/login |
| 49 | Crea prenotazione | `/book/:slotId` → `bookings/booking_create_screen.dart` | L● E◐ V◐ S● O— P◐ | 3 — completamento transazione, modale, bassa frequenza | no — richiede `:slotId` + login |
| 50 | Mie prenotazioni | `/bookings` → `bookings/booking_list_screen.dart` | L● E● V● S● O— P◐ | 3 — riepilogo transazioni da Trips/profilo | no — richiede login |
| 51 | Album viaggio | `/album/:slotId` → `bookings/trip_album_screen.dart` | L● E● V● S● O— P◐ | 2 — post-viaggio da QR/lista; lettura pubblica, aggiunta solo partecipanti | no — richiede `:slotId` |
| 52 | Lista viaggi | `/trips` (tab Trips) → `trips/trip_list_screen.dart` | L● E◐ V● S● O— P◐ | 5 — tab root firmato | no — guest: rotta protetta, non catturata |
| 53 | Dettaglio viaggio | `/trips/:id` → `trips/trip_detail_screen.dart` | L● E● V● S● O— P◐ | 4 — dettaglio principale del tab Trips | no — richiede `:id` + login |
| 54 | Form medico | `/medical` → `medical/medical_form_screen.dart` | L● E● V— S● O— P◐ | 2 — documento pre-partenza, da viaggio/booking | no — richiede contesto trip/operatore |
| 55 | Impostazioni | `/settings` → `profile/settings_screen.dart` | L● E● V● S● O◐ P◐ | 3 — gestione account/tema/suoni da profilo | no — richiede login |
| 56 | Modifica profilo | `/profile/edit` → `profile/edit_profile_screen.dart` | L● E◐ V● S● O— P◐ | 2 — modifica puntuale da profilo | no — richiede login |
| 57 | Le mie foto | `/photos` → `profile/my_photos_screen.dart` | L◐ E● V● S— O— P◐ | 2 — archivio personale da profilo/log | no — richiede login |
| 58 | Profilo pubblico | `/u/:username` → `profile/public_profile_screen.dart` | L◐ E● V● S◐ O— P◐ | 2 — vetrina condivisa da link/feed, pubblica | no — richiede `:username` |
| 59 | Attrezzatura | `/gear` → `gear/gear_list_screen.dart` | L◐ E● V● S● O— P◐ | 2 — inventario personale da profilo | no — richiede login |
| 60 | Sfide | `/challenges` → `challenges/challenges_screen.dart` | L◐ E● V● S— O— P◐ | 2 — gamification da profilo/feed | no — richiede login |

Superfici mobile catturate in baseline: 01–05 (contenuto) + 06–08 (login da redirect guest).

## 2) Landing — `apps/landing` (statica → `dist/`, 26 HTML in `dist/`)

Home da `index.html` (ordine reale nel file) + partials iniettati da `build.mjs`
(`nav`, `footer`, `dock`). Script home: `assets/app-demo.js`, `assets/home.js`, `assets/site.js`;
CSS: `assets/styles.css`, `assets/app-demo.css`. Numeri home da token `{{sites}}` ecc.
sostituiti a build da `assets/explore/meta.json` (riga 152 landing 1280: valori renderizzati
36.690 / 6.473 / 7.893). Impact landing: sopra piega prima.

| # | Sezione | File/classe | Stati | Impatto | Screenshot |
|---|---|---|---|---|---|
| 1 | Nav sticky | `partials/nav.html` (`.nav`, menu Explore: chart/dive-sites/centres/species; Features, Updates, Compare, Contact, Open the app) | statico; toggle/mobile in `site.js` | 5 — presente su ogni pagina, prima cosa sopra piega | sì 10/11/12 |
| 2 | Hero + demo app + search pill | `.hero-band` `#hero-title`, `.search-pill`→`/explore?q=`, telefono `#app-demo` | demo JS con fallback `<img>` (`app-demo.js`: fetch/loading/error nel codice); pill form reale | 5 — sopra piega a tutte le larghezze, CTA + ricerca insieme | sì 10/11/12/13 |
| 3 | Proof-band | `.proof-band` (`{{records}}`/`{{sites}}`/`{{wrecks}}`/`{{centres}}`) | statico da meta a build | 4 — prima riga di prova sotto hero | sì 13 (in alto, sotto hero) |
| 4 | Why | `#why` `.section-surface` | statico | 3 — prima banda editoriale chiara | sì 13 (visualizzabile solo con scroll; fullpage non rivela le sezioni sotto, §5) |
| 5 | Reasons 01–03 | `#reasons` `.reason-panel` ×3 (site/booking/log) | statico + reveal/sticky via `home.js` | 4 — nucleo proposta, pannelli sticky scrollati | no sezione dedicata — solo 13 fullpage senza reveal (§5) |
| 6 | Briefing | `#briefing` `.brief-card` ×4 (Entry/Exit/Mooring/Watch for) | statico | 3 — specifica differenziale, seconda banda chiara | come sopra |
| 7 | Atmosphere reef | `.depth-band` (`assets/reef.jpg`, credito USFWS in pagina) | statico, lazy | 2 — respiro fotografico tra briefing e closer | come sopra |
| 8 | Closer look 01–03 | `#closer` `.look-panel` ×3 (dive/trip/feed) | statico + sticky via `home.js` | 3 — vetrina screenshot reali | come sopra |
| 9 | What Benthyo is not | sezione `.not` | statico | 2 — delimitazione posizionamento | come sopra |
| 10 | FAQ | `#faq` `details/summary` ×9 | aperto/chiuso nativo | 3 — rimuove obiezioni prima della CTA centri | come sopra |
| 11 | Per i centri | `#for-centres` (`.operator-shot` dashboard.jpg, caption «Demo data») | statico | 4 — unica CTA operatore, link a dashboard | come sopra |
| 12 | Download | `#get-the-app` `.download` | statico | 5 — CTA finale «Open the app» | sì 13 (banda finale leggibile) |
| 13 | Footer | `partials/footer.html` (mappa link completa + nota dati) | statico | 2 — fondo pagina, navigazione secondaria | sì 13 (piede) |
| 14 | Dock sticky mobile | `partials/dock.html` (CTA «Open the app», chiudibile) | dismiss in `site.js` | 4 — CTA persistente solo su mobile | sì 12 (se renderizzato a 390) |

Altre pagine spedite (tutte fuori baseline viewport tranne explore):

| Pagina | File sorgente / generata | Stati | Impatto | Screenshot |
|---|---|---|---|---|
| Explore (chart) | `explore.html` + `assets/explore.js` (Leaflet+markercluster CDN, fetch JSON snapshot) | L/E/V nel codice JS; mappa+lista+scheda record; filtro `?q=` | 5 — destinazione di hero pill e nav Explore | sì 14 (1280), 15 (390) via `explore.html` (§5) |
| Dive sites per paese | `dive-sites.html` + `assets/catalog.js` (shell `#app`) | L/E/V in `catalog.js` (fetch) | 3 — catalogo da nav/footer | no |
| Centres | `centres.html` + `assets/catalog.js` | L/E/V in `catalog.js` | 3 — catalogo da nav/hero/footer | no |
| Species | `species.html` + `assets/catalog.js` | L/E/V in `catalog.js`; foto da `species.json` | 3 — catalogo da nav/hero/footer | no |
| Support | `support.html` | statico (sezioni how/quick/contact) | 1 — pagina servizio email | no |
| Privacy / Terms | `privacy.html`, `terms.html` (anche generate: v. sotto) | statici legali | 1 — link footer/app | no |
| 404 / Relief | `404.html`, `relief.html` | statici (`relief.js`) | 1 — error/edge | no |
| Features (indice + 6 slug: dive-sites, bookings, trips, buddies, centers, computers) | generate `scripts/pages.mjs` (`/features`, `/features/{slug}`) → `dist/features/**` | statiche | 3 — voce nav primaria | no |
| Updates | generata `/updates` | statica | 2 — voce nav | no |
| Compare | generata `/compare` | statica | 2 — voce nav, confronto | no |
| Dive log converter | generata `/dive-log-converter` | statica/strumento pagina | 2 — SEO/strumento da footer | no |
| Blog (indice + 2 post: how-to-read-a-seabed, where-the-sites-come-from) | generate `scripts/pages.mjs` | statiche | 2 — contenuti da footer | no |
| Write with us / Contact | generate `/write-with-us`, `/contact` | statiche (+mailto) | 1–2 — conversioni secondarie | no |
| Account deletion | generata `/account-deletion` (+ link da FAQ home) | statica legale | 1 — obbligo store, traffico minimo | no |

Conteggio dist verificato: 26 HTML = index, explore, dive-sites, centres, species, support,
privacy, terms, 404, relief (10) + features index/6 slug (7) + updates, compare,
dive-log-converter, blog index, 2 post blog, write-with-us, contact, account-deletion (9). 10+7+9=26.

## 3) Dashboard centri — `apps/dashboard` (React, `src/App.tsx` + `Sidebar.tsx`)

Route in `App.tsx`: 9 pubbliche (incl. login/embed/legal) + layout protetto con 17 viste
figlie + `*` redirect a `/`. Sidebar (gruppi): (nessun heading) Today `/` · Operations:
Customers, Messages, Trip slots, Packages, Rental Gear, Analytics · Catalog: Sites,
Site suggestions, Listing claims, Species, Marketplace, Explore chart (esterno landing) ·
Compliance: Corrections · Settings. `/overview` esiste come route ma **non è in Sidebar**
(risulta solo in TopBar); Today `/` è l'index del layout. Permesso: `ProtectedRoute`
→ `/login` se non autenticato; code moderazione gate `taxonomy_expert` (stato errore/vuoto).

| # | Vista (route → file) | Stati | Impatto | Screenshot |
|---|---|---|---|---|
| 1 | Today (index) | `pages/Today.tsx`: L●(pulse) E● V●(«Publish a departure»→slots) P●protetta | 5 — root dopo login, prima voce sidebar | no — solo-login (credenziali operatore assenti) |
| 2 | Overview | `pages/Dashboard.tsx`: L● E●(pannello+Retry) V● | 3 — KPI secondaria, fuori Sidebar | no — solo-login |
| 3 | Sites | `pages/Sites.tsx`: L● E● V●(+Add site) S● | 3 — Catalog, tabella+briefing/embed | no — solo-login |
| 4 | Customers | `pages/Customers.tsx`: L● E● V●(+Clear search) | 4 — Operations #1, lavoro quotidiano centro | no — solo-login |
| 5 | Customer detail | `pages/CustomerDetail.tsx`: L● E● V◐ S● | 3 — dettaglio da Customers | no — solo-login |
| 6 | Messages | `pages/Messages.tsx`: L● E● V● S● | 4 — Operations #2, chat diver↔centro | no — solo-login |
| 7 | Analytics | `pages/Analytics.tsx`: L● E● V● | 3 — Operations, consultazione periodica | no — solo-login |
| 8 | Species | `pages/Species.tsx`: L● E● V●(+Clear) | 2 — Catalog, moderazione/catalogo | no — solo-login |
| 9 | Species detail | `pages/SpeciesDetail.tsx`: L● E● V◐ | 1 — dettaglio da Species | no — solo-login |
| 10 | Corrections | `pages/Corrections.tsx`: L● E◐(gate taxonomy_expert) V● | 2 — Compliance, solo moderatori tassonomia | no — solo-login+ruolo |
| 11 | Site suggestions | `pages/SiteSuggestions.tsx`: L● E◐(gate) V● | 2 — Catalog moderazione, solo moderatori | no — solo-login+ruolo |
| 12 | Listing claims | `pages/ListingClaims.tsx`: L● E◐(gate) V● | 2 — Catalog moderazione claim, solo moderatori | no — solo-login+ruolo |
| 13 | Rental gear | `pages/RentalGear.tsx`: L● E● V● S● | 3 — Operations, inventario/check-in | no — solo-login |
| 14 | Trip slots | `pages/bookings/SlotsPage.tsx`: L● E● V●(+New departure) S● | 5 — Operations core (pubblica partenze, readiness dialog) | no — solo-login |
| 15 | Packages | `pages/Packages.tsx`: L● E● V● S● | 3 — Operations, pacchetti/voucher | no — solo-login |
| 16 | Marketplace | `pages/Marketplace.tsx`: L● E● V●(+errore creazione inline) | 2 — Catalog, listing centro | no — solo-login |
| 17 | Settings | `pages/Settings.tsx`: L● E● V◐ S● P◐ | 2 — fondo sidebar, configurazione occasionale | no — solo-login |
| 18 | Login (+Create account mode) | `pages/Login.tsx`: L● E●(`role=alert`) S●(`role=status`) | 4 — gate unico di tutte le viste protette | sì 20 (1440), 21 (390); root 22→login |
| 19 | Embed booking | `/embed/:slug/book` → `pages/EmbedBooking.tsx`: L● E● (shell testuali) | 3 — widget in pagine terze del centro | no — richiede `:slug` reale (non catturato) |
| 20 | Embed site (+generate, +prep) | `/embed/site/:slug[/generate|/prep]` → `pages/EmbedSite.tsx` (3 export): L● E● (`ErrorShell`) | 2 — card/generatore/prep per siti terzi | no — richiede `:slug` |
| 21 | Embed briefing | `/embed/briefing/:slug` → `pages/EmbedBriefing.tsx`: L● E● | 2 — briefing incorporato pre-ingresso | no — richiede `:slug` |
| 22 | Privacy / Terms / Account deletion | `/privacy` `/terms` `/account-deletion` → `pages/Legal.tsx` (3 export): statici, nessun fetch | 1 — legali pubbliche, traffico minimo | no — non catturate (baseline dashboard = login) |
| 23 | Fallback | `*` → Navigate `/` | — redirect | 1 — solo URL errati | no — coperto da 22 (root→login da guest) |

## 4) Componenti condivisi e call-site principali

Metodo conteggi: occorrenze testuali del nome classe/componente nei file delle schermate
(mobile: `features/**/*.dart`; dashboard: `pages/**` + `components/**` esclusa la definizione
`ui/*`). Sono conteggi di diffusione, non di istanze renderizzate (substring inclusi es. `Card`).

### 4.1 Mobile — `core/widgets/` + `ui_kit.dart` (32 file in `core/widgets/`)

| Componente (file) | Ruolo/Stati propri | Diffusione (occorrenze in features/) |
|---|---|---|
| `ui_kit.dart`: `AppCard, AppCta, AppGhostButton, AppIconButton(.back), AppChip, AppBadge(BadgeTone), AppSegmented, AppField, Kicker, PageHeader, SectionTitle, AppStat, AppSkeleton, BenthyoLockup` | sistema primario; `AppSkeleton`=loading (skeletonizer), badge toni ok/warn/error/neutral=L/E/S; press-scale e reduce-motion integrati | AppCard 78 · Kicker 44 · AppCta 37 · PageHeader 33 · AppGhostButton 32 · AppBadge 27 · AppIconButton 26 · SectionTitle 23 · AppChip 20 · AppSkeleton 8 · AppField 7 · AppSegmented 5 · BenthyoLockup 2 · AppStat 1 |
| `async_value_widget.dart`: `AsyncValueWidget<T>` | L (spinner default) / E (cloud_off + retry) / V (`empty`+`isEmpty`) in un wrapper | 53 |
| `empty_state.dart`: `EmptyState` (icon o mascot) | V standard (titolo/subtitle/azione) | 38 |
| `app_scaffold.dart`: `AppScaffold, SectionHeader` | cornice pagine (scroll, back, bottom bar) | AppScaffold 13 · SectionHeader 34 |
| `main_navigation.dart`: `MainNavigationBar` | tab root 5 firmati / 3 guest, rail ≥700px con inset destro | 13 |
| `app_network_image.dart`: `AppNetworkImage` | immagine rete con fallback | 20 |
| `species_thumb.dart` / `site_thumb.dart` | thumb specie/sito con fallback tipografico | 25 / 4 |
| `shimmer_skeleton.dart`: `ShimmerSkeleton, SkeletonBox, ListSkeleton` | L alternativo a AppSkeleton | 6 / 13 / 3 |
| `press_scale.dart`: `PressScale` | feedback press (usato dentro ui_kit/nav) | 4 diretti in features (molti di più via ui_kit) |
| `ocean_card.dart` (`OceanCard, OceanBadge`), `ocean_tag.dart` (`OceanTag/Row`), `choice_cards.dart` (`ValueCards`), `icon_chip.dart`, `glass_hero_chip.dart`, `animated_fab.dart`, `parallax_hero_photo.dart`, `photo_carousel.dart`, `photo_viewer.dart`, `wave_header.dart`, `sparkline.dart`, `contour_painter.dart`, `sounding.dart`, `count_up.dart`, `staggered_list_animation.dart`, `spring_sheet.dart`, `edge_fade.dart`, `bottom_padding.dart`, `sound_toggles.dart` | primitivi di superficie/cartografia/foto/motion | singoli: OceanCard 1, OceanTag 7, ValueCards 1, IconChip 2, GlassHeroChip 3, AnimatedFab 2, ParallaxHeroPhoto 2, PhotoCarousel 1, PhotoViewer 2, WaveHeader 5, Sparkline 1, EdgeFade 8, BottomPadding 44 (occorrenze testuali, incl. import/usages) |
| `app_dialog.dart`, `app_messenger.dart`, `wheel_picker_sheet.dart`, `audio/sound` (`tap_sound_region`, sheet observer) | dialog/snackbar utility, sheet | nessun nome classe esportato rilevato con quel pattern; superfici usano snackbar via framework/messenger del file |
| `video_player_screen.dart`: `VideoPlayerScreen` | schermata non-route (aperta da feed/media) | 2 |
| Fuori widgets: `core/mascot/benthyo_mascot.dart` (`BenthyoMascot`), `core/icons/benthyo_icons.dart` (`BenthyoIcon`), `core/errors/friendly_error_view.dart` (`FriendlyErrorView`, installata in main: 0 occorrenze in features), `core/offline/*` (`SyncManager`, cache log/siti, guest drafts) | mascot V/auth, icone di marca, error globale, O/sync | Mascot 8 · Icon 3 dirette · SyncManager 4 (provider) |

File widget presenti ma 0 occorrenze dirette in `features/` al conteggio nomi:
`count_up.dart` (usato da `AppStat` in ui_kit), `sounding.dart` (`_SoundingScreen`, demo interna),
`spring_sheet.dart` (usato via altri widget), `staggered_list_animation.dart` (motion utility).

### 4.2 Dashboard — `components/` (layout/auth/shared/charts/onboarding/analytics/dashboard + `ui/`)

| Componente (file) | Ruolo/Stati propri | Diffusione |
|---|---|---|
| `layout/DashboardLayout.tsx`, `layout/Sidebar.tsx`, `layout/TopBar.tsx`, `layout/ThemeToggle.tsx` | cornice protetta: sidebar 72px xl→236px, drawer <sm, TopBar+tema | Layout/App 3 occ. in `App.tsx` esclusa def.; Sidebar 9 · TopBar 6 · ThemeToggle 4 (incl. def.) |
| `auth/ProtectedRoute.tsx` | P: redirect `/login` | in `App.tsx` (wrapper layout) |
| `shared/LoadingSkeleton.tsx`: `PageSkeleton, TableSkeleton, KpiSkeleton, ChartSkeleton` | L di rotta (`Suspense` fallback in App) e di tabella | PageSkeleton 21 · TableSkeleton 20 (occorrenze pages+components) |
| `shared/EmptyState.tsx` | V standard (+azione opzionale) | 84 |
| `shared/DataTable.tsx` | tabella con sort tastiera, colonne `numeric` mono | 17 |
| `shared/StatusPill.tsx` + `ui/badge.tsx` (`Badge`) | stati entità mai solo-colore (parola+dot/tono) | StatusPill 11 · Badge 72 (substring inclusi) |
| `shared/Toast.tsx` (`ToastProvider`, `useToast`) | S/feedback mutazioni | useToast 25 |
| `shared/AnimatedPage.tsx` (`AnimatedPage/AnimatedItem`) | entrata pagina (fade+stagger, variants) | AnimatedPage/Item: decine di occorrenze in pages (conteggio in pages/ 70/86 alla scansione nomi) |
| `dashboard/KpiCard.tsx` | DataTile: cifra mono + trend + sparkline | 7 |
| `shared/ReadinessBanner.tsx` (`ReadinessBanner`, `readinessLevel`, `ReadinessLevelBadge`) | banner 3 livelli da `useSlotReadiness` (dialog Slots) | 4 |
| `analytics/MetricStrip.tsx`, `charts/AnalyticsAreaChart.tsx` | strip metriche + grafico area (Analytics) | 6 / 3+ |
| `shared/OperatorPayments.tsx`, `shared/OperatorUpdateComposer.tsx`, `shared/QrPoster.tsx` | pagamenti/composer update/poster QR (Slots/centro) | 3 occ. in pages ciascuno (scansione pagine) |
| `sites/SiteBriefingDialog.tsx`, `sites/SiteSuggestions.tsx` (`SuggestSiteDialog`, `MySiteSuggestions`) | dialog briefing, dialog/riassunto suggerimenti sito | 3 / 2+2 (pagine) |
| `onboarding/OperatorOnboarding.tsx` | onboarding centro post-login | presente in components/onboarding (mount nel layout/dashboard) |
| `shared/ShimmerButton.tsx`, `shared/AnimatedNumber.tsx` | CTA shimmer, numero animato KPI | 9 / 6 |
| `ui/` (12 file: button, card, input, textarea, label, badge, dialog, select, tabs, table, separator, skeleton) | primitivi shadcn-style su token Tailwind | occorrenze nome in pages+components (escl. def.): Button 226 · Card 482 (substring) · Input 110 · Dialog 211 · Select 171 · Label 203 · Tabs 53 · Textarea 27 · Separator 19 — valori gonfiati dai substring, utili solo come ordine di diffusione |

### 4.3 Landing — condivisi statici

| Componente/file | Dove entra | Stati |
|---|---|---|
| `partials/nav.html`, `partials/footer.html`, `partials/dock.html` | iniettati da `build.mjs` in ogni HTML di `dist/` | nav: menu/toggle (`site.js`); dock: dismiss |
| `assets/styles.css` (+ `app-demo.css` home, `explore.css` explore) | tutte le pagine / home+explore | token, breakpoint, reduced-motion nel CSS |
| `assets/site.js` | tutte le pagine dist | nav toggle, dock dismiss, footer year |
| `assets/home.js` | solo index | reveal/sticky/parallax home (reduced-motion) |
| `assets/app-demo.js` (+`demo.js` cataloghi) | hero index; liste catalogo | demo app interattiva con fallback immagine; fetch loading/error nel codice |
| `assets/explore.js`, `assets/catalog.js` | explore; dive-sites/centres/species | L/E/V + filtri client su snapshot JSON (`assets/explore/*.json`) |
| `assets/explore/meta.json` → token `{{...}}` in `build.mjs` | conteggi home/explore/cataloghi | numeri solo da meta rigenerato |

## 5) Baseline screenshot (`REVISIONE/baseline/`, 17 file)

Catturate con Playwright (`playwright-core`, Chrome) via script in %TEMP%:
`shoot-baseline-inv.mjs` (mobile hash route 390×844, landing 390/768/1280, dashboard login
1440×900 e 390×844; contesti nuovi = guest, nessuna credenziale immessa) +
`shoot-baseline-explore.mjs` (ricattura explore). Verifica visiva eseguita su:
04 mappa mobile, 05 species, 10 hero landing, 13 fullpage, 14 explore, 20 login dashboard
(tutte con contenuto reale renderizzato; gli altri file verificati da dimensione/URL finale loggati).

| File | Superficie / viewport | Esito fattuale |
|---|---|---|
| `01-mobile-onboarding-390.png` | mobile `/onboarding` 390×844 | OK, URL finale invariato |
| `02-mobile-welcome-390.png` | mobile `/welcome` 390×844 | OK |
| `03-mobile-login-390.png` | mobile `/login` 390×844 | OK |
| `04-mobile-map-390.png` | mobile `/map` 390×844 | OK contenuto reale (chart + tab guest Explore/Sea life/Sign in) |
| `05-mobile-species-390.png` | mobile `/species` 390×844 | OK contenuto reale (segmento Species) |
| `06-mobile-explore-guest-login-390.png` | mobile `/explore` guest 390×844 | **login** — URL finale `/login?next=%2Fexplore`: explore guest non renderizzata |
| `07-mobile-dive-logs-guest-390.png` | mobile `/dive-logs` guest | **login** `?next=/dive-logs` |
| `08-mobile-profile-guest-390.png` | mobile `/profile` guest | **login** `?next=/profile` |
| `10-landing-home-1280.png` | landing `/` 1280×800 viewport | OK hero sopra piega |
| `11-landing-home-768.png` | landing `/` 768×1024 | OK |
| `12-landing-home-390.png` | landing `/` 390×844 | OK |
| `13-landing-home-fullpage-1280.png` | landing `/` 1280 fullpage | OK come intera altezza pagina; **limite fattuale**: le sezioni reveal/sticky sotto hero (reasons/closer, why/briefing/testi) compaiono senza contenuto rivelato allo scroll nella cattura fullpage — non è una prova visiva di quelle sezioni |
| `14-landing-explore-1280.png` | landing `/explore.html` 1280×800 | OK contenuto reale (chart+lista). Nota: primo passaggio su `/explore` (senza estensione) nel preview restituiva solo testo `nf`; ricatturato con `explore.html` |
| `15-landing-explore-390.png` | landing `/explore.html` 390×844 | OK (stessa nota URL) |
| `20-dashboard-login-1440.png` | dashboard `/login` 1440×900 | OK contenuto reale (form operatore) |
| `21-dashboard-login-390.png` | dashboard `/login` 390×844 | OK |
| `22-dashboard-root-redirect-1440.png` | dashboard `/` 1440×900 | **login** — URL finale `/login` (ProtectedRoute da guest) |

Mancanti (motivo): tutte le viste dashboard protette 1–17 (login operatore senza credenziali
disponibili: dichiarate **non renderizzate**); mobile protette/dettagli `:id` e creazione
(richiedono login e/o id reali non aperti in baseline); landing sezioni home sotto hero
(serve cattura a scroll per reasons/closer — non eseguita in questo step) e pagine
dive-sites/centres/species/support/legali/generate (fuori dalle catture richieste);
embed dashboard (mancano slug reali nella baseline).

## 6) Blocchi per le fasi successive (solo fattuali)

- Credenziali operatore dashboard assenti → 17 viste protette non renderizzabili in baseline;
  le fasi successive possono leggerne il codice/stati (§3) ma non screenshot reali finché
  l'operatore non fornisce accesso o vista seed approvata.
- Mobile: contesti autenticati assenti → route protette e dettagli solo da codice (§1); dettagli
  con `:id`/`:slug`/`:username` richiedono id reali da dati (pattern già usato in script
  precedenti in %TEMP% con fetch Supabase publishable, non ripetuto qui).
- Landing explore: URL canonico produzione `/explore`; nel preview locale 8091 la forma
  senza estensione ha restituito `nf` — baseline ottenuta con `/explore.html` (da chiarire
  in Fase 1 se è comportamento del server di preview o della dist locale).
- Fullpage landing 13: non prova le sezioni scroll-reveal (reasons/closer) — serve cattura
  a step di scroll in fase di verifica visiva.
