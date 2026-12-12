# Dedupe globale dive_sites r3 — esecuzione merge (tier `global-r3`)

Data esecuzione: 2026-12-12. Nessun commit; branch invariato (`redesign-airbnb`). Solo soft-delete dei loser (`deleted_at`, `metadata.merged_into_id`, `merged_at`, `merge_tier`/`merged_tier="global-r3"`), mai hard-delete. `wreck_registry` intatto. Tier C dei round precedenti intatto.

Piano sorgente: `%TEMP%\app-audit-r3\dedupe-global-plan.json` (1.067 mergeable + 333 REVIEW). Backup pre-scrittura: `%TEMP%\app-audit-r3\dedupe-global-executed.json` (18.752.667 byte; cluster selezionati con keeper/loser e coordinate finali, snapshot righe sito, righe FK dei loser, chiavi PK keeper, stats keeper). Script: `%TEMP%\app-audit-r3\dedupe-global-precheck.mjs`, `dedupe-global-execute.mjs`, `dedupe-global-postcheck.mjs`. Log: `dedupe-global-execute-log.jsonl` (1.198 righe), `dedupe-global-execute-summary.json`, `dedupe-global-postcheck.json` / `.log`.

## Regola applicata (decisione utente)

- Eseguiti tutti i cluster **MERGEABLE** del piano (1.067), anche con regioni diverse tra membri (242 cluster con >1 regione distinta tra i membri, eseguiti per decisione: il filtro regione si applica solo ai REVIEW).
- Eseguiti i cluster **REVIEW con regione uguale** sulle righe live fresche: stessa stringa `region` (trim) su tutte le righe del cluster; se una riga ha regione assente/nulla, ammesso solo se tutti i `country_code` sono uguali. Nessun cluster REVIEW aveva regioni assenti nei dati live (0/333), quindi la clausola assenza non ha prodotto casi.
- Coordinate keeper: se la distanza haversine keeper → **mediana lat/lng coordinata-per-coordinata** delle righe del cluster è >2.000 m, le coordinate finali del keeper sono la mediana; altrimenti restano quelle del keeper. Il `geographic_medoid` membro del piano è conservato nel backup (`coord_final_r3.plan_geographic_medoid`) per audit/rollback.
- Monad: la riga "Monad Shoal (Thresher Shark)" (REVIEW per prefisso-descrittore) ha regione live `Cebu` = regione del keeper Monad Shoel (`Cebu`), stesso paese PH → inclusa come loser extra nel cluster Monad mergeable (4-in-1).
- Kimud/Kemud: regioni live `Cebu` / `Malapascua` / `Cebu` non uguali → cluster REVIEW **non** eseguito, righe lasciate live.

## Pre-check (GET-only, prima di qualsiasi scrittura)

Live misurato = atteso dal piano, divergenza 0 su ogni misura:

| Misura | Pre (live) | Atteso piano |
|---|---:|---:|
| dive_sites live `site_status=dive_site, deleted_at IS NULL` | 35.466 | 35.466 |
| dive_sites live `wreck_registry` | 13.418 | 13.418 |
| sightings (`dive_site_id NOT NULL`) | 89.791 | 89.791 |
| dive_logs | 30 | 30 |
| operator_dive_sites | 5 | 5 |
| species_dive_site_stats | 34.306 | 34.306 |
| site_reviews | 0 | 0 |
| saved_sites | 1 | 1 |
| trip_sites | 16 | 16 |
| social_feed_posts | 10 | 10 |
| operator_trip_schedule | 0 | 0 |
| booking_slots | 5 | 5 |
| site_climate | 393.972 | 393.972 |
| dive_site_briefings | 2 | 2 |

Snapshot loser (freschi, per i cluster selezionati): sightings 229 (soft-deleted 0/229), dive_logs 2, species_dive_site_stats 183, site_climate 14.808, tutte le altre tabelle FK 0. Piano atteso per la stessa selezione: sightings 228, dive_logs 2, stats 182, site_climate 14.796 — scarti esattamente +1 sighting / +1 stats / +12 climate = la riga Thresher aggiunta al cluster Monad.

## Selezione eseguita

| Categoria | Cluster | Loser | Righe |
|---|---:|---:|---:|
| mergeable (eseguiti) | 1.067 | 1.113 (1.112 da piano + Thresher) | 2.180 |
| review stessa-regione (eseguiti) | 131 | 150 | 281 |
| **Totale eseguito** | **1.198** | **1.263** | **2.461** |
| review saltati, regione diversa (restano live) | 202 | — | 444 |

