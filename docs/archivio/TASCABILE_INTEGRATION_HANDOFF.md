# Consegna a Tascabile: UI Integration API 1.5 e Content API 1.1

Per chi lavora su Tascabile E-Ink (ramo `main`). LibriMela **non**
modifica il repository di Tascabile: questo documento dice cosa offre LibriMela e cosa
conviene cambiare dall'altra parte. Riferimento completo: [`UI_API.md`](../development/UI_API.md).

## In breve

- **Versione:** `API_VERSION = 1`, `MINOR = 5`. La MINOR 5 è disponibile da LibriMela
  **4.10.0** (richieste 7–12, vedi «Risposta alle richieste 7–12»), la MINOR 4 da
  **4.2.0**, la MINOR 3 dalla **4.1.0**; la MINOR 2 dalla 4.0.0-alpha.13, la MINOR 1 (`on_refresh`) dalla 4.0.0-alpha.11.
- **Novità MINOR 4:** tendina globale (`enableTopDrawer`, `openTopDrawer`,
  `isTopDrawerGesture`), scheda corrente (`currentTab`), «Altro» apre sempre la schermata
  Altro di LibriMela. Contratto per il centro aggiornamenti: vedi «Aggiornamenti» più sotto.
- **Novità MINOR 3 (solo aggiunte, la 1.2 resta identica):** interruttore, barra di
  avanzamento, stati vuoto ed errore, righe con sottotitolo e con interruttore in `group`,
  `roundButton` con contatore, pulsante indietro a chevron, e quattro wrapper per
  conferme, avvisi, messaggi brevi e campi di testo con l'aspetto di LibriMela.
- **Novità MINOR 2:** sei mattoni per costruire le schermate come «Altro» e «Cerca»
  (titolo grande, didascalia, campo a capsula, gruppi di righe, segmenti, pulsante
  tondo) e le icone nelle voci del foglio d'azioni.
- **Cosa cambiare in Tascabile:** la schermata Esplora (foto
  [`ui-audit/before/emu-B003-esplora.png`](../development/ui-audit/before/emu-B003-esplora.png)) è
  l'unica schermata raggiungibile dalla barra di LibriMela con un aspetto diverso.
  Elenco preciso più sotto.

## Come trovare l'API e la versione minima

```lua
local api = package.loaded["librimela/integration/ui"]
local ok = type(api) == "table" and api.API_VERSION == 1 and api.active()
local has_blocks = ok and (api.MINOR or 0) >= 2
local has_13 = ok and (api.MINOR or 0) >= 3 and type(api.progressBar) == "function"
local has_14 = ok and (api.MINOR or 0) >= 4
```

- `active()` è `false` senza LibriMela, con LibriMela in modalità nativa o con SimpleUI:
  Tascabile resta com'è.
- Con `API_VERSION ~= 1`: ignorare l'API (un cambiamento incompatibile).
- Con `MINOR < 2`: usare l'aspetto attuale (stile `librimela` interno di Tascabile).
- Non usare `require`: il modulo si cerca solo in `package.loaded`.

## Funzioni e firme

