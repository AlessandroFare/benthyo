# 03 — Auth (Fase 3, unità Auth)

> Scope: solo `welcome_screen.dart`, `login_screen.dart`, `register_screen.dart`,
> `check_email_screen.dart`, `onboarding_screen.dart` (+ questo file).
> Branch `revisione-redesign` invariato, nessun commit. Logica auth/provider/
> retry, navigazione, copy esistente e firme pubbliche invariati (eccezioni
> documentate sotto: etichetta divisore welcome e parole di stato S2).
> Fonti: `01-audit.md`, `01a-unslop.md` §1/§§11–12, `01b-polish.md` (score
> Welcome/login **6**, tabella stati §1, motion §3), `01cd` (nessun finding
> copy/motion specifico su queste schermate oltre l'inventario motion),
> `02-momenti.md` S1/S2/S6, `03-trasversali.md` (spinner disciplinato già in
> `AsyncValueWidget`), `REDESIGN/03-direzione-finale.md` (token invariati).
> Metodo: skill `charles-unslop` (passate 1–9), `charles-polish` (stati),
> `charles-ux-animation` (frequenti = niente animazione; shake+focus solo su
> submit, mai su blur) lette in `C:\Users\alefare\scuba\.agents\skills\`
> (il path `C:\Users\alefare\.agents\…` del brief non esiste, come già in
> `01cd`/`02-momenti`). Nessuno script delle skill eseguito.

## Punteggio

| Superficie | Prima (01b) | Dopo (stimato) |
|---|---|---|
| App Welcome / login (+ register, check-email, onboarding) | **6** | **7** |

Ancora 7 = stati progettati e motion corretti, niente di memorabile
ancora verificato a render. Il salto 6→7 è per: gerarchia welcome a un solo
primario, errori per-campo con focus sul primo, loading submit disciplinato
identico ovunque, target ≥48, reduced-motion chiuso nei punti scoperti.
Non 8: nessun render possibile in questa fase (`flutter run` vietato dal
brief) e restano i rimandati sotto (headline fuori scala, social compatti
ancora pieni).

## Finding corretti, per passo

### 1 Copy
- Welcome: divisore `or with email` → `or continue with` (microcopy di
  coerenza resa necessaria dal riordino delle azioni, passo 2).
- Login/register: parole di stato S2 `Ready` / `Not ready yet` (microcopy
  di stato, vedi Momenti). Nessun'altra copy toccata.

### 2 Layout
- Welcome (01a §1, 01b §2 "medium", audit #16, Von Restorff): prima quattro
  azioni pieni concorrenti (social, corallo, ghost). Ora: **1 primario
  pieno corallo** `Create account` (`AppCta`) per primo, `Sign in` ghost
  glass secondario quieto, divisore, riga social neutra (Apple nera/Google
  bianca, variante `compact` esistente), infine il guest come text-link.
  Stessi widget e stesse navigazioni, solo ordine e `order` di entrata
  rinumerati.

### 3 Spacing
- Welcome "Browse the chart without an account": da `GestureDetector` con
  padding verticale 8 (hit ≈32dp, 01b medium) a `TextButton` con
  `minimumSize` 48×48 (hit ≥48 verificato in test: altezza misurata ≥48).
- Riga prontezza S2 sempre presente dal primo frame (nessun salto quando
  la parola cambia: la barra è `Expanded`, il resto del layout non si muove).

### 4 Type
- Nessuna modifica (vedi Rimandati: headline welcome 52px).

### 5 Colour (testi dai token, niente alpha arbitrari sui testi)
- Welcome: sottotitolo da bianco α0.92 → `AppColors.darkInk`; etichetta
  divisore da α0.75 → `AppColors.darkInk2` (10.34 su darkGround, 03 §1.3);
  link guest da α0.85 → `AppColors.darkInk`. Alpha decorativi invariati
  (linee divisore, painter dello sfondo: non sono testo).
- Login/register: sottotitolo header da bianco α0.78 → `Colors.white`
  pieno (su `deep #0E7C86` = 4.95, 01b; l'alpha lo avvicinava al fondo).
- Onboarding: eyebrow e riga riepilogo da `AppColors.deep` fisso (in tema
  scuro scende sotto soglia) → `kickerOn(context)`, l'helper token già
  usato da `Kicker` (deep2 chiaro / data scuro).
- Banner errore login/register: invariati (testo già pieno su tinta
  semantica esistente; l'alpha è sul fondo/bordo, non sul testo).

### 6 Icons
- Onboarding `_TopBar`: residuo custom `IconButton(Icons.arrow_back)`
  sostituito dal back unico `AppIconButton.back` (48dp, come in register).
  Lo spazio vuoto allo step 0 resta senza altezza forzata (il test
  esistente a viewport 600px lo richiede: forzando 48px il CTA usciva).

### 7 Details / stati (charles-polish)
- **Label vere**: già presenti su tutti i campi (login email/password;
  register username/full name/email/password, il solo `hintText` su
  username è aggiuntivo, mai unica label). Nessuna modifica necessaria,
  verificato.
- **Errori per-campo + focus primo**: i validator esistenti erano già
  per-campo; mancava il focus. Ora allo submit invalido il focus va al
  primo campo in errore (login: email→password; register:
  username→email→password, ordine visivo) usando gli **stessi** validator
  estratti in metodi (singola fonte, regole invariate: `contains('@')`,
  lunghezza ≥6, regex username). Verificato in widget test: dopo submit
  vuoto, `focusNode.hasFocus` sul campo giusto e messaggi visibili.
- **Shake**: resta solo sugli errori server (comportamento preesistente,
  già gated). Scoperto in verifica: aggiungere lo shake anche sulla
  validazione **cancella** i messaggi di campo appena mostrati (il wrapper
  `animate(key: ValueKey(count))` ricrea il sottoalbero del form). Quindi
  validazione = focus + messaggio al campo, server = banner + shake.
  Proposta in Rimandati.
- **Loading submit disciplinato** (login submit + resend, register,
  check-email resend): stessa regola di `AsyncValueWidget` (03-trasversali
  §1) — il trigger risponde subito (disabled), spinner solo dopo 300ms,
  tenuto ≥500ms una volta mostrato; prima dei 300ms resta l'etichetta.
  Implementazione locale per file (timer + `DateTime`), nessuna modifica a
  `ui_kit`. Prima: spinner immediato in tutti e tre i CTA.
- **Hit ≥48**: oltre al guest welcome, verificato che gli altri target
  testuali (`TextButton` resend/browse login, "Already have an account?"
  register, skip/conti onboarding, visibilità password) sono già ≥48 via
  tema (`minimumSize` 48 in `app_theme.dart`); nessun residuo <48 in scope.

### 8 Momento
- **S2 applicato** (login + register): linea di profondità = prontezza del
  form. Barra sottile (track `ruleOn`, riempimento `AppColors.deep`)
  proporzionale ai campi validi secondo i validator esistenti (login 2
  campi, register 3 — il full name è opzionale e non conta) + **parola di
  stato sempre presente** (`Ready` / `Not ready yet`, mai solo-colore).
  Nessuna nuova telemetria né dati: si riusano controller e listener già
  presenti (register li aveva già per il password meter). Nessuna
  animazione mentre si digita (feedback da tastiera = istantaneo,
  `charles-ux-animation` Q1) → reduced-motion rispettato per costruzione.
- **S1 declinato in questa fase** (proposta sotto): richiederebbe un nuovo
  movimento (discesa one-shot di Nudi lungo un filo) e una ristrutturazione
  del layout welcome (oggi `StatelessWidget` con spacer e mascotte bobbing
  a fianco del sottotitolo). Non riusa motion esistenti senza inventarne:
  fuori dallo scope meccanico come da brief.
- **S6 già presente, nessuna modifica semantica**: check-email mostra già
  l'email reale digitata, il prossimo passo e la conferma di reinvio
  (S6-2). Applicata solo la disciplina spinner sul resend. Gli altri
  successi (post-login → mappa, salvataggio log) vivono fuori dai file in
  scope o richiedono cambi di navigazione: rimandati.

### 9 Motion (gating reduced-motion, ux-animation)
- Login/register: entry 600ms (fade+slide) **non era gated** → con
  `disableAnimations` il controller parte già a valore finale
  (`didChangeDependencies`, stesso pattern di mascot/sounding).
- Login: `AnimatedSize` del banner errore → durata 0 con reduced-motion.
- Onboarding: `_go` usa `jumpToPage` con reduced-motion (prima
  `animateToPage` 400ms sempre); barra di progresso `AnimatedContainer`
  → durata 0. Già gated e invariati: `.enter()`/`.bob()` welcome e header,
  shake, meter password register, mascot interno.

## Momenti: esito

| Momento | Esito | Motivo |
|---|---|---|
| S1 Nudi lungo il filo Sounding | **Declinato (proposta)** | Nuova animazione/layout oltre lo scope meccanico; `showSounding` è un dialog a tutto schermo, non riusabile come filo in welcome. Costo stimato in 02-momenti: 4–8h (welcome stateful + discesa one-shot gated + composizione ancorata in basso). |
| S2 Linea di profondità = prontezza | **Applicato** | Riusa validator/controller esistenti, parola di stato obbligatoria, zero animazione da tastiera. |
| S6 Riepilogo col dato vero | **Già presente in check-email** | Email reale + prossimo passo + esito resend già implementati; gli altri flussi di conferma sono fuori scope file/navigazione. |

## Rimandati (con motivo)

| Cosa | Motivo |
|---|---|
| `SocialSignInButtons` compact: Apple/Google ancora blocchi pieni h54 (neutri, dopo il primario) e spinner immediato nel file social | File fuori scope (brief). Quietarli (variante outlined, altezza, spinner disciplinato) va fatto lì; segnalato, non toccato. |
| Headline welcome 52px/w700 vs display 28/600 di 03 §2.2 | Cambio di scala/composizione e decisione di sistema (hero), non nel perimetro meccanico elencato; la font è già Jakarta via tema. Proposta al proprietario. |
| Shake anche su errore di validazione | Confligge con `flutter_animate` keyed (ricrea il sottoalbero e cancella gli errori di campo, verificato). Servirebbe uno shake su `Transform` stabile (pattern `AnimatedBuilder`): proposta, non inventata qui. |
| S1 discesa di Nudi | Vedi Momenti (4–8h, animazione nuova). |
| Conferma post-login (S6 fuori check-email) | Tocca navigazione/flussi fuori scope. |
| Golden attesi | Nessun golden test referenzia welcome/login/register/onboarding (grep in `test/`: 0). Cambi visivi attesi comunque su: ordine azioni welcome, righe prontezza, back circolare onboarding, testi pieni. NON rigenerati, come da brief. |

## Verifica (esiti esatti)

Baseline dichiarata prima delle modifiche:
`dart analyze` sui 5 file in scope: **0 issue**.
`flutter test --no-pub` pertinenti (onboarding, onboarding_flow,
theme_contrast, widget): **17/17 verdi**.

Dopo le modifiche:
- `dart analyze` sugli stessi 5 file: **0 issue** (0 nuovi warning/errori).
- Test pertinenti (onboarding, onboarding_flow, theme_contrast, widget,
  sounding): **20/20 verdi**.
- Suite completa `flutter test --no-pub`: **209/209 verdi**.
- Verifica runtime aggiuntiva (test usa-e-getta, poi rimosso e non in diff):
  4/4 — prontezza login/register (`Not ready yet` → `Ready` digitando),
  focus sul primo errore con messaggi visibili (login email, register
  username), guest welcome ≥48 e ordine Create < Sign in < Apple,
  login con reduced-motion a riposo. Ha anche provato il conflitto
  shake/validazione descritto sopra.
- Ambiente: `C:\Users\alefare\flutter-sdk\bin\flutter.bat` / `dart.bat`
  (non in PATH); nessun `flutter run`, nessuno screenshot di render.

## Rischi residui

- **Nessun render**: gerarchia welcome, righe prontezza e back circolare
  sono verificati solo da widget test a 800px; a 390px con font reali non
  sono stati guardati (il fallback dei test allarga i testi: il lockup a
  390px va in overflow nel test, limite preesistente dell'ambiente, non
  delle modifiche). Serve una occhiata a render prima di chiudere.
- La tenuta minima dello spinner (500ms) ritarda di quel resto la
  navigazione post-login e la comparsa dell'errore server, solo quando
  la risposta arriva dopo 300ms: è la disciplina richiesta, ma è latenza
  percepibile sul percorso lento.
- La prontezza eredita le regole esistenti (email = contiene `@`): non è
  una validazione nuova, ma la barra può dire "Ready" con un email debole
  esattamente come il submit già accettava.
- Contrasto dei testi su gradiente (welcome/header) ancorato alle coppie
  misurate in 03 §1, non campionato sui pixel renderizzati.
- Tastiera fisica/lettore di schermo non esercitati su device reale.
