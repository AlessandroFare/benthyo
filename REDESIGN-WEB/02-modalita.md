# 02 — Modalità web: Landing e Dashboard (v2)

> Fase 2 web del redesign Benthyo (branch `redesign-airbnb`). **v2:**
> sostituisce la v1 incorporando le decisioni utente vincolanti (0–9 sotto),
> senza implementare codice. Nessun commit.
>
> **Direzione di marca approvata:** D2 «Guida da campo fotografica» con
> innesti D3 per i dati tecnici (mono tabulare, bordi sempre visibili,
> ReadinessBanner a tre livelli) — decisione utente registrata sul branch
> `redesign-ui`, qui vincolante. I token correnti nel repo (§A) sono lo
> **stato da migrare**, non un vincolo: dove la v2 assegna un valore nuovo,
> la riga lo dichiara.
>
> **Gerarchia vincolante:** (1) decisioni utente 0–9 e misure §0 →
> (2) token Benthyo esistenti dove non migrati → (3) vincoli di prodotto
> (WCAG AA ricalcolato 4.5:1 testo / 3.0:1 non-testo, SEO e performance
> invariate, dati reali) → (4) pattern di riferimento (Airbnb docs,
> Stripe/Linear/Cal solo pattern, per
> `REDESIGN-WEB/riferimenti/00-affidabilita.md`). Mixpanel/PostHog/Apple: da
> ignorare. I colori/font dei documenti Airbnb (`#ff385c`, Cereal VF) **non**
> si copiano.
>
> Convenzioni: **APPROVATO** = decisione utente già presa; **DERIVATO** =
> valore calcolato in questa sessione da un token approvato, con misura in
> §0; i contrasti sono sempre ricalcolati con formula WCAG 2.x (stessa di
> `apps/landing/contrast.mjs`), mai stimati.

---

## 0) Misure preliminari dei token nuovi approvati (decisione 0)

Calcolo eseguito in questa sessione (formula WCAG 2.x, luminanza relativa
sRGB). Soglie: testo normale ≥4.5:1 · testo large (≥24px, o ≥18.66px bold)
e non-testo ≥3.0:1.

| # | FG | BG | Ratio | Soglia | Esito | Ruolo assegnato in v2 |
|---|---|---|---|---|---|---|
| 0.1 | `#CE421D` (action D2) | `#F3FAFA` (ground light D2) | **4.49** | 4.5 testo normale | **FAIL** (per 0.01) | Solo fill e testo large; **mai testo normale** su ground |
| 0.2 | `#CE421D` | `#FFFFFF` | 4.75 | 4.5 | PASS | Resta vietato come testo normale: la regola è unica (riga 0.9) |
| 0.3 | `#FFFFFF` | `#CE421D` | 4.75 | 4.5 | PASS | **Testo su fill azione** (dashboard, chiaro e scuro) |
| 0.4 | `#CE421D` | `#E7F2EE` (water D2) | 4.15 | 4.5 / 3.0 | FAIL testo normale · PASS large/non-testo | Idem riga 0.1 |
| 0.5 | `#CE421D` | `#00161D` (dark ground) | 3.90 | 4.5 / 3.0 | FAIL testo normale · PASS large/non-testo | Solo confine non-testo del fill su dark |
| 0.6 | `#CE421D` | `#05232B` (dark raised) | 3.45 | 3.0 | PASS non-testo | Confine del fill su dark raised |
| 0.7 | `#10202A` (onSignal storico) | `#CE421D` | 3.50 | 4.5 | FAIL testo normale | Non usare: su fill CE il testo è bianco (riga 0.3) |
| 0.8 | `#C13E1B` (**testo-corallo DERIVATO**) | `#F3FAFA` | 5.00 | 4.5 | PASS | **Ruolo testo-corallo chiaro (dashboard)**: link e azioni inline su ground |
| 0.9 | `#C13E1B` | `#FFFFFF` | 5.29 | 4.5 | PASS | Idem, su raised bianco |
| 0.10 | `#C13E1B` | `#E7F2EE` | 4.62 | 4.5 | PASS (margine 0.12) | Idem, su water; preferire ground/bianco dove possibile |
| 0.11 | `#C13E1B` | `#00161D` / `#05232B` | 3.51 / 3.10 | 4.5 | FAIL testo normale | Su dark il testo-corallo **non si usa** (riga 0.27) |
| 0.12 | `#6A8B90` (ink3, bordi — decisione 3) | `#F3FAFA` | 3.48 | 3.0 non-testo | PASS bordi · FAIL testo normale | **Bordo interattivo chiaro** su ground |
| 0.13 | `#6A8B90` | `#FFFFFF` | 3.68 | 3.0 | PASS bordi · FAIL testo | Bordo interattivo su raised |
| 0.14 | `#6A8B90` | `#E7F2EE` | 3.21 | 3.0 | **PASS bordi (margine 0.21)** · FAIL testo | Bordo interattivo anche su water; limite dichiarato §C.1 |
| 0.15 | `#3E7280` (bordo dark — decisione 3) | `#00161D` | 3.46 | 3.0 | PASS | Bordo interattivo dark su ground |
| 0.16 | `#3E7280` | `#05232B` | 3.06 | 3.0 | PASS (margine 0.06) | Bordo interattivo dark su raised |
| 0.17 | `#3E7280` | `#112E36` (dark inset/water) | **2.67** | 3.0 | **FAIL** | Limite: su inset usare l'alternativa misurata riga 0.18 |
| 0.18 | `#A9C7CA` (ink2 dark esistente) | `#112E36` | 7.98 | 3.0 | PASS | Alternativa esistente per controlli su superficie inset dark |
| 0.19 | `#8A5A00` su `#FCEBD3` (coppia warn app — decisione 4) | — | 5.07 | 4.5 | PASS | Pill/banner `attenzione` in chiaro |
| 0.20 | `#F2C36B` (warnOn app) | `#05232B` / `#00161D` | 9.98 / 11.30 | 4.5 | PASS | Testo `attenzione` su dark (superficie dark, niente tint chiaro) |
| 0.21 | `#0A6B47` su `#DCF3E8` (ok app) | — | 5.62 | 4.5 | PASS | Pill/banner `ok` chiaro; `#6FD3A8` (okOn app) su `#05232B` = 9.02 PASS su dark |
| 0.22 | `#B3261E` su `#FBE2DF` (err app) | — | 5.31 | 4.5 | PASS | Pill/banner `bloccante` chiaro; `#B3261E` su `#F3FAFA` = 6.18 PASS (testo trend negativo §C.4); dark `#FFB4A2` su `#05232B` = 9.60 PASS |
| 0.23 | `#08262E` (ink) / `#42646A` (ink2) | `#F3FAFA` | 14.97 / 6.09 | 4.5 | PASS | Ink esistenti invariati sul nuovo ground |
| 0.24 | `#0E7C86` (deep esistente) | `#F3FAFA` / `#FFFFFF` | 4.68 / 4.95 | 4.5 testo · 3.0 focus | PASS | Focus ring chiaro dashboard |
| 0.25 | `#FF7A55` (signal landing) | `#00161D` | 7.21 | 3.0 focus | PASS | Focus outline landing su dark (palette landing invariata, §B) |
| 0.26 | `#FF7A55` | `#F3FAFA` / `#FFFFFF` | 2.43 / 2.57 | 3.0 | FAIL | Mai focus/testo signal su superfici chiare (landing: focus su banda chiara = ink, §B.3) |
| 0.27 | `#67E0D2` (data esistente) | `#00161D` / `#05232B` | 11.63 / 10.28 | 4.5 | PASS | Testo azione inline e focus ring su dark dashboard |

