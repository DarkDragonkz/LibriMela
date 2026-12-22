# UI Integration API di LibriMela (versione 1)

Permette a un altro plugin (oggi Tascabile) di mostrare la **sua** finestra dentro
LibriMela, con l'aspetto di LibriMela:
- la barra di stato in alto, che con un tocco apre il pannello rapido;
- la barra in basso, con accesa la scheda da cui si è arrivati;
- gli stessi colori, caratteri e misure;
- lo stesso menu contestuale (foglio d'azioni);
- lo stesso pannello rapido.

È **separata** dalla Content Provider API (`CONTENT_API.md`). Quella dice *cosa* compare
nelle liste di LibriMela; questa dice *come appare* la finestra dell'ospite.
Un plugin può usarne una, l'altra o entrambe.

Codice: `librimela/integration/ui.lua`, foglio d'azioni in `librimela/actions.lua`.
Test: `tools/test_standalone.lua`, sezione «Action sheet and UI Integration API».

## Come trovarla

LibriMela carica il modulo insieme al suo plugin. Lo trova quindi anche un plugin che
parte dopo. L'ospite lo cerca solo tra i moduli già caricati, senza `require`:

```lua
local api = package.loaded["librimela/integration/ui"]
if type(api) == "table" and api.API_VERSION == 1 and api.active() then
    -- dentro LibriMela
end
```

`active()` vale `true` solo se tutte queste condizioni sono vere:
- LibriMela è acceso, in modalità standalone, con un FileManager;
- quel FileManager è ancora aperto: dentro un libro KOReader lo chiude, quindi `active()` è
  `false` (4.10.14; prima restava `true` e l'ospite si apriva sopra il libro con la barra di
  LibriMela senza nessuna scheda accesa).

Fino alla 4.10.25 serviva anche che SimpleUI non gestisse la schermata; dalla 4.10.26 SimpleUI
non si controlla più (D89). Il contratto per gli ospiti non cambia.

Negli altri casi l'ospite resta com'è: un ospite aperto da un libro usa la sua
interfaccia, come con LibriMela spento.

**Dentro un libro, dalla 4.10.14.** Prima `active()` restava `true` se nella sessione si era
aperto un FileManager. Così i fogli che l'ospite mostra nel lettore (in Tascabile: «Capitolo
finito») usavano i mattoni di LibriMela. Adesso nel lettore `active()` è `false`. Per tenere
l'aspetto di LibriMela in quei fogli, l'ospite usa `available()` (MINOR 6, vedi sotto). Senza
quel controllo, i fogli del lettore tornano allo stile dell'ospite: è il ripiego previsto,
nulla si rompe.

## Versioni

- `API_VERSION = 1`. Le aggiunte non cambiano la versione: sale `MINOR`. Prima di usare
  una funzione aggiunta dopo, controllare che esista.
- Un cambiamento che rompe gli ospiti fa salire `API_VERSION`. Un ospite che conosce
  solo la 1 la ignora e resta com'è.
- Quasi tutte le funzioni sono protette: un errore restituisce `nil`/`false` e scrive nel
  registro di KOReader, senza bloccare l'ospite. Non hanno un `pcall` interno `tokens`, `area`,
  `iconFile`, `active`, `available` ed `enableTopDrawer`: in pratica non falliscono, ma un ospite prudente le
  chiama dentro il suo `pcall`.

## Funzioni

