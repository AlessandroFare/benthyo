# 02 — Momenti (Fase 2, sole proposte)

> Branch `revisione-redesign`, sola scrittura di questo file: nessun codice,
> nessun asset generato, nessuno script di skill eseguito.
> Metodo: `charles-unslop` SKILL.md §8 "The moment" + `references/visuals.md`
> (Fields) ed `effects.md` (solo lettura), in
> `C:\Users\alefare\scuba\.agents\skills\charles-unslop\` (il path
> `C:\Users\alefare\.agents\…` del brief non esiste: stessa correzione già
> in 01cd). "Direction" saltata per override: sistema già deciso in
> `REDESIGN/03-direzione-finale.md` — Airbnb-led, foto-first, corallo nostro
> `#FF7A55`+`onAccent #10202A`, Plus Jakarta Sans unica (display max 28/600),
> canvas bianco, raggi 8/14/20/full, un'ombra sola su flottanti, press
> `scale(0.92)`. Le regole numeriche della skill **non** sovrascrivono 03:
> le idee che vorrebbero cambiare il sistema sono in fondo (§5), separate.
> Evidenza visiva: `baseline/01` onboarding, `02` welcome, `10` hero landing,
> `20` login dashboard (lette in questa fase) + screenshot/codice di Fase 1
> (`01a`/`01b`/`01cd`/`01`) per il resto. Mondo ammesso dal brief: scala di
> profondità, isobate/contorni, dati reali, mascotte Nudi esistente, firma
> Sounding esistente. Niente immagini generate, niente stock: foto solo
> reali/satellitari già nel prodotto, con credito.

Legenda per idea — **Test-Idea**: descriverla togliendo lo styling, resta
un'idea? · **Test-Riposo**: il primo frame è già composto, senza dead
stretch? · **Dati**: SÌ/NO con campo/provider citato · **Senza JS**:
leggibilità se JS assente (app Flutter: N/A, contenuto nativo a riposo) ·
**Reduced-motion**: comportamento col gate esistente · **Costo**: ore
stimate per implementare/verificare quella superficie.

---

## 1) Classificazione: ingresso vs uso

Skill §8, albero del tempo di permanenza: minuti/quotidiano → superficie
neutra, il momento è il contenuto; secondi/doorway → un momento è ammesso
se passa i cinque controlli (ragione, ≤3 hue dal mondo, struttura reale,
UI quieta, stock-check). Qui "ingresso" = l'utente resta pochi secondi.

| # | Superficie d'ingresso (secondi) | Perché è doorway |
|---|---|---|
| S1 | App primo avvio: onboarding → welcome (splash incluso, v. nota) | Prima cosa vista, una tantum |
| S2 | App login / register | Gate d'ingresso; form quotidiano per chi torna |
| S3 | Landing hero (desktop + mobile) | Prima piega pubblica, visita una tantum |
| S4 | Dashboard login operatore | Gate del chart desk; quotidiano per l'operatore |
| S5 | Empty states chiave (pattern condiviso) | L'utente ci arriva senza contenuto: il vuoto è esso stesso una porta |
| S6 | Successi brevi: check-email, conferma log/booking/avvistamento | Esito in pochi secondi, poi si prosegue |

**Superfici d'uso — nessuna decorazione, il momento è il contenuto**
(dichiarato qui, dettaglio §4): mappa Explore + sheet/preview, directory,
dettaglio sito e dettaglio specie (l'hero foto/satellite è contenuto, non
decorazione aggiunta), My Dives lista+dettaglio, Sea life browser/feed,
Trips lista+dettaglio, Profile, ricerca globale, form di creazione/
modifica; dashboard Today/Overview/KPI/tabelle/chat/analytics/settings;
corpo landing sotto l'hero (sezioni e cataloghi: screenshot e dati reali
sono già il contenuto). Anche loading/error/offline/permessi non sono
momenti: lo skeleton a misura del contenuto è funzione, non decorazione.

Nota splash (`/` → `auth/splash_screen.dart`, transitoria a ogni lancio):
nessun momento oltre lockup statico su canvas/dark già presente; qualunque
animazione qui si pagherebbe a ogni avvio. È dentro S1 solo come vincolo.

---

## 2) Idee per superficie (5 famiglie × 6 superfici = 30)

### S1 — App primo avvio: onboarding → welcome

Stato rilevato (01a §1, 01b): onboarding con Nudi grande centrato, molto
vuoto sotto, solo "Start" + link account senza bypass visibile; welcome con
headline generica "Every dive, remembered." e quattro bottoni pieni
concorrenti (1 primario è già correzione Fase 1 #16: qui si propone solo il
momento, non si ri-decide la gerarchia bottoni).

