# Dedupe r4 — cluster REVIEW vicini ∪ regioni diverse (tier `r4-near-region`)

Data esecuzione: 2026-12-12. Nessun commit; branch invariato (`redesign-airbnb`). Solo soft-delete dei loser (`deleted_at`, `metadata.merged_into_id`, `merged_at`, `merge_tier`/`merged_tier="r4-near-region"`), mai hard-delete. `wreck_registry` intatto. Tier C dei round precedenti intatto. Monad (già 4-in-1) non toccato (verificato intatto in postcheck).

Sorgenti: i 202 cluster REVIEW saltati nel round globale r3 per regione diversa (`REDESIGN/dedupe-global-report.md`: 1.198 cluster eseguiti, 202 REVIEW saltati, 444 righe, live post-r3 34.203). Piano: `%TEMP%\app-audit-r3\dedupe-global-plan.json`; backup r3: `dedupe-global-executed.json`. Backup r4 scritto **prima** di qualsiasi scrittura: `%TEMP%\app-audit-r3\dedupe-r4-executed.json` (3,00 MB; cluster selezionati con `coord_final_r4`, snapshot righe sito dei 444 candidati, righe FK loser pre-mossa, chiavi PK keeper, stats keeper). Script: `dedupe-r4-explore.mjs`, `dedupe-r4-precheck.mjs`, `dedupe-r4-execute.mjs`, `dedupe-r4-postcheck.mjs` (stessa cartella). Log: `dedupe-r4-execute-log-run1.jsonl` + summary run1, `dedupe-r4-execute-log.jsonl` + summary retry, `dedupe-r4-postcheck.json`/`.log`.

## Regola applicata (chiarimento utente)

«Se sono comunque vicini sono da fondere; se sono lontani e di regioni diverse allora no.» Operativizzazione uno-per-uno sui 202 cluster saltati (coordinate fresche ricalcolate via GET):

- **Fusione** se diametro cluster ≤25 km **e** (stesso `country_code` **oppure** paesi diversi ma diametro ≤10 km, stessa area di confine) **e** nessuna delle cause di dubbio sotto.
- **Saltato — paesi diversi e distanza >10 km** (7 cluster): non fusi, restano live.
- **Saltato — dubbio omonimi/nomi distinti** (20 cluster): nomi-cerniera lessicalmente diversi non riconducibili a typo/prefisso/plurale (es. Sandy/Sunny Cove, Channel/Chimney Rock); nomi generici omonimi plausibilmente distinti a >10 km (es. Coral Garden, Aquarium, Blue Lagoon); cluster 92 con flag piano `other_same_norm_sites_within25km` (altri siti omonimi entro 25 km fuori cluster). Dubbio → NON fondere, loggato in REVIEW-RESTANTI sotto.
- **Coordinate keeper**: mediana lat/lng coordinata-per-coordinata del cluster se distanza keeper→mediana >2.000 m (regola identica a r3); altrimenti coordinate keeper.
- **Kimud** (cluster 152, PH, Cebu/Malapascua, diametro 21.259 m): tutti i membri a FK 0 (solo climate 12 ciascuno); keeper scelto nella riga con coordinate precise non tonde (`Kemud Shoal`, dive_map_vision, 11,350965/124,100621), rinominata **"Kimud Shoal"**, coordinate alla mediana del cluster (11,350965/124,16; distanza keeper→mediana 6.473,5 m). Gli altri due (`Kimud Shoal` scuba_guide 11,36/124,16 tonde; `Kimud Shoal` scubaspot 11,1946/124,2128) sono loser soft-deleted.

## Pre-check (GET-only, prima di qualsiasi scrittura)

Live misurato = atteso post-r3, divergenza 0:

| Misura | Pre r4 (live) |
|---|---:|
| dive_sites live `site_status=dive_site, deleted_at IS NULL` | 34.203 |
| dive_sites live `wreck_registry` | 13.418 |
| sightings (`dive_site_id NOT NULL`) | 89.791 |
| dive_logs | 30 |
| operator_dive_sites | 5 |
| species_dive_site_stats | 34.274 |
| site_reviews | 0 |
| saved_sites | 1 |
| trip_sites | 16 |
| social_feed_posts | 10 |
| operator_trip_schedule | 0 |
| booking_slots | 5 |
| site_climate | 379.176 |
| dive_site_briefings | 2 |

Snapshot loser della selezione r4: sightings 52, species_dive_site_stats 40, site_climate 2.484; tutte le altre tabelle FK 0. Tutti i 202 cluster saltati (444 righe) risultano live `dive_site` al precheck; diametro fresco 5–25 km per tutti (5–10 km: 103; 10–25 km: 99; >25 km: 0); stesso paese 189, paesi diversi 13.

## Selezione

