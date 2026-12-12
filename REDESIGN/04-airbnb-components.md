# 04 — Componenti Airbnb (mobile, branch redesign-airbnb)

> Fase componenti sulle superfici già ridisegnate. Fonte #1: `03-direzione-finale.md`
> (una sans, canvas bianco, corallo `#FF7A55` con `onAccent #10202A`, raggi 8/14/20/full,
> una sola ombra a 3 strati). Pattern citati da `riferimenti/airbnb-design-analysis.md`
> e `airbnb-design-system.md`. Regola dura della fase: **niente nuove query/provider,
> niente contenuto inventato** — ogni componente sotto usa solo dati già caricati
> dalle superfici in scope; dove il dato multiplo non esiste, il componente degrada
> o è dichiarato saltato.

## 1. PhotoCarousel — carosello foto con dots e frecce

- **Pattern Airbnb:** property-card photo carousel — swipe, dot indicators 12px sopra
  il bordo inferiore, frecce circolari 32px centrate verticalmente
  (airbnb-design-system §4 Image Treatment; analysis: property-card + icon-button-circle 32px).
  Adattamento 03 §3: cerchio visivo 32px, hit area ≥48px; cerchio bianco sempre
  (ink `#08262E` su bianco = 15.82 PASS, indipendente dal tema).
- **Componente:** nuovo `core/widgets/photo_carousel.dart` (`PhotoCarousel`), riusato
  in 3 superfici. API minima: `urls`, `semanticLabel`, `cacheWidth`, `fit`,
  `initialIndex`, `onPageChanged`, `itemBuilder` (override pagina, es. zoom),
  `errorBuilder`. Nessuna query propria.
- **Degrado (contratto):** URL vuoti → nulla; **1 URL → foto singola, zero dots,
  zero frecce**; ≥2 URL → PageView + dots (attivo bianco pieno, inattivi 45%,
  ombra leggera per leggibilità su foto chiare) + frecce (disabilitate a inizio/fine).
  Animazione freccia con `AppDurations.base`/curva standard, `jumpToPage` a
  reduce-motion attivo.
- **Superfici e dati reali:**
  - `PhotoViewer` (album viaggio, le mie foto): liste reali già passate dai caller
    (`urls`/`initialIndex`) → **multi-foto vero**: swipe/dots/frecce attivi,
    pinch-zoom `InteractiveViewer` conservato per pagina, contatore AppBar
    sincronizzato via `onPageChanged`.
  - Dettaglio sito (hero): `SiteHero.url` è **singola** (la cascata
    `fetchHero` restituisce solo la prima foto sighting/species/catalogo);
    `ParallaxHeroPhoto` riceve `imageUrls` ma con 1 URL segue il percorso
    singolo identico a prima (stesso `CachedNetworkImage`, scrim, parallax).
    **Nessuna foto inventata** (niente satellite come seconda slide).
  - Dettaglio centro (cover): `Operator.coverUrl` è **singola** → degrada a
    singola foto con gli stessi `cacheWidth`/error-shrink di prima.
  - Banner landing: fuori scope, non toccato.
- **Stati:** loading/error = placeholder/glyph di `AppNetworkImage` (o builder
  del caller); empty = nulla; night = frecce/dots bianchi su foto (invariati),
  pagina via `itemBuilder` invariata.
- **Token:** raggio lo impone il contenitore esistente (hero/clip cover);
  cerchi `AppRadius.full`; ombra freccia leggera tinta ink (non la shadow di
  sistema: è un controllo su foto, come i controlli circolari §4 di 03).
- **Saltato (dati):** swipe visibile su hero sito e cover centro — richiede che
  il data layer esponga liste foto (`SiteHero` multipla / galleria operatore),
  assenti oggi; vietato introdurre nuove query in questa fase. Il componente è
  già cablato: appena quei dati esistono, dots/frecce compaiono senza redesign.

## 2. Tab underline (Plan/Timeline) — allineamento segmented

- **Pattern Airbnb:** category/product tab attivi con underline 2px, inattivi
  muted (analysis `product-tab-active/inactive`; system §4 Pill Tab Button).
- **Verifica:** il dettaglio sito ha **già** tab underline (fase precedente) —
  non duplicato, non toccato. Il dettaglio viaggio aveva `AppSegmented`
  (pill riempita expand) per Plan/Timeline.
