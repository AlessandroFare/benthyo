# Dedupe dive_sites Tier A+B — report di esecuzione

Eseguito il merge dei duplicati Tier A+B dal piano `%TEMP%\app-audit-r3\dedupe-plan.json`
(generato 2026-12-12T11:41:02Z, dry-run GET-only) via PostgREST REST (PATCH/DELETE
se-quenziali con verifica per riga/cluster, nessuna RPC nuova, nessuna RPC esistente
usata). Nessun commit; script e log solo in `%TEMP%`. Tier C non toccato.
`wreck_registry` non toccato (non è una tabella REST: righe `site_status='wreck_registry'`
in `dive_sites`, conteggio verificato invariato).

## Pre-check (numeri reali vs piano, soglia di stop 2%)

Query base: `GET /rest/v1/dive_sites?site_status=eq.dive_site&deleted_at=is.null`
con `Prefer: count=exact`, conteggi FK `…?dive_site_id=not.is.null`, e righe FK per i
1.122 loser (`dive_site_id=in.(…)` a chunk da 200) per **tutte** le tabelle con colonna
`dive_site_id` trovate via OpenAPI (`/rest/v1/` definitions): sightings, dive_logs,
operator_dive_sites, species_dive_site_stats, site_reviews, saved_sites, trip_sites,
social_feed_posts, operator_trip_schedule, booking_slots, site_climate,
dive_site_briefings (+ controllo `site_submissions.created_site_id` e
`user_life_list.site_ids`).

| Misura | Piano | Live (pre-check) | Divergenza |
|---|---|---|---|
| dive_sites live (`site_status=dive_site`, `deleted_at IS NULL`) | 36.692 | 36.692 | 0% |
| sightings da spostare dai loser (A+B) | 283 | 283 | 0% |
| species_dive_site_stats loser | 138 | 138 | 0% |
| dive_logs / operator_dive_sites / site_reviews / saved_sites loser | 0 | 0 | 0% |
| ID A+B mancanti o già soft-deleted | — | 0 / 2.188 | — |

Tabelle FK extra oltre il piano (scoperte via OpenAPI): `trip_sites` 1 riga loser,
`site_climate` **12.576 righe loser** (995 keeper colpiti; ogni keeper aveva già le righe
di tutti i 12 mesi). Tutte le altre: 0 righe loser.

Backup pre-write salvato **prima di qualsiasi scrittura**:
`%TEMP%\app-audit-r3\dedupe-plan-executed.json` (piano A+B + conteggi pre-check +
snapshot righe dei 2.188 siti A+B + righe FK complete dei loser per tabella +
stats/climate pre-esistenti dei keeper).

## Esecuzione

Ordine: cluster con loser a peso FK 0 prima, poi quelli con FK. Per loser: spostamento
sightings (PATCH bulk `dive_site_id=keeper`, trigger per-riga), tabelle semplici e
tabelle con PK composita (collisione → riga keeper conservata, riga loser rimossa),
`site_climate` per mese, poi stats, poi soft-delete
(`deleted_at=now`, `delete_reason='merged into <keeper_id> (tier X dedupe)'`,
`metadata.merged_into_id/merged_at/merge_tier`; slug invariato). Mai hard-delete dei
siti. Fase finale di sweep sui loser mergiati: **0 residui** (nessuna riga arrivata
in corsa).

- **Cluster eseguiti: 1.066/1.066** (A 468 + B 598), **loser mergiati: 1.122/1.122**,
  saltati/parziali: **0**.
- FK spostate: `sightings` **283** (fonti: gbif 180, obis 64, seamap 30, inat 9;
  nessuna `'user'`), `trip_sites` **1**. Le altre tabelle FK avevano 0 righe loser
  (verificato, nessuna PATCH necessaria).
- `species_dive_site_stats`: il trigger vigente (mig. 135) **salta le sightings con
  `source <> 'user'`**, quindi lo spostamento NON ha aggiornato le stats del keeper.
  Per questo tutte le 138 righe stats loser sono state ricalcolate dalle sightings
  reali del keeper (conteggio, `avg_depth_m`, `last_seen_at`, mesi `best_season`):
  100 specie nuove per il keeper → riga inserita; 38 collisioni → valori ricalcolati
  (= somma effettiva). Le 138 righe stats stale del loser sono state eliminate.
  Casi "orfani" (stats senza sightings): 0.
- `site_climate`: le 12.576 righe loser collidevano per mese con righe keeper già
  presenti in tutti i casi → **fuse-eliminate** (valori keeper conservati), 0 spostate.
