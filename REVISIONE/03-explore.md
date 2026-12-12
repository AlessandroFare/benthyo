# 03 — Explore / Directory / Dettaglio sito (Fase 3, sola unità Explore)

> Scope: i 5 file in brief (`map_screen.dart`, `widgets/map_explore_sheet.dart`,
> `widgets/site_preview_sheet.dart`, `explore_directory_screen.dart`,
> `dive_site_detail_screen.dart`) + questo report. Nessun commit, branch
> `revisione-redesign` invariato. Fonti: `REDESIGN/03-direzione-finale.md`
> (fonte #1, nessun valore token cambiato), `01a-unslop.md`, `01b-polish.md`,
> `01cd-copy-coerenza-motion.md` (solo finding di questa superficie),
> `02-momenti.md` (S5/S6), `03-trasversali.md` (già applicato, non rifatto:
> spinner ritardato in `AsyncValueWidget`, sistema `AppSkeleton`, press 0.92
> nei core, gate transizioni/fade foto). Metodo: passate unslop 1–9 in ordine
> con precedenza ai token 03, polish stati/dettagli/motion, ux-animation solo
> dove c'era una decisione di motion. Override applicati: bordi interattivi
> ≥3:1, hit ≥48dp, nessun contenuto inventato, foto solo reali/satellite già
> in cascata con credito.

## Finding Fase 1 di questa superficie (estratti)

Da `01-audit.md` (top-20 pertinenti): #2 errore=vuoto sheet, #3 maniglia
sheet, #7 credito hero dettaglio, #8 label ricerche, #18 nomi directory,
#1 skeleton dove mancano (preview/dettaglio), #20 reduced-motion residuo.

Da `01a-unslop.md` §2 (Explore/sheet): placeholder prolisso
"Search sites, places, life" (`map_screen.dart:1209`); chip "All 0" in
loading; controlli icona in tile senza label; sheet: riga soundings
disallineata e titolo mono-caps "FROM THE CHART" (in `site_detail_sections.dart`, fuori scope file).
§3 (Directory): titoli troncati a metà parola (pill+salva+chevron);
metadata pill mono accanto al titolo; badge "Verified" ovunque; card con
badge/bookmark sopra foto; tips #11 placeholder-come-label e #18 sottotitoli
attaccati al titolo. §4 (Dettaglio sito): tab "Overview" tronca (da still,
non riproducibile da codice — vedi Residui); card "Coordinates approximate"
icona+testo ridondanti; due stili pill per ruoli simili; "Open-Meteo model"
ripetuto (questi ultimi tre in sezioni fuori dallo scope stretto del file —
vedi Residui).

Da `01b-polish.md`: sheet — errore confuso con vuoto (`hasError` mai
controllato), maniglia ≈14dp (<48), loading = solo testo, empty senza CTA;
directory — righe sito con nome troncato/rotto, raggi annidati thumb 14
dentro card 14 con padding 12/10, >3 linee verticali in riga; dettaglio —
credito satellite assente dall'hero (solo tab About), corpo = spinner di
default, sezioni secondarie `SizedBox.shrink()` mute in errore
(`site_preview_sheet.dart`, `dive_site_detail_screen.dart:892-893`); motion —
sheet 260ms che anima `height` (layout) pur se gated a 0 con reduced-motion.

Da `01cd-copy-coerenza-motion.md`: tips #11 label sopra i campi (mappa e
directory); laws friction "Recognition over recall" sulle ricerche (la mappa
ha già recenti/suggerimenti in `_SearchSuggestions`: verificato, invariato);
nessun finding broken di motion mobile su questa superficie (gating presente
nei punti verificati).

## Correzioni applicate, per passo unslop

### 1. Copy
- Mappa: `hintText: 'Search sites, places, life'` → `labelText` vero,
  dinamico per dataset ('Search dive sites' / 'Search centres'), con
  `floatingLabelBehavior: never` per tenere la pill singola da 64dp.
