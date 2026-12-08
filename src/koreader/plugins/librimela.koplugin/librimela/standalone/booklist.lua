--[[
LibriMela 4.8 - «Più letti» and «Finiti nel 2026» screens (LM-114/115), opened
from Lettura (the books read most, the month and year totals, «Finiti nel»).

Più letti: every book of KOReader's statistics (read only) in a period
(7 giorni · 30 giorni · Quest'anno · Sempre), most read first, with time and
pages; chapters of a Tascabile series count as their series (LM-116 aliases).
Finiti: the books finished in a year (LibriMela's finished log and the history,
as the «Finiti nel» total), the last finished first, with the date.
List rows as in the Cronologia; a tap opens the book (for a series, the last
chapter read) when its file is known. Pages with arrows and swipes (E-Ink).
The pure part is booklist_model.lua.
--]]
local Blitbuffer = require("ffi/blitbuffer")
local Device = require("device")
local Geom = require("ui/geometry")
local GestureRange = require("ui/gesturerange")
local InputContainer = require("ui/widget/container/inputcontainer")
local UIManager = require("ui/uimanager")
local logger = require("logger")
local BM = require("librimela/standalone/booklist_model")
local Data = require("librimela/standalone/data")
local Router = require("librimela/standalone/router")
local UI = require("librimela/ui")
local W = require("librimela/standalone/widgets")
local Screen = Device.screen

local BookList = InputContainer:extend{
    name = "librimela_booklist",
    covers_fullscreen = true,
    plugin = nil,
}

BookList.MARGIN = 28

--- Mode, period, year and page survive opening a book and coming back.
function BookList.state()
    local st = Router.state.booklist or {}
    Router.state.booklist = st
    st.mode = BM.validMode(st.mode)
    st.period = BM.validPeriod(st.period)
    st.year = tonumber(st.year) or tonumber(os.date("%Y"))
    st.page = tonumber(st.page) or 1
    return st
end

--- Lettura opens the screen on a mode ("top" with a period, or "finished").
function BookList.show(plugin, mode, period)
    local st = BookList.state()
    st.mode = BM.validMode(mode)
    if period then st.period = BM.validPeriod(period) end
    st.year = tonumber(os.date("%Y"))
    st.page = 1
    return require("librimela/standalone/glue").openScreen(plugin, "booklist")
end

function BookList:init()
    local sw, sh = Screen:getWidth(), Screen:getHeight()
    self.dimen = Geom:new{ x = 0, y = 0, w = sw, h = sh }
    self.ges_events = {
        Swipe = { GestureRange:new{ ges = "swipe", range = function() return self.dimen end } },
    }
    if Device:hasKeys() then
        self.key_events = {
            Close = { { Device.input.group.Back } },
            NextPage = { { Device.input.group.PgFwd } },
            PrevPage = { { Device.input.group.PgBack } },
        }
    end
    self:loadData()
    self:build()
end

function BookList:loadData()
    local st = BookList.state()
    self.items, self.no_stats = {}, false
    if st.mode == "top" then
        local list = Data.topBooks(BM.periodStart(st.period))
        if list == nil then self.no_stats = true else self.items = list end
    else
        local ok, entries = pcall(Data.finishedEntries)
        if not ok then
            logger.warn("LibriMela: finished books not readable", entries)
            entries = {}
        end
        self.years = BM.finishedYears(entries, tonumber(os.date("%Y")), 4)
        self.items = BM.finishedList(entries, st.year)
    end
end

local function cleanAuthors(a)
    if type(a) ~= "string" or a == "" or a == "N/A" then return nil end
    return (a:gsub("%c+", ", "))
end

function BookList:coverFn(fp, title, authors, indexed)
    return function(cw, ch)
        local bb, stale
        if fp and Data._fileExists(fp) then bb, stale = Data.cover(fp, cw - W.px(2), ch - W.px(2)) end
        if bb then self.has_images = true end
        if fp and ((not bb and not indexed) or stale) and Data._fileExists(fp) then table.insert(self.missing, fp) end
        return W.cover(bb, title, authors, cw, ch)
    end
end

function BookList:openEntry(fp)
    if fp and Data._fileExists(fp) then
        require("librimela/standalone/nav").openBook(fp, self, "booklist")
        return
    end
    local InfoMessage = require("ui/widget/infomessage")
    UIManager:show(InfoMessage:new{ timeout = 4, text = fp
        and ("Il file non esiste più:\n" .. fp)
        or "Questo libro non è più nella cronologia di KOReader: cercalo nella Libreria." })
end

function BookList:bookInfo(fp)
    local f = require("librimela/standalone/nav").fm()
    if fp and Data._fileExists(fp) and f and f.bookinfo and type(f.bookinfo.show) == "function" then
        f.bookinfo:show(fp)
    end
end

function BookList:row(slot, w)
    local st = BookList.state()
    local e, rank = slot.item, slot.rank
    if st.mode == "top" then
        local fp = e.file
        local info = fp and Data._fileExists(fp) and Data.bookInfo(fp) or {}
        local title = (e.title ~= "" and e.title) or (not e.series and info.title ~= "" and info.title) or "Senza titolo"
        if not e.series and Data.isCodeTitle(title) then title = "Senza titolo" end
        local authors = cleanAuthors(e.authors) or cleanAuthors(info.authors)
        return W.listRow{
            name = "booklist:" .. rank, title = title, authors = authors,
            kind = rank .. "° · " .. BM.topLine(e, Data.formatDuration), width = w,
            cover = self:coverFn(fp, title, authors, info.indexed),
            callback = function() self:openEntry(fp) end,
            hold_callback = function() self:bookInfo(fp) end,
        }
    end
    local fp = e.file
    local info = fp and Data._fileExists(fp) and Data.bookInfo(fp) or {}
    local title = W.hasText(info.title) and info.title or e.title or Data.fileTitle(fp or "")
    return W.listRow{
        name = "booklist:" .. rank, title = title, authors = cleanAuthors(info.authors),
        kind = BM.finishedLabel(e.modified) or "Finito", width = w,
        cover = self:coverFn(fp, title, info.authors, info.indexed),
        callback = function() self:openEntry(fp) end,
        hold_callback = function() self:bookInfo(fp) end,
    }
end

function BookList:emptyState(w, h)
    local st = BookList.state()
    if st.mode == "top" and self.no_stats then
        return UI.emptyState{ width = w, height = h, icon = "chart", title = "Nessuna statistica",
            text = "Il tempo di lettura viene registrato dal plugin Statistiche di KOReader: "
                .. "apri un libro e leggi qualche pagina." }
    elseif st.mode == "top" then
        return UI.emptyState{ width = w, height = h, icon = "chart", title = "Nessuna lettura",
            text = "Nessun libro letto " .. BM.PERIOD_TEXT[st.period] .. "." }
    end
    return UI.emptyState{ width = w, height = h, icon = "check",
        title = "Nessun libro finito nel " .. st.year,
        text = "Un libro conta come finito quando KOReader lo segna «Finito»: "
            .. "alla fine del libro o dallo stato del libro." }
end

function BookList:build()
    local BottomContainer = require("ui/widget/container/bottomcontainer")
    local CenterContainer = require("ui/widget/container/centercontainer")
    local FrameContainer = require("ui/widget/container/framecontainer")
    local HorizontalGroup = require("ui/widget/horizontalgroup")
    local HorizontalSpan = require("ui/widget/horizontalspan")
    local LeftContainer = require("ui/widget/container/leftcontainer")
    local LineWidget = require("ui/widget/linewidget")
    local OverlapGroup = require("ui/widget/overlapgroup")
    local RightContainer = require("ui/widget/container/rightcontainer")
    local TopContainer = require("ui/widget/container/topcontainer")
    local VerticalGroup = require("ui/widget/verticalgroup")
    local VerticalSpan = require("ui/widget/verticalspan")
    local Nav = require("librimela/standalone/nav")

    local st = BookList.state()
    local sw, sh = self.dimen.w, self.dimen.h
    local m = W.px(BookList.MARGIN)
    local w = sw - 2 * m
    local nav_h = W.px(W.NAV_H)
    self.missing = {}

    local content = VerticalGroup:new{ align = "left" }
    local used = 0
    local function add(widget, h) table.insert(content, widget); used = used + h end
    add(VerticalSpan:new{ width = W.px(6) }, W.px(6))
    add(W.screenStatusBar(w, self.plugin), W.px(30))
    local bh = W.px(48)
    add(LeftContainer:new{ dimen = Geom:new{ w = w, h = bh },
        UI.backButton{ label = "Lettura", name = "booklist:back", callback = function() self:onClose() end } }, bh)
    local th = W.px(66)
    add(OverlapGroup:new{ dimen = Geom:new{ w = w, h = th },
        LeftContainer:new{ dimen = Geom:new{ w = w, h = th },
            W.text(BM.title(st.mode, st.year), nil, { face = W.serifFace(40, true), bold = true }) },
        RightContainer:new{ dimen = Geom:new{ w = w, h = th },
            W.text(self.no_stats and "" or BM.countLabel(#self.items), 14, { color = W.C.text2 }) },
    }, th)
    local seg = {}
    if st.mode == "top" then
        for _, p in ipairs(BM.PERIODS) do
            table.insert(seg, { text = BM.PERIOD_LABELS[p], size = 15, selected = st.period == p,
                name = "booklist:period:" .. p, callback = function() self:setPeriod(p) end })
        end
    else
        for _, y in ipairs(self.years or { st.year }) do
            table.insert(seg, { text = tostring(y), size = 15, selected = st.year == y,
                name = "booklist:year:" .. y, callback = function() self:setYear(y) end })
        end
    end
    local bsz = 46
    if #seg > 1 then
        add(UI.segmented{ width = w, height = bsz, items = seg }, W.px(bsz))
    end
    add(VerticalSpan:new{ width = W.px(10) }, W.px(10))

    local row_h, pager_h = W.px(W.LIST_ROW_H), W.px(54)
    local avail = sh - nav_h - pager_h - used
    local per = BM.perPage(avail, row_h)
    self.pages = BM.pageCount(#self.items, per)
    st.page = math.max(1, math.min(st.page, self.pages))
    if #self.items == 0 then
        add(self:emptyState(w, math.max(W.px(200), avail - W.px(40))), W.px(200))
    else
        for _, slot in ipairs(BM.slice(self.items, per, st.page)) do
            add(self:row(slot, w), row_h)
        end
    end

    local bottom = VerticalGroup:new{ align = "center" }
    if self.pages > 1 then
        local ab = 40
        local function arrow(icon, enabled, cb, name)
            return CenterContainer:new{ dimen = Geom:new{ w = W.px(ab + 16), h = pager_h },
                enabled and UI.round{ icon = icon, size = ab, icon_size = 20, name = name, callback = cb }
                    or HorizontalSpan:new{ width = W.px(ab) } }
        end
        table.insert(bottom, LineWidget:new{ background = Blitbuffer.colorFromString(W.C.rule),
            dimen = Geom:new{ w = w, h = W.px(1) } })
        table.insert(bottom, HorizontalGroup:new{ align = "center",
            arrow("chevron-left", st.page > 1, function() self:goPage(st.page - 1) end, "booklist:prev"),
            CenterContainer:new{ dimen = Geom:new{ w = w - 2 * W.px(ab + 16), h = pager_h },
                W.text("Pagina " .. st.page .. " di " .. self.pages, 15, { color = W.C.text2 }) },
            arrow("chevron-right", st.page < self.pages, function() self:goPage(st.page + 1) end, "booklist:next"),
        })
    end
    table.insert(bottom, W.navBar(sw, Nav.tabs(), Nav.parentTab("insights", "home"),
        function(id) Nav.go(self.plugin, id, self, "booklist") end))

    self[1] = FrameContainer:new{
        padding = 0, margin = 0, bordersize = 0, background = Blitbuffer.COLOR_WHITE,
        OverlapGroup:new{
            dimen = Geom:new{ w = sw, h = sh },
            FrameContainer:new{ padding = 0, padding_left = m, padding_right = m, margin = 0, bordersize = 0,
                TopContainer:new{ dimen = Geom:new{ w = w, h = sh }, content } },
            BottomContainer:new{ dimen = Geom:new{ w = sw, h = sh }, bottom },
        },
    }
end

--------------------------------------------------------------------------
-- Actions
--------------------------------------------------------------------------
function BookList:setPeriod(p)
    local st = BookList.state()
    if st.period == p then return end
    st.period, st.page = p, 1
    self:refresh(true)
end

function BookList:setYear(y)
    local st = BookList.state()
    if st.year == y then return end
    st.year, st.page = y, 1
    self:refresh(true)
end

function BookList:goPage(p)
    local st = BookList.state()
    p = math.max(1, math.min(p, self.pages or 1))
    if p == st.page then return end
    st.page = p
    self:refresh()
end

function BookList:onSwipe(_, ges)
    local dir = ges and ges.direction
    if dir == "west" then self:goPage(BookList.state().page + 1); return true end
    if dir == "east" then self:goPage(BookList.state().page - 1); return true end
    return false
end

function BookList:onNextPage() self:goPage(BookList.state().page + 1); return true end
function BookList:onPrevPage() self:goPage(BookList.state().page - 1); return true end

--------------------------------------------------------------------------
-- Life cycle (as the Cronologia)
--------------------------------------------------------------------------
function BookList:refresh(reload)
    if reload then self:loadData() end
    self:free()
    self:build()
    UIManager:setDirty(self, function() return "ui", self.dimen, self.has_images end)
    self:indexMissing()
end

function BookList:onShow()
    UIManager:setDirty(self, function() return "flashui", self.dimen, self.has_images end)
    self:indexMissing()
    return true
end

function BookList:indexMissing()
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

function BookList:onShowingReader()
    Router.markReturn("booklist")
    UIManager:close(self)
end

function BookList:onCloseWidget()
    self._shown = false
    if self._poll then UIManager:unschedule(self._poll) end
    self:free()
end

--- Back (‹ Lettura or the Back key): the Lettura screen.
function BookList:onClose()
    UIManager:close(self)
    require("librimela/standalone/glue").openScreen(self.plugin, "insights")
    return true
end

function BookList:onResume()
    if self._shown then self:refresh(true) end
end

function BookList.open(plugin)
    local ok, scr = pcall(BookList.new, BookList, { plugin = plugin })
    if not ok then
        logger.warn("LibriMela: Più letti / Finiti failed", scr)
        local InfoMessage = require("ui/widget/infomessage")
        UIManager:show(InfoMessage:new{ text = "L'elenco di LibriMela non si è aperto.\n\n" .. tostring(scr) })
        return nil
    end
    scr._shown = true
    UIManager:show(scr)
    return scr
end

return BookList
