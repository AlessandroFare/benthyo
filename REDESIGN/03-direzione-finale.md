# 03 — Direzione finale app + web (base Airbnb adattata, v3)

> **Fonte #1 del redesign.** Questo documento è la direzione target per app,
> landing e dashboard. Sostituisce D2/D3 e la v2 web ovunque divergano (§9
> elenca le sostituzioni esplicitamente). **Nessun codice in questa fase:**
> descrive valori target; i token nel repo restano lo stato da migrare.
>
> **Autorità (in ordine):** (1) questo documento, che recepisce la
> correzione del proprietario — *dove Airbnb diverge da D2/D3, vince Airbnb
> come pattern/valori di riferimento, adattati al tema scuba e ai token
> Benthyo, mai copiando gli hex Airbnb alla lettera dove confliggono con
> marca o contrasti misurati*; (2) WCAG AA / SEO / performance / dati reali;
> (3) pattern dei documenti Airbnb
> (`REDESIGN/riferimenti/airbnb-design-analysis.md`,
> `airbnb-design-system.md`); (4) skill installate, solo pattern — i numeri
> delle skill non sono mai fidati (come verificato nei due
> `00-affidabilita.md` dei rami mobile e web).
>
> **Convenzioni:** ogni contrasto citato è **ricalcolato in questa sessione**
> con formula WCAG 2.x (luminanza relativa sRGB, stessa di
> `apps/landing/contrast.mjs`) dai valori hex proposti. Le coppie sotto
> soglia sono dichiarate con il ruolo corretto, mai nascoste.
> Soglie: testo normale ≥4.5:1 · testo large (≥24px, o ≥18.66px bold) e
> non-testo ≥3.0:1.

**Concept (una frase):** Benthyo è un marketplace fotografico di siti e
centri subacquei su canvas bianco, con foto protagoniste e meta sotto la
foto, un solo accento corallo usato con scarsità e una sola famiglia sans
sobria — il racconto resta dark-water in landing e nella chart di app, lo
strumento resta denso in dashboard.

---

## 1) Token colore (target, misure ricalcolate)

### 1.1 Superfici e inchiostri chiari

