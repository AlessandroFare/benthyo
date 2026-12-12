# Dedupe dive_sites round 2 (varianti di nome, ≤300 m) — report di esecuzione

Eseguito il merge dei duplicati residui round-2 dal piano
`%TEMP%\app-audit-r3\dedupe-plan-r2.json` (dry-run GET-only) via PostgREST
(PATCH/DELETE sequenziali con verifica per riga/cluster, come round 1).
Nessun commit; script e log solo in `%TEMP%`. Mai hard-delete dei siti:
loser soft-deleted con `metadata.merged_into_id`, `merged_at`,
`merged_tier="r2-name-variant"` (anche chiave legacy `merge_tier`).

## Pre-check (numeri reali, soglia di stop)

Live verificato all'inizio: **35.570** siti `site_status=dive_site`,
`deleted_at IS NULL` — identico al valore dichiarato (35.570), divergenza 0.
Punti RPC `dive_site_map_points_all`: 35.568 (2 siti live senza coordinate,
fuori universo). Backup eseguibile salvato **prima di qualsiasi scrittura**:
`%TEMP%\app-audit-r3\dedupe-plan-r2-executed.json` (piano + conteggi
pre-check + snapshot completo `select=*` dei 207 siti dei cluster + righe FK
complete dei loser per tutte le 12 tabelle con `dive_site_id` verificate via
OpenAPI: sightings, dive_logs, operator_dive_sites, species_dive_site_stats,
site_reviews, saved_sites, trip_sites, social_feed_posts,
operator_trip_schedule, booking_slots, site_climate, dive_site_briefings;
controlli extra `site_submissions.created_site_id` = 0 e
`user_life_list.site_ids` contenenti loser = 0).

| Misura | Piano (dry) | Live (pre-check) | Divergenza |
|---|---|---|---|
| dive_sites live | 35.570 | 35.570 | 0% |
| sightings loser | 26 | 26 | 0% |
| species_dive_site_stats loser | 21 | 21 | 0% |
| site_climate loser | 1.104 | 1.104 | 0% |
| altre 8 tabelle FK loser | 0 | 0 | 0% |
| ID cluster mancanti/già soft-deleted | — | 0 / 207 | — |

## Criterio applicato (dry-run)

Coppie ≤300 m (haversine su coordinate RPC): **13.693** coppie valutate.
Ammesse se (a) nome normalizzato identico, (b) Levenshtein ≤3 sul nome
normalizzato, oppure (c) Jaccard ≥0.6 sui token ≥3 caratteri con almeno un
token condiviso ≥6 caratteri non-generico; (d) varianti traslitterate/typo
coperte da (b). **Nessun cluster finale è di tipo (a)**: gli omonimi esatti
≤500 m erano già stati mergiati in round 1. Conteggi per tipo nelle coppie
finali: (b) 50, (c) 81 (tipi non esclusivi).

Esclusioni applicate prima dell'ammissione (Tier C, mai mergiate):
suffisso numerato diverso (1.741 coppie; eccezione ≤50 m con nome identico
depurato dai numeri: 13 cluster eseguiti, vedi sotto), token direzionali
diversi (1.095), token distintivi diversi non-typo e non-prefisso (10.033),
segmento-zona uguale ma sotto-parte diversa dopo il dash (310), nome
normalizzato vuoto/corto per scritti non-latini (84; senza guardia,
Levenshtein su stringa vuota avrebbe creato cluster falsi es. nomi arabi/
russi a 12–400 m — scartato in dry-run v1, piano salvato come
`dedupe-plan-r2-v1transitive.json`/`-v2.json` per audit), nessuna delle
(a)(b)(c) (319).

**Clustering non-transitivo** (come richiesto, a differenza della semplice
union-find transitiva): clique-cover greedy per distanza crescente — un
sito entra in un cluster solo se direttamente ammesso verso *tutti* i
membri; i cluster non si fondono mai tra loro. Guardia hub-zona: nodo con
≥3 vicini ammessi non-clique (genitore generico che concatena sotto-parti
reali) → coppie escluse. Hub trovati: **`Whittle Rock`** e **`Inside Blue 3`**
(6 coppie escluse; verificati ancora live al post-check). Nessun cluster
>12 righe (max finale 3: Plattform 2m/6m/9m, eccezione numerata ≤50 m);
nessun membro escluso oltre agli hub. Risultato: **103 cluster, 207 righe,
104 loser** (102 coppie + 1 terna), diametro max 299 m.

