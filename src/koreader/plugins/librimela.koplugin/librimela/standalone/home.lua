--[[
LibriMela 4 - standalone Home (Apple Books "Home" tab) without SimpleUI.

A full-screen window shown ABOVE KOReader's native FileManager: the file
browser stays alive underneath and is always reachable ("Libreria" tab, or
closing the Home). Nothing of KOReader is patched:
  * opening a book: FileManager:openFile / ReaderUI:showReader (native);
  * ReaderUI broadcasts "ShowingReader" to every window: the Home closes and
    tells the router to come back here when the book is closed;
  * closing the book: ReaderUI:onHome saves progress (onClose) and shows the
    FileManager; LibriMela's FileManager init asks the router and shows the
    Home again (main.lua initFileManager).

Sections (real data only, librimela/standalone/data):
  status bar · "Home" + daily goal ring + streak · Continua a leggere (2 cards)
  · Recenti (cover tiles) · bottom bar Home · Libreria · Esplora · Cerca · Altro
--]]
local Device = require("device")
local Event = require("ui/event")
local Geom = require("ui/geometry")
local GestureRange = require("ui/gesturerange")
local InputContainer = require("ui/widget/container/inputcontainer")
local UIManager = require("ui/uimanager")
local logger = require("logger")
local Data = require("librimela/standalone/data")
local Router = require("librimela/standalone/router")
local Settings = require("librimela/settings")
local W = require("librimela/standalone/widgets")
local Screen = Device.screen

local Home = InputContainer:extend{
    name = "librimela_home",
    covers_fullscreen = true, -- lets UIManager skip painting the file browser below
    plugin = nil,             -- LibriMela instance of the FileManager
}

Home.MARGIN = 28

local function fm()
    local ok, FileManager = pcall(require, "apps/filemanager/filemanager")
    return ok and FileManager.instance or nil
end

--- Tascabile installed and loaded in this FileManager?
function Home.hasTascabile()
    local f = fm()
    return f ~= nil and type(f.tascabile) == "table"
end

function Home.tabs()
    local tabs = {
        { id = "home", label = "Home", icon = "home" },
        { id = "library", label = "Libreria", icon = "library" },
    }
    if Home.hasTascabile() then table.insert(tabs, { id = "explore", label = "Esplora", icon = "explore" }) end
    table.insert(tabs, { id = "search", label = "Cerca", icon = "search" })
    table.insert(tabs, { id = "more", label = "Altro", icon = "more" })
    return tabs
end

function Home:init()
    local sw, sh = Screen:getWidth(), Screen:getHeight()
    self.dimen = Geom:new{ x = 0, y = 0, w = sw, h = sh }
    if Device:hasKeys() then
        self.key_events = { Close = { { Device.input.group.Back } } }
    end
    self:build()
end

