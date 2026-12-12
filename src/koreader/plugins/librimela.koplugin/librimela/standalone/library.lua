--[[
LibriMela 4 - "Libreria" screen (Apple Books "Library" tab), standalone.

Books of KOReader's home folder (scanned read-only, sidecar folders skipped)
and provider items, as a paged cover grid (3, 4 or 5 columns) or a list:
main filters Tutti · Libri · Manga · Comics, the rest (order, view, reading
status, format, KOReader collection, offline only) in the "Ordina e filtra"
sheet (librimela/sheet). Page arrows and left/right swipes (no scrolling: E-Ink).
Data per visible tile only (title, cover, percent from KOReader).
State in Router.state.library (closing a book comes back to the same page);
the choices (not the page or the search) are saved in librimela.lua and
restored at the next start (D4.3). ⋯ on list rows / long press = book actions.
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

--- Size of the covers in the grid: `w` wide, `cols` columns, `avail` px of height for the
-- rows, `gap` between them; `tileHeight(width)` gives the height of a tile.
-- Returns tile width, tile height, gap between columns.
-- One full row would waste half the page: the covers shrink a little (never below 80 %)
-- so that a second row fits, widening the column gap. 4.10.10 (Tascabile report 14): when
-- not even one row fits (landscape, 4–5 columns) the covers shrink until it does, so the
-- titles never run under the page bar.
function Library.gridFit(w, cols, avail, gap, tileHeight)
    local tw = math.floor((w - (cols - 1) * gap) / cols)
    local tile_h = tileHeight(tw)
    local col_gap = gap
    local function widen()
        if cols > 1 then col_gap = math.floor((w - cols * tw) / (cols - 1)) end
    end
    local rows = math.floor((avail + gap) / (tile_h + gap))
    if rows < 2 then
        local fit_w = math.floor((math.floor((avail - gap) / 2) - tileHeight(0)) * 2 / 3)
        if fit_w >= math.floor(tw * 0.8) then
            tw = fit_w
            tile_h = tileHeight(tw)
            widen()
        end
    end
    if tile_h > avail then
        local fit_w = math.floor((avail - tileHeight(0)) * 2 / 3)
        if fit_w > 0 and fit_w < tw then
            tw = fit_w
            tile_h = tileHeight(tw)
            widen()
        end
    end
    return tw, tile_h, col_gap
end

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
    local t0 = Data.now()
    self.all = Data.libraryItems(root, 0, self.plugin and self.plugin.ui)
    -- G3: a scan limit reached is said, never silent
    self.scan_notice = root and Data._scan and Data._scan.root == root and Data.limitNotice(Data._scan.info) or nil
    local ms = Data.sinceMs(t0)
    if ms and #self.all >= Data.LOG_MIN_ITEMS then
        logger.info("LibriMela: Libreria, scansione di", #self.all, "titoli in", ms, "ms")
    end
    self.last_read = Data.lastReadMap()
    self._authors = {}
end

--------------------------------------------------------------------------
-- Saved choices (D4.3): kept across restarts, validated on load
--------------------------------------------------------------------------
Library.PREF_KEYS = { "filter", "sort", "view", "cols", "status", "format", "collection", "offline",
    "source", "group", "new_only", "device" }

--- Only known values of a saved table are kept (an old "pdf" filter becomes the PDF format).
function Library.validPrefs(t)
    local out = {}
    if type(t) ~= "table" then return out end
    if t.filter == "pdf" then out.format = "pdf"
    elseif Data.FILTER_LABELS[t.filter] then out.filter = t.filter end
    if Data.SORT_LABELS[t.sort] then out.sort = t.sort end
    if t.view == "grid" or t.view == "list" then out.view = t.view end
    for _, c in ipairs(Data.COLS) do if t.cols == c then out.cols = c end end
    if Data.STATUS_LABELS[t.status] then out.status = t.status end
    if Data.FORMAT_LABELS[t.format] then out.format = t.format end
    if type(t.collection) == "string" and t.collection ~= "" then out.collection = t.collection end
    if t.offline == true then out.offline = true end
    if type(t.source) == "string" and t.source ~= "" then out.source = t.source end
    if Data.GROUP_LABELS[t.group] and t.group ~= "none" then out.group = t.group end
    if t.new_only == true then out.new_only = true end
    if t.device == true then out.device = true end
    return out
end

function Library:state()
    local st = Router.state.library
    if not st._restored then
        st._restored = true
        local ok, Settings = pcall(require, "librimela/settings")
        if ok then
            for k, v in pairs(Library.validPrefs(Settings.read("library_prefs"))) do st[k] = v end
        end
        if not Data.FILTER_LABELS[st.filter] then st.filter = "all" end
    end
    return st
end

function Library:savePrefs()
    local st = self:state()
    local t = {}
    for _, k in ipairs(Library.PREF_KEYS) do t[k] = st[k] end
    local ok, Settings = pcall(require, "librimela/settings")
    if ok then Settings.save("library_prefs", Library.validPrefs(t)); Settings.flush() end
end

--- Active secondary filters, as one line ("In lettura · PDF · Preferiti"), or nil.
function Library.summary(st, coll_label)
    local parts = {}
    if st.status and st.status ~= "any" then table.insert(parts, Data.STATUS_LABELS[st.status]) end
    if st.format and st.format ~= "any" then table.insert(parts, Data.FORMAT_LABELS[st.format]) end
    if st.collection then table.insert(parts, coll_label or st.collection) end
    if st.offline then table.insert(parts, "Solo offline") end
    if st.device then table.insert(parts, "Scaricati") end
    if st.source then table.insert(parts, st.source == "local" and "Sul dispositivo" or st.source) end
    if st.new_only then table.insert(parts, "Con capitoli nuovi") end
    return #parts > 0 and table.concat(parts, " · ") or nil, #parts
end

local function collectionLabel(id)
    if id == "favorites" then return "Preferiti" end
    return id
end

--- The filtered and sorted list. A page change keeps the list of the previous
-- build (E, 4.9: 10000 books are not filtered and sorted again at every page).
function Library:arrangeItems(st)
    local keep = self._same_list and self.items
    self._same_list = nil
    if keep then return end
    local t0 = Data.now()
    local selected = Data.select(self.all, { status = st.status, query = st.query })
    selected = Data.refine(selected, { format = st.format, collection = st.collection,
        in_collection = Data.inCollection, offline_only = st.offline, source = st.source, new_only = st.new_only,
        device_only = st.device })
    self.homonyms = Data.homonyms(self.all)
    self._authors = self._authors or {}
    self.items = Data.arrange(selected, st.filter, st.sort, self.last_read,
        Data.authorsMemo(self._authors))
    local ms = Data.sinceMs(t0)
    if ms and #self.all >= Data.LOG_MIN_ITEMS then
        logger.info("LibriMela: Libreria, filtri e ordine", st.sort, "di", #self.all, "titoli in", ms, "ms")
    end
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
    self:arrangeItems(st)
    local summary, n_sec = Library.summary(st, st.collection and collectionLabel(st.collection))
    local narrowed = n_sec > 0 or (st.query ~= nil) or (st.filter ~= "all")

    local content = VerticalGroup:new{ align = "left" }
    local used = 0
    local function add(widget, h) table.insert(content, widget); used = used + h end
    add(VerticalSpan:new{ width = W.px(6) }, W.px(6))
    add(W.screenStatusBar(w, self.plugin), W.px(30))

    -- title + count
    local th = W.px(66)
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

    -- D7 (mockup «Libreria unificata»): main filters as a full-width segmented
    -- control, then the capsules Recenti (order) · Filtri · Raccolte and the search
    local bsz = 46
    local bw = W.px(bsz)
    local seg = {}
    for _, f in ipairs(Data.FILTERS) do
        table.insert(seg, { text = Data.FILTER_LABELS[f], size = 15, selected = st.filter == f,
            name = "filter:" .. f, callback = function() self:setFilter(f) end })
    end
    add(UI.segmented{ width = w, height = bsz, items = seg }, bw)
    add(VerticalSpan:new{ width = W.px(12) }, W.px(12))
    local cgap = W.px(10)
    local cw = w - bw - 2 * cgap - W.px(24)
    local w_sort, w_filt = math.floor(cw * 0.36), math.floor(cw * 0.28)
    local w_coll = cw - w_sort - w_filt
    local filt_text = n_sec > 0 and ("Filtri · " .. n_sec) or "Filtri"
    add(HorizontalGroup:new{ align = "center",
        UI.capsuleButton{ text = Data.SORT_LABELS[st.sort] or "Recenti", width = w_sort, height = bsz,
            name = "sort", callback = function() self:showSort() end },
        HorizontalSpan:new{ width = cgap },
        UI.capsuleButton{ text = filt_text, width = w_filt, height = bsz, active = n_sec > 0,
            name = "filters", callback = function() self:showFilters() end },
        HorizontalSpan:new{ width = cgap },
        -- KOReader's collections, one tap away (D4.10)
        UI.capsuleButton{ text = "Raccolte", width = w_coll, height = bsz, name = "collections", callback = function()
            require("librimela/standalone/nav").showCollections(self.plugin, self)
        end },
        HorizontalSpan:new{ width = W.px(24) },
        UI.round{ icon = "search", size = bsz, icon_size = 22, name = "search", selected = st.query ~= nil,
            callback = function() self:showSearch() end },
    }, bw)

    -- active secondary filters and search: one line, with "Azzera"
    if summary or st.query then
        local text = summary or ""
        if st.query then text = (summary and (summary .. " · ") or "") .. "«" .. st.query .. "»" end
        local lh = W.px(40)
        add(OverlapGroup:new{ dimen = Geom:new{ w = w, h = lh },
            LeftContainer:new{ dimen = Geom:new{ w = w, h = lh },
                W.text(text, 14, { color = W.C.text2, max_width = w - W.px(120) }) },
            RightContainer:new{ dimen = Geom:new{ w = w, h = lh },
                UI.Tap:new{ name = "filters:reset", callback = function() self:resetFilters() end,
                    CenterContainer:new{ dimen = Geom:new{ w = W.px(110), h = lh }, W.text("Azzera", 14, { bold = true }) } } },
        }, lh)
    else
        add(VerticalSpan:new{ width = W.px(8) }, W.px(8))
    end
    if self.scan_notice then
        local nh = W.px(34)
        add(LeftContainer:new{ dimen = Geom:new{ w = w, h = nh },
            W.text(self.scan_notice, 13, { color = W.C.text2, max_width = w }) }, nh)
    end
    add(VerticalSpan:new{ width = W.px(8) }, W.px(8))

    -- grid
    local cols = st.cols or Library.COLS
    local gap = W.px(cols >= 5 and 14 or 18)
    local pager_h = W.px(54)
    local avail = sh - nav_h - pager_h - used
    local tw, tile_h, col_gap = Library.gridFit(w, cols, avail, gap, W.tileHeight)
    local list_h = W.px(W.LIST_ROW_H)
    local list_view = st.view == "list"

    -- D4.10: blocks (rows of covers or list rows, and group titles when grouped)
    -- laid out on pages; a group title is never the last line of a page
    local blocks = {}
    local groups = (st.group and st.group ~= "none") and Data.group(self.items, st.group)
        or { { items = self.items } }
    local group_h = W.px(W.GROUP_H)
    for _, g in ipairs(groups) do
        if g.label then table.insert(blocks, { header = g.label, count = #g.items }) end
        local step = list_view and 1 or cols
        for k = 1, #g.items, step do
            local chunk = {}
            for c = k, math.min(#g.items, k + step - 1) do table.insert(chunk, g.items[c]) end
            table.insert(blocks, { items = chunk })
        end
    end
    local heights, gaps, keep = {}, {}, {}
    for b, blk in ipairs(blocks) do
        if blk.header then
            heights[b], keep[b] = group_h, true
            gaps[b] = list_view and 0 or W.px(8)
        else
            heights[b] = list_view and list_h or tile_h
            gaps[b] = (list_view or (blocks[b - 1] and blocks[b - 1].header)) and 0 or gap
        end
    end
    self.page_ranges = Data.paginate(heights, avail, gaps, keep)
    self.pages = #self.page_ranges
    st.page = math.max(1, math.min(st.page or 1, self.pages))

    if #self.items == 0 then
        add(VerticalSpan:new{ width = W.px(30) }, W.px(30))
        -- LM-026: an empty state with words, not the raw path of the folder
        local e = Data.emptyLibraryText(narrowed and #self.all > 0, st.query, self.root)
        add(UI.emptyState{ width = w, height = W.px(280), icon = e.icon, title = e.title, text = e.text }, W.px(280))
    else
        local range = self.page_ranges[st.page]
        for b = range.first, range.last do
            local blk = blocks[b]
            if b > range.first and gaps[b] > 0 then add(VerticalSpan:new{ width = gaps[b] }, gaps[b]) end
            if blk.header then
                add(W.groupHeader(blk.header, blk.count, w), group_h)
            elseif list_view then
                add(self:row(blk.items[1], w), list_h)
            else
                local hg = HorizontalGroup:new{ align = "top" }
                for c, it in ipairs(blk.items) do
                    if c > 1 then table.insert(hg, HorizontalSpan:new{ width = col_gap }) end
                    table.insert(hg, self:tile(it, tw))
                end
                add(hg, tile_h)
            end
        end
    end

    -- pager (only with more than one page), D7: round arrows at the edges
    local bottom = VerticalGroup:new{ align = "center" }
    if self.pages > 1 then
        local LineWidget = require("ui/widget/linewidget")
        local ab = 40
        local arrow = function(icon, enabled, cb, name)
            local cell = CenterContainer:new{ dimen = Geom:new{ w = W.px(ab + 16), h = pager_h },
                enabled and UI.round{ icon = icon, size = ab, icon_size = 20, name = name, callback = cb }
                    or HorizontalSpan:new{ width = W.px(ab) } }
            return cell
        end
        table.insert(bottom, LineWidget:new{ background = Blitbuffer.colorFromString(W.C.rule),
            dimen = Geom:new{ w = w, h = W.px(1) } })
        table.insert(bottom, HorizontalGroup:new{ align = "center",
            arrow("chevron-left", st.page > 1, function() self:goPage(st.page - 1) end, "prev"),
            CenterContainer:new{ dimen = Geom:new{ w = w - 2 * W.px(ab + 16), h = pager_h },
                W.text("Pagina " .. st.page .. " di " .. self.pages, 15, { color = W.C.text2 }) },
            arrow("chevron-right", st.page < self.pages, function() self:goPage(st.page + 1) end, "next"),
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
        local bb, stale = Data.cover(fp, cw - W.px(2), ch - W.px(2))
        if bb then self.has_images = true end
        if (not bb and not info.indexed) or stale then table.insert(self.missing, fp) end
        return W.cover(bb, info.title, info.authors, cw, ch)
    end
end

--- Caption under a cover: provider items of homonymous series also say their source.
function Library.tileCaption(info, homonym)
    if info.ext and homonym and W.hasText(info.source) then
        return W.hasText(info.caption) and (info.source .. " · " .. info.caption) or info.source
    end
    return info.caption
end

function Library:row(it, w)
    local fp = it.file
    local info = Data.bookInfo(fp)
    local status = info.status and Data.STATUS_ROW[info.status] or nil
    -- provider items: only the statuses that say something beyond the caption
    if info.ext and info.status ~= "complete" and info.status ~= "abandoned" then status = nil end
    return W.listRow{
        name = "book:" .. fp, title = info.title, authors = info.authors, kind = info.kind,
        percent = info.percent, caption = info.caption, status_label = status, ext = info.ext,
        source = info.source, offline = info.offline, storage_label = info.storage_label, new_count = info.new_count,
        width = w, cover = self:coverFn(fp, info),
        callback = function() require("librimela/standalone/nav").openBook(fp, self, "library") end,
        hold_callback = function() self:showBookActions(fp, info) end,
        more_callback = function() self:showBookActions(fp, info) end,
    }
end

function Library:tile(it, tw)
    local fp = it.file
    local info = Data.bookInfo(fp)
    return W.coverTile{
        name = "book:" .. fp, title = info.title, kind = info.kind, percent = info.percent,
        caption = Library.tileCaption(info, self.homonyms and self.homonyms[fp]),
        width = tw, cover = self:coverFn(fp, info),
        callback = function() require("librimela/standalone/nav").openBook(fp, self, "library") end,
        hold_callback = function() self:showBookActions(fp, info) end,
    }
end

--------------------------------------------------------------------------
-- Actions
--------------------------------------------------------------------------
function Library:setFilter(f)
    local st = self:state()
    if st.filter == f then return end
    st.filter, st.page = f, 1
    self:savePrefs()
    self:refresh()
end

function Library:setStatus(k)
    local st = self:state()
    if st.status == k then return end
    st.status, st.page = k, 1
    self:savePrefs()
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
            if q ~= "" then require("librimela/content/registry").searchOnline(o, q) end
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

--- ⋯ / long press on a book: KOReader's own actions; the destructive ones (Elimina,
-- «Da leggere» = Reset) use KOReader's dialogs, which ask first (D86, D87).
-- Provider items: the provider's own actions (as in the Home).
function Library:showBookActions(fp, info)
    local Nav = require("librimela/standalone/nav")
    if Data.isExt(fp) then
        return Nav.showInFolder(fp, self, "library") -- provider items: their actions menu
    end
    -- LibriMela's action sheet (D4.5), the same menu other plugins get from the UI API
    local items = {
        { text = "Apri", icon = "page", callback = function() Nav.openBook(fp, self, "library") end },
    }
    local fm = Nav.fm()
    if fm and fm.bookinfo and type(fm.bookinfo.show) == "function" then
        table.insert(items, { text = "Informazioni sul libro", icon = "text", callback = function() fm.bookinfo:show(fp) end })
    end
    local fav = Data.inCollection(fp, "favorites")
    table.insert(items, { text = fav and "Togli dai Preferiti" or "Aggiungi ai Preferiti", icon = fav and "bookmark-on" or "bookmark", callback = function()
        Data.toggleFavorite(fp)
        if self:state().collection then self:refresh() end
    end })
    if #Data.collections() > 0 then
        table.insert(items, { text = "Raccolte…", icon = "collections", callback = function() self:showBookCollections(fp, info) end })
    end
    -- 4.10.3: the reading status, as in KOReader's file manager (parity)
    table.insert(items, { text = "Stato…", icon = "check", callback = function() self:showStatus(fp, info) end })
    table.insert(items, { text = "Categoria…", icon = "filter", callback = function() self:showCategory(fp, info) end })
    table.insert(items, { text = "Mostra nella cartella", icon = "folder", callback = function() Nav.showInFolder(fp, self, "library") end })
    -- 4.10.16 (group 4, item 6, D87): deletes the file: KOReader's dialog asks first
    if Nav.fm() and type(Nav.fm().showDeleteFileDialog) == "function" then
        table.insert(items, { text = "Elimina…", icon = "close", callback = function()
            Nav.deleteBook(fp, function()
                -- the Libreria rescans: the deleted file is gone from the list
                if self._shown then self:load(); self:refresh() end
                Library.notify("Eliminato")
            end)
        end })
    end
    require("librimela/actions").show{ title = info and info.title or Data.fileTitle(fp), items = items }
end

--- A short notice (KOReader's Notification), never a confirmation (D86).
function Library.notify(text)
    local ok, Notification = pcall(require, "ui/widget/notification")
    if ok and Notification then UIManager:show(Notification:new{ text = text }) end
end

--- «Da leggere · In lettura · In pausa · Terminato», the current one checked.
-- «Da leggere» (D87, 4.10.17) is a status like the others: only summary.status
-- changes, nothing is deleted, so nothing is asked; a short notice says it is done.
function Library:showStatus(fp, info)
    local cur = info and info.status
    local items = { { text = Data.STATUS_ROW.new, checked = cur == "new" or nil, callback = function()
        if Data.markUnread(fp, cur) then
            self:refresh()
            Library.notify("Segnato «Da leggere»")
        end
    end } }
    for _, s in ipairs(Data.SET_STATUSES) do
        table.insert(items, { text = Data.STATUS_ROW[s], checked = cur == s or nil,
            callback = function()
                if Data.setBookStatus(fp, s) then self:refresh() end
            end })
    end
    require("librimela/actions").show{ title = "Stato", items = items }
end

--- KOReader's collections with this book ticked: a tap adds or removes it (KOReader
-- writes its own collection file). New collections: KOReader's screen.
function Library.collectionChoices(fp, on_change)
    local items = {}
    for _, c in ipairs(Data.collections()) do
        local on = Data.inCollection(fp, c.id)
        table.insert(items, { text = (on and "✓  " or "") .. c.label, callback = function()
            Data.toggleCollection(fp, c.id)
            if on_change then on_change() end
        end })
    end
    table.insert(items, { text = "Gestisci le raccolte (KOReader)",
        callback = function() require("librimela/standalone/nav").nativeCollections() end })
    return items
end

function Library:showBookCollections(fp, info)
    require("librimela/actions").show{ title = "Raccolte · " .. (info and info.title or Data.fileTitle(fp)),
        items = Library.collectionChoices(fp, function() if self:state().collection then self:refresh() end end) }
end

--- Category of a local file (Libro, Manga, Comics) or automatic (from the file).
Library.CATEGORY_LABELS = { books = "Libro", manga = "Manga", comics = "Comics" }
function Library.categoryChoices(fp, on_change)
    local forced = Data.categoryOverride(fp)
    local items = { { text = (forced == nil and "✓  " or "") .. "Automatica (dal file)", callback = function()
        Data.setCategory(fp, nil)
        if on_change then on_change() end
    end } }
    for _, c in ipairs(Data.CATEGORIES) do
        table.insert(items, { text = (forced == c and "✓  " or "") .. Library.CATEGORY_LABELS[c], callback = function()
            Data.setCategory(fp, c)
            if on_change then on_change() end
        end })
    end
    return items
end

function Library:showCategory(fp, info)
    require("librimela/actions").show{ title = "Categoria · " .. (info and info.title or Data.fileTitle(fp)),
        items = Library.categoryChoices(fp, function() self:refresh() end) }
end

--- "Ordina e filtra" sheet: order, view, reading status, format, collection, offline.
-- Every choice applies at once (the Libreria below is redrawn) and is saved.
--- «Recenti» capsule (D7): the order, as a sheet with the current one ticked.
function Library:showSort()
    local st = self:state()
    local items = {}
    for _, k in ipairs(Data.SORTS) do
        table.insert(items, { text = Data.SORT_LABELS[k], icon = st.sort == k and "check" or nil,
            callback = function() self:setSort(k) end })
    end
    require("librimela/actions").show{ title = "Ordina per", items = items }
end

function Library:showFilters()
    local Sheet = require("librimela/sheet")
    local VerticalGroup = require("ui/widget/verticalgroup")
    local VerticalSpan = require("ui/widget/verticalspan")
    local CenterContainer = require("ui/widget/container/centercontainer")
    local sheet
    local function apply(fn)
        return function()
            fn()
            local st = self:state()
            st.page = 1
            self:savePrefs()
            self:refresh()
            if sheet then sheet:rebuild() end
        end
    end
    sheet = Sheet:new{ title = "Ordina e filtra", build = function(_, w)
        local st = self:state()
        local vg = VerticalGroup:new{ align = "left" }
        local function sec(label, items, max)
            table.insert(vg, Sheet.section(label, w))
            table.insert(vg, Sheet.choices{ width = w, items = items, max = max })
            table.insert(vg, VerticalSpan:new{ width = W.px(8) })
        end
        -- 4.10.16 (group 4, item 5): «Azzera i filtri» first, always in view (with
        -- Tascabile's sections it was below the fold)
        local _, n_active = Library.summary(st)
        if n_active > 0 then
            table.insert(vg, UI.Tap:new{ name = "filters:reset", callback = function()
                    self:resetFilters()
                    sheet:rebuild()
                end,
                CenterContainer:new{ dimen = Geom:new{ w = w, h = W.px(48) },
                    W.text("Azzera i filtri (" .. n_active .. ")", 16, { bold = true }) } })
        end
        local items = {}
        for _, k in ipairs(Data.SORTS) do
            table.insert(items, { text = Data.SORT_LABELS[k], size = 15, selected = st.sort == k, name = "sort:" .. k,
                callback = apply(function() st.sort = k end) })
        end
        sec("Ordina per", items)
        items = {}
        for _, c in ipairs(Data.COLS) do
            table.insert(items, { text = "Griglia " .. c, size = 15, selected = st.view ~= "list" and (st.cols or Library.COLS) == c,
                name = "cols:" .. c, callback = apply(function() st.view = "grid"; st.cols = c end) })
        end
        table.insert(items, { text = "Elenco", size = 15, selected = st.view == "list", name = "view:list",
            callback = apply(function() st.view = "list" end) })
        sec("Vista", items)
        items = {}
        for _, g in ipairs(Data.GROUPS) do
            table.insert(items, { text = Data.GROUP_LABELS[g], size = 15, selected = (st.group or "none") == g,
                name = "group:" .. g, callback = apply(function() st.group = g ~= "none" and g or nil end) })
        end
        sec("Raggruppa per", items)
        items = {}
        for _, k in ipairs(Data.STATUSES) do
            table.insert(items, { text = k == "any" and "Tutti" or Data.STATUS_LABELS[k], size = 15,
                selected = (st.status or "any") == k, name = "status:" .. k, callback = apply(function() st.status = k end) })
        end
        sec("Stato", items)
        items = {}
        for _, k in ipairs(Data.FORMATS) do
            table.insert(items, { text = Data.FORMAT_LABELS[k], size = 15, selected = (st.format or "any") == k,
                name = "format:" .. k, callback = apply(function() st.format = k end) })
        end
        sec("Formato", items)
        local colls = Data.collections()
        if #colls > 0 then
            items = { { text = "Tutte", size = 15, selected = st.collection == nil, name = "coll:none",
                callback = apply(function() st.collection = nil end) } }
            for _, c in ipairs(colls) do
                table.insert(items, { text = c.label, size = 15, selected = st.collection == c.id, name = "coll:" .. c.id,
                    callback = apply(function() st.collection = c.id end) })
            end
            sec("Raccolta di KOReader", items, 4)
        end
        if require("librimela/content/registry").hasProviders() then
            sec("Disponibilità", {
                -- one choice at a time (the row looks like a radio button)
                -- 4.10.6: "Scaricati" = chapters downloaded or imported, the count of
                -- the provider's download manager; "Solo offline" also takes the cache
                { text = "Tutto", size = 15, selected = not st.offline and not st.new_only and not st.device,
                  name = "offline:no", callback = apply(function() st.offline, st.new_only, st.device = nil, nil, nil end) },
                { text = "Solo offline", size = 15, selected = st.offline == true, name = "offline:yes",
                  callback = apply(function() st.offline, st.new_only, st.device = true, nil, nil end) },
                { text = "Scaricati", size = 15, selected = st.device == true, name = "device:yes",
                  callback = apply(function() st.offline, st.new_only, st.device = nil, nil, true end) },
                -- 4.10.16 (group 4, item 5): one row (the second row had no label)
                { text = "Capitoli nuovi", size = 15, selected = st.new_only == true, name = "new:yes",
                  callback = apply(function() st.offline, st.new_only, st.device = nil, true, nil end) },
            }, 4)
            items = { { text = "Tutte", size = 15, selected = st.source == nil, name = "source:any",
                callback = apply(function() st.source = nil end) },
                { text = "Sul dispositivo", size = 15, selected = st.source == "local", name = "source:local",
                callback = apply(function() st.source = "local" end) } }
            for _, src in ipairs(Data.sources(self.all)) do
                table.insert(items, { text = src, size = 15, selected = st.source == src, name = "source:" .. src,
                    callback = apply(function() st.source = src end) })
            end
            sec("Fonte", items, 4)
        end
        return vg
    end }
    UIManager:show(sheet)
end

--- Secondary filters and search back to "everything" (order and view stay).
function Library:resetFilters()
    Router.clearLibraryFilters(self:state())
    self:savePrefs()
    self:refresh()
end

function Library:setSort(s)
    local st = self:state()
    if st.sort == s then return end
    st.sort = s
    st.page = 1
    self:savePrefs()
    self:refresh()
end

function Library:setView(v)
    local st = self:state()
    if (st.view or "grid") == v then return end
    st.view = v
    st.page = 1
    self:savePrefs()
    self:refresh()
end

function Library:goPage(p)
    local st = self:state()
    p = math.max(1, math.min(p, self.pages or 1))
    if p == st.page then return end
    st.page = p
    self._same_list = true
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
        -- new covers only: same list, unless the order depends on the new metadata
        self._same_list = self:state().sort ~= "author"
        if not self._same_list then self._authors = {} end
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
    lib:listen() -- provider items changed (download, action, chapter read): reload once (fixed in 4.3.0)
    UIManager:show(lib)
    return lib
end

return Library