| Categoria | Cluster | Righe | Loser |
|---|---:|---:|---:|
| Fusi r4 (`r4-near-region`) | 175 | 384 | 209 |
| Saltati REVIEW-RESTANTI (restano live) | 27 | 60 | — |
| Totale ex-saltati r3 | 202 | 444 | — |

Fusi per fascia diametro: 5–10 km: 99; 10–25 km: 76. Di questi, paesi diversi con diametro ≤10 km: 6 cluster (36 FR/MF 5,4 km, 55 DK/DE 6,7 km, 91 FR/PF 9,0 km, 106 IL/JO 10,0 km, 170 IL/EG 5,0 km, 216 FR/MQ 8,5 km).

### REVIEW-RESTANTI (27 cluster saltati, con motivo)

| Idx | Diametro | Paesi | Regioni | Nomi | Motivo |
|---:|---:|---|---|---|---|
| 0 | 20,1 km | ZA | Cape Peninsula and False Bay / Western Cape | Sandy Cove + Sunny Cove | `doubt_different_lexical_core_names` |
| 4 | 13,1 km | NI | Nicaragua / Atlántico Sur | Long Rock + Long Reef | `doubt_different_lexical_core_names` |
| 8 | 10,6 km | US/BR | United States / Pernambuco | Minuano | `country_different_diameter_gt10km` |
| 10 | 15,2 km | MG | Madagascar / Diana | Shark Point Madagascar + Shark Point | `doubt_generic_homonym_name_gt10km` |
| 31 | 10,7 km | SC | Seychelles / Grand'Anse Praslin / La Digue and Inner Islands | Shark rock + Shark Rock | `doubt_generic_homonym_name_gt10km` |
| 92 | 9,1 km | MV | Kaafu / Malé | Coral Garden | `doubt_other_same_norm_within25km_generic_coral_garden` |
| 113 | 10,6 km | CH | Zug / Lucerne | Lido | `doubt_generic_homonym_name_gt10km` |
| 116 | 11,0 km | PH | Batangas / Mindoro Oriental | Hot Spring | `doubt_generic_homonym_name_gt10km` |
| 125 | 12,3 km | MU | Rivière du Rempart / Pamplemousses | Coral Garden | `doubt_generic_homonym_name_gt10km` |
| 131 | 17,6 km | BR/US | Pernambuco / United States | Vapor Bahia | `country_different_diameter_gt10km` |
| 140 | 15,5 km | MG | Madagascar / Diana | Abyss | `doubt_generic_homonym_name_gt10km` |
| 142 | 16,0 km | MU | Mauritius / Rivière Noire | Aquarium | `doubt_generic_homonym_name_gt10km` |
| 148 | 18,0 km | IT/FR | Olbia-Tempio / Corse-du-Sud | Mérouville | `country_different_diameter_gt10km` |
| 156 | 20,2 km | HR | Šibensko-Kninska / Splitsko-Dalmatinska | Blue Lagoon | `doubt_generic_homonym_name_gt10km` |
| 157 | 20,4 km | PH | Batangas / Mindoro Oriental | Secret Bay | `doubt_generic_homonym_name_gt10km` |
| 161 | 21,5 km | DE/CH | Baden-Württemberg / Thurgau | Hafen | `country_different_diameter_gt10km` |
| 167 | 24,9 km | SX/AI | Sint Maarten / The Valley | Little Bay | `country_different_diameter_gt10km` |
| 192 | 6,7 km | US | United States / Hawaii | Cathedral II + Cathedrals | `doubt_different_lexical_core_names` |
| 200 | 7,2 km | ID | Indonesia / Bali | Bunutan + Bulakan | `doubt_different_lexical_core_names` |
| 212 | 8,1 km | SE | nordic / Stockholm | Björkviks brygga + Breviks brygga | `doubt_different_lexical_core_names` |
| 253 | 15,5 km | BM | Saint George's / Sandys | Madiana + Montana | `doubt_different_lexical_core_names` |
| 262 | 17,5 km | SC | Seychelles / La Digue and Inner Islands | Channel Rock + Chimney Rock | `doubt_different_lexical_core_names` |
| 271 | 20,4 km | DO | La Romana / La Altagracia | Aquarium + Acuario | `doubt_generic_homonym_name_gt10km` |
| 274 | 21,2 km | EG/SD | Red Sea / Red Sea State | SS Levanzo + Levanzo | `country_different_diameter_gt10km` |
| 278 | 22,1 km | ID | Indonesia / Nusa Tenggara Timur | Waecicu + Wainilu | `doubt_different_lexical_core_names` |
| 325 | 15,0 km | CA/US | Prince Edward County / New York | Olive Branch (Wrack) + Olive Branch | `country_different_diameter_gt10km` |
| 327 | 16,4 km | TZ | Tanzania / Kaskazini-Unguja | Coral Garden Reef + Coral Garden | `doubt_generic_homonym_name_gt10km` |