- **Implementato:** `_UnderlineTabs` privato in `trip_detail_screen.dart`:
  riga di tab uguali, underline 2px ink sul selezionato (inset 12px come nel
  dettaglio sito), regola hairline `ruleOn` sotto, hit 48px, label 14/600
  selezionato · 14/500 non selezionato (stessi stili del dettaglio sito).
  `_view`, `AnimatedSwitcher`, suono toggle: invariati. **Dichiarato:**
  underline vince sulla pill perché entrambi i dettagli leggono lo stesso
  pattern tab; la pill `AppSegmented` resta per gli usi esistenti altrove.
- **Stati:** nessun loading proprio (contenuto a valle invariato);
  reduced-motion già gestito dall'`AnimatedSwitcher` esistente; night =
  `inkOn`/`ink3On` risolti dal tema (muted dark 6.27 PASS su darkGround, 03 §1.3).
- **Token:** ink `#08262E` chiaro / darkInk dark; hairline decorativa
  `ruleOn` (mai unico confine interattivo: lo dà l'underline + label).

## 3. Badge "Guest favorite"-like — verified, sotto la foto

- **Pattern Airbnb:** `guest-favorite-badge` — pill bianca full-radius 11/600
  con l'unica shadow (analysis) **ma 03 §4 diverge espressamente**: niente
  testo sopra la foto nelle card/dettaglio; il titolo del sito sta già sotto
  l'hero. Vince 03 (fonte #1): badge **sotto la foto**, nella riga meta.
- **Superficie:** dettaglio sito, blocco titolo (insieme ai badge
  difficulty/tipo già presenti).
- **Dato reale + soglia dichiarata:** mostrato **solo se** `site.verified`
  (moderatore, già nel modello) **e** `verifiedSightings >= 10`
  (`sitePublicCardProvider.verified_sightings`, provider già usato dalla tab
  Overview — stesso cache, nessuna nuova query). Label trasparente sul dato:
  `"<n> verified sightings"` + icona verified, tone `AppBadge.ok`.
  Loading/error del conteggio → badge assente (mai decorativo).
- **Stati:** night gestito da `AppBadge` (wash scuro esistente, coppia ok
  dark-type già in ui_kit); empty/loading = assente.
- **Token:** raggi via `AppBadge` (full); coppia ok 03 §1.4
  (`#0A6B47` su `#DCF3E8` = 5.62 PASS chiaro; variante dark in AppBadge).
- **Saltato:** pill bianca *sopra* la foto (conflitto 03 §4) e badge su
  dettaglio centro (nessun campo verified/rating reale su `Operator`).

## 4. Status pill dati — allineamento a AppBadge

- **Pattern:** `AppBadge` esistente è il pattern di casa (tone ok/warn/error/
  neutral, coppie misurate 03 §1.4, wash dark già in ui_kit). Nessun colore nuovo.
- **Verifica:** `booking_list_screen` mappa già stati reali
  (`confirmed→ok`, `pending_payment→warn`, `cancelled→error`,
  `refunded→neutral`, sconosciuto→neutral umanizzato) — **invariato**.
- **Implementato:**
  - `slot_rows._SlotRow`: badge capacità con tone `warn` quando il posto è
    pieno (`booked_count >= max_capacity`, dato già nel payload slot) —
    è il solo stato di attenzione reale della riga (waitlist-only).
  - `dive_log_list_screen`: "Pending sync" (dive log non sincronizzati,
    dato locale già calcolato) da neutral a `warn` — stato di attenzione.
- **Stati:** night via wash scuri di `AppBadge` (warn dark `#F2C36B` su wash,
  9.98 PASS su darkRaised, 03 §1.4); loading/error invariati (badge solo su
  dato presente).
- **Token:** solo i quattro tone esistenti; nessun hex fuori token 03.

## 5. Reservation/booking card — prezzo prima della conferma

- **Pattern Airbnb:** reservation-card (prezzo in evidenza → selettori →
  CTA primaria → breakdown) + **pattern Wise solo-trasparenza** (00-affidabilita:
  fee esplicita prima della conferma, importo finale in primo piano) tradotto
  nei token Benthyo.
- **Superficie:** flusso prenotazione `booking_create_screen` (già presente):
  nuova `_BookingPriceCard` privata sopra la CTA "Confirm booking" esistente
  (corallo invariata). Mostra `Price per seat` dal reale `price_cents`/
  `currency` dello slot già caricato, e `Total for N seats` (= prezzo × posti
  selezionati, aritmetica sui campi reali) solo se posti > 1 e prezzo > 0.
- **Gap dichiarato (nessuna invenzione):** il payload slot/booking espone
  **solo** `price_cents` + `currency` — nessun campo fee/tasse/servizio:
  **nessuna riga fee inventata**. Card nascosta se lo slot non è (ancora)
  caricato o se un pacchetto/voucher (`credit_id`) copre i posti (un totale
  in denaro sarebbe fuorviante). Gratis → "Free" via `slotPriceLabel` esistente.
- **Saltata:** reservation card sticky sul dettaglio centro — un centro ha
  **più partenze con prezzi diversi**, non esiste un singolo prezzo/CTA senza
  nuova navigazione; le righe slot mostrano già il prezzo reale per partenza.
  Nessun redesign strutturale oltre all'inserimento della card nel flusso.
- **Stati:** loading slot assente → card assente (CTA invariata); error →
  invariato (l'error card esistente resta sopra); night = `insetOn`/`inkOn`/
  `ink2On` risolti dal tema; reduced-motion: nessun movimento nuovo.
- **Token:** `AppCard` raggio panel 14 esistente, superficie `insetOn`
  (stessa delle card sea/departure della pagina), testo `inkOn`/`ink2On`.

## 6. Round 2 — skeleton tipizzati, conteggi reali, empty brandizzati

Stessa regola dura del round 1 (§§1-5, invariati): **niente nuove
query/provider, niente contenuto inventato, token chiusi** — se un dato
non è nei dati già caricati dal widget, è dichiarato saltato qui sotto.
Nessun duplicato dei componenti del round 1 (PhotoCarousel, badge
verified, underline tab Plan/Timeline, price card).

- **Pattern Airbnb richiamati:** property-card 4:3 + meta sotto la foto
  (analysis, system §4) come geometria finale che lo skeleton occupa —
  i doc non definiscono uno skeleton component, solo lazy-loading con
  placeholder (system: `loading="lazy"`, preview sfocate): qui la forma
  resta quella finale, niente layout shift, mai spinner full-screen
  nuovi. Category/product tab (analysis `product-tab-*`,
  `category-tab-*`) per hit/semantics di chip e tab. Righe lista tipo
  `amenity-row` (marker iniziale + righe label) come struttura delle
  righe skeleton.
- **Componente estratto (riuso reale ≥2):** nuovo
  `core/widgets/glass_hero_chip.dart` (`GlassHeroChip`) — la pill
  traslucida su hero scuro (bianco 16%, stadium, icona + label 600)
  esisteva identica come privata in `dive_log_list_screen` (×2:
  Import/Export) e `trip_list_screen` (×1: Bookings): ora un solo
  componente, hit già corretta a ≥48px (`ConstrainedBox` + Semantics
  button/label — prima il Padding verticale 8px dava ~34px).
  Gli skeleton restano privati per superficie: le forme finali differiscono
  (thumb 64px sito, tile 116px specie, stamp data 56px viaggio, card
  recent 130×112 profilo) — condivide già il primitivo `SkeletonBox`/
  `ShimmerSkeleton` o `AppSkeleton` di ui_kit (§6 sotto).
- **Skeleton, due idiomi di casa:** `AppSkeleton` (skeletonizer in
  ui_kit) dove oggi c'era spinner o vuoto (`explore_directory`,
  `trip_detail` ×2, `profile` badges/recent); `ShimmerSkeleton` +
  `SkeletonBox` tipizzati dove lo shimmer già esisteva (grid specie,
  righe dive-log, righe trip-list). Nelle subtrees `AppSkeleton` le
  stringhe dummy sono solo pittura (bones del skeletonizer) e sono
  sotto `ExcludeSemantics`.

### 6.1 Explore directory (`explore_directory_screen.dart`)

- **Skeleton:** prima non c'era (sezioni assenti finché i dati non
  arrivavano → bianco sotto la ricerca). Ora `_DirectorySkeleton`
  privato, mostrato solo a query vuota, nessun dato yet e
  `sitesAsync/savedAsync.isLoading`: card foto 220×246 (come `_NearbyCard`)
  + 3 righe sito (thumb 64 + 3 righe meta + pill). Errori invariati
  (card "Couldn't load the catalogue" esistente, retry esistente).