| Funzione | Descrizione |
|---|---|
| `active()` | `true` se l'interfaccia di LibriMela è quella sullo schermo |
| `available()` | MINOR 6: `true` se LibriMela è l'interfaccia scelta (acceso, standalone), anche dentro un libro. Basta per i mattoni, non per `attach` |
| `tokens()` | dati di stile, vedi sotto (solo dati, nessun widget) |
| `area()` | `{ x, y, w, h }`: lo spazio dell'ospite tra le due barre |
| `attach(window, o)` | mette le barre attorno a `window` e restituisce `area()`; `nil` se non attivo o se gli argomenti non vanno bene |
| `update(window)` | ridisegna le barre (ora, batteria, Wi-Fi); da chiamare quando l'ospite si ridisegna |
| `setTab(window, id)` | accende un'altra scheda e ridisegna le barre |
| `menu{ title, items, on_close }` | foglio d'azioni di LibriMela (vedi sotto); restituisce il widget o `nil` |
| `quickPanel()` | apre il pannello rapido (luce, calore, Wi-Fi, notte, aggiorna, spegni) |
| `iconFile(name)` | percorso di un'icona di LibriMela (`lm-<name>.svg`), `nil` se non esiste |
| `tabAction(o, id, handled)` | uso interno e test: cosa fa un tocco su una scheda |
| `largeTitle(text, width)` | (MINOR 2) titolo grande serif, come «Altro» e «Cerca» |
| `groupCaption(label, width)` | (MINOR 2) didascalia grigia sopra un gruppo di righe |
| `searchField{ … }` | (MINOR 2) campo di ricerca a capsula grigia con la lente |
| `group{ width, rows }` | (MINOR 2) righe in una scheda arrotondata, con icona e chevron |
| `segmented{ … }` | (MINOR 2) capsula a segmenti, come Tutti · Libri · Manga · Comics |
| `roundButton{ icon, on_tap }` | (MINOR 2) pulsante tondo con icona, come la lente della Libreria; `count` (MINOR 3) |
| `switch{ on, on_change }` | (MINOR 3) interruttore iOS |
| `progressBar{ width, value }` | (MINOR 3) barra di avanzamento di Libreria e Home |
| `emptyState{ … }`, `errorState{ … }` | (MINOR 3) stato vuoto / di errore centrato |
| `backButton{ on_tap, label }` | (MINOR 3) chevron «indietro» |
| `confirm{ … }`, `alert{ … }`, `toast(text)`, `input{ … }` | (MINOR 3) conferma, avviso, messaggio breve, campo di testo con l'aspetto di LibriMela |
| `isTopDrawerGesture`, `openTopDrawer()`, `enableTopDrawer(window)`, `currentTab()` | (MINOR 4) tendina globale e scheda corrente, vedi sotto |

### `attach(window, o)`

| Campo di `o` | Obbligatorio | Uso |
|---|---|---|
| `root` | sì | widget del contenuto. LibriMela lo mette tra le barre; l'ospite lo riempie a `area().w × area().h` |
| `close` | sì | chiude l'ospite, che salva il suo stato. LibriMela la chiama prima di mostrare una sua schermata |
| `tab` | no | scheda da accendere: `"home"`, `"library"`, `"explore"` (predefinita), `"search"`, `"more"` |
| `on_tab(id)` | no | l'ospite gestisce da sé quella scheda e restituisce `true` (Tascabile: «Esplora») |
| `on_reselect()` | no | tocco sulla scheda già accesa |
| `on_refresh()` | no | (MINOR 1) LibriMela ha cambiato qualcosa con cui l'ospite disegna (modalità notte dal pannello rapido; dalla 4.10.28, MINOR 7, anche il livello della «Correzione colori» dal menu): l'ospite rilegge `tokens()`, ricarica il tema e si ridisegna |

`attach` sostituisce `window[1]` con le barre più `root`. Un ospite che ricostruisce la
schermata deve riempire `root`, non sostituire `window[1]`.

`window` resta a schermo intero (`covers_fullscreen`). Il refresh dopo un ridisegno deve
coprire tutto lo schermo, così le barre restano aggiornate.

Cosa succede con un tocco su una scheda:
1. **`on_tab`**: se restituisce `true`, l'ospite ha gestito il tocco.
2. **«Altro»**: il foglio di LibriMela si apre sopra l'ospite. Le voci che mostrano una
   schermata di LibriMela o il file manager chiudono prima l'ospite.
3. **Scheda già accesa**: si chiama `on_reselect`.
4. **Altre schede**: LibriMela chiude l'ospite (`close`) e mostra la sua schermata.

Ritorno dal lettore (D4.6): se l'ospite ha aperto un libro e alla chiusura si riapre da
sé prima della schermata di LibriMela, resta in cima. La schermata di LibriMela (Home o
Libreria) torna quando l'ospite si chiude. LibriMela se ne accorge con un involucro su
`onCloseWidget` della sola istanza agganciata, che chiama sempre il metodo originale.

### `tokens()`

```lua
{
  version = 1,
  night = false,           -- modalità notte = inversione dello schermo di KOReader
  colors = { bg, text, text2, text3, card, card_border, rule, fill, border,
             accent, on_accent, track, disabled },   -- "#RRGGBB"
  fonts = { ui = "cfont", serif = <file o nil>, serif_bold = <file o nil> },
  font_sizes = { title = 26, heading = 20, body = 17, caption = 13, tab = 12 },  -- punti
  lengths = { margin, status_h, nav_h, radius_card, radius_button, radius_cover, gap, row_h },  -- px già scalati
}
```

