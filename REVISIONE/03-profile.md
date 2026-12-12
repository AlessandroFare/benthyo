# 03 — Profile (Fase 3, unità Profile)

> Scope: solo `profile_screen.dart`, `public_profile_screen.dart`,
> `edit_profile_screen.dart` (+ questo file). Branch `revisione-redesign`
> invariato, nessun commit. Provider/logica, navigazione, copy esistente e
> firme pubbliche invariati (eccezioni documentate: valori di stato `—`,
> CTA `Try again` nell'empty di profilo nullo, firma del metodo privato
> `_toggleFollow`, campi privati di `_StatsGrid`).
> Fonti: `01a-unslop.md` §8, `01b-polish.md` (score Profile **6**, tabella
> stati §1, finding medium "zeri falsi al primo paint"),
> `01cd-copy-coerenza-motion.md` (nessun finding copy/motion diretto su
> questi tre file, salvo inventario motion), `02-momenti.md` S5/S6,
> `03-trasversali.md` (spinner disciplinato già in `AsyncValueWidget`,
> transizioni e fade foto già gated), `REDESIGN/03-direzione-finale.md`
> (token invariati).
> Metodo: skill `charles-unslop` (passate 1–9), `charles-polish` (stati,
> max 2 climb), `charles-ux-animation` (solo dove c'è motion da decidere:
> scroll tab) lette in `C:\Users\alefare\scuba\.agents\skills\` (il path
> `C:\Users\alefare\.agents\…` del brief non esiste, come già in
> `01cd`/`02-momenti`). Nessuno script delle skill eseguito.
> Override applicati ovunque: hit ≥48dp, bordi interattivi ≥3:1, nessun
> contenuto inventato (conteggi solo dai provider esistenti, mai zeri in
> loading).

## Punteggio

| Superficie | Prima (01b) | Dopo (stimato) |
|---|---|---|
| App Profile (proprio + pubblico + edit) | **6** | **7 (non misurabile senza runtime)** |

Prima 6 (ancora 01b: stati in parte default, zeri falsi al primo paint).
Dopo stimato 7 = ogni stato progettato e motion corretto, niente di
memorabile ancora verificato a render. Dichiarato **non misurabile senza
runtime**: nessun render possibile in questa fase (`flutter run` vietato
dal brief), quindi niente 8. Il salto è per: mai più zeri finti in
loading/errore su stats e follower, skeleton tipizzati a radice e in edit,
hit ≥48 e semantics su righe/tab/badge, fallback iniziali chiuso su tutte
e tre le superfici avatar, bordo interattivo header a norma ≥3:1,
scroll tab gated da reduced-motion.

## Finding corretti, per passo

### 1 Copy
- Nessuna copy esistente toccata. Uniche aggiunte di stato: valori `—`
  (mai "0") finché il dato non arriva, e `Try again` nell'empty "Profile
  not found" (copy già esistente in `AsyncValueWidget`, stessa azione
  retry già presente: è il passo S5 sotto).

### 2 Layout
- Nessuna ristrutturazione. Resta la struttura esistente (header wave,
  stats grid, recent, activity, badges, sign-out).

### 3 Spacing
- Nessuna modifica di spaziature, tranne le altezze hit sotto.

### 4 Type
- Nessuna modifica.

### 5 Colour (bordi interattivi ≥3:1)
- Header proprio, bottone "Edit profile": bordo bianco ad alpha 0.5
  misurato **1.93–2.39:1** sul gradiente header (`deepHeaderGradient`,
  stops `#12979F`/`deep`) — sotto soglia override. Ora bianco pieno:
  **≥3.53:1** su ogni stop (calcolo sui token reali). È un letterale
  locale, nessun valore token cambiato.
- Il finding 01a "due accenti fuori corallo" (pill streak gialla sole +
  pill certifica menta) usa token esistenti (`AppColors.sun`/`mint`):
  cambiarli è decisione di token, non meccanica — in Rimandati.

### 6 Icons
- Verificato, nessuna modifica: i controlli QR/settings dell'header
  proprio sono `AppIconButton` con tooltip (`My diver card`, `Settings`)
  e hit 48; il finding 01a "senza label" non si applica allo stato
  attuale del codice. Back di `PageHeader` (pubblico/edit) è lo stesso
  `AppIconButton` 48.

