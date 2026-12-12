# 04 — Superfici di scoperta mobile in stile Airbnb (contract)

> Superfici: directory Esplora, mappa + sheet, preview sito, dettaglio sito,
> dettaglio centro. Solo presentazione: provider/logica/navigazione/copy
> invariati. Autorità: `03-direzione-finale.md` (token) > WCAG AA > pattern
> Airbnb (`riferimenti/airbnb-design-analysis.md`,
> `airbnb-design-system.md`). Accento nostro `#FF7A55` + `onSignal #10202A`
> (mai Rausch, mai bianco su corallo: 2.57 FAIL misurato).
> `app_theme.dart`/`ui_kit.dart` verificati: Plus Jakarta Sans, raggi
> 8/14/20/full già applicati; **zero letterali Barlow** nei file in scope
> (grep `Barlow` = 0 in dive_sites/operators/trips). Resta qualche
> `TextStyle(fontSize:)` senza famiglia ereditata dal tema: eredita Jakarta
> da DefaultTextStyle, non è Barlow — migrati solo quelli toccati.

Paia misurate in questa sessione (WCAG 2.x): ink/white 15.82 · ink2/white
6.44 · muted `#527378`/white 5.14 · onSignal/signal 6.47 · accentText
`#D62F00`/white 4.92 · deep `#0E7C86`/white 4.95 · chartInk2/chartPanel
9.14 · outlineInteractive/white 3.68 (solo non-testo) · coralDark `#E8603C`/
white **3.40 FAIL** testo normale (rimosso dall'overline sightings →
accentText) · white/signal **2.57 FAIL** (mai usato: icone su orb/salvato
in `onSignal`).

## Per superficie

### 1. Directory — `explore_directory_screen.dart` (listing grid)

- **Pattern:** `property-card`/`property-card-photo` +
  `guest-favorite-badge` + cuore `icon-button-circle` (analysis §Listing
  Cards; system §Listing Card: foto 4:3 raggio 14, meta sotto, prezzo/dato
  in coda). Adattamento 03 §4: meta **sotto** la foto; badge sopra foto
  solo con dato reale; nessun testo sopra la foto tranne controlli icona
  e credito Esri obbligatorio sul satellitare.
- **Azione primaria:** aprire il dettaglio sito (tap card); secondaria:
  salva/rimuovi (bookmark), filtro testuale in pagina.
- **Card (saved, 2 colonne):** foto 4:3 raggio 14, poi titolo 16/600 ink,
  riga muted 14/500 (regione · tipo), riga mono 12 (profondità ·
  difficoltà). Badge pill bianca in alto a sinistra **solo** se
  `site.verified` (dato reale del modello). Bookmark cerchio: hit 48,
  visivo 40; salvato = fill `signal` + icona `onSignal`, non salvato =
  cerchio bianco + icona ink. Altezza card da contenuto (rimosso il
  128 fisso): **2 colonne mantenute** — a ~165px il titolo 16/600 su una
  riga con ellipsis e la riga meta a una riga restano leggibili; è la
  scelta dichiarata tra le due opzioni del brief.
- **Card nearby (carosello orizzontale):** stessa struttura foto-first;
  larghezza 250→220 e altezza contenitore 150→240 per ospitare foto 4:3
  (165px) + meta senza overlay testuale. Badge = distanza reale
  (`units.distanceKm`), sightings reali in riga mono se presenti.
  Se la riga full non è ancora arrivata (niente foto/coordinate):
  fallback tipografico come prima (badge distanza + meta), niente
  immagine inventata.
- **Righe best:** thumb 42→64 raggio 14, titolo 16/600, riga muted
  regione · tipo 14/500, riga mono (profondità · difficoltà), badge
  Verified solo se `site.verified`, pill sightings reali invariata
  (ora mono 11). Bookmark con hit 48 (era ~26).
- **Stati invariati:** loading skeleton via provider esistenti (nessun
  nuovo indicatore), empty per-query ("Nothing matches…"), error con
  retry esistente (`loadFailed` + `retryAll`), refresh esistente.
- **Invariato:** cascata foto `siteCardImageUrl` (catalogo → satellitare
  con credito Esri), `AppIconButton.back` unico, bottom bar di navigazione,
  segmented Nearby/Centres, chip Map.

