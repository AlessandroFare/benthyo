# 01a — Unslop audit (Fase 1a, sola lettura)

> Metodo: `charles-unslop` (SKILL.md + references/signs.md + tokens.md Motion/Icons/Status).
> Passo "Direction" saltato per override: il sistema è già deciso in
> `REDESIGN/03-direzione-finale.md` (Plus Jakarta Sans unica, canvas bianco,
> corallo nostro `#FF7A55`+`onAccent`, foto-first, meta sotto foto).
> I valori numerici delle skill non sovrascrivono il sistema: dove divergono
> sono marcati **proposta**, mai correzione. Nessun fix applicato.
> Repo: `oceanlog`, branch `revisione-redesign`, HEAD `34f959c` (round 2, 12/12 20:57).
> Aggiornamento brief: §§10–11 aggiungono le lenti `charles-design-tips` e
> `charles-design-laws` (sola lettura dei loro SKILL.md, nessuno script eseguito).

## Fonti visive (screenshot reali)

- **Set fresco catturato in questa fase** (preview corrente, login demo via token
  come negli script `%TEMP%\shoot-*.mjs`): `%TEMP%\app-audit-r3\rev1\`
  `01-welcome, 02-map, 03-directory, 04-site-detail, 05-mydive-list,
  07-sealife-browser, 08-sealife-detail, 09-trips-list, 10-trips-detail,
  11-profile, 12-landing-hero, 13-landing-mid, 14-landing-mobile, 15-dash-login`.
- **Riusi dichiarati** (pre-round-2, solo dove il set fresco non è arrivato):
  `98-mydive-detail.png` (10/12, il tap fresco non ha navigato: rev1/06 resta
  la lista), `70-preview-top.png` (12/12 19:34, sheet sito in mappa),
  `REVISIONE/baseline/01-mobile-onboarding-390.png` (12/12 21:14).
- Server verificati 200: `localhost:8090` (app), `127.0.0.1:8091` (landing),
  `127.0.0.1:4173` (dashboard).
- **Limite dashboard:** nessun accesso senza credenziali → giudicata solo la
  schermata di login (rev1/15 = `105-dash-login.png`); shell, tabelle e stati
  interni **non** giudicati.
- **Limite motion:** dagli still non si giudica il movimento; la sezione Motion
  riporta solo ciò che è visibile negli still (nessuna evidenza = "non valutato").
- Giudizio a 390×844 (app/landing mobile) e 1440×900 (landing/dash login).

Severità (`alta/media/bassa`) = mia, non vincolante per la sintesi.

---

## Segni trasversali (presenti su più superfici)

| Passo | Segno (una riga) | Evidenza |
|---|---|---|
| Copy | Demo data spacciata per contenuto: profilo "Maya Chen" (uno dei nomi-default elencati in signs.md) | rev1/11-profile; `scripts/marketing-seed.mjs:119` |
| Copy | Fallback generico ripetuto "Unnamed dive" ×4 in lista | rev1/05-mydive-list; `apps/mobile/lib/features/dive_logs/dive_log_list_screen.dart:908` |
| Copy | Placeholder prolissi invece di `Search`: "Search sites, places, life", "Filter this page: sites, centres…", "Search or identify species" | rev1/02-map; rev1/03-directory; `map_screen.dart:1209`, `explore_directory_screen.dart:198`, `species_browser_screen.dart:414` |
| Colour | Due incarnazioni del primario che competono: corallo pieno (site/sealife/welcome) vs ghost teal su fondo teal a basso contrasto (My Dives fresco) | rev1/04, rev1/08 vs rev1/05 |
| Colour | Gradiente rosso-arancio saturo su CTA liste (generazione pre-round-2, da riverificare sul fresco) | `97-mydive-list.png`, `101-trips-list.png` (10/12) |
| Type | Serif display pesante fuori sistema (03 impone Jakarta unica): headline welcome e onboarding, "Dive log" | rev1/01-welcome; `baseline/01-mobile-onboarding-390.png`; `98-mydive-detail.png`; `welcome_screen.dart:40` |
| Type | Mono (JetBrains) su conteggi/tag non tecnici: "6651 sightings", coordinate, date, profondità in liste | rev1/03-directory (`explore_directory_screen.dart:575,661,976` monoFont) |
| Type | Micro-label in maiuscolo tracciato ovunque: template chrome da signs.md (ammesse da 03 solo ≤12px bold) | "DIVE SITE · PALERMO" (70-preview), "MOST SIGHTED" (rev1/03), "CONDITIONS" (rev1/04), "YOUR COLLECTION" (rev1/07), "CITIZEN SCIENCE" (rev1/11) |
| Icons | Icona in tile/barca colorata per ogni riga/voce invece di icona nuda | rev1/08 (tile "Where to find it"), rev1/10 (avatar-icona tuffatore), `98-mydive-detail` (4 tile gas/temp/vis/buddy) |
| Details | Everything boxed: chip con bordo, card con bordo+ombra, pill-conteggio, stat card con sparkline decorativa | rev1/03 (pill sightings), rev1/11 (sparkline in ogni stat), rev1/08 (3 stat box bordati) |
| Details | Pill/tab attiva e passiva quasi identiche per peso visivo; selezione affidata al solo riempimento | rev1/02 chip, rev1/07 segmented, rev1/10 Plan/Timeline |
| Layout | Tab bar flottante che copre il contenuto sotto (ultima riga tagliata) in più tab | rev1/11-profile, rev1/05-mydive-list, rev1/07-sealife |
| Subtract | Elementi ridondanti: icona+label che dicono la stessa cosa; eyebrow che ripete il titolo ("FIELD GUIDE · SPECIES" sopra "Sea life") | rev1/07; rev1/02 (lente dentro pill già etichettata) |

**Proposte di sistema (mai applicate):** corpo 400 da tips §3 vs 500 da 03 —
prevale 03, scarto dichiarato; raggio/ombre skill vs scala 03 (8/14/20/full,
ombra unica tinta-ink) — i segni "Details" sopra si correggono con la scala 03,
non con quella della skill.

---

## 1. App — Welcome / onboarding

**Legame col prodotto:** foto-first assente; slug disegnato + claim generico
"Every dive, remembered." varrebbe per qualsiasi logbook (solo nome/logo lo
ancora). Copy (`welcome_screen.dart:40`).

- Copy: claim generico sostituibile con qualsiasi prodotto ("Every dive, remembered.") — rev1/01.
- Layout: quattro azioni solide/piene in colonna (Apple nera, Google bianca, corallo "Create account", outline "Sign in") — rev1/01; signs: più di un primario.
- Type: headline serif fuori sistema 03 — rev1/01, baseline onboarding.
- Visuals: illustrazione slug "carina" su fondo piatto, senza relazione col compito (schermata di accesso) — rev1/01 e baseline.
- Layout: onboarding a slide con solo "Start" + link account, nessun bypass visibile — baseline/01-mobile-onboarding-390.png.

Severità: **media**. Migliore delle trasversali: gerarchia chiara, una sola frase vera/subito comprensibile ("The dive map, the booking and the logbook, in one place").

## 2. App — Explore / mappa + sheet

**Legame col prodotto:** forte — la carta nautica stessa è il prodotto; i cluster
numerati sono dato reale. È la superficie meno "template".

- Copy: placeholder prolisso "Search sites, places, life" — `map_screen.dart:1209`, rev1/02.
- Colour: chip "All 0" durante il caricamento tile (conteggio zero esposto) — rev1/02.
- Details: controlli icona in tile scure stacked a destra (3 bottoni) senza label — rev1/02.
- Spacing: tab bar flottante copre la strip "NEARBY SITES · PULL UP" — rev1/02.
- Type: etichette mappa (terzo-parti) fuori controllo; non imputabile — dichiarato, non contato come difetto di sistema.
- Motion: non valutato da still.

Sheet sito (preview): foto reale sopra, meta sotto — conforme 03; segno:
`Spacing` — riga "~30m / Intermediate" con due colonne disallineate otticamente, e titolo sezione in mono-caps "FROM THE CHART" — `70-preview-top.png`.

Severità: **bassa** (mappa), **media** (sheet: caps+mono).

## 3. App — Directory (explore lista)

**Legame col prodotto:** medio — foto satellitari reali dei siti lo ancorano,
ma la struttura (sezioni "Nearby"/"Best dive sites" + card uguali) varrebbe
per qualsiasi marketplace.

- Copy: titoli troncati a metà parola ("France Marseil…", "Relitton Di Vergi…") — rev1/03, `72-directory.png`.
- Copy: metadata ripetuto in pill mono "6651 sightings" accanto al titolo — rev1/03.
- Type: caps tracciate "WITHIN 100 KM"/"MOST SIGHTED" + conteggi mono — rev1/03.
- Details: badge "Verified" in pill verde su ogni card = badge ovunque (signs Subtract) — rev1/03.
- Layout: card foto con badge distanza e bookmark sopra la foto (ammesso da 03 solo se funzionale; qui decorativo-duplicato del meta sotto) — `72-directory.png`.
- Spacing: card affiancate della prima riga tagliate a filo schermo destro — `72-directory.png`.

Severità: **media-alta**.

## 4. App — Dettaglio sito

**Legame col prodotto:** forte — hero satellitare reale, profondità/livello/
condizioni del sito specifico; titolo sotto la foto (regola 03 rispettata).

- Type: tab "Overview" troncata dal bordo ("Overvie…") — rev1/04.
- Details: card "Coordinates approximate" con icona-lucchetto che dice una cosa sola in due modi — rev1/04.
- Colour: pill stato "Intermediate" beige + "Cave · Boat" neutra: due stili tag per ruoli simili — rev1/04.
- Copy: "Open-Meteo model · 20:15" ripetuto due volte nella stessa card — rev1/04.
- Icons: bookmark in cerchio sopra foto senza label (icona universale: accettabile) — rev1/04, non contato.

Severità: **bassa** (tra le migliori app).

## 5. App — My Dives (lista + dettaglio)

**Legame col prodotto:** debole nella lista — quattro immersioni identiche
"Unnamed dive · 45 min · Air" (dato demo); il prodotto emerge solo dai totali.

- Copy: fallback "Unnamed dive" ripetuto — rev1/05; `dive_log_list_screen.dart:908`.
- Colour: CTA primaria ghost-teal su header teal quasi illeggibile come azione — rev1/05 (skill: premere/saltare).
- Type: display serif "My Dives" vs sans nelle righe — rev1/05 vs `98-mydive-detail.png` ("Dive log" serif).
- Details: mini-barre mensili decorative sopra i totali (sparklines su stat) — rev1/05.
- Copy/empty: dettaglio senza profilo profondità dice "No depth profile recorded…" senza prossimo passo — `98-mydive-detail.png`.
- Subtract: quattro tile icona+label per gas/temperatura/visibilità/buddy quasi vuote ("—") — `98-mydive-detail.png`.
- Layout: tab bar copre l'ultima riga lista — rev1/05.

Severità: **alta** (lista). Dettaglio: media.

## 6. App — Sea life (browser + dettaglio)

**Legame col prodotto:** forte nel dettaglio (foto reale con credito licenza,
profondità/lunghezza/IUCN del taxon); debole nel browser (griglia generica).

- Copy: eyebrow ridondante "FIELD GUIDE · SPECIES" sopra "Sea life" — rev1/07.
- Details: "Species of the day" con testo bianco **sopra** la foto (vietato da 03 nelle card) — rev1/07.
- Details: card locked con lucchetto in pill + foto in B/N: stato detto due volte — rev1/07.
- Type: "9 / 9,978" in mono-teal, formato misto vs "9 species on your life list" — rev1/07.
- Visuals: tile placeholder con monogramma "AL" per specie senza foto (sistema 03 chiede fallback tipografico dichiarato: qui è a metà) — rev1/07.
- Icons: icona "congelati" custom in tile azzurra nel box "Where to find it" — rev1/08.
- Spacing: chart stagionalità con 12 label mesi compresse a 390px — rev1/08.

Severità: browser **media**, dettaglio **bassa**.

## 7. App — Trips (lista + dettaglio)

**Legame col prodotto:** medio — itinerary con foto siti reali; lista però è
header teal + numeri, contenuto quasi vuoto (demo).

- Copy: titolo generico "Dive trip" ×2 (lista e dettaglio) — rev1/09, rev1/10; `trip_detail_screen.dart` titolo di default.
- Colour: CTA "Plan a trip" rossa saturata pre-round-2 vs corallo di sistema — `101-trips-list.png` (10/12, da riverificare).
- Details: pin numerati 2→1 sulla mappa con linea retta: sequenza poco leggibile — rev1/10.
- Copy/empty: "No divers added yet." senza CTA nel blocco (il passo successivo "Add to calendar" è fuori blocco) — rev1/10; `trip_detail_screen.dart:183`.
- Type: caps "ITINERARY"/"DIVERS" + conteggio "0" a destra disallineato — rev1/10.

Severità: **media**.

## 8. App — Profile

**Legame col prodotto:** minimo — solo nome/avatar demo; rimuovendo "Maya
Chen" la schermata è un profilo social generico.

- Copy: persona demo "Maya Chen / @maya.chen" — rev1/11; `marketing-seed.mjs:119`.
- Details: stat card (56/9/24m/51h) ognuna con sparkline decorativa diversa — rev1/11; signs Details.
- Colour: badge "1-day streak" giallo + "AOW·PADI" azzurro: due accenti fuori corallo — rev1/11 (`103-profile.png`).
- Icons: QR e ingranaggio in tile scure senza label ai vertici — rev1/11.
- Visuals: slug illustrato che "nuota" sopra la wave di separazione: decorazione senza compito — rev1/11.
- Layout: tab bar copre le card "Recent dives" e la sezione Citizen science — rev1/11.
- Type: date "09/12/2026" ripetute identiche su 3 card (dato demo) — rev1/11.

Severità: **alta** (superficie peggiore app).

## 9. Landing (hero + sezioni, desktop e mobile)

**Legame col prodotto:** forte in hero — claim specifico ("Know the dive
before the boat leaves", `apps/landing/index.html:105`), numeri reali
(36.690 siti / 7.893 centri), telefono con app vera.

- Copy: template chrome — eyebrow caps "BENTHYO · DIVE MAP, BOOKING AND LOGBOOK" e "WHAT YOU GET" sopra h1/h2 già autoesplicativi — rev1/12, rev1/13.
- Layout: due CTA primarie corallo identiche in hero (pill-ricerca + "Open the app") + subito sotto "See how it works": gerarchia piatta — rev1/12; `index.html:126`.
- Layout: dock sticky "Take the chart diving" copre il paragrafo della sezione 01 — rev1/13 (`111-landing-mid.png`).
- Details: numeri "01" di sezione su contenuto non sequenziale — rev1/13; signs Current defaults.
- Copy: microcopy "Free for divers. No ads…" + link con freccia "→" finale: stile da landing-template — rev1/12.
- Spacing: hero desktop con grande banda vuota sinistra sotto la scala profondità; il telefono occupa solo la destra — rev1/12 (dead band parziale, bassa).
- Mobile: la pill di ricerca si impila in colonna con orb enorme: proporzione innaturale — rev1/14.

Severità: **media** (hero buona, sezioni/dock peggiori). Migliore del web.

## 10. Dashboard — login (solo login raggiungibile)

**Legame col prodotto:** medio — "Operator chart desk" + sounding grafico
sono mondo nautico vero; il resto è split-screen login standard.

- Layout: split picture-panel/form di default (signs Layout: "A picture panel beside a form column") — rev1/15.
- Visuals: onde decorative + asta "38 M" senza funzione oltre il branding — rev1/15.
- Colour: sfondo azzurrissimo uniforme (#F1FBFF generazione pre-03) vs canvas bianco di sistema — rev1/15.
- Type: caps tracciate "OPERATOR ACCESS", "EMAIL", "PASSWORD", piè di pagina mono-caps — rev1/15; `Login.tsx:263`.
- Copy: "Sign in" ripetuto come titolo e come label bottone primario — rev1/15; `apps/dashboard/src/pages/Login.tsx:345`.
- Details: campo email precompilato con esempio realistico "operator@divecenter.com" come placeholder — rev1/15 (placeholder che sparisce: vedi tips #11).

Severità: **media** (limite: shell non giudicata).

---

## 11. Lente charles-design-tips (20 regole come checklist)

Valori skill **mai** sopra i token 03: dove confliggono, riga marcata `proposta (vince 03)`.
Severità tips: broken/friction/polish. Misure px non lette da DevTools:
le righe su padding/altezze (2, 6, 10, 13, 15, 18) sono **non misurate** —
elencate solo ove lo screenshot le mostra già rotte.

| Sev. | Tip | Dove | Evidenza / proposta |
|---|---|---|---|
| broken | 11 Label sopra i campi | App: ricerche in directory/mappa/species | Placeholder come unica label (`map_screen.dart:1209`, `explore_directory_screen.dart:198`); sparisce digitando. Dashboard login invece conforme (label sopra, `Login.tsx`). |
| broken | 19 Empty state con CTA | Trips dettaglio | "No divers added yet." senza bottone nel blocco — rev1/10. |
| broken | 9 Testo su colore ≥4.5 | My Dives (fresco) | "Log a dive" ghost chiaro su teal: contrasto visivamente debole — rev1/05. |
| friction | 8 Sentence case | App liste | Titoli tab/pill Title Case misti ("My Dives" come titolo pagina vs "Sea life" sentence) — convenzione incoerente tra tab. |
| friction | 14 Label bottoni d'azione | Landing/App | "Open the app" ripetuto ×3 in hero (nav+hero+dock) senza dire l'esito; "Start" nudo in onboarding (baseline). |
| friction | 17 Numeri tabella a destra/tabular | My dive dettaglio | Coppie TYPE/DURATION/GAS MIX con valore a colonna centrale, non allineati a destra — `98-mydive-detail.png`. |
| friction | 1 Allinea a sinistra | Landing mobile | Paragrafi grandi ok a sinistra; headline welcome a sinistra ok — nessuna violazione; sezione in 13 copre il dock. |
| friction | 20 CTA landing oversize | Landing hero (desktop+mobile) | CTA "Open the app" stessa taglia del secondario: tip chiede ≥1.7× — **proposta (vince 03: bottone 16px §2.2)**; segnalato come scostamento skill, non difetto. |
| friction | 3 Body regular 400 | Trasversale | Skill chiede 400, 03 impone 500 ("500 is the new 400") — **proposta/scarto dichiarato, vince 03**. |
| polish | 4 Grigi bluastri | Trasversale | Scala ink tinta-mare di 03 già conforme allo spirito (nessun grigio puro R=G=B evidente) — nessuna riga. |
| polish | 7 Ombre stratificate | Card app | Card con bordo+ombra singola morbida: 03 prevede ombra unica a 3 strati solo su flottanti — proposta coerente con 03, non con la ricetta skill. |
| polish | 12 Stessa hue per shade | Accenti corallo/rosso | Convivenza corallo `#FF7A55` (fresco) e rosso saturo (pre-round-2 liste): due hue percepiti — rev1/04 vs `101-trips-list.png`. |
| polish | 16 Dark mode toned-down | App dark (mappe/sheet) | Corallo su darkGround: 03 lo dichiara PASS misurato (7.21) — nessuna violazione; skill chiederebbe chroma −20/30% (proposta, vince misura 03). |
| polish | 18 Stack titolo+subtitle | Directory | Sottotitoli troncati ("Provenc…") attaccati al titolo: gap non leggibile da still — non misurato. |
| — | 5 Delete lontano da Save | — | Nessuna coppia distruttivo/salva osservata in footer: nessuna evidenza, non segnalato. |
| — | 2, 6, 10, 13, 15 | — | Non misurati (serve computed style): checks non eseguiti, dichiarati ai limiti. |