### 7 Details / stati (charles-polish)
- **Zeri falsi stats (01b medium, il finding centrale).**
  `profile_screen.dart`: `speciesCount`, `maxDepthM`, `totalHours` erano
  `valueOrNull ?? 0`. Ora nullable fino a dato presente: in loading senza
  dato lo stats grid è sostituito dallo **stesso** `_StatsGrid` bonato
  (`AppSkeleton` + `ExcludeSemantics`, zero layout shift); in errore senza
  dato mostra `—`. `totalDives` resta reale perché viene dal profilo già
  caricato. Con refresh a dato presente i valori veri restano (niente
  skeleton in reload).
- **Streak pill: confermato già corretto.** Mostrata solo se
  `streakDays > 0`; in loading `stats` è null → pill nascosta, mai
  "0-day streak". Nessuna modifica.
- **Follower/following pubblici mai 0 finti.**
  `public_profile_screen.dart`: `followAsync.valueOrNull ??
  FollowState.empty` rendeva 0/0 e "Follow" cliccabile durante il load.
  Ora conteggi `—` finché nulli e `AppCta` Follow **disabilitata** finché
  lo stato è sconosciuto (stesso `enabled` già usato altrove). In errore
  senza dato: `—` (mai 0 inventati).
- **Skeleton tipizzati completi (buchi chiusi).**
  - Radice profilo: `AsyncValueWidget` non passava `loading:` (spinner
    disciplinato ma schermo vuoto). Ora `_ProfileSkeleton` locale:
    banda header profonda (cerchi 48 + avatar 90 + pill + CTA 48),
    stats grid bonato, 5 righe nav h56 — altezze caricate.
  - Edit profilo: `Center(CircularProgressIndicator)` nudo →
    `_loadingSkeleton` tipizzato (header, avatar 96, 3 campi, CTA 54)
    in `ListView` come il form caricato.
  - Già presenti e verificati: skeleton recent dives (`isLoading &&
    stats == null`) e badges. In **errore** la sezione recent resta
    nascosta (riga assente finché `valueOrNull`, opzione ammessa dal
    brief): nessun numero falso, nessun header orfano.
- **Hit ≥48dp.** Tab strip pubblica 38 → **48** (pill visiva resta 38,
  precedente `AppChip`: `ConstrainedBox(minHeight:48)` + `Center`).
  Badge `ActionChip` del profilo proprio: stessa trappola 48, visuale
  invariata; skeleton badge aggiornato di conseguenza (righe 48, pill
  34). Verificati già ≥48 senza modifiche: righe `_NavItem` (chip 36 +
  padding verticale 20 = 56), `TextButton` trailing e bottoni tema
  (`minimumSize` 48 in `app_theme.dart`), `AppCta`/`AppGhostButton` h54,
  `AppIconButton` 48, bottoni photo di edit (tema).
- **Semantics.** `_NavItem`: `Semantics(button, label "label, subtitle",
  onTap)` + `ExcludeSemantics` sul contenuto (precedente dive-log list:
  una label per riga). Tab strip: `Semantics(button, selected, label,
  onTap)` + `ExcludeSemantics` sulla pill — prima il `GestureDetector`
  non esponeva label. Badge `ActionChip`, bottoni Material e
  `AppIconButton` avevano già semantics corrette.
- **Avatar fallback (iniziali) anche a errore rete.** Proprio header:
  già presente (`placeholder` + `errorWidget` → piatto iniziali),
  verificato. Pubblico: prima `DecorationImage` — a URL rotta restava un
  cerchio vuoto. Ora `CachedNetworkImage` con placeholder/errorWidget →
  iniziali, come l'header proprio. Edit: prima `AppNetworkImage` con
  errore = glifo broken-image; ora `CachedNetworkImage` con
  placeholder/errorWidget → iniziali da nome/handle (icona persona solo
  se entrambi vuoti, irraggiungibile dopo il seed).