function Home:build()
    local BottomContainer = require("ui/widget/container/bottomcontainer")
    local FrameContainer = require("ui/widget/container/framecontainer")
    local HorizontalGroup = require("ui/widget/horizontalgroup")
    local HorizontalSpan = require("ui/widget/horizontalspan")
    local OverlapGroup = require("ui/widget/overlapgroup")
    local TopContainer = require("ui/widget/container/topcontainer")
    local VerticalGroup = require("ui/widget/verticalgroup")
    local VerticalSpan = require("ui/widget/verticalspan")
    local Blitbuffer = require("ffi/blitbuffer")

    local sw, sh = self.dimen.w, self.dimen.h
    local m = W.px(Home.MARGIN)
    local w = sw - 2 * m
    local nav_h = W.px(W.NAV_H)
    local avail = sh - nav_h
    self.missing = {}

    local content = VerticalGroup:new{ align = "left" }
    local function add(widget, h)
        table.insert(content, widget)
        avail = avail - h
    end
    add(VerticalSpan:new{ width = W.px(6) }, W.px(6))
    self.status_slot = W.statusBar(w)
    add(self.status_slot, W.px(30))
    add(self:header(w), W.px(86))

    local recent = Data.recentFiles(2 + 8)
    if #recent == 0 then
        add(VerticalSpan:new{ width = W.px(40) }, W.px(40))
        add(W.text("Nessun libro letto di recente.", 18, { color = W.C.text2 }), W.px(30))
        add(VerticalSpan:new{ width = W.px(12) }, W.px(12))
        add(W.text("Tocca «Libreria» per scegliere un libro.", 16, { color = W.C.text2 }), W.px(26))
    else
        -- Continua a leggere: the two most recent
        add(VerticalSpan:new{ width = W.px(10) }, W.px(10))
        add(W.sectionTitle("Continua a leggere", w), W.px(46))
        local gap = W.px(14)
        local ch = W.px(150)
        local cw = math.floor((w - gap) / 2)
        local row = HorizontalGroup:new{ align = "top" }
        for i = 1, math.min(2, #recent) do
            table.insert(row, self:card(recent[i], cw, ch))
            if i < math.min(2, #recent) then table.insert(row, HorizontalSpan:new{ width = gap }) end
        end
        add(row, ch)

        -- Recenti: cover tiles, as many rows as fit
        local rest = {}
        for i = 3, #recent do table.insert(rest, recent[i]) end
        local cols = 4
        local tgap = W.px(18)
        local tw = math.floor((w - (cols - 1) * tgap) / cols)
        local th = W.tileHeight(tw)
        local title_h = W.px(20) + W.px(46)
        if #rest > 0 and avail >= title_h + th then
            add(VerticalSpan:new{ width = W.px(20) }, W.px(20))
            add(W.sectionTitle("Recenti", w), W.px(46))
            local rows = math.min(math.ceil(#rest / cols), math.floor(avail / (th + tgap)))
            for r = 1, rows do
                local hg = HorizontalGroup:new{ align = "top" }
                for c = 1, cols do
                    local fp = rest[(r - 1) * cols + c]
                    if not fp then break end
                    if c > 1 then table.insert(hg, HorizontalSpan:new{ width = tgap }) end
                    table.insert(hg, self:tile(fp, tw))
                end
                if r > 1 then add(VerticalSpan:new{ width = tgap }, tgap) end
                add(hg, th)
            end
        end
    end

    local body = FrameContainer:new{
        padding = 0, padding_left = m, padding_right = m, margin = 0, bordersize = 0,
        background = Blitbuffer.COLOR_WHITE,
        TopContainer:new{ dimen = Geom:new{ w = w, h = sh - nav_h }, content },
    }
    Router.state.tab = "home"
    local nav = W.navBar(sw, Home.tabs(), "home", function(id) self:onTab(id) end)
    self[1] = FrameContainer:new{
        padding = 0, margin = 0, bordersize = 0, background = Blitbuffer.COLOR_WHITE,
        OverlapGroup:new{
            dimen = Geom:new{ w = sw, h = sh },
            body,
            BottomContainer:new{ dimen = Geom:new{ w = sw, h = sh }, nav },
        },
    }
end

--------------------------------------------------------------------------
-- Sections
--------------------------------------------------------------------------
function Home:header(w)
    local CenterContainer = require("ui/widget/container/centercontainer")
    local HorizontalGroup = require("ui/widget/horizontalgroup")
    local HorizontalSpan = require("ui/widget/horizontalspan")
    local LeftContainer = require("ui/widget/container/leftcontainer")
    local OverlapGroup = require("ui/widget/overlapgroup")
    local RightContainer = require("ui/widget/container/rightcontainer")
    local VerticalGroup = require("ui/widget/verticalgroup")
    local h = W.px(86)
    local group = OverlapGroup:new{
        dimen = Geom:new{ w = w, h = h },
        LeftContainer:new{ dimen = Geom:new{ w = w, h = h },
            W.text("Home", nil, { face = W.serifFace(40, true), bold = true }) },
    }
    local stats = Data.readingStats()
    if stats then
        local goal_min = tonumber(Settings.read("home_daily_goal_min")) or 0
        local today_min = math.floor((stats.today_secs or 0) / 60)
        local right = HorizontalGroup:new{ align = "center" }
        if goal_min > 0 then
            local d = W.px(60)
            table.insert(right, OverlapGroup:new{
                dimen = Geom:new{ w = d, h = d },
                W.ring(d, math.min(1, today_min / goal_min)),
                CenterContainer:new{ dimen = Geom:new{ w = d, h = d },
                    VerticalGroup:new{ align = "center",
                        W.text(tostring(today_min), 16, { bold = true }),
                        W.text("/" .. goal_min .. " min", 9, { color = W.C.text2 }) } },
            })
        else
            table.insert(right, VerticalGroup:new{ align = "right",
                W.text(tostring(today_min), 20, { bold = true }),
                W.text("min oggi", 12, { color = W.C.text2 }) })
        end
        table.insert(right, HorizontalSpan:new{ width = W.px(14) })
        table.insert(right, VerticalGroup:new{ align = "left",
            W.text(tostring(stats.streak), 20, { bold = true }),
            W.text(stats.streak == 1 and "giorno di fila" or "giorni di fila", 12, { color = W.C.text2 }) })
        table.insert(group, RightContainer:new{ dimen = Geom:new{ w = w, h = h }, right })
    end
    return group
end

--- Cover provider for a card/tile: cached cover or placeholder; remembers
-- files the Cover Browser has not indexed yet.
function Home:coverFn(fp, info)
    return function(cw, ch)
        local bb = Data.cover(fp, cw - W.px(2), ch - W.px(2))
        if bb then self.has_images = true end
        if not bb and not info.indexed then table.insert(self.missing, fp) end
        return W.cover(bb, info.title, info.authors, cw, ch)
    end
end

function Home:card(fp, cw, ch)
    local info = Data.bookInfo(fp)
    return W.continueCard{
        name = "book:" .. fp, title = info.title, authors = info.authors, kind = info.kind,
        percent = info.percent, width = cw, height = ch, cover = self:coverFn(fp, info),
        callback = function() self:openBook(fp) end,
        hold_callback = function() self:showInFolder(fp) end,
    }
end

function Home:tile(fp, tw)
    local info = Data.bookInfo(fp)
    return W.coverTile{
        name = "book:" .. fp, title = info.title, kind = info.kind, percent = info.percent,
        width = tw, cover = self:coverFn(fp, info),
        callback = function() self:openBook(fp) end,
        hold_callback = function() self:showInFolder(fp) end,
    }
end

--------------------------------------------------------------------------
-- Actions
--------------------------------------------------------------------------
function Home:openBook(fp)
    if not Data._fileExists(fp) then
        local InfoMessage = require("ui/widget/infomessage")
        UIManager:show(InfoMessage:new{ text = "Il file non esiste più:\n" .. fp, timeout = 4 })
        return
    end
    Router.markReturnHome()
    UIManager:close(self)
    local f = fm()
    if f and type(f.openFile) == "function" then
        f:openFile(fp)
    else
        require("apps/reader/readerui"):showReader(fp)
    end
end

function Home:showInFolder(fp)
    UIManager:close(self)
    local f = fm()
    if f and f.file_chooser then
        local dir = fp:match("(.*)/") or "/"
        f.file_chooser:changeToPath(dir, fp)
    end
end

function Home:onTab(id)
    if id == "home" then
        self:refresh()
    elseif id == "library" then
        Router.go("library")
        UIManager:close(self)
        local f = fm()
        -- the native library at the home folder (Cover Browser grid if enabled)
        if f and type(f._lm_orig_onHome) == "function" then f:_lm_orig_onHome() end
    elseif id == "explore" then
        local f = fm()
        if f then f:handleEvent(Event:new("TascabileOpen")) end
    elseif id == "search" then
        local f = fm()
        if f and f.filesearcher and type(f.filesearcher.onShowFileSearch) == "function" then
            f.filesearcher:onShowFileSearch()
        end
    elseif id == "more" then
        self:showMore()
    end
end

function Home:showMore()
    local ButtonDialog = require("ui/widget/buttondialog")
    local dialog
    local function act(fn) return function() UIManager:close(dialog); fn() end end
    local f = fm()
    local buttons = {
        { { text = "Impostazioni di KOReader", callback = act(function()
            if f and f.menu then f.menu:onShowMenu() end end) } },
        { { text = "Cronologia", callback = act(function()
            if f and f.history then f.history:onShowHist() end end) },
          { text = "Raccolte", callback = act(function()
            if f and f.collections then f.collections:onShowColl() end end) } },
        { { text = "File manager di KOReader", callback = act(function() UIManager:close(self) end) } },
        { { text = "Spegni, riavvia, sospendi (⏻)", callback = act(function()
            require("librimela/ui").path = self.plugin and self.plugin.path or require("librimela/ui").path
            UIManager:show(require("librimela/controls").PowerSheet:new{})
        end) } },
        { { text = "Torna all'interfaccia nativa", callback = act(function()
            Router.setMode("native")
            UIManager:close(self)
            local Notification = require("ui/widget/notification")
            UIManager:show(Notification:new{ text = "Interfaccia nativa di KOReader. Per tornare: LibriMela > Home e interfaccia." })
        end) } },
    }
    dialog = ButtonDialog:new{ title = "Altro", title_align = "center", buttons = buttons }
    UIManager:show(dialog)
end

--------------------------------------------------------------------------
-- Life cycle
--------------------------------------------------------------------------
function Home:refresh()
    self:free()
    self:build()
    UIManager:setDirty(self, function() return "ui", self.dimen, self.has_images end)
end

function Home:onShow()
    Router.bootDone()
    UIManager:setDirty(self, function() return "flashui", self.dimen, self.has_images end)
    self:indexMissing()
    return true
end

--- Covers not in the Cover Browser cache: index them in the background and
-- rebuild once when the job is done (at most ~30 s of polling).
function Home:indexMissing()
    if #self.missing == 0 or self._indexing then return end
    local cw = W.px(150)
    if not Data.indexInBackground(self.missing, cw, math.floor(cw * 3 / 2)) then return end
    self._indexing = true
    local tries = 0
    local function poll()
        tries = tries + 1
        if not self._shown then return end
        if Data.isIndexing() and tries < 30 then
            UIManager:scheduleIn(1, poll)
            return
        end
        self._indexing = nil
        self:refresh()
    end
    self._poll = poll
    UIManager:scheduleIn(1, poll)
end

function Home:onShowingReader()
    -- a book is being opened from here or from a window above (Tascabile…)
    Router.markReturnHome()
    UIManager:close(self)
end

function Home:onCloseWidget()
    self._shown = false
    if self._poll then UIManager:unschedule(self._poll) end
    self:free()
end

function Home:onClose()
    UIManager:close(self)
    return true
end

function Home:onResume()
    -- clock / battery after a suspend
    if self._shown then self:refresh() end
end

--- Show the Home (with a fallback to the native library on any error).
function Home.open(plugin)
    local ok, home = pcall(Home.new, Home, { plugin = plugin })
    if not ok then
        logger.warn("LibriMela: Home failed", home)
        Router.bootDone()
        local InfoMessage = require("ui/widget/infomessage")
        UIManager:show(InfoMessage:new{ text = "La Home di LibriMela non si è aperta: resta la libreria di KOReader.\n\n" .. tostring(home) })
        return nil
    end
    home._shown = true
    UIManager:show(home)
    return home
end

return Home
