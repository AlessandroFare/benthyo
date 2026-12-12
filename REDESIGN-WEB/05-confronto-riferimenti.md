# 05 — Confronto riferimenti web: landing e dashboard vs pattern approvati

> Fase di confronto del redesign web (branch `redesign-airbnb`). **Solo
> struttura**: nessun codice, nessun valore nuovo introdotto qui. Questo
> documento mappa ogni sezione della landing e ogni vista della dashboard
> (inventario dal codice reale, §1) sul pattern di riferimento più vicino,
> dichiara il delta rispetto allo stato attuale e propone solo modifiche
> strutturali. I token target sono quelli già approvati in
> `REDESIGN/03-direzione-finale.md` e `REDESIGN-WEB/02-modalita.md` v3;
> dove una proposta richiederebbe un token non ancora definito è scritto
> esplicitamente «richiede token: X».
>
> **Gerarchia applicata:** (1) token/direzione approvati (`03` + `02` v3) →
> (2) WCAG AA / SEO / performance / dati reali → (3) pattern dei documenti
> Airbnb (`REDESIGN/riferimenti/airbnb-design-analysis.md`,
> `airbnb-design-system.md` — solo pattern/struttura, numeri non fidati) →
> (4) pattern delle skill web secondo `REDESIGN-WEB/riferimenti/00-affidabilita.md`
> (Stripe/Linear/Cal: solo pattern; Mixpanel/PostHog/Apple: da ignorare come
> valori). Accento = corallo Benthyo (`#FF7A55`), mai Rausch copiato; mai
> Airbnb Cereal.
>
> **Pattern «apple» in questo documento** significa soltanto il pattern
> generico (hero fotografico, una azione primaria, ritmo generoso) già
> descritto in `00-affidabilita.md` web §Apple come «chiarezza generica già
> coperta dai documenti Airbnb»: **non** è la skill `apple-ui-skills`, i cui
> valori restano da ignorare.

---

## 0) Nota font — scelta allineata nei doc di direzione (verifica in questa passata)

Nei due doc di direzione la scelta è già **Plus Jakarta Sans** (decisione
utente), non Inter; le occorrenze residue di «Inter» sono solo il richiamo
storico al sostituto dichiarato dai doc Airbnb. Fatti riverificati su fonte
primaria in questa passata (webfetch su raw.githubusercontent.com e
fonts.googleapis.com; websearch non disponibile, HTTP 402):

| Fatto | Esito | Fonte |
|---|---|---|
| Licenza | **SIL OFL 1.1** | `OFL.txt` in github.com/tokotype/PlusJakartaSans (clausola 2: bundle/embed consentiti → self-host legittimo) |
| Pesi | statici e rango **200–800** (inclusi 400/500/600/700) | Google Fonts CSS `css2?family=Plus+Jakarta+Sans:ital,wght@0,200..800` servito in questa passata; FONTLOG v2.4 «Variable fonts support (wght)» |
| `tnum` (tabular figures) | **SÌ a sorgente**: tag feature `tnum` e glifi `.tf` | `sources/PlusJakartaSans.glyphs` (tag `tnum` presente nel sorgente, verificato in questa passata); FONTLOG v2.600 (12 Nov 2021) «Adding Tabular Figures (.tf)» |
| Self-host | **fattibile** sotto OFL (subset latino dai sorgenti Google Fonts) | come sopra |

Resta, come già scritto in `03` §2.1 e `02` §E, la verifica sul **file
self-hostato spedito**: se il subset non esponesse `tnum`, vale il piano B
già approvato (numeri landing proporzionali senza colonne allineate;
numeri tabulari tecnici in dashboard in JetBrains Mono). Nessuna modifica
testuale ulteriore è stata necessaria nei due doc: il fix era già presente
nel working tree (non committato) e i fatti sopra lo confermano.

---

## 1) Inventario dal codice reale

### 1.1 Landing (`apps/landing/`)

Fonte: `index.html` (sezioni reali alle righe citate), `partials/`,
`build.mjs` (lista file copiati, righe 19–21), `scripts/pages.mjs`
(pagine generate).

