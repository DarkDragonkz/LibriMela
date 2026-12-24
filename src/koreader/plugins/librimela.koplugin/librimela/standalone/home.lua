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

Sections (real data only, librimela/standalone/data), D98 «Mela × giornale»:
  status bar · serif "Home" with today's minutes and the streak as big numbers,
  heavy black rule · Continua a leggere (the big card, then two rows whose line is
  the progress) · one shelf Da leggere | Aggiunti (cover tiles, «Tutti ›») ·
  bottom bar Home · Libreria · Esplora · Cerca · Altro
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
    Data.newScreen() -- 4.10.30 (N3): the provider is asked again for this screen
    local sw, sh = Screen:getWidth(), Screen:getHeight()
    self.dimen = Geom:new{ x = 0, y = 0, w = sw, h = sh }
    if Device:hasKeys() then
        self.key_events = { Close = { { Device.input.group.Back } } }
    end
    self:build()
end

function Home:build()
    self.has_images = false -- 4.10.19 (review LM-ui M2): only the covers of this build count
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
    self._sorted = nil -- the books in the order of the shelves, once for this drawing

    local content = VerticalGroup:new{ align = "left" }
    local function add(widget, h)
        table.insert(content, widget)
        avail = avail - h
    end
    add(VerticalSpan:new{ width = W.px(6) }, W.px(6))
    self.status_slot = W.screenStatusBar(w, self.plugin)
    add(self.status_slot, W.px(30))
    -- D98: serif «Home», big numbers at the right, the heavy black rule
    local head = W.largeHead("Home", w, self:headerStats())
    local head_h = head:getSize().h
    add(head, head_h)
    -- L-1 (4.16.0): the room the lower head gives back is spread between the sections
    -- (portrait), never filled: the same rows and the same shelf as with the old head
    local landscape = sw > sh
    local gained = landscape and 0 or Home.gainedRoom(W.px(Home.OLD_HEAD_H), head_h)
    avail = avail - gained
    local flex = {}
    local function gap(h)
        local span = VerticalSpan:new{ width = h }
        flex[#flex + 1] = span
        add(span, h)
    end

    local recent = Data.recentEntries(Home.CONTINUE_N + 8, self.plugin and self.plugin.ui)
    -- D4.10: every section only with real content. Continua a leggere: the most
    -- recent books not finished nor on hold (those stay out). D98: the first in the
    -- big card, the next ones as rows whose line is their progress bar.
    local cont, rest = Data.continueSplit(recent, Home.CONTINUE_N)
    if #cont > 0 then
        gap(W.px(8))
        add(W.sectionLabel("Continua a leggere", w), W.px(W.SECTION_LABEL_H))
        local card = self:card(cont[1], w)
        add(card, card:getSize().h)
        local row_h = W.px(W.READING_ROW_H) + W.px(require("librimela/ui").len("accent_bar"))
        local tgap0 = W.px(18)
        local shelf_min = W.px(8) + W.px(W.TABS_H) + W.px(8) + W.tileHeight(math.floor((w - 3 * tgap0) / 4), true)
        for i = 2, #cont do
            -- the rows give way to the shelf (portrait): one shelf row must stay
            if not landscape and avail - row_h < shelf_min and i > 2 then break end
            if i == 2 then gap(W.px(4)) end
            add(self:row(cont[i], w), row_h)
        end
    end
    rest = rest or {}

    -- one shelf, two views (Da leggere · Aggiunti, D98: no «Recenti»), as many rows
    -- as fit; empty views are not offered
    local tgap = W.px(18)
    local title_h = W.px(8) + W.px(W.TABS_H) + W.px(8)
    local cols, tw, th, max_rows = Home.shelfGrid(w, avail, landscape, tgap, title_h,
        function(x) return W.tileHeight(x, true) end)
    local shown_shelf = false
    if max_rows > 0 then
        local lists, has = {}, {}
        local chosen = Router.state.home_shelf or "unread"
        for _, id in ipairs(Home.SHELVES) do
            -- of the other shelf only whether it has books
            lists[id] = self:shelfFiles(id, rest, id == chosen and max_rows * cols or 1)
            has[id] = #lists[id] > 0
        end
        local active = Home.pickShelf(chosen, has)
        if active and active ~= chosen then lists[active] = self:shelfFiles(active, rest, max_rows * cols) end
        if active then
            shown_shelf = true
            gap(W.px(8))
            add(self:shelfTabs(w, has, active), W.px(W.TABS_H))
            add(VerticalSpan:new{ width = W.px(8) }, W.px(8))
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

    if #cont == 0 and not shown_shelf then
        add(VerticalSpan:new{ width = W.px(40) }, W.px(40))
        add(W.text("Nessun libro da mostrare.", 18, { color = W.C.text2 }), W.px(30))
        add(VerticalSpan:new{ width = W.px(12) }, W.px(12))
        add(W.text("Tocca «Libreria» per scegliere un libro.", 16, { color = W.C.text2 }), W.px(26))
    end

    Home.spread(flex, gained)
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

--- L-1 (4.16.0): height of the Home head before 4.16 (row 50 + 8 + rule 3), in
-- logical px: what the Home lays out with, so the lower head adds no content.
Home.OLD_HEAD_H = 61

--- Pure: the room the lower head gives back (never negative).
function Home.gainedRoom(old_h, head_h)
    return math.max(0, (tonumber(old_h) or 0) - (tonumber(head_h) or 0))
end

--- The gained room spread over the gaps between the sections (`flex`, VerticalSpans
-- not yet measured): the same share to each, the rest of the division to the first.
-- Without gaps (empty Home) it stays at the bottom.
function Home.spread(flex, gained)
    if gained <= 0 or #flex == 0 then return end
    local each = math.floor(gained / #flex)
    for i, span in ipairs(flex) do
        span.width = span.width + each + (i == 1 and (gained - each * #flex) or 0)
    end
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
--- D98: the numbers at the right of «Home»: minutes of today («12/30 min» with a
-- daily goal) and the streak, each number with its capital label (L-1: one line). A tap opens the
-- Statistiche; a long press says how KOReader counts the minutes. nil without stats.
function Home:headerStats()
    local HorizontalGroup = require("ui/widget/horizontalgroup")
    local HorizontalSpan = require("ui/widget/horizontalspan")
    local stats = Data.readingStats()
    if not stats then return nil end
    local goal_min = tonumber(Settings.read("home_daily_goal_min")) or 0
    local today_min = Data.minutes(stats.today_secs or 0)
    -- L-1 (4.16.0): smaller and on one line, as low as the title row
    local right = HorizontalGroup:new{ align = "bottom",
        W.statInline(Home.minutesText(today_min, goal_min), "oggi"),
        HorizontalSpan:new{ width = W.px(22) },
        W.statInline(tostring(stats.streak), stats.streak == 1 and "giorno di fila" or "giorni di fila") }
    return UI.Tap:new{ name = "insights", callback = function()
        require("librimela/standalone/nav").setParent("insights", "home")
        require("librimela/standalone/glue").openScreen(self.plugin, "insights")
    end, hold_callback = function()
        -- how KOReader counts the minutes (Tascabile request 9)
        UIManager:show(require("ui/widget/infomessage"):new{ text = Data.todayNote(Data.statsLimits()) })
    end, right }
end

--- Pure: «12/30 min» with a goal, «12 min» without (D98: the goal ring became a number).
function Home.minutesText(today_min, goal_min)
    if (tonumber(goal_min) or 0) > 0 then return ("%d/%d min"):format(today_min, goal_min) end
    return ("%d min"):format(today_min)
end

--- Cover provider for a card/tile: cached cover or placeholder; remembers
-- files the Cover Browser has not indexed yet.
-- D98: two views; «Recenti» is gone (the books in reading are above)
Home.SHELVES = { "unread", "added" }
Home.SHELF_LABELS = { unread = "Da leggere", added = "Aggiunti" }
Home.CONTINUE_N = 3 -- the big card and two rows

--- Shelf shown: the chosen one if it has books, else the first that has (nil = none).
function Home.pickShelf(active, has)
    if has[active] then return active end
    for _, id in ipairs(Home.SHELVES) do
        if has[id] then return id end
    end
    return nil
end

--- «Da leggere  Aggiunti» (only views with books), the active one underlined in
-- orange; «TUTTI ›» at the right opens the Libreria.
function Home:shelfTabs(w, has, active)
    local items = {}
    for _, id in ipairs(Home.SHELVES) do
        if has[id] then table.insert(items, { id = id, label = Home.SHELF_LABELS[id] }) end
    end
    return W.tabs(items, active, function(id) self:setShelf(id) end, w,
        { label = "Tutti ›", name = "shelf:all", callback = function() self:onTab("library") end })
end

--- Files of one shelf view (at most n).
function Home:shelfFiles(id, recent_rest, n)
    if id == "recent" then
        local out = {}
        for i = 1, math.min(n, #recent_rest) do out[i] = recent_rest[i] end
        return out
    end
    -- books of the home folder (provider files left out) + one entry per provider item.
    -- The last scan, however old: the Home appears at once and rescanSoon looks again
    self._sorted = self._sorted
        or Data.shelfOrder(Data.libraryItems(Data.homeDir(), math.huge, self.plugin and self.plugin.ui))
    return Data.shelf(nil, { sorted = self._sorted, n = n, unread_only = id == "unread", exists = Data._fileExists })
end

--- After the Home is on screen: a scan older than Data.SCAN_TTL is done again, and the
-- Home is drawn again only when a book came or went.
function Home:rescanSoon()
    local root = Data.homeDir()
    if self._rescan or not Data.scanIsOld(root) then return end
    self._rescan = function()
        self._rescan = nil
        if not self._shown or not Data.scanIsOld(root) then return end
        local before = Data._scan.items
        if not Data.sameScan(before, Data.scanCached(root, 0)) then self:refresh() end
    end
    UIManager:scheduleIn(1, self._rescan)
end

function Home:setShelf(id)
    if Router.state.home_shelf == id then return end
    Router.state.home_shelf = id
    self:refresh()
end

--- `no_authors` (4.15.0, G-8): the shelf writes the author under the tile, not on the
-- placeholder too.
function Home:coverFn(fp, info, no_authors)
    return function(cw, ch)
        local bb, stale = Data.cover(fp, cw - W.px(2), ch - W.px(2))
        if bb then self.has_images = true end
        if (not bb and not info.indexed) or stale then table.insert(self.missing, fp) end
        return W.cover(bb, info.title, not no_authors and info.authors or nil, cw, ch)
    end
end

function Home:card(fp, w)
    local info = Data.bookInfo(fp)
    return W.readingCard{
        name = "book:" .. fp, title = info.title, authors = info.authors, kind = info.kind,
        percent = info.percent, percent_label = info.percent_label, -- S-12
        caption = info.caption, new_count = info.new_count, width = w, cover = self:coverFn(fp, info),
        note = Home.lastReadText(Data.lastReadMap()[fp], os.time()),
        callback = function() self:openBook(fp) end,
        cover_callback = self:coverCallback(fp), -- T-1
        hold_callback = function() self:showBookActions(fp, info) end,
        more_callback = function() self:showBookActions(fp, info) end, -- X-4
    }
end

Home.MONTHS = { "gen", "feb", "mar", "apr", "mag", "giu", "lug", "ago", "set", "ott", "nov", "dic" }
--- Pure: when a book was last open, for the big card: «Aperto oggi alle 21:40»,
-- «Aperto ieri alle 8:05», «Aperto 3 giorni fa», «Aperto il 2 dic». nil without a time.
function Home.lastReadText(ts, now)
    ts, now = tonumber(ts), tonumber(now)
    if not ts or ts <= 0 or not now then return nil end
    local t, n = os.date("*t", ts), os.date("*t", now)
    local day = function(d) return os.time{ year = d.year, month = d.month, day = d.day, hour = 12 } end
    local days = math.floor((day(n) - day(t)) / 86400 + 0.5)
    local hm = ("%d:%02d"):format(t.hour, t.min)
    if days <= 0 then return "Aperto oggi alle " .. hm end
    if days == 1 then return "Aperto ieri alle " .. hm end
    if days < 7 then return ("Aperto %d giorni fa"):format(days) end
    return ("Aperto il %d %s"):format(t.day, Home.MONTHS[t.month])
end

function Home:row(fp, w)
    local info = Data.bookInfo(fp)
    return W.readingRow{
        name = "book:" .. fp, title = info.title, kind = info.kind, caption = info.caption,
        new_count = info.new_count, percent = info.percent, width = w, cover = self:coverFn(fp, info),
        callback = function() self:openBook(fp) end,
        cover_callback = self:coverCallback(fp), -- T-1
        hold_callback = function() self:showBookActions(fp, info) end,
        more_callback = function() self:showBookActions(fp, info) end, -- X-4
    }
end

function Home:tile(fp, tw)
    local info = Data.bookInfo(fp)
    return W.coverTile{
        name = "book:" .. fp, title = info.title, kind = info.kind, percent = info.percent, caption = info.caption,
        -- G-8: a placeholder says the title, the line under it the author
        authors = info.authors, width = tw, compact = true, cover = self:coverFn(fp, info, true),
        callback = function() self:openBook(fp) end,
        cover_callback = self:coverCallback(fp), -- T-1
        hold_callback = function() self:showBookActions(fp, info) end,
        more_callback = function() self:showBookActions(fp, info) end, -- X-4
    }
end

--------------------------------------------------------------------------
-- Actions (librimela/standalone/nav)
--------------------------------------------------------------------------
function Home:openBook(fp) require("librimela/standalone/nav").openBook(fp, self, "home") end
function Home:coverCallback(fp) return require("librimela/standalone/nav").coverCallback(fp, self, "home") end
function Home:showInFolder(fp) require("librimela/standalone/nav").showInFolder(fp, self, "home") end
--- S-04: a long press opens the sheet of every LibriMela screen; before, it left
-- LibriMela for KOReader's file manager («Mostra nella cartella» is in the sheet).
function Home:showBookActions(fp, info)
    require("librimela/standalone/book_actions").show(fp, info, { screen = self, from = "home" })
end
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
    UI.refresh(self, "ui")
    self:indexMissing() -- 4.10.19 (review LM-ui B5): as the other screens
    self:rescanSoon()
end

function Home:onShow()
    Router.bootDone()
    UI.refresh(self, "flashui")
    self:indexMissing()
    self:rescanSoon()
    return true
end

--- Covers not in the Cover Browser cache: index them in the background and
-- rebuild once when the job is done (at most ~30 s of polling).
function Home:indexMissing()
    W.indexMissing(self) -- 4.10.19 (review LM-ui B5)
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
    if self._rescan then UIManager:unschedule(self._rescan); self._rescan = nil end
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
