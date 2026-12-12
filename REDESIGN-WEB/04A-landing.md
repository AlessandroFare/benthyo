# 04A — Contratto di pagina: Landing (Fase 4A)

> Fase 4A del redesign web (branch `redesign-airbnb`, nessun commit in
> questa fase). Fonti: `REDESIGN/03-direzione-finale.md` (token/tipografia/
> forme), `REDESIGN-WEB/02-modalita.md` v3 §B (Landing: VARIANCE 7–8,
> MOTION 4–6, DENSITY 2–4), `REDESIGN-WEB/05-confronto-riferimenti.md`
> (mappa pagina→pattern; sezioni «nessun delta» non ristrutturate).
> Pattern dei doc Airbnb solo come struttura; nessun valore numerico
> dalle skill (`riferimenti/00-affidabilita.md`). Accento unico corallo
> Benthyo `#FF7A55` + `onAccent #10202A`; mai Rausch copiato, mai Inter.

## 1) Tabella per sezione

| Sezione (file) | Azione primaria | Pattern (`05` §3.1/§3.2) | Contenuti reali | Stati | Delta vs oggi |
|---|---|---|---|---|---|
| Nav (`partials/nav.html`, invariata) | «Open the app» corallo (btn-signal) | Airbnb `top-nav`/`nav-link` | Link esistenti | hover invertono ink; focus signal su dark | Solo famiglia/peso (Jakarta 600 via token), CTA min-h 40→48, toggle 40→48px |
| Hero (`.hero-band`) | Pill: orb corallo submit (cerca su explore); CTA «Open the app» resta btn-signal corallo (vedi deviazione §3) | Airbnb `search-bar-pill`+`search-orb`; pattern apple (una azione/foto) | h1/lede invariati; telefono demo e conteggi `{{token}}` invariati | pill: default/focus ink dentro pill/press orb scale .92; mobile stack (vedi §3) | **Nuova search pill** Dove/Quando/Chi; h1 clamp 38–64→28/600 −0.01em; lede 20→16/500 |
| Proof-band | Link «See what shipped» (testuale, nessun fill) | — (banda dato Benthyo) | Numeri solo `{{token}}` da `meta.json` | nessuno nuovo | **Nessun delta** strutturale (05); solo famiglia + `tabular-nums` |
| Why (`#why`) | nessuna CTA (testo) | Airbnb bande editoriali, `display-lg` | copy invariata | nessuno | h2→22/600 −0.44px; superficie `#F1FBFF`→canvas `#FFFFFF` |
| Reasons (`#reasons`) | nessuna CTA di sezione | Airbnb listing-detail 2-col + rail sticky | screenshot reali `shot-*.jpg` con alt esistenti | sticky invariato; reduced-motion spegne reveal | h2→22/600; h3 clamp→20/600; pannelli invariati (sticky già conforme) |
| Briefing (`#briefing`) | nessuna CTA | Airbnb `amenity-row` | 4 card testuali esistenti | nessuno | h2→22/600; banda→canvas; `.brief-card` flat raggio 14, bordo hairline `#DDDDDD` (era aqua `#D7EAF0`) |
| Atmosphere (`.depth-band`, reef) | nessuna (citazione) | apple fotografico + Airbnb «photography as depth» | `reef.jpg` esistente + credito Amanda Meyer/USFWS | nessuno | **Nessun delta** foto/scrim/credito (05); solo famiglia/scala del testo (quote clamp→28/600) e alt ora testuale dal credito esistente (era `alt=""`) |
| Closer (`#closer`) | nessuna CTA | Airbnb `experience-card` | screenshot reali con alt esistenti | sticky invariato | h2→22/600 (h3→20/600); pannelli invariati |
| Not + FAQ | nessuna CTA (FAQ `details`) | section-head sobrio; FAQ = testo pulito | copy/ordine invariati | `details/summary` nativo invariato | h2→22/600; summary 22→20/600 |
| For-centres (`#for-centres`, banda operatori) | «Find your centre and claim it» corallo raggio 8 | Airbnb `host-card` + Stripe «prova vicino alla CTA» | `dashboard.jpg` + caption «Demo data» invariati | focus ink su banda chiara | Struttura/contenuti **invariati** (05); superficie→canvas bianco; link quiet #0E7C86→ink chiaro; screenshot raggio 14 flat (via l'ombra) |
| Download (`#get-the-app`) | «Open the app» corallo (pill ammessa da 02, tenuta rettangolare 8 per uniformità) | Airbnb `button-pill-rausch` tradotta in coral Benthyo; apple «una azione finale» | note store invariate | press scale .92 | h2 clamp→22/600; dark-water invariato |
| Footer + Dock | Footer: link testuali; Dock: stessa CTA hero «Open the app» | Airbnb `footer-light`; dock = `reservation-card` sticky | invariati | dock dismiss (esistente) ora target 48px | **Nessun delta** strutturale (05); solo famiglia; dock CTA min-h 42→48 |
| Explore (`explore.html`+`explore.js`) | Ricerca esistente (input + tabs) | Airbnb `property-card` per la scheda specie; pannello = risultati ricerca | snapshot `assets/explore/*.json`; specie foto+credito da `species.json` | **nuovo stato iniziale**: `/explore?q=` precompila e filtra (stesso filtro client esistente) | h1→28/600; scheda specie figura 16:10→4:3 raggio 14 (meta sotto già presente); bottone cerca 38→44px; ?q= letto all'avvio. Risultati testuali del pannello **invariati** (pannello 400px + mappa imagery già presente: thumb satellitari sarebbero duplicato) |
| Dive-sites catalogo (`dive-sites.html`, `catalog.js` `siteList`) | Apertura record (card = link) | Airbnb `property-card` (foto 4:3 raggio 14, meta sotto, no ombra) | nessun campo foto nel dataset → **miniatura satellitare** Esri World Imagery (tile z12 da lat/lng record, stesso servizio tile già usato dalle mappe in `catalog.js`), credito «Imagery: Esri, Maxar, Earthstar Geographics» sotto ogni foto sempre visibile; alt «Satellite imagery of {nome}, {regione}» | hover = titolo sottolineato; focus globale | Lista righe → **card foto-first, meta sotto** (titolo 16/600, riga tipo/prof./regione); tag «Registry wreck» ora in meta sotto, mai sopra la foto; img lazy 600×450 fisse (niente CLS) |
| Centres catalogo (`centres.html`, `catalog.js` `centresCountry`) | Apertura record (card = link) | card tipografica Airbnb-adattata (05 §3.2) | nessun campo foto → card tipografica: nome 20/600 + tipo/stato + **coordinate reali** del record (3 decimali, come già in scheda); niente stock, niente placeholder | hover bordo; focus globale | Righe → **card tipografiche** raggio 14 flat |
| Species catalogo (`species.html`, `catalog.js` `speciesCard`) | Apertura scheda (card = link) | Airbnb `property-card` | foto specie da `species.json` con credito in scheda (invariato) | nessuno nuovo | 05: «nessun delta salvo titoli» — solo h1→28/600 (via `.hub-head`), foto 4:3 raggio 14 con dimensioni 600×450, **alt ora reale** («Photo of {nome comune/scientifico}», era `alt=""`), blank senza foto resta area tipografica con meta sotto |
| Pagine generate (`scripts/pages.mjs`) | CTA esistenti per pagina | Airbnb bande editoriali `display-lg` | copy esistente | nessuno nuovo | Solo template: rimosso il link Google Fonts Barlow (ora `@font-face` in `styles.css`); h1→28/600 e h2→22/600 via classi condivise. Contenuti/struttura invariati |
| Legali/support/404/relief | CTA esistenti | Airbnb `legal-band` | invariati | nessuno | **Nessun delta strutturale/copy** (05). Unica modifica meccanica: rimossa la riga `<link>` Google Fonts Barlow da support/privacy/terms/404 (famiglia ora in `styles.css` condiviso; il link sarebbe carico inutile). `relief.html` **non toccata** (CSS inline proprio; 05: «resta com'è») — lì Barlow resta, dichiarato in §6 |

## 2) Tipografia e font self-host

- **File unico**: `apps/landing/assets/fonts/plus-jakarta-sans-var.woff2`
  — variable `wght` **400–700**, subset **latin** (blocco `latin` del CSS
  Google Fonts, `unicode-range` U+0000-00FF…), `font-display: swap`.
  **Peso aggiunto: 21.132 byte** (un file per tutti i pesi 400/500/600/700;
  verificate le istanze statiche sarebbero state 4 file identici nel
  download: il sorgente servito è il variable). Licenza OFL 1.1 (03 §2.1).
  Registrato in `build.mjs` (lista file copiati in `dist/`).
- **Preload** solo in home (`index.html`, hero above-the-fold); altrove
  swap senza preload.
- **Fallback metrico dichiarato in CSS**: faccia `Plus Jakarta Sans
  Fallback` = `local("Arial")` con `size-adjust: 110.37%`,
  `ascent-override: 94.05%`, `descent-override: 20.11%`,
  `line-gap-override: 0%` — valori **misurati** con fontTools 4.63 sul
  file spedito (hhea 1038/−222 su 1000 upem; avanzamento medio a–z
  0.5403em) vs `arial.ttf` di sistema (0.4895em). Stack:
  `"Plus Jakarta Sans", "Plus Jakarta Sans Fallback", system-ui, …`.
- **`tnum`**: feature `tnum` presente in GSUB del file spedito (verifica
  fontTools); i glifi nel subset non portano suffisso `.tf` osservabile,
  quindi `font-variant-numeric: tabular-nums` è dichiarato nel CSS e,
  dove il feature non producesse cifre tabulari, degrada a proporzionale
  (piano B già approvato in 03 §2.1: in landing nessun allineamento a
  colonne dipende da `tnum`). Nessun JetBrains Mono caricato in landing.
- **Scala applicata** (03 §2.2): h1 pagina/hero 28/600 lh1.20 −0.01em;
  h2 sezione 22/600 lh1.18 −0.44px; h3/card 20/600 lh1.20 −0.18px;
  body 16/500 lh1.5 (`font-weight:500` su `body`, `tabular-nums`);
  eyebrow micro-label 12/700 uppercase; bottoni 16/500. Rimossi i clamp
  display 38–64/32–52 esistenti nelle classi h1/h2/h3 di landing e
  catalogo. Eccezioni residue dichiarate in §6.

## 3) Search pill hero — implementazione e blocco «Quando»

Markup in `index.html` (hero, sopra la riga CTA esistente):

- **Dove immergersi / «Where to dive»** — `<input type="search" name="q">`
  reale: form `GET /explore` e `explore.js` ora legge `?q=` all'avvio
  (stesso filtro client-side esistente, nessun endpoint inventato).
  Placeholder EN (lingua del sito): «Search a place or site».
- **Quando / «When»** — **BLOCCO SEGNALATO**: nel dataset landing non
  esiste alcun campo stagionale (forma riga specie in `species.json`/
  `explore.js`: famiglia, profondità, taglia, conservazione — nessun
  mese; explore non ha filtri per data). Per non fingere un submit, il
  segmento è un **link navigazionale** a `/species` («Marine life»).
  Sblocco futuro = campo dati stagione nel dataset + filtro in explore
  (richiede **dato**, non token colore).
- **Chi / «Who»** — link navigazionale a `/centres` («Centres and
  clubs»), pagina esistente che risponde alla domanda.
- **Orb**: cerchio 48px `accentFill`, icona lente `onAccent` (6.47:1,
  03 §1.2; mai bianca). Pill bianca raggio `full`, h64 desktop, unica
  ombra di sistema (`--shadow-floating`, 03 §3) solo a riposo sulla pill.
  Segmenti con hit ≥48px, ordine di tab input→link→link→orb, focus ring
  ink **dentro** la pill. Su mobile (≤640px) la pill si impila in
  verticale a segmenti larghi pieni e orb rettangolare 48px — **non**
  l'overlay a tutto schermo di 02 §B.1 (skip dichiarato §6: i segmenti
  Quando/Chi sono link, nessun overlay necessario; nessun JS nuovo).