In modalità notte, LibriMela **non** usa un'altra tavolozza: KOReader inverte tutto lo
schermo (decisione D36). L'ospite disegna con i colori chiari, come LibriMela.

### `menu{ … }`: foglio d'azioni

Le voci hanno la stessa forma di `ButtonDialog`: `items = { { text, callback, enabled }, … }`,
una riga per voce. Dalla MINOR 2 una voce può avere `icon`: il nome di un'icona di
LibriMela (`lm-<icon>.svg`, vedi `iconFile`), disegnata a sinistra del testo.

- Le voci senza testo vengono scartate.
- Con `enabled = false`, o con un `callback` che non è una funzione, la voce è grigia.
- Il testo lungo va a capo.
- Un titolo lungo va nella scheda.
- Con molte voci le righe si abbassano (minimo 34 px logici), così stanno nello schermo.

Lo stesso foglio sostituisce, in LibriMela:
- il ⋯ della Libreria;
- le azioni di una voce di Tascabile;
- «Altro».

## Mattoni delle schermate (MINOR 2)

Sono i pezzi con cui LibriMela costruisce «Altro» e «Cerca». Un ospite li mette nel suo
`root` per avere lo stesso impaginato nell'area tra le barre. Restituiscono widget di
KOReader già pronti; l'ospite li mette in un `VerticalGroup` con i suoi margini
(`tokens().lengths.margin`). Con argomenti sbagliati o un errore restituiscono `nil`.
Prima di usarli: `(api.MINOR or 0) >= 2`.

