# CHECKPOINT — LibriMela 4.0

Aggiornato: 06/12/2026, Milestone A e B completate, C al passo C1+C2, D completata, **D4 (Full UI Overhaul): D4.1–D4.6 fatti** (D4.2–D4.6 nella prerelease alpha.11), **D4.7, D4.8 e D4.9 fatti** (non pubblicati: menu in alto, Indice e Segnalibri; finestre di KOReader con i controlli interni, luce, dizionario, informazioni sul libro, raccolte, Obiettivi). Prossimi: D4.10 (Home, Libreria, tendina, statistiche) e D4.11 (revisione tecnica e QA), poi E. **Parità grafica con SimpleUI non raggiunta**: restano schermate native (vedi `VISUAL_REVIEW_D4.md`).

## Stato

| Voce | Valore |
|---|---|
| Branch | `feature/librimela-4-standalone` (da `main` @ `ed94d5c`, 3.4.2) |
| Commit di riferimento | vedi `git log -1` |
| Versione | `4.0.0-alpha.11` (`_meta.lua`, `main.lua`, `tools/build.py`) |
| Ultimo incremento | D4.9 — controlli interni e schermate native rimaste (non pubblicato): `dialogs.lua` esteso (pillole con chevron, barre, righe di pulsanti grigie, campi di testo, notifiche, titoli serif a schermo intero, chiavi grigie delle informazioni sul libro, finestre della luce e del dizionario, raggio delle pillole dopo il tocco); raccolte con l'aspetto degli elenchi (`touch_menu.lua`); correzione dei confronti cdata con nil; emulatore in italiano; screenshot 218–238; test 505. Prima: D4.8 — finestre di KOReader e Obiettivi (non pubblicato): `librimela/dialogs.lua`, hook di classe reversibili dopo il metodo che costruisce la cornice (`init` di ButtonDialog, ConfirmBox, MultiConfirmBox, InfoMessage, InputDialog; `update` di SpinWidget, DoubleSpinWidget, RadioButtonWidget; `createLayout` di DateTimeWidget): angoli della scheda, bordo grigio, linee chiare anche sotto il titolo; `IconWidget.init` con le icone LibriMela per triangoli, frecce di pagina, chiudi e menu (`icons/lm-chevron-*.svg`); «Obiettivi» come foglio con scelte segmentate; interruttore rinominato «Menu e finestre di KOReader ridisegnati»; `tools/emulatore.sh stop` protegge `history.lua`; screenshot 203–217; test 475. Prima: D4.7b — Indice e Segnalibri (non pubblicato): ridisegno leggero con le opzioni del `Menu` di KOReader (titolo in serif, linee chiare, icone LibriMela ☰ ✕) durante `ReaderToc.onShowToc` / `ReaderBookmark.onShowBookmark`; righe, triangoli e numeri restano di KOReader; stesso interruttore, rinominato «Menu di KOReader ridisegnati»; screenshot 200–202; test 437. Prima: D4.7a — menu in alto di KOReader ridisegnato: `librimela/touch_menu.lua`, hook di classe su `TouchMenu.updateItems` installato all'avvio del plugin (libreria e lettore), dopo il metodo di KOReader; cambia solo l'interno di ogni riga (testo nel font UI, interruttore a destra per le opzioni sì/no, «›» per i sottomenu, ✓ per la scelta di un elenco, casella piena per «sì/no + sottomenu»), linee sottili e linee di gruppo, icone LibriMela nella barra con sottolineatura della scheda (anche nella tendina); tocchi, pressioni, sottomenu, aiuto e pagine restano di KOReader; errore → righe native; interruttore «Menu in alto ridisegnato» (`menu_restyle`); screenshot 183–199. Prima: D4.6 — revisione visiva (alpha.11): 15 schermate nell'emulatore prima e dopo (`VISUAL_REVIEW_D4.md`, screenshot 160–182). Correzioni: copertina mai più grande del riquadro (`W.cover`); niente riga vuota senza autore (card ed elenco); «Altro › Raccolte» come foglio con le raccolte, ognuna apre la Libreria filtrata, più la gestione nativa; il pulsante «Home» del menu inferiore si chiama «Libreria» se il libro è stato aperto da lì (`RT.actionLook`); interruttori `reader_tab` e `config_restyle` in «Home e interfaccia»; ritorno da un capitolo di Tascabile: la scheda della serie resta in cima e la schermata di LibriMela torna quando si chiude (`Router.state.pending_screen`, `integration/ui.lua`); UI API MINOR 1 con `on_refresh` (notte dal pannello rapido). Tascabile: `host_origin` nel lettore, icone giuste di notte (`theme.screen_inverted`), `on_refresh`. Prima: D4.5 — integrazione grafica con Tascabile (non pubblicata): **UI Integration API 1** (`librimela/integration/ui.lua`, contratto `UI_API.md`, separata dalla Content API): barre di LibriMela attorno alla finestra di un ospite (`attach`, scheda accesa, `update`, `setTab`), `tokens()` (colori, caratteri, misure), `menu` (foglio d'azioni), `quickPanel`; foglio d'azioni `librimela/actions.lua` ora usato anche per ⋯ della Libreria, azioni di Tascabile e «Altro» (che chiude l'ospite prima di mostrare una schermata). Tascabile (ramo `feature/librimela-content`): `ui/librimela.lua`, stile e tema interni `librimela`, menu come fogli, `host_origin` per la scheda accesa. Prima: D4.4 — menu inferiore del lettore ridisegnato: `librimela/config_panel.lua` disegna il ConfigDialog di KOReader dalle sue tabelle di opzioni (scheda arrotondata con maniglia, riga di azioni, schede con icone ed etichette, segmenti, slider trascinabili con −/+ e ⋮, anteprime di margini/interlinea/spaziatura) e agisce con i metodi nativi (`onConfigChoose`, `onConfigFineTuneChoose`, `onConfigMoreChoose`, `onMakeDefault`); errore → menu nativo; `config_restyle` per spegnerlo; matrice in `NATIVE_MENUS.md`; `tools/emulatore.sh stop` ora attende l'uscita di KOReader. Prima: D4.2 — design system e pannello rapido: `UI.labelledButton`/`UI.buttonRow` condivisi, stile «acceso» nero con icone `-on`, foglio «Controlli» al posto del ButtonDialog, servizi `lightRange`/`setLight`/`warmthRange`/`setWarmth` (calore sui livelli nativi) usati anche dalla tendina; regole in `docs/03-design-system.md` §7. Prima: D4.3 — Libreria (dopo alpha.10, non pubblicata): filtri principali Tutti · Libri · Manga · Comics (manga = cartella «manga» o lettura da destra; PDF ora tra i Libri con il formato nei filtri), pulsanti tondi ricerca e filtri, foglio «Ordina e filtra» (`librimela/sheet.lua`: ordine, vista Griglia 3/4/5 o Elenco, stato, formato, raccolta di KOReader, solo offline, Azzera), riga di riepilogo con «Azzera», ⋯ nelle righe (e pressione) con Apri/Informazioni/Preferiti/Mostra nella cartella, scelte salvate in `library_prefs`. Prima: D4.1 — tendina del lettore: prima scheda del menu superiore di KOReader (copertina, titolo, autore, capitolo e pagine al fine capitolo, pagina/%/barra sottile e stato nella colonna del libro, tempo letto e rimasto, Wi-Fi/notte/aggiorna/⏻, luce e calore affiancati); azioni rapide in cima al menu inferiore; menu in alto e in basso separati; `describe(path)` facoltativo nella Content API |
| Ultima build | `dist/LibriMela-v4.0.0-alpha.11.zip` (5255 KiB, 150 file) — build locale **con D4.7–D4.9, non pubblicata**: la versione resta alpha.11 finché non si autorizza una nuova prerelease (la alpha.11 pubblicata è D4.2–D4.6) |
| SHA-256 | `7d88eff3efffa40e474fda9e6bbcda6df927eddaee51b5c9bb3ac7f116e607ff` (build locale con D4.7–D4.9, `sha256sum`); alpha.11 pubblicata: ZIP della CI `ebbbf186…` |
| Aggiornamento in-app | `dist/librimela-update-v4.0.0-alpha.11.zip` (+ `.sha256`) |
| Build precedenti | alpha.10 (D4.1, SHA CI `f3376c79…`, prerelease), alpha.9 (D3, SHA `876218e3…`, pubblicata come prerelease), alpha.8 (D2, SHA `411a42ca…`), alpha.7 (D1, SHA `ffabcf70…`), alpha.6 (B2-bis, SHA `10f82f00…`), alpha.5 (C1+C2, SHA `fdbf3811…`), alpha.4 (B3), alpha.3 (B2), alpha.2 (B1), alpha.1 (A) |
| Tascabile | ramo `feature/librimela-content` in `../tasc`, **prerelease `v0.12.0-alpha.3`** (06/12/2026, autorizzata): https://github.com/DarkDragonkz/Tascabile-E-Ink/releases/tag/v0.12.0-alpha.3, ZIP SHA-256 `a0cdfad7…8055` uguale al `.sha256` — aspetto di LibriMela (UI Integration API 1.1); «latest» resta v0.11.1 |
| Release GitHub | **prerelease `v4.0.0-alpha.11`** (06/12/2026, autorizzata dall'utente: «Pubblica»): https://github.com/DarkDragonkz/LibriMela/releases/tag/v4.0.0-alpha.11 — D4.2–D4.6, ZIP della CI SHA-256 `ebbbf1862e7520db96fa63eea4ded01e4abf11fa2dfd8b5dd34a5ea2e04b4a17` (scaricato e verificato); prima: alpha.10; «latest» resta v3.4.2 (l'aggiornamento in-app non propone le alpha) |
| Push | automatico a fine sessione, solo dei due rami di lavoro (decisione dell'utente, 06/12/2026) |

`dist/` è ignorata da git: si rigenera con `python -I tools/build.py`.

## Moduli 4.0 (`librimela/standalone/`)

router · data · widgets · nav · home · library · insights · quick · glue — vedi `ARCHITECTURE.md`.
`librimela/sheet.lua` — foglio dal basso condiviso (maniglia, titolo, «Fine», sezioni e scelte segmentate): Libreria e pannello rapido.
`librimela/reader_tab.lua` — tendina del lettore (D4.1): hook di classe reversibili su ReaderMenu e TouchMenu.
`librimela/touch_menu.lua` — menu di KOReader ridisegnati (D4.7): hook di classe reversibili su `TouchMenu.updateItems`, `Menu.init`, `ReaderToc.onShowToc`, `ReaderBookmark.onShowBookmark`.
`librimela/dialogs.lua` — finestre di KOReader, controlli interni e icone generiche (D4.8–D4.9): hook di classe reversibili, vedi `ARCHITECTURE.md`.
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
- Tendina del lettore (D4.1, emulatore): tocco al centro del bordo superiore → menu di
  KOReader aperto sulla nuova prima scheda; EPUB (Dune: copertina, «Capitolo 6», «Pagina
  1764 di 7160 · 25%», letto/restano/pagine al fine capitolo, «In lettura»); CBZ (niente
  Cerca né capitolo); capitolo di Tascabile (serie, «Capitolo 180», MangaWorld, copertina
  della serie, «Capitolo · pagina 5 di 20»); cambio verso una scheda nativa e ritorno;
  Indice; Home; luce; notte attiva/spenta con la tendina aperta; tocco al centro della
  pagina = controlli Apple Books come prima. Dopo le osservazioni dell'utente: tocco in
  alto = solo menu in alto, tocco in basso = solo menu inferiore con la riga di azioni.
- Copertine mancanti indicizzate in background (Cover Browser).
- Con il Tascabile del ramo: serie come voci singole in Home (Recenti), Libreria, Cerca;
  didascalia «Cap. N · x%»; tocco → scheda della serie sopra la Home; indietro → Home
  aggiornata da `changed()`; pressione → azioni di Tascabile; riga «Cerca nelle fonti».

## Manca / problemi noti

- **Sostituzione di SimpleUI non ancora dichiarata completa**: le finestre native sono
  adattate (D4.7–D4.9, eccezioni in `NATIVE_MENUS.md`: tastiera, contenuto di Mappa del
  libro e Navigatore di pagina, testo del dizionario); restano Libreria, Home, tendina,
  Indice/Segnalibri/note e statistiche (D4.10) e la revisione tecnica e la QA (D4.11).
  Conferme, messaggi e notifiche ridisegnati provati solo nei test automatici.
- Tascabile dentro LibriMela (D4.5–D4.6): serve il Tascabile del ramo
  `feature/librimela-content`, prerelease v0.12.0-alpha.3. Paperwhite e Kindle reale non provati.
- Menu inferiore ridisegnato (D4.4): nomi delle opzioni provati solo in inglese
  nell'emulatore; non provati notte, ⋮, −/+ e Kindle reale (capitolo di Tascabile: D4.5.11).
  Si spegne da «Home e interfaccia» (D4.6).
- Tendina: azioni rapide (`reader_tab_actions`), apertura sulla tendina
  (`reader_tab_open_first`) e menu separati (`reader_tab_separate_menus`) solo da
  `settings/librimela.lua`, niente voce di menu ancora; la riga di azioni resta anche
  con il menu inferiore nativo; «Wi-Fi sì/no» acceso dalla tendina
  non provato con una rete vera; luce/calore sul Colorsoft da provare sul Kindle.

- Il Tascabile stabile (v0.11.1) non si registra: serve la prerelease v0.12.0-alpha.1
  (o successiva). Senza, vale il ripiego D14 (solo scaffali Da leggere/Aggiunti).
- Non provati nell'emulatore (richiedono la rete): lettura di un capitolo dalla voce
  («Riprendi») con ritorno, «Cerca nelle fonti di Tascabile».
- Profilo dell'emulatore: `simpleui_library.lua` del ramo installato nella copia di
  Tascabile; originale in `~/koreader-dev/backup/tascabile.koplugin-pre-lm-content`.
- Libreria: niente raggruppamento per serie/autori (solo ordine); la ricerca non guarda
  dentro il testo dei libri. Il menu ⋯ è il foglio d'azioni di LibriMela (D4.5). Manga e Comics per i file locali: cartella con «manga» nel percorso o lettura
  da destra salvata nel sidecar (letto, mai scritto); un manga mai aperto fuori da una
  cartella «manga» finisce in Comics. Raccolte: solo «Preferiti» e quelle create in KOReader;
  aggiunta solo ai Preferiti dal menu ⋯.
- Ordine per autore: chiede i metadati di ogni libro (BookInfoManager) una volta per
  apertura; tempi con migliaia di libri da misurare sul Kindle.
- Stato «Da leggere» = mai aperto (`new`); i libri abbandonati compaiono solo in «Ogni stato».
- Esclusione dei capitoli di Tascabile solo per cartella di download (provvisoria, D14).
- Lettura: i titoli vengono dal database delle statistiche di KOReader; i capitoli online
  di Tascabile vi compaiono col nome del file (codice), non con la serie. «Più letti» è
  nascosto se lo spazio accanto al calendario è troppo stretto. Niente obiettivi settimanali
  né libri finiti per anno (da D2/D3).
- Pannello rapido: sul Kindle Colorsoft luce e calore reali da verificare (24 livelli di
  calore provati solo nei test); il Wi-Fi acceso può chiedere la rete (finestra di KOReader).
- Libri finiti: contati dai libri della cronologia di KOReader (max 2000) con stato
  «terminato» e data di modifica dell'anno; un libro terminato e poi tolto dalla cronologia
  non è contato. Tempo di lettura dei sidecar con molti libri da misurare sul Kindle.
- Nessuna prova su Kindle reale né in risoluzione Paperwhite.

## Test

- `test_librimela.lua` 279/279 · `test_standalone.lua` 505/505 · Tascabile 172 + 2 noti su Windows · sintassi 37 file OK (Tascabile 77).
- Emulatore: `TEST_RESULTS.md` (prove A1–A13, B1–B6, B2.1–B2.8, B3.1–B3.6, C.1–C.7, D.1–D.4, D1.1–D1.5, D2.1–D2.7, D3.1–D3.7, D4.1.1–D4.1.16, D4.3.1–D4.3.10, D4.2.1–D4.2.5, D4.4.1–D4.4.10, D4.5.1–D4.5.11, D4.6.1–D4.6.12, D4.7.1–D4.7.10, D4.8.1–D4.8.8, D4.9.1–D4.9.9).

## Prossimo task preciso

D4.10 (approvato dall'utente il 06/12/2026): tendina (valori, slider, voci di menu per
`reader_tab_*`), Indice/Segnalibri/note, Libreria (nuova `W.listRow`, gruppi, filtri,
raccolte, categoria manga/comics), Home, statistiche (`data.lua`). Poi D4.11 e la
Milestone E. In alternativa C3 (serve
la rete) o E. Nessuna prerelease o tag senza nuova autorizzazione. Vedi `NEXT_TASKS.md`.
