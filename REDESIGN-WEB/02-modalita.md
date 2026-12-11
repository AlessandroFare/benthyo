# 02 — Modalità web: Landing e Dashboard

> Fase 2 web del redesign Benthyo (branch `redesign-airbnb`). Documento di
> derivazione: definisce le due modalità web dal sistema di marca esistente.
> Nessuna implementazione, nessun codice, nessun token nuovo inventato.
>
> **Sostituzione dichiarata:** `REDESIGN/03-direzione-finale.md` **non esiste**
> su questo branch (verificato: cartella `REDESIGN/` contiene solo
> `riferimenti/`). In sua vece, fonte di marca = i token reali del repo:
> `apps/mobile/lib/core/theme/app_theme.dart` (app),
> `apps/dashboard/src/index.css` + `apps/dashboard/tailwind.config.js` +
> `apps/dashboard/index.html` (dashboard),
> `apps/landing/assets/styles.css` + `apps/landing/index.html` +
> `apps/landing/build.mjs` (landing). Anche `docs/improvements/design/DIRECTION.md`
> **non è presente** su questo branch (nessun `DIRECTION.md` nel repo;
> nessuna occorrenza in `apps/mobile/docs/`): non è stato usato.
>
> **Gerarchia vincolante:** (1) token/font/tono reali del repo →
> (2) vincoli di prodotto (WCAG AA ricalcolato 4.5:1 testo / 3.0:1 non-testo,
> SEO e performance invariate, dati reali) → (3) pattern di riferimento
> (Airbnb docs, Stripe/Linear/Cal solo pattern, per
> `REDESIGN-WEB/riferimenti/00-affidabilita.md`) → (4) skill installate solo
> come pattern, mai per i numeri. Mixpanel/PostHog/Apple: da ignorare.
> I colori/font dei documenti Airbnb (`#ff385c`, Cereal VF) **non** si
> copiano: prevalgono i token Benthyo sotto inventariati.
>
> Convenzioni di questo documento: **DECISIONE** = valore non ancora nel
> sistema, serve approvazione umana prima delle fasi di implementazione;
> i contrasti sono ricalcolati in questa sessione (formula WCAG 2.x,
> stessa di `apps/landing/contrast.mjs`) e marcati FAIL/PASS solo dove il
> calcolo è stato eseguito.

---

## A) Inventario token reali

### A.1 Colori