**Derivazione del testo-corallo (riga 0.8, unico valore nuovo):**
`#CE421D` in HSL è H 12.54°, S 75.32%, L 46.08%. Applicando L −3pt
(46.08% → 43.08%) a parità di H e S si ottiene **`#C13E1B`**. È il primo
passo intero che supera 4.5:1 su tutte e tre le superfici chiare rilevanti
(ground 5.00, bianco 5.29, water 4.62): il passo −2 (`#C53F1C`, misurato:
water 4.47) fallirebbe su water. Marcato **DERIVATO** ovunque compare.

**Assegnazioni che ne seguono (vincolanti):**
- `#CE421D` = **solo fill** (con testo bianco, riga 0.3) **e testo large**
  (≥3.0 su ogni superficie in tabella). Mai testo normale, mai link inline.
- Testo normale in tinta azione su chiaro = `#C13E1B` derivato.
- Su dark il ruolo testo-azione inline è svolto da `data #67E0D2` esistente
  (riga 0.27); il testo-corallo derivato non è ammesso su dark (riga 0.11).
- I bordi interattivi `: ink3 #6A8B90` su chiaro passano su ground, bianco
  **e water** (margini 3.48 / 3.68 / 3.21) — ma ink3 resta **vietato come
  testo normale** su tutte le superfici chiare (terziario solo large ≥24px
  o decorativo, come in v1).

---

## A) Inventario token reali (stato attuale da migrare)

### A.1 Colori

| Ruolo | App (`app_theme.dart`) | Dashboard (`index.css`, HSL→hex da commento) | Landing (`styles.css`) | Divergenze / nota v2 |
|---|---|---|---|---|
| Ground chiaro | `ground #F1FBFF` | `--background #F1FBFF` | — (sito dark; banda chiara `.section-surface` hardcodata `#F1FBFF`) | Dashboard migra a `#F3FAFA` D2 (§D); landing invariata (decisione 8) |
| Ground scuro | `darkGround #00161D` | `.dark --background #00161D` | `--ground #00161D` | Nessuna: identici, restano |
| Raised / sheet | chiaro `#FFFFFF`; scuro `darkRaised #05232B` | `--card #FFFFFF` / `.dark #05232B` | `--raised/--sheet #05232B` (solo dark) | Restano |
| Inset / water | chiaro `water #E6F8FF`; scuro `darkWater #112E36` | `--water/--secondary #E6F8FF` / dark `#112E36` | `--inset/--water #112E36` (solo dark) | Dashboard chiaro migra a `#E7F2EE` D2 (decisione 3); dark invariato |
| Ink (testo primario) | `#08262E` / dark `#EAF6F7` | `#08262E` / dark `#EAF6F7` | dark `#EAF6F7`; banda chiara `#08262E` hardcodata | Restano (misure §0.23) |
| Ink2 (testo secondario) | `#42646A` / dark `#A9C7CA` | light `189 23% 34%` «readable ink2» / dark `185 16% 55%` (=ink3 dark) | dark `#A9C7CA`; banda chiara `#42646A` hardcodata | Restano |
| Ink3 (testo terziario) | chiaro `#6A8B90`; scuro `#7B9C9F`; sunlight `#527378` | dark muted = `#7B9C9F`; chiaro non separato da ink2 | dark `#7B9C9F`; caption su chiaro `#52737A` hardcodata | In v2 `#6A8B90` diventa il **bordo interattivo** chiaro (decisione 3, misure §0.12–0.14); come testo normale resta vietato |
| Rule (divisori decorativi) | chiaro `#D7EAF0`; scuro `#16414C` | `--border/--rule #D7EAF0` / dark `#16414C` | `--rule-dark #16414C` (dark) | Solo decorativi, mai unico confine interattivo |
| Interactive border | `fieldRuleOn`: chiaro = rule; dark = `#3E7280` | `--input` = `--border` in entrambi i temi | Bordi btn-quiet/form = `--rule-dark` | **Da migrare** per decisione 3: chiaro `ink3`, dark `#3E7280` (limite inset §0.17) |
| Signal (azione storica) | `signal #FF7A55`, `onSignal #10202A` | `--signal #FF7A55`, fg `#10202A` | `--signal #FF7A55`, `--on-signal #10202A`; hover `#FF8F70` (solo landing) | Dashboard: sostituito da action D2 `#CE421D` + bianco (§0). Landing: **invariato** (decisione 8) |
| Deep / data teal | `deep #0E7C86`; dark `deep #146B7D`, `data #67E0D2` | `--primary` chiaro `#0E7C86`, dark `#67E0D2` | `link/data #67E0D2` (dark); `#0E7C86` solo banda chiara hardcodata | Ruoli esistenti mantenuti (focus, trend positivo, testo dark) |
| Contour | chiaro `#9FC3C7`; scuro `#2A7F95` | `--contour` ≈`#9FC3C7` / `#2A7F95` | assente come token testo | Solo decorativo/grafico |
| Stato ok | `ok #0A6B47` su `okBg #DCF3E8`; dark `okOn #6FD3A8` | **assente** | **assente** | In v2: coppia pill/banner `ok` (§0.21) |
| Stato warn | `warn #8A5A00` su `warnBg #FCEBD3`; dark `warnOn #F2C36B` | **assente** (warning = signal, FAIL) | **assente** | Decisione 4: coppia warn app per pill warning e banner (§0.19–0.20) |
| Stato err | `err #B3261E` su `errBg #FBE2DF`; dark error `#FFB4A2` | `--destructive` chiaro `13 100% 55%`, dark = signal | **assente** | In v2: coppia `bloccante` (§0.22) |
| Sun / amber, lavanda | `#F2B632`; `#8E5BD0` (marker grotte) | assenti | assenti | Non importare in web |
| Scala profondità | `depthScale` 6 stop `#A8E6DD→#0B3F52` | assente | `.sounding .ruler` hardcodata (`#EEF4F3→#0D2B33`) | Invariata |
| **Action D2** | assente | assente | assente | **`#CE421D` APPROVATO** (decisione 0): solo dashboard chiaro/scuro come fill; misure §0.1–0.7 |
| **Ground light D2** | assente | assente | assente | **`#F3FAFA` APPROVATO**: ground dashboard; landing invariata per decisione 8 |