| Funzione | Argomenti | Restituisce | Da |
|---|---|---|---|
| `active()` | — | `boolean` | 1.0 |
| `tokens()` | — | tabella di stile (colori `#RRGGBB`, caratteri, misure in px già scalati) | 1.0 |
| `area()` | — | `{ x, y, w, h }` tra le due barre | 1.0 |
| `attach(window, o)` | `o = { root, close, tab, on_tab, on_reselect, on_refresh }` | `area()` o `nil` | 1.0 (`on_refresh` 1.1) |
| `update(window)` | — | `boolean` | 1.0 |
| `setTab(window, id)` | `"home"`, `"library"`, `"explore"`, `"search"`, `"more"` | `boolean` | 1.0 |
| `menu{ title, items, on_close }` | voci `{ text, callback, enabled, icon }` | widget o `nil` | 1.0 (`icon` 1.2) |
| `quickPanel()` | — | `boolean` | 1.0 |
| `iconFile(name)` | nome senza `lm-` e `.svg` | percorso o `nil` | 1.0 |
| `largeTitle(text, width)` | testo, px | widget o `nil` | 1.2 |
| `groupCaption(label, width)` | testo, px | widget o `nil` | 1.2 |
| `searchField(o)` | `width`, `on_tap` obbligatori; `text`, `placeholder`, `on_clear` | widget o `nil` | 1.2 |
| `group(o)` | `width`, `rows = { { label, icon, value, chevron, callback } }` | widget o `nil` | 1.2 |
| `segmented(o)` | `width`, `items = { { id, label } }`, `on_select(id)`; `selected` | widget o `nil` | 1.2 |
| `roundButton(o)` | `icon`, `on_tap`; `size` (46); `count` | widget o `nil` | 1.2 (`count` 1.3) |
| `group(o)`, righe 1.3 | in più per riga: `subtitle`; `switch = true/false` con `on_toggle(nuovo)` | widget o `nil` | 1.3 |
| `switch(o)` | `on_change(nuovo)` obbligatorio; `on`, `name` | widget o `nil` | 1.3 |
| `progressBar(o)` | `width`, `value` (0..1) obbligatori; `show_percent`, `height` (6) | widget o `nil` | 1.3 |
| `emptyState(o)` | `width` obbligatorio; `height`, `icon`, `title`, `text`, `action_label`, `on_action` | widget o `nil` | 1.3 |
| `errorState(o)` | come `emptyState`; predefiniti icona `warning`, «Si è verificato un errore», «Riprova» | widget o `nil` | 1.3 |
| `backButton(o)` | `on_tap` obbligatorio; `label` | widget o `nil` | 1.3 |
| `confirm(o)` | `title` e/o `text`; `ok_label` («OK»), `cancel_label` («Annulla»), `on_ok`, `on_cancel` | finestra mostrata o `nil` | 1.3 |
| `alert(o)` | `text` (o una stringa); `timeout` in secondi (nessuno = fino al tocco) | finestra mostrata o `nil` | 1.3 |
| `toast(o)` | `text` (o una stringa); `timeout` (2 s) | finestra mostrata o `nil` | 1.3 |
| `input(o)` | `on_done(testo)` obbligatorio; `title`, `text`, `hint`, `ok_label`, `cancel_label`, `input_type`, `on_cancel` | finestra mostrata o `nil` | 1.3 |

Ogni funzione è protetta: con argomenti sbagliati o un errore interno restituisce
`nil`/`false` e scrive un avviso nel registro di KOReader. Non solleva mai errori.

### Dettagli della MINOR 3

- **Interruttori.** `switch` e le righe con `switch` non cambiano stato da sole: al tocco
  chiamano `on_change(not on)` / `on_toggle(not switch)` e l'ospite ridisegna con il nuovo
  valore (come fa LibriMela in Impostazioni). In una riga con `switch` il valore e il
  chevron sono ignorati: tutta la riga è il bersaglio del tocco.
- **Righe con sottotitolo.** `subtitle` è una seconda riga grigia (14 pt) sotto l'etichetta;
  la riga passa da 52 a 66 px logici. Una stringa vuota equivale a nessun sottotitolo.
- **Contatore.** `count` accetta un numero (> 0; oltre 99 diventa «99+») o una stringa
  breve; `nil`, `0` e `""` non disegnano nulla. Il contatore è un disco nero con testo
  bianco in alto a destra del pulsante.
- **Barra di avanzamento.** Nera su grigio chiaro con estremi arrotondati, la stessa di
  Libreria e Home; `value` fuori da 0..1 viene limitato. `show_percent` aggiunge «42%» a destra.
- **Stati vuoto ed errore.** Centrati nell'area `width × height` (senza `height`: altezza
  del contenuto più 40 px). Il pulsante compare solo con `on_action`.
