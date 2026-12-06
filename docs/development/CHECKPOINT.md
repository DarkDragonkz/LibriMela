# CHECKPOINT — LibriMela 4.0

Aggiornato: 06/12/2026, Milestone A completata, Milestone B al passo B3.

## Stato

| Voce | Valore |
|---|---|
| Branch | `feature/librimela-4-standalone` (da `main` @ `ed94d5c`, 3.4.2) |
| Commit di riferimento | vedi `git log -1` |
| Versione | `4.0.0-alpha.4` (`_meta.lua`, `main.lua`, `tools/build.py`) |
| Ultimo incremento | B3 — Home: scaffale Recenti · Da leggere · Aggiunti |
| Ultima build | `dist/LibriMela-v4.0.0-alpha.4.zip` (5185 KiB, senza `docs/development`) |
| SHA-256 | `dce0221e3caf710eb7bcb1493e3c35923d37afc2596e8c2317fd24a06b871c8f` (`dist/…zip.sha256`) |
| Aggiornamento in-app | `dist/librimela-update-v4.0.0-alpha.4.zip` (+ `.sha256`) |
| Build precedenti | alpha.3 (B2, SHA `227f2b21…`), alpha.2 (B1), alpha.1 (Milestone A) |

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

## Manca / problemi noti

- Capitoli di Tascabile mostrati per file nella Home (nome = hash, duplicati «(2)»):
  Content Provider API (Milestone C).
- Capitolo aperto da Tascabile → si torna alla Home, non alla schermata di Tascabile.
- Libreria: niente vista elenco (solo griglia), niente ordine per autore, niente
  raggruppamento per serie/autori; la ricerca non guarda dentro il testo dei libri.
- Stato «Da leggere» = mai aperto (`new`); i libri abbandonati compaiono solo in «Ogni stato».
- Esclusione dei capitoli di Tascabile solo per cartella di download (provvisoria, D14).
- Nessuna prova su Kindle reale né in risoluzione Paperwhite.

## Test

- `test_librimela.lua` 279/279 · `test_standalone.lua` 91/91 · sintassi 27 file OK.
- Emulatore: `TEST_RESULTS.md` (prove A1–A13, B1–B6, B2.1–B2.8, B3.1–B3.6).

## Prossimo task preciso

C1 — Content Provider API (`librimela/content/registry.lua`, `CONTENT_API.md`), poi C2
adattatore Tascabile in un ramo di Tascabile. In alternativa B2-bis (vista elenco, ordine
per autore). Vedi `NEXT_TASKS.md`.