- **Empty states (S5, vedi Momenti).** Profilo nullo: CTA `Try again`
  dentro il blocco (prima empty senza azione, 01b "parziale"). Pubblico:
  i quattro testi piatti centrati ("No public dives", "No posts yet",
  "No photos yet", "No species logged yet") diventano blocchi
  `EmptyState` tipizzati del pattern condiviso, stessi titoli.

### 8 Momento
- Vedi tabella Momenti sotto.

### 9 Motion (charles-ux-animation)
- Unica durata presente nei tre file: lo scroll della tab strip pubblica
  (`Scrollable.ensureVisible`, 200ms) **non era gated** → ora durata 0
  con `disableAnimations` (+ guard `mounted`). Adesso nei tre file non
  resta nessuna durata non gated: `.enter()` di edit e mascot bob sono
  già gated in core (trasversali).
- Nessuna animazione aggiunta: le skeleton seguono `AppSkeleton` di
  sistema (già gated), gli stati si scambiano senza entrances nuove.

## Momenti: esito

| Momento | Esito | Motivo |
|---|---|---|
| S5 Empty states | **Applicato in parte** | Push tipizzato + CTA dentro il blocco dove esiste una prossima azione vera: profilo nullo → `Try again` (retry esistente). Empty pubblici tipizzati con `EmptyState`; nessuna CTA inventata, perché il visitatore non ha un prossimo passo in quella superficie. S5-1 (mood mascot) non applicato: restano le icone-piatto esistenti del pattern, nessun cambio visivo oltre il contenitore. S5-2 dato reale: nei vuoti pubblici non c'è un conteggio vero più vicino da mostrare senza inventarlo (il totale vite è dal profilo, ma ripetere "N dives" in "No public dives" sarebbe fuorviante con logbook privato). |
| S6 Successi brevi | **Non applica qui / già presente** | L'unico successo in scope è il salvataggio edit: già `AppMessenger.success('Profile saved')` + pop (S6 in forma toast). Il riepilogo S6-2 coi campi appena salvati (username/nome) richiederebbe cambiare la copy di esito e il flusso di conferma: proposto in Rimandati, non inventato come microcopy. |

## Rimandati (con motivo)

| Cosa | Motivo |
|---|---|
| 6 `watch` in radice di `ProfileScreen` (profilo, badges, life list, stats, impact, units) | Strutturale, come da brief: proposta, non refactor. Spezzare in `ConsumerWidget` per sezione (header / stats / recent / badges) con `select` dove serve, così il reload di un provider non ricostruisce tutta la pagina e gli skeleton per-sezione sono naturali. Tocca struttura/code, fuori scope meccanico. |
| Design 01a §8 non meccanico: sparkline decorative per stat card, slug che "nuota" sull'header, accenti pill streak/certifica fuori corallo, demo "Maya Chen" nel seed | Decisioni di design/token (03 è fonte #1, valori token non si cambiano in questa fase) e dato demo in script di seed fuori scope. Nessuna toccata. |
| Spinner immediato nel CTA Salva di edit (`_saving`) | La disciplina 300ms/500ms (pattern Auth) richiederebbe timer di visibilità nel flusso `_save`: tocca la logica di salvataggio, fuori dall'elenco meccanico. Proposta: stessa ricetta locale di `03-auth.md` §7. |
| S6-2 sul salvataggio edit (riepilogo con i campi veri, es. username nuovo) | Cambia la copy di esito del flusso: proposta, non microcopy di stato. |
| CTA nell'empty badges ("Complete dives…") | Il prossimo passo vero è loggare una immersion (quick log): aggiungerlo cambierebbe la navigazione da questa superficie, vietato dal brief. |
| Radice pubblica senza skeleton tipizzato | Il dato radice è il profilo stesso: lo spinner disciplinato di trasversali resta finché non arriva. Uno skeleton header pubblico è fattibile ma è un blocco dummy nuovo su una superficie read-only: proposto, non aggiunto. |
| `AppGhostButton` glass: bordo bianco alpha 0.42 in `ui_kit.dart` (core) | Stessa classe del fix header ma file fuori scope (componente condiviso): segnalato per lo step core. |
| `priorMinutes ?? 0` dentro `_profileDiveStatsProvider` | Provider/logica: se il paper logbook è in errore mentre i log sono caricati, le ore sottostimano. È logica, non presentazione: invariato, segnalato. |
| Finding `01cd` A1.3 su `settings_screen.dart:509` (subtitle «Everything you can unlock…») | Settings fuori scope dal brief: segnalato qui, non toccato. |
| Golden attesi | Nessun golden test referenzia queste tre schermate (grep in `test/`: solo cards/mascot/icons). Divergenze visive attese comunque su: skeleton stats/radice/edit, pill tab a 48, chip badge a 48, bordo header pieno, avatar pubblico/edit. NON rigenerati, come da brief. |