- **Indietro.** Icona `chevron-left` con eventuale etichetta, bersaglio alto 48 px.
- **Wrapper.** `confirm`, `alert`, `toast` e `input` usano `ConfirmBox`, `InfoMessage` e
  `InputDialog` di KOReader, già ridisegnati da LibriMela: con `title` e `text`, `confirm`
  compone «titolo\n\ntesto», che LibriMela mostra come avviso iOS (titolo in grassetto e
  messaggio centrato, `dialogs.lua`, 4.0.1). Mostrano la finestra e la restituiscono;
  `input` apre anche la tastiera. Senza la MINOR 3 Tascabile continua a usare direttamente
  i widget di KOReader: con LibriMela attivo hanno comunque lo stesso aspetto.

## Ciclo di vita e proprietà delle risorse

- **La finestra è dell'ospite.** Tascabile crea la sua `InputContainer` a schermo intero,
  chiama `attach` e la mostra con `UIManager:show`. LibriMela sostituisce `window[1]`
  con barre + `root`; Tascabile riempie `root` e non tocca più `window[1]`.
- **I mattoni sono dell'ospite.** I widget restituiti da `largeTitle`, `searchField`,
  `group`… diventano figli del `root` di Tascabile: li libera KOReader quando la finestra
  si chiude, come ogni altro widget. Vanno ricostruiti a ogni ridisegno (non tenerli in
  cache: dopo `on_refresh` il tema può essere cambiato).
- **Le callback sono dell'ospite.** LibriMela le chiama nel ciclo eventi di KOReader,
  senza `pcall`: un errore dentro una callback di Tascabile resta di Tascabile.
- **Chiusura.** Quando l'utente tocca un'altra scheda, LibriMela chiama `o.close()`
  e poi mostra la sua schermata. Tascabile salva il suo stato in `close`.
- **Ridisegno.** Dopo un ridisegno, chiamare `update(window)` (ora, batteria, Wi-Fi) e
  fare il refresh di tutto lo schermo.
- **Notte.** `on_refresh` arriva quando il pannello rapido cambia la modalità notte:
  rileggere `tokens()`, ricostruire `root`, ridisegnare. LibriMela non usa una
  tavolozza scura: KOReader inverte lo schermo.

## Esempio: Esplora con i mattoni

```lua
local function buildExplore(self, api)
    local VerticalGroup = require("ui/widget/verticalgroup")
    local VerticalSpan = require("ui/widget/verticalspan")
    local HorizontalGroup = require("ui/widget/horizontalgroup")
    local HorizontalSpan = require("ui/widget/horizontalspan")
    local FrameContainer = require("ui/widget/container/framecontainer")

    local t = api.tokens()
    local area = api.area()
    local m = t.lengths.margin
    local w = area.w - 2 * m
    local col = VerticalGroup:new{ align = "left" }

    table.insert(col, api.largeTitle("Esplora", w))

    -- sezioni di Tascabile come segmenti (al posto delle schede sottolineate)
    local seg_w = w - (46 + 10)  -- spazio per un pulsante tondo a destra
    table.insert(col, HorizontalGroup:new{ align = "center",
        api.segmented{ width = seg_w, selected = self.section, on_select = function(id) self:goSection(id) end,
            items = { { id = "library", label = "Libreria" }, { id = "news", label = "Novità" },
                      { id = "explore", label = "Esplora" } } },
        HorizontalSpan:new{ width = 10 },
        api.roundButton{ icon = "more", on_tap = function() self:showMore() end },
    })

    table.insert(col, VerticalSpan:new{ width = 14 })
    table.insert(col, api.searchField{ width = w, text = self.query, placeholder = "Cerca titoli",
        on_tap = function() self:askQuery() end, on_clear = function() self:setQuery(nil) end })

    table.insert(col, VerticalSpan:new{ width = 18 })
    table.insert(col, api.groupCaption("Fonti", w))
    local rows = {}
    for _, src in ipairs(self.sources) do
        rows[#rows + 1] = { label = src.name, icon = "explore",
            callback = function() self:openSource(src) end }
    end
    table.insert(col, api.group{ width = w, rows = rows })

    return FrameContainer:new{ padding = 0, padding_left = m, margin = 0, bordersize = 0, col }
end
```

