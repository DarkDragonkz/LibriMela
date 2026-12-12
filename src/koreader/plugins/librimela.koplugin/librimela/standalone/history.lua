--[[
LibriMela 4.6 - «Cronologia» screen (D7, mockup «03 Cronologia»), opened from Altro.

KOReader's own reading history (ReadHistory, read-only here) grouped by day
(Oggi, Ieri, Lunedì 1 dicembre…), filtered with Tutti · Libri · Manga · Comics,
as list rows with the cover, the time of the last reading, the kind and the
progress bar with the percentage; ⋯ = the book's actions (Apri, Informazioni,
Togli dalla cronologia). ⋯ next to the back button: KOReader's own history
screen and «Togli i libri che non ci sono più» (ReadHistory:clearMissing).
Pages with arrows and swipes (E-Ink: no scrolling). The pure part (days,
times, pages) is history_model.lua.
--]]
local Blitbuffer = require("ffi/blitbuffer")
local Device = require("device")
local Geom = require("ui/geometry")
local GestureRange = require("ui/gesturerange")
local InputContainer = require("ui/widget/container/inputcontainer")
local UIManager = require("ui/uimanager")
local logger = require("logger")
local Data = require("librimela/standalone/data")
local HM = require("librimela/standalone/history_model")
local Router = require("librimela/standalone/router")
local UI = require("librimela/ui")
local W = require("librimela/standalone/widgets")
local Screen = Device.screen

local History = InputContainer:extend{
    name = "librimela_history",
    covers_fullscreen = true,
    plugin = nil,
}

History.MARGIN = 28

local function readHistory()
    local ok, RH = pcall(require, "readhistory")
    return ok and type(RH) == "table" and RH or nil
end

--- Filter and page survive opening a book and coming back (Router.state.cronologia:
-- Router.state.history is the tab history for «back»).
function History:state()
    Router.state.cronologia = Router.state.cronologia or { filter = "all", page = 1 }
    return Router.state.cronologia
end

function History:init()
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
    self:build()
end

function History:entries()
    local RH = readHistory()
    local st = self:state()
    return HM.entries(RH and RH.hist, st.filter, function(fp) return Data.category(fp) end, Data._fileExists)
end

function History:coverFn(fp, info)
    return function(cw, ch)
        local bb, stale = Data.cover(fp, cw - W.px(2), ch - W.px(2))
        if bb then self.has_images = true end
        if (not bb and not info.indexed) or stale then table.insert(self.missing, fp) end
        return W.cover(bb, info.title, info.authors, cw, ch)
    end
end

--- 4.10.2: stored provider aliases by path, read once per screen (the same
-- associations the statistics use, LM-116), for chapters whose provider is off.
function History:aliasFiles()
    if not self._alias_files then
        local ok, a = pcall(Data.statsAliases)
        self._alias_files = Data.aliasesByFile(ok and a or nil)
    end
    return self._alias_files
end

--- Book info for a row: a chapter of a content provider (Tascabile) is shown by
-- its series and chapter instead of its code file name.
function History:info(fp)
    local info = Data.bookInfo(fp)
    local named = Data.providerName(fp, self:aliasFiles())
    if not named then return info end
    local out = {}
    for k, v in pairs(info) do out[k] = v end
    out.title = named.series
    out.authors = named.chapter or named.source
    return out
end

function History:row(e, w)
    local fp = e.file
    local info = self:info(fp)
    local status = info.status and Data.STATUS_ROW and Data.STATUS_ROW[info.status] or nil
    local when = HM.time(e.time)
    local kind = info.kind
    if when then kind = W.hasText(kind) and (when .. " · " .. kind) or when end
    return W.listRow{
        name = "hist:" .. fp, title = info.title, authors = info.authors, kind = kind,
        percent = info.percent, status_label = status, width = w, cover = self:coverFn(fp, info),
        callback = function() require("librimela/standalone/nav").openBook(fp, self, "history") end,
        hold_callback = function() self:showBookActions(fp, info) end,
        more_callback = function() self:showBookActions(fp, info) end,
    }
end