### A.2 Tipografia

| Ruolo | App | Dashboard | Landing | Divergenze / nota v2 |
|---|---|---|---|---|
| Display | Barlow Condensed 600 | Barlow Condensed 500;600 (h1–h3, `.font-display`) | Barlow Condensed 500;600;700 (`--display`) | Resta per h3/card title; h1/h2 passano a Fraunces (decisione 1) |
| Body/UI | Barlow 400–700 | Barlow 400;500;600;700 (`--sans`) | Barlow 400;500;600 (`--body`) | Invariato |
| Mono | **JetBrains Mono** (`monoFont`, numeri/profile) | **Non caricato**: `tnum`/`lnum` + `.tabular` | **Non caricato**: `tabular-nums` sparso | Decisione 2: JetBrains Mono **in dashboard** (subset); **mai in landing** |
| Serif editoriale | assente | assente (chiave Tailwind `serif` = Barlow Condensed, nome ingannevole) | assente | Decisione 1: **Fraunces APPROVATO** — self-host subset latino, pochi pesi, `font-display: swap`, fallback metrico; **solo titoli/hero** (landing h1+h2, dashboard h1 pagina) |
| Scala tipi | displayLarge 38/0.92, headline 30/20, body 17/15/13, label 11 ls 0.9 | Ad-hoc (`text-[11px]`, figure KPI 30px, `.label-chart` 11px uppercase) | Clamp propri: hero 38–64, h2 32–48, lede 20/18, body 16/1.55, eyebrow 12 ls 0.14em | Scale esistenti mantenute; cambia solo la famiglia display ai livelli approvati |

Specifica Fraunces (decisione 1, nessun valore inventato oltre la decisione):
self-hosted, subset latino, pesi ridotti (solo i pesi usati dai titoli:
500/600), `font-display: swap`, fallback metrico su serif di sistema
(Georgia/`Times New Roman`/serif) con override metrici (`size-adjust`,
ascent/descent/line-gap) **da misurare sul file font reale** in fase di
implementazione e verificati in §E — nessun numero dichiarato qui.
Specifica JetBrains Mono dashboard (decisione 2): subset latino, pesi
400/500/600, `swap`, impiegato solo per cifre/dati tecnici (innesto D3);
la landing non lo carica.

### A.3 Raggi, spacing, motion, focus, breakpoint

Invariati rispetto alla v1 e tuttora validi: raggi app sm10/md14/lg18/xl26,
list16/data20/hero28, field15/cta16; dashboard `--radius 10px` + 14/18/26;
landing control14/card18/sheet26. Spacing app 4/8/16/24/32/48; landing
`--pad 24px`, `--page 1120px`, sezioni 88px (64px mobile); dashboard scala
Tailwind, sidebar 72px/236px da `xl`, drawer <sm. Durate: app 150/250/400;
landing bottoni 140ms, reveal/rise 700ms `cubic-bezier(0.22,1,0.36,1)`,
gallery 320ms; dashboard fade-in 200ms, righe 220ms + stagger 25ms,
sparkline KPI 900ms, pulse pill 2.4s, `chart-rule` 520ms. Reduced-motion:
presente in entrambe le superfici web (landing: transizioni annullate e
contenuto visibile senza JS; dashboard: azzeramento globale in `index.css`).
Focus oggi: dashboard Button `focus-visible:ring-1` su `--ring`, NavLink
senza stile esplicito; landing outline signal 2px globale (su banda chiara
FAIL, §0.26 — correzione di ruolo in §B.3). Breakpoint reali: dashboard
Tailwind sm640/md768/xl1280; landing 980/860/760/700/520, isobaths da 900.
Larghezze di verifica 390/768/1280 invariate (§E).

### A.4 Componenti esistenti omonimi

- `KpiCard` (`apps/dashboard/src/components/dashboard/KpiCard.tsx`) —
  label-chart + cifra in `font-display` 30px + trend tabulare + sparkline.
  **Decisione 6: `KpiCard` funge da DataTile** (dichiarato, nessun nuovo
  componente). Delta v2: cifra da Barlow Condensed a JetBrains Mono;
  trend negativo da `text-signal` (FAIL su chiaro) a err `#B3261E` (§0.22).
- `ReadinessBanner`: **assente** — in v2 è **componente da creare**,
  specificato in §C.3 sopra `useSlotReadiness`/`SlotReadiness`
  (`apps/dashboard/src/hooks/useSlots.ts`: campi `cert_ok`, `rusty`,
  `nitrox_required`, `nitrox_ok`, `insurance_ok`, `medical_ok`, …), oggi
  usato in dialog da `SlotsPage.tsx` (badge per-diver, tutti `warning`).
- `StatusPill` (`components/shared/StatusPill.tsx`, toni success/warning/
  error/info/neutral, dot pulsante 2.4s) e `Badge` (`components/ui/badge.tsx`)
  coesistono. In v2 un solo sistema per entità (§C.2) con coppie app.
- `DataTable` (`components/shared/DataTable.tsx`): colonna `align:"right"`
  supportata, `aria-sort` presente su `th`, header cliccabile **senza
  button/tabindex** — specifica tastiera in §C.5 (decisione 7).