| Ruolo | App (`app_theme.dart`) | Dashboard (`index.css`, HSL→hex da commento) | Landing (`styles.css`) | Divergenze |
|---|---|---|---|---|
| Ground chiaro | `ground #F1FBFF` | `--background #F1FBFF` | — (sito dark; banda chiara `.section-surface` hardcodata `#F1FBFF`) | Landing non ha ground chiaro come default |
| Ground scuro | `darkGround #00161D` | `.dark --background #00161D` | `--ground #00161D` | Nessuna: identici |
| Raised / sheet | chiaro `#FFFFFF`; scuro `darkRaised #05232B` | `--card #FFFFFF` / `.dark #05232B` | `--raised/--sheet #05232B` (solo dark) | Identici per tema |
| Inset / water | chiaro `water #E6F8FF`; scuro `darkWater #112E36` | `--water/--secondary #E6F8FF` / dark `#112E36` | `--inset/--water #112E36` (solo dark) | Landing senza water chiaro come token |
| Ink (testo primario) | `#08262E` / dark `#EAF6F7` | `#08262E` / dark `#EAF6F7` | dark `#EAF6F7`; banda chiara `#08262E` hardcodata | Identici per tema |
| Ink2 (testo secondario) | `#42646A` / dark `#A9C7CA` | light `189 23% 34%` «readable ink2» / dark `185 16% 55%` (=ink3 dark) | dark `#A9C7CA`; banda chiara `#42646A` hardcodata | Dashboard dark usa il valore ink3 come muted; hex chiaro allineato |
| Ink3 (testo terziario) | chiaro `#6A8B90`; scuro `#7B9C9F`; tema sunlight `#527378` | dark muted = `#7B9C9F`; chiaro non separato da ink2 | dark `#7B9C9F`; caption su chiaro `#52737A` hardcodata | **Tre valori chiari diversi** (app `#6A8B90`, sunlight `#527378`, landing `#52737A`). Vedi contrasti: `#6A8B90` su `#F1FBFF` = **3.50:1 FAIL** testo normale |
| Rule (divisori decorativi) | chiaro `#D7EAF0`; scuro `#16414C` | `--border/--rule/#D7EAF0` / dark `#16414C` | `--rule-dark #16414C` (dark) | Identici; ma 1.18:1 (chiaro) e 1.67:1 (dark): **FAIL 3:1 non-testo** se unico segnale di confine |
| Interactive border (campi/controlli) | `fieldRuleOn`: chiaro = rule; dark = `#3E7280` (letterale app) | `--input` = `--border` in entrambi i temi | Bordi btn-quiet/form = `--rule-dark` | **Critica:** dark app `#3E7280` = 3.46:1 su ground, 3.06:1 su raised (PASS ≥3); chiaro app/dashboard = rule 1.18:1 (FAIL). Landing dark = 1.67:1 (FAIL) |
| Signal (unica azione) | `signal #FF7A55`, `onSignal #10202A` | `--signal #FF7A55`, fg `#10202A` | `--signal #FF7A55`, `--on-signal #10202A`; hover `#FF8F70` (solo landing) | Identici. Pair testo `#10202A/#FF7A55` = **6.47:1 PASS**; bianco su signal = 2.57:1 FAIL (mai testo bianco su coral) |
| Deep / data teal | `deep #0E7C86` (ruolo primario chiaro); dark scheme `deep #146B7D`, `data #67E0D2` | `--primary` chiaro `#0E7C86`, dark `#67E0D2` (=data) | `link/data #67E0D2` (dark); `#0E7C86` solo banda chiara hardcodata | Scambio di ruolo per tema già nel sistema app: chiaro=deep, scuro=data. Nessun nuovo teal |
| Contour | chiaro `#9FC3C7`; scuro `#2A7F95` | `--contour` chiaro≈`#9FC3C7`, dark≈`#2A7F95` | assente come token testo (solo SVG hero `#4d7e77` decorativo) | `#9FC3C7` su ground chiaro = 1.80:1: solo decorativo/grafico grande |
| Stato ok | `ok #0A6B47` su `okBg #DCF3E8` | **assente** | **assente** (`.tag.ok` usa data) | Pair app = **5.62:1 PASS** |
| Stato warn | `warn #8A5A00` su `warnBg #FCEBD3` | **assente** (warning = signal) | **assente** | Pair app = **5.07:1 PASS** |
| Stato err | `err #B3261E` su `errBg #FBE2DF` | `--destructive` chiaro `13 100% 55%`, dark = signal | **assente** | Pair app = **5.31:1 PASS** |
| Varianti stato su dark (app) | `okOn #6FD3A8`, `warnOn #F2C36B` (letterali tema) | assenti | assenti | Da derivare per dashboard dark, non inventare |
| Sun / amber | `#F2B632` | assente | assente | Solo app: non importare in web senza DECISIONE |
| Lavanda / cave | `#8E5BD0` (`markerCave`, solo marker grotte) | assente | assente | Solo app, uso riservato: non importare |
| Scala profondità | `depthScale` 6 stop `#A8E6DD→#0B3F52` + gradiente oceano | assente | `.sounding .ruler` 6 stop hardcodati diversi (`#EEF4F3→#0D2B33`) | Due scale simili ma non identiche: landing usa la propria, già in produzione |

Contrasti ricalcolati chiave per le modalità (stessa formula di
`apps/landing/contrast.mjs`, che già elenca 16 pair attese):

- Chiaro su `#F1FBFF`: ink 15.06 PASS · ink2 6.12 PASS · deep 4.71 PASS (testo
  piccolo, margine stretto) · **ink3 `#6A8B90` 3.50 FAIL** (solo testo grande
  ≥24px/18.66px bold) · signal come testo 2.45 FAIL · rule 1.18 FAIL non-testo.
- Chiaro su bianco: ink2 ≈6 PASS · deep 4.95 PASS · ink3 3.68 FAIL testo normale.
- Scuro su `#00161D`: ink 16.80 · ink2 10.34 · ink3 6.27 · data 11.63 — tutti PASS.
- Scuro su raised `#05232B`: ink3 5.54 PASS · data 10.27 PASS · darkRule 1.48 FAIL non-testo.
- Signal come **testo** su chiaro/bianco = 2.45–2.57 **FAIL** a qualsiasi
  dimensione di testo piccolo; signal è ammesso come riempimento con testo
  `onSignal` (6.47 PASS) o come indicatore non-testo ≥3:1 da verificare per superficie.

### A.2 Tipografia

