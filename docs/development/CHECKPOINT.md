# CHECKPOINT — LibriMela 4.0

Aggiornato: 06/12/2026, Milestone A e B completate, C al passo C1+C2, D completata (D1 Reading Insights, D2 pannello rapido, D3 obiettivi e storico).

## Stato

| Voce | Valore |
|---|---|
| Branch | `feature/librimela-4-standalone` (da `main` @ `ed94d5c`, 3.4.2) |
| Commit di riferimento | vedi `git log -1` |
| Versione | `4.0.0-alpha.9` (`_meta.lua`, `main.lua`, `tools/build.py`) |
| Ultimo incremento | D3 — obiettivi (minuti al giorno, libri all'anno), libri finiti nell'anno, dettaglio del giorno da barre e calendario, «Continua a leggere» senza libri terminati |
| Ultima build | `dist/LibriMela-v4.0.0-alpha.9.zip` (5203 KiB, senza `docs/development`) |
| SHA-256 | `876218e35b0e09a98f3e30b21910baa173ba38912ba2e2b3696a8d93afb59f00` (`dist/…zip.sha256`) |
| Aggiornamento in-app | `dist/librimela-update-v4.0.0-alpha.9.zip` (+ `.sha256`) |
| Build precedenti | alpha.8 (D2, SHA `411a42ca…`), alpha.7 (D1, SHA `ffabcf70…`), alpha.6 (B2-bis, SHA `10f82f00…`), alpha.5 (C1+C2, SHA `fdbf3811…`), alpha.4 (B3), alpha.3 (B2), alpha.2 (B1), alpha.1 (A) |
| Tascabile | ramo `feature/librimela-content` in `../tasc` (`5b9bdb8`), **prerelease `v0.12.0-alpha.1`** (06/12/2026, autorizzata): https://github.com/DarkDragonkz/Tascabile-E-Ink/releases/tag/v0.12.0-alpha.1 — SHA-256 dello ZIP `63a683025731…` (file `.sha256` nella release); «latest» resta v0.11.1; updater di Tascabile ora consapevole delle versioni di prova |
| Release GitHub | **prerelease `v4.0.0-alpha.9`** (06/12/2026, autorizzata dall'utente): https://github.com/DarkDragonkz/LibriMela/releases/tag/v4.0.0-alpha.9 — ZIP della CI SHA-256 `47c93c753d176c73169c6b7b546ed136fd787a5bc519f82fa126a0917e43ea2c`; «latest» resta v3.4.2 (l'aggiornamento in-app non propone le alpha) |
| Push | automatico a fine sessione, solo dei due rami di lavoro (decisione dell'utente, 06/12/2026) |

`dist/` è ignorata da git: si rigenera con `python -I tools/build.py`.

## Moduli 4.0 (`librimela/standalone/`)

router · data · widgets · nav · home · library · insights · quick · glue — vedi `ARCHITECTURE.md`.
`librimela/content/registry.lua` — Content Provider API 1, vedi `CONTENT_API.md`.
Modificati della 3.x: `main.lua` (init FileManager, azione Dispatcher, menu, versione,
elenco moduli), `settings.lua` (4 chiavi), `updater.lua` (semver prerelease),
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
- Pannello rapido (D2): tocco sulla barra di stato (Home, Libreria, Lettura) o Altro >
  «Luce, Wi-Fi, notte»; luce e calore ± con etichette aggiornate sul posto, notte
  attiva/spenta, finestra nativa della luce con gli stessi valori, Wi-Fi spento/acceso con
  barra di stato aggiornata, aggiornamento completo.
- Obiettivi e storico (D3): «Obiettivi» nella Lettura (e tocco su oggi / finiti), scelta
  dei minuti al giorno e dei libri all'anno (`home_yearly_goal_books`), «Finiti nel 2026:
  1 di 12», anello della Home aggiornato; tocco su barra o quadratino → data, minuti,
  pagine e libri del giorno; libri terminati fuori da «Continua a leggere».
- Copertine mancanti indicizzate in background (Cover Browser).
- Con il Tascabile del ramo: serie come voci singole in Home (Recenti), Libreria, Cerca;
  didascalia «Cap. N · x%»; tocco → scheda della serie sopra la Home; indietro → Home
  aggiornata da `changed()`; pressione → azioni di Tascabile; riga «Cerca nelle fonti».

## Manca / problemi noti

- Il Tascabile stabile (v0.11.1) non si registra: serve la prerelease v0.12.0-alpha.1
  (o successiva). Senza, vale il ripiego D14 (solo scaffali Da leggere/Aggiunti).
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
- Pannello rapido: sul Kindle Colorsoft luce e calore reali da verificare (scala nativa e
  passo del 10%); il Wi-Fi acceso può chiedere la rete (finestra di KOReader).
- Libri finiti: contati dai libri della cronologia di KOReader (max 2000) con stato
  «terminato» e data di modifica dell'anno; un libro terminato e poi tolto dalla cronologia
  non è contato. Tempo di lettura dei sidecar con molti libri da misurare sul Kindle.
- Nessuna prova su Kindle reale né in risoluzione Paperwhite.

## Test

- `test_librimela.lua` 279/279 · `test_standalone.lua` 180/180 · Tascabile 169 + 2 noti su Windows · sintassi 30 file OK.
- Emulatore: `TEST_RESULTS.md` (prove A1–A13, B1–B6, B2.1–B2.8, B3.1–B3.6, C.1–C.7, D.1–D.4, D1.1–D1.5, D2.1–D2.7, D3.1–D3.7).

## Prossimo task preciso

Milestone E — stabilizzazione: prova dello ZIP sul Kindle Colorsoft (utente, criteri
1–10), poi correzioni; prestazioni con librerie grandi (scansione, ordine per autore,
libri finiti); risoluzione Paperwhite. Restano da C: C3 (ritorno dai capitoli, con la
rete) e C4 (filtro offline). Vedi `NEXT_TASKS.md`.
