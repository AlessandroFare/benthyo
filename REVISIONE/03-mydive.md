# 03 — My Dives lista + dettaglio (Fase 3, sola unità My Dives)

> Scope: i 2 file in brief (`dive_log_list_screen.dart`,
> `dive_log_detail_screen.dart`) + questo report. Nessun commit, branch
> `revisione-redesign` invariato. Fonti: `REDESIGN/03-direzione-finale.md`
> (fonte #1, nessun valore token cambiato), `01a-unslop.md` §5 + trasversali
> e lenti §§11–12, `01b-polish.md` (mappa stati + inventario motion),
> `01cd-copy-coerenza-motion.md` (B.4 skeleton, C9 enter lista),
> `02-momenti.md` (S5 empty, S6 successi), `03-trasversali.md` (già applicato:
> spinner ritardato in `AsyncValueWidget`, `AppSkeleton` unico, press 0.92 nei
> core, gate transizioni pagina e fade di `AppNetworkImage`). Metodo: lettura
> dei tre SKILL.md (`charles-unslop`, `charles-polish`, `charles-ux-animation`
> in `scuba\.agents\skills\`, nessuno script/pacchetto eseguito), passate
> unslop 1–9 in ordine con precedenza ai token 03, polish stati/dettagli
> (max 2 climb: stati/hit poi semantics), ux-animation solo dove c'era una
> decisione di motion (ricerca per tasto: nessuna animazione aggiunta;
> lista: stagger cappato). Override applicati: hit ≥48dp, bordi/focus ≥3:1,
> nessun contenuto inventato (ogni dato mostrato viene dai campi `DiveLog`
> già caricati o dallo stato locale della schermata).
>
> Fuori scope e non toccati: create/edit/import/quick-log (marker residui in
> «Rimandati»), provider/repository, logica filtri/sort/pull-refresh,
> navigazione, cascate foto esistenti (`mediaUrls`/sito), regola thumb
> sightings in dettaglio (foto propria → specie, `photoUrls.firstOrNull ??
> speciesImageUrl`, invariata).

## Finding Fase 1 di questa superficie (estratti)

Da `01a-unslop.md` §5 (My Dives lista+dettaglio, severità lista alta):
fallback "Unnamed dive" ripetuto ×4 in lista (`dive_log_list_screen.dart:908`);
CTA primaria ghost-teal su header teal quasi illeggibile; display serif
"My Dives" vs sans nelle righe; mini-barre mensili decorative sopra i totali;
dettaglio senza profilo: "No depth profile recorded…" senza prossimo passo;
quattro tile gas/temperatura/visibilità/buddy quasi vuote ("—"); tab bar che
copre l'ultima riga. Lenti: tips #9 contrasto CTA (broken), #11
placeholder-come-label nelle ricerche (broken, trasversale), #8 sentence
case "My Dives" vs "Sea life", #17 numeri dettaglio non allineati/tabular;
laws: similarity (tre anatomie del primario).

Da `01b-polish.md` (score 6): dettaglio — campi vuoti resi con "—"
(temperatura/visibilità/buddy) indistinguibili da dato mancante, nessun
`loading:` passato → spinner di default
(`dive_log_detail_screen.dart:102-104`); lista — skeleton righe h92 a misura
sì, empty con CTA sì, errore+retry sì. Motion: fade-in foto 200ms non gated
(trasversali lo hanno chiuso in `AppNetworkImage`, non nei `CachedNetworkImage`
diretti), stagger lista cappato in `ui_kit.enter()` (order≤8, gated).

Da `01cd-copy-coerenza-motion.md`: B.4 skeleton ×3 sistemi (la lista era già
migrata a `AppSkeleton` dalle trasversali: verificato, dettaglio no);
C9 enter lista mobile lungo per la frequenza (280ms + stagger, core).

Da `02-momenti.md`: S5-2 (empty: dato reale dell'istanza + CTA dentro il
blocco) con istanza My Dives "Log your first dive"; S6-2 (riepilogo successo
con i campi veri del gesto) per il log salvato — flusso che vive in
create/edit/quick-log, fuori dai 2 file in scope.

## Correzioni applicate, per passo unslop

### 1. Copy
- Lista: il titolo di riga senza sito usa il numero reale quando presente
  (`Dive #n` da `log.diveNumber`, già caricato) invece del fallback generico
  ripetuto; "Unnamed dive" resta solo quando mancano entrambi (placeholder
  esplicito onesto, 03 §5 — nessun nome inventato).
- No-matches: il sottotitolo nomina la query attiva già in stato
  (`Nothing matches "<query>". Try another site, buddy or year.`, stesse
  parole esistenti): microcopy di stato coerente, zero nuove query.
- Microcopy di stato minima: tooltip sort ora `Sort dives: <corrente>`
  (nome accessibile del controllo, non copy visibile). Nessun'altra copy
  cambiata: titolo "My Dives" Title Case invariato (congelato dal brief;
  residuo in tabella).

### 2. Layout
- Dettaglio `_FactGrid`: le card dei fatti non registrati (temperatura,
  visibilità, buddy) non vengono più renderizzate — la griglia si richiude
  sulle card presenti (gas sempre presente: il campo è obbligatorio nel
  modello). Nessun "—" mostrato come dato.
- Skeleton lista/dettaglio a misura del contenuto finale (passo 7).

### 3. Spacing
- Strip offline/dead-letter: da riga ~28dp a hit ≥48dp
  (`ConstrainedBox minHeight 48`, padding verticale azzerato): la banda
  tap-to-retry è il bersaglio intero, stessa riga di testo dentro.
- Cerchi header dettaglio: visuale 44dp invariata, scatola di hit 48×48
  centrata (share e menu "more"); bottone "Share the code" del QR 44→48dp.

### 4. Type
- Serif "My Dives"/"Dive log": **verificato già corretto, nessun cambio** —
  i ruoli display del tema sono Plus Jakarta Sans (`app_theme.dart`
  `_textTheme`, `fontFamily: jakartaFont` su displayLarge/displayMedium):
  il segno 01a veniva dallo still pre-round-2.
- Dettaglio `_DetailRow`: valori in `tabularFigures()` (tips #17): la colonna
  destra resta allineata cifra a cifra tra righe. Valore già `textAlign:
  right` da codice: verificato, invariato.

### 5. Colour
- Hero lista: "Log a dive" da `AppGhostButton(glass: true)` (testo bianco su
  vetro bianco 16% sopra il gradiente teal: la coppia segnalata in tips #9)
  a `AppCta` corallo pieno — coppia primaria di sistema 03 §1.2
  (`onSignal #10202A` su `accentFill #FF7A55` = 6.47 PASS testo normale),
  stessa altezza 54dp, stesso ruolo dell'empty "Log your first dive".
  Chiude anche il segno laws "tre anatomie del primario" su questa superficie.
- Bordi interattivi verificati ≥3:1 senza cambi: `ruleOn()` risolve in
  `colorScheme.outline` = `outlineInteractive` (3.68 chiaro, 03 §1.1) /
  `outlineInteractiveDark` (3.06–3.46 dark); il bordo dei cerchi header e
  delle card `.detail` è quindi già il token misurato, non la hairline.

### 6. Icons
- Nessun cambio di set. Le icone header senza testo (share, more, quick log)
  ricevono nome+ruolo da `Semantics` locale (passo 7): il tooltip visivo
  resta dov'era.

### 7. Details (stati, hit, semantics)
- **Dettaglio senza spinner pieno**: `loading:` tipizzato
  `_DiveLogDetailSkeleton` — blocco header (data 11dp, titolo 36dp, pill
  24dp) + card profilo (header + chart 190dp, altezza reale 238dp) + griglia
  fatti 2×2 da 68dp, in `AppSkeleton`, `ExcludeSemantics`, stesso
  `topInset+64` della lista vera. Un caricamento >1s mostra la forma della
  pagina (finding 01b).
- **Skeleton lista completato**: le righe h92 esistenti (già `AppSkeleton`
  dalle trasversali: verificato) ora precedute dalla riga-header mensile a
  misura (11dp), così le righe non saltano quando la data atterra. Hero: al
  primo caricamento (`isLoading && logs.isEmpty`) le tre statistiche mostrano
  skeleton alle misure reali (valore 40dp + micro-label) dentro
  `AppSkeleton`/`ExcludeSemantics` invece di zeri falsi ("0 dives/0h/0 M"
  prima che il logbook rispondesse — stessa classe del finding zeri di
  Profile in 01b); l'export in quel momento tace invece del falso
  "No dives to export yet." Un refresh con dati già a schermo non torna mai
  allo skeleton (condizione solo a lista vuota).
- **Label vera nella ricerca**: `hintText` → `labelText` con le stesse parole
  ("Search site, buddy, notes") + `floatingLabelBehavior: never` (pattern
  già spedito in Explore/Sea life): la label resta il nome del campo dopo
  aver digitato (tips #11).
- **Semantics + hit ≥48dp**:
  - sort chip: hit già 48 (`ConstrainedBox`, ora anche `minWidth 48`);
    il tooltip di `PopupMenuButton` porta il sort attivo nel nome accessibile.
  - header lista: Import/Export già conformi nel core (`GlassHeroChip`:
    Semantics button + 48dp — verificato, non toccato); "Log a dive" e
    "Quick log" ora avvolti in `Semantics(button, label, onTap)` con
    `ExcludeSemantics` sul figlio (una sola fermata SR per azione).
  - header dettaglio: share (`_HeaderButton`) con `Semantics` button/label
    dal tooltip esistente + hit 48 sulla scatola, cerchio invariato 44dp;
    menu "more": hit 48 via `ConstrainedBox` sul child del popup (il popup
    possiede tap, tooltip "More actions" e stato expanded). Back già 48
    (`AppIconButton.back`): verificato.
  - righe lista: una label sola `titolo. data. meta. profondità. [Pending
    sync]` con ruolo button (prima: frammenti letti a pezzi dalla card
    tap).
  - riga marine life (dettaglio): label `titolo. [×n.] [latino.] parola di
    confidenza/verifica` — lo stamp disegna lo stato, la label lo dice.
  - tile media (dettaglio): `Semantics` button con label foto/video
    (posizione "placed at N minutes" quando presente) e `onLongPress`
    esposto come azione SR per piazzare/togliere dal profilo.
  - Già conformi e non toccati: clear-search e bottoni Material da tema
    (`minimumSize` 48 in `app_theme.dart`), "Spot/Add/Video" `TextButton`
    da tema (48dp), tile card a bersaglio intero.

### 8. Moment (S5/S6, solo se pertinenti)
- **S5 applicato dove mancava il dato reale**: no-matches lista — query
  attiva nel sottotitolo + CTA "Clear search" già dentro il blocco
  (raccomandazione S5-2: il vuoto si misura sul tuo dato vero più vicino).
  Verificati già conformi e non toccati: empty lista "Log your first dive"
  (mascot hello + CTA nel blocco), "Dive log not found" + "Go back",
  empty marine-life/media (CTA `Spot`/`Add`/`Video` nella riga sezione
  subito sopra il testo vuoto: il prossimo passo è già lì).
- **S6 declinato**: il flusso di successo del salvataggio log vive in
  create/edit/quick-log (fuori dai 2 file in scope; il brief vieta di
  inventare flussi). In questi file i successi esistenti (foto aggiunte in
  dettaglio → la nuova tile appare con l'invalidazione già presente;
  cancellazione con messaggio+pop) non sono stati modificati.

### 9. Motion
- **Stagger lista cappato a 6 in locale** (era `order: i` illimitato,
  assorbito dal cap 8 del core): solo le prime sei righe scalano, le altre
  arrivano con la sesta (ux-animation: stagger solo sul primo gruppo).
  `.enter()` resta gated a reduced-motion nel core (verificato).
- **Fade foto gated** nella `CachedNetworkImage` diretta della riga marine
  life: prima default del pacchetto (500ms ease-in, senza gate), ora 200ms
  easeOut — e `Duration.zero` con reduced-motion, stesso pattern già in
  `AppNetworkImage` dalle trasversali.
- Ricerca per tasto: nessuna animazione aggiunta (solo la label vera);
  il `setState` per tasto è strutturale — vedi Rimandati.
- Verificati già gated e non toccati: `WaveHeader` (drift 12s spento con
  reduced-motion), press core 0.92, `EmptyState`, mascot, segmented/chip
  core. Nel dettaglio non esiste altra animazione esplicita nei 2 file
  (`DiveProfileChart` fuori scope non dichiara durate).

Non cambiati (da brief): provider/repository e logica (filtri, sort,
pull-refresh, invalidazioni), navigazione e rotte, copy salvo le microcopy
di stato sopra, cascate foto e regola thumb sightings, firme pubbliche
(solo parametri nuovi su widget privati di questi file: `_DivesHero.loading`,
`_HeroStat.loading/skeletonWidth`, `_DiveLogRow.diveNumber`,
`_NoMatches.query`).

## Punteggi

Da `01b`: My Dives lista + dettaglio **6** (debolezza: campi "—" nel
dettaglio).

Dopo: **7 stimato, non misurato a schermo** — nessun runtime in questa fase
(niente TalkBack/VoiceOver, tastiera, slow-network, né screenshot prima/dopo;
le misure sono da codice e token: onSignal/signal 6.47 da 03 §1.2, outline
≥3:1 da tema, hit da `ConstrainedBox`/temi). Motivo della stima: chiusi i
difetti che ancoravano il 6 (campi vuoti come dati, spinner pieno nel
dettaglio, zeri falsi in hero, placeholder-come-label, CTA ghost illeggibile,
header sotto 48dp/senza ruolo, fade non gated, stagger non cappato in locale)
e allineati gli stati unhappy esistenti; fuori dal 7 pieno restano la
verifica runtime di stati e percorsi assistivi e i residui sotto. Per
`02-momenti` questa è una superficie d'uso: il momento è il contenuto
(profilo/foto/dato del log), nessun elemento decorativo aggiunto.

## Verifica (esiti esatti)

- `dart analyze` sui 2 file in scope: baseline pre-modifica **0 issue**
  ("No issues found!"); dopo le modifiche **0 issue** — stessa baseline,
  nessun nuovo warning/errore (un `require_trailing_commas` e un
  `const_with_non_const` introdotti in scrittura sono stati corretti in fase
  di verifica, prima della chiusura).
- `flutter test --no-pub` mirati (dive_log_create, dive_log_offline_cache,
  dive_profile_chart, async_value, empty_state, theme_contrast, widget,
  units, paper_logbook, import_parsers, guest_dive_drafts, media_urls):
  **73/73 verdi**.
- `flutter test --no-pub` suite completa: **209/209 verdi** (eseguita prima
  delle ultime due micro-correzioni — trim buddy in `_FactGrid`, conteggio
  nella label marine — poi riverificati analyze pulito e sottoinsieme mirato
  dive_profile/widget/theme_contrast/async_value **21/21 verdi**).
- Golden: **non rigenerati** (`git status` mostra solo i 2 file in scope +
  questo report; i golden esistenti — mascot, choice_cards, icone — sono
  passati nella suite senza `--update-goldens`, e nessun golden copre queste
  due superfici). Attesi se un giorno venissero creati: hero lista con CTA
  corallo "Log a dive", riga senza sito numerata ("Dive #n"), statistiche
  hero in skeleton al primo frame, dettaglio con fatti assenti nascosti
  (griglia richiusa), primo frame del dettaglio in skeleton, campo di ricerca
  con label never-float (visivamente ≈ ex-hint), strip offline alta 48dp,
  cerchi header dettaglio con hit invisibile 48dp (identici a riposo).
- Nessun `flutter run`. Formattazione: nessun `dart format` sugli interi file
  (riscriverebbe i file non formattati per intero); gli edit sono locali e
  nello stile dei file (due blocchi avvolti in `Semantics` conservano
  l'indentazione interna preesistente).

## Rimandati (con proposta)

| Cosa | Motivo / proposta |
|---|---|
| **Ricerca lista: `setState` a ogni tasto** (`dive_log_list_screen.dart:164`, `onChanged: (value) => setState(() => _query = value)` nel caller: rebuilda hero, strip, banner e lista a ogni carattere per filtrare) | Strutturale, toccato solo come proposta qui (brief). Proposta: estrarre la search bar (controller + stato query) in uno `StatefulWidget` figlio, come già segnalato per il browser specie in `03-sealife.md`; filtro/sort invariati. |
| **Sliver eager per mese** (`dive_log_list_screen.dart:304-340`: un `SliverToBoxAdapter` per riga costruito in un loop, nessun lazy builder) | Strutturale: passa da rifattore della struttura sliver (`SliverList.builder` con header come item tipizzati). Fuori dai fix meccanici del brief; nessuna modifica a conteggi/header fatta qui. |
| `_ActivityBars` mensili: conteggi a 7.5px e iniziali mese a 8.5px (<12px da polish), accesso ai valori solo via tooltip long-press su barre ~25px (01a Details "mini-barre decorative sopra i totali") | Le barre portano conteggi reali degli ultimi 12 mesi con tooltip per mese (non placeholder noise), ma i testi sotto 12px e l'accesso SR restano deboli. Proposta separata con screenshot: via i numerini (resta la forma) + summary semantics del totale, oppure rimozione se il blocco non supera la verifica visiva. Non rimosso qui: è un cambio visibile di hero, non un fix meccanico. |
| "My Dives" Title Case vs "Sea life" (tips #8, friction) | Copy congelata dal brief (solo microcopy di stato). Proposta di copy separata: allineare i titoli tab a una convenzione sola. |
| Dettaglio profilo vuoto: "No depth profile recorded for this dive." senza prossimo passo in blocco (01a Copy/empty) | Nessuna azione in-scope: aggiungere un profilo è un flusso edit/import (fuori scope) e il brief vieta cambi di navigazione. Il testo è già un vuoto esplicito (non un "—"). Proposta: in step edit, link silenzioso alla modifica con riga dedicata. |
| `AppCta`/`AppGhostButton`/`AppChip`/`AppSegmented` core senza `Semantics` button/focus keyboard propri (qui aggirati con wrapper locali solo su header/azioni principali) | File core fuori scope (stessa classe dei residui Explore/Sea life). Proposta: `Semantics(button: true, label: ..., onTap: ...)` + anello di focus dentro i componenti condivisi. |
| `.enter()` core 280ms + stagger cap 8 (01cd C9, friction per liste da uso quotidiano) | Core fuori scope; in locale cappato a 6. Proposta: durata/stagger più corti nel componente (180ms/30ms cap 6) da decidere una volta per tutte le liste. |
| Marker residui fuori scope: create/edit/import/quick-log (label campi, successi S6 del salvataggio, regola decimali A4.3 in `dive_log_create_screen.dart:825,848,1641`), `DiveProfileChart` (pin/fade), `SurfaceIntervalBanner`/`ConservationAlertsSection` importati dalla lista | Fuori dai 2 file in scope per brief: da trattare negli step dedicati. Nessun marker toccato qui. |

## Rischio residuo

- Semantics: i wrapper `Semantics` + `ExcludeSemantics` locali (hero, righe,
  marine, media, header) sostituiscono i frammenti con una label sola —
  scelta voluta, ma comportamento SR (TalkBack/VoiceOver) e focus da
  tastiera **non verificati a runtime**: i `GestureDetector` core non hanno
  focus visibile da tastiera (proposta core in tabella).
- Skeleton mai renderizzati: paint dello skeleton dettaglio (hero testuale +
  card 238dp + griglia 2×2) e degli hero-stat lista sullo sfondo teal
  (`AppSkeleton` su gradiente scuro) da confermare a screenshot; un eventuale
  artefatto sarebbe solo visivo. Lo skeleton dettaglio è immediato (contratto
  trasversali per i `loading:` custom): su load da cache velocissimo può
  lampeggiare un frame prima dei dati.
- Lo skeleton fatti mostra sempre la griglia 2×2: un dive con pochi fatti
  registrati collassa più in basso (fino a ~78dp) quando i dati atterrano;
  header e card profilo restano ancorati.
- `_FactGrid` con un numero dispari di fatti (es. solo gas+temp+vis) lascia
  l'ultima card a tutta larghezza: forma nuova da confermare a schermo.
- CTA corallo su gradiente teal: contrasto testo misurato nei token
  (6.47), ma l'impatto visivo corallo-su-teal non è verificato a screenshot;
  è comunque la stessa anatomia dell'empty state della stessa superficie.
- Strip offline ora alta 48dp: cambio visivo della banda (era ~28dp),
  voluto per l'hit target; da confermare a screenshot.
