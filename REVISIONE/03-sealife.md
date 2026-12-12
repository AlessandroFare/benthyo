# 03 — Sea life (browser, dettaglio, feed) (Fase 3, sola unità Sea life)

> Scope: i 5 file in brief (`marine_life_screen.dart`,
> `species_browser_screen.dart`, `species_detail_screen.dart`,
> `similar_species_carousel.dart`, `sightings_feed_screen.dart`) + questo
> report. Nessun commit, branch `revisione-redesign` invariato. Fonti:
> `REDESIGN/03-direzione-finale.md` (fonte #1, nessun valore token cambiato),
> `01a-unslop.md`, `01b-polish.md`, `01cd-copy-coerenza-motion.md` (solo
> finding Sea life/feed/dettaglio), `02-momenti.md` (S5/S6),
> `03-trasversali.md` (già applicato, non rifatto: spinner ritardato in
> `AsyncValueWidget`, sistema `AppSkeleton`, press 0.92 nei core, gate
> transizioni pagina e fade di `AppNetworkImage`). Metodo: lettura dei tre
> SKILL.md (`charles-unslop`, `charles-polish`, `charles-ux-animation` in
> `scuba\.agents\skills\`, nessuno script/pacchetto eseguito), passate
> unslop 1–9 con precedenza ai token 03, polish stati/dettagli, ux-animation
> solo dove c'era una decisione di motion. Override applicati: hit ≥48dp,
> bordi/focus ≥3:1, nessun contenuto inventato (conteggi solo da dati già
> caricati). Regola foto utente rispettata e non toccata: feed = foto
> sighting (`photoUrls.firstOrNull`) poi specie; dettaglio/carousel =
> cascata specie (`displayImageUrl` own→congener→family→thumb).

## Finding Fase 1 di questa superficie (estratti)

Da `01-audit.md` (top-20 pertinenti): #1 loading disciplinato (skeleton
dove manca), #8 label vere nelle ricerche, #13 un sistema skeleton, #17
skeleton dettaglio specie, #19/#20 in parte (empty con CTA, reduced-motion
residuo sul fade foto).

Da `01a-unslop.md` §6 (Sea life browser+dettaglio): eyebrow ridondante
"FIELD GUIDE · SPECIES" sopra "Sea life" (`marine_life_screen.dart:46`);
"Species of the day" con testo bianco sopra la foto, vietato nelle card da
03 §4 (`species_browser_screen.dart` `_SpeciesOfTheDay`); card locked con
lucchetto in pill + foto B/N, stato detto due volte; "9 / 9,978" in
formato misto vs "9 species on your life list" (`_CollectionCard`); tile
placeholder con monogramma "AL" per specie senza foto; icona custom in
tile azzurra nel box "Where to find it"; chart stagionalità con 12 label
mesi compresse a 390px (widget fuori scope, v. Residui). Trasversali
pertinenti: placeholder prolissi come label (tips #11, qui
`species_browser_screen.dart:414`), everything boxed (3 stat card del
dettaglio), pill attiva/passiva quasi identiche, tab bar che copre
l'ultima riga (già mitigato da spacer 116 browser / padding 104 feed
embedded: verificato). Lente laws: cognitive load sul dettaglio (12 mesi
+ 3 box bordati).

Da `01b-polish.md` (Sea life score 5): **high** — dettaglio specie con
spinner a tutto schermo ancora presente a 5s, nessun skeleton;
**medium** — card browser senza foto piatte con iniziali e lucchetto che
non si spiega da sé; titoli tronchi nel browser ("Mosaic Longarm Oct…") e
nel feed ("Pacific chupare whi…"); motion: fade-in foto 200ms non gated,
stagger liste (cap esistente). Mappa stati: browser/feed già con skeleton,
errore+retry ed empty dedicati; dettaglio senza `loading:`.

Da `01cd-copy-coerenza-motion.md`: A4.2 date UI in tre formati (feed
`d MMM yyyy` maiuscolo vs riga sighting del dettaglio nel formato
numeric gg/mm/aaaa); B.4 skeleton ×3 sistemi (browser/feed già migrati a
`AppSkeleton` dalle trasversali, dettaglio e carousel senza skeleton
tipizzato); C9 enter lista mobile lungo per la frequenza (`ui_kit`
`.enter()` 280ms + stagger, già cappato a order≤8 e gated: usato dalle
tile browser).

## Correzioni applicate, per passo unslop

### 1. Copy
- Ricerche con label vera (tips #11): browser `hintText: 'Search or
  identify species'` → `labelText: 'Search species'`; feed
  `hintText: 'Search species or dive site'` → `labelText: 'Search species
  or site'`. Entrambe `floatingLabelBehavior: never` come la ricerca mappa
  già corretta in Explore: la label resta nella pill a una riga, è la
  stessa parola dell'hint nel ruolo giusto, e resta lo nome accessibile
  del campo dopo che si digita (l'hint spariva).
- Microcopy di stato minima, solo etichette di azione già presenti nel
  prodotto: CTA empty 'Log a dive' (route quick-log esistente), 'Show all
  species' (reset filtro/taxon già in stato), 'Clear search' (stessa
  logica del tasto clear già nel campo). Nessuna frase nuova.
- Conteggi taxon/filtri **non aggiunti**: le chip oggi non espongono
  conteggi e nessun conteggio falso era mostrato (`_CollectionCard` con
  `total == 0` in loading mostra solo il conteggio seen, nessun "9 / 0");
  un conteggio dai dati caricati descriverebbe la pagina corrente, non il
  catalogo, e leggerebbe come totale. Scelta dichiarata, non omissione.

### 2. Layout
- Feed: titolo specie da 1 a 2 righe (`_SightingCardContent`, altezza
  card libera). La tile browser resta a 1 riga: l'estent fisso 190 la
  impedisce senza ridisegno (v. Residui).
- Nessun altro spostamento: skeleton a misura del contenuto finale
  (passo 7).

### 3. Spacing
- Nessun valore spostato. Verificati gli spazi riservati sotto la tab bar
  flottante (browser 116, feed embedded 104): già presenti.

### 4. Type
- Nessun cambio. Verificato da codice: i conteggi Sea life non sono più in
  mono (display Jakarta da token 03), i caps restanti sono micro-label
  ≤12px (kicker, "YOUR COLLECTION", label delle fact card a 10px).

### 5. Colour
- Nessun cambio di token. Verificato: il bordo della pill di ricerca
  (`ruleOn`) risolve in `colorScheme.outline`, che il tema mappa sul token
  misurato `outlineInteractive` (≥3:1, 03 §1) — nessun bordo interattivo
  sotto soglia in questa superficie; le coppie di contrasto testo sono
  quelle già misurate PASS in 01b (controlli passati, nessun finding).

### 6. Icons
- Nessun cambio di set. Il bottone gallery delle chip-filtro riceve
  semantics dal suo tooltip esistente (passo 7).

### 7. Details (stati, hit, semantics, retry)
- **Dettaglio specie senza spinner pieno**: `loading:` tipizzato
  `_SpeciesDetailSkeleton` — hero 330dp reale + riga chip (24dp) + tre
  fact card (72dp) + blocco stagionale (88dp), tutto in `AppSkeleton`,
  `ExcludeSemantics`. Un caricamento oltre 1s mostra ora la forma della
  pagina, non lo spinner di default (finding high di 01b / audit #17).
- **Skeleton allineati a `AppSkeleton` ovunque mancassero o fossero blob**:
  feed — via il blocco unico h120, dentro la forma della card vera (thumb
  56dp + righe titolo/meta, h76, padding 10); carousel similar — prima
  nessuno skeleton (spinner di default): header + tre card 140×156 a
  misura, in `ListView` orizzontale come il carosello vero. Il browser era
  già allineato dalle trasversali (`_LoadingGrid` 116+righe, extent 190):
  verificato, non toccato.
- **Retry provider-aware**: browser — `_refreshCurrent()` invalida il
  provider realmente a schermo (search se `_query` non vuoto, seen se
  filtro Seen senza query, altrimenti catalogo paginato), usato sia da
  `onRetry` sia dal pull-to-refresh; prima `onRetry` invalidava sempre il
  catalogo, quindi su Seen/search non riparava nulla. Feed: già
  provider-aware (search/feed) — verificato, non toccato. Dettaglio: già
  `invalidate(speciesProvider(id))` — verificato. Carousel: aggiunto
  `onRetry` su `similarSpeciesProvider(speciesId)` (il provider assorbe
  già quasi tutti gli errori in lista vuota; il retry chiude il caso
  throwing residuo).
- **Semantics su tile e controlli** (nome+latino+stato in una label sola,
  contenuto escluso per non doppiare):
  - tile specie: `"Nome, Nome latino. On your life list."` /
    `"Not on your life list."` — il lucchetto è ora detto anche a chi non
    lo vede (finding medium 01b); dedupe se nome comune = latino.
  - "Species of the day": nome + latino (il latino non è reso visivo in
    quella card).
  - card similar: titolo + latino con la stessa dedupe (oggi, senza nome
    comune, SR leggeva il latino due volte: titolo e sottotitolo).
  - card feed: specie + sito/conteggio + parola di confidenza ("likely
    confidence") — lo stamp la disegna, la label la dice; il long-press
    esistente resta collegato come `onLongPress` semantics.
  - chip filtro All/Seen/To find: `button + selected + label` (prima
    solo `button + selected`, label affidata al testo figlio).
  - bottone gallery (38dp visivi): `button + label` dal tooltip.
  - chip "Report" dell'header feed: label vera "Report a sighting"
    (il testo visibile resta "Report").
  - strip taxon: già `button + selected + label` — verificata, non
    toccata.
- **Hit ≥48dp verificati, misure visive invariate**: `AppChip` cresce già
  a 48dp di hit (`ConstrainedBox minHeight 48`, pill 34/36/40 visivi);
  `AppIconButton` idem (visivo 38 del bottone gallery, hit 48); tile e
  card sono il bersaglio intero (`InkWell` su tutta la superficie).
- **Empty brandizzati con CTA dove l'azione esiste già** (vedi anche
  passo 8): già conformi e non toccati — empty asincrono browser (mascot
  think + "Identify from photo"), empty feed non-search (mascot hello +
  "Report a sighting"), "Species not found" (icon plate + "Go back").

### 8. Moment (S5/S6, solo se pertinenti)
- **S5 applicato**: gli empty filtrati del browser erano gli unici senza
  azione — filtro Seen: CTA "Log a dive" verso `/dive-logs/quick` (la
  stessa rotta dell'empty My Dives; il sottotitolo già diceva "log a
  dive"); empty da filtro/taxon: CTA "Show all species" che resetta
  filtro e taxon già in stato. Il dato reale dell'istanza è già nei
  titoli esistenti (query attiva in `"No species match …"` e
  `"No sightings match …"`): titolo e sottotitolo invariati, copy
  congelata dal brief. Feed in ricerca: CTA "Clear search" con la logica
  clear già presente nel campo (cancel debounce + clear controller +
  reset query).
- **S6 declinato**: in questi file non esiste un flusso di conferma con
  riepilogo (il successo della segnalazione vive nel flusso add,
  fuori scope); nessun flusso inventato.

### 9. Motion
- **Fade foto gated** nei 4 siti `CachedNetworkImage` diretti di questa
  superficie (foto tile browser, hero dettaglio, foto carousel, thumb
  feed): 200ms `easeOut` nominale — lo stesso pattern già in
  `AppNetworkImage` dalle trasversali — e `Duration.zero` con
  reduced-motion. Prima girava il default del pacchetto (500ms, curva
  ease-in) senza gate.
- **Stagger feed cappato a 6** (era 12×55ms + 380ms di durata): solo le
  prime sei card scalano, le altre arrivano con la sesta (ux-animation:
  stagger solo sul primo gruppo). Durata invariata (380ms esistente).
  La tile browser usa `.enter()` di `ui_kit` (cap order≤8, già gated):
  verificato, non toccato — il valore 280ms+stagger di C9 è nel core,
  fuori scope.
- Già gated e verificati: `EmptyState`, segmented core, skeleton
  (`AppSkeleton` via skeletonizer, pattern trasversali).

Non cambiati (da brief): provider, logica filtri/paginazione e selezione
del provider a schermo (solo il target di invalidazione del retry),
navigazione, copy salvo le etichette di azione sopra, meccanica
seen/unseen (grayscale+lock), cascate foto, firme pubbliche.
`marine_life_screen.dart` è l'unico file in scope non modificato: i suoi
due finding richiedono un cambio di copy (eyebrow) o un intervento nel
core (`AppSegmented`) — entrambi fuori dai limiti del brief (v. Residui).

## Punteggi

Da `01b`: Sea life browser + dettaglio + feed **5** (dettaglio specie:
spinner a tutto schermo oltre 1s).

Dopo (stima, **non misurata a schermo**: nessun runtime in questa fase —
niente TalkBack/VoiceOver, tastiera, slow-network, né screenshot
prima/dopo; le misure sono da codice e token): **6**. Motivo: chiuso il
difetto che ancorava il 5 (loading senza forma su dettaglio/carousel e
blob nel feed, retry su provider sbagliato, label assenti, semantics
mancanti, fade non gated) e allineati gli stati unhappy esistenti;
resta fuori dal 7 la verifica runtime di stati, percorsi assistivi e
paint degli skeleton, più i residui sotto (eyebrow, species-of-the-day
sopra foto, tile a una riga). Per `02-momenti` queste sono superfici
d'uso: il momento è il contenuto (foto reale + dato del taxon), nessun
elemento decorativo aggiunto.

## Verifica (esiti esatti)

- `dart analyze` sui 5 file in scope: baseline pre-modifica **0 issue**
  ("No issues found!"); dopo le modifiche **0 issue**, stessa baseline —
  nessun nuovo warning/errore (i `prefer_const`/`unnecessary_const`
  introdotti dagli skeleton sono stati corretti in fase di scrittura).
- `flutter test --no-pub` mirati (species_fallback, species_catalogue,
  species_identify, sightings_search, widget, theme_contrast,
  empty_state, async_value): **34/34 verdi**.
- `flutter test --no-pub` suite completa: **209/209 verdi**.
- Golden: **non rigenerati**. Nessun golden esistente copre queste
  superfici (gli unici `matchesGoldenFile` sono mascot, choice_cards e
  icone — invariati e verdi senza `--update-goldens`). Attesi se un giorno
  venissero creati: primo frame del dettaglio (skeleton hero+stats),
  empty filtrato browser con CTA, empty di ricerca feed con "Clear
  search", card feed con nome lungo su 2 righe, campi di ricerca con
  label never-float (visivamente ≈ ex-hint).
- Nessun `flutter run`. Formattazione: `dart format` sugli interi file
  scartato perché gonfiava il diff (file non formattati per intero, come
  in Explore); gli edit sono locali e nello stile dei file.

## Residui / proposte (non applicati, con motivo)

| Cosa | Motivo / proposta |
|---|---|
| **Ricerca browser: `setState` a ogni tasto** (`_onQuery` imposta `_typed` e ricostruisce tutta la schermata — griglia e watch inclusi — a ogni carattere; solo `_query` è debounced). Strutturale, toccato solo come proposta qui. | Proposta: estrarre `_SearchBar` in uno `StatefulWidget` che possiede controller e stato "typed" (il bottone clear è suo), propagando la query debounced invariata. Il feed non ha il problema (nessun `setState` per tasto). |
| Eyebrow "Field guide · species/sightings" ridondante sopra "Sea life" (01a Copy/Subtract) | Copy congelata dal brief (solo microcopy di stato). Proposta: rimuovere `Kicker` + `SizedBox(6)` in `marine_life_screen.dart`; il segmented sotto dice già quale tab è attivo. |
| "Species of the day" con testo sopra la foto (01a Details; 03 §4 vieta testo sopra foto nelle card) | È un cambio di layout (meta sotto la foto come le tile, altezza 152 fissa da rifare) che richiede una passata visiva; fuori dai fix meccanici del brief. Proposta separata con screenshot. |
| Tile browser: nome a 1 riga con ellipsis a extent fisso 190 (01b medium) | 2 righe ⇒ extent e skeleton da ridisegnare (~212) con verifica a schermo. Nel frattempo la semantics legge il nome intero. |
| Card locked: foto B/N + lucchetto in pill, stato detto due volte (01a) | Meccanica seen/unseen congelata dal brief (grayscale+lock non si toccano). La semantics ora dice lo stato in parole. |
| Placeholder monogramma "AL" senza foto (01a Visuals, 01b medium) | Vive in `SpeciesThumb` (core, fuori scope). Proposta: fallback tipografico nome+specie nel componente condiviso. |
| Chart stagionalità: 12 label mesi compresse a 390px (01a Spacing; laws cognitive load) | `SeasonalForecastCard` in `discovery/widgets/`, fuori dai 5 file. |
| Tre stat card bordate nel dettaglio (01a trasversale Details; laws) | Ridondanza di contenitori: richiede un ridisegno del blocco fatti, non un fix meccanico. |
| Contatore collezione detto due volte ("9 / 9,978" + "9 species on your life list", 01a Type) | Copy/layout congelati; il denominatore totale è informazione propria della riga alta. Proposta: tenere il totale solo nella riga del conteggio. |
| Formati data divergenti (01cd A4.2): header feed `d MMM yyyy` maiuscolo vs riga sighting del dettaglio `gg/mm/aaaa` | Serve un formatter UI condiviso (core/utils, fuori scope): stessa classe del fix.units esistente. |
| `AppSegmented` (expand, usato da `marine_life_screen`) senza semantics button/selected e hit per segmento ~42dp | Core `ui_kit.dart` fuori scope (stessa classe del residuo `AppChip` di Explore). Proposta: Semantics + hit 48 nel componente. |
| `AppChip` core senza ruolo button | Qui tutti i call site sono wrappati (filtro, taxon già prima, Report). Proposta: `Semantics` dentro `AppChip`. |
| Pill di ricerca browser: nessun cambio visivo del bordo a campo focalizzato (`focusedBorder: none` dentro il contenitore) | Il confine è già il token interattivo ≥3:1; uno stato di focus distinto richiede `FocusNode`/stato nella search bar. Proposta se si vuole il ring (§3 di 03). |
| Sezioni secondarie del dettaglio in errore senza retry (`_WhereToFind`, sheet "Where to find it": righe quiete) | Pattern quiet-line già accettato per le sezioni secondarie (come in Explore); un retry richiederebbe nuova logica di invalidazione hitmap/sightings. |
| Skeleton feed h76 riserva il titolo a 1 riga | Con nomi lunghi (ora 2 righe) la card cresce di ~10–14dp al load; spostamento minore, thumb ancorato. |
| Marker fuori scope: quiz / identify / picker specie (usato dal long-press del feed), raggio letterale 15 del quiz (01cd B.3) | Fuori dai 5 file per brief; da trattare nel proprio step. |

## Rischio residuo

- Semantics: le label esterne sostituiscono il testo fuso dagli
  `InkWell` (scelta voluta: una frase sola per tile/card). Comportamento
  SR e focus da tastiera **non verificati a runtime** (nessun device):
  TalkBack/VoiceOver potrebbero annunciare in modo diverso da quanto
  letto da codice.
- Skeleton mai renderizzati: paint di `AppSkeleton` su dettaglio (hero
  330 + blocchi) e carousel (ListView orizzontale sotto skeletonizer) da
  confermare a schermo; un eventuale artefatto sarebbe solo visivo.
- `labelText` never-float: forma assunta ≈ ex-hint (pattern mappa già in
  produzione), da confermare a screenshot su entrambe le ricerche.
- La CTA "Log a dive" naviga a `/dive-logs/quick` (rotta esistente,
  stessa dell'empty My Dives): eventuali guard di autenticazione sono
  del router, non esercitate qui.