function History:build()
    local BottomContainer = require("ui/widget/container/bottomcontainer")
    local CenterContainer = require("ui/widget/container/centercontainer")
    local FrameContainer = require("ui/widget/container/framecontainer")
    local HorizontalGroup = require("ui/widget/horizontalgroup")
    local HorizontalSpan = require("ui/widget/horizontalspan")
    local LeftContainer = require("ui/widget/container/leftcontainer")
    local OverlapGroup = require("ui/widget/overlapgroup")
    local RightContainer = require("ui/widget/container/rightcontainer")
    local TopContainer = require("ui/widget/container/topcontainer")
    local VerticalGroup = require("ui/widget/verticalgroup")
    local VerticalSpan = require("ui/widget/verticalspan")
    local Nav = require("librimela/standalone/nav")

    local st = self:state()
    local sw, sh = self.dimen.w, self.dimen.h
    local m = W.px(History.MARGIN)
    local w = sw - 2 * m
    local nav_h = W.px(W.NAV_H)
    self.missing = {}
    local entries = self:entries()

    local content = VerticalGroup:new{ align = "left" }
    local used = 0
    local function add(widget, h) table.insert(content, widget); used = used + h end
    add(VerticalSpan:new{ width = W.px(6) }, W.px(6))
    add(W.screenStatusBar(w, self.plugin), W.px(30))
    -- ‹ Altro on the left, ⋯ (history actions) on the right
    local bh = W.px(48)
    add(OverlapGroup:new{ dimen = Geom:new{ w = w, h = bh },
        LeftContainer:new{ dimen = Geom:new{ w = w, h = bh },
            UI.backButton{ label = "Altro", name = "history:back", callback = function() self:onClose() end } },
        RightContainer:new{ dimen = Geom:new{ w = w, h = bh },
            UI.round{ icon = "more", size = 44, icon_size = 22, name = "history:more",
                callback = function() self:showMenu() end } },
    }, bh)
    local th = W.px(66)
    local count = #entries == 1 and "1 titolo" or (#entries .. " titoli")
    add(OverlapGroup:new{ dimen = Geom:new{ w = w, h = th },
        LeftContainer:new{ dimen = Geom:new{ w = w, h = th },
            W.text("Cronologia", nil, { face = W.serifFace(40, true), bold = true }) },
        RightContainer:new{ dimen = Geom:new{ w = w, h = th }, W.text(count, 14, { color = W.C.text2 }) },
    }, th)
    local bsz = 46
    local seg = {}
    for _, f in ipairs(Data.FILTERS) do
        table.insert(seg, { text = Data.FILTER_LABELS[f], size = 15, selected = st.filter == f,
            name = "history:filter:" .. f, callback = function() self:setFilter(f) end })
    end
    add(UI.segmented{ width = w, height = bsz, items = seg }, W.px(bsz))
    add(VerticalSpan:new{ width = W.px(10) }, W.px(10))

    local row_h, head_h = W.px(W.LIST_ROW_H), W.px(W.GROUP_H)
    local pager_h = W.px(54)
    local avail = sh - nav_h - pager_h - used
    self.page_list = HM.pages(HM.blocks(entries), avail, row_h, head_h)
    self.pages = math.max(1, #self.page_list)
    st.page = math.max(1, math.min(st.page or 1, self.pages))

    if #entries == 0 then
        local filtered = st.filter ~= "all"
        add(UI.emptyState{ width = w, height = math.max(W.px(200), avail - W.px(40)), icon = "clock",
            title = filtered and "Nessun titolo di questo tipo" or "Cronologia vuota",
            text = filtered and "Nella cronologia non ci sono titoli di questo tipo."
                or "I libri che apri compaiono qui, dal più recente." }, W.px(200))
    else
        for _, b in ipairs(self.page_list[st.page] or {}) do
            if b.header then
                add(W.groupHeader(b.header, b.count, w), head_h)
            else
                add(self:row(b.entry, w), row_h)
            end
        end
    end

    -- pager (only with more than one page), as in the Libreria
    local bottom = VerticalGroup:new{ align = "center" }
    if self.pages > 1 then
        local LineWidget = require("ui/widget/linewidget")
        local ab = 40
        local function arrow(icon, enabled, cb, name)
            return CenterContainer:new{ dimen = Geom:new{ w = W.px(ab + 16), h = pager_h },
                enabled and UI.round{ icon = icon, size = ab, icon_size = 20, name = name, callback = cb }
                    or HorizontalSpan:new{ width = W.px(ab) } }
        end
        table.insert(bottom, LineWidget:new{ background = Blitbuffer.colorFromString(W.C.rule),
            dimen = Geom:new{ w = w, h = W.px(1) } })
        table.insert(bottom, HorizontalGroup:new{ align = "center",
            arrow("chevron-left", st.page > 1, function() self:goPage(st.page - 1) end, "history:prev"),
            CenterContainer:new{ dimen = Geom:new{ w = w - 2 * W.px(ab + 16), h = pager_h },
                W.text("Pagina " .. st.page .. " di " .. self.pages, 15, { color = W.C.text2 }) },
            arrow("chevron-right", st.page < self.pages, function() self:goPage(st.page + 1) end, "history:next"),
        })
    end
    table.insert(bottom, W.navBar(sw, Nav.tabs(), "more", function(id) Nav.go(self.plugin, id, self, "history") end))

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
function History:setFilter(f)
    local st = self:state()
    if st.filter == f then return end
    st.filter, st.page = f, 1
    self:refresh()
end

function History:showBookActions(fp, info)
    local Nav = require("librimela/standalone/nav")
    local items = {
        { text = "Apri", icon = "page", callback = function() Nav.openBook(fp, self, "history") end },
    }
    local f = Nav.fm()
    if f and f.bookinfo and type(f.bookinfo.show) == "function" then
        table.insert(items, { text = "Informazioni sul libro", icon = "text", callback = function() f.bookinfo:show(fp) end })
    end
    -- KOReader's own "Remove from history": the book, its progress and notes stay
    table.insert(items, { text = "Togli dalla cronologia", icon = "close", callback = function()
        local RH = readHistory()
        if RH and type(RH.removeItemByPath) == "function" then
            local ok, err = pcall(RH.removeItemByPath, RH, fp)
            if not ok then logger.warn("LibriMela: history remove", err) end
        end
        if self._shown then self:refresh() end
        History.notify(HM.removedText())
    end })
    require("librimela/actions").show{ title = info and info.title or Data.fileTitle(fp), items = items }
end

--- A short notice (KOReader's Notification), never a confirmation (D86).
function History.notify(text)
    local ok, Notification = pcall(require, "ui/widget/notification")
    if ok and Notification then UIManager:show(Notification:new{ text = text }) end
end

--- ⋯ next to the back button.
function History:showMenu()
    local Nav = require("librimela/standalone/nav")
    local items = {}
    local f = Nav.fm()
    if f and f.history and type(f.history.onShowHist) == "function" then
        table.insert(items, { text = "Cronologia di KOReader", icon = "native", callback = function()
            f.history:onShowHist() end })
    end
    table.insert(items, { text = "Togli i libri che non ci sono più", icon = "close", callback = function()
        local RH = readHistory()
        local before = RH and type(RH.hist) == "table" and #RH.hist or 0
        if RH and type(RH.clearMissing) == "function" then
            local ok, err = pcall(RH.clearMissing, RH)
            if not ok then logger.warn("LibriMela: history clearMissing", err) end
        end
        local after = RH and type(RH.hist) == "table" and #RH.hist or 0
        if self._shown then self:refresh() end
        History.notify(HM.clearMissingText(before - after))
    end })
    require("librimela/actions").show{ title = "Cronologia", items = items }
end

function History:goPage(p)
    local st = self:state()
    p = math.max(1, math.min(p, self.pages or 1))
    if p == st.page then return end
    st.page = p
    self:refresh()
end

function History:onSwipe(_, ges)
    local dir = ges and ges.direction
    if dir == "west" then self:goPage(self:state().page + 1); return true end
    if dir == "east" then self:goPage(self:state().page - 1); return true end
    return false
end

function History:onNextPage() self:goPage(self:state().page + 1); return true end
function History:onPrevPage() self:goPage(self:state().page - 1); return true end

--------------------------------------------------------------------------
-- Life cycle (same rules as the Libreria)
--------------------------------------------------------------------------
function History:refresh()
    self:free()
    self:build()
    UIManager:setDirty(self, function() return "ui", self.dimen, self.has_images end)
    self:indexMissing()
end

function History:onShow()
    UIManager:setDirty(self, function() return "flashui", self.dimen, self.has_images end)
    self:indexMissing()
    return true
end

function History:indexMissing()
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

function History:onShowingReader()
    Router.markReturn("history")
    UIManager:close(self)
end

function History:onCloseWidget()
    self._shown = false
    if self._poll then UIManager:unschedule(self._poll) end
    self:free()
end

--- Back (‹ Altro or the Back key): the Altro screen.
function History:onClose()
    UIManager:close(self)
    require("librimela/standalone/glue").openScreen(self.plugin, "more")
    return true
end

function History:onResume()
    if self._shown then self:refresh() end
end

function History.open(plugin)
    local ok, scr = pcall(History.new, History, { plugin = plugin })
    if not ok then
        logger.warn("LibriMela: Cronologia failed", scr)
        -- 4.10.18 (review LM-ui B4): the screen before is already closed; say so, as the
        -- Home and the Libreria do
        UIManager:show(require("ui/widget/infomessage"):new{
            text = "La schermata «Cronologia» di LibriMela non si è aperta: resta la libreria di KOReader." })
        return nil
    end
    scr._shown = true
    UIManager:show(scr)
    return scr
end

return History