- `EmptyState` (`components/shared/EmptyState.tsx`): icona/titolo/descrizione/
  azione opzionale — invariato.
- `Sidebar` compatta (72px icone, 236px da xl, drawer <sm) — invariata.

### A.5 Dati/foto reali e fallback progettati (decisione 5)

- `assets/reef.jpg` con credito in pagina («Photo: Amanda Meyer, U.S. Fish
  and Wildlife Service · public domain»), scrim esistente
  `rgba(4,22,28,0.35) → 0.55 → 0.94`. Screenshot prodotto reali `shot-*.jpg`,
  `dashboard.jpg`, `site-ustica.jpg`, `og.jpg` in `apps/landing/assets/`.
- Specie: foto reali con licenza in `assets/explore/species.json`
  (4780/7335 con foto), credito obbligatorio, placeholder «No photo yet».
- Siti (`sites.json`, 43.163 righe) e centri (`operators.json`, 7.893):
  **nessun campo foto**. Decisione 5 progetta il fallback senza inventare
  foto: **siti → miniatura satellitare** centrata sulle coordinate già in
  dataset (zona 4:3, raggio card), con **credito imagery sempre visibile**
  (pattern esistente in explore: imagery Esri già usata per le mappe) e alt
  testuale del tipo «{nome sito} — vista satellitare»; **centri → card
  tipografiche** (nome in display, paese/coordinate, regola visibile),
  niente stock, niente placeholder generici. Laddove una miniatura sito è
  prevista (landing explore/dive-sites; dashboard vista Sites), la catena è:
  foto reale con licenza → satellitare da coordinate → riga tipografica.
- Numeri solo da `assets/explore/meta.json` via placeholder `{{…}}` in
  `build.mjs` («Hand-write a new number never»); snapshot attuale
  2026-12-04, da rigenerare prima del rilascio.

---

## B) Modalità LANDING — VARIANCE 7–8 · MOTION 4–6 · DENSITY 2–4

Principio invariato in palette (decisione 8): superficie dark-water
`#00161D` per hero e download, ritmo per valore (`raised #05232B`, inset
`#112E36`), banda chiara operatore esistente (`.section-surface #F1FBFF`,
usata da `why`, `briefing`, `for-centres`) **invariata**. La novità v2 è
**tipografica** (Fraunces su titoli/hero) e **fotografica** (fallback §§A.5),
non di palette: la landing **non** migra a `#F3FAFA` né a `#CE421D`; il
signal resta `#FF7A55` con testo `onSignal #10202A` (6.47:1 PASS come fill).
Pattern Airbnb ammessi solo come struttura (foto-first, card→dettaglio,
una CTA dominante per sezione); palette/font Airbnb rifiutati.

### B.1 Tipografia

- **Fraunces APPROVATO (decisione 1)** solo per: h1 hero e h2 di sezione
  della landing. Self-host subset latino, pesi 500/600, `swap`, fallback
  metrico (§A.2). h3 e titoli di card restano Barlow Condensed; corpo Barlow
  16px/1.55; eyebrow 12px uppercase ls 0.14em in `data #67E0D2` su dark
  (11.63:1 PASS) o `deep #0E7C86` su banda chiara (4.71:1 su `#F1FBFF` PASS,
  margine stretto: mai sotto i 12px bold esistenti).
- **JetBrains Mono: non caricato in landing** (decisione 2). I conteggi
  restano `tabular-nums` in Barlow come oggi (hero-explore, proof-band).

### B.2 Foto, ritmo, contenuto reale

- Ritmo invariato (sezioni 88/64px, `--page 1120px`, `pad 24px`): hero dark
  con telefono → proof-band `raised` → banda chiara (`why`) → motivi sticky
  (`reasons`) → banda chiara (`briefing`) → foto full-bleed reef → pannelli
  `closer look` → `not`/`faq` su salt → banda chiara centri → download dark.
- Foto ammesse in ordine: (1) `reef.jpg` e asset esistenti con credito;
  (2) foto specie da `species.json` con URL **e** credito/licenza;
  (3) screenshot prodotto dichiarati tali (caption «Demo data…» esistente);
  (4) imagery mappe Esri già in explore. Novità v2: i **siti senza foto**
  mostrano la miniatura satellitare da coordinate (§A.5) e i **centri senza
  foto** la card tipografica — mai stock né placeholder generici.
- Divieto dati inventati invariato: niente testimonial, loghi partner,
  rating o numeri scritti a mano; segnaposto espliciti dove il dato manca;
  strato demo solo con tag «Sample»; numeri solo via `{{token}}` da
  `meta.json` rigenerato.

### B.3 Azione, bordi, focus, scrim, motion

- **Una azione primaria per sezione:** btn-signal (48px, raggio control
  14px, testo `onSignal`). btn-quiet e link explore restano subordinati;
  mai un secondo fill coral nella stessa sezione; la dock sticky ripete la
  stessa CTA (consentita).
- **Bordi interattivi su dark** (decisione 0/3, innesto D3): il bordo
  `rule-dark #16414C` dei controlli (btn-quiet, form) è 1.67:1 FAIL come
  unico confine → bordo interattivo dark **`#3E7280`** (letterale app
  `fieldRuleOn`; §0.15–0.16 PASS su ground/raised). Limite misurato (§0.17):
  su superficie inset `#112E36` `#3E7280` è 2.67 FAIL → lì si usa
  `#A9C7CA` esistente (7.98 PASS, §0.18). I divisori non interattivi restano
  `rule-dark`.
- **Focus:** outline signal 2px su dark (7.21:1 PASS, §0.25); sulla banda
  chiara il signal sarebbe FAIL (§0.26) → outline `ink #08262E` esistente
  (misurato su `#F1FBFF` in v1: ~15:1 PASS). È un cambio di ruolo del focus,
  non di palette.
- **Scrim foto ≥4.5:1 sotto il testo:** scrim reef esistente; testo solo
  nella zona scura e solo dopo misura sul pixel renderizzato ≥4.5 (o ≥3 solo
  display ≥24px); fascia alta (0.35) senza testo; credito foto sempre in
  ink2/ink3 dark.