| Ruolo | App | Dashboard | Landing | Divergenze |
|---|---|---|---|---|
| Display | Barlow Condensed 600 (Google Fonts) | Barlow Condensed 500;600 (h1–h3, `.font-display`, weight 600, ls -0.02em) | Barlow Condensed 500;600;700 (`--display`) | Stessa famiglia ovunque; pesi caricati diversi per superficie |
| Body/UI | Barlow 400–700 | Barlow 400;500;600;700 (`--sans`, fallback Segoe UI/system) | Barlow 400;500;600 (`--body`) | Stessa famiglia |
| Mono | **JetBrains Mono** (`monoFont`, numeri/profile) | **Non caricato**: body con `tnum`/`lnum`, utility `.tabular` | **Non caricato**: `tabular-nums` solo su conteggi sparsi | Mono esiste solo in app. Sul web oggi: numeri tabulari in Barlow, non mono |
| Serif editoriale | **Assente** | **Assente**: chiave Tailwind `serif` = `["Barlow Condensed","Barlow","sans-serif"]` (nome ingannevole, non è un serif); il commento di `KpiCard.tsx` dice «serif figure» ma la classe è `font-display` (Barlow Condensed) | **Assente**: nessun serif in `styles.css`/`index.html` | **BLOCCO:** nessun serif già presente in nessuna superficie; Fraunces non è nel sistema |
| Scala tipi | Token espliciti: displayLarge 38/0.92, headline 30 e 20, bodyLarge 17/1.4, bodyMedium 15/1.45, bodySmall 13/1.4, labelMedium 11 ls 0.9 | Nessuna scala a token: valori ad-hoc (`text-[11px]`, `text-[13px]`, figure KPI 30px, `.label-chart` 11px uppercase ls 0.1em) | Clamp propri: hero 38–64, h2 32–48, lede 20/18, body 16/1.55, eyebrow 12 ls 0.14em uppercase | Scale diverse per superficie: la landing ha già la sua scala editoriale in Barlow Condensed |

### A.3 Raggi, spacing, motion, focus, breakpoint

| Token | App | Dashboard | Landing |
|---|---|---|---|
| Raggi | sm10 md14 lg18 xl26; list16 data20 hero28; field15 cta16 chip17 sheet30 full999 | `--radius 10px`; sm/default/md 10, lg14, xl18, 2xl26, full | control14 (=md app), card18 (=lg), sheet26 (=xl); hardcode sparsi 8/10/12; frame telefono 42 (device, non UI) |
| Spacing | 4/8/16/24/32/48, tap minimo 48 | Scala Tailwind di default (nessun token custom); sidebar 72px / 236px da `xl` | `--pad 24px`, `--page 1120px`; sezioni 88px (64px mobile), gap hero 48px |
| Durate/curve | 150/250/400ms, stagger 50ms; easeOutCubic/Quart/Back | fade-in 200ms; righe tabella 220ms + stagger 25ms (framer-motion); sparkline KPI 900ms; pulse pill 2.4s infinito; `chart-rule` 520ms | bottoni 140ms; reveal/rise 700ms `cubic-bezier(0.22,1,0.36,1)`, stagger hero 60ms/progressivo; gallery 320ms |
| Reduced motion | (non verificato in questa fase) | `@media (prefers-reduced-motion: reduce)` azzera animazioni/transizioni (`index.css`) | `@media reduce`: transizioni/animazioni annullate, reveal forzato visibile; JS `home.js` esce subito se reduce |
| Focus visibile | Bordo campo focused = ink 1.5px (mobile) | Button: `focus-visible:ring-1 ring-offset-2` con `--ring` (deep chiaro 4.71:1 su ground PASS ≥3; data dark 11.63 PASS). NavLink sidebar: nessuno stile focus esplicito | `:focus-visible { outline: 2px solid signal; offset 3px }` — su dark da ricalcolare (atteso PASS), su chiaro signal=2.45 FAIL non-testo |
| Breakpoint reali | n/a (mobile) | Tailwind sm640/md768/xl1280 in uso; drawer mobile <sm; label sidebar da xl | 980 / 860 (stop sticky panels) / 760 (nav) / 700 (tabella→card) / 520; isobaths da 900 |

### A.4 Componenti esistenti omonimi (verifica per §C)

- `DataTile`: **assente** in dashboard e in app. Equivalenti: `KpiCard`
  (`apps/dashboard/src/components/dashboard/KpiCard.tsx`); `AppStat`/`AppCard`
  (`apps/mobile/lib/core/widgets/ui_kit.dart`).
- `ReadinessBanner`: **assente** in entrambe. Equivalenti dashboard:
  tipo `SlotReadiness` + hook `useSlotReadiness`
  (`apps/dashboard/src/hooks/useSlots.ts`), uso in dialog
  (`apps/dashboard/src/pages/bookings/SlotsPage.tsx`); in app solo la copy di
  warning readiness (`booking_create_screen.dart`).
- Badge di stato: dashboard ha **due** sistemi sovrapposti —
  `StatusPill` (`components/shared/StatusPill.tsx`, toni
  success/warning/error/info/neutral con dot pulsante) e `Badge`
  (`components/ui/badge.tsx`, varianti default/secondary/destructive/outline/
  success/warning). App: `AppBadge` (ui_kit). Landing: `.tag` (ok=wreck/data).
