# 00 — Affidabilità skill di design (app mobile: Wise, Monzo, Spotify, Pinterest)

> Valutazione dei SKILL.md di ihlamury/design-skills (`author: design-skills` nel frontmatter)
> letti integralmente da `C:\Users\alefare\scuba\.agents\skills\<id>\SKILL.md` (wise 5286 B,
> monzo 5448 B, spotify 5526 B, pinterest 5294 B). Branch: `redesign-airbnb` (verificato,
> nessuna modifica al codice in questa valutazione).
>
> **Sostituzione dichiarata:** `REDESIGN/03-direzione-finale.md` **non esiste** su questo
> branch (verificato: `Test-Path` = False). Riferimento di marca usato al suo posto:
> `apps/mobile/lib/core/theme/app_theme.dart` — ground `#F1FBFF`, segnale coral `#FF7A55`
> (`onSignal #10202A`), deep teal `#0E7C86`, ink `#08262E`/`#42646A`/`#6A8B90`, dark chart
> `#00161D`; font Barlow + Barlow Condensed, JetBrains Mono per i numeri; raggi
> list 16 / data 20 / hero 28 / CTA 16 / field 15 / chip 17 / sheet 30; tap target ≥48.
> Convenzioni iOS/Android: `C:\Users\alefare\.config\opencode\command\mobile-app-design.md`
> (safe area, 44pt/48dp, stati loading/empty/error/offline, AA verificato per calcolo) —
> **non** la skill `apple` (sito web).
>
> **Regola di prevalenza (vincolante per tutto il redesign mobile):** valgono i *pattern*
> (trasparenza prezzi Wise; tono amichevole + coral sobrio Monzo; gerarchia dark Spotify
> **solo se coerente** con il chart Benthyo già esistente; Pinterest **solo se** il feed è
> una griglia foto). I MUST/SHOULD/NEVER **numerici** delle skill NON vincolano: prevalgono
> i token Benthyo sopra. Nessuna skill qui è classificata *affidabile* sui valori: tutte
> violano, con i propri token, il proprio MUST «contrasto ≥4.5:1» (contrastori ricalcolati
> in questa sessione con la formula WCAG; dove non ricalcolato, marcato «dichiarato»).
>
> Difetti di template comuni a tutte e quattro (generazione automatica da screenshot,
> non standard Terre): «MUST use Inter» universale; «MUST design for 1920px viewport»;
> `h-dvh`, `size-*`, `text-balance`/`text-pretty`; focus «2px outline `#5E6AD2`» identico
> in Wise/Monzo/Pinterest (è l'accent di un altro prodotto, spacciato per standard);
> componente Buttons = solo «Ghost», nessun primary documentato.

## Wise — `wise-ui-skills` → **solo pattern**

Evidenze (SKILL.md letto per intero):
- Token in contraddizione col proprio MUST 4.5:1: `text-primary #7C7C7C` su
  `surface-base #91E75E` = **2.74:1**, su `surface-raised #FEFEFE` = **4.14:1**
  (ricalcolati). Gli stili 16px `#7CAF59`/`#7BAD57` su bianco = 2.58/2.64:1.
- Valori impossibili/incoerenti: body «41px/700» come testo primario (su mobile è un
  display, non un body); scala spacing «1,3,4,5,6,7,19,33px» con MUST «griglia 4px»
  (19/33/7 non sono multipli di 4); `success #112501` è quasi nero, non un verde di stato.
- Web-only non traducibili in Flutter: `h-dvh`, `size-*`, outline CSS, hover «+10%»,
  `cursor: not-allowed`, `will-change`. Traducibili: safe-area, skeleton, errori inline,
  `aria-label` → `Semantics`.
- Confronto web: wise.com è light con sezioni hero verdi e copy/converter trasparenti
  (pattern reale), ma `#91E75E` come *page background* globale non regge: è una tinta
  di sezione, e sopra ci mette testo che non passa AA (sopra). Font reale non verificato
  in sessione (websearch 402; fetch testuale senza CSS) — «Inter» (dichiarato) non fidato.
- **Prendere (pattern):** trasparenza prezzi — fee esplicita prima della conferma,
  importo finale in primo piano, nessun costo nascosto (utile per booking centri/viaggi).
  **Rifiutare alla lettera:** `#91E75E` come pagina, Inter, 41px body, scala spacing/raggi,
  focus `#5E6AD2`.

## Monzo — `monzo-ui-skills` → **solo pattern**

Evidenze:
- Contrasti propri falliti (ricalcolati, su `#FFFFFF`): heading-1 `#F0F1EE` = **1.13:1**
  (invisibile), `text-secondary #BEC4C7` = **1.76:1**, testo 16px `#9EA0A2` = 2.62:1,
  body «21px/extra_bold» rosso `#ED4948` = 3.72:1 (passa solo come large text, non col
  requisito AA dichiarato per il testo normale). Solo `text-primary #606366` = 6.04:1 passa.
- Pesi font non numerici e incoerenti («extra_bold», «semi_bold», 300 mescolati a 700)
  presentati come scala; viola `#723C7E` come colore testo (body-secondary): fuori marca
  Benthyo (viola di default escluso, salvo marker cave `#8E5BD0` già a sistema).
- Stesso template web delle altre: 1920px, `h-dvh`, hover, focus `#5E6AD2` estraneo.
  «surface-raised `#C1C5C8`» (grigio medio) come superficie card su bianco è un controsenso
  di elevazione.
- **Prendere (pattern):** tono amichevole e semplice, microcopy umano, **coral sobrio come
  unico colore d'azione** — già allineato a Benthyo (`signal #FF7A55` con `onSignal #10202A`
  = 6.47:1 ricalcolato; il coral come *testo* su `#F1FBFF` è 2.45:1 e va tenuto fuori dal
  body text). **Rifiutare alla lettera:** palette, Inter, «21px extra_bold» body, raggi
  «default 16px» (coincidenza: Benthyo list è 16 ma per token propri), viola `#723C7E`.