- **Motion e reduced-motion invariati** (reveal 700ms una-tantum, stagger
  hero 60ms, sticky allo scroll, parallasse >860px; `prefers-reduced-motion`
  esistente). Breakpoint di verifica 390/768/1280 invariati, con attenzione
  alla zona di transizione 760–860 (§E).

### B.4 Cosa NON fare (landing)

Niente: palette D2 migrata sulla landing (decisione 8); Fraunces fuori da
h1/h2; JetBrains Mono in landing; signal come testo su chiaro; bordi
`rule-dark` come unico confine interattivo; focus signal su banda chiara;
testimonial/loghi/numeri inventati; stock o placeholder generici per
siti/centri; testo sulla parte alta non scrimata delle foto; nuove durate.

---

## C) Modalità DASHBOARD — VARIANCE 2–3 · MOTION 1–2 · DENSITY 7–9

Principio: strumento da scrivania nautica («hydrographic chart desk») in
chiave D2 con innesti D3 — ground chiaro **nuovo** pastello fotografico,
dati tecnici in mono, bordi interattivi sempre visibili, stati semantici a
tre livelli. Dark `.dark` esistente come tema alternativo a parità di
struttura. Pattern Linear/Cal solo come pattern (densità, semplicità),
resi con token Benthyo/D2 (00-affidabilita.md).

### C.1 Ground, numeri, titoli, bordi

- **Ground chiaro migrato:** `#F1FBFF` → **`#F3FAFA`** (D2 approvato);
  raised `#FFFFFF` invariato; **water chiaro migrato** `#E6F8FF` →
  **`#E7F2EE`** (superficie su cui ink3 e testo-corallo sono misurati in
  §0.14/§0.10). Ink `#08262E` e ink2 `#42646A` invariati (14.97 / 6.09 su
  nuovo ground). Dark invariato (`#00161D` / `#05232B` / `#112E36`).
- **Numeri in JetBrains Mono tabulare (decisione 2, innesto D3):** caricato
  in dashboard in subset latino (pesi 400/500/600, `swap`) ed impiegato per
  cifre KPI, colonne numeriche, coordinate, prezzi, conteggi. Colonne
  numeriche **allineate a destra** (`DataTable align:"right"` già
  supportato); cifre mai in Barlow Condensed (la cifra `KpiCard` migra per
  decisione 6, §C.4). Il `tnum` su Barlow resta solo per testo misto.
- **Fraunces solo h1 di pagina (decisione 1):** titolo pagina in Fraunces
  (500/600, subset, swap, fallback metrico §A.2); h2/h3 restano Barlow
  Condensed (`.font-display`); `.label-chart` invariata. La chiave Tailwind
  `serif` (oggi alias Barlow Condensed) in v2 punta a Fraunces **solo**
  dove la classe è usata per h1 — in fase di implementazione va verificato
  che nessun uso non-h1 erediti Fraunces (§E).
- **Bordi interattivi sempre visibili (decisione 3):** chiaro = **ink3
  `#6A8B90`** su ground/bianco/water (3.48 / 3.68 / 3.21, PASS non-testo;
  limite: margine minimo su water 0.21 — ammesso solo perché misurato, mai
  come testo); dark = **`#3E7280`** su ground/raised (3.46 / 3.06), con il
  limite inset di §0.17 e l'alternativa esistente `#A9C7CA` (7.98). Divisori
  decorativi `rule` solo dove la struttura tabellare comunica già il
  confine. Focus: ring `deep #0E7C86` su chiaro (4.68 su ground, §0.24),
  `data #67E0D2` su dark (10.28 su raised, §0.27), esteso a NavLink sidebar
  e header tabella (§C.5).

### C.2 Azioni, stati, tabelle, empty state, navigazione

- **Azione primaria:** fill `#CE421D` + testo bianco (4.75 PASS, §0.3),
  altezza e raggi esistenti. Azioni inline/testo su chiaro: testo-corallo
  `#C13E1B` DERIVATO (§0.8–0.10). Su dark: testo `data` (§0.27). Il vecchio
  `--signal #FF7A55` non è più un colore testo né un fill in dashboard
  (come testo su chiaro era 2.43–2.57 FAIL, §0.26).
- **Badge di stato — un solo sistema per entità, coppie app:** `StatusPill`
  per stati entità (parola + dot + tono; mai solo colore), `Badge` solo per
  label neutre. Rimappa obbligatoria: `success` → ok (`#0A6B47`/`#DCF3E8`,
  5.62); `warning` → warn app (`#8A5A00`/`#FCEBD3`, 5.07 — decisione 4; il
  tono attuale signal-su-tint è FAIL); `error` → err (`#B3261E`/`#FBE2DF`,
  5.31; sostituisce il fill signal, ora azione); `info`/`neutral` restano
  ink2/muted su trasparente (ink2 su ground 6.09 PASS). Su dark le pill
  usano testo `okOn/warnOn/errOn` app su superficie dark (misure §0.20–0.22).
  Dot pulsante: invariato (2.4s, si spegne con reduced-motion).
- **Tabelle:** `DataTable` esistente (densità 7–9, header `.label-chart`
  11px uppercase, numeri a destra in mono). Sort da tastiera: §C.5.
- **Empty state con azione:** `EmptyState` esistente; quando esiste un passo
  successivo l'empty state lo espone sempre (label+handler); il fallback
  testuale «No data» solo in contesti non azionabili. Muted chiaro su nuovo
  ground: ink2 6.09 PASS.
- **Nav laterale:** `Sidebar` invariata nella struttura (72px icone <xl,
  236px ≥xl, drawer <sm, gruppi Operations/Catalog/Compliance); delta solo
  focus tastiera (§C.1) e token. Target 36px righe nav / 32px bottoni sm:
  divergenza accettata da strumento desktop (sopra WCAG 2.2 24px), invariata.
- **Motion 1–2 invariato:** transizioni 200ms esistenti; sparkline KPI
  900ms da ricondurre (ridurre/annullare con reduced-motion) come in v1.

### C.3 ReadinessBanner — componente da creare (decisione 6)

Specifica (nessun codice; il componente non esiste oggi):

- **Fonte:** `useSlotReadiness(slotId)` → `SlotReadiness[]`
  (`hooks/useSlots.ts`). Il banner **consuma gli esiti già calcolati dal
  backend** (`cert_ok`, `nitrox_ok`, `insurance_ok`, `medical_ok`, `rusty`,
  `nitrox_required`, …) e non ricalcola requisiti.