- **Home** (`index.html`): `nav` (partial) → hero `.hero-band`
  (`h1#hero-title`, `.hero-cta`, telefono/demo `#app-demo`) → `.proof-band`
  → `#why` `.section-surface` → `#reasons`
  `.section-salt.section-reasons` (pannelli numerati + telefono) →
  `#briefing` `.section-surface` (`.brief-card`) → `.depth-band` (foto reef)
  → `#closer` `.section-look` (3 pannelli screenshot) → sezione «What
  Benthyo is not» → `#faq` (`details/summary`) → `#for-centres`
  `.section-surface` (banda operatori, `dashboard.jpg`, caption demo) →
  download `.band-dark.download#get-the-app` → `footer` (partial) +
  `dock` sticky mobile (partials).
- **Pagine statiche copiate da `build.mjs`**: `explore.html`
  (+ `assets/explore.css|js`, `assets/catalog.js`, `assets/site.js`),
  `dive-sites.html`, `centres.html`, `species.html`, `support.html`,
  `privacy.html`, `terms.html`, `404.html`, `relief.html`.
- **Pagine generate da `scripts/pages.mjs`**: `/features`,
  `/features/{slug}`, `/updates`, `/compare`, `/dive-log-converter`,
  `/blog`, `/blog/{slug}`, `/write-with-us`, `/contact`, e le legali
  generate `/privacy`, `/terms` (con link ad `/account-deletion`).

### 1.2 Dashboard (`apps/dashboard/src/`)

Fonte: route reali in `App.tsx` (tutte le rotte sotto sono lette da quel
file); componenti esistenti verificati in `src/components/`
(`KpiCard`, `DataTable`, `EmptyState`, `StatusPill`, `Sidebar`,
`DashboardLayout`, `TopBar`, `MetricStrip`, `AnalyticsAreaChart`).

Route pubbliche: `/login`, `/privacy`, `/terms`, `/account-deletion`,
`/embed/:slug/book`, `/embed/site/:slug`, `/embed/site/:slug/generate`,
`/embed/site/:slug/prep`, `/embed/briefing/:slug`, `*` (redirect).
Route protette in `DashboardLayout`: index `/` (`Today.tsx`), `overview`
(`Dashboard.tsx`), `sites`, `customers`, `customers/:id`, `messages`,
`analytics`, `species`, `species/:id`, `corrections`, `site-suggestions`,
`listing-claims`, `rental-gear`, `slots` (`pages/bookings/SlotsPage.tsx`),
`packages`, `marketplace`, `settings`.

**Viste statistiche reali: esistono.** `analytics` usa recharts
(`useDashboardCharts`, `useDashboardKpis`, `useOperatorStats`,
`AnalyticsAreaChart`); `overview` e `/` espongono KPI/chart. Quindi la
condizione «Mixpanel/PostHog solo se esistono viste statistiche reali» è
soddisfatta sul piano dell'esistenza — ma per `00-affidabilita.md` web
quelle due skill restano **da ignorare come valori e senza pattern
specifico prendibile** («nessun pattern specifico Mixpanel descritto»;
PostHog «prendere: nulla»): le viste statistiche sono mappate su pattern
Stripe/Linear tradotti nei token Benthyo (scheda §3.4). Nessun pattern
Mixpanel/PostHog è importato.

