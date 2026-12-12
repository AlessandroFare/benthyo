# 04 — Mobile Airbnb-led: delta applicato (livello app)

> Applicazione di `03-direzione-finale.md` all'app Flutter (`apps/mobile`,
> package `benthyo`), solo a livello globale/token — nessun redesign
> strutturale per-schermata. Branch: `redesign-airbnb`. Le misure citate sono
> quelle ricalcolate in 03 §1 (formula WCAG 2.x).
>
> Font: la landing self-hosta `apps/landing/assets/fonts/plus-jakarta-sans-var.woff2`;
> in mobile si resta su google_fonts (dipendenza già presente in
> `pubspec.yaml`, ^6.2.1 — `pubspec.yaml` non modificato), pattern esistente
> (`GoogleFonts.getFont`), pesi statici 500/600/700.

## Cosa è cambiato (globale)

### Tipografia (`app_theme.dart` `_textTheme`, `font_preload.dart`)

- **Plus Jakarta Sans unica famiglia** in tutti i ruoli (`display*`,
  `headline*`, `title*`, `body*`, `label*`); Barlow e Barlow Condensed rimossi
  dai ruoli. JetBrains Mono invariato, solo `monoFont` per i dati tecnici.
- Scala sobria 03 §2.2 adattata alle taglie app esistenti (17/15/13 restano):
  display 28/600 lh1.20 tracking −0.28; display/headline 22/600; titoli
  20/600, 17/600, 15/600; **body 500** (bodyLarge 17, bodyMedium 15,
  bodySmall 13 — niente più 400); button (`labelLarge`) 16/500; micro
  (`labelMedium`) 12/700. Tracking negativo solo ≥20px (−0.01em).
- `font_preload.dart`: preload dei soli pesi usati 500/600/700.

### Token colore (`AppColors`, nomi pubblici invariati; alias dove 03 non aveva nome)

| Ruolo esistente | Prima | Ora (03) | Coppia chiave misurata |
|---|---|---|---|
| `ground` (canvas light) | `#F1FBFF` | **`#FFFFFF`** | ink su canvas 15.82 PASS |
| `ink`/`ink2` | invariati | `#08262E` / `#42646A` | 15.82 / 6.44 su canvas PASS |
| `ink3` | `#6A8B90` (testo, 3.68 FAIL testo) | **`#527378`** = `muted` (alias) | 5.14 su canvas, 4.80 su soft PASS |
| `outlineInteractive` (alias nuovo) | — | `#6A8B90` | 3.68 su canvas PASS non-testo; mai testo normale |
| `rule` | `#D7EAF0` | **`#DDDDDD`** = `hairline` (alias); `hairlineSoft` `#EBEBEB` | 1.36/1.19 FAIL dichiarati: solo decorativo |
| `signal`/`onSignal` | invariati | `#FF7A55` / `#10202A` | **6.47 PASS** (fill/onAccent); bianco su fill 2.57 FAIL — mai usato |
| `accentText` (alias nuovo) | — | `#D62F00` | 4.92 su canvas, 4.60 su soft PASS; su dark 3.77 FAIL → mai su dark (lì vale il fill, 7.21) |
| `water` | `#E6F8FF` | **`#F7F7F7`** = `surfaceSoft` (alias) | inset 1.07 vs canvas: mai unico confine |
| dark (`darkGround`…`darkInk3`, `data`) | invariati | già i valori 03 §1.3 | darkInk 16.80, darkMuted 6.27 PASS |
| `outlineInteractiveDark` (alias nuovo) | letterale `#3E7280` inline | named const | 3.46/3.06 PASS; su inset 2.67 FAIL (usare darkInk2) |
| semantici `ok/warn/err` (+bg) | invariati | già i valori 03 §1.4 | 5.62/5.07/5.31 PASS |

- Bordi interattivi del tema: `ColorScheme.outline` = `outlineInteractive`
  (light `#6A8B90`, dark `#3E7280`; sunlight mantiene la sua rule più forte),
  `outlineVariant`/divisori = hairline decorativa. OutlineButton e checkbox
  usano il bordo interattivo misurato. `TextButton` light usa `accentText`.
- Tema sunlight: invariato nei valori (già canvas bianco, ink3 `#527378`);
  riceve solo la nuova tipografia e i raggi condivisi.
- Da notare: `raised` resta `#FFFFFF` — su canvas bianco le card si separano
  col bordo misurato, non più col contrasto di fondo (era `#F1FBFF`).

