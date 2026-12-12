# 03 — Residui (Fase 3, ultimo giro: superfici fuori dalle unità principali)

> Scope eseguito: solo i 10 file in scope del brief + questo report. Nessun
> commit; branch `revisione-redesign` invariato. Nessun `flutter run`.
> Fonti: `REDESIGN/03-direzione-finale.md` (fonte #1, valori token non
> cambiati), `01-audit.md`, `01a-unslop.md`, `01b-polish.md`,
> `01cd-copy-coerenza-motion.md`, `03-trasversali.md` (reduced-motion,
> skeleton unico `AppSkeleton`, press 0.92 core già fatti).
> Override applicati dove pertinente: hit ≥48dp, bordi/focus ≥3:1 (nessun
> bordo interattivo sotto soglia trovato in scope: i temi danno già
> `minimumSize` 48 a `TextButton`/`IconButton`/`FilledButton`, `app_theme.dart:540-580`).

## Cosa resta APERTO dopo questo giro (per Fase 4 critica/Gate)

1. **Semantics di ruolo nei componenti core** (`ui_kit.dart`, fuori scope):
   `AppChip`/`AppGhostButton`/`AppCta`/`AppCard` usano `GestureDetector`
   senza ruolo `button` (proposta già in `03-sealife.md` Rimandati). Qui sono
   stati avvolti solo i call-site con stato da esporre (chip slot,
   chip partecipante) e le tile senza testo (foto/video); il fix sistematico
   nel componente resta aperto.
2. **`AppSegmented` senza `selected` semantics** (core, già in
   `03-sealife.md` Rimandati): hit per segmento verificato 48
   (`ui_kit.dart:695`), manca solo lo stato esposto a SR.
3. **Skeleton mancanti su quiz e dettaglio badge**: resta lo spinner di
   default di `AsyncValueWidget` (già disciplinato 300ms/500ms dalle
   trasversali). Uno skeleton tipizzato lì è un blocco dummy nuovo, non una
   sostituzione 1:1: decisione Fase 4.
4. **`CachedNetworkImage` senza `memCacheWidth`** (non `Image.network`,
   nessun finding Fase 1 dedicato): hero quiz e identify a larghezza
   infinita (nessun valore 1:1), thumb 40 identify, immagine 128
   badge-detail. Ottimizzazione cache da decidere in Fase 4.
5. **Colori oro letterali in `badge_detail_screen.dart`** (`0xFFF7C75A`,
   `0xFF3D2B02` ×2): nessun token esistente equivalente; sostituirli
   richiederebbe un token nuovo o cambierebbe la resa — fuori regola
   «mai valori nuovi» di questa fase.
6. **Golden attesi, non rigenerati**: i cambi raggio (15→14/8, 13→8, 6→8,
   10→8, 22→20) alterano i pixel di queste superfici; nessun golden test
   referenzia queste schermate (in `test/`: solo `booking_slot_helpers_test`
   unit, `species_identify_test` sui provider, contrast/widget/async).
   Skeleton e semantics sono invisibili a riposo una volta caricato.
7. **Fuori scope non toccati** (marker, non valutati qui): `trip_album`
   residues (es. `circular(15)` a `trip_album_screen.dart:203`), social,
   gear, medical, operators — restano per il loro step.
8. **Semantics mai esercitate su device/SR reale**: i wrap seguono il
   pattern già usato in `03-sealife`/`03-profile` e sono verificati da
   codice + analyze + test esistenti, non da lettura schermo.

**Conteggi:** 23 interventi corretti (dettaglio per file sotto); 0 file
fuori scope toccati; `species_identify_providers.dart` non toccato
(nessun campo esistente serviva: le etichette semantics aggiunte derivano
da stringhe già visibili nelle schermate).

## Metodo (grep mirati, solo sostituzioni 1:1 con token/ruoli esistenti)

