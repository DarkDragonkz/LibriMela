--[[
LibriMela 4 - "Libreria" screen (Apple Books "Library" tab), standalone.

Books of KOReader's home folder (scanned read-only, sidecar folders skipped),
as a paged cover grid: filter by type (Tutti · Libri · Fumetti · PDF), sort
(Recenti · Titolo · Aggiunti), page arrows and left/right swipes (no scrolling:
E-Ink). Data per visible tile only (title, cover, percent from KOReader).
Filter, sort and page are kept in Router.state.library, so closing a book
opened here comes back to the same page.
The native file browser stays underneath (Altro > File manager di KOReader).
--]]
local Blitbuffer = require("ffi/blitbuffer")
local Device = require("device")
local Geom = require("ui/geometry")
local GestureRange = require("ui/gesturerange")
local InputContainer = require("ui/widget/container/inputcontainer")
local UIManager = require("ui/uimanager")
local logger = require("logger")
local Data = require("librimela/standalone/data")
local Router = require("librimela/standalone/router")
local UI = require("librimela/ui")
local W = require("librimela/standalone/widgets")
local Screen = Device.screen

local Library = InputContainer:extend{
    name = "librimela_library",
    covers_fullscreen = true,
    plugin = nil,
}

Library.MARGIN = 28
Library.COLS = 4

function Library:init()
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
    self:load()
    self:build()
end

--- Scan once per opening (page changes reuse it).
function Library:load()
    local root = Data.homeDir()
    self.root = root
    self.all = Data.libraryItems(root, 0, self.plugin and self.plugin.ui)
    self.last_read = Data.lastReadMap()
end

function Library:state() return Router.state.library end

local function chip(label, on, callback, name, max_w)
    local FrameContainer = require("ui/widget/container/framecontainer")
    local TextWidget = require("ui/widget/textwidget")
    local h = W.px(44)
    local t = TextWidget:new{ text = label, face = UI.face(14), bold = on, padding = 0,
        max_width = max_w and math.max(W.px(40), max_w - 2 * W.px(18) - 2 * W.px(1)) or nil,
        fgcolor = on and Blitbuffer.COLOR_WHITE or Blitbuffer.COLOR_BLACK }
    local frame = FrameContainer:new{
        padding = 0, padding_left = W.px(18), padding_right = W.px(18),
        padding_top = math.floor((h - t:getSize().h) / 2), padding_bottom = math.floor((h - t:getSize().h) / 2),
        margin = 0, radius = math.floor(h / 2), bordersize = W.px(1),
        color = W.hex(on and W.C.ink or W.C.card_border),
        background = on and Blitbuffer.COLOR_BLACK or W.hex(W.C.card),
        t,
    }
    return UI.Tap:new{ name = name, callback = callback, frame }
end