- Directory: placeholder "Filter this page: sites, centres…" →
  `label: 'Filter this page'` sopra il campo + placeholder 'Sites, centres…'
  (stesse parole esistenti, solo spostate nel ruolo giusto).
- Mappa: chip "All 0" durante il loading dei punti → 'All' finché
  `_pointsLoading && _total == 0` (nessun conteggio falso esposto).
- Microcopy di stato nuova, tutta da frasi già nel prodotto: errore sheet
  "Couldn't load sites near this spot." / "Couldn't load recent sightings."
  + "Check your connection and try again." (usata in `_MapMessage` e nella
  card errore directory); righe quiete "Sea conditions unavailable." /
  "Live current unavailable." (pattern "Unavailable" di `species_detail`);
  CTA empty sheet 'Browse all sites' (l'azione Browse esistente).

### 2. Layout
- Directory `_SiteRow`: la pill sightings esce dalla colonna trailing
  (pill+salva+chevron stringevano il titolo) ed entra nella riga badge
  sotto il sottotitolo, accanto a profondità/Verified. Il nome torna a tutta
  la larghezza della colonna (2 righe, come prima). Lo skeleton della riga
  rispecchia la nuova forma.
- Skeleton a misura del contenuto finale (vedi passo 7): card dello sheet,
  riga condizioni, corpo del dettaglio (hero 320 reale + titolo/badge/tab).

### 3. Spacing
- Nessun valore spostato: la maniglia riceve hit box invisibile senza
  muovere barra, hint o peek (vedi passo 7). Riga chip mappa 44→48dp (solo
  hit, pill visiva 36dp invariata).

### 4. Type
- Nessun cambio. Verificato conforme a 03: mono solo su numeri tecnici,
  caps solo micro-label ≤12px bold ("NEARBY SITES · PULL UP" 10.5px incluso).

### 5. Colour
- `_MapChip` non selezionato: bordo `data` alpha 0.18 (sotto soglia come
  unico confine interattivo) → `outlineInteractiveDark` (#3E7280, 3.06:1 su
  darkRaised, misura 03 §1.3). Nessun valore token cambiato.

### 6. Icons
- Nessun cambio di set. Verificato: i tre FAB mappa portano già etichetta
  via `Tooltip` (48×48dp); il bookmark del dettaglio ha tooltip di stato.

### 7. Details (stati, hit, semantics, raggi, credito)
- **Errore ≠ vuoto (sheet)**: con `hasError` sul provider del tab attivo e
  zero entry, blocco errore dedicato con retry che invalida solo quel
  provider (`nearbySitesProvider(center)` o `sightingsFeedProvider`).
  A dati presenti (cache) l'errore di refresh non nasconde le card.
- **Maniglia sheet ≥48dp senza toccare peek/clearance**: overlay invisibile
  48dp centrato sulla barra (top −16dp, `Clip.none` sullo Stack), attivo
  solo da collassato — quando espanso coprirebbe la riga tab. Offset
  visivo: zero. Semantics button "Show nearby sites". Drag invariato
  (il detector esterno continua a ricevere il drag verticale).
- **Skeleton tipizzati con `AppSkeleton`** dove mancavano: sheet (card
  64dp + 3 righe, ×2), preview (riga condizioni ruled 12+28; linea
  riservata per sea/live), dettaglio (corpo intero: hero 320, titolo,
  meta, badge, tab; riga condizioni nel tab Weather). Tutti
  `ExcludeSemantics`, stringhe dummy solo pittura. Il loading del Weather
  non è più uno spinner centrato.
- **Sezioni secondarie mute**: in preview sea/live e nel Weather del
  dettaglio, `loading` → linea skeleton riservata, `error` → riga quieta
  con la parola (mai shrink silenzioso). Vuoto vero (dati vuoti/null)
  invariato. Preview: aggiunto anche `onRetry` alle condizioni (il default
  di `AsyncValueWidget` ora mostra "Try again").
- **Credito sull'hero del dettaglio**: stessa caption del tab About
  (cascade `hero.caption`, fallback `hero_image_credit`) renderizzata
  bottom-right sull'hero, sopra lo scrim inferiore misurato, 11px bianco
  alpha .88, max 2 righe. Null → nulla, come About. Nessuna cascata toccata.
- **Semantics + hit ≥48dp**: `_TabSwitch` e `_BrowsePill` (hit già 48:
  aggiunta solo Semantics button/selected/label); `_MapChip` (44→48dp +
  Semantics selected); `_DatasetSegment` (hit ~37→48dp via ConstrainedBox,
  Semantics selected); `_MapStatusChip` tappabile (hit ~29→48dp + Semantics
  "Remove filter …"); card dello sheet (Semantics button "titolo. meta").
  Già conformi e non toccati: `_SaveButton` directory (48dp + Semantics
  selected), "See all" directory (48dp + Semantics), maniglia preview
  (96×48), close preview (48dp).
- **Raggio annidato (directory)**: thumb riga 14→8 (`AppRadius.sm`, token
  campo di 03 §3) dentro card 14 con padding 12 — niente più due archi 14
  paralleli a 10px.

### 8. Moment (S5/S6, solo se la superficie li tocca)
- **S5 applicato dove un empty esiste**: sheet nearby — titolo esistente
  ("No dive sites near this spot yet.") + CTA 'Browse all sites' dentro il
  blocco, verso il `/explore` già collegato alla pill Browse. Sheet
  sightings: nessun prossimo passo reale da offrire (invariato, solo testo).
  Directory: empty "Nothing matches "<query>"." con CTA "Clear filter"
  già conforme alla raccomandazione S5-2 (dato reale = query attiva):
  verificato, non toccato. `_EmptyLine` nearby/centres invariato (l'azione
  è il segmented stesso).
- **S6 declinato**: nessun successo con flusso di conferma esiste su queste
  superfici (toggle bookmark = feedback immediato esistente). Nessun flusso
  inventato.

### 9. Motion
- Sheet 260ms: l'altezza **è** layout (i valori stabiliti guidano la
  clearance dei controlli mappa via `onHeightChanged`); convertirla in
  transform richiederebbe cambiare la matematica peek/clearance, vietata
  dal brief. Resta gated: reduced-motion (o drag) → `Duration.zero`
  istantaneo. Scelta documentata anche con commento nel codice.
  `_DatasetSegment` 160ms: aggiunto lo stesso gate (prima assente).
  Pill tab sheet (220ms) già gated: verificato.

