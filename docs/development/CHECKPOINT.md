# CHECKPOINT — LibriMela 4.0

Aggiornato: 06/12/2026, Milestone A e B (B1–B3) completate, Milestone C al passo C1+C2.

## Stato

| Voce | Valore |
|---|---|
| Branch | `feature/librimela-4-standalone` (da `main` @ `ed94d5c`, 3.4.2) |
| Commit di riferimento | vedi `git log -1` |
| Versione | `4.0.0-alpha.5` (`_meta.lua`, `main.lua`, `tools/build.py`) |
| Ultimo incremento | C1+C2 — Content Provider API + fornitore Tascabile (ramo locale di Tascabile) |
| Ultima build | `dist/LibriMela-v4.0.0-alpha.5.zip` (5190 KiB, senza `docs/development`) |
| SHA-256 | `fdbf3811ba9c84d5819dac99f3b319126eb8d08dc88e1e58730e6afef13abb0b` (`dist/…zip.sha256`) |
| Aggiornamento in-app | `dist/librimela-update-v4.0.0-alpha.5.zip` (+ `.sha256`) |
| Build precedenti | alpha.4 (B3, SHA `dce0221e…`), alpha.3 (B2), alpha.2 (B1), alpha.1 (A) |
| Tascabile | ramo locale `feature/librimela-content` in `../tasc` (`b9d9f94`, `cad38ac` su v0.11.1 `539f1c3`), **non pubblicato** |

`dist/` è ignorata da git: si rigenera con `python -I tools/build.py`.

## Moduli 4.0 (`librimela/standalone/`)

router · data · widgets · nav · home · library · glue — vedi `ARCHITECTURE.md`.
`librimela/content/registry.lua` — Content Provider API 1, vedi `CONTENT_API.md`.
Modificati della 3.x: `main.lua` (init FileManager, azione Dispatcher, menu, versione,
elenco moduli), `settings.lua` (3 chiavi), `updater.lua` (semver prerelease),
`tools/build.py` (prerelease, niente `docs/development` nel pacchetto), `tools/run_tests.py`.

## Funziona (verificato nell'emulatore)

- Modalità native / standalone / simpleui (LibriMela > Home e interfaccia), avvio nella
  Home, guardia d'avvio, ritorno al nativo.
- Home: stato, minuti di oggi, giorni di fila, obiettivo (se scelto), Continua a leggere,
  scaffale Recenti · Da leggere · Aggiunti (capitoli di Tascabile esclusi), barra Home ·
  Libreria · Esplora · Cerca · Altro.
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
- Con il Tascabile del ramo: serie come voci singole in Home (Recenti), Libreria, Cerca;
  didascalia «Cap. N · x%»; tocco → scheda della serie sopra la Home; indietro → Home
  aggiornata da `changed()`; pressione → azioni di Tascabile; riga «Cerca nelle fonti».

## Manca / problemi noti

- Il Tascabile pubblicato (v0.11.1) non si registra: servono il ramo
  `feature/librimela-content` e una sua release (decisione dell'utente). Senza, vale il
  ripiego D14 (solo scaffali Da leggere/Aggiunti).
- Non provati nell'emulatore (richiedono la rete): lettura di un capitolo dalla voce
  («Riprendi») con ritorno, «Cerca nelle fonti di Tascabile».
- Profilo dell'emulatore: `simpleui_library.lua` del ramo installato nella copia di
  Tascabile; originale in `~/koreader-dev/backup/tascabile.koplugin-pre-lm-content`.
- Libreria: niente vista elenco (solo griglia), niente ordine per autore, niente
  raggruppamento per serie/autori; la ricerca non guarda dentro il testo dei libri.
- Stato «Da leggere» = mai aperto (`new`); i libri abbandonati compaiono solo in «Ogni stato».
- Esclusione dei capitoli di Tascabile solo per cartella di download (provvisoria, D14).
- Nessuna prova su Kindle reale né in risoluzione Paperwhite.

## Test

- `test_librimela.lua` 279/279 · `test_standalone.lua` 126/126 · Tascabile 169 + 2 noti su Windows · sintassi 27 file OK.
- Emulatore: `TEST_RESULTS.md` (prove A1–A13, B1–B6, B2.1–B2.8, B3.1–B3.6, C.1–C.7).

## Prossimo task preciso

Decisione dell'utente: pubblicare il ramo di Tascabile (release 0.12.0?) per provare
l'alpha.5 sul Kindle. Poi, in LibriMela: filtro «disponibili offline» (`offline`),
ritorno dalla lettura di un capitolo alla schermata di partenza (C3), B2-bis (elenco,
ordine per autore). Vedi `NEXT_TASKS.md`.