Pattern cercati sui 10 file: `Color(0x…`, `Colors.`, `fontFamily:` con
stringa letterale, `Image.network` senza `cacheWidth`,
`BorderRadius.circular(<numero>)`, `CircularProgressIndicator` nudi,
`IconButton`/`GestureDetector`/`InkWell`/`TextButton` per hit+semantics,
animazioni locali (`Animated*`, `Duration(milliseconds:…)`).

Esiti trasversali verificati senza modifiche:

- **Famiglie tipografiche letterali residue: nessuna** nei 10 file (nessuna
  stringa `fontFamily:`, nessun `GoogleFonts` nei file feature). L'unico
  `fontFamily: monoFont` (REF booking, `booking_list_screen.dart:373`) è il
  token nel ruolo tecnico corretto. Le taglie `TextStyle(fontSize:…)`
  letterali restano: nessun ruolo `textTheme` è equivalente 1:1 (es. il
  24/700 del quiz sta tra `headline*` 22-20/600 e display 28/600), quindi
  sostituirli cambierebbe la resa — segnalato per file, non toccato.
- **Animazioni locali non gated: nessuna** nei 10 file (nessun
  `Animated*`/`Duration` locale; `.enter()`, fade foto `AppNetworkImage` e
  fade `AsyncValueWidget` sono già gated in core dalle trasversali).
- **Hit <48dp: nessuno trovato** dopo verifica file per file (dettagli sotto).

## Finding per file

### `lib/features/species/species_quiz_screen.dart` — 1 corretto

| Esito | Finding | Nota |
|---|---|---|
| Corretto | Raggio letterale 15 fuori scala 8/14/20 (`:116`, 01cd B.3) | → `AppRadius.md` (14), peso photo-card; era il marker lasciato da `03-sealife.md` per questo step |
| Rimandato | `CachedNetworkImage` hero 200dp a larghezza infinita (`:117`) senza `memCacheWidth` | Larghezza non nota a compile-time: nessun `cacheWidth` 1:1 |
| Rimandato | Nessuno skeleton: spinner di default `AsyncValueWidget` | Query singola limit-30 + spinner già ritardato/tenuto (trasversali): skeleton = blocco dummy, vedi Aperti §3 |
| Rimandato | Empty testuale piatto (`:78-80`) | `EmptyState` richiederebbe scelta icona/struttura: non meccanico 1:1 |
| Verificato | Hit: `AppGhostButton`/`AppCta` h54, back `PageHeader` (non toccato); colori feedback già token `AppColors.ok/err(+Bg)` | — |

### `lib/features/species/species_identify_screen.dart` — 2 corretti

| Esito | Finding | Nota |
|---|---|---|
| Corretto | Spinner nudo su identify foto (upload + AI vision + iNaturalist: >1s prevedibile) e, stessa forma, sulla ricerca | Aggiunto `_IdentifySkeleton` (`AppSkeleton`, hero 240 reale della vista match + righe titolo/tag + blocco sezione) come `loading:` di entrambi gli `AsyncValueWidget`; logica AI di chiamata invariata |
| Rimandato | `CachedNetworkImage` hero full-width (`_HeroImage`) e thumb 40 (`_OtherMatchRow`) senza `memCacheWidth` | Non `Image.network` (criterio del brief); hero a larghezza infinita; vedi Aperti §4. I fallback attuali restano invariati |
| Rimandato | Spinner del consenso (`:59`, `Center(CircularProgressIndicator)`) | Lettura `SharedPreferences` locale, non >1s prevedibile; flusso consenso/logica non toccati |
| Rimandato | `_MatchBars` (indicatore 2dp) non annunciato a SR | Etichetta di posizione = copy nuova sulle semantics: non inventata qui |
| Verificato | Hit: `_SquareAction` 48×48 con `minimumSize` 48 + tooltip esistente, `_OtherMatchRow` 56dp (thumb 40 + padding), `AppCta` 54 | Nessun altro controllo con label assente (testi `InkWell`/`FilledButton` presenti) |

`species_identify_providers.dart`: **non toccato** — nessun campo esistente
serviva per label/semantics (lo skeleton non richiede dati; i provider
restano invariati per brief).