- **Conteggi chip/tab — già reali, nessuna modifica:** i due tab Nearby
  sono `AppSegmented` con `'Sites · n'` / `'Centres · n'` sulle liste
  già caricate e filtrate in loco; contatori reali anche nel kicker
  Saved (`Bookmarks · n`) e nel trailing Best (`n`). Nessun altro chip
  filtro in superficie (il chip "Map" è navigazione, conteggio senza
  senso).
- **Empty:** il no-match ricerca (icona + testo) diventa `EmptyState`
  esistente con Nudi `think`, titolo invariato e CTA "Clear filter" =
  l'azione clear già presente nel campo. `_EmptyLine` dei tab Nearby
  resta: è un empty interno a sezione (area tab 246px), un `EmptyState`
  pieno ne romperebbe il layout.
- **Hit/semantics (fix meccanici):** "See all" dell'header Nearby era un
  `GestureDetector` su riga ~13px → target 48px + Semantics button;
  clear del campo filtro (già 48×48) → Semantics "Clear filter".

### 6.2 Species browser (`species_browser_screen.dart`)

- **Skeleton:** `_LoadingGrid` esisteva (6 blocchi pieni) → tipizzato
  come `_SpeciesTile`: blocco foto 116px + due righe testo, stessa
  `mainAxisExtent` 190 della griglia caricata.
