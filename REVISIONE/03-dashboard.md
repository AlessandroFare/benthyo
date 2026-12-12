# 03 — Dashboard (Fase 3, unità Dashboard)

> Branch `revisione-redesign` (invariato, nessun commit). Solo modifiche di
> presentazione nei file in scope + questa nota. Fonti: `REDESIGN/03`
> (fonte #1), `REDESIGN-WEB/02-modalita.md` v3 §C, `REDESIGN-WEB/04B-dashboard.md`,
> `REVISIONE/01a/01b/01cd` (finding dashboard), `REVISIONE/02-momenti.md` S4.
> Skill lette (sola lettura, path reale `C:\Users\alefare\scuba\.agents\skills\` —
> il path `C:\Users\alefare\.agents\…` del brief non esiste, già corretto in 01cd):
> `charles-unslop`, `charles-polish`, `charles-ux-animation`.
> Override applicati: focus ring ≥3:1, target ≥40px web, bordi interattivi ≥3:1.
> Nessun dato inventato, nessun hook/API/route/copy cambiati (solo microcopy di
> stato esistenti), firme componenti pubblici invariate. Nessuna preview/deploy.

## Stato verificato prima delle modifiche (post-trasversali / Fase 4B)

- `MotionConfig reducedMotion="user"` presente in `apps/dashboard/src/main.tsx:22`
  → finding motion JS 01cd C1–C3 in gran parte già chiusi a monte. Non rifatto.
- `StatusPill`: gate presente (`useReducedMotion`, `pulse && !reduceMotion`,
  punto statico a riposo) → residuo 0, **nessuna modifica** al file.
- `DataTable`: sort da tastiera + `aria-sort` su `th` + focus ring inset già
  presenti (Fase 4B); gate reduced-motion già presente con nota su delay opacity.
  Residuo reale: stagger senza cap (01cd C5).
- `SlotsPage`: `ReadinessBanner` presente (3 livelli, coppie stato 03 §1.4,
  `role="region"`, conteggi mono), `PageSkeleton` in loading, `EmptyState`
  errore+Retry e vuoto+CTA «New departure». Stati già brandizzati: verificati,
  non duplicati.
- `Login`: contour draw già gated (`useReducedMotion`), errore `role=alert`,
  info `role=status`, resend se email non confermata — ma token vecchi sotto
  soglia (01b high) e draw pagato a ogni login (01cd C6 → S4).

## Finding corretti (solo meccanici/sicuri, in scope)

| # | Fonte | Finding | Correzione | Valori dichiarati |
|---|---|---|---|---|
| 1 | 01b high | Bordo input `--input/--border #D7EAF0` = 1.24:1 su bianco (1.18 su `#F1FBFF`), sotto ≥3 | `index.css`: `--border`/`--input` chiaro → `#6A8B90` (188 15% 49%); dark → `#3E7280` (192.73 34.7% 37.3%) | 03 §1.1/§1.3, ricalcolato in questa sessione: chiaro **3.68** su bianco / **3.50** su `#F1FBFF` (fondo attuale); dark **3.46** su ground / **3.06** su raised; limite dichiarato 2.67 su inset dark (03 §1.3) |
| 2 | 01b high | Testo errore login in `text-signal` (#FF7A55) = 2.45:1 su `#F1FBFF` | `Login.tsx`: errore → coppia stato err `border/text-status-err` + `bg-status-err-bg` (ruoli già in tailwind config); `index.css`: `--destructive` chiaro → `#B3261E` (3 71% 41%), bianco sopra resta | 03 §1.4: `#B3261E` su `#FBE2DF` = **5.31** PASS; bianco su `#B3261E` = 6.54. Vecchio signal su `#F1FBFF` ricalcolato 2.45 |
| 3 | 01b medium (parte) | Titolo display login 44px fuori scala 03 (target display 28) | `Login.tsx`: pannello chart `text-[44px]/1.05` → `text-[28px]/1.2` | 03 §2.2 display 28/600. Fondo canvas e raggi: rimandati (sotto) |
| 4 | 01cd C5 friction | Stagger righe `DataTable` senza cap: `i*0.025` → ~3s su 100 righe | Delay cappato ai primi 6: `Math.min(i,5)*0.025` + commento aggiornato | Skill ux-animation: solo le prime 6 offset, le altre arrivano con la 6ª |
| 5 | 01b low | Bottoni testuali login <40px (`h-auto p-0` resend; switch modo nudo) | Resend e switch modo: `min-h-[40px]`; switch modo anche `focus-visible:ring-2 ring-ring ring-offset-2` (era assente) | Override target ≥40px web; ring ink chiaro 15.82 / data dark (03 §1.1/§1.3) |
| 6 | Verifica focus (skill polish/unslop, override) | Interattivi in scope senza focus ring esplicito: bottone switch-mode `Login`, link WhatsApp e link foto in `SlotsPage`, bottone rimozione foto album (solo `group-hover`, invisibile da tastiera) | Ring 2px `ring-ring` con offset/inset coerente su switch-mode, WhatsApp, foto; rimozione foto: `group-focus-within:opacity-100` + `focus-visible:opacity-100` + ring | Colore ring già misurato in 03 (ink 15.82 chiaro / data 10.27+ dark); spessore 2px allineato a 03 §3 (i ring-1 dei componenti `ui/*` sono fuori scope, v. rimandati) |
| 7 | Verifica target (override ≥40px) | Sotto 40px nelle viste in scope: input login (h-9=36), submit/Google (36), ricerca+sort `DataTable` (36 e ~21), input/select/bottoni `SlotsPage` (36 / sm=32) | `min-h-[40px]` su: 3 input login, submit, Google, resend, switch; ricerca e bottone sort `DataTable` (la cella `th` è già h-10); in `SlotsPage` 9 input, `SelectTrigger`, header «New departure», «Publish departure», tutti i bottoni `size="sm"` (7), rimozione foto (40×40) e link WhatsApp | Solo altezze minime ai call-site in scope; anatomie/densità invariate. Le varianti base in `ui/button|input|select` (h-9/h-8) restano fuori scope |
| 8 | Verifica stati/pending | In `SlotsPage` «Pause/Activate» e rimozione foto senza `disabled` durante la mutation (doppio invio possibile) | Aggiunto `disabled={*.isPending}` ai due bottoni. Gli altri submit erano già corretti (Login: testo pending immediato + `disabled`; Publish/Duplicate/Remind/Weather già `disabled` su pending) | Nessun elemento spinner presente nei submit in scope: il pending è testo immediato («Signing in…»/«Publishing…»), quindi nessun flash <300ms da disciplinare e nessun min-display da imporre. Uno spinner ritardato 300ms/min 500ms richiederebbe stato temporizzato dedicato: non introdotto (non presentazionale, non verificabile senza preview) — dichiarato sotto |

**Verificati senza modifiche:** `StatusPill` gate pulse; `DataTable` aria-sort/
focus/tastiera (aggiunto solo cap+target); `ReadinessBanner` e stati
`SlotsPage` (skeleton/error-retry/empty+CTA già brandizzati); `MotionConfig`
a monte; nav sidebar già con ring inset (verificato in `Sidebar.tsx`, fuori
scope); colori `AlbumShare` (testi su `#00161D` già PASS da 03 §1.3).

**Conteggi:** 5 finding Fase 1 corretti (n. 1–5, di cui 2 high) + 3 classi di
verifica corrette (focus n. 6, target n. 7, pending-disable n. 8). File toccati:
`Login.tsx`, `DataTable.tsx`, `SlotsPage.tsx`, `index.css` (StatusPill letto,
non modificato).

## Momento S4 — applicato (`Login.tsx`, nessun asset nuovo)

**Esito: applicato.** Fattibilità confermata dal codice esistente:
`ContourField` già accetta `animate: boolean` e con `false` rende lo stato
finale immediato (`initial=false` → `pathLength/opacity` finali), lo stesso
percorso già usato per reduced-motion.

- Chiave `localStorage "benthyo:login-chart-drawn-day"` = `todayLocalISO()`
  (helper esistente in `lib/utils`, stesso pattern try/catch di
  `ThemeContext`). Primo montaggio del giorno: scrive la chiave e disegna
  pieno (~1.9s come oggi). Montaggi successivi lo stesso giorno locale:
  `animate=false` → carta già aperta, 0s.
- Proporzione allo stock esistente: riusa SVG/contorni/sounding già in
  `Login.tsx`; **zero asset nuovi, zero dipendenze**.
- Reduced-motion: `animate = !reduceMotion && !chartDrawnToday` → con reduce
  resta fermo allo stato finale, come già previsto da S4-1.
- Fallback storage non disponibile (privacy mode): catch → disegna (comportamento
  odierno), mai pagina rotta.

Costo residuo dichiarato: la chiave si scrive al primo *mount* della pagina
login, non al login completato — coerente con la spec «una volta al giorno» di
S4-1 (flag di sessione/giorno). Verifiche non eseguibili qui: secondo accesso
stesso giorno e confine di mezzanotte locale (v. rischi).

## Punteggi (ancoraggi charles-polish)

| Superficie | Prima | Dopo (stimato) | Nota |
|---|---|---|---|
| Dashboard login | **4** (01b, unico misurato) | **6 stimato** | Token errore/bordo ora PASS misurati, target/focus chiusi, display 28, S4 una-tantum. Non 7: restano canvas `#F1FBFF` e raggi fuori migrazione, copy headline invariata, e nessuna prova render/tastiera — stima da codice, non misura su render (preview vietata dal brief) |
| Altre viste dashboard (`SlotsPage`, tabelle) | **non misurati** | **non misurati** | Nessuna credenziale operatore in questa fase e preview vietata: viste interne valutate solo da codice (stati già brandizzati verificati sopra). Dichiarato, non stimato |

## Rimandati (fuori scope o non presentazionali)

- **Migrazione token globale** (residuo principale già dichiarato in 04B §0bis/§4):
  canvas `#FFFFFF` al posto di `#F1FBFF`, `surfaceSoft`, scala raggi 8/14/20
  (`--radius:10px` e radii tailwind 10/14/18/26), ombra unica su flottanti.
  `index.css` in scope era limitato a bordi/errore sotto soglia; il resto tocca
  `tailwind.config.js` e tutte le viste/embed.
- **Copy** (congelata dal brief): headline assoluta «Every dive, every site…»
  (01cd A1.4), «38 M» vs «38.4 m» (A4.1), «Sign in» titolo+bottone (01a §10);
  label-chart 11px/600 vs target micro-label 700 (03 §2.2). Passata copy separata;
  S4-4 runner-up non applicato.
- **S4-3** (form 70% + striscia sounding): layout, runner-up di S4 — non fatto.
  **S4-2**: dati pre-auth inesistenti (02 §6) — non fattibile.
- **01cd C8**: `switchMode` azzera la password al toggle — comportamento
  non presentazionale, fuori dallo scope «solo presentazione»: rimandato.
- **01cd C4/C5 residui fuori scope**: page-enter `AnimatedPage` a ogni
  navigazione; stagger senza cap in `Dashboard.tsx`/`MetricStrip.tsx`
  (file non in scope; `MotionConfig` copre transform ma non il delay opacity).
- **Componenti `ui/*` fuori scope**: `button/input/select` con ring 1px e
  altezze base h-9/h-8 — mitigati ai call-site in scope (n. 7), da correggere
  alla fonte in una passata dedicata. Nav sidebar h-9 (36px): divergenza
  dichiarata in 02 §C.2, focus già presente.
- **`text-signal` come testo in altre viste** (16 occorrenze censite in 04B §4:
  Toast, embed, ricerche…): fuori scope, segnalato. In scope l'unico caso
  (`Login` errore) è corretto (n. 2).
- **Loading testuale nei dialog `SlotsPage`** («Loading…» waitlist/readiness/
  album): presente e coerente, nessuno skeleton duplicato; eventuale skeleton
  dimensionato è lavoro su stati, non token.
- **Split `--border` decorativo/interattivo**: il token unico ora rende anche i
  divisori decorativi a `#6A8B90`/`#3E7280` (prima `#D7EAF0`/`#16414C`); la
  separazione hairline decorativa (`#DDDDDD`/`#16414C`) richiede migrazione dei
  call-site `border-border`, fuori scope.

## Verifica eseguita

In `apps/dashboard`:

- `pnpm typecheck` → **OK** (`tsc --noEmit`, nessun errore).
- `pnpm build` → **OK** (`tsc && vite build`, 3036 moduli; warning preesistente
  browserslist 6 mesi, non introdotto qui). `dist/` è artefatto ignorato da git.
- Grep valori vietati sulle superfici toccate (`Inter` come font, `#ff385c`,
  `Fraunces`, viola skill `#5E6AD2/#517BDF/#201757`): **0 occorrenze** in
  `Login.tsx`, `DataTable.tsx`, `StatusPill.tsx`, `SlotsPage.tsx`, `index.css`.
- `git status`: solo i 4 file in scope modificati (+ questa nota); branch
  `revisione-redesign` invariato; nessun commit, nessuna formattazione integrale
  di file non formattati.

## Rischi residui / non verificato

- **Nessun render, nessuna tastiera reale** (preview vietata dal brief):
  contrasto misurato su render chiaro/dark (errore su `status-err-bg`, bordi su
  card/foto, focus su foto album), percorso Tab/Enter/Space (switch-mode,
  sort `th`, rimozione foto), wrapping dei bottoni a `min-h-[40px]` nelle righe
  dense di `SlotsPage` a 390/768/1280 e reduced-motion a runtime restano **da
  provare**.
- **S4 a runtime**: comportamento al secondo accesso nello stesso giorno,
  cambio data a cavallo di mezzanotte locale e storage cancellato non provati
  in browser; la logica è solo costruzione del flag + riuso del ramo
  `animate=false` già esercitato per reduced-motion.
- **Dark inset**: `#3E7280` su `#112E36` = 2.67 (<3, limite dichiarato in
  03 §1.3): eventuali controlli dark su fondo inset restano sotto soglia finché
  non esiste token dedicato (03 prescrive `#A9C7CA` su inset).
- I contrasti citati sono ricalcolati dai token (formula WCAG 2.x, stessa di
  `03`/`02` §0), non campionati su pixel renderizzati.