### `lib/features/dive_sites/widgets/species_picker_sheet.dart` — 4 corretti

| Esito | Finding | Nota |
|---|---|---|
| Corretto | Campo ricerca con sola `hintText` (label che sparisce digitando; 01a tips #11, stesso pattern già chiuso nel browser specie in `03-sealife`) | `hintText` → `labelText: 'Search species'`: stessa stringa, nessun cambio copy |
| Corretto | Spinner nudo nel `when(loading:)` | → skeleton `AppSkeleton` a righe piatte h64 (thumb 44 + padding 20 della riga vera), bordo inferiore come la lista |
| Corretto | `Image.network` 44×44 senza `cacheWidth` in lista | → `AppNetworkImage` con `cacheWidth: 132` (3×, pattern logo 18→54 dei booking), larghezza nota 44, `errorBuilder`→`SpeciesThumb` invariato. Nota: con `errorBuilder` il componente sta sul ramo `Image.network` come prima (niente cache disco mobile), ora con downscale + placeholder piatto |
| Corretto | Raggio letterale 10 thumb | → `AppRadius.sm` (8) |
| Verificato | Hit riga 64dp (44 + padding verticale), sheet `showDragHandle` di sistema | — |

### `lib/features/bookings/booking_list_screen.dart` — 3 corretti

| Esito | Finding | Nota |
|---|---|---|
| Corretto | Raggi letterali 13 (thumb+tile data) e 6 (logo) fuori scala | → `AppRadius.sm` (8): thumb annidata in card raggio 14 con padding 12, precedente «thumb→8» di `03-explore` |
| Verificato (stato reale su questo branch) | Skeleton già presente (`AppSkeleton` h92, dalle trasversali); thumb già `AppNetworkImage cacheWidth: 120` (50px) e logo `cacheWidth: 54` (18px); price/status già via `AppBadge` | I round Fase 4/5.1 del branch `redesign-ui` non sono qui, ma thumb+ skeleton risultano già fatti: toccati solo i raggi |
| Verificato | Hit: `IconButton` WhatsApp/album e `TextButton` Cancel già ≥48 dal tema (`minimumSize` 48, `app_theme.dart:565-580`; `visualDensity.compact` non scende sotto il `minimumSize` risolto); tooltip presenti su entrambi gli icon-button | Nessun padding invisibile aggiunto: la misura era già a norma |
| Verificato | REF in `monoFont` da token | Ruolo tecnico (codice prenotazione), corretto per 01a Type |

### `lib/features/bookings/slot_rows.dart` — 4 corretti

| Esito | Finding | Nota |
|---|---|---|
| Corretto | Raggi letterali 13 ×2 (thumb, tile data) e 6 (logo) | → `AppRadius.sm` (8), stessa rationale della lista booking |
| Corretto | `AppChip` Join/Waitlist senza semantics di button (il suo `GestureDetector` core non la espone) | Wrap call-site `Semantics(button, label, excludeSemantics, onTap: chipTap)` solo quando tappabile (pattern `_FilterChip` di `03-sealife`); logica booked/full/waitlist estratta in `chipTap` invariata, chip disabilitato "Booked" resta nodo di testo |
| Verificato | Hit chip già 48 in core (`ConstrainedBox minHeight: 48`, pill 34 visiva invariata); thumb/logo già `AppNetworkImage` con `cacheWidth` 120/54 | — |

### `lib/features/bookings/booking_create_screen.dart` — 2 corretti

| Esito | Finding | Nota |
|---|---|---|
| Corretto | Raggio letterale 22 sulla tile hero 76×76 | → `AppRadius.xl` (20) |
| Corretto | Chip tipo partecipante (Fun dive/Discover Scuba/Companion) senza ruolo/semantics di selezione | Wrap call-site `Semantics(button, selected, label, excludeSemantics, onTap)` (pattern tab-strip di `03-profile`); callback sound+setState invariata, duplicata solo tra nodo semantics e chip |
| Verificato (stato reale) | Price card già presente (`_BookingPriceCard`: prezzo per seat + totale ×posti, nascosta con credito/slot assente); niente da rifare | Come da verifica preliminare richiesta dal brief |
| Verificato | Hit: `IconButton` ± posti e `TextButton` (redeem, dialog) ≥48 dal tema; chip 48 core; `AppCta`/`AppGhostButton` 54 | Spinner nel CTA durante `_book`/`_checkPayment`: feedback localizzato nel bottone, non skeleton di pagina (stessa classe rimandata in `03-profile` per il Salva) |

### `lib/features/profile/badges_screen.dart` — 2 corretti

| Esito | Finding | Nota |
|---|---|---|
| Corretto | `loading:` = spinner nudo centrato (bypassava anche il ritardo 300ms: un `loading:` custom è mostrato subito) | → skeleton tipizzato `AppSkeleton`: header vero + blocco riepilogo h84 (stat 56 + padding card 28) + titolo sezione + 4 righe h75 (altezza stimata dalla riga vera: padding 20 + max(thumb 48, testi ~55)), stessi padding della lista |
| Corretto | Raggio letterale 15 sulla tile 48 annidata in card (padding 12) | → `AppRadius.sm` (8), precedente thumb annidata di `03-explore` |
| Rimandato | Riga badge (`AppCard`+`GestureDetector`) senza ruolo button: nome/descrizione/Earned sono già nodi di testo leggibili | Ruolo nel componente core: vedi Aperti §1, non wrapato per call-site qui |
| Verificato | Hit riga card ~75dp; `AppNetworkImage cacheWidth: 150` già presente sulla tile 48 | L'unico `info` analyze del file (`prefer_const_constructors` su `AppBadge('Earned')`) è preesistente e invariato (baseline sotto) |

### `lib/features/profile/badge_detail_screen.dart` — 0 corretti (solo verifiche/rimandi)

| Esito | Finding | Nota |
|---|---|---|
| Rimandato | Colori letterali del gradiente oro: `Color(0xFFF7C75A)` e `Color(0xFF3D2B02)` ×2 | Nessun token esistente equivalente 1:1 (`AppColors.amber` è solo il secondo stop; gli ink di sistema sono tinta-mare, non il marrone su oro); nuovo token = decisione di sistema, vedi Aperti §5 |
| Rimandato | `CachedNetworkImage` 128px cerchio senza `memCacheWidth` | Non `Image.network`, diametro noto ma nessun finding Fase 1: vedi Aperti §4 |
| Rimandato | Nessuno skeleton tipizzato | Query singola su badge+userBadges; spinner di default già disciplinato: vedi Aperti §3 |
| Verificato | Hit: back `AppIconButton` 48 con tooltip `Back` (non toccato), `AppGhostButton` 54; raggi già a token (`AppRadius.field`); `CircularPercentIndicator` statico (nessuna animazione da gatare) | — |

### `lib/features/profile/my_photos_screen.dart` — 4 corretti

| Esito | Finding | Nota |
|---|---|---|
| Corretto | Spinner di default su caricamento a 3 query sequenziali (120 righe ×3 tabelle: >1s prevedibile) | → skeleton `AppSkeleton` a forma dei dati: header vero + placeholder segmented h48 (raggio full) + griglia 3 colonne ×9 tile (stesso delegate/padding della griglia vera) |
| Corretto | Tile foto/video senza alcun testo: azione senza label per SR | `Semantics(button, label: 'Photo'/'Video', excludeSemantics, onTap: open)` attorno al `GestureDetector` esistente; stessa navigazione (viewer/player) invariata. Label generica: nel provider ci sono solo URL, nessun alt testuale disponibile |
| Corretto | Raggio letterale 15 tile griglia | → `AppRadius.md` (14), tile standalone |
| Corretto | `Colors.white` letterale sull'icona play | → `AppColors.onDeep`: stesso valore (`0xFFFFFFFF`), ruolo «su fondo scuro» (`abyss`) |
| Verificato | Hit tile ≥90dp anche a schermo 320dp ((320−32−16)/3); segmenti `AppSegmented` già `minHeight` 48 in core (`ui_kit.dart:695`) | Manca solo `selected` semantics in core: Aperti §2 |
| Verificato | `AppNetworkImage cacheWidth: 600` già presente; `Animated*` assenti | — |

### `lib/features/profile/settings_screen.dart` — 1 corretto (perimetro A1.3/token)

| Esito | Finding | Nota |
|---|---|---|
| Corretto | **A1.3** (01cd): subtitle «Everything you can unlock, and what you have» generico | → proposta letterale di 01cd: `'Badges, levels and what you have earned.'` È l'unico cambio copy del giro, esplicitamente in scope per questo file |
| Verificato | Nessun token letterale residuo (grep: nessun `Color(0x…)`, nessuna famiglia stringa; solo `Colors.transparent` sull'`InkWell` di riga, senza token) | Nessun'altra sostituzione 1:1 disponibile |
| Verificato | Hit righe `_ChartRow`: `InkWell` sull'intera riga (padding 12 + contenuti ≥38dp; dense con titolo+sottotitolo ~54dp); `Radio`/switch stanno dentro la riga tappabile | — |
| Rimandato | Semantics `selected` del `RadioGroup` tema e del chip «Sync now» | Componente core / fuori dal perimetro settings (solo A1.3 o token letterali): Aperti §§1-2 |

## Mapping raggi applicato (scala 03: 8/14/20/full)

| Letterale | Token | Dove (ruolo) |
|---:|---|---|
| 15 | `AppRadius.md` (14) | quiz hero foto standalone, tile griglia my_photos |
| 15 | `AppRadius.sm` (8) | badges tile 48 annidata in card padding 12 |
| 13 ×4 + 6 ×2 | `AppRadius.sm` (8) | thumb/tile-data/logo annidati nelle card booking (precedente `03-explore`: thumb annidata→8) |
| 10 | `AppRadius.sm` (8) | thumb 44 riga piatta picker |
| 22 | `AppRadius.xl` (20) | tile hero 76 booking_create |

## Verifica (esiti esatti)

Baseline dichiarata prima delle modifiche — `dart analyze` sui 10 file in
scope: **1 issue**, `info badges_screen.dart:167 prefer_const_constructors`
(preesistente).

Dopo le modifiche:

- `dart analyze` sugli stessi 10 file: **stessa singola info preesistente**
  (ora a `badges_screen.dart:212` per lo skeleton aggiunto), **0 nuovi
  warning/errori**.
- `flutter test --no-pub test/species_identify_test.dart
  test/booking_slot_helpers_test.dart test/theme_contrast_test.dart
  test/async_value_widget_test.dart test/species_fallback_test.dart
  test/widget_test.dart`: **31/31 verdi** («All tests passed!»).
- Golden: **attesi, non rigenerati** (vedi Aperti §6). Nessun file
  formattato per intero; stile locale rispettato.
- Ambiente: `C:\Users\alefare\flutter-sdk\bin\dart.bat` /
  `flutter.bat --no-pub` (come da brief); nessun `flutter run`; nessun
  commit.

## Rischi residui

- **Skeleton approssimati dalle misure dei dati** (badges h84/h75, righe
  identify): con font scaling o descrizioni badge a 1 riga il salto
  skeleton→contenuto può restare di pochi dp; nessun layout shift strutturale
  (stessi padding/contenitori delle viste vere).
- **Picker `AppNetworkImage`**: durante il load la tile mostra il
  placeholder piatto del componente invece del vuoto trasparente di prima;
  a errore il fallback è identico (`SpeciesThumb`).
- **Semantics non provate su device**: wrap verificati da codice/analyze;
  il doppio `onTap` (nodo semantics + gesto) segue il pattern già in uso
  nel browser specie (`03-sealife`), ma la prova con screen reader resta
  alla Fase 4.
- **A1.3 settings** è l'unico testo visibile cambiato: se la Fase 4 copy
  lo rivuole diverso, è una riga sola (`settings_screen.dart:509`).
