# 04B — Contratto di vista dashboard (Fase 4B)

> Fase 4B del redesign web (branch `redesign-airbnb`). **Solo modifiche
> strutturali approvate in `05-confronto-riferimenti.md`**, tradotte nei token
> di `REDESIGN/03-direzione-finale.md` (fonte #1) e `02-modalita.md` v3 §C
> (VARIANCE 2–3, MOTION 1–2, DENSITY 7–9). Pattern sì, valori no; Mixpanel e
> PostHog ignorati (`riferimenti/00-affidabilita.md`). Nessun commit in questa
> fase (committa l'orchestratore); nessun deploy.
>
> **Inventario reale:** route lette da `apps/dashboard/src/App.tsx` (React +
> Vite + Tailwind, `apps/dashboard/package.json`). Stack verificato: React 18,
> Vite 6, Tailwind 3, react-router 6, TanStack Query; build package
> `@benthyo/dashboard`.
>
> **Non toccato (confini):** API/provider/hook/servizi (inclusa la logica di
> `useSlotReadiness`), route, permessi, copy esistente (salvo microcopy di
> stato dichiarate sotto), comportamento dei form. Nessun KPI/metriche
> inventate: solo campi già fetchati. Nessuna griglia calendario inventata in
> Slots (non esiste nel codice reale, `05` §1.2): il pattern Cal resta solo
> «semplicità da strumento».

## 0) Font — cosa trovato, cosa aggiunto

| Font | Stato prima | Azione 4B |
|---|---|---|
| Plus Jakarta Sans (testo) | Non presente in dashboard: Barlow/Barlow Condensed da Google Fonts in `index.html` | **Riusato lo stesso file della landing** `apps/landing/assets/fonts/plus-jakarta-sans-var.woff2` (variabile wght 400–700, subset latino, 21.132 B) copiato in `apps/dashboard/public/fonts/`; `@font-face` in `src/index.css` con lo stesso fallback metrico misurato in landing (`size-adjust` 110.37%, ascent/descent override). Licenza **SIL OFL 1.1** (tokotype/PlusJakartaSans, via Google Fonts — stessa fonte dichiarata in 4A/`03` §2.1). Preload in `index.html`; rimosso il link Google Fonts Barlow. |
| JetBrains Mono (numeri tecnici, solo dashboard) | Assente ovunque self-host nel repo (verificato: unico woff2 reale era il PJS landing; in dashboard `font-mono` ricadeva sullo stack Tailwind di sistema) | **Aggiunto** subset **latin** da Google Fonts (`css2?family=JetBrains+Mono`, OFL 1.1): Google serve un unico file variabile per i tre pesi richiesti (400/500/600 → file identici, hash uguale, asse `wght` 400–800 verificato con fontTools) → spedito **un solo file** `public/fonts/jetbrains-mono-var.woff2` (**31.432 B**, `@font-face` `font-weight: 400 800`). Nessuna nuova dipendenza npm. |

Scala applicata (`03` §2): body 500 in `index.css`; titoli `h1/h2/h3` e
`.font-display` in Plus Jakarta Sans 600 (niente più Barlow Condensed);
h1 pagina 22/600 dove `05`/`02` §F.3 lo prescrive (Login, Legal; il TopBar
dashboard era già 22px base). Mai Inter, mai Fraunces (grep §5).

## 0bis) Token applicati in questa fase (scope dichiarato)

Applicati **solo** i token necessari alle modifiche strutturali approvate:
coppie stato `03` §1.4 come variabili CSS (`--status-ok/warn/err` + `-bg`,
chiare su tinte e dark su `#05232B`, misurate 5.62/5.07/5.31 e 9.02/9.98/9.60)
esposte in Tailwind come `status-ok/warn/err` (+`-bg`); ring focus chiaro da
`deep` a `ink #08262E` (dark resta `data`, già misurato). **Non** eseguiti in
4B, perché fuori dall'elenco strutturale del brief 4B: migrazione globale
canvas `#FFFFFF`/`surfaceSoft`, scala raggi 8/14/20 e ombra unica (§D di
`02`) restano stato-default invariato (ground `#F1FBFF`, `--radius 10px`).
Dichiarato, non nascosto: è il residuo principale per una passata token
successiva.

---

## 1) Contratto per vista

Legenda stati: **sk** = skeleton esistente (`PageSkeleton`/`TableSkeleton` in
`LoadingSkeleton.tsx` o pulse custom), **err** = stato errore reale,
**vuoto** = empty state reale, **perm** = permessi. «Nessun delta» = vista già
allineata al pattern in `05`, non toccata oltre ai token/font globali di §0bis.

| Vista (route → file) | Azione primaria | Pattern (`05`) | Stati reali | Delta strutturale 4B |
|---|---|---|---|---|
| Layout/Sidebar/TopBar (`DashboardLayout`, `Sidebar`, `TopBar`) | Navigare tra le sezioni (NavLink); cambio tema nel TopBar | §3.3 Linear (densità, focus visibile) | sk: `PageSkeleton` in `ProtectedRoute`/Suspense; perm: redirect a `/login` se non autenticato | Focus ring 2px inset su NavLink ed external link (`ring-ring`: ink su chiaro, data su dark) — prima assenti. Struttura/nav invariata; righe 36px = divergenza dichiarata `02` §C.2. |
| `/` Today (`pages/Today.tsx`) | Scegliere la data del roster (input date) | §3.4 Stripe gerarchia KPI + `02` §C.4 DataTile | sk: card pulse custom; err: banda testo (ora coppia err); vuoto: blocco custom «No trips scheduled»; perm: ProtectedRoute | Orario partenza e conteggi (booked/checked-in) in JetBrains Mono tabulare a destra della riga meta; overbooked da `text-signal` (FAIL 2.57 su chiaro) a coppia err misurata (testo e barra capienza); banner errore su coppia err; **vuoto ora con azione** «Publish a departure» → `/slots` (microcopy di stato, unico handler: navigazione alla vista che già pubblica). StatusPill dei trip ripinta dalle coppie §0bis. |
| `overview` (`Dashboard.tsx`) | Consultare KPI/chart e attività recente (nessuna mutazione in vista) | §3.4 Stripe KPI/chart + Linear densità | sk: `TableSkeleton`; err: EmptyState+Retry per pannello (KPI/chart/activity); vuoto: EmptyState per pannello | **`KpiCard` = DataTile**: cifra e trend in JetBrains Mono tabulare; trend negativo da `text-signal` (FAIL) a `text-status-err` (6.54 su canvas / 9.60 dark su raised), positivo invariato `primary` (deep/data). Nessun grafico nuovo, sparkline invariata. |
| `sites` (`Sites.tsx`) | **Add site** (dialog di ricerca catalogo); secondaria «Suggest a site»; riga: briefing/embed/rimuovi | §3.5 Stripe tabelle (numeri a destra) | sk: `TableSkeleton`; err: EmptyState+Retry; vuoto tabella: EmptyState+«Add site»; ricerca dialog: stati loading/error/no-match testuali; vista mobile: lista stacked con gli stessi campi | Sort intestazioni operabile da tastiera (via `DataTable`, §2); colonne Max Depth e Sightings marcate `numeric` → mono tabulare a destra (già `align:"right"`). Anteprime: nessuna foto sito in questa vista (tabella/lista testuale) — §C.6 non applicabile qui, nessun dato simulato. |
| `customers` (`Customers.tsx`) | Cercare (form search), paginare; riga: «View» → dettaglio | §3.5 Stripe tabelle | sk: `TableSkeleton`; err: EmptyState+Retry; vuoto: EmptyState (+«Clear search» se ricerca attiva) | **Nessun sort inventato**: la tabella reale è server-paginata senza intestazioni ordinabili — aggiungere sort cambierebbe logica/API (vietato). Solo allineamento: colonna Total Dives a destra in mono tabulare. |
| `customers/:id` (`CustomerDetail.tsx`) | Leggere profilo/dive log; azioni pannello esistenti invariate | §3.6 Stripe pannello dettaglio | sk: `PageSkeleton`; err: EmptyState+Retry; vuoto: EmptyState di sezione | **Nessun delta strutturale**: già allineata (h1 pagina è il TopBar 22px; badge «success» ripinti centralmente dalle coppie stato, nessun cambio di copy/logica). |
| `messages` (`Messages.tsx`) | Aprire un thread e rispondere (composer esistente) | §3.6 Linear lista/dettaglio | sk: `PageSkeleton` pagina, «Loading…» nel pannello thread; err: EmptyState+Retry (lista); vuoto: EmptyState lista/thread | **Nessun delta** strutturale (già allineata, `05` §3.6): solo font/token globali. |
| `analytics` (`Analytics.tsx`) | Cambiare metrica attiva (MetricStrip: Sightings/Sites) | §3.4 Linear densità + Stripe gerarchia; Mixpanel/PostHog: nessun valore importato (vista reale recharts) | sk: `PageSkeleton`; err: EmptyState+Retry (multi-refetch esistente); vuoto: EmptyState per chart (nessuna azione in vista: i dati nascono dai log diver) | Valori strip statistiche e `MetricStrip` in mono tabulare (DataTile); tabella retention: mesi 0–3 a destra in mono tabulare. Grafici heatmap/pie/bar invariati, nessun widget nuovo. |
| `species` (`Species.tsx`) | Cercare, paginare; riga: «View» → dettaglio | §3.5 Stripe tabelle | sk: `TableSkeleton`; err: EmptyState+Retry; vuoto: EmptyState (+«Clear search» se attiva) | Sort tastiera via `DataTable` (§2); Sightings e Sites (`numeric`, già a destra) in mono tabulare. |
| `species/:id` (`SpeciesDetail.tsx`) | Leggere scheda specie (foto/crediti esistenti invariati) | §3.6 Stripe pannello dettaglio | sk: `PageSkeleton`; err: EmptyState+Retry o not-found; vuoto: EmptyState di sezione | **Nessun delta**: foto reali e crediti invariati, meta già sotto; solo font globale. |
| `corrections` (`Corrections.tsx`) | Accept / Reject sulla card proposta | §3.5 Stripe code operative + badge di stato | sk: `TableSkeleton`; perm/error: EmptyState «Enable taxonomy_expert…» (stesso ramo `error`); vuoto: EmptyState «Queue empty» (nessuna azione possibile in vista) | **Nessun delta**: è una lista card, non una tabella — nessun header ordinabile da inventare; nessun badge di stato presente nel codice reale (le pill storiche citate in `05` non esistono qui). Allineata per costruzione. |
| `site-suggestions` (`pages/SiteSuggestions.tsx`) | Approve / Reject (con nota) sulla card | §3.5 come corrections | sk: `TableSkeleton`; perm/error: EmptyState gate `taxonomy_expert`; vuoto: «Queue empty» senza azione (nessun passo disponibile) | **Nessun delta** strutturale. Coordinate già in `font-mono`: ora risolvono a JetBrains Mono reale (config mono, §0). |
| `listing-claims` (`ListingClaims.tsx`) | Grant access / Reject sulla card claim | §3.5 come corrections | sk: `TableSkeleton`; perm/error: EmptyState gate `taxonomy_expert`; vuoto: «Queue empty» senza azione | **Nessun delta** strutturale. Contatti già `font-mono` → ora JetBrains Mono reale. |
| `rental-gear` (`RentalGear.tsx`) | **Add gear** (form in vista); riga: Check in se checked-out | §3.5 Stripe tabelle/liste | sk: `TableSkeleton`; err: EmptyState+Retry; vuoto: EmptyState «No rental gear» (l'azione Add è nel form sopra, già visibile) | Flag overdue/checked-out da `text-signal` (FAIL su chiaro) a `text-status-err` (testo misurato, parola sempre presente, mai solo colore). Nessun sort: lista card senza header. |
| `slots` (`pages/bookings/SlotsPage.tsx`) | **New departure** → form Publish; riga: Check divers (dialog readiness), Waitlist, Album, Copy, Pause/Activate | §3.7 Cal solo-pattern (strumento una-colonna, **nessuna griglia calendario reale**) + Stripe stati | sk: `PageSkeleton`; err: EmptyState+Retry; vuoto lista: EmptyState; dialog readiness: «Loading…»/«No divers booked yet.»; perm: ProtectedRoute | **Nuovo `ReadinessBanner`** (§3 sotto) in testa al dialog readiness + badge livello per-diver; riga slot (booked/capienza/prezzo) in mono tabulare; **vuoto lista ora con azione** «New departure» (`setShowForm(true)`, handler già in vista). Badge esistenti invariati in copy; `Badge warning` ripinto centralmente (ora warn misurata). |
| `packages` (`Packages.tsx`) | Creare package/voucher (form in vista); riga: Copy codice | §3.5 Stripe tabelle/liste | sk: `PageSkeleton`; err: EmptyState+Retry; vuoto: EmptyState (form di creazione già sopra) | **Nessun delta** di struttura: badge claimed/unclaimed ora su coppie ok/warn misurate via rimappa centrale `Badge` (prima `warning` = signal FAIL). Codice voucher già `<code>` → mono reale via config. |
| `marketplace` (`Marketplace.tsx`) | **New listing** (form in vista); riga: Activate/Deactivate | §3.6 Stripe pannelli + regola card `03` §4 | sk: `TableSkeleton`; err: EmptyState+Retry; vuoto: EmptyState (form già sopra); errore creazione inline esistente | Prezzo in riga lista in mono tabulare. Nessuna foto/card da rimappare: la vista reale è form + righe testuali (nessun layout nuovo, nessun testo sopra foto perché non ci sono anteprime foto). |
| `settings` (`Settings.tsx`) | Salvare profilo/team/abbonamento (form esistenti, comportamento invariato) | §3.7 Stripe form (errori inline mai bloccanti) | sk: `PageSkeleton`; err: EmptyState+Retry; vuoto: EmptyState di sezione/team | **Nessun delta** strutturale in 4B: la lista azioni dichiarava solo bordi/focus §C.1; il focus globale migliora col ring ink/data (§0bis) senza toccare campi o validazioni. Resta il residuo token bordi (`--input` rule decorativa) dichiarato in §0bis. |
| `/login` (`Login.tsx`) | Sign in / Create account (submit esistente) | §3.7 Stripe form | err: `role="alert"` inline esistente; ok: `role="status"` esistente | h1 pagina 34px → **22/600 tracking −0.44px** (scala `03` §2.2, `02` §F.3). Copy, mode e submit invariati. |
| `/embed/:slug/book` (`EmbedBooking.tsx`) | «Book a dive» (CTA esistente) | §3.7 Stripe form sulla superficie widget | loading/error: shell testuali esistenti (`text-signal` residuo, §4) | **Nessun delta** oltre font globale: fondo/superficie widget invariati per contratto (vive in pagine terze). |
| `/embed/site/:slug`, `…/generate`, `…/prep` (`EmbedSite.tsx`, 3 export) | Usare card/generatore/prep esistenti (azioni invariate) | §3.7 come sopra | sk: `LoadingShell`; err: `ErrorShell` («Site not found.» / «Prep card not found.») | **Nessun delta** oltre font globale (`font-display` ora PJS). Nessun dato nuovo. |
| `/embed/briefing/:slug` (`EmbedBriefing.tsx`) | Aprire il briefing (CTA esistente) | §3.7 come sopra | loading/error: shell testuali esistenti | **Nessun delta** oltre font globale. |
| `/privacy`, `/terms`, `/account-deletion` (`Legal.tsx`) | Leggere il testo legale | §3.7 Airbnb `legal-band` | nessun fetch (contenuto statico fallthrough) | Solo h1: text-4xl/5xl → **22/600 tracking −0.44px**. Testi legali invariati. |
| `*` | redirect a `/` | — | — | **Nessun delta** (invariato). |

## 2) Interventi trasversali implementati

1. **`DataTable` sort da tastiera** (`components/shared/DataTable.tsx`; usata
   da `sites` e `species`, le uniche tabelle con sort reale nel codice):
   `<button type="button">` semantico dentro ogni `th` ordinabile (unico
   tab-stop dell'header; Enter/Space = click nativo, ciclo asc→desc→none già
   esistente e invariato), `aria-sort` resta sul `th`, nome accessibile =
   testo dell'etichetta, icone `aria-hidden`. Focus: ring 2px inset con
   `--ring` (ink 15.82 su canvas chiaro; data 10.27 su raised dark — entrambi
   ≥3:1 misurati in `02` §0). Header non ordinabili: nessun button/tab-stop.
   Rimossa l'`onClick` sul `th` (era solo-mouse). Nuova opzione colonna
   `numeric` → cella `font-mono tabular-nums`; impostata solo sulle colonne
   già numeriche/a destra (sites: depth/sightings; species: sightings/sites).
2. **Badge di stato = un solo sistema** (`ui/badge.tsx` + `StatusPill.tsx`):
   `success/warning/destructive` e toni `success/warning/error` rimappati
   sulle coppie `03` §1.4 (ok 5.62 · attenzione 5.07 · bloccante 5.31 su
   chiaro; testi su darkRaised 9.02/9.98/9.60). Sparisce il vecchio
   `warning` in signal (FAIL come testo su chiaro) e l'`error` pieno signal.
   Nomi variante/toni invariati → zero cambi ai call-site. Parola (+dot in
   StatusPill, icona in ReadinessBanner) sempre presente: mai solo-colore.
   `info/neutral` invariati (testo muted/body già PASS).
3. **`KpiCard` = DataTile** (`components/dashboard/KpiCard.tsx`, usata da
   `overview`; `MetricStrip` in analytics allineata allo stesso modo): cifra
   30px e trend in JetBrains Mono tabulare, trend− in `status-err`, trend+
   invariato. Nessun nuovo componente, sparkline/animazioni invariate.
4. **Empty state con azione** dove esiste un passo successivo già disponibile
   nella stessa vista: Slots («New departure») e Today («Publish a
   departure» → `/slots`). Tutti gli altri vuoti senza azione sono code
   moderazione, sotto-sezioni dettaglio o pannelli chart senza dati: nessun
   passo azionabile in vista, quindi «nessun dato» è corretto (`02` §C.2).
   Skeleton: il sistema esistente (`PageSkeleton`/`TableSkeleton`/pulse Today)
   copre già tutte le viste dati — nessun nuovo skeleton aggiunto.
5. **Numeri in mono nelle tabelle manuali reali** (nessuna logica toccata):
   Customers/Total Dives, Analytics retention mesi + strip statistiche,
   Marketplace prezzo, Slots riga capienza/prezzo, Today orari/conteggi.
   Le code moderazione (card senza header) non hanno ricevuto sort inventati.

## 3) ReadinessBanner (unico componente nuovo)

`apps/dashboard/src/components/shared/ReadinessBanner.tsx` —
`readinessLevel(diver)` deriva il livello **solo dagli esiti già calcolati**
da `useSlotReadiness` (`cert_ok`, `nitrox_required`+`nitrox_ok`,
`insurance_ok`, `medical_ok` → `blocking`; `rusty` → `attention`; altrimenti
`ok`), come da `02` §C.3. `ReadinessBanner`: `<section role="region"
aria-label="Readiness summary">` in testa al dialog readiness di SlotsPage,
livello slot = peggiore del roster con conteggi per livello in JetBrains Mono
tabulare (`Ready/Attention/Blocked <n>`). `ReadinessLevelBadge`: parola-livello
per-diver (Ready / Needs attention / Blocked) con icona, aggiunta alle righe
esistenti senza cambiare i badge di dettaglio già presenti. Coppie `03` §1.4,
icona+parola sempre. **Display-only**: nessun hook mutato, nessuna modifica a
prenotazioni/stati; loading/vuoto restano quelli della query esistente
(«Loading…» / «No divers booked yet.»). Microcopy nuove, sole parole di
stato: «All divers ready», «Some divers need attention», «Some divers are
blocked», «Ready», «Needs attention», «Blocked». Dati assenti dichiarati
invece che simulati: nessuno — tutti i campi sono in `SlotReadiness` reale.

## 4) Saltato / residui dichiarati

- **Migrazione token globale §D** (canvas bianco, `surfaceSoft`, raggi
  8/14/20, ombra unica): fuori dall'elenco strutturale 4B; ground resta
  `#F1FBFF`. Da fare in passata token separata (tocca embed e poster QR).
- **`text-signal` residui (16 occorrenze)**: testi errore inline non-badge
  (Toast, onboarding, ricerche Sites/SiteSuggestions, alert Login, shell
  embed) ancora in signal come testo su chiaro = FAIL 2.57. Non sono stati
  di badge entità: la coppia `status-err` è ora disponibile per una pulizia
  dedicata; non l'ho fatta per non allargare 4B a copy/colori fuori scope.
- **Sort nelle tabelle manuali** (Customers server-paginata, Analytics
  retention, code card): non esiste logica di sort da rendere accessibile;
  inventarla cambierebbe API/comportamento (vietato dal brief). Solo
  allineamento mono/a-destra.
- **Anteprime foto §C.6**: nessuna vista dashboard reale mostra anteprime
  foto sito/centro (Sites è tabella/lista testuale; SpeciesDetail ha foto
  reali già conformi). Nessun satellitare/stock introdotto.
- **`KpiCard` cliccabile da tastiera**: il `div onClick` preesistente non è
  stato convertito (cambio di comportamento fuori scope); il focus tastiera
  è stato risolto su DataTable e NavLink, che sono i delta di `05`.
- **QrPoster** (`components/shared/QrPoster.tsx`): nomi font aggiornati a
  PJS nel documento di stampa standalone (che però non carica `@font-face`:
  ricade su system-ui, come già avveniva con Barlow). Resta un fallback
  dichiarato, non verificato su stampa.

## 5) Verifica eseguita (e non eseguita)

Eseguito in `apps/dashboard` (package manager pnpm, script esistenti in
`package.json`):

- `pnpm build` (= `tsc && vite build`) → **OK** (3036 moduli; font copiati in
  `dist/fonts/`: PJS 21.132 B + JetBrains Mono var 31.432 B). Nota: i file in
  `dist/` sono artefatto di build locale, non parte del diff sorgente.
- `pnpm typecheck` (`tsc --noEmit`) → **OK**.
- `pnpm lint` (eslint `--max-warnings 0`) → **OK**.
- Grep valori vietati su `src/` + `index.html` + `tailwind.config.js`:
  `Fraunces` 0 · `#ff385c` 0 · `Barlow` 0 · font `Inter` 0 (occorrenze
  «Inter» residue solo dentro parole `interface/Interval`, non font) ·
  viola di skill (`#5E6AD2/#517BDF/#201757`) 0.
- Diff limitato a `apps/dashboard/**` + questo file; nessun nuovo file fuori
  da `components/shared/ReadinessBanner.tsx` e `public/fonts/*`. Nessun
  file riformattato per intero (diff: 21 file, +153/−77).

**NON verificato (dichiarato):** nessun screenshot/browser (da brief):
aspetto reale di font/mono, contrasto misurato su render chiaro/dark, prova
tastiera Tab/Enter su header tabella e NavLink, i tre casi ReadinessBanner
(tutti ok / solo `rusty` / un `*_ok` falso) con dati reali, larghezze
390/768/1280 e reduced-motion. I contrasti citati sono quelli ricalcolati in
`03`/`02` §0 sulle coppie token, non misure su pixel renderizzato.