Ogni mattone può restituire `nil`: in quel caso usare il widget attuale di Tascabile
(`api.largeTitle(...) or vecchioTitolo(...)`).

## Fallback

| Situazione | Comportamento atteso in Tascabile |
|---|---|
| LibriMela assente o spento | interfaccia di Tascabile, nessun cambiamento |
| `active() == false` (modalità nativa, SimpleUI) | come sopra |
| `API_VERSION ~= 1` | come sopra |
| `MINOR < 2` | barre di LibriMela, stile `librimela` interno (com'è oggi) |
| un mattone restituisce `nil` | il widget equivalente di Tascabile |
| `menu` con `icon` su LibriMela < 1.2 | l'icona è ignorata, la voce resta |
| `MINOR < 3` o funzione 1.3 assente | componenti di Tascabile (`C.empty_state`, barra propria, `ConfirmBox`, `InputDialog`, `InfoMessage`) |
| `count`, `subtitle`, `switch` passati a LibriMela 1.2 | ignorati: pulsante senza contatore, riga senza sottotitolo né interruttore. Per l'interruttore controllare `type(api.switch) == "function"` prima di affidarsi alla riga |

## Cosa cambiare in Esplora (dall'audit del 07/12/2026)

Confronto con le schermate di LibriMela (`ui-audit/after/emu-A004-cerca.png`,
`emu-A005-altro.png`, `emu-A002-libreria.png`):

1. **Titolo.** Oggi: schede sans sottolineate «Libreria · Novità · Esplora · Altro» in
   alto. Dopo: `largeTitle("Esplora")` e le sezioni in un `segmented` sotto il titolo,
   come i filtri della Libreria.
2. **Lente in alto a destra.** È doppia rispetto al campo di ricerca: toglierla o
   sostituirla con `roundButton{ icon = "more" }` per «Altro» di Tascabile.
3. **Campo di ricerca.** Oggi: rettangolo con bordo e angoli piccoli. Dopo:
   `searchField` (capsula grigia senza bordo).
4. **«Cerca in · Tutte le fonti».** Riga isolata: metterla in un `group` con
   `value = "Tutte le fonti"`.
5. **Fonti.** Oggi: titolo serif piccolo e righe a tutta larghezza con filetti. Dopo:
   `groupCaption("Fonti")` e un `group` con una riga per fonte (icona `explore`,
   chevron). La riga secondaria (lingua · tipo) può andare in `value` o restare nel
   titolo della fonte.
6. **Fogli d'azioni.** Aggiungere `icon` alle voci di `menu` (per esempio `page`
   «Apri», `bookmark` «Segui», `folder` «Scarica», `close` «Rimuovi»).

Icone disponibili (`iconFile(name)`): back, bookmark, bookmark-on, chart, chevron-*,
clock, close, collections, contrast, explore, filter, folder, gear, goto, home, library,
menu, moon, more, native, page, power, restart, rotate, scroll, search, sleep, sun,
text, themes, toc, warning (1.3), wifi.

## MINOR 4: tendina globale, schede e aggiornamenti (LibriMela 4.2.0)

### Tendina dall'alto

LibriMela gestisce **una sola** tendina per tutto il sistema. `attach(window, o)` la
installa già sulla finestra principale di Tascabile: in emulatore funziona su Esplora, sulla
pagina di una fonte (BatCave), sul Download Manager e sulla scheda di una serie
(`d61shots/emu-D61-*`). Tascabile **non** deve disegnarne una sua.

Per altre finestre a tutto schermo aperte **senza** `attach` (visori, impostazioni proprie):

```lua
if has_14 and type(api.enableTopDrawer) == "function" then api.enableTopDrawer(win) end
```

Idempotente, solo sull'istanza, nulla da staccare alla chiusura. Con LibriMela 4.1 manca:
la finestra resta com'è.

