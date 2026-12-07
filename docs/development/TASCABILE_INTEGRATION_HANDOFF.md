# Consegna a Tascabile: UI Integration API 1.2

Per chi lavora su Tascabile E-Ink (ramo `feature/librimela-content`). LibriMela **non**
modifica il repository di Tascabile: questo documento dice cosa offre LibriMela e cosa
conviene cambiare dall'altra parte. Riferimento completo: [`UI_API.md`](UI_API.md).

## In breve

- **Versione:** `API_VERSION = 1`, `MINOR = 2`. Disponibile da LibriMela **4.0.0-alpha.13**
  (prima release con MINOR 2). MINOR 1 (`on_refresh`) c'è dalla 4.0.0-alpha.11.
- **Novità MINOR 2:** sei mattoni per costruire le schermate come «Altro» e «Cerca»
  (titolo grande, didascalia, campo a capsula, gruppi di righe, segmenti, pulsante
  tondo) e le icone nelle voci del foglio d'azioni.
- **Cosa cambiare in Tascabile:** la schermata Esplora (foto
  [`ui-audit/before/emu-B003-esplora.png`](ui-audit/before/emu-B003-esplora.png)) è
  l'unica schermata raggiungibile dalla barra di LibriMela con un aspetto diverso.
  Elenco preciso più sotto.

## Come trovare l'API e la versione minima

```lua
local api = package.loaded["librimela/integration/ui"]
local ok = type(api) == "table" and api.API_VERSION == 1 and api.active()
local has_blocks = ok and (api.MINOR or 0) >= 2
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
| `roundButton(o)` | `icon`, `on_tap`; `size` (46) | widget o `nil` | 1.2 |

Ogni funzione è protetta: con argomenti sbagliati o un errore interno restituisce
`nil`/`false` e scrive un avviso nel registro di KOReader. Non solleva mai errori.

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
text, themes, toc, wifi.

## Risposta alle richieste di Tascabile

Riferimento: `Tascabile-E-Ink/docs/development/LIBRIMELA_API_REQUESTS.md` (07/12/2026),
letto in sola lettura.

| # | Richiesta | Stato in LibriMela 1.2 |
|---|---|---|
| 1 | `round`, `segmented`, `group`/`row`, `switch` dall'API | **fatta in parte**: `roundButton`, `segmented`, `group` (righe con icona, valore, chevron), in più `largeTitle`, `groupCaption`, `searchField`. `switch` non c'è ancora: Tascabile tiene il suo |
| 2 | Conferma in stile foglio | non come funzione. Con LibriMela attivo, `ConfirmBox` di KOReader ha già angoli, bordo grigio e linee di LibriMela (hook di `dialogs.lua`, D4.8): usare `ConfirmBox` va bene |
| 3 | Campo di testo in un foglio | come la 2: `InputDialog` è già ridisegnato da `dialogs.lua`. LibriMela stessa lo usa per «Cerca» |
| 4 | Avviso breve | come la 2: `InfoMessage` è già ridisegnato da `dialogs.lua` |
| 5 | Stato vuoto e avanzamento | non ancora; candidato per la MINOR 3 |
| 6 | Visore di testo in un foglio | non ancora; `TextViewer` resta nativo con il titolo serif degli schermi interi |

D'accordo con la regola di Tascabile: oltre a `MINOR >= 2`, controllare che la funzione
esista (`type(api.segmented) == "function"`) prima di chiamarla.

## Verifica

- Test automatici di LibriMela: `tools/test_standalone.lua`, sezione «Action sheet and
  UI Integration API» (MINOR 2: 9 controlli).
- Emulatore: le stesse funzioni costruiscono «Altro» e «Cerca» di LibriMela
  (`ui-audit/after/emu-A004-cerca.png`, `emu-A005-altro.png`).
- Non verificato: Esplora di Tascabile costruita con i mattoni (lavoro dell'altra chat).
