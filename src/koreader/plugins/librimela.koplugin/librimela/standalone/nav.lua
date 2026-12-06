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

--- Close the screen and show the file in the native file browser.
function Nav.showInFolder(fp, current)
    if current then UIManager:close(current) end
    local f = Nav.fm()
    if f and f.file_chooser then
        f.file_chooser:changeToPath(fp:match("(.*)/") or "/", fp)
    end
end

return Nav