### 2. Mappa — `map_screen.dart` + `map_explore_sheet.dart` (search + preview)

- **Pattern:** `search-bar-pill` + `search-orb` (analysis §Search Surface;
  system §Search Bar: pill bianca full, orb circolare 48 a destra).
  Adattamento 03: pill h64 raggio full, unica ombra a 3 strati tinta ink
  `rgba(8,38,46,.02) 0 0 0 1px / .04 0 2px 6px / .10 0 4px 8px` sui
  flottanti; orb `signal` con icona `onSignal` (bianco su corallo = FAIL).
- **Azione primaria:** cercare (stesso `_searchController`/`_searchFocus`,
  debounce e filtri invariati); l'orb chiama l'esistente `_applySearch`
  sul testo corrente = stesso handler del submit da tastiera. Chip filtri
  sito-tipo invariati in logica e nel rendering scuro esistente.
- **Contenitore:** sostituisce `_GlassPanel` scuro nel solo campo di
  ricerca; il bottone filtri diventa cerchio bianco 64 allineato alla
  pill (badge conteggio accento invariato). Testo/hint su bianco:
  ink 15.82 / muted 5.14 PASS. Bordo pill: `outlineInteractive` a riposo
  (3.68 non-testo), `ink` 2px-equivalente da focus (15.82) — focus ring
  visibile. Clear ora con hit 48.
- **Explore sheet:** cascata foto e peek invariati (altezze peek/half/full,
  drag, clearance). Solo token: raggi card/thumb → 14 (`md`), titolo
  16/600 da ruolo tema, meta 13/500 (`bodySmall`), overline sightings
  `coralDark` (3.40 FAIL) → `accentText` (4.92 PASS), hit tab-switch e
  Browse ≥48 (visivi 38 invariati, box di hit 48), ombra sheet → 3 strati
  tinta ink (offset speculari per sheet dal basso).
- **Stati invariati:** hint loading/empty esistenti nel sheet, pannelli
  suggerimenti/risultati invariati.

### 3. Preview sito — `widgets/site_preview_sheet.dart`

- **Pattern:** `property-card-photo` in testa + meta sotto (03 §4).
- **Azione primaria:** "Log a dive" (invariata), secondaria "Site".
- **Cambi:** foto già in testa (cascata `siteHeroProvider` invariata):
  raggio già 14 via token; ombra → 3 strati tinta ink speculari; riga
  meta in **mono** 12/500 `chartInk2` su chartPanel (9.14 PASS);
  eyebrow/caption da ruoli tema; bottoni raggio 8 (`sm`, token CTA 03),
  bordo secondario → `outlineInteractiveDark` (3.06 su raised PASS
  non-testo; era `chartRule` decorativa); hit maniglia drag 24→48 e
  close 48 espliciti.
- **Invariato:** cascata foto, sezioni dati (soundings, ruler, condizioni,
  clima, correnti), clearance `BottomPadding`, docked/sheet modes.

### 4. Dettaglio sito — `dive_site_detail_screen.dart`

- **Pattern:** listing detail (analysis §Listing Detail: titolo sobrio
  `display-lg` 22px sotto la foto; system: hero → titolo → sticky bottom
  bar mobile con CTA + dato). Nessun `rating-display` 64px (03 §2).
- **Verifica stato attuale:** titolo **in overlay** sulla hero
  (`ParallaxHeroPhoto`, 40px bianco su scrim). Dichiarato e corretto
  entro scope: titolo+subtitle+tag escono dall'overlay e diventano
  blocco sobrio **sotto** la foto (titolo ruolo `displayMedium` 22/600,
  subtitle 14/500 muted, tag come `AppBadge` su fondo pagina). La hero
  foto e la sua cascata (`siteHeroProvider`) restano identiche;
  `ParallaxHeroPhoto` (fuori scope) riceve titolo vuoto.
- **Tab:** da pill piena a **underline 2px** (`product-tab-active`/
  `category-tab-active`): indicatore 2px ink su riga hairline nel
  contenitore pinnato, label selezionata 14/600 ink, non selezionate
  14/500 muted (5.14 PASS). Navigazione tab e `DefaultTabController`
  invariati.
