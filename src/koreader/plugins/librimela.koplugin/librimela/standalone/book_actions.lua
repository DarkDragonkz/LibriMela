--[[
LibriMela - the actions on a book (S-04, 14/12/2026, choice of the user on the analysis
of the interface): one sheet, opened by a long press or by ⋯ on a book in every LibriMela
screen (Home, Libreria, Cronologia, Cerca). Before, the long press in the Home left
LibriMela for KOReader's file manager, in Cerca it did nothing, and the Cronologia had
fewer actions.

Apri · Informazioni sul libro · Preferiti · Raccolte… · Stato… · Categoria… · Mostra nella
cartella · (the screen's own, e.g. «Togli dalla cronologia») · Elimina…

Only «Elimina…» deletes a file: it goes through KOReader's dialog, which asks first (D86).
Provider items (Tascabile's series): the provider's own actions, as before.
]]

local Data = require("librimela/standalone/data")

local BA = {}

local function nav() return require("librimela/standalone/nav") end
local function actions() return require("librimela/actions") end

--- A short notice (KOReader's Notification), never a confirmation (D86).
function BA.notify(text)
    local ok, Notification = pcall(require, "ui/widget/notification")
    if ok and Notification then require("ui/uimanager"):show(Notification:new{ text = text }) end
end

local function titleOf(fp, info) return info and info.title or Data.fileTitle(fp) end

--- «Da leggere · In lettura · Abbandonato · Completato», the current one checked.
-- «Da leggere» (D87, 4.10.17) is a status like the others: only summary.status
-- changes, nothing is deleted, so nothing is asked; a short notice says it is done.
function BA.showStatus(fp, info, refresh)
    local cur = info and info.status
    local items = { { text = Data.STATUS_ROW.new, checked = cur == "new" or nil, callback = function()
        if Data.markUnread(fp, cur) then
            if refresh then refresh("status") end
            BA.notify("Segnato «Da leggere»")
        end
    end } }
    for _, s in ipairs(Data.SET_STATUSES) do
        table.insert(items, { text = Data.STATUS_ROW[s], checked = cur == s or nil,
            callback = function()
                if Data.setBookStatus(fp, s) and refresh then refresh("status") end
            end })
    end
    actions().show{ title = "Stato", items = items }
end

--- KOReader's collections with this book ticked: a tap adds or removes it (KOReader
-- writes its own collection file). New collections: KOReader's screen.
function BA.collectionChoices(fp, on_change)
    local items = {}
    for _, c in ipairs(Data.collections()) do
        local on = Data.inCollection(fp, c.id)
        table.insert(items, { text = (on and "✓  " or "") .. c.label, callback = function()
            Data.toggleCollection(fp, c.id)
            if on_change then on_change() end
        end })
    end
    table.insert(items, { text = "Gestisci le raccolte (KOReader)",
        callback = function() nav().nativeCollections() end })
    return items
end

--- Category of a local file (Libro, Manga, Comics) or automatic (from the file).
BA.CATEGORY_LABELS = { books = "Libro", manga = "Manga", comics = "Comics" }
function BA.categoryChoices(fp, on_change)
    local forced = Data.categoryOverride(fp)
    local items = { { text = (forced == nil and "✓  " or "") .. "Automatica (dal file)", callback = function()
        Data.setCategory(fp, nil)
        if on_change then on_change() end
    end } }
    for _, c in ipairs(Data.CATEGORIES) do
        table.insert(items, { text = (forced == c and "✓  " or "") .. BA.CATEGORY_LABELS[c], callback = function()
            Data.setCategory(fp, c)
            if on_change then on_change() end
        end })
    end
    return items
end

--- The items of the sheet for a local book.
-- o.screen: the screen (openBook, showInFolder, redraw); o.from: its id for the way back
-- ("home", "library", "history", "search"); o.refresh(kind): redraw after a change
-- (default: the screen's refresh, when it is shown); o.after_delete(): after «Elimina…»;
-- o.extra: the screen's own items, before «Elimina…».
function BA.items(fp, info, o)
    o = o or {}
    local Nav = nav()
    local screen, from = o.screen, o.from or "home"
    local function refresh(kind)
        if o.refresh then return o.refresh(kind) end
        if screen and screen._shown and type(screen.refresh) == "function" then screen:refresh() end
    end
    local items = {
        { text = "Apri", icon = "page", callback = function() Nav.openBook(fp, screen, from) end },
    }
    local fm = Nav.fm()
    if fm and fm.bookinfo and type(fm.bookinfo.show) == "function" then
        table.insert(items, { text = "Informazioni sul libro", icon = "info", callback = function() fm.bookinfo:show(fp) end })
    end
    local fav = Data.inCollection(fp, "favorites")
    table.insert(items, { text = fav and "Togli dai Preferiti" or "Aggiungi ai Preferiti",
        icon = fav and "bookmark-on" or "bookmark", callback = function()
            Data.toggleFavorite(fp)
            refresh("favorites")
        end })
    if #Data.collections() > 0 then
        table.insert(items, { text = "Raccolte…", icon = "collections", callback = function()
            actions().show{ title = "Raccolte · " .. titleOf(fp, info),
                items = BA.collectionChoices(fp, function() refresh("collections") end) }
        end })
    end
    -- 4.10.3: the reading status, as in KOReader's file manager (parity)
    table.insert(items, { text = "Stato…", icon = "check", callback = function() BA.showStatus(fp, info, refresh) end })
    table.insert(items, { text = "Categoria…", icon = "filter", callback = function()
        actions().show{ title = "Categoria · " .. titleOf(fp, info),
            items = BA.categoryChoices(fp, function() refresh("category") end) }
    end })
    table.insert(items, { text = "Mostra nella cartella", icon = "folder", callback = function() Nav.showInFolder(fp, screen, from) end })
    for _, it in ipairs(o.extra or {}) do table.insert(items, it) end
    -- 4.10.16 (group 4, item 6, D87): deletes the file: KOReader's dialog asks first
    if fm and type(fm.showDeleteFileDialog) == "function" then
        table.insert(items, { text = "Elimina…", icon = "close", callback = function()
            Nav.deleteBook(fp, function()
                if o.after_delete then o.after_delete() else refresh("deleted") end
                BA.notify("Eliminato")
            end)
        end })
    end
    return items
end

--- Long press or ⋯ on a book. Provider items: the provider's own actions menu.
function BA.show(fp, info, o)
    o = o or {}
    if Data.isExt(fp) then return nav().showInFolder(fp, o.screen, o.from or "home") end
    actions().show{ title = titleOf(fp, info), items = BA.items(fp, info, o) }
end

return BA