**Conteggi tips:** broken 3 · friction 6 · polish 3 · proposte/scarto-vs-03 4 (alcune righe contano in due classi: totale righe tab. 14 + 2 non-segnalazioni).

Top 3 tips: (1) #11 placeholder-label app; (2) #19 empty-state trips senza CTA; (3) #9 contrasto CTA My Dives fresco.

## 12. Lente charles-design-laws (20 leggi UX sui flussi)

Solo violazioni con evidenza. Nota: Hick/Miller/Jakob/Tesler la skill le
dichiara fuori dalle sue 20 (rimandate a charles-ux-animation); le includo
perché richieste dal brief, marcate `fuori-20`.

| Sev. | Legge | Dove | Evidenza |
|---|---|---|---|
| broken | Similarity (gruppi) | Trasversale app | Azione primaria con 3 anatomie diverse (corallo pieno / ghost su teal / outline): rev1/04, rev1/05, rev1/01. |
| friction | Von Restorff (una sola cosa che spicca) | Welcome | 4 bottoni pieni concorrenti (Apple/Google/corallo/outline) sullo stesso schermo — rev1/01. |
| friction | Recognition over recall | Ricerche app | Campi vuoti senza recenti/suggerimenti visibili all'apertura: rev1/02 (map), rev1/03 (directory). |
| friction | Proximity | Landing mid | Dock sticky incollato sopra il testo sezione lo separa dal suo paragrafo — rev1/13. |
| friction | Paradox of the active user | Onboarding app | Prima schermata = slide bloccante con solo "Start", nessun "skip" visibile — baseline/01. (Welcome invece offre "Browse the chart without an account": conforme.) |
| friction | Occam/Pareto | Profile | Sparkline+slug+badge streak: elementi che nessuna task dichiarata richiede — rev1/11. |
| polish | Prägnanz | Card app | Bordi+ombre+ombra pill su card singole: forma descrivibile solo con più di un bordo — rev1/03. |
| polish | Cognitive load | Sealife dettaglio | 12 mesi compressi sotto chart + 3 box stat bordati: scansione faticosa — rev1/08. |
| polish | Peak-end | Login dashboard | Fine del flusso = due bottoni equivalenti ("Sign in" / "Continue with Google") senza gerarchia d'esito — rev1/15. |
| — | Goal-gradient / Zeigarnik | Trips/Profile | Nessun checklist di completamento osservato: assenza non è violazione finché il compito è a passo singolo — non segnalato. |
| — | Serial position, Jakob, Hick/Miller (fuori-20) | Tab bar / mappa | Tab bar convenzionale (core first, Profile last) conforme; mappa: 5 chip + 3 controlli icona = scelta ampia ma è il compito core (fuori-20, severità bassa, non conteggiata). |
| — | Tesler (fuori-20) | Dashboard login | Email/SSO già note: nessun campo ridondante — conforme. |