- **Sticky bar:** già presente (`_SiteActionBar`, CTA corallo "Log a
  dive here" + scorciatoia foto): aggiunta hairline superiore
  `ruleOn` + ombra flottante 03 speculare. **Nessun prezzo**: nessun
  campo prezzo esiste sul modello sito — niente dato inventato.
- **Stati invariati:** `AsyncValueWidget` con retry, empty "Site not
  found", skeleton esistenti nelle tab; back unico `AppIconButton.back`
  (dark) sulla hero; clearance bottom (`minimum: 104`) invariata.

### 5. Dettaglio centro — `operator_detail_screen.dart` (host card)

- **Pattern:** `host-card` + `reservation-card`/`amenity-row` (analysis
  §Listing Detail; system §Experience Host Card: cover + monogramma
  overlapping, righe icona+label chiuse da hairline).
- **Azione primaria:** messaggi al centro (CTA invariata in copy, icona,
  logica e ruolo `deep`); prezzo posti già visibile pre-conferma nelle
  righe partenza (vedi §6).
- **Cambi:** cover `metadata.cover_url` già presente (16:9, raggio 20);
  **monogramma/logo overlapping** introdotto solo quando la cover esiste:
  cerchio 56 a cavallo del bordo basso della cover (logourl reale da
  `Operator.logoUrl` se presente, altrimenti iniziale come in
  `_CentreRow`), ring bianco 3px. Senza cover resta l'intestazione
  tipografica esistente (nessun pattern overlapping preesistente in
  questa schermata da conservare).
  Pannello contatti: righe `amenity-row` con **hairline inferiore** su
  ogni riga, testi da ruoli tema, **riga intera tappabile** (prima solo
  il testo) con hit ≥48, semantica bottone con label. Foto update:
  raggio 13→14, label semantica foto su cover e update.
- **Stati invariati:** loading/error/empty esistenti (`AsyncValueWidget`,
  testi quiet per partenze/update non disponibili), claim/follow invariati.

### 6. Trasparenza prezzi (pattern Wise) + trip

- **Prezzo pre-conferma:** esiste già — ogni riga partenza mostra
  `slotPriceLabel(price_cents, currency)` (`SlotRows`, fuori scope,
  invariato) prima del tap che apre `/book/<slotId>`.
- **Gap dichiarato:** nessun campo fee/servizio/totale esiste nei dati
  booking (`grep fee|service` in `features/bookings` = 0 campi): nessun
  breakdown inventato; un breakdown vero richiede campi provider/API,
  fuori scope presentazione.
- **Trip detail:** nessun prezzo, nessun acquisto (pianificatore
  personale): il pannello sticky **non serve** — file non toccato,
  azioni inline invariate. Segnalato come da brief.

## Accessibilità

- Hit ≥48 su: bookmark (card e righe), orb ricerca, clear, filtri,
  tab sheet + Browse, maniglia preview, close preview, righe contatto
  (ora ≥48 di padding), chip esistenti (già via `ui_kit`).
- Etichette foto: nessun `semanticLabel` in `AppNetworkImage` (verificato:
  parametro assente; file fuori scope) — `Image.network(semanticLabel:)`
  su foto directory/sheet già con `Image.network`, `Semantics(image:true)`
  su cover/preview (`AppNetworkImage`). Bookmark/orb/contatti: `Semantics`
  button con label e stato salvato.
- Focus ring: bordo ink sul campo mappa a focus (15.82 PASS); i controlli
  `GestureDetector` di `ui_kit` restano senza anello di focus da tastiera
  (residuo già dichiarato in `04-mobile-airbnb.md` §Resta/4, fuori scope).
- Reduced motion: i nuovi stati non aggiungono animazioni; `PressScale`
  esistente invariato.

## Cosa resta invariato (checklist)

Cascate foto `site_hero` (catalogo → sighting → specie → satellitare,
credito), peek sheet e altezze, clearance bottom bar (`BottomPadding`),
back unico `AppIconButton.back`, controller/filtri/debounce ricerca,
provider, navigazione, copy, stati loading/empty/error con retry esistenti,
prezzo slot via `SlotRows`.