- Esistono già in dashboard: `DataTable` (`components/shared/DataTable.tsx`:
  allineamento colonne `align:"right"` supportato, `aria-sort` presente,
  header cliccabile per sort **senza button/tabindex** — vedi §E),
  `EmptyState` (`components/shared/EmptyState.tsx`: icona/titolo/descrizione/
  azione opzionale), `Sidebar` compatta (72px icone, 236px con label da xl,
  drawer <sm), `Button` con variante `signal` (testo `signal-foreground`,
  corretto) e `outline`.

### A.5 Dati/foto reali già in landing (base per §B)

- `assets/reef.jpg` (1920×1440) con credito esistente in pagina
  («Photo: Amanda Meyer, U.S. Fish and Wildlife Service · public domain»),
  banda `.depth-band` con scrim gradiente esistente
  `rgba(4,22,28,0.35) → 0.55 → 0.94`.
- Screenshot prodotto reali: `shot-hero/map/booking/species/dive/trip/feed/
  chart/quicklog/offline/site.jpg`, `dashboard.jpg`, `site-ustica.jpg`,
  `og.jpg` — tutti presenti in `apps/landing/assets/`.
- Specie: foto reali con licenza/attribuzione in
  `assets/explore/species.json` (riga: url idx5, fonte/attribuzione/licenza
  idx11–13; **4780/7335** record con foto). Rendering esistente con credito
  obbligatorio e placeholder «No photo yet» quando manca.
- Dive site e centri: dataset `sites.json` (43.163 righe) e `operators.json`
  (7.893) **senza campo foto** (13 colonne: coordinate/nome/slug/paese/tipo…).
  Foto-first per siti/centri **non è derivabile dai dati attuali**.
- Numeri reali: `assets/explore/meta.json` (snapshot `2026-12-04`:
  sites 36.690 dive_site + 6.473 wreck_registry = 43.163 totali, operators
  7.893, species 7.335), iniettati in build (`build.mjs`) nei segnaposto
  `{{sites}}/{{wrecks}}/{{records}}/{{centres}}/{{species}}`. Regola già nel
  codice: «Hand-write a new number never».
- Strato demo esistente: blocco «Sample» in `styles.css` (recensioni/gallery
  di esempio, ogni blocco taggato "Sample" in pagina).

---

## B) Modalità LANDING — VARIANCE 7–8 · MOTION 4–6 · DENSITY 2–4

Principio: una sola superficie dark-water (`#00161D`, decisione già presa in
`styles.css`: «The whole site is dark water»), ritmo per **valore** non per
hue (`raised #05232B`, inset `#112E36`), una banda chiara esistente
(`.section-surface #F1FBFF`) come contrappunto operatore, coral `#FF7A55`
solo azione. Pattern Airbnb ammessi solo come struttura (marketplace
foto-first, gerarchia card→dettaglio, una CTA dominante per sezione);
palette/font Airbnb rifiutati (gerarchia §intestazione).

### B.1 Tipografia e serif

- **Interim (token esistenti, nessuna decisione):** titoli/hero in
  **Barlow Condensed** (`--display`, clamp attuali 38–64px hero, 32–48px h2),
  corpo in Barlow 16px/1.55, eyebrow 12px uppercase ls 0.14em in `data`
  `#67E0D2` su dark (11.63:1 PASS) o `deep #0E7C86` su banda chiara
  (4.71:1 PASS, margine stretto: mai sotto i 12px bold esistenti).
- **Serif editoriale — BLOCCO/DECISIONE:** il brief chiede un serif per
  titoli/hero «Fraunces se già nel sistema, altrimenti il serif già
  presente». **Nessuno dei due casi si verifica**: nessun serif esiste in
  app/dashboard/landing (§A.2). Aggiungere un serif è quindi un token nuovo:
  **DECISIONE** umana su famiglia (Fraunces è solo il candidato nominato nel
  brief, non un vincolo), pesi, optical sizing, licenza, caricamento
  (impatto performance §E), e fallback metrici. Fino a quella decisione la
  modalità procede con Barlow Condensed; in nessun documento successivo il
  serif va dichiarato «già nel sistema».

### B.2 Foto, ritmo di sezione, contenuto reale

- Densità 2–4 = respiro: sezioni 88px desktop / 64px mobile (esistenti),
  `--page 1120px`, `pad 24px`. Il ritmo alterna: hero dark con telefono →
  proof-band `raised` a densità maggiore (numeri reali da meta.json) →
  banda chiara operatore → motivi sticky product → **banda foto full-bleed
  reef esistente** → pannelli «closer look» → FAQ ruled → banda chiara
  centri → download dark. Non appiattire a un unico template ripetuto.
- Foto ammesse, in ordine di preferenza: (1) `reef.jpg` e altre foto già in
  `assets/` con credito in pagina; (2) foto specie da `species.json` con
  URL presente **e** credit/licenza mostrati (pattern esistente
  `explore.js`); (3) screenshot prodotto `shot-*.jpg`/`dashboard.jpg`
  dichiarati come tali (caption esistente «Demo data…» per la dashboard);
  (4) imagery mappe Esri già usata in explore.
