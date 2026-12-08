# CHECKPOINT — LibriMela 4

Aggiornato: 08/12/2026. Ultima release: **4.10.10** (tag sul commit `3ad6aff` di `main`); dopo,
solo documentazione. Elenco delle release: `gh release list`; novità: `CHANGELOG.md`.

## Prove sul Kindle

Una riga per ogni prova che l'utente comunica in chat («provata la X, ok» oppure il problema).

| Versione | Data | Esito |
|---|---|---|
| 4.0.0-alpha.13 | 07/12/2026 | installata via MTP; le correzioni 4.0.1 e 4.1.1 vengono dalle prove dell'utente su questa |
| release 4.x successive (versioni esatte non registrate) | fino all'08/12/2026 | ok: l'utente riferisce di averle provate senza problemi da segnalare |
| non indicata | 08/12/2026 | problema: Altro › «Spegni, riavvia, sospendi» › «Esci da KOReader» non fa nulla. Riprodotto nell'emulatore; corretto su `main` (`Controls.finishExit`), non ancora pubblicato né riprovato sul Kindle |

## Test

| Suite | Risultato alla 4.10.10 |
|---|---|
| 3.x (`tools/test_librimela.lua`) | 394/394 |
| 4.x (`tools/test_standalone.lua`) | 1070/1070 |
| Sintassi e globali (`tools/luacheck_syntax.py`) | 49 file, 0 errori |
| luacheck (`src`, `tools`) | 0 avvisi |

La CI (`ci.yml`, `release.yml`) esegue tutto a ogni push. Livelli di prova (test, emulatore,
Kindle) e dove sono stati fatti finora: `docs/08-matrice-compatibilita.md`; diari delle prove
fino alla 4.10.10 in `docs/archivio/` (`TEST_RESULTS.md`, `FINAL_TEST_REPORT.md`).

## Dove riprendere

`NEXT_TASKS.md`. L'ambiente dell'emulatore va ricreato prima della prossima prova visiva (punto 3).