Per fascia di diametro (eseguiti): ≤300 m: 9; 300 m–2 km: 364; 2–5 km: 481; 5–25 km: 213 mergeable (eccezione nome-esatto nel piano) + 131 review stessa-regione.

Esito esecuzione: **1.198/1.198 cluster executed, 0 partial, 0 skipped, 0 already_done; 1.263 loser mergiati; sweep finale: 0 loser con residui.**

## Post-check (GET-only, tutti PASS)

| Tabella | Pre | Post | Delta | Nota |
|---|---:|---:|---:|---|
| dive_sites live (dive_site) | 35.466 | 34.203 | −1.263 | = pre − loser eseguiti |
| wreck_registry live | 13.418 | 13.418 | 0 | intatto |
| sightings | 89.791 | 89.791 | 0 | 229 spostate loser→keeper |
| dive_logs | 30 | 30 | 0 | 2 spostate |
| operator_dive_sites | 5 | 5 | 0 | 0 sui loser |
| species_dive_site_stats | 34.306 | 34.274 | −32 | −183 righe stats loser +151 nuove righe keeper-species vive (ricalcolo live-only mig.135) |
| site_reviews | 0 | 0 | 0 | |
| saved_sites | 1 | 1 | 0 | |
| trip_sites | 16 | 16 | 0 | |
| social_feed_posts | 10 | 10 | 0 | |
| operator_trip_schedule | 0 | 0 | 0 | |
| booking_slots | 5 | 5 | 0 | |
| site_climate | 393.972 | 379.176 | −14.796 | −14.796 collisioni mese fuse (valori keeper conservati, righe loser eliminate); 12 mosse (cluster Kukulkan: keeper senza climate pre, 12 mesi del loser spostati) |
| dive_site_briefings | 2 | 2 | 0 | |

Residui FK sui 1.263 loser mergiati: **0 su tutte e 12 le tabelle FK**. Righe loser: tutte soft-deleted con `merged_into_id`=keeper e tier `global-r3` verificate (1.263/1.263). Membri dei 202 cluster REVIEW saltati (444 righe): tutti ancora live.