- **Deviazione dichiarata**: l'hero contiene ora due fill corallo (orb +
  btn-signal «Open the app»), in tensione con «mai secondo fill coral
  nella stessa sezione» (02 §B.3). Tenuto il btn-signal perché il brief
  4A prescrive CTA corallo in hero e download e la gerarchia esistente
  non va declassata in questa fase; l'orb è un controllo-icona da 48px
  dentro pill bianca, non un secondo bottone pieno. Se la verifica
  gerarchica lo boccia, prima leva = retrocedere «Open the app» hero a
  quiet.
- Microcopy nuova (solo pill, EN perché `lang="en"` e copy esistente EN):
  label «Where to dive», «When», «Who» + placeholder sopra + valori
  link «Marine life», «Centres and clubs». Nessun'altra copy toccata.

## 4) Token, forme, stati

- Token colore allineati **solo** a 03 §1: aggiunte in `:root` come
  implementazione dei token approvati (`--canvas #FFFFFF`,
  `--surface-soft #F7F7F7`, `--ink-light #08262E`, `--body-light #42646A`,
  `--muted-light #527378`, `--outline-light #6A8B90`, `--hairline #DDDDDD`,
  `--hairline-soft #EBEBEB`, `--accent-text-light #D62F00` dichiarata ma
  **non usata** in landing: i link su chiaro restano ink/body, 02 §B.4).
  Dark invariato (valori già identici a 03 §1.3). Bande chiare:
  `#F1FBFF`→`#FFFFFF`; bordi aqua `#D7EAF0`→hairline neutre (solo
  decorativi, 03 §7.7). **Nessun token nuovo oltre 03**; «richiede
  token»: nessuno aperto per i colori (l'unico blocco è il dato
  stagione, §3).
