# 04 — Componenti Airbnb (mobile, branch redesign-airbnb)

> Fase componenti sulle superfici già ridisegnate. Fonte #1: `03-direzione-finale.md`
> (una sans, canvas bianco, corallo `#FF7A55` con `onAccent #10202A`, raggi 8/14/20/full,
> una sola ombra a 3 strati). Pattern citati da `riferimenti/airbnb-design-analysis.md`
> e `airbnb-design-system.md`. Regola dura della fase: **niente nuove query/provider,
> niente contenuto inventato** — ogni componente sotto usa solo dati già caricati
> dalle superfici in scope; dove il dato multiplo non esiste, il componente degrada
> o è dichiarato saltato.

## 1. PhotoCarousel — carosello foto con dots e frecce

- **Pattern Airbnb:** property-card photo carousel — swipe, dot indicators 12px sopra
  il bordo inferiore, frecce circolari 32px centrate verticalmente
  (airbnb-design-system §4 Image Treatment; analysis: property-card + icon-button-circle 32px).
  Adattamento 03 §3: cerchio visivo 32px, hit area ≥48px; cerchio bianco sempre
  (ink `#08262E` su bianco = 15.82 PASS, indipendente dal tema).
- **Componente:** nuovo `core/widgets/photo_carousel.dart` (`PhotoCarousel`), riusato
  in 3 superfici. API minima: `urls`, `semanticLabel`, `cacheWidth`, `fit`,
  `initialIndex`, `onPageChanged`, `itemBuilder` (override pagina, es. zoom),
  `errorBuilder`. Nessuna query propria.
- **Degrado (contratto):** URL vuoti → nulla; **1 URL → foto singola, zero dots,
  zero frecce**; ≥2 URL → PageView + dots (attivo bianco pieno, inattivi 45%,
  ombra leggera per leggibilità su foto chiare) + frecce (disabilitate a inizio/fine).
  Animazione freccia con `AppDurations.base`/curva standard, `jumpToPage` a
  reduce-motion attivo.
- **Superfici e dati reali:**
  - `PhotoViewer` (album viaggio, le mie foto): liste reali già passate dai caller
    (`urls`/`initialIndex`) → **multi-foto vero**: swipe/dots/frecce attivi,
    pinch-zoom `InteractiveViewer` conservato per pagina, contatore AppBar
    sincronizzato via `onPageChanged`.
  - Dettaglio sito (hero): `SiteHero.url` è **singola** (la cascata
    `fetchHero` restituisce solo la prima foto sighting/species/catalogo);
    `ParallaxHeroPhoto` riceve `imageUrls` ma con 1 URL segue il percorso
    singolo identico a prima (stesso `CachedNetworkImage`, scrim, parallax).
    **Nessuna foto inventata** (niente satellite come seconda slide).
  - Dettaglio centro (cover): `Operator.coverUrl` è **singola** → degrada a
    singola foto con gli stessi `cacheWidth`/error-shrink di prima.
  - Banner landing: fuori scope, non toccato.
- **Stati:** loading/error = placeholder/glyph di `AppNetworkImage` (o builder
  del caller); empty = nulla; night = frecce/dots bianchi su foto (invariati),
  pagina via `itemBuilder` invariata.
- **Token:** raggio lo impone il contenitore esistente (hero/clip cover);
  cerchi `AppRadius.full`; ombra freccia leggera tinta ink (non la shadow di
  sistema: è un controllo su foto, come i controlli circolari §4 di 03).
- **Saltato (dati):** swipe visibile su hero sito e cover centro — richiede che
  il data layer esponga liste foto (`SiteHero` multipla / galleria operatore),
  assenti oggi; vietato introdurre nuove query in questa fase. Il componente è
  già cablato: appena quei dati esistono, dots/frecce compaiono senza redesign.

## 2. Tab underline (Plan/Timeline) — allineamento segmented

- **Pattern Airbnb:** category/product tab attivi con underline 2px, inattivi
  muted (analysis `product-tab-active/inactive`; system §4 Pill Tab Button).
- **Verifica:** il dettaglio sito ha **già** tab underline (fase precedente) —
  non duplicato, non toccato. Il dettaglio viaggio aveva `AppSegmented`
  (pill riempita expand) per Plan/Timeline.
- **Implementato:** `_UnderlineTabs` privato in `trip_detail_screen.dart`:
  riga di tab uguali, underline 2px ink sul selezionato (inset 12px come nel
  dettaglio sito), regola hairline `ruleOn` sotto, hit 48px, label 14/600
  selezionato · 14/500 non selezionato (stessi stili del dettaglio sito).
  `_view`, `AnimatedSwitcher`, suono toggle: invariati. **Dichiarato:**
  underline vince sulla pill perché entrambi i dettagli leggono lo stesso
  pattern tab; la pill `AppSegmented` resta per gli usi esistenti altrove.
- **Stati:** nessun loading proprio (contenuto a valle invariato);
  reduced-motion già gestito dall'`AnimatedSwitcher` esistente; night =
  `inkOn`/`ink3On` risolti dal tema (muted dark 6.27 PASS su darkGround, 03 §1.3).