### Scheda accesa

`api.currentTab()` dice dove si trova l'utente in LibriMela. Un risultato aperto da Cerca
(ricerca online di Tascabile) può accendere `"search"` invece di `"explore"`: passare
`tab = api.currentTab() or "explore"` ad `attach` quando la finestra nasce da una ricerca.

### «Altro»

Dalla 4.2.0 la scheda «Altro» apre sempre la schermata Altro di LibriMela, anche da
Tascabile (P-004 dell'audit). Le voci «Altro» di Tascabile restano raggiungibili da Altro ›
Tascabile E-Ink. Un `on_tab` che restituisce `true` per `"more"` continua a vincere.

### Aggiornamenti (Altro › Aggiornamenti)

La schermata elenca LibriMela, Tascabile e KOReader. Per la riga di Tascabile LibriMela
cerca, sull'istanza del plugin (`FileManager.instance.tascabile`), in quest'ordine:

| Metodo (facoltativo) | Firma | Uso |
|---|---|---|
| `librimelaUpdateStatus()` | `self → { installed, latest, state, checked, error, note }` | stato mostrato nella riga. `state` ∈ `"current"`, `"available"`, `"error"`, `"unknown"`, `"offline"`, `"incompatible"`; `checked` = `os.time()` dell'ultimo controllo; `note` testo breve facoltativo |
| `onTascabileCheckUpdates()` | `self → nil` | azione «Controlla»: avvia il controllo e mostra il risultato con l'interfaccia di Tascabile |
| `onTascabileOpen()` | `self → nil` | ripiego per le versioni senza i due metodi sopra: «Apri Tascabile», nota «Questa versione si aggiorna da Tascabile › Altro» |

Senza `librimelaUpdateStatus` la versione installata viene da
`package.loaded["tascabile/core/context"].VERSION` (presente nella 0.13.0). I metodi possono
essere funzioni o tabelle richiamabili (KOReader avvolge gli `on…` dei plugin). Ogni chiamata
è protetta da `pcall`: un errore diventa «Controllo non riuscito» nella riga, mai un crash.
LibriMela non legge i file né i database di Tascabile.

## Content API 1.1 (LibriMela 4.3.0): azioni e provenienza delle serie

Contratto completo in [`CONTENT_API.md`](../development/CONTENT_API.md), sezione «Versione 1.1». Tutto è
facoltativo: Tascabile 0.13.0 (righe `actions()` 1.0) continua a funzionare uguale, come
verificato nell'emulatore (`ui-audit/d62/`).

Cosa conviene fare in `tascabile/ui/simpleui_library.lua`:

1. **Azioni dichiarate** al posto delle righe `actions()`:
   - `item_actions(key)` → `resume` («Riprendi · Cap. 180»), `info` («Apri la scheda della
     serie»), un id proprio `x_news` con il testo «Mostra le novità (1)», `download`,
     `favorite`/`unfavorite` se Tascabile ha i preferiti, `library_remove` con il testo di
     conferma di Tascabile;
   - `run(key, id, ctx, done)` → le stesse funzioni di oggi. Per lo scaricamento conviene
     restituire `nil` e chiamare `done{ ok = true, changed = true, message = "…" }` alla
     fine (o `done{ ok = false, error = "…" }`).
   Tenere `actions()` per SimpleUI e per LibriMela fino alla 4.2: LibriMela 4.3 mostra prima
   le azioni dichiarate, poi le righe 1.0, quindi conviene non duplicarle (`actions()` vuoto
   quando `reg.MINOR >= 1`).
2. **Stato e avanzamento:** `status` (`finished` quando l'ultimo capitolo è letto,
   `abandoned` se Tascabile ha la pausa) e `progress` 0..1 calcolato da Tascabile. La riga
   mostra la barra solo con `progress`.
3. **Provenienza** (`storage`):
   - `saved`: serie nella libreria senza capitoli scaricati;
   - `downloaded`: almeno un capitolo sul dispositivo;
   - `cache`: solo la cache della lettura online;
   - `imported`: CBZ locali adottati;
   - `online`: nient'altro.
4. **Conteggi uguali al Download Manager (LM-055, LM-014).** Il Download Manager elenca 4
   serie sul dispositivo, la Libreria 2, e il filtro Comics non mostra i Batman. La causa
   probabile è che `items()` dà solo le serie della libreria di Tascabile. Proposta: dare
   anche le serie con capitoli scaricati fuori dalla libreria, con `storage = "downloaded"`
   e `kind = "comic"` per le fonti di fumetti. LibriMela le mostra in Libreria e nel filtro
   Comics senza altre modifiche.

## Risposta alle richieste di Tascabile

Riferimento: `Tascabile-E-Ink/docs/development/LIBRIMELA_API_REQUESTS.md` (07/12/2026),
letto in sola lettura.

| # | Richiesta | Stato in LibriMela 1.3 (4.1.0) |
|---|---|---|
| 1 | `round`, `segmented`, `group`/`row`, `switch` dall'API | **fatta**: 1.2 `roundButton`, `segmented`, `group`, `largeTitle`, `groupCaption`, `searchField`; 1.3 `switch`, righe con `subtitle` e `switch`, `roundButton{ count }`, `backButton` |
| 2 | Conferma in stile foglio | **fatta**: `confirm{ title, text, ok_label, on_ok }`; resta valido usare `ConfirmBox` direttamente |
| 3 | Campo di testo in un foglio | **fatta**: `input{ title, hint, on_done }` (InputDialog ridisegnato, tastiera aperta) |
| 4 | Avviso breve | **fatta**: `toast(text)` (2 s) e `alert{ text, timeout }` |
| 5 | Stato vuoto e avanzamento | **fatta**: `emptyState`, `errorState`, `progressBar` |
| 6 | Visore di testo in un foglio | **non fatta, per scelta**: `TextViewer` di KOReader ha scorrimento, ricerca e selezione che un foglio di LibriMela dovrebbe rifare; con LibriMela attivo ha già il titolo serif e i bordi grigi. Tascabile continua a usarlo |

Richieste aggiunte nell'aggiornamento 1.2 di Tascabile: righe con sottotitolo, icona
«indietro» a chevron e contatore su `roundButton` sono tutte nella 1.3.

D'accordo con la regola di Tascabile: oltre a `MINOR >= 2`, controllare che la funzione
esista (`type(api.segmented) == "function"`) prima di chiamarla.

## Risposta alle richieste 7–12 (LibriMela 4.10.0)

Riferimento: `Tascabile-E-Ink/docs/development/LIBRIMELA_API_REQUESTS.md` (Tascabile 0.19.0),
letto in sola lettura.

| # | Richiesta | Stato in LibriMela 4.10.0 |
|---|---|---|
| 7 | Riga di Tascabile aggiornata dopo «Controlla» | **fatta**: la schermata Aggiornamenti rilegge `librimelaUpdateStatus()` ogni secondo per 2 minuti dopo il tocco e si ridisegna quando lo stato cambia; `onTascabileCheckUpdates` riceve anche una funzione `done` (facoltativa: chiamarla ridisegna subito) |
| 8 | Voce «Tascabile E-Ink» in Altro | **fatta**: gruppo Lettura, apre `onTascabileOpenSettings()` se Tascabile lo offre (impostazioni dirette), altrimenti `onTascabileOpen()`; scheda accesa Esplora |
| 9 | Spiegare i minuti di oggi | **fatta**: pressione lunga sui minuti della Home, testo con le soglie lette dalle impostazioni delle statistiche (`min_sec`, `max_sec`) |
| 10 | Arancio nei token | **fatta**: `tokens().colors.highlight` e `tokens().highlight_on` (MINOR 5) |
| 11 | Contatore fuori dall'icona e «99+» | **fatta**: i numeri erano già «99+»; ora anche `"294"` scritto come testo. Disco fuori dall'icona con `badge_outside = true` (il widget cresce di 9 px logici a destra e in alto): opzione, per non spostare chi usa la MINOR 3 |
| 12 | Voce scelta nei fogli `menu` | **fatta**: `checked = true`, segno di LibriMela a sinistra come nei fogli di LibriMela |

Per la 8, se Tascabile aggiunge `onTascabileOpenSettings()` (funzione semplice sull'istanza, come
`onTascabileCheckUpdates`), la voce apre direttamente «Impostazioni Tascabile».

### Icona download (LibriMela 4.10.1)

Tascabile (0.20.0, prova nell'emulatore) ha lasciato il suo pulsante Download perché LibriMela non
aveva un'icona adatta. Dalla 4.10.1 c'è `download` (`lm-download.svg`). Uso consigliato:
`local f = api.iconFile and api.iconFile("download")`, e se `f` è `nil` resta l'icona di Tascabile.
Le azioni standard `download` e `offline` della Content API la usano già.

## Riconciliazione finale (LibriMela 4.10.10 ↔ Tascabile 0.28.0)

Contratti delle voci che i due progetti si attribuivano a vicenda. Tutti sono soddisfatti nelle
release pubblicate; nessuno chiede altro lavoro a uno dei due repository.

| Voce | Contratto | LibriMela | Tascabile |
|---|---|---|---|
| T-01 titoli lunghi | il fornitore passa il titolo intero; LibriMela lo manda a capo nel foglio d'azioni | dalla 4.0.0-alpha.11 | 0.28.0: niente più taglio a 42 caratteri |
| T-02 serie fuori dalla Libreria | `describe(path)` riconosce gli stessi file di `owns(path)` con `{ device = true }` | usa `describe` nella tendina e nelle statistiche | 0.28.0 |
| T-03 «Da leggere» | `status = "unread"` per una serie da leggere; `reading` / `finished` / `abandoned` per le altre | mostra lo stato ricevuto, non lo ricalcola | 0.28.0: `plan` senza capitoli letti → `unread`; con capitoli letti, stato dai capitoli (scelta di Tascabile) |
| T-04 azioni | `item_actions` con id standard `mark_read`, `mark_unread` e `confirm = { title, text, ok_label }`; azioni proprie `x_…` con `destructive = true` e conferma; `run(key, id, ctx, done)` | ordine, conferma e messaggio di esito (`Nav.runAction`) | 0.28.0: `mark_read`, `mark_unread`, `x_delete` |
| T-05 «Aggiornati» | campo facoltativo `updated_time` (secondi) nelle voci; Content API MINOR 2 | 4.10.10: lettura e ordine «Aggiornati», ripiego su `added_time` | 0.28.0: `updated_time = entry.updated_at` |
| T-06 fonte locale | campo `source` con un nome leggibile anche per i file importati | lo mostra nel filtro «Fonte» | 0.28.0: «File locali» |
| T-07 documentazione C3 | prova del ritorno dalla serie aperta con «Riprendi» | provata (E) | FIN-001: prova rifatta |

Compatibilità: LibriMela 4.10.10 funziona anche con un Tascabile che non esporta `updated_time`
(ordina per data di aggiunta) o che non dichiara le azioni 1.1 (resta «Apri»). Tascabile 0.28.0
funziona con LibriMela precedenti: i campi in più vengono ignorati.

## Verifica

- Test automatici di LibriMela: `tools/test_standalone.lua`, sezione «Action sheet and
  UI Integration API» (MINOR 2: 9 controlli; MINOR 3: 16 controlli, inoltri e fallback) e
  `tools/test_librimela.lua`, «UI pieces for API 1.3» (i widget reali si costruiscono).
- Emulatore: le stesse funzioni costruiscono «Altro» e «Cerca» di LibriMela
  (`ui-audit/after/emu-A004-cerca.png`, `emu-A005-altro.png`).
- Non verificato: Esplora di Tascabile costruita con i mattoni (lavoro dell'altra chat).