**Nota onesta su Cal/slot:** in `SlotsPage.tsx` non esiste una griglia
calendario (nessun componente calendario a griglia; `Calendar` è
l'icona lucide usata per vuoti/stati). Il pattern Cal si applica quindi
alla **semplicità dello strumento** (form slot una-colonna senza
decorazioni, lista partenze con capienza/stati in mono), non a una vista
calendario da mappare 1:1.

---

## 2) Tabella riassuntiva

Delta = differenza strutturale/di gerarchia/di ritmo vs stato attuale,
**oltre** alla migrazione token globale di `02` §D (canvas `#FFFFFF`,
Plus Jakarta Sans, raggi 8/14/20/full, ombra unica solo flottanti, bordi/
focus misurati). «Nessun delta» = struttura già allineata al pattern.

| Pagina / vista (file reale) | Pattern scelto | Delta in una riga |
|---|---|---|
| Landing nav (`partials/nav.html`) | Airbnb `top-nav` / `nav-link` | Solo tipo (Plus Jakarta Sans 600) e focus; struttura sticky invariata |
| Landing hero (`index.html` `.hero-band`) | Airbnb `search-bar-pill`+`search-orb`; pattern apple (foto, una azione) | Aggiungere search pill Dove/Quando/Chi; h1 28/600; una sola CTA primaria |
| Landing proof-band (`.proof-band`) | — (banda dato esistente) | **Nessun delta** strutturale; solo famiglia font |
| Landing why (`#why`) | Airbnb bande editoriali su canvas, `display-lg` | h2 22/600; superficie `#F1FBFF`→`#FFFFFF` |
| Landing reasons (`#reasons`) | Airbnb listing-detail 2-col + rail sticky | h2 22/600; pannelli grandi raggio 20; sticky invariato |
| Landing briefing (`#briefing`) | Airbnb `amenity-row` (righe icona+label) | h2 22/600; `.brief-card` flat raggio 14/20 |
| Landing atmosphere (`.depth-band` reef) | Pattern apple fotografico + Airbnb «photography as depth» | **Nessun delta** (foto/scrim/credito invariati) |
| Landing closer (`#closer`) | Airbnb `experience-card` (pannelli con meta) | h2 22/600; pannelli invariati |
| Landing not + faq | Airbnb section-head sobrio; testo legale pulito | h2 22/600; `details/summary` invariato |
| Landing for-centres (`#for-centres`) | Airbnb `host-card`/`reservation-card` + Stripe «prova vicino alla CTA» | Superficie→bianco; bottone raggio 8; caption demo resta |
| Landing download (`#get-the-app`) | Airbnb `button-pill-rausch` (featured) + pattern apple (chiusura a una azione) | h2 22/600; pill featured ammessa |
| Landing footer/dock (partials) | Airbnb `footer-light`; barra sticky mobile da `reservation-card` | **Nessun delta** strutturale; solo famiglia font |
| `explore.html` (+catalog) | Airbnb `property-card` (4:3, meta sotto, no ombra) | Card: meta sotto foto; siti senza foto → satellitare; centri tipografici |
| `dive-sites.html` | Airbnb `property-card` | Come explore lato siti: satellitare con credito, meta sotto |
| `centres.html` | Airbnb card tipografica (nome+meta, niente foto inventata) | Card tipografiche 20/600 per centri senza foto |
| `species.html` | Airbnb `property-card` | Invariata salvo titoli; foto/crediti/meta-sotto già allineati |
| `support|privacy|terms|404|relief.html` | Airbnb `legal-band` | **Nessun delta** salvo h1 di template 28/600 |
| Pagine generate `pages.mjs` (features/blog/compare/converter/…) | Airbnb bande editoriali `display-lg` | Solo h1 template 28/600 e titoli sezione 22/600 |
| Dashboard layout/sidebar (`DashboardLayout`, `Sidebar`, `TopBar`) | Linear (densità, bordi sottili, focus visibile) | Struttura invariata; delta solo focus/token |
| `/` Today (`Today.tsx`) | Stripe gerarchia KPI + `02` §C.4 DataTile | `KpiCard` = tile dato: cifra mono, trend negativo in err misurato |
| `overview` (`Dashboard.tsx`) | Stripe KPI/chart; Linear densità | Tile §C.4; sparkline ricondotta con reduced-motion |
| `analytics` (`Analytics.tsx`) | Linear densità + Stripe gerarchia (Mixpanel/PostHog: nessun valore importato) | KPI row = DataTile; pannelli chart flat; nessun grafico nuovo |
| `sites` (`Sites.tsx`) | Stripe tabelle (numeri a destra, pannelli dettaglio) | Sort da tastiera §C.5; coordinate/prezzi mono a destra; anteprime §C.6 |
| `customers` (`Customers.tsx`) | Stripe tabelle | Sort tastiera; numeri mono a destra |
| `customers/:id` (`CustomerDetail.tsx`) | Stripe pannello dettaglio | h1 22/600; pannelli/azioni invariati |
| `messages` (`Messages.tsx`) | Linear densità lista/dettaglio | **Nessun delta** strutturale; solo bordi/focus/token |
| `species` (`Species.tsx`) | Stripe tabelle | Sort tastiera §C.5; foto specie con meta sotto |
| `species/:id` (`SpeciesDetail.tsx`) | Stripe pannello dettaglio | h1 22/600; foto/crediti invariati |
| `corrections` (`Corrections.tsx`) | Stripe badge di stato + empty con azione | Pill rimappate a coppie app §C.2 (warning incluso); sort tastiera |
| `site-suggestions`, `listing-claims` | Stripe badge di stato | Come corrections: sort + pill rimappate |
| `rental-gear`, `packages` | Stripe tabelle/liste | Sort §C.5; numeri mono; nessun cambio pattern |
| `slots` (`SlotsPage.tsx`) | Cal strumento una-colonna + Stripe stati | **Nuovo ReadinessBanner** 3 livelli (§C.3) nel dialog readiness |
| `marketplace` (`Marketplace.tsx`) | Stripe pannelli + regola card `03` §4 | Bordi interattivi visibili; meta sotto foto; ombra solo flottanti |
| `settings` (`Settings.tsx`) | Stripe form (errori inline mai bloccanti) | Bordi interattivi sempre visibili + focus §C.1; campi invariati |
| `/login` (`Login.tsx`) | Stripe form | h1 22/600; azione coral+onAccent raggio 8; focus §C.1 |
| `/embed/*` (booking/site/briefing/prep/generate) | Stripe form sulla superficie propria | Token migrati; fondo trasparente/host **invariato** |
| `/privacy|terms|account-deletion` (`Legal.tsx`) | Airbnb `legal-band` | Solo h1 22/600; testi invariati |
| `*` redirect | — | **Nessun delta** |

---

## 3) Schede per pagina/vista

Convenzione: **Pattern** cita la fonte precisa; **Delta** descrive
struttura/gerarchia/ritmo; **Proposta** è solo strutturale. I token citati
sono quelli approvati in `03`/`02`; un token è segnalato come nuovo solo
se non è già definito lì.

### 3.1 Landing — home (`apps/landing/index.html` + `partials/`)

**Nav** — Pattern: Airbnb `top-nav` + `product-tab-active` e ruolo
`nav-link` 16/600 (analysis, componenti `top-nav`/`nav-link`; system §4
«Top Nav»). Delta: oggi wordmark/link sono Barlow Condensed/Barlow;
struttura sticky dark già corretta. Proposta: sola sostituzione di
famiglia/peso nei ruoli nav (600) e focus per superficie (`02` §B.3);
nessun riordino degli elementi. Nessun token nuovo.

**Hero** — Pattern: Airbnb `search-bar-pill` (pill bianca `full`, 64px,
segmenti Where/When/Who divisi da hairline) terminata da `search-orb`
48px (analysis, componenti `search-bar-pill`, `search-field-segment`,
`search-orb`; system §4 «Search Bar»), più il pattern apple generico
(hero fotografico/dark-water, una azione primaria, ritmo generoso —
`00-affidabilita.md` web §Apple, solo pattern). Delta strutturale reale:
oggi l'hero ha h1 clamp 38–64px, CTA e telefono demo, **nessuna search**;
la gerarchia è «titolo grande + demo app». Proposta strutturale: h1
modesto 28/600 (`03` §2.2), **inserimento della search pill segmentata
Dove immergersi / Quando / Chi con orb 48** come elemento primario
dell'hero (`02` §B.1: controlli reali, hit ≥48, ordine di tab
label→valore→orb, icona orb `onAccent` mai bianca per misura 0.10);
telefono/demo e conteggi restano, una sola CTA primaria per sezione
(raggio 8, pill solo se featured). Collasso mobile a singola pill che
apre overlay (pattern doc Airbnb, responsive §5 analysis). Token: nessuno
nuovo (segmenti/orb già in `02` §B.1).