## Spotify — `spotify-ui-skills` → **solo pattern (condizionato)**

Evidenze:
- Font dichiarato «Inter (81x)» **falso**: l'HTML reale di open.spotify.com (fetch in
  sessione) precarica `SpotifyMixUI-Regular/Bold`, `SpotifyMixUITitleVariable`,
  `SpotifyMixMono` — famiglia proprietaria, non Inter. Accent reale del prodotto
  (verde) assente dalla skill.
- Token autodistruttivi (ricalcolati su base `#171717`): `accent #010002` = **1.17:1**
  (invisibile, eppure è «primary actions e focus»), heading `#2D2D2D` = 1.30:1,
  `text-primary #555555` = 2.40:1, secondary `#6A6A6A` = 3.31:1 — tutti sotto il MUST 4.5.
  `surface-raised #FEFEFE` (bianco) su pagina scura contraddice il tema dark dichiarato.
- «MUST 13px/400 per body text»: inaccettabile come corpo mobile (Benthyo body è 15–17);
  1920px/1080px layout da desktop spacciato per app.
- **Prendere (pattern, solo se coerente):** gerarchia dark — superficie quasi nera,
  contenuto sopra, un solo accento — **ma Benthyo ha già il suo dark** (`darkGround
  #00161D`, `chartInk #EAF6F7`): si usa quello, non `#171717`/`#010002`. **Rifiutare alla
  lettera:** Inter, `#010002` accent/focus, body 13px, scala raggi 10/15/17/18/22/24
  (i nostri: 15/16/17/18/20/28/30 per ruolo).

## Pinterest — `pinterest-ui-skills` → **solo pattern (solo se feed = griglia foto)**

Evidenze:
- La skill non descrive nemmeno il pattern che dovrebbe dare: dichiara «text-heavy layout»,
  larghezze elemento «10px», layout 1920×759/690. Nessuna regola masonry/griglia: il
  pattern Pinterest va preso dal prodotto, non da questa skill.
- Token rotti (ricalcolati su `#FFFFFF`): `text-secondary #ED93A1` = **2.26:1** (è anche il
  colore del bottone Ghost), `destructive/text-tertiary #EB5B3E` = 3.44:1 sotto AA testo.
  `surface-raised #DC001A` = il rosso brand usato come *superficie delle card*: controsenso.
- Confronto web (fetch homepage in sessione): font reale «Pin Sans» (file
  `Pin-Sans-MacOS-*`) e rosso `#E60023` nell'HTML — la skill dice Inter e non cita
  `#E60023` (dichiara `#DC001A`). Scala raggi ridotta a «13,15px» con MUST 1px border:
  insufficiente per card foto+overlay Benthyo.
- Web-only: hover che colora liste di `#DC001A`, outline, `h-dvh`; traducibile: griglia
  a 2 colonne con aspect ratio variabili **se** il feed contenuti è fotografico.
- **Prendere (pattern, condizionato):** griglia foto masonry per il feed scoperte/siti,
  con `signal` Benthyo per la CTA e overlay scuro `#00161D` per didascalie leggibili.
  **Rifiutare alla lettera:** Pin→Inter, `#DC001A` superficies, rosa `#ED93A1` testo,
  raggi 13/15 come unica scala.

## Tabella riassuntiva (mobile)

| Skill (ID letto) | Classe | Pattern da prendere | Valori da rifiutare alla lettera |
|---|---|---|---|
| Wise (`wise-ui-skills`) | solo pattern | Trasparenza prezzi/fee prima della conferma | `#91E75E` pagina, Inter, body 41px, spacing 19/33, focus `#5E6AD2`; AA falso (2.74–4.14:1) |
| Monzo (`monzo-ui-skills`) | solo pattern | Tono amichevole, coral sobrio unico azione | Heading `#F0F1EE` 1.13:1, secondary 1.76:1, viola `#723C7E`, pesi «extra_bold» |
| Spotify (`spotify-ui-skills`) | solo pattern (condizionato) | Gerarchia dark — solo via token chart Benthyo `#00161D` | Inter (reale: SpotifyMixUI), accent `#010002` 1.17:1, body 13px, raised bianco |
| Pinterest (`pinterest-ui-skills`) | solo pattern (solo se griglia foto) | Masonry foto nel feed (pattern assente dalla skill) | Inter (reale: Pin Sans), `#E60023` ignorato, raised `#DC001A`, rosa testo 2.26:1 |

Nessuna delle quattro è *affidabile* sui numeri; nessuna è *da ignorare* del tutto perché
il pattern indicato dal brief (prezzo trasparente / tono+coral / dark gerarchico / griglia
foto) resta valido — purché tradotto nei token Benthyo e verificato con i calcoli sopra,
non copiato dalla skill.