**Conteggi laws:** broken 1 · friction 5 · polish 3 · fuori-20/non-segnalato 3 righe.

Top 3 laws: (1) Similarity — primario con tre anatomie; (2) Von Restorff — welcome a quattro primari; (3) Recognition over recall — ricerche senza recenti.

**Flusso peggiore (worst moment):** primo avvio app — slide bloccante →
welcome a 4 bottoni → login: tre schermi prima del primo valore (la mappa).
**Checks non eseguiti:** leave-and-return (Zeigarnik), five-second/new-person
su flussi transazionali (prenotazione/log dive), stati hover/focus/disabled.

---

## Sintesi conteggi (segni unslop, per passo)

Conteggi = righe-segno nelle sezioni superfici (§§1–10) + trasversali, per
passo che li correggerebbe. Le lenti §§11–12 non alterano questi punteggi
(punteggi invariati: le stesse evidenze, lette con altre leggi).

| Passo | Segni |
|---|---|
| Copy | 17 |
| Layout | 9 |
| Spacing | 4 |
| Type | 12 |
| Colour | 8 |
| Icons | 4 |
| Details | 12 |
| Visuals | 4 |
| Motion | 1 riga = "non valutato da still" (0 segni) |
| Subtract | 2 |
| **Totale righe** | **73** (72 segni + 1 motion non-valutato) |

(Conteggio ricalcolato sulle righe bullet/tabellari §§ trasversali+1–10.)

Superfici peggiori: Profile (alta), My Dives lista (alta), Directory (media-alta).
Superfici migliori: Dettaglio sito (bassa), Dettaglio sea life (bassa), Mappa (bassa).
Blocchi/limiti: dashboard solo login; motion non giudicabile da still;
tips #2/#6/#10/#13/#15/#18 non misurati (serve DevTools/computed style);
dettaglio My Dives da riuso pre-round-2.
