# CHECKPOINT — LibriMela 4.0

Aggiornato: 06/12/2026, fine Milestone A.

## Stato

| Voce | Valore |
|---|---|
| Branch | `feature/librimela-4-standalone` (da `main` @ `ed94d5c`, 3.4.2) |
| Commit di riferimento | vedi `git log -1` (Milestone A: Home autonoma) |
| Versione | `4.0.0-alpha.1` (`_meta.lua`, `main.lua`, `tools/build.py`) |
| Ultimo incremento | Milestone A — Standalone Core: completata e provata nell'emulatore |
| Ultima build | `dist/LibriMela-v4.0.0-alpha.1.zip` (6978 KiB) |
| SHA-256 | `741f9dc34712c3a146a470e6a05f47b942b2ace66bed26ebae14dbc52614568a` (`dist/…zip.sha256`) |
| Aggiornamento in-app | `dist/librimela-update-v4.0.0-alpha.1.zip` (+ `.sha256`) |

`dist/` è ignorata da git: la build si rigenera con `python -I tools/build.py`.

## File nuovi o modificati (Milestone A)

- nuovi: `librimela/standalone/{router,data,widgets,home,glue}.lua`,
  `icons/lm-{home,library,explore,more}.svg`, `tools/test_standalone.lua`,
  `docs/development/*`, `CLAUDE.md`
- modificati: `main.lua` (init FileManager, azione Dispatcher, voce di menu, versione),
  `librimela/settings.lua` (3 chiavi), `librimela/updater.lua` (semver dei prerelease),
  `_meta.lua`, `tools/build.py`, `tools/run_tests.py`, `tools/test_librimela.lua` (menu 13 voci)

## Funziona (verificato)

- Modalità `ui_mode`: native (predefinita) / standalone / simpleui, dal menu
  LibriMela > Home e interfaccia.
- Avvio diretto nella Home (opzione), guardia d'avvio (se la Home non finisce di aprirsi,
  al riavvio successivo libreria nativa una volta).
- Home: barra di stato, «Home» + minuti di oggi + giorni di fila (statistics.sqlite3),
  anello obiettivo (se impostato), Continua a leggere (2 schede), Recenti (copertine),
  barra Home · Libreria · Esplora (solo con Tascabile) · Cerca · Altro.
- Apertura libro dalla Home, chiusura con ✕ dei controlli → ritorno alla Home,
  avanzamento salvato (sidecar verificato).
- Libreria → FileManager nativo nella cartella home; icona casa → Home.
- Altro: impostazioni KOReader, cronologia, raccolte, file manager, ⏻, torna al nativo.
- Copertine mancanti indicizzate in background dal Cover Browser, Home ridisegnata una volta.
- Senza SimpleUI attivo. Con SimpleUI attivo la Home autonoma non parte (avviso una volta).

## Manca / problemi noti

- Capitoli di Tascabile mostrati per file (titolo = hash del CBZ, duplicati «(2)»):
  serve la Content Provider API (Milestone C).
- Capitolo aperto da Tascabile → alla chiusura si torna alla Home, non a Tascabile.
- «Da leggere» e «Aggiunti di recente» non ancora presenti (Milestone B).
- Nessuna prova su Kindle reale, né in risoluzione Paperwhite.
- Orologio della barra di stato aggiornato solo a ogni ridisegno/ripresa.

## Test

- `test_librimela.lua`: 279/279; `test_standalone.lua`: 51/51; sintassi 25 file OK.
- Emulatore (Colorsoft 1272×1696, copia del Kindle): vedi `TEST_RESULTS.md`.

## Prossimo task preciso

Milestone B, primo passo: schermata «Libreria» di LibriMela (griglia di copertine
paginata da BookInfoManager + cartella home), dietro la scheda Libreria, con il
FileManager nativo ancora raggiungibile da Altro. Vedi `NEXT_TASKS.md`.
