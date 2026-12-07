# Menu nativi di KOReader — matrice (D4.4)

Stato al 07/12/2026 (4.10.5). **La parità grafica con SimpleUI non è raggiunta**: sono ridisegnati il menu
inferiore del lettore, le schede del menu superiore (D4.7), in modo leggero Indice e
Segnalibri e le finestre di KOReader (D4.8); alcune schermate native restano con l'aspetto
di KOReader solo in parte: dopo D4.9 restano di KOReader la tastiera virtuale (eccezione
documentata), il contenuto grafico di «Mappa del libro» e «Navigatore di pagina», il testo
del dizionario e la vista a copertine delle raccolte (Cover Browser).

Revisione 4.10.5 (punto 7 della richiesta del 07/12): percorse nel lettore e nel file manager le
finestre raggiungibili dai menu. Aggiunte le finestre di testo lungo (`TextViewer`), «Scorri» di
«Vai a» (`SkimToWidget`) e «Stato di lettura del libro» (`BookStatusWidget`, anche a fine
libro); tradotte 77 stringhe di KOReader assenti dal catalogo italiano (menu ⋯, Esporta
evidenziazioni, Timer di lettura, numeri di pagina, errori di rete…, `l10n.lua`). Restano
native, senza cornice da ridisegnare: il riquadro delle note a piè di pagina
(`FootnoteWidget`, bordo 0) e l'ordinamento (`SortWidget`, a schermo intero).
L'interruttore è «Menu e finestre di KOReader ridisegnati» (`menu_restyle`).

Regole per ogni adattamento:
- l'adapter agisce tramite i metodi del widget nativo (callback, eventi, salvataggio restano
  di KOReader);
- l'adapter è dentro `pcall`; se fallisce resta il widget nativo;
- l'hook è reversibile e idempotente (`reader_tab._orig`, `uninstall()`);
- si attiva solo in modalità standalone.

## Matrice

