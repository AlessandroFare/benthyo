# 00 — Affidabilità skill di design (web: Stripe, Linear, Cal, Mixpanel, PostHog, Apple)

> Valutazione dei SKILL.md di ihlamury/design-skills (`author: design-skills` nel
> frontmatter) letti integralmente da `C:\Users\alefare\scuba\.agents\skills\<id>\SKILL.md`
> (stripe 5842 B, linear 5205 B, cal 5524 B, mixpanel 5842 B, posthog 4953 B, apple 5281 B).
> Branch `redesign-airbnb`, nessuna modifica al codice.
>
> **Sostituzione dichiarata:** `REDESIGN/03-direzione-finale.md` **non esiste** su questo
> branch (verificato). Riferimento di marca web reale: `apps/mobile/lib/core/theme/app_theme.dart`
> (ground `#F1FBFF`, signal `#FF7A55`, ink `#08262E`/`#42646A`, dark `#00161D`,
> Barlow/Barlow Condensed + JetBrains Mono) confermato identico in
> `apps/dashboard/src/index.css` (`--background #F1FBFF`, `--signal #FF7A55`, Barlow)
> e `apps/landing/assets/styles.css` (Barlow Condensed display / Barlow body).
>
> **Regola di prevalenza (vincolante):** prevalgono i token Benthyo sopra. Niente
> tipografia/palette importate dalle skill: Inter non sostituisce Barlow, nessun
> accento viola/blu importato sostituisce `#FF7A55`/`#0E7C86`. I MUST/SHOULD/NEVER
> numerici delle skill non vincolano. Contrastori **ricalcolati** (formula WCAG) in
> questa sessione; valori web non verificabili marcati «dichiarato, non verificato»
> (websearch: HTTP 402; confronti fatti via fetch HTML diretto dove indicato).
>
> Difetti di template comuni: «MUST Inter + griglia 4px + viewport 1920px» per tutti;
> `text-balance`/`h-dvh`/`size-*` ovunque; focus «2px `#5E6AD2`» copiato in skill che non
> sono Linear; unico bottone documentato = Ghost. Generazione da screenshot, non standard.

## Stripe — `stripe-ui-skills` → **solo pattern**

Evidenze:
- Valore impossibile: «MUST use `0px` height for input fields» / «Inputs — Height: 0px».
  Un input alto 0px è inutilizzabile: prova che la scala è estratta ciecamente da un
  computed style (altezza del wrapper, non del campo). Da sola invalida i numeri.
- Contrasti propri sotto il MUST AA dichiarato (ricalcolati su `#F2F6F9`): primary
  `#9DA1A9` = **2.38:1**, secondary `#B1BCC7` = 1.78:1, accent `#517BDF` = 3.68:1
  (bianco sopra accent = 4.00:1, sotto 4.5), destructive `#D29E79` = 2.17:1,
  warning `#FAE6C2` = 1.13:1. `surface-raised #071A34` (navy quasi nero) come superficie
  card in un tema «light» è contraddittorio.
- Confronto web: in sessione **non verificato** contro il CSS reale di stripe.com
  (fetch HTML senza valori accent/font utilizzabili; websearch 402). Quindi `#517BDF`
  e «Inter» restano *dichiarati* — e comunque non importabili (viola/blu fuori marca).
- **Prendere (pattern):** gerarchia marketing/pagamenti chiara — un'azione primaria per
  sezione, prova sociale vicina alla CTA, form con errore inline e mai bloccanti
  (pattern Interaction della skill è sensato). **Rifiutare alla lettera:** palette,
  Inter, heading/body 53/28px come scala (Benthyo landing usa clamp display 32–64px
  propri), raggi «default 22px», input 0px.

## Linear — `linear-ui-skills` → **solo pattern**

Evidenze:
- La più vicina all'affidabile, ma i token interni si contraddicono (ricalcolati su
  base `#080A0A`): `text-primary #5C5C5C` = **2.97:1**, `text-secondary #2D2E30` = 1.46:1,
  body `#444749` = 2.12:1 — grigi pensati per fondo chiaro usati come testo su fondo
  scuro, sotto il MUST 4.5. Solo heading `#E2E4E3` = 15.54:1. `surface-raised #D2D2D3`
  (chiaro) su pagina dark = elevazione invertita.
- Confronto web: l'HTML di linear.app contiene «InterVariable» (fetch in sessione) —
  «Inter» qui è plausibile, unico caso tra le sei. Font sizes reali dichiarati
  9–17px + 60px: nessun corpo intermedio, scala da screenshot app, non da landing.
- Pattern traducibile in dashboard centri: densità controllata, bordi 1px, raggi piccoli
  6/8px, dark sobrio — coerente col chart Benthyo, da rendere con `#00161D`/`#05232B`
  e raggi propri (non 6/8 importati).
- **Prendere (pattern):** densità dashboard, gerarchia a bordi sottili, focus visibile
  (tradotto in `focus-visible` web / outline Benthyo), skeleton. **Rifiutare alla lettera:**
  grigi testo su dark, raised chiaro, heading 60/700 come default.

## Cal — `cal-ui-skills` → **solo pattern**

Evidenze:
- Confronto web: homepage cal.com contiene «Cal Sans» (fetch in sessione), non Inter:
  «MUST Inter» falso anche qui.
- Contrasti (ricalcolati): primary `#6B6B6B` su `#FDFDFD` = 5.24:1 (unico token AA),
  ma body dichiarato `#A4A4A4` = **2.45:1**, secondary `#A1A1A1` = 2.54:1,
  destructive `#FCC9C1` (rosa chiarissimo, colore di *sfondo* usato come colore testo)
  = 1.45:1. `surface-overlay #1C1C1C` scuro in tema light dichiarato.
