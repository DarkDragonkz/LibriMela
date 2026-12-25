# Architettura LibriMela 4 (standalone)

## Ruoli

KOReader = motore e servizi · LibriMela = interfaccia · Tascabile = fornitore di
manga/comics · SimpleUI = solo riferimento tecnico (nessuna dipendenza).

## Moduli nuovi (`librimela/standalone/`)

| Modulo | Responsabilità | Dipende da |
|---|---|---|
| `router.lua` | modalità `ui_mode`, ritorno dal lettore, decisione all'avvio, guardia d'avvio, scheda e cronologia | `settings` |
| `data.lua` | un modulo solo per chi lo usa, scritto in parti in `standalone/data/`: `base` (tabella comune, voci dei fornitori), `covers`, `books` (scansione, categorie, ordine), `shelves` (stati, ricerca, filtri, raccolte, gruppi, scaffali), `stats`, `history`. Dati reali: ReadHistory, BookInfoManager, BookList/DocSettings, statistics.sqlite3 (sola lettura) | API KOReader (tutte opzionali) |
| `widgets.lua` | cornice di ogni schermata (`W.page`), gesti delle schermate a pagine (`W.pagedScreen`), selettore di pagina (`W.pager`); componenti: titolo grande con riga nera, etichetta di sezione, numero grande, scheda e righe «in lettura», schede con sottolineatura, pulsante nero, tessera copertina, segnaposto, barra di stato, barra di navigazione (D98) | `librimela/ui`, `librimela/tokens` |
| `nav.lua` | schede della barra, cambio scheda, voci di «Altro» (foglio per gli ospiti), apertura libro con ritorno, scheda di provenienza (`setParent`/`parentTab`) | router, glue |
| `home.lua` | finestra Home a schermo intero sopra il FileManager | data, router, widgets, nav |
| `home.lua` (scaffale) | Da leggere · Aggiunti (D98): `Data.shelf` + `Data.libraryItems` (scansione in cache 5 min + voci dei fornitori); vista in `Router.state.home_shelf` | data, router |
| `library.lua` | Libreria: scansione della cartella home, griglia paginata adattiva o elenco (`W.listRow`), filtri tipo/stato, ordine (anche per autore), menu «Ordina e mostra», ricerca locale (`Data.select`) | data, router, widgets, nav |
| `insights.lua` | schermata «Lettura» (D1, D3: obiettivi `chooseGoal`/`showGoals`, finiti con `Data.historyStatuses` + `Data.countFinished`, giorno con `Data.dayDetail` da barre e `Data.heatCellAt`): `Data.readingInsights` (SQL per giorno, libri distinti, più letti) + `Data.summarize` (pura, testata); barre `W.barChart`, calendario `W.heatmap` (pittori `paintRect`), altezza del calendario calcolata sullo spazio restante | data, widgets, nav |
| `quick.lua` | pannello rapido (D2): ButtonDialog nativo; luce/calore via `Device:getPowerDevice()` (come `DeviceListener`), notte e aggiornamento come eventi `ToggleNightMode`/`FullRefresh` al FileManager, Wi-Fi con `NetworkMgr:toggleWifiOn/Off`; funzioni pure `percent`, `nextIntensity`, `nextWarmth`, `state`, `labels` testate | nav, widgets, controls |
| `glue.lua` | collegamento con `main.lua`: init FileManager, icona casa, azione Home, menu | router, home |
| `search.lua` | schermata «Cerca» (D5): campo a capsula, ricerche recenti (`search_recent`), risultati della Libreria (`Data.select`), «Mostra tutti nella Libreria», ricerca nei file di KOReader e nelle fonti online (`registry.onlineSearches`) | data, widgets, nav |
| `more.lua` | schermata «Altro» (D5): voci di `Nav.moreItems` raggruppate (`Nav.moreGroups`), versioni in fondo | widgets, nav |
| `../integration/ui.lua` | **UI Integration API 1** (`UI_API.md`, D4.5): barre attorno alla finestra di un ospite, `tokens`, `menu`, `quickPanel`; MINOR 1 (D4.6): `on_refresh`, e ritorno dal lettore con l'ospite in cima (`Router.state.pending_screen`); MINOR 2 (D5): mattoni `largeTitle`, `groupCaption`, `searchField`, `group`, `segmented`, `roundButton` | widgets, nav, glue, actions |
| `../actions.lua` | foglio d'azioni (menu contestuale unico: ⋯, Altro, fornitori, ospiti) | sheet, ui |
| `../content/registry.lua` | **Content Provider API 1** (`CONTENT_API.md`): fornitori, voci in cache, `owns`, `changed` → schermate aperte ridisegnate | logger |

