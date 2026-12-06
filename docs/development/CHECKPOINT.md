# CHECKPOINT — LibriMela 4.0

Aggiornato: 06/12/2026, Milestone A e B completate, C al passo C1+C2, D al passo D1 (Reading Insights).

## Stato

| Voce | Valore |
|---|---|
| Branch | `feature/librimela-4-standalone` (da `main` @ `ed94d5c`, 3.4.2) |
| Commit di riferimento | vedi `git log -1` |
| Versione | `4.0.0-alpha.7` (`_meta.lua`, `main.lua`, `tools/build.py`) |
| Ultimo incremento | D1 — schermata «Lettura»: oggi/7 giorni/giorni di fila, barre, calendario 12 settimane, più letti, mese/anno |
| Ultima build | `dist/LibriMela-v4.0.0-alpha.7.zip` (5197 KiB, senza `docs/development`) |
| SHA-256 | `ffabcf706c20bb512c82da52875ee32c9333e997c811577627ccbc87953a563c` (`dist/…zip.sha256`) |
| Aggiornamento in-app | `dist/librimela-update-v4.0.0-alpha.7.zip` (+ `.sha256`) |
| Build precedenti | alpha.6 (B2-bis, SHA `10f82f00…`), alpha.5 (C1+C2, SHA `fdbf3811…`), alpha.4 (B3), alpha.3 (B2), alpha.2 (B1), alpha.1 (A) |
| Tascabile | ramo `feature/librimela-content` in `../tasc` (`b9d9f94`, `cad38ac` su v0.11.1 `539f1c3`), pubblicato su GitHub (nessuna release) |
| Push | automatico a fine sessione, solo dei due rami di lavoro (decisione dell'utente, 06/12/2026) |

`dist/` è ignorata da git: si rigenera con `python -I tools/build.py`.

## Moduli 4.0 (`librimela/standalone/`)

router · data · widgets · nav · home · library · insights · glue — vedi `ARCHITECTURE.md`.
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
  titolo/autore (senza accenti né maiuscole), sempre 2 righe per pagina; vista a elenco
  (5 righe) e ordine per autore dal menu «Ordina e mostra».
- Scheda Cerca (da Home o Libreria) → Libreria + dialogo; «Nei file (KOReader)» →
  FileSearcher nativo con la stessa query.
- Libro aperto da Home o Libreria → chiusura → stessa schermata (pagina, filtro, ordine);
  avanzamento salvato.
- Altro: impostazioni, statistiche di lettura, cronologia, raccolte, file manager nativo, ⏻,
  ritorno al nativo.
- Lettura (D1): dal tocco su minuti/giorni di fila della Home o da Altro; numeri, barre
  dei 7 giorni, calendario di 12 settimane con legenda, più letti (accanto al calendario),
  totali di mese e anno; ‹ e Back → Home; barra di navigazione funzionante.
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
- Libreria: niente raggruppamento per serie/autori (solo ordine); ordine e vista non
  sopravvivono al riavvio di KOReader; la ricerca non guarda dentro il testo dei libri.
- Ordine per autore: chiede i metadati di ogni libro (BookInfoManager) una volta per
  apertura; tempi con migliaia di libri da misurare sul Kindle.
- Stato «Da leggere» = mai aperto (`new`); i libri abbandonati compaiono solo in «Ogni stato».
- Esclusione dei capitoli di Tascabile solo per cartella di download (provvisoria, D14).
- Lettura: i titoli vengono dal database delle statistiche di KOReader; i capitoli online
  di Tascabile vi compaiono col nome del file (codice), non con la serie. «Più letti» è
  nascosto se lo spazio accanto al calendario è troppo stretto. Niente obiettivi settimanali
  né libri finiti per anno (da D2/D3).
- Nessuna prova su Kindle reale né in risoluzione Paperwhite.

## Test

- `test_librimela.lua` 279/279 · `test_standalone.lua` 147/147 · Tascabile 169 + 2 noti su Windows · sintassi 29 file OK.
- Emulatore: `TEST_RESULTS.md` (prove A1–A13, B1–B6, B2.1–B2.8, B3.1–B3.6, C.1–C.7, D.1–D.4, D1.1–D1.5).

## Prossimo task preciso

D2 — pannello rapido (Wi-Fi, luce, calore, notte, aggiornamento schermo) dalla barra di
stato, con le API di KOReader già usate da `librimela/controls`. Poi C3 (ritorno dai
capitoli, con la rete), C4 (filtro offline), D3 (obiettivi, libri finiti per anno).
Vedi `NEXT_TASKS.md`.
