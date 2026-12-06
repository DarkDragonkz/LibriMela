# CHECKPOINT — LibriMela 4.0

Aggiornato: 06/12/2026, Milestone A completata, Milestone B al passo B1.

## Stato

| Voce | Valore |
|---|---|
| Branch | `feature/librimela-4-standalone` (da `main` @ `ed94d5c`, 3.4.2) |
| Commit di riferimento | vedi `git log -1` |
| Versione | `4.0.0-alpha.2` (`_meta.lua`, `main.lua`, `tools/build.py`) |
| Ultimo incremento | B1 — Libreria LibriMela (griglia, filtri, ordine, pagine, ritorno) |
| Ultima build | `dist/LibriMela-v4.0.0-alpha.2.zip` (5182 KiB, senza `docs/development`) |
| SHA-256 | `d914b3092b1875354bf839c6161846520fec5d03727771f1b5b5144e98115c21` (`dist/…zip.sha256`) |
| Aggiornamento in-app | `dist/librimela-update-v4.0.0-alpha.2.zip` (+ `.sha256`) |
| Build precedente | alpha.1 (solo Milestone A) |

`dist/` è ignorata da git: si rigenera con `python -I tools/build.py`.

## Moduli 4.0 (`librimela/standalone/`)

router · data · widgets · nav · home · library · glue — vedi `ARCHITECTURE.md`.
Modificati della 3.x: `main.lua` (init FileManager, azione Dispatcher, menu, versione,
elenco moduli), `settings.lua` (3 chiavi), `updater.lua` (semver prerelease),
`tools/build.py` (prerelease, niente `docs/development` nel pacchetto), `tools/run_tests.py`.

## Funziona (verificato nell'emulatore)

- Modalità native / standalone / simpleui (LibriMela > Home e interfaccia), avvio nella
  Home, guardia d'avvio, ritorno al nativo.
- Home: stato, minuti di oggi, giorni di fila, obiettivo (se scelto), Continua a leggere,
  Recenti, barra Home · Libreria · Esplora · Cerca · Altro.
- Libreria: libri della cartella home (ricorsiva, max 3000 file), griglia paginata,
  filtri Tutti/Libri/Fumetti/PDF, ordine Recenti/Titolo/Aggiunti, frecce e swipe.
- Libro aperto da Home o Libreria → chiusura → stessa schermata (pagina, filtro, ordine);
  avanzamento salvato.
- Altro: impostazioni, cronologia, raccolte, file manager nativo, ⏻, ritorno al nativo.
- Copertine mancanti indicizzate in background (Cover Browser).

## Manca / problemi noti

- Capitoli di Tascabile mostrati per file nella Home (nome = hash, duplicati «(2)»):
  Content Provider API (Milestone C).
- Capitolo aperto da Tascabile → si torna alla Home, non alla schermata di Tascabile.
- Libreria: niente elenco (solo griglia), niente filtri per stato (in lettura/terminati/da
  leggere), niente ricerca locale propria (Cerca = FileSearcher nativo), niente serie/autori.
- Home: «Da leggere» e «Aggiunti di recente» non ancora presenti.
- Nessuna prova su Kindle reale né in risoluzione Paperwhite.

## Test

- `test_librimela.lua` 279/279 · `test_standalone.lua` 66/66 · sintassi 27 file OK.
- Emulatore: `TEST_RESULTS.md` (prove A1–A13, B1–B6).

## Prossimo task preciso

B2: filtri per stato nella Libreria (In lettura · Terminati · Da leggere, da
`BookList.getBookStatus`) calcolati solo sulla pagina? No: sullo stato in cache di
BookList per tutti gli elementi filtrati (sidecar letto una volta). Poi B3 (ricerca
locale per titolo/autore). Vedi `NEXT_TASKS.md`.