- **Divieto dati inventati:** niente testimonial, loghi partner, rating o
  numeri scritti a mano. Segnaposto espliciti obbligatori dove il dato
  manca, es. `[FOTO SITO — assente nel dataset: sites.json non ha campo
  foto]`, `[TESTIMONIAL — nessun dato reale: non pubblicare]`. Lo strato
  demo esistente resta ammesso **solo** con tag «Sample» visibile (pattern
  già in produzione). Numeri solo via `{{token}}` da `meta.json` rigenerato
  a build; lo snapshot attuale è del 2026-12-04 (rigenerare prima del rilascio).
- Siti/centri senza foto (§A.5): card testuali/ruled come oggi (`.rec`,
  `.cc-card`), non stock photo. Eventuale campo foto futuro = DECISIONE+dato ETL.

### B.3 Azione primaria, scrim, motion

- **Una azione primaria per sezione/viewport:** btn-signal (min-height 48px,
  raggio control 14px, testo `onSignal` 6.47:1 PASS). La hero attuale ha
  anche btn-quiet (outline `rule-dark`, secondario) e link testuale explore
  in `data`: ammessi perché gerarchicamente subordinati; mai un secondo
  riempimento coral nella stessa sezione. La dock sticky ripete la stessa
  azione (consentita, è la stessa CTA).
- **Scrim su foto ≥4.5:1 sotto il testo:** vale lo scrim esistente della
  banda reef (fondo `rgba(4,22,28,0.94)`). Regola: testo su foto solo nella
  zona scura e solo dopo misura sul pixel renderizzato (compositing foto+
  scrim) ≥4.5:1 per testo piccolo, ≥3:1 solo per display ≥24px; la fascia
  alta (0.35) resta senza testo. Credito foto sempre in ink2/ink3 dark
  (10.34/6.27 su ground PASS; su foto scrimata verificare in §E).
- **Motion (4–6), solo valori esistenti:** reveal una-tantum su
  IntersectionObserver (opacity + translateY 20px, 700ms,
  `cubic-bezier(0.22,1,0.36,1)`); ascesa hero con stagger 60ms a scalare;
  pannelli sticky che si sovrappongono allo scroll (il movimento è lo
  scroll, nessun autoplay); parallasse telefono/contorni solo >860px
  (esistente in `home.js`); hover gallery scale 320ms. Divieto: animazioni
  che nascondono contenuto senza JS (principio già in `styles.css`:
  «Everything is visible without JS»), loop decorativi, video autoplay nuovi.
- **Reduced motion:** `@media (prefers-reduced-motion: reduce)` esistente
  (transizioni/animazioni annullate, contenuti visibili, scroll auto):
  mantenere invariato in ogni sezione nuova.
- **Breakpoint di verifica 390 / 768 / 1280** (larghezze di controllo, non
  nuovi breakpoint): a 390 layout a colonna singola (regole ≤520 già
  esistenti, telefono mai più largo della colonna); a 768 pannelli sticky
  già statici (≤860) ma nav-link ancora visibili (si nascondono ≤760):
  zona di transizione da controllare esplicitamente; a 1280 contenuto
  cappato a `--page 1120px` con margini che assorbono il resto.

### B.4 Cosa NON fare (landing)

Niente: serif dichiarato ma non approvato; signal come colore testo su
chiaro; data `#67E0D2` come testo su banda chiara (1.59:1 FAIL); bordi
`rule-dark` come unico confine di controlli interattivi (1.67:1 FAIL —
usare §D); testimonial/loghi/numeri inventati; stock photo per siti/centri;
testo sulla parte alta non scrimata delle foto; nuove durate/curve fuori
dai valori esistenti; secondo ground chiaro oltre la banda operatore esistente.

---

## C) Modalità DASHBOARD — VARIANCE 2–3 · MOTION 1–2 · DENSITY 7–9

Principio: strumento da scrivania nautica («hydrographic chart desk»,
commento già in `index.css`): ground chiaro `#F1FBFF`/carta bianca di
default, dark `.dark` esistente (`#00161D`/`#05232B`) come tema alternativo
a parità di token. Scansione e allineamento prima di tutto; il coral è
l'una azione, non decorazione. Pattern ammessi (Linear/Cal, solo pattern):
densità controllata, bordi sottili, semplicità da strumento — resi con i
token Benthyo, mai con i loro valori (00-affidabilita.md).

### C.1 Numeri, titoli, bordi