Keeper per cluster con lo stesso score di round 1: peso FK
(sightings×3 + dive_logs×3 + operator×2 + stats×1) > verified >
hero(+licenza) > completezza > fonte > precisione coordinate > created_at.

### Esempi utente Monad/Kimud: NON mergiati (fuori criterio, prova da GET)

Verificati prima e dopo via RPC/GET. Le distanze reali tra le righe
omonime sono **oltre i 300 m**, quindi il criterio round-2 non le ammette:

| Coppia | Distanza | Esito |
|---|---|---|
| Monad Shoal × Monad Shoal (le due omonime) | 634,3 m | fuori ≤300 m |
| Monad Shoel ↔ Monad Shoal (entrambe) | 864,6 / 1.153,2 m | fuori ≤300 m |
| Monad Shoal (Thresher Shark) ↔ Monad Shoal | 1.112–1.351 m | fuori; anche nessuna (a)(b)(c) |
| Monad Shoal (Thresher Shark) ↔ Monad Shoel | 249,6 m | **esclusa**: token distintivi extra (thresher/shark) non condivisi, nome non prefisso |
| Kimud Shoal × Kimud Shoal | 19.271,8 m | fuori ≤300 m (una delle due è coordinate `destination_approx`-style da scuba_guide) |

Post-check: tutte e 6 le righe ancora live, sightings invariati
(Monad Shoal 0+0, Thresher Shark 1, Monad Shoel 2, Kimud Shoal 0+0).
Merge manuali oltre i 300 m richiederebbero un criterio diverso
(derivazione esplicita): non eseguiti.

## Esecuzione

- **Cluster eseguiti: 103/103, loser mergiati: 104/104, saltati/parziali: 0.**
  Sweep finale sui loser mergiati: **0 residui** in tutte le tabelle.
- FK spostate: `sightings` **26** (fonti gbif 17, obis 5, seamap 3, inat 1;
  nessuna `'user'`). Tutte le altre tabelle FK semplici/PK: 0 righe loser.
- `species_dive_site_stats`: il trigger mig.135 salta le fonti non-`user`,
  quindi le 21 righe stats loser sono state ricalcolate dalle sightings
  reali del keeper (metodo round 1): 17 specie nuove per il keeper (riga
  inserita), 4 collisioni (valori = somma effettiva); le 21 righe stale del
  loser eliminate. Orfani (stats senza sightings): 0.
- `site_climate`: 1.104 righe loser, tutte in collisione per mese con righe
  keeper già presenti (92 keeper × 12 mesi) → fuse-eliminate, 0 spostate.
- Aggiornamenti keeper (8 cluster):
  - foto `hero_image` copiata in **2** cluster (Gili Tepekong, Paradise Reef;
    nelle metadata loser esisteva solo `hero_image`, nessuna chiave
    licenza/credit/source/kind da copiare);
  - `difficulty` ereditata in **2** (Pedernales beginner→intermediate,
    Kahekili Beach Park beginner→intermediate; regola: keeper default +
    valore dal loser a maggior peso FK + nessun conflitto >1 livello);
  - `depth_min` ereditato in **1** (SS Antilla 0→12);
  - `depth_max` ereditato in **3** solo da keeper con valore placeholder
    0/null/30 (Cyclops Cave 30→40, SS President Coolidge 30→33,
    Erg Somaya Drift 30→47). Valori keeper concreti (1–29, 31+) mai
    sovrascritti.
- 13 cluster rientrano nell'eccezione numerata ≤50 m (nome identico depurato
  dai numeri): Lopper/Lopper 1, Plattform 3m/6m e 2m/6m/9m, Inside Blue 2/1,
  USS LSM-56/46, Fami Tug #2/#1, Arbolitos 2, Noah's Ark Boiler 3a/3b,
  Nitrox Garden 2, instap 2/1, Wayaka (5)/2, 5m/3m platform,
  Playa Funchi (3). Resta una nota di rischio: alcuni sono unità numerate
  fisiche (es. piattaforme a profondità diverse); il merge segue la
  specifica ≤50 m e da specifica, ma è reversibile dal backup.

### Conflitti aperti (loggati, non risolti in silenzio)

