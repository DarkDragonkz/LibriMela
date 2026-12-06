# CHECKPOINT — LibriMela 4.0

Aggiornato: 06/12/2026, Milestone A completata, Milestone B al passo B2.

## Stato

| Voce | Valore |
|---|---|
| Branch | `feature/librimela-4-standalone` (da `main` @ `ed94d5c`, 3.4.2) |
| Commit di riferimento | vedi `git log -1` |
| Versione | `4.0.0-alpha.3` (`_meta.lua`, `main.lua`, `tools/build.py`) |
| Ultimo incremento | B2 — Libreria: filtri per stato, ricerca locale, scheda Cerca |
| Ultima build | `dist/LibriMela-v4.0.0-alpha.3.zip` (5183 KiB, senza `docs/development`) |
| SHA-256 | `227f2b21d083fbebae40da4d0f763f13ce9c70d141fc2d96910af028ec7e3e52` (`dist/…zip.sha256`) |
| Aggiornamento in-app | `dist/librimela-update-v4.0.0-alpha.3.zip` (+ `.sha256`) |
| Build precedenti | alpha.2 (B1, SHA `d914b309…`), alpha.1 (Milestone A) |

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
  filtri Tutti/Libri/Fumetti/PDF, ordine Recenti/Titolo/Aggiunti, frecce e swipe;
  filtri per stato (Ogni stato/In lettura/Da leggere/Terminati), ricerca locale per
  titolo/autore (senza accenti né maiuscole), sempre 2 righe per pagina.
- Scheda Cerca (da Home o Libreria) → Libreria + dialogo; «Nei file (KOReader)» →
  FileSearcher nativo con la stessa query.
- Libro aperto da Home o Libreria → chiusura → stessa schermata (pagina, filtro, ordine);
  avanzamento salvato.
- Altro: impostazioni, cronologia, raccolte, file manager nativo, ⏻, ritorno al nativo.
- Copertine mancanti indicizzate in background (Cover Browser).

## Manca / problemi noti

- Capitoli di Tascabile mostrati per file nella Home (nome = hash, duplicati «(2)»):
  Content Provider API (Milestone C).
- Capitolo aperto da Tascabile → si torna alla Home, non alla schermata di Tascabile.
- Libreria: niente vista elenco (solo griglia), niente ordine per autore, niente
  raggruppamento per serie/autori; la ricerca non guarda dentro il testo dei libri.
- Stato «Da leggere» = mai aperto (`new`); i libri abbandonati compaiono solo in «Ogni stato».
- Home: «Da leggere» e «Aggiunti di recente» non ancora presenti.
- Nessuna prova su Kindle reale né in risoluzione Paperwhite.

## Test

- `test_librimela.lua` 279/279 · `test_standalone.lua` 79/79 · sintassi 27 file OK.
- Emulatore: `TEST_RESULTS.md` (prove A1–A13, B1–B6, B2.1–B2.8).

## Prossimo task preciso

B3 — Home: sezione «Da leggere» (status `new`, ordinati per aggiunta) sotto i Recenti,
solo se c'è spazio; poi vista elenco e ordine per autore nella Libreria (B2-bis).
Vedi `NEXT_TASKS.md`.