- Raggi (token esistenti riallineati a 03 §3): bottone/input 14→**8**,
  card foto 18→**14**, pannelli grandi/sheet 26→**20**, pill/search
  `full`, orb/icon-button cerchi. Ombre: `--shadow-floating` (una sola,
  03 §3) applicata alla pill; card listing flat (nessuna già presente,
  rimossa l'ombra sulla foto operatore). Ombre preesistenti su dock/
  menu/nav mobile e pannelli sticky **invariate** (superfici flottanti/
  sticky già ammesse da 02 §B.3; unificazione completa = residuo §6).
- Focus: dark resta signal 2px (7.21:1 su ground, PASS); su bande
  chiare e dentro la pill → ink 2px (15.82:1, PASS). Mai ring corallo
  su chiaro (2.57 FAIL, 03 §1.2).
- Press: `scale(0.92)` su `.btn` e orb (≤150ms ease-out, 03 §5);
  spento sotto `prefers-reduced-motion` (blocco già esistente esteso).
- Stati: nessun nuovo interattivo oltre la pill e lo stato iniziale
  `?q=` di explore (default = risultati del filtro, come da ricerca
  manuale esistente). Nessuno stato disabled/loading nuovo.

## 5) Accessibilità, performance, SEO

- Alt reali: specie (§1), reef (dal credito esistente), miniature
  satellitari (nome+regione del record). Alt esistenti degli screenshot
  home invariati (già descrittivi).
- Target: ≥48 pill/orb/CTA/nav-cta/dock/toggle/close; ≥44 bottone
  cerca explore. Residui <44 preesistenti dichiarati in §6.
- Contrasto: coppie token già misurate PASS in 03 §0/02 §0 (ink 15.82,
  body 6.44, muted 5.14 su canvas; darkMuted 6.27 su ground; onAccent su
  coral 6.47). **Scrim reef verificato sul pixel** (PIL, Python locale):
  composito gradiente esistente `rgba(4,22,28,…)` sui pixel della zona
  testo (ultimo 22% dell'immagine), contrasto minimo per colore testo —
  eyebrow `#67E0D2` **6.07**, quote `#EAF6F7` **8.77**, credito
  `#A9C7CA` **5.40** → tutti ≥4.5, scrim **non** modificato (05:
  atmosphere nessun delta). Limite del metodo: la zona è stimata sul
  file sorgente, non sul crop renderizzato dal browser (`object-fit:
  cover`); misura su render resta da checklist 02 §E.
- Performance: aggiunto **1 file da 21.132 byte**; rimossi i link a
  `fonts.googleapis.com` (2 famiglie Barlow) da tutte le pagine spedite
  — la richiesta di font resta una sola (locale). Nessun altro asset
  nuovo; miniature satellitari = tile remote già usate dalle mappe,
  `loading="lazy"`, 600×450 fissi; specie 600×450 fissi. Nessun CLS
  introdotto da immagini senza dimensioni nelle card modificate.
- SEO: title/meta description/canonical/OG/JSON-LD **invariati**
  (nessuna correzione approvata in 05 da applicare); nessun `{{token}}`
  residuo nel `dist` (verificato).

## 6) Saltato / rischi residui (dichiarati)

1. **Overlay mobile pill** (02 §B.1): sostituito da impilamento verticale
   (§3). Rischio residuo basso: segmenti sono link/input nativi.
2. **Filtro «Quando»**: bloccato per assenza di dato stagione (§3).
3. **Doppio fill corallo in hero**: deviazione dichiarata (§3).
4. **`relief.html` e `og.html`** non toccate: Barlow residuo solo lì
   (relief: CSS inline, 05 «resta com'è»; og: sorgente di generazione,
   non spedita da `build.mjs`). Anche `assets/styles.css.bak` (non
   spedito) resta com'è.
5. **Support**: h1 con clamp inline 38–60px non toccato (vincolo
   no-touch di fase); eredita la famiglia Jakarta ma non la scala 28 —
   incoerenza residua da riallineare in una fase successiva.
6. **Controlli <44px preesistenti** in explore/catalogo (chip filtro
   profondità, tab, righe pager 44px già ok): non ritoccati per non
   alterare la densità dello strumento; sopra il minimo WCAG 2.2 (24px)
   ma sotto il target di fase. Icon-button circolari nuovi sono ≥48.
7. **Ombre flottanti preesistenti** (dock, menu, popup Leaflet, pannelli
   sticky) non unificate nella singola ombra 03 §3: su dark sono
   pressoché invisibili; token applicato alla nuova pill.
8. **`contrast.mjs`** non esteso alle coppie 02 §0 (checklist 02 §E):
   fuori scope minimo di questa fase; le coppie sono già misurate in
   03/02 e lo scrim è stato misurato ad hoc (§5).
9. **Verifiche non eseguite**: misura contrasto su render browser reale
   e screenshot 390/768/1280 (nessun browser invocato in questa fase);
   `tnum` effettivo nel rendering (feature presente nel file, §2);
   comportamento tile satellitari per siti a latitudini estreme
   (lat clamp ±85 nel calcolo; tile mancante = img rotta con alt+credito
   comunque leggibili, nessun layout shift per dimensioni fisse).
10. **App-demo nel telefono hero** (`app-demo.css`): palette light
    «sole» dell'app simulata (`#F1FBFF` ecc.) **invariata** — è la UI
    prodotto, non una superficie landing (03 §6: tema sunlight app
    invariato in questa fase); eredita solo la nuova famiglia dai token.

## 7) Verifica eseguita (questa fase)

- Build landing: `node build.mjs` (cwd `apps/landing`, Node v24.13.0) →
  `dist/ staged: 280 files, 25.2 MB (18 generated pages, 25 urls in
  sitemap)`. Nessun deploy/wrangler eseguito.
- Sintassi: `node --check` su `catalog.js`, `explore.js`, `build.mjs`,
  `scripts/pages.mjs` → OK.
- Grep sorgenti (esclusi `dist/`, dati `assets/explore/`, `.bak`):
  nessuna occorrenza di `\bInter\b` né di `#ff385c`; nessun `Barlow` in
  `dist/assets/styles.css`; nessun `fonts.googleapis` nelle pagine
  spedite del `dist` (index/explore/catalogo/support/privacy/terms/404).
- Ispezione `dist`: presenti pill hero + `hero-q`, file font in
  `dist/assets/fonts/` (21.132 byte), CSS con Jakarta e senza `#F1FBFF`,
  catalog/explore con satellite/`?q=`, nessun `{{token}}` residuo,
  tutte le sezioni home presenti (`hero-band`, `proof-band`, `why`,
  `reasons`, `briefing`, `depth-band`, `closer`, `faq`, `for-centres`,
  `get-the-app`).
- File toccati: sorgenti in `apps/landing` (`index.html`, `explore.html`,
  `dive-sites.html`, `centres.html`, `species.html`, `support.html`,
  `privacy.html`, `terms.html`, `404.html`, `build.mjs`,
  `scripts/pages.mjs`, `assets/styles.css`, `assets/explore.css`,
  `assets/explore.js`, `assets/catalog.js`, nuovo
  `assets/fonts/plus-jakarta-sans-var.woff2`) + questo contract.
  Dashboard, app mobile, copy esistente (salvo microcopy pill §3) e
  `dist/` (artefatto di build, non sorgente) intatti come da scope.