- **Numeri in mono tabulare:** oggi il web ha solo Barlow con feature
  `tnum`/`lnum` (body) + utility `.tabular` (§A.2). La famiglia mono del
  sistema è **JetBrains Mono, già in app** (`monoFont`): caricarla in
  dashboard è derivazione dal sistema, non invenzione — ma resta
  **DECISIONE** (caricamento font aggiuntivo, §E perf) finché non approvata.
  Interim ammesso: Barlow `tabular-nums` (già usato in KPI/tabelle).
  In entrambi i casi: colonne numeriche **allineate a destra**
  (`DataTable align:"right"` già supportato), cifre mai in Barlow Condensed.
- **Serif solo titoli di pagina — stesso BLOCCO di §B.1:** nessun serif
  esiste; la chiave Tailwind `serif` punta a Barlow Condensed e va letta
  come alias «display», non come serif. Interim: Barlow Condensed
  (`.font-display`) **solo** per h1 di pagina; figure KPI e numeri passano
  al mono/tabulare (oggi `KpiCard` usa `font-display` 30px per la cifra: da
  ricondurre al mono in fase di implementazione, è una divergenza nota, non
  un token nuovo). Qualsiasi serif futuro = stessa DECISIONE di §B.1.
- **Bordi visibili:** regola derivata dai token §A.1 — divisori decorativi
  `rule` (chiaro `#D7EAF0`, dark `#16414C`) solo per separare righe dove la
  struttura tabellare già comunica il confine; **bordi interattivi**
  (input, bottoni outline, card cliccabili) con garanzia ≥3:1:
  chiaro = **ink2 `#42646A`** (6.12:1 su ground, PASS) oppure deep `#0E7C86`
  (4.71:1, PASS) — scelta tra i due = DECISIONE di fase, entrambi esistenti;
  dark = **`#3E7280`** (letterale già in app `fieldRuleOn`, 3.46/3.06:1 PASS).
  Nessun nuovo colore bordo. Focus: `--ring` esistente (deep/data) con
  `focus-visible:ring-1` già su Button; estendere lo stesso pattern a
  NavLink sidebar e header tabella (oggi senza stile focus esplicito).

### C.2 Tabelle, stati, empty state, navigazione

- **Tabelle:** `DataTable` esistente come base (sort, filtro, `aria-sort`,
  empty state iniettato). Densità 7–9: righe compatte, header in
  `.label-chart` (11px uppercase), numeri a destra e tabulari, stati a
  badge (sotto). Verifica obbligatoria: header ordinabili sono `<th>`
  cliccabili senza controllo tastiera (§E) — l'accessibilità del sort va
  risolta in fase, non nascosta.
- **Badge di stato (un solo sistema per entità):** `StatusPill` per stati
  entità (parola + dot + tono; mai solo colore), `Badge` solo per label
  neutre. **Rimappa obbligatoria derivata dall'app:** il tono `warning`
  attuale (testo signal su tint signal, 11px) è **FAIL** (signal su bianco
  2.57:1): sostituire la coppia warning con warn app (testo `#8A5A00` su
  `#FCEBD3`, 5.07:1 PASS; dark `#F2C36B` su superficie dark da ricalcolare);
  `error` con fill signal + testo onSignal è PASS (6.47) e resta; `success`
  (testo deep su tint primary/10 su carta) è al limite: deep/bianco solido
  4.95 PASS, il tint chiaro lo abbassa — **misura sul render** in §E prima
  di dichiararlo PASS. Nessun tono nuovo oltre success/warning/error/info/neutral esistenti.
- **Componenti omonimi richiesti:** `DataTile` e `ReadinessBanner`
  **non esistono** (§A.4). La modalità usa: `KpiCard` come tile dati
  (label-chart + cifra mono/tabulare + trend tabulare già presente;
  sparkline: movimento 900ms da ridurre/annullare per MOTION 1–2 e
  reduced-motion), readiness slot via hook+dialog esistenti
  (`useSlotReadiness`/`SlotsPage`) come unico pattern banner/dialog —
  nessun nuovo componente «Banner» inventato senza DECISIONE.
- **Empty state con azione:** `EmptyState` esistente (icona hairline, titolo
  display, testo 13px muted, Button opzionale). Regola modalità: quando
  esiste un'azione successiva l'empty state la espone sempre (label+handler);
  il fallback testuale di `DataTable` («No data») è ammesso solo in contesti
  non azionabili. Muted chiaro su carta: verificare ≥4.5 (ink2=6.12 PASS;
  il muted dark `#7B9C9F` su raised = 5.54 PASS).
- **Nav laterale compatta:** mantenere `Sidebar` esistente (72px icone <xl,
  236px con label ≥xl, drawer 288px <sm, gruppi Operations/Catalog/
  Compliance). Nessun restyling di struttura in questa modalità; punti di
  attenzione solo focus tastiera (§C.1) e target: righe nav h-9 (36px),
  bottoni `sm` h-8 (32px) — sopra il minimo WCAG 2.2 (24px) ma sotto il
  tap-target 48px dell'app: registrare come divergenza accettata per
  strumento desktop, non come regressione (DECISIONE solo se il prodotto
  richiede target 44px+ anche in dashboard).
