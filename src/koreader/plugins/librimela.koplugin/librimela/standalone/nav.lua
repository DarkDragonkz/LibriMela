--[[
LibriMela 4 - bottom bar navigation shared by the standalone screens
(Home, Libreria): which tabs exist, what a tap does, the "Altro" sheet.
Screens are windows above the native FileManager; switching tab closes the
current screen and shows the other one (only one LibriMela screen at a time).
--]]
local Event = require("ui/event")
local UIManager = require("ui/uimanager")
local Router = require("librimela/standalone/router")

local Nav = {}

function Nav.fm()
    local ok, FileManager = pcall(require, "apps/filemanager/filemanager")
    return ok and FileManager.instance or nil
end

--- Tascabile installed and loaded in this FileManager?
function Nav.hasTascabile()
    local f = Nav.fm()
    return f ~= nil and type(f.tascabile) == "table"
end

function Nav.tabs()
    local tabs = {
        { id = "home", label = "Home", icon = "home" },
        { id = "library", label = "Libreria", icon = "library" },
    }
    if Nav.hasTascabile() then table.insert(tabs, { id = "explore", label = "Esplora", icon = "explore" }) end
    table.insert(tabs, { id = "search", label = "Cerca", icon = "search" })
    table.insert(tabs, { id = "more", label = "Altro", icon = "more" })
    return tabs
end

