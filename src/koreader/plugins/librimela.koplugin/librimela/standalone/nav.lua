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

function Nav.showMore(plugin, current)
    local ButtonDialog = require("ui/widget/buttondialog")
    local dialog
    local function act(fn) return function() UIManager:close(dialog); fn() end end
    local f = Nav.fm()
    local buttons = {
        { { text = "Impostazioni di KOReader", callback = act(function()
            if f and f.menu then f.menu:onShowMenu() end end) } },
        { { text = "Statistiche di lettura", callback = act(function()
            require("librimela/standalone/glue").openScreen(plugin, "insights") end) },
          { text = "Luce, Wi-Fi, notte", callback = act(function()
            require("librimela/standalone/quick").show(plugin) end) } },
        { { text = "Cronologia", callback = act(function()
            if f and f.history then f.history:onShowHist() end end) },
          { text = "Raccolte", callback = act(function()
            if f and f.collections then f.collections:onShowColl() end end) } },
        { { text = "File manager di KOReader", callback = act(function()
            if current then UIManager:close(current) end end) } },
        { { text = "Spegni, riavvia, sospendi (⏻)", callback = act(function()
            local UI = require("librimela/ui")
            if plugin and plugin.path then UI.path = plugin.path end
            UIManager:show(require("librimela/controls").PowerSheet:new{})
        end) } },
        { { text = "Torna all'interfaccia nativa", callback = act(function()
            require("librimela/standalone/glue").setMode(plugin, "native")
            local Notification = require("ui/widget/notification")
            UIManager:show(Notification:new{ text = "Interfaccia nativa di KOReader. Per tornare: LibriMela > Home e interfaccia." })
        end) } },
    }
    dialog = ButtonDialog:new{ title = "Altro", title_align = "center", buttons = buttons }
    UIManager:show(dialog)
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
    local ButtonDialog = require("ui/widget/buttondialog")
    local dialog
    local buttons = {}
    local function row(text, fn)
        table.insert(buttons, { { text = text, align = "left", callback = function()
            UIManager:close(dialog)
            fn()
        end } })
    end
    for _, r in ipairs(R.actions(p, it.key, screen)) do
        row(r.text, function() pcall(r.callback) end)
    end
    if #buttons == 0 then row("Apri", function() R.open(p, it.key, screen) end) end
    dialog = ButtonDialog:new{ title = it.title .. ((p.label and p.label ~= "") and (" · " .. p.label) or ""),
        title_align = "left", buttons = buttons }
    UIManager:show(dialog)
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
