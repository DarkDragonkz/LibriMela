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
  · one shelf Recenti | Da leggere | Aggiunti (cover tiles) · Raccolte (pinned
  collections with books, in the space left) · bottom bar Home · Libreria · Esplora · Cerca · Altro
  A section without real content is not shown (D4.10).
--]]
local Device = require("device")
local Geom = require("ui/geometry")
local InputContainer = require("ui/widget/container/inputcontainer")
local UIManager = require("ui/uimanager")
local logger = require("logger")
local Data = require("librimela/standalone/data")
local Router = require("librimela/standalone/router")
local Settings = require("librimela/settings")
local UI = require("librimela/ui")
local W = require("librimela/standalone/widgets")
local Screen = Device.screen

local Home = InputContainer:extend{
    name = "librimela_home",
    covers_fullscreen = true, -- lets UIManager skip painting the file browser below
    plugin = nil,             -- LibriMela instance of the FileManager
}

Home.MARGIN = 28

Home.tabs = function() return require("librimela/standalone/nav").tabs() end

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
    self.status_slot = W.screenStatusBar(w, self.plugin)
    add(self.status_slot, W.px(30))
    add(self:header(w), W.px(86))

    local recent = Data.recentEntries(2 + 8, self.plugin and self.plugin.ui)
    -- D4.10: every section only with real content. Continua a leggere: the two most
    -- recent books not finished nor on hold (those stay in Recenti)
    local cont, rest = Data.continueSplit(recent, 2)
    if #cont > 0 then
        add(VerticalSpan:new{ width = W.px(10) }, W.px(10))
        add(W.sectionTitle("Continua a leggere", w), W.px(46))
        local gap = W.px(14)
        local ch = W.px(150)
        local cw = math.floor((w - gap) / 2)
        local row = HorizontalGroup:new{ align = "top" }
        for i = 1, #cont do
            table.insert(row, self:card(cont[i], cw, ch))
            if i < #cont then table.insert(row, HorizontalSpan:new{ width = gap }) end
        end
        add(row, ch)
    end

    -- one shelf, three views (Recenti · Da leggere · Aggiunti), as many rows as fit;
    -- also without any history (Da leggere, Aggiunti); empty views are not offered
    local landscape = sw > sh
    local tgap = W.px(18)
    local title_h = W.px(20) + W.px(46)
    local cols, tw, th, max_rows = Home.shelfGrid(w, avail, landscape, tgap, title_h, W.tileHeight)
    local shown_shelf = false
    if max_rows > 0 then
        local lists, has = {}, {}
        for _, id in ipairs(Home.SHELVES) do
            lists[id] = self:shelfFiles(id, rest, max_rows * cols)
            has[id] = #lists[id] > 0
        end
        local active = Home.pickShelf(Router.state.home_shelf or "recent", has)
        if active then
            shown_shelf = true
            add(VerticalSpan:new{ width = W.px(20) }, W.px(20))
            add(self:shelfTabs(w, has, active), W.px(46))
            local files = lists[active]
            local rows = math.min(math.ceil(#files / cols), max_rows)
            for r = 1, rows do
                local hg = HorizontalGroup:new{ align = "top" }
                for c = 1, cols do
                    local fp = files[(r - 1) * cols + c]
                    if not fp then break end
                    if c > 1 then table.insert(hg, HorizontalSpan:new{ width = tgap }) end
                    table.insert(hg, self:tile(fp, tw))
                end
                if r > 1 then add(VerticalSpan:new{ width = tgap }, tgap) end
                add(hg, th)
            end
        end
    end

    -- the collections pinned to the Home (Preferiti by default), in the space left
    local colls = Data.homeCollections(Settings.read(Data.HOME_COLLECTIONS_KEY))
    local coll_h = W.px(18) + W.px(36) + W.px(46)
    if #colls > 0 and (avail >= coll_h or landscape) then
        add(VerticalSpan:new{ width = W.px(18) }, W.px(18))
        add(require("ui/widget/container/leftcontainer"):new{ dimen = Geom:new{ w = w, h = W.px(36) },
            W.text("Raccolte", nil, { face = W.serifFace(22, true), bold = true }) }, W.px(36))
        add(self:collectionChips(colls, w), W.px(46))
    end

    if #cont == 0 and not shown_shelf then
        add(VerticalSpan:new{ width = W.px(40) }, W.px(40))
        add(W.text("Nessun libro da mostrare.", 18, { color = W.C.text2 }), W.px(30))
        add(VerticalSpan:new{ width = W.px(12) }, W.px(12))
        add(W.text("Tocca «Libreria» per scegliere un libro.", 16, { color = W.C.text2 }), W.px(26))
    end

    -- 4.10.16 (group 4, item 4): in landscape the shelf is kept and the Home scrolls
    -- above the tab bar
    local shown
    shown, self.cropping_widget = W.scrollIfTaller(content, w, sh - nav_h, self)
    local body = FrameContainer:new{
        padding = 0, padding_left = m, padding_right = m, margin = 0, bordersize = 0,
        background = Blitbuffer.COLOR_WHITE,
        TopContainer:new{ dimen = Geom:new{ w = w, h = sh - nav_h }, shown },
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

--- Shelf grid: columns, tile width and height, rows (0 = no shelf). Portrait: 4
-- columns, as many rows as fit, none when not even one fits. Landscape (4.10.16,
-- group 4): 6 narrower columns and always at least one row; the Home scrolls.
function Home.shelfGrid(w, avail, landscape, tgap, title_h, tileHeight)
    local cols = landscape and 6 or 4
    local tw = math.floor((w - (cols - 1) * tgap) / cols)
    local th = tileHeight(tw)
    local rows = math.floor((avail - title_h + tgap) / (th + tgap))
    if landscape then
        rows = math.max(1, rows)
    elseif avail < title_h + th then
        rows = 0
    else
        rows = math.max(1, rows)
    end
    return cols, tw, th, rows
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
        local today_min = Data.minutes(stats.today_secs or 0)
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
        -- tap on minutes / streak: the "Lettura" statistics screen
        table.insert(group, RightContainer:new{ dimen = Geom:new{ w = w, h = h },
            UI.Tap:new{ name = "insights", callback = function()
                require("librimela/standalone/nav").setParent("insights", "home")
                require("librimela/standalone/glue").openScreen(self.plugin, "insights")
            end, hold_callback = function()
                -- how KOReader counts the minutes (Tascabile request 9)
                UIManager:show(require("ui/widget/infomessage"):new{ text = Data.todayNote(Data.statsLimits()) })
            end, right } })
    end
    return group
end

--- Cover provider for a card/tile: cached cover or placeholder; remembers
-- files the Cover Browser has not indexed yet.
Home.SHELVES = { "recent", "unread", "added" }
Home.SHELF_LABELS = { recent = "Recenti", unread = "Da leggere", added = "Aggiunti" }

--- Shelf shown: the chosen one if it has books, else the first that has (nil = none).
function Home.pickShelf(active, has)
    if has[active] then return active end
    for _, id in ipairs(Home.SHELVES) do
        if has[id] then return id end
    end
    return nil
end

--- "Recenti  Da leggere  Aggiunti" (only views with books): the active one in black.
function Home:shelfTabs(w, has, active)
    local CenterContainer = require("ui/widget/container/centercontainer")
    local HorizontalGroup = require("ui/widget/horizontalgroup")
    local HorizontalSpan = require("ui/widget/horizontalspan")
    local LeftContainer = require("ui/widget/container/leftcontainer")
    local row = HorizontalGroup:new{ align = "center" }
    for _, id in ipairs(Home.SHELVES) do
        if has[id] then
            if #row > 0 then table.insert(row, HorizontalSpan:new{ width = W.px(30) }) end
            local on = id == active
            local label = W.text(Home.SHELF_LABELS[id], nil, { face = W.serifFace(26, on), bold = on,
                color = on and W.C.ink or W.C.text2 })
            -- full-height target (46 px), not just the glyphs
            local target = CenterContainer:new{ dimen = Geom:new{ w = label:getSize().w, h = W.px(46) }, label }
            table.insert(row, UI.Tap:new{ name = "shelf:" .. id, callback = function() self:setShelf(id) end, target })
        end
    end
    return LeftContainer:new{ dimen = Geom:new{ w = w, h = W.px(46) }, row }
end

--- Files of one shelf view (at most n).
function Home:shelfFiles(id, recent_rest, n)
    if id == "recent" then
        local out = {}
        for i = 1, math.min(n, #recent_rest) do out[i] = recent_rest[i] end
        return out
    end
    local root = Data.homeDir()
    -- books of the home folder (provider files left out) + one entry per provider item
    local items = Data.libraryItems(root, Data.SCAN_TTL, self.plugin and self.plugin.ui)
    return Data.shelf(items, { n = n, unread_only = id == "unread", last_read = Data.lastReadMap() })
end

--- Pinned collections as capsules ("Preferiti  3"); a tap opens the Libreria on it.
function Home:collectionChips(colls, w)
    local FrameContainer = require("ui/widget/container/framecontainer")
    local HorizontalGroup = require("ui/widget/horizontalgroup")
    local HorizontalSpan = require("ui/widget/horizontalspan")
    local LeftContainer = require("ui/widget/container/leftcontainer")
    local Blitbuffer = require("ffi/blitbuffer")
    local h = W.px(44)
    local row = HorizontalGroup:new{ align = "center" }
    local used = 0
    for _, c in ipairs(colls) do
        local label = HorizontalGroup:new{ align = "center",
            W.text(c.label, 15, { bold = true, max_width = math.floor(w / 2) }),
            HorizontalSpan:new{ width = W.px(8) },
            W.text(tostring(c.count), 15, { color = W.C.text2 }) }
        local pad = W.px(18)
        local cw = label:getSize().w + 2 * pad
        local gap = #row > 0 and W.px(10) or 0
        if used + gap + cw > w then break end
        if gap > 0 then table.insert(row, HorizontalSpan:new{ width = gap }) end
        local chip = FrameContainer:new{ padding = 0, padding_left = pad, padding_right = pad, margin = 0,
            bordersize = W.px(1), color = Blitbuffer.colorFromString(W.C.card_border),
            background = Blitbuffer.colorFromString(W.C.card), radius = math.floor(h / 2), height = h,
            require("ui/widget/container/centercontainer"):new{ dimen = Geom:new{ w = label:getSize().w, h = h - 2 * W.px(1) }, label } }
        table.insert(row, UI.Tap:new{ name = "collection:" .. c.id, callback = function()
            require("librimela/standalone/nav").openCollection(self.plugin, self, c.id)
        end, chip })
        used = used + gap + cw
    end
    return LeftContainer:new{ dimen = Geom:new{ w = w, h = W.px(46) }, row }
end

function Home:setShelf(id)
    if Router.state.home_shelf == id then return end
    Router.state.home_shelf = id
    self:refresh()
    self:indexMissing()
end

function Home:coverFn(fp, info)
    return function(cw, ch)
        local bb, stale = Data.cover(fp, cw - W.px(2), ch - W.px(2))
        if bb then self.has_images = true end
        if (not bb and not info.indexed) or stale then table.insert(self.missing, fp) end
        return W.cover(bb, info.title, info.authors, cw, ch)
    end
end

function Home:card(fp, cw, ch)
    local info = Data.bookInfo(fp)
    return W.continueCard{
        name = "book:" .. fp, title = info.title, authors = info.authors, kind = info.kind, ext = info.ext,
        percent = info.percent, caption = info.caption, width = cw, height = ch, cover = self:coverFn(fp, info),
        callback = function() self:openBook(fp) end,
        hold_callback = function() self:showInFolder(fp) end,
    }
end

function Home:tile(fp, tw)
    local info = Data.bookInfo(fp)
    return W.coverTile{
        name = "book:" .. fp, title = info.title, kind = info.kind, percent = info.percent, caption = info.caption,
        width = tw, cover = self:coverFn(fp, info),
        callback = function() self:openBook(fp) end,
        hold_callback = function() self:showInFolder(fp) end,
    }
end

--------------------------------------------------------------------------
-- Actions (librimela/standalone/nav)
--------------------------------------------------------------------------
function Home:openBook(fp) require("librimela/standalone/nav").openBook(fp, self, "home") end
function Home:showInFolder(fp) require("librimela/standalone/nav").showInFolder(fp, self, "home") end
function Home:onTab(id) require("librimela/standalone/nav").go(self.plugin, id, self, "home") end

--------------------------------------------------------------------------
-- Life cycle
--------------------------------------------------------------------------
function Home:refresh()
    -- 4.10.17: the old scroller's canvas is freed and its place kept
    local off = UI.releaseScroller(self.cropping_widget)
    self.cropping_widget = nil
    self:free()
    self:build()
    UI.restoreScroll(self.cropping_widget, off)
    UIManager:setDirty(self, function() return "ui", self.dimen, self.has_images or W.colorOn() end)
end

function Home:onShow()
    Router.bootDone()
    UIManager:setDirty(self, function() return "flashui", self.dimen, self.has_images or W.colorOn() end)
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

function Home:listen()
    self._unlisten = require("librimela/content/registry").onChange(function()
        if self._reload_pending then return end
        self._reload_pending = true
        UIManager:nextTick(function()
            self._reload_pending = nil
            if self._shown then self:refresh() end
        end)
    end)
end

function Home:onCloseWidget()
    if self._unlisten then self._unlisten(); self._unlisten = nil end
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
    home:listen()
    UIManager:show(home)
    return home
end

return Home