Stats (semantica mig.135, solo sightings `deleted_at IS NULL`): per ogni coppia (keeper, specie) toccata — unioni specie da stats loser e da sightings mosse, 183 coppie distinte — ricalcolo dalle sightings live reali post-mossa: 182 ricalcoli manuali (150 insert nuove keeper-species + 32 update), 1 già corretto da trigger, 1 nuova specie inserita da trigger; 0 keeper-stats eliminate per live-zero. Le 183 righe stats loser sono sparite dai loser (182 eliminate nella pulizia esplicita; 1 non presente al momento della pulizia, coerente con la ricomputazione old-key del trigger durante la mossa sightings — l'attribuzione per-riga non è loggata). Totale stats riconciliato in modo indipendente: 34.306 − 183 + 151 = 34.274 = post reale.

Aggiornamenti keeper verificati post-hoc su tutti i cluster aggiornati (494 cluster con almeno un update): foto copiata da loser se keeper senza hero (11 cluster, con hero_image+licence/credit/source/kind da metadata loser), difficulty ereditata (24), depth_min ereditata (62), depth_max ereditata (18), location alla mediana (425). Verifica sightings keeper per tutti i 1.198 cluster = somma conteggi piano dei membri (392 cluster con sightings): 0 mismatch.

## Campioni

- **Monad**: 1 sito live su 4. Keeper `Monad Shoel` (21eaedd6…, Cebu) live; `Monad Shoal` ×2 e `Monad Shoal (Thresher Shark)` soft-deleted con `merged_into_id`=keeper. Ricerca live per nome "Monad": solo il keeper. Coordinate keeper invariate (distanza keeper→mediana 329,4 m ≤2 km; mediana 11,311149 / 124,190220, finale = keeper 11,308907 / 124,188246). Sightings keeper post = 3 (2 propri + 1 Thresher).
- **Kimud/Kemud**: non fuso (regioni diverse). `Kimud Shoal` (Cebu, scuba_guide), `Kimud Shoal` (Cebu, scubaspot), `Kemud Shoal` (Malapascua): tutte live, sightings 0 ciascuna, intatte.
- **John D. MacArthur**: intatto. Keeper 682ddfae… live; il loser storico 239f2276… resta soft-deleted `merged_into` keeper con tier `A` (2026-12-12T11:52:17Z), non ritoccato.
- **Cluster >2 km con keeper corretto alla mediana** (esempio verificato): `Blade` (fe8dd36b…), da (−5,7; 123,9) a mediana (−5,7635; 123,778496), distanza keeper→mediana 15.184,6 m; location live post decodificata = mediana. Totale move a mediana: 425 cluster (302 mergeable + 123 review stessa-regione; per fascia: 2–5 km 95, 5–25 km 330). Tutti i 425 verificati contro il backup (0 mismatch).

## Conflitti registrati (non risolti in silenzio)

- Difficulty: 135 cluster eseguiti con `difficulty_any_difference` tra membri (121 mergeable + 14 review); 7 cluster con conflitto >1 livello (tutti mergeable). Eredità difficulty applicata solo se keeper `beginner` e nessun conflitto >1 livello, dal loser con maggiore peso FK: 24 casi; 0 casi in cui un conflitto >1 livello ha bloccato un'eredità candidata e 0 casi con valori loser multipli tra i candidati all'eredità.
- Depth: 163 cluster con range `depth_max` >10 m (152 mergeable + 11 review). Eredità depth solo da keeper di default: depth_min 0/null (62 casi) e depth_max placeholder 0/30 (18 casi); profondità concrete del keeper mai sovrascritte.
- Foto: 11 cluster con copia hero da loser.
- Climate: 14.796 righe loser fuse su collisione mese (valori keeper conservati); 12 righe mosse senza collisione.
- Stats: collisioni specie gestite per ricalcolo live-only (vedi sopra), mai somma cieca.

## Rollback

Fonte: `%TEMP%\app-audit-r3\dedupe-global-executed.json` (scritto prima di qualsiasi scrittura; contiene `clusters_selected` con `coord_final_r3` incluse keeper_lat/lng pre e finali, `site_rows_snapshot` per tutte le righe selezionate + tutti i candidati, `loser_fk_rows` righe FK loser pre-mossa per tutte le tabelle — incluse le 14.808 righe climate loser, quindi anche le 14.796 fuse eliminate — `keeper_pk_rows`, `keeper_stats_rows`).

Passi manuali (non eseguiti):

1. Per ogni loser (da `clusters_selected[].losers`): ripristina la riga sito da `site_rows_snapshot` — azzera `deleted_at`/`delete_reason`, rimuovi `merged_into_id`/`merged_at`/`merged_tier`/`merge_tier` dal metadata (ripristina il metadata snapshot completo).
2. Riporta indietro le FK per id riga da `loser_fk_rows`: PATCH `dive_site_id` keeper→loser per sightings (229), dive_logs (2), climate mosse (12); re-inserisci le righe climate fuse eliminate (14.796) dai snapshot loser; per stats: elimina le 151 righe keeper-species nuove (coppie toccate assenti in `keeper_stats_rows`), ripristina le righe stats keeper da snapshot e re-inserisci le 183 righe stats loser, poi ricalcola le stats live-only (semantica `refresh_species_dive_site_stats`, mig.135) a FK ripristinate.
3. Ripristina i campi keeper aggiornati dai valori snapshot: metadata hero, `difficulty`, `depth_min`, `depth_max`, `location` = `POINT(lng lat)` con le coordinate pre in `coord_final_r3.keeper_lat/keeper_lng` (il formato `POINT(lng lat)` è verificato via PostgREST).
4. Riverifica: live = 35.466, totali FK = tabella pre-check sopra, residui FK sui keeper-ex-loser coerenti con gli snapshot, campioni Monad (4 live) e Kimud invariato.

## File prodotti

- Backup eseguibile: `%TEMP%\app-audit-r3\dedupe-global-executed.json`
- Log esecuzione: `%TEMP%\app-audit-r3\dedupe-global-execute-log.jsonl`, summary `dedupe-global-execute-summary.json`
- Post-check: `%TEMP%\app-audit-r3\dedupe-global-postcheck.json`, log `dedupe-global-postcheck.log`
- Questo report: `REDESIGN/dedupe-global-report.md` (nessun altro file repo toccato da questa esecuzione; nessun commit)