- **Conteggi taxon — SALTATI (gap dati):** i gruppi taxon derivano solo
  dalla pagina caricata (`all`, paginato 50/search subset): un conteggio
  per gruppo sarebbe un conteggio-di-pagina etichettato come totale.
  Nei dati caricati esiste il totale catalogo
  (`speciesCatalogueCountProvider`, già usato dalla collection card,
  non per-gruppo) — nessun totale per taxon senza nuova query.
  Saltati anche i conteggi All/Seen/To-find (ambiti misti:
  query/pagina/life-list). GAP segnalato, chip invariati.
- **Empty:** il testo centrato seen/unseen diventa `EmptyState` con
  Nudi (`think` per seen-vuoto, `hello` per "tutto già visto"), testi
  esistenti conservati (seen: titolo+sottotitolo spezzati); anche
  l'empty lista esistente passa da icona a Nudi `think` (stessa CTA
  "Identify from photo"). Nessun cambio di copy/logica filtri.
- **Hit/semantics:** `_TaxonStrip` alta 46px troncava il target 48 del
  chip → 54px (padding 6 + 48) + Semantics button/selected/label per
  chip (come già `_FilterPill`, che era già ≥48 via `AppChip`).

### 6.3 Dive log list (`dive_log_list_screen.dart`)

- **Skeleton:** le 6 righe shimmer esistenti (blocco pieno h92) →
  tipizzate come `_DiveLogRow` (righe data/sito/meta + cifra profondità
  a destra). Nessuno skeleton "featured" separato: l'hero stats è già
  reso subito (con zeri durante il load — comportamento preesistente,
  non toccato).
- **Chip sort — hit corretta:** il figlio del `PopupMenuButton` è un
  `AppChip` senza `onTap`, quindi senza il wrapper hit-48 di `AppChip`
  (passare un `onTap` finto romperebbe il popup). Fix meccanico:
  `ConstrainedBox(minHeight: 48)` sul child del popup. Semantics già
  presenti: tooltip "Sort dives" del `PopupMenuButton` + label del chip.
- **Empty:** già `EmptyState` + Nudi + CTA "Log your first dive" e
  `_NoMatches` con Nudi + "Clear search" — verificati, invariati.

### 6.4 Trips list + detail (`trip_list_screen.dart`, `trip_detail_screen.dart`)

- **Skeleton lista:** i 4 blocchi shimmer h88 → tipizzati come
  `_TripCard` (stamp data 56×52 raggio 13, righe nome/date/region,
  cifra notti).
- **Skeleton dettaglio:** `AsyncValueWidget` senza `loading:` mostrava
  lo spinner di default → `_TripDetailSkeleton` privato (header,
  blocco featured 150px mappa/recap, riga tab 48px, 3 righe stop) via
  `AppSkeleton`. Anche lo spinner della tab Timeline
  (`CircularProgressIndicator` in `_TimelineTab`) → 3 righe dummy via
  `AppSkeleton` riprendendo `_TimelineRow`. Stati error/empty/delete
  invariati.
