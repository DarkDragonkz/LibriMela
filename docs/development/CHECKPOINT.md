# CHECKPOINT — LibriMela 4

Aggiornato: 12/12/2026. Ultima release: **4.10.14** (tag `v4.10.14` su `main`), release di prova chiesta
dall'utente per il Kindle: lampi dei fumetti a colori (una volta per pagina e per riquadro, con ogni
profilo), «Apri Tascabile» da un libro (UI API MINOR 6, `available()`), barra in basso sopra Esplora
di Tascabile. Elenco delle release: `gh release list`; novità: `CHANGELOG.md`.

## Prove sul Kindle

Una riga per ogni prova che l'utente comunica in chat («provata la X, ok» oppure il problema).

| Versione | Data | Esito |
|---|---|---|
| 4.0.0-alpha.13 | 07/12/2026 | installata via MTP; le correzioni 4.0.1 e 4.1.1 vengono dalle prove dell'utente su questa |
| release 4.x successive (versioni esatte non registrate) | fino all'08/12/2026 | ok: l'utente riferisce di averle provate senza problemi da segnalare |
| non indicata | 08/12/2026 | foto della Libreria: «tutto un po' sfocato con una patina». Nell'emulatore le miniature in cache erano 90×135 px, ingrandite fino a 353 px: corretto nella 4.10.12. Il resto (grigi chiari) è lo stile Mela: punto 6 di `NEXT_TASKS.md` |
| non indicata | 08/12/2026 | problema: Altro › «Spegni, riavvia, sospendi» › «Esci da KOReader» non fa nulla. Riprodotto nell'emulatore; corretto nella 4.10.11 (`Controls.finishExit`), non ancora riprovato sul Kindle |

## Test

| Suite | Risultato alla 4.10.14 |
|---|---|
| 3.x (`tools/test_librimela.lua`) | 420/420 |
| 4.x (`tools/test_standalone.lua`) | 1096/1096 |
| Sintassi e globali (`tools/luacheck_syntax.py`) | 50 file, 0 errori |
| luacheck (`src`, `tools`) | 0 avvisi |
| Emulatore, aggiornamento in-app 4.10.13 → 4.10.14 (E-3) | ok il 12/12: trovata la 4.10.14 con le note della release, SHA-256 verificato, riavvio (codice 85); dopo il riavvio statistiche (righe e somma delle durate), `history.lua`, file `.sdr` e altre impostazioni identici; in `librimela.lua` cambiano solo `last_start`, `last_update_check` e `update_last`. Installazione temporanea, non `~/koreader`, cancellata dopo. Limite della prova: il plugin delle statistiche di KOReader non partiva sul database di prova sintetico (`user_version` 0, senza la vista `page_stat`: «no such table: page_stat»). Con un database creato da KOReader (profilo di prova, `user_version` 20221111, vista `page_stat`) l'errore non c'è. Il database resta identico |
| Pacchetto riproducibile 4.10.14 | ok: lo ZIP costruito da un clone LF in WSL ha gli stessi SHA-256 degli asset della release (`bcd960fc…`, `691317d3…`) |

A ogni push la CI (`ci.yml`) esegue luacheck, sintassi, i due test, il pacchetto e il controllo
dei metodi di KOReader agganciati; `release.yml` gira solo sui tag `v*.*.*`. Livelli di prova (test, emulatore,
Kindle) e dove sono stati fatti finora: `docs/08-matrice-compatibilita.md`; diari delle prove
fino alla 4.10.10 in `docs/archivio/` (`TEST_RESULTS.md`, `FINAL_TEST_REPORT.md`).

## Dove riprendere

`NEXT_TASKS.md`. Ambiente dell'emulatore ricreato il 09/12/2026 (punto 3).