- Scala raggi «1…11px, default 3px» e spacing «1–9px» sono rumore da screenshot;
  heading 70px/700 come unico display non è una scala tipografica.
- **Prendere (pattern):** semplicità da strumento — bianco pulito, una colonna,
  calendario/form senza decorazioni (utile per booking/slot dashboard), resa però con
  ground `#F1FBFF` e Barlow. **Rifiutare alla lettera:** Inter, destructive rosa,
  raggi 3px, body `#A4A4A4`.

## Mixpanel — `mixpanel-ui-skills` → **da ignorare**

Evidenze:
- Stesso guasto di Stripe: «input fields height 0px». Palette di 32 colori «da ridurre»
  è un inventario di screenshot, non un sistema.
- Contrasti peggiori del gruppo (ricalcolati su `#F4F3F4`): primary `#CFCFCF` =
  **1.41:1** (testo quasi invisibile spacciato per headings/body), secondary 3.29:1,
  destructive `#FAAEA0` = 1.63:1. `surface-raised #85292D` e overlay `#BF4038`
  (rosso-mattone come card/tooltip) + accent `#201757` (viola profondo): fuori marca
  Benthyo due volte (viola + rosso-card).
- Nessun pattern specifico Mixpanel (filtri, eventi, grafici) è descritto: solo il
  template generico. Il pattern dashboard è già coperto da Linear/Cal sopra.
- **Prendere:** nulla di specifico. **Rifiutare alla lettera:** tutto — token, Inter,
  viola `#201757`, input 0px. Se serve un riferimento analytics, usare i pattern
  dashboard di Linear/Cal sui token Benthyo.

## PostHog — `posthog-ui-skills` → **da ignorare**

Evidenze:
- Classico artefatto da crop: «MUST 14px/400 for primary headings», font sizes totali
  «10–14px», pesi «regular, light». È la sidebar di un'app scansionata come se fosse
  l'intero sistema tipografico; come regola per landing/dashboard è assurda.
- Contraddizioni interne (ricalcolati su `#000000`): primary `#52290C` = **1.68:1**,
  secondary 2.78:1 — testo marrone su nero sotto AA; `surface-raised #E38B20`
  (arancio) come superficie card e insieme hover di bottoni/liste. Dichiarata
  «palette a 5 colori» ma la tabella ne usa ≥7 valori distinti.
- Scala raggi = un solo valore rilevato («3px») promosso a MUST («use 3px as default»):
  assenza di dato spacciata per standard.
- **Prendere:** nulla. **Rifiutare alla lettera:** tutto, in particolare heading 14px
  e fondo `#000000` assoluto (Benthyo dark è `#00161D`).

## Apple — `apple-ui-skills` → **da ignorare** (come fonte di valori web)

Evidenze:
- «MUST Inter» imposto anche ad Apple (prodotto con font di sistema proprietario):
  in sessione il fetch homepage apple.com non ha restituito font-family leggibili,
  quindi «SF Pro» resta *dichiarato, non verificato* — ma Inter è comunque un default
  non motivato e vietato dalla regola di prevalenza (Barlow vince).
- Body «27px/500» e heading 51px come scala unica: valori da hero marketing, inutili
  per dashboard/landing Benthyo. `surface-raised #0858DC` = blu accent usato come
  superficie card; tertiary `#90C5F1` su bianco = **1.84:1** (ricalcolato),
  primary `#808080` = 3.95:1 e secondary `#6D89B5` = 3.56:1, entrambi sotto AA.
- Per le convenzioni mobile NON usare questa skill (è dal sito web): valgono
  `mobile-app-design.md` + token Benthyo (vedi file mobile). Qui resta solo un pattern
  generico («chiarezza, linguaggio semplice») già coperto dai documenti Airbnb salvati.
- **Prendere:** nulla di specifico oltre la chiarezza generica, già altrove. **Rifiutare
  alla lettera:** palette blu, Inter, scala 51/27px, raised `#0858DC`.

## Tabella riassuntiva (web)

| Skill (ID letto) | Classe | Pattern da prendere | Valori da rifiutare alla lettera |
|---|---|---|---|
| Stripe (`stripe-ui-skills`) | solo pattern | Gerarchia CTA/prova, errori inline, form non bloccanti | Input 0px, primary 2.38:1, accent `#517BDF` (non verificato), raised navy |
| Linear (`linear-ui-skills`) | solo pattern | Densità dashboard, bordi 1px, dark sobrio (token Benthyo) | Grigi su dark 1.46–2.97:1, raised chiaro, scala 9–17+60px |
| Cal (`cal-ui-skills`) | solo pattern | Semplicità strumento/calendario, una colonna | Inter (reale: Cal Sans), body 2.45:1, destructive rosa, raggi 3px |
| Mixpanel (`mixpanel-ui-skills`) | da ignorare | — (dashboard coperto da Linear/Cal) | Primary 1.41:1, raised rosso, viola `#201757`, input 0px |
| PostHog (`posthog-ui-skills`) | da ignorare | — | Heading 14px, testo 1.68:1, raised arancio, «scala» 1 valore |
| Apple (`apple-ui-skills`) | da ignorare | — (chiarezza generica già nei doc Airbnb) | Inter imposto, body 27px, raised blu, tertiary 1.84:1 |

Nessuna skill web è *affidabile* sui valori: ogni MUST numerico (AA 4.5:1, griglia 4px,
1920px, Inter) è smentito dai token adiacenti nella stessa skill. Pattern ammessi solo
tradotti nei token Benthyo (§ intestazione), con contrasti ricalcolati per superficie.