- **Livello per diver:**
  - `bloccante` — `cert_ok` falso, **oppure** (`nitrox_required` e
    `nitrox_ok` falso), **oppure** `insurance_ok` falso, **oppure**
    `medical_ok` falso.
  - `attenzione` — nessun flag bloccante ma `rusty` vero.
  - `ok` — tutti i flag veri e non `rusty`.
- **Livello slot (riassunto):** il peggiore dei livelli roster
  (bloccante > attenzione > ok), con conteggi per livello in mono tabulare.
  Presentazione: riga riassuntiva in testa al dialog readiness di
  `SlotsPage` (contenitore `role="region"`, `aria-label` «Readiness
  summary»), seguita dalle righe per-diver esistenti, ciascuna con la sua
  parola-livello. Il banner è **display-only**: non modifica prenotazioni
  né stati.
- **Coppie semantiche (app, misurate §0.19–0.22):**
  - `ok`: testo `#0A6B47` su `#DCF3E8` (5.62) · dark `#6FD3A8` su raised (9.02)
  - `attenzione`: testo `#8A5A00` su `#FCEBD3` (5.07) · dark `#F2C36B` su raised (9.98)
  - `bloccante`: testo `#B3261E` su `#FBE2DF` (5.31) · dark `#FFB4A2` su raised (9.60)
  Icona + parola sempre presenti (check / triangolo / ottagono), mai solo
  colore. Stati di caricamento/errore: quelli della query esistente
  (`isLoading`/`isError`, come oggi in `SlotsPage`).
- **Delta rispetto a oggi:** i badge per-diver attuali sono tutti `warning`;
  il banner introduce la distinzione bloccante/attenzione e il riassunto
  roster. Nessun altro cambiamento di comportamento.

### C.4 DataTile = KpiCard (decisione 6, dichiarata)

`KpiCard` è il tile dati della dashboard: label-chart + cifra + trend +
sub + sparkline. In v2: cifra in JetBrains Mono (30px attuali mantenuti,
famiglia cambiata); trend positivo `deep #0E7C86` (4.68 su ground PASS),
trend negativo `err #B3261E` (6.18 su ground PASS — sostituisce
`text-signal` FAIL); sparkline invariata nel disegno, motion ricondotto
come in §C.2. Nessun nuovo componente «DataTile».

### C.5 Sort DataTable operabile da tastiera (decisione 7)

Oggi: `th` cliccabile con `onClick`, `aria-sort` presente, nessun controllo
tastiera. Specifica v2:

- Dentro ogni `th` ordinabile, un vero **`<button type="button">`** che
  contiene label della colonna e icona di sort (`aria-hidden="true"`).
  `aria-sort` resta sul `th` (`columnheader`): valori
  `ascending`/`descending`/`none` come oggi.
- Operatività: il button è l'unico tab-stop del header; Enter/Space
  attivano il ciclo esistente (asc → desc → none) via click nativo; il nome
  accessibile è il testo della label (nessun `aria-label` ridondante).
- **Focus visible:** il button eredita il focus ring di modalità
  (`deep`/data, §C.1) con offset interno alla cella; indicatore ≥3:1 sulla
  superficie adiacente (ground chiaro 4.68, raised dark 10.28). L'area
  cliccabile copre l'intera cella (button a tutta larghezza/altezza del
  `th`), allineamento testo preservato (sinistra/destra per colonna).
- Header non ordinabili: nessun button, nessun tab-stop.

### C.6 Fallback fotografico in dashboard (decisione 5)

Dove una vista mostra anteprime sito (lista/selettore siti): foto reale con
licenza se presente, altrimenti **miniatura satellitare** da coordinate con
credito imagery visibile, altrimenti **riga tipografica** (nome + coordinate
in mono). Mai placeholder generici o stock. Per i centri vale la card
tipografica §A.5.

### C.7 Cosa NON fare (dashboard)

Niente: `#CE421D` come testo normale (solo fill/bianco o large, §0);
testo-corallo su dark; signal come testo/fill; ink3 come testo normale su
chiaro; bordi `rule`/`--input` attuali come unico confine di input/bottoni;
`#3E7280` su inset dark senza alternativa misurata; cifre in Barlow
Condensed; Fraunces fuori dall'h1 pagina; mono fuori dai dati tecnici;
stati solo-colore; empty state senza azione quando l'azione esiste; sort
solo-mouse; motion oltre le durate esistenti.

---

## D) Mappa token condivisi e divergenze per modalità (v2)

| Token | Oggi (§A) | Landing v2 | Dashboard v2 | Stato |
|---|---|---|---|---|
| Ground chiaro | `#F1FBFF` app/dashboard; banda landing idem hardcodata | **Invariato** `#F1FBFF` (banda `.section-surface`) | **`#F3FAFA`** | Migrato solo dashboard (decisione 0+8) |
| Ground scuro `#00161D`, raised `#05232B`, inset `#112E36` | Identici ovunque | Invariati | Invariati | Invariato |
| Water chiaro | `#E6F8FF` | assente (solo dark `#112E36`) | **`#E7F2EE`** | Migrato dashboard (decisione 3) |
| Action | `signal #FF7A55` ovunque | **Invariato** `#FF7A55` + `onSignal` | **`#CE421D`** fill + testo bianco (4.75) | Migrato solo dashboard |
| Testo-corallo | assente | assente | **`#C13E1B` DERIVATO** (HSL −3pt, §0) | Nuovo derivato, solo chiaro |
| Ink `#08262E`/`#EAF6F7`, ink2 `#42646A`/`#A9C7CA` | Identici per tema | Invariati | Invariati (14.97/6.09 su nuovo ground) | Invariato |
| Ink3 `#6A8B90` | Testo terziario (FAIL testo normale) | Invariato (solo dark `#7B9C9F` come oggi) | **Ruolo bordo interattivo** (3.48/3.68/3.21); mai testo normale | Decisione 3 |
| Rule `#D7EAF0`/`#16414C` | Decorativi | Solo divisori | Solo divisori | Invariato |
| Interactive border dark | rule FAIL; app `#3E7280` | **`#3E7280`** (inset: `#A9C7CA` §0.18) | **`#3E7280`** (inset idem) | Decisione 3 |
| Deep `#0E7C86` / data `#67E0D2` | Sistema per-tema esistente | Invariato | Invariato (focus/trend/testo dark) | Invariato |
| Status ok/warn/err | Solo app | Non applicabili | Coppie app per pill e banner (§C.2–C.3) | Decisione 4+6 |
| Serif titoli | Assente | **Fraunces** h1+h2 | **Fraunces** h1 pagina | Decisione 1 — APPROVATO |
| Mono numeri | Solo app | **Non caricato** (tabular Barlow) | **JetBrains Mono** subset | Decisione 2 — APPROVATO |
| Display/body Barlow Condensed/Barlow | Identici | Invariati (h3/body) | Invariati (h2/h3/body) | Invariato |
| Raggi 10/14/18/26 (+full) | Condivisi, nomi diversi | Invariati | Invariati | Invariato |
| Spacing/motion/breakpoint | Per superficie (§A.3) | Invariati | Invariati | Invariato |
| Focus | Landing signal globale; dashboard ring `--ring` | Dark signal (7.21); banda chiara ink | Ring deep/data + header tabella §C.5 | Ruoli corretti, token esistenti |