Sintesi motivi: paesi diversi >10 km: 7 cluster (8, 131, 148, 161, 167, 274, 325; 16 righe); nomi-cerniera diversi: 8 cluster (0, 4, 192, 200, 212, 253, 262, 278; 18 righe); generici omonimi >10 km: 11 cluster (10, 31, 113, 116, 125, 140, 142, 156, 157, 271, 327; 24 righe); flag `other_same_norm_within25km`: 1 cluster (92; 2 righe). Totale saltati: 27 cluster, 60 righe (tutte ancora live in postcheck).

## Esecuzione

Run 1: **173/175 cluster eseguiti, 2 skipped** (`keeper_update_failed` 400/23514 check constraint): cluster 103 *Lost Blue Hole* (BS; eredità `depth_min` 12 dal loser > `depth_max` keeper 10) e cluster 217 *Gota Abu Galaua* (EG; `depth_min` 9 > `depth_max` keeper 8) — in entrambi il PATCH keeper combinato (eredità depth + location alla mediana) violava il vincolo `depth_min ≤ depth_max`, nessun loser toccato. Retry con guardia anti-violazione (eredità `depth_min` omessa quando > `depth_max` effettivo del keeper, conflitto depth loggato; resto invariato): **2/2 eseguiti** (location alla mediana applicata in entrambi). Esito finale: **175/175 cluster eseguiti, 0 partial, 0 skipped residui; 209 loser mergiati** (207 run1 + 2 retry); sweep finale su tutti i 209 loser: 0 residui FK.

FK mosse/fuse (run1+retry): sightings 52 spostate loser→keeper; site_climate 12 mosse senza collisione (cluster 326 *Camping-Brücke/Brücke-Camping*: keeper senza climate pre) e 2.472 fuse su collisione mese (valori keeper conservati, righe loser eliminate; 12+2.472=2.484 snapshot loser). Stats (semantica mig.135, live-only): 40 righe stats loser eliminate, 40 ricalcoli manuali nei contatori execute (33 insert nuove keeper-species + 7 update; i contatori execute contano per-loser, il postcheck indipendente conta 39 coppie keeper-specie distinte toccate, tutte verificate, di cui 33 keeper-species nuove live).