### Raggi (`AppRadius`, stessi nomi, valori 03 §3)

Primario/input `cta`/`field`/`sm` 16/15/10 → **8**; card foto `md`/`lg`/`list`
18/16 → **14**; pannelli/sheet/dialog `xl`/`sheet`/`hero` 26/30/28 → **20**;
`data` resta 20; `chip` → full (pill). Effetto globale via token: tema M3
(bottoni, input, card, dialog, bottom sheet, date picker, snackbar) e tutti
i call site esistenti senza ritocchi.

### Componenti base (`ui_kit.dart`, firme pubbliche invariate)

- Tutti i letterali `fontFamily: 'Barlow'/'Barlow Condensed'` (Kicker, CTA,
  ghost, chip, badge, segmented, field, lockup, PageHeader, SectionTitle,
  AppStat) migrati ai ruoli tema (`labelLarge`, `bodyMedium`/`bodySmall`,
  `labelMedium`, `displayLarge`, `headlineMedium`…) con `copyWith` su
  size/peso/colore dove il componente li parametrizzava.
- `AppCard`: **piatta** (ombra rimossa; resta il bordo misurato), raggio
  default ora 14.
- `AppCta`: ombra colorata rimossa (flat); raggio 8 via token; label da
  `labelLarge`. Gradienti esistenti (`coralGradient`, `deepCtaGradient`)
  mantenuti — il passaggio a fill pieno è residuo dichiarato.
- Hit ≥48: `AppIconButton` cerchio (raggio full) con hit-box 48 (visivo
  invariato); `AppChip` pill invariata ma hit tappabile 48; `AppSegmented`
  expand 42+padding = 48, item inline `minHeight` 48; segmented ora pill
  full. Chip non selezionata: bordo `outlineInteractive` (era solo ombra).
- Focus ring 2px ink: applicato al `focusedBorder` degli input di tema.
  I bottoni custom di `ui_kit` sono `GestureDetector` non focalizzabili:
  nessun focus ring aggiunto lì (residuo, vedi sotto).

### Schermate (solo letterali font)

- Rimossa la riga `fontFamily: 'Barlow'…` da **217 occorrenze in 51 file**
  (`lib/features/**`, `app_scaffold.dart`, `species_thumb.dart`): gli stili
  ereditano ora la famiglia dal tema (DefaultTextStyle = ruoli Jakarta).
  Size, pesi, colori e layout **invariati** — i titoli oggi esplosi a 34/52px
  in Condensed restano a quella taglia in Jakarta (più larghi): il rituning
  alle taglie 28/22 è lavoro del passaggio per-schermata.
- I due TextPainter esistenti usano solo `monoFont`: non toccati.
- Cascate foto verificate intatte: `site_hero.dart` (specie/sighting/
  satellitare) invariato; bottom bar liquid-glass invariata; nessuna
  modifica a logica/provider/navigazione/API/copy.

## Verifica

- `dart analyze` sui file toccati (`app_theme`, `font_preload`, `ui_kit`):
  **0 issue**. `dart analyze apps/mobile/lib`: 0 errori/warning; 41 info,
  identici al baseline HEAD (verificato con stash: 41 = 41) — nessun issue nuovo.
- Test: vedi esito registrato nel riassunto del subagent (suite pertinente
  `theme_contrast_test`, `widget_test`, `site_hero_test` + golden).

## Resta per un passaggio per-schermata

1. Rituning taglie display letterali (34/52/46px Condensed → scala 28/22/20;
   `PageHeader.titleSize` default 34, `AppStat.size` default 46).
2. Fill pieno al posto dei gradienti CTA; ombre residue su chip/icon button/
   segmented da ricondurre all'unica ombra tipizzata 03 sui flottanti.
3. `CardTheme` M3 mantiene elevazione 2 di proposito: azzerarla rende
   invisibili le `Card` bianche su canvas bianco (shape senza bordo) —
   decisione rimandata a verifica visiva.
4. Focus ring sui bottoni custom (servono `Focus`/ink state, fuori scope).
5. Link testuali inline nelle schermate ancora in `deep` teal: il ruolo
   `accentText` è applicato solo ai `TextButton` di tema.
6. Self-host del font in mobile (asset) se si vuole eliminare il fetch
   runtime di google_fonts; oggi preload 500/600/700 a avvio.