| Funzione | Argomenti | Risultato |
|---|---|---|
| `largeTitle(text, width)` | testo, larghezza in px | riga alta 72 px logici, serif 40 pt grassetto, a sinistra |
| `groupCaption(label, width)` | testo, larghezza | didascalia grigia (14 pt, `text2`), rientro 16 px |
| `searchField(o)` | `width`, `on_tap` (obbligatori); `text`, `placeholder`, `on_clear` | capsula grigia alta 52 px logici; il tocco chiama `on_tap` (l'ospite apre la sua tastiera); con `text` e `on_clear` compare ✕ |
| `group(o)` | `width`, `rows = { { label, icon, value, chevron, callback } }` | scheda arrotondata con le righe; righe senza `label` scartate; lo chevron compare se c'è un `callback` e nessun `value` (`chevron = false` lo toglie); `nil` se non resta nessuna riga |
| `segmented(o)` | `width`, `items = { { id, label } }`, `on_select(id)` (obbligatori); `selected` | capsula grigia alta 46 px logici; il segmento `selected` è bianco; voci senza `id` o `label` scartate; `nil` se non ne resta nessuna |
| `roundButton(o)` | `icon`, `on_tap` (obbligatori); `size` (46) | cerchio con bordo sottile e icona di LibriMela al centro |

I tocchi interni hanno nomi `guest:…` (`guest:search`, `guest:search:clear`,
`guest:row:<n>`): non si confondono con quelli di LibriMela.

## Aggiunte della MINOR 3 (LibriMela 4.1.0)

Solo aggiunte: le firme della MINOR 2 non cambiano e un ospite scritto per la 1.2
funziona uguale. Prima di usarle: `(api.MINOR or 0) >= 3` **e** `type(api.<funzione>) == "function"`.

| Funzione | Argomenti | Risultato |
|---|---|---|
| `group(o)`, righe | in più `subtitle` (seconda riga grigia, 14 pt; riga 66 px logici) e `switch = true/false` con `on_toggle(nuovo)` | con `switch` la riga mostra l'interruttore al posto di valore e chevron; il tocco su tutta la riga chiama `on_toggle(not switch)` |
| `roundButton(o)` | in più `count`: numero > 0 («99+» oltre 99) o stringa breve | disco nero con testo bianco in alto a destra; `nil`, `0`, `""` nessun contatore |
| `switch(o)` | `on_change(nuovo)` (obbligatorio); `on`, `name` (`guest:switch`) | interruttore 50×30 px logici; il tocco chiama `on_change(not on)`, l'ospite ridisegna |
| `progressBar(o)` | `width`, `value` 0..1 (obbligatori); `show_percent`, `height` (6) | barra nera su `#D2D2D2` con estremi tondi; con `show_percent` «42%» a destra (48 px) |
| `emptyState(o)` | `width` (obbligatorio); `height`, `icon`, `title`, `text`, `action_label` («OK»), `on_action` | icona 48 px, titolo 20 pt grassetto, testo 15 pt grigio, pulsante a capsula solo con `on_action`; tutto centrato |
| `errorState(o)` | come `emptyState` | predefiniti: icona `warning`, «Si è verificato un errore», pulsante «Riprova» |
| `backButton(o)` | `on_tap` (obbligatorio); `label` | icona `chevron-left` 26 px ed etichetta 17 pt; bersaglio alto almeno 48 px (`guest:back`) |
| `confirm(o)` | `title` e/o `text`; `ok_label` («OK»), `cancel_label` («Annulla»), `on_ok`, `on_cancel` | `ConfirmBox` mostrato e restituito; con titolo e testo compone «titolo

testo», mostrato come avviso iOS (titolo in grassetto, messaggio centrato) |
| `alert(o)` | `text` o una stringa; `timeout` (secondi, assente = fino al tocco) | `InfoMessage` mostrato e restituito |
| `toast(o)` | `text` o una stringa; `timeout` (2) | come `alert`, si chiude da solo |
| `input(o)` | `on_done(testo)` (obbligatorio); `title`, `text`, `hint`, `ok_label`, `cancel_label`, `input_type`, `on_cancel` | `InputDialog` con tastiera aperta; OK chiude e chiama `on_done` con il testo |

I wrapper usano i widget di KOReader: senza LibriMela attivo (o con la 1.2) l'ospite può
chiamare direttamente `ConfirmBox`, `InfoMessage` e `InputDialog`, che con LibriMela attivo
sono comunque ridisegnati da `dialogs.lua`. Il visore di testo (`TextViewer`) resta nativo, per
scelta: scorrimento, ricerca e selezione andrebbero rifatti in un foglio di LibriMela.

## Aggiunte della MINOR 4 (LibriMela 4.2.0)

Solo aggiunte; una modifica di comportamento (scheda «Altro»). Prima di usarle:
`(api.MINOR or 0) >= 4` **e** `type(api.<funzione>) == "function"`.

| Funzione | Argomenti | Risultato |
|---|---|---|
| `isTopDrawerGesture(ges, screen_h)` | gesto di KOReader; altezza schermo facoltativa | `true` solo per uno swipe verso il basso che parte nella fascia alta (1/8 dello schermo). Tocchi, pressioni, pan, swipe orizzontali o che partono più in basso: `false`. Pura |
| `openTopDrawer()` | — | apre la tendina di LibriMela (menu superiore di KOReader con la scheda LibriMela per prima); `true` se mostrata, `false` se LibriMela non è attivo |
| `enableTopDrawer(window)` | finestra a tutto schermo con `handleEvent` | avvolge `handleEvent` **dell'istanza**: lo swipe dall'alto apre la tendina prima che i figli (liste) lo consumino; ogni altro evento prosegue invariato. Idempotente (`window._lm_top_drawer`); `true` se installato |
| `currentTab()` | — | scheda di LibriMela in cui si trova l'utente: `"home"`, `"library"`, `"explore"`, `"search"`, `"more"` o `nil` |

Ciclo di vita: `attach(window, o)` chiama già `enableTopDrawer(window)`. L'ospite la chiama
per le **altre** finestre a tutto schermo che apre senza `attach` (impostazioni proprie,
cataloghi, visori). Il wrapper vive sull'istanza e sparisce con la finestra: non c'è nulla da
staccare. Senza LibriMela attivo `openTopDrawer()` restituisce `false` e l'evento passa alla
finestra come prima.

Chiusura della tendina: un tocco fuori dal menu chiude la tendina **e viene consumato**, così
non raggiunge la finestra sotto (prima apriva per errore la riga toccata).

Scheda «Altro»: dalla MINOR 4 `tabAction(o, "more")` restituisce `"leave"` anche quando
l'ospite è aperto: si apre sempre la schermata Altro di LibriMela, uguale da ogni punto. Un
`on_tab` dell'ospite che restituisce `true` vince comunque (`"guest"`).

```lua
local api = package.loaded["librimela/integration/ui"]
if type(api) == "table" and api.API_VERSION == 1 and (api.MINOR or 0) >= 4
        and type(api.enableTopDrawer) == "function" then
    api.enableTopDrawer(my_settings_window)   -- tendina globale anche qui
    local tab = api.currentTab and api.currentTab() or nil
    -- un risultato aperto da Cerca può accendere "search" invece di "explore"
end
```

Fallback: con LibriMela 4.1 (MINOR 3) la tendina funziona solo dove LibriMela l'ha già
installata (le proprie schermate e la finestra passata ad `attach`).

## Aggiunte della MINOR 5 (LibriMela 4.10.0)

Richieste 10–12 di Tascabile (oggi in `docs/archivio/LIBRIMELA_API_REQUESTS.md` del suo
repository). Solo aggiunte:
`(api.MINOR or 0) >= 5`.

| Dove | Aggiunta |
|---|---|
| `tokens()` | `colors.highlight` = arancio di LibriMela (`#C2410C` dalla 4.17.0, prima `#E8590C`; lo stesso di `UI.ACCENT`); `highlight_on` = `true` quando LibriMela lo usa (colori attivi, «Resa dei colori» accesa), altrimenti l'ospite disegna in nero come LibriMela. Di notte valgono le regole di `night` (inversione di KOReader) |
| `roundButton{ count }` | una stringa di sole cifre conta come numero (`"294"` → «99+»); le altre stringhe restano come sono |
| `roundButton{ badge_outside = true }` | disco più piccolo (18 px logici, testo 10 pt) sull'angolo in alto a destra, fuori dall'icona; il widget diventa più grande di metà disco (9 px logici) a destra e in alto. Senza: come la MINOR 3 |
| `menu{ items }` | `checked = true` su una voce: segno di spunta di LibriMela a sinistra, come nei fogli di LibriMela («Ordina per»); una voce con un'`icon` propria la tiene |

Dalla 4.10.1 c'è anche l'icona `download` (`lm-download.svg`: freccia in giù su un vassoio), chiesta
da Tascabile per il pulsante Download. Non cambia la MINOR: l'ospite la cerca con
`iconFile("download")`, che con LibriMela più vecchia risponde `nil`.

## Aggiunte della MINOR 6 (LibriMela 4.10.14)

Solo aggiunte: `(api.MINOR or 0) >= 6`.

| Dove | Aggiunta |
|---|---|
| `available()` | `true` se LibriMela è acceso e in modalità standalone (fino alla 4.10.25 anche senza SimpleUI che gestisse la schermata), **anche dentro un libro** (FileManager chiuso). Vale per i mattoni (`menu`, `tokens`, `iconFile`, `confirm`, `alert`, `toast`, `input`…), che funzionano anche sopra il lettore. Barre e schede (`attach`, `openTopDrawer`) richiedono sempre `active()` |

```lua
local api = package.loaded["librimela/integration/ui"]
local blocks = type(api) == "table" and api.API_VERSION == 1
    and ((tonumber(api.MINOR) or 0) >= 6 and api.available() or api.active())
-- blocks: foglio, token e icone di LibriMela (anche nel lettore)
-- api.active(): in più, barre e schede intorno alla propria finestra
```

## Aggiunte della MINOR 7 (LibriMela 4.10.28)

Solo aggiunte: `(api.MINOR or 0) >= 7`. «Correzione colori» è un'impostazione di LibriMela
(Schermo e refresh, D90; di partenza «Media») che vale per i due plugin: l'ospite la legge, non ne ha una sua.

| Funzione | Cosa fa |
|---|---|
| `colorFix()` | `{ level, saturation, screen_refresh }`: `level` è `"off"`, `"light"`, `"medium"` o `"strong"` (`"off"` sempre su schermo in grigi); `saturation` 1.0 / 1.2 / 1.35 / 1.5; `screen_refresh` `"flashui"` solo a Forte, altrimenti `"ui"` |
| `saturate(bb)` | satura in posto una copertina a colori (blitbuffer RGB) con il valore del livello, prima di disegnarla; una in grigi, o il livello `"off"`, resta com'è. Restituisce `bb`. Chi tiene una cache di copertine mette il livello nella chiave |
| `refreshMode(mode, has_images[, page_change])` | il refresh di una schermata intera: a Forte un cambio pagina (`"ui"`) di una schermata con copertine diventa `"flashui"` (il dither resta `true`); ogni altro modo, `"full"` compreso, torna uguale. Va chiamata per il cambio pagina della schermata: dalla 4.10.29 `page_change = false` (facoltativo, di partenza vero) la lascia a `"ui"` per gli altri ridisegni (risveglio, filtri, download finiti), che a Forte non devono lampeggiare |

Quando l'utente cambia livello, LibriMela chiama `on_refresh` dell'ospite aperto (lo stesso
avviso della modalità notte, MINOR 1). Nei documenti la correzione la fa LibriMela, anche nei
capitoli che apre Tascabile: non serve niente nel lettore.

```lua
local fix = (tonumber(api.MINOR) or 0) >= 7
if fix then api.saturate(cover_bb) end
UIManager:setDirty(self, function()
    return fix and api.refreshMode("ui", self.has_covers) or "ui", self.dimen, true
end)
```

## Aggiunte della MINOR 8 (LibriMela 4.10.36)

Solo aggiunte: `(api.MINOR or 0) >= 8` **e** `type(api.homeAfterReader) == "function"`.

| Funzione | Cosa fa |
|---|---|
| `homeAfterReader()` | `true` se il libro si chiude perché l'utente ha chiesto la Home di LibriMela: la casetta nel menu in alto del lettore, «Home» nel menu del libro, il gesto «LibriMela: Home» (S-13, D92). Resta vera dalla chiusura del libro fino a quando LibriMela mostra la sua schermata per il nuovo FileManager; poi torna `false` |

Un ospite che riapre una sua finestra dopo la lettura (Tascabile, la pagina della serie con
«Torna a Tascabile dopo la lettura») la legge quando prepara la riapertura, cioè all'`init` del
nuovo FileManager: se è vera non riapre, e arriva la Home. Gli altri modi di chiudere il libro
(la ✕ dei controlli, la fine di un capitolo) restano come prima: si torna dove si era.

```lua
local home = (tonumber(api.MINOR) or 0) >= 8 and type(api.homeAfterReader) == "function"
    and api.homeAfterReader()
if state.reopen and not home then --[[ riapri la pagina della serie ]] end
```

## Aggiunte della MINOR 9 (LibriMela 4.11.0)

Aspetto «Mela × giornale» (D98). Solo aggiunte: `(api.MINOR or 0) >= 9` **e** la funzione
che serve. `largeTitle` resta e ora disegna la stessa testata di `screenHead` (titolo con le
grazie sopra la riga nera spessa): un ospite che la usa cambia aspetto senza cambiare codice.

| Funzione | Cosa fa |
|---|---|
| `screenHead(text, width, o)` | testata di una schermata: titolo con le grazie, riga nera di 3 px, alta `lengths().large_title_h` (72). `o.right` = testo grigio o widget a destra (il conteggio «10 titoli», un link); `o.back` = funzione: «‹» prima del titolo e titolo toccabile (`o.back_name` per i test) |
| `sectionLabel(label, width, right)` | etichetta di sezione: quadratino arancio (nero in bianco e nero) e maiuscoletto, alta `section_label_h` (30); `right = { label, callback, name }` = link in maiuscoletto a destra («TUTTI ›») |
| `tabs{ items, active, on_tap, width, right }` | schede con le grazie, la riga arancio sotto quella aperta; `items = { { id, label } }`, `on_tap(id)`; alte `tabs_h` (38) |

Nei `tokens()`: `lengths` ha in più `rule_heavy` (3), `accent_bar` (3), `mark` (9),
`large_title_h`, `section_label_h`, `tabs_h`; `font_sizes` ha `title_large` (42), `label` (12),
`number` (30). Argomenti sbagliati: `nil`, senza errori. `segmented{ … }` (MINOR 2) ha lo stesso
contratto di prima, ma ora disegna schede sottolineate invece della capsula grigia.

## Aggiunte della MINOR 10 (LibriMela 4.11.1)

Solo aggiunte: `(api.MINOR or 0) >= 10` **e** `type(api.autoUpdateCheck) == "function"`,
chiamata dentro `pcall`.

| Funzione | Cosa fa |
|---|---|
| `autoUpdateCheck()` | `true`/`false`: l'interruttore di LibriMela «Controlla da solo una volta al giorno (solo con Wi-Fi acceso)» (`auto_update_check`, acceso di serie). Dentro LibriMela le impostazioni degli aggiornamenti di un ospite non si vedono (S-05), quindi il suo controllo automatico segue questo valore: con `false` non parte. Il controllo a mano («Controlla») resta sempre |

```lua
local auto = true
if (tonumber(api.MINOR) or 0) >= 10 and type(api.autoUpdateCheck) == "function" then
    local ok, v = pcall(api.autoUpdateCheck)
    if ok then auto = v end
end
```

## Aggiunte della MINOR 11 (LibriMela 4.15.0)

Solo aggiunte: `(api.MINOR or 0) >= 11`. Serve all'ospite per sapere che può passare a
`screenHead` un `right` più alto della riga del titolo: un LibriMela più vecchio ignora `grow`
e il `right` alto sale sopra la testata.

| Opzione | Cosa fa |
|---|---|
| `screenHead(text, width, { right = widget, grow = true })` | (G-5) se `right` è più alto della riga del titolo (50 px logici), la testata cresce della differenza: il titolo resta sulla riga nera e la riga passa sotto `right`, per tutta la larghezza. L'altezza totale diventa `lengths().large_title_h` più quella differenza. Senza `grow`, o con un `right` più basso, la testata è quella della MINOR 9 |

Esempio: «Esplora» di Tascabile con «Download» e «Impostazioni» (pulsanti tondi con il nome
sotto, S-14) come `right` della testata di larghezza piena, invece di un `largeTitle` stretto con i
pulsanti accanto (la riga nera si fermava prima dei pulsanti).

```lua
local grow = (tonumber(api.MINOR) or 0) >= 11
local head = grow and api.screenHead("Esplora", inner, { right = buttons, grow = true })
-- head nil (LibriMela più vecchio o errore): la testata di prima
```

## Aggiunte della MINOR 12 (LibriMela 4.16.0)

`(api.MINOR or 0) >= 12`. La testata delle schermate con il titolo grande è più bassa (L-1,
intervista UX del 18/12/2026): titolo con le grazie 26 (era 42), riga del titolo 32 px logici
(era 50), 6 tra riga e linea nera (era 8), testata intera 49 (era 72).

| Cosa | Valore |
|---|---|
| `FONT_SIZES.title_large` | 26 (era 42) |
| `LENGTHS.large_title_h` | 49 (era 72): dai token, non più un numero fisso |
| `LENGTHS.head_row` | 32: riga del titolo (nuova) |
| `LENGTHS.head_button` | 30: pulsanti tondi della testata, che stanno nella riga (nuova) |
| `screenHead(text, width, { right })` | la riga cresce **sempre** fino a un `right` più alto (prima solo con `grow`): niente sale sopra la testata. `grow` resta accettato |

| `openSettings(which)` | (L-5) `"librimela"`: apre il menu in alto di KOReader sulla scheda con «LibriMela» ed entra nelle sue impostazioni; `"koreader"`: il menu sulla scheda dell'ingranaggio. Nel libro aperto se c'è, altrimenti nel file manager. `true` se si sono aperte, mai un errore |

Un ospite che mette pulsanti nella testata li fa di `head_button` e scrive il nome accanto
invece che sotto, così la testata resta alta come quella delle altre schermate (Tascabile 0.47:
Esplora, Download, scheda della serie). Con un LibriMela più vecchio `head_button` manca:
pulsanti di prima.

```lua
local d = (tonumber(api.MINOR) or 0) >= 12 and tonumber(api.LENGTHS.head_button)
-- d nil: pulsanti di prima (48) col nome sotto
```

## Ciclo di vita e ripiego

- La finestra, i mattoni e le callback sono dell'ospite. I mattoni diventano figli di `root` e
  vanno ricostruiti a ogni ridisegno, non tenuti in cache: dopo `on_refresh` il tema può essere
  cambiato. Le callback dell'ospite passate ad `attach` (`on_tab`, `on_reselect`, `close`,
  `on_refresh`) LibriMela le chiama dentro `pcall`. Le callback dei mattoni (`callback`,
  `on_toggle`, `on_select`, `on_tap`…) passano invece direttamente ai widget, senza `pcall`: un
  errore lì resta dell'ospite.