| Schermata | Componente KOReader | Integrazione | Stile LibriMela | Stato | Rischi | Test |
|---|---|---|---|---|---|---|
| Cronologia | `FileManagerHistory` (`onShowHist`), `ReadHistory` (`hist`, `removeItemByPath`, `clearMissing`) | nessun hook: schermata di LibriMela `standalone/history.lua` aperta da Altro → Cronologia; dati letti da `ReadHistory.hist` | titolo grande, filtri a segmenti, gruppi per giorno, righe con ora, barra arancio e ⋯ (D7) | ✅ D7 (4.6.0) | se la schermata non si apre → Cronologia nativa; dal ⋯ «Cronologia di KOReader» | test di `history_model.lua` e del collegamento; emulatore `emu-D7-cronologia-*` |
| Menu inferiore del lettore | `ConfigDialog`, `ConfigOption`, `ReaderConfig`; opzioni da `creoptions.lua` (EPUB) e `koptoptions.lua` (PDF, CBZ, capitoli di Tascabile) | hook di classe `ConfigDialog.update` (`reader_tab.lua`) → `config_panel.restyle` in `pcall`; impostazione `config_restyle` | scheda con angoli superiori arrotondati e maniglia, «Impostazioni di lettura» con ✕ (D7), riga di azioni (Indice … Aa, Home), schede come segmenti di testo in alto (D7), nome sopra il controllo e valore a destra (D7; formato compatto con il nome a sinistra quando la scheda non sta nello schermo), selettori a segmenti con la scelta in nero (D7), slider arancio con −/+ e ⋮, dimensione del carattere come slider A−/A+ (D7), anteprime per margini, interlinea e spaziatura | ✅ D4.4, D7 (4.5.0) | opzioni nuove di KOReader: disegnate in base al tipo; tipo sconosciuto → menu nativo intero; metodi interni di ConfigDialog rinominati → errore → menu nativo | 39 test automatici (`config_panel`, ripiego dell'hook); emulatore EPUB/PDF/CBZ, screenshot 130–139 |
| Riga di azioni del menu inferiore | `ConfigDialog` | stesso hook; anche con `config_restyle = false` | pulsanti tondi con etichetta (`UI.buttonRow`) | ✅ D4.1 | — | test dell'hook; screenshot 135–139 |
| Menu superiore del lettore, prima scheda | `TouchMenu`, `ReaderMenu` | hook di classe (D4.1) | tendina: copertina, avanzamento, luce e calore | ✅ D4.1 | un errore mostra la scheda nativa successiva | D4.1.1–D4.1.16 |
| Menu superiore della libreria, prima scheda | `TouchMenu`, `FileManagerMenu` | hook di classe (4.1.1) | tendina senza il libro: Wi-Fi, notte, aggiorna, spegni, luce e calore; schede di KOReader accanto | ✅ 4.1.1 | un errore mostra la scheda nativa successiva | 4.1.1 |
| Menu superiore, altre schede (lettore e libreria, comprese le impostazioni di KOReader e il menu di LibriMela) | `TouchMenu`, `TouchMenuItem` | hook di classe `TouchMenu.updateItems` (`touch_menu.lua`), dopo il metodo di KOReader, in `pcall`; impostazione `menu_restyle` | righe nel font UI, interruttore a destra per le opzioni sì/no, «›» per i sottomenu, ✓ per la scelta di un elenco, casella piena per «sì/no + sottomenu», linee sottili tra le righe e più scure tra i gruppi, icone LibriMela nella barra con sottolineatura della scheda (anche sopra la tendina) | ✅ D4.7 | cambia solo l'interno delle righe (stessi valori calcolati da KOReader, stesse misure); struttura diversa di una riga → errore → righe native di quella pagina; layout da destra a sinistra → righe native | 22 test automatici (tipi di riga, freccia, icone, hook, ripiego, interruttore); emulatore libreria e lettore, screenshot 183–194, 196–199 |
| Indice e annotazioni (D7) | `ReaderToc` (`toc`, `fillToc`, `getTocIndexByPage`), `ReaderAnnotation.annotations`, `ReaderBookmark` (`gotoBookmark`, `setBookmarkNote`, `removeItem`, `getBookmarkPageString`), `Exporter:onExportCurrentNotes` | hook di classe su `ReaderToc.onShowToc` e `ReaderBookmark.onShowBookmark` (`annotations.lua`, installato dopo `touch_menu`): schermata di LibriMela; impostazione `annotations_screen` | ‹ e titolo del libro, «Indice e annotazioni», schede Indice · Segnalibri · Note · Evidenziazioni, conteggio e «Ordina ›», schede con capitolo, «Pag.», testo nel colore dell'evidenziazione (grigio in bianco e nero e di notte), nota, ⋯; «Esporta annotazioni», «Torna alla lettura» | ✅ D7 (4.7.0) | errore o interruttore spento → elenco di KOReader (riga sotto); dal ⋯ «Indice di KOReader» e «Segnalibri di KOReader» | test di `annotations_model.lua` e del collegamento; emulatore `emu-D7-annotazioni-*` |
| Indice, segnalibri | `ReaderToc`, `ReaderBookmark` (`Menu`) | hook di classe su `ReaderToc.onShowToc` e `ReaderBookmark.onShowBookmark` (segnano l'elenco) e `Menu.init` (solo per quei due elenchi), `Menu.updateItems` (D4.10, colori delle righe); stessa impostazione `menu_restyle` | titolo in serif, linea chiara sotto il titolo, linee sottili tra le righe (Segnalibri: solo se il separatore di KOReader è acceso), icone LibriMela ☰ e ✕; Indice: puntini grigio chiaro, numeri di pagina grigio scuro, capitolo corrente nero (D4.10) | ✅ D4.7 (ridisegno leggero) | righe, triangoli espandi/comprimi e piè di pagina restano di KOReader; puntini e numeri cambiano solo colore; Segnalibri: grigio di KOReader per le pagine successive | test automatici (D4.7 e D4.10); emulatore, screenshot 195 (prima), 201, 202, 247 |
| Raccolte | `FileManagerCollection` | «Altro › Raccolte»: foglio d'azioni con le raccolte, ognuna apre la Libreria filtrata; gestione nativa con l'aspetto degli elenchi (hook su `onShowColl` e `onShowCollList`, come Indice) | foglio LibriMela; elenco delle raccolte e raccolta con titolo serif, linee chiare, icone LibriMela | ✅ D4.6 + D4.9 | la vista a copertine di una raccolta è del Cover Browser | D4.6.4, D4.9.3, screenshot 165–167, 229, 230 (prima: 220) |
| Interruttori dei menu ridisegnati | menu di LibriMela | «Home e interfaccia»: `reader_tab`, `config_restyle`, `menu_restyle` («Menu e finestre di KOReader ridisegnati», D4.7–D4.8) | righe ridisegnate (D4.7) | ✅ D4.6 + D4.7 + D4.8 | — | D4.6.10, D4.7.7, D4.8.7, screenshot 181, 196, 197, 216, 217 |
| Triangoli dell'Indice, frecce di pagina, chiudi, menu | `IconWidget` (icone `control.expand`, `control.collapse`, `chevron.*`, `close`, `appbar.menu`) | hook di classe `IconWidget.init` (`dialogs.lua`): file svg di LibriMela per i nomi in elenco | chevron LibriMela (tratto 2, punte arrotondate) | ✅ D4.8 | nomi fuori elenco: icona di KOReader | 15 test automatici (mappa, file svg, hook); screenshot 212, 213 (prima: 195, 201) |
| Finestre di scelta e di testo | `ButtonDialog`, `InputDialog` («Vai a pagina», scelte dell'evidenziazione…) | hook di classe dopo `init` (`dialogs.lua`) | angoli della scheda (22), bordo grigio, linee chiare tra i pulsanti e sotto il titolo | ✅ D4.8 | cornice non trovata → finestra di KOReader; il campo di testo resta con il bordo nero | test automatici; screenshot 210, 215 (prima: 205) |
| Scelte numeriche | `SpinWidget`, `DoubleSpinWidget`, `RadioButtonWidget`, `DateTimeWidget`, `NumberPickerWidget` | dopo `update` / `createLayout` (cornice) e dopo `NumberPickerWidget.init` (frecce) | cornice e linee (D4.8); ▲▼ come pillole grigie con chevron della stessa altezza (D4.9) | ✅ D4.8 + D4.9 | — | test automatici; screenshot 235, 236 (prima: 225) |
| Pulsanti con bordo dentro le finestre | `Button` (bordo > 0, senza colore) | dentro `restyleWindow` e `NumberPickerWidget.init`: colore di fondo, raggio, `Button:init`/`setIcon` di KOReader; hook su `Button._undoFeedbackHighlight` solo per rimettere il raggio | pillola grigia #EFEFEF senza bordo nero (stesse misure) | ✅ D4.9 | i pulsanti delle righe di ButtonTable (senza bordo) restano come sono | test automatici; screenshot 226, 227, 237 |
| Barre e righe di pulsanti | `ProgressWidget`, `ButtonProgressWidget` | dentro `restyleWindow` | barra nera su grigio arrotondata; righe di pulsanti nello stile grigio sottile di KOReader (`thin_grey_style`) | ✅ D4.9 | — | test automatici; screenshot 226 |
| Campi di testo | `InputText` | dopo `initTextBox` e `unfocus` | angoli arrotondati, bordo grigio; nero mentre si scrive | ✅ D4.9 | i tasti della tastiera virtuale restano di KOReader (eccezione); dalla 4.1.0 la sua cornice è grigia | test automatici; screenshot 234 (prima: 224) |
| Notifiche | `Notification` | dopo `init` | scheda arrotondata con bordo grigio | ✅ D4.9 (solo test automatici) | nell'emulatore la notifica di «Aggiungi questa pagina ai preferiti» non è comparsa nello screenshot | test automatici |
| Titoli delle finestre a schermo intero | `TitleBar` (`fullscreen`) | prima di `TitleBar.init`, solo se il titolo non ha un carattere scelto | serif di LibriMela, linea chiara sotto ogni titolo | ✅ D4.9 | — | test automatici; screenshot 228–232 |
| Pannello rapido | prima `ButtonDialog` | sostituito da un foglio LibriMela (`sheet.lua`) | foglio «Controlli» con slider | ✅ D4.2 | — | D4.2.1–D4.2.5 |
| Libreria: ordina e filtra | — | foglio LibriMela | segmenti, maniglia | ✅ D4.3 | — | D4.3.3 |
| Libreria: menu ⋯ | prima `ButtonDialog` | foglio d'azioni LibriMela (`actions.lua`) | righe in una scheda bianca, testo che va a capo | ✅ D4.5 | — | D4.5.10, screenshot 150 |
| Altro, azioni di una voce di Tascabile | prima `ButtonDialog` | foglio d'azioni (`actions.lua`) | come sopra | ✅ D4.5 | — | D4.5.9, screenshot 151 |
| Finestra di Tascabile dentro LibriMela | finestra di Tascabile | UI Integration API 1 (`integration/ui.lua`, `UI_API.md`) | barre, colori, caratteri, menu e pannello rapido di LibriMela | ✅ D4.5 | API diversa o LibriMela spento: Tascabile resta com'è | D4.5.1–D4.5.9, screenshot 141–149 |
| Obiettivi | prima due `ButtonDialog` (`standalone/insights.lua`) | foglio LibriMela (`sheet.lua`) | scelte segmentate per minuti al giorno e libri all'anno, la scelta si salva subito | ✅ D4.8 | — | 4 test automatici; screenshot 207, 208 (prima: 203, 204) |
| Ricerca nella Libreria | `InputDialog` e tastiera | chiamato dal plugin | finestra e campo come le finestre di testo (D4.9), tastiera con cornice grigia (4.1.0) | ✅ (verificata 4.10.5; i tasti restano di KOReader) | — | `emu-D7-nativo-ricerca-libreria` |
| Conferme, messaggi | `ConfirmBox`, `MultiConfirmBox`, `InfoMessage` | hook di classe dopo `init` (`dialogs.lua`) | cornice e linee come le finestre di scelta | ✅ D4.8 (cornice e linee) | provati solo nei test automatici (stessa cornice di ButtonDialog); `Notification` (barra in alto) resta nativa | test automatici |
| Altre regolazioni della luce | `FrontLightWidget` | dopo `layout` (anche dopo ogni +/−) | cornice, pillole, barra nera su grigio, calore in grigio sottile | ✅ D4.9 | — | screenshot 226, 227, 237, 238 notte (prima: 218) |
| Informazioni sul libro | `BookInfo` (`KeyValuePage`) | titolo (TitleBar) e dopo `KeyValuePage._populateItems` | titolo serif, linea chiara, chiavi in grigio #555, valori neri, chevron di pagina | ✅ D4.9 | anche le altre KeyValuePage (statistiche di KOReader) | test automatici; screenshot 228 (prima: 219) |
| Mappa del libro, Navigatore di pagina | `BookMapWidget`, `PageBrowserWidget` | titolo (TitleBar) e icone | titolo serif, linea chiara, ☰ e ✕ di LibriMela | ✅ D4.9 (titolo) | il contenuto (mappa, miniature) resta di KOReader: è un grafico dei dati del libro; KOReader ha già un tema alternativo nel suo menu | screenshot 231, 232 (prima: 221, 222) |
| Dizionario | `DictQuickLookup` | dopo `init` | cornice, linee chiare, icone LibriMela | ✅ D4.9 | testo della definizione di KOReader | screenshot 233 (prima: 223) |
| Reti Wi-Fi | `NetworkSetting` | dopo `init` | cornice grigia arrotondata con margine interno (prima: bordo nero, angoli vivi) | ✅ 4.1.0 | righe a strisce, icone del segnale e barra delle pagine di KOReader; nell'emulatore solo con reti finte (`tools/audit/lmprobe.koplugin`) | test automatici; `ui-audit` B160 → A160 |
| Tastiera virtuale | `VirtualKeyboard` | dopo `addKeys` (a ogni cambio di livello) | cornice esterna grigia invece di nera | ✅ 4.1.0 | tasti, livelli, popup e inversione al tocco di KOReader (eccezione) | test automatici; `ui-audit` B161 → A161, A162 |
| Scelte dell'evidenziazione | `ReaderHighlight` → `ButtonDialog` | come le finestre di scelta | cornice e linee | ✅ D4.8 | — | screenshot 215 |
| Testi lunghi (descrizione del libro, traduzioni, «Visualizza») | `TextViewer` | `DL.WINDOWS`, dopo `init` | angoli della scheda, bordo grigio, linee chiare tra i pulsanti | ✅ 4.10.5 | struttura diversa → cornice di KOReader | test automatici; emulatore: descrizione di un libro (foto non salvata: testo dell'editore) |
| «Vai a» › Scorri | `SkimToWidget` | `DL.WINDOWS`, dopo `init` | cornice della scheda, pulsanti a pillola grigia, barra arrotondata nera su grigio | ✅ 4.10.5 | come sopra | `emu-D7-nativo-scorri` |
| Stato di lettura del libro (≡ › «Stato di lettura del libro», fine del libro) | `BookStatusWidget` | hook dopo `init` (`DL.restyleBookStatus`) | barra di avanzamento LibriMela, riquadro della recensione arrotondato grigio, stato Lettura / In attesa / Finito come controllo segmentato (pillola nera) | ✅ 4.10.5 | stelle, statistiche, recensione e salvataggio restano di KOReader; senza i campi attesi → aspetto nativo | test automatici; `emu-D7-nativo-stato-prima` / `-dopo` / `-cambio` |
| Stringhe inglesi rimaste | catalogo `it_IT` di KOReader | `l10n.lua` (solo voci mancanti) | — | ✅ 4.10.5 (77 stringhe) | una traduzione di KOReader, se arriva, ha la precedenza | test automatici; `emu-D7-nativo-menu-tradotto` |

## Menu inferiore: come funziona

Il menu viene ridisegnato a ogni `ConfigDialog:update()`. Lo schema delle opzioni viene
letto dalle tabelle di KOReader. Ogni gesto chiama lo stesso metodo che chiamerebbe il widget
nativo:

| Gesto | Metodo di ConfigDialog |
|---|---|
| tocco su una scelta | `onConfigChoose(values, name, event, args, pos, hide_on_apply)` |
| − / + | `onConfigFineTuneChoose(...)` |
| ⋮ | `onConfigMoreChoose(...)` |
| pressione lunga su una scelta | `onMakeDefault(...)` / `onMakeFineTuneDefault(...)` |
| pressione lunga sul nome | `name_text_hold_callback` dell'opzione |
| tocco su una scheda | evento `ShowConfigPanel` |

Per questo restano di KOReader:
- il salvataggio per documento (ReaderConfig);
- i default in `G_reader_settings` (`<prefix>_<name>`);
- le regole `show`/`enabled`;
- i messaggi nativi (per esempio «Margins set to…»).

I tipi di opzione:
- `item_text`, `item_icons`, `toggle` → selettore a segmenti;
- `buttonprogress` → slider trascinabile.

Le opzioni disabilitate sono in grigio. Il pulsante Aa della riga di azioni apre ancora il
pannello semplificato di LibriMela.

Per spegnere il ridisegno, mettere `["config_restyle"] = false` in `settings/librimela.lua`;
la riga di azioni resta. Non esiste ancora una voce di menu per farlo.
