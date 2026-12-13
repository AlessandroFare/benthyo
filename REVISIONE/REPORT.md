# REPORT — Revisione completa del redesign (branch `revisione-redesign`)

Scope approvato: **tutte** le correzioni dei finding Fase 1 (non solo la top 20),
ordinate per impatto. Sistema vigente: `REDESIGN/03-direzione-finale.md`
(token invariati; eventuali cambi di valore = proposte documentate, non applicate).
Niente contenuti inventati, niente deploy, niente merge (in attesa di verifica locale).

## Punteggi prima → dopo

| Area | Superficie | Prima (01b) | Dopo |
|---|---|---:|---:|
| App | Welcome/login | 6 | **7** (critica fresca) |
| App | Explore mappa+sheet+preview | 5 | **6.5** (critica fresca) |
| App | Directory | 5 | incluso in Explore |
| App | Dettaglio sito | 5 | incluso in Explore (stima 6) |
| App | My Dives | 6 | 7 stimato (03-mydive) |
| App | Sea life | 5 | **5.5** (critica fresca) |
| App | Trips | 6 | correzioni applicate; non ripunteggiata |
| App | Profile | 6 | 7 stimato (03-profile) |
| Landing | Hero+sezioni | 6 | **7** (critica fresca) |
| Dashboard | Login | 4 | 6 stimato da codice (03-dashboard) |
| Dashboard | Viste autenticate | — | non giudicabili senza credenziali operatore |

Nessuna unità a 8: skeleton/empty app non sono stati catturati a runtime in questa
sessione (dati arrivati prima delle catture), quindi la critica li dichiara tetto.

## Cosa è stato fatto, per fase

- **Fase 1 — audit** (`00-inventario.md`, `01a/01b/01cd`, sintesi `01-audit.md`):
  inventario completo (59 route mobile, 14 sezioni landing, 17+9 viste dashboard),
  baseline 17 screenshot, 72 segni unslop + lenti tips/laws, punteggi polish misurati.
- **Fase 2 — momenti** (`02-momenti.md`): 30 idee su 6 superfici d'ingresso; approvate
  tutte le raccomandazioni. Applicati: S2 (linea di profondità = prontezza form in
  login/register app), S3 (telefono+mappa vera che sale dal bordo in hero landing),
  S4 (contorni dashboard login: draw una volta/giorno poi carta aperta), S5 (empty
  state con dato reale + CTA). S1 (Nudi sul filo Sounding) richiede animazione nuova
  (4–8h): proposta documentata in `03-auth.md`. S6: già presente in check-email.
- **Fase 3 — correzioni** (un commit per unità): trasversali (loading disciplinato,
  skeleton unico, press 0.92, reduced-motion dashboard+app, raggi landing ai token);
  Explore (errore≠vuoto, maniglia 48dp, credito hero, label vere); Sea life (skeleton
  dettaglio/feed, retry provider-aware, semantics); My Dives (niente "—" vuoti, CTA
  corallo misurata); Auth (primario unico, errori per-campo con focus, spinner
  disciplinato); Dashboard (bordi/errori a coppie misurate, focus ring, S4);
  Landing (copy deduplicata, scrim reef misurato, S3, sticky/dock); Profile (mai zeri
  finti, skeleton tipizzati); residui (quiz/identify/picker/bookings/badges/photos).
- **Fase 4 — critica fresca** (`04-critica.md`, un solo round): punteggi sopra;
  i 3 finding gravi corretti subito (nome specie troncato, plurali, tre fill corallo).
- **Fase 5 — gate** (`05-gate.md`): contrasti token+render, focus/tastiera web,
  target, textScale 2.0 (5/5 dopo fix overflow), reduced-motion, responsive
  390/768/1280, perf/SEO invarianza, suite e analyze. Chiusura: scrim specie
  approfondito e target landing a 40px rimisurati.

## Gate in numeri

- Suite mobile: **209/209** verdi. `dart analyze` scope: 0 warning/error (13 info preesistenti).
- Landing build: 280 file / 25.2 MB (invariata); title/meta/OG/canonical identici a `34f959c`.
- Dashboard: `pnpm typecheck` + `pnpm build` verdi.
- textScale 2.0: overflow 0 su 5/5 tab root (test usa-e-getta, non committato).
- Contrasti token minimi PASS per ruolo (ink 15.82 light / 16.80 dark, onAccent 6.47,
  outlineInteractive 3.68 non-testo); eccezioni dichiarate in `03` confermate coerenti col codice.

## Residui aperti (onesti)

1. **Card «Species of the Day»**: nome su foto, p5 render 2.27 pre-chiusura; scrim
   approfondito senza re-probe pixel. La soluzione strutturale è meta sotto la foto
   (`03 §4`) — scelta di direzione per l'utente.
2. **App**: controlli custom (`AppIconButton`/`OceanCard`/segmented) senza
   Semantics/focus espliciti — fix trasversale + prova TalkBack su device, non fatto qui.
3. **Non verificabile in questa sessione**: device reale (TalkBack/VoiceOver, tastiera
   fisica), dashboard autenticata (servono credenziali operatore), stati skeleton/empty
   con backend, liste popolate a textScale 2.0.
4. **Proposte strutturali documentate** (non applicate, richiedono refactor): split dei
   6 watch in radice Profile; search My Dives/Sea-life senza setState per tasto; sliver
   mensili eager; mutazioni in build mappa. Dettaglio nei `03-*.md`.
5. **Bassa**: fondo login dashboard `#F1FBFF` vs canvas bianco di `03 §6` (contrasti
   comunque PASS); due fill corallo in prima viewport landing residui di direzione.

## Verifica rapida (1 minuto)

```powershell
cd C:\Users\alefare\scuba\oceanlog\apps\mobile
& "C:\Users\alefare\flutter-sdk\bin\flutter.bat" test --no-pub   # atteso: 209/209
cd ..\landing; node build.mjs                                    # atteso: 280 files
cd ..\dashboard; pnpm typecheck; pnpm build                     # atteso: entrambi verdi
```

Preview visiva: mobile `flutter run -d web-server --web-port 8090 --profile --no-pub
--dart-define-from-file=dart_defines.local.json` (login demo
`showcase@benthyo.com` / `BenthyoDemo2026!`), landing e dashboard serviti in locale.
Merge/deploy restano in attesa del tuo ok esplicito.
