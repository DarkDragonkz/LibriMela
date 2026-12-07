# CHECKPOINT — LibriMela 4.0

Aggiornato: 07/12/2026. **4.7.1 — correzioni dell'audit**: LM-064b cursori di Personalizza tema con origine a 0 (`UI.slider{ origin }`, `UI.sliderFill`, `UI.sliderOriginX`), LM-026 Libreria vuota senza percorso (`Data.emptyLibraryText`, `Data.folderName`; i test sostituiscono `widgets` con un finto, quindi gli aiutanti puri stanno in `data.lua`), LM-007a benvenuto della 4.x (`LibriMela.welcomeText`). LM-113 analizzato: Home e Statistiche leggono `statistics.sqlite3` a ogni apertura, senza cache; KOReader vi scrive le letture alla chiusura del libro e in sospensione, quindi nessuna correzione senza un caso riproducibile. Prossimo: statistiche LM-114/115 (schermate «Più letti» e «Finiti quest'anno»), LM-116, LM-111. Prima: **4.7.0 — D7 M-2 Indice e annotazioni**: schermata `annotations.lua` aperta al posto degli elenchi di KOReader (hook reversibile su `ReaderToc.onShowToc` e `ReaderBookmark.onShowBookmark`, installato dopo `touch_menu`, interruttore `annotations_screen`), schede Indice/Segnalibri/Note/Evidenziazioni, schede con il testo nel colore dell'evidenziazione (`AN.Wash`: testo come maschera, perché TextBoxWidget dipinge il fondo bianco), ⋯ con Vai/Nota/Elimina, «Ordina ›», esportazione con `Exporter:onExportCurrentNotes` (gestori dei plugin come tabelle richiamabili: `Nav.callable`); modello puro `annotations_model.lua`; foto `ui-audit/d7/emu-D7-annotazioni-*`. Prima: **4.6.0 — D7 M-3 Cronologia**: schermata `standalone/history.lua` (Altro → Cronologia) con titolo, filtri a segmenti, gruppi per giorno, righe con ora e barra arancio, menu ⋯, ritorno alla Cronologia dopo il libro (`Router.markReturn("history")`); modello puro `history_model.lua`; stato in `Router.state.cronologia` (`Router.state.history` è l'elenco delle schermate); Cronologia nativa dal ⋯ e come ripiego; foto `ui-audit/d7/emu-D7-cronologia-*`. Prima: **4.5.0 — D7 M-4 tendina inferiore**: `config_panel.lua` con intestazione «Impostazioni di lettura» e ✕ (`CP.header`), schede come segmenti di testo in alto, nome sopra e valore a destra (`CP.label`/`CP.LABELS`, `CP.valueText`), scelta in nero, dimensione del carattere come slider A−/A+ (`CP.asSlider`), formato compatto quando la scheda supera lo schermo, disegno protetto da `pcall`; `UI.slider` con riempimento arancio (`UI.Tint` con `width`/`height`), barra della pagina della tendina superiore con `UI.Track`; foto `ui-audit/d7/emu-D7-tendina-*`. Prima: **4.4.0 — D7a accento e Libreria secondo il mockup**: `UI.ACCENT` arancio solo con i colori attivi, `UI.Track`/`UI.trackWithPercent` (barre), `UI.Tint` (scheda attiva arancio: il widget come maschera per `colorblitFromRGB32`), `UI.capsuleButton`; notte con l'arancio (`UI.paintHex`: colori cromatici pre-invertiti, grigi no; LM-008/027/118); Libreria con segmenti a tutta larghezza, capsule Recenti/Filtri/Raccolte, 6 righe (`W.LIST_ROW_H = 70`), paginatore a frecce tonde; foto `ui-audit/d7/`. Prossimo: M-2 Indice e annotazioni, M-3 Cronologia, M-4 tendina inferiore. Prima: **4.3.0 — D6.2 Content API 1.1**: azioni dichiarate dal fornitore (`item_actions`, `run` sincrono o asincrono, conferme, messaggi), capacità, stato Terminato/In pausa, avanzamento e provenienza (`storage`) dal fornitore, `uid`; Libreria che si ridisegna dopo `changed()` (prima `listen()` non era mai chiamato); stati al singolare nelle righe; contratto in `CONTENT_API.md`, proposta per Tascabile (azioni, conteggi LM-055/LM-014) in `TASCABILE_INTEGRATION_HANDOFF.md`; fornitore di prova `tools/audit/lmcontent.koplugin`; foto `ui-audit/d62/`. Prima: **Missione «revisione UI/UX definitiva»** (specifica dell'utente del 07/12/2026, matrice in `REQUIREMENTS_MATRIX.md`, mockup in `mockup/`). **4.2.0 — D6.1 correzioni funzionali prioritarie**: tendina globale anche su Tascabile (`API.enableTopDrawer`, installata da `attach`; tocco di chiusura consumato da `Glue.swallowTaps`), «Altro» sempre la schermata Altro, centro aggiornamenti come schermata (`standalone/updates.lua`, modello puro `update_center.lua`, stato salvato in `update_last`), ✕ di Cerca che svuota (`Nav.searchFieldHit`), ricerca Tascabile con campo vuoto che chiede il testo, ritorno a LibriMela dopo un libro aperto dal file manager (`Router.resumeScreen`, `native_fm`), hook di `onHome` che conserva gli override di altri plugin, «Impostazioni di KOReader» sulla scheda ⚙, foglio alimentazione sopra la barra con guardia ai tocchi (`Controls.tapReady`); UI API MINOR 4. Foto in `ui-audit/d61/`. Prossima: D6.2 (Content API, azioni del fornitore, Libreria unificata), poi D7 (restyle secondo il mockup) ed E. Prima: Milestone A, B, D e D4 chiuse; C al passo C1+C2. **4.1.1 — correzioni dalle prove sul Kindle**: la Home resta dopo il riavvio (`Glue.homeAction` salva la modalità, guardia d'avvio a 2 avvii, `last_start` nella diagnostica), tendina dall'alto fuori dal libro (`reader_tab.installFM` su FileManagerMenu, gesto sulle schermate `Glue.addTopDrawer`), statistiche a colori (`W.colorOn`, `W.fill` con `paintRectRGB32`), Altro › Aggiornamenti (`Nav.updateItems`). Prima: **4.1.0 — UI Integration API 1.3 e finestre di KOReader aperte una per una** (`UI_AUDIT.md` K01–K11, firme in `TASCABILE_INTEGRATION_HANDOFF.md`). Prima: **D5 — audit UI/UX e ridisegno fatto** (alpha.13): Cerca e Altro come schermate, icone nei fogli, correzioni della tendina, del menu ☰ e delle statistiche, UI API MINOR 2 per Tascabile, inventario in `UI_AUDIT.md`. Prossima: Milestone E (stabilizzazione) e, per Tascabile, Esplora con i mattoni MINOR 2 (`TASCABILE_INTEGRATION_HANDOFF.md`).

## Stato

| Voce | Valore |
|---|---|
| Branch | `feature/librimela-4-standalone` (da `main` @ `ed94d5c`, 3.4.2) |
| `main` | **alla 4.7.1**: PR #12 unita il 07/12/2026 (merge `2992a5b`). Prima 4.7.0: PR #11 (merge `3326cf1`). Prima 4.6.0: PR #10 (merge `3f817df`). Prima 4.5.0: PR #9 (merge `acbae97`). Prima 4.4.0: PR #8 (merge `e8afe08`). Prima 4.3.0: PR #7 (merge `aeef6ea`). Prima 4.2.0: PR #6 (merge `e1086fa`). Prima 4.1.2: PR #5 (merge `07750ad`). Da ora, dopo ogni release, la PR su `main` si apre e si unisce in automatico (deciso dall'utente il 07/12/2026). Prima: PR #4 unita su richiesta dell'utente il 07/12/2026 (merge `7ac358d`, contiene tutto fino a `d9ac00a`: 4.0.1, 4.1.0, 4.1.1). Prima (PR da aprire solo su richiesta). PR #3 unita su richiesta dell'utente il 07/12/2026 (merge `b0bd7d5`, contiene tutto fino a `0951330`, release v4.0.0); prima PR #2 (`d325cd5`, alpha.12) e PR #1 (`36354b3`). Il `README.md` descrive ancora la 3.x |
| Commit di riferimento | vedi `git log -1` |
| Versione | **`4.7.1`** (LM-064b, LM-026, LM-007a). Prima **`4.7.0`** (D7 M-2). Prima **`4.6.0`** (D7 M-3). Prima **`4.5.0`** (D7 M-4). Prima **`4.4.0`** (D7a). Prima **`4.3.0`** (D6.2). Prima **`4.2.0`** (`_meta.lua`, `main.lua`, `tools/build.py`): D6.1, vedi sopra e `CHANGELOG.md`. Prima `4.1.2`: riga Tascabile del foglio Aggiornamenti con i gestori avvolti da KOReader (`Nav.callable`). Prima `4.1.1`: Home salvata come interfaccia e guardia d'avvio tollerante, tendina come prima scheda del menu in alto della libreria, statistiche a colori, Altro › Aggiornamenti. Prima `4.1.0`: UI API MINOR 3 (`switch`, `progressBar`, `emptyState`, `errorState`, `backButton`, righe con `subtitle`/`switch`, `roundButton{ count }`, `confirm`, `alert`, `toast`, `input`), ora della tendina che non copre la freccia di pagina (`TMR.footerSlot`), elenco reti Wi-Fi e cornice della tastiera grigie (`DL.restyleNetworkList`, `DL.restyleKeyboard`). Prima `4.0.1`: Sospendi/Riavvia/Esci/Spegni con le chiamate del menu Esci di KOReader (`controls.lua`), aree − / + dei cursori larghe 60 (`ui.lua`), avvisi e conferme come su iOS (`dialogs.lua` `DL.restyleAlert`) |
| Ultimo incremento | 4.2.0 — D6.1 con test (3.x 290, 4.0 779) e verifica nell'emulatore (profilo isolato `lm-audit`, display :79, foto `ui-audit/d61/`). Prima: 4.1.0 — API 1.3 con test (3.x 288, 4.0 690) e audit delle finestre di KOReader nell'emulatore (foto A150–A169, plugin di prova `tools/audit/lmprobe.koplugin` solo per il profilo isolato). Prima: D5 — audit UI/UX (`UI_AUDIT.md`, 28 schermate, foto in `ui-audit/`): Cerca e Altro come schermate (`standalone/search.lua`, `standalone/more.lua`, scheda accesa, conferma per l'interfaccia nativa); icone in `UI.row` e nel foglio d'azioni (⋯ dei libri, Raccolte, Altro); tendina con cornice grigia (`TMR.restyleFrame`); menu ☰ senza «Cerca nel libro» nei fumetti e largo come in verticale anche in orizzontale (`Controls.menuWidth`); Statistiche con la scheda di provenienza e «Senza titolo» al posto dei nomi-codice; UI API MINOR 2 (`largeTitle`, `groupCaption`, `searchField`, `group`, `segmented`, `roundButton`, icone in `menu`); updater con ordine semver delle pre-release; emulatore `SEP=1` (istanza separata); test 282 + 650. Prima: D4.11 — revisione tecnica e QA: installazione degli hook tutto o niente (`reader_tab`, `touch_menu`, `dialogs`: un errore a metà rimette i metodi di KOReader), ripiego della tendina senza altre schede; causa di `history.lua` vuoto chiarita (lo scrive solo KOReader, troncando e riscrivendo: un processo ucciso a metà lo lasciava vuoto; `stop` dell'emulatore attende l'uscita); QA nell'emulatore in italiano (EPUB, PDF, CBZ, Tascabile, notte, orizzontale, Paperwhite 1236×1648, libreria vuota e con 1519 libri); emulatore con risoluzione configurabile; screenshot 249–257; test 622. Prima: D4.10 — Home, Libreria, tendina, Indice, statistiche (non pubblicato, commit D4.10a–e): statistiche con ID stabili (alias md5 dei capitoli di Tascabile, serie mai contata due volte), mezzanotte con `os.time` sulla data, registro locale dei libri finiti (`librimela_finished.lua`, alimentato da `onCloseDocument`); tendina con valori di luce e calore, pagina / % / stato separati, barra, tempo rimasto con `getTotalPagesLeft`, copertina in cache durante il trascinamento, sottomenu «Tendina del libro» (azioni rapide, apertura sulla tendina, menu separati); orologio del menu in alto come la barra di stato; Libreria con righe nuove (copertina 62 px, barra, «N nuovi», fonte), raggruppamento per autore o serie (mai fusione tra fonti), filtri per fonte e «Con capitoli nuovi», stato «In pausa», «Raccolte…» e «Categoria…» nel menu ⋯ (`library_category` nel sidecar), pulsante delle raccolte; Home con raccolte, scaffali anche senza cronologia, sezioni solo con contenuto; Indice con puntini chiari e numeri grigi (capitolo corrente nero); Tascabile: `source` e `new_count`; screenshot 239–248; test 612. Prima: D4.9 — controlli interni e schermate native rimaste (non pubblicato): `dialogs.lua` esteso (pillole con chevron, barre, righe di pulsanti grigie, campi di testo, notifiche, titoli serif a schermo intero, chiavi grigie delle informazioni sul libro, finestre della luce e del dizionario, raggio delle pillole dopo il tocco); raccolte con l'aspetto degli elenchi (`touch_menu.lua`); correzione dei confronti cdata con nil; emulatore in italiano; screenshot 218–238; test 505. Prima: D4.8 — finestre di KOReader e Obiettivi (non pubblicato): `librimela/dialogs.lua`, hook di classe reversibili dopo il metodo che costruisce la cornice (`init` di ButtonDialog, ConfirmBox, MultiConfirmBox, InfoMessage, InputDialog; `update` di SpinWidget, DoubleSpinWidget, RadioButtonWidget; `createLayout` di DateTimeWidget): angoli della scheda, bordo grigio, linee chiare anche sotto il titolo; `IconWidget.init` con le icone LibriMela per triangoli, frecce di pagina, chiudi e menu (`icons/lm-chevron-*.svg`); «Obiettivi» come foglio con scelte segmentate; interruttore rinominato «Menu e finestre di KOReader ridisegnati»; `tools/emulatore.sh stop` protegge `history.lua`; screenshot 203–217; test 475. Prima: D4.7b — Indice e Segnalibri (non pubblicato): ridisegno leggero con le opzioni del `Menu` di KOReader (titolo in serif, linee chiare, icone LibriMela ☰ ✕) durante `ReaderToc.onShowToc` / `ReaderBookmark.onShowBookmark`; righe, triangoli e numeri restano di KOReader; stesso interruttore, rinominato «Menu di KOReader ridisegnati»; screenshot 200–202; test 437. Prima: D4.7a — menu in alto di KOReader ridisegnato: `librimela/touch_menu.lua`, hook di classe su `TouchMenu.updateItems` installato all'avvio del plugin (libreria e lettore), dopo il metodo di KOReader; cambia solo l'interno di ogni riga (testo nel font UI, interruttore a destra per le opzioni sì/no, «›» per i sottomenu, ✓ per la scelta di un elenco, casella piena per «sì/no + sottomenu»), linee sottili e linee di gruppo, icone LibriMela nella barra con sottolineatura della scheda (anche nella tendina); tocchi, pressioni, sottomenu, aiuto e pagine restano di KOReader; errore → righe native; interruttore «Menu in alto ridisegnato» (`menu_restyle`); screenshot 183–199. Prima: D4.6 — revisione visiva (alpha.11): 15 schermate nell'emulatore prima e dopo (`VISUAL_REVIEW_D4.md`, screenshot 160–182). Correzioni: copertina mai più grande del riquadro (`W.cover`); niente riga vuota senza autore (card ed elenco); «Altro › Raccolte» come foglio con le raccolte, ognuna apre la Libreria filtrata, più la gestione nativa; il pulsante «Home» del menu inferiore si chiama «Libreria» se il libro è stato aperto da lì (`RT.actionLook`); interruttori `reader_tab` e `config_restyle` in «Home e interfaccia»; ritorno da un capitolo di Tascabile: la scheda della serie resta in cima e la schermata di LibriMela torna quando si chiude (`Router.state.pending_screen`, `integration/ui.lua`); UI API MINOR 1 con `on_refresh` (notte dal pannello rapido). Tascabile: `host_origin` nel lettore, icone giuste di notte (`theme.screen_inverted`), `on_refresh`. Prima: D4.5 — integrazione grafica con Tascabile (non pubblicata): **UI Integration API 1** (`librimela/integration/ui.lua`, contratto `UI_API.md`, separata dalla Content API): barre di LibriMela attorno alla finestra di un ospite (`attach`, scheda accesa, `update`, `setTab`), `tokens()` (colori, caratteri, misure), `menu` (foglio d'azioni), `quickPanel`; foglio d'azioni `librimela/actions.lua` ora usato anche per ⋯ della Libreria, azioni di Tascabile e «Altro» (che chiude l'ospite prima di mostrare una schermata). Tascabile (ramo `feature/librimela-content`): `ui/librimela.lua`, stile e tema interni `librimela`, menu come fogli, `host_origin` per la scheda accesa. Prima: D4.4 — menu inferiore del lettore ridisegnato: `librimela/config_panel.lua` disegna il ConfigDialog di KOReader dalle sue tabelle di opzioni (scheda arrotondata con maniglia, riga di azioni, schede con icone ed etichette, segmenti, slider trascinabili con −/+ e ⋮, anteprime di margini/interlinea/spaziatura) e agisce con i metodi nativi (`onConfigChoose`, `onConfigFineTuneChoose`, `onConfigMoreChoose`, `onMakeDefault`); errore → menu nativo; `config_restyle` per spegnerlo; matrice in `NATIVE_MENUS.md`; `tools/emulatore.sh stop` ora attende l'uscita di KOReader. Prima: D4.2 — design system e pannello rapido: `UI.labelledButton`/`UI.buttonRow` condivisi, stile «acceso» nero con icone `-on`, foglio «Controlli» al posto del ButtonDialog, servizi `lightRange`/`setLight`/`warmthRange`/`setWarmth` (calore sui livelli nativi) usati anche dalla tendina; regole in `docs/03-design-system.md` §7. Prima: D4.3 — Libreria (dopo alpha.10, non pubblicata): filtri principali Tutti · Libri · Manga · Comics (manga = cartella «manga» o lettura da destra; PDF ora tra i Libri con il formato nei filtri), pulsanti tondi ricerca e filtri, foglio «Ordina e filtra» (`librimela/sheet.lua`: ordine, vista Griglia 3/4/5 o Elenco, stato, formato, raccolta di KOReader, solo offline, Azzera), riga di riepilogo con «Azzera», ⋯ nelle righe (e pressione) con Apri/Informazioni/Preferiti/Mostra nella cartella, scelte salvate in `library_prefs`. Prima: D4.1 — tendina del lettore: prima scheda del menu superiore di KOReader (copertina, titolo, autore, capitolo e pagine al fine capitolo, pagina/%/barra sottile e stato nella colonna del libro, tempo letto e rimasto, Wi-Fi/notte/aggiorna/⏻, luce e calore affiancati); azioni rapide in cima al menu inferiore; menu in alto e in basso separati; `describe(path)` facoltativo nella Content API |
| Ultima build | release `v4.1.0` costruita dalla CI (5406902 byte il completo, 228346 l'aggiornamento) |
| SHA-256 | release v4.1.0 (CI): ZIP completo `40a280df…9cd3`, aggiornamento `904a2d0d…e0f6`, uguale al `.sha256` (scaricati e verificati); dettagli in `RELEASE_STATUS.md` |
| Aggiornamento in-app | `librimela-update-v4.1.0.zip` (+ `.sha256`); provato nell'emulatore 4.0.1 → 4.1.0 (A170–A173), prima 4.0.0 → 4.0.1 e 3.4.2 → 4.0.0 (offerta, SHA verificato, riavvio, dati intatti) |
| Build precedenti | alpha.12 (D4.7–D4.11, SHA CI `9309b224…`, release normale «latest» fino alla alpha.13), alpha.11 (D4.2–D4.6, SHA CI `ebbbf186…`, prerelease), alpha.10 (D4.1, SHA CI `f3376c79…`, prerelease), alpha.9 (D3, SHA `876218e3…`, pubblicata come prerelease), alpha.8 (D2, SHA `411a42ca…`), alpha.7 (D1, SHA `ffabcf70…`), alpha.6 (B2-bis, SHA `10f82f00…`), alpha.5 (C1+C2, SHA `fdbf3811…`), alpha.4 (B3), alpha.3 (B2), alpha.2 (B1), alpha.1 (A) |
| Tascabile | ramo `feature/librimela-content` in `../tasc`, **prerelease `v0.12.0-alpha.4`** (06/12/2026, coordinata con la alpha.12, autorizzata dall'utente): https://github.com/DarkDragonkz/Tascabile-E-Ink/releases/tag/v0.12.0-alpha.4, ZIP SHA-256 `f5d1fae9e26c13fa2890b1cfcac58b481b10580b474d990f1dcd23e1d917d2c1` uguale al `.sha256` — `source` e `new_count` nelle voci; poi resa release normale e «latest» su richiesta dell'utente (la 0.11.1 non la propone: accetta solo `vX.Y.Z`; le 0.12 alpha sì) |
| Release GitHub | **`v4.3.0` «latest»** (07/12/2026, tag su `1794039`, SHA in `RELEASE_STATUS.md`); prima `v4.2.0` (tag su `b654cb4`), `v4.1.2`, `v4.1.1`, `v4.1.0` (07/12/2026, tag su `b686768`); prima `v4.0.1` (tag su `34c38f4`) e `v4.0.0` (tag su `46e7e94`). Release senza chiedere conferma: autorizzate dall'utente il 07/12/2026, dopo i test |
| Push | automatico a fine sessione, solo dei due rami di lavoro (decisione dell'utente, 06/12/2026) |
| Kindle Colorsoft | 07/12/2026: installata via MTP la **alpha.13** (94 file identici al pacchetto, sostituzione confermata dall'utente; backup della alpha.11 in `C:/Users/kirol/kindle-backup-2026-12-07`). La 4.0.0 ha lo stesso codice e arriva dall'updater integrato. Nessuna prova d'uso sul Kindle ancora fatta |

`dist/` è ignorata da git: si rigenera con `python -I tools/build.py`.

## Moduli 4.0 (`librimela/standalone/`)

router · data · widgets · nav · home · library · insights · quick · glue · search · more — vedi `ARCHITECTURE.md`.
`librimela/sheet.lua` — foglio dal basso condiviso (maniglia, titolo, «Fine», sezioni e scelte segmentate): Libreria e pannello rapido.
`librimela/reader_tab.lua` — tendina del lettore (D4.1): hook di classe reversibili su ReaderMenu e TouchMenu.
`librimela/touch_menu.lua` — menu di KOReader ridisegnati (D4.7): hook di classe reversibili su `TouchMenu.updateItems`, `Menu.init`, `Menu.updateItems` (D4.10), `ReaderToc.onShowToc`, `ReaderBookmark.onShowBookmark`.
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
- Libreria: libri della cartella home (ricorsiva, max 3000 file), filtri Tutti · Libri ·
  Manga · Comics, griglia 3/4/5 o elenco, foglio «Ordina e filtra» (ordine, vista,
  raggruppamento per autore o serie, stato con «In pausa», formato, raccolta, fonte,
  disponibilità), ricerca locale per titolo/autore (senza accenti né maiuscole), frecce e
  swipe, scelte salvate (D4.3, D4.10). Righe dell'elenco con copertina, autore, stato,
  barra e «N nuovi» per Tascabile; gruppi di Tascabile con la fonte se il titolo è uguale.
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
  libro e Navigatore di pagina, testo del dizionario); Home, Libreria, tendina, Indice e
  statistiche rivisti in D4.10; restano la revisione tecnica e la QA (D4.11).
  Conferme, messaggi e notifiche ridisegnati provati solo nei test automatici. Segnalibri,
  note ed evidenziazioni: righe di KOReader (solo titolo, linee e icone di LibriMela).
- Tascabile dentro LibriMela (D4.5–D4.6): serve il Tascabile del ramo
  `feature/librimela-content`, prerelease v0.12.0-alpha.3. Paperwhite e Kindle reale non provati.
- Menu inferiore ridisegnato (D4.4): nomi delle opzioni provati solo in inglese
  nell'emulatore; non provati notte, ⋮, −/+ e Kindle reale (capitolo di Tascabile: D4.5.11).
  Si spegne da «Home e interfaccia» (D4.6).
- Tendina: azioni rapide, apertura sulla tendina e menu separati in «LibriMela › Home e
  interfaccia › Tendina del libro» (D4.10); le azioni cambiate valgono dalla prossima
  apertura del menu in basso; la riga di azioni resta anche con il menu inferiore nativo;
  «Wi-Fi sì/no» acceso dalla tendina
  non provato con una rete vera; luce/calore sul Colorsoft da provare sul Kindle.

- Il Tascabile stabile (v0.11.1) non si registra: serve la prerelease v0.12.0-alpha.1
  (o successiva). Senza, vale il ripiego D14 (solo scaffali Da leggere/Aggiunti).
- Non provati nell'emulatore (richiedono la rete): lettura di un capitolo dalla voce
  («Riprendi») con ritorno, «Cerca nelle fonti di Tascabile».
- Profilo dell'emulatore: `simpleui_library.lua` del ramo installato nella copia di
  Tascabile; originale in `~/koreader-dev/backup/tascabile.koplugin-pre-lm-content`.
- Libreria: la ricerca non guarda dentro il testo dei libri; i gruppi per serie dei file
  locali vengono dai metadati (BookInfoManager o sidecar), i libri senza serie finiscono in
  «Senza serie». Il menu ⋯ è il foglio d'azioni di LibriMela (D4.5). Manga e Comics per i file locali: cartella con «manga» nel percorso o lettura
  da destra salvata nel sidecar (letto, mai scritto); un manga mai aperto fuori da una
  cartella «manga» finisce in Comics: si corregge con ⋯ › «Categoria…» (salvata nel sidecar,
  `library_category`). Raccolte: quelle di KOReader; aggiunta e rimozione da ⋯ › «Raccolte…»;
  le voci di Tascabile non entrano nelle raccolte né cambiano categoria.
- Ordine per autore: chiede i metadati di ogni libro (BookInfoManager) una volta per
  apertura; tempi con migliaia di libri da misurare sul Kindle.
- Stato «Da leggere» = mai aperto (`new`); «In pausa» = «abandoned» di KOReader, fuori da
  «Continua a leggere».
- Esclusione dei capitoli di Tascabile solo per cartella di download (provvisoria, D14).
- Lettura: i titoli vengono dal database delle statistiche di KOReader; i capitoli online
  di Tascabile vi compaiono col nome del file (codice), non con la serie. «Più letti» è
  nascosto se lo spazio accanto al calendario è troppo stretto. Niente obiettivi settimanali
  né libri finiti per anno (da D2/D3).
- Pannello rapido: sul Kindle Colorsoft luce e calore reali da verificare (24 livelli di
  calore provati solo nei test); il Wi-Fi acceso può chiedere la rete (finestra di KOReader).
- Libri finiti (D4.10): registro locale `settings/librimela_finished.lua` (percorso, titolo,
  data) scritto alla chiusura di un libro terminato, unito ai libri «terminati» della
  cronologia; i libri finiti prima di D4.10 e poi tolti dalla cronologia non sono contati.
  Statistiche dei capitoli di Tascabile: alias md5 dal fornitore, provati solo nei test. Tempo di lettura dei sidecar con molti libri da misurare sul Kindle.
- Kindle Colorsoft: alpha.13 installata il 07/12/2026 via MTP (94 file identici al pacchetto), ma
  nessuna prova d'uso sul Kindle reale ancora fatta; Paperwhite solo nell'emulatore.

## Test

- `test_librimela.lua` 279/279 · `test_standalone.lua` 622/622 · Tascabile 172 + 2 noti su Windows · sintassi 37 file OK (Tascabile 77).
- CI (06/12/2026): `ci.yml` esegue le due suite (passi «Integration tests» e «Standalone tests (4.0)»), come già `release.yml`; prima la CI lanciava solo la 3.x. Verificato in locale (LuaJIT 2.1 via lupa) che un test fallito iniettato in ciascuna suite fa uscire `run_tests.py` con 1 (anche un file di test inesistente); `run_tests.py` ora stampa `LUA ERROR` dopo l'output dei test. Esecuzione su GitHub Actions dopo il push: da controllare.
- Emulatore: `TEST_RESULTS.md` (prove A1–A13, B1–B6, B2.1–B2.8, B3.1–B3.6, C.1–C.7, D.1–D.4, D1.1–D1.5, D2.1–D2.7, D3.1–D3.7, D4.1.1–D4.1.16, D4.3.1–D4.3.10, D4.2.1–D4.2.5, D4.4.1–D4.4.10, D4.5.1–D4.5.11, D4.6.1–D4.6.12, D4.7.1–D4.7.10, D4.8.1–D4.8.8, D4.9.1–D4.9.9, D4.10.1–D4.10.16, D4.11.1–D4.11.14).

## Prossimo task preciso

Milestone E — stabilizzazione (approvata dall'utente il 06/12/2026, senza ampliare lo
scope): prove dell'utente sul Kindle Colorsoft con la alpha.12, correzioni di quanto
emerge, prestazioni con librerie grandi sul dispositivo, migrazione facoltativa da
SimpleUI. Vedi `NEXT_TASKS.md`. In alternativa C3 (serve
la rete) o E. Nessuna prerelease o tag senza nuova autorizzazione. Vedi `NEXT_TASKS.md`.