function Library:build()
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

    local st = self:state()
    local sw, sh = self.dimen.w, self.dimen.h
    local m = W.px(Library.MARGIN)
    local w = sw - 2 * m
    local nav_h = W.px(W.NAV_H)
    self.missing = {}
    local selected = Data.select(self.all, { status = st.status, query = st.query })
    self.items = Data.arrange(selected, st.filter, st.sort, self.last_read)
    local narrowed = (st.status ~= "any") or (st.query ~= nil) or (st.filter ~= "all")

    local content = VerticalGroup:new{ align = "left" }
    local used = 0
    local function add(widget, h) table.insert(content, widget); used = used + h end
    add(VerticalSpan:new{ width = W.px(6) }, W.px(6))
    add(W.screenStatusBar(w, self.plugin), W.px(30))

    -- title + count
    local th = W.px(72)
    local count
    if st.query then
        count = (#self.items == 1 and "1 risultato" or (#self.items .. " risultati"))
            .. " per «" .. st.query .. "»"
    elseif narrowed then
        count = #self.items .. " di " .. #self.all .. " titoli"
    else
        count = #self.items == 1 and "1 titolo" or (#self.items .. " titoli")
    end
    add(OverlapGroup:new{ dimen = Geom:new{ w = w, h = th },
        LeftContainer:new{ dimen = Geom:new{ w = w, h = th },
            W.text("Libreria", nil, { face = W.serifFace(40, true), bold = true }) },
        RightContainer:new{ dimen = Geom:new{ w = w, h = th }, W.text(count, 14, { color = W.C.text2, max_width = math.floor(w * 0.6) }) },
    }, th)

    -- filters left, sort right
    local chips = HorizontalGroup:new{ align = "center" }
    for i, f in ipairs(Data.FILTERS) do
        if i > 1 then table.insert(chips, HorizontalSpan:new{ width = W.px(10) }) end
        table.insert(chips, chip(Data.FILTER_LABELS[f], st.filter == f, function() self:setFilter(f) end, "filter:" .. f))
    end
    local sort_chip = chip("Ordina: " .. Data.SORT_LABELS[st.sort], false, function() self:showSortMenu() end, "sort")
    local ch = W.px(44)
    add(OverlapGroup:new{ dimen = Geom:new{ w = w, h = ch },
        LeftContainer:new{ dimen = Geom:new{ w = w, h = ch }, chips },
        RightContainer:new{ dimen = Geom:new{ w = w, h = ch }, sort_chip },
    }, ch)
    add(VerticalSpan:new{ width = W.px(10) }, W.px(10))

    -- reading status left, search right
    local srow = HorizontalGroup:new{ align = "center" }
    for i, k in ipairs(Data.STATUSES) do
        if i > 1 then table.insert(srow, HorizontalSpan:new{ width = W.px(10) }) end
        local label = k == "any" and "Ogni stato" or Data.STATUS_LABELS[k]
        table.insert(srow, chip(label, st.status == k, function() self:setStatus(k) end, "status:" .. k))
    end
    local search_chip
    if st.query then
        -- the query itself is shown next to the title; the chip only clears it
        search_chip = chip("  ✕  ", true, function() self:setQuery(nil) end, "search:clear",
            w - srow:getSize().w - W.px(10))
    else
        search_chip = chip("Cerca", false, function() self:showSearch() end, "search")
    end
    add(OverlapGroup:new{ dimen = Geom:new{ w = w, h = ch },
        LeftContainer:new{ dimen = Geom:new{ w = w, h = ch }, srow },
        RightContainer:new{ dimen = Geom:new{ w = w, h = ch }, search_chip },
    }, ch)
    add(VerticalSpan:new{ width = W.px(14) }, W.px(14))

    -- grid
    local cols = Library.COLS
    local gap = W.px(18)
    local tw = math.floor((w - (cols - 1) * gap) / cols)
    local tile_h = W.tileHeight(tw)
    local pager_h = W.px(50)
    local avail = sh - nav_h - pager_h - used
    local rows = math.max(1, math.floor((avail + gap) / (tile_h + gap)))
    -- One full row would waste half the page: shrink the covers a little
    -- (never below 80 %) so that a second row fits, widening the column gap.
    local col_gap = gap
    if rows < 2 then
        local fit_w = math.floor((math.floor((avail - gap) / 2) - W.tileHeight(0)) * 2 / 3)
        if fit_w >= math.floor(tw * 0.8) then
            tw = fit_w
            tile_h = W.tileHeight(tw)
            rows = 2
            col_gap = math.floor((w - cols * tw) / (cols - 1))
        end
    end
    local per_page = rows * cols
    local list_h = W.px(W.LIST_ROW_H)
    if st.view == "list" then
        rows = math.max(1, math.floor(avail / list_h))
        per_page = rows
    end
    self.pages = math.max(1, math.ceil(#self.items / per_page))
    st.page = math.max(1, math.min(st.page or 1, self.pages))

    if #self.items == 0 then
        add(VerticalSpan:new{ width = W.px(30) }, W.px(30))
        local msg
        if narrowed and #self.all > 0 then
            msg = st.query and ("Nessun risultato per «" .. st.query .. "».") or "Nessun libro con questi filtri."
        else
            msg = self.root and ("Nessun libro in " .. self.root) or "Cartella home dei libri non impostata."
        end
        add(W.text(msg, 16, { color = W.C.text2, max_width = w }), W.px(26))
    elseif st.view == "list" then
        local first = (st.page - 1) * per_page
        for r = 1, rows do
            local it = self.items[first + r]
            if not it then break end
            add(self:row(it.file, w), list_h)
        end
    else
        local first = (st.page - 1) * per_page
        for r = 1, rows do
            local hg = HorizontalGroup:new{ align = "top" }
            local any = false
            for c = 1, cols do
                local it = self.items[first + (r - 1) * cols + c]
                if not it then break end
                any = true
                if c > 1 then table.insert(hg, HorizontalSpan:new{ width = col_gap }) end
                table.insert(hg, self:tile(it.file, tw))
            end
            if not any then break end
            if r > 1 then add(VerticalSpan:new{ width = gap }, gap) end
            add(hg, tile_h)
        end
    end

    -- pager (only with more than one page)
    local bottom = VerticalGroup:new{ align = "center" }
    if self.pages > 1 then
        local arrow = function(label, enabled, cb, name)
            return UI.Tap:new{ name = name, callback = function() if enabled then cb() end end,
                CenterContainer:new{ dimen = Geom:new{ w = W.px(90), h = pager_h },
                    W.text(label, 26, { bold = true, color = enabled and W.C.ink or W.C.rule }) } }
        end
        table.insert(bottom, HorizontalGroup:new{ align = "center",
            arrow("‹", st.page > 1, function() self:goPage(st.page - 1) end, "prev"),
            CenterContainer:new{ dimen = Geom:new{ w = W.px(240), h = pager_h },
                W.text("Pagina " .. st.page .. " di " .. self.pages, 14, { color = W.C.text2 }) },
            arrow("›", st.page < self.pages, function() self:goPage(st.page + 1) end, "next"),
        })
    end
    table.insert(bottom, W.navBar(sw, require("librimela/standalone/nav").tabs(), "library",
        function(id) require("librimela/standalone/nav").go(self.plugin, id, self, "library") end))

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

function Library:coverFn(fp, info)
    return function(cw, ch)
        local bb = Data.cover(fp, cw - W.px(2), ch - W.px(2))
        if bb then self.has_images = true end
        if not bb and not info.indexed then table.insert(self.missing, fp) end
        return W.cover(bb, info.title, info.authors, cw, ch)
    end
end

function Library:row(fp, w)
    local info = Data.bookInfo(fp)
    return W.listRow{
        name = "book:" .. fp, title = info.title, authors = info.authors, kind = info.kind,
        percent = info.percent, caption = info.caption, width = w, cover = self:coverFn(fp, info),
        callback = function() require("librimela/standalone/nav").openBook(fp, self, "library") end,
        hold_callback = function() require("librimela/standalone/nav").showInFolder(fp, self, "library") end,
    }
end

function Library:tile(fp, tw)
    local info = Data.bookInfo(fp)
    return W.coverTile{
        name = "book:" .. fp, title = info.title, kind = info.kind, percent = info.percent, caption = info.caption,
        width = tw, cover = self:coverFn(fp, info),
        callback = function() require("librimela/standalone/nav").openBook(fp, self, "library") end,
        hold_callback = function() require("librimela/standalone/nav").showInFolder(fp, self, "library") end,
    }
end

--------------------------------------------------------------------------
-- Actions
--------------------------------------------------------------------------
function Library:setFilter(f)
    local st = self:state()
    if st.filter == f then return end
    st.filter, st.page = f, 1
    self:refresh()
end

function Library:setStatus(k)
    local st = self:state()
    if st.status == k then return end
    st.status, st.page = k, 1
    self:refresh()
end

function Library:setQuery(q)
    local st = self:state()
    if q then
        q = q:gsub("^%s+", ""):gsub("%s+$", "")
        if q == "" then q = nil end
    end
    st.query, st.page = q, 1
    self:refresh()
end

--- Local search (title, author, file name), with a way to KOReader's file search.
function Library:showSearch()
    local InputDialog = require("ui/widget/inputdialog")
    local dialog
    local buttons = { {
        { text = "Annulla", id = "close", callback = function() UIManager:close(dialog) end },
        { text = "Nei file (KOReader)", callback = function()
            local q = dialog:getInputText()
            UIManager:close(dialog)
            local f = require("librimela/standalone/nav").fm()
            if f and f.filesearcher and type(f.filesearcher.onShowFileSearch) == "function" then
                UIManager:close(self)
                f.filesearcher:onShowFileSearch(q ~= "" and q or nil)
            end
        end },
        { text = "Cerca", is_enter_default = true, callback = function()
            local q = dialog:getInputText()
            UIManager:close(dialog)
            self:setQuery(q)
        end },
    } }
    -- providers that search their online sources (Tascabile…): one row each,
    -- only on request, never while typing
    for _, o in ipairs(require("librimela/content/registry").onlineSearches(nil)) do
        table.insert(buttons, { { text = o.label, callback = function()
            local q = dialog:getInputText()
            UIManager:close(dialog)
            if q ~= "" then pcall(o.provider.search_online, q) end
        end } })
    end
    dialog = InputDialog:new{
        title = "Cerca nella Libreria",
        input = self:state().query or "",
        input_hint = "titolo o autore",
        buttons = buttons,
    }
    UIManager:show(dialog)
    dialog:onShowKeyboard()
end

--- "Ordina" chip: sort order and view (Griglia / Elenco) in one small sheet.
function Library:showSortMenu()
    local ButtonDialog = require("ui/widget/buttondialog")
    local st = self:state()
    local dialog
    local buttons = {}
    local function row(text, on, fn)
        table.insert(buttons, { { text = (on and "✓  " or "     ") .. text, align = "left", callback = function()
            UIManager:close(dialog)
            fn()
        end } })
    end
    for _, s in ipairs(Data.SORTS) do
        row(Data.SORT_LABELS[s], st.sort == s, function() self:setSort(s) end)
    end
    row("Vista a griglia", st.view ~= "list", function() self:setView("grid") end)
    row("Vista a elenco", st.view == "list", function() self:setView("list") end)
    dialog = ButtonDialog:new{ title = "Ordina e mostra", title_align = "left", buttons = buttons }
    UIManager:show(dialog)
end

function Library:setSort(s)
    local st = self:state()
    if st.sort == s then return end
    st.sort = s
    st.page = 1
    self:refresh()
end

function Library:setView(v)
    local st = self:state()
    if (st.view or "grid") == v then return end
    st.view = v
    st.page = 1
    self:refresh()
end

function Library:goPage(p)
    local st = self:state()
    p = math.max(1, math.min(p, self.pages or 1))
    if p == st.page then return end
    st.page = p
    self:refresh()
end

function Library:onSwipe(_, ges)
    local dir = ges and ges.direction
    if dir == "west" then self:goPage(self:state().page + 1); return true end
    if dir == "east" then self:goPage(self:state().page - 1); return true end
    return false
end

function Library:onNextPage() self:goPage(self:state().page + 1); return true end
function Library:onPrevPage() self:goPage(self:state().page - 1); return true end

--------------------------------------------------------------------------
-- Life cycle (same rules as the Home)
--------------------------------------------------------------------------
function Library:refresh()
    self:free()
    self:build()
    UIManager:setDirty(self, function() return "ui", self.dimen, self.has_images end)
    self:indexMissing()
end

function Library:onShow()
    UIManager:setDirty(self, function() return "flashui", self.dimen, self.has_images end)
    self:indexMissing()
    return true
end

function Library:indexMissing()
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

function Library:onShowingReader()
    Router.markReturn("library")
    UIManager:close(self)
end

--- Provider items changed (a download, a chapter read…): reload once.
function Library:listen()
    self._unlisten = require("librimela/content/registry").onChange(function()
        if self._reload_pending then return end
        self._reload_pending = true
        UIManager:nextTick(function()
            self._reload_pending = nil
            if not self._shown then return end
            self:load()
            self:refresh()
        end)
    end)
end

function Library:onCloseWidget()
    if self._unlisten then self._unlisten(); self._unlisten = nil end
    self._shown = false
    if self._poll then UIManager:unschedule(self._poll) end
    self:free()
end

function Library:onClose()
    UIManager:close(self)
    return true
end

function Library:onResume()
    if self._shown then self:refresh() end
end

function Library.open(plugin)
    local ok, lib = pcall(Library.new, Library, { plugin = plugin })
    if not ok then
        logger.warn("LibriMela: Libreria failed", lib)
        local InfoMessage = require("ui/widget/infomessage")
        UIManager:show(InfoMessage:new{ text = "La Libreria di LibriMela non si è aperta: resta quella di KOReader.\n\n" .. tostring(lib) })
        return nil
    end
    lib._shown = true
    UIManager:show(lib)
    return lib
end

return Library