- Toccando un'altra scheda LibriMela chiama `o.close()`, poi mostra la sua schermata: l'ospite
  salva lì il suo stato.
- Ripiego: con LibriMela assente o spento, `active() == false` (modo nativo, dentro un libro) o
  `API_VERSION ~= 1`, l'ospite resta com'è. Un mattone che restituisce `nil`, o una funzione
  assente per la sua `MINOR`, si sostituisce con il widget equivalente dell'ospite.

## Agganci sull'istanza di Tascabile (fuori dall'API)

LibriMela cerca questi metodi facoltativi sull'istanza del plugin (`FileManager.instance.tascabile`
o `ReaderUI.tascabile`). Possono essere funzioni o tabelle richiamabili (KOReader avvolge gli
`on…` dei plugin, `Nav.callable`). Ogni chiamata è in `pcall`: un errore diventa «Controllo non
riuscito» nella riga, mai un crash. LibriMela non legge file né database di Tascabile.

| Aggancio | Firma | Dove lo usa LibriMela |
|---|---|---|
| `librimelaUpdateStatus()` | `self → { installed, latest, state, checked, error, note }`; `state` ∈ `"current"`, `"available"`, `"error"`, `"unknown"`, `"offline"`, `"incompatible"`; `checked` = `os.time()` dell'ultimo controllo | riga di Tascabile in *Altro › Aggiornamenti* (`standalone/update_center.lua`) |
| `onTascabileCheckUpdates(done)` | `self, done facoltativa → nil` | azione «Controlla»/«Aggiorna» della riga. Il controllo di Tascabile è asincrono: la schermata rilegge `librimelaUpdateStatus()` ogni secondo per `Updates.WATCH_SECS` (120 s) e si ridisegna quando cambia; chiamare `done` ridisegna subito |
| `package.loaded["tascabile/core/context"].VERSION` | stringa | versione installata quando manca `librimelaUpdateStatus` (Tascabile 0.13.0) |
| `onTascabileOpen()` | `self → nil` | voce «Tascabile E-Ink» in Altro, quando manca `onTascabileOpenSettings`. Dalla 4.10.25 non è più un ripiego in Aggiornamenti |
| `onTascabileOpenSettings()` | `self → nil` | voce «Tascabile E-Ink» in Altro, se c'è: apre direttamente le impostazioni (`standalone/nav.lua`). Dalla 4.10.36 la scheda resta `"more"` (`currentTab()`): l'«indietro» delle impostazioni può tornare ad Altro (S-11) |
| `tracking()` su `ReaderUI.tascabile` | `self → bool` | il libro aperto è un capitolo di Tascabile (`comics.lua`, `C.tascabile`) |
| eventi `TascabilePrevChapter` / `TascabileNextChapter` | `ui:handleEvent(Event:new(…))`, azioni del Dispatcher registrate da Tascabile | capitolo precedente e successivo dal menu dei fumetti (`comics.lua`, `C.chapter`) e, dalla 4.15.0, «◀ Capitolo» / «Capitolo ▶» nella barra in basso dei comandi del lettore (`controls.lua`) |
| `onTascabileOpenSeries()` su `ReaderUI.tascabile`, evento `TascabileOpenSeries` | `self → nil`, `ui:handleEvent(Event:new("TascabileOpenSeries"))` | (4.15.0, A-1) un tocco sul nome del capitolo in alto nei comandi del lettore apre la scheda della serie del capitolo aperto. LibriMela rende toccabile il nome solo se il metodo c'è (`comics.lua`, `C.canOpenSeries`); il nome viene da `describe(path)` della Content API |

