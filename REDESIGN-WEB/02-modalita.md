# 02 — Modalità web: Landing e Dashboard (v3)

> Fase 2 web del redesign Benthyo (branch `redesign-airbnb`). **v3:**
> riscrive la v2 spostando il baricentro su Airbnb, come da correzione del
> proprietario ("stai più sul design di Airbnb… come font e altro che ti
> sembra diverso da D2 e D3"). Nessun codice, nessun commit in questa
> fase: solo documenti.
>
> **Fonte #1: `REDESIGN/03-direzione-finale.md`** (creata con questa v3).
> Dove Airbnb diverge da D2/D3, **vince Airbnb come pattern/valori di
> riferimento**, adattati al tema scuba e ai token Benthyo esistenti — mai
> copiando gli hex Airbnb alla lettera dove confliggono con marca o
> contrasti misurati (es. Rausch `#ff385c`: bianco sopra = 3.52, sotto
> 4.5 per testo normale, ricalcolato in §0).
>
> **Gerarchia vincolante:** (1) `03-direzione-finale.md` + decisioni utente
> §0 → (2) WCAG AA ricalcolato, SEO, performance, dati reali → (3) pattern
> dei doc Airbnb (`REDESIGN/riferimenti/airbnb-design-*.md`) →
> (4) skill installate solo come pattern, numeri mai fidati
> (`REDESIGN-WEB/riferimenti/00-affidabilita.md`,
> `REDESIGN/riferimenti/00-affidabilita.md`: Mixpanel/PostHog/Apple e le
> mobile Wise/Monzo/Spotify/Pinterest sono da ignorare o solo pattern
> generico già coperto altrove).
>
> Convenzioni: **DERIVATO** = valore calcolato in questa sessione da un
> token esistente, con misura in §0. Ogni contrasto è ricalcolato con
> formula WCAG 2.x dai valori hex proposti; le coppie sotto soglia sono
> dichiarate con il ruolo corretto. I valori §0 della v2
> (`#CE421D`, `#F3FAFA`, Fraunces) sono **superati** e non si riusano:
> v2 non è mai entrata in codice.

**Cosa cambia rispetto alla v2 (sintesi; dettaglio §B.0/§C.0 e §F):**
tipografia — Plus Jakarta Sans unica sans al posto di Fraunces+Barlow Condensed,
display modesti 28/22px; colore — canvas bianco puro e coral `#FF7A55`
di marca al posto di `#F3FAFA`/`#CE421D`; forme — raggi Airbnb
8/14/20/full e una sola ombra; foto — card con meta sotto la foto, mai
testo sopra; search pill landing nuova. Restano dark-water landing,
densità dashboard, mono solo dashboard, bordi ≥3:1, ReadinessBanner,
KpiCard=DataTile, sort da tastiera, fallback foto v2.

---

## 0) Misure v3 (ricalcolate in questa sessione)

Formula WCAG 2.x, luminanza relativa sRGB. Soglie: testo normale ≥4.5:1 ·
testo large (≥24px, o ≥18.66px bold) e non-testo ≥3.0:1.

### Testi e bordi su chiaro (canvas `#FFFFFF`, soft `#F7F7F7`)

| # | FG | BG | Ratio | Soglia | Esito | Ruolo assegnato in v3 |
|---|---|---|---|---|---|---|
| 0.1 | `#08262E` ink | `#FFFFFF` / `#F7F7F7` | **15.82 / 14.77** | 4.5 | PASS | Titoli e testo primario; focus ring chiaro (contro canvas) |
| 0.2 | `#42646A` body | `#FFFFFF` / `#F7F7F7` | **6.44 / 6.01** | 4.5 | PASS | Testo secondario corrente |
| 0.3 | `#527378` muted (token esistente: `ink3` sunlight di `app_theme.dart`) | `#FFFFFF` / `#F7F7F7` | **5.14 / 4.80** | 4.5 | PASS | Label secondarie, caption, placeholder |
| 0.4 | `#6A8B90` ink3 come testo | `#FFFFFF` / `#F7F7F7` | 3.68 / 3.43 | 4.5 | **FAIL testo normale** · PASS large/non-testo | **Solo** `outlineInteractive` chiaro (0.5); mai testo normale |
| 0.5 | `#6A8B90` come bordo | `#FFFFFF` / `#F7F7F7` | **3.68 / 3.43** | 3.0 non-testo | PASS | Bordo interattivo chiaro |
| 0.6 | `#DDDDDD` hairline (doc) | `#FFFFFF` | 1.36 | 3.0 | **FAIL** | Solo divisorio decorativo; mai confine interattivo |
| 0.7 | `#EBEBEB` hairline-soft (doc) | `#FFFFFF` | 1.19 | 3.0 | **FAIL** | Solo divisorio decorativo lungo |
| 0.8 | `#F7F7F7` surfaceSoft vs canvas | `#FFFFFF` | 1.07 | 3.0 | **FAIL confine** | Riempimento inset/filtro; mai unico confine interattivo |

### Accento corallo (marca, non Rausch)

| # | Coppia | Ratio | Soglia | Esito | Ruolo |
|---|---|---|---|---|---|
| 0.9 | `onAccent #10202A` su `accentFill #FF7A55` | **6.47** | 4.5 | PASS | **Testo su fill azione** (CTA, orb) |
| 0.10 | `#FFFFFF` su `#FF7A55` | 2.57 | 4.5 | **FAIL** | Mai testo bianco su coral |
| 0.11 | `#FF7A55` su `#FFFFFF` (testo e confine fill) | 2.57 | 4.5 testo · 3.0 confine | **FAIL entrambe** | Mai testo normale su chiaro; su chiaro il bottone non si identifica per il solo bordo (label+focus+press, §B.3/§C.1) |
| 0.12 | `#FF7A55` su `#F7F7F7` | 2.40 | 4.5 / 3.0 | **FAIL** | Idem su soft |
| 0.13 | `#D62F00` accentText chiaro DERIVATO | canvas **4.92** · soft 4.60 · `#F1FBFF` 4.68 | 4.5 | PASS (margine soft 0.10) | Testo/link/azioni inline su chiaro |
| 0.14 | `#D62F00` su `#00161D` / `#05232B` | 3.77 / 3.33 | 4.5 | FAIL testo normale | Non usare su dark |
| 0.15 | `#FF7A55` su `#00161D` / `#05232B` | **7.21 / 6.37** | 4.5 testo · 3.0 confine | PASS | Testo-accent e confine su dark; focus landing dark |
| 0.16 | `#FF8F70` hover landing (esistente) | onAccent 7.46 · su `#00161D` 8.31 | 4.5 / 3.0 | PASS | Solo hover su dark; mai su chiaro |

**Derivazione accentText (0.13):** `#FF7A55` in HSL è H 13.06°, S 100%,
L 66.67%; a parità H/S, **L 42%** (passi interi) = **`#D62F00`**, primo
passo ≥4.5 anche su soft (4.60). Su dark il ruolo testo-accent è
`#FF7A55` stesso (0.15). Finestra nota non adottata: fill derivato HSL
L 60% = `#FF5F33` (confine su bianco 3.03, onAccent 5.50, su darkGround
6.13 — ricalcolata): alzerebbe il confine su chiaro >3, ma `accentFill`
resta il signal di marca `#FF7A55` in continuità con app/chart/landing;
leva dichiarata se la verifica §E boccia l'identificazione del bottone
su chiaro.

### Dark (token esistenti, ricalcolati)

| # | FG | BG `#00161D` / `#05232B` | Ratio | Esito | Ruolo |
|---|---|---|---|---|---|
| 0.17 | `#EAF6F7` darkInk | ground / raised | **16.80 / 14.84** | PASS | Testo primario dark |
| 0.18 | `#A9C7CA` darkBody | ground / raised | **10.34 / 9.14** | PASS | Testo secondario dark |
| 0.19 | `#7B9C9F` darkMuted | ground / raised | **6.27 / 5.54** | PASS testo normale | Caption/label dark |
| 0.20 | `#67E0D2` data | ground / raised | **11.63 / 10.27** | PASS | Testo azione inline e focus dark |
| 0.21 | `#3E7280` outline dark | ground / raised / inset `#112E36` | **3.46 / 3.06** · inset **2.67 FAIL** | PASS con limite | Bordo interattivo dark; su inset usare `#A9C7CA` su inset = 7.98 PASS |
| 0.22 | `#0E7C86` deep | `#FFFFFF` / `#F7F7F7` | 4.95 / 4.62 | PASS | Solo trend positivo dashboard (§C.4) |

### Stati (coppie app, ricalcolate — invariate dalla v2 nei valori, confermate)

| # | Coppia | Ratio | Ruolo |
|---|---|---|---|
| 0.23 | `#0A6B47` su `#DCF3E8` (ok chiaro) | **5.62** | Pill/banner ok |
| 0.24 | `#8A5A00` su `#FCEBD3` (warn chiaro) | **5.07** | Pill/banner attenzione |
| 0.25 | `#B3261E` su `#FBE2DF` (err chiaro) | **5.31** | Pill/banner bloccante; `#B3261E` su canvas = 6.54 (trend negativo) |
| 0.26 | `#6FD3A8` / `#F2C36B` / `#FFB4A2` su `#05232B` | **9.02 / 9.98 / 9.60** | Testi stato su dark |

### Riferimenti non adottati (misurati per motivare le divergenze)

| Coppia | Ratio | Perché conta |
|---|---|---|
| `#FFFFFF` su Rausch `#ff385c` | 3.52 | Fallisce AA testo normale: Airbnb può usarlo solo con testo large/bold; Benthyo usa `onAccent` scuro (0.9) |
| `#6a6a6a` (muted doc) su bianco | 5.41 | Passerebbe, ma la scala tinta-mare esistente (`#527378`, 5.14) tiene continuità di marca — vince l'adattamento |

---

## A) Inventario token reali (stato attuale da migrare → target v3)

### A.1 Colori

| Ruolo | Oggi nel repo | Target v3 (fonte `03` §1) |
|---|---|---|
| Canvas chiaro | app/dashboard `#F1FBFF`; banda chiara landing hardcodata `#F1FBFF` | **`#FFFFFF`** ovunque in web light (landing bande chiare + dashboard). App: target in `03`, migrazione successiva |
| Surface soft / inset chiaro | `water #E6F8FF` app/dashboard; landing assente in chiaro | **`surfaceSoft #F7F7F7`** in web light (inset/filtri dashboard); mai unico confine (0.8) |
| Ground/raised/inset dark | `#00161D` / `#05232B` / `#112E36` identici ovunque | **Invariati** |
| Ink / body / muted chiari | `#08262E` / `#42646A` / `ink3 #6A8B90` (testo terziario, FAIL 0.4) | ink e body invariati; **muted testo = `#527378`** (token sunlight esistente); `#6A8B90` retrocede a solo bordo |
| Hairline decorativa | `rule #D7EAF0` / dark `#16414C` | Web: grigie doc `#DDDDDD` / `#EBEBEB` (chiaro), `#16414C` (dark) — **solo decorativi** (0.6–0.7) |
| Bordo interattivo | chiaro = rule (FAIL); dark app `#3E7280`, web = rule | **Chiaro `#6A8B90`** (0.5); **dark `#3E7280`**, su inset dark `#A9C7CA` (0.21) |
| Accento fill | `signal #FF7A55` + `onSignal #10202A` ovunque | **Invariato** come fill+onAccent (0.9); bianco su coral vietato (0.10); hover `#FF8F70` solo landing su dark (0.16) |
| Accento testo | signal usato come testo in dashboard (FAIL su chiaro) | Chiaro **`#D62F00` DERIVATO** (0.13); dark `#FF7A55` (0.15) |
| Deep / data | `deep #0E7C86`; `data #67E0D2` | Invariati nei ruoli esistenti (0.20, 0.22) |
| Stati ok/warn/err | solo in app | Coppie app in dashboard per pill e ReadinessBanner (0.23–0.26) |
| Action D2 `#CE421D`, ground `#F3FAFA` | assenti dal repo (mai implementati) | **Mai introdotti**: superati da questa v3 |

### A.2 Tipografia

| Ruolo | Oggi | Target v3 |
|---|---|---|
| Display | Barlow Condensed (app/landing/dashboard) | **Plus Jakarta Sans** — display 28/600, tracking −0.01em |
| Titoli sezione/card | Barlow Condensed | **Plus Jakarta Sans** 22/600 (−0.44px) / 20/600 (−0.18px) |
| Body/UI | Barlow 400–700 | **Plus Jakarta Sans 500** (body), 600 titoli; 400 non è più peso body (`03` §2) |
| Serif editoriale | assente (Fraunces era solo piano v2, mai in codice) | **Assente**: direzione chiusa, nessuna introduzione |
| Mono numeri | JetBrains Mono in app; dashboard `tnum` Barlow; landing `tabular-nums` sparso | **JetBrains Mono solo dashboard** (subset, cifre tecniche); **landing mai** (numeri in Plus Jakarta Sans con `tabular-nums`, verifica file §E); app invariata |
| Scala | landing clamp hero 38–64 / h2 32–48; app display 38/30; dashboard ad-hoc | Scala `03` §2: 28/22/20/16, body 16/500 (app mantiene taglie 17/15/13 in migrazione futura) |

Scelta Plus Jakarta Sans = **decisione utente** (`03` §2.1), non il sostituto
dichiarato dai doc Airbnb (quello è Inter). Fatti verificati su fonte
primaria: licenza SIL OFL 1.1 (repo tokotype/PlusJakartaSans); pesi 200–800
(statici e variabile `wght`) — copre 400/500/600/700+; subset `latin`/
`latin-ext` su Google Fonts → self-host subset latino fattibile; `tnum`
**SÌ a sorgente** (feature `tnum` + glifi `.tf` nel `.glyphs`; FONTLOG v2.6).
Caricamento: self-host subset latino pesi della scala 500/600/700, `swap`,
fallback metrico da misurare sul file reale. Verifica `tnum` sul file
spedito resta in §E: se il subset non lo espone, eccezione già dichiarata =
numeri landing proporzionali (niente colonne allineate in landing) e
numeri tabulari tecnici in dashboard in JetBrains Mono (piano B).

### A.3 Raggi, ombre, spacing, motion, focus, breakpoint

- **Raggi oggi:** app sm10/md14/lg18/xl26, list16/data20/hero28,
  field15/cta16; dashboard `--radius 10px` + 14/18/26; landing
  control14/card18/sheet26. **Target v3 (web):** bottone primario **8**,
  pill/search `full`, card foto **14**, pannelli grandi **20**, input 8,
  icon button cerchi (visivo 32–40, **hit ≥48**), orb 48.
- **Ombre oggi:** elevation card app (2), nessuna scala web dichiarata.
  **Target:** flat ovunque; unica ombra a tre strati tinta-ink
  (`03` §3) solo su flottanti (search pill, menu, pannello sticky,
  modali). **Mai ombra su listing card**, neppure in hover.
- **Spacing invariato:** app 4/8/16/24/32/48; landing `--pad 24px`,
  `--page 1120px`, sezioni 88px (64 mobile); dashboard Tailwind, sidebar
  72/236px da xl, drawer <sm. Riferimento doc (base 8, sezione 64px) non
  impone re-layout (§03.3).
- **Motion:** durate esistenti invariate (app 150/250/400; landing
  bottoni 140ms, reveal/rise 700ms una-tantum, gallery 320ms; dashboard
  fade 200ms, righe 220ms+stagger 25ms, sparkline KPI 900ms, pulse pill
  2.4s, `chart-rule` 520ms). **Aggiunta v3:** press `scale(0.92)` ≤150ms
  su primario/icon button. Reduced-motion presente in entrambe le
  superfici web; v3 lo estende a press scale e stagger.
- **Focus oggi:** landing outline signal 2px globale; dashboard
  `ring-1` su `--ring`, NavLink senza stile. **Target:** chiaro ring
  `ink` 2px; dark `data` (dashboard) / `accentFill` (landing dark, 0.15);
  mai signal come focus su chiaro (0.11–0.12).

### A.4 Componenti esistenti omonimi (delta v3)

- `KpiCard` — label-chart + cifra 30px + trend + sparkline. Resta il
  DataTile (§C.4): cifra in **JetBrains Mono** (già decisione v2, resta);
  titolo/label restano sans, nessun serif.
- `ReadinessBanner` — **assente, da creare** (§C.3, invariato dalla v2).
- `StatusPill` + `Badge` — un solo sistema per entità (§C.2), coppie app.
- `DataTable` — allineamento destro già supportato, `aria-sort` presente,
  header senza controllo tastiera → specifica §C.5 (invariata).
- `EmptyState`, `Sidebar` — struttura invariata; delta solo token/focus.

### A.5 Dati/foto reali e fallback (invariati dalla v2, regola card aggiornata)

- `assets/reef.jpg` con credito in pagina, scrim esistente
  `rgba(4,22,28,0.35) → 0.55 → 0.94`; screenshot prodotto reali in
  `apps/landing/assets/`; specie con foto/licenza in `species.json`,
  credito obbligatorio.
- Siti (43.163 righe) e centri (7.893): nessun campo foto. Fallback:
  **siti → miniatura satellitare** da coordinate (credito imagery sempre
  visibile, alt testuale); **centri → card tipografiche**. Catena: foto
  reale con licenza → satellitare → riga tipografica. Mai stock.
- Novità v3 sulle card: foto prima, **meta sotto la foto, mai testo sopra
  la foto in card** (§B.2). Niente badge testuale flottante sopra foto.
- Numeri solo da `meta.json` via `{{token}}` in `build.mjs`; snapshot da
  rigenerare prima del rilascio. Divieto dati inventati invariato.

---

## B) Modalità LANDING — VARIANCE 7–8 · MOTION 4–6 · DENSITY 2–4

Principio: superficie dark-water `#00161D` per hero e download (invariata),
bande chiare su **canvas `#FFFFFF`** (prima `#F1FBFF`), banda operatori
chiara **invariata nel ruolo** (posizione, contenuto, CTA; cambia solo il
token superficie, dichiarato in §F). La novità è tipografica (Plus Jakarta Sans unica),
fotografica (card meta-sotto + fallback) e di forme (raggi/ombra/search).

### B.0 Cosa cambia rispetto alla v2 (esplicito)

| v2 | v3 |
|---|---|
| Fraunces su h1/h2 landing | **Plus Jakarta Sans unica**; h1 28/600, h2 22/600 con tracking doc |
| Display 38–64 / 32–48 invariati | **Modesti 28/22**; peso visivo su foto, non su type |
| Palette landing «invariata» (`#F1FBFF`) | Bande chiare → **canvas `#FFFFFF`**; dark invariato; signal coral invariato |
| Nessuna search in hero | **Search pill segmentata** bianca con orb 48 (B.1) |
| Raggi control14/card18/sheet26 | **8 / 14 / 20 / full**; una sola ombra flottanti |
| Focus signal globale (FAIL su banda chiara) | Focus per superficie: dark accent (0.15), chiaro ink (0.1) |
| Foto/scrim come v2 | Stessa foto e scrim; **regola card più stretta**: meta sotto, mai testo sopra in card |
| JetBrains Mono mai in landing (invariato) | Invariato; numeri `tabular-nums` in Plus Jakarta Sans (verifica file §E) |
| Motion invariata | Invariata + press scale 0.92 |

### B.1 Tipografia e search pill

- **Plus Jakarta Sans unica** (`03` §2): h1 hero 28/600 lh1.20 tracking −0.01em; h2
  sezione 22/600 lh1.18 −0.44px; h3/card title 20/600 −0.18px; body
  16/500 lh1.5 (taglia landing esistente, peso 500); eyebrow resta
  micro-label 12/700 uppercase come label (mai body). Nessun serif,
  nessun Barlow Condensed nel target.
- **Numeri in landing: Plus Jakarta Sans `tabular-nums`, mai JetBrains Mono**
  (non caricato). Verifica del feature sul file self-hostato in §E;
  eccezione dichiarata in §A.2 se assente.
- **Search pill (nuova, pattern Airbnb adattato):** contenitore bianco
  raggio `full`, altezza 64px desktop, padding segmenti 8×24px, ombra
  unica di sistema a riposo. Tre segmenti — **Dove immergersi / Quando /
  Chi** — separati da hairline decorativa (la struttura è comunicata
  anche da label+valore; lo stato attivo di segmento non si affida al
  solo fill `surfaceSoft`, confine 0.8 FAIL: stato = label/valore + focus
  ring). Label segmento 12/700 ink (sentence case nei testi, maiuscolo
  solo se trattato come micro-label); valore placeholder 14/500
  `muted #527378` (5.14 PASS), testo inserito `body #42646A` (6.44 PASS).
  Orb finale: cerchio **48px** `accentFill`, icona lente in
  `onAccent #10202A` (coppia 6.47 PASS) — **non bianca**: bianco su coral
  è 2.57 FAIL (0.10), divergenza da Airbnb imposta dalla misura.
  Segmenti = controlli reali (input/button) con hit ≥48px di altezza;
  ordine di tab label→valore→orb; focus ring ink dentro la pill (contro
  bianco 15.82 PASS). Su mobile collassa a singola pill «Dove immergersi»
  che apre overlay di ricerca a tutto schermo (pattern doc). Submit →
  superficie explore esistente (nessun endpoint inventato qui).
  Collocazione: hero dark (contenitore bianco su scuro si identifica da
  sé). Se riusata su fondo chiaro (es. header explore), il contenitore
  prende `outlineInteractive` come bordo (0.5) al posto della sola
  hairline.

### B.2 Foto, ritmo, contenuto reale

- Ritmo invariato: hero dark con telefono → proof-band `raised` → bande
  chiare (`why`) → motivi sticky (`reasons`) → banda chiara (`briefing`)
  → foto full-bleed reef → pannelli `closer look` → `not`/`faq` → banda
  chiara centri → download dark. Bande chiare ora su canvas `#FFFFFF`.
- Foto ammesse in ordine: (1) asset esistenti con credito (`reef.jpg`,
  screenshot dichiarati tali); (2) foto specie da `species.json` con
  credito/licenza; (3) imagery mappe Esri già in explore; (4) miniatura
  satellitare siti da coordinate con credito imagery. Centri senza foto:
  card tipografica (nome Plus Jakarta Sans 20/600, paese/coordinate in sans tabulare).
- **Regola card:** foto 4:3 raggio 14 in cima, meta sotto (titolo, riga
  secondaria, riga dato) su canvas/fondo sezione. **Mai testo sopra la
  foto nelle card**, nessun badge testuale flottante, nessuna ombra.
  Unica eccezione fotografica: hero/dettaglio con scrim misurato (reef:
  scrim esistente, testo solo dove il pixel renderizzato misura ≥4.5,
  ≥3 solo display ≥24px; fascia alta senza testo; credito sempre visibile).
- Dati inventati: vietati come in v2 (niente testimonial/loghi/rating/
  numeri a mano; demo solo con tag «Sample»; numeri solo `{{token}}`).

### B.3 Azione, bordi, focus, motion

- **Una azione primaria per sezione:** bottone primario rettangolo raggio
  **8px**, h48, `accentFill`+`onAccent` (0.9). Pill `full` solo per CTA
  featured (hero/download) e ricerca. Mai secondo fill coral nella stessa
  sezione; dock sticky ripete la stessa CTA (consentita).
- **Bordi interattivi:** su dark `#3E7280` (0.21; su inset `#112E36` →
  `#A9C7CA` 7.98). Su bande chiare `#6A8B90` (0.5). Divisori decorativi
  `hairline`/`hairlineDark` solo dove la struttura comunica già il confine.
  Su chiaro il confine del fill coral è 2.57 (0.11): il bottone è
  identificato da label testuale, focus ring e press — ruolo dichiarato,
  non nascosto; su dark il confine PASS (0.15).
- **Focus:** outline 2px — su dark `accentFill` (7.21 vs ground PASS);
  su bande chiare `ink` (15.82 vs canvas PASS). Mai focus coral su chiaro.
- **Icon button:** cerchi, visivo 32–40px, **hit area ≥48px** (padding
  invisibile). 
- **Motion:** intervalli invariati (§A.3) + press scale 0.92; reveal
  una-tantum, sticky allo scroll, parallasse >860px solo senza
  reduced-motion. Breakpoint di verifica 390/768/1280 invariati, con
  attenzione alla zona 760–860.

### B.4 Cosa NON fare (landing)

Niente: serif o Barlow Condensed nel target; display >28px di default;
JetBrains Mono caricato; testo bianco o accent `#FF7A55` come testo su
chiaro (usa `#D62F00` solo in dashboard/inline dove previsto, in landing
link su chiaro = ink/body misurati); focus coral su chiaro; bordi
hairline come unico confine interattivo; ombre su card; testo sopra foto
in card; secondo fill coral per sezione; testimonial/loghi/numeri
inventati; stock per siti/centri; orb con icona bianca (2.57).

---

## C) Modalità DASHBOARD — VARIANCE 2–3 · MOTION 1–2 · DENSITY 7–9

### C.0 Cosa cambia rispetto alla v2 (esplicito)

| v2 | v3 |
|---|---|
| Fraunces h1 pagina dashboard | **Plus Jakarta Sans 22/600** anche nei titoli pagina; nessun serif in dashboard |
| Ground `#F3FAFA`, water `#E7F2EE` | **Canvas `#FFFFFF`**, `surfaceSoft #F7F7F7` per inset/filtri chiari; dark invariato |
| Action `#CE421D`+bianco, testo `#C13E1B` | **Coral `#FF7A55`+onAccent** (0.9); testo inline chiaro `#D62F00` (0.13), dark `#FF7A55` (0.15) |
| Raggi `--radius 10px` invariati | **8 bottone/input, 14 card, 20 pannelli**, `full` pill/cerchi |
| Nessuna regola ombra/card | Flat su tabelle/card; ombra unica solo flottanti (menu, modali, pannello sticky) |
| Focus ring deep/data | **Ink su chiaro** (0.1), `data` su dark (0.20); deep resta solo trend positivo (0.22) |
| Resta invariato | Densità 7–9, mono numeri, bordi ≥3, ReadinessBanner 3 livelli (coppie app), KpiCard=DataTile, sort tastiera, fallback foto, sidebar struttura |

### C.1 Ground, titoli, numeri, bordi, focus

- **Ground chiaro:** canvas `#FFFFFF` (prima `#F1FBFF`); inset/filtri
  chiari `surfaceSoft #F7F7F7` (prima water `#E6F8FF`) con limite 0.8;
  raised `#FFFFFF` invariato. Dark invariato
  (`#00161D`/`#05232B`/`#112E36`, misure §0.17–0.21). Colori serie
  grafici/mappa non toccati da questa direzione.
- **Titoli sans 600:** h1 pagina Plus Jakarta Sans **22px/600** lh1.18 tracking
  −0.44px; titoli di sezione/card Plus Jakarta Sans 16/600; `.label-chart` 11px
  invariata. Nessun Fraunces, nessun Barlow Condensed nel target.
- **Numeri JetBrains Mono (invariato nella sostanza):** subset latino
  pesi 400/500/600 `swap`, solo cifre tecniche (KPI, colonne numeriche,
  coordinate, prezzi, conteggi), colonne numeriche a destra. Cifre mai
  in Plus Jakarta Sans/sans nel ruolo tecnico da strumento.
- **Bordi interattivi:** chiaro `#6A8B90` su canvas/soft (3.68/3.43,
  0.5); dark `#3E7280` (3.46/3.06, 0.21) con alternativa inset
  `#A9C7CA` (7.98). Hairline solo divisori decorativi. Il confine del
  fill coral su bianco è 2.57 (0.11): identificazione del primario =
  label + focus + press (dichiarato §0).
- **Focus:** ring 2px `ink` su chiaro (15.82 contro canvas), `data` su
  dark (10.27 su raised); esteso a NavLink sidebar e header tabella
  (§C.5). Icon button cerchi con hit ≥48 (§B.3 si applica anche qui).

### C.2 Azioni, stati, tabelle, empty state, navigazione

- **Azione primaria:** fill `#FF7A55` + `onAccent #10202A` (6.47, 0.9),
  raggio 8, h48. Testo inline su chiaro: `#D62F00` (0.13); su dark:
  `#FF7A55` (0.15) o `data` per azioni-dato esistenti (0.20).
  Il vecchio uso di signal come testo su chiaro è vietato (0.11).
- **Badge di stato — un solo sistema per entità, coppie app (0.23–0.26):**
  `StatusPill` per stati entità (parola+icona+tono, mai solo colore),
  `Badge` solo label neutre. Rimappa: success→ok 5.62; warning→warn
  app 5.07; error→err 5.31 (il tono signal storico è FAIL e sparisce);
  info/neutral su ink2/body (6.44). Dark: testi On su raised (0.26).
  Dot pulsante invariato, si spegne con reduced-motion.
- **Tabelle:** `DataTable` invariata nella struttura (densità 7–9,
  header `.label-chart`, numeri mono a destra); sort da tastiera §C.5.
- **Empty state:** esistente; con passo successivo espone sempre
  label+handler; «No data» solo fuori da contesti azionabili. Testo
  secondario chiaro = body/muted misurati (0.2–0.3).
- **Nav laterale:** struttura invariata (72px <xl, 236px ≥xl, drawer
  <sm); delta solo focus (§C.1) e token. Righe nav 36px / bottoni sm
  32px visivi: restano **hit area ≥48 solo per icon button circolari**;
  le righe nav a 36px sono divergenza accettata da strumento desktop
  (sopra WCAG 2.2 24px), dichiarata come in v2.
- **Motion 1–2 invariato:** fade 200ms; sparkline KPI 900ms ricondotta
  (annullata con reduced-motion); press scale aggiunto a primari/icon.

### C.3 ReadinessBanner — componente da creare (invariato dalla v2)

- **Fonte:** `useSlotReadiness(slotId)` → `SlotReadiness[]`
  (`hooks/useSlots.ts`): il banner consuma gli esiti backend già
  calcolati (`cert_ok`, `nitrox_ok`, `insurance_ok`, `medical_ok`,
  `rusty`, `nitrox_required`, …), non ricalcola requisiti.
- **Livello per diver:** `bloccante` se `cert_ok` falso, oppure
  (`nitrox_required` e `nitrox_ok` falso), oppure `insurance_ok` falso,
  oppure `medical_ok` falso · `attenzione` se nessun bloccante ma
  `rusty` · `ok` altrimenti.
- **Livello slot:** il peggiore del roster, con conteggi per livello in
  JetBrains Mono. Presentazione: riga riassuntiva in testa al dialog
  readiness di `SlotsPage` (`role="region"`, `aria-label` «Readiness
  summary»), poi righe per-diver esistenti con parola-livello.
  Display-only: non modifica prenotazioni né stati.
- **Coppie (0.23–0.26):** ok `#0A6B47/#DCF3E8` 5.62 · attenzione
  `#8A5A00/#FCEBD3` 5.07 · bloccante `#B3261E/#FBE2DF` 5.31; dark testi
  On su raised 9.02/9.98/9.60. Icona + parola sempre presenti.
  Stati loading/errore: quelli della query esistente.
- **Delta:** oggi i badge per-diver sono tutti `warning`; il banner
  introduce distinzione a 3 livelli e riassunto roster. Nient'altro.

### C.4 DataTile = KpiCard (invariato)

`KpiCard` è il tile dati: label-chart + cifra + trend + sub + sparkline.
Cifra in JetBrains Mono (30px attuali mantenuti: è cifra-dato, non
display tipografico); trend positivo `deep #0E7C86` (4.95 su canvas,
0.22); trend negativo `err #B3261E` (6.54 su canvas, 0.25 — sostituisce
il vecchio `text-signal` FAIL); sparkline invariata nel disegno.
Nessun nuovo componente «DataTile».

### C.5 Sort DataTable operabile da tastiera (invariato, focus aggiornato)

- In ogni `th` ordinabile un vero `<button type="button">` con label e
  icona (`aria-hidden`); `aria-sort` resta sul `th`.
- Button = unico tab-stop dell'header; Enter/Space cicla asc→desc→none
  via click nativo; nome accessibile = testo label.
- **Focus visible:** ring di §C.1 (ink su chiaro 15.82 contro canvas;
  data su dark 10.27 su raised), offset interno alla cella; area
  cliccabile = intera cella, allineamento per colonna preservato.
- Header non ordinabili: nessun button/tab-stop.

### C.6 Fallback fotografico e regola card in dashboard

Dove una vista mostra anteprime (siti, marketplace): foto reale con
licenza → **miniatura satellitare** da coordinate con credito imagery →
riga tipografica (nome + coordinate in mono). Card con foto: **meta sotto
la foto, mai testo sopra**; centri: card tipografica. Mai stock/placeholder.

### C.7 Cosa NON fare (dashboard)

Niente: serif nei titoli (neppure h1 pagina); `#FF7A55` come testo su
chiaro (solo `#D62F00`) né testo bianco su coral; `#D62F00` su dark;
signal/`rule` attuali come unico confine interattivo; `#3E7280` su inset
dark senza alternativa; bordi hairline come confine; ombre su card/
tabelle; testo sopra foto in card; cifre tecniche fuori da JetBrains
Mono; stati solo-colore; empty state senza azione quando esiste;
sort solo-mouse; motion oltre durate esistenti (+press scale).

---

## D) Mappa token condivisi e divergenze per modalità (v3)

| Token | Oggi (§A) | Landing v3 | Dashboard v3 | Stato |
|---|---|---|---|---|
| Canvas chiaro | `#F1FBFF` | **`#FFFFFF`** (bande chiare) | **`#FFFFFF`** | Migrato web |
| `surfaceSoft` chiaro | `water #E6F8FF` | assente (dark inset invariato) | **`#F7F7F7`** inset/filtri | Nuovo token web |
| Dark ground/raised/inset | `#00161D`/`#05232B`/`#112E36` | Invariati | Invariati | Invariato |
| Ink/body chiari | `#08262E`/`#42646A` | Invariati | Invariati | Invariato |
| Muted testo chiaro | `ink3 #6A8B90` (FAIL testo) | **`#527378`** | **`#527378`** | Promosso da token esistente |
| Bordo interattivo chiaro | rule FAIL | `#6A8B90` | `#6A8B90` | Decisione confermata 0.5 |
| Bordo interattivo dark | rule FAIL (web) | `#3E7280` (inset: `#A9C7CA`) | idem | Decisione confermata 0.21 |
| Hairline decorativa | `#D7EAF0`/`#16414C` aqua | grigie `#DDDDDD`/`#EBEBEB` + `#16414C` | idem | Solo decorativi (0.6–0.7) |
| Accent fill + onAccent | `#FF7A55`/`#10202A` | Invariato (0.9) | Invariato (0.9) | Marca, invariato |
| Accent testo chiaro | signal (FAIL) | ink/body per link; accentText solo dove inline su chiaro previsto | **`#D62F00` DERIVATO** | Nuovo derivato 0.13 |
| Accent testo dark | data/signal misti | `#FF7A55` (0.15) | `#FF7A55` / `data` esistenti | Misurato |
| Deep/data | esistenti | Invariati | Invariati (deep solo trend+) | Invariato |
| Stati | solo app | non applicabili | coppie app 0.23–0.26 | Da attivare in dashboard |
| Famiglia sans | Barlow Condensed + Barlow | **Plus Jakarta Sans unica** | **Plus Jakarta Sans unica** (titoli 600) | Migrato (target) |
| Serif | assente (Fraunces mai in codice) | assente | assente | Chiuso: mai introdotto |
| Mono numeri | app sì; dashboard no; landing no | **mai** (Plus Jakarta Sans tabular) | **JetBrains Mono** subset | Decisione confermata |
| Raggi | 10/14/18/26 ecc. | 8/14/20/full | 8/14/20/full | Scala Airbnb |
| Ombre | elevation card | flat + unica su flottanti | flat + unica su flottanti | Mai su card/listing |
| Spacing/motion/breakpoint | per superficie | invariati (+press scale) | invariati (+press scale) | Invariato |
| Focus | signal globale / ring debole | dark accent, chiaro ink | ink chiaro, data dark | Per superficie |

**Decisioni chiuse in v3:** famiglia = Plus Jakarta Sans (decisione utente;
OFL 1.1, pesi 200–800, subset latino self-hostabile, `tnum` sì a sorgente —
`03` §2.1); serif escluso ovunque; canvas bianco web; coral di marca
con onAccent scuro + testo chiaro derivato `#D62F00`; muted testo =
`#527378`; hairline decorative ≠ bordi interattivi (≥3 misurati);
raggi 8/14/20/full, ombra unica solo flottanti; search pill landing;
card meta-sotto-mai-testo-sopra; dashboard densa v2 confermata
(ReadinessBanner, KpiCard=DataTile, sort tastiera, mono).

---

## E) Vincoli di verifica per le fasi successive

Checklist bloccante minima (ogni voce provata con misura/screenshot):

### Entrambe le modalità
- [ ] Contrast ricalcolati su render reale (tint, pill, banner, scrim,
      hover) ≥4.5 testo / ≥3.0 non-testo e focus; estendere
      `apps/landing/contrast.mjs` con le coppie §0 (incluse le FAIL
      dichiarate 0.4, 0.6–0.8, 0.10–0.12 con ruolo corretto).
- [ ] `#FF7A55` mai testo normale né icona bianca su coral su chiaro;
      testo-accent chiaro solo `#D62F00`, mai su dark; audit classi.
- [ ] Font: Plus Jakarta Sans unica famiglia sans nel render web target (audit
      `font-family` usati: nessun Barlow/Barlow Condensed/Fraunces);
      JetBrains Mono solo dashboard e solo dati tecnici; landing senza
      mono; self-host subset `swap`; **verifica `tnum` nel file Plus Jakarta Sans
      spedito** (se assente: eccezione §A.2, numeri proporzionali);
      override metrici fallback misurati sul file reale, CLS in budget.
- [ ] Raggi: audit classi — bottoni 8/pill, card 14, pannelli 20, search
      full; hit area icon button ≥48 misurata; ombra unica solo su
      flottanti, zero ombre su card/listing (anche hover).
- [ ] Reduced-motion provato in entrambe (press scale/reveal/stagger
      spenti, contenuto visibile); focus tastiera ≥3:1 ovunque.
- [ ] Larghezze 390/768/1280 ispezionate; nessun overflow.

### Landing
- [ ] Dark-water e banda operatori invariati nel ruolo (audit hex:
      nessun `#CE421D`/`#F3FAFA` mai introdotto; bande chiare `#FFFFFF`).
- [ ] SEO invariata (title/description/canonical/OG/Twitter/JSON-LD,
      sitemap da `build.mjs`, nessun `{{placeholder}}` residuo).
- [ ] Search pill: segmenti reali da tastiera, orb 48 con icona
      `onAccent`, collasso mobile provato a 390px.
- [ ] Numeri solo da `meta.json` rigenerato; demo solo tag «Sample».
- [ ] Foto: `width/height` + `loading="lazy"` sotto fold; crediti
      visibili (reef, specie, imagery satellitare); card senza testo
      sopra foto (audit visivo); scrim reef misurato ≥4.5 sul pixel.
- [ ] A 768px: transizione nav/pannelli verificata (zona 760–860).

### Dashboard
- [ ] Migrazione token §D misurata su render chiaro e dark, incluse
      superfici inset (limite 0.21) e soft (limite 0.8).
- [ ] Tabelle: numeri mono a destra; sort da tastiera provato (Tab,
      Enter/Space, `aria-sort` annunciato, focus ≥3:1); stati mai
      solo-colore; pill rimappate ≥4.5 su render (0.23–0.26).
- [ ] ReadinessBanner (§C.3): tre livelli provati con dati di prova
      (tutti ok / solo `rusty` / un `*_ok` falso); conteggi roster;
      display-only verificato.
- [ ] Empty state con azione ovunque esista un passo successivo;
      nessun dato demo spacciato per reale.

---

## F) Delta rispetto a oggi

Per la dashboard la **migrazione token §D** (canvas, surfaceSoft, coral,
Plus Jakarta Sans, raggi, ombra) si applica a tutte le viste nel layout: sotto è il
delta specifico **oltre** alla migrazione. «Invariata» è scritto dove la
vista/sezione non cambia. Fraunces della v2 non è mai entrato in codice:
dove la v2 prevedeva il serif, la v3 lo sostituisce prima
dell'implementazione (dichiarato per riga).

### F.1 Landing — sezioni della pagina (`apps/landing/index.html` + partials)

| Sezione (file/classe) | Prima → Dopo (v3) | Pattern |
|---|---|---|
| Nav (`partials/nav.html`, `.nav`) | Sticky dark invariata; wordmark e link: Barlow Condensed/Barlow → **Plus Jakarta Sans 600** (ruolo nav-link doc). Altezze/struttura invariate. | Airbnb pattern |
| Hero (`.hero-band`, h1 `#hero-title`) | h1: clamp Barlow Condensed 38–64 → **Plus Jakarta Sans 28/600** (−0.01em). **Nuova search pill** Dove/Quando/Chi + orb 48 (§B.1). Telefono, sounding, conteggi invariati (numeri Plus Jakarta Sans tabular, mai mono); CTA primaria raggio 14→**8** (o pill se featured). | Airbnb |
| Proof-band (`.proof-band`) | **Invariata** in contenuto/palette dark; numeri in Plus Jakarta Sans tabulare (solo famiglia). | — |
| Why (`.section-surface` `#why`, h2) | h2: Barlow Condensed → **Plus Jakarta Sans 22/600** −0.44px (Fraunces v2 mai implementato). Superficie `#F1FBFF`→**`#FFFFFF`**. Copy invariata. | Airbnb |
| Reasons (`.section-salt.section-reasons`, h2 + pannelli 01–03) | h2 → **Plus Jakarta Sans 22/600**; pannelli sticky, telefono, screenshot **invariati** (raggi pannelli grandi →20 dove applicato). | Airbnb |
| Briefing (`.section-surface` `#briefing`, h2 + `.brief-card`) | h2 → Plus Jakarta Sans 22/600; banda → canvas bianco; `.brief-card` raggio →14/20 secondo ruolo, flat (mai ombra). Contenuto invariato. | Airbnb |
| Atmosphere (`.depth-band`, foto reef) | **Invariata.** Foto, scrim, credito invariati; nessun testo aggiunto sopra foto. | — |
| Showcase / closer (`.section-look` `#closer`, h2 + 3 pannelli) | h2 → Plus Jakarta Sans 22/600; pannelli e screenshot invariati. | Airbnb |
| Not (`What Benthyo is not`, h2) | h2 → Plus Jakarta Sans 22/600. Testo invariato. | Airbnb |
| FAQ (`#faq`, `.faq details`) | h2 → Plus Jakarta Sans 22/600; `details/summary`, risposte, ordine invariati. | — |
| Dive centre / operatori (`.section-surface` `#for-centres`, h2) | h2 → Plus Jakarta Sans 22/600. **Banda chiara invariata nel ruolo** (posizione/contenuto/`dashboard.jpg`/caption «Demo data»); superficie `#F1FBFF`→`#FFFFFF` come tutte le bande chiare. btn-signal: raggio →8, fill invariato. | Palette dark invariata; token chiaro migrato |
| Download (`.band-dark.download` `#get-the-app`, h2) | h2 → Plus Jakarta Sans 22/600. Dark-water, CTA (pill featured ammessa), note store invariati. | Airbnb |
| Footer (`partials/footer.html`) | **Invariato** in struttura/contenuti; testi in Plus Jakarta Sans 500/600 (solo famiglia). | — |
| Dock (`partials/dock.html`, CTA sticky mobile) | **Invariata** in struttura e azione (stessa CTA di hero/download); label in Plus Jakarta Sans. | — |

### F.2 Landing — altre pagine spedite (`build.mjs`, `scripts/pages.mjs`)

| Pagina | Prima → Dopo |
|---|---|
| `explore.html` (+ `explore.css/js`, `catalog.js`) | Titoli → Plus Jakarta Sans (28/600 h1 pagina, 20/600 card). Card siti: foto 4:3 raggio14 con **meta sotto**; senza foto → **satellitare da coordinate** con credito imagery; card centri **tipografiche**; specie invariate (foto reali + credito, meta sotto). Nessun mono. Search/filtri esistenti invariati nella struttura; se la pill (§B.1) è riusata in header chiaro, bordo `outlineInteractive`. |
| `dive-sites.html` | Come explore lato siti: satellitare con credito, meta sotto foto, Plus Jakarta Sans titoli; lista/filtri invariati. |
| `centres.html` | Card tipografiche Plus Jakarta Sans 20/600 per centri senza foto (nome + paese/coordinate tabulare in sans); niente stock/placeholder. |
| `species.html` | **Invariata** salvo titoli in Plus Jakarta Sans dove presenti (h1 28/600). Foto specie, crediti, meta-sotto invariati. |
| `support.html`, `privacy.html`, `terms.html`, `404.html`, `relief.html` | **Invariate** in struttura/contenuti/palette; eventuali h1 di template → Plus Jakarta Sans 28/600. Relief resta com'è. |
| Pagine generate (`scripts/pages.mjs`: features `/features/{slug}`, updates, compare, converter, blog + post `/blog/{slug}`, write-with-us, contact, privacy, terms, account-deletion) | h1 template → **Plus Jakarta Sans 28/600** (mai Fraunces: la v2 non è stata implementata); titoli post/articolo 22/600 dove ruolo section-title. Contenuti, struttura, palette invariati. |

### F.3 Dashboard — viste (`apps/dashboard/src/App.tsx`, route→componente)

Delta globale oltre alla tabella: canvas `#FFFFFF`, `surfaceSoft` inset,
coral+onAccent, Plus Jakarta Sans (titoli 600, body 500), raggi 8/14/20, flat+ombra
unica su flottanti, bordi/focus §C.1.

| Vista (route → componente) | Delta specifico oltre alla migrazione token §D |
|---|---|
| `/` Today (`pages/Today.tsx`) | Tile dati: `KpiCard`=DataTile (§C.4), cifra JetBrains Mono; trend negativo in err misurato (6.54). |
| `overview` (`pages/Dashboard.tsx`) | KPI/chart desk: tile §C.4, numeri mono; sparkline motion ricondotto (reduced-motion). |
| `sites` (`pages/Sites.tsx`) | Tabella: sort tastiera §C.5, coordinate/prezzi mono a destra; anteprime sito: satellitare→riga tipografica (§C.6), meta sotto foto dove presente. |
| `customers` (`pages/Customers.tsx`) | Tabella: sort tastiera §C.5, numeri mono a destra. |
| `customers/:id` (`pages/CustomerDetail.tsx`) | h1 pagina → **Plus Jakarta Sans 22/600** (mai Fraunces); dettaglio e azioni invariati. |
| `messages` (`pages/Messages.tsx`) | **Struttura invariata.** Solo token: bordi interattivi visibili, focus §C.1, raggi. |
| `analytics` (`pages/Analytics.tsx`) | KPI/chart: tile §C.4, cifre mono; nessun nuovo grafico. |
| `species` (`pages/Species.tsx`) | Tabella: sort tastiera §C.5; foto specie reali invariate, meta sotto in card/preview. |
| `species/:id` (`pages/SpeciesDetail.tsx`) | h1 → Plus Jakarta Sans 22/600; foto/crediti specie invariati. |
| `corrections` (`pages/Corrections.tsx`) | Coda moderazione: sort §C.5; pill rimappate a coppie app (§C.2), warning incluso. |
| `site-suggestions` (`pages/SiteSuggestions.tsx`) | Come corrections: sort §C.5 + pill rimappate. |
| `listing-claims` (`pages/ListingClaims.tsx`) | Come corrections: sort §C.5 + pill rimappate. |
| `rental-gear` (`pages/RentalGear.tsx`) | Tabelle/liste: sort §C.5, numeri mono; nessun cambio pattern. |
| `slots` (`pages/bookings/SlotsPage.tsx`) | **ReadinessBanner nuovo (§C.3)** nel dialog sopra `useSlotReadiness`: 3 livelli coppie app (prima: badge tutti `warning`). Form pubblicazione: bordi interattivi §C.1. |
| `packages` (`pages/Packages.tsx`) | Tabelle/liste: sort §C.5, numeri mono; nessun cambio pattern. |
| `marketplace` (`pages/Marketplace.tsx`) | Card/liste: `outlineInteractive` visibile; foto esistenti con meta sotto, nessun testo sopra; nessun nuovo layout; ombra solo su flottanti. |
| `settings` (`pages/Settings.tsx`) | Form: bordi interattivi sempre visibili (prima rule FAIL) + focus ring §C.1; campi invariati. |
| `/login` (`pages/Login.tsx`) | Form: h1 → Plus Jakarta Sans 22/600 (mai Fraunces); azione coral+onAccent raggio 8; bordi/focus §C.1. |
| `/embed/:slug/book` (`pages/EmbedBooking.tsx`) | Widget incorporato: token azione/testo/bordi §C sulla superficie propria; fondo trasparente/host **invariato**. |
| `/embed/site/:slug`, `/generate`, `/prep` (`pages/EmbedSite.tsx`) | Come sopra: token sulla superficie propria; generazione/prep invariate nel comportamento. |
| `/embed/briefing/:slug` (`pages/EmbedBriefing.tsx`) | Come sopra: superficie propria migrata, host invariato. |
| `/privacy`, `/terms`, `/account-deletion` (`pages/Legal.tsx`) | **Solo h1 → Plus Jakarta Sans 22/600.** Testi legali invariati. |
| `*` (redirect) | **Invariato.** |