- **Raggi dashboard:** restano quelli Tailwind esistenti (controlli 10px,
  card 14/18, sheet 26). I raggi app field15/cta16 **non** si importano:
  divergenza registrata in §D, serve DECISIONE esplicita per allinearli.
- **Motion (1–2):** solo transizioni di stato 200ms esistenti (fade-in,
  hover, drawer), righe tabella senza replay a ogni refetch (già gestito in
  `DataTable`: niente animazione se i dati non cambiano riferimento).
  Vietati: stagger decorativi lunghi, pulse infiniti fuori da `StatusPill`
  (il pulse 2.4s esistente resta solo sui dot di stato live e si spegne con
  reduced-motion già attivo in `index.css`).

### C.3 Cosa NON fare (dashboard)

Niente: serif dichiarato ma inesistente; cifre in Barlow Condensed come
fonte «editoriale»; signal come testo su chiaro (warning attuale da
rimappare, §C.2); bordi `rule`/`--input` attuali come unico confine di
input/bottoni; stati comunicati solo dal colore; empty state senza azione
quando l'azione esiste; nuovi componenti DataTile/ReadinessBanner con nomi
app prima di una DECISIONE; motion oltre le durate esistenti.

---

## D) Mappa token condivisi e divergenze per modalità

Principio: **identici** = stesso valore esiste già nelle tre superfici
(per tema). **Divergenti** = valore proposto derivato solo da token
esistenti in §A (mai da skill/Airbnb) oppure marcato DECISIONE.