--- Tap on a tab. `current` = the screen widget showing the bar, `here` = its tab id.
function Nav.go(plugin, id, current, here)
    local Glue = require("librimela/standalone/glue")
    if id == here and id ~= "search" then
        if current and current.refresh then current:refresh() end
        return
    end
    if id == "home" or id == "library" then
        Router.go(id)
        if current then UIManager:close(current) end
        Glue.openScreen(plugin, id)
    elseif id == "explore" then
        local f = Nav.fm()
        if f then f:handleEvent(Event:new("TascabileOpen")) end
    elseif id == "search" then
        -- local search in the Libreria (KOReader's file search is one button away)
        local lib = current
        if here ~= "library" then
            if current then UIManager:close(current) end
            lib = Glue.openScreen(plugin, "library")
        end
        if lib and lib.showSearch then lib:showSearch() end
    elseif id == "more" then
        Nav.showMore(plugin, current)
    end
end

--- Items of the «Altro» sheet (pure order, tested). `leave` (optional): closes a
-- plugin window shown over LibriMela (UI Integration API) before an item that
-- shows a LibriMela screen or the file browser, which would stay hidden under it.
function Nav.moreItems(plugin, current, leave)
    local f = Nav.fm()
    local function away(fn) return function() if leave then pcall(leave) end fn() end end
    return {
        { text = "Impostazioni di KOReader", callback = function()
            if f and f.menu then f.menu:onShowMenu() end end },
        { text = "Statistiche di lettura", callback = away(function()
            require("librimela/standalone/glue").openScreen(plugin, "insights") end) },
        { text = "Luce, Wi-Fi, notte", callback = function()
            require("librimela/standalone/quick").show(plugin) end },
        { text = "Cronologia", callback = function()
            if f and f.history then f.history:onShowHist() end end },
        { text = "Raccolte", callback = function() Nav.showCollections(plugin, current, leave) end },
        { text = "File manager di KOReader", callback = away(function()
            if current then UIManager:close(current) end end) },
        { text = "Spegni, riavvia, sospendi (⏻)", callback = function()
            local UI = require("librimela/ui")
            if plugin and plugin.path then UI.path = plugin.path end
            UIManager:show(require("librimela/controls").PowerSheet:new{})
        end },
        { text = "Torna all'interfaccia nativa", callback = away(function()
            require("librimela/standalone/glue").setMode(plugin, "native")
            local Notification = require("ui/widget/notification")
            UIManager:show(Notification:new{ text = "Interfaccia nativa di KOReader. Per tornare: LibriMela > Home e interfaccia." })
        end) },
    }
end

--- KOReader's native collections screen (create, rename, sort the collections).
function Nav.nativeCollections()
    local f = Nav.fm()
    local c = f and f.collections
    if not c then return end
    if type(c.onShowCollList) == "function" then c:onShowCollList() else c:onShowColl() end
end

--- Items of the «Raccolte» sheet (pure order, tested): KOReader's collections, each
-- opening the Libreria filtered on it (D4.6), then KOReader's screen to manage them.
function Nav.collectionItems(plugin, current, leave)
    local Data = require("librimela/standalone/data")
    local items = {}
    for _, c in ipairs(Data.collections()) do
        items[#items + 1] = { text = c.label, callback = function()
            if leave then pcall(leave) end
            Nav.openCollection(plugin, current, c.id)
        end }
    end
    items[#items + 1] = { text = "Gestisci le raccolte (KOReader)", callback = Nav.nativeCollections }
    return items
end

--- Libreria on every kind of book, filtered on one collection (the filter shows in its summary row).
function Nav.openCollection(plugin, current, id)
    local st = Router.state.library
    if type(st) ~= "table" then return end
    -- read the saved preferences first, so the restore does not overwrite this choice
    local okL, Library = pcall(require, "librimela/standalone/library")
    if okL and Library.state then pcall(Library.state, Library) end
    st.filter, st.collection, st.page = "all", id, 1
    Nav.go(plugin, "library", current, current and current._lm_screen)
end

function Nav.showCollections(plugin, current, leave)
    local items = Nav.collectionItems(plugin, current, leave)
    if #items == 1 then return Nav.nativeCollections() end -- no collection yet: KOReader's screen
    return require("librimela/actions").show{ title = "Raccolte", items = items }
end

function Nav.showMore(plugin, current, leave)
    return require("librimela/actions").show{ title = "Altro", items = Nav.moreItems(plugin, current, leave) }
end

--- Open a book from a LibriMela screen; closing the book comes back to `screen`.
function Nav.openBook(fp, current, screen)
    local Data = require("librimela/standalone/data")
    if Data.isExt(fp) then
        -- a provider's item (a series of Tascabile…): the provider shows it over
        -- this screen, which stays underneath for the way back
        local p, it = Data.extLookup(fp)
        if p and it then
            require("librimela/content/registry").open(p, it.key, screen)
        else
            local InfoMessage = require("ui/widget/infomessage")
            UIManager:show(InfoMessage:new{ text = "Questo contenuto non è più disponibile.", timeout = 3 })
            if current and current.refresh then current:refresh() end
        end
        return
    end
    if not Data._fileExists(fp) then
        local InfoMessage = require("ui/widget/infomessage")
        UIManager:show(InfoMessage:new{ text = "Il file non esiste più:\n" .. fp, timeout = 4 })
        return
    end
    Router.markReturn(screen)
    if current then UIManager:close(current) end
    local f = Nav.fm()
    if f and type(f.openFile) == "function" then
        f:openFile(fp)
    else
        require("apps/reader/readerui"):showReader(fp)
    end
end

--- Long press on a provider item: its own actions ("Continua cap. 12"…).
function Nav.showActions(fp, screen)
    local Data = require("librimela/standalone/data")
    local R = require("librimela/content/registry")
    local p, it = Data.extLookup(fp)
    if not (p and it) then return end
    local items = {}
    for _, r in ipairs(R.actions(p, it.key, screen)) do
        local cb = r.callback
        table.insert(items, { text = r.text, callback = function() pcall(cb) end })
    end
    if #items == 0 then table.insert(items, { text = "Apri", callback = function() R.open(p, it.key, screen) end }) end
    require("librimela/actions").show{ title = it.title .. ((p.label and p.label ~= "") and (" · " .. p.label) or ""),
        items = items }
end

--- Close the screen and show the file in the native file browser
-- (provider items: their actions instead).
function Nav.showInFolder(fp, current, screen)
    if require("librimela/standalone/data").isExt(fp) then
        return Nav.showActions(fp, screen or (current and current._lm_screen))
    end
    if current then UIManager:close(current) end
    local f = Nav.fm()
    if f and f.file_chooser then
        f.file_chooser:changeToPath(fp:match("(.*)/") or "/", fp)
    end
end

return Nav