**Decisioni chiuse in v2 (erano i blocchi v1):** serif = Fraunces approvato
solo titoli/hero; mono = JetBrains Mono solo dashboard; bordo interattivo
chiaro = ink3, dark = `#3E7280` con limite inset misurato; warning pill =
coppia warn app; foto siti/centri = fallback progettato (satellitare /
tipografico), nessun dato inventato; `DataTile` = `KpiCard` (dichiarato) e
`ReadinessBanner` da creare (§C.3); sort tastiera specificato (§C.5).

---

## E) Vincoli di verifica per le fasi successive

Checklist bloccante minima (ogni voce provata con misura/screenshot):

### Entrambe le modalità
- [ ] Contrast ricalcolati su render reale (tint traslucidi inclusi: pill,
      banner, scrim foto, hover) ≥4.5 testo / ≥3.0 non-testo e focus; la
      tabella `apps/landing/contrast.mjs` va estesa con le coppie §0.
- [ ] `#CE421D` mai testo normale in dashboard (audit classi/testi);
      testo-corallo solo `#C13E1B` su chiaro, mai su dark.
- [ ] Font: Fraunces solo h1/h2 landing e h1 dashboard (audit dei
      `font-family` usati); JetBrains Mono presente solo in dashboard e
      solo su dati tecnici; nessun mono in landing; caricamenti self-host/
      subset con `swap`; override metrici del fallback serif misurati sul
      file reale (nessun CLS oltre il budget di fase).
- [ ] Reduced-motion provato in entrambe; focus tastiera visibile su ogni
      interattivo con indicatore ≥3:1 sulla superficie adiacente.
- [ ] Larghezze 390 / 768 / 1280 catturate e ispezionate; nessun overflow.

### Landing
- [ ] Palette invariata: nessun `#F3FAFA`/`#CE421D` introdotto (audit);
      banda chiara resta `#F1FBFF`; misure §0.25–0.26 per focus/bordi.
- [ ] SEO invariata (title/description/canonical/OG/Twitter/JSON-LD,
      sitemap da `build.mjs`, nessun `{{placeholder}}` residuo).
- [ ] Numeri solo da `meta.json` rigenerato; demo solo con tag «Sample».
- [ ] Foto: `width/height` + `loading="lazy"` sotto fold come oggi;
      crediti visibili (reef, specie, **imagery satellitare**); testo su
      foto solo sopra scrim misurato ≥4.5 (≥3 solo display); siti senza
      foto = satellitare da coordinate, centri = card tipografica.
- [ ] A 768px: transizione nav/pannelli verificata (zona 760–860).

### Dashboard
- [ ] Migrazione token: ground `#F3FAFA`, water `#E7F2EE`, action
      `#CE421D`+bianco, bordi ink3/`#3E7280` (con alternativa inset) —
      misurati su render in chiaro e dark, incluse superfici inset.
- [ ] Tabelle: numeri mono a destra; sort da tastiera provato (Tab fino a
      ogni header ordinabile, Enter/Space cicla asc/desc/none, `aria-sort`
      annunciato, focus visible ≥3:1); stati mai solo-colore.
- [ ] Pill rimappate con coppie app e misurate ≥4.5 sul render reale
      (success/warning/error, chiaro e dark).
- [ ] ReadinessBanner (§C.3): provati i tre livelli con dati di prova
      (tutti ok / solo `rusty` / un `*_ok` falso) a screenshot; conteggi
      roster corretti; display-only verificato.
- [ ] Empty state con azione ovunque esista un passo successivo.
- [ ] Nessun dato demo spacciato per reale (label «Live data» solo se live).

---

## F) Delta rispetto a oggi

Per la dashboard la **migrazione token §D** (ground/water/action/bordi/mono/
Fraunces) si applica a tutte le viste nel layout: sotto è indicato il delta
specifico di ciascuna vista **oltre** alla migrazione. «Invariata» è scritto
esplicitamente dove la vista/sezione non cambia.

### F.1 Landing — sezioni della pagina (`apps/landing/index.html` + partials)

| Sezione (file/classe) | Prima → Dopo | Pattern |
|---|---|---|
| Nav (`partials/nav.html`, `.nav`) | **Invariata.** Resta dark-water sticky; wordmark resta Barlow Condensed (non è h1/h2). | — |
| Hero (`.hero-band`, h1 `#hero-title`) | h1: Barlow Condensed → **Fraunces** (38–64px invariati). Telefono demo, sounding, CTA e conteggi `tabular-nums` invariati; nessun mono (decisione 2). | D2 tipografico |
| Proof-band (`.proof-band`) | **Invariata.** Numeri da `meta.json` come oggi. | — |
| Why (`.section-surface` `#why`, h2) | h2 → **Fraunces**. Banda chiara `#F1FBFF`, copy e prose invariati. | D2 tipografico |
| Reasons (`.section-salt.section-reasons`, h2 + pannelli 01–03) | h2 → **Fraunces**; h3 restano Barlow Condensed. Pannelli sticky, telefono e screenshot invariati. | D2 tipografico |
| Briefing (`.section-surface` `#briefing`, h2 + `.brief-card`) | h2 → **Fraunces**. Card briefing invariate (bordi decorativi su carta; non interattive). | D2 tipografico |
| Atmosphere (`.depth-band`, foto reef) | **Invariata.** Foto, scrim e credito invariati; nessun testo aggiunto. | — |
| Showcase / closer (`.section-look` `#closer`, h2 + 3 pannelli) | h2 → **Fraunces**; h3 invariati. Pannelli, rule-draw e screenshot invariati. | D2 tipografico |
| Not (sezione `What Benthyo is not`, h2 senza eyebrow) | h2 → **Fraunces**. Testo invariato. | D2 tipografico |
| FAQ (`#faq`, `.faq details`) | h2 → **Fraunces**. `details/summary`, risposte e ordine invariati. | D2 tipografico |
| Dive centre / operatori (`.section-surface` `#for-centres`, h2) | h2 → **Fraunces**. Banda chiara **invariata** (`#F1FBFF`, decisione 8); `dashboard.jpg` e caption «Demo data» invariati; btn-signal invariato. | D2 tipografico; palette invariata |
| Download (`.band-dark.download` `#get-the-app`, h2) | h2 → **Fraunces**. Dark-water, CTA e note store invariati. | D2 tipografico |
| Footer (`partials/footer.html`) | **Invariato.** | — |
| Dock (`partials/dock.html`, CTA sticky mobile) | **Invariata.** Stessa azione della hero/download, come oggi. | — |

