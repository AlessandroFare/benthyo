# 03 — Landing (Fase 3, correzioni meccaniche/sicure + momento S3)

> Branch `revisione-redesign`, nessun commit, nessun deploy. Fonti: `01a-unslop.md`
> §9, `01b-polish.md` (landing 6/10, motion §3), `01cd-copy-coerenza-motion.md`
> (A1.1, A1.5, A2.1–A2.3, A3.1–A3.2, A4.1, B.3, C.1), `02-momenti.md` S3,
> `REDESIGN/03-direzione-finale.md` (token invariati), `REDESIGN-WEB/05` (delta landing).
> Metodo: passate `charles-unslop` (Copy/Details/Subtract), `charles-polish`
> (stati/dettagli), `charles-ux-animation` (hero/reveal marketing, gate ridotto) —
> SKILL.md letti, nessuno script eseguito. Scope file: `apps/landing/index.html`,
> `assets/styles.css`, `assets/app-demo.css` (solo raggio capsula). `build.mjs`
> non toccato (pipeline e conteggi già corretti).

## Punteggio

- **Prima: 6/10** (01b, "vuoti scuri sticky + dock su testo").
- **Dopo (stimato, non misurato: nessun render in questa fase): 6.5/10.**
  Le due cause del 6 sono corrette meccanicamente (pannelli sticky non più a
  tutta altezza; fine pagina sgombra dal dock anche a larghezze strette) e il
  momento S3 chiude la banda morta hero. Restano fuori raggi telaio/replica,
  gerarchia CTA e claim da verificare col proprietario (sotto), quindi non 7.

## Finding corretti, per passo

### Copy (01cd, solo frasi segnalate; alternative 01cd o equivalenti minime dichiarate)

| Finding | Dove | Correzione |
|---|---|---|
| A2.1 numeri ×3 | `index.html:134` (hero-explore), `:152` (demo-note), `:161` (proof-band) | Tenuta solo la proof-band (conteggi da `meta.json` via `build.mjs:57-60`). Link hero ridotto a "Explore the chart"; demo-note senza numero ("A sample of chart records"). |
| A1.1 "all in one app" | lede hero | Tagliata la clausola generica (equivalente minima della proposta 01cd; il resto della frase invariato). |
| A2.2 eyebrow ripete la lede | eyebrow hero | "Benthyo · dive map, booking and logbook" → "For divers, centres and clubs" (alternativa 01cd). |
| A1.5/A3.1 "in under a minute" | sezione closer | → "Log a dive on the boat ride home" (testo 01cd). |
| A2.3 eyebrow+H2 sinonimi | FAQ | Via l'eyebrow "Questions, answered"; H2 → "Questions, answered." (proposta 01cd). |
| A3.2 sounding campione non dichiarato | nota scala | Prefisso "Sample:" nella nota visibile. |
| A4.1 formati profondità | scala hero | Unificati a `m` minuscolo: valore campione `38.4 m` invariato (1 decimale come il formatter mobile `units.dart` `toStringAsFixed(1)`); estremi interi `0 m / 30 m / 60 m` (aggiunta unità al "30"). |

### Details / raggi (01cd B.3, residui)

- Micro-raggi capsula → token `full` (`9999px`), rendering identico (raggio già
  ≥ metà della dimensione minima): marker sounding, pulsanti telaio telefono,
  barre nav-toggle, `.rev-bars i`, `.sheet-grip` (app-demo). **5 siti.**