**Proof-band** — Pattern: nessuno da importare (banda dato Benthyo
esistente). Delta: **nessun delta** strutturale/di ritmo; cambia solo la
famiglia dei numeri (Plus Jakarta Sans tabulare, mai mono in landing).

**Why (`#why`)** — Pattern: bande editoriali Airbnb su canvas puro con
section-head `display-lg` 22/500 −0.44px (analysis §Layout/Overview;
system §3 Hierarchy). Delta: h2 oggi in Barlow Condensed; superficie
chiara `#F1FBFF`. Proposta: h2 22/600 −0.44px, banda su canvas `#FFFFFF`;
copy e ordine invariati. Nessun token nuovo.

**Reasons (`#reasons`)** — Pattern: Airbnb listing-detail a 2 colonne con
elemento sticky a lato (analysis §Layout: «2-column with photo/amenity
body left ~64% and sticky reservation card right ~32%»; system §4
«Detail Page Booking Panel» sticky). La nostra sezione ha già pannelli
numerati + telefono sticky: l'analogia strutturale è già presente. Delta:
solo h2 → 22/600 e raggi pannelli grandi →20 dove applicati (`02` §F.1).
Proposta: nessuna ristrutturazione; mantenere lo sticky esistente.
Nessun token nuovo.

**Briefing (`#briefing`, `.brief-card`)** — Pattern: Airbnb
`amenity-row` (righe icona+label, padding 12px, chiuse da hairline —
analysis componenti `amenity-row`; system §4 «Amenity Grid Card:
icon+label, border at row level»). Delta: card oggi con raggi landing
storici e possibile ombra. Proposta: righe informative sobrie, card flat
(mai ombra), raggio 14/20 secondo ruolo, h2 22/600, banda su canvas.
Nessun token nuovo.