- **Status pill — verifica, nessuna modifica logica:** la lista viaggi
  non ha pill di stato. Nel dettaglio, "Leader" è già `AppBadge` con
  token (neutral); waiver/medical sono testo `Kicker` con ✓/— **e**
  parola (mai solo colore, 03 §1.4): convertirli in badge warn/ok
  allargherebbe la riga crew (nome + badge + stato) e cambierebbe copy
  — saltato, coerenza token verificata senza cambi. Nessuna pill
  warn/ok inventata per stati non presenti nei dati.
- **Hit/semantics:** underline tab Plan/Timeline già 48px + Semantics
  (round 1 §2) — verificati. Fix: il remove-stop di `_StopRow` era un
  `GestureDetector` con padding 6 (~30px) → target 48×48 + Semantics
  "Remove stop". `AppChip` "Share recap"/"Add stop" già ≥48.

### 6.5 Profile (`profile_screen.dart`)

- **Skeleton badges:** `AsyncValueWidget` senza `loading:` (spinner
  default) → `_BadgesSkeleton` (3 pill h34 come i chip caricati) via
  `AppSkeleton`; empty badges esistente invariato.
- **Skeleton recent:** la sezione spariva finché gli stats non
  arrivavano (nessuno spinner) → header + 3 card 130×112 speculari a
  `_RecentDiveCard`, mostrati solo con
  `statsAsync.isLoading && stats == null`. Le sezioni link (`_NavItem`)
  sono sincrone: nessuno skeleton necessario. Banner impact in loading:
  saltato (sezione opzionale; riservarle spazio a ogni load lampeggerebbe).
- **Badge streak — verificato, nessuna modifica:** la pill è renderizzata
  solo se `streakDays > 0` (`_ProfileHeader`); con stats non ancora
  caricati vale 0 e la pill è assente — "0-day streak" non viene mai
  mostrato. Il dato resta nullable a monte (`stats?.streakDays ?? 0`).

### 6.6 Gap / rischi residui round 2

- **Conteggi taxon specie:** serve un totale per gruppo dal data layer
  (oggi solo pagina caricata + totale catalogo) — fuori scope (niente
  nuove query in questa fase).
- **`AppSegmented` in ui_kit (fuori scope):** nella variante expand la
  cella gesturale è alta 42px (48 includendo il padding esterno della
  pill) e non espone Semantics selected/button: tocca i tab Nearby
  dell'explore. Segnalato, non toccato (file condiviso non in scope).
- **ActionChip badges (profilo):** chip Material di default; target
  tappabile effettivo da verificare su device — non modificato per
  non alterare il Wrap (un wrapper 48px centrato allargherebbe le righe).
- **Golden:** nessun test esistente pompa queste 5 superfici (grep sui
  nomi in `test/` = 0 match) → nessuna rigenerazione eseguita e attesa
  necessaria. Cambi visivi attesi alla prossima cattura: hero chip più
  alti (hit 48, fondo stadium 48px), strip taxon +8px, riga stop con
  remove a 48px, skeleton al posto di bianco/spinner nelle fasi di load.
  Verifiche eseguite: `dart analyze` sui 7 file toccati = 0 nuovi
  warning/errori (8 info preesistenti in `profile_screen.dart`, invariati);
  `flutter test --no-pub` widget/contrast/site_hero/photo_carousel +
  empty_state/async_value = tutti verdi.

## Non-scope / non regredito

Cascade foto `site_hero.dart` invariata (stesso ordine fallback, stessa
attribuzione); back unico `AppIconButton.back` invariato; tab bar flottante
e sheet mappa invariati; listing card 4:3, search pill mappa, titolo sotto
hero, host-card centro: invariati. Nessun provider/API/navigazione/copy
esistente modificato (solo: label badge §3 generata dal conteggio reale,
righe prezzo §5 dai campi reali). Round 2 (§6): nessun provider/logica/
navigazione/copy esistente modificato — solo skeleton tipizzati negli
stati vuoti/spinner, empty brandizzati con testi esistenti, un chip
condiviso estratto e fix meccanici hit/semantics.
