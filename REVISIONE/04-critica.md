# 04 — Critica fresca Fase 4 (giudice senza posta in gioco)

> Metodo: `charles-unreasonable-craft` §5 + `references/critique.md` — giuria Awwwards (web) / Apple Design Award (app), punteggio severo: 7 = stati+motion corretti ma nulla di memorabile; 8 = una cosa da screenshot senza difetti visibili. "Clean/fine" non basta. Un solo round, nessun fix applicato.
> Fonti lette: `REVISIONE/01-audit.md`, `REDESIGN/03-direzione-finale.md`, `REVISIONE/03-explore.md`, `03-sealife.md`, `03-auth.md`, `03-landing.md`.

## Metodo catture e un blocco reale trovato in partenza

- L'istanza mobile su `:8090` **non era attiva** (connection refused) e il `build/web` presente era **stale** (build 22:05 vs sorgente 22:37; prima cattura mostrava layout vecchi incompatibili con 03-auth). Ricostruita la web app dal sorgente corrente (HEAD `b47b36f`) con `flutter build web --output %TEMP%\app-audit-r4-build` e servita in sola lettura su 8090; nessun codice sorgente toccato. Landing `:8091` e dashboard `:4173` attive.
- Screenshot (tutti in `C:\Users\alefare\AppData\Local\Temp\app-audit-r4\`): `explore-map-collapsed.png`, `explore-sheet-half.png`, `explore-preview-attempt.png`, `explore-sheet-error.png`, `sealife-browser.png`, `sealife-detail.png`, `sealife-detail-scrolled.png`, `auth-welcome.png`, `auth-login.png`, `landing-hero-desktop.png`, `landing-hero-mobile.png`, `dashboard-login.png`.
- **Limite dichiarato (dashboard):** solo la pagina di login è giudicabile (`dashboard-login.png`); la dashboard autenticata non è renderizzabile senza credenziali operatore, quindi **non riceve punteggio**. Due residui visibili sul login, fuori dai punteggi unità: fondo ancora aqua chiaro (non il canvas bianco `#FFFFFF` della direzione) e sounding "38 M" maiuscolo, mentre la landing usa "38.4 m" minuscolo — stesso concetto, due formati, a schermo.

## Punteggi prima → dopo

| Unità | Prima (01-audit) | Dopo (questa critica) | Cosa più debole |
|---|---:|---:|---|
| Explore (map+sheet+preview) | 5 | **6.5** | A metà apertura con un solo risultato: una card e un **vuoto bianco** sotto |
| Sea life (browser+dettaglio) | 5 | **5.5** | "Species of the Day" **tronca il nome sopra la foto**: "Mosaic Longarm Oct…" |
| Auth / Welcome | 6 | **7** | Headline a 52px fuori scala direzione + mascotte volante non ancorata |
| Landing hero | 6 | **7** | **Tre fill corallo** nella prima viewport (orb ricerca + CTA hero + CTA nav) |

Niente 8. Il momento più vicino a "da screenshot" è l'hero landing con telefono che sale (S3), ma i tre coralli e il vuoto scuro del bordo destro lo tengono a 7.

---

## 1) Explore — 5 → 6.5

**Prima impressione.** Mappa vera, densa, leggibile come strumento; il problema non è la mappa, è cosa succede quando la apri: a metà sheet trovi una card sola e poi bianco. La preview del sito, invece, è la parte più solida: foto reale con didascalia, profondità e livello in due colonne nude, chiusura chiara.

**Finding, per gravità.**

- **Friction — sheet a metà con 1 risultato = card + vuoto.** `explore-sheet-half.png`: sotto "Grotta Agnone" ci sono ~80px di bianco vuoto fino alla tab bar. Sembra una lista non caricata, non una scelta. → Costa: la persona aspetta contenuto che non arriva. → Fix: in `lib/features/dive_sites/widgets/map_explore_sheet.dart` (ramo PageView ~r.319), quando `entries == 1` l'altezza half deve abbracciare la card (tab+card), non un'altezza fissa con vuoto; oppure riempire con la riga "Top sightings" già presente nel provider.
- **Friction — thumb della card quasi nero/illeggibile.** `explore-sheet-half.png`: il riquadro foto è un blocco scuro uniforme, indistinguibile da un'immagine mancante (in preview la foto vera esiste). → Costa: il segnale "qui c'è una foto" è rotto proprio dove serve a scegliere. → Fix: nel widget thumb della card sheet, se il fallback satellitare risulta scuro a quel crop, rigenerare il crop a zoom minore o cadere su riga tipografica nome+luogo (catena foto→satellite→tipografico di 03 §4), mai blocco quasi nero.
- **Polish — rumore di cluster e label.** `explore-map-collapsed.png`: bolle numerate ovunque, chip "All 33,992" sopra le label dei luoghi, segmented "Dive sites/Centres" che galleggia sopra scala e cluster. Funziona, ma la prima cosa che l'occhio raccoglie è il conteggio, non il mare. → Fix: in `map_screen.dart`, contenuto del chip "All" senza conteggio a riposo (il numero è già nella ricerca/risultato) e riduzione del contrasto dei cluster a zoom continentale.
- **Polish — due "Try again" in errore.** `explore-sheet-error.png`: la card errore della mappa ("The chart could not load" + Retry) sta sopra l'hint dello sheet con il suo "Try again" rosso piccolo in basso a sinistra. In un guasto parziale reale resterebbe solo il secondo, ma lo stack visivo di due retry in competizione è un difetto di gerarchia. → Fix: in errore totale, lo sheet NON mostra il proprio hint (la card mappa basta); l'hint sheet resta solo per l'errore del provider tab a mappa caricata.

**Fix dichiarati verificati a schermo.**

| Fix (03) | A schermo | Evidenza |
|---|---|---|
| Errore sheet ≠ vuoto, con retry | **SÌ** | `explore-sheet-error.png`: "Couldn't load sites near this spot. Check your connection and try again." + "Try again" — stato distinto dall'empty |
| Maniglia sheet ≥48dp | **SÌ funzionale, misura no** | Lo sheet si è aperto trascinando dalla strip del peek (`explore-sheet-half.png` ottenuta così); la hit box è invisibile per design, i 48dp non sono misurabili da screenshot |
| Label vera ricerca mappa | **SÌ** | "Search dive sites" nel campo (`explore-map-collapsed.png`) |
| Skeleton sheet/dettaglio | **NO** | Mai osservati: i dati sono arrivati prima della cattura. Non verificati a schermo |
| Credito hero dettaglio sito | **Parziale** | In preview si legge "Seen here: Peacock wrasse" sotto la foto (`explore-preview-attempt.png`); il credito satellite sull'hero del dettaglio a piena pagina non è in queste catture |

## 2) Sea life — 5 → 5.5

**Prima impressione.** Il browser ha tre cose che gridano prima del contenuto: un eyebrow che ripete il titolo, un contatore detto due volte, e la card in evidenza che tronca il nome della specie a metà parola sopra la sua foto. Il dettaglio specie è molto più serio (foto con credito, dati, grafico stagione onesto) — ed è lì che si annida un errore di grammatica visibile a chiunque.

**Finding, per gravità.**

- **Broken — "Species of the Day" tronca il nome e lo mette sopra la foto.** `sealife-browser.png`: "Mosaic Longarm Oct…" in bianco sopra la foto. Viola la regola approvata (03 §4: mai testo sopra la foto nelle card) e la promessa della card stessa: la specie in evidenza non si legge. → Fix: in `species_browser_screen.dart` (`_SpeciesOfTheDay`), meta SOTTO la foto come le tile (titolo 16/600 + latino 14/500 muted), altezza card da contenuto invece di 152 fissa.
- **Broken — grammatica rotta nel dettaglio.** `sealife-detail.png` e `sealife-detail-scrolled.png`: "1 sites · 1 sightings on the map". Il dato è vero (1 sito, 1 avvistamento), la frase è sbagliata. → Fix: pluralizzazione in `species_detail_screen.dart` (`_WhereToFind`): `site${n == 1 ? '' : 's'}` e analogo per sightings, un solo formatter condiviso.
- **Friction — il carosello "You may also see" consiglia la specie stessa, con tile vuote.** `sealife-detail-scrolled.png`: prima card "Starry triggerfish" (= la specie aperta) con tile a gradiente e icona generica; terza card troncata a mezza riga sul bordo. → Costa: il suggerimento si smentisce da solo e le tile sembrano placeholder non caricati. → Fix: escludere l'id corrente dai risultati di `similarSpeciesProvider` (filtro `id != speciesId` nel repository/provider, non nel widget); tile senza foto → fallback tipografico nome+latino, non gradiente decorativo.
- **Friction — placeholder monogramma e stato locked non spiegato.** `sealife-browser.png`: tile teal con "AL" per Abdia latipalpus (nome comune = latino, detto due volte), lucchetto in pill senza alcuna legenda in pagina su cosa significhi. → Fix: in `SpeciesThumb` (core), specie senza foto = riga tipografica nome+famiglia; una micro-riga di stato sotto il filtro ("Locked = not on your life list") una tantum — oppure il lucchetto sparisce e resta la parola nella semantics, che già c'è.
- **Polish — tutto in scatolette.** Dettaglio: tre fact card bordate con micro-barre senza scala (quella di "LC" è un segnetto), box Taxonomy, box About, box Where (`sealife-detail*.png`). Ogni sezione ha il suo bordo: gerarchia piatta, contenitori che si commentano da soli. → Fix: in `species_detail_screen.dart`, fact come riga ruled senza card né barre decorative; About senza box (è testo).
- **Polish — eyebrow + contatore doppio.** "FIELD GUIDE · SPECIES" sopra "Sea life"; "9 / 9,978" e subito sotto "9 species on your life list" (`sealife-browser.png`). → Fix: via eyebrow in `marine_life_screen.dart`; tenere il totale solo nella riga alta.

**Fix dichiarati verificati a schermo.**

| Fix (03) | A schermo | Evidenza |
|---|---|---|
| Label vera ricerca browser | **SÌ** | "Search species" (prima: "Search or identify species") in `sealife-browser.png` |
| Skeleton dettaglio specie al posto dello spinner | **NO** | Dettaglio catturato già caricato (`sealife-detail.png`); lo skeleton non è mai stato osservato |
| Retry provider-aware / semantics tile | **Non verificabile da still** | Nessuno stato di errore catturato; le semantics non si giudicano da screenshot |
| Empty con CTA | **NO** | Nessuno stato vuoto in queste catture |

## 3) Auth / Welcome — 6 → 7

**Prima impressione.** La gerarchia ora è giusta: un corallo solo, il resto sotto. È la superficie che è migliorata di più in modo verificabile. Ma è uno schermo "corretto", non memorabile: il momento S1 (Nudi lungo il filo) è stato declinato, e si vede — resta la mascotte incollata a destra del sottotitolo e una headline enorme che la direzione aveva già sostituito con la scala modesta.

**Finding, per gravità.**

- **Friction — headline 52px contro la scala approvata (28/600).** `auth-welcome.png`: "Every dive, remembered." domina e spinge tutto il resto in basso; 03-auth lo dichiara residuo, ma a schermo è la cosa più grande della pagina. → Fix: `welcome_screen.dart`, stile headline a 28/600 con tracking −0.01em (03 §2.2); lo spazio liberato va al lockup logo+headline, non a altro vuoto.
- **Friction — mascotte volante.** `auth-welcome.png` e `auth-login.png`: Nudi galleggia a mezza altezza a destra, senza ancoraggio né relazione col testo. In login è pure tagliata dall'onda dell'header. → Fix: ancorare la mascotte alla baseline del blocco sottotitolo (stessa riga del testo, o rimuoverla dall'header login dove compete con "Welcome back").
- **Polish — login: micro-label che ripete l'header.** `auth-login.png`: "SIGN IN" sopra il campo Email, subito sotto "Welcome back". → Fix: `login_screen.dart`, via la micro-label; il titolo dice già tutto.
- **Polish — riga S2 poco leggibile come progresso.** `auth-login.png`: la barra si legge come un filetto teal, non come track+riempimento; è la parola "Not ready yet" a fare il lavoro. Accettabile (parola sempre presente, come da specifica) ma la barra a 0/2 dovrebbe essere visibilmente vuota. → Fix: track `ruleOn` più chiaro e riempimento solo oltre 0 campi validi; nessun cambio di logica.
- **Polish — cerchi concentrici decorativi.** `auth-welcome.png`: anelli "radar" dietro la headline, decorazione generica da template. → Fix: rimozione o sostituzione con un filo Sounding reale (variante statica di S1, costo minore del movimento completo).

**Fix dichiarati verificati a schermo.**

| Fix (03) | A schermo | Evidenza |
|---|---|---|
| Primario unico welcome (1 pieno corallo, social quieti, guest link) | **SÌ** | `auth-welcome.png`: "Create account" corallo unico pieno; "Sign in" ghost; divisore "or continue with"; Apple/Google compatti sotto; "Browse the chart…" come link testuale |
| S2 linea di prontezza con parola di stato | **SÌ** | `auth-login.png`: barra + "Not ready yet" sempre presente a form vuoto |
| Hit guest ≥48dp | **Non misurabile da still** | Il link è visivamente piccolo; la misura resta affidata a codice/test dichiarati in 03-auth |
| S1 discesa Nudi | **Assente (declinato)** | Nessun filo/movimento in `auth-welcome.png`; mascotte statica. Confermato come scelta, non come momento |

## 4) Landing hero — 6 → 7

**Prima impressione.** È la superficie più vicina a uno screenshot da premio: headline concreta ("Know the dive before the boat leaves."), un'immagine sola e vera — il telefono con la mappa viva che sale dal bordo — niente numeri ripetuti. Poi l'occhio conta i coralli: tre. E nota il mobile, dove il bottone di ricerca diventa una sbarra corallo a tutta larghezza.

**Finding, per gravità.**

- **Friction — scarsità corallo violata nella prima viewport.** `landing-hero-desktop.png`: orb corallo della pill + "Open the app" corallo in hero + "Open the app" corallo in nav = tre fill nella stessa sezione, contro la regola approvata ("mai secondo fill nella stessa sezione", 03 §1.2). → Fix: in `index.html`/`assets/styles.css`, la CTA di nav diventa outline/ghost su dark; in hero restano pill-orb e primario, due soli elementi corallo e di ruolo diverso.
- **Friction — pill di ricerca a un solo segmento; su mobile l'orb diventa sbarra.** Desktop: solo "Where to dive / Search a place or site", nessuna traccia dei segmenti Dove/Quando/Chi della direzione. Mobile (`landing-hero-mobile.png`): la pill bianca contiene titolo, placeholder e un bottone corallo a tutta larghezza con solo l'icona — la metafora pill/orb si rompe. → Fix: in `styles.css` (media ≤700px), mantenere l'orb circolare 48px a destra anche su mobile, con la pill a una riga; su desktop decidere se i tre segmenti entrano o la direzione si aggiorna — a schermo promette tre segmenti e ne mostra uno.
- **Polish — vuoto scuro + linee di contorno generiche.** `landing-hero-desktop.png`: il terzo destro sopra il telefono è scuro vuoto attraversato da ovali sottili decorativi. → Fix: ridurre numero/opacità delle linee di contorno in `styles.css` (`.hero` background) o sostituirle con un crop reale della reef già in assets; il telefono resta il solo oggetto.
- **Polish — scala sounding che sembra un controllo.** `landing-hero-desktop.png`: barra gradiente 0–60 m con indicatore a 38.4 m, senza affordance: si legge come slider rotto. La copy ora lo dichiara ("Sample:…"), ma il linguaggio è da widget. → Fix: in `index.html`, renderizzare la scala come didascalia tipografica (valore + estremi) senza barra interattiva di aspetto.
- **Polish — claim non verificabili ancora in hero.** "Free for divers. No ads." resta (`landing-hero-desktop.png`); dichiarato come da confermare col proprietario in 03-landing. Non è un difetto visivo: è una promessa che il codice non può provare. Resta tra il lavoro e la fiducia della giuria.

**Fix dichiarati verificati a schermo.**

| Fix (03) | A schermo | Evidenza |
|---|---|---|
| S3 telefono con mappa vera che sale dal bordo inferiore | **SÌ** | `landing-hero-desktop.png`: telefono tagliato al bordo sezione (~70% altezza), didascalia sopra il telefono, leggibile |
| Numeri una sola volta; claim "in under a minute" via | **SÌ in hero** | Nella viewport: nessun conteggio record (solo scala "38.4 m" con "Sample:"); lede senza "all in one app" |
| Formati profondità unificati a m minuscolo | **SÌ** | "38.4 m", "0 m / 30 m / 60 m" in entrambe le catture hero |
| Eyebrow hero non più ripetizione della lede | **SÌ** | "FOR DIVERS, CENTRES AND CLUBS" in `landing-hero-desktop.png` |
| Scarsità accento (un fill per sezione) | **NO** | Tre fill corallo nella prima viewport desktop (vedi finding) |
| Dock non copre il footer | **Non verificato** | Hero a inizio pagina: il dock arriva dopo ~560px di scroll, fuori da queste catture |
| Reduced-motion runtime | **Non verificato** | Gate verificato da codice in 03-landing; nessuna cattura con preferenza ridotta in questo round |

---

## Cosa confermato migliorato (a schermo, non su fiducia)

1. **Explore: errore ≠ vuoto** — stato errore dedicato con retry, osservato dal vivo forzando il guasto (`explore-sheet-error.png`). Era il difetto che ancorava il 5.
2. **Welcome: un solo primario** — gerarchia a 1 pieno corallo + ghost + social compatti + guest link, esattamente come dichiarato (`auth-welcome.png`). Prima: quattro pieni concorrenti.
3. **Login: S2** — barra di prontezza con parola di stato sempre presente (`auth-login.png`).
4. **Landing hero: telefono S3 + copy ridotta** — il telefono vero che sale dal bordo e nessun numero ripetuto in viewport (`landing-hero-desktop.png`).
5. **Sea life: label di ricerca vera** — "Search species", più corta e con ruolo giusto (`sealife-browser.png`).

## I tre finding più gravi (in ordine)

1. **Broken — Sea life browser:** "Species of the Day" tronca il nome a metà parola sopra la foto (`sealife-browser.png`). La card in evidenza non dice che specie mostra.
2. **Broken — Sea life dettaglio:** "1 sites · 1 sightings on the map" (`sealife-detail.png`). Errore di grammatica nel punto più letto del dettaglio.
3. **Friction — Landing hero:** tre fill corallo nella prima viewport (`landing-hero-desktop.png`) contro la regola di scarsità approvata; su mobile l'orb diventa sbarra a tutta larghezza (`landing-hero-mobile.png`).

## Cosa resta tra il lavoro e il premio (gap onesti)

- **Nessuna unità arriva a 8.** Per l'app manca il momento: S1 è stato declinato e a schermo non c'è nulla che una giuria Apple ricordi (niente Nudi, niente gesto firmato); Explore e Sea life sono strumenti corretti e anonimi — per la scala della skill è esattamente il 6–7.
- **Sea life è l'unità sotto la sufficienza visiva (5.5):** finché il browser tronca nomi sopra le foto, usa monogrammi come placeholder e il dettaglio stampa "1 sites · 1 sightings", nessuna giuria lo salva.
- **Landing hero è a un passo:** tolti i tre coralli e il vuoto con linee generiche, l'hero con telefono che sale è da 8. Oggi è 7 perché le correzioni sono meccaniche e due sono rimaste a metà (pill a un segmento, claim non verificati).
- **Auth è a 7 pulito:** stati giusti, gerarchia giusta; per l'8 serve il momento S1 o una headline che non sia fuori scala — oggi non c'è nessuno dei due.
- **Non verificato a schermo di proposito dichiarato:** skeleton (Explore, dettaglio specie), stati vuoti con CTA, hit 48dp invisibili, reduced-motion runtime, dashboard autenticata. Sono assenze di prova, non prove contrarie — ma finché non sono catturate, il 7 è un tetto, non un pavimento.

*Unica passata di critica. Nessun codice modificato, nessun commit, nessun fix applicato.*