| Token v3 | Valore | Provenienza | Misure ricalcolate | Ruolo / limiti |
|---|---|---|---|---|
| `canvas` | `#FFFFFF` | pattern Airbnb (canvas puro); **nuovo** per landing e dashboard light | — | Fondo chiaro di landing (bande chiare) e dashboard |
| `surfaceSoft` | `#F7F7F7` | valore doc Airbnb | `#F7F7F7` vs `#FFFFFF` = **1.07 FAIL** confine | Inset/filtri/hover chiari in dashboard; **mai unico confine di un elemento interattivo** — il confine lo danno `hairline` decorativa per struttura o `outlineInteractive` dove serve |
| `ink` | `#08262E` | token app esistente, quasi-nero **tinto verso il mare** (scelta dichiarata: si mantiene l'ink Benthyo, non si copia `#222222`) | su canvas **15.82** · su soft 14.77 PASS | Titoli e testo primario |
| `body` | `#42646A` | token app esistente (`ink2`) | su canvas **6.44** · su soft 6.01 PASS | Testo secondario corrente |
| `muted` | `#527378` | token app esistente (`ink3` del tema sunlight, promosso a token testo) | su canvas **5.14** · su soft 4.80 · su banda `#F1FBFF` 4.90 PASS | Label secondarie, caption, placeholder; sostituisce `ink3` come testo |
| `outlineInteractive` (chiaro) | `#6A8B90` | token app esistente (`ink3`), ruolo bordo (decisione v2 §0 confermata e ricalcolata) | su canvas **3.68** · su soft 3.43 PASS non-testo; come testo 3.68/3.43 **FAIL** testo normale | **Solo** bordo interattivo su chiaro; mai testo normale (ammesso solo testo large ≥24px o decorativo) |
| `hairline` | `#DDDDDD` | valore doc Airbnb, **solo decorativo** | su canvas **1.36 FAIL** non-testo | Divisori decorativi 1px; mai unico confine interattivo (prevale la regola ≥3:1 misurata) |
| `hairlineSoft` | `#EBEBEB` | valore doc Airbnb, solo decorativo | su canvas **1.19 FAIL** non-testo | Divisori lunghi/decorativi |

Nota inchiostri: la scala chiara resta interamente tinta-mare
(`#08262E` → `#42646A` → `#527378` → bordo `#6A8B90` → hairline neutra),
cioè quattro gradini misurati PASS come testo/tratto, più gradini
decorativi dichiarati sotto soglia. L'ink Airbnb `#222222` su bianco
misura 15.91 (ricalcolato): il nostro `#08262E` (15.82) è equivalente come
peso e conserva l'identità hued.

### 1.2 Accento corallo unico (adattato, NON Rausch `#ff385c`)

| Ruolo | Valore | Coppia misurata | Esito / regola |
|---|---|---|---|
| `accentFill` | `#FF7A55` (signal esistente, **invariato**) | `onAccent #10202A` (esistente) su fill = **6.47** | PASS testo su fill — è la coppia primaria |
| | | bianco `#FFFFFF` su fill = **2.57** | **FAIL**: mai testo bianco su coral (a differenza di Airbnb, dove bianco su `#ff385c` = 3.52, comunque sotto 4.5 per testo normale: ricalcolato) |
| | | fill vs canvas bianco = **2.57 FAIL** non-testo | Sotto soglia dichiarato: su superfici chiare il bottone primario **non si identifica per il solo bordo del fill** — lo identificano label, focus ring (§3) e press scale (§5); su superfici scure il confine PASS (7.21 su darkGround, 6.37 su darkRaised) |
| `accentText` chiaro | `#D62F00` **DERIVATO** | su canvas **4.92** · su soft 4.60 · su `#F1FBFF` 4.68 PASS | Testo normale/link/azioni inline su chiaro. Derivazione: `#FF7A55` in HSL H 13.06°, S 100%, L 66.67% → **L 42%** a parità H/S (passi interi, stessa metodologia della v2); primo passo che supera 4.5 su soft |
| `accentText` su dark | `#FF7A55` stesso | su darkGround **7.21** · su darkRaised 6.37 PASS | Testo inline su dark; `#D62F00` su dark (3.77 / 3.33) **FAIL → vietato su dark** |
| press | nessun hex nuovo | — | Feedback = `scale(0.92)` (§5); l'alleggerimento hover esistente in landing (`#FF8F70`, onAccent 7.46 PASS) resta ammesso **solo su dark**, mai su chiaro dove peggiorerebbe il confine |

Esiste una finestra derivata del fill (es. HSL L 60% → `#FF5F33`:
confine su bianco 3.03 PASS, onAccent 5.50 PASS, su darkGround 6.13 PASS —
ricalcolata) che alzerebbe il confine su chiaro sopra 3:1. **Non è
adottata**: `accentFill` resta il signal di marca esistente in app, chart
e landing; è la prima leva dichiarata se la verifica di §10 mostrasse
che l'identificazione del bottone su chiaro non regge.

Uso scarso obbligatorio: CTA primaria, orb di ricerca, unico stato
"accento" per vista/sezione. Mai superfici grandi, mai secondo fill
nella stessa sezione.

### 1.3 Dark (derivato dai token scuri esistenti — Airbnb web non ha dark, non si copia l'assenza)

| Token | Valore | Misure ricalcolate | Ruolo / limiti |
|---|---|---|---|
| `darkGround` | `#00161D` | — | Fondo dark app/dashboard/landing hero |
| `darkRaised` | `#05232B` | — | Pannelli/card su dark |
| `darkInset` | `#112E36` | — | Inset/filtri su dark |
| `darkInk` | `#EAF6F7` | su ground **16.80** · su raised 14.84 PASS | Testo primario dark |
| `darkBody` | `#A9C7CA` | su ground **10.34** · su raised 9.14 PASS | Testo secondario dark (= `ink2` dark esistente) |
| `darkMuted` | `#7B9C9F` | su ground **6.27** · su raised 5.54 PASS testo normale | Caption/label dark (= `ink3` dark esistente; misurato PASS, a differenza del suo gemello chiaro) |
| `data` | `#67E0D2` | su ground **11.63** · su raised 10.27 PASS | Testo azione inline e focus su dark; trend positivo |
| `outlineInteractiveDark` | `#3E7280` | su ground **3.46** · su raised 3.06 PASS; su inset **2.67 FAIL** | Bordo interattivo dark; **su inset usare `#A9C7CA` (7.98 PASS)** — limite dichiarato |
| `hairlineDark` | `#16414C` | decorativo | Divisori dark; mai unico confine interattivo |
| `deep` | `#0E7C86` | su canvas **4.95** · su soft 4.62 PASS | Ruolo residuo dashboard: trend positivo; non è accento di marca né focus primario |

### 1.4 Stati semantici (coppie app esistenti, ricalcolate — invariate)

| Stato | Chiaro | Misura | Dark (su darkRaised) | Misura |
|---|---|---|---|---|
| ok | `#0A6B47` su `#DCF3E8` | **5.62** PASS | `#6FD3A8` | 9.02 PASS |
| attenzione | `#8A5A00` su `#FCEBD3` | **5.07** PASS | `#F2C36B` | 9.98 PASS |
| bloccante | `#B3261E` su `#FBE2DF` | **5.31** PASS | `#FFB4A2` | 9.60 PASS |

Testo diretto su chiaro (senza pill): ok `#0A6B47` su canvas = 6.55 PASS;
err `#B3261E` su canvas = 6.54 PASS. Stati sempre con icona + parola,
mai solo colore.

---

## 2) Tipografia — una sola famiglia sans stile Cereal

### 2.1 Scelta della famiglia (decisione utente; fatti verificati su fonte primaria)

| Candidata | Evidenza | Esito |
|---|---|---|
| **Plus Jakarta Sans** | Assente dai due doc Airbnb (il sostituto dichiarato lì è Inter, vedi riga sotto). **Decisione utente.** Fatti verificati: licenza **SIL OFL 1.1** (`OFL.txt` in github.com/tokotype/PlusJakartaSans); pesi statici 200–800 e variabile `wght` 200–800 (Google Fonts CSS `css2?family=Plus+Jakarta+Sans:...200..800`) — copre 400/500/600/700+; subset `latin` e `latin-ext` serviti da Google Fonts (`unicode-range` U+0000-00FF ecc.) → **self-host subset latino fattibile**; `tnum` **SÌ a sorgente**: feature `tnum` e glifi `.tf` in `sources/PlusJakartaSans.glyphs`, FONTLOG v2.6 «Adding Tabular Figures (.tf)» | **SCELTA (decisione utente)** — una sola famiglia sans, self-hostabile, tabular a sorgente |
| Inter | Entrambi i doc Airbnb la nominano **«closest open-source substitute»** di Airbnb Cereal VF / Circular; aggiustamento dichiarato: tracking display −0.01em (system doc) / line-height display −2% (analysis doc) | Non scelta in questa fase: sostituita dalla decisione utente sopra |
| Outfit | Assente dai doc: idem | Non scelta |
| Figtree | Assente dai doc: idem | Non scelta |
| Circular Std | Dichiarata ancora commerciale nei doc | Scartata: serve open/self-host |

I doc Airbnb non dichiarano `tnum` per nessuna candidata; per Plus Jakarta Sans
la fonte primaria lo dichiara a sorgente (sopra). Resta una verifica di
implementazione sul file self-hostato spedito (§10/§E web): se il subset
spedito non esponesse `tnum`, l'eccezione già dichiarata resta — numeri
landing in sans proporzionale (mai colonne allineate in landing) e numeri
tabulari tecnici in dashboard in JetBrains Mono (piano B, nessun fallback
inventato).

### 2.2 Scala (pesi sobri, display modesti — pattern Airbnb)

Una sola famiglia per tutto: **Plus Jakarta Sans** self-host (subset latino,
pesi della scala 500/600/700 — la famiglia offre 200–800, quindi anche
400/800 se un ruolo futuro li richiedesse; 400 resta non-body per la regola
«500 is the new 400», `font-display: swap`, fallback di sistema con override
metrici da misurare sul file reale in implementazione).

| Ruolo | Size / peso | Line-height | Tracking | Origine |
|---|---|---|---|---|
| Display (h1 pagina/hero) | 28px / 600 | 1.20 | −0.01em | analysis: display-xl 28/700; system: −0.01em display → armonizzato a 600 |
| Section title (h2) | 22px / 600 | 1.18 | −0.44px | analysis: display-lg 22/500, −0.44px → peso alzato a 600 (decisione: titoli 600–700) |
| Card title (h3) | 20px / 600 | 1.20 | −0.18px | analysis: display-sm 20/600 |
| Title | 16px / 600 | 1.25 | 0 | entrambi i doc |
| Body | 16px / **500** | 1.50 | 0 | system: «500 is the new 400»; body text size resta quella di superficie |
| Caption | 14px / 500 | 1.43 | 0 | entrambi i doc |
| Caption small | 13px / 500 | 1.43 | 0 | analysis 13/400 → adattato al pavimento 500 |
| Micro label | 12px / 700 | 1.33 | 0 | entrambi i doc |
| Button | 16px / 500 (sm 14px) | 1.25 | 0 | entrambi i doc |

Regole: **400 mai come peso body** (doc system: "Don't use the 400-regular");
tracking negativo solo ≥20px; **niente display 64px di default** (il
`rating-display` 64px dei doc è l'unica eccezione Airbnb e non si adotta:
in dashboard la cifra KPI resta il dato mono esistente, §4); niente serif
(Fraunces fuori, §9); niente all-caps nel testo corrente — maiuscolo solo
come micro-label ≤12px bold (kicker/eyebrow è ruolo label, divergenza
dichiarata rispetto a «no caps except 8px» dei doc).

App (target): stessa famiglia e stessa scala-pesi; le taglie esistenti
(17/15/13) restano, i pesi body migrano 400→500; i ruoli display oggi in
Barlow Condensed (38/30px) migrano a display 28/600 e titoli 20/600.
**JetBrains Mono resta solo per i numeri tecnici** (app: già così;
dashboard: §4; landing: mai caricato).

---

## 3) Forme: raggi, bordi, una sola ombra

Scala Airbnb adottata (sostituisce le scale web/app correnti, §9):

| Elemento | Raggio | Note |
|---|---|---|
| Bottone primario rettangolare | **8px** | h ≥48px (doc: 48px, padding 14×24) |
| CTA featured / pill | `full` (9999px) | solo dove la doc lo prevede (featured, search) |
| Card foto | **14px** | foto 4:3, meta sotto (§4) |
| Pannelli grandi / booking panel | **20px** | |
| Search bar | `full`, h 64px | §4 di 02-modalita per la landing |
| Input testuale | 8px | h 56px (doc) |
| Icon button | cerchio `50%` | visivo 32–40px ma **hit area ≥48px** (padding di hit, non visivo) |
| Orb di ricerca | cerchio 48px | hit = visivo |

Bordi: 1px `hairline`/`hairlineDark` solo decorativi; ogni confine che
identifica un controllo interattivo usa `outlineInteractive` /
`outlineInteractiveDark` misurati ≥3:1 (§1) — **prevale la misura sul
`#dddddd` dei doc** ovunque serva un confine. Focus ring 2px: su chiaro
`ink #08262E` contro canvas (15.82 PASS), su dark `data #67E0D2`
(11.63/10.27 PASS); la landing su dark può usare `accentFill` come ring
(7.21 su darkGround PASS contro la superficie adiacente).

Elevazione — **una sola ombra + flat**: baseline piatta ovunque (body,
card, listing: **niente ombre sulle card listing**). L'unica ombra di
sistema è quella a tre strati dei doc, adattata tingendo gli strati con
l'ink Benthyo invece del nero puro:

`rgba(8,38,46,0.02) 0 0 0 1px, rgba(8,38,46,0.04) 0 2px 6px 0, rgba(8,38,46,0.10) 0 4px 8px 0`

(8,38,46 = `#08262E`.) Ammessa solo su superfici flottanti: search pill a
riposo, menu/dropdown, pannello sticky/modali. Spacing di riferimento:
base 8px, sezioni canoniche 64px; i ritmi esistenti di landing (88/64px,
`--page 1120px`) e la densità dashboard restano dove già funzionano —
la direzione non impone un re-layout, impone token e forme.

---

## 4) Foto, card, ricerca — regola fotografica

- **Card foto-first, meta SOTTO la foto, mai testo sopra la foto nelle
  card.** Struttura: foto 4:3 raggio 14, poi righe meta (titolo 16/600
  ink; sottotitolo 14/500 `body`/`muted`; riga dato). Nessuna ombra.
  Diverge dal badge flottante Airbnb («Guest favorite» sopra foto): qui
  vince la regola del proprietario — nessun testo sopra la foto in card.
  Controlli icona circolari sopra foto sono ammessi solo se funzionali
  (carosello/salva), hit ≥48px, mai portatori di testo.
- **Hero di dettaglio**: scrim misurato ≥4.5 sotto il testo **solo dove il
  prodotto lo richiede** (schede app); testo solo nella zona in cui la
  misura sul pixel renderizzato passa. In landing lo scrim reef esistente
  resta; la fascia alta senza testo resta senza testo.
- **Fallback senza foto (decisione utente v2, resta):** siti = miniatura
  satellitare dalle coordinate già in dataset, con credito imagery sempre
  visibile; centri = card tipografiche (nome, paese/coordinate), niente
  stock, niente placeholder generici. Catena: foto reale con licenza →
  satellitare → riga tipografica.
- **Search landing**: pill bianca segmentata stile Airbnb — segmenti
  *Dove immergersi / Quando / Chi* — con orb accento circolare 48px a
  destra. Specifica operativa in `REDESIGN-WEB/02-modalita.md` §B.
- **App**: le cascate foto già spedite in app **restano invariate** in
  questa direzione (fuori scope: nessuna modifica a layout app foto).

---

## 5) Motion e tono

Motion sobria, un solo gesto nuovo rispetto allo stato attuale:
**press `scale(0.92)`** su bottone primario e icon button (system doc),
transizione ≤150ms ease-out, nessun cambio colore necessario. Durate
esistenti conservate (app 150/250/400ms; landing reveal una-tantum;
dashboard fade/righe). **Reduced-motion**: press scale, stagger, reveal
e parallasse si spengono; contenuto visibile senza animazione; il focus
resta istantaneo e sempre visibile.

Tono testi: frasi semplici e sicure, sentence case, microcopy umano;
maiuscolo solo micro-label. Numeri e claim solo da dati reali
(`meta.json`/dataset): nessun testimonial, logo, rating o numero
inventato — dove il dato manca, placeholder esplicito.

---

## 6) Superfici per contesto (sintesi; dettaglio in 02-modalita v3)

| Contesto | Fondo | Accento | Note |
|---|---|---|---|
| Landing | dark-water hero/download invariato (`#00161D`/`#05232B`); bande chiare su **canvas `#FFFFFF`** | coral fill + onAccent | Banda operatori: resta banda chiara nel ruolo (posizione/contenuto invariati); la superficie migra `#F1FBFF`→`#FFFFFF` come tutte le bande chiare — dichiarato, non nascosto |
| Dashboard light | canvas `#FFFFFF`, inset `surfaceSoft` | coral fill; testo `#D62F00` | Modalità densa invariata nella sostanza (§4 di 02) |
| Dashboard dark / app dark | token dark esistenti §1.3 | coral; testo-accent `#FF7A55` | Nessuna «assenza di dark» copiata da Airbnb web |
| App light (target) | canvas `#FFFFFF` | coral | Migrazione successiva: questa fase non tocca codice app; il tema sunlight esistente resta eccezione app invariata |

---

## 7) Decisioni D2/D3/v2 superate da Airbnb (esplicito)

1. **Fraunces (serif editoriale) fuori** — v2 lo approvava per h1/h2
   landing e h1 dashboard. Sostituito da Plus Jakarta Sans unica, anche nei titoli
   pagina dashboard (sans 600). Mai entrato in codice: sostituito in fase
   di documento.
2. **Display grandi fuori** — clamp landing 38–64px/32–48px e ruoli
   display Barlow Condensed (landing) e 38/30px (app) sostituiti dalla
   scala modesta 28/22/20. Barlow Condensed esce dal target web.
3. **Action D2 `#CE421D` + bianco fuori** — sostituita da
   `accentFill #FF7A55` + `onAccent #10202A` (6.47) e testo chiaro
   derivato `#D62F00`. Le misure §0 della v2 su `#CE421D`/`#F3FAFA` sono
   superate e non si riusano.
4. **Ground/water D2 fuori** — `#F3FAFA`/`#E7F2EE` (dashboard) e
   `#F1FBFF` (bande landing) sostituiti da canvas `#FFFFFF` e
   `surfaceSoft #F7F7F7` in web light.
5. **Raggi esistenti fuori** — scale web app 10/14/18/26, landing
   control14/card18/sheet26, dashboard `--radius 10px` sostituite da
   8 / 14 / 20 / full (+cerchi icona).
6. **Ombre esistenti fuori** — elevation su card sostituita da baseline
   piatta + unica ombra a tre strati tinta-ink solo su flottanti;
   listing card senza ombra (anche in hover).
7. **Hairline aqua fuori come confine** — `rule #D7EAF0`/`#16414C`
   restano solo decorativi storici; i divisori decorativi target sono
   grigi (`#DDDDDD`/`#EBEBEB`), i confini interattivi sono i token
   misurati §1.

**Non superate (restano, confermate):** dark-water landing hero/download;
banda operatori chiara come banda; JetBrains Mono solo dashboard/app per
numeri tecnici; bordi interattivi sempre visibili ≥3 (ink3 chiaro,
`#3E7280` dark con limite inset); ReadinessBanner a 3 livelli con coppie
app; `KpiCard` = DataTile; sort tabella da tastiera; fallback foto
(satellitare siti / tipografico centri); divieto dati inventati;
SEO/performance invariate.

---

## 8) Verifica (rimando)

La checklist misura-per-misura è in `REDESIGN-WEB/02-modalita.md` §E
(contrast ricalcolati su render, audit font/raggi/ombra, tnum landing,
search pill, foto meta-sotto, dashboard completa). Nessun valore di
questo documento va in codice finché quella verifica non è eseguita
sulle superfici reali.
