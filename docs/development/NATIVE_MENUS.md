# Menu nativi di KOReader — matrice (D4.4)

Stato al 06/12/2026. **La parità grafica con SimpleUI non è raggiunta**: è ridisegnato il menu
inferiore del lettore; molte finestre native restano con l'aspetto di KOReader.

Regole per ogni adattamento:
- l'adapter agisce tramite i metodi del widget nativo (callback, eventi, salvataggio restano
  di KOReader);
- l'adapter è dentro `pcall`; se fallisce resta il widget nativo;
- l'hook è reversibile e idempotente (`reader_tab._orig`, `uninstall()`);
- si attiva solo in modalità standalone.

## Matrice

| Schermata | Componente KOReader | Integrazione | Stile LibriMela | Stato | Rischi | Test |
|---|---|---|---|---|---|---|
| Menu inferiore del lettore | `ConfigDialog`, `ConfigOption`, `ReaderConfig`; opzioni da `creoptions.lua` (EPUB) e `koptoptions.lua` (PDF, CBZ, capitoli di Tascabile) | hook di classe `ConfigDialog.update` (`reader_tab.lua`) → `config_panel.restyle` in `pcall`; impostazione `config_restyle` | scheda con angoli superiori arrotondati e maniglia, riga di azioni (Indice … Aa, Home), schede con icone ed etichette, selettori a segmenti, slider con −/+ e ⋮, anteprime per margini, interlinea e spaziatura | ✅ D4.4 | opzioni nuove di KOReader: disegnate in base al tipo; tipo sconosciuto → menu nativo intero; metodi interni di ConfigDialog rinominati → errore → menu nativo | 39 test automatici (`config_panel`, ripiego dell'hook); emulatore EPUB/PDF/CBZ, screenshot 130–139 |
| Riga di azioni del menu inferiore | `ConfigDialog` | stesso hook; anche con `config_restyle = false` | pulsanti tondi con etichetta (`UI.buttonRow`) | ✅ D4.1 | — | test dell'hook; screenshot 135–139 |
| Menu superiore del lettore, prima scheda | `TouchMenu`, `ReaderMenu` | hook di classe (D4.1) | tendina: copertina, avanzamento, luce e calore | ✅ D4.1 | un errore mostra la scheda nativa successiva | D4.1.1–D4.1.16 |
| Menu superiore, altre schede | `TouchMenu` | nessuna | nativo | ⏳ (D4.7 proposta) | — | screenshot 169, 182 |
| Raccolte | `FileManagerCollection` | «Altro › Raccolte»: foglio d'azioni con le raccolte, ognuna apre la Libreria filtrata | foglio LibriMela; la gestione resta nativa | ✅ D4.6 | senza raccolte si apre la schermata nativa | D4.6.4, screenshot 165–167 |
| Interruttori dei menu ridisegnati | menu di LibriMela | «Home e interfaccia»: `reader_tab`, `config_restyle` | nativo (TouchMenu) | ✅ D4.6 | — | D4.6.10, screenshot 181 |
| Pannello rapido | prima `ButtonDialog` | sostituito da un foglio LibriMela (`sheet.lua`) | foglio «Controlli» con slider | ✅ D4.2 | — | D4.2.1–D4.2.5 |
| Libreria: ordina e filtra | — | foglio LibriMela | segmenti, maniglia | ✅ D4.3 | — | D4.3.3 |
| Libreria: menu ⋯ | prima `ButtonDialog` | foglio d'azioni LibriMela (`actions.lua`) | righe in una scheda bianca, testo che va a capo | ✅ D4.5 | — | D4.5.10, screenshot 150 |
| Altro, azioni di una voce di Tascabile | prima `ButtonDialog` | foglio d'azioni (`actions.lua`) | come sopra | ✅ D4.5 | — | D4.5.9, screenshot 151 |
| Finestra di Tascabile dentro LibriMela | finestra di Tascabile | UI Integration API 1 (`integration/ui.lua`, `UI_API.md`) | barre, colori, caratteri, menu e pannello rapido di LibriMela | ✅ D4.5 | API diversa o LibriMela spento: Tascabile resta com'è | D4.5.1–D4.5.9, screenshot 141–149 |
| Obiettivi | `ButtonDialog` (`standalone/insights.lua`) | chiamato dal plugin | nativo | ⏳ | — | D3 |
| Ricerca nella Libreria | `InputDialog` e tastiera | chiamato dal plugin | nativo | ⏳ (la tastiera resta nativa) | — | — |
| Conferme, messaggi | `ConfirmBox`, `InfoMessage`, `Notification` | chiamati dal plugin e da KOReader | nativo | ⏳ | molte chiamate in KOReader: serve un hook di classe | — |
| Altre regolazioni della luce | `FrontLightWidget` | aperto dal pannello rapido | nativo | ⏳ | — | — |
| Indice, segnalibri | `ReaderToc`, `ReaderBookmark` (`Menu`) | aperti dalla riga di azioni | nativo | ⏳ | — | — |
| Informazioni sul libro | `BookInfo` | aperto dal menu ⋯ | nativo | ⏳ | — | — |
| Dizionario, evidenziazioni | `DictQuickLookup`, `ReaderHighlight` | nessuna | nativo | ⏳ | — | — |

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