- `difficulty_conflict_gt1level`: **0** cluster.
- `depth_conflict_gt10m`: **7** cluster. Valore keeper concreto conservato
  in 6 (conflitto aperto): The Channel - Grenada 19 vs 30, MT Hephaestus
  46 vs 30, Mangrove Point Lembongan 18 vs 30, Gota Abu Ramada - Aquarium
  5 vs 30, Kahekili Beach Park 12 vs 30, Paradise Reef 30 vs 14 (nessun
  loser più profondo). Erg Somaya Drift 30 vs 47 risolto dalla regola
  placeholder (keeper 30 → 47 ereditato): da rivedere se il 30 era reale.

## Post-check globale (tutte PASS)

Stessi `count=exact` del pre-check + residui FK sui 104 loser +
rivalidazione stats dei 21 pair toccati vs ricalcolo live-only
(`deleted_at IS NULL`, semantica mig.135) + sightings keeper = somma piano
per tutti i 103 cluster + siti Monad/Kimud e split-excluded rivalidati.

| Tabella | Pre | Post | Nota |
|---|---|---|---|
| dive_sites live (`site_status=dive_site`) | 35.570 | **35.466** | −104 loser soft-deleted |
| dive_sites live `wreck_registry` | 13.418 | 13.418 | intatto |
| sightings (`dive_site_id NOT NULL`) | 89.791 | 89.791 | invariato |
| dive_logs / operator_dive_sites | 30 / 5 | 30 / 5 | invariati |
| species_dive_site_stats | 34.310 | 34.306 | −21 loser +17 nuove keeper |
| site_reviews / operator_trip_schedule | 0 / 0 | 0 / 0 | invariati |
| saved_sites / trip_sites / social_feed_posts / booking_slots | 1 / 16 / 10 / 5 | invariati |
| site_climate | 395.076 | 393.972 | −1.104 mesi loser fusi |
| dive_site_briefings | 2 | 2 | invariato |

- Residui FK sui loser: **0 in tutte le 12 tabelle**.
- Loser: 104/104 soft-deleted con `merged_into_id`/`merged_tier="r2-name-variant"`.
- Stats: 21/21 pair keeper×specie uguali al ricalcolo live-only.
- Keeper updates: 8/8 cluster verificati via GET.
- Esempi di somma sightings verificata: Paradise Reef 101 (96+5),
  DS Rabat 17 (11+6), La Puerta del Cielo 14 (10+4), Gili Tepekong 8 (5+3).
- Saltati/esclusi deliberati: coppie per motivo sopra; siti hub/split
  (Whittle Rock, Inside Blue 3/4, Whittle Rock – Wreckless/Whaleback/JJ's/
  Little anchor, Rabenmättli) ancora live e intatti.

## Rollback (dai backup JSON, nessun hard-delete da ripristinare)

File: `%TEMP%\app-audit-r3\dedupe-plan-r2-executed.json` (snapshot
pre-merge completo, scritto prima di qualsiasi scrittura), piano
`dedupe-plan-r2.json`, log `%TEMP%\app-audit-r3\dedupe-r2-execute-log.jsonl`,
script `%TEMP%\dedupe-r2-{dry,precheck,execute,postcheck}.mjs`.

1. **Siti**: per ogni loser (`metadata.merged_into_id` presente) PATCH
   `dive_sites?id=eq.<loser>` con `deleted_at=null`, `delete_reason=null`
   e `metadata` = oggetto esatto in `site_rows_snapshot` del backup.
2. **FK**: PATCH `sightings` per gli ID in `loser_fk_rows.sightings`
   riportando `dive_site_id` al loser originario di ciascuna riga.
3. **Stats**: per i pair toccati, DELETE delle righe keeper/loser poi
   re-POST verbatim delle righe pre-merge da `keeper_stats_rows` +
   `loser_fk_rows.species_dive_site_stats` (21 righe loser).
4. **Climate**: re-POST verbatim delle 1.104 righe loser da
   `loser_fk_rows.site_climate` (le righe keeper non sono mai state toccate).
5. **Keeper update**: ripristinare `difficulty`/`depth_min`/`depth_max`/
   `metadata` degli 8 keeper dalla snapshot `site_rows_snapshot`
   (intenti nel log `keeper_update`).
6. Riverificare live atteso 35.570 e totali FK della tabella sopra.