## Tascabile

Ramo `main` di Tascabile, `tascabile/ui/librimela.lua` e `App:hub()` in `tascabile/ui/app.lua`
(stato della 0.40.4). Senza LibriMela, con LibriMela spento o con un'altra versione dell'API
Tascabile resta com'è: si apre su Esplora, con Novità, la ricerca e le fonti, e Altro.

Con LibriMela attivo Tascabile è la scheda Esplora di LibriMela. Dalla 0.40.0 non ha più Home,
Libreria, Cronologia, stili né temi propri: serie, letture e cronologia stanno nella Home, nella
Libreria e in Altro › Cronologia di LibriMela (Content API). La finestra di Tascabile:
- si apre con le barre di LibriMela; la scheda accesa è quella da cui si arriva (`M.tab_for`:
  Home, Libreria o Cerca, altrimenti Esplora);
- non ha schede proprie nel titolo: Novità, Download e le impostazioni si aprono come pagine,
  con «indietro»; le impostazioni si chiamano «Impostazioni Tascabile» (rotella in Esplora);
- prende colori, caratteri e misure dai `tokens()` (`M.palette`), con il solo stile Mela;
- mostra i menu come fogli d'azioni;
- segue la Correzione colori di LibriMela (`colorFix`, `saturate`, `refreshMode`) per le
  copertine e il cambio pagina delle sue schermate.

Il fornitore della Content API passa a Tascabile l'origine di LibriMela (`host_origin`).
Con quella si sceglie la scheda da accendere.
