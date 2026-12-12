# CHECKPOINT — LibriMela 4

Aggiornato: 12/12/2026. Ultima release: **4.10.18** (tag `v4.10.18` su `main`), gruppo 5 blocco A
(dati, salvataggi ed errori): chi fallisce lo dice all'utente e lo scrive nel log, nessun avviso di
riuscita dopo un fallimento. Temi fermi con LibriMela spento, Home di SimpleUI rimessa com'era se
l'applicazione fallisce, alias delle statistiche potati, una sola scrittura di `librimela.lua`
all'avvio. La 4.10.17 era la release correttiva di «Da leggere». Elenco delle release:
`gh release list`; novità: `CHANGELOG.md`.

## Prove sul Kindle

Una riga per ogni prova che l'utente comunica in chat («provata la X, ok» oppure il problema).

| Versione | Data | Esito |
|---|---|---|
| 4.0.0-alpha.13 | 07/12/2026 | installata via MTP; le correzioni 4.0.1 e 4.1.1 vengono dalle prove dell'utente su questa |
| release 4.x successive (versioni esatte non registrate) | fino all'08/12/2026 | ok: l'utente riferisce di averle provate senza problemi da segnalare |
| non indicata | 08/12/2026 | foto della Libreria: «tutto un po' sfocato con una patina». Nell'emulatore le miniature in cache erano 90×135 px, ingrandite fino a 353 px: corretto nella 4.10.12. Il resto (grigi chiari) è lo stile Mela: punto 6 di `NEXT_TASKS.md` |
| non indicata | 08/12/2026 | problema: Altro › «Spegni, riavvia, sospendi» › «Esci da KOReader» non fa nulla. Riprodotto nell'emulatore; corretto nella 4.10.11 (`Controls.finishExit`), non ancora riprovato sul Kindle |

## Test

| Suite | Risultato alla 4.10.18 |
|---|---|
| 3.x (`tools/test_librimela.lua`) | 486/486 |
| 4.x (`tools/test_standalone.lua`) | 1174/1174 |
| Sintassi e globali (`tools/luacheck_syntax.py`) | 50 file, 0 errori |
| luacheck (`src`, `tools`) | 0 avvisi |
| Emulatore, aggiornamento in-app 4.10.17 → 4.10.18 (E-3) | ok il 12/12: trovata la 4.10.18 con le note della release, SHA-256 verificato, riavvio (il log dice «exit code: 85»). Dopo il riavvio statistiche (righe e somma delle durate), `history.lua` e file `.sdr` identici; cambia solo `librimela.lua`. Aperto un libro, il plugin delle statistiche scrive le sue righe (da 2 a 3, durata da 62 a 72 s, `integrity_check` ok), nessun ERROR nel log. Installazione temporanea, non `~/koreader`, cancellata dopo |
| Emulatore, «Da leggere» (4.10.17) | ok il 12/12 su una copia di prova con un'evidenziazione: nel sidecar cambia solo `status` («reading» → «new»), il libro passa nello scaffale «Da leggere» della Home, riaperto ha pagina ed evidenziazione e torna «reading» |
| Pacchetto riproducibile 4.10.18 | ok: lo ZIP costruito da un clone LF in WSL ha gli stessi SHA-256 degli asset della release (`1c851a78…`, `cf5bb181…`) |
| Emulatore, schermate del gruppo 4 | prima (4.10.15) e dopo su Colorsoft e Paperwhite, verticale e orizzontale; «Da leggere» ed «Elimina…» provati su copie di libri di prova. Non provato sul Kindle fisico |

A ogni push la CI (`ci.yml`) esegue luacheck, sintassi, i due test, il pacchetto e il controllo
dei metodi di KOReader agganciati; `release.yml` gira solo sui tag `v*.*.*`. Livelli di prova (test, emulatore,
Kindle) e dove sono stati fatti finora: `docs/08-matrice-compatibilita.md`; diari delle prove
fino alla 4.10.10 in `docs/archivio/` (`TEST_RESULTS.md`, `FINAL_TEST_REPORT.md`).

## Dove riprendere

`NEXT_TASKS.md`. Ambiente dell'emulatore ricreato il 09/12/2026 (punto 3).