**Atmosphere (`.depth-band`, reef)** — Pattern: apple-pattern fotografico
generico + Airbnb system §6 «Photography as depth: full-bleed photography
to create visual depth». Delta: **nessun delta** — foto, scrim e credito
già conformi alla regola (`03` §4: testo solo dove il pixel misura ≥4.5;
fascia alta senza testo).

**Closer showcase (`#closer`)** — Pattern: Airbnb `experience-card`
(analysis: card 4:5 con titolo sotto la foto) applicato ai pannelli
screenshot esistenti. Delta: solo h2 → 22/600. Proposta: pannelli
invariati; se in futuro avranno meta testuali, meta sotto lo screenshot,
mai sopra.

**Not + FAQ** — Pattern: section-head sobrio Airbnb; per la FAQ, il
testo legale/editoriale pulito della `legal-band` (analysis). Delta: solo
h2 → 22/600. FAQ `details/summary` nativo invariato (già operabile da
tastiera per natura del componente).

**For-centres (`#for-centres`)** — Pattern: Airbnb `host-card` (pannello
con identità, badge, stat e CTA secondaria — analysis `host-card`;
system §4 «Experience Host Card») per la struttura «pannello
prodotto+prova+azione», più Stripe solo-pattern «prova sociale vicina
alla CTA» (`00-affidabilita.md` web §Stripe) per la caption demo accanto
all'azione. Delta: superficie chiara `#F1FBFF` e bottone raggio storico.
Proposta: banda invariata nel ruolo (posizione, `dashboard.jpg`, caption
«Demo data» — **nessun dato inventato**), superficie → canvas bianco,
bottone primario raggio 8 coral+onAccent. Nessun token nuovo.

**Download (`#get-the-app`)** — Pattern: Airbnb `button-pill-rausch`
(CTA featured pill — analysis) tradotta in coral Benthyo + `onAccent`,
chiusa dal pattern apple «una azione finale». Delta: solo h2 → 22/600;
dark-water e note store invariati.

**Footer + Dock** — Pattern: Airbnb `footer-light` (colonne di link su
canvas, analysis) per il footer; barra sticky mobile sul modello della
`reservation-card` che «collapses to a sticky bottom bar on mobile»
(analysis §Responsive; system §4 «Reserve Sticky Card»). Delta:
**nessun delta** strutturale — dock già è la stessa CTA dell'hero in
barra sticky; footer invariato. Cambia solo la famiglia tipografica.

### 3.2 Landing — pagine catalogo e generate

**`explore.html`** — Pattern: Airbnb `property-card` (foto 4:3 raggio
`md` 14, meta 4–5 righe sotto, nessuna ombra — analysis `property-card`
+ Key Characteristics; system §4 «Listing Card»: «text sits directly
below», «Shadow: none»). Delta reale: le card attuali poggiano su foto/
fallback non uniformi. Proposta strutturale (già in `02` §F.2, qui
confermata come pattern): foto in cima 4:3 raggio 14, **meta sotto la
foto, mai testo sopra in card** (regola proprietario `03` §4, che prevale
sul badge flottante Airbnb `guest-favorite-badge`); siti senza foto →
miniatura satellitare da coordinate con credito imagery sempre visibile;
centri → card tipografica; specie: foto reali con credito, meta sotto.
Search/filtri esistenti invariati; se la pill §B.1 viene riusata su
fondo chiaro serve il bordo `outlineInteractive` (già token approvato in
`02` §B.1, non nuovo).

**`dive-sites.html`** — stesso pattern `property-card` lato siti:
satellitare con credito, meta sotto, titoli Plus Jakarta Sans;
lista/filtri invariati. **Delta**: solo applicazione della regola card.

**`centres.html`** — Pattern: card tipografica Airbnb-adattata (la
struttura nome+meta della `property-card` senza foto, come la griglia
testuale «Inspiration City Grid» del system §4: nome 16/600 + riga
secondaria muted). Delta: oggi i centri non hanno foto (dato reale del
dataset). Proposta: card tipografiche nome 20/600 + paese/coordinate in
sans tabulare; niente stock, niente placeholder generici (`03` §4
catena di fallback). Nessun token nuovo.

