# Dedupe globale dive_sites — lista REVIEW per decisione umana (sola lettura, NESSUN merge eseguito)

Fonte: piano dry-run 2026-12-12T18:28:42.745Z in '%TEMP%\app-audit-r3\dedupe-global-plan.json' (10,5 MB, sola lettura in questa passata) + report 'REDESIGN/dedupe-global-plan.md'. Branch: redesign-airbnb (invariata). Questa lista NON autorizza merge: serve alla decisione umana riga per riga.

**Come leggere i punteggi FK.** `fkW` = peso FK del piano (sightings×3 + dive_logs×3 + operator_dive_sites×2 + species_dive_site_stats×1; le altre tabelle FK non pesano). Ordinamento di questa lista: **fkW totale del cluster decrescente** (a parita: sightings totali, poi diametro). Per ogni riga sono mostrati esplicitamente sightings e dive_logs (`s/l`), piu stats e climate. Il **keeper suggerito** e la prima riga della `score_table` del piano (stesso ordine rounds 1–2: fkW > verified > hero > completezza > fonte > precisione coordinate > created_at > id); il **medoide** e la riga con somma distanze minore verso gli altri membri (il piu centrale geograficamente). Se keeper ≠ medoide, mergere senza spostare le coordinate lascerebbe in mappa la coordinata del keeper, non quella centrale.

**Totale REVIEW:** 333 cluster · 725 righe · fkW totale 8169 (sightings 2450, dive_logs 0, stats 819, climate 8544). Dimensioni: x2 276, x3 55, x4 2. Keeper = medoide (campo piano) in 142/333 cluster — sui cluster a 2 righe il medoide e un pari merito, quindi il confronto keeper/medoide ha senso solo sui 57 cluster ≥3 righe: li il keeper coincide col medoide in 21/57; almeno una riga con coordinate tonde a 2 dp in 61 cluster.

## 1. Riepilogo REVIEW per motivo — cluster (333)

Un cluster puo avere piu motivi: i conteggi per motivo si sovrappongono (somma > 333).

| Motivo REVIEW | Cluster | Righe membro | Sightings (righe nei cluster con quel motivo) |
|---|---:|---:|---:|
| diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`) | 333 | 725 | 2450 |
| regioni diverse (stringhe) (`multiple_regions`) | 202 | 444 | 2134 |
| nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`) | 201 | 444 | 795 |
| paesi diversi (`multiple_countries`) | 17 | 37 | 34 |
| altri siti omonimi entro 25 km fuori cluster (`other_same_norm_sites_within25km`) | 2 | 4 | 0 |

Nota: **119 cluster** sono bloccati in REVIEW *solo* dalla stringa regione diversa (nome esatto per tutte le righe, isolati, un solo paese): sono i candidati piu naturali a un'approvazione umana mirata (pattern 'Krabi' vs 'Krabi Province' gia segnalato nel piano). Tutti e 333 hanno diametro >5 km (5,0–24,9 km) senza eccezione nome-esatto.

### 1b. Coppie demoted in REVIEW (3.942 coppie del JSON `review_pairs`, raggruppate per motivo)

Coppie REVIEW totali: **3942** (righe distinte coinvolte: 5275). Sono coppie candidate ≤25 km demoted per sicurezza, mai fuse e mai scartate in silenzio. Per ogni motivo: numero di coppie, righe distinte coinvolte, fascia di distanza (min–max), 2 esempi piu vicini.

| Motivo demotion | Coppie | Righe distinte | Distanza min–max | Esempi (piu vicini) |
|---|---:|---:|---|---|
| sotto-parte distintiva diversa (non-typo) (`safety_distinctive_subpart_different`) | 1429 | 2305 | 0,0 m – 24.993,2 m (fasce: 5km_25km: 678, 2km_5km: 267, 300m_2km: 322, le300m: 162) | “Harvest Capella” ↔ “MFV Harvest Capella” (0,0 m); “Butler Bay Deep Wrecks” ↔ “Butler Bay Shallow Wrecks” (0,0 m) |
| prefisso-descrittore: similarita stretta non raggiunta (`d_prefix_descriptor_only_fails_strict_similarity`) | 972 | 1609 | 0,0 m – 24.670,4 m (fasce: le300m: 249, 300m_2km: 407, 5km_25km: 168, 2km_5km: 148) | “Windmill Offshore Reefs – Three Bears Pinnacle” ↔ “Windmill Offshore Reefs” (0,0 m); “Eidsvag and Owens” ↔ “Eidsvag” (0,0 m) |
| numero diverso (es. Rock 2 vs Rock 3) (`safety_numbered_different`) | 867 | 802 | 0,0 m – 24.980,7 m (fasce: 2km_5km: 96, 300m_2km: 427, le300m: 198, 5km_25km: 146) | “Agincourt Reef No. 4 - The Point” ↔ “Agincourt Reef - The Point” (0,0 m); “Agincourt Reef No. 1 - Trigger Fish City” ↔ “Agincourt Reef - Trigger Fish City” (0,0 m) |
| direzionale diverso (N/S/E/W...) (`safety_directional_different`) | 268 | 432 | 0,0 m – 24.946,7 m (fasce: 300m_2km: 116, le300m: 75, 2km_5km: 39, 5km_25km: 38) | “Castle Rocks – North Castle” ↔ “Castle Rocks” (0,0 m); “Southwood's Corner – Central” ↔ “Southwood's Corner” (10,9 m) |
| lettera singola diversa (es. A-Frame vs D-Frame) (`safety_single_letter_token_different`) | 197 | 323 | 0,6 m – 24.986,8 m (fasce: 5km_25km: 56, 300m_2km: 89, 2km_5km: 42, le300m: 10) | “Lac de Moiry-Rochers de P” ↔ “Lac de Moiry-Rochers de Paris” (0,6 m); “Limanakia Devil's Hole” ↔ “Devil hole” (19,0 m) |
| segmento/zona diversa (`safety_zone_segment_subpart_different`) | 64 | 70 | 53,9 m – 17.617,1 m (fasce: 300m_2km: 31, le300m: 16, 2km_5km: 12, 5km_25km: 5) | “Leon Sinks - Go Between Sink” ↔ “Leon Sinks - Promise Sink” (53,9 m); “Parana wreck, (1862) small section” ↔ “Parana wreck, (1862) main section” (58,0 m) |
| hub di zona escluso (grado >=3 non-clique) (`zone_hub_pair_excluded`) | 55 | 56 | 350,9 m – 24.827,6 m (fasce: 5km_25km: 27, 300m_2km: 14, 2km_5km: 14) | “Vaageli Faru Nord” ↔ “Vaageli Faru” (350,9 m); “Vaageli Faru Süd” ↔ “Vaageli Faru” (394,0 m) |
| coppia non nella stessa clique (non-transitiva) (`nontransitive_pair_not_in_same_clique`) | 53 | 77 | 534,0 m – 20.207,7 m (fasce: 300m_2km: 19, 2km_5km: 12, 5km_25km: 22) | “Windmill Offshore Reefs – Lace Reef” ↔ “Windmill Offshore Reefs” (534,0 m); “Tanjung Kelapa Malcolm” ↔ “Tanjung Kelapa” (790,7 m) |
| famiglia densa nota (solo nome esatto <=300 m ammesso) (`dense_known_family_only_exact_le300m_allowed`) | 37 | 34 | 0,0 m – 11.295,8 m (fasce: le300m: 25, 5km_25km: 1, 300m_2km: 11) | “Whittle Rock – Northwest Corner Pinnacles” ↔ “Whittle Rock – Far Northwest Pinnacles” (0,0 m); “Whittle Rock – Grant's Wall” ↔ “Whittle Rock – Grant's Spike” (23,5 m) |

Attenzione: le coppie demoted NON sono cluster (nessuna clique). Per decidere su una coppia serve guardare i nomi/distanza qui sopra e, se approvata, includerla esplicitamente in un merge manuale. Le famiglie dense note (Whittle Rock / Noah's Ark / Inside Blue) compaiono qui (37 coppie `dense_known_family` + 37 come prefisso-descrittore, da piano §6) ma in **0 cluster** REVIEW o mergeable.

## 2. I 10 cluster REVIEW a piu alto impatto (per fkW totale)

| # | Cluster (id breve keeper / indice piano) | Keeper suggerito [fkW] | Diametro | fkW tot | Sightings tot | Motivi |
|---:|---|---|---:|---:|---:|---|
| 1 | ae64e6cc / C-27 | St. Anthony (Wreck) [1827] | 5,12 km | 1827 | 600 | diametro >5 km senza eccezione nome-esatto; regioni diverse (stringhe) |
| 2 | 7baa767d / C-153 | Navarra [971] | 19,49 km | 979 | 324 | diametro >5 km senza eccezione nome-esatto; regioni diverse (stringhe) |
| 3 | 47a83f98 / C-65 | Tenneco Towers [677] | 7,25 km | 681 | 206 | diametro >5 km senza eccezione nome-esatto; regioni diverse (stringhe) |
| 4 | c41cf022 / C-40 | Cap la Houssaye [486] | 5,65 km | 486 | 151 | diametro >5 km senza eccezione nome-esatto; regioni diverse (stringhe) |
| 5 | c4cac682 / C-95 | Paradise Reef [338] | 9,17 km | 379 | 112 | diametro >5 km senza eccezione nome-esatto; nome non identico per tutte le righe (variante/typo); regioni diverse (stringhe) |
| 6 | d86894b8 / C-229 | Playa Largu [256] | 10,77 km | 309 | 92 | diametro >5 km senza eccezione nome-esatto; nome non identico per tutte le righe (variante/typo) |
| 7 | b23ed8d4 / C-112 | USS Spiegel Grove [264] | 10,50 km | 268 | 81 | diametro >5 km senza eccezione nome-esatto; regioni diverse (stringhe) |
| 8 | 51b9a626 / C-44 | Golden Arches [217] | 5,99 km | 221 | 66 | diametro >5 km senza eccezione nome-esatto; regioni diverse (stringhe) |
| 9 | 67f75438 / C-29 | Agincourt Reefs [121] | 5,20 km | 133 | 36 | diametro >5 km senza eccezione nome-esatto; nome non identico per tutte le righe (variante/typo); regioni diverse (stringhe) |
| 10 | 89d77a4c / C-13 | Great White Wall [114] | 5,87 km | 122 | 34 | diametro >5 km senza eccezione nome-esatto; nome non identico per tutte le righe (variante/typo); regioni diverse (stringhe) |

Il dettaglio completo dei 10 e in §4 in testa (l'elenco e ordinato per fkW, quindi le prime 10 schede sono questi).

## 3. Schede dedicate richieste

### 3a. Monad Shoal (Thresher Shark), Malapascua — 4 righe, 1 cluster mergeable + 1 riga descrittore in REVIEW-coppia

| Riga | ID breve | Fonte | Regione | Coordinate | Sight/log | Stats | Climate | fkW | Tonda 2dp | Profondita (min–max) / difficolta |
|---|---|---|---|---|---:|---:|---:|---:|---|
| Monad Shoal (Thresher Shark) | 1d36292a | scubaspot | Cebu | 11.3079000000001, 124.186200000003 | 1/0 | 1 | 12 | 4 | no | 0–30 m / intermediate |
| Monad Shoel | 21eaedd6 | opendiving | Cebu | 11.308907, 124.188246 | 2/0 | 2 | 12 | 8 | no | 0–30 m / intermediate |
| Monad Shoal | 53a2124c | scuba_guide | Cebu | 11.318528, 124.192194 | 0/0 | 0 | 12 | 0 | no | 14–30 m / intermediate |
| Monad Shoal | f67e711f | dive_map_vision | Malapascua | 11.3133913, 124.1947241 | 0/0 | 0 | 12 | 0 | no | 16–30 m / advanced |

Distanze (tutte le coppie, misurate nel piano):

- “Monad Shoal (Thresher Shark)” ↔ “Monad Shoel”: **249,6 m** — not_candidate_le25km_or_no_criterion
- “Monad Shoal (Thresher Shark)” ↔ “Monad Shoal”: **1350,5 m** — REVIEW prefisso-descrittore
- “Monad Shoal (Thresher Shark)” ↔ “Monad Shoal”: **1112,1 m** — REVIEW prefisso-descrittore
- “Monad Shoel” ↔ “Monad Shoal”: **1153,2 m** — edge del cluster mergeable
- “Monad Shoel” ↔ “Monad Shoal”: **864,6 m** — edge del cluster mergeable
- “Monad Shoal” ↔ “Monad Shoal”: **634,3 m** — edge del cluster mergeable

- Cluster mergeable esistente (3 righe: 'Monad Shoel' + due 'Monad Shoal', diametro 1153,2 m): keeper per punteggio **'Monad Shoel'** (opendiving, fkW 8 = 2 sightings + 2 stats; gli altri due hanno fkW 0).
- Riga fuori cluster: **'Monad Shoal (Thresher Shark)'** (scubaspot, fkW 4 = 1 sighting + 1 stats): fallisce la similarita stretta (Jaccard 0,5 verso i 'Monad Shoal', 0,2 verso 'Monad Shoel'; Levenshtein >3) ed e in REVIEW come `d_prefix_descriptor_only_fails_strict_similarity`. Per un unico sito Monad serve inclusione umana esplicita di questa riga.
- **Medoide sulle 4 righe:** 'Monad Shoel' (21eaedd6, 11.308907, 124.188246; somma distanze 2267,4 m) — coincide con il keeper fkW del cluster mergeable. Medoide sulle sole 3 righe mergeable: 'Monad Shoal' (11.3133913, 124.1947241).
- **Mediana per-coordinate (4 righe):** lat 11.311149, lng 124.190220 (punto sintetico tra i due sottogruppi, non una riga reale).
- **Coordinate consigliate (dai soli dati, senza verifica esterna):** quelle di **'Monad Shoel' — 11,308907 / 124,188246**. Motivazione: (1) e keeper fkW (unico con FK del cluster mergeable) e medoide sulle 4 righe (somma 2267,4 m; sul solo cluster a 3 il medoide sarebbe invece la riga dive_map 'Monad Shoal' 11,313391/124,194724, somma minore tra le 3); (2) e a 250 m dalla riga Thresher (sottogruppo sud-occidentale compatto, 2 righe con FK) contro 865–1.153 m dai due 'Monad Shoal' nord-orientali a FK 0; (3) nessuna riga ha coordinate tonde; depth_max concorde (30 m su tutte e 4). Rischio residuo: spread del cluster 1,35 km — la scelta sposta il pin di ~1 km; se si vuole il centro esatto del sito reale serve una verifica esterna (mappe dei dive center di Malapascua / OpenStreetMap 'Monad Shoal'), non fatta qui per consegna. Se si approva l'inclusione Thresher, questo e il keeper/coordinate da usare senza spostamenti.

### 3b. Kimud Shoal / Kemud Shoal — cluster REVIEW C-152 (3 righe, diametro 21,26 km)

| Riga | ID breve | Fonte | Regione | Coordinate | Sight/log | Stats | Climate | fkW | Tonda 2dp | Profondita / difficolta |
|---|---|---|---|---|---:|---:|---:|---:|---:|---|
| Kimud Shoal | 6419f350 | scuba_guide | Cebu | 11.36, 124.16 (tonda 2dp) | 0/0 | 0 | 12 | 0 | **si** | advanced / 12–40 m |
| Kemud Shoal | 9e718873 | dive_map_vision | Malapascua | 11.3509646083543, 124.100620853597 | 0/0 | 0 | 12 | 0 | no | advanced / 18–30 m |
| Kimud Shoal | 844e640a | scubaspot | Cebu | 11.1946000000001, 124.212800000003 | 0/0 | 0 | 12 | 0 | no | intermediate / 0–30 m |

Distanze intra-cluster (ricalcolate haversine sulle coordinate del piano, coerenti col JSON):

- “Kimud Shoal” (scuba_guide, 11.36, 124.16) ↔ “Kemud Shoal” (dive_map_vision, 11.3509646083543, 124.100620853597): **6550,9 m**
- “Kimud Shoal” (scuba_guide, 11.36, 124.16) ↔ “Kimud Shoal” (scubaspot, 11.1946000000001, 124.212800000003): **19.271,8 m**
- “Kemud Shoal” (dive_map_vision, 11.3509646083543, 124.100620853597) ↔ “Kimud Shoal” (scubaspot, 11.1946000000001, 124.212800000003): **21.259,2 m**

- Motivi REVIEW: diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`); regioni diverse (stringhe) (`multiple_regions`). La sola coppia 'Kimud Shoal'↔'Kimud Shoal' (nome esatto, entrambe Cebu/PH, nessun omonimo nel mondo live) passerebbe l'eccezione >5 km da sola; entra in REVIEW perche la clique include anche il typo Levenshtein-1 'Kemud Shoal' (regione 'Malapascua'), con diametro 21,26 km e nome non identico per tutte le coppie.
- **Medoide:** 'Kimud Shoal' (scuba_guide, 11.36, 124.16; somma distanze 25.822,8 m) = anche keeper per punteggio (fkW 0 per tutte e tre; vince per completezza: depth_min 12, advanced). Attenzione: e la riga con coordinate **tonde 2 dp** (11,36 / 124,16, catalogo scuba_guide).
- **Mediana per-coordinate (3 righe):** lat 11.350965, lng 124.160000 — latitudine mediana = riga 'Kemud Shoal', longitudine mediana = riga scuba_guide tondeggiante: punto sintetico, non una riga reale, e i 3 punti formano un triangolo largo 21 km, quindi la mediana cade in mare aperto tra vertici lontani e **non** e una coordinata plausibile del sito.
- **Coordinate piu plausibili (dai soli dati, senza verifica esterna):** il sotto-gruppo nord (scuba_guide tondeggiante 11,36/124,16 + 'Kemud Shoal' preciso 11,350965/124,100621) dista solo 6,55 km e condivide la latitudine ~11,35; la riga scubaspot (11,1946/124,2128) e isolata a 19,27 km da scuba_guide e 21,26 km da Kemud (sud-est). Dai dati interni la coordinata meno improbabile e quindi quella del **medoide scuba_guide (11,36 / 124,16)**, ma e tonde a 2 dp (precisione ~1 km e segno tipico di centroide-destinazione) e la riga precisa piu vicina ('Kemud Shoal', 11,350965 / 124,100621) sta 6,55 km a ovest: **la scelta tra queste due NON e decidibile dai soli dati** (nessun FK in nessuna riga: 0 sightings ovunque). Serve verifica geografica esterna: cercare 'Kimud Shoal' / 'Kemud Shoal' Malapascua su OpenStreetMap/Google Maps e sulle mappe dei dive center locali (es. Evolution/Sea Explorers Malapascua), confrontare con le 3 coordinate candidate e poi decidere (a) merge 3 righe con coordinate della fonte esterna, (b) merge sola coppia esatta Kimud, o (c) tenere separate. Non eseguita in questa passata (consegna: sola lettura DB/piano).

---

## 4. Elenco completo dei 333 cluster REVIEW (ordinati per fkW totale decrescente)

Legenda schede: `R###` = rango in questa lista (per impatto). `C-###` = `cluster_index` del piano. Per riga: ID breve (8 char UUID) · nome · fonte · regione/paese · coordinate (★ = keeper suggerito, ◆ = medoide geografico; se ★≠◆ la coordinata scelta va decisa a mano) · sightings/log · stats · climate · fkW · eventuali tonda 2dp. `dist min/max/diametro` = distanze intra-cluster dal piano (`pair_stats`).

### R001 · C-27 · St. Anthony (Wreck) — diametro 5,12 km, dist 5118,1 m – 5118,1 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 1827 · sightings 600 · dive_logs 0 · stats 27 · climate 24 · righe 2
- **Keeper suggerito ★:** 'St. Anthony (Wreck)' (ae64e6cc, opendivemap, fkW 1827, verified=false, completezza 2/3, 20.7265, -156.4855)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 5118,0 m); il piano indica 'St Anthony Wreck' (d199bcc2, 20.694171, -156.450473) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** United States / Hawaii · **Paesi:** US

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | ae64e6cc | St. Anthony (Wreck) | opendivemap | United States / US | 20.7265, -156.4855 | 600/0 | 27 | 12 | 1827 | ★ keeper |
| 2 | d199bcc2 | St Anthony Wreck | scubaboard | Hawaii / US | 20.694171, -156.450473 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “St Anthony Wreck”↔“St. Anthony (Wreck)” 5118,1 m

### R002 · C-153 · Navarra — diametro 19,49 km, dist 19.489,1 m – 19.489,1 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 979 · sightings 324 · dive_logs 0 · stats 7 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Navarra' (7baa767d, opendivemap, fkW 971, verified=false, completezza 2/3, -21.0377, 55.1903)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 19.489,0 m); il piano indica 'Navarra' (d9d8a37f, -21.2094999999999, 55.2275000000022) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** France / La Réunion · **Paesi:** FR
- **Conflitti attributi:** depth_max range 18 m (>10 m)

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 7baa767d | Navarra | opendivemap | France / FR | -21.0377, 55.1903 | 322/0 | 5 | 12 | 971 | ★ keeper |
| 2 | d9d8a37f | Navarra | scubaspot | La Réunion / FR | -21.2094999999999, 55.2275000000022 | 2/0 | 2 | 12 | 8 | ◆ medoide |

Distanze: “Navarra”↔“Navarra” 19.489,1 m

### R003 · C-65 · Tenneco Towers — diametro 7,25 km, dist 7252,8 m – 7252,8 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 681 · sightings 206 · dive_logs 0 · stats 63 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Tenneco Towers' (47a83f98, wikivoyage, fkW 677, verified=false, completezza 2/3, 25.98216, -80.0857)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 7253,0 m); il piano indica 'Tenneco Towers' (47a83f98, 25.98216, -80.0857) = keeper
- **Regioni:** the United States / Florida · **Paesi:** US

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 47a83f98 | Tenneco Towers | wikivoyage | the United States / US | 25.98216, -80.0857 | 205/0 | 62 | 12 | 677 | ★ keeper, ◆ medoide |
| 2 | 021229e9 | Tenneco Towers | scubaspot | Florida / US | 26.0117, -80.0209999999987 | 1/0 | 1 | 12 | 4 |  |

Distanze: “Tenneco Towers”↔“Tenneco Towers” 7252,8 m

### R004 · C-40 · Cap la Houssaye — diametro 5,65 km, dist 5648,5 m – 5648,5 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 486 · sightings 151 · dive_logs 0 · stats 33 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Cap la Houssaye' (c41cf022, opendivemap, fkW 486, verified=false, completezza 1/3, -21.0183, 55.239)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 5648,0 m); il piano indica 'Cap la Houssaye' (d6406aa1, -20.9679999999999, 55.2466000000022) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** France / La Réunion · **Paesi:** FR
- **Conflitti attributi:** depth_max range 17 m (>10 m)

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | c41cf022 | Cap la Houssaye | opendivemap | France / FR | -21.0183, 55.239 | 151/0 | 33 | 12 | 486 | ★ keeper |
| 2 | d6406aa1 | Cap la Houssaye | scubaspot | La Réunion / FR | -20.9679999999999, 55.2466000000022 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Cap la Houssaye”↔“Cap la Houssaye” 5648,5 m

### R005 · C-95 · Paradise Reef — diametro 9,17 km, dist 1354,7 m – 9166,8 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 379 · sightings 112 · dive_logs 0 · stats 43 · climate 36 · righe 3
- **Keeper suggerito ★:** 'Paradise Reef' (c4cac682, scubaspot, fkW 338, verified=false, completezza 2/3, 20.4715, -86.9836999999994)
- **Medoide ◆:** 'Paradise Reef' (c4cac682, 20.4715, -86.9836999999994, somma distanze 9187,0 m) — coincide col keeper
- **Regioni:** Quintana Roo / Mexico / caribbean · **Paesi:** MX
- **Conflitti attributi:** depth_max range 16 m (>10 m)

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | c4cac682 | Paradise Reef | scubaspot | Quintana Roo / MX | 20.4715, -86.9836999999994 | 101/0 | 35 | 12 | 338 | ★ keeper, ◆ medoide |
| 2 | 3dc7313d | Paraiso Reef | opendivemap | Mexico / MX | 20.4794, -86.9738 | 9/0 | 6 | 12 | 33 |  |
| 3 | 14a709be | Paraiso Reef | overpass | caribbean / MX | 20.4167169, -87.0309448 | 2/0 | 2 | 12 | 8 |  |

Distanze: “Paraiso Reef”↔“Paraiso Reef” 9166,8 m · “Paraiso Reef”↔“Paradise Reef” 1354,7 m · “Paraiso Reef”↔“Paradise Reef” 7831,9 m

### R006 · C-229 · Playa Largu — diametro 10,77 km, dist 10.774,0 m – 10.774,0 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 309 · sightings 92 · dive_logs 0 · stats 33 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Playa Largu' (d86894b8, opendivemap, fkW 256, verified=false, completezza 2/3, 12.2341, -69.1023)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 10.774,0 m); il piano indica 'Playa Lagun' (dbd97645, 12.318, -69.1519) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Curaçao · **Paesi:** CW

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | d86894b8 | Playa Largu | opendivemap | Curaçao / CW | 12.2341, -69.1023 | 78/0 | 22 | 12 | 256 | ★ keeper |
| 2 | dbd97645 | Playa Lagun | opendivemap | Curaçao / CW | 12.318, -69.1519 | 14/0 | 11 | 12 | 53 | ◆ medoide |

Distanze: “Playa Lagun”↔“Playa Largu” 10.774,0 m

### R007 · C-112 · USS Spiegel Grove — diametro 10,50 km, dist 10.495,8 m – 10.495,8 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 268 · sightings 81 · dive_logs 0 · stats 25 · climate 24 · righe 2
- **Keeper suggerito ★:** 'USS Spiegel Grove' (b23ed8d4, wikivoyage, fkW 264, verified=false, completezza 2/3, 25.06672, -80.30019)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 10.496,0 m); il piano indica 'USS Spiegel Grove' (b23ed8d4, 25.06672, -80.30019) = keeper
- **Regioni:** the United States / Florida · **Paesi:** US
- **Conflitti attributi:** depth_max range 12 m (>10 m)

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | b23ed8d4 | USS Spiegel Grove | wikivoyage | the United States / US | 25.06672, -80.30019 | 80/0 | 24 | 12 | 264 | ★ keeper, ◆ medoide |
| 2 | 5f9891df | USS Spiegel Grove | scubaspot | Florida / US | 24.9801, -80.2587999999989 | 1/0 | 1 | 12 | 4 |  |

Distanze: “USS Spiegel Grove”↔“USS Spiegel Grove” 10.495,8 m

### R008 · C-44 · Golden Arches — diametro 5,99 km, dist 5986,9 m – 5986,9 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 221 · sightings 66 · dive_logs 0 · stats 23 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Golden Arches' (51b9a626, opendivemap, fkW 217, verified=false, completezza 2/3, 19.6872, -156.0439)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 5987,0 m); il piano indica 'Golden Arches' (51b9a626, 19.6872, -156.0439) = keeper
- **Regioni:** United States / Hawaii · **Paesi:** US
- **Conflitti attributi:** depth_max range 11 m (>10 m)

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 51b9a626 | Golden Arches | opendivemap | United States / US | 19.6872, -156.0439 | 65/0 | 22 | 12 | 217 | ★ keeper, ◆ medoide |
| 2 | 4ab8c849 | Golden Arches | scubaspot | Hawaii / US | 19.6416, -156.0135 | 1/0 | 1 | 12 | 4 |  |

Distanze: “Golden Arches”↔“Golden Arches” 5986,9 m

### R009 · C-29 · Agincourt Reefs — diametro 5,20 km, dist 1627,7 m – 5203,7 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 133 · sightings 36 · dive_logs 0 · stats 25 · climate 36 · righe 3
- **Keeper suggerito ★:** 'Agincourt Reefs' (67f75438, opendivemap, fkW 121, verified=false, completezza 2/3, -16.0314, 145.8427)
- **Medoide ◆:** 'Agincourt Reef' (2b45da5f, -16.0184, 145.849700000004, somma distanze 6105,0 m) — **≠ keeper: coordinata da scegliere a mano**
- **Regioni:** Australia / Queensland · **Paesi:** AU
- **Conflitti attributi:** depth_max range 14 m (>10 m)

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 67f75438 | Agincourt Reefs | opendivemap | Australia / AU | -16.0314, 145.8427 | 33/0 | 22 | 12 | 121 | ★ keeper |
| 2 | e050d762 | Agincourt Reefs | scuba_guide | Queensland / AU | -15.99, 145.82 | 3/0 | 3 | 12 | 12 | tonda 2dp |
| 3 | 2b45da5f | Agincourt Reef | scubaspot | Queensland / AU | -16.0184, 145.849700000004 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Agincourt Reefs”↔“Agincourt Reefs” 5203,7 m · “Agincourt Reefs”↔“Agincourt Reef” 4477,7 m · “Agincourt Reefs”↔“Agincourt Reef” 1627,7 m

### R010 · C-13 · Great White Wall — diametro 5,87 km, dist 1359,0 m – 5873,1 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 122 · sightings 34 · dive_logs 0 · stats 20 · climate 48 · righe 4
- **Keeper suggerito ★:** 'Great White Wall' (89d77a4c, opendivemap, fkW 114, verified=false, completezza 2/3, -16.7971, 179.8816)
- **Medoide ◆:** 'Great White Wall' (89d77a4c, -16.7971, 179.8816, somma distanze 8810,0 m) — coincide col keeper
- **Regioni:** Fiji / Northern · **Paesi:** FJ

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 89d77a4c | Great White Wall | opendivemap | Fiji / FJ | -16.7971, 179.8816 | 32/0 | 18 | 12 | 114 | ★ keeper, ◆ medoide |
| 2 | 040130e4 | Great Wall White | scubaspot | Northern / FJ | -16.7935, 179.869400000005 | 2/0 | 2 | 12 | 8 |  |
| 3 | 65354a93 | Great White Wall | scuba_guide | Northern / FJ | -16.8, 179.91 | 0/0 | 0 | 12 | 0 | tonda 2dp |
| 4 | aa0e5277 | Great White Wall | scubaboard | Northern / FJ | -16.8347, 179.8684 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Great White Wall”↔“Great White Wall” 3040,3 m · “Great White Wall”↔“Great White Wall” 4410,7 m · “Great White Wall”↔“Great Wall White” 1359,0 m · “Great White Wall”↔“Great White Wall” 5873,1 m · “Great White Wall”↔“Great Wall White” 4381,9 m · “Great White Wall”↔“Great Wall White” 4582,5 m

### R011 · C-327 · Coral Garden Reef — diametro 16,37 km, dist 16.372,3 m – 16.372,3 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 119 · sightings 33 · dive_logs 0 · stats 20 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Coral Garden Reef' (647defb7, opendivemap, fkW 119, verified=false, completezza 2/3, -5.8361, 39.3899)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 16.372,0 m); il piano indica 'Coral Garden' (a3950c93, -5.71319999999989, 39.3084000000021) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Tanzania / Kaskazini-Unguja · **Paesi:** TZ
- **Conflitti attributi:** depth_max range 13 m (>10 m)

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 647defb7 | Coral Garden Reef | opendivemap | Tanzania / TZ | -5.8361, 39.3899 | 33/0 | 20 | 12 | 119 | ★ keeper |
| 2 | a3950c93 | Coral Garden | scubaspot | Kaskazini-Unguja / TZ | -5.71319999999989, 39.3084000000021 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Coral Garden”↔“Coral Garden Reef” 16.372,3 m

### R012 · C-312 · Cedar Pride Shipwreck — diametro 10,18 km, dist 10.180,9 m – 10.180,9 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 111 · sightings 29 · dive_logs 0 · stats 24 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Cedar Pride Shipwreck' (d3e7a2a9, overpass, fkW 56, verified=true, completezza 2/3, 29.4310657, 34.9731609)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 10.181,0 m); il piano indica 'Cedar Pride' (fa4175cf, 29.5216667, 34.9883333) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Aqaba Sub-District · **Paesi:** JO
- **Conflitti attributi:** depth_max range 17 m (>10 m)

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | d3e7a2a9 | Cedar Pride Shipwreck | overpass | Aqaba Sub-District / JO | 29.4310657, 34.9731609 | 15/0 | 11 | 12 | 56 | ★ keeper |
| 2 | fa4175cf | Cedar Pride | overpass | Aqaba Sub-District / JO | 29.5216667, 34.9883333 | 14/0 | 13 | 12 | 55 | ◆ medoide |

Distanze: “Cedar Pride”↔“Cedar Pride Shipwreck” 10.180,9 m

### R013 · C-196 · KT Mawar — diametro 6,93 km, dist 6928,5 m – 6928,5 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 110 · sightings 31 · dive_logs 0 · stats 17 · climate 24 · righe 2
- **Keeper suggerito ★:** 'KT Mawar' (a4298a62, opendivemap, fkW 110, verified=false, completezza 2/3, -20.0379, 57.5308)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 6929,0 m); il piano indica 'KT Mawar' (a4298a62, -20.0379, 57.5308) = keeper
- **Regioni:** Mauritius / Pamplemousses · **Paesi:** MU

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | a4298a62 | KT Mawar | opendivemap | Mauritius / MU | -20.0379, 57.5308 | 31/0 | 17 | 12 | 110 | ★ keeper, ◆ medoide |
| 2 | 47e9a7ea | KT MAWA | scubaspot | Pamplemousses / MU | -20.0811999999999, 57.4831000000023 | 0/0 | 0 | 12 | 0 |  |

Distanze: “KT Mawar”↔“KT MAWA” 6928,5 m

### R014 · C-90 · Spiegel Grove — diametro 8,83 km, dist 8825,2 m – 8825,2 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 100 · sightings 28 · dive_logs 0 · stats 16 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Spiegel Grove' (9ee37d2a, overpass, fkW 70, verified=false, completezza 2/3, 25.06667, -80.31084)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 8825,0 m); il piano indica 'Spiegel Grove' (9ee37d2a, 25.06667, -80.31084) = keeper
- **Regioni:** north_atlantic / Florida · **Paesi:** US

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 9ee37d2a | Spiegel Grove | overpass | north_atlantic / US | 25.06667, -80.31084 | 20/0 | 10 | 12 | 70 | ★ keeper, ◆ medoide |
| 2 | 4eb2a3d9 | Spiegel Grove | scubaboard | Florida / US | 25.01055, -80.372783 | 8/0 | 6 | 12 | 30 |  |

Distanze: “Spiegel Grove”↔“Spiegel Grove” 8825,2 m

### R015 · C-204 · Shaab Shona — diametro 7,56 km, dist 7560,8 m – 7560,8 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 84 · sightings 25 · dive_logs 0 · stats 9 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Shaab Shona' (cbfe37ff, overpass, fkW 84, verified=false, completezza 2/3, 25.4698771, 34.6828121)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 7561,0 m); il piano indica 'Sharm Shoona' (ef3476bd, 25.403558, 34.699431) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Red Sea / Al Bahr al Ahmar · **Paesi:** EG
- **Conflitti attributi:** depth_max range 24 m (>10 m)

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | cbfe37ff | Shaab Shona | overpass | Red Sea / EG | 25.4698771, 34.6828121 | 25/0 | 9 | 12 | 84 | ★ keeper |
| 2 | ef3476bd | Sharm Shoona | scubaboard | Al Bahr al Ahmar / EG | 25.403558, 34.699431 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Sharm Shoona”↔“Shaab Shona” 7560,8 m

### R016 · C-28 · Golden Passage Komodo — diametro 5,18 km, dist 496,3 m – 5180,2 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 82 · sightings 22 · dive_logs 0 · stats 16 · climate 36 · righe 3
- **Keeper suggerito ★:** 'Golden Passage Komodo' (112c13cb, opendivemap, fkW 82, verified=false, completezza 2/3, -8.4761, 119.5557)
- **Medoide ◆:** 'Golden Passage Komodo' (112c13cb, -8.4761, 119.5557, somma distanze 5388,0 m) — coincide col keeper
- **Regioni:** Indonesia / Nusa Tenggara Timur · **Paesi:** ID

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 112c13cb | Golden Passage Komodo | opendivemap | Indonesia / ID | -8.4761, 119.5557 | 22/0 | 16 | 12 | 82 | ★ keeper, ◆ medoide |
| 2 | 59ade8fb | Golden Passage | scubaspot | Nusa Tenggara Timur / ID | -8.47959999999995, 119.552900000003 | 0/0 | 0 | 12 | 0 |  |
| 3 | 305e7bd4 | Golden Passage | scubaboard | Nusa Tenggara Timur / ID | -8.48, 119.6 | 0/0 | 0 | 12 | 0 | tonda 2dp |

Distanze: “Golden Passage”↔“Golden Passage” 5180,2 m · “Golden Passage”↔“Golden Passage Komodo” 496,3 m · “Golden Passage”↔“Golden Passage Komodo” 4891,4 m

### R017 · C-63 · Mitsio Wreck — diametro 7,20 km, dist 7203,3 m – 7203,3 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 81 · sightings 24 · dive_logs 0 · stats 9 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Mitsio Wreck' (946b0152, opendivemap, fkW 81, verified=false, completezza 2/3, -13.4061, 48.1539)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 7203,0 m); il piano indica 'Mitsio Wreck' (fd5b5524, -13.45556, 48.196913) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Madagascar / Diana · **Paesi:** MG

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 946b0152 | Mitsio Wreck | opendivemap | Madagascar / MG | -13.4061, 48.1539 | 24/0 | 9 | 12 | 81 | ★ keeper |
| 2 | fd5b5524 | Mitsio Wreck | scubaboard | Diana / MG | -13.45556, 48.196913 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Mitsio Wreck”↔“Mitsio Wreck” 7203,3 m

### R018 · C-289 · Pasito Blanco — diametro 5,73 km, dist 5731,6 m – 5731,6 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 77 · sightings 22 · dive_logs 0 · stats 11 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Pasito Blanco' (6e3688b3, opendivemap, fkW 77, verified=false, completezza 2/3, 27.7358, -15.6234)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 5732,0 m); il piano indica 'Pasito Blanco Reef' (e1546d3e, 27.6872, -15.603999999998) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Spain / Las Palmas · **Paesi:** ES
- **Conflitti attributi:** depth_max range 11 m (>10 m)

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 6e3688b3 | Pasito Blanco | opendivemap | Spain / ES | 27.7358, -15.6234 | 22/0 | 11 | 12 | 77 | ★ keeper |
| 2 | e1546d3e | Pasito Blanco Reef | scubaspot | Las Palmas / ES | 27.6872, -15.603999999998 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Pasito Blanco Reef”↔“Pasito Blanco” 5731,6 m

### R019 · C-19 · Cousin Rock — diametro 9,05 km, dist 4212,8 m – 9049,7 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 77 · sightings 20 · dive_logs 0 · stats 17 · climate 36 · righe 3
- **Keeper suggerito ★:** 'Cousin Rock' (17bdcab8, scubaboard, fkW 39, verified=false, completezza 2/3, -0.281016, -90.552252)
- **Medoide ◆:** 'Cousins Rock' (84ef5d0a, -0.235400000000032, -90.5734999999994, somma distanze 9808,0 m) — **≠ keeper: coordinata da scegliere a mano**
- **Regioni:** Galápagos · **Paesi:** EC

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 17bdcab8 | Cousin Rock | scubaboard | Galápagos / EC | -0.281016, -90.552252 | 10/0 | 9 | 12 | 39 | ★ keeper |
| 2 | 84ef5d0a | Cousins Rock | scubaspot | Galápagos / EC | -0.235400000000032, -90.5734999999994 | 8/0 | 7 | 12 | 31 | ◆ medoide |
| 3 | a98f847f | Cousins Rock | scubaboard | Galápagos / EC | -0.2, -90.56 | 2/0 | 1 | 12 | 7 | tonda 2dp |

Distanze: “Cousins Rock”↔“Cousins Rock” 4212,8 m · “Cousins Rock”↔“Cousin Rock” 9049,7 m · “Cousins Rock”↔“Cousin Rock” 5595,5 m

### R020 · C-105 · Whale Rock, Seychelles — diametro 9,96 km, dist 694,8 m – 9963,1 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 68 · sightings 18 · dive_logs 0 · stats 14 · climate 36 · righe 3
- **Keeper suggerito ★:** 'Whale Rock, Seychelles' (7274a07e, opendivemap, fkW 68, verified=false, completezza 2/3, -4.6194, 55.3906)
- **Medoide ◆:** 'Whale Rock, Seychelles' (7274a07e, -4.6194, 55.3906, somma distanze 10.604,0 m) — coincide col keeper
- **Regioni:** Seychelles / Bel Ombre / Glacis · **Paesi:** SC
- **Conflitti attributi:** depth_max range 16 m (>10 m)

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 7274a07e | Whale Rock, Seychelles | opendivemap | Seychelles / SC | -4.6194, 55.3906 | 18/0 | 14 | 12 | 68 | ★ keeper, ◆ medoide |
| 2 | 9f1173db | Whale Rock | scubaspot | Bel Ombre / SC | -4.61679999999994, 55.3963000000022 | 0/0 | 0 | 12 | 0 |  |
| 3 | 1aa17c71 | Whale Rock | scubaboard | Glacis / SC | -4.54, 55.35 | 0/0 | 0 | 12 | 0 | tonda 2dp |

Distanze: “Whale Rock”↔“Whale Rock” 9963,1 m · “Whale Rock”↔“Whale Rock, Seychelles” 694,8 m · “Whale Rock”↔“Whale Rock, Seychelles” 9909,6 m

### R021 · C-104 · Island Rock — diametro 9,93 km, dist 9926,7 m – 9926,7 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 68 · sightings 18 · dive_logs 0 · stats 14 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Island Rock' (0389b8a0, wikivoyage, fkW 64, verified=false, completezza 2/3, -27.283, 32.777)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 9927,0 m); il piano indica 'Island Rock' (90d724a7, -27.197773, 32.806884) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** east coast of South Africa / KwaZulu-Natal · **Paesi:** ZA

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 0389b8a0 | Island Rock | wikivoyage | east coast of South Africa / ZA | -27.283, 32.777 | 17/0 | 13 | 12 | 64 | ★ keeper |
| 2 | 90d724a7 | Island Rock | scubaboard | KwaZulu-Natal / ZA | -27.197773, 32.806884 | 1/0 | 1 | 12 | 4 | ◆ medoide |

Distanze: “Island Rock”↔“Island Rock” 9926,7 m

### R022 · C-77 · Ras Qidfa — diametro 8,06 km, dist 8057,1 m – 8057,1 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 67 · sightings 19 · dive_logs 0 · stats 10 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Ras Qidfa' (2e458847, scubaboard, fkW 36, verified=false, completezza 2/3, 25.325854, 56.381525)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 8057,0 m); il piano indica 'Ras Qidfa' (2e458847, 25.325854, 56.381525) = keeper
- **Regioni:** Sharjah / Fujayrah · **Paesi:** AE

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 2e458847 | Ras Qidfa | scubaboard | Sharjah / AE | 25.325854, 56.381525 | 10/0 | 6 | 12 | 36 | ★ keeper, ◆ medoide |
| 2 | 235b9eca | Ras Qidfa | scubaspot | Fujayrah / AE | 25.2534000000001, 56.3825000000022 | 9/0 | 4 | 12 | 31 |  |

Distanze: “Ras Qidfa”↔“Ras Qidfa” 8057,1 m

### R023 · C-262 · Channel Rock — diametro 17,48 km, dist 17.483,1 m – 17.483,1 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 62 · sightings 17 · dive_logs 0 · stats 11 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Channel Rock' (ab32cfa2, opendivemap, fkW 62, verified=false, completezza 2/3, -4.3496, 55.8085)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 17.483,0 m); il piano indica 'Chimney Rock' (e8bd8d12, -4.47849999999994, 55.8988000000022) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Seychelles / La Digue and Inner Islands · **Paesi:** SC
- **Conflitti attributi:** depth_max range 13 m (>10 m)

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | ab32cfa2 | Channel Rock | opendivemap | Seychelles / SC | -4.3496, 55.8085 | 17/0 | 11 | 12 | 62 | ★ keeper |
| 2 | e8bd8d12 | Chimney Rock | scubaspot | La Digue and Inner Islands / SC | -4.47849999999994, 55.8988000000022 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Chimney Rock”↔“Channel Rock” 17.483,1 m

### R024 · C-16 · Sleeping Sharks Cave — diametro 5,59 km, dist 2161,8 m – 5585,7 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 62 · sightings 17 · dive_logs 0 · stats 11 · climate 36 · righe 3
- **Keeper suggerito ★:** 'Sleeping Sharks Cave' (915e4080, scubaboard, fkW 39, verified=false, completezza 2/3, 21.28741, -86.755975)
- **Medoide ◆:** 'Sleeping Sharks Cave' (e9ee0f88, 21.2576, -86.7391999999994, somma distanze 5905,0 m) — **≠ keeper: coordinata da scegliere a mano**
- **Regioni:** Quintana Roo · **Paesi:** MX

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 915e4080 | Sleeping Sharks Cave | scubaboard | Quintana Roo / MX | 21.28741, -86.755975 | 11/0 | 6 | 12 | 39 | ★ keeper |
| 2 | b1b1fe6f | Cave of the Sleeping Sharks | scuba_guide | Quintana Roo / MX | 21.25, -86.72 | 3/0 | 3 | 12 | 12 | tonda 2dp |
| 3 | e9ee0f88 | Sleeping Sharks Cave | scubaspot | Quintana Roo / MX | 21.2576, -86.7391999999994 | 3/0 | 2 | 12 | 11 | ◆ medoide |

Distanze: “Sleeping Sharks Cave”↔“Sleeping Sharks Cave” 3742,8 m · “Sleeping Sharks Cave”↔“Cave of the Sleeping Sharks” 2161,8 m · “Sleeping Sharks Cave”↔“Cave of the Sleeping Sharks” 5585,7 m

### R025 · C-181 · Ie Island Nw Side — diametro 6,08 km, dist 6084,3 m – 6084,3 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 60 · sightings 19 · dive_logs 0 · stats 3 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Ie Island Nw Side' (4d003761, scubaspot, fkW 49, verified=false, completezza 2/3, 26.7378, 127.770700000004)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 6084,0 m); il piano indica 'Ie Island Se Side' (9bc76034, 26.7042129541965, 127.819061279297) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Okinawa · **Paesi:** JP

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 4d003761 | Ie Island Nw Side | scubaspot | Okinawa / JP | 26.7378, 127.770700000004 | 16/0 | 1 | 12 | 49 | ★ keeper |
| 2 | 9bc76034 | Ie Island Se Side | dive_site | Okinawa / JP | 26.7042129541965, 127.819061279297 | 3/0 | 2 | 12 | 11 | ◆ medoide |

Distanze: “Ie Island Se Side”↔“Ie Island Nw Side” 6084,3 m

### R026 · C-6 · Punta Tunich — diametro 6,83 km, dist 2229,4 m – 6827,9 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 60 · sightings 15 · dive_logs 0 · stats 15 · climate 36 · righe 3
- **Keeper suggerito ★:** 'Punta Tunich' (1028a3bc, opendivemap, fkW 60, verified=false, completezza 2/3, 20.4125, -87.0215)
- **Medoide ◆:** 'Punta Tunich' (cc514795, 20.392808, -87.025519, somma distanze 6890,0 m) — **≠ keeper: coordinata da scegliere a mano**
- **Regioni:** Mexico / caribbean / Quintana Roo · **Paesi:** MX

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 1028a3bc | Punta Tunich | opendivemap | Mexico / MX | 20.4125, -87.0215 | 15/0 | 15 | 12 | 60 | ★ keeper |
| 2 | 6415d6df | Punta Tunich Wall | overpass | caribbean / MX | 20.3555713, -87.046051 | 0/0 | 0 | 12 | 0 |  |
| 3 | cc514795 | Punta Tunich | scubaboard | Quintana Roo / MX | 20.392808, -87.025519 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Punta Tunich”↔“Punta Tunich” 2229,4 m · “Punta Tunich”↔“Punta Tunich Wall” 4661,0 m · “Punta Tunich”↔“Punta Tunich Wall” 6827,9 m

### R027 · C-306 · Snake Pit - GBR — diametro 8,71 km, dist 8711,7 m – 8711,7 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 52 · sightings 13 · dive_logs 0 · stats 13 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Snake Pit - GBR' (0a39d4a5, opendivemap, fkW 52, verified=false, completezza 2/3, -14.6722, 145.5724)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 8712,0 m); il piano indica 'Snake Pit' (c31c23cb, -14.6198, 145.512200000004) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Australia / Queensland · **Paesi:** AU
- **Conflitti attributi:** depth_max range 15 m (>10 m)

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 0a39d4a5 | Snake Pit - GBR | opendivemap | Australia / AU | -14.6722, 145.5724 | 13/0 | 13 | 12 | 52 | ★ keeper |
| 2 | c31c23cb | Snake Pit | scubaspot | Queensland / AU | -14.6198, 145.512200000004 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Snake Pit”↔“Snake Pit - GBR” 8711,7 m

### R028 · C-251 · La Granadella — diametro 14,35 km, dist 14.352,8 m – 14.352,8 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 51 · sightings 14 · dive_logs 0 · stats 9 · climate 24 · righe 2
- **Keeper suggerito ★:** 'La Granadella' (a8868fdc, scubaspot, fkW 39, verified=false, completezza 2/3, 38.7134000000002, 0.363900000001964)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 14.353,0 m); il piano indica 'Granadella' (bce75b77, 38.72902, 0.199674) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Alicante · **Paesi:** ES

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | a8868fdc | La Granadella | scubaspot | Alicante / ES | 38.7134000000002, 0.363900000001964 | 11/0 | 6 | 12 | 39 | ★ keeper |
| 2 | bce75b77 | Granadella | scubaboard | Alicante / ES | 38.72902, 0.199674 | 3/0 | 3 | 12 | 12 | ◆ medoide |

Distanze: “Granadella”↔“La Granadella” 14.352,8 m

### R029 · C-165 · Hin Daeng — diametro 24,40 km, dist 24.404,4 m – 24.404,4 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 49 · sightings 13 · dive_logs 0 · stats 10 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Hin Daeng' (7630b44b, overpass, fkW 45, verified=false, completezza 2/3, 7.3675743, 98.8757537)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 24.404,0 m); il piano indica 'Hin Daeng' (ff06eb39, 7.15400000000004, 98.8248000000029) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Krabi Province / Krabi · **Paesi:** TH
- **Conflitti attributi:** depth_max range 23 m (>10 m)

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 7630b44b | Hin Daeng | overpass | Krabi Province / TH | 7.3675743, 98.8757537 | 12/0 | 9 | 12 | 45 | ★ keeper |
| 2 | ff06eb39 | Hin Daeng | scubaspot | Krabi / TH | 7.15400000000004, 98.8248000000029 | 1/0 | 1 | 12 | 4 | ◆ medoide |

Distanze: “Hin Daeng”↔“Hin Daeng” 24.404,4 m

### R030 · C-197 · Avana Passage — diametro 6,98 km, dist 6981,9 m – 6981,9 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 46 · sightings 13 · dive_logs 0 · stats 7 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Avana Passage' (ab5b4aa0, opendivemap, fkW 38, verified=false, completezza 2/3, -21.2438, -159.7231)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 6982,0 m); il piano indica 'Avarua Passage' (c49715df, -21.203, -159.7743) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Cook Islands · **Paesi:** CK

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | ab5b4aa0 | Avana Passage | opendivemap | Cook Islands / CK | -21.2438, -159.7231 | 11/0 | 5 | 12 | 38 | ★ keeper |
| 2 | c49715df | Avarua Passage | opendivemap | Cook Islands / CK | -21.203, -159.7743 | 2/0 | 2 | 12 | 8 | ◆ medoide |

Distanze: “Avarua Passage”↔“Avana Passage” 6981,9 m

### R031 · C-201 · Big Corals — diametro 7,21 km, dist 7213,1 m – 7213,1 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 40 · sightings 10 · dive_logs 0 · stats 10 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Big Corals' (35c08cb7, scubaspot, fkW 20, verified=false, completezza 2/3, 26.5431000000001, 54.0493000000022)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 7213,0 m); il piano indica 'Big Coral' (7b27c7be, 26.5824000000001, 53.9916000000022) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Hormozgan · **Paesi:** IR

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 35c08cb7 | Big Corals | scubaspot | Hormozgan / IR | 26.5431000000001, 54.0493000000022 | 5/0 | 5 | 12 | 20 | ★ keeper |
| 2 | 7b27c7be | Big Coral | scubaspot | Hormozgan / IR | 26.5824000000001, 53.9916000000022 | 5/0 | 5 | 12 | 20 | ◆ medoide |

Distanze: “Big Coral”↔“Big Corals” 7213,1 m

### R032 · C-260 · Banco Rosario — diametro 17,22 km, dist 17.224,1 m – 17.224,1 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 39 · sightings 10 · dive_logs 0 · stats 9 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Banco Rosario' (12651f87, opendivemap, fkW 39, verified=false, completezza 2/3, -13.4491, 47.9746)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 17.224,0 m); il piano indica 'Banc Rosario' (8ca8b012, -13.366058, 48.109023) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Madagascar / Diana · **Paesi:** MG

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 12651f87 | Banco Rosario | opendivemap | Madagascar / MG | -13.4491, 47.9746 | 10/0 | 9 | 12 | 39 | ★ keeper |
| 2 | 8ca8b012 | Banc Rosario | scubaboard | Diana / MG | -13.366058, 48.109023 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Banc Rosario”↔“Banco Rosario” 17.224,1 m

### R033 · C-303 · San Pedro — diametro 8,18 km, dist 8178,0 m – 8178,0 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 38 · sightings 10 · dive_logs 0 · stats 8 · climate 24 · righe 2
- **Keeper suggerito ★:** 'San Pedro' (0eed5f8a, scubaspot, fkW 23, verified=false, completezza 2/3, 24.7986, -80.7185999999989)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 8178,0 m); il piano indica 'The San Pedro' (a6036c19, 24.863234, -80.679932) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Florida · **Paesi:** US

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 0eed5f8a | San Pedro | scubaspot | Florida / US | 24.7986, -80.7185999999989 | 6/0 | 5 | 12 | 23 | ★ keeper |
| 2 | a6036c19 | The San Pedro | opendiving | Florida / US | 24.863234, -80.679932 | 4/0 | 3 | 12 | 15 | ◆ medoide |

Distanze: “The San Pedro”↔“San Pedro” 8178,0 m

### R034 · C-278 · Waecicu — diametro 22,08 km, dist 22.080,8 m – 22.080,8 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 36 · sightings 10 · dive_logs 0 · stats 6 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Waecicu' (08f913e7, opendivemap, fkW 36, verified=false, completezza 1/3, -8.4642, 119.8706)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 22.081,0 m); il piano indica 'Wainilu' (9620a507, -8.61279999999994, 119.737400000003) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Indonesia / Nusa Tenggara Timur · **Paesi:** ID
- **Conflitti attributi:** depth_max range 18 m (>10 m)

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 08f913e7 | Waecicu | opendivemap | Indonesia / ID | -8.4642, 119.8706 | 10/0 | 6 | 12 | 36 | ★ keeper |
| 2 | 9620a507 | Wainilu | scubaspot | Nusa Tenggara Timur / ID | -8.61279999999994, 119.737400000003 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Wainilu”↔“Waecicu” 22.080,8 m

### R035 · C-136 · Siyal Island — diametro 15,16 km, dist 15.158,4 m – 15.158,4 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 35 · sightings 10 · dive_logs 0 · stats 5 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Siyal Island' (b8ac0c59, overpass, fkW 24, verified=false, completezza 2/3, 22.8, 36.183333)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 15.158,0 m); il piano indica 'Siyal Island' (ef062bf6, 22.8977000000001, 36.2865000000022) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Red Sea / Al Bahr al Ahmar · **Paesi:** EG
- **Conflitti attributi:** depth_max range 23 m (>10 m)

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | b8ac0c59 | Siyal Island | overpass | Red Sea / EG | 22.8, 36.183333 | 7/0 | 3 | 12 | 24 | ★ keeper, tonda 2dp |
| 2 | ef062bf6 | Siyal Island | scubaspot | Al Bahr al Ahmar / EG | 22.8977000000001, 36.2865000000022 | 3/0 | 2 | 12 | 11 | ◆ medoide |

Distanze: “Siyal Island”↔“Siyal Island” 15.158,4 m

### R036 · C-21 · Castle Rock Komodo — diametro 5,13 km, dist 817,5 m – 5126,3 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 35 · sightings 10 · dive_logs 0 · stats 5 · climate 36 · righe 3
- **Keeper suggerito ★:** 'Castle Rock Komodo' (565c803b, opendivemap, fkW 35, verified=false, completezza 2/3, -8.4333, 119.566)
- **Medoide ◆:** 'Castle Rock' (2c27647e, -8.42909999999995, 119.559900000003, somma distanze 5300,0 m) — **≠ keeper: coordinata da scegliere a mano**
- **Regioni:** Indonesia / Nusa Tenggara Timur · **Paesi:** ID

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 565c803b | Castle Rock Komodo | opendivemap | Indonesia / ID | -8.4333, 119.566 | 10/0 | 5 | 12 | 35 | ★ keeper |
| 2 | 02c9b8ed | Castle Rock | scuba_guide | Nusa Tenggara Timur / ID | -8.39, 119.55 | 0/0 | 0 | 12 | 0 | tonda 2dp |
| 3 | 2c27647e | Castle Rock | scubaspot | Nusa Tenggara Timur / ID | -8.42909999999995, 119.559900000003 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Castle Rock”↔“Castle Rock” 4482,0 m · “Castle Rock”↔“Castle Rock Komodo” 817,5 m · “Castle Rock”↔“Castle Rock Komodo” 5126,3 m

### R037 · C-298 · Piscinas Naturais De Serrambi — diametro 7,01 km, dist 7012,1 m – 7012,1 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 35 · sightings 9 · dive_logs 0 · stats 8 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Piscinas Naturais De Serrambi' (6057bbd3, scubaspot, fkW 31, verified=false, completezza 2/3, -8.56809999999999, -35.006599999998)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 7012,0 m); il piano indica 'Piscinas Naturais De Serrambi' (6057bbd3, -8.56809999999999, -35.006599999998) = keeper
- **Regioni:** Pernambuco · **Paesi:** BR

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 6057bbd3 | Piscinas Naturais De Serrambi | scubaspot | Pernambuco / BR | -8.56809999999999, -35.006599999998 | 8/0 | 7 | 12 | 31 | ★ keeper, ◆ medoide |
| 2 | 0b3b14de | Piscinas Naturais | scubaspot | Pernambuco / BR | -8.50549999999999, -34.998899999998 | 1/0 | 1 | 12 | 4 |  |

Distanze: “Piscinas Naturais De Serrambi”↔“Piscinas Naturais” 7012,1 m

### R038 · C-268 · Atnam — diametro 18,68 km, dist 18.682,0 m – 18.682,0 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 32 · sightings 8 · dive_logs 0 · stats 8 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Atnam' (731b0736, opendivemap, fkW 32, verified=false, completezza 2/3, -13.4943, 47.8567)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 18.682,0 m); il piano indica 'Atnam' (731b0736, -13.4943, 47.8567) = keeper
- **Regioni:** Madagascar / Diana · **Paesi:** MG

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 731b0736 | Atnam | opendivemap | Madagascar / MG | -13.4943, 47.8567 | 8/0 | 8 | 12 | 32 | ★ keeper, ◆ medoide |
| 2 | 6dc74496 | Atman | scubaspot | Diana / MG | -13.4256999999999, 48.0144000000022 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Atnam”↔“Atman” 18.682,0 m

### R039 · C-167 · Little Bay — diametro 24,86 km, dist 24.858,9 m – 24.858,9 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`); paesi diversi (`multiple_countries`)
- **FK totali cluster:** fkW 31 · sightings 8 · dive_logs 0 · stats 7 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Little Bay' (3f460e72, opendivemap, fkW 31, verified=false, completezza 1/3, 18.0138, -63.0611)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 24.859,0 m); il piano indica 'Little Bay' (e26a8f1e, 18.2373, -63.0665999999982) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Sint Maarten / The Valley · **Paesi:** SX, AI
- **Conflitti attributi:** depth_max range 20 m (>10 m)

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 3f460e72 | Little Bay | opendivemap | Sint Maarten / SX | 18.0138, -63.0611 | 8/0 | 7 | 12 | 31 | ★ keeper |
| 2 | e26a8f1e | Little Bay | scubaspot | The Valley / AI | 18.2373, -63.0665999999982 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Little Bay”↔“Little Bay” 24.858,9 m

### R040 · C-134 · Molokini Crater — diametro 14,79 km, dist 14.794,1 m – 14.794,1 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 29 · sightings 8 · dive_logs 0 · stats 5 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Molokini Crater' (e30989ed, opendivemap, fkW 21, verified=false, completezza 2/3, 20.6325, -156.4962)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 14.794,0 m); il piano indica 'Molokini Crater' (e30989ed, 20.6325, -156.4962) = keeper
- **Regioni:** United States / Hawaii · **Paesi:** US

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | e30989ed | Molokini Crater | opendivemap | United States / US | 20.6325, -156.4962 | 6/0 | 3 | 12 | 21 | ★ keeper, ◆ medoide |
| 2 | daa006dc | Molokini Crater | scubaboard | Hawaii / US | 20.5, -156.483333 | 2/0 | 2 | 12 | 8 | tonda 2dp |

Distanze: “Molokini Crater”↔“Molokini Crater” 14.794,1 m

### R041 · C-216 · LA CITADELLE — diametro 8,54 km, dist 8542,8 m – 8542,8 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`); regioni diverse (stringhe) (`multiple_regions`); paesi diversi (`multiple_countries`)
- **FK totali cluster:** fkW 26 · sightings 7 · dive_logs 0 · stats 5 · climate 24 · righe 2
- **Keeper suggerito ★:** 'LA CITADELLE' (1f8c9bcf, opendivemap, fkW 26, verified=false, completezza 2/3, 14.8091, -61.2288)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 8543,0 m); il piano indica 'Citadelle' (e2e8d02a, 14.745, -61.185) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** France / Martinique · **Paesi:** FR, MQ

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 1f8c9bcf | LA CITADELLE | opendivemap | France / FR | 14.8091, -61.2288 | 7/0 | 5 | 12 | 26 | ★ keeper |
| 2 | e2e8d02a | Citadelle | scubaboard | Martinique / MQ | 14.745, -61.185 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Citadelle”↔“LA CITADELLE” 8542,8 m

### R042 · C-192 · Cathedral II — diametro 6,66 km, dist 6656,5 m – 6656,5 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 26 · sightings 7 · dive_logs 0 · stats 5 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Cathedral II' (94ba58ea, opendivemap, fkW 26, verified=false, completezza 2/3, 20.7303, -156.9216)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 6657,0 m); il piano indica 'Cathedral II' (94ba58ea, 20.7303, -156.9216) = keeper
- **Regioni:** United States / Hawaii · **Paesi:** US

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 94ba58ea | Cathedral II | opendivemap | United States / US | 20.7303, -156.9216 | 7/0 | 5 | 12 | 26 | ★ keeper, ◆ medoide |
| 2 | 4e8c4b9f | Cathedrals | scubaboard | Hawaii / US | 20.751138, -156.861591 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Cathedral II”↔“Cathedrals” 6656,5 m

### R043 · C-199 · Miniliths — diametro 7,15 km, dist 7153,1 m – 7153,1 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 25 · sightings 8 · dive_logs 0 · stats 1 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Miniliths' (b17d0aa5, opendivemap, fkW 25, verified=false, completezza 2/3, -10.2003, 40.2132)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 7153,0 m); il piano indica 'Monoliths' (c55101b1, -10.2284, 40.1544) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Tanzania · **Paesi:** TZ

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | b17d0aa5 | Miniliths | opendivemap | Tanzania / TZ | -10.2003, 40.2132 | 8/0 | 1 | 12 | 25 | ★ keeper |
| 2 | c55101b1 | Monoliths | opendivemap | Tanzania / TZ | -10.2284, 40.1544 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Monoliths”↔“Miniliths” 7153,1 m

### R044 · C-168 · Kichafi — diametro 13,10 km, dist 1488,9 m – 13.101,0 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 25 · sightings 7 · dive_logs 0 · stats 4 · climate 36 · righe 3
- **Keeper suggerito ★:** 'Kichafi' (74688e43, opendivemap, fkW 14, verified=false, completezza 2/3, -5.7381, 39.3338)
- **Medoide ◆:** 'Kichwani' (043b57c3, -5.8299, 39.3843, somma distanze 13.125,0 m) — **≠ keeper: coordinata da scegliere a mano**
- **Regioni:** Tanzania / Kaskazini-Unguja · **Paesi:** TZ
- **Conflitti attributi:** depth_max range 13 m (>10 m)

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 74688e43 | Kichafi | opendivemap | Tanzania / TZ | -5.7381, 39.3338 | 4/0 | 2 | 12 | 14 | ★ keeper |
| 2 | 043b57c3 | Kichwani | opendivemap | Tanzania / TZ | -5.8299, 39.3843 | 3/0 | 2 | 12 | 11 | ◆ medoide |
| 3 | 96ed9d52 | Kichuani | scubaspot | Kaskazini-Unguja / TZ | -5.84019999999989, 39.3929000000021 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Kichuani”↔“Kichwani” 1488,9 m · “Kichuani”↔“Kichafi” 13.101,0 m · “Kichwani”↔“Kichafi” 11.636,5 m

### R045 · C-107 · Banc Louis — diametro 10,01 km, dist 10.005,7 m – 10.005,7 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 24 · sightings 6 · dive_logs 0 · stats 6 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Banc Louis' (bd4d387e, opendivemap, fkW 24, verified=false, completezza 1/3, -13.3131, 48.1399)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 10.006,0 m); il piano indica 'Banc Louis' (bd4d387e, -13.3131, 48.1399) = keeper
- **Regioni:** Madagascar / Diana · **Paesi:** MG

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | bd4d387e | Banc Louis | opendivemap | Madagascar / MG | -13.3131, 48.1399 | 6/0 | 6 | 12 | 24 | ★ keeper, ◆ medoide |
| 2 | 0bc3b2fb | Banc Louis | scubaboard | Diana / MG | -13.287216, 48.051345 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Banc Louis”↔“Banc Louis” 10.005,7 m

### R046 · C-308 · Tuticorin Oasis — diametro 9,01 km, dist 9008,4 m – 9008,4 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 24 · sightings 6 · dive_logs 0 · stats 6 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Tuticorin Oasis' (0a9de5c2, scubaspot, fkW 24, verified=false, completezza 2/3, 8.84950000000005, 78.2287000000028)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 9008,0 m); il piano indica 'Oasis, Tuticorin' (b56063bf, 8.92550000000005, 78.2571000000028) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Tamil Nadu · **Paesi:** IN

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 0a9de5c2 | Tuticorin Oasis | scubaspot | Tamil Nadu / IN | 8.84950000000005, 78.2287000000028 | 6/0 | 6 | 12 | 24 | ★ keeper |
| 2 | b56063bf | Oasis, Tuticorin | scubaspot | Tamil Nadu / IN | 8.92550000000005, 78.2571000000028 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Oasis, Tuticorin”↔“Tuticorin Oasis” 9008,4 m

### R047 · C-131 · Vapor Bahia — diametro 17,58 km, dist 13.990,1 m – 17.578,8 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`); paesi diversi (`multiple_countries`)
- **FK totali cluster:** fkW 23 · sightings 6 · dive_logs 0 · stats 5 · climate 36 · righe 3
- **Keeper suggerito ★:** 'Vapor Bahia' (c41b39ec, scubaspot, fkW 16, verified=false, completezza 2/3, -7.73409999999998, -34.737099999998)
- **Medoide ◆:** 'Vapor Bahia' (34a5ca02, -7.6634, -34.6077, somma distanze 30.273,0 m) — **≠ keeper: coordinata da scegliere a mano**
- **Regioni:** Pernambuco / United States · **Paesi:** BR, US

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | c41b39ec | Vapor Bahia | scubaspot | Pernambuco / BR | -7.73409999999998, -34.737099999998 | 4/0 | 4 | 12 | 16 | ★ keeper |
| 2 | 34a5ca02 | Vapor Bahia | opendivemap | United States / US | -7.6634, -34.6077 | 2/0 | 1 | 12 | 7 | ◆ medoide |
| 3 | 487f02bf | Vapor Bahia | scubaboard | Pernambuco / BR | -7.579767, -34.702533 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Vapor Bahia”↔“Vapor Bahia” 13.990,1 m · “Vapor Bahia”↔“Vapor Bahia” 17.578,8 m · “Vapor Bahia”↔“Vapor Bahia” 16.282,5 m

### R048 · C-3 · Habili Ali — diametro 11,29 km, dist 2025,6 m – 11.289,8 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 23 · sightings 6 · dive_logs 0 · stats 5 · climate 36 · righe 3
- **Keeper suggerito ★:** 'Habili Ali' (383c1026, overpass, fkW 15, verified=false, completezza 2/3, 23.4175138, 35.9872198)
- **Medoide ◆:** 'Habili Ali' (383c1026, 23.4175138, 35.9872198, somma distanze 11.290,0 m) — coincide col keeper
- **Regioni:** Red Sea / Al Bahr al Ahmar · **Paesi:** EG

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 383c1026 | Habili Ali | overpass | Red Sea / EG | 23.4175138, 35.9872198 | 4/0 | 3 | 12 | 15 | ★ keeper, ◆ medoide |
| 2 | 65717916 | Habili Ali | overpass | Red Sea / EG | 23.3994861, 35.984371 | 2/0 | 2 | 12 | 8 |  |
| 3 | c24320ab | Habili Ali | scuba_guide | Al Bahr al Ahmar / EG | 23.5, 36 | 0/0 | 0 | 12 | 0 | tonda 2dp |

Distanze: “Habili Ali”↔“Habili Ali” 2025,6 m · “Habili Ali”↔“Habili Ali” 11.289,8 m · “Habili Ali”↔“Habili Ali” 9264,2 m

### R049 · C-84 · Sakatia reef — diametro 8,55 km, dist 8550,7 m – 8550,7 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 23 · sightings 6 · dive_logs 0 · stats 5 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Sakatia reef' (cd8a164c, opendivemap, fkW 23, verified=false, completezza 2/3, -13.3227, 48.1496)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 8551,0 m); il piano indica 'Sakatia reef' (cd8a164c, -13.3227, 48.1496) = keeper
- **Regioni:** Madagascar / Diana · **Paesi:** MG
- **Conflitti attributi:** depth_max range 14 m (>10 m)

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | cd8a164c | Sakatia reef | opendivemap | Madagascar / MG | -13.3227, 48.1496 | 6/0 | 5 | 12 | 23 | ★ keeper, ◆ medoide |
| 2 | c6533f1b | Sakatia Reef | scubaspot | Diana / MG | -13.3012999999999, 48.0737000000022 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Sakatia reef”↔“Sakatia Reef” 8550,7 m

### R050 · C-74 · Um El Sheikh — diametro 8,00 km, dist 7997,6 m – 7997,6 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 22 · sightings 6 · dive_logs 0 · stats 4 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Um El Sheikh' (edfa3d19, overpass, fkW 22, verified=false, completezza 2/3, 24.3127291, 35.3990704)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 7998,0 m); il piano indica 'Um El Sheikh' (edfa3d19, 24.3127291, 35.3990704) = keeper
- **Regioni:** Red Sea / Al Bahr al Ahmar · **Paesi:** EG
- **Conflitti attributi:** depth_max range 12 m (>10 m)

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | edfa3d19 | Um El Sheikh | overpass | Red Sea / EG | 24.3127291, 35.3990704 | 6/0 | 4 | 12 | 22 | ★ keeper, ◆ medoide |
| 2 | 519d748b | Um El Sheikh | scubaspot | Al Bahr al Ahmar / EG | 24.2425000000001, 35.4161000000021 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Um El Sheikh”↔“Um El Sheikh” 7997,6 m

### R051 · C-169 · Abu Dabab Garden — diametro 5,52 km, dist 1722,8 m – 5524,0 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 21 · sightings 6 · dive_logs 0 · stats 3 · climate 36 · righe 3
- **Keeper suggerito ★:** 'Abu Dabab Garden' (d2561a10, scubaspot, fkW 17, verified=false, completezza 2/3, 25.3345000000001, 34.744700000002)
- **Medoide ◆:** 'Abu Dabab IV' (b3478969, 25.34007, 34.794731, somma distanze 6789,0 m) — **≠ keeper: coordinata da scegliere a mano**
- **Regioni:** Al Bahr al Ahmar · **Paesi:** EG

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | d2561a10 | Abu Dabab Garden | scubaspot | Al Bahr al Ahmar / EG | 25.3345000000001, 34.744700000002 | 5/0 | 2 | 12 | 17 | ★ keeper |
| 2 | b3478969 | Abu Dabab IV | scubaboard | Al Bahr al Ahmar / EG | 25.34007, 34.794731 | 1/0 | 1 | 12 | 4 | ◆ medoide |
| 3 | 3b74ce56 | Abu Dabab VI | scubaboard | Al Bahr al Ahmar / EG | 25.324986, 34.798645 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Abu Dabab IV”↔“Abu Dabab VI” 1722,8 m · “Abu Dabab IV”↔“Abu Dabab Garden” 5066,0 m · “Abu Dabab VI”↔“Abu Dabab Garden” 5524,0 m

### R052 · C-237 · Johann Faulbaum — diametro 12,23 km, dist 12.230,9 m – 12.230,9 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 20 · sightings 5 · dive_logs 0 · stats 5 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Johann Faulbaum' (0d931f60, scubaboard, fkW 20, verified=false, completezza 2/3, 69.793187, 30.40741)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 12.231,0 m); il piano indica 'Johann Faulbaum' (0d931f60, 69.793187, 30.40741) = keeper
- **Regioni:** Finnmark · **Paesi:** NO

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 0d931f60 | Johann Faulbaum | scubaboard | Finnmark / NO | 69.793187, 30.40741 | 5/0 | 5 | 12 | 20 | ★ keeper, ◆ medoide |
| 2 | 05c65e1a | DS Johann Faulbaum | scubaboard | Finnmark / NO | 69.683685, 30.43745 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Johann Faulbaum”↔“DS Johann Faulbaum” 12.230,9 m

### R053 · C-179 · Shaab Sheer — diametro 5,61 km, dist 5612,0 m – 5612,0 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 20 · sightings 5 · dive_logs 0 · stats 5 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Shaab Sheer' (82f32c80, overpass, fkW 20, verified=false, completezza 2/3, 26.6573803, 34.0487575)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 5612,0 m); il piano indica 'Shaab Shehr' (e6ed8f98, 26.6340000000001, 34.098800000002) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Red Sea / Al Bahr al Ahmar · **Paesi:** EG
- **Conflitti attributi:** depth_max range 23 m (>10 m)

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 82f32c80 | Shaab Sheer | overpass | Red Sea / EG | 26.6573803, 34.0487575 | 5/0 | 5 | 12 | 20 | ★ keeper |
| 2 | e6ed8f98 | Shaab Shehr | scubaspot | Al Bahr al Ahmar / EG | 26.6340000000001, 34.098800000002 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Shaab Shehr”↔“Shaab Sheer” 5612,0 m

### R054 · C-148 · Mérouville — diametro 17,95 km, dist 17.954,2 m – 17.954,2 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`); paesi diversi (`multiple_countries`)
- **FK totali cluster:** fkW 19 · sightings 5 · dive_logs 0 · stats 4 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Mérouville' (8894c304, scubaspot, fkW 19, verified=false, completezza 2/3, 41.2045000000002, 9.16460000000199)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 17.954,0 m); il piano indica 'Mérouville' (f969010b, 41.343116, 9.274778) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Olbia-Tempio / Corse-du-Sud · **Paesi:** IT, FR

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 8894c304 | Mérouville | scubaspot | Olbia-Tempio / IT | 41.2045000000002, 9.16460000000199 | 5/0 | 4 | 12 | 19 | ★ keeper |
| 2 | f969010b | Mérouville | scubaboard | Corse-du-Sud / FR | 41.343116, 9.274778 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Mérouville”↔“Mérouville” 17.954,2 m

### R055 · C-33 · Paradise Reef — diametro 5,31 km, dist 5309,5 m – 5309,5 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 19 · sightings 5 · dive_logs 0 · stats 4 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Paradise Reef' (d29f6fe5, overpass, fkW 19, verified=false, completezza 2/3, 23.6284921, 35.8220587)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 5309,0 m); il piano indica 'Paradise Reef' (e48e0c2d, 23.5879000000001, 35.8495000000022) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Red Sea / Al Bahr al Ahmar · **Paesi:** EG
- **Conflitti attributi:** depth_max range 13 m (>10 m)

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | d29f6fe5 | Paradise Reef | overpass | Red Sea / EG | 23.6284921, 35.8220587 | 5/0 | 4 | 12 | 19 | ★ keeper |
| 2 | e48e0c2d | Paradise Reef | scubaspot | Al Bahr al Ahmar / EG | 23.5879000000001, 35.8495000000022 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Paradise Reef”↔“Paradise Reef” 5309,5 m

### R056 · C-68 · Cardona — diametro 7,68 km, dist 7676,3 m – 7676,3 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 18 · sightings 5 · dive_logs 0 · stats 3 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Cardona' (8034859f, opendivemap, fkW 18, verified=false, completezza 1/3, 20.4078, -87.0195)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 7676,0 m); il piano indica 'Cardona' (f00889ba, 20.342695, -87.043991) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Mexico / caribbean · **Paesi:** MX
- **Conflitti attributi:** depth_max range 11 m (>10 m)

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 8034859f | Cardona | opendivemap | Mexico / MX | 20.4078, -87.0195 | 5/0 | 3 | 12 | 18 | ★ keeper |
| 2 | f00889ba | Cardona | overpass | caribbean / MX | 20.342695, -87.043991 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Cardona”↔“Cardona” 7676,3 m

### R057 · C-110 · Cara a Cara — diametro 10,36 km, dist 10.357,6 m – 10.357,6 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 17 · sightings 5 · dive_logs 0 · stats 2 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Cara a Cara' (eeffca93, opendivemap, fkW 13, verified=false, completezza 2/3, 16.2874, -86.5201)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 10.358,0 m); il piano indica 'Cara a Cara' (eeffca93, 16.2874, -86.5201) = keeper
- **Regioni:** Honduras / Islas de la Bahía · **Paesi:** HN

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | eeffca93 | Cara a Cara | opendivemap | Honduras / HN | 16.2874, -86.5201 | 4/0 | 1 | 12 | 13 | ★ keeper, ◆ medoide |
| 2 | 6e31ea50 | Cara a Cara | scuba_guide | Islas de la Bahía / HN | 16.34, -86.44 | 1/0 | 1 | 12 | 4 | tonda 2dp |

Distanze: “Cara a Cara”↔“Cara a Cara” 10.357,6 m

### R058 · C-274 · SS Levanzo — diametro 21,16 km, dist 21.161,1 m – 21.161,1 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`); regioni diverse (stringhe) (`multiple_regions`); paesi diversi (`multiple_countries`)
- **FK totali cluster:** fkW 16 · sightings 5 · dive_logs 0 · stats 1 · climate 24 · righe 2
- **Keeper suggerito ★:** 'SS Levanzo' (6e54202f, overpass, fkW 16, verified=false, completezza 2/3, 22.1040364, 36.8826982)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 21.161,0 m); il piano indica 'SS Levanzo' (6e54202f, 22.1040364, 36.8826982) = keeper
- **Regioni:** Red Sea / Red Sea State · **Paesi:** EG, SD
- **Conflitti attributi:** depth_max range 23 m (>10 m)

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 6e54202f | SS Levanzo | overpass | Red Sea / EG | 22.1040364, 36.8826982 | 5/0 | 1 | 12 | 16 | ★ keeper, ◆ medoide |
| 2 | 5ab8142e | Levanzo | overpass | Red Sea State / SD | 21.9877615, 37.0452371 | 0/0 | 0 | 12 | 0 |  |

Distanze: “SS Levanzo”↔“Levanzo” 21.161,1 m

### R059 · C-280 · Mermaid Reef — diametro 24,28 km, dist 24.283,9 m – 24.283,9 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 16 · sightings 4 · dive_logs 0 · stats 4 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Mermaid Reef' (e72a5ae6, opendivemap, fkW 12, verified=false, completezza 2/3, 19.2858, -81.3922)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 24.284,0 m); il piano indica 'Mermaid Reef' (e72a5ae6, 19.2858, -81.3922) = keeper
- **Regioni:** Cayman Islands · **Paesi:** KY
- **Conflitti attributi:** depth_max range 11 m (>10 m)

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | e72a5ae6 | Mermaid Reef | opendivemap | Cayman Islands / KY | 19.2858, -81.3922 | 3/0 | 3 | 12 | 12 | ★ keeper, ◆ medoide |
| 2 | dfc406c7 | Mermaids Reef | scubaspot | Cayman Islands / KY | 19.3509, -81.1712999999989 | 1/0 | 1 | 12 | 4 |  |

Distanze: “Mermaid Reef”↔“Mermaids Reef” 24.283,9 m

### R060 · C-114 · Fam Slope — diametro 10,71 km, dist 10.705,4 m – 10.705,4 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 16 · sightings 4 · dive_logs 0 · stats 4 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Fam Slope' (8c7ce31b, opendivemap, fkW 16, verified=false, completezza 2/3, -0.6841, 130.2763)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 10.705,0 m); il piano indica 'Fam Slope' (bf36e6cb, -0.588016, 130.28238) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Indonesia / Papua Barat · **Paesi:** ID

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 8c7ce31b | Fam Slope | opendivemap | Indonesia / ID | -0.6841, 130.2763 | 4/0 | 4 | 12 | 16 | ★ keeper |
| 2 | bf36e6cb | Fam Slope | scubaboard | Papua Barat / ID | -0.588016, 130.28238 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Fam Slope”↔“Fam Slope” 10.705,4 m

### R061 · C-57 · Tormentos Reef — diametro 6,78 km, dist 6780,3 m – 6780,3 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 15 · sightings 4 · dive_logs 0 · stats 3 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Tormentos Reef' (1189233d, opendivemap, fkW 15, verified=false, completezza 2/3, 20.4283, -87.0139)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 6780,0 m); il piano indica 'Tormentos Reef' (6afe9a0d, 20.373273, -87.04193) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Mexico / caribbean · **Paesi:** MX
- **Conflitti attributi:** depth_max range 12 m (>10 m)

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 1189233d | Tormentos Reef | opendivemap | Mexico / MX | 20.4283, -87.0139 | 4/0 | 3 | 12 | 15 | ★ keeper |
| 2 | 6afe9a0d | Tormentos Reef | overpass | caribbean / MX | 20.373273, -87.04193 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Tormentos Reef”↔“Tormentos Reef” 6780,3 m

### R062 · C-296 · London Bridge — diametro 6,55 km, dist 6548,8 m – 6548,8 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 15 · sightings 4 · dive_logs 0 · stats 3 · climate 24 · righe 2
- **Keeper suggerito ★:** 'London Bridge' (b6f93808, scubaboard, fkW 15, verified=false, completezza 2/3, 11.3, -60.51)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 6549,0 m); il piano indica 'London Bridge Rock' (ba4f4f24, 11.3542, -60.533499999998) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Eastern Tobago · **Paesi:** TT

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | b6f93808 | London Bridge | scubaboard | Eastern Tobago / TT | 11.3, -60.51 | 4/0 | 3 | 12 | 15 | ★ keeper, tonda 2dp |
| 2 | ba4f4f24 | London Bridge Rock | scubaspot | Eastern Tobago / TT | 11.3542, -60.533499999998 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “London Bridge Rock”↔“London Bridge” 6548,8 m

### R063 · C-14 · Manta Sandy — diametro 5,93 km, dist 3250,9 m – 5926,8 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 15 · sightings 4 · dive_logs 0 · stats 3 · climate 36 · righe 3
- **Keeper suggerito ★:** 'Manta Sandy' (f9aea17e, opendivemap, fkW 15, verified=false, completezza 1/3, -0.581, 130.54)
- **Medoide ◆:** 'Manta Sandy' (f9aea17e, -0.581, 130.54, somma distanze 6531,0 m) — coincide col keeper
- **Regioni:** Indonesia / Papua Barat · **Paesi:** ID
- **Conflitti attributi:** depth_max range 12 m (>10 m)

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | f9aea17e | Manta Sandy | opendivemap | Indonesia / ID | -0.581, 130.54 | 4/0 | 3 | 12 | 15 | ★ keeper, ◆ medoide, tonda 2dp |
| 2 | 4f3d771c | Manta Sandy | scubaspot | Papua Barat / ID | -0.591199999999983, 130.567400000004 | 0/0 | 0 | 12 | 0 |  |
| 3 | f6ae88c8 | Manta Sandy | scubaboard | Papua Barat / ID | -0.553268, 130.529953 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Manta Sandy”↔“Manta Sandy” 3250,9 m · “Manta Sandy”↔“Manta Sandy” 3279,8 m · “Manta Sandy”↔“Manta Sandy” 5926,8 m

### R064 · C-291 · Mangrove Point Gawana — diametro 5,88 km, dist 5878,5 m – 5878,5 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 14 · sightings 4 · dive_logs 0 · stats 2 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Mangrove Point Gawana' (8d2a08d6, opendivemap, fkW 14, verified=false, completezza 1/3, -8.1389, 114.5426)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 5879,0 m); il piano indica 'Mangrove Point' (fc48736f, -8.097874, 114.508919) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Indonesia / Bali · **Paesi:** ID
- **Conflitti attributi:** depth_max range 12 m (>10 m)

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 8d2a08d6 | Mangrove Point Gawana | opendivemap | Indonesia / ID | -8.1389, 114.5426 | 4/0 | 2 | 12 | 14 | ★ keeper |
| 2 | fc48736f | Mangrove Point | scubaboard | Bali / ID | -8.097874, 114.508919 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Mangrove Point”↔“Mangrove Point Gawana” 5878,5 m

### R065 · C-320 · Elphinstone Reef Sud — diametro 12,55 km, dist 12.551,3 m – 12.551,3 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 13 · sightings 4 · dive_logs 0 · stats 1 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Elphinstone Reef Sud' (3b918311, scubaboard, fkW 13, verified=false, completezza 2/3, 25.306717, 34.862367)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 12.551,0 m); il piano indica 'Elphinstone Reef Sud' (3b918311, 25.306717, 34.862367) = keeper
- **Regioni:** Al Bahr al Ahmar · **Paesi:** EG

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 3b918311 | Elphinstone Reef Sud | scubaboard | Al Bahr al Ahmar / EG | 25.306717, 34.862367 | 4/0 | 1 | 12 | 13 | ★ keeper, ◆ medoide |
| 2 | 1cad49e4 | Elphinstone Reef | scubaspot | Al Bahr al Ahmar / EG | 25.3515000000001, 34.9770000000021 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Elphinstone Reef Sud”↔“Elphinstone Reef” 12.551,3 m

### R066 · C-282 · C-53 Wreck, Felipe Xicotencatl — diametro 11,14 km, dist 1446,3 m – 11.137,8 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 13 · sightings 4 · dive_logs 0 · stats 1 · climate 36 · righe 3
- **Keeper suggerito ★:** 'C-53 Wreck, Felipe Xicotencatl' (a7027f26, scubaspot, fkW 13, verified=false, completezza 2/3, 20.5251, -86.9603999999994)
- **Medoide ◆:** 'C-53 Felipe Xicotencatl' (b781b39e, 20.44275, -87.000278, somma distanze 11.501,0 m) — **≠ keeper: coordinata da scegliere a mano**
- **Regioni:** Quintana Roo / Mexico · **Paesi:** MX

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | a7027f26 | C-53 Wreck, Felipe Xicotencatl | scubaspot | Quintana Roo / MX | 20.5251, -86.9603999999994 | 4/0 | 1 | 12 | 13 | ★ keeper |
| 2 | ca2910c3 | Felipe Xicotencatl C-53 Wreck | opendivemap | Mexico / MX | 20.438, -87.0132 | 0/0 | 0 | 12 | 0 |  |
| 3 | b781b39e | C-53 Felipe Xicotencatl | scuba_guide | Quintana Roo / MX | 20.44275, -87.000278 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Felipe Xicotencatl C-53 Wreck”↔“C-53 Felipe Xicotencatl” 1446,3 m · “Felipe Xicotencatl C-53 Wreck”↔“C-53 Wreck, Felipe Xicotencatl” 11.137,8 m · “C-53 Felipe Xicotencatl”↔“C-53 Wreck, Felipe Xicotencatl” 10.055,0 m

### R067 · C-157 · Secret Bay — diametro 20,35 km, dist 20.352,4 m – 20.352,4 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 12 · sightings 3 · dive_logs 0 · stats 3 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Secret Bay' (b16df66a, scubaspot, fkW 8, verified=false, completezza 2/3, 13.6904, 120.903300000003)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 20.352,0 m); il piano indica 'Secret Bay' (b16df66a, 13.6904, 120.903300000003) = keeper
- **Regioni:** Batangas / Mindoro Oriental · **Paesi:** PH
- **Conflitti attributi:** depth_max range 12 m (>10 m)

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | b16df66a | Secret Bay | scubaspot | Batangas / PH | 13.6904, 120.903300000003 | 2/0 | 2 | 12 | 8 | ★ keeper, ◆ medoide |
| 2 | 2a812cd7 | Secret Bay | divemap | Mindoro Oriental / PH | 13.5167767, 120.962906 | 1/0 | 1 | 12 | 4 |  |

Distanze: “Secret Bay”↔“Secret Bay” 20.352,4 m

### R068 · C-121 · Lionfish Wall — diametro 16,85 km, dist 6362,3 m – 16.850,0 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 12 · sightings 3 · dive_logs 0 · stats 3 · climate 36 · righe 3
- **Keeper suggerito ★:** 'Lionfish Wall' (af4c6a8c, scubaspot, fkW 8, verified=false, completezza 2/3, 9.41740000000002, 138.038900000004)
- **Medoide ◆:** 'Lionfish Wall' (fead61a5, 9.51, 138.09, somma distanze 18.086,0 m) — **≠ keeper: coordinata da scegliere a mano**
- **Regioni:** Yap · **Paesi:** FM

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | af4c6a8c | Lionfish Wall | scubaspot | Yap / FM | 9.41740000000002, 138.038900000004 | 2/0 | 2 | 12 | 8 | ★ keeper |
| 2 | 9798a625 | Wy Lionfish Wall | dive_map_vision | Yap / FM | 9.52645873259327, 138.145564569261 | 1/0 | 1 | 12 | 4 |  |
| 3 | fead61a5 | Lionfish Wall | scubaboard | Yap / FM | 9.51, 138.09 | 0/0 | 0 | 12 | 0 | ◆ medoide, tonda 2dp |

Distanze: “Lionfish Wall”↔“Lionfish Wall” 11.723,2 m · “Lionfish Wall”↔“Wy Lionfish Wall” 6362,3 m · “Lionfish Wall”↔“Wy Lionfish Wall” 16.850,0 m

### R069 · C-259 · Mainit — diametro 16,58 km, dist 16.575,2 m – 16.575,2 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 12 · sightings 3 · dive_logs 0 · stats 3 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Mainit' (9a5c4e42, dive_site, fkW 12, verified=false, completezza 2/3, 13.6856022181076, 120.89638710022)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 16.575,0 m); il piano indica 'Mabini' (f25c027a, 13.6558, 121.046700000003) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Batangas · **Paesi:** PH

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 9a5c4e42 | Mainit | dive_site | Batangas / PH | 13.6856022181076, 120.89638710022 | 3/0 | 3 | 12 | 12 | ★ keeper |
| 2 | f25c027a | Mabini | scubaspot | Batangas / PH | 13.6558, 121.046700000003 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Mabini”↔“Mainit” 16.575,2 m

### R070 · C-304 · Green Bay, Protaras — diametro 8,64 km, dist 8635,1 m – 8635,1 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 12 · sightings 3 · dive_logs 0 · stats 3 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Green Bay, Protaras' (b523398d, divemap, fkW 12, verified=true, completezza 2/3, 35.00051, 34.06777)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 8635,0 m); il piano indica 'Green Bay, Protaras' (b523398d, 35.00051, 34.06777) = keeper
- **Regioni:** Famagusta / Northern Cyprus · **Paesi:** CY
- **Conflitti attributi:** depth_max range 15 m (>10 m)

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | b523398d | Green Bay, Protaras | divemap | Famagusta / CY | 35.00051, 34.06777 | 3/0 | 3 | 12 | 12 | ★ keeper, ◆ medoide |
| 2 | 855f84e5 | Green Bay | scubaspot | Northern Cyprus / CY | 35.0629000000001, 34.011300000002 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Green Bay, Protaras”↔“Green Bay” 8635,1 m

### R071 · C-73 · Abu Kafan — diametro 7,96 km, dist 568,5 m – 7956,3 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 12 · sightings 3 · dive_logs 0 · stats 3 · climate 36 · righe 3
- **Keeper suggerito ★:** 'Abu Kafan' (2cdd33f0, overpass, fkW 12, verified=false, completezza 2/3, 26.6556512, 34.1076488)
- **Medoide ◆:** 'Abu Kefan' (5ad7e0e0, 26.655878, 34.113364, somma distanze 8460,0 m) — **≠ keeper: coordinata da scegliere a mano**
- **Regioni:** Red Sea / Al Bahr al Ahmar · **Paesi:** EG

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 2cdd33f0 | Abu Kafan | overpass | Red Sea / EG | 26.6556512, 34.1076488 | 3/0 | 3 | 12 | 12 | ★ keeper |
| 2 | 996f6dd0 | Abu Kefan | dive_site | Al Bahr al Ahmar / EG | 26.7267997114433, 34.116153717041 | 0/0 | 0 | 12 | 0 |  |
| 3 | 5ad7e0e0 | Abu Kefan | scubaboard | Al Bahr al Ahmar / EG | 26.655878, 34.113364 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Abu Kefan”↔“Abu Kefan” 7891,0 m · “Abu Kefan”↔“Abu Kafan” 7956,3 m · “Abu Kefan”↔“Abu Kafan” 568,5 m

### R072 · C-66 · Shark Junction — diametro 7,31 km, dist 7305,3 m – 7305,3 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 12 · sightings 3 · dive_logs 0 · stats 3 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Shark Junction' (34c58a9e, scubaspot, fkW 8, verified=false, completezza 2/3, 26.5419, -78.5573999999987)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 7305,0 m); il piano indica 'Shark Junction' (9dec81a5, 26.503117, -78.616667) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** West Grand Bahama / City of Freeport · **Paesi:** BS

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 34c58a9e | Shark Junction | scubaspot | West Grand Bahama / BS | 26.5419, -78.5573999999987 | 2/0 | 2 | 12 | 8 | ★ keeper |
| 2 | 9dec81a5 | Shark Junction | scubaboard | City of Freeport / BS | 26.503117, -78.616667 | 1/0 | 1 | 12 | 4 | ◆ medoide |

Distanze: “Shark Junction”↔“Shark Junction” 7305,3 m

### R073 · C-194 · Massif De Roses — diametro 6,87 km, dist 6870,2 m – 6870,2 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 12 · sightings 3 · dive_logs 0 · stats 3 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Massif De Roses' (ea363a05, scubaspot, fkW 12, verified=false, completezza 2/3, -23.1324999999999, 43.5951000000022)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 6870,0 m); il piano indica 'Massif De Roses' (ea363a05, -23.1324999999999, 43.5951000000022) = keeper
- **Regioni:** Atsimo-Andrefana · **Paesi:** MG

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | ea363a05 | Massif De Roses | scubaspot | Atsimo-Andrefana / MG | -23.1324999999999, 43.5951000000022 | 3/0 | 3 | 12 | 12 | ★ keeper, ◆ medoide |
| 2 | 6230f56b | Massif des roses | scubaboard | Atsimo-Andrefana / MG | -23.076233, 43.56735 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Massif De Roses”↔“Massif des roses” 6870,2 m

### R074 · C-1 · Ngemelis Wall — diametro 5,71 km, dist 1768,4 m – 5711,3 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 12 · sightings 3 · dive_logs 0 · stats 3 · climate 36 · righe 3
- **Keeper suggerito ★:** 'Ngemelis Wall' (fcb6423f, scubaspot, fkW 12, verified=false, completezza 2/3, 7.10230000000002, 134.252200000004)
- **Medoide ◆:** 'Ngemelis Wall' (fcb6423f, 7.10230000000002, 134.252200000004, somma distanze 6133,0 m) — coincide col keeper
- **Regioni:** Peleliu · **Paesi:** PW

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | fcb6423f | Ngemelis Wall | scubaspot | Peleliu / PW | 7.10230000000002, 134.252200000004 | 3/0 | 3 | 12 | 12 | ★ keeper, ◆ medoide |
| 2 | e5055fa1 | Ngemelis Wall | dive_map_vision | Peleliu / PW | 7.1136382, 134.2409612 | 0/0 | 0 | 12 | 0 |  |
| 3 | 6035e76c | Ngedebus Wall | scubaspot | Peleliu / PW | 7.06310000000002, 134.250200000004 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Ngemelis Wall”↔“Ngemelis Wall” 1768,4 m · “Ngemelis Wall”↔“Ngedebus Wall” 4364,4 m · “Ngemelis Wall”↔“Ngedebus Wall” 5711,3 m

### R075 · C-178 · Medan — diametro 5,59 km, dist 5594,1 m – 5594,1 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 12 · sightings 3 · dive_logs 0 · stats 3 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Medan' (db6dc369, scubaboard, fkW 12, verified=false, completezza 2/3, -8.737828, 115.890999)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 5594,0 m); il piano indica 'Medan' (db6dc369, -8.737828, 115.890999) = keeper
- **Regioni:** Nusa Tenggara Barat · **Paesi:** ID

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | db6dc369 | Medan | scubaboard | Nusa Tenggara Barat / ID | -8.737828, 115.890999 | 3/0 | 3 | 12 | 12 | ★ keeper, ◆ medoide |
| 2 | 1c4a0e83 | Medang | scubaspot | Nusa Tenggara Barat / ID | -8.71949999999996, 115.938400000003 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Medan”↔“Medang” 5594,1 m

### R076 · C-25 · Torpedo Alley — diametro 5,05 km, dist 5046,5 m – 5046,5 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 12 · sightings 3 · dive_logs 0 · stats 3 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Torpedo Alley' (91232715, opendivemap, fkW 12, verified=false, completezza 2/3, -8.7786, 119.6541)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 5046,0 m); il piano indica 'Torpedo Alley' (91232715, -8.7786, 119.6541) = keeper
- **Regioni:** Indonesia / Nusa Tenggara Timur · **Paesi:** ID

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 91232715 | Torpedo Alley | opendivemap | Indonesia / ID | -8.7786, 119.6541 | 3/0 | 3 | 12 | 12 | ★ keeper, ◆ medoide |
| 2 | 1d9f808f | Torpedo Alley | scubaboard | Nusa Tenggara Timur / ID | -8.78, 119.7 | 0/0 | 0 | 12 | 0 | tonda 2dp |

Distanze: “Torpedo Alley”↔“Torpedo Alley” 5046,5 m

### R077 · C-331 · Abu Ramada North — diametro 19,50 km, dist 19.495,7 m – 19.495,7 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 11 · sightings 3 · dive_logs 0 · stats 2 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Abu Ramada North' (c8c68dd8, scuba_guide, fkW 11, verified=false, completezza 3/3, 27.2578957, 33.8116067)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 19.496,0 m); il piano indica 'Abu Ramada North' (c8c68dd8, 27.2578957, 33.8116067) = keeper
- **Regioni:** Al Bahr al Ahmar · **Paesi:** EG

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | c8c68dd8 | Abu Ramada North | scuba_guide | Al Bahr al Ahmar / EG | 27.2578957, 33.8116067 | 3/0 | 2 | 12 | 11 | ★ keeper, ◆ medoide |
| 2 | 6be191a3 | North Abu Ramada | scubaboard | Al Bahr al Ahmar / EG | 27.173658, 33.984516 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Abu Ramada North”↔“North Abu Ramada” 19.495,7 m

### R078 · C-224 · 7 Mile Reef — diametro 9,92 km, dist 9915,4 m – 9915,4 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 11 · sightings 3 · dive_logs 0 · stats 2 · climate 24 · righe 2
- **Keeper suggerito ★:** '7 Mile Reef' (f0579a3c, scubaboard, fkW 11, verified=false, completezza 2/3, -27.452917, 32.7115)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 9915,0 m); il piano indica '7 Mile Reef' (f0579a3c, -27.452917, 32.7115) = keeper
- **Regioni:** KwaZulu-Natal / South Africa · **Paesi:** ZA

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | f0579a3c | 7 Mile Reef | scubaboard | KwaZulu-Natal / ZA | -27.452917, 32.7115 | 3/0 | 2 | 12 | 11 | ★ keeper, ◆ medoide |
| 2 | 3d2ce4fc | 7 Miles Reef | opendivemap | South Africa / ZA | -27.3901, 32.7828 | 0/0 | 0 | 12 | 0 |  |

Distanze: “7 Mile Reef”↔“7 Miles Reef” 9915,4 m

### R079 · C-34 · Antons — diametro 5,32 km, dist 5324,5 m – 5324,5 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 11 · sightings 3 · dive_logs 0 · stats 2 · climate 12 · righe 2
- **Keeper suggerito ★:** 'Antons' (04c897df, opendivemap, fkW 11, verified=false, completezza 2/3, -27.5327, 32.6821)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 5324,0 m); il piano indica 'Antons' (1ced9e4d, -27.5326999999999, 32.628100000002) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** South Africa / KwaZulu-Natal · **Paesi:** ZA
- **Conflitti attributi:** depth_max range 14 m (>10 m)

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 04c897df | Antons | opendivemap | South Africa / ZA | -27.5327, 32.6821 | 3/0 | 2 | 12 | 11 | ★ keeper |
| 2 | 1ced9e4d | Antons | scubaspot | KwaZulu-Natal / ZA | -27.5326999999999, 32.628100000002 | 0/0 | 0 | 0 | 0 | ◆ medoide |

Distanze: “Antons”↔“Antons” 5324,5 m

### R080 · C-217 · Gota Abu Galaua — diametro 8,92 km, dist 8924,9 m – 8924,9 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 10 · sightings 3 · dive_logs 0 · stats 1 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Gota Abu Galaua' (595a5875, overpass, fkW 10, verified=false, completezza 2/3, 27.3145926, 33.8102405)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 8925,0 m); il piano indica 'Gota Abu Galaua' (595a5875, 27.3145926, 33.8102405) = keeper
- **Regioni:** Red Sea / Al Bahr al Ahmar · **Paesi:** EG
- **Conflitti attributi:** depth_max range 27 m (>10 m)

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 595a5875 | Gota Abu Galaua | overpass | Red Sea / EG | 27.3145926, 33.8102405 | 3/0 | 1 | 12 | 10 | ★ keeper, ◆ medoide |
| 2 | 28f05a51 | Gota Abu Galawa | scuba_guide | Al Bahr al Ahmar / EG | 27.2662711188664, 33.8823559391785 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Gota Abu Galaua”↔“Gota Abu Galawa” 8924,9 m

### R081 · C-124 · Gilmaan Wall — diametro 22,97 km, dist 11.263,6 m – 22.970,4 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 8 · sightings 2 · dive_logs 0 · stats 2 · climate 36 · righe 3
- **Keeper suggerito ★:** 'Gilmaan Wall' (b40c83a1, dive_map_vision, fkW 8, verified=false, completezza 3/3, 9.3363167, 138.0041817)
- **Medoide ◆:** 'Gilmaan Wall' (741bfa0e, 9.44070000000002, 138.036100000004, somma distanze 23.387,0 m) — **≠ keeper: coordinata da scegliere a mano**
- **Regioni:** Yap · **Paesi:** FM

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | b40c83a1 | Gilmaan Wall | dive_map_vision | Yap / FM | 9.3363167, 138.0041817 | 2/0 | 2 | 12 | 8 | ★ keeper |
| 2 | 741bfa0e | Gilmaan Wall | scubaspot | Yap / FM | 9.44070000000002, 138.036100000004 | 0/0 | 0 | 12 | 0 | ◆ medoide |
| 3 | 4e21fdec | Gilman Wall | scubaboard | Yap / FM | 9.52, 138.1 | 0/0 | 0 | 12 | 0 | tonda 2dp |

Distanze: “Gilmaan Wall”↔“Gilmaan Wall” 12.123,6 m · “Gilmaan Wall”↔“Gilman Wall” 22.970,4 m · “Gilmaan Wall”↔“Gilman Wall” 11.263,6 m

### R082 · C-269 · Ss Arratoon Apcar — diametro 19,30 km, dist 19.303,1 m – 19.303,1 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 8 · sightings 2 · dive_logs 0 · stats 2 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Ss Arratoon Apcar' (8be87df7, scubaspot, fkW 8, verified=false, completezza 2/3, 25.6056, -79.9035999999987)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 19.303,0 m); il piano indica 'Arratoon Apcar' (f5611a8d, 25.591633, -80.095467) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Florida · **Paesi:** US
- **Conflitti attributi:** depth_max range 24 m (>10 m)

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 8be87df7 | Ss Arratoon Apcar | scubaspot | Florida / US | 25.6056, -79.9035999999987 | 2/0 | 2 | 12 | 8 | ★ keeper |
| 2 | f5611a8d | Arratoon Apcar | scuba_guide | Florida / US | 25.591633, -80.095467 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Arratoon Apcar”↔“Ss Arratoon Apcar” 19.303,1 m

### R083 · C-146 · Washing Machine — diametro 17,07 km, dist 17.074,2 m – 17.074,2 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 8 · sightings 2 · dive_logs 0 · stats 2 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Washing Machine' (d8829fc6, wikivoyage, fkW 8, verified=false, completezza 2/3, 24.69678, -76.81734)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 17.074,0 m); il piano indica 'Washing Machine' (d8829fc6, 24.69678, -76.81734) = keeper
- **Regioni:** the Bahamas / Black Point · **Paesi:** BS
- **Conflitti attributi:** depth_max range 23 m (>10 m)

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | d8829fc6 | Washing Machine | wikivoyage | the Bahamas / BS | 24.69678, -76.81734 | 2/0 | 2 | 12 | 8 | ★ keeper, ◆ medoide |
| 2 | 658485ed | Washing Machine | scubaspot | Black Point / BS | 24.5473, -76.7786999999987 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Washing Machine”↔“Washing Machine” 17.074,2 m

### R084 · C-145 · Teshio Maru — diametro 16,78 km, dist 16.780,6 m – 16.780,6 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 8 · sightings 2 · dive_logs 0 · stats 2 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Teshio Maru' (616980cc, scubaspot, fkW 8, verified=false, completezza 2/3, 7.41660000000002, 134.380600000004)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 16.781,0 m); il piano indica 'Teshio Maru' (67532036, 7.26611083497368, 134.391978214961) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Koror / Rock Islands · **Paesi:** PW

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 616980cc | Teshio Maru | scubaspot | Koror / PW | 7.41660000000002, 134.380600000004 | 2/0 | 2 | 12 | 8 | ★ keeper |
| 2 | 67532036 | Teshio Maru | dive_map_vision | Rock Islands / PW | 7.26611083497368, 134.391978214961 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Teshio Maru”↔“Teshio Maru” 16.780,6 m

### R085 · C-141 · Safaga — diametro 15,97 km, dist 15.970,3 m – 15.970,3 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 8 · sightings 2 · dive_logs 0 · stats 2 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Safaga' (2e1bcf7e, wikivoyage, fkW 8, verified=false, completezza 2/3, 26.747, 33.945)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 15.970,0 m); il piano indica 'Safaga' (66f010fe, 26.7053, 34.098877) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Egypt / Al Bahr al Ahmar · **Paesi:** EG

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 2e1bcf7e | Safaga | wikivoyage | Egypt / EG | 26.747, 33.945 | 2/0 | 2 | 12 | 8 | ★ keeper |
| 2 | 66f010fe | Safaga | divemap | Al Bahr al Ahmar / EG | 26.7053, 34.098877 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Safaga”↔“Safaga” 15.970,3 m

### R086 · C-10 · Shark Point Madagascar — diametro 15,20 km, dist 2812,5 m – 15.197,6 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 8 · sightings 2 · dive_logs 0 · stats 2 · climate 36 · righe 3
- **Keeper suggerito ★:** 'Shark Point Madagascar' (26844725, opendivemap, fkW 8, verified=false, completezza 2/3, -13.3607, 47.9042)
- **Medoide ◆:** 'Shark Point' (3092e1fb, -13.323377, 48.01956, somma distanze 15.966,0 m) — **≠ keeper: coordinata da scegliere a mano**
- **Regioni:** Madagascar / Diana · **Paesi:** MG

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 26844725 | Shark Point Madagascar | opendivemap | Madagascar / MG | -13.3607, 47.9042 | 2/0 | 2 | 12 | 8 | ★ keeper |
| 2 | f131dbbd | Shark Point | scubaspot | Diana / MG | -13.3002999999999, 48.0302000000022 | 0/0 | 0 | 12 | 0 |  |
| 3 | 3092e1fb | Shark Point | scubaboard | Diana / MG | -13.323377, 48.01956 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Shark Point”↔“Shark Point” 2812,5 m · “Shark Point”↔“Shark Point Madagascar” 15.197,6 m · “Shark Point”↔“Shark Point Madagascar” 13.153,1 m

### R087 · C-247 · Millenium Gardens — diametro 13,65 km, dist 13.652,1 m – 13.652,1 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 8 · sightings 2 · dive_logs 0 · stats 2 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Millenium Gardens' (8967ae51, scubaspot, fkW 8, verified=false, completezza 2/3, 9.44930000000002, 138.086800000004)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 13.652,0 m); il piano indica 'Millennium Gardens' (92730443, 9.5433913640116, 138.166767895727) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Yap · **Paesi:** FM

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 8967ae51 | Millenium Gardens | scubaspot | Yap / FM | 9.44930000000002, 138.086800000004 | 2/0 | 2 | 12 | 8 | ★ keeper |
| 2 | 92730443 | Millennium Gardens | dive_map_vision | Yap / FM | 9.5433913640116, 138.166767895727 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Millennium Gardens”↔“Millenium Gardens” 13.652,1 m

### R088 · C-244 · ? thila — diametro 13,11 km, dist 13.108,9 m – 13.108,9 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 8 · sightings 2 · dive_logs 0 · stats 2 · climate 24 · righe 2
- **Keeper suggerito ★:** '? thila' (105a0a2d, opendiving, fkW 8, verified=false, completezza 2/3, 3.608861, 72.814639)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 13.109,0 m); il piano indica 'Aa Thila' (1deb3dc3, 3.56310000000005, 72.9235000000023) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Alifu Dhaalu · **Paesi:** MV

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 105a0a2d | ? thila | opendiving | Alifu Dhaalu / MV | 3.608861, 72.814639 | 2/0 | 2 | 12 | 8 | ★ keeper |
| 2 | 1deb3dc3 | Aa Thila | scubaspot | Alifu Dhaalu / MV | 3.56310000000005, 72.9235000000023 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Aa Thila”↔“? thila” 13.108,9 m

### R089 · C-322 · Simons Town / Chimney — diametro 12,75 km, dist 12.752,2 m – 12.752,2 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 8 · sightings 2 · dive_logs 0 · stats 2 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Simons Town / Chimney' (b151cf09, opendivemap, fkW 8, verified=false, completezza 2/3, -23.9639, 35.6694)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 12.752,0 m); il piano indica 'Simons Town / Chimney' (b151cf09, -23.9639, 35.6694) = keeper
- **Regioni:** Mozambique / Inhambane · **Paesi:** MZ
- **Conflitti attributi:** depth_max range 13 m (>10 m)

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | b151cf09 | Simons Town / Chimney | opendivemap | Mozambique / MZ | -23.9639, 35.6694 | 2/0 | 2 | 12 | 8 | ★ keeper, ◆ medoide |
| 2 | 05f99be5 | Simons Town | scubaspot | Inhambane / MZ | -23.8974999999999, 35.5671000000021 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Simons Town / Chimney”↔“Simons Town” 12.752,2 m

### R090 · C-240 · Baixa Da Barca — diametro 12,64 km, dist 12.637,0 m – 12.637,0 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 8 · sightings 2 · dive_logs 0 · stats 2 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Baixa Da Barca' (4d061ce1, scubaspot, fkW 8, verified=false, completezza 2/3, 38.5922, -28.558999999998)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 12.637,0 m); il piano indica 'Baixa da Barra' (96a92f79, 38.5333, -28.6833) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Azores · **Paesi:** PT

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 4d061ce1 | Baixa Da Barca | scubaspot | Azores / PT | 38.5922, -28.558999999998 | 2/0 | 2 | 12 | 8 | ★ keeper |
| 2 | 96a92f79 | Baixa da Barra | scubaboard | Azores / PT | 38.5333, -28.6833 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Baixa da Barra”↔“Baixa Da Barca” 12.637,0 m

### R091 · C-218 · El Negre del Falaguer — diametro 9,04 km, dist 9040,5 m – 9040,5 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 8 · sightings 2 · dive_logs 0 · stats 2 · climate 24 · righe 2
- **Keeper suggerito ★:** 'El Negre del Falaguer' (820edf44, scubaspot, fkW 8, verified=false, completezza 2/3, 42.0670000000002, 3.32110000000198)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 9041,0 m); il piano indica 'El Negre del Falaguer' (820edf44, 42.0670000000002, 3.32110000000198) = keeper
- **Regioni:** Gerona · **Paesi:** ES

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 820edf44 | El Negre del Falaguer | scubaspot | Gerona / ES | 42.0670000000002, 3.32110000000198 | 2/0 | 2 | 12 | 8 | ★ keeper, ◆ medoide |
| 2 | 1b45a41a | El Negre de Fallaguer | scubaboard | Gerona / ES | 42.066774, 3.211581 | 0/0 | 0 | 12 | 0 |  |

Distanze: “El Negre del Falaguer”↔“El Negre de Fallaguer” 9040,5 m

### R092 · C-71 · Corveta Ipiranga (V17) — diametro 7,74 km, dist 7744,9 m – 7744,9 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 8 · sightings 2 · dive_logs 0 · stats 2 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Corveta Ipiranga (V17)' (4a32b452, scuba_guide, fkW 8, verified=false, completezza 3/3, -3.83, -32.4)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 7745,0 m); il piano indica 'Corveta Ipiranga V17' (4e9c90e2, -3.8564, -32.4646) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Rio Grande do Norte / Brazil · **Paesi:** BR
- **Conflitti attributi:** difficulty >1 livello

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 4a32b452 | Corveta Ipiranga (V17) | scuba_guide | Rio Grande do Norte / BR | -3.83, -32.4 | 2/0 | 2 | 12 | 8 | ★ keeper, tonda 2dp |
| 2 | 4e9c90e2 | Corveta Ipiranga V17 | opendivemap | Brazil / BR | -3.8564, -32.4646 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Corveta Ipiranga V17”↔“Corveta Ipiranga (V17)” 7744,9 m

### R093 · C-176 · Passe St Jacques — diametro 5,31 km, dist 5312,5 m – 5312,5 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 8 · sightings 2 · dive_logs 0 · stats 2 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Passe St Jacques' (8c9b40da, scuba_guide, fkW 8, verified=false, completezza 3/3, -20.487222, 57.332222)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 5313,0 m); il piano indica 'La Passe St. Jacques' (9807ac06, -20.5093999999999, 57.3774000000023) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Rivière Noire · **Paesi:** MU

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 8c9b40da | Passe St Jacques | scuba_guide | Rivière Noire / MU | -20.487222, 57.332222 | 2/0 | 2 | 12 | 8 | ★ keeper |
| 2 | 9807ac06 | La Passe St. Jacques | scubaspot | Rivière Noire / MU | -20.5093999999999, 57.3774000000023 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “La Passe St. Jacques”↔“Passe St Jacques” 5312,5 m

### R094 · C-172 · Jaula Iv — diametro 5,07 km, dist 5069,2 m – 5069,2 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 8 · sightings 2 · dive_logs 0 · stats 2 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Jaula Iv' (8c550600, dive_site, fkW 8, verified=false, completezza 2/3, 22.5720116662673, -78.5191154479981)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 5069,0 m); il piano indica 'Jaula Iv' (8c550600, 22.5720116662673, -78.5191154479981) = keeper
- **Regioni:** Ciego de Ávila · **Paesi:** CU

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 8c550600 | Jaula Iv | dive_site | Ciego de Ávila / CU | 22.5720116662673, -78.5191154479981 | 2/0 | 2 | 12 | 8 | ★ keeper, ◆ medoide |
| 2 | 3ed025d0 | Jaula Ii | dive_site | Ciego de Ávila / CU | 22.5968957626374, -78.5604858398438 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Jaula Iv”↔“Jaula Ii” 5069,2 m

### R095 · C-31 · Shark rock — diametro 10,66 km, dist 5248,5 m – 10.656,1 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 7 · sightings 2 · dive_logs 0 · stats 1 · climate 36 · righe 3
- **Keeper suggerito ★:** 'Shark rock' (4038d706, opendivemap, fkW 7, verified=false, completezza 2/3, -4.4151, 55.8064)
- **Medoide ◆:** 'Shark rock' (4038d706, -4.4151, 55.8064, somma distanze 12.309,0 m) — coincide col keeper
- **Regioni:** Seychelles / Grand'Anse Praslin / La Digue and Inner Islands · **Paesi:** SC
- **Conflitti attributi:** depth_max range 11 m (>10 m)

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 4038d706 | Shark rock | opendivemap | Seychelles / SC | -4.4151, 55.8064 | 2/0 | 1 | 12 | 7 | ★ keeper, ◆ medoide |
| 2 | 5b8380fa | Shark Rock | scubaspot | Grand'Anse Praslin / SC | -4.35569999999994, 55.7839000000022 | 0/0 | 0 | 12 | 0 |  |
| 3 | b34f3f8f | Shark Rock | scubaspot | La Digue and Inner Islands / SC | -4.45119999999994, 55.7759000000022 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Shark Rock”↔“Shark rock” 5248,5 m · “Shark Rock”↔“Shark Rock” 10.656,1 m · “Shark rock”↔“Shark Rock” 7060,4 m

### R096 · C-91 · Stingray World — diametro 8,99 km, dist 8991,9 m – 8991,9 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`); paesi diversi (`multiple_countries`)
- **FK totali cluster:** fkW 7 · sightings 2 · dive_logs 0 · stats 1 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Stingray World' (ff7a6220, dive_map_vision, fkW 7, verified=false, completezza 2/3, -17.5415315283436, -149.83506020174)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 8992,0 m); il piano indica 'Stingray World' (ff7a6220, -17.5415315283436, -149.83506020174) = keeper
- **Regioni:** Moorea / Windward Islands · **Paesi:** FR, PF
- **Conflitti attributi:** depth_max range 18 m (>10 m)

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | ff7a6220 | Stingray World | dive_map_vision | Moorea / FR | -17.5415315283436, -149.83506020174 | 2/0 | 1 | 12 | 7 | ★ keeper, ◆ medoide |
| 2 | 816b1d1b | Stingray World | scubaspot | Windward Islands / PF | -17.4853, -149.896 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Stingray World”↔“Stingray World” 8991,9 m

### R097 · C-200 · Bunutan — diametro 7,18 km, dist 7175,9 m – 7175,9 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 7 · sightings 2 · dive_logs 0 · stats 1 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Bunutan' (c7007bf0, opendivemap, fkW 7, verified=false, completezza 2/3, -8.3442, 115.6757)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 7176,0 m); il piano indica 'Bunutan' (c7007bf0, -8.3442, 115.6757) = keeper
- **Regioni:** Indonesia / Bali · **Paesi:** ID

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | c7007bf0 | Bunutan | opendivemap | Indonesia / ID | -8.3442, 115.6757 | 2/0 | 1 | 12 | 7 | ★ keeper, ◆ medoide |
| 2 | 83e88cbf | Bulakan | scubaboard | Bali / ID | -8.308309, 115.621495 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Bunutan”↔“Bulakan” 7175,9 m

### R098 · C-279 · Lukovac — diametro 24,09 km, dist 24.094,9 m – 24.094,9 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 4 · sightings 1 · dive_logs 0 · stats 1 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Lukovac' (76854e9a, scubaboard, fkW 4, verified=false, completezza 2/3, 42.89755, 16.702394)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 24.095,0 m); il piano indica 'Lukovac' (76854e9a, 42.89755, 16.702394) = keeper
- **Regioni:** Dubrovacko-Neretvanska · **Paesi:** HR

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 76854e9a | Lukovac | scubaboard | Dubrovacko-Neretvanska / HR | 42.89755, 16.702394 | 1/0 | 1 | 12 | 4 | ★ keeper, ◆ medoide |
| 2 | 5c701873 | Lukovci | scubaboard | Dubrovacko-Neretvanska / HR | 42.775243, 16.946325 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Lukovac”↔“Lukovci” 24.094,9 m

### R099 · C-275 · Batu Badiri — diametro 21,36 km, dist 21.360,8 m – 21.360,8 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 4 · sightings 1 · dive_logs 0 · stats 1 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Batu Badiri' (04a7bb24, dive_site, fkW 4, verified=false, completezza 2/3, -3.72255890261749, 128.073892593384)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 21.361,0 m); il piano indica 'Batu Bandiri' (680bc8e8, -3.72329999999998, 128.266400000004) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Maluku · **Paesi:** ID

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 04a7bb24 | Batu Badiri | dive_site | Maluku / ID | -3.72255890261749, 128.073892593384 | 1/0 | 1 | 12 | 4 | ★ keeper |
| 2 | 680bc8e8 | Batu Bandiri | scubaspot | Maluku / ID | -3.72329999999998, 128.266400000004 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Batu Bandiri”↔“Batu Badiri” 21.360,8 m

### R100 · C-271 · Aquarium — diametro 20,39 km, dist 20.394,0 m – 20.394,0 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 4 · sightings 1 · dive_logs 0 · stats 1 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Aquarium' (e9a0c0eb, scubaboard, fkW 4, verified=false, completezza 2/3, 18.36392, -69.022518)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 20.394,0 m); il piano indica 'Aquarium' (e9a0c0eb, 18.36392, -69.022518) = keeper
- **Regioni:** La Romana / La Altagracia · **Paesi:** DO

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | e9a0c0eb | Aquarium | scubaboard | La Romana / DO | 18.36392, -69.022518 | 1/0 | 1 | 12 | 4 | ★ keeper, ◆ medoide |
| 2 | 777c18b5 | Acuario | scubaspot | La Altagracia / DO | 18.2913, -68.8450999999985 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Aquarium”↔“Acuario” 20.394,0 m

### R101 · C-154 · Lighthouse Bommie — diametro 19,56 km, dist 19.563,6 m – 19.563,6 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 4 · sightings 1 · dive_logs 0 · stats 1 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Lighthouse Bommie' (d7263046, opendivemap, fkW 4, verified=false, completezza 2/3, -14.8757, 145.6895)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 19.564,0 m); il piano indica 'Lighthouse Bommie' (d7263046, -14.8757, 145.6895) = keeper
- **Regioni:** Australia / Queensland · **Paesi:** AU

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | d7263046 | Lighthouse Bommie | opendivemap | Australia / AU | -14.8757, 145.6895 | 1/0 | 1 | 12 | 4 | ★ keeper, ◆ medoide |
| 2 | 9fa395d8 | Lighthouse Bommie | scuba_guide | Queensland / AU | -14.7, 145.68 | 0/0 | 0 | 12 | 0 | tonda 2dp |

Distanze: “Lighthouse Bommie”↔“Lighthouse Bommie” 19.563,6 m

### R102 · C-144 · Sheridan — diametro 16,71 km, dist 16.708,2 m – 16.708,2 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 4 · sightings 1 · dive_logs 0 · stats 1 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Sheridan' (5691e15d, wikivoyage, fkW 4, verified=true, completezza 2/3, 27.87603, -83.18566)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 16.708,0 m); il piano indica 'Sheridan' (5691e15d, 27.87603, -83.18566) = keeper
- **Regioni:** the United States / Florida · **Paesi:** US

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 5691e15d | Sheridan | wikivoyage | the United States / US | 27.87603, -83.18566 | 1/0 | 1 | 12 | 4 | ★ keeper, ◆ medoide |
| 2 | 49e8a794 | Sheridan | scubaboard | Florida / US | 28.022778, -83.222222 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Sheridan”↔“Sheridan” 16.708,2 m

### R103 · C-142 · Aquarium — diametro 16,05 km, dist 16.049,3 m – 16.049,3 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 4 · sightings 1 · dive_logs 0 · stats 1 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Aquarium' (1bc29491, opendivemap, fkW 4, verified=false, completezza 1/3, -20.2748, 57.3681)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 16.049,0 m); il piano indica 'Aquarium' (1bc29491, -20.2748, 57.3681) = keeper
- **Regioni:** Mauritius / Rivière Noire · **Paesi:** MU
- **Conflitti attributi:** depth_max range 14 m (>10 m)

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 1bc29491 | Aquarium | opendivemap | Mauritius / MU | -20.2748, 57.3681 | 1/0 | 1 | 12 | 4 | ★ keeper, ◆ medoide |
| 2 | 07e0491f | Aquarium | scubaspot | Rivière Noire / MU | -20.4160999999999, 57.3367000000022 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Aquarium”↔“Aquarium” 16.049,3 m

### R104 · C-109 · Alvarenga — diametro 15,19 km, dist 10.169,6 m – 15.190,5 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 4 · sightings 1 · dive_logs 0 · stats 1 · climate 36 · righe 3
- **Keeper suggerito ★:** 'Alvarenga' (cc47d42d, scubaspot, fkW 4, verified=false, completezza 2/3, -7.85319999999998, -34.763799999998)
- **Medoide ◆:** 'Alvarenga' (49d13a8e, -7.945633, -34.767683, somma distanze 20.457,0 m) — **≠ keeper: coordinata da scegliere a mano**
- **Regioni:** Pernambuco / Brazil · **Paesi:** BR
- **Conflitti attributi:** depth_max range 11 m (>10 m)

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | cc47d42d | Alvarenga | scubaspot | Pernambuco / BR | -7.85319999999998, -34.763799999998 | 1/0 | 1 | 12 | 4 | ★ keeper |
| 2 | d4feb99e | Alvarenga | opendivemap | Brazil / BR | -7.9588, -34.6763 | 0/0 | 0 | 12 | 0 |  |
| 3 | 49d13a8e | Alvarenga | scubaboard | Pernambuco / BR | -7.945633, -34.767683 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Alvarenga”↔“Alvarenga” 10.169,6 m · “Alvarenga”↔“Alvarenga” 15.190,5 m · “Alvarenga”↔“Alvarenga” 10.287,0 m

### R105 · C-9 · Yucab Reef — diametro 14,49 km, dist 2644,2 m – 14.492,7 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 4 · sightings 1 · dive_logs 0 · stats 1 · climate 48 · righe 4
- **Keeper suggerito ★:** 'Yucab Reef' (0a79fd5d, opendivemap, fkW 4, verified=false, completezza 2/3, 20.4268, -87.0099)
- **Medoide ◆:** 'Yucab Reef' (0a79fd5d, 20.4268, -87.0099, somma distanze 17.137,0 m) — coincide col keeper
- **Regioni:** Mexico / caribbean / Quintana Roo · **Paesi:** MX
- **Conflitti attributi:** depth_max range 13 m (>10 m)

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 0a79fd5d | Yucab Reef | opendivemap | Mexico / MX | 20.4268, -87.0099 | 1/0 | 1 | 12 | 4 | ★ keeper, ◆ medoide |
| 2 | f6a07624 | Yucab Reef | overpass | caribbean / MX | 20.371342, -87.0457077 | 0/0 | 0 | 12 | 0 |  |
| 3 | 10194756 | Yucab Reef | scubaspot | Quintana Roo / MX | 20.4833, -86.9744999999995 | 0/0 | 0 | 12 | 0 |  |
| 4 | a2566f7c | Yucab Reef | scubaboard | Quintana Roo / MX | 20.405505, -87.021192 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Yucab Reef”↔“Yucab Reef” 2644,2 m · “Yucab Reef”↔“Yucab Reef” 4578,2 m · “Yucab Reef”↔“Yucab Reef” 9924,5 m · “Yucab Reef”↔“Yucab Reef” 7208,0 m · “Yucab Reef”↔“Yucab Reef” 7285,1 m · “Yucab Reef”↔“Yucab Reef” 14.492,7 m

### R106 · C-4 · Long Rock — diametro 13,06 km, dist 2057,1 m – 13.055,2 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 4 · sightings 1 · dive_logs 0 · stats 1 · climate 36 · righe 3
- **Keeper suggerito ★:** 'Long Rock' (16236737, opendivemap, fkW 4, verified=false, completezza 2/3, 12.2908, -83.0119)
- **Medoide ◆:** 'Long Rock' (16236737, 12.2908, -83.0119, somma distanze 14.156,0 m) — coincide col keeper
- **Regioni:** Nicaragua / Atlántico Sur · **Paesi:** NI

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 16236737 | Long Rock | opendivemap | Nicaragua / NI | 12.2908, -83.0119 | 1/0 | 1 | 12 | 4 | ★ keeper, ◆ medoide |
| 2 | 4cf08c3d | Long Reef | scubaspot | Atlántico Sur / NI | 12.1886, -83.0500999999992 | 0/0 | 0 | 12 | 0 |  |
| 3 | 99086560 | Long Rock | scubaspot | Atlántico Sur / NI | 12.2919, -82.9929999999992 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Long Rock”↔“Long Rock” 2057,1 m · “Long Rock”↔“Long Reef” 13.055,2 m · “Long Rock”↔“Long Reef” 12.098,5 m

### R107 · C-126 · Shaab Bohar Soraya — diametro 12,44 km, dist 12.440,4 m – 12.440,4 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 4 · sightings 1 · dive_logs 0 · stats 1 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Shaab Bohar Soraya' (226e8c0c, overpass, fkW 4, verified=false, completezza 2/3, 24.2922333, 35.5387833)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 12.440,0 m); il piano indica 'Shaab Bohar Soraya' (226e8c0c, 24.2922333, 35.5387833) = keeper
- **Regioni:** Red Sea / Al Bahr al Ahmar · **Paesi:** EG
- **Conflitti attributi:** depth_max range 21 m (>10 m)

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 226e8c0c | Shaab Bohar Soraya | overpass | Red Sea / EG | 24.2922333, 35.5387833 | 1/0 | 1 | 12 | 4 | ★ keeper, ◆ medoide |
| 2 | 1fdc2b8d | Shaab Bohar Soraya | scubaspot | Al Bahr al Ahmar / EG | 24.2346000000001, 35.4336000000021 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Shaab Bohar Soraya”↔“Shaab Bohar Soraya” 12.440,4 m

### R108 · C-234 · Pixie Garden — diametro 11,79 km, dist 11.788,6 m – 11.788,6 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 4 · sightings 1 · dive_logs 0 · stats 1 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Pixie Garden' (d4f11762, opendivemap, fkW 4, verified=false, completezza 2/3, -14.9295, 145.6772)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 11.789,0 m); il piano indica 'Pixie Garden' (d4f11762, -14.9295, 145.6772) = keeper
- **Regioni:** Australia / Queensland · **Paesi:** AU
- **Conflitti attributi:** depth_max range 13 m (>10 m)

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | d4f11762 | Pixie Garden | opendivemap | Australia / AU | -14.9295, 145.6772 | 1/0 | 1 | 12 | 4 | ★ keeper, ◆ medoide |
| 2 | a573d4fb | Pixie Gardens | scubaspot | Queensland / AU | -15.0355, 145.675200000004 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Pixie Garden”↔“Pixie Gardens” 11.788,6 m

### R109 · C-231 · Cattedrale — diametro 11,11 km, dist 11.109,6 m – 11.109,6 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 4 · sightings 1 · dive_logs 0 · stats 1 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Cattedrale' (c19c769f, scubaspot, fkW 4, verified=false, completezza 2/3, 40.0232000000001, 15.275700000002)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 11.110,0 m); il piano indica 'Cattedrale' (c19c769f, 40.0232000000001, 15.275700000002) = keeper
- **Regioni:** Salerno · **Paesi:** IT

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | c19c769f | Cattedrale | scubaspot | Salerno / IT | 40.0232000000001, 15.275700000002 | 1/0 | 1 | 12 | 4 | ★ keeper, ◆ medoide |
| 2 | a731a27e | La Cattedrale | scubaspot | Salerno / IT | 39.9949000000001, 15.400800000002 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Cattedrale”↔“La Cattedrale” 11.109,6 m

### R110 · C-227 · Narwal — diametro 10,69 km, dist 10.694,9 m – 10.694,9 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 4 · sightings 1 · dive_logs 0 · stats 1 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Narwal' (a0ba57c3, scuba_guide, fkW 4, verified=false, completezza 3/3, 25.910667, -80.084167)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 10.695,0 m); il piano indica 'Narwall' (c6f08b0f, 25.814727, -80.076599) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Florida · **Paesi:** US

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | a0ba57c3 | Narwal | scuba_guide | Florida / US | 25.910667, -80.084167 | 1/0 | 1 | 12 | 4 | ★ keeper |
| 2 | c6f08b0f | Narwall | scubaboard | Florida / US | 25.814727, -80.076599 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Narwall”↔“Narwal” 10.694,9 m

### R111 · C-311 · Shark Reef Marine Reserve Feeding Site — diametro 10,08 km, dist 10.082,9 m – 10.082,9 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 4 · sightings 1 · dive_logs 0 · stats 1 · climate 12 · righe 2
- **Keeper suggerito ★:** 'Shark Reef Marine Reserve Feeding Site' (4fab5c83, overpass, fkW 4, verified=false, completezza 2/3, -18.3011755, 178.0180068)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 10.083,0 m); il piano indica 'Shark Reef Marine Reserve' (b6b391b4, -18.2167, 177.9833) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Serua / Central · **Paesi:** FJ

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 4fab5c83 | Shark Reef Marine Reserve Feeding Site | overpass | Serua / FJ | -18.3011755, 178.0180068 | 1/0 | 1 | 12 | 4 | ★ keeper |
| 2 | b6b391b4 | Shark Reef Marine Reserve | scubaboard | Central / FJ | -18.2167, 177.9833 | 0/0 | 0 | 0 | 0 | ◆ medoide |

Distanze: “Shark Reef Marine Reserve”↔“Shark Reef Marine Reserve Feeding Site” 10.082,9 m

### R112 · C-103 · Lost Blue Hole — diametro 9,86 km, dist 9861,7 m – 9861,7 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 4 · sightings 1 · dive_logs 0 · stats 1 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Lost Blue Hole' (50bf6386, wikivoyage, fkW 4, verified=false, completezza 2/3, 25.02673, -77.142187)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 9862,0 m); il piano indica 'Lost Blue Hole' (63f0bf8b, 25.03, -77.24) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** the Bahamas / New Providence · **Paesi:** BS
- **Conflitti attributi:** depth_max range 50 m (>10 m)

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 50bf6386 | Lost Blue Hole | wikivoyage | the Bahamas / BS | 25.02673, -77.142187 | 1/0 | 1 | 12 | 4 | ★ keeper |
| 2 | 63f0bf8b | Lost Blue Hole | scuba_guide | New Providence / BS | 25.03, -77.24 | 0/0 | 0 | 12 | 0 | ◆ medoide, tonda 2dp |

Distanze: “Lost Blue Hole”↔“Lost Blue Hole” 9861,7 m

### R113 · C-93 · MS King Cruiser — diametro 9,56 km, dist 1353,8 m – 9555,6 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 4 · sightings 1 · dive_logs 0 · stats 1 · climate 36 · righe 3
- **Keeper suggerito ★:** 'MS King Cruiser' (fe510a3f, opendiving, fkW 4, verified=false, completezza 2/3, 7.801344, 98.642907)
- **Medoide ◆:** 'King Cruiser Wreck' (8d5cd10c, 7.8133825, 98.64474308, somma distanze 10.490,0 m) — **≠ keeper: coordinata da scegliere a mano**
- **Regioni:** Phangnga · **Paesi:** TH

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | fe510a3f | MS King Cruiser | opendiving | Phangnga / TH | 7.801344, 98.642907 | 1/0 | 1 | 12 | 4 | ★ keeper |
| 2 | c53e1050 | King Cruiser Wreck | scubaspot | Phangnga / TH | 7.82120000000003, 98.7273000000028 | 0/0 | 0 | 12 | 0 |  |
| 3 | 8d5cd10c | King Cruiser Wreck | divemap | Phangnga / TH | 7.8133825, 98.64474308 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “King Cruiser Wreck”↔“King Cruiser Wreck” 9136,0 m · “King Cruiser Wreck”↔“MS King Cruiser” 9555,6 m · “King Cruiser Wreck”↔“MS King Cruiser” 1353,8 m

### R114 · C-88 · Dragon Bay — diametro 8,73 km, dist 8729,3 m – 8729,3 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 4 · sightings 1 · dive_logs 0 · stats 1 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Dragon Bay' (8516729c, scubaboard, fkW 4, verified=false, completezza 2/3, 12.01, -61.74)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 8729,0 m); il piano indica 'Dragon Bay' (a486b34f, 12.0853, -61.7627) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Saint George / Grenada · **Paesi:** GD
- **Conflitti attributi:** depth_max range 12 m (>10 m)

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 8516729c | Dragon Bay | scubaboard | Saint George / GD | 12.01, -61.74 | 1/0 | 1 | 12 | 4 | ★ keeper, tonda 2dp |
| 2 | a486b34f | Dragon Bay | opendivemap | Grenada / GD | 12.0853, -61.7627 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Dragon Bay”↔“Dragon Bay” 8729,3 m

### R115 · C-75 · Koh Dok Mai — diametro 8,21 km, dist 382,2 m – 8207,4 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 4 · sightings 1 · dive_logs 0 · stats 1 · climate 36 · righe 3
- **Keeper suggerito ★:** 'Koh Dok Mai' (8e89c9ea, scubaboard, fkW 4, verified=false, completezza 2/3, 7.796433, 98.530833)
- **Medoide ◆:** 'Koh Dok Mai' (8e89c9ea, 7.796433, 98.530833, somma distanze 8421,0 m) — coincide col keeper
- **Regioni:** Phangnga / Phuket · **Paesi:** TH

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 8e89c9ea | Koh Dok Mai | scubaboard | Phangnga / TH | 7.796433, 98.530833 | 1/0 | 1 | 12 | 4 | ★ keeper, ◆ medoide |
| 2 | 67693e01 | Koh Dok Mai | scubaspot | Phuket / TH | 7.76270000000004, 98.4663000000028 | 0/0 | 0 | 12 | 0 |  |
| 3 | 130fae95 | Koh Doc Mai | divemap | Phangnga / TH | 7.79986599, 98.53066338 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Koh Dok Mai”↔“Koh Dok Mai” 8038,5 m · “Koh Dok Mai”↔“Koh Doc Mai” 382,2 m · “Koh Dok Mai”↔“Koh Doc Mai” 8207,4 m

### R116 · C-76 · Pointe Burgos — diametro 8,05 km, dist 8048,3 m – 8048,3 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); paesi diversi (`multiple_countries`)
- **FK totali cluster:** fkW 4 · sightings 1 · dive_logs 0 · stats 1 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Pointe Burgos' (7421c56b, scubaboard, fkW 4, verified=false, completezza 2/3, 14.55, -61.09)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 8048,0 m); il piano indica 'Pointe Burgos' (7421c56b, 14.55, -61.09) = keeper
- **Regioni:** Martinique · **Paesi:** MQ, FR

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 7421c56b | Pointe Burgos | scubaboard | Martinique / MQ | 14.55, -61.09 | 1/0 | 1 | 12 | 4 | ★ keeper, ◆ medoide, tonda 2dp |
| 2 | 224fbf96 | Pointe Burgos | scubaspot | Martinique / FR | 14.4781, -61.098599999998 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Pointe Burgos”↔“Pointe Burgos” 8048,3 m

### R117 · C-209 · Southwest Pinnackle — diametro 7,93 km, dist 7928,7 m – 7928,7 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 4 · sightings 1 · dive_logs 0 · stats 1 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Southwest Pinnackle' (c32eab61, opendiving, fkW 4, verified=false, completezza 2/3, 9.979345, 99.704732)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 7929,0 m); il piano indica 'Southwest Pinnackle' (c32eab61, 9.979345, 99.704732) = keeper
- **Regioni:** Surat Thani · **Paesi:** TH

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | c32eab61 | Southwest Pinnackle | opendiving | Surat Thani / TH | 9.979345, 99.704732 | 1/0 | 1 | 12 | 4 | ★ keeper, ◆ medoide |
| 2 | 6ca3c979 | Southwest Pinnacle | scubaspot | Surat Thani / TH | 9.99910000000003, 99.774300000003 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Southwest Pinnackle”↔“Southwest Pinnacle” 7928,7 m

### R118 · C-208 · Kaalhu Maizaan — diametro 7,93 km, dist 7928,3 m – 7928,3 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 4 · sightings 1 · dive_logs 0 · stats 1 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Kaalhu Maizaan' (807b2692, scubaspot, fkW 4, verified=false, completezza 2/3, 5.78590000000004, 73.3544000000025)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 7928,0 m); il piano indica 'Kaalhu Maizan' (b5cd367b, 5.85070000000005, 73.3245000000024) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Noonu · **Paesi:** MV

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 807b2692 | Kaalhu Maizaan | scubaspot | Noonu / MV | 5.78590000000004, 73.3544000000025 | 1/0 | 1 | 12 | 4 | ★ keeper |
| 2 | b5cd367b | Kaalhu Maizan | scubaspot | Noonu / MV | 5.85070000000005, 73.3245000000024 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Kaalhu Maizan”↔“Kaalhu Maizaan” 7928,3 m

### R119 · C-72 · King George — diametro 7,85 km, dist 7850,0 m – 7850,0 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 4 · sightings 1 · dive_logs 0 · stats 1 · climate 24 · righe 2
- **Keeper suggerito ★:** 'King George' (0cb0a6e1, scubaboard, fkW 4, verified=false, completezza 2/3, 32.3667, -64.7667)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 7850,0 m); il piano indica 'King George' (ce730fcb, 32.3507, -64.6852999999983) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Hamilton / Saint George's · **Paesi:** BM

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 0cb0a6e1 | King George | scubaboard | Hamilton / BM | 32.3667, -64.7667 | 1/0 | 1 | 12 | 4 | ★ keeper |
| 2 | ce730fcb | King George | scubaspot | Saint George's / BM | 32.3507, -64.6852999999983 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “King George”↔“King George” 7850,0 m

### R120 · C-58 · Jardin Japonais — diametro 6,92 km, dist 6923,0 m – 6923,0 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 4 · sightings 1 · dive_logs 0 · stats 1 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Jardin Japonais' (34f58f09, opendivemap, fkW 4, verified=false, completezza 2/3, 16.1779, -61.7845)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 6923,0 m); il piano indica 'Jardin Japonais' (48e4b3ef, 16.2376, -61.8028999999982) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** France / Guadeloupe · **Paesi:** FR
- **Conflitti attributi:** depth_max range 12 m (>10 m)

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 34f58f09 | Jardin Japonais | opendivemap | France / FR | 16.1779, -61.7845 | 1/0 | 1 | 12 | 4 | ★ keeper |
| 2 | 48e4b3ef | Jardin Japonais | scubaspot | Guadeloupe / FR | 16.2376, -61.8028999999982 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Jardin Japonais”↔“Jardin Japonais” 6923,0 m

### R121 · C-195 · Ladiko Bay — diametro 6,89 km, dist 6892,7 m – 6892,7 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 4 · sightings 1 · dive_logs 0 · stats 1 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Ladiko Bay' (ab1366fb, scubaspot, fkW 4, verified=false, completezza 2/3, 36.2620000000001, 28.1799000000019)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 6893,0 m); il piano indica 'Ladiko Wall' (ea16b7e3, 36.319551, 28.20847) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Notio Aigaio · **Paesi:** GR

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | ab1366fb | Ladiko Bay | scubaspot | Notio Aigaio / GR | 36.2620000000001, 28.1799000000019 | 1/0 | 1 | 12 | 4 | ★ keeper |
| 2 | ea16b7e3 | Ladiko Wall | scubaboard | Notio Aigaio / GR | 36.319551, 28.20847 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Ladiko Wall”↔“Ladiko Bay” 6892,7 m

### R122 · C-189 · Mackeral Bay — diametro 6,58 km, dist 6580,8 m – 6580,8 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 4 · sightings 1 · dive_logs 0 · stats 1 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Mackeral Bay' (4c02d7fd, scubaspot, fkW 4, verified=false, completezza 2/3, -20.1501, 148.953500000004)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 6581,0 m); il piano indica 'Mackerel bay' (f7b0acf7, -20.090919, 148.953109) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Queensland · **Paesi:** AU

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 4c02d7fd | Mackeral Bay | scubaspot | Queensland / AU | -20.1501, 148.953500000004 | 1/0 | 1 | 12 | 4 | ★ keeper |
| 2 | f7b0acf7 | Mackerel bay | scubaboard | Queensland / AU | -20.090919, 148.953109 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Mackerel bay”↔“Mackeral Bay” 6580,8 m

### R123 · C-186 · Gabu El Bint — diametro 6,43 km, dist 6425,8 m – 6425,8 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 4 · sightings 1 · dive_logs 0 · stats 1 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Gabu El Bint' (9d23a884, overpass, fkW 4, verified=false, completezza 2/3, 28.353708, 34.433307)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 6426,0 m); il piano indica 'Gabu El Bint' (9d23a884, 28.353708, 34.433307) = keeper
- **Regioni:** South Sinai / Janub Sina' · **Paesi:** EG
- **Conflitti attributi:** depth_max range 21 m (>10 m)

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 9d23a884 | Gabu El Bint | overpass | South Sinai / EG | 28.353708, 34.433307 | 1/0 | 1 | 12 | 4 | ★ keeper, ◆ medoide |
| 2 | 0319f9c1 | Gabr El Bint | divemap | Janub Sina' / EG | 28.29719, 34.447 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Gabu El Bint”↔“Gabr El Bint” 6425,8 m

### R124 · C-293 · HMS Coriolanus — diametro 6,13 km, dist 6134,0 m – 6134,0 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 4 · sightings 1 · dive_logs 0 · stats 1 · climate 24 · righe 2
- **Keeper suggerito ★:** 'HMS Coriolanus' (4eecf9d3, scubaboard, fkW 4, verified=false, completezza 2/3, 45.317833, 13.39055)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 6134,0 m); il piano indica 'HMS Coriolanus' (4eecf9d3, 45.317833, 13.39055) = keeper
- **Regioni:** Istarska · **Paesi:** HR

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 4eecf9d3 | HMS Coriolanus | scubaboard | Istarska / HR | 45.317833, 13.39055 | 1/0 | 1 | 12 | 4 | ★ keeper, ◆ medoide |
| 2 | 144a8ae6 | HMS Coriolanus (Wreck) | scubaspot | Istarska / HR | 45.2636000000001, 13.376200000002 | 0/0 | 0 | 12 | 0 |  |

Distanze: “HMS Coriolanus”↔“HMS Coriolanus (Wreck)” 6134,0 m

### R125 · C-46 · El Islote — diametro 6,02 km, dist 6023,3 m – 6023,3 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 4 · sightings 1 · dive_logs 0 · stats 1 · climate 24 · righe 2
- **Keeper suggerito ★:** 'El Islote' (1521581d, overpass, fkW 4, verified=false, completezza 2/3, 20.2592984, -86.974983)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 6023,0 m); il piano indica 'El Islote' (6375d256, 20.2804, -86.9217999999994) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** caribbean / Quintana Roo · **Paesi:** MX
- **Conflitti attributi:** depth_max range 19 m (>10 m)

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 1521581d | El Islote | overpass | caribbean / MX | 20.2592984, -86.974983 | 1/0 | 1 | 12 | 4 | ★ keeper |
| 2 | 6375d256 | El Islote | scubaspot | Quintana Roo / MX | 20.2804, -86.9217999999994 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “El Islote”↔“El Islote” 6023,3 m

### R126 · C-290 · Hms Perseus Submarine — diametro 5,83 km, dist 5834,0 m – 5834,0 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 4 · sightings 1 · dive_logs 0 · stats 1 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Hms Perseus Submarine' (0aec7ba2, scubaspot, fkW 4, verified=false, completezza 2/3, 38.0102000000001, 20.698200000002)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 5834,0 m); il piano indica 'HMS Perseus' (2f5baba5, 38.021861, 20.76313) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Ionioi Nisoi · **Paesi:** GR

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 0aec7ba2 | Hms Perseus Submarine | scubaspot | Ionioi Nisoi / GR | 38.0102000000001, 20.698200000002 | 1/0 | 1 | 12 | 4 | ★ keeper |
| 2 | 2f5baba5 | HMS Perseus | scubaboard | Ionioi Nisoi / GR | 38.021861, 20.76313 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “HMS Perseus”↔“Hms Perseus Submarine” 5834,0 m

### R127 · C-41 · Paradise Reef — diametro 5,68 km, dist 5677,8 m – 5677,8 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 4 · sightings 1 · dive_logs 0 · stats 1 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Paradise Reef' (a893f776, scubaspot, fkW 4, verified=false, completezza 2/3, 17.3087, -62.8304999999982)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 5678,0 m); il piano indica 'Paradise Reef' (f79e948e, 17.3548, -62.8535) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Saint Thomas Middle Island / St. Kitts & Nevis · **Paesi:** KN
- **Conflitti attributi:** depth_max range 11 m (>10 m)

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | a893f776 | Paradise Reef | scubaspot | Saint Thomas Middle Island / KN | 17.3087, -62.8304999999982 | 1/0 | 1 | 12 | 4 | ★ keeper |
| 2 | f79e948e | Paradise Reef | opendivemap | St. Kitts & Nevis / KN | 17.3548, -62.8535 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Paradise Reef”↔“Paradise Reef” 5677,8 m

### R128 · C-284 · Annie Falconer (Wreck) — diametro 5,14 km, dist 5138,4 m – 5138,4 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 4 · sightings 1 · dive_logs 0 · stats 1 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Annie Falconer (Wreck)' (1ac5e0fa, overpass, fkW 4, verified=false, completezza 2/3, 43.9643278, -76.8016667)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 5138,0 m); il piano indica 'Annie Falconer' (e6dca52a, 43.9325, -76.8481999999987) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Prince Edward County / Ontario · **Paesi:** CA

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 1ac5e0fa | Annie Falconer (Wreck) | overpass | Prince Edward County / CA | 43.9643278, -76.8016667 | 1/0 | 1 | 12 | 4 | ★ keeper |
| 2 | e6dca52a | Annie Falconer | scubaspot | Ontario / CA | 43.9325, -76.8481999999987 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Annie Falconer”↔“Annie Falconer (Wreck)” 5138,4 m

### R129 · C-7 · Hin Muang — diametro 24,82 km, dist 2394,0 m – 24.817,4 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 36 · righe 3
- **Keeper suggerito ★:** 'Hin Muang' (efaa2385, overpass, fkW 0, verified=false, completezza 2/3, 7.367387, 98.8700202)
- **Medoide ◆:** 'Hin Muang' (1d74ab98, 7.159417, 98.831317, somma distanze 25.910,0 m) — **≠ keeper: coordinata da scegliere a mano**
- **Regioni:** Krabi Province / Krabi · **Paesi:** TH
- **Conflitti attributi:** depth_max range 24 m (>10 m)

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | efaa2385 | Hin Muang | overpass | Krabi Province / TH | 7.367387, 98.8700202 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | 4166004e | Hin Muang | scubaspot | Krabi / TH | 7.14530000000004, 98.8477000000029 | 0/0 | 0 | 12 | 0 |  |
| 3 | 1d74ab98 | Hin Muang | scubaboard | Krabi / TH | 7.159417, 98.831317 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Hin Muang”↔“Hin Muang” 2394,0 m · “Hin Muang”↔“Hin Muang” 24.817,4 m · “Hin Muang”↔“Hin Muang” 23.516,0 m

### R130 · C-281 · Sea Lion Beach — diametro 24,80 km, dist 24.805,0 m – 24.805,0 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Sea Lion Beach' (071475a2, scubaspot, fkW 0, verified=false, completezza 2/3, 34.0155, -119.357)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 24.805,0 m); il piano indica 'Seal Lion Beach' (48861efd, 33.9841, -119.6234) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** California · **Paesi:** US

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 071475a2 | Sea Lion Beach | scubaspot | California / US | 34.0155, -119.357 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | 48861efd | Seal Lion Beach | scubaspot | California / US | 33.9841, -119.6234 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Seal Lion Beach”↔“Sea Lion Beach” 24.805,0 m

### R131 · C-166 · Amazon — diametro 24,72 km, dist 24.716,6 m – 24.716,6 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Amazon' (eb29f882, opendivemap, fkW 0, verified=false, completezza 2/3, -23.8992, 35.6319)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 24.717,0 m); il piano indica 'Amazon' (eb29f882, -23.8992, 35.6319) = keeper
- **Regioni:** Mozambique / Inhambane · **Paesi:** MZ

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | eb29f882 | Amazon | opendivemap | Mozambique / MZ | -23.8992, 35.6319 | 0/0 | 0 | 12 | 0 | ★ keeper, ◆ medoide |
| 2 | 62bb11b1 | Amazon | scubaspot | Inhambane / MZ | -23.6908999999999, 35.5471000000021 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Amazon”↔“Amazon” 24.716,6 m

### R132 · C-164 · Northern Exposure — diametro 24,11 km, dist 24.107,4 m – 24.107,4 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Northern Exposure' (e0abae06, opendivemap, fkW 0, verified=false, completezza 2/3, 12.0466, -61.7767)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 24.107,0 m); il piano indica 'Northern Exposure' (e0abae06, 12.0466, -61.7767) = keeper
- **Regioni:** Grenada / Saint Patrick · **Paesi:** GD
- **Conflitti attributi:** depth_max range 12 m (>10 m)

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | e0abae06 | Northern Exposure | opendivemap | Grenada / GD | 12.0466, -61.7767 | 0/0 | 0 | 12 | 0 | ★ keeper, ◆ medoide |
| 2 | 70587100 | Northern Exposure | scubaboard | Saint Patrick / GD | 12.2, -61.62 | 0/0 | 0 | 12 | 0 | tonda 2dp |

Distanze: “Northern Exposure”↔“Northern Exposure” 24.107,4 m

### R133 · C-12 · Coral Garden — diametro 23,81 km, dist 3034,5 m – 23.808,2 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 36 · righe 3
- **Keeper suggerito ★:** 'Coral Garden' (26c1690d, scubaspot, fkW 0, verified=false, completezza 2/3, 2.07720000000005, 118.401800000003)
- **Medoide ◆:** 'Coral Gardens' (4a872bf5, 1.88240000000005, 118.442600000003, somma distanze 25.165,0 m) — **≠ keeper: coordinata da scegliere a mano**
- **Regioni:** Kalimantan Timur · **Paesi:** ID

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 26c1690d | Coral Garden | scubaspot | Kalimantan Timur / ID | 2.07720000000005, 118.401800000003 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | 4a872bf5 | Coral Gardens | scubaspot | Kalimantan Timur / ID | 1.88240000000005, 118.442600000003 | 0/0 | 0 | 12 | 0 | ◆ medoide |
| 3 | 15fc48ce | Coral Gardens | scubaboard | Kalimantan Timur / ID | 1.873725, 118.468488 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Coral Gardens”↔“Coral Gardens” 3034,5 m · “Coral Gardens”↔“Coral Garden” 22.130,2 m · “Coral Gardens”↔“Coral Garden” 23.808,2 m

### R134 · C-163 · Bajo Caldas — diametro 23,75 km, dist 23.751,5 m – 23.751,5 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Bajo Caldas' (56a99593, opendivemap, fkW 0, verified=false, completezza 2/3, 9.1613, -76.244)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 23.751,0 m); il piano indica 'Bajo Caldas' (56a99593, 9.1613, -76.244) = keeper
- **Regioni:** Colombia / Córdoba · **Paesi:** CO

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 56a99593 | Bajo Caldas | opendivemap | Colombia / CO | 9.1613, -76.244 | 0/0 | 0 | 12 | 0 | ★ keeper, ◆ medoide |
| 2 | 44a70566 | Bajo Caldas | scubaspot | Córdoba / CO | 9.36909999999999, -76.1938999999986 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Bajo Caldas”↔“Bajo Caldas” 23.751,5 m

### R135 · C-162 · New Drop Off — diametro 22,23 km, dist 22.225,8 m – 22.225,8 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'New Drop Off' (e1b2c367, dive_map_vision, fkW 0, verified=false, completezza 3/3, 7.2450088284123, 134.389595976463)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 22.226,0 m); il piano indica 'New Drop Off' (e1b2c367, 7.2450088284123, 134.389595976463) = keeper
- **Regioni:** Rock Islands / Peleliu · **Paesi:** PW

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | e1b2c367 | New Drop Off | dive_map_vision | Rock Islands / PW | 7.2450088284123, 134.389595976463 | 0/0 | 0 | 12 | 0 | ★ keeper, ◆ medoide |
| 2 | 4ad0cefb | New Drop-Off | scubaspot | Peleliu / PW | 7.11590000000002, 134.235800000004 | 0/0 | 0 | 12 | 0 |  |

Distanze: “New Drop Off”↔“New Drop-Off” 22.225,8 m

### R136 · C-277 · Storsand — diametro 21,84 km, dist 21.840,3 m – 21.840,3 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 12 · righe 2
- **Keeper suggerito ★:** 'Storsand' (bd525a1e, scubaboard, fkW 0, verified=false, completezza 2/3, 59.643241, 10.606313)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 21.840,0 m); il piano indica 'Storsand' (bd525a1e, 59.643241, 10.606313) = keeper
- **Regioni:** Buskerud · **Paesi:** NO

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | bd525a1e | Storsand | scubaboard | Buskerud / NO | 59.643241, 10.606313 | 0/0 | 0 | 12 | 0 | ★ keeper, ◆ medoide |
| 2 | 8e4b7207 | Storesand | scubaboard | Buskerud / NO | 59.738579, 10.266037 | 0/0 | 0 | 0 | 0 |  |

Distanze: “Storsand”↔“Storesand” 21.840,3 m

### R137 · C-161 · Hafen — diametro 21,54 km, dist 21.536,0 m – 21.536,0 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`); paesi diversi (`multiple_countries`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Hafen' (04660025, scubaspot, fkW 0, verified=false, completezza 2/3, 47.7488000000002, 9.13340000000199)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 21.536,0 m); il piano indica 'Hafen' (9fe08365, 47.651817, 8.8843) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Baden-Württemberg / Thurgau · **Paesi:** DE, CH

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 04660025 | Hafen | scubaspot | Baden-Württemberg / DE | 47.7488000000002, 9.13340000000199 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | 9fe08365 | Hafen | scubaboard | Thurgau / CH | 47.651817, 8.8843 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Hafen”↔“Hafen” 21.536,0 m

### R138 · C-276 · Pinnacle — diametro 21,53 km, dist 21.534,1 m – 21.534,1 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Pinnacle' (2506a5ba, opendivemap, fkW 0, verified=false, completezza 2/3, -17.363, 177.167)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 21.534,0 m); il piano indica 'Pinnacles' (ea2f87c8, -17.1704, 177.1882) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Fiji · **Paesi:** FJ

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 2506a5ba | Pinnacle | opendivemap | Fiji / FJ | -17.363, 177.167 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | ea2f87c8 | Pinnacles | opendivemap | Fiji / FJ | -17.1704, 177.1882 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Pinnacles”↔“Pinnacle” 21.534,1 m

### R139 · C-160 · Checkers — diametro 21,43 km, dist 21.425,7 m – 21.425,7 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Checkers' (e9a097cb, opendivemap, fkW 0, verified=false, completezza 2/3, -26.9013, 33.1011)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 21.426,0 m); il piano indica 'Checkers' (e9a097cb, -26.9013, 33.1011) = keeper
- **Regioni:** Mozambique / Maputo · **Paesi:** MZ
- **Conflitti attributi:** depth_max range 12 m (>10 m)

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | e9a097cb | Checkers | opendivemap | Mozambique / MZ | -26.9013, 33.1011 | 0/0 | 0 | 12 | 0 | ★ keeper, ◆ medoide |
| 2 | b33b165a | Checkers | scubaspot | Maputo / MZ | -26.8176999999999, 32.906500000002 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Checkers”↔“Checkers” 21.425,7 m

### R140 · C-152 · Kimud Shoal — diametro 21,26 km, dist 6550,9 m – 21.259,2 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 36 · righe 3
- **Keeper suggerito ★:** 'Kimud Shoal' (6419f350, scuba_guide, fkW 0, verified=false, completezza 3/3, 11.36, 124.16)
- **Medoide ◆:** 'Kimud Shoal' (6419f350, 11.36, 124.16, somma distanze 25.823,0 m) — coincide col keeper
- **Regioni:** Cebu / Malapascua · **Paesi:** PH

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 6419f350 | Kimud Shoal | scuba_guide | Cebu / PH | 11.36, 124.16 | 0/0 | 0 | 12 | 0 | ★ keeper, ◆ medoide, tonda 2dp |
| 2 | 9e718873 | Kemud Shoal | dive_map_vision | Malapascua / PH | 11.3509646083543, 124.100620853597 | 0/0 | 0 | 12 | 0 |  |
| 3 | 844e640a | Kimud Shoal | scubaspot | Cebu / PH | 11.1946000000001, 124.212800000003 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Kimud Shoal”↔“Kimud Shoal” 19.271,8 m · “Kimud Shoal”↔“Kemud Shoal” 21.259,2 m · “Kimud Shoal”↔“Kemud Shoal” 6550,9 m

### R141 · C-332 · Potato Reef — diametro 21,14 km, dist 21.138,1 m – 21.138,1 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Potato Reef' (07451af7, scubaspot, fkW 0, verified=false, completezza 2/3, 4.26170000000005, 73.5315000000027)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 21.138,0 m); il piano indica 'Potato Reef, Thulusdhoo' (b59a9212, 4.40000000000005, 73.6623000000028) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Malé / Kaafu · **Paesi:** MV

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 07451af7 | Potato Reef | scubaspot | Malé / MV | 4.26170000000005, 73.5315000000027 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | b59a9212 | Potato Reef, Thulusdhoo | scubaspot | Kaafu / MV | 4.40000000000005, 73.6623000000028 | 0/0 | 0 | 12 | 0 | ◆ medoide, tonda 2dp |

Distanze: “Potato Reef, Thulusdhoo”↔“Potato Reef” 21.138,1 m

### R142 · C-159 · Bass City — diametro 21,13 km, dist 21.127,9 m – 21.127,9 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Bass City' (f78fdaec, opendivemap, fkW 0, verified=false, completezza 2/3, -26.8448, 33.0929)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 21.128,0 m); il piano indica 'Bass City' (f78fdaec, -26.8448, 33.0929) = keeper
- **Regioni:** Mozambique / Maputo · **Paesi:** MZ
- **Conflitti attributi:** depth_max range 11 m (>10 m)

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | f78fdaec | Bass City | opendivemap | Mozambique / MZ | -26.8448, 33.0929 | 0/0 | 0 | 12 | 0 | ★ keeper, ◆ medoide |
| 2 | f49a4471 | Bass City | scubaspot | Maputo / MZ | -26.7437999999999, 32.912600000002 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Bass City”↔“Bass City” 21.127,9 m

### R143 · C-273 · Dahrat Abid — diametro 20,98 km, dist 20.979,4 m – 20.979,4 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Dahrat Abid' (c0dae03d, dive_site, fkW 0, verified=false, completezza 2/3, 18.4919821630728, 38.7975311279297)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 20.979,0 m); il piano indica 'Dahrat Abid' (c0dae03d, 18.4919821630728, 38.7975311279297) = keeper
- **Regioni:** Red Sea / Red Sea State · **Paesi:** SD

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | c0dae03d | Dahrat Abid | dive_site | Red Sea / SD | 18.4919821630728, 38.7975311279297 | 0/0 | 0 | 12 | 0 | ★ keeper, ◆ medoide |
| 2 | 74ea490e | Daharat Abida | overpass | Red Sea State / SD | 18.5028321, 38.5989095 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Dahrat Abid”↔“Daharat Abida” 20.979,4 m

### R144 · C-158 · Instant Replay — diametro 20,92 km, dist 20.922,3 m – 20.922,3 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Instant Replay' (2de33479, opendivemap, fkW 0, verified=false, completezza 2/3, -17.2903, 178.4521)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 20.922,0 m); il piano indica 'Instant Replay' (3691577a, -17.3182, 178.647000000005) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Fiji / Central · **Paesi:** FJ

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 2de33479 | Instant Replay | opendivemap | Fiji / FJ | -17.2903, 178.4521 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | 3691577a | Instant Replay | scubaspot | Central / FJ | -17.3182, 178.647000000005 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Instant Replay”↔“Instant Replay” 20.922,3 m

### R145 · C-272 · Baramamay — diametro 20,44 km, dist 20.440,3 m – 20.440,3 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Baramamay' (17054cae, scubaspot, fkW 0, verified=false, completezza 2/3, -13.7053999999999, 47.6786000000022)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 20.440,0 m); il piano indica 'Baramahamay' (75ee9fcc, -13.701863, 47.867775) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Diana · **Paesi:** MG

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 17054cae | Baramamay | scubaspot | Diana / MG | -13.7053999999999, 47.6786000000022 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | 75ee9fcc | Baramahamay | scubaboard | Diana / MG | -13.701863, 47.867775 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Baramahamay”↔“Baramamay” 20.440,3 m

### R146 · C-156 · Blue Lagoon — diametro 20,24 km, dist 20.239,2 m – 20.239,2 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Blue Lagoon' (a37fedc7, scubaspot, fkW 0, verified=false, completezza 2/3, 43.5267000000001, 15.959500000002)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 20.239,0 m); il piano indica 'Blue Lagoon' (c01af19c, 43.440278, 16.180278) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Šibensko-Kninska / Splitsko-Dalmatinska · **Paesi:** HR

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | a37fedc7 | Blue Lagoon | scubaspot | Šibensko-Kninska / HR | 43.5267000000001, 15.959500000002 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | c01af19c | Blue Lagoon | scubaboard | Splitsko-Dalmatinska / HR | 43.440278, 16.180278 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Blue Lagoon”↔“Blue Lagoon” 20.239,2 m

### R147 · C-155 · Nemo’s Playground — diametro 20,14 km, dist 20.137,5 m – 20.137,5 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Nemo’s Playground' (41a9ac34, opendivemap, fkW 0, verified=false, completezza 2/3, -17.3366, 178.3659)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 20.137,0 m); il piano indica 'Nemo's Playground' (e01b93b2, -17.2401, 178.526400000005) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Fiji / Western · **Paesi:** FJ

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 41a9ac34 | Nemo’s Playground | opendivemap | Fiji / FJ | -17.3366, 178.3659 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | e01b93b2 | Nemo's Playground | scubaspot | Western / FJ | -17.2401, 178.526400000005 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Nemo's Playground”↔“Nemo’s Playground” 20.137,5 m

### R148 · C-0 · Sandy Cove — diametro 20,09 km, dist 759,5 m – 20.088,3 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 36 · righe 3
- **Keeper suggerito ★:** 'Sandy Cove' (ecb1e8ee, wikivoyage, fkW 0, verified=true, completezza 2/3, -33.981667, 18.360833)
- **Medoide ◆:** 'Sandy Cove' (ecb1e8ee, -33.981667, 18.360833, somma distanze 20.240,0 m) — coincide col keeper
- **Regioni:** Cape Peninsula and False Bay / Western Cape · **Paesi:** ZA
- **Conflitti attributi:** depth_max range 24 m (>10 m)

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | ecb1e8ee | Sandy Cove | wikivoyage | Cape Peninsula and False Bay / ZA | -33.981667, 18.360833 | 0/0 | 0 | 12 | 0 | ★ keeper, ◆ medoide |
| 2 | b4e2a3ba | Sunny Cove | wikivoyage | Cape Peninsula and False Bay / ZA | -34.144667, 18.438333 | 0/0 | 0 | 12 | 0 |  |
| 3 | cb582aaa | Sandy Cove | scubaspot | Western Cape / ZA | -33.9750999999999, 18.363100000002 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Sandy Cove”↔“Sandy Cove” 759,5 m · “Sandy Cove”↔“Sunny Cove” 19.480,1 m · “Sandy Cove”↔“Sunny Cove” 20.088,3 m

### R149 · C-270 · Sv. Nikola — diametro 19,89 km, dist 19.891,0 m – 19.891,0 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Sv. Nikola' (892e6814, scubaspot, fkW 0, verified=false, completezza 2/3, 45.2218000000001, 13.586000000002)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 19.891,0 m); il piano indica 'Sv. Nikol' (99ea4a9b, 45.044661, 13.62133) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Istarska · **Paesi:** HR

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 892e6814 | Sv. Nikola | scubaspot | Istarska / HR | 45.2218000000001, 13.586000000002 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | 99ea4a9b | Sv. Nikol | scubaboard | Istarska / HR | 45.044661, 13.62133 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Sv. Nikol”↔“Sv. Nikola” 19.891,0 m

### R150 · C-2 · Nassero Thila — diametro 19,00 km, dist 2008,7 m – 19.002,0 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 36 · righe 3
- **Keeper suggerito ★:** 'Nassero Thila' (559b4e23, scubaspot, fkW 0, verified=false, completezza 2/3, 4.39620000000004, 73.4004000000025)
- **Medoide ◆:** 'Nassimo Thila' (3c0a03df, 4.28550000000005, 73.5154000000027, somma distanze 19.732,0 m) — **≠ keeper: coordinata da scegliere a mano**
- **Regioni:** Kaafu / Malé · **Paesi:** MV

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 559b4e23 | Nassero Thila | scubaspot | Kaafu / MV | 4.39620000000004, 73.4004000000025 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | 3c0a03df | Nassimo Thila | scubaspot | Malé / MV | 4.28550000000005, 73.5154000000027 | 0/0 | 0 | 12 | 0 | ◆ medoide |
| 3 | 8020fc44 | Nassimo Thila | scubaboard | Malé / MV | 4.288298, 73.533297 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Nassimo Thila”↔“Nassimo Thila” 2008,7 m · “Nassimo Thila”↔“Nassero Thila” 19.002,0 m · “Nassimo Thila”↔“Nassero Thila” 17.722,9 m

### R151 · C-151 · Target Reef — diametro 18,77 km, dist 18.772,1 m – 18.772,1 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Target Reef' (c45acad1, wikivoyage, fkW 0, verified=true, completezza 2/3, -34.176983, 18.453767)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 18.772,0 m); il piano indica 'Target Reef' (c7375117, -34.3385999999999, 18.512800000002) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Cape Peninsula and False Bay / Western Cape · **Paesi:** ZA

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | c45acad1 | Target Reef | wikivoyage | Cape Peninsula and False Bay / ZA | -34.176983, 18.453767 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | c7375117 | Target Reef | scubaspot | Western Cape / ZA | -34.3385999999999, 18.512800000002 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Target Reef”↔“Target Reef” 18.772,1 m

### R152 · C-267 · MR Site - Tug — diametro 18,58 km, dist 18.575,7 m – 18.575,7 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'MR Site - Tug' (ca6f3a71, opendiving, fkW 0, verified=false, completezza 2/3, 30.44395, -81.217567)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 18.576,0 m); il piano indica 'MR Site - Tug' (ca6f3a71, 30.44395, -81.217567) = keeper
- **Regioni:** Florida · **Paesi:** US

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | ca6f3a71 | MR Site - Tug | opendiving | Florida / US | 30.44395, -81.217567 | 0/0 | 0 | 12 | 0 | ★ keeper, ◆ medoide |
| 2 | bb34db58 | MG Site - Tug | opendiving | Florida / US | 30.302167, -81.115167 | 0/0 | 0 | 12 | 0 |  |

Distanze: “MR Site - Tug”↔“MG Site - Tug” 18.575,7 m

### R153 · C-266 · Les pains de sucre — diametro 18,55 km, dist 18.549,3 m – 18.549,3 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Les pains de sucre' (6840b2d9, scubaboard, fkW 0, verified=false, completezza 2/3, 43.175164, 5.397509)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 18.549,0 m); il piano indica 'Le Pain de Sucre' (ec017873, 43.15585, 5.624683) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Bouches-du-Rhône · **Paesi:** FR

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 6840b2d9 | Les pains de sucre | scubaboard | Bouches-du-Rhône / FR | 43.175164, 5.397509 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | ec017873 | Le Pain de Sucre | scubaboard | Bouches-du-Rhône / FR | 43.15585, 5.624683 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Le Pain de Sucre”↔“Les pains de sucre” 18.549,3 m

### R154 · C-330 · Beyru Madivaru — diametro 18,44 km, dist 18.438,3 m – 18.438,3 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Beyru Madivaru' (6b41e148, scubaspot, fkW 0, verified=false, completezza 2/3, 4.12380000000005, 72.9427000000023)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 18.438,0 m); il piano indica 'Madivaru Beyru' (b862ed4d, 4.27860000000005, 73.0023000000024) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Alifu Alifu · **Paesi:** MV

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 6b41e148 | Beyru Madivaru | scubaspot | Alifu Alifu / MV | 4.12380000000005, 72.9427000000023 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | b862ed4d | Madivaru Beyru | scubaspot | Alifu Alifu / MV | 4.27860000000005, 73.0023000000024 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Madivaru Beyru”↔“Beyru Madivaru” 18.438,3 m

### R155 · C-329 · The Sisters Rocks — diametro 18,26 km, dist 18.262,3 m – 18.262,3 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'The Sisters Rocks' (ed2cbdc9, scubaspot, fkW 0, verified=false, completezza 2/3, 11.3314, -60.645299999998)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 18.262,0 m); il piano indica 'The Sisters Rocks' (ed2cbdc9, 11.3314, -60.645299999998) = keeper
- **Regioni:** Eastern Tobago · **Paesi:** TT

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | ed2cbdc9 | The Sisters Rocks | scubaspot | Eastern Tobago / TT | 11.3314, -60.645299999998 | 0/0 | 0 | 12 | 0 | ★ keeper, ◆ medoide |
| 2 | 10e54d38 | Sisters Rocks | scubaboard | Eastern Tobago / TT | 11.275, -60.488 | 0/0 | 0 | 12 | 0 |  |

Distanze: “The Sisters Rocks”↔“Sisters Rocks” 18.262,3 m

### R156 · C-265 · Donkalo Thila — diametro 18,15 km, dist 18.154,8 m – 18.154,8 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Donkalo Thila' (6e9c08e5, scubaspot, fkW 0, verified=false, completezza 2/3, 3.95330000000004, 72.7175000000023)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 18.155,0 m); il piano indica 'Donagali Thila' (f3f8203a, 4.09700000000004, 72.7952000000023) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Alifu Alifu · **Paesi:** MV

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 6e9c08e5 | Donkalo Thila | scubaspot | Alifu Alifu / MV | 3.95330000000004, 72.7175000000023 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | f3f8203a | Donagali Thila | scubaspot | Alifu Alifu / MV | 4.09700000000004, 72.7952000000023 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Donagali Thila”↔“Donkalo Thila” 18.154,8 m

### R157 · C-150 · Malongane Ledge — diametro 18,14 km, dist 18.144,3 m – 18.144,3 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Malongane Ledge' (7d2f41fb, opendivemap, fkW 0, verified=false, completezza 2/3, -26.7902, 33.1055)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 18.144,0 m); il piano indica 'Malongane Ledge' (7d2f41fb, -26.7902, 33.1055) = keeper
- **Regioni:** Mozambique / Maputo · **Paesi:** MZ
- **Conflitti attributi:** depth_max range 13 m (>10 m)

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 7d2f41fb | Malongane Ledge | opendivemap | Mozambique / MZ | -26.7902, 33.1055 | 0/0 | 0 | 12 | 0 | ★ keeper, ◆ medoide |
| 2 | 38477980 | Malongane Ledge | scubaspot | Maputo / MZ | -26.7995999999999, 32.923000000002 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Malongane Ledge”↔“Malongane Ledge” 18.144,3 m

### R158 · C-149 · Daini Koyomaru Wreck — diametro 18,03 km, dist 18.029,3 m – 18.029,3 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Daini Koyomaru Wreck' (55027c0d, scubaspot, fkW 0, verified=false, completezza 2/3, 13.9035, -61.081599999998)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 18.029,0 m); il piano indica 'Daini Koyomaru Wreck' (a06201fa, 14.05, -61.01) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Soufrière / Castries · **Paesi:** LC

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 55027c0d | Daini Koyomaru Wreck | scubaspot | Soufrière / LC | 13.9035, -61.081599999998 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | a06201fa | Daini Koyomaru Wreck | scubaboard | Castries / LC | 14.05, -61.01 | 0/0 | 0 | 12 | 0 | ◆ medoide, tonda 2dp |

Distanze: “Daini Koyomaru Wreck”↔“Daini Koyomaru Wreck” 18.029,3 m

### R159 · C-264 · Dolphin Den — diametro 17,98 km, dist 17.981,0 m – 17.981,0 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Dolphin Den' (2451d167, opendivemap, fkW 0, verified=false, completezza 2/3, 16.3298, -86.53)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 17.981,0 m); il piano indica 'Dolphins Den' (dc53fa5b, 16.4143, -86.3863) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Honduras · **Paesi:** HN

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 2451d167 | Dolphin Den | opendivemap | Honduras / HN | 16.3298, -86.53 | 0/0 | 0 | 12 | 0 | ★ keeper, tonda 2dp |
| 2 | dc53fa5b | Dolphins Den | opendivemap | Honduras / HN | 16.4143, -86.3863 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Dolphins Den”↔“Dolphin Den” 17.981,0 m

### R160 · C-147 · Pamir, wreck — diametro 17,86 km, dist 17.859,3 m – 17.859,3 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Pamir, wreck' (9c871326, opendivemap, fkW 0, verified=false, completezza 1/3, 13.2576, -59.6468)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 17.859,0 m); il piano indica 'Pamir, wreck' (9c871326, 13.2576, -59.6468) = keeper
- **Regioni:** Barbados / Saint Michael · **Paesi:** BB
- **Conflitti attributi:** depth_max range 14 m (>10 m)

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 9c871326 | Pamir, wreck | opendivemap | Barbados / BB | 13.2576, -59.6468 | 0/0 | 0 | 12 | 0 | ★ keeper, ◆ medoide |
| 2 | 91b8bd05 | Pamir Wreck | scubaboard | Saint Michael / BB | 13.1, -59.615 | 0/0 | 0 | 12 | 0 | tonda 2dp |

Distanze: “Pamir, wreck”↔“Pamir Wreck” 17.859,3 m

### R161 · C-328 · Jan Heweliusz Wreck — diametro 17,85 km, dist 17.849,8 m – 17.849,8 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Jan Heweliusz Wreck' (80aa0338, scubaboard, fkW 0, verified=true, completezza 2/3, 54.6075, 14.217833)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 17.850,0 m); il piano indica 'Jan Heweliusz' (96d61912, 54.6802000000001, 13.970500000002) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Mecklenburg-Vorpommern · **Paesi:** DE

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 80aa0338 | Jan Heweliusz Wreck | scubaboard | Mecklenburg-Vorpommern / DE | 54.6075, 14.217833 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | 96d61912 | Jan Heweliusz | scubaspot | Mecklenburg-Vorpommern / DE | 54.6802000000001, 13.970500000002 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Jan Heweliusz”↔“Jan Heweliusz Wreck” 17.849,8 m

### R162 · C-23 · La Reinita — diametro 17,71 km, dist 4679,9 m – 17.713,9 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 36 · righe 3
- **Keeper suggerito ★:** 'La Reinita' (07bcb43c, scubaspot, fkW 0, verified=false, completezza 2/3, 24.2858, -109.956699999999)
- **Medoide ◆:** 'La Reinita' (312ad708, 24.325057, -109.940051, somma distanze 18.045,0 m) — **≠ keeper: coordinata da scegliere a mano**
- **Regioni:** Baja California Sur · **Paesi:** MX

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 07bcb43c | La Reinita | scubaspot | Baja California Sur / MX | 24.2858, -109.956699999999 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | 312ad708 | La Reinita | scubaboard | Baja California Sur / MX | 24.325057, -109.940051 | 0/0 | 0 | 12 | 0 | ◆ medoide |
| 3 | a9ae3bf3 | La Reina | scubaboard | Baja California Sur / MX | 24.444962, -109.949284 | 0/0 | 0 | 12 | 0 |  |

Distanze: “La Reinita”↔“La Reinita” 4679,9 m · “La Reinita”↔“La Reina” 13.365,6 m · “La Reinita”↔“La Reina” 17.713,9 m

### R163 · C-263 · Coral Gardens — diametro 17,66 km, dist 17.662,4 m – 17.662,4 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Coral Gardens' (bd412747, scubaspot, fkW 0, verified=false, completezza 2/3, 17.9036, -87.9599999999995)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 17.662,0 m); il piano indica 'Coral Garden' (e1e748de, 17.749918, -88.002183) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Belize · **Paesi:** BZ

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | bd412747 | Coral Gardens | scubaspot | Belize / BZ | 17.9036, -87.9599999999995 | 0/0 | 0 | 12 | 0 | ★ keeper, tonda 2dp |
| 2 | e1e748de | Coral Garden | scubaboard | Belize / BZ | 17.749918, -88.002183 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Coral Garden”↔“Coral Gardens” 17.662,4 m

### R164 · C-138 · Pedra do Alto — diametro 17,47 km, dist 3545,0 m – 17.469,8 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 36 · righe 3
- **Keeper suggerito ★:** 'Pedra do Alto' (2f6d0ed4, scubaspot, fkW 0, verified=false, completezza 2/3, 37.0316, -8.20929999999804)
- **Medoide ◆:** 'Pedra do Alto' (2f6d0ed4, 37.0316, -8.20929999999804, somma distanze 18.954,0 m) — coincide col keeper
- **Regioni:** Faro · **Paesi:** PT

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 2f6d0ed4 | Pedra do Alto | scubaspot | Faro / PT | 37.0316, -8.20929999999804 | 0/0 | 0 | 12 | 0 | ★ keeper, ◆ medoide |
| 2 | abb5bd14 | Pedr Do Alto | scubaspot | Faro / PT | 37.0478, -8.17489999999804 | 0/0 | 0 | 12 | 0 |  |
| 3 | f542565c | Pedra do Alto | scubaboard | Faro / PT | 37.098889, -8.361111 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Pedra do Alto”↔“Pedra do Alto” 15.408,5 m · “Pedra do Alto”↔“Pedr Do Alto” 17.469,8 m · “Pedra do Alto”↔“Pedr Do Alto” 3545,0 m

### R165 · C-261 · Bundengi Reef — diametro 17,28 km, dist 17.279,8 m – 17.279,8 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Bundengi Reef' (9f11e1dd, scubaspot, fkW 0, verified=false, completezza 2/3, -21.9387, 114.183800000003)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 17.280,0 m); il piano indica 'Bundengi Reef' (9f11e1dd, -21.9387, 114.183800000003) = keeper
- **Regioni:** Western Australia · **Paesi:** AU

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 9f11e1dd | Bundengi Reef | scubaspot | Western Australia / AU | -21.9387, 114.183800000003 | 0/0 | 0 | 12 | 0 | ★ keeper, ◆ medoide |
| 2 | 4b633376 | Bundegi Reef | scubaboard | Western Australia / AU | -21.7833, 114.1833 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Bundengi Reef”↔“Bundegi Reef” 17.279,8 m

### R166 · C-86 · Moc Che Deep — diametro 17,12 km, dist 8610,1 m – 17.122,9 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 36 · righe 3
- **Keeper suggerito ★:** 'Moc Che Deep' (0e3d8e8b, opendivemap, fkW 0, verified=false, completezza 2/3, 20.6396, -87.0393)
- **Medoide ◆:** 'Moc-Che Deep' (be5ec70c, 20.6726, -86.9639999999994, somma distanze 17.262,0 m) — **≠ keeper: coordinata da scegliere a mano**
- **Regioni:** Mexico / Quintana Roo · **Paesi:** MX

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 0e3d8e8b | Moc Che Deep | opendivemap | Mexico / MX | 20.6396, -87.0393 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | be5ec70c | Moc-Che Deep | scubaspot | Quintana Roo / MX | 20.6726, -86.9639999999994 | 0/0 | 0 | 12 | 0 | ◆ medoide |
| 3 | bbec9332 | Moc Che Deep | scubaboard | Quintana Roo / MX | 20.686753, -86.882629 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Moc-Che Deep”↔“Moc Che Deep” 8610,1 m · “Moc-Che Deep”↔“Moc Che Deep” 8651,4 m · “Moc Che Deep”↔“Moc Che Deep” 17.122,9 m

### R167 · C-24 · Manta Reef — diametro 16,94 km, dist 5001,2 m – 16.944,4 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 36 · righe 3
- **Keeper suggerito ★:** 'Manta Reef' (764c5793, scuba_guide, fkW 0, verified=false, completezza 3/3, -23.95, 35.54)
- **Medoide ◆:** 'Manta Reef' (764c5793, -23.95, 35.54, somma distanze 16.960,0 m) — coincide col keeper
- **Regioni:** Inhambane · **Paesi:** MZ

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 764c5793 | Manta Reef | scuba_guide | Inhambane / MZ | -23.95, 35.54 | 0/0 | 0 | 12 | 0 | ★ keeper, ◆ medoide, tonda 2dp |
| 2 | a044cdbd | Manta Reef | scubaspot | Inhambane / MZ | -23.9931999999999, 35.5263000000021 | 0/0 | 0 | 12 | 0 |  |
| 3 | 27d876b4 | Manta Reef Tofo | scubaboard | Inhambane / MZ | -23.85, 35.5833 | 0/0 | 0 | 12 | 0 | tonda 2dp |

Distanze: “Manta Reef”↔“Manta Reef” 5001,2 m · “Manta Reef”↔“Manta Reef Tofo” 16.944,4 m · “Manta Reef”↔“Manta Reef Tofo” 11.959,1 m

### R168 · C-143 · Photographer's Reef — diametro 16,37 km, dist 16.372,2 m – 16.372,2 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Photographer's Reef' (a94b6632, wikivoyage, fkW 0, verified=true, completezza 2/3, -34.19745, 18.457283)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 16.372,0 m); il piano indica 'Photographer's Reef' (dbcd45ce, -34.08, 18.35) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Cape Peninsula and False Bay / Western Cape · **Paesi:** ZA
- **Conflitti attributi:** depth_max range 22 m (>10 m)

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | a94b6632 | Photographer's Reef | wikivoyage | Cape Peninsula and False Bay / ZA | -34.19745, 18.457283 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | dbcd45ce | Photographer's Reef | scubaboard | Western Cape / ZA | -34.08, 18.35 | 0/0 | 0 | 12 | 0 | ◆ medoide, tonda 2dp |

Distanze: “Photographer's Reef”↔“Photographer's Reef” 16.372,2 m

### R169 · C-258 · Bass Rocks — diametro 16,27 km, dist 16.266,2 m – 16.266,2 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Bass Rocks' (903b413e, scubaspot, fkW 0, verified=false, completezza 2/3, 42.6039, -70.6310999999986)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 16.266,0 m); il piano indica 'Bass Rock' (e576b758, 42.697819, -70.783588) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Massachusetts · **Paesi:** US

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 903b413e | Bass Rocks | scubaspot | Massachusetts / US | 42.6039, -70.6310999999986 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | e576b758 | Bass Rock | scubaboard | Massachusetts / US | 42.697819, -70.783588 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Bass Rock”↔“Bass Rocks” 16.266,2 m

### R170 · C-257 · Porto — diametro 16,23 km, dist 16.226,0 m – 16.226,0 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 12 · righe 2
- **Keeper suggerito ★:** 'Porto' (fb72fa3f, scubaboard, fkW 0, verified=false, completezza 2/3, 46.117917, 8.710117)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 16.226,0 m); il piano indica 'Porto' (fb72fa3f, 46.117917, 8.710117) = keeper
- **Regioni:** Ticino · **Paesi:** CH

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | fb72fa3f | Porto | scubaboard | Ticino / CH | 46.117917, 8.710117 | 0/0 | 0 | 12 | 0 | ★ keeper, ◆ medoide |
| 2 | 73c6d08a | Ponte | opendiving | Ticino / CH | 46.22243, 8.85717 | 0/0 | 0 | 0 | 0 |  |

Distanze: “Porto”↔“Ponte” 16.226,0 m

### R171 · C-256 · Wheat Field — diametro 15,81 km, dist 15.811,3 m – 15.811,3 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Wheat Field' (fef1b26f, opendivemap, fkW 0, verified=false, completezza 2/3, -17.3343, 178.3571)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 15.811,0 m); il piano indica 'Wheat Field' (fef1b26f, -17.3343, 178.3571) = keeper
- **Regioni:** Fiji / Western · **Paesi:** FJ

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | fef1b26f | Wheat Field | opendivemap | Fiji / FJ | -17.3343, 178.3571 | 0/0 | 0 | 12 | 0 | ★ keeper, ◆ medoide |
| 2 | 2f72b958 | Wheat Fields | scubaspot | Western / FJ | -17.3002, 178.501700000005 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Wheat Field”↔“Wheat Fields” 15.811,3 m

### R172 · C-255 · De Langspier — diametro 15,77 km, dist 15.771,4 m – 15.771,4 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 0 · righe 2
- **Keeper suggerito ★:** 'De Langspier' (bd4431ce, scubaspot, fkW 0, verified=false, completezza 2/3, 51.6040000000002, 5.53010000000198)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 15.771,0 m); il piano indica 'De Langspier' (bd4431ce, 51.6040000000002, 5.53010000000198) = keeper
- **Regioni:** Noord-Brabant · **Paesi:** NL

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | bd4431ce | De Langspier | scubaspot | Noord-Brabant / NL | 51.6040000000002, 5.53010000000198 | 0/0 | 0 | 0 | 0 | ★ keeper, ◆ medoide |
| 2 | 5903f621 | Langspier | scubaboard | Noord-Brabant / NL | 51.603745, 5.301737 | 0/0 | 0 | 0 | 0 |  |

Distanze: “De Langspier”↔“Langspier” 15.771,4 m

### R173 · C-254 · Rebocador Marte — diametro 15,57 km, dist 15.572,8 m – 15.572,8 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Rebocador Marte' (73b13403, opendivemap, fkW 0, verified=false, completezza 2/3, -8.3705, -34.7735)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 15.573,0 m); il piano indica 'Remolcador Marte' (d3b2b14e, -8.510403, -34.779968) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Brazil / Pernambuco · **Paesi:** BR

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 73b13403 | Rebocador Marte | opendivemap | Brazil / BR | -8.3705, -34.7735 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | d3b2b14e | Remolcador Marte | scubaboard | Pernambuco / BR | -8.510403, -34.779968 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Remolcador Marte”↔“Rebocador Marte” 15.572,8 m

### R174 · C-140 · Abyss — diametro 15,53 km, dist 15.525,8 m – 15.525,8 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Abyss' (82d0ecd4, opendivemap, fkW 0, verified=false, completezza 2/3, -13.3961, 47.8981)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 15.526,0 m); il piano indica 'Abyss' (82d0ecd4, -13.3961, 47.8981) = keeper
- **Regioni:** Madagascar / Diana · **Paesi:** MG

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 82d0ecd4 | Abyss | opendivemap | Madagascar / MG | -13.3961, 47.8981 | 0/0 | 0 | 12 | 0 | ★ keeper, ◆ medoide |
| 2 | 0ff2f6cd | Abyss | scubaspot | Diana / MG | -13.3738999999999, 48.0398000000022 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Abyss”↔“Abyss” 15.525,8 m

### R175 · C-253 · Madiana — diametro 15,49 km, dist 15.494,5 m – 15.494,5 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Madiana' (ab2d8d88, scubaspot, fkW 0, verified=false, completezza 2/3, 32.4825, -64.7980999999983)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 15.494,0 m); il piano indica 'Montana' (b6ae843f, 32.3766, -64.9053999999984) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Saint George's / Sandys · **Paesi:** BM

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | ab2d8d88 | Madiana | scubaspot | Saint George's / BM | 32.4825, -64.7980999999983 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | b6ae843f | Montana | scubaspot | Sandys / BM | 32.3766, -64.9053999999984 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Montana”↔“Madiana” 15.494,5 m

### R176 · C-139 · Tiger Rock — diametro 15,44 km, dist 15.444,9 m – 15.444,9 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Tiger Rock' (bfc6c7d0, scubaspot, fkW 0, verified=false, completezza 2/3, 9.18720000000005, -82.0707999999992)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 15.445,0 m); il piano indica 'Tiger Rock' (bfc6c7d0, 9.18720000000005, -82.0707999999992) = keeper
- **Regioni:** Bocas del Toro / Ngöbe Buglé · **Paesi:** PA

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | bfc6c7d0 | Tiger Rock | scubaspot | Bocas del Toro / PA | 9.18720000000005, -82.0707999999992 | 0/0 | 0 | 12 | 0 | ★ keeper, ◆ medoide |
| 2 | 9dc1607d | Tiger Rock | scubaboard | Ngöbe Buglé / PA | 9.2167, -81.9333 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Tiger Rock”↔“Tiger Rock” 15.444,9 m

### R177 · C-137 · Mavericks — diametro 15,29 km, dist 15.294,8 m – 15.294,8 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Mavericks' (339d3742, opendivemap, fkW 0, verified=false, completezza 2/3, -26.8187, 33.0549)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 15.295,0 m); il piano indica 'Mavericks' (339d3742, -26.8187, 33.0549) = keeper
- **Regioni:** Mozambique / Maputo · **Paesi:** MZ

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 339d3742 | Mavericks | opendivemap | Mozambique / MZ | -26.8187, 33.0549 | 0/0 | 0 | 12 | 0 | ★ keeper, ◆ medoide |
| 2 | 1793606a | Mavericks | scubaspot | Maputo / MZ | -26.7490999999999, 32.922000000002 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Mavericks”↔“Mavericks” 15.294,8 m

### R178 · C-11 · Ennerdale Wreck — diametro 15,25 km, dist 2815,2 m – 15.253,0 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 36 · righe 3
- **Keeper suggerito ★:** 'Ennerdale Wreck' (842d007b, scuba_guide, fkW 0, verified=false, completezza 3/3, -4.52, 55.53)
- **Medoide ◆:** 'Ennerdale Wreck' (842d007b, -4.52, 55.53, somma distanze 17.908,0 m) — coincide col keeper
- **Regioni:** Mont Fleuri / Glacis / Beau Vallon · **Paesi:** SC

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 842d007b | Ennerdale Wreck | scuba_guide | Mont Fleuri / SC | -4.52, 55.53 | 0/0 | 0 | 12 | 0 | ★ keeper, ◆ medoide, tonda 2dp |
| 2 | fd4ec564 | Ennerdale Wreck | scubaspot | Glacis / SC | -4.50009999999994, 55.5143000000022 | 0/0 | 0 | 12 | 0 |  |
| 3 | 1e4cfc8c | Ennerdale Wreck | scubaboard | Beau Vallon / SC | -4.6, 55.42 | 0/0 | 0 | 12 | 0 | tonda 2dp |

Distanze: “Ennerdale Wreck”↔“Ennerdale Wreck” 2815,2 m · “Ennerdale Wreck”↔“Ennerdale Wreck” 15.253,0 m · “Ennerdale Wreck”↔“Ennerdale Wreck” 15.092,8 m

### R179 · C-252 · Vandhoo Thila — diametro 15,25 km, dist 15.252,6 m – 15.252,6 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Vandhoo Thila' (02e93f35, scubaspot, fkW 0, verified=false, completezza 2/3, 5.52360000000005, 73.0455000000024)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 15.253,0 m); il piano indica 'Vadhoo Thila' (dc194616, 5.40080000000005, 72.9841000000023) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Raa / Baa · **Paesi:** MV

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 02e93f35 | Vandhoo Thila | scubaspot | Raa / MV | 5.52360000000005, 73.0455000000024 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | dc194616 | Vadhoo Thila | scubaspot | Baa / MV | 5.40080000000005, 72.9841000000023 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Vadhoo Thila”↔“Vandhoo Thila” 15.252,6 m

### R180 · C-326 · Camping-Brücke — diametro 14,98 km, dist 14.975,4 m – 14.975,4 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 12 · righe 2
- **Keeper suggerito ★:** 'Camping-Brücke' (1e91bbc7, scubaboard, fkW 0, verified=false, completezza 2/3, 47.685617, 8.6605)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 14.975,0 m); il piano indica 'Brücke-Camping' (f966526e, 47.66047, 8.85699) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Zürich / Thurgau · **Paesi:** CH

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 1e91bbc7 | Camping-Brücke | scubaboard | Zürich / CH | 47.685617, 8.6605 | 0/0 | 0 | 0 | 0 | ★ keeper |
| 2 | f966526e | Brücke-Camping | opendiving | Thurgau / CH | 47.66047, 8.85699 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Brücke-Camping”↔“Camping-Brücke” 14.975,4 m

### R181 · C-325 · Olive Branch (Wrack) — diametro 14,96 km, dist 14.963,3 m – 14.963,3 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`); regioni diverse (stringhe) (`multiple_regions`); paesi diversi (`multiple_countries`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Olive Branch (Wrack)' (bb03a3bc, overpass, fkW 0, verified=true, completezza 2/3, 43.9316667, -76.7366667)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 14.963,0 m); il piano indica 'Olive Branch (Wrack)' (bb03a3bc, 43.9316667, -76.7366667) = keeper
- **Regioni:** Prince Edward County / New York · **Paesi:** CA, US

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | bb03a3bc | Olive Branch (Wrack) | overpass | Prince Edward County / CA | 43.9316667, -76.7366667 | 0/0 | 0 | 12 | 0 | ★ keeper, ◆ medoide |
| 2 | 649d3580 | Olive Branch | scubaspot | New York / US | 43.9187, -76.5506999999987 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Olive Branch (Wrack)”↔“Olive Branch” 14.963,3 m

### R182 · C-135 · Angarosh — diametro 14,91 km, dist 14.911,0 m – 14.911,0 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Angarosh' (f071e897, scuba_guide, fkW 0, verified=false, completezza 3/3, 20.9, 37.3)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 14.911,0 m); il piano indica 'Angarosh' (f071e897, 20.9, 37.3) = keeper
- **Regioni:** Red Sea / Red Sea State · **Paesi:** SD
- **Conflitti attributi:** depth_max range 15 m (>10 m)

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | f071e897 | Angarosh | scuba_guide | Red Sea / SD | 20.9, 37.3 | 0/0 | 0 | 12 | 0 | ★ keeper, ◆ medoide, tonda 2dp |
| 2 | 3f2a1cc2 | Angarosh | overpass | Red Sea State / SD | 20.8632051, 37.4380164 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Angarosh”↔“Angarosh” 14.911,0 m

### R183 · C-133 · Tupai — diametro 14,55 km, dist 14.546,9 m – 14.546,9 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Tupai' (49fb6ca3, opendivemap, fkW 0, verified=false, completezza 2/3, -16.3027, -151.8035)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 14.547,0 m); il piano indica 'Tupai' (f944bf6d, -16.4282, -151.842) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** French Polynesia / Leeward Islands · **Paesi:** PF
- **Conflitti attributi:** depth_max range 11 m (>10 m)

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 49fb6ca3 | Tupai | opendivemap | French Polynesia / PF | -16.3027, -151.8035 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | f944bf6d | Tupai | scubaspot | Leeward Islands / PF | -16.4282, -151.842 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Tupai”↔“Tupai” 14.546,9 m

### R184 · C-324 · Tunnel And Reef — diametro 14,41 km, dist 14.408,2 m – 14.408,2 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Tunnel And Reef' (63b1c83e, scubaspot, fkW 0, verified=false, completezza 2/3, 35.9975000000001, 14.370100000002)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 14.408,0 m); il piano indica 'Tunnel & Reef' (7536e7b4, 36.0224000000001, 14.212900000002) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Mellieħa / Munxar · **Paesi:** MT

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 63b1c83e | Tunnel And Reef | scubaspot | Mellieħa / MT | 35.9975000000001, 14.370100000002 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | 7536e7b4 | Tunnel & Reef | scubaspot | Munxar / MT | 36.0224000000001, 14.212900000002 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Tunnel & Reef”↔“Tunnel And Reef” 14.408,2 m

### R185 · C-250 · GB South Reef — diametro 14,13 km, dist 2188,5 m – 14.128,1 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 36 · righe 3
- **Keeper suggerito ★:** 'GB South Reef' (7aec2471, wikivoyage, fkW 0, verified=false, completezza 2/3, -34.234322, 18.615937)
- **Medoide ◆:** 'South Island Reef' (18cf2b10, -34.252955, 18.60827, somma distanze 16.254,0 m) — **≠ keeper: coordinata da scegliere a mano**
- **Regioni:** Cape Peninsula and False Bay · **Paesi:** ZA
- **Conflitti attributi:** depth_max range 35 m (>10 m)

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 7aec2471 | GB South Reef | wikivoyage | Cape Peninsula and False Bay / ZA | -34.234322, 18.615937 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | 18cf2b10 | South Island Reef | wikivoyage | Cape Peninsula and False Bay / ZA | -34.252955, 18.60827 | 0/0 | 0 | 12 | 0 | ◆ medoide |
| 3 | 789a926d | South reef | wikivoyage | Cape Peninsula and False Bay / ZA | -34.206283, 18.466067 | 0/0 | 0 | 12 | 0 |  |

Distanze: “GB South Reef”↔“South reef” 14.128,1 m · “GB South Reef”↔“South Island Reef” 2188,5 m · “South reef”↔“South Island Reef” 14.065,8 m

### R186 · C-249 · Delwin's Delight — diametro 14,07 km, dist 14.071,2 m – 14.071,2 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Delwin's Delight' (38949def, scuba_guide, fkW 0, verified=false, completezza 3/3, 19.35785, -81.115)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 14.071,0 m); il piano indica 'Delia's Delight' (f660cbbd, 19.3605, -81.2490999999989) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Cayman Islands · **Paesi:** KY
- **Conflitti attributi:** depth_max range 12 m (>10 m)

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 38949def | Delwin's Delight | scuba_guide | Cayman Islands / KY | 19.35785, -81.115 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | f660cbbd | Delia's Delight | scubaspot | Cayman Islands / KY | 19.3605, -81.2490999999989 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Delia's Delight”↔“Delwin's Delight” 14.071,2 m

### R187 · C-132 · Heartbreak Ridge — diametro 14,02 km, dist 14.023,3 m – 14.023,3 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Heartbreak Ridge' (9ee2c35e, opendivemap, fkW 0, verified=false, completezza 2/3, -17.3394, 178.3753)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 14.023,0 m); il piano indica 'Heartbreak Ridge' (f062def9, -17.3467, 178.507200000005) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Fiji / Western · **Paesi:** FJ

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 9ee2c35e | Heartbreak Ridge | opendivemap | Fiji / FJ | -17.3394, 178.3753 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | f062def9 | Heartbreak Ridge | scubaspot | Western / FJ | -17.3467, 178.507200000005 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Heartbreak Ridge”↔“Heartbreak Ridge” 14.023,3 m

### R188 · C-248 · Coningbeg Rock — diametro 13,93 km, dist 13.926,5 m – 13.926,5 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Coningbeg Rock' (a970c7ea, scubaspot, fkW 0, verified=false, completezza 2/3, 52.0982, -6.60899999999804)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 13.926,0 m); il piano indica 'Coninbeg Rock' (b72cdfa6, 52.1924, -6.74349999999804) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Wexford · **Paesi:** IE

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | a970c7ea | Coningbeg Rock | scubaspot | Wexford / IE | 52.0982, -6.60899999999804 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | b72cdfa6 | Coninbeg Rock | scubaspot | Wexford / IE | 52.1924, -6.74349999999804 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Coninbeg Rock”↔“Coningbeg Rock” 13.926,5 m

### R189 · C-130 · Pulau Pramuka — diametro 13,85 km, dist 13.849,6 m – 13.849,6 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Pulau Pramuka' (f30ea8ca, opendivemap, fkW 0, verified=false, completezza 2/3, -5.7418, 106.6136)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 13.850,0 m); il piano indica 'Pulau Pramuka' (f30ea8ca, -5.7418, 106.6136) = keeper
- **Regioni:** Indonesia / Banten · **Paesi:** ID
- **Conflitti attributi:** depth_max range 13 m (>10 m)

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | f30ea8ca | Pulau Pramuka | opendivemap | Indonesia / ID | -5.7418, 106.6136 | 0/0 | 0 | 12 | 0 | ★ keeper, ◆ medoide |
| 2 | ad507146 | Pulau Pramuka | scubaspot | Banten / ID | -5.62159999999996, 106.580800000003 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Pulau Pramuka”↔“Pulau Pramuka” 13.849,6 m

### R190 · C-243 · GB North Reef — diametro 13,71 km, dist 3435,4 m – 13.710,2 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 36 · righe 3
- **Keeper suggerito ★:** 'GB North Reef' (c5d96a81, wikivoyage, fkW 0, verified=false, completezza 2/3, -34.215083, 18.606483)
- **Medoide ◆:** 'GB North Reef' (c5d96a81, -34.215083, 18.606483, somma distanze 16.535,0 m) — coincide col keeper
- **Regioni:** Cape Peninsula and False Bay · **Paesi:** ZA
- **Conflitti attributi:** depth_max range 37 m (>10 m)

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | c5d96a81 | GB North Reef | wikivoyage | Cape Peninsula and False Bay / ZA | -34.215083, 18.606483 | 0/0 | 0 | 12 | 0 | ★ keeper, ◆ medoide |
| 2 | 066c36eb | North Island Reef | wikivoyage | Cape Peninsula and False Bay / ZA | -34.245963, 18.60531 | 0/0 | 0 | 12 | 0 |  |
| 3 | 63a46fbc | North reef | wikivoyage | Cape Peninsula and False Bay / ZA | -34.205333, 18.464517 | 0/0 | 0 | 12 | 0 |  |

Distanze: “GB North Reef”↔“North reef” 13.099,6 m · “GB North Reef”↔“North Island Reef” 3435,4 m · “North reef”↔“North Island Reef” 13.710,2 m

### R191 · C-70 · Australian Wreck — diametro 13,53 km, dist 7693,3 m – 13.529,0 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 36 · righe 3
- **Keeper suggerito ★:** 'Australian Wreck' (96317fa0, scubaspot, fkW 0, verified=false, completezza 2/3, 5.21060000000004, 115.030300000003)
- **Medoide ◆:** 'Australian Wreck' (c195e83b, 5.139167, 115.087333, somma distanze 17.841,0 m) — **≠ keeper: coordinata da scegliere a mano**
- **Regioni:** Labuan / Brunei and Muara · **Paesi:** MY

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 96317fa0 | Australian Wreck | scubaspot | Labuan / MY | 5.21060000000004, 115.030300000003 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | 0f3633d0 | Australian Wreck | scubaspot | Labuan / MY | 5.17460000000004, 115.147000000003 | 0/0 | 0 | 12 | 0 |  |
| 3 | c195e83b | Australian Wreck | scubaboard | Brunei and Muara / MY | 5.139167, 115.087333 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Australian Wreck”↔“Australian Wreck” 7693,3 m · “Australian Wreck”↔“Australian Wreck” 10.148,0 m · “Australian Wreck”↔“Australian Wreck” 13.529,0 m

### R192 · C-323 · Pierre du Jas — diametro 13,51 km, dist 13.505,0 m – 13.505,0 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Pierre du Jas' (7f06012d, scubaspot, fkW 0, verified=false, completezza 2/3, 43.0854000000002, 5.75890000000198)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 13.505,0 m); il piano indica 'Pierre du Jas' (7f06012d, 43.0854000000002, 5.75890000000198) = keeper
- **Regioni:** Var / Bouches-du-Rhône · **Paesi:** FR

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 7f06012d | Pierre du Jas | scubaspot | Var / FR | 43.0854000000002, 5.75890000000198 | 0/0 | 0 | 12 | 0 | ★ keeper, ◆ medoide |
| 2 | 05041397 | La Pierre de Jas | scubaboard | Bouches-du-Rhône / FR | 43.15635, 5.62385 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Pierre du Jas”↔“La Pierre de Jas” 13.505,0 m

### R193 · C-246 · Störitzsee — diametro 13,43 km, dist 13.426,1 m – 13.426,1 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 0 · righe 2
- **Keeper suggerito ★:** 'Störitzsee' (1e4a163d, scubaboard, fkW 0, verified=false, completezza 2/3, 52.383333, 13.846667)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 13.426,0 m); il piano indica 'Stienitzsee' (973dcb1d, 52.503333, 13.824717) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Brandenburg · **Paesi:** DE

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 1e4a163d | Störitzsee | scubaboard | Brandenburg / DE | 52.383333, 13.846667 | 0/0 | 0 | 0 | 0 | ★ keeper |
| 2 | 973dcb1d | Stienitzsee | scubaboard | Brandenburg / DE | 52.503333, 13.824717 | 0/0 | 0 | 0 | 0 | ◆ medoide |

Distanze: “Stienitzsee”↔“Störitzsee” 13.426,1 m

### R194 · C-245 · Hanimadhoo Housereef — diametro 13,42 km, dist 13.417,5 m – 13.417,5 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Hanimadhoo Housereef' (233f98be, dive_site, fkW 0, verified=false, completezza 2/3, 6.764852074457, 73.1634521484375)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 13.418,0 m); il piano indica 'Hirimandhoo Housereef' (f1228fcc, 6.72910000000005, 73.0474000000024) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Haa Dhaalu · **Paesi:** MV

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 233f98be | Hanimadhoo Housereef | dive_site | Haa Dhaalu / MV | 6.764852074457, 73.1634521484375 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | f1228fcc | Hirimandhoo Housereef | scubaspot | Haa Dhaalu / MV | 6.72910000000005, 73.0474000000024 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Hirimandhoo Housereef”↔“Hanimadhoo Housereef” 13.417,5 m

### R195 · C-129 · Key Hole — diametro 13,41 km, dist 13.405,6 m – 13.405,6 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Key Hole' (fe94f67c, scubaspot, fkW 0, verified=false, completezza 2/3, 16.2753, -86.5824999999993)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 13.406,0 m); il piano indica 'Key Hole' (fe94f67c, 16.2753, -86.5824999999993) = keeper
- **Regioni:** Islas de la Bahía / Honduras · **Paesi:** HN

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | fe94f67c | Key Hole | scubaspot | Islas de la Bahía / HN | 16.2753, -86.5824999999993 | 0/0 | 0 | 12 | 0 | ★ keeper, ◆ medoide |
| 2 | 6d8419a4 | Key Hole | wikivoyage | Honduras / HN | 16.36845, -86.50275 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Key Hole”↔“Key Hole” 13.405,6 m

### R196 · C-242 · Snapper Reef — diametro 13,09 km, dist 13.094,9 m – 13.094,9 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Snapper Reef' (3e6cc000, scubaspot, fkW 0, verified=false, completezza 2/3, 12.1913, -83.0494999999992)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 13.095,0 m); il piano indica 'Snapper Rock' (4aa92ad7, 12.2798, -82.9699999999992) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Atlántico Sur · **Paesi:** NI

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 3e6cc000 | Snapper Reef | scubaspot | Atlántico Sur / NI | 12.1913, -83.0494999999992 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | 4aa92ad7 | Snapper Rock | scubaspot | Atlántico Sur / NI | 12.2798, -82.9699999999992 | 0/0 | 0 | 12 | 0 | ◆ medoide, tonda 2dp |

Distanze: “Snapper Rock”↔“Snapper Reef” 13.094,9 m

### R197 · C-241 · Felivaru Out — diametro 12,94 km, dist 12.940,1 m – 12.940,1 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Felivaru Out' (8098d684, dive_site, fkW 0, verified=false, completezza 2/3, 5.48374276456058, 73.3909034729004)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 12.940,0 m); il piano indica 'Felivaru Out' (8098d684, 5.48374276456058, 73.3909034729004) = keeper
- **Regioni:** Lhaviyani · **Paesi:** MV

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 8098d684 | Felivaru Out | dive_site | Lhaviyani / MV | 5.48374276456058, 73.3909034729004 | 0/0 | 0 | 12 | 0 | ★ keeper, ◆ medoide |
| 2 | 6bbeea50 | Fushivaru Out | scubaspot | Lhaviyani / MV | 5.48540000000005, 73.5078000000027 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Felivaru Out”↔“Fushivaru Out” 12.940,1 m

### R198 · C-5 · Mary’s Place — diametro 12,78 km, dist 2140,1 m – 12.777,9 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 36 · righe 3
- **Keeper suggerito ★:** 'Mary’s Place' (1d75e183, opendivemap, fkW 0, verified=false, completezza 2/3, 16.3377, -86.4486)
- **Medoide ◆:** 'Mary's Place' (d41ca549, 16.33794826, -86.46865438, somma distanze 13.075,0 m) — **≠ keeper: coordinata da scegliere a mano**
- **Regioni:** Honduras / Islas de la Bahía · **Paesi:** HN

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 1d75e183 | Mary’s Place | opendivemap | Honduras / HN | 16.3377, -86.4486 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | d41ca549 | Mary's Place | divemap | Islas de la Bahía / HN | 16.33794826, -86.46865438 | 0/0 | 0 | 12 | 0 | ◆ medoide |
| 3 | ab878ad3 | Mary's Place | scubaboard | Islas de la Bahía / HN | 16.285, -86.555 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Mary's Place”↔“Mary’s Place” 2140,1 m · “Mary's Place”↔“Mary's Place” 10.935,0 m · “Mary’s Place”↔“Mary's Place” 12.777,9 m

### R199 · C-128 · Mercurius — diametro 12,74 km, dist 12.740,8 m – 12.740,8 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Mercurius' (3aeb9880, opendivemap, fkW 0, verified=false, completezza 2/3, -8.0628, -34.6191)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 12.741,0 m); il piano indica 'Mercurius' (a8a42da7, -8.07875, -34.7337) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Brazil / Pernambuco · **Paesi:** BR

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 3aeb9880 | Mercurius | opendivemap | Brazil / BR | -8.0628, -34.6191 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | a8a42da7 | Mercurius | scubaboard | Pernambuco / BR | -8.07875, -34.7337 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Mercurius”↔“Mercurius” 12.740,8 m

### R200 · C-321 · Anne Mildred Brövig Wreck — diametro 12,71 km, dist 12.711,8 m – 12.711,8 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Anne Mildred Brövig Wreck' (20225fb0, scubaboard, fkW 0, verified=true, completezza 2/3, 54.3685, 6.837167)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 12.712,0 m); il piano indica 'Anne Mildred Brovig' (c1439faa, 54.4828000000002, 6.83350000000199) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Schleswig-Holstein · **Paesi:** DE

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 20225fb0 | Anne Mildred Brövig Wreck | scubaboard | Schleswig-Holstein / DE | 54.3685, 6.837167 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | c1439faa | Anne Mildred Brovig | scubaspot | Schleswig-Holstein / DE | 54.4828000000002, 6.83350000000199 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Anne Mildred Brovig”↔“Anne Mildred Brövig Wreck” 12.711,8 m

### R201 · C-127 · Saveiros — diametro 12,68 km, dist 12.675,3 m – 12.675,3 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Saveiros' (12c4f543, opendivemap, fkW 0, verified=false, completezza 2/3, -8.0983, -34.6091)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 12.675,0 m); il piano indica 'Saveiros' (d7046023, -8.07545, -34.7219) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Brazil / Pernambuco · **Paesi:** BR

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 12c4f543 | Saveiros | opendivemap | Brazil / BR | -8.0983, -34.6091 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | d7046023 | Saveiros | scubaboard | Pernambuco / BR | -8.07545, -34.7219 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Saveiros”↔“Saveiros” 12.675,3 m

### R202 · C-239 · Hens & Chickens — diametro 12,43 km, dist 12.428,8 m – 12.428,8 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Hens & Chickens' (5ac5765c, opendiving, fkW 0, verified=false, completezza 3/3, 24.933983, -80.548897)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 12.429,0 m); il piano indica 'Hen & Chickens' (ac3c57b8, 24.9772, -80.4351999999989) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Florida · **Paesi:** US
- **Conflitti attributi:** depth_max range 23 m (>10 m)

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 5ac5765c | Hens & Chickens | opendiving | Florida / US | 24.933983, -80.548897 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | ac3c57b8 | Hen & Chickens | scubaspot | Florida / US | 24.9772, -80.4351999999989 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Hen & Chickens”↔“Hens & Chickens” 12.428,8 m

### R203 · C-125 · Coral Garden — diametro 12,28 km, dist 12.282,7 m – 12.282,7 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Coral Garden' (37ef9691, scubaspot, fkW 0, verified=false, completezza 2/3, -19.9847999999999, 57.5834000000023)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 12.283,0 m); il piano indica 'Coral Garden' (3e3a03a3, -20.0700999999999, 57.5087000000023) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Rivière du Rempart / Pamplemousses · **Paesi:** MU

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 37ef9691 | Coral Garden | scubaspot | Rivière du Rempart / MU | -19.9847999999999, 57.5834000000023 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | 3e3a03a3 | Coral Garden | scubaspot | Pamplemousses / MU | -20.0700999999999, 57.5087000000023 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Coral Garden”↔“Coral Garden” 12.282,7 m

### R204 · C-238 · Helganes — diametro 12,26 km, dist 12.257,8 m – 12.257,8 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Helganes' (267c894e, scubaboard, fkW 0, verified=false, completezza 2/3, 59.283333, 5.183333)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 12.258,0 m); il piano indica 'Heimnes' (8d4db9ee, 59.376667, 5.298333) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Rogaland · **Paesi:** NO

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 267c894e | Helganes | scubaboard | Rogaland / NO | 59.283333, 5.183333 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | 8d4db9ee | Heimnes | scubaboard | Rogaland / NO | 59.376667, 5.298333 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Heimnes”↔“Helganes” 12.257,8 m

### R205 · C-123 · Mellow Yellow — diametro 12,10 km, dist 12.104,7 m – 12.104,7 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Mellow Yellow' (b8b9a903, opendivemap, fkW 0, verified=false, completezza 2/3, -17.2765, 178.4709)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 12.105,0 m); il piano indica 'Mellow Yellow' (b8b9a903, -17.2765, 178.4709) = keeper
- **Regioni:** Fiji / Western · **Paesi:** FJ

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | b8b9a903 | Mellow Yellow | opendivemap | Fiji / FJ | -17.2765, 178.4709 | 0/0 | 0 | 12 | 0 | ★ keeper, ◆ medoide |
| 2 | 575fcfdd | Mellow Yellow | scubaspot | Western / FJ | -17.3125, 178.578500000005 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Mellow Yellow”↔“Mellow Yellow” 12.104,7 m

### R206 · C-122 · Cerebros — diametro 12,08 km, dist 12.077,7 m – 12.077,7 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Cerebros' (effcfa65, opendivemap, fkW 0, verified=false, completezza 2/3, 20.6519, -87.0321)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 12.078,0 m); il piano indica 'Cerebros' (effcfa65, 20.6519, -87.0321) = keeper
- **Regioni:** Mexico / Quintana Roo · **Paesi:** MX
- **Conflitti attributi:** depth_max range 16 m (>10 m)

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | effcfa65 | Cerebros | opendivemap | Mexico / MX | 20.6519, -87.0321 | 0/0 | 0 | 12 | 0 | ★ keeper, ◆ medoide |
| 2 | 656867f6 | Cerebros | scubaspot | Quintana Roo / MX | 20.715, -86.9375999999994 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Cerebros”↔“Cerebros” 12.077,7 m

### R207 · C-319 · Grand Banc Extérieur — diametro 12,07 km, dist 12.068,1 m – 12.068,1 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Grand Banc Extérieur' (be51d327, opendivemap, fkW 0, verified=false, completezza 2/3, -13.361, 47.9105)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 12.068,0 m); il piano indica 'Grand Banc Extérieur' (be51d327, -13.361, 47.9105) = keeper
- **Regioni:** Madagascar / Diana · **Paesi:** MG

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | be51d327 | Grand Banc Extérieur | opendivemap | Madagascar / MG | -13.361, 47.9105 | 0/0 | 0 | 12 | 0 | ★ keeper, ◆ medoide |
| 2 | 4a8732ee | Grand Banc | scubaboard | Diana / MG | -13.317954, 48.012892 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Grand Banc Extérieur”↔“Grand Banc” 12.068,1 m

### R208 · C-236 · Turtle Bay — diametro 11,93 km, dist 11.926,9 m – 11.926,9 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Turtle Bay' (e4e27556, scubaspot, fkW 0, verified=false, completezza 2/3, 27.8641000000001, 34.323200000002)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 11.927,0 m); il piano indica 'Turtle Bay' (e4e27556, 27.8641000000001, 34.323200000002) = keeper
- **Regioni:** Janub Sina' · **Paesi:** EG

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | e4e27556 | Turtle Bay | scubaspot | Janub Sina' / EG | 27.8641000000001, 34.323200000002 | 0/0 | 0 | 12 | 0 | ★ keeper, ◆ medoide |
| 2 | 13dc2b7e | Turtle beach | scubaboard | Janub Sina' / EG | 27.785783, 34.240329 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Turtle Bay”↔“Turtle beach” 11.926,9 m

### R209 · C-235 · Hands Deep — diametro 11,84 km, dist 11.838,7 m – 11.838,7 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Hands Deep' (11c99488, scubaspot, fkW 0, verified=false, completezza 2/3, 50.2125000000001, -4.15149999999804)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 11.839,0 m); il piano indica 'Hand Deeps' (517a8113, 50.3127000000001, -4.20779999999804) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Devon / Cornwall · **Paesi:** GB

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 11c99488 | Hands Deep | scubaspot | Devon / GB | 50.2125000000001, -4.15149999999804 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | 517a8113 | Hand Deeps | scubaspot | Cornwall / GB | 50.3127000000001, -4.20779999999804 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Hand Deeps”↔“Hands Deep” 11.838,7 m

### R210 · C-233 · Riana’s Arch — diametro 11,71 km, dist 11.708,3 m – 11.708,3 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Riana’s Arch' (ecd262e9, opendivemap, fkW 0, verified=false, completezza 2/3, -26.8025, 33.028)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 11.708,0 m); il piano indica 'Riana’s Arch' (ecd262e9, -26.8025, 33.028) = keeper
- **Regioni:** Mozambique / Maputo · **Paesi:** MZ

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | ecd262e9 | Riana’s Arch | opendivemap | Mozambique / MZ | -26.8025, 33.028 | 0/0 | 0 | 12 | 0 | ★ keeper, ◆ medoide |
| 2 | affb237e | Rianna's Arch | scubaspot | Maputo / MZ | -26.7581999999999, 32.921000000002 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Riana’s Arch”↔“Rianna's Arch” 11.708,3 m

### R211 · C-120 · Neygey Thila — diametro 11,60 km, dist 11.599,2 m – 11.599,2 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Neygey Thila' (e31b5ce8, scubaspot, fkW 0, verified=false, completezza 2/3, 4.29640000000004, 73.3692000000025)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 11.599,0 m); il piano indica 'Neygey Thila' (e31b5ce8, 4.29640000000004, 73.3692000000025) = keeper
- **Regioni:** Malé / Kaafu · **Paesi:** MV

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | e31b5ce8 | Neygey Thila | scubaspot | Malé / MV | 4.29640000000004, 73.3692000000025 | 0/0 | 0 | 12 | 0 | ★ keeper, ◆ medoide |
| 2 | 848040e5 | Neygey Thila | scubaboard | Kaafu / MV | 4.395877, 73.400688 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Neygey Thila”↔“Neygey Thila” 11.599,2 m

### R212 · C-119 · Than'buru Canyon — diametro 11,53 km, dist 11.532,9 m – 11.532,9 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Than'buru Canyon' (69997747, scubaspot, fkW 0, verified=false, completezza 2/3, 5.71810000000005, 73.2288000000024)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 11.533,0 m); il piano indica 'Than'Buru Canyon' (a496fd45, 5.80900000000005, 73.1786000000025) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Noonu / Raa · **Paesi:** MV

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 69997747 | Than'buru Canyon | scubaspot | Noonu / MV | 5.71810000000005, 73.2288000000024 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | a496fd45 | Than'Buru Canyon | scubaspot | Raa / MV | 5.80900000000005, 73.1786000000025 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Than'Buru Canyon”↔“Than'buru Canyon” 11.532,9 m

### R213 · C-232 · Vodecee — diametro 11,45 km, dist 11.453,8 m – 11.453,8 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 0 · righe 2
- **Keeper suggerito ★:** 'Vodecee' (44fa9240, scubaspot, fkW 0, verified=false, completezza 2/3, 50.1943000000002, 4.57340000000198)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 11.454,0 m); il piano indica 'Vodelee' (9434b6d5, 50.1652000000002, 4.72770000000198) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Namur · **Paesi:** BE

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 44fa9240 | Vodecee | scubaspot | Namur / BE | 50.1943000000002, 4.57340000000198 | 0/0 | 0 | 0 | 0 | ★ keeper |
| 2 | 9434b6d5 | Vodelee | scubaspot | Namur / BE | 50.1652000000002, 4.72770000000198 | 0/0 | 0 | 0 | 0 | ◆ medoide |

Distanze: “Vodelee”↔“Vodecee” 11.453,8 m

### R214 · C-318 · Isla de Espiritu Santo — diametro 11,44 km, dist 11.437,3 m – 11.437,3 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Isla de Espiritu Santo' (fa4c5371, scubaspot, fkW 0, verified=false, completezza 2/3, 24.4318, -110.357999999999)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 11.437,0 m); il piano indica 'Isla de Espiritu Santo' (fa4c5371, 24.4318, -110.357999999999) = keeper
- **Regioni:** Baja California Sur · **Paesi:** MX

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | fa4c5371 | Isla de Espiritu Santo | scubaspot | Baja California Sur / MX | 24.4318, -110.357999999999 | 0/0 | 0 | 12 | 0 | ★ keeper, ◆ medoide |
| 2 | ee4cbf75 | Isla Espiritu Santo - The Wall | scubaboard | Baja California Sur / MX | 24.528, -110.398 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Isla de Espiritu Santo”↔“Isla Espiritu Santo - The Wall” 11.437,3 m

### R215 · C-317 · Shark Alley — diametro 11,37 km, dist 11.371,4 m – 11.371,4 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Shark Alley' (5cc58d3e, scubaboard, fkW 0, verified=false, completezza 2/3, -34.687499, 19.414344)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 11.371,0 m); il piano indica 'Shark Alley Gansbaai' (d5e1fd68, -34.6, 19.35) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Western Cape · **Paesi:** ZA

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 5cc58d3e | Shark Alley | scubaboard | Western Cape / ZA | -34.687499, 19.414344 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | d5e1fd68 | Shark Alley Gansbaai | scubaboard | Western Cape / ZA | -34.6, 19.35 | 0/0 | 0 | 12 | 0 | ◆ medoide, tonda 2dp |

Distanze: “Shark Alley Gansbaai”↔“Shark Alley” 11.371,4 m

### R216 · C-118 · St. George (Wreck) — diametro 11,36 km, dist 11.358,2 m – 11.358,2 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'St. George (Wreck)' (4a89bcd5, opendivemap, fkW 0, verified=false, completezza 2/3, 18.3182, -68.8723)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 11.358,0 m); il piano indica 'St. George (Wreck)' (4a89bcd5, 18.3182, -68.8723) = keeper
- **Regioni:** Dominican Republic / La Romana · **Paesi:** DO

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 4a89bcd5 | St. George (Wreck) | opendivemap | Dominican Republic / DO | 18.3182, -68.8723 | 0/0 | 0 | 12 | 0 | ★ keeper, ◆ medoide |
| 2 | 104fd984 | St George Wreck | scubaspot | La Romana / DO | 18.3636, -68.9686999999985 | 0/0 | 0 | 12 | 0 |  |

Distanze: “St. George (Wreck)”↔“St George Wreck” 11.358,2 m

### R217 · C-117 · Fantasea — diametro 11,20 km, dist 11.200,0 m – 11.200,0 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Fantasea' (e4f12182, dive_map_vision, fkW 0, verified=false, completezza 3/3, -18.3653702271763, 178.091934657397)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 11.200,0 m); il piano indica 'Fantasea' (e4f12182, -18.3653702271763, 178.091934657397) = keeper
- **Regioni:** Beqa Lagoon / Central · **Paesi:** FJ

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | e4f12182 | Fantasea | dive_map_vision | Beqa Lagoon / FJ | -18.3653702271763, 178.091934657397 | 0/0 | 0 | 12 | 0 | ★ keeper, ◆ medoide |
| 2 | 0f5aeee2 | Fantasea | scubaspot | Central / FJ | -18.348, 177.987400000005 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Fantasea”↔“Fantasea” 11.200,0 m

### R218 · C-116 · Hot Spring — diametro 11,03 km, dist 11.031,6 m – 11.031,6 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Hot Spring' (9c991792, scubaspot, fkW 0, verified=false, completezza 2/3, 13.6252, 120.963200000003)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 11.032,0 m); il piano indica 'Hot Spring' (9c991792, 13.6252, 120.963200000003) = keeper
- **Regioni:** Batangas / Mindoro Oriental · **Paesi:** PH

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 9c991792 | Hot Spring | scubaspot | Batangas / PH | 13.6252, 120.963200000003 | 0/0 | 0 | 12 | 0 | ★ keeper, ◆ medoide |
| 2 | 52cfa62d | Hot Spring | scubaboard | Mindoro Oriental / PH | 13.526521, 120.973738 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Hot Spring”↔“Hot Spring” 11.031,6 m

### R219 · C-18 · Brissare Rocks — diametro 11,02 km, dist 4126,5 m – 11.023,8 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 36 · righe 3
- **Keeper suggerito ★:** 'Brissare Rocks' (d46fa998, scuba_guide, fkW 0, verified=false, completezza 3/3, -4.52, 55.47)
- **Medoide ◆:** 'Brissare Rocks' (d46fa998, -4.52, 55.47, somma distanze 14.360,0 m) — coincide col keeper
- **Regioni:** Glacis / Beau Vallon · **Paesi:** SC

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | d46fa998 | Brissare Rocks | scuba_guide | Glacis / SC | -4.52, 55.47 | 0/0 | 0 | 12 | 0 | ★ keeper, ◆ medoide, tonda 2dp |
| 2 | 449617e0 | Brissare Rocks | scubaspot | Glacis / SC | -4.54819999999994, 55.4942000000022 | 0/0 | 0 | 12 | 0 |  |
| 3 | 8e518cfa | Brissare Rocks | scubaboard | Beau Vallon / SC | -4.58, 55.4 | 0/0 | 0 | 12 | 0 | tonda 2dp |

Distanze: “Brissare Rocks”↔“Brissare Rocks” 4126,5 m · “Brissare Rocks”↔“Brissare Rocks” 10.233,1 m · “Brissare Rocks”↔“Brissare Rocks” 11.023,8 m

### R220 · C-115 · Grand Caille — diametro 10,93 km, dist 10.928,6 m – 10.928,6 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Grand Caille' (550c1b3d, scubaspot, fkW 0, verified=false, completezza 2/3, 13.8561, -61.074899999998)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 10.929,0 m); il piano indica 'Grand Caille' (550c1b3d, 13.8561, -61.074899999998) = keeper
- **Regioni:** Soufrière / Anse-la-Raye · **Paesi:** LC

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 550c1b3d | Grand Caille | scubaspot | Soufrière / LC | 13.8561, -61.074899999998 | 0/0 | 0 | 12 | 0 | ★ keeper, ◆ medoide |
| 2 | 165ea8dc | Grand Caille | scubaboard | Anse-la-Raye / LC | 13.95, -61.045 | 0/0 | 0 | 12 | 0 | tonda 2dp |

Distanze: “Grand Caille”↔“Grand Caille” 10.928,6 m

### R221 · C-230 · Half Tide Rock — diametro 10,86 km, dist 10.862,4 m – 10.862,4 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Half Tide Rock' (265b83a1, scubaboard, fkW 0, verified=false, completezza 2/3, 42.72392, -70.801188)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 10.862,0 m); il piano indica 'Half Tide Rocks' (80c2f435, 42.812089, -70.858484) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Massachusetts · **Paesi:** US

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 265b83a1 | Half Tide Rock | scubaboard | Massachusetts / US | 42.72392, -70.801188 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | 80c2f435 | Half Tide Rocks | scubaboard | Massachusetts / US | 42.812089, -70.858484 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Half Tide Rocks”↔“Half Tide Rock” 10.862,4 m

### R222 · C-228 · Vathi — diametro 10,73 km, dist 10.733,7 m – 10.733,7 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Vathi' (a61a9cd8, scubaspot, fkW 0, verified=false, completezza 2/3, 37.7328, 24.153600000002)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 10.734,0 m); il piano indica 'Vgethi' (fa522776, 37.8058000000001, 24.073700000002) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Attiki · **Paesi:** GR

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | a61a9cd8 | Vathi | scubaspot | Attiki / GR | 37.7328, 24.153600000002 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | fa522776 | Vgethi | scubaspot | Attiki / GR | 37.8058000000001, 24.073700000002 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Vgethi”↔“Vathi” 10.733,7 m

### R223 · C-67 · Punta Cana — diametro 10,69 km, dist 6309,5 m – 10.691,2 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 36 · righe 3
- **Keeper suggerito ★:** 'Punta Cana' (30df693a, opendivemap, fkW 0, verified=false, completezza 2/3, 18.6113, -68.3382)
- **Medoide ◆:** 'Punta Cana Reef' (cfeb0546, 18.5594, -68.3139999999985, somma distanze 13.661,0 m) — **≠ keeper: coordinata da scegliere a mano**
- **Regioni:** Dominican Republic / La Altagracia · **Paesi:** DO
- **Conflitti attributi:** depth_max range 16 m (>10 m)

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 30df693a | Punta Cana | opendivemap | Dominican Republic / DO | 18.6113, -68.3382 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | cfeb0546 | Punta Cana Reef | scubaspot | La Altagracia / DO | 18.5594, -68.3139999999985 | 0/0 | 0 | 12 | 0 | ◆ medoide |
| 3 | c5a5eca3 | Punta Cana Reef | scubaboard | La Altagracia / DO | 18.52, -68.37 | 0/0 | 0 | 12 | 0 | tonda 2dp |

Distanze: “Punta Cana Reef”↔“Punta Cana Reef” 7351,8 m · “Punta Cana Reef”↔“Punta Cana” 6309,5 m · “Punta Cana Reef”↔“Punta Cana” 10.691,2 m

### R224 · C-113 · Lido — diametro 10,63 km, dist 10.634,2 m – 10.634,2 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Lido' (b0c4767b, scubaboard, fkW 0, verified=false, completezza 2/3, 47.095883, 8.516417)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 10.634,0 m); il piano indica 'Lido' (b0c4767b, 47.095883, 8.516417) = keeper
- **Regioni:** Zug / Lucerne · **Paesi:** CH

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | b0c4767b | Lido | scubaboard | Zug / CH | 47.095883, 8.516417 | 0/0 | 0 | 12 | 0 | ★ keeper, ◆ medoide |
| 2 | 17913d6c | Lido | opendiving | Lucerne / CH | 47.00262, 8.485346 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Lido”↔“Lido” 10.634,2 m

### R225 · C-316 · Shark Arena — diametro 10,63 km, dist 10.629,7 m – 10.629,7 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Shark Arena' (f3ca77e9, dive_site, fkW 0, verified=false, completezza 2/3, 24.9470751247751, -77.5149929523468)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 10.630,0 m); il piano indica 'Shark Arena' (f3ca77e9, 24.9470751247751, -77.5149929523468) = keeper
- **Regioni:** New Providence · **Paesi:** BS

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | f3ca77e9 | Shark Arena | dive_site | New Providence / BS | 24.9470751247751, -77.5149929523468 | 0/0 | 0 | 12 | 0 | ★ keeper, ◆ medoide |
| 2 | ae338e21 | Shark Arena Nassau | scubaboard | New Providence / BS | 25.0417, -77.5 | 0/0 | 0 | 12 | 0 | tonda 2dp |

Distanze: “Shark Arena”↔“Shark Arena Nassau” 10.629,7 m

### R226 · C-8 · Minuano — diametro 10,62 km, dist 2551,7 m – 10.617,7 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`); paesi diversi (`multiple_countries`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 36 · righe 3
- **Keeper suggerito ★:** 'Minuano' (9117cccd, opendivemap, fkW 0, verified=false, completezza 2/3, -8.2524, -34.7005)
- **Medoide ◆:** 'Minuano' (f623a0c8, -8.18359999999998, -34.765899999998, somma distanze 13.055,0 m) — **≠ keeper: coordinata da scegliere a mano**
- **Regioni:** United States / Pernambuco · **Paesi:** US, BR

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 9117cccd | Minuano | opendivemap | United States / US | -8.2524, -34.7005 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | f623a0c8 | Minuano | scubaspot | Pernambuco / BR | -8.18359999999998, -34.765899999998 | 0/0 | 0 | 12 | 0 | ◆ medoide |
| 3 | 3eec593a | Minuano | scubaboard | Pernambuco / BR | -8.169203, -34.747847 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Minuano”↔“Minuano” 2551,7 m · “Minuano”↔“Minuano” 10.503,8 m · “Minuano”↔“Minuano” 10.617,7 m

### R227 · C-226 · Jellyfish Lakes — diametro 10,45 km, dist 10.450,3 m – 10.450,3 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Jellyfish Lakes' (a6cbefb8, scubaboard, fkW 0, verified=false, completezza 2/3, 2.203846, 118.598785)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 10.450,0 m); il piano indica 'Jellyfish Lake' (bc32f55f, 2.153328, 118.519478) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Kalimantan Timur · **Paesi:** ID

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | a6cbefb8 | Jellyfish Lakes | scubaboard | Kalimantan Timur / ID | 2.203846, 118.598785 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | bc32f55f | Jellyfish Lake | scubaboard | Kalimantan Timur / ID | 2.153328, 118.519478 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Jellyfish Lake”↔“Jellyfish Lakes” 10.450,3 m

### R228 · C-315 · Coral Reef Inside — diametro 10,44 km, dist 10.437,2 m – 10.437,2 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Coral Reef Inside' (3317392b, scubaspot, fkW 0, verified=false, completezza 2/3, 34.0009, -119.5519)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 10.437,0 m); il piano indica 'Coral Reef' (41c96c47, 34.008736, -119.439068) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** California · **Paesi:** US

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 3317392b | Coral Reef Inside | scubaspot | California / US | 34.0009, -119.5519 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | 41c96c47 | Coral Reef | scubaboard | California / US | 34.008736, -119.439068 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Coral Reef”↔“Coral Reef Inside” 10.437,2 m

### R229 · C-111 · Ali Thila — diametro 10,44 km, dist 10.435,8 m – 10.435,8 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); altri siti omonimi entro 25 km fuori cluster (`other_same_norm_sites_within25km`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Ali Thila' (20413ccf, dive_site, fkW 0, verified=false, completezza 2/3, 3.62752559076336, 72.9212379455567)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 10.436,0 m); il piano indica 'Ali Thila' (cb7b665b, 3.53523558, 72.93832145) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Alifu Dhaalu · **Paesi:** MV

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 20413ccf | Ali Thila | dive_site | Alifu Dhaalu / MV | 3.62752559076336, 72.9212379455567 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | cb7b665b | Ali Thila | divemap | Alifu Dhaalu / MV | 3.53523558, 72.93832145 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Ali Thila”↔“Ali Thila” 10.435,8 m

### R230 · C-314 · SAS Transvaal — diametro 10,30 km, dist 10.302,3 m – 10.302,3 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'SAS Transvaal' (91dcc950, wikivoyage, fkW 0, verified=true, completezza 2/3, -34.26675, 18.47935)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 10.302,0 m); il piano indica 'SAS Transvaal Wreck' (b3e51ecb, -34.18, 18.44) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Cape Peninsula and False Bay / Western Cape · **Paesi:** ZA

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 91dcc950 | SAS Transvaal | wikivoyage | Cape Peninsula and False Bay / ZA | -34.26675, 18.47935 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | b3e51ecb | SAS Transvaal Wreck | scubaboard | Western Cape / ZA | -34.18, 18.44 | 0/0 | 0 | 12 | 0 | ◆ medoide, tonda 2dp |

Distanze: “SAS Transvaal Wreck”↔“SAS Transvaal” 10.302,3 m

### R231 · C-313 · King Mitch Wreck — diametro 10,29 km, dist 10.294,4 m – 10.294,4 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'King Mitch Wreck' (bad12c7f, opendivemap, fkW 0, verified=false, completezza 2/3, 11.901, -61.7439)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 10.294,0 m); il piano indica 'King Mitch' (ed254ef3, 11.9809, -61.7916999999982) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Grenada / Saint George · **Paesi:** GD

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | bad12c7f | King Mitch Wreck | opendivemap | Grenada / GD | 11.901, -61.7439 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | ed254ef3 | King Mitch | scubaspot | Saint George / GD | 11.9809, -61.7916999999982 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “King Mitch”↔“King Mitch Wreck” 10.294,4 m

### R232 · C-225 · Pedra do Ouro — diametro 10,07 km, dist 10.073,6 m – 10.073,6 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Pedra do Ouro' (2ff2671e, scubaspot, fkW 0, verified=false, completezza 2/3, 36.9997, -8.27059999999804)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 10.074,0 m); il piano indica 'Pedra da Oura' (61c0e169, 37.0828, -8.22539999999804) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Faro · **Paesi:** PT

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 2ff2671e | Pedra do Ouro | scubaspot | Faro / PT | 36.9997, -8.27059999999804 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | 61c0e169 | Pedra da Oura | scubaspot | Faro / PT | 37.0828, -8.22539999999804 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Pedra da Oura”↔“Pedra do Ouro” 10.073,6 m

### R233 · C-108 · Batelao de Cima — diametro 10,02 km, dist 10.018,1 m – 10.018,1 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Batelao de Cima' (9a3a8321, opendivemap, fkW 0, verified=false, completezza 2/3, -8.1283, -34.6294)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 10.018,0 m); il piano indica 'Batelao de Cima' (9a3a8321, -8.1283, -34.6294) = keeper
- **Regioni:** Brazil / Pernambuco · **Paesi:** BR
- **Conflitti attributi:** depth_max range 18 m (>10 m)

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 9a3a8321 | Batelao de Cima | opendivemap | Brazil / BR | -8.1283, -34.6294 | 0/0 | 0 | 12 | 0 | ★ keeper, ◆ medoide |
| 2 | 134c0b48 | Batelao De Cima | scubaspot | Pernambuco / BR | -8.09999999999998, -34.715799999998 | 0/0 | 0 | 12 | 0 | tonda 2dp |

Distanze: “Batelao de Cima”↔“Batelao De Cima” 10.018,1 m

### R234 · C-106 · Japanese Gardens — diametro 9,97 km, dist 623,0 m – 9968,0 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`); regioni diverse (stringhe) (`multiple_regions`); paesi diversi (`multiple_countries`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 36 · righe 3
- **Keeper suggerito ★:** 'Japanese Gardens' (3043489b, scuba_guide, fkW 0, verified=false, completezza 3/3, 29.5055, 34.921)
- **Medoide ◆:** 'The Japanese Gardens' (afd03e1e, 29.4999000000001, 34.9212000000021, somma distanze 10.045,0 m) — **≠ keeper: coordinata da scegliere a mano**
- **Regioni:** HaDarom / Aqaba · **Paesi:** IL, JO

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 3043489b | Japanese Gardens | scuba_guide | HaDarom / IL | 29.5055, 34.921 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | afd03e1e | The Japanese Gardens | scubaspot | HaDarom / IL | 29.4999000000001, 34.9212000000021 | 0/0 | 0 | 12 | 0 | ◆ medoide |
| 3 | 46686ab6 | Japanese Gardens | scuba_guide | Aqaba / JO | 29.427556, 34.971861 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Japanese Gardens”↔“Japanese Gardens” 9968,0 m · “Japanese Gardens”↔“The Japanese Gardens” 9421,6 m · “Japanese Gardens”↔“The Japanese Gardens” 623,0 m

### R235 · C-310 · Anchor Reef — diametro 9,94 km, dist 9937,6 m – 9937,6 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Anchor Reef' (123b953c, scubaspot, fkW 0, verified=true, completezza 2/3, 36.0807000000001, 14.242000000002)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 9938,0 m); il piano indica 'Anchor reef Comino' (ec9a020b, 36.0149, 14.3168) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Żebbuġ / Qala · **Paesi:** MT

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 123b953c | Anchor Reef | scubaspot | Żebbuġ / MT | 36.0807000000001, 14.242000000002 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | ec9a020b | Anchor reef Comino | scubaboard | Qala / MT | 36.0149, 14.3168 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Anchor reef Comino”↔“Anchor Reef” 9937,6 m

### R236 · C-99 · Long Caye Wall — diametro 9,91 km, dist 754,3 m – 9913,0 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 36 · righe 3
- **Keeper suggerito ★:** 'Long Caye Wall' (ee7500d0, opendivemap, fkW 0, verified=false, completezza 2/3, 17.137, -87.6294)
- **Medoide ◆:** 'Long Caye Wall' (7532e383, 17.2183, -87.6102999999995, somma distanze 10.019,0 m) — **≠ keeper: coordinata da scegliere a mano**
- **Regioni:** Belize · **Paesi:** BZ
- **Conflitti attributi:** depth_max range 11 m (>10 m)

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | ee7500d0 | Long Caye Wall | opendivemap | Belize / BZ | 17.137, -87.6294 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | 7532e383 | Long Caye Wall | scubaspot | Belize / BZ | 17.2183, -87.6102999999995 | 0/0 | 0 | 12 | 0 | ◆ medoide |
| 3 | f308241c | Long Cay Wall | scubaboard | Belize / BZ | 17.223128, -87.605311 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Long Caye Wall”↔“Long Caye Wall” 9265,1 m · “Long Caye Wall”↔“Long Cay Wall” 9913,0 m · “Long Caye Wall”↔“Long Cay Wall” 754,3 m

### R237 · C-223 · Kamadhoo Thila — diametro 9,88 km, dist 9881,0 m – 9881,0 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Kamadhoo Thila' (c74baf85, scubaspot, fkW 0, verified=false, completezza 2/3, 5.28390000000005, 73.1411000000024)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 9881,0 m); il piano indica 'Kihaadhoo Thila' (d6c97a89, 5.19590000000005, 73.1535000000024) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Baa · **Paesi:** MV

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | c74baf85 | Kamadhoo Thila | scubaspot | Baa / MV | 5.28390000000005, 73.1411000000024 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | d6c97a89 | Kihaadhoo Thila | scubaspot | Baa / MV | 5.19590000000005, 73.1535000000024 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Kihaadhoo Thila”↔“Kamadhoo Thila” 9881,0 m

### R238 · C-222 · Steinbach — diametro 9,80 km, dist 9796,2 m – 9796,2 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Steinbach' (6b7270db, scubaboard, fkW 0, verified=false, completezza 2/3, 47.797328, 13.528311)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 9796,0 m); il piano indica 'Steinwand' (e572905b, 47.881111, 13.568889) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Oberösterreich · **Paesi:** AT

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 6b7270db | Steinbach | scubaboard | Oberösterreich / AT | 47.797328, 13.528311 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | e572905b | Steinwand | scubaboard | Oberösterreich / AT | 47.881111, 13.568889 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Steinwand”↔“Steinbach” 9796,2 m

### R239 · C-309 · Mangrove Bay — diametro 9,75 km, dist 9749,6 m – 9749,6 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Mangrove Bay' (16051d05, scubaspot, fkW 0, verified=false, completezza 2/3, 25.9358000000001, 34.482700000002)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 9750,0 m); il piano indica 'Mangrove Bay Housereef' (e3a2a309, 25.868919, 34.419669) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Al Bahr al Ahmar · **Paesi:** EG

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 16051d05 | Mangrove Bay | scubaspot | Al Bahr al Ahmar / EG | 25.9358000000001, 34.482700000002 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | e3a2a309 | Mangrove Bay Housereef | scubaboard | Al Bahr al Ahmar / EG | 25.868919, 34.419669 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Mangrove Bay Housereef”↔“Mangrove Bay” 9749,6 m

### R240 · C-221 · Serib Soraya — diametro 9,74 km, dist 9738,1 m – 9738,1 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Serib Soraya' (5883dadd, scubaspot, fkW 0, verified=false, completezza 2/3, 26.1086000000001, 34.307600000002)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 9738,0 m); il piano indica 'Serib Sogayar' (a89ce2db, 26.0226, 34.326015) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Al Bahr al Ahmar · **Paesi:** EG

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 5883dadd | Serib Soraya | scubaspot | Al Bahr al Ahmar / EG | 26.1086000000001, 34.307600000002 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | a89ce2db | Serib Sogayar | scubaboard | Al Bahr al Ahmar / EG | 26.0226, 34.326015 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Serib Sogayar”↔“Serib Soraya” 9738,1 m

### R241 · C-102 · Draga Massangana — diametro 9,74 km, dist 9736,9 m – 9736,9 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Draga Massangana' (02643498, opendivemap, fkW 0, verified=false, completezza 2/3, -8.3296, -34.8065)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 9737,0 m); il piano indica 'Draga Massangana' (718619fb, -8.40989999999998, -34.841799999998) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Brazil / Pernambuco · **Paesi:** BR
- **Conflitti attributi:** depth_max range 25 m (>10 m)

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 02643498 | Draga Massangana | opendivemap | Brazil / BR | -8.3296, -34.8065 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | 718619fb | Draga Massangana | scubaspot | Pernambuco / BR | -8.40989999999998, -34.841799999998 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Draga Massangana”↔“Draga Massangana” 9736,9 m

### R242 · C-220 · Nabq — diametro 9,49 km, dist 9485,1 m – 9485,1 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Nabq' (629a5fe7, scubaspot, fkW 0, verified=false, completezza 2/3, 28.0426000000001, 34.447500000002)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 9485,0 m); il piano indica 'Nabeq' (d09cd5a3, 28.127857, 34.44437) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Janub Sina' · **Paesi:** EG

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 629a5fe7 | Nabq | scubaspot | Janub Sina' / EG | 28.0426000000001, 34.447500000002 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | d09cd5a3 | Nabeq | scubaboard | Janub Sina' / EG | 28.127857, 34.44437 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Nabeq”↔“Nabq” 9485,1 m

### R243 · C-17 · Kunavashi Kandu — diametro 9,46 km, dist 4021,4 m – 9463,0 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 36 · righe 3
- **Keeper suggerito ★:** 'Kunavashi Kandu' (980d510e, scubaspot, fkW 0, verified=false, completezza 2/3, 3.58710000000004, 73.3506000000024)
- **Medoide ◆:** 'Kunaavashi Kandu' (f7ac9c91, 3.63830000000004, 73.3592000000025, somma distanze 9794,0 m) — **≠ keeper: coordinata da scegliere a mano**
- **Regioni:** Vaavu / Kaafu · **Paesi:** MV

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 980d510e | Kunavashi Kandu | scubaspot | Vaavu / MV | 3.58710000000004, 73.3506000000024 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | f7ac9c91 | Kunaavashi Kandu | scubaspot | Vaavu / MV | 3.63830000000004, 73.3592000000025 | 0/0 | 0 | 12 | 0 | ◆ medoide |
| 3 | 5a685c28 | Kunaavashi Kandu | opendiving | Kaafu / MV | 3.666047, 73.382443 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Kunaavashi Kandu”↔“Kunaavashi Kandu” 4021,4 m · “Kunaavashi Kandu”↔“Kunavashi Kandu” 5772,6 m · “Kunaavashi Kandu”↔“Kunavashi Kandu” 9463,0 m

### R244 · C-101 · Boo Windows — diametro 9,39 km, dist 860,5 m – 9386,2 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 36 · righe 3
- **Keeper suggerito ★:** 'Boo Windows' (8795dedb, scuba_guide, fkW 0, verified=false, completezza 3/3, -2.2, 130.53)
- **Medoide ◆:** 'Boo Window' (c6538826, -2.221428, 130.603924, somma distanze 9413,0 m) — **≠ keeper: coordinata da scegliere a mano**
- **Regioni:** Papua Barat · **Paesi:** ID

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 8795dedb | Boo Windows | scuba_guide | Papua Barat / ID | -2.2, 130.53 | 0/0 | 0 | 12 | 0 | ★ keeper, tonda 2dp |
| 2 | c6538826 | Boo Window | scubaboard | Papua Barat / ID | -2.221428, 130.603924 | 0/0 | 0 | 12 | 0 | ◆ medoide |
| 3 | 237905fb | Boo Windows | scubaboard | Papua Barat / ID | -2.221583, 130.611667 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Boo Windows”↔“Boo Windows” 9386,2 m · “Boo Windows”↔“Boo Window” 8552,5 m · “Boo Windows”↔“Boo Window” 860,5 m

### R245 · C-100 · The Canyon — diametro 9,29 km, dist 9293,0 m – 9293,0 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'The Canyon' (b91f46ae, scubaspot, fkW 0, verified=false, completezza 2/3, 36.0200000000001, 14.328500000002)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 9293,0 m); il piano indica 'The Canyon' (b91f46ae, 36.0200000000001, 14.328500000002) = keeper
- **Regioni:** Qala / San Pawl il-Bahar · **Paesi:** MT

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | b91f46ae | The Canyon | scubaspot | Qala / MT | 36.0200000000001, 14.328500000002 | 0/0 | 0 | 12 | 0 | ★ keeper, ◆ medoide, tonda 2dp |
| 2 | ac5f3dcd | The Canyon | scubaboard | San Pawl il-Bahar / MT | 35.966432, 14.407786 | 0/0 | 0 | 12 | 0 |  |

Distanze: “The Canyon”↔“The Canyon” 9293,0 m

### R246 · C-98 · Purple Rain — diametro 9,26 km, dist 9261,4 m – 9261,4 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Purple Rain' (da2148ae, opendivemap, fkW 0, verified=false, completezza 2/3, 12.022, -61.7896)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 9261,0 m); il piano indica 'Purple Rain' (da2148ae, 12.022, -61.7896) = keeper
- **Regioni:** Grenada / Saint George · **Paesi:** GD

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | da2148ae | Purple Rain | opendivemap | Grenada / GD | 12.022, -61.7896 | 0/0 | 0 | 12 | 0 | ★ keeper, ◆ medoide |
| 2 | b988b968 | Purple Rain | scubaboard | Saint George / GD | 12.07, -61.72 | 0/0 | 0 | 12 | 0 | tonda 2dp |

Distanze: “Purple Rain”↔“Purple Rain” 9261,4 m

### R247 · C-97 · Guaraguao I — diametro 9,22 km, dist 9217,6 m – 9217,6 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Guaraguao I' (15f9471e, opendivemap, fkW 0, verified=false, completezza 2/3, 18.3321, -68.818)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 9218,0 m); il piano indica 'Guaraguao I' (676341d5, 18.3454, -68.9041999999985) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Dominican Republic / La Altagracia · **Paesi:** DO
- **Conflitti attributi:** depth_max range 15 m (>10 m)

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 15f9471e | Guaraguao I | opendivemap | Dominican Republic / DO | 18.3321, -68.818 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | 676341d5 | Guaraguao I | scubaspot | La Altagracia / DO | 18.3454, -68.9041999999985 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Guaraguao I”↔“Guaraguao I” 9217,6 m

### R248 · C-48 · Lupus — diametro 9,17 km, dist 6190,6 m – 9171,9 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 36 · righe 3
- **Keeper suggerito ★:** 'Lupus' (70637362, opendivemap, fkW 0, verified=false, completezza 2/3, -8.2023, -34.6321)
- **Medoide ◆:** 'Lupus' (5ff7da39, -8.21619999999998, -34.688299999998, somma distanze 12.566,0 m) — **≠ keeper: coordinata da scegliere a mano**
- **Regioni:** Brazil / Pernambuco · **Paesi:** BR

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 70637362 | Lupus | opendivemap | Brazil / BR | -8.2023, -34.6321 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | 5ff7da39 | Lupus | scubaspot | Pernambuco / BR | -8.21619999999998, -34.688299999998 | 0/0 | 0 | 12 | 0 | ◆ medoide |
| 3 | f9b11f52 | Lupus | scubaboard | Pernambuco / BR | -8.163183, -34.705467 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Lupus”↔“Lupus” 6190,6 m · “Lupus”↔“Lupus” 9171,9 m · “Lupus”↔“Lupus” 6375,3 m

### R249 · C-96 · South Reef — diametro 9,17 km, dist 9170,9 m – 9170,9 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'South Reef' (3f654115, scubaspot, fkW 0, verified=false, completezza 2/3, 35.8173000000001, 14.561300000002)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 9171,0 m); il piano indica 'South Reef' (3f654115, 35.8173000000001, 14.561300000002) = keeper
- **Regioni:** Marsaxlokk / Żurrieq · **Paesi:** MT

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 3f654115 | South Reef | scubaspot | Marsaxlokk / MT | 35.8173000000001, 14.561300000002 | 0/0 | 0 | 12 | 0 | ★ keeper, ◆ medoide |
| 2 | 11abad7b | South Reef | scubaboard | Żurrieq / MT | 35.819623, 14.459628 | 0/0 | 0 | 12 | 0 |  |

Distanze: “South Reef”↔“South Reef” 9170,9 m

### R250 · C-94 · Pot Luck — diametro 9,16 km, dist 9156,9 m – 9156,9 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Pot Luck' (a1954d2c, opendivemap, fkW 0, verified=false, completezza 2/3, -17.3224, 178.4569)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 9157,0 m); il piano indica 'Pot Luck' (a1954d2c, -17.3224, 178.4569) = keeper
- **Regioni:** Fiji / Western · **Paesi:** FJ

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | a1954d2c | Pot Luck | opendivemap | Fiji / FJ | -17.3224, 178.4569 | 0/0 | 0 | 12 | 0 | ★ keeper, ◆ medoide |
| 2 | 3a4c3ecf | Pot Luck | scubaspot | Western / FJ | -17.3054, 178.372500000005 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Pot Luck”↔“Pot Luck” 9156,9 m

### R251 · C-92 · Coral Garden — diametro 9,13 km, dist 9133,2 m – 9133,2 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); altri siti omonimi entro 25 km fuori cluster (`other_same_norm_sites_within25km`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Coral Garden' (673ab5b4, scubaspot, fkW 0, verified=false, completezza 2/3, 4.32350000000005, 73.5859000000027)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 9133,0 m); il piano indica 'Coral Garden' (b8b0151d, 4.26290000000005, 73.5303000000027) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Kaafu / Malé · **Paesi:** MV

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 673ab5b4 | Coral Garden | scubaspot | Kaafu / MV | 4.32350000000005, 73.5859000000027 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | b8b0151d | Coral Garden | scubaspot | Malé / MV | 4.26290000000005, 73.5303000000027 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Coral Garden”↔“Coral Garden” 9133,2 m

### R252 · C-20 · Manta Point — diametro 9,13 km, dist 4302,4 m – 9128,3 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 36 · righe 3
- **Keeper suggerito ★:** 'Manta Point' (27f13fba, scubaspot, fkW 0, verified=false, completezza 2/3, -13.3423999999999, 48.0667000000022)
- **Medoide ◆:** 'Manta Point' (c554cfda, -13.380755, 48.071944, somma distanze 12.972,0 m) — **≠ keeper: coordinata da scegliere a mano**
- **Regioni:** Diana · **Paesi:** MG

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 27f13fba | Manta Point | scubaspot | Diana / MG | -13.3423999999999, 48.0667000000022 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | 6503f61a | Manta Point Madagaskar | scubaspot | Diana / MG | -13.3801999999999, 47.9918000000022 | 0/0 | 0 | 12 | 0 |  |
| 3 | c554cfda | Manta Point | scubaboard | Diana / MG | -13.380755, 48.071944 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Manta Point”↔“Manta Point” 4302,4 m · “Manta Point”↔“Manta Point Madagaskar” 8669,9 m · “Manta Point”↔“Manta Point Madagaskar” 9128,3 m

### R253 · C-219 · Eagle Rock — diametro 9,11 km, dist 9107,8 m – 9107,8 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Eagle Rock' (49867fc3, scubaboard, fkW 0, verified=false, completezza 2/3, 33.471767, -118.604817)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 9108,0 m); il piano indica 'Eagle Reef' (f6e3e8d0, 33.460583, -118.50755) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** California · **Paesi:** US

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 49867fc3 | Eagle Rock | scubaboard | California / US | 33.471767, -118.604817 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | f6e3e8d0 | Eagle Reef | scubaboard | California / US | 33.460583, -118.50755 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Eagle Reef”↔“Eagle Rock” 9107,8 m

### R254 · C-89 · Vapor de Baixo — diametro 8,76 km, dist 8756,3 m – 8756,3 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Vapor de Baixo' (e189e891, opendivemap, fkW 0, verified=false, completezza 2/3, -8.1016, -34.7166)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 8756,0 m); il piano indica 'Vapor de Baixo' (e189e891, -8.1016, -34.7166) = keeper
- **Regioni:** Brazil / Pernambuco · **Paesi:** BR

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | e189e891 | Vapor de Baixo | opendivemap | Brazil / BR | -8.1016, -34.7166 | 0/0 | 0 | 12 | 0 | ★ keeper, ◆ medoide |
| 2 | 9ca04c4d | Vapor De Baixo | scubaspot | Pernambuco / BR | -8.06669999999998, -34.787899999998 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Vapor de Baixo”↔“Vapor De Baixo” 8756,3 m

### R255 · C-307 · Airplane Wreck (Tuble) — diametro 8,75 km, dist 8747,2 m – 8747,2 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Airplane Wreck (Tuble)' (feb8a849, scuba_guide, fkW 0, verified=false, completezza 3/3, 9.92, 123.36)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 8747,0 m); il piano indica 'Airplane Wreck (Tuble)' (feb8a849, 9.92, 123.36) = keeper
- **Regioni:** Cebu · **Paesi:** PH

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | feb8a849 | Airplane Wreck (Tuble) | scuba_guide | Cebu / PH | 9.92, 123.36 | 0/0 | 0 | 12 | 0 | ★ keeper, ◆ medoide, tonda 2dp |
| 2 | 2e73e22a | Airplane Wreck | scubaspot | Cebu / PH | 9.99760000000005, 123.373100000003 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Airplane Wreck (Tuble)”↔“Airplane Wreck” 8747,2 m

### R256 · C-305 · Western Rocky — diametro 8,70 km, dist 8697,5 m – 8697,5 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Western Rocky' (405e250f, scubaspot, fkW 0, verified=false, completezza 2/3, 9.88500000000004, 97.9452000000028)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 8697,0 m); il piano indica 'Western Rocky Pinnacle' (bc9a0fe6, 9.860521, 97.869794) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Tanintharyi · **Paesi:** MM

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 405e250f | Western Rocky | scubaspot | Tanintharyi / MM | 9.88500000000004, 97.9452000000028 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | bc9a0fe6 | Western Rocky Pinnacle | opendiving | Tanintharyi / MM | 9.860521, 97.869794 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Western Rocky Pinnacle”↔“Western Rocky” 8697,5 m

### R257 · C-22 · Gili Gede Wall — diametro 8,67 km, dist 4649,6 m – 8673,1 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 36 · righe 3
- **Keeper suggerito ★:** 'Gili Gede Wall' (5e2c4f2f, opendivemap, fkW 0, verified=false, completezza 2/3, -8.7679, 115.9329)
- **Medoide ◆:** 'Gili Gede Wall' (88bd0625, -8.727, 115.9241, somma distanze 9865,0 m) — **≠ keeper: coordinata da scegliere a mano**
- **Regioni:** Indonesia / Nusa Tenggara Barat · **Paesi:** ID
- **Conflitti attributi:** depth_max range 11 m (>10 m)

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 5e2c4f2f | Gili Gede Wall | opendivemap | Indonesia / ID | -8.7679, 115.9329 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | 88bd0625 | Gili Gede Wall | opendivemap | Indonesia / ID | -8.727, 115.9241 | 0/0 | 0 | 12 | 0 | ◆ medoide |
| 3 | 48af94dc | Gili Gede Wall | scubaspot | Nusa Tenggara Barat / ID | -8.71019999999996, 115.879800000003 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Gili Gede Wall”↔“Gili Gede Wall” 4649,6 m · “Gili Gede Wall”↔“Gili Gede Wall” 5215,1 m · “Gili Gede Wall”↔“Gili Gede Wall” 8673,1 m

### R258 · C-87 · Quecy — diametro 8,65 km, dist 8653,3 m – 8653,3 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Quecy' (516c1b4a, opendivemap, fkW 0, verified=false, completezza 2/3, 16.1041, -61.7755)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 8653,0 m); il piano indica 'Quecy' (94a87dc6, 16.1773, -61.8029999999982) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** France / Guadeloupe · **Paesi:** FR
- **Conflitti attributi:** depth_max range 16 m (>10 m)

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 516c1b4a | Quecy | opendivemap | France / FR | 16.1041, -61.7755 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | 94a87dc6 | Quecy | scubaspot | Guadeloupe / FR | 16.1773, -61.8029999999982 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Quecy”↔“Quecy” 8653,3 m

### R259 · C-85 · Dream Maker — diametro 8,57 km, dist 8571,3 m – 8571,3 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Dream Maker' (239a4f64, opendivemap, fkW 0, verified=false, completezza 2/3, -17.2579, 178.1503)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 8571,0 m); il piano indica 'Dream Maker' (774f2807, -17.2887, 178.224300000005) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Fiji / Western · **Paesi:** FJ
- **Conflitti attributi:** depth_max range 11 m (>10 m)

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 239a4f64 | Dream Maker | opendivemap | Fiji / FJ | -17.2579, 178.1503 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | 774f2807 | Dream Maker | scubaspot | Western / FJ | -17.2887, 178.224300000005 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Dream Maker”↔“Dream Maker” 8571,3 m

### R260 · C-83 · Mossel Bay — diametro 8,41 km, dist 8409,1 m – 8409,1 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Mossel Bay' (05b87f5c, scubaspot, fkW 0, verified=false, completezza 2/3, -34.2344999999999, 22.200600000002)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 8409,0 m); il piano indica 'Mossel Bay' (3a2d391a, -34.1833, 22.1333) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Western Cape / South Africa · **Paesi:** ZA

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 05b87f5c | Mossel Bay | scubaspot | Western Cape / ZA | -34.2344999999999, 22.200600000002 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | 3a2d391a | Mossel Bay | wikivoyage | South Africa / ZA | -34.1833, 22.1333 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Mossel Bay”↔“Mossel Bay” 8409,1 m

### R261 · C-82 · Underwater Military Museum — diametro 8,37 km, dist 8366,4 m – 8366,4 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Underwater Military Museum' (c9f07ca6, scubaspot, fkW 0, verified=false, completezza 2/3, 29.4468000000001, 34.9647000000021)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 8366,0 m); il piano indica 'Underwater Military Museum' (c9f07ca6, 29.4468000000001, 34.9647000000021) = keeper
- **Regioni:** Aqaba / HaDarom · **Paesi:** JO

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | c9f07ca6 | Underwater Military Museum | scubaspot | Aqaba / JO | 29.4468000000001, 34.9647000000021 | 0/0 | 0 | 12 | 0 | ★ keeper, ◆ medoide |
| 2 | bb62c855 | Underwater Military Museum | scubaboard | HaDarom / JO | 29.514507, 34.927001 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Underwater Military Museum”↔“Underwater Military Museum” 8366,4 m

### R262 · C-81 · Roca Partida — diametro 8,32 km, dist 8318,3 m – 8318,3 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Roca Partida' (a66da83b, opendivemap, fkW 0, verified=false, completezza 2/3, 19.0748, -112.0655)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 8318,0 m); il piano indica 'Roca Partida' (a66da83b, 19.0748, -112.0655) = keeper
- **Regioni:** Mexico / Colima · **Paesi:** MX

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | a66da83b | Roca Partida | opendivemap | Mexico / MX | 19.0748, -112.0655 | 0/0 | 0 | 12 | 0 | ★ keeper, ◆ medoide |
| 2 | 5561274c | Roca Partida | scubaboard | Colima / MX | 19, -112.0667 | 0/0 | 0 | 12 | 0 | tonda 2dp |

Distanze: “Roca Partida”↔“Roca Partida” 8318,3 m

### R263 · C-80 · Winter Wall — diametro 8,31 km, dist 8310,4 m – 8310,4 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Winter Wall' (b25c8ab3, opendivemap, fkW 0, verified=false, completezza 2/3, -12.0878, 96.837)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 8310,0 m); il piano indica 'Winter Wall' (b25c8ab3, -12.0878, 96.837) = keeper
- **Regioni:** Australia / Cocos (Keeling) Islands · **Paesi:** AU

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | b25c8ab3 | Winter Wall | opendivemap | Australia / AU | -12.0878, 96.837 | 0/0 | 0 | 12 | 0 | ★ keeper, ◆ medoide |
| 2 | 90b52f44 | Winter Wall | scubaspot | Cocos (Keeling) Islands / AU | -12.1598, 96.8165000000028 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Winter Wall”↔“Winter Wall” 8310,4 m

### R264 · C-215 · Medufaru Out — diametro 8,30 km, dist 8303,7 m – 8303,7 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Medufaru Out' (78232421, scubaspot, fkW 0, verified=false, completezza 2/3, 5.51350000000004, 73.4229000000025)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 8304,0 m); il piano indica 'Madivaru Out' (9106e51a, 5.46460000000004, 73.3662000000025) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Lhaviyani · **Paesi:** MV

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 78232421 | Medufaru Out | scubaspot | Lhaviyani / MV | 5.51350000000004, 73.4229000000025 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | 9106e51a | Madivaru Out | scubaspot | Lhaviyani / MV | 5.46460000000004, 73.3662000000025 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Madivaru Out”↔“Medufaru Out” 8303,7 m

### R265 · C-79 · Galu — diametro 8,27 km, dist 8272,3 m – 8272,3 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Galu' (5432361a, opendivemap, fkW 0, verified=false, completezza 2/3, -4.3459, 39.5807)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 8272,0 m); il piano indica 'Galu' (eb702795, -4.415, 39.553056) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Kenya / Coast · **Paesi:** KE
- **Conflitti attributi:** depth_max range 13 m (>10 m)

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 5432361a | Galu | opendivemap | Kenya / KE | -4.3459, 39.5807 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | eb702795 | Galu | scubaboard | Coast / KE | -4.415, 39.553056 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Galu”↔“Galu” 8272,3 m

### R266 · C-15 · Carpet Cove — diametro 8,21 km, dist 3293,2 m – 8206,4 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 36 · righe 3
- **Keeper suggerito ★:** 'Carpet Cove' (5a38f8bb, dive_map_vision, fkW 0, verified=false, completezza 3/3, -18.3924403423819, 178.094865610323)
- **Medoide ◆:** 'Carpet Cove' (5a38f8bb, -18.3924403423819, 178.094865610323, somma distanze 9184,0 m) — coincide col keeper
- **Regioni:** Beqa Lagoon / Central · **Paesi:** FJ

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 5a38f8bb | Carpet Cove | dive_map_vision | Beqa Lagoon / FJ | -18.3924403423819, 178.094865610323 | 0/0 | 0 | 12 | 0 | ★ keeper, ◆ medoide |
| 2 | 44977b12 | Carpet Cove | scubaspot | Central / FJ | -18.3395, 178.097000000005 | 0/0 | 0 | 12 | 0 |  |
| 3 | facfc25a | Carpet Cove | scuba_guide | Central / FJ | -18.41, 178.12 | 0/0 | 0 | 12 | 0 | tonda 2dp |

Distanze: “Carpet Cove”↔“Carpet Cove” 3293,2 m · “Carpet Cove”↔“Carpet Cove” 8206,4 m · “Carpet Cove”↔“Carpet Cove” 5891,0 m

### R267 · C-302 · Kowloon Bridge — diametro 8,12 km, dist 8122,0 m – 8122,0 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Kowloon Bridge' (e44f67ba, scubaspot, fkW 0, verified=false, completezza 2/3, 51.4604, -9.34629999999804)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 8122,0 m); il piano indica 'Kowloon Bridge' (e44f67ba, 51.4604, -9.34629999999804) = keeper
- **Regioni:** Cork · **Paesi:** IE

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | e44f67ba | Kowloon Bridge | scubaspot | Cork / IE | 51.4604, -9.34629999999804 | 0/0 | 0 | 12 | 0 | ★ keeper, ◆ medoide |
| 2 | 81522f59 | Kowloon Bridge Wreck | scubaboard | Cork / IE | 51.463717, -9.229183 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Kowloon Bridge”↔“Kowloon Bridge Wreck” 8122,0 m

### R268 · C-78 · Cyclone — diametro 8,11 km, dist 8113,4 m – 8113,4 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Cyclone' (1b3f70f2, opendivemap, fkW 0, verified=false, completezza 2/3, -9.1373, 149.4913)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 8113,0 m); il piano indica 'Cyclone' (a0e3475c, -9.06599999999997, 149.507000000004) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Papua New Guinea / Northern · **Paesi:** PG

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 1b3f70f2 | Cyclone | opendivemap | Papua New Guinea / PG | -9.1373, 149.4913 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | a0e3475c | Cyclone | scubaspot | Northern / PG | -9.06599999999997, 149.507000000004 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Cyclone”↔“Cyclone” 8113,4 m

### R269 · C-214 · Degaa Thila — diametro 8,09 km, dist 8087,7 m – 8087,7 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Degaa Thila' (e3a5888c, divemap, fkW 0, verified=false, completezza 2/3, 3.86385, 72.72522)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 8088,0 m); il piano indica 'Degaa Thila' (e3a5888c, 3.86385, 72.72522) = keeper
- **Regioni:** Alifu Alifu / Alifu Dhaalu · **Paesi:** MV

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | e3a5888c | Degaa Thila | divemap | Alifu Alifu / MV | 3.86385, 72.72522 | 0/0 | 0 | 12 | 0 | ★ keeper, ◆ medoide |
| 2 | b245ffe2 | Dega Thila | scubaboard | Alifu Dhaalu / MV | 3.792318, 72.738419 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Degaa Thila”↔“Dega Thila” 8087,7 m

### R270 · C-213 · Zak's Table — diametro 8,08 km, dist 8077,2 m – 8077,2 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Zak's Table' (b16b3f00, scubaspot, fkW 0, verified=false, completezza 2/3, 29.4371000000001, 34.8603000000021)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 8077,0 m); il piano indica 'Zak's Table' (b16b3f00, 29.4371000000001, 34.8603000000021) = keeper
- **Regioni:** Janub Sina' · **Paesi:** EG

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | b16b3f00 | Zak's Table | scubaspot | Janub Sina' / EG | 29.4371000000001, 34.8603000000021 | 0/0 | 0 | 12 | 0 | ★ keeper, ◆ medoide |
| 2 | a403f915 | Zac's Tables | scubaboard | Janub Sina' / EG | 29.379819, 34.809022 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Zak's Table”↔“Zac's Tables” 8077,2 m

### R271 · C-212 · Björkviks brygga — diametro 8,07 km, dist 8074,2 m – 8074,2 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Björkviks brygga' (786ecf95, overpass, fkW 0, verified=false, completezza 2/3, 59.2205522, 18.5373898)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 8074,0 m); il piano indica 'Björkviks brygga' (786ecf95, 59.2205522, 18.5373898) = keeper
- **Regioni:** nordic / Stockholm · **Paesi:** SE

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 786ecf95 | Björkviks brygga | overpass | nordic / SE | 59.2205522, 18.5373898 | 0/0 | 0 | 12 | 0 | ★ keeper, ◆ medoide |
| 2 | 523ed9a8 | Breviks brygga | scubaspot | Stockholm / SE | 59.2129000000001, 18.396300000002 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Björkviks brygga”↔“Breviks brygga” 8074,2 m

### R272 · C-211 · Blanquizar — diametro 8,07 km, dist 8072,8 m – 8072,8 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Blanquizar' (2c8a8201, dive_site, fkW 0, verified=false, completezza 2/3, 18.3102033447242, -87.8020477294922)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 8073,0 m); il piano indica 'Blanquizares' (a9e497de, 18.2377, -87.8059999999995) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Quintana Roo · **Paesi:** MX

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 2c8a8201 | Blanquizar | dive_site | Quintana Roo / MX | 18.3102033447242, -87.8020477294922 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | a9e497de | Blanquizares | scubaspot | Quintana Roo / MX | 18.2377, -87.8059999999995 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Blanquizares”↔“Blanquizar” 8072,8 m

### R273 · C-210 · Grande Caye — diametro 8,05 km, dist 8052,2 m – 8052,2 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`); paesi diversi (`multiple_countries`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Grande Caye' (9cc62db7, scubaspot, fkW 0, verified=false, completezza 2/3, 14.447, -60.995699999998)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 8052,0 m); il piano indica 'Grand-Caye' (d259d894, 14.458436, -60.921857) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Martinique · **Paesi:** FR, MQ

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 9cc62db7 | Grande Caye | scubaspot | Martinique / FR | 14.447, -60.995699999998 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | d259d894 | Grand-Caye | scubaboard | Martinique / MQ | 14.458436, -60.921857 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Grand-Caye”↔“Grande Caye” 8052,2 m

### R274 · C-301 · Carysfort South — diametro 7,99 km, dist 7985,6 m – 7985,6 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Carysfort South' (7b0e6ae3, opendiving, fkW 0, verified=false, completezza 3/3, 25.2099, -80.220802)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 7986,0 m); il piano indica 'South Carysfort Reef' (f0606170, 25.1813, -80.1479999999989) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Florida · **Paesi:** US
- **Conflitti attributi:** depth_max range 22 m (>10 m)

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 7b0e6ae3 | Carysfort South | opendiving | Florida / US | 25.2099, -80.220802 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | f0606170 | South Carysfort Reef | scubaspot | Florida / US | 25.1813, -80.1479999999989 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “South Carysfort Reef”↔“Carysfort South” 7985,6 m

### R275 · C-300 · Kuda Kandu Corner — diametro 7,96 km, dist 7962,4 m – 7962,4 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Kuda Kandu Corner' (1fe93de8, opendivemap, fkW 0, verified=false, completezza 2/3, -0.6116, 73.1289)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 7962,0 m); il piano indica 'Kuda Kandu' (df5424ac, -0.586944, 73.061667) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Maldives / Addu · **Paesi:** MV

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 1fe93de8 | Kuda Kandu Corner | opendivemap | Maldives / MV | -0.6116, 73.1289 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | df5424ac | Kuda Kandu | scubaboard | Addu / MV | -0.586944, 73.061667 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Kuda Kandu”↔“Kuda Kandu Corner” 7962,4 m

### R276 · C-207 · SS Umbria — diametro 7,92 km, dist 7921,5 m – 7921,5 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'SS Umbria' (92065956, scubaspot, fkW 0, verified=false, completezza 2/3, 19.5889000000001, 37.3466000000022)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 7922,0 m); il piano indica 'SS Umbria' (92065956, 19.5889000000001, 37.3466000000022) = keeper
- **Regioni:** Red Sea · **Paesi:** SD

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 92065956 | SS Umbria | scubaspot | Red Sea / SD | 19.5889000000001, 37.3466000000022 | 0/0 | 0 | 12 | 0 | ★ keeper, ◆ medoide |
| 2 | 1cf0759f | Umbria | opendiving | Red Sea / SD | 19.636703, 37.290526 | 0/0 | 0 | 12 | 0 |  |

Distanze: “SS Umbria”↔“Umbria” 7921,5 m

### R277 · C-206 · Mulloway — diametro 7,83 km, dist 7834,7 m – 7834,7 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Mulloway' (b54efb52, opendivemap, fkW 0, verified=false, completezza 2/3, -9.1556, 149.4848)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 7835,0 m); il piano indica 'Mulloway' (b54efb52, -9.1556, 149.4848) = keeper
- **Regioni:** Papua New Guinea / Northern · **Paesi:** PG

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | b54efb52 | Mulloway | opendivemap | Papua New Guinea / PG | -9.1556, 149.4848 | 0/0 | 0 | 12 | 0 | ★ keeper, ◆ medoide |
| 2 | 1d742959 | Mullaway | scubaspot | Northern / PG | -9.08819999999996, 149.505600000004 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Mulloway”↔“Mullaway” 7834,7 m

### R278 · C-61 · Servemar X — diametro 7,82 km, dist 4491,0 m – 7822,9 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 36 · righe 3
- **Keeper suggerito ★:** 'Servemar X' (9f953c86, opendivemap, fkW 0, verified=false, completezza 2/3, -8.1778, -34.7319)
- **Medoide ◆:** 'Servemar X' (e2332210, -8.121944, -34.762778, somma distanze 11.571,0 m) — **≠ keeper: coordinata da scegliere a mano**
- **Regioni:** Brazil / Pernambuco · **Paesi:** BR

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 9f953c86 | Servemar X | opendivemap | Brazil / BR | -8.1778, -34.7319 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | 08891a1d | Servermar X | scubaspot | Pernambuco / BR | -8.14619999999998, -34.795399999998 | 0/0 | 0 | 12 | 0 |  |
| 3 | e2332210 | Servemar X | scubaboard | Pernambuco / BR | -8.121944, -34.762778 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Servemar X”↔“Servemar X” 7080,1 m · “Servemar X”↔“Servermar X” 4491,0 m · “Servemar X”↔“Servermar X” 7822,9 m

### R279 · C-205 · Carlos Barge — diametro 7,78 km, dist 7776,5 m – 7776,5 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Carlos Barge' (033bcd03, overpass, fkW 0, verified=false, completezza 2/3, 8.79548, 167.62881)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 7776,0 m); il piano indica 'Carlson Barge' (4a118894, 8.75166, 167.68396) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Ralik Chain · **Paesi:** MH

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 033bcd03 | Carlos Barge | overpass | Ralik Chain / MH | 8.79548, 167.62881 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | 4a118894 | Carlson Barge | overpass | Ralik Chain / MH | 8.75166, 167.68396 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Carlson Barge”↔“Carlos Barge” 7776,5 m

### R280 · C-69 · Cookie monster — diametro 7,69 km, dist 7692,8 m – 7692,8 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Cookie monster' (026f9382, opendivemap, fkW 0, verified=false, completezza 2/3, -0.804, 121.6595)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 7693,0 m); il piano indica 'Cookie Monster' (565ecfb7, -0.825953, 121.593886) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Indonesia / Sulawesi Tengah · **Paesi:** ID

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 026f9382 | Cookie monster | opendivemap | Indonesia / ID | -0.804, 121.6595 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | 565ecfb7 | Cookie Monster | opendiving | Sulawesi Tengah / ID | -0.825953, 121.593886 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Cookie Monster”↔“Cookie monster” 7692,8 m

### R281 · C-203 · Johann Wesseles — diametro 7,41 km, dist 7413,0 m – 7413,0 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Johann Wesseles' (c5e0978b, scubaspot, fkW 0, verified=false, completezza 2/3, 53.9270000000002, 6.75110000000199)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 7413,0 m); il piano indica 'Johann Wessels' (ee571d8f, 53.860333, 6.751167) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Niedersachsen · **Paesi:** DE

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | c5e0978b | Johann Wesseles | scubaspot | Niedersachsen / DE | 53.9270000000002, 6.75110000000199 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | ee571d8f | Johann Wessels | opendiving | Niedersachsen / DE | 53.860333, 6.751167 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Johann Wessels”↔“Johann Wesseles” 7413,0 m

### R282 · C-299 · Cement Wreck — diametro 7,35 km, dist 7353,6 m – 7353,6 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Cement Wreck' (b5b604ff, scubaspot, fkW 0, verified=false, completezza 2/3, 5.19330000000004, 115.137500000003)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 7354,0 m); il piano indica 'The Cement Wreck' (f2ae4665, 5.222667, 115.078) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Labuan · **Paesi:** MY

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | b5b604ff | Cement Wreck | scubaspot | Labuan / MY | 5.19330000000004, 115.137500000003 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | f2ae4665 | The Cement Wreck | scubaboard | Labuan / MY | 5.222667, 115.078 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “The Cement Wreck”↔“Cement Wreck” 7353,6 m

### R283 · C-202 · Wall — diametro 7,24 km, dist 7244,6 m – 7244,6 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Wall' (56c10d0f, scubaspot, fkW 0, verified=false, completezza 2/3, 43.0808000000001, 16.189700000002)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 7245,0 m); il piano indica 'Cave' (de686a47, 43.017356, 16.209984) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Splitsko-Dalmatinska · **Paesi:** HR

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 56c10d0f | Wall | scubaspot | Splitsko-Dalmatinska / HR | 43.0808000000001, 16.189700000002 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | de686a47 | Cave | scubaboard | Splitsko-Dalmatinska / HR | 43.017356, 16.209984 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Cave”↔“Wall” 7244,6 m

### R284 · C-64 · Rosario — diametro 7,21 km, dist 3641,2 m – 7214,7 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 36 · righe 3
- **Keeper suggerito ★:** 'Rosario' (c15a44ec, opendivemap, fkW 0, verified=false, completezza 2/3, -13.3926, 48.1437)
- **Medoide ◆:** 'Rosado' (870e2fa7, -13.393134, 48.086699, somma distanze 9807,0 m) — **≠ keeper: coordinata da scegliere a mano**
- **Regioni:** Madagascar / Diana · **Paesi:** MG

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | c15a44ec | Rosario | opendivemap | Madagascar / MG | -13.3926, 48.1437 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | 2fe4e057 | Rosario | scubaspot | Diana / MG | -13.3603999999999, 48.0858000000022 | 0/0 | 0 | 12 | 0 |  |
| 3 | 870e2fa7 | Rosado | scubaboard | Diana / MG | -13.393134, 48.086699 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Rosario”↔“Rosario” 7214,7 m · “Rosario”↔“Rosado” 6166,1 m · “Rosario”↔“Rosado” 3641,2 m

### R285 · C-62 · Blue Cave — diametro 7,12 km, dist 7122,6 m – 7122,6 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Blue Cave' (fc5a54ef, opendivemap, fkW 0, verified=false, completezza 2/3, 16.2802, -86.5832)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 7123,0 m); il piano indica 'Blue Cave' (fc5a54ef, 16.2802, -86.5832) = keeper
- **Regioni:** Honduras / Islas de la Bahía · **Paesi:** HN

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | fc5a54ef | Blue Cave | opendivemap | Honduras / HN | 16.2802, -86.5832 | 0/0 | 0 | 12 | 0 | ★ keeper, ◆ medoide |
| 2 | 7b0238f6 | Blue Cave | scubaspot | Islas de la Bahía / HN | 16.2999, -86.5196999999993 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Blue Cave”↔“Blue Cave” 7122,6 m

### R286 · C-198 · Gota Wadi Gamal — diametro 7,04 km, dist 7037,0 m – 7037,0 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Gota Wadi Gamal' (a2fc06ad, overpass, fkW 0, verified=false, completezza 2/3, 24.6913821, 35.1460703)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 7037,0 m); il piano indica 'Gota Wadi Gamal' (a2fc06ad, 24.6913821, 35.1460703) = keeper
- **Regioni:** Red Sea / Al Bahr al Ahmar · **Paesi:** EG

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | a2fc06ad | Gota Wadi Gamal | overpass | Red Sea / EG | 24.6913821, 35.1460703 | 0/0 | 0 | 12 | 0 | ★ keeper, ◆ medoide |
| 2 | 6b99e281 | Gotha Wadi Gimal | scubaspot | Al Bahr al Ahmar / EG | 24.6379000000001, 35.1833000000021 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Gota Wadi Gamal”↔“Gotha Wadi Gimal” 7037,0 m

### R287 · C-60 · Fujikawa Maru — diametro 7,03 km, dist 5427,5 m – 7026,9 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 36 · righe 3
- **Keeper suggerito ★:** 'Fujikawa Maru' (5b6f1fb9, scuba_guide, fkW 0, verified=false, completezza 3/3, 7.4, 151.85)
- **Medoide ◆:** 'Fujisan Maru' (937509dd, 7.40940000000003, 151.898300000004, somma distanze 12.356,0 m) — **≠ keeper: coordinata da scegliere a mano**
- **Regioni:** Chuuk · **Paesi:** FM

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 5b6f1fb9 | Fujikawa Maru | scuba_guide | Chuuk / FM | 7.4, 151.85 | 0/0 | 0 | 12 | 0 | ★ keeper, tonda 2dp |
| 2 | e93f652e | Fujikawa Maru | scubaspot | Chuuk / FM | 7.34820000000003, 151.886500000004 | 0/0 | 0 | 12 | 0 |  |
| 3 | 937509dd | Fujisan Maru | scubaspot | Chuuk / FM | 7.40940000000003, 151.898300000004 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Fujikawa Maru”↔“Fujikawa Maru” 7026,9 m · “Fujikawa Maru”↔“Fujisan Maru” 6928,4 m · “Fujikawa Maru”↔“Fujisan Maru” 5427,5 m

### R288 · C-56 · Joseph S. Fay Shipwreck — diametro 6,99 km, dist 408,8 m – 6985,4 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 36 · righe 3
- **Keeper suggerito ★:** 'Joseph S. Fay Shipwreck' (a3c16656, overpass, fkW 0, verified=false, completezza 2/3, 45.4867727, -83.9145358)
- **Medoide ◆:** 'Joseph S. Fay Shipwreck' (a3c16656, 45.4867727, -83.9145358, somma distanze 7119,0 m) — coincide col keeper
- **Regioni:** Presque Isle County / Michigan · **Paesi:** US
- **Conflitti attributi:** depth_max range 24 m (>10 m)

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | a3c16656 | Joseph S. Fay Shipwreck | overpass | Presque Isle County / US | 45.4867727, -83.9145358 | 0/0 | 0 | 12 | 0 | ★ keeper, ◆ medoide |
| 2 | 1e05dbd8 | Joseph S. Fay Shipwreck | scubaspot | Michigan / US | 45.5063, -83.9959999999993 | 0/0 | 0 | 12 | 0 |  |
| 3 | f7abce90 | Joseph S. Fay | scuba_guide | Michigan / US | 45.488617, -83.91 | 0/0 | 0 | 12 | 0 | tonda 2dp |

Distanze: “Joseph S. Fay Shipwreck”↔“Joseph S. Fay Shipwreck” 6710,5 m · “Joseph S. Fay Shipwreck”↔“Joseph S. Fay” 408,8 m · “Joseph S. Fay Shipwreck”↔“Joseph S. Fay” 6985,4 m

### R289 · C-59 · Jack Point — diametro 6,97 km, dist 6970,5 m – 6970,5 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Jack Point' (3f66a81a, opendivemap, fkW 0, verified=false, completezza 2/3, -0.1233, 121.643)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 6970,0 m); il piano indica 'Jack Point' (e54f1862, -0.183521, 121.66041) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Indonesia / Sulawesi Tengah · **Paesi:** ID

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 3f66a81a | Jack Point | opendivemap | Indonesia / ID | -0.1233, 121.643 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | e54f1862 | Jack Point | opendiving | Sulawesi Tengah / ID | -0.183521, 121.66041 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Jack Point”↔“Jack Point” 6970,5 m

### R290 · C-193 · Caster Rock — diametro 6,77 km, dist 6768,9 m – 6768,9 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Caster Rock' (2a2611c0, opendivemap, fkW 0, verified=false, completezza 2/3, -34.1793, 18.4614)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 6769,0 m); il piano indica 'Castle Rocks' (6f91615d, -34.2387, 18.4775) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** South Africa / Dive sites of the Cape Peninsula east coast · **Paesi:** ZA
- **Conflitti attributi:** depth_max range 11 m (>10 m)

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 2a2611c0 | Caster Rock | opendivemap | South Africa / ZA | -34.1793, 18.4614 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | 6f91615d | Castle Rocks | wikivoyage | Dive sites of the Cape Peninsula east coast / ZA | -34.2387, 18.4775 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Castle Rocks”↔“Caster Rock” 6768,9 m

### R291 · C-297 · Planet Rock — diametro 6,73 km, dist 6734,7 m – 6734,7 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Planet Rock' (ddcc7246, scubaspot, fkW 0, verified=false, completezza 2/3, -5.29329999999996, 145.775000000004)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 6735,0 m); il piano indica 'Planet Rock' (ddcc7246, -5.29329999999996, 145.775000000004) = keeper
- **Regioni:** Madang · **Paesi:** PG

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | ddcc7246 | Planet Rock | scubaspot | Madang / PG | -5.29329999999996, 145.775000000004 | 0/0 | 0 | 12 | 0 | ★ keeper, ◆ medoide |
| 2 | 72ded6eb | Planet Rock Madang | scubaboard | Madang / PG | -5.2333, 145.7833 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Planet Rock”↔“Planet Rock Madang” 6734,7 m

### R292 · C-55 · Sten Trans — diametro 6,67 km, dist 6671,9 m – 6671,9 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`); paesi diversi (`multiple_countries`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Sten Trans' (936d4e44, scubaspot, fkW 0, verified=false, completezza 2/3, 54.6325000000002, 10.409500000002)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 6672,0 m); il piano indica 'Sten Trans' (936d4e44, 54.6325000000002, 10.409500000002) = keeper
- **Regioni:** Syddanmark / Schleswig-Holstein · **Paesi:** DK, DE

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 936d4e44 | Sten Trans | scubaspot | Syddanmark / DK | 54.6325000000002, 10.409500000002 | 0/0 | 0 | 12 | 0 | ★ keeper, ◆ medoide |
| 2 | 06e545d3 | Sten Trans | opendiving | Schleswig-Holstein / DE | 54.573254, 10.393111 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Sten Trans”↔“Sten Trans” 6671,9 m

### R293 · C-54 · Tequila Sunrise — diametro 6,66 km, dist 6658,5 m – 6658,5 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Tequila Sunrise' (7904c1ca, opendivemap, fkW 0, verified=false, completezza 1/3, -17.2509, 178.1532)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 6658,0 m); il piano indica 'Tequila Sunrise' (7904c1ca, -17.2509, 178.1532) = keeper
- **Regioni:** Fiji / Western · **Paesi:** FJ

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 7904c1ca | Tequila Sunrise | opendivemap | Fiji / FJ | -17.2509, 178.1532 | 0/0 | 0 | 12 | 0 | ★ keeper, ◆ medoide |
| 2 | 5ea7d73f | Tequila Sunrise | scubaspot | Western / FJ | -17.2475, 178.215800000005 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Tequila Sunrise”↔“Tequila Sunrise” 6658,5 m

### R294 · C-191 · Burbujas — diametro 6,64 km, dist 6636,5 m – 6636,5 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Burbujas' (ef364267, opendivemap, fkW 0, verified=false, completezza 2/3, 9.4017, -76.2633)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 6636,0 m); il piano indica 'Burbujas' (ef364267, 9.4017, -76.2633) = keeper
- **Regioni:** Colombia / Córdoba · **Paesi:** CO

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | ef364267 | Burbujas | opendivemap | Colombia / CO | 9.4017, -76.2633 | 0/0 | 0 | 12 | 0 | ★ keeper, ◆ medoide |
| 2 | 9bb1c87d | Barbujas | scubaspot | Córdoba / CO | 9.40759999999999, -76.2030999999986 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Burbujas”↔“Barbujas” 6636,5 m

### R295 · C-190 · Ngedebus Coral Garden — diametro 6,60 km, dist 6602,9 m – 6602,9 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Ngedebus Coral Garden' (1c965d7d, scubaspot, fkW 0, verified=false, completezza 2/3, 7.06410000000002, 134.251100000004)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 6603,0 m); il piano indica 'Ngemelis Coral Garden' (f1d89974, 7.12070000000002, 134.233000000004) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Peleliu · **Paesi:** PW

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 1c965d7d | Ngedebus Coral Garden | scubaspot | Peleliu / PW | 7.06410000000002, 134.251100000004 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | f1d89974 | Ngemelis Coral Garden | scubaspot | Peleliu / PW | 7.12070000000002, 134.233000000004 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Ngemelis Coral Garden”↔“Ngedebus Coral Garden” 6602,9 m

### R296 · C-53 · Finlay's Point — diametro 6,57 km, dist 6571,4 m – 6571,4 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Finlay's Point' (a0a62485, scubaboard, fkW 0, verified=false, completezza 2/3, -34.19, 18.47)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 6571,0 m); il piano indica 'Finlay's Point' (a0a62485, -34.19, 18.47) = keeper
- **Regioni:** Western Cape / Cape Peninsula and False Bay · **Paesi:** ZA

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | a0a62485 | Finlay's Point | scubaboard | Western Cape / ZA | -34.19, 18.47 | 0/0 | 0 | 12 | 0 | ★ keeper, ◆ medoide, tonda 2dp |
| 2 | a0929cb6 | Finlay's Point | wikivoyage | Cape Peninsula and False Bay / ZA | -34.248767, 18.47755 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Finlay's Point”↔“Finlay's Point” 6571,4 m

### R297 · C-188 · Markers 32 Reef — diametro 6,55 km, dist 6547,3 m – 6547,3 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Markers 32 Reef' (30445a6f, scubaspot, fkW 0, verified=false, completezza 2/3, 24.5312, -81.7560999999991)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 6547,0 m); il piano indica 'Marker 32 Reef' (95cf686f, 24.473314, -81.744253) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Florida · **Paesi:** US

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 30445a6f | Markers 32 Reef | scubaspot | Florida / US | 24.5312, -81.7560999999991 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | 95cf686f | Marker 32 Reef | scubaboard | Florida / US | 24.473314, -81.744253 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Marker 32 Reef”↔“Markers 32 Reef” 6547,3 m

### R298 · C-295 · Angel Reef, Moyo — diametro 6,54 km, dist 6540,4 m – 6540,4 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Angel Reef, Moyo' (48243c85, scubaspot, fkW 0, verified=false, completezza 2/3, -8.19789999999996, 117.426000000003)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 6540,0 m); il piano indica 'Angel Reef' (67d73b53, -8.2303, 117.4756) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Nusa Tenggara Barat · **Paesi:** ID

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 48243c85 | Angel Reef, Moyo | scubaspot | Nusa Tenggara Barat / ID | -8.19789999999996, 117.426000000003 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | 67d73b53 | Angel Reef | scubaboard | Nusa Tenggara Barat / ID | -8.2303, 117.4756 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Angel Reef”↔“Angel Reef, Moyo” 6540,4 m

### R299 · C-187 · Ashkhabad — diametro 6,51 km, dist 6508,2 m – 6508,2 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Ashkhabad' (dd5a1f03, scuba_guide, fkW 0, verified=false, completezza 2/3, 34.36513333, -76.35135)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 6508,0 m); il piano indica 'Ashkhabad' (dd5a1f03, 34.36513333, -76.35135) = keeper
- **Regioni:** North Carolina · **Paesi:** US
- **Conflitti attributi:** depth_max range 12 m (>10 m)

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | dd5a1f03 | Ashkhabad | scuba_guide | North Carolina / US | 34.36513333, -76.35135 | 0/0 | 0 | 12 | 0 | ★ keeper, ◆ medoide |
| 2 | 36515c24 | Ashkabad | scubaspot | North Carolina / US | 34.3593, -76.2807999999986 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Ashkhabad”↔“Ashkabad” 6508,2 m

### R300 · C-52 · Disneyland — diametro 6,47 km, dist 6473,7 m – 6473,7 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Disneyland' (1ea823ca, opendivemap, fkW 0, verified=false, completezza 2/3, -17.2401, 178.1863)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 6474,0 m); il piano indica 'Disneyland' (a03b0879, -17.2972, 178.174400000005) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Fiji / Western · **Paesi:** FJ

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 1ea823ca | Disneyland | opendivemap | Fiji / FJ | -17.2401, 178.1863 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | a03b0879 | Disneyland | scubaspot | Western / FJ | -17.2972, 178.174400000005 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Disneyland”↔“Disneyland” 6473,7 m

### R301 · C-185 · Sherwood Forrest — diametro 6,38 km, dist 6380,6 m – 6380,6 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Sherwood Forrest' (13454572, scubaspot, fkW 0, verified=false, completezza 2/3, -23.8094999999999, 35.5700000000021)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 6381,0 m); il piano indica 'Sherwood Forest' (9cd4b310, -23.8667, 35.575) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Inhambane · **Paesi:** MZ

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 13454572 | Sherwood Forrest | scubaspot | Inhambane / MZ | -23.8094999999999, 35.5700000000021 | 0/0 | 0 | 12 | 0 | ★ keeper, tonda 2dp |
| 2 | 9cd4b310 | Sherwood Forest | scubaboard | Inhambane / MZ | -23.8667, 35.575 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Sherwood Forest”↔“Sherwood Forrest” 6380,6 m

### R302 · C-51 · Dindini Wall — diametro 6,38 km, dist 6377,0 m – 6377,0 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Dindini Wall' (600ee631, opendivemap, fkW 0, verified=false, completezza 2/3, -7.9169, 39.8282)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 6377,0 m); il piano indica 'Dindini Wall' (600ee631, -7.9169, 39.8282) = keeper
- **Regioni:** Tanzania / Pwani · **Paesi:** TZ

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 600ee631 | Dindini Wall | opendivemap | Tanzania / TZ | -7.9169, 39.8282 | 0/0 | 0 | 12 | 0 | ★ keeper, ◆ medoide |
| 2 | 17e2d243 | Dindini Wall | scuba_guide | Pwani / TZ | -7.96, 39.79 | 0/0 | 0 | 12 | 0 | tonda 2dp |

Distanze: “Dindini Wall”↔“Dindini Wall” 6377,0 m

### R303 · C-50 · American Wreck — diametro 6,36 km, dist 6359,5 m – 6359,5 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'American Wreck' (20450cbd, scubaspot, fkW 0, verified=false, completezza 2/3, 5.17800000000004, 115.127800000003)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 6359,0 m); il piano indica 'American Wreck' (bf9f81d9, 5.1435, 115.082) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Labuan / Brunei and Muara · **Paesi:** MY

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 20450cbd | American Wreck | scubaspot | Labuan / MY | 5.17800000000004, 115.127800000003 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | bf9f81d9 | American Wreck | scubaboard | Brunei and Muara / MY | 5.1435, 115.082 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “American Wreck”↔“American Wreck” 6359,5 m

### R304 · C-184 · Siete Cocos — diametro 6,33 km, dist 6325,1 m – 6325,1 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Siete Cocos' (9e7b337d, scubaspot, fkW 0, verified=false, completezza 2/3, 18.2853, -87.8057999999995)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 6325,0 m); il piano indica 'Siete Cocos' (9e7b337d, 18.2853, -87.8057999999995) = keeper
- **Regioni:** Quintana Roo · **Paesi:** MX

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 9e7b337d | Siete Cocos | scubaspot | Quintana Roo / MX | 18.2853, -87.8057999999995 | 0/0 | 0 | 12 | 0 | ★ keeper, ◆ medoide |
| 2 | 60810ce1 | Sieto Cocos | scubaboard | Quintana Roo / MX | 18.342061, -87.801876 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Siete Cocos”↔“Sieto Cocos” 6325,1 m

### R305 · C-183 · Coral Gardens — diametro 6,23 km, dist 6234,2 m – 6234,2 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Coral Gardens' (dc6891d7, scubaspot, fkW 0, verified=false, completezza 2/3, 17.1842, -62.6860999999982)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 6234,0 m); il piano indica 'Coral Gardens' (dc6891d7, 17.1842, -62.6860999999982) = keeper
- **Regioni:** Saint George Basseterre / Saint Paul Charlestown · **Paesi:** KN

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | dc6891d7 | Coral Gardens | scubaspot | Saint George Basseterre / KN | 17.1842, -62.6860999999982 | 0/0 | 0 | 12 | 0 | ★ keeper, ◆ medoide |
| 2 | 7926da90 | Coral Garden | scubaboard | Saint Paul Charlestown / KN | 17.14, -62.65 | 0/0 | 0 | 12 | 0 | tonda 2dp |

Distanze: “Coral Gardens”↔“Coral Garden” 6234,2 m

### R306 · C-49 · Santa Monica Rock — diametro 6,23 km, dist 6233,8 m – 6233,8 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); paesi diversi (`multiple_countries`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Santa Monica Rock' (bdc2e251, scubaspot, fkW 0, verified=false, completezza 2/3, 18.2942, -64.6275999999983)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 6234,0 m); il piano indica 'Santa Monica Rock' (bdc2e251, 18.2942, -64.6275999999983) = keeper
- **Regioni:** Saint John · **Paesi:** VI, VG

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | bdc2e251 | Santa Monica Rock | scubaspot | Saint John / VI | 18.2942, -64.6275999999983 | 0/0 | 0 | 12 | 0 | ★ keeper, ◆ medoide |
| 2 | 3f551b48 | Santa Monica Rock | scubaboard | Saint John / VG | 18.35, -64.6333 | 0/0 | 0 | 12 | 0 | tonda 2dp |

Distanze: “Santa Monica Rock”↔“Santa Monica Rock” 6233,8 m

### R307 · C-182 · Le Tombant du Large — diametro 6,21 km, dist 6211,1 m – 6211,1 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Le Tombant du Large' (a42aceb8, scubaspot, fkW 0, verified=false, completezza 2/3, 43.4999000000002, 3.89510000000198)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 6211,0 m); il piano indica 'Tombant Du Large' (b280965a, 43.5146000000002, 3.96940000000198) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Hérault · **Paesi:** FR

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | a42aceb8 | Le Tombant du Large | scubaspot | Hérault / FR | 43.4999000000002, 3.89510000000198 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | b280965a | Tombant Du Large | scubaspot | Hérault / FR | 43.5146000000002, 3.96940000000198 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Tombant Du Large”↔“Le Tombant du Large” 6211,1 m

### R308 · C-294 · Jupiter Wreck Trek — diametro 6,18 km, dist 6179,4 m – 6179,4 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Jupiter Wreck Trek' (f556dd10, scuba_guide, fkW 0, verified=false, completezza 3/3, 26.9631, -80.0075)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 6179,0 m); il piano indica 'Jupiter Wreck Trek' (f556dd10, 26.9631, -80.0075) = keeper
- **Regioni:** Florida · **Paesi:** US

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | f556dd10 | Jupiter Wreck Trek | scuba_guide | Florida / US | 26.9631, -80.0075 | 0/0 | 0 | 12 | 0 | ★ keeper, ◆ medoide |
| 2 | bf177c5f | Jupiter Wreck | scubaspot | Florida / US | 26.948, -80.0674999999987 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Jupiter Wreck Trek”↔“Jupiter Wreck” 6179,4 m

### R309 · C-47 · Ville De Grasse — diametro 6,11 km, dist 1532,4 m – 6113,9 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 36 · righe 3
- **Keeper suggerito ★:** 'Ville De Grasse' (591c99c3, scubaspot, fkW 0, verified=false, completezza 2/3, 43.0168000000002, 6.15800000000199)
- **Medoide ◆:** 'Le Ville de Grasse' (33cff080, 43.01085, 6.141, somma distanze 6180,0 m) — **≠ keeper: coordinata da scegliere a mano**
- **Regioni:** Var · **Paesi:** FR
- **Conflitti attributi:** depth_max range 20 m (>10 m)

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 591c99c3 | Ville De Grasse | scubaspot | Var / FR | 43.0168000000002, 6.15800000000199 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | 33cff080 | Le Ville de Grasse | scubaboard | Var / FR | 43.01085, 6.141 | 0/0 | 0 | 12 | 0 | ◆ medoide |
| 3 | 79dc5ff5 | Ville de Grasse | opendiving | Var / FR | 43.006409, 6.08416 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Ville de Grasse”↔“Ville De Grasse” 6113,9 m · “Ville de Grasse”↔“Le Ville de Grasse” 4648,0 m · “Ville De Grasse”↔“Le Ville de Grasse” 1532,4 m

### R310 · C-45 · MV Produce — diametro 5,99 km, dist 5994,0 m – 5994,0 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'MV Produce' (c7b1fab9, scuba_guide, fkW 0, verified=false, completezza 3/3, -30.24, 30.81)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 5994,0 m); il piano indica 'MV Produce' (c7b1fab9, -30.24, 30.81) = keeper
- **Regioni:** KwaZulu-Natal / Aliwal Shoal · **Paesi:** ZA

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | c7b1fab9 | MV Produce | scuba_guide | KwaZulu-Natal / ZA | -30.24, 30.81 | 0/0 | 0 | 12 | 0 | ★ keeper, ◆ medoide, tonda 2dp |
| 2 | ba481a21 | MV Produce | wikivoyage | Aliwal Shoal / ZA | -30.18867, 30.82905 | 0/0 | 0 | 12 | 0 |  |

Distanze: “MV Produce”↔“MV Produce” 5994,0 m

### R311 · C-292 · Gladden Spit — diametro 5,94 km, dist 5943,2 m – 5943,2 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Gladden Spit' (1456681a, scuba_guide, fkW 0, verified=false, completezza 3/3, 16.5, -88)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 5943,0 m); il piano indica 'Gladden Spit Whalesharks' (8900f94e, 16.546706, -87.972894) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Stann Creek · **Paesi:** BZ

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 1456681a | Gladden Spit | scuba_guide | Stann Creek / BZ | 16.5, -88 | 0/0 | 0 | 12 | 0 | ★ keeper, tonda 2dp |
| 2 | 8900f94e | Gladden Spit Whalesharks | scubaboard | Stann Creek / BZ | 16.546706, -87.972894 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Gladden Spit Whalesharks”↔“Gladden Spit” 5943,2 m

### R312 · C-43 · Alice in Wonderland, BVI — diametro 5,84 km, dist 894,5 m – 5839,9 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 36 · righe 3
- **Keeper suggerito ★:** 'Alice in Wonderland, BVI' (493caa32, opendivemap, fkW 0, verified=false, completezza 2/3, 18.3862, -64.4853)
- **Medoide ◆:** 'Alice in Wonderland, BVI' (493caa32, 18.3862, -64.4853, somma distanze 6592,0 m) — coincide col keeper
- **Regioni:** British Virgin Islands · **Paesi:** VG

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 493caa32 | Alice in Wonderland, BVI | opendivemap | British Virgin Islands / VG | 18.3862, -64.4853 | 0/0 | 0 | 12 | 0 | ★ keeper, ◆ medoide |
| 2 | 7f386cac | Alice In Wonderland | scubaspot | British Virgin Islands / VG | 18.3783, -64.4836999999983 | 0/0 | 0 | 12 | 0 |  |
| 3 | 22948ddb | Alice in Wonderland | scubaboard | British Virgin Islands / VG | 18.4, -64.4333 | 0/0 | 0 | 12 | 0 | tonda 2dp |

Distanze: “Alice In Wonderland”↔“Alice in Wonderland” 5839,9 m · “Alice In Wonderland”↔“Alice in Wonderland, BVI” 894,5 m · “Alice in Wonderland”↔“Alice in Wonderland, BVI” 5697,3 m

### R313 · C-42 · Blue Corner — diametro 5,77 km, dist 5766,7 m – 5766,7 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Blue Corner' (f368ea2e, opendivemap, fkW 0, verified=false, completezza 2/3, -8.1302, 114.5634)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 5767,0 m); il piano indica 'Blue Corner' (f368ea2e, -8.1302, 114.5634) = keeper
- **Regioni:** Indonesia / Bali · **Paesi:** ID
- **Conflitti attributi:** depth_max range 12 m (>10 m)

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | f368ea2e | Blue Corner | opendivemap | Indonesia / ID | -8.1302, 114.5634 | 0/0 | 0 | 12 | 0 | ★ keeper, ◆ medoide |
| 2 | f0055614 | Blue Corner | scubaboard | Bali / ID | -8.100424, 114.520509 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Blue Corner”↔“Blue Corner” 5766,7 m

### R314 · C-180 · Herbie's Place — diametro 5,72 km, dist 5717,7 m – 5717,7 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Herbie's Place' (225c55ea, scubaspot, fkW 0, verified=false, completezza 2/3, 16.2664, -86.6024999999993)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 5718,0 m); il piano indica 'Herby's Place' (28a1ed5b, 16.315, -86.585) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Islas de la Bahía · **Paesi:** HN

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 225c55ea | Herbie's Place | scubaspot | Islas de la Bahía / HN | 16.2664, -86.6024999999993 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | 28a1ed5b | Herby's Place | scubaboard | Islas de la Bahía / HN | 16.315, -86.585 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Herby's Place”↔“Herbie's Place” 5717,7 m

### R315 · C-39 · Eric's Pinnacle — diametro 5,60 km, dist 5595,1 m – 5595,1 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); paesi diversi (`multiple_countries`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Eric's Pinnacle' (7d4d008f, scubaboard, fkW 0, verified=false, completezza 2/3, 36.612, -121.898)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 5595,0 m); il piano indica 'Eric's Pinnacle' (94e97ec8, 36.645556, -121.944722) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** California · **Paesi:** CA, US

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 7d4d008f | Eric's Pinnacle | scubaboard | California / CA | 36.612, -121.898 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | 94e97ec8 | Eric's Pinnacle | scubaboard | California / US | 36.645556, -121.944722 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Eric's Pinnacle”↔“Eric's Pinnacle” 5595,1 m

### R316 · C-38 · Liberty — diametro 5,58 km, dist 5583,7 m – 5583,7 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Liberty' (173f9356, scuba_guide, fkW 0, verified=true, completezza 3/3, 35.049853, 34.0366)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 5584,0 m); il piano indica 'Liberty' (8f056c6b, 35.0828000000001, 33.990300000002) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Famagusta / Northern Cyprus · **Paesi:** CY

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 173f9356 | Liberty | scuba_guide | Famagusta / CY | 35.049853, 34.0366 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | 8f056c6b | Liberty | scubaspot | Northern Cyprus / CY | 35.0828000000001, 33.990300000002 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Liberty”↔“Liberty” 5583,7 m

### R317 · C-37 · Boss Reef — diametro 5,58 km, dist 5577,0 m – 5577,0 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Boss Reef' (c9e79edf, opendivemap, fkW 0, verified=false, completezza 2/3, 12.0472, -61.7688)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 5577,0 m); il piano indica 'Boss Reef' (c9e79edf, 12.0472, -61.7688) = keeper
- **Regioni:** Grenada / Saint George · **Paesi:** GD
- **Conflitti attributi:** depth_max range 11 m (>10 m)

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | c9e79edf | Boss Reef | opendivemap | Grenada / GD | 12.0472, -61.7688 | 0/0 | 0 | 12 | 0 | ★ keeper, ◆ medoide |
| 2 | 0806bd4f | Boss Reef | scubaboard | Saint George / GD | 12.08, -61.73 | 0/0 | 0 | 12 | 0 | tonda 2dp |

Distanze: “Boss Reef”↔“Boss Reef” 5577,0 m

### R318 · C-288 · Thong Pha Phum yai — diametro 5,55 km, dist 5550,5 m – 5550,5 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 0 · righe 2
- **Keeper suggerito ★:** 'Thong Pha Phum yai' (97a7e584, scubaboard, fkW 0, verified=false, completezza 2/3, 14.953, 98.48815)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 5551,0 m); il piano indica 'Thong Pha Phum' (b2f197cc, 14.912033, 98.517667) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Kanchanaburi · **Paesi:** TH

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 97a7e584 | Thong Pha Phum yai | scubaboard | Kanchanaburi / TH | 14.953, 98.48815 | 0/0 | 0 | 0 | 0 | ★ keeper |
| 2 | b2f197cc | Thong Pha Phum | scubaboard | Kanchanaburi / TH | 14.912033, 98.517667 | 0/0 | 0 | 0 | 0 | ◆ medoide |

Distanze: “Thong Pha Phum”↔“Thong Pha Phum yai” 5550,5 m

### R319 · C-287 · Cayman Salvager (Wreck) — diametro 5,51 km, dist 5514,4 m – 5514,4 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Cayman Salvager (Wreck)' (96564204, scubaspot, fkW 0, verified=false, completezza 2/3, 24.508, -81.7496999999991)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 5514,0 m); il piano indica 'Cayman Salvager (Wreck)' (96564204, 24.508, -81.7496999999991) = keeper
- **Regioni:** Florida · **Paesi:** US

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 96564204 | Cayman Salvager (Wreck) | scubaspot | Florida / US | 24.508, -81.7496999999991 | 0/0 | 0 | 12 | 0 | ★ keeper, ◆ medoide |
| 2 | 963f32ec | Cayman Salvager | scuba_guide | Florida / US | 24.460933, -81.766867 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Cayman Salvager (Wreck)”↔“Cayman Salvager” 5514,4 m

### R320 · C-177 · Marsa Shouni — diametro 5,44 km, dist 5440,0 m – 5440,0 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Marsa Shouni' (6d244af3, scubaspot, fkW 0, verified=false, completezza 2/3, 25.4252000000001, 34.704400000002)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 5440,0 m); il piano indica 'Marsa Shouna' (fcf6b881, 25.46996, 34.68253) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Al Bahr al Ahmar · **Paesi:** EG

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 6d244af3 | Marsa Shouni | scubaspot | Al Bahr al Ahmar / EG | 25.4252000000001, 34.704400000002 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | fcf6b881 | Marsa Shouna | divemap | Al Bahr al Ahmar / EG | 25.46996, 34.68253 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Marsa Shouna”↔“Marsa Shouni” 5440,0 m

### R321 · C-36 · fish spot — diametro 5,42 km, dist 5423,8 m – 5423,8 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`); paesi diversi (`multiple_countries`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'fish spot' (6d7f0b66, opendivemap, fkW 0, verified=false, completezza 2/3, 18.1238, -63.122)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 5424,0 m); il piano indica 'Fish Spot' (c9301429, 18.1403, -63.0736999999982) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** France / St. Martin · **Paesi:** FR, MF
- **Conflitti attributi:** depth_max range 14 m (>10 m)

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 6d7f0b66 | fish spot | opendivemap | France / FR | 18.1238, -63.122 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | c9301429 | Fish Spot | scubaspot | St. Martin / MF | 18.1403, -63.0736999999982 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Fish Spot”↔“fish spot” 5423,8 m

### R322 · C-286 · Aliwal Shoal — diametro 5,40 km, dist 5402,6 m – 5402,6 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Aliwal Shoal' (30f8b6c2, opendivemap, fkW 0, verified=false, completezza 2/3, -30.2491, 30.8276)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 5403,0 m); il piano indica 'Aliwal Shoal Scuba,' (8d02eb0c, -30.205718, 30.802279) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** South Africa / Aliwal Shoal · **Paesi:** ZA

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 30f8b6c2 | Aliwal Shoal | opendivemap | South Africa / ZA | -30.2491, 30.8276 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | 8d02eb0c | Aliwal Shoal Scuba, | wikivoyage | Aliwal Shoal / ZA | -30.205718, 30.802279 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Aliwal Shoal Scuba,”↔“Aliwal Shoal” 5402,6 m

### R323 · C-35 · USS Saratoga — diametro 5,38 km, dist 5378,9 m – 5378,9 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'USS Saratoga' (e477c298, overpass, fkW 0, verified=false, completezza 2/3, 11.5813889, 165.4983334)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 5379,0 m); il piano indica 'USS Saratoga' (e477c298, 11.5813889, 165.4983334) = keeper
- **Regioni:** Ralik Chain / Railik Chain · **Paesi:** MH
- **Conflitti attributi:** depth_max range 21 m (>10 m)

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | e477c298 | USS Saratoga | overpass | Ralik Chain / MH | 11.5813889, 165.4983334 | 0/0 | 0 | 12 | 0 | ★ keeper, ◆ medoide |
| 2 | 3a7d1ee2 | Uss Saratoga | scubaspot | Railik Chain / MH | 11.6129, 165.535800000004 | 0/0 | 0 | 12 | 0 |  |

Distanze: “USS Saratoga”↔“Uss Saratoga” 5378,9 m

### R324 · C-32 · Melasti — diametro 5,30 km, dist 5301,4 m – 5301,4 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Melasti' (8ab27a5a, opendivemap, fkW 0, verified=false, completezza 2/3, -8.3277, 115.636)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 5301,0 m); il piano indica 'Melasti' (8ab27a5a, -8.3277, 115.636) = keeper
- **Regioni:** Indonesia / Bali · **Paesi:** ID

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 8ab27a5a | Melasti | opendivemap | Indonesia / ID | -8.3277, 115.636 | 0/0 | 0 | 12 | 0 | ★ keeper, ◆ medoide |
| 2 | 28d20bd7 | Melasti | divemap | Bali / ID | -8.28984632, 115.60670758 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Melasti”↔“Melasti” 5301,4 m

### R325 · C-175 · Cap Castell — diametro 5,26 km, dist 5261,3 m – 5261,3 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Cap Castell' (8e036829, scubaspot, fkW 0, verified=false, completezza 2/3, 42.4905000000002, 3.13350000000197)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 5261,0 m); il piano indica 'Cap Castell' (8e036829, 42.4905000000002, 3.13350000000197) = keeper
- **Regioni:** Pyrénées-Orientales · **Paesi:** FR

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 8e036829 | Cap Castell | scubaspot | Pyrénées-Orientales / FR | 42.4905000000002, 3.13350000000197 | 0/0 | 0 | 12 | 0 | ★ keeper, ◆ medoide |
| 2 | 665b8bc9 | Cap Canadell | scubaboard | Pyrénées-Orientales / FR | 42.45, 3.166667 | 0/0 | 0 | 12 | 0 | tonda 2dp |

Distanze: “Cap Castell”↔“Cap Canadell” 5261,3 m

### R326 · C-174 · Crystal Rock — diametro 5,25 km, dist 5248,1 m – 5248,1 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Crystal Rock' (6d90f518, scuba_guide, fkW 0, verified=false, completezza 3/3, -8.4, 119.54)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 5248,0 m); il piano indica 'Cristal Rock' (cd992be5, -8.439252, 119.566494) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Nusa Tenggara Timur · **Paesi:** ID

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 6d90f518 | Crystal Rock | scuba_guide | Nusa Tenggara Timur / ID | -8.4, 119.54 | 0/0 | 0 | 12 | 0 | ★ keeper, tonda 2dp |
| 2 | cd992be5 | Cristal Rock | scubaboard | Nusa Tenggara Timur / ID | -8.439252, 119.566494 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Cristal Rock”↔“Crystal Rock” 5248,1 m

### R327 · C-285 · Purple Wall — diametro 5,21 km, dist 5213,7 m – 5213,7 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Purple Wall' (58ae704a, scubaspot, fkW 0, verified=false, completezza 2/3, -16.7944, 179.881400000005)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 5214,0 m); il piano indica 'Purple Wall Taveuni' (e501c657, -16.84, 179.87) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Northern · **Paesi:** FJ

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 58ae704a | Purple Wall | scubaspot | Northern / FJ | -16.7944, 179.881400000005 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | e501c657 | Purple Wall Taveuni | scubaboard | Northern / FJ | -16.84, 179.87 | 0/0 | 0 | 12 | 0 | ◆ medoide, tonda 2dp |

Distanze: “Purple Wall Taveuni”↔“Purple Wall” 5213,7 m

### R328 · C-30 · Mali - Mali — diametro 5,21 km, dist 5207,2 m – 5207,2 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Mali - Mali' (704cf24c, opendivemap, fkW 0, verified=false, completezza 2/3, 7.6539, -81.7003)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 5207,0 m); il piano indica 'Mali - Mali' (704cf24c, 7.6539, -81.7003) = keeper
- **Regioni:** Panama / Veraguas · **Paesi:** PA

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 704cf24c | Mali - Mali | opendivemap | Panama / PA | 7.6539, -81.7003 | 0/0 | 0 | 12 | 0 | ★ keeper, ◆ medoide |
| 2 | 695f9b1c | Mali-Mali | scubaspot | Veraguas / PA | 7.69370000000005, -81.6753999999991 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Mali - Mali”↔“Mali-Mali” 5207,2 m

### R329 · C-173 · MV Shakem, wreck — diametro 5,19 km, dist 5188,9 m – 5188,9 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'MV Shakem, wreck' (6195b24f, opendivemap, fkW 0, verified=false, completezza 2/3, 12.0318, -61.7864)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 5189,0 m); il piano indica 'MV Shakem, wreck' (6195b24f, 12.0318, -61.7864) = keeper
- **Regioni:** Grenada / Saint George · **Paesi:** GD

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 6195b24f | MV Shakem, wreck | opendivemap | Grenada / GD | 12.0318, -61.7864 | 0/0 | 0 | 12 | 0 | ★ keeper, ◆ medoide |
| 2 | 5996b2bd | Shakem Wreck | scubaboard | Saint George / GD | 12.055, -61.745 | 0/0 | 0 | 12 | 0 |  |

Distanze: “MV Shakem, wreck”↔“Shakem Wreck” 5188,9 m

### R330 · C-26 · Chun Zumbul Deep — diametro 5,10 km, dist 5101,4 m – 5101,4 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Chun Zumbul Deep' (10944c72, opendivemap, fkW 0, verified=false, completezza 2/3, 20.6358, -87.044)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 5101,0 m); il piano indica 'Chun-Zumbul Deep' (233aa38e, 20.6431, -86.9955999999994) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Mexico / Quintana Roo · **Paesi:** MX

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 10944c72 | Chun Zumbul Deep | opendivemap | Mexico / MX | 20.6358, -87.044 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | 233aa38e | Chun-Zumbul Deep | scubaspot | Quintana Roo / MX | 20.6431, -86.9955999999994 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Chun-Zumbul Deep”↔“Chun Zumbul Deep” 5101,4 m

### R331 · C-171 · Marty's Wall — diametro 5,03 km, dist 5030,3 m – 5030,3 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Marty's Wall' (0ab8d24a, dive_site, fkW 0, verified=false, completezza 2/3, 19.3606683051184, -81.3983380794525)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 5030,0 m); il piano indica 'Martin's Wall' (d57e9bda, 19.4016779951846, -81.3780927658081) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Cayman Islands · **Paesi:** KY

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 0ab8d24a | Marty's Wall | dive_site | Cayman Islands / KY | 19.3606683051184, -81.3983380794525 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | d57e9bda | Martin's Wall | dive_site | Cayman Islands / KY | 19.4016779951846, -81.3780927658081 | 0/0 | 0 | 12 | 0 | ◆ medoide |

Distanze: “Martin's Wall”↔“Marty's Wall” 5030,3 m

### R332 · C-283 · Flamingo Bay Wall — diametro 5,02 km, dist 5015,1 m – 5015,1 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`); regioni diverse (stringhe) (`multiple_regions`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Flamingo Bay Wall' (9313c567, opendivemap, fkW 0, verified=false, completezza 2/3, 12.095, -61.7569)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 5015,0 m); il piano indica 'Flamingo Bay' (ecead18a, 12.05, -61.76) ≠ keeper — la coordinata va comunque scelta a mano
- **Regioni:** Grenada / Saint George · **Paesi:** GD
- **Conflitti attributi:** depth_max range 12 m (>10 m)

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 9313c567 | Flamingo Bay Wall | opendivemap | Grenada / GD | 12.095, -61.7569 | 0/0 | 0 | 12 | 0 | ★ keeper |
| 2 | ecead18a | Flamingo Bay | scubaboard | Saint George / GD | 12.05, -61.76 | 0/0 | 0 | 12 | 0 | ◆ medoide, tonda 2dp |

Distanze: “Flamingo Bay”↔“Flamingo Bay Wall” 5015,1 m

### R333 · C-170 · Pharaon's Island — diametro 5,00 km, dist 5002,5 m – 5002,5 m

- **Motivo REVIEW:** diametro >5 km senza eccezione nome-esatto (`diameter_gt5km_no_exact_name_exception`); nome non identico per tutte le righe (variante/typo) (`not_all_exact_norm`); regioni diverse (stringhe) (`multiple_regions`); paesi diversi (`multiple_countries`)
- **FK totali cluster:** fkW 0 · sightings 0 · dive_logs 0 · stats 0 · climate 24 · righe 2
- **Keeper suggerito ★:** 'Pharaon's Island' (3c76bbfc, scubaspot, fkW 0, verified=false, completezza 2/3, 29.4770000000001, 34.9024000000021)
- **Medoide ◆:** pari merito su 2 righe (somma = diametro per entrambe, 5003,0 m); il piano indica 'Pharaon's Island' (3c76bbfc, 29.4770000000001, 34.9024000000021) = keeper
- **Regioni:** HaDarom / Janub Sina' · **Paesi:** IL, EG

| # | ID breve | Nome | Fonte | Regione /CC | Coordinate | Sight/log | Stats | Clim | fkW | Flag |
|---:|---|---|---|---|---|---:|---:|---:|---:|---|
| 1 | 3c76bbfc | Pharaon's Island | scubaspot | HaDarom / IL | 29.4770000000001, 34.9024000000021 | 0/0 | 0 | 12 | 0 | ★ keeper, ◆ medoide |
| 2 | 09ddfb87 | Pharaoh's Island | scuba_guide | Janub Sina' / EG | 29.4575, 34.855833 | 0/0 | 0 | 12 | 0 |  |

Distanze: “Pharaon's Island”↔“Pharaoh's Island” 5002,5 m

## 5. Note metodologiche e limiti di questa lista

- Sola lettura: nessun merge, nessuna scrittura al DB, nessuna modifica al piano JSON. Unico file scritto nel repo: `REDESIGN/dedupe-review-list.md`. Branch invariata (redesign-airbnb).
- Ordinamento per fkW totale: i cluster a fkW 0 (la maggioranza) sono in coda, ordinati tra loro per sightings (0) e poi diametro decrescente; per quelli la decisione e puramente nomenclatura/coordinata.
- Coordinate tonde a 2 dp = tipico geocodifica da centroide di destinazione (~1 km di precisione): segnalate per riga ma non usate per escludere (il piano le riporta in `coord_risk_gt2km`).
- Monad: la riga Thresher non e in alcun cluster (e una coppia REVIEW prefisso-descrittore) e NON compare in §4; Kimud/Kemud invece e un cluster REVIEW vero (C-152) e compare anche in §4 ordinato per impatto (fkW 0, quindi in coda).
- Per le coppie demoted (§1b) non sono elencate tutte le 3.942 coppie: per motivo (9 motivi), conteggi e 2 esempi piu vicini. La lista completa resta nel JSON (`review_pairs`).