- Aggiornamenti keeper (34 cluster): foto `hero_image` copiata in **6** cluster
  (nelle metadata dei loser esisteva solo la chiave `hero_image`: nessuna
  licence/credit/source/kind presente da copiare); `difficulty` `beginner→intermediate`
  in **8** cluster (regola stretta: keeper beginner + valore ereditato dal piano da un
  loser + nessun conflitto >1 livello); `depth_min` ereditato in **20** cluster
  (solo quando keeper null/0); `depth_max` ereditato in **0** (nessun keeper con
  depth_max null/0).

### Conflitti NON risolti per invenzione (deliberati, loggati)

- `difficulty_conflict_gt1level`: 3 cluster (A "John J. Audubon/Audobon",
  A "Porto Mari/Port Marie", B "Greenstone Point/Beach") — difficulty del keeper
  lasciata invariata.
- `depth_conflict_gt10m`: 132 cluster A+B. In 223 cluster un loser aveva `depth_max`
  maggiore del keeper (keeper 30 m: 19; 1–29 m: 204; 0 m: 0): i valori keeper sono
  concreti e vari, quindi **depth_max mai sovrascritto** in assenza di un valore
  keeper mancante/0. I valori alternativi sono derivabili dal backup per un eventuale
  passaggio mirato successivo.

## Post-check globale (tutte PASS)

Query: stessi `count=exact` del pre-check + residui FK bulk sui 1.122 loser +
rivalidazione stats dei 138 pair (keeper, specie) toccati contro ricalcolo
live-only (`deleted_at IS NULL`, semantica di `refresh_species_dive_site_stats`).

| Tabella | Pre | Post | Nota |
|---|---|---|---|
| dive_sites live (`site_status=dive_site`) | 36.692 | **35.570** | −1.122 loser soft-deleted |
| dive_sites live `site_status=wreck_registry` | 13.418 | 13.418 | intatto |
| sightings (`dive_site_id NOT NULL`) | 89.791 | 89.791 | invariato |
| dive_logs | 30 | 30 | invariato |
| operator_dive_sites | 5 | 5 | invariato |
| species_dive_site_stats | 34.348 | 34.310 | −138 loser +100 nuove keeper |
| site_reviews / operator_trip_schedule | 0 | 0 | invariati |
| saved_sites | 1 | 1 | invariato |
| trip_sites | 16 | 16 | invariato |
| social_feed_posts | 10 | 10 | invariato |
| booking_slots | 5 | 5 | invariato |
| site_climate | 407.652 | 395.076 | −12.576 mesi loser fusi |
| dive_site_briefings | 2 | 2 | invariato |

- Residui FK sui loser: **0 in tutte le 12 tabelle**.
- Loser: 1.122/1.122 soft-deleted con `merged_into_id`/`merge_tier` corretti via GET.
- Tier C: 5.466/5.466 ID ancora live → intatto.
- Stats: 138/138 pair keeper×specie **uguali al ricalcolo live-only**.
- Campioni a mano (sightings keeper = somma piano keeper+loser):
  John D. MacArthur Beach State Park **1.133** (1.131+2),
  Mala Wharf **1.025**, Phil Foster Park Snorkel Reef **251**.
- Aggiornamenti keeper (foto/difficulty/depth_min): 34/34 verificati via GET.

Nota: a differenza della legacy `merge_dive_sites` (mig. 089, **non usata**), qui lo
slug del loser resta invariato e non viene impostato `merged_from`/ricalcolato
`verified` sul keeper, come da procedura approvata.

## Rollback (dai backup JSON, nessun hard-delete da ripristinare)

File: `%TEMP%\app-audit-r3\dedupe-plan-executed.json` (snapshot pre-merge completo),
log cluster `%TEMP%\app-audit-r3\dedupe-execute-log.jsonl`, script
`%TEMP%\dedupe-precheck.mjs`, `dedupe-execute.mjs`, `dedupe-postcheck.mjs`.

1. **Siti**: per ogni loser (`metadata.merged_into_id` presente) PATCH
   `dive_sites?id=eq.<loser>` con `deleted_at=null`, `delete_reason=null` e
   `metadata` = oggetto esatto in `site_rows_snapshot` del backup.
2. **FK**: PATCH `sightings`/`trip_sites` per gli ID in `loser_fk_rows` riportando
   `dive_site_id` al loser originario di ciascuna riga.
3. **Stats**: per i pair toccati, DELETE delle righe keeper/loser poi re-POST verbatim
   delle righe pre-merge da `keeper_stats_rows` + `loser_fk_rows.species_dive_site_stats`.
4. **Climate**: re-POST verbatim delle 12.576 righe loser da `loser_fk_rows.site_climate`
   (le righe keeper non sono mai state toccate).
5. **Keeper update**: ripristinare `difficulty`/`depth_min`/`metadata` dei 34 keeper
   dalla snapshot (intenti nel log `keeper_update`).
6. Riverificare live count atteso 36.692 e totali FK della tabella sopra.