**`species.html`** — Pattern: `property-card`. Delta: **nessun delta**
salvo titoli in Plus Jakarta Sans (h1 28/600); foto specie, crediti e
meta-sotto già allineati alla regola.

**`support.html`, `privacy.html`, `terms.html`, `404.html`, `relief.html`**
— Pattern: Airbnb `legal-band` (testo muted sobrio su canvas, analysis).
Delta: **nessun delta** strutturale; eventuali h1 di template → 28/600.
`relief.html` resta com'è.

**Pagine generate (`scripts/pages.mjs`)** — Pattern: bande editoriali
Airbnb con section-head `display-lg`. Delta: solo gli h1 di template →
28/600 (ruolo display pagina, `03` §2.2) e i titoli di sezione/post →
22/600. Contenuti, struttura e palette invariati; nessun Fraunces (mai
entrato in codice, `02` §F.2).

### 3.3 Dashboard — telaio e navigazione

**Layout/Sidebar/TopBar** — Pattern: Linear solo-pattern (densità
controllata, bordi 1px, focus visibile, skeleton —
`00-affidabilita.md` web §Linear, «pattern traducibile in dashboard
centri»). Delta: la struttura (72px <xl, 236px ≥xl, drawer <sm) è già
quella giusta; mancano focus ring coerente sui NavLink e token v3.
Proposta: struttura **invariata**; delta solo focus (`02` §C.1: ink su
chiaro, `data` su dark) e token. Sulle «scorciatoie» Linear: **non è
stata trovata evidenza di scorciatoie da tastiera definite nel codice
letto in questa passata** — non le propongo come esistenti; se la Fase 4B
le introduce, è lavoro nuovo da confermare, non un delta di allineamento.
Le righe nav a 36px restano divergenza dichiarata in `02` §C.2 (sopra
WCAG 2.2 24px, strumento desktop).

### 3.4 Dashboard — KPI e statistiche

**`/` Today** — Pattern: Stripe solo-pattern (gerarchia chiara, una
azione/prova per sezione — `00-affidabilita.md` §Stripe) tradotta nel
`KpiCard` = DataTile di `02` §C.4. Delta: cifra oggi in sans/dashboard
tnum; trend negativo storicamente in signal (FAIL su chiaro). Proposta:
tile dato invariato nella forma (label-chart + cifra + trend + sub +
sparkline), cifra in JetBrains Mono, trend− in err misurato (6.54 su
canvas), trend+ in `deep` (4.95). Nessun token nuovo.

**`overview` (`Dashboard.tsx`)** — stesso pattern DataTile + densità
Linear per la scrivania KPI/chart. Delta: solo tile §C.4 e motion
sparkline ricondotta (si spegne con reduced-motion). Nessun nuovo grafico.

**`analytics` (`Analytics.tsx`)** — Vista statistica reale (recharts:
barre/torta/area, hook `useDashboardCharts/Kpis/OperatorStats`).
Pattern: Linear (densità pannelli) + Stripe (gerarchia KPI→grafico);
**Mixpanel/PostHog non forniscono pattern prendibile** per
`00-affidabilita.md` (template generico / «prendere: nulla») — pur
esistendo la vista, nessun loro valore o layout è importato. Delta
strutturale: le intestazioni chart usano già `.label-chart`; i pannelli
vanno resi flat con hairline decorativa, numeri KPI in mono a destra
come da §C.4. Proposta: nessuna modifica ai grafici né nuovi widget;
solo allineamento tile/pannelli ai token v3. Nessun token nuovo.

### 3.5 Dashboard — tabelle e code operative

Pattern comune (Stripe solo-pattern tradotto: tabelle leggibili, badge
di stato con parola+icona, numeri a destra, empty state con azione —
brief + `00-affidabilita.md` §Stripe «form con errore inline e mai
bloccanti» per il lato form; struttura operativa già in `02` §C.2/§C.5):

- **`sites`** — Delta: header tabella senza controllo tastiera,
  coordinate/prezzi non in mono a destra. Proposta: sort da tastiera
  §C.5 (`<button>` in `th`, `aria-sort`), numeri mono a destra,
  anteprime sito: foto reale → satellitare con credito → riga
  tipografica (§C.6), meta sotto foto dove presente.