### F.2 Landing — altre pagine spedite (`build.mjs`, `scripts/pages.mjs`)

| Pagina | Prima → Dopo |
|---|---|
| `explore.html` (+ `explore.css/js`, `catalog.js`) | Card siti: miniatura **satellitare da coordinate** con credito imagery quando manca la foto; card centri: **tipografiche**; specie invariate (foto reali + credito). Nessun mono introdotto. |
| `dive-sites.html` | Come explore lato siti: satellitare da coordinate con credito imagery; lista e filtri invariati. |
| `centres.html` | Card **tipografiche** per i centri senza foto (nome display + paese/coordinate in tabulare); niente stock/placeholder. |
| `species.html` | **Invariata** salvo eventuale h1 in Fraunces dove presente un titolo di pagina. Foto specie e crediti invariati. |
| `support.html`, `privacy.html`, `terms.html`, `404.html`, `relief.html` | **Invariate.** Nessun cambio di palette/struttura; relief resta com'è. |
| Pagine generate (`scripts/pages.mjs`: features `/features/{slug}`, updates, compare, converter, blog + post `/blog/{slug}`, write-with-us, contact, privacy, terms, account-deletion) | h1 del template → **Fraunces**. Contenuti, struttura e palette invariati. |

### F.3 Dashboard — viste (`apps/dashboard/src/App.tsx`, route→componente)

| Vista (route → componente) | Delta specifico oltre alla migrazione token §D |
|---|---|
| `/` Today (`pages/Today.tsx`) | Tile dati: `KpiCard` = DataTile (§C.4) con cifra mono; trend negativo in err misurato. |
| `overview` (`pages/Dashboard.tsx`) | KPI/chart desk: tile §C.4, numeri mono, sparkline motion ricondotto (§C.2). |
| `sites` (`pages/Sites.tsx`) | Tabella: sort tastiera §C.5, coordinate/prezzi in mono a destra; anteprime sito: satellitare→tipografica (§C.6). |
| `customers` (`pages/Customers.tsx`) | Tabella: sort tastiera §C.5, numeri mono a destra. |
| `customers/:id` (`pages/CustomerDetail.tsx`) | h1 pagina → Fraunces; dettaglio e azioni invariati. |
| `messages` (`pages/Messages.tsx`) | **Struttura invariata.** Solo token: bordi interattivi visibili e focus (§C.1). |
| `analytics` (`pages/Analytics.tsx`) | KPI/chart: tile §C.4, cifre mono; nessun nuovo grafico. |
| `species` (`pages/Species.tsx`) | Tabella: sort tastiera §C.5; foto specie reali invariate (nessun fallback nuovo). |
| `species/:id` (`pages/SpeciesDetail.tsx`) | h1 → Fraunces; foto/crediti specie invariati. |
| `corrections` (`pages/Corrections.tsx`) | Coda di moderazione: sort tastiera §C.5; pill di stato rimappate a coppie app (§C.2), warning incluso. |
| `site-suggestions` (`pages/SiteSuggestions.tsx`) | Come corrections: sort §C.5 + pill rimappate. |
| `listing-claims` (`pages/ListingClaims.tsx`) | Come corrections: sort §C.5 + pill rimappate. |
| `rental-gear` (`pages/RentalGear.tsx`) | Tabelle/liste: sort tastiera §C.5, numeri mono; nessun cambio di pattern. |
| `slots` (`pages/bookings/SlotsPage.tsx`) | **ReadinessBanner nuovo (§C.3)** nel dialog readiness sopra `useSlotReadiness`: livelli ok/attenzione/bloccante con coppie app (prima: badge tutti `warning`). Form pubblicazione: bordi ink3 visibili e focus §C.1. |
| `packages` (`pages/Packages.tsx`) | Tabelle/liste: sort tastiera §C.5, numeri mono; nessun cambio di pattern. |
| `marketplace` (`pages/Marketplace.tsx`) | Card/liste: bordi interattivi visibili (§C.1); foto esistenti invariate; nessun nuovo layout. |
| `settings` (`pages/Settings.tsx`) | Form: bordi interattivi ink3/`#3E7280` sempre visibili (prima: rule FAIL) e focus ring esteso; campi invariati. |
| `/login` (`pages/Login.tsx`) | Form: h1 → Fraunces; azione fill `#CE421D`+bianco; bordi/focus §C.1. |
| `/embed/:slug/book` (`pages/EmbedBooking.tsx`) | Widget pubblico incorporato: azione/testo-corallo e bordi §C azionati **dove la pagina dichiara superficie propria**; fondo trasparente/host **invariato**. |
| `/embed/site/:slug`, `/generate`, `/prep` (`pages/EmbedSite.tsx`) | Come sopra: token azione/bordi sulla superficie propria; generazione/prep invariate nel comportamento. |
| `/embed/briefing/:slug` (`pages/EmbedBriefing.tsx`) | Come sopra: superficie propria migrata, host invariato. |
| `/privacy`, `/terms`, `/account-deletion` (`pages/Legal.tsx`) | **Solo h1 → Fraunces.** Testi legali invariati. |
| `*` (redirect) | **Invariato.** |