Non cambiati (da brief): provider/logica mappa (camera, filtri, cluster),
navigazione, copy salvo microcopy di stato sopra, matematica peek/clearance,
cascate foto, firme pubbliche.

## Punteggi

Da `01b`: Explore+sheet+preview **5**, Directory **5**, Dettaglio sito **5**.

Dopo (stima, **non misurata a schermo**: nessun runtime device/browser in
questa fase — niente TalkBack/VoiceOver, tastiera, né screenshot prima/dopo;
le misure sono da codice e token): **6** per tutte e tre. Motivo: chiusi i
difetti di stato che ancoravano il 5 (errore confuso con vuoto, maniglie e
chip sotto 48dp, spinner/skeleton assenti, credito assente, nomi tronchi in
riga, placeholder-come-label), resta fuori dal 7 la verifica runtime degli
stati e dei percorsi assistivi, il motion-layout dello sheet (documentato,
non eliminabile senza refactor) e i residui sotto. Nessun elemento
"memorabile" aggiunto: per `02-momenti` queste sono superfici d'uso, il
momento è il contenuto.

## Verifica (esiti esatti)

- `dart analyze` sui 5 file in scope: **3 issue, le stesse 3 info
  preesistenti** in `map_screen.dart` (2× `unintended_html_in_doc_comment`
  riga 800, 1× `require_trailing_commas` riga 2391), **0 nuovi
  warning/errori**. Baseline pre-modifica dichiarata nel brief e riverificata
  prima degli edit.
- `flutter test --no-pub` mirati (widget, contrast, site_hero,
  async_value, empty_state, duo_layout): **26/26 verdi**.