**S1-1 · Comportamento** — Nudi scende lungo il filo di sounding esistente
(`core/widgets/sounding.dart`, anelli-contorno a `:294-318`) e si ferma alla
profondità della prima azione: "entrare" = immergersi.
Test-Idea: sì, resta senza styling ("il personaggio scende lungo un filo
misurato fino al comando"). Test-Riposo: sì solo se headline+copy+azioni
stanno subito sotto Nudi a fine discesa — nel frame attuale il vuoto
centrale lo fa fallire, va composto ancorando il blocco in basso.
Dati: SÌ, nessun dato utente (guest); painter/widget già in repo.
Senza JS: N/A Flutter. Reduced-motion: nessuna discesa, Nudi fermo sul filo
(pattern `benthyo_mascot.dart` già gated). Costo: 4–8 h. Rischio: basso;
la discesa deve essere una tantum (mai in loop, v. bob esistente 1900 ms).

**S1-2 · Contenuto reale** — Sotto il claim, un'unica riga di conteggi veri
del catalogo (36.690 siti / 6.473 relitti / 7.893 centri) al posto dello
slogan sostituibile.
Test-Idea: sì ("i numeri del prodotto aprono la porta"). Test-Riposo: sì,
riga attiva sotto il claim senza spostare il resto. Dati: **NO in app** —
i conteggi esistono solo in `apps/landing/assets/explore/meta.json`
(`sites.dive_site` 36690, `wreck_registry` 6473, `operators` 7893,
generato 2026-12-04); `welcome_screen.dart` non consuma quel file e nessun
provider conteggi-light in app è stato verificato in Fase 1. Senza JS: N/A.
Reduced-motion: irrilevante (testo). Costo: 6–12 h + endpoint/provider
leggero. Rischio: medio — numero stale se hardcoded; è una delle 3 idee
con dati mancanti (§6).

**S1-3 · Proporzione** — Nudi al 70% della larghezza, ancorato alla fascia
azioni in basso (niente centratura verticale con vuoto).
Test-Idea: **debole da sola** ("una immagine grande" non è un'idea;
regge solo come appoggio di S1-1). Test-Riposo: sì, elimina il dead stretch
dell'onboarding attuale. Dati: SÌ (asset esistente). Senza JS: N/A.
Reduced-motion: irrilevante. Costo: 1–3 h. Rischio: basso; su schermi alti
il blocco resta basso e la fascia alta è mondo (contorni, S1-5), non vuoto.

**S1-4 · Tipografia** — Il titolo è l'istruzione già vera in onboarding
("Find the dive site, book the boat, keep the logbook.", scala 03 display
28/600), non lo slogan di marca.
Test-Idea: sì ("il lavoro dell'utente è il titolo"). Test-Riposo: sì con
S1-3 (titolo+sottotitolo+1 primario compongono il frame). Dati: SÌ, copy
statica esistente. Senza JS: N/A. Reduced-motion: irrilevante. Costo: 1–2 h.
Rischio: basso — è copy, va nella passata Fase 1, non richiede font nuovi.

**S1-5 · Superficie/oggetto** — Sfondo = carta nautica: isobate del
`ContourPainter` esistente (`core/widgets/contour_painter.dart:5-13`, già
usato a alpha 0.16 in `parallax_hero_photo.dart:76-78`) solo nella fascia
alta, azioni su fondo pieno.
Test-Idea: sì ("la superficie del prodotto accoglie"). Test-Riposo: sì se
le azioni restano su strato pieno; no se le linee passano sotto i bottoni.
Dati: SÌ (painter + coordinate già in dataset per le isobate vere).
Senza JS: N/A. Reduced-motion: superficie statica. Costo: 3–6 h.
Rischio: medio-basso — linee dietro il testo = contrasto/confusione;
limite: hairline decorativa, mai sotto controlli.

**Raccomandazione S1: S1-1 (discesa lungo il sounding).** È l'unica idea di
questa superficie che un concorrente-logbook non potrebbe copiare, usa
firme esistenti (Nudi + Sounding) ed è una tantum.
Runner-up: S1-4 — costa quasi zero e corregge il claim generico senza
toccare layout; da abbinare comunque a S1-1 in Fase 3.

### S2 — App login / register

Stato (01b §1): spinner nel CTA già responsivo, banner errore+resend
esistenti, mascotte in testa; il successo post-login è "parziale: nessun
che succede ora" (è S6). Il form resta quieto: ogni idea sta ai margini.

**S2-1 · Comportamento** — Una linea di profondità sul bordo del form si
allunga con i campi compilati e si ferma (tocca fondo + parola "Ready")
quando email/password sono valide: lo stato del form si legge come
profondità raggiunta.
Test-Idea: sì ("la validazione è una discesa che arriva in fondo").
Test-Riposo: sì se a form vuoto la linea è corta in alto e il frame resta
composto da titolo+mascot piccola+campi. Dati: SÌ, validazione già in
`login_screen.dart`/`register_screen.dart`. Senza JS: N/A.
Reduced-motion: linea che appare senza animazione (nessun conteggio).
Costo: 6–10 h. Rischio: medio — mai solo-colore: la parola di stato è
obbligatoria (stati sempre parola+segno, 03 §1.4).

**S2-2 · Contenuto reale** — Intestazione con una vera foto-satellite di un
sito reale del catalogo (coordinate già nel dataset, credito imagery come
in directory) invece della mascotte.
Test-Idea: borderline ("una foto vera invece di un disegno" è scambio di
visual, non idea; diventa idea solo se il sito scelto dice qualcosa).
Test-Riposo: sì come card 4:3 sopra il form. Dati: **NO significativo** —
le coordinate ci sono, ma scegliere *quale* sito pre-login richiede
geolocalizzazione (consenso, attrito all'ingresso) o un sito fisso
arbitrario: contenuto vero ma senza ragione per chi guarda. Senza JS: N/A.
Reduced-motion: irrilevante. Costo: 4–8 h. Rischio: medio — credito a
corpo piccolo illeggibile; foto dietro il form vietata (03 §4).

**S2-3 · Proporzione** — Il form è il 70% dello schermo; Nudi ridotto a
firma piccola in testa (24–32 px), non illustrazione.
Test-Idea: debole da sola (è layout, non concetto). Test-Riposo: il più
forte di questa superficie — nessun vuoto, il compito riempie lo schermo.
Dati: SÌ. Senza JS: N/A. Reduced-motion: irrilevante. Costo: 1–3 h.
Rischio: basso. Da solo non è un momento: è la cornice che rende credibili
le altre idee.

**S2-4 · Tipografia** — Il titolo cambia con lo stato reale: a errore,
"Sign in" diventa la frase d'errore già prodotta da `friendlyAuthMessage`
(oggi in banner sotto), il resto del form non si sposta.
Test-Idea: sì ("l'esito è il titolo"). Test-Riposo: sì, il frame a riposo
è il normale titolo+form. Dati: SÌ, messaggi auth esistenti
(`auth_messages.dart`). Senza JS: N/A. Reduced-motion: cambio istantaneo.
Costo: 2–4 h. Rischio: basso-medio — lo screen reader deve sentire lo
stesso esito una volta sola (tenere `role=alert`/live-region sul banner,
titolo solo visivo).

**S2-5 · Superficie/oggetto** — Il form vive su una "scheda di bordo"
(pannello 20 px 03 §3) con isobate solo nell'intestazione; la scheda è la
carta nautica da compilare.
Test-Idea: sì, debole ("form su una pagina di logbook"). Test-Riposo: sì
se pannello piatto, niente ombra+bordo+ombra impilate (segno Details 01a).
Dati: SÌ, `ContourPainter` esistente è decorativo: nessuna isobata reale
è richiesta a questa profondità. Senza JS: N/A. Reduced-motion: statica.
Costo: 4–6 h. Rischio: basso-medio — nesting cartella-una-cartella se la
scheda sta dentro uno scaffold già pannellato: verificare a render (§6).

**Raccomandazione S2: S2-1 (linea di profondità = prontezza).** Distintiva,
riusa la firma Sounding in forma utile e non richiede dati nuovi; la parola
di stato la rende accessibile anche senza animazione.
Runner-up: S2-4 — economica, migliora il momento peggiore (l'errore) e si
riusa identica in S4. S2-3 è la cornice consigliata comunque (passata Fase 1).

### S3 — Landing hero

Stato (01a §9, 01b §2): claim specifico forte, telefono con mappa reale,
due CTA corallo identiche, numeri ripetuti 3× (01cd A2.1), banda vuota
sinistra sotto la scala, pill mobile impilata male. Il momento esiste già
in parte: qui si propone come chiuderlo, nei token 03 (hero dark invariato).

**S3-1 · Comportamento** — Il cursore sulla scala di profondità già in hero
(oggi campione fisso "38.4 m", 01cd A3.2) scende con la scelta nella search
pill fino alla profondità reale del sito selezionato.
Test-Idea: sì ("la ricerca si misura in metri"). Test-Riposo: sì, a riposo
la scala è già composta con marker sul campione dichiarato. Dati: SÌ —
`depthM`/profondità sono campi dei siti nel dataset (dettaglio sito li
mostra già); la pill è un form reale verso `/explore?q=`. Senza JS: sì,
scala+testo sono in HTML statico, il demo ha già fallback `<img>`
(`app-demo.js`). Reduced-motion: marker fermo, nessuno scroll collegato
(gate CSS `styles.css:894-899` + early-return `home.js` già presenti;
parallasse JS da riverificare a runtime, 01b). Costo: 6–12 h. Rischio:
basso — solo `transform`, niente layout.

**S3-2 · Contenuto reale** — I numeri veri detti una volta sola: una riga
proof sotto la pill (36.690 siti · 6.473 relitti · 7.893 centri da
`meta.json`, verificato in questa fase) e via le ripetizioni hero.
Test-Idea: sì ("la prova è il conteggio del catalogo, detto una volta").
Test-Riposo: sì, sostituisce l'attuale riga-link duplicata. Dati: SÌ,
`build.mjs` inietta già `{{sites}}`/`{{wrecks}}`/`{{centres}}` da
`meta.sites.*` (01cd A3). Senza JS: sì, valori iniettati a build nell'HTML.
Reduced-motion: irrilevante. Costo: 3–6 h (in gran parte la correzione
copy Fase 1 #12). Rischio: basso.

**S3-3 · Proporzione** — Il telefono (demo vera) sale dal bordo inferiore
e taglia la piega a destra fino al ~70% dell'altezza hero: la banda vuota
sinistra sparisce perché il prodotto entra in scena, headline resta in
zona calma dark.
Test-Idea: sì (è il pattern "product view rises from bottom edge" di
`visuals.md` §3, qui con la mappa vera invece di un mock). Test-Riposo:
sì a desktop; a mobile va impilato (telefono dopo pill, ridotto) per non
ripetere il difetto pill/orb di 01a. Dati: SÌ, demo/fetch già presenti con
stati loading/error nel codice. Senza JS: sì, fallback immagine già
previsto. Reduced-motion: nessun parallasse aggiuntivo; reveal esistenti
già gated. Costo: 2–4 h CSS. Rischio: basso-medio — telefono tagliato non
deve coprire footer/dock (segno landing 01b): verificare a 390/768/1280.

**S3-4 · Tipografia** — Momento tipografico *dentro* 03: H1 display 28/600
tracking −0.01em + la riga conteggi in body 16/500 come unico "numero
grande di significato": la gerarchia è scala+colore, non taglia-choc.
Test-Idea: **FAIL da sola** ("titolo ben composto" non è un'idea);
passa solo come veicolo di S3-2. Test-Riposo: sì. Dati: SÌ. Senza JS: sì.
Reduced-motion: irrilevante. Costo: 1–2 h. Rischio: nullo.
Un display oltre 28 px sarebbe cambio di sistema: §5, non raccomandato.

**S3-5 · Superficie/oggetto** — Campo hero = foto reef reale già in pagina
(`assets/reef.jpg`, Amanda Meyer/USFWS public domain, credito a
`index.html:277-281`) a tutto sfondo con scrim misurato ≥4.5 sotto il testo.
Test-Idea: sì ("il reef vero è il fondo"). Test-Riposo: solo con scrim
misurato sul pixel (03 §4); senza misura è un azzardo, non un frame.
Dati: SÌ (foto+credito già spediti, oggi in `.depth-band` più sotto).
Senza JS: sì (è una foto in HTML). Reduced-motion: foto statica.
Costo: 8–16 h incluse misure di contrasto. Rischio: **alto** — contrasto
su foto, peso della foto 1920 px, e contrasta con "hero dark invariato"
(03 §6): per questo è anche nelle proposte di sistema (§5).

**Raccomandazione S3: S3-3 (telefono che sale dal fondo).** Chiude il
dead band senza inventare nulla: la mappa vera è già il contenuto più
distintivo della pagina e il frame a riposo migliora subito.
Runner-up: S3-2 — è metà correzione Fase 1 e metà momento; combinata con
S3-3 rende la prova credibile in una sola occhiata.

### S4 — Dashboard login (operatore)

Stato (01a §10, 01b §2/§3): split picture/form di default, sounding "38 M"
+ coordinate Ustica già presenti, draw dei contorni ~1.9 s gated ma pagato
a ogni login (01cd C6), token vecchi (correzione Fase 1 #5). Attenzione
frequenza: per l'operatore è quotidiano — il momento deve costare ~0 s
alle visite successive. Solo il login è stato visto (niente credenziali:
§6).

**S4-1 · Comportamento** — Il draw dei contorni/sounding avviene pieno solo
al primo login del giorno/sessione; ai successivi la carta è già lì
(versione ridotta ≤300 ms o istantanea).
Test-Idea: sì ("la carta si apre una volta, poi resta sul tavolo").
Test-Riposo: sì — a riposo le isobate sono già disegnate e composte.
Dati: SÌ, flag locale di sessione/giorno (nessun dato utente). Senza JS:
no — dashboard SPA, il login senza JS non è utilizzabile oggi e questa
idea non peggiora il caso. Reduced-motion: già gated
(`useReducedMotion`, `Login.tsx:114,222`); con reduce resta istantaneo.
Costo: 2–4 h. Rischio: basso.

**S4-2 · Contenuto reale** — Il pannello mostra il prossimo departure vero
del centro (data/barca) sotto il sounding.
Test-Idea: sì, sarebbe la più utile. Test-Riposo: sì. Dati: **NO** —
pre-login l'identità operatore non è nota; il dato richiede auth (provider
slot esiste solo dopo il login). Senza JS: no (SPA). Reduced-motion:
irrilevante. Costo: 8–16 h + contratto dati pre-auth. Rischio: medio-alto
(privacy/fusione identità): è una delle 3 idee con dati mancanti (§6).

**S4-3 · Proporzione** — Il form è il 70% della scena; il pannello carta si
riduce a striscia sounding verticale (~64 px): la firma resta, il lavoro
non divide lo schermo 50/50.
Test-Idea: debole da sola (layout), forte come cornice. Test-Riposo: sì,
elimina lo split-screen di default segnalato da 01a. Dati: SÌ.
Senza JS: no (SPA). Reduced-motion: irrilevante. Costo: 3–5 h.
Rischio: basso; a mobile impilare form prima, striscia dopo.

**S4-4 · Tipografia** — Regola unica ovunque (stessa di S2-4): titolo
"Sign in" una volta sola; a errore il titolo diventa l'esito, e la forma
profondità è unificata ("38 m", minuscolo: 01cd A4.1).
Test-Idea: sì (l'esito è il titolo; il numero è misurato, non decorativo).
Test-Riposo: sì. Dati: SÌ, stati `role=alert`/`role=status` già in
`Login.tsx:317-337`. Senza JS: no (SPA). Reduced-motion: istantaneo.
Costo: 1–2 h. Rischio: basso (vedi nota SR in S2-4).

**S4-5 · Superficie/oggetto** — Campo = la carta nautica stessa: isobate
SVG già disegnate da `Login.tsx` su canvas bianco (token 03), sounding
come unico segno verticale; form su colonna bianca piena, mai sopra le
linee.
Test-Idea: sì ("il chart desk è letteralmente una carta"). Test-Riposo:
sì se form isolato su bianco; no se il testo sta sulle isobate.
Dati: SÌ (SVG esistente). Senza JS: no (SPA). Reduced-motion: già gated.
Costo: 4–8 h, gran parte già nella migrazione token Fase 1 #5.
Rischio: medio-basso — contrasto del testo sulle linee e densità delle
isobate a 390 px (assottigliare/ridurre sotto breakpoint).

**Raccomandazione S4: S4-1 (draw pieno una volta, poi carta già aperta).**
È comportamento, costa poco, e trasforma il difetto C6 (1.9 s a ogni login)
nella firma: la carta "impara" che ci sei già stato.
Runner-up: S4-3 — la striscia sounding conserva l'identità togliendo lo
split di default; S4-5 è il naturale compagno visivo appena i token 03
sbarcano (Fase 1 #5).

### S5 — Empty states chiave (pattern condiviso)

Superficie = il componente, non una schermata: `EmptyState` mobile
(38 occorrenze in `features/`, `core/widgets/empty_state.dart`) e
`EmptyState` dashboard (84 in `components/`, inventario §4), con le
istanze critiche di Fase 1: My Dives "Log your first dive" (mascot hello),
Trips lista (mascot hello + CTA), Directory nessun risultato (mascot
think + "Clear filter"), Trips dettaglio "No divers added yet." **senza
CTA** (01a/01b, tips #19), Life list vuota (mascot idle, `life_list_screen.dart:174-175`).

**S5-1 · Comportamento** — Il mood di Nudi già codifica il *tipo* di vuoto
(hello = prima volta, think = nessun risultato, idle = lista personale
vuota) e risponde al tocco con il tickle esistente (560 ms, gated):
la mascotte non decora, classifica.
Test-Idea: sì ("il personaggio dice che vuoto è, e reagisce al tocco").
Test-Riposo: sì, mascot statica sopra titolo+CTA. Dati: SÌ, enum
`MascotMood` già usato nei call-site citati. Senza JS: N/A (dashboard: SPA).
Reduced-motion: già gated in `empty_state.dart:39-50` e nel mascot.
Costo: 1–3 h (mostly allineare le poche istanze senza mood). Rischio:
basso — vietato su error/loading: lì il mood mentirebbe.

**S5-2 · Contenuto reale** — Ogni empty dice il dato vero più vicino e
mette la CTA *dentro* il blocco: es. Trips-dettaglio mostra `startDate`
reale del viaggio (`trip_detail_screen.dart:97-98`) accanto a "Add
divers"; Directory mostra la query/filtro attivo; Life list mostra
`lifeListProvider.length` (già contato in `life_list_screen.dart:55`) o
0→"nessuna specie ancora" senza inventare totali.
Test-Idea: sì ("il vuoto si misura sul tuo prossimo dato vero").
Test-Riposo: sì, blocco titolo+dato+CTA già composto. Dati: SÌ per le
istanze citate (campi già nei provider delle schermate). Senza JS: N/A.
Reduced-motion: irrilevante. Costo: 4–8 h per pattern+prime istanze.
Rischio: basso; attenzione a non esporre conteggi demo come realtà (01a).

**S5-3 · Proporzione** — Blocco centrato ma contenuto: titolo (esito/
prossimo passo) grande in scala 03, mascot piccola come firma, CTA subito
sotto; niente illustrazione a tutto schermo.
Test-Idea: debole da sola. Test-Riposo: sì, nessun dead stretch verticale
se il blocco è ancorato al centro ottico, non allo schermo intero.
Dati: SÌ. Senza JS: N/A. Reduced-motion: irrilevante (lo scale-in
esistente è già gated). Costo: 1–2 h nel widget condiviso. Rischio:
basso — il centrato totale è un segno-template (signs Layout): mantenere
allineamento coerente col resto della superficie.

**S5-4 · Tipografia** — Una frase sola che è già il prossimo passo come
titolo ("Log your first dive" / "Plan a trip" esistono già come CTA):
titolo = azione, sottotitolo = contesto reale (S5-2), niente seconda frase
che ripete la prima.
Test-Idea: sì ("il titolo cambia con lo stato"). Test-Riposo: sì.
Dati: SÌ, copy esistente riusata (nessuna frase nuova inventata: 01 sintesi #19).
Senza JS: N/A. Reduced-motion: irrilevante. Costo: 2–4 h (passata copy
sulle istanze chiave, non su tutte le 38+84 occorrenze). Rischio: basso.

**S5-5 · Superficie/oggetto** — Dietro la sola mascotte, un alone di
isobate `ContourPainter` a bassa alpha (pattern già in
`parallax_hero_photo.dart:76-78`): "acque non ancora esplorate" detto dal
segno del prodotto, testo sempre su fondo pieno.
Test-Idea: borderline ("contorni dietro" senza semantica è decorazione;
regge solo se limitato agli empty di *prima scoperta*: log, life list,
trips). Test-Riposo: sì a alpha decorativa bassa. Dati: SÌ (painter
esistente). Senza JS: N/A. Reduced-motion: statica. Costo: 3–6 h.
Rischio: medio — se si espande a ogni empty diventa pattern rumoroso e
viola la regola §4: uso ristretto dichiarato, solo user-empty.

**Raccomandazione S5: S5-2 (dato reale + CTA dentro il blocco).** Chiude
il difetto broken tips #19 con materiale già presente e rende ogni vuoto
diverso dall'altro — è il momento più "prodotto" possibile senza decorare.
Runner-up: S5-1 — costa quasi nulla perché il sistema mood esiste già;
è però manutenzione del segno, non il momento in sé.

### S6 — Successi brevi (check-email e conferme)

Stato (01b §1): check-email ha email+resend veri (`check_email_screen.dart:13,24-43`);
welcome/login successo "parziale, nessun che succede ora"; conferme log/
booking/avvistamento vivono in snackbar/navigazione. Qui il momento è
l'esito in pochi secondi — deve restare leggibile e poi sparire.

**S6-1 · Comportamento** — Dopo il salvataggio, la voce nuova appare in
cima alla lista già renderizzata (invalidation esistente) invece del solo
toast: l'interfaccia mostra la conseguenza nel suo posto.
Test-Idea: sì ("il gesto si vede dove vivrà"). Test-Riposo: N/A come
frame autonomo — il frame è la lista, già composta; il successo è il
suo aggiornamento. Dati: SÌ, `ref.invalidate(...)` già usato nei flussi
(es. `trip_list_screen.dart:41`). Senza JS: N/A. Reduced-motion: voce che
appare senza slide (fade `AsyncValueWidget` 220 ms già gated `:103`).
Costo: 4–10 h per flusso. Rischio: basso-medio — invalidazioni doppie =
doppia riga: verificare per flusso a runtime.

**S6-2 · Contenuto reale** — Il riepilogo cita i campi appena salvati:
check-email mostra l'email digitata; log salvato mostra
`maxDepthM`+`diveDate` (campi verificati in `quick_log_screen.dart:92-95,126-129`)
come riga sounding; avvistamento mostra specie+sito.
Test-Idea: sì ("la conferma è la misura del gesto"). Test-Riposo: sì,
riga quieta sotto titolo esito. Dati: SÌ, tutti campi già in mano al
flusso. Senza JS: N/A. Reduced-motion: irrilevante. Costo: 3–8 h.
Rischio: basso — email visibile solo sulla schermata dell'utente stesso
(mai in screenshot condivisibili/URL).

**S6-3 · Proporzione** — Esito a schermo mezzo-vuoto per <2 s: segno di
stato (parola+icona, coppie 03 §1.4) + una riga + azione successiva, poi
navigazione. Il resto tace.
Test-Idea: debole (è contenimento). Test-Riposo: sì se non auto-naviga
prima che lo screen reader annunci (live region). Dati: SÌ.
Senza JS: N/A. Reduced-motion: nessun movimento necessario. Costo: 2–4 h.
Rischio: medio — navigazione automatica troppo rapida è un difetto, non
un momento: tenere dismiss/annuncio.

**S6-4 · Tipografia** — L'esito è il titolo con il dato: "Dive logged —
23 m" (scala section-title 22/600), sottotitolo = prossimo passo reale
("Add a sighting" / "See your trips").
Test-Idea: sì (stesso pattern S2-4/S4-4, riuso coerente). Test-Riposo: sì.
Dati: SÌ (S6-2). Senza JS: N/A. Reduced-motion: istantaneo. Costo: 1–3 h.
Rischio: basso.

**S6-5 · Superficie/oggetto** — "Timbro di profondità": sul log appena
salvato, il marker sounding alla sua `maxDepthM` reale come marchio da
logbook cartaceo apposto sulla voce.
Test-Idea: sì, con riserva ("il timbro segna la misura" — un timbro che
si comporta da timbro: resta, non lampeggia). Test-Riposo: sì, è un segno
sulla riga, non uno schermo. Dati: SÌ, `maxDepthM`/`diveNumber` esistono
(quest'ultimo in `dive_export_service.dart:38`). Senza JS: N/A.
Reduced-motion: appare fermo. Costo: 4–8 h. Rischio: medio — per chi logga
spesso diventa rumore: limitarlo al primo log o a milestone reali
(primo log dell'utente verificabile da lista vuota→1, non inventato).

**Raccomandazione S6: S6-2 (riepilogo con i campi veri del gesto).**
È il momento più credibile e costa meno: la conferma smette di essere
"Saved ✓" generico e diventa la misura di ciò che hai appena fatto.
Runner-up: S6-1 — concettualmente il più forte (conseguenza nel posto
giusto), ma tocca provider/navigazione di più flussi: da fare in Fase 3
dove il singolo flusso è già aperto.

---

## 3) Riepilogo raccomandazioni (una riga per superficie)

| Superficie | Scelta proposta | Runner-up |
|---|---|---|
| S1 Primo avvio app | S1-1 Nudi scende lungo il filo Sounding fino alla prima azione | S1-4 Titolo-istruzione già in onboarding |
| S2 Login app | S2-1 Linea di profondità = prontezza del form (con parola di stato) | S2-4 Errore come titolo |
| S3 Hero landing | S3-3 Telefono con mappa vera che sale dal bordo inferiore | S3-2 Conteggi veri detti una volta |
| S4 Login dashboard | S4-1 Draw dei contorni pieno una volta al giorno, poi carta già aperta | S4-3 Form 70% + striscia sounding |
| S5 Empty states | S5-2 Dato reale dell'istanza + CTA dentro il blocco | S5-1 Mood mascot = tipo di vuoto |
| S6 Successi brevi | S6-2 Riepilogo con i campi veri appena salvati | S6-1 Voce nuova in cima alla lista |

Sono proposte: la scelta finale è dell'utente, qui non si applica nulla.

---

## 4) Cosa NON fare (superfici d'uso senza decorazione)

Esplicito, per evitare che il "momento" si espanda: **nessuna idea di
questa fase va applicata** a — mappa Explore+sheet (la carta e i cluster
sono il contenuto; fixer Fase 1 su maniglia/errore restano correzioni,
non decorazioni), directory, dettaglio sito, dettaglio specie, My Dives
lista/dettaglio, Sea life browser/feed, Trips lista/dettaglio, Profile
(quote statistiche sono contenuto; sparkline decorative sono un segno da
01a da togliere, non un momento da aggiungere), ricerca globale, form
crea/modifica (quick log, booking, avvistamento: usabilità pura), chat,
dashboard Today/Overview/KPI/tabelle/liste/analytics/settings (momento =
il dato; lo stagger senza cap è già friction da 01cd e non va "abbellito"),
corpo landing sotto l'hero e cataloghi (screenshot/dati reali bastano;
dock sticky senza coperture decorative). Inoltre:

- Niente decorazione su loading/error/offline/permessi: skeleton a misura
  e messaggi sono funzione; mascot/contorni lì dentro mentiscono sullo stato.
- Niente testo sopra foto nelle card (03 §4), niente secondo fill corallo
  in una sezione, niente superfici colorate grandi come "momento".
- Niente texture di tendenza (grain/halftone/glitch) sulle superfici d'uso:
  `effects.md` ammette i trattamenti solo sull'elemento principale, una
  volta; qui non c'è un caso che lo giustifichi in Fase 3 senza render.
- Niente loop decorativi nuovi (bob/parallax/pulse infiniti): ogni
  movimento proposto è una tantum e gated per reduced-motion.
- Niente dati inventati per riempire un momento: se il campo non c'è,
  l'idea si accantona (§6) invece di simulare un valore.

---

## 5) Proposte che richiederebbero cambi di sistema (separate, non adottate)

Queste violano `03` e vanno decise a parte, fuori da questa revisione:

1. **Display tipografico oltre 28 px** (numero/parola enorme in hero o
   welcome): la skill lo permette come "type-led moment", 03 §2.2 lo
   esclude ("niente display 64px di default"). S3-4/S1-4 restano dentro
   la scala; se l'utente vuole il momento tipografico grande, è una
   deroga dichiarata da misurare, non un dettaglio.
2. **Hero landing a foto full-bleed dietro il testo** (S3-5): confligge
   con "dark-water hero invariato" (03 §6) e richiede scrim misurato
   ≥4.5 su pixel reali + budget perf: è una direzione, non un ritocco.
3. **Secondo accento cromatico per i momenti** (es. hue per empty/success):
   03 impone corallo unico usato con scarsità; stati restano le coppie
   semantiche misurate §1.4.
4. **Serif o seconda famiglia per il momento tipografico:** Fraunces è
   fuori per decisione (§7 di 03); Barlow residuo va rimosso (01cd B.5),
   non promosso a firma.
5. **Motion continuo non gated** (parallax/bob infiniti come identità):
   fuori da 03 §5; le proposte qui sono tutte una-tantum o già gated.

---

## 6) Dati mancanti, conteggi e blocchi

**Idee che richiedono dati/provider nuovi: 3 su 30.**

1. S1-2 — conteggi catalogo in app welcome (esistono solo nel `meta.json`
   landing a build-time; manca un provider conteggi-light in app).
2. S2-2 — sito reale "significativo" pre-login (coordinate sì, selezione
   con ragione no: richiede geolocalizzazione o regola di scelta).
3. S4-2 — prossimo departure del centro sulla login dashboard (richiede
   identità pre-auth: è un contratto dati nuovo, con profili privacy).

Le altre 27 usano campi/provider/firme già verificati in Fase 1 o in
questa fase (§2 cita per ciascuna il campo). Restano comunque proposte:
nessuna è stata implementata né renderizzata, quindi i costi sono stime
dell'autore (ore in §2), non misure.

**Blocchi / limiti di questa fase (dichiarati, non nascosti):**

- Dashboard autenticata mai vista (solo login, come Fase 1): S4 vale sul
  login; sulle viste interne il giudizio è "nessuna decorazione" da
  inventario/codice, non da render.
- Screenshot letti direttamente: `baseline/01, 02, 10, 20`. Le altre
  superfici sono giudicate dai render e dal codice di Fase 1
  (`%TEMP%\app-audit-r3\rev1\` non riletta in questa fase: le evidenze
  citate vengono da 01a/01b/01cd).
- Nessun controllo runtime: contrasto su foto/scrim, comportamento pill
  mobile, copertura reduced-motion JS landing e tempi reali vanno
  verificati a render in Fase 3 (checklist 03 §8); qui sono rischi
  dichiarati, non esiti.
- Il path skill del brief (`C:\Users\alefare\.agents\…`) non esiste:
  usato `C:\Users\alefare\scuba\.agents\skills\charles-unslop\` (come 01cd).