Voci dei fornitori nelle liste: percorso `librimela-ext://<id>/<key>` (mai scritto sul
disco); `Data.extLookup`, `Data.libraryItems` (file meno `owns` + una voce per elemento),
`Data.recentEntries` (cronologia meno `owns` + voci per `recent_time`), `Data.hiddenFn`
(`owns` del fornitore; ripiego sulla cartella di download di un Tascabile non registrato).
Tocco = `open` del fornitore sopra la schermata; pressione = `actions`.

## Ciclo di vita

1. KOReader crea il FileManager → `LibriMela:initFileManager` → `nextTick` →
   `Glue.onFileManager` → `Router.decideOnFileManager()`.
2. Se la Home va mostrata: `Home.open` (pcall; in errore InfoMessage e libreria nativa).
   All'avvio `Router.bootBegin()`; `Home:onShow` → `bootDone()`.
3. Apertura libro da Home/Libreria: `Router.markReturn("home"|"library")`, chiusura Home,
   `FileManager:openFile` (o `ReaderUI:showReader`).
4. ReaderUI trasmette `ShowingReader` a tutte le finestre: la Home si chiude e segna il
   ritorno (vale anche per Tascabile aperto sopra la Home).
5. Chiusura libro (✕ dei controlli = evento `Home`, oppure menu): `ReaderUI:onHome` →
   `onClose` (salva avanzamento, statistiche, cronologia) → nuovo FileManager → punto 1
   → `return_to` → stessa schermata (Libreria: pagina/filtro/ordine/stato/ricerca/vista in `Router.state.library`).

Ordine dei plugin: PluginLoader ordina per percorso, quindi `librimela` si inizializza
prima di `tascabile`; la pagina di Tascabile riaperta dopo un capitolo resta sopra la Home.

## Hook