| Token | Stato | Landing (proposta) | Dashboard (proposta) |
|---|---|---|---|
| Ground chiaro `#F1FBFF` / scuro `#00161D` | Identici app/dashboard; landing dark-first | Default dark; chiaro solo banda operatore esistente | Chiaro default, dark `.dark` esistente |
| Raised `#FFFFFF`/`#05232B`, inset `#112E36` | Identici | Come esistenti | Come esistenti |
| Ink `#08262E`/`#EAF6F7`, ink2 `#42646A`/`#A9C7CA` | Identici (HSL dashboard = stessi hex da commento) | Invariati | Invariati |
| Ink3 chiaro | **Diverge**: `#6A8B90` app / `#527378` sunlight / `#52737A` landing | Testo piccolo su chiaro: usare ink2 (6.12 PASS); ink3 solo ≥24px o decorativo | Idem: ink3 chiaro mai <4.5 (3.50 FAIL); dark `#7B9C9F` resta utilizzabile (6.27/5.54 PASS) |
| Rule `#D7EAF0`/`#16414C` | Identici (decorativi) | Solo divisori | Solo divisori di tabella/struttura |
| Interactive border | **Diverge e fallisce su chiaro** (§A.1) | Dark: `#3E7280` (da `fieldRuleOn` app, PASS) sui controlli della banda dark | Chiaro: ink2 `#42646A` o deep `#0E7C86` **[DECISIONE tra i due, entrambi esistenti]**; dark: `#3E7280` |
| Signal `#FF7A55` + onSignal `#10202A` | Identici ovunque | Solo riempimento azione (6.47 PASS); mai testo su chiaro | Solo riempimento azione/stato error; mai testo warning |
| Deep `#0E7C86` / data `#67E0D2` | Identici come sistema per-tema | Data su dark; deep solo banda chiara | Primary chiaro/dark come già in `index.css` |
| Status ok/warn/err (pair app) | **Solo app** | Non applicabili (eventuali `.tag`: verificare pair prima dell'uso) | Rimappa warning/success pill §C.2 usando pair app + varianti dark app |
| Font display/body | Identici (Barlow Condensed/Barlow) | Invariati | Invariati, display solo h1 pagina |
| Mono numeri | **Solo app** (JetBrains Mono) | Non necessario (conteggi già `tabular-nums`); nessun caricamento nuovo | **DECISIONE**: caricare JetBrains Mono (già famiglia di sistema) oppure restare Barlow `tnum` esistente; in entrambi i casi numeri a destra |
| Serif titoli | **Assente ovunque** | **DECISIONE** (famiglia/pesi/licenza/perf); interim Barlow Condensed | Stessa DECISIONE; interim Barlow Condensed solo h1 |
| Raggi nucleo 10/14/18/26 (+full) | Condivisi (nomi diversi) | control14/card18/sheet26 esistenti | 10/14/18/26 esistenti; field15/cta16 app **non** importati senza DECISIONE |
| Spacing 4/8/16/24/32/48 | App esplicito; landing `--pad24/--page1120`; dashboard Tailwind default | Valori esistenti (88/64 sezioni) | Scala esistente; nessuna nuova spaziatura |
| Motion | Durate diverse per superficie (app 150/250/400; landing 140/700; dashboard 200/220) | Solo 140/320/700 esistenti + reduced-motion esistente | Solo 200/220 esistenti + pulse pill; sparkline 900ms da ricondurre |
| Focus ring | Landing outline signal 2px; dashboard ring `--ring` | Signal su dark: ricalcolare in §E (su chiaro sarebbe FAIL) | `--ring` deep/data: PASS calcolato |

**Blocchi/decisioni aperte (sintesi per le fasi successive):**
1. Serif editoriale: assente dal sistema — DECISIONE famiglia/caricamento o
   rinuncia esplicita a favore di Barlow Condensed (impatto §B.1, §C.1).
2. Mono web: JetBrains Mono esiste solo in app — DECISIONE caricamento in
   dashboard (o conferma Barlow tabulare come stato permanente).
3. Interactive border chiaro: il token attuale (`rule`) fallisce 3:1 in
   app/dashboard — scelta ink2 vs deep in dashboard e `#3E7280` in landing dark (§D).
4. Warning pill dashboard: coppia attuale FAIL — rimappa con pair app (§C.2).
5. Foto siti/centri: assenti dal dataset — segnaposto espliciti finché
   l'ETL non fornisce URL+licenze (§A.5, §B.2).
6. `DataTile`/`ReadinessBanner`: non esistono — usare equivalenti citati
   (§A.4, §C.2) o DECISIONE di creazione.
7. Header tabella ordinabile senza controllo tastiera (`DataTable`): da
   risolvere/verificare in §E, non è un token ma un vincolo di prodotto.

---

## E) Vincoli di verifica per le fasi successive

Checklist bloccante minima per fase di implementazione (ogni voce va
provata con misura/screenshot, non dichiarata):

### Entrambe le modalità
- [ ] Contrast ricalcolati su render reale (inclusi tint traslucidi:
      pill/badge, scrim foto, hover) ≥4.5 testo / ≥3.0 non-testo e focus; la
      tabella pair di `apps/landing/contrast.mjs` va estesa, non copiata a memoria.
- [ ] Nessun token nuovo oltre §D senza DECISIONE registrata; nessun valore
      da skill/Airbnb (niente Inter, niente `#ff385c`, niente raggi/durate importati).
- [ ] Reduced-motion provato (contenuto visibile, animazioni ferme) in entrambe.
- [ ] Focus tastiera visibile su ogni interattivo (bottoni, link nav,
      header tabella, controlli form) con indicatore ≥3:1 sulla superficie adiacente.
- [ ] Larghezze 390 / 768 / 1280 catturate e ispezionate a prescindere dai
      breakpoint esistenti; nessun overflow orizzontale, nessun testo tagliato.

### Landing
- [ ] SEO invariata: title/description/canonical/OG/Twitter/JSON-LD
      presenti come oggi; sitemap generata da `build.mjs` coerente coi file
      spediti; nessun `{{placeholder}}` non sostituito nel dist.
- [ ] Numeri solo da `meta.json` rigenerato (snapshot 2026-12-04 da rifare
      prima del rilascio); zero testimonial/loghi/rating inventati; blocco
      demo solo con tag «Sample» visibile.
- [ ] Foto: dimensioni `width/height` e `loading="lazy"` sotto fold come
      oggi; crediti/licenze foto specie e reef visibili; testo su foto solo
      sopra scrim con misura ≥4.5 (o ≥3 solo display grande); segnaposto
      foto sito/centro espliciti finché il dato non esiste.
- [ ] Performance invariata: famiglie font caricate = Barlow + Barlow
      Condensed (2) finché la DECISIONE serif non fissa budget/pesi;
      nessuna libreria animazione nuova; pagina leggibile senza JS.
- [ ] A 768px: transizione nav/pannelli verificata visivamente (zona 760–860 incoerente, §A.3).

### Dashboard
- [ ] Tabelle: colonne numeriche a destra + tabulari/mono (§C.1); sort
      operabile da tastiera (oggi header cliccabile senza button: FAIL da
      correggere o documentare); stati mai solo-colore (parola+dot).
- [ ] Pill warning rimappata e misurata ≥4.5 sul render; success misurata
      sul tint reale; error resta fill signal/testo onSignal (6.47).
- [ ] Empty state con azione ovunque esista un passo successivo; focus
      visibile su sidebar, bottoni, input (ring `--ring`), dialog readiness.
- [ ] Nessuna regressione dark `.dark`: pair ink3/muted e bordo `#3E7280`
      misurati su `#00161D`/`#05232B`.
- [ ] Performance: eventuale JetBrains Mono solo con DECISIONE (§D) e
      caricamento in subset/`display=swap` come gli altri font; nessun dato
      demo spacciato per reale nelle schermate (label «Live data» esistente
      solo se il dato è live).
