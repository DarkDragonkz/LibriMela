# CHECKPOINT — LibriMela 4

Aggiornato: 12/12/2026. Ultima release: **4.10.16** (tag `v4.10.16` su `main`), release di prova del
gruppo 4 (coerenza dell'interfaccia): schermate in orizzontale sopra la barra, «Ordina e filtra» con
«Azzera i filtri» in cima, «Da leggere» ed «Elimina…» tra le azioni del libro (dialoghi di KOReader),
menu in basso del PDF in orizzontale che scorre, «Home» sempre Home, «min oggi» uguale, note del
dialogo di aggiornamento che si fermano dopo «Da provare sul Kindle». Elenco delle release:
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

| Suite | Risultato alla 4.10.16 |
|---|---|
| 3.x (`tools/test_librimela.lua`) | 465/465 |
| 4.x (`tools/test_standalone.lua`) | 1142/1142 |
| Sintassi e globali (`tools/luacheck_syntax.py`) | 50 file, 0 errori |
| luacheck (`src`, `tools`) | 0 avvisi |
| Emulatore, aggiornamento in-app 4.10.15 → 4.10.16 (E-3) | ok il 12/12: trovata la 4.10.16 con le note della release, SHA-256 verificato, riavvio (codice 85); la cartella del plugin è sostituita e la vecchia resta come `librimela.koplugin.old`. Database delle statistiche creato da KOReader (copia del profilo di prova, journal WAL). Dopo il riavvio statistiche (righe e somma delle durate), `history.lua` e file `.sdr` identici; cambia `librimela.lua`, KOReader crea i suoi file di impostazioni (`hotkeys.lua`, `vocabulary_builder.sqlite3`). Aperto un libro, il plugin delle statistiche scrive le sue righe (da 2 a 4, durata da 62 a 136 s, `integrity_check` ok), nessun ERROR nel log. Il dialogo della 4.10.15 mostra ancora una voce delle modifiche dopo «Da provare sul Kindle»: la correzione dell'estratto vale dagli aggiornamenti offerti dalla 4.10.16. Installazione temporanea, non `~/koreader`, cancellata dopo |
| Pacchetto riproducibile 4.10.16 | ok: lo ZIP costruito da un clone LF in WSL ha gli stessi SHA-256 degli asset della release (`9d6bdaed…`, `aadaf6a9…`) |
| Emulatore, schermate del gruppo 4 | prima (4.10.15) e dopo su Colorsoft e Paperwhite, verticale e orizzontale; «Da leggere» ed «Elimina…» provati su copie di libri di prova. Non provato sul Kindle fisico |

A ogni push la CI (`ci.yml`) esegue luacheck, sintassi, i due test, il pacchetto e il controllo
dei metodi di KOReader agganciati; `release.yml` gira solo sui tag `v*.*.*`. Livelli di prova (test, emulatore,
Kindle) e dove sono stati fatti finora: `docs/08-matrice-compatibilita.md`; diari delle prove
fino alla 4.10.10 in `docs/archivio/` (`TEST_RESULTS.md`, `FINAL_TEST_REPORT.md`).

## Dove riprendere

`NEXT_TASKS.md`. Ambiente dell'emulatore ricreato il 09/12/2026 (punto 3).