- **Non corretti (proposta):** telaio telefono `42px`/`32px` (coppia concentrica
  da hardware: mapparli a 20/14 distorcerebbe l'oggetto) e raggi frazionari di
  `app-demo.css` (14.5/17.1/34.3px…: replica proporzionale dell'UI app vera
  dentro il telefono, non chrome landing). Proposta: eccezione dichiarata
  "device/replica" in 03 §3 o token dedicato; nessun valore nuovo inventato qui.
- `explore.css`: già tokenizzato (solo var/999px/50% al grep) — nessun residuo.

### Polish — sticky, dock, scrim, focus

- **Vuoti scuri sticky** (01b medium): rimossa `min-height: calc(100svh - 64px)`
  da `.reason-panel` e `.look-panel`. I pannelli ora sono alti quanto il
  contenuto (telefono + padding): la sezione sticky si accorcia, niente bande
  scure sopra/sotto copia; sticky + hand-off invariati.
- **Dock su testo/footer** (01b medium, laws Proximity): la barra resta fissa e
  chiudibile (compare dopo ~560px di scroll, `site.js:61`), ma a ≤700px il dock
  va su due righe ed è più alto della riserva desktop di 132px → riserva fine
  pagina a **180px** sotto quel breakpoint (`body:has(.dock:not([hidden]))`).
  La riga legale del footer resta raggiungibile a fondo pagina a ogni larghezza.
- **Scrim reef misurato**: sul pixel di `assets/reef.jpg` (geometria cover
  1440×460 e 390×380, testo eyebrow `#67e0d2`/quote `#eaf6f7`/credit `#a9c7ca`
  sui composite dello scrim esistente `rgb(4,22,28)`): stop vecchi
  `.35/.55/.94` → eyebrow **min 3.72** (desktop) / **2.81** (mobile), sotto 4.5;
  quote/credit ≥6.69 ovunque. Stop alzati, stesso tono esistente, a
  `.50/.70/.98` → eyebrow **min 5.77** desktop / **4.64** mobile, quote ≥9.75,
  credit ≥8.90. Tutti ≥4.5.
- **Focus ring ≥3:1 — verificato, nessuna modifica necessaria**: globale
  `signal` su dark (7.21 su ground, 6.37 su raised, misure 03 §1), `ink` su
  bande chiare (15.82), pill di ricerca `ink` su bianco (15.82) via
  `:focus-visible`/`:focus-within`. Orb, segmenti, link e CTA sono coperti.
- **Target**: nav-split-arrow già `min-height:44px` (≥40 web) — verificato.

### Motion (ux-animation: reveal solo se spiega; ridotto = stato finale)

- **Parallax JS landing: già gated**, verificato in codice — `home.js:11-13`
  (`matchMedia('(prefers-reduced-motion: reduce)')` → return prima di reveal e
  parallasse; la classe `js` è aggiunta prima, ma il blocco CSS ridotto forza
  `.reveal` visibile). Nessun JS toccato. Smooth-scroll ancore già gated in CSS.
- Reveal/hero-rise esistenti (700ms, una tantum, marketing): invariati; sotto
  reduced-motion il contenuto è allo stato finale senza animazione.

### Momento S3 — applicato (riusa asset esistenti, nessun dato nuovo)

**Telefono con mappa vera che sale dal bordo inferiore** (§S3-3 di `02-momenti.md`),
solo desktop ≥981px, CSS statico, nessuna entrata animata nuova:

- `.hero-grid` allinea in basso con `padding-bottom:0`; la colonna copia tiene
  `padding-bottom:96px` perché il sounding non tocchi il bordo.
- `.hero-phone` con `margin-bottom:-150px`: il telefono (demo vera già in pagina,
  `#app-demo` + fallback `shot-hero.jpg`) è tagliato dal bordo inferiore della
  hero (`.band { overflow:hidden }`) e occupa ~70% dell'altezza hero a destra.
- La didascalia demo sale sopra il telefono (`order:-1`) così il taglio non la
  nasconde mai; a ≤980px layout attuale invariato (telefono intero dopo la
  copia, niente taglio su mobile).
- Reduced-motion: posizione statica = stato finale identico; il parallasse JS
  sul wrapper resta gated come sopra (a motion piena sposta ≤38px, già oggi).
- Runner-up già assorbito: conteggi veri detti una volta (proof-band).

## Verifiche eseguite

- `node build.mjs` (da `apps/landing`): **OK** — `dist/ staged: 280 files, 25.2 MB
  (18 generated pages, 25 urls in sitemap)`.
- Contegi in `dist/index.html`: una sola occorrenza, dalla proof-band —
  `43,163 records … 36,690 dive sites, 6,473 registry wrecks and 7,893 dive
  centres` (da `assets/explore/meta.json` via `build.mjs:57-60`); nessun
  `{{token}}` residuo. I numeri erano e restano calcolati, mai scritti a mano.
- Grep valori vietati su landing (css/html): **nessun** `Inter`, `Fraunces`,
  `#ff385c`. `Barlow` solo in `relief.html`/`og.html` (fuori scope, sotto).
  Nessuna immagine stock: reef e screenshot esistenti invariati, crediti intatti.
- SEO invariata: `git diff` su `index.html` tocca solo righe di corpo;
  `<title>`, meta description, OG/Twitter, canonical e JSON-LD **0 righe
  modificate**; sitemap rigenerata identica nella pipeline (25 URL).
- Diff totale: 3 file (`index.html`, `styles.css`, `app-demo.css`), +31/−19
  righe; nessun file riformattato per intero. Nessun commit, nessun deploy.

## Rimandati (proposte, fuori dai fix meccanici/sicuri)

1. **Raggi telaio telefono 42/32px e replica app-demo** — serve decisione:
   eccezione "device/replica" nella scala 03 §3 (raccomandata) o token dedicato.
2. **Claim non verificabili (01cd A3.3/A3.4)**: "Free for divers. No ads" e
   waitlist FIFO ("first diver in line gets the seat", ripetuto anche in banda
   operatori). Non verificabili dal codice: vanno confermati dal proprietario /
   dal comportamento prodotto prima di rimuoverli o tenerli. Tenuti (coerenti con
   meta description e FAQ, che non si toccano in questa fase).
3. **Gerarchia CTA hero** (01a §9, tips #14): orb corallo della pill + "Open the
   app" corallo + "Open the app" ×3 tra nav/hero/dock. È una scelta di
   gerarchia/struttura (05: una primaria per sezione), non un fix meccanico.
4. **Barlow residuo** in `relief.html`/`og.html` (01cd B.5): pagine fuori scope
   di questa unità; l'OG è la più visibile — migrare a Plus Jakarta Sans in un
   passaggio dedicato.
5. **Dock a metà pagina**: resta una barra fissa che copre trasitoriamente il
   testo durante lo scroll (chiudibile). Se si vuole di più: nasconderla quando
   il footer è in vista (JS in `site.js`, fuori dai file di questa unità).
6. Eyebrow ridondanti residui ("What you get", "Why Benthyo", 01a §9): micro-label
   ammesse da 03 §2.2; una passata copy dedicata le valuterebbe una a una.

## Rischi residui (da provare in browser — qui nessun render eseguito)

- **S3 desktop**: taglio telefono a 981–1280px, didascalia sopra il telefono,
  rapporto col parallasse (≤38px) da guardare a 390/768/1280 e oltre 860px.
- **Reduced-motion reale**: gate verificato da codice (`home.js:11-13`, blocco
  CSS `prefers-reduced-motion`), non esercitato con preferenza attiva nel browser;
  reveal/parallax/smooth-scroll da confermare a runtime.
- **Pannelli sticky senza min-height**: sensazione di hand-off desktop da
  controllare (a ≤860px erano già statici, invariati).
- **Scrim**: misura su pixel del file `reef.jpg` con geometria cover assunta,
  non pixel-sampled da screenshot renderizzato; crop reale per rapporto schermo
  diverso può spostare i minimi (margine mobile stretto: 4.64).
- **Dock 180px**: altezza stimata da aritmetica CSS (due righe), non misurata
  renderizzata; schermi molto stretti con wrap ulteriore vanno ricontrollati.