- **Token:** ink `#08262E` chiaro / darkInk dark; hairline decorativa
  `ruleOn` (mai unico confine interattivo: lo dà l'underline + label).

## 3. Badge "Guest favorite"-like — verified, sotto la foto

- **Pattern Airbnb:** `guest-favorite-badge` — pill bianca full-radius 11/600
  con l'unica shadow (analysis) **ma 03 §4 diverge espressamente**: niente
  testo sopra la foto nelle card/dettaglio; il titolo del sito sta già sotto
  l'hero. Vince 03 (fonte #1): badge **sotto la foto**, nella riga meta.
- **Superficie:** dettaglio sito, blocco titolo (insieme ai badge
  difficulty/tipo già presenti).
- **Dato reale + soglia dichiarata:** mostrato **solo se** `site.verified`
  (moderatore, già nel modello) **e** `verifiedSightings >= 10`
  (`sitePublicCardProvider.verified_sightings`, provider già usato dalla tab
  Overview — stesso cache, nessuna nuova query). Label trasparente sul dato:
  `"<n> verified sightings"` + icona verified, tone `AppBadge.ok`.
  Loading/error del conteggio → badge assente (mai decorativo).
- **Stati:** night gestito da `AppBadge` (wash scuro esistente, coppia ok
  dark-type già in ui_kit); empty/loading = assente.
- **Token:** raggi via `AppBadge` (full); coppia ok 03 §1.4
  (`#0A6B47` su `#DCF3E8` = 5.62 PASS chiaro; variante dark in AppBadge).
- **Saltato:** pill bianca *sopra* la foto (conflitto 03 §4) e badge su
  dettaglio centro (nessun campo verified/rating reale su `Operator`).

## 4. Status pill dati — allineamento a AppBadge

- **Pattern:** `AppBadge` esistente è il pattern di casa (tone ok/warn/error/
  neutral, coppie misurate 03 §1.4, wash dark già in ui_kit). Nessun colore nuovo.
- **Verifica:** `booking_list_screen` mappa già stati reali
  (`confirmed→ok`, `pending_payment→warn`, `cancelled→error`,
  `refunded→neutral`, sconosciuto→neutral umanizzato) — **invariato**.
- **Implementato:**
  - `slot_rows._SlotRow`: badge capacità con tone `warn` quando il posto è
    pieno (`booked_count >= max_capacity`, dato già nel payload slot) —
    è il solo stato di attenzione reale della riga (waitlist-only).
  - `dive_log_list_screen`: "Pending sync" (dive log non sincronizzati,
    dato locale già calcolato) da neutral a `warn` — stato di attenzione.
- **Stati:** night via wash scuri di `AppBadge` (warn dark `#F2C36B` su wash,
  9.98 PASS su darkRaised, 03 §1.4); loading/error invariati (badge solo su
  dato presente).
- **Token:** solo i quattro tone esistenti; nessun hex fuori token 03.

## 5. Reservation/booking card — prezzo prima della conferma

- **Pattern Airbnb:** reservation-card (prezzo in evidenza → selettori →
  CTA primaria → breakdown) + **pattern Wise solo-trasparenza** (00-affidabilita:
  fee esplicita prima della conferma, importo finale in primo piano) tradotto
  nei token Benthyo.
- **Superficie:** flusso prenotazione `booking_create_screen` (già presente):
  nuova `_BookingPriceCard` privata sopra la CTA "Confirm booking" esistente
  (corallo invariata). Mostra `Price per seat` dal reale `price_cents`/
  `currency` dello slot già caricato, e `Total for N seats` (= prezzo × posti
  selezionati, aritmetica sui campi reali) solo se posti > 1 e prezzo > 0.
- **Gap dichiarato (nessuna invenzione):** il payload slot/booking espone
  **solo** `price_cents` + `currency` — nessun campo fee/tasse/servizio:
  **nessuna riga fee inventata**. Card nascosta se lo slot non è (ancora)
  caricato o se un pacchetto/voucher (`credit_id`) copre i posti (un totale
  in denaro sarebbe fuorviante). Gratis → "Free" via `slotPriceLabel` esistente.
- **Saltata:** reservation card sticky sul dettaglio centro — un centro ha
  **più partenze con prezzi diversi**, non esiste un singolo prezzo/CTA senza
  nuova navigazione; le righe slot mostrano già il prezzo reale per partenza.
  Nessun redesign strutturale oltre all'inserimento della card nel flusso.
- **Stati:** loading slot assente → card assente (CTA invariata); error →
  invariato (l'error card esistente resta sopra); night = `insetOn`/`inkOn`/
  `ink2On` risolti dal tema; reduced-motion: nessun movimento nuovo.
- **Token:** `AppCard` raggio panel 14 esistente, superficie `insetOn`
  (stessa delle card sea/departure della pagina), testo `inkOn`/`ink2On`.

## Non-scope / non regredito

Cascade foto `site_hero.dart` invariata (stesso ordine fallback, stessa
attribuzione); back unico `AppIconButton.back` invariato; tab bar flottante
e sheet mappa invariati; listing card 4:3, search pill mappa, titolo sotto
hero, host-card centro: invariati. Nessun provider/API/navigazione/copy
esistente modificato (solo: label badge §3 generata dal conteggio reale,
righe prezzo §5 dai campi reali).