- **`customers`** — Delta: come sopra (sort tastiera, mono a destra).
- **`species`** — Delta: sort tastiera; foto specie reali invariate con
  meta sotto in card/preview.
- **`corrections`, `site-suggestions`, `listing-claims`** — Delta: code
  di moderazione con pill storiche (warning in signal = FAIL su chiaro).
  Proposta: sort §C.5 + rimappa pill a un solo sistema per entità con
  coppie app misurate (§C.2: ok 5.62 / attenzione 5.07 / bloccante 5.31;
  stati mai solo-colore).
- **`rental-gear`, `packages`** — Delta: sort §C.5 e numeri mono;
  nessun cambio di pattern oltre la tabella esistente.

Componente `EmptyState` già esistente: la proposta è solo che esponga
sempre label+handler quando esiste un passo successivo (§C.2); «No data»
solo fuori da contesti azionabili.

### 3.6 Dashboard — dettagli, messaggi, marketplace

**`customers/:id`, `species/:id`** — Pattern: Stripe pannello dettaglio
(identità in testa, righe dato, azioni). Delta: solo h1 pagina →
Plus Jakarta Sans 22/600 (mai serif, `02` §C.1) e token/bordi. Struttura
dei pannelli e azioni invariate; foto/crediti specie invariati.

**`messages`** — Pattern: densità Linear lista/dettaglio. Delta:
**nessun delta strutturale** (`02` §F.3: «Struttura invariata»); solo
bordi interattivi visibili, focus §C.1, raggi.

**`marketplace`** — Pattern: Stripe pannelli + regola card foto-first di
`03` §4 (meta sotto, mai testo sopra). Delta: card/liste oggi senza
confine interattivo garantito. Proposta: `outlineInteractive` visibile
dove serve identificare il controllo, foto esistenti con meta sotto,
nessun nuovo layout, ombra solo su elementi flottanti. Nessun token nuovo.

### 3.7 Dashboard — slot/prenotazioni, form, embed, legali

**`slots` (`SlotsPage.tsx`)** — Pattern: Cal solo-pattern («semplicità
da strumento — una colonna, calendario/form senza decorazioni», tradotto
nei token Benthyo — `00-affidabilita.md` §Cal) per il form/lista slot;
Stripe per gli stati. **Delta strutturale principale della dashboard**:
oggi i badge readiness per-diver sono tutti `warning` e manca un
riassunto slot. Proposta (`02` §C.3, invariata): nuovo
**ReadinessBanner** display-only in testa al dialog readiness — livello
per-diver a 3 valori (bloccante/attenzione/ok dalle esiti backend già
esistenti `useSlotReadiness`), conteggi roster in mono, coppie app
misurate, icona+parola sempre. Form pubblicazione: bordi interattivi
§C.1. Nota: nessuna griglia calendario esiste nel codice (§1.2) — il
pattern Cal non inventa una vista calendario; capienza/liste restano
righe numeriche in mono a destra.

**`settings`** — Pattern: Stripe form (errori inline, mai bloccanti).
Delta: bordi oggi `rule` (FAIL non-testo). Proposta: bordi interattivi
sempre visibili + focus ring §C.1; campi e struttura invariati.

**`/login`** — Pattern: Stripe form. Delta: solo h1 → 22/600, azione
coral+onAccent raggio 8, bordi/focus §C.1.

**`/embed/:slug/book`, `/embed/site/:slug` (+`generate`, `prep`),
`/embed/briefing/:slug`** — Pattern: Stripe form sulla superficie del
widget. Delta: solo token azione/testo/bordi §C; **fondo trasparente e
superficie host invariati** (l'embed vive dentro pagine terze: nessuna
superficie nuova imposta). Nessun token nuovo.

**`/privacy`, `/terms`, `/account-deletion` (`Legal.tsx`)** — Pattern:
Airbnb `legal-band`. Delta: **solo h1 → 22/600**; testi legali invariati.

**`*`** — redirect: **nessun delta**.

---

## 4) Le 5 modifiche strutturali a più impatto (per Fasi 4A/4B)

Oltre alla migrazione token globale (`02` §D, prerequisito trasversale),
in ordine di impatto strutturale:

1. **Search pill nell'hero landing** (§3.1 Hero): è l'unico elemento
   strutturale nuovo in landing — segmenti reali da tastiera, orb 48,
   collasso mobile a overlay. Impatta gerarchia hero, focus e submit
   verso explore esistente (nessun endpoint inventato, `02` §B.1).