## Verifica (esiti esatti)

Baseline dichiarata prima delle modifiche:
`dart analyze` sui 3 file in scope: **9 info** (8 in `profile_screen.dart`:
3× `omit_local_variable_types`, 2× `require_trailing_commas`,
3× `prefer_const_constructors` su mascot Positioned; 1
`require_trailing_commas` in `public_profile_screen.dart`; nessuna
warning/error).
`flutter test --no-pub` pertinenti (widget, theme_contrast, empty_state,
async_value_widget): **20/20 verdi**.

Dopo le modifiche:
- `dart analyze` sugli stessi 3 file: **8 info, tutte preesistenti**
  (stessi siti/codici della baseline; risolta incidentalmente la
  `require_trailing_commas` pubblica riscrivendo il blocco avatar).
  **0 nuovi warning/errori.**
- Test pertinenti (widget, theme_contrast, empty_state,
  async_value_widget): **20/20 verdi** (ri-eseguiti dopo l'ultima
  modifica).
- Suite completa `flutter test --no-pub`: **209/209 verdi**.
- Contrasto bordo header calcolato sui token reali (formula WCAG):
  alpha 0.5 = 1.93 (`#12979F`) / 2.39 (`deep`); bianco pieno = 3.53 /
  4.95 / 11.37 (`abyss`) — tutti ≥3:1.
- Hit ≥48 verificati da codice/misure: strip tab `SizedBox`+`ConstrainedBox`
  48, chip badge `ConstrainedBox(minHeight:48)`, righe nav 36+20=56,
  resto via tema/core come sopra. Nessun test usa-e-getta aggiunto:
  i conteggi/skeleton sono condizionali su `valueOrNull`, coperti da
  analyze + suite; il runtime visivo resta da guardare (vedi Rischi).
- Ambiente: `C:\Users\alefare\flutter-sdk\bin\flutter.bat` / `dart.bat`
  (non in PATH; `rtk` non disponibile in questa shell, usati i binari
  diretti); nessun `flutter run`.

## Rischi residui

- **Nessun render**: altezze degli skeleton (banda header radice, form
  edit) sono stimate dalle misure caricate, non guardate a schermo; a
  390px con font reali lo skeleton radice potrebbe differire di qualche
  pixel dalla pagina caricata (salto piccolo, non dati falsi). Serve una
  occhiata a render prima di chiudere.
- **Skeleton stats in reload con errore**: se stats è in errore e poi
  arriva un retry riuscito, la griglia passa da `—` ai numeri veri senza
  skeleton intermedio (corretto: mai 0), ma con un cambio di valori
  visibile. Accettato: è il comportamento "mai dichiarato falso".
- **Follow disabilitato in loading**: `AppCta` lo mostra a opacità 0.5;
  lo stato "non ancora noto" è comunicato anche dai `—` nei conteggi
  (mai solo-colore), ma un lettore di schermo annuncia il bottone come
  disabilitato senza spiegazione: coerente con "non inventare".
- **Avatar edit**: le iniziali vengono dai controller al momento del
  build; digitando un nome nuovo la preview non si aggiorna finché non
  rebuilda per un'azione foto (comportamento preesistente della preview,
  invariato).
- **Semantics non esercitate** su device/lettore di schermo reali:
  pattern copiato dai precedenti verificati in codebase (dive-log list),
  non provato a runtime. Tastiera fisica idem.
- Contrasto header misurato sugli stop del gradiente token, non
  campionato sui pixel renderizzati (la wave dipinge altri strati sopra
  la banda: il bottone sta nella zona superiore, stops più chiari
  misurati per primi).