- `flutter test --no-pub` suite completa: **209/209 verdi** (58s–1m31s a
  seconda della run; eseguita due volte, prima e dopo il controllo del diff).
- Golden: **non rigenerati**. Nessun golden esistente copre queste
  superfici (gli unici file `matchesGoldenFile` sono mascot, choice_cards,
  icone — invariati e verdi senza `--update-goldens`). Attesi se un giorno
  venissero creati: sheet collassato (identico a riposo: hit invisibile),
  riga directory (pill in riga badge), pill di ricerca mappa (labelText
  never-float ≈ placeholder), hero dettaglio (caption bottom-right).
- Nessun `flutter run`. Formattazione: gli edit sono stati riapplicati
  senza `dart format` (il formatter riscriveva CRLF→LF e rifluiva righe
  mai formattate: diff gonfiato 1732→627 righe); gli stili preesistenti dei
  file sono rispettati, `analyze` pulito come sopra.

## Residui / proposte (non applicati, con motivo)

| Cosa | Motivo / proposta |
|---|---|
| Mutazioni e watch in `build` mappa; `setState` in radice su `onHeightChanged` (con guard 0.5) che rebuilda la chart | Strutturale: tocca provider/logica mappa, vietato dal brief. Proposta separata: notifier dedicato per altezza sheet + watch mirati. |
| Motion altezza sheet (layout animato 260ms) | Vedi passo 9: serve un refactor del contratto clearance (controls guidati da transform invece che da altezza riportata). |
| Semantics button mancante su `AppChip` core (`ui_kit.dart`, già hit 48dp): i chip 'Map'/'Manage' in directory restano senza ruolo esplicito per SR | File core fuori scope (trasversali già chiusi senza questo). Proposta: `Semantics(button: true, label: label, onTap: onTap)` in `AppChip`. |
| Titoli card directory 1 riga con ellipsis (`_SiteCard`, `_NearbyCard` 220dp) | Forma card 4:3 a altezza fissa (246dp): 2 righe richiedono ridisegno delle altezze. Il nome intero resta in riga/dettaglio. Proposta se si vuole: altezza card da contenuto. |
| Sheet preview: disallineamento riga soundings e titolo mono-caps "FROM THE CHART" (01a §2) | Widget in `site_detail_sections.dart`, fuori dai 5 file in scope. |
| Dettaglio: card "Coordinates approximate" ridondante, due stili pill, "Open-Meteo model" ripetuto (01a §4); tab "Overview" tronca da still | Sezioni in `site_detail_sections.dart` / non riproducibili da codice senza runtime. Il brief limita il dettaglio a credito hero + skeleton. |
| Overview tab: `seaAsync` in `orElse` shrink anche in errore | Sezione secondaria dentro `_OverviewTab`: riga quieta possibile, ma fuori dai finding "credito+skeleton" del brief per questa superficie minima; segnalato, non toccato. |
| Marker layer press scale 0.94/0.9, climate/briefing widgets (`site_climate_card`, `site_briefing_card` importati da preview/dettaglio) | Fuori scope esplicito (già rimandati dalle trasversali). Da verificare negli step per-superficie dedicati. |
| Permessi/stati offline mappa, reduced-motion a runtime, contrasto caption su foto reale | Non esercitabili senza device/browser: codice + misure token soltanto. La caption usa lo scrim esistente ≥… sul pixel va confermata a screenshot. |

## Rischio residuo

- L'overlay hit della maniglia copre anche la striscia hint da collassato
  (tap = apri, coerente con "pull up") e deborda 16dp sopra lo sheet:
  un tap sulla mappa in quella striscia apre lo sheet invece di passare
  alla mappa. Accettato: è lo scambio per portare la scoperta principale
  a 48dp senza spostare un pixel di peek.
- `labelText` never-float sulla pill mappa: forma invariata, ma è una
  scelta da confermare a screenshot (label visibile = ex-placeholder).
- Caption hero 11px su scrim: contrasto non misurato su foto reali in
  questa fase (nessun render); fallback About invariato.