Aggiornamenti keeper: foto copiata da loser se keeper senza hero (6), difficulty ereditata (8), depth_min ereditata (10; +2 cluster in cui l'eredità è stata omessa per vincolo, sopra), depth_max ereditata (5), location alla mediana (160 cluster; pari ai 160 decisi in precheck), rename Kimud (1).

Conflitti registrati (non risolti in silenzio): 63 cluster fusi con range `depth_max` >10 m tra membri; 28 con differenza difficulty qualsiasi, 1 con conflitto difficulty >1 livello (nessuna eredità difficulty in conflitto: eredità applicata solo da keeper `beginner` senza conflitto >1 livello, come da procedura r3). Gli skip per vincolo depth dei cluster 103/217 sono loggati in `dedupe-r4-execute-log.jsonl` (campo `depth_min_inherit_skipped_constraint` nel retry) e nel log run1 (motivo `keeper_update_failed 400 23514`).

## Post-check (GET-only, tutti PASS — 27/27 check, `dedupe-r4-postcheck.json`)

| Tabella | Pre | Post | Delta | Nota |
|---|---:|---:|---:|---|
| dive_sites live (dive_site) | 34.203 | 33.994 | −209 | = pre − loser fusi |
| wreck_registry live | 13.418 | 13.418 | 0 | intatto |
| sightings | 89.791 | 89.791 | 0 | 52 spostate loser→keeper |
| dive_logs | 30 | 30 | 0 | 0 sui loser |
| operator_dive_sites | 5 | 5 | 0 | |
| species_dive_site_stats | 34.274 | 34.267 | −7 | −40 righe stats loser +33 nuove righe keeper-species vive (ricalcolo live-only mig.135) |
| site_reviews | 0 | 0 | 0 | |
| saved_sites | 1 | 1 | 0 | |
| trip_sites | 16 | 16 | 0 | |
| social_feed_posts | 10 | 10 | 0 | |
| operator_trip_schedule | 0 | 0 | 0 | |
| booking_slots | 5 | 5 | 0 | |
| site_climate | 379.176 | 376.704 | −2.472 | −2.472 collisioni mese fuse (valori keeper conservati); 12 mosse (cluster 326). Riconciliato: 379.176 − 2.472 = 376.704 = totale post misurato |
| dive_site_briefings | 2 | 2 | 0 | |

Residui FK sui 209 loser fusi: **0 su tutte e 12 le tabelle FK**. Righe loser: tutte soft-deleted con `merged_into_id`=keeper e tier `r4-near-region` (209/209). Membri dei 27 cluster REVIEW-RESTANTI (60 righe): tutti ancora live. Keeper sightings post = somma membri per tutti i 175 cluster (70 cluster con sightings): 0 mismatch. Aggiornamenti keeper verificati post-hoc su 166 cluster con update: 0 mismatch (foto/difficulty/depth/location; location alla mediana verificata su 160 cluster contro backup).

## Campioni

- **Kimud Shoal**: 1 sito live su 3. Keeper `9e718873…` (ex "Kemud Shoal", dive_map_vision, Malapascua) rinominato **"Kimud Shoal"**, coordinate mediane (11,350965/124,16) verificate via GET (location decodificata = mediana del backup). Loser `6419f350…` (Kimud Shoal scuba_guide, Cebu) e `844e640a…` (Kimud Shoal scubaspot, Cebu) soft-deleted con `merged_into_id`=keeper, tier `r4-near-region`. Sightings 0 su tutti e 3. Ricerca live per nome `*Kimud*`: solo il keeper.
- **Cluster >10 km fuso**: cluster 7 *Hin Muang* (TH, diametro 24.817 m): 1 live (keeper), 2 loser mergiati.
- **Cluster saltato paesi diversi ancora live**: cluster 8 *Minuano* (US/BR, 10.618 m): 3/3 righe live — la regola paesi-diversi->10km è stata rispettata.
- **Cluster saltato per dubbio ancora live**: cluster 92 *Coral Garden* (MV/Kaafu vs Malé, 9.133 m, flag `other_same_norm_sites_within25km`): 2/2 righe live.
- **Monad**: intatto — 1 live su 4 (`Monad Shoel`), Thresher Shark ancora mergiato nel keeper con tier r3 (non ritoccato).
- **John D. MacArthur**: intatto — keeper live, loser storico soft-deleted tier `A` invariato.

## Rollback

Fonte: `%TEMP%\app-audit-r3\dedupe-r4-executed.json` (scritto prima di qualsiasi scrittura; contiene `clusters_selected` con `coord_final_r4` incluse keeper_lat/lng pre e finali e, per Kimud, keeper/loser ids, `site_rows_snapshot` per le 384 righe selezionate + `all_candidate_site_rows_snapshot` per tutte le 444 righe candidate, `loser_fk_rows` righe FK loser pre-mossa per tutte le tabelle — incluse le 2.484 righe climate loser, quindi anche le 2.472 fuse eliminate — `keeper_pk_rows`, `keeper_stats_rows`).

Passi manuali (non eseguiti):

1. Per ogni loser (da `clusters_selected[].losers`): ripristina la riga sito da `site_rows_snapshot` — azzera `deleted_at`/`delete_reason`, rimuovi `merged_into_id`/`merged_at`/`merged_tier`/`merge_tier` dal metadata (ripristina il metadata snapshot completo).
2. Riporta indietro le FK per id riga da `loser_fk_rows`: PATCH `dive_site_id` keeper→loser per sightings (52) e climate mosse (12, cluster 326); re-inserisci le righe climate fuse eliminate (2.472) dagli snapshot loser; per stats: elimina le 33 righe keeper-species nuove (coppie toccate assenti in `keeper_stats_rows`), ripristina le righe stats keeper da snapshot e re-inserisci le 40 righe stats loser, poi ricalcola le stats live-only (semantica `refresh_species_dive_site_stats`, mig.135) a FK ripristinate.
3. Ripristina i campi keeper aggiornati dai valori snapshot: metadata hero, `difficulty`, `depth_min`, `depth_max`, `location` = `POINT(lng lat)` con le coordinate pre in `coord_final_r4.keeper_lat/keeper_lng` (formato verificato via PostgREST); per Kimud ripristina anche `name` = "Kemud Shoal" (snapshot) sul keeper `9e718873…`.
4. Riverifica: live = 34.203, totali FK = tabella pre-check sopra, residui FK sui keeper-ex-loser coerenti con gli snapshot, campioni Kimud (3 live) e Monad invariato.

## File prodotti

- Backup eseguibile: `%TEMP%\app-audit-r3\dedupe-r4-executed.json`
- Log esecuzione: `%TEMP%\app-audit-r3\dedupe-r4-execute-log-run1.jsonl` + `dedupe-r4-execute-summary-run1.json`; retry `dedupe-r4-execute-log.jsonl` + `dedupe-r4-execute-summary.json`
- Post-check: `%TEMP%\app-audit-r3\dedupe-r4-postcheck.json`, log `dedupe-r4-postcheck.log`
- Esplorazione/precheck r4: `dedupe-r4-candidates-fresh.json`, `dedupe-r4-explore.log`, `dedupe-r4-precheck.log`
- Questo report: `REDESIGN/dedupe-r4-report.md` (nessun altro file repo toccato da questa esecuzione; nessun commit)