2. **Regola card unica foto-first** (explore, dive-sites, centres,
   species + anteprime dashboard): foto 4:3 raggio 14 con meta sotto,
   mai testo sopra; fallback satellitare (siti, con credito) e
   tipografico (centri). È la modifica che tocca più superfici reali.
3. **Tabelle dashboard operabili da tastiera + numeri mono a destra +
   pill di stato rimappate** (sites, customers, species, corrections,
   site-suggestions, listing-claims, rental-gear, packages): un solo
   intervento su `DataTable`/`StatusPill` allinea otto viste.
4. **ReadinessBanner in `slots`** (§3.7): unico componente nuovo della
   dashboard; trasforma badge monochrome in riassunto slot a 3 livelli
   display-only, senza toccare prenotazioni.
5. **DataTile = `KpiCard`** (Today, overview, analytics): cifra in
   JetBrains Mono, trend− in err misurato; allinea le tre viste
   statistiche senza aggiungere grafici.

Nessuna delle cinque richiede token colore nuovi rispetto a `03`/`02`;
l'unico «nuovo» è il componente ReadinessBanner (§C.3), già specificato.

---

## 5) Rischi e verifiche per Fasi 4A (landing) / 4B (dashboard)

Ripresi e resi espliciti per fase; la checklist bloccante resta `02` §E.

**Rischi WCAG su foto (4A, poi 4B dove ci sono anteprime):**
- Testo sopra foto solo in hero/dettaglio con scrim, e solo dove la
  misura sul pixel renderizzato è ≥4.5 (reef: scrim esistente
  `rgba(4,22,28,0.35)→0.55→0.94`, fascia alta senza testo) — mai nelle
  card, dove la meta sta sotto. Verificare con screenshot a 390/768/1280.
- Crediti foto sempre visibili: `reef.jpg`, specie in `species.json`,
  credito imagery satellitare; alt testuale sulle miniature satellitari.
- `width/height` + `loading="lazy"` sotto fold; nessun layout shift da
  immagini senza dimensioni.

**Rischi tastiera/focus (entrambe le fasi):**
- Search pill: segmenti = controlli veri (hit ≥48), ordine tab
  label→valore→orb, focus ring ink dentro la pill; collasso mobile
  provato a 390px.
- Sort tabella: `<button>` in `th` come unico tab-stop, Enter/Space
  cicla asc→desc→none, `aria-sort` annunciato, focus ≥3:1 su chiaro e
  dark (§C.5). Header non ordinabili senza tab-stop.
- Focus mai signal su chiaro (FAIL 0.11–0.12): chiaro = ink, landing
  dark = accentFill 7.21, dashboard dark = `data`. Icon button circolari
  con hit area ≥48 anche se il visivo è 32–40px; righe nav 36px =
  divergenza dichiarata (§C.2), da non peggiorare.
- Reduced-motion provato: press scale, reveal landing, stagger righe e
  sparkline KPI si spengono; contenuto visibile senza animazione.

**Breakpoint 390 / 768 / 1280 (entrambe):**
- 390: pill collassata, dock sticky senza sovrapporre contenuti,
  dashboard drawer (<sm) e tabelle senza overflow orizzontale.
- 768: zona critica 760–860 — transizione nav/pannelli landing e
  parallasse hero (>860 solo senza reduced-motion) da ispezionare.
- 1280: hero a due colonne, reasons sticky, dashboard sidebar 72px
  (<xl) vs 236px (≥xl). Nessun overflow in nessuna delle tre larghezze.

**Verifiche font in implementazione (già in `02` §E):** `tnum` sul file
Plus Jakarta Sans self-hostato spedito (se assente → piano B §0 di questo
doc); override metrici del fallback di sistema misurati sul file reale,
budget CLS; audit `font-family` usati (nessun Barlow/Barlow Condensed/
Fraunces nel render target; JetBrains Mono solo dashboard, solo dati
tecnici; mai in landing).

**Dati/SEO (4A):** numeri solo da `meta.json` rigenerato via token
`{{...}}` in `build.mjs`, demo solo con tag «Sample»; SEO invariata
(title/description/canonical/OG/Twitter/JSON-LD, sitemap da build).
**4B:** ReadinessBanner provato con i tre casi (tutti ok / solo `rusty` /
un `*_ok` falso) e verificato display-only; pill di stato ≥4.5 su render
chiaro e dark, mai solo-colore.