- Tendina della libreria (4.1.1, `reader_tab.installFM`, da `LibriMela:initFileManager`):
  hook **di classe** su `FileManagerMenu` (`setUpdateItemTable`, `onShowMenu`,
  `_getTabIndexFromLocation`, `onCloseFileManagerMenu`); la stessa tendina del lettore
  senza la parte del libro, prima scheda del menu in alto; `filemanagermenu_tab_index`
  resta nella numerazione di KOReader. Lo scorrimento dall'alto delle schermate di
  LibriMela (`Glue.addTopDrawer`, sull'istanza della schermata) apre questo menu.
- `fm.onHome` **sull'istanza** del FileManager (icona casa → Home LibriMela).
  Originale in `fm._lm_orig_onHome`; rimosso da `Glue.unhookHomeIcon` (cambio modalità);
  sparisce comunque con l'istanza. Mai installato fuori da `standalone`.
- Tendina del lettore (`librimela/reader_tab.lua`, D4.1): hook **di classe** installati
  una volta da `LibriMela:initReader` su `ReaderMenu` (`setUpdateItemTable`,
  `onShowMenu`, `_getTabIndexFromLocation`, `onReadSettings`, `onSaveSettings`,
  `onTapShowMenu`, `onSwipeShowMenu`, `onPressMenu` — menu separati, D32),
  `TouchMenu.updateItems` e `ConfigDialog.update` (riga di azioni nel menu inferiore e,
  da D4.4, menu inferiore ridisegnato da `librimela/config_panel.lua`, in `pcall` con
  ripiego al pannello nativo; vedi `NATIVE_MENUS.md`). Originali in `reader_tab._orig`; `uninstall()` rimette solo
  quelli ancora nostri. La scheda compare solo in modalità standalone; un errore nel pannello mostra la scheda nativa successiva (D27–D29).
- Menu di KOReader ridisegnati (`librimela/touch_menu.lua`, D4.7): hook **di classe**
  installati una volta da `LibriMela:init` (libreria e lettore): `TouchMenu.updateItems`
  (dopo il metodo di KOReader cambia solo l'interno delle righe, la barra e le linee, in
  `pcall`), `ReaderToc.onShowToc` e `ReaderBookmark.onShowBookmark` (segnano l'elenco in
  creazione) e `Menu.init` (opzioni e icone solo per quell'elenco). Da D4.10 anche
  `Menu.updateItems` (dopo: colore di puntini e numeri di pagina delle righe dell'Indice,
  in `pcall`) e il testo dell'orologio del menu in alto (`statusFooter`). Originali in
  `touch_menu._hooks`; `uninstall()` rimette solo quelli ancora nostri. Attivo solo in
  standalone con `menu_restyle` acceso (D51–D55, D70). Da D4.11 `install()` di
  `touch_menu`, `dialogs` e `reader_tab` è tutto o niente: un errore a metà chiama
  `uninstall()` e lascia i metodi di KOReader (D71). `touch_menu`, `dialogs` e
  `annotations` usano lo stesso helper, `librimela/hooks.lua` (`hook`, `unhook`);
  `reader_tab` tiene i suoi originali per classe (`_orig`, `_mine`) con le stesse regole.
- Finestre di KOReader (`librimela/dialogs.lua`, D4.8): hook **di classe** installati
  una volta da `LibriMela:init`, dopo il metodo di KOReader che costruisce la cornice:
  `init` di ButtonDialog, ConfirmBox, MultiConfirmBox, InfoMessage, InputDialog; `update`
  di SpinWidget, DoubleSpinWidget, RadioButtonWidget; `createLayout` di DateTimeWidget.
  Cambiano solo raggio e colore della cornice e il colore delle linee sottili (in `pcall`).
  `IconWidget.init`: per i nomi di `dialogs.ICONS` (triangoli, frecce di pagina, chiudi,
  menu) dà il file svg di LibriMela prima che KOReader cerchi l'icona. Originali in
  `dialogs._hooks`; `uninstall()` rimette solo quelli ancora nostri. Stessa condizione di
  `touch_menu` (standalone, `menu_restyle`) (D56–D59). Da D4.9 anche: `TitleBar.init`
  (prima: serif per i titoli a schermo intero, linea chiara), `NumberPickerWidget.init`,
  `InputText.initTextBox`/`unfocus`, `Notification.init`, `KeyValuePage._populateItems`,
  `FrontLightWidget.layout`, `DictQuickLookup.init`, `NetworkSetting.init`, `VirtualKeyboard.addKeys` (dopo; gli ultimi due dalla 4.1.0) e `Button._undoFeedbackHighlight`
  (rimette il raggio delle sole pillole di LibriMela) (D60–D62).

Nessuna modifica ai file di KOReader.

## Modalità esclusive

- `native`: nessuna Home. Dalla 4.10.7 non si installano gli hook di classe dell'interfaccia
  autonoma (menu in alto, finestre e icone, Indice e annotazioni, tendina, menu inferiore):
  le classi di KOReader restano intatte. Restano attive le funzioni di lettura (temi e CSS,
  intestazione, piè di pagina, segnalibro, immagini calme) e le traduzioni di `l10n.lua`.
  Scegliendo l'interfaccia autonoma (`Glue.setMode`, `Glue.homeAction`) gli hook si
  installano subito, senza riavvio (`LibriMela:installStandaloneHooks`, idempotente);
  tornando alla nativa restano installati ma spenti fino al riavvio.
- `standalone`: Home LibriMela.
- Il modo `simpleui` della 3.x (moduli LibriMela dentro la Home di SimpleUI, `librimela/simpleui.lua`)
  è stato tolto nella 4.10.23 (D89): un `ui_mode = "simpleui"` rimasto nelle impostazioni vale come
  `native` (`Router.mode`), senza domande. Dalla 4.10.26 è tolta anche la convivenza (D4): LibriMela
  non cerca più SimpleUI, e se è caricato si comporta come se non ci fosse.

## Recupero

- Errore nella costruzione della Home → messaggio, resta la libreria nativa.
- Home non completata all'avvio per due volte di fila → libreria nativa al riavvio successivo
  (`Router.bootBegin`/`bootDone`, esito in *LibriMela › Avanzate › Informazioni*).
- Menu LibriMela > Home e interfaccia > Interfaccia nativa; oppure Altro > Torna
  all'interfaccia nativa; oppure cancellare `ui_mode` da `settings/librimela.lua`.

## Mappa delle dipendenze

Le frecce vanno solo verso il basso; ogni modulo di un livello usa solo moduli dei livelli sotto
(o KOReader). I `require` di KOReader opzionali sono in `pcall`.

```
main.lua ─────────────── avvio, versione, scelta degli hook per modo, eventi
  ├─ plugin/ ───────────── le altre parti della classe: updates, actions, menu, diagnostics (common: `lazy`, avvisi)
  │
  ├─ standalone/glue.lua ── collega main.lua con l'interfaccia autonoma
  │     └─ home, library, search, more, insights, booklist, history, updates   (schermate)
  │           └─ nav.lua (barra, apertura libro, ritorno) ─ router.lua (modo, stato, avvio)
  │                 └─ widgets.lua, ../sheet.lua, ../actions.lua               (componenti)
  │                       └─ ../ui.lua (palette, font, pillole)                (design system)
  │
  ├─ hook di classe (solo modo autonomo): reader_tab, touch_menu, dialogs,
  │     config_panel, annotations ─── Settings.standaloneSwitch(chiave)
  ├─ lettura (ogni modo): themes, typography, footer, header, ribbon, highlights,
  │     comics, panel, controls, personalize, sleepscreen, extras, library (3.x)
  ├─ l10n.lua (ogni modo: solo voci che mancano al catalogo italiano)
  └─ updater.lua ─────────── rete, SHA-256, ZIP, installazione, .old

Dati, sotto tutto:
  standalone/data.lua ── ReadHistory, BookInfoManager, DocSettings, statistics.sqlite3 (sola lettura)
  settings.lua ───────── librimela.lua (openStore), openSafe per i registri, standaloneSwitch
  backup.lua ─────────── copie controllate delle impostazioni di KOReader
  content/registry.lua ─ Content Provider API (Tascabile e altri)
  integration/ui.lua ─── UI Integration API (ospiti come Tascabile)
```

Modelli puri, senza widget, testati da soli: `booklist_model`, `history_model`,
`annotations_model`, `update_center`, e le funzioni pure di `data.lua`.

## Persistenza

| File (`koreader/settings/`) | Contenuto | Scrittura |
|---|---|---|
| `librimela.lua` | impostazioni, stato delle schermate, istantanea della griglia di Cover Browser, `v = 2` o nel formato più vecchio (`false` = chiave assente), che dalla 4.10.27 nessuno scrive più: si legge solo per «Ripristina griglia precedente», che rimette una chiave solo se ha ancora il valore della griglia (4.10.28). Le istantanee di SimpleUI (`backup_simpleui`) scritte fino alla 4.10.22 restano nel file ma non si leggono più (D89) | `Settings.openStore` → `LuaSettings`; dalla 4.10.24 nessuna importazione dalla 2.x (D89) |
| `librimela_finished.lua` | libri terminati (percorso, impronta, titolo, data) | `Settings.openSafe` |
| `librimela_stats_aliases.lua` | capitoli dei fornitori → serie, per le statistiche | `Settings.openSafe` |
| `librimela_backup/<data>/` | copie di `settings.reader.lua`, `gestures.lua`, `profiles.lua` | `Backup.copyChecked`: copia valida solo se riuscita e della stessa dimensione |

`openSafe`: un file che esiste ma non si legge viene copiato in `.corrupt-<data>` (una volta per
sessione) prima di ripartire vuoto. `statistics.sqlite3`, sidecar e cronologia sono di KOReader:
LibriMela li legge; scrive solo con le API di KOReader su richiesta dell'utente (stato del libro,
segnalibri e note).

## Aggiornamenti

`updater.lua`: `api.github.com/repos/DarkDragonkz/LibriMela/releases/latest` → confronto semver →
download di `librimela-update-vX.Y.Z.zip` e `.sha256` (host consentiti, `verify = "peer"`, limite
25 MB, timeout 15/120 s) → SHA-256 → `isZip` e `checkEntries` (solo file e cartelle, percorsi
sicuri, 2000 voci, 64 MB) → estrazione in una cartella temporanea e controllo della dimensione →
plugin attuale in `librimela.koplugin.old`, nuovo al suo posto, stili in `styletweaks/` → in caso
di errore la versione precedente torna al suo posto. Sicurezza: `SECURITY.md`; limiti accettati in
`KNOWN_LIMITATIONS.md` §3; revisione del 07/12/2026 in `docs/archivio/SECURITY_REVIEW.md`.

## Prestazioni

Scansione della Libreria limitata a 10 000 file e 8 livelli (riga di avviso oltre il limite), cache
di 5 minuti per la Home (`Data.SCAN_TTL`), nessun indice persistente (D73, `KNOWN_LIMITATIONS.md` L-02 e
K-07). Misure su PC del 07/12/2026: `docs/archivio/PERFORMANCE_REPORT.md`.
