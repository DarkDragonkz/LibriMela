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
local Geom = require("ui/geometry")
local InputContainer = require("ui/widget/container/inputcontainer")
local UIManager = require("ui/uimanager")
local logger = require("logger")
local Data = require("librimela/standalone/data")
local Router = require("librimela/standalone/router")
local UI = require("librimela/ui")
local W = require("librimela/standalone/widgets")

local Library = InputContainer:extend{
    name = "librimela_library",
    covers_fullscreen = true,
    plugin = nil,
}

Library.MARGIN = 28
Library.COLS = 4

-- Free height under the last row of covers (its captions touched the line of the pager).
Library.BOTTOM_ROOM = 10
-- How much the covers may shrink so that two rows fit: 70 % (75 is enough for 3 columns on
-- every Kindle, 71 with a filter on); 65 % when each row has the title of its group above.
Library.MIN_SHRINK, Library.MIN_SHRINK_GROUPS = 0.7, 0.65

--- Size of the covers in the grid: `w` wide, `cols` columns, `avail` px of height for the
-- rows, `gap` between them; `tileHeight(width)` gives the height of a tile; `head` = height
-- of a group title with its space (nil when the books are not grouped).
-- Returns tile width, tile height, gap between columns.
-- One full row would waste half the page: the covers shrink a little so that a second row
-- fits, widening the column gap; with groups, two titles with a row each, else two rows.
-- 4.10.10 (Tascabile report 14): when not even one row fits (landscape, 4-5 columns) the
-- covers shrink until it does, below the title of its group too.
function Library.gridFit(w, cols, avail, gap, tileHeight, head)
    head = head or 0
    local natural = math.floor((w - (cols - 1) * gap) / cols)
    -- the size for a row of `room` px, or nil below `min` of the natural width
    local function fit(room, min)
        local tw = natural
        if tileHeight(tw) > room then tw = math.floor((room - tileHeight(0)) * 2 / 3) end
        if tw < math.max(1, math.floor(natural * min)) then return nil end
        local col_gap = gap
        if tw < natural and cols > 1 then col_gap = math.floor((w - cols * tw) / (cols - 1)) end
        return tw, tileHeight(tw), col_gap
    end
    local half = math.floor((avail - gap) / 2)
    local tw, tile_h, col_gap
    if head > 0 then tw, tile_h, col_gap = fit(half - head, Library.MIN_SHRINK_GROUPS) end
    if not tw then tw, tile_h, col_gap = fit(half, Library.MIN_SHRINK) end
    if not tw then tw, tile_h, col_gap = fit(avail - head, 0) end
    if not tw then return natural, tileHeight(natural), gap end
    return tw, tile_h, col_gap
end

function Library:init()
    Data.newScreen() -- 4.10.30 (N3): the provider is asked again for this screen
    W.pagedScreen(self)
    self:load()
    self:build()
end

--- Scan once per opening (page changes reuse it). `max_age`: a scan of so many seconds
-- ago is good too.
function Library:load(max_age)
    local root = Data.homeDir()
    self.root = root
    local t0 = Data.now()
    self.all = Data.libraryItems(root, max_age or 0, self.plugin and self.plugin.ui)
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
    -- S-07 (14/12/2026): two names that said the same thing
    if st.device then table.insert(parts, "Capitoli scaricati") end
    if st.source then table.insert(parts, st.source == "local" and "Libri tuoi" or st.source) end
    if st.new_only then table.insert(parts, "Con capitoli nuovi") end
    return #parts > 0 and table.concat(parts, " · ") or nil, #parts
end

local function collectionLabel(id)
    if id == "favorites" then return "Preferiti" end
    return id
end

--- Page number typed by the reader: the nearest one of `pages`, nil when it is no number. Pure.
function Library.pageFrom(typed, pages)
    local n = tonumber((tostring(typed or ""):match("^%s*(%d+)%s*$")))
    return n and math.max(1, math.min(pages, n)) or nil
end

--- The items in groups, kept until the list or the grouping changes (every book is
-- looked at: not at every page).
function Library:grouped(by)
    if not (by and by ~= "none") then return { { items = self.items } } end
    if not (self._groups and self._groups.by == by) then
        self._groups = { by = by, list = Data.group(self.items, by) }
    end
    return self._groups.list
end

--- The filtered and sorted list. A page change keeps the list of the previous
-- build (E, 4.9: 10000 books are not filtered and sorted again at every page).
function Library:arrangeItems(st)
    local keep = self._same_list and self.items
    self._same_list = nil
    if keep then return end
    self._groups = nil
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
    self.has_images = false -- 4.10.19 (review LM-ui M2): only the covers of this build count
    local HorizontalGroup = require("ui/widget/horizontalgroup")
    local HorizontalSpan = require("ui/widget/horizontalspan")
    local LeftContainer = require("ui/widget/container/leftcontainer")
    local OverlapGroup = require("ui/widget/overlapgroup")
    local RightContainer = require("ui/widget/container/rightcontainer")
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

    -- title + count (D98: the screen head, serif over the black rule)
    local th = W.px(W.LARGE_TITLE_H)
    local count
    if st.query then
        count = (#self.items == 1 and "1 risultato" or (#self.items .. " risultati"))
            .. " per «" .. st.query .. "»"
    elseif narrowed then
        count = #self.items .. " di " .. #self.all .. " titoli"
    else
        count = #self.items == 1 and "1 titolo" or (#self.items .. " titoli")
    end
    add(W.screenHead("Libreria", w, { right = count }), th)

    -- L-2 (4.16.0, UX interview 18/12/2026): one row of commands. The main filters as
    -- tabs, then «Ordina e filtra» (order, filters and the collections in one sheet) and
    -- the search; was a second row of capsules Recenti · Filtri · Raccolte (D7)
    local bsz = 46
    local bw = W.px(bsz)
    local cgap = W.px(10)
    local filt_text = n_sec > 0 and ("Ordina e filtra · " .. n_sec) or "Ordina e filtra"
    local filt_w = W.text(filt_text, 15, { bold = true }):getSize().w + W.px(28)
    local seg_w = w - filt_w - bw - 2 * cgap - W.px(6)
    local seg = {}
    for _, f in ipairs(Data.FILTERS) do
        table.insert(seg, { text = Data.FILTER_LABELS[f], size = 15, selected = st.filter == f,
            name = "filter:" .. f, callback = function() self:setFilter(f) end })
    end
    add(HorizontalGroup:new{ align = "center",
        UI.segmented{ width = seg_w, height = bsz, items = seg, level = true },
        HorizontalSpan:new{ width = cgap + W.px(6) },
        UI.capsuleButton{ text = filt_text, width = filt_w, height = bsz, active = n_sec > 0,
            name = "filters", callback = function() self:showFilters() end },
        HorizontalSpan:new{ width = cgap },
        UI.round{ icon = "search", size = bsz, icon_size = 22, name = "search", selected = st.query ~= nil,
            callback = function() self:showSearch() end },
    }, bw)

    -- active secondary filters and search: one line, with "Azzera"
    -- (the words of the search are in the count beside the title)
    local reset_line = summary ~= nil or st.query ~= nil
    if reset_line then
        local lh = W.px(44) -- S-11: «Azzera» at least 44 high
        add(OverlapGroup:new{ dimen = Geom:new{ w = w, h = lh },
            LeftContainer:new{ dimen = Geom:new{ w = w, h = lh },
                W.text(summary or "", 14, { color = W.C.text2, max_width = w - W.px(120) }) },
            RightContainer:new{ dimen = Geom:new{ w = w, h = lh },
                UI.Tap:new{ name = "filters:reset", callback = function() self:resetFilters() end,
                    RightContainer:new{ dimen = Geom:new{ w = W.px(110), h = lh }, W.text("Azzera", 14, { bold = true }) } } },
        }, lh)
    else
        add(VerticalSpan:new{ width = W.px(8) }, W.px(8))
    end
    if self.scan_notice then
        local nh = W.px(34)
        add(LeftContainer:new{ dimen = Geom:new{ w = w, h = nh },
            W.text(self.scan_notice, 13, { color = W.C.text2, max_width = w }) }, nh)
    end
    if self.scan_notice or not reset_line then add(VerticalSpan:new{ width = W.px(8) }, W.px(8)) end

    -- grid
    local cols = st.cols or Library.COLS
    local gap = W.px(cols >= 5 and 14 or 18)
    local pager_h = W.px(54)
    local avail = sh - nav_h - pager_h - used
    local list_h = W.px(W.LIST_ROW_H)
    local list_view = st.view == "list"
    local by = st.group and st.group ~= "none" and st.group or nil
    local group_h, group_gap = W.px(W.GROUP_H), W.px(8)
    if not list_view then avail = avail - W.px(Library.BOTTOM_ROOM) end
    local tw, tile_h, col_gap = Library.gridFit(w, cols, avail, gap, W.tileHeight, by and group_h + group_gap)

    -- D4.10: blocks (rows of covers or list rows, and group titles when grouped)
    -- laid out on pages; a group title is never the last line of a page
    local blocks = {}
    local groups = self:grouped(st.group)
    if by and not list_view then groups = Data.mergeSingles(groups, by) end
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
            gaps[b] = list_view and 0 or group_gap
        else
            heights[b] = list_view and list_h or tile_h
            gaps[b] = list_view and 0 or ((blocks[b - 1] and blocks[b - 1].header) and group_gap or gap)
        end
    end
    self.page_ranges = Data.paginate(heights, avail, gaps, keep)
    self.pages = #self.page_ranges
    st.page = math.max(1, math.min(st.page or 1, self.pages))

    if #self.items == 0 then
        add(VerticalSpan:new{ width = W.px(30) }, W.px(30))
        -- LM-026: an empty state with words, not the raw path of the folder
        local e = Data.emptyLibraryText(narrowed and #self.all > 0, st.query, self.root, n_sec == 0 and st.filter or nil)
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
    if self.pages > 1 then W.pager(bottom, self, st.page, w, pager_h, "", { on_choose = function() self:choosePage() end }) end
    table.insert(bottom, W.navBar(sw, require("librimela/standalone/nav").tabs(), "library",
        function(id) require("librimela/standalone/nav").go(self.plugin, id, self, "library") end))

    self[1] = W.page(sw, sh, m, content, bottom)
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
    local status = Data.statusText(info)
    -- provider items: only the statuses that say something beyond the caption
    if info.ext and info.status ~= "complete" and info.status ~= "abandoned" then status = nil end
    -- «In libreria» (kept there, nothing downloaded) says nothing here
    local saved = info.storage == "saved"
    return W.listRow{
        name = "book:" .. fp, title = info.title, authors = info.authors, kind = info.kind,
        percent = info.percent, caption = info.caption, status_label = status, ext = info.ext,
        source = info.source, offline = not saved and info.offline or nil,
        storage_label = not saved and info.storage_label or nil, new_count = info.new_count,
        width = w, cover = self:coverFn(fp, info),
        callback = function() require("librimela/standalone/nav").openBook(fp, self, "library") end,
        cover_callback = require("librimela/standalone/nav").coverCallback(fp, self, "library"), -- T-1
        hold_callback = function() self:showBookActions(fp, info) end,
        more_callback = function() self:showBookActions(fp, info) end,
    }
end

function Library:tile(it, tw)
    local fp = it.file
    local info = Data.bookInfo(fp)
    return W.coverTile{
        name = "book:" .. fp, title = info.title, kind = info.kind, percent = info.percent,
        caption = Library.tileCaption(info, self.homonyms and self.homonyms[fp]), new_count = info.new_count,
        width = tw, cover = self:coverFn(fp, info),
        callback = function() require("librimela/standalone/nav").openBook(fp, self, "library") end,
        cover_callback = require("librimela/standalone/nav").coverCallback(fp, self, "library"), -- T-1
        hold_callback = function() self:showBookActions(fp, info) end,
        more_callback = function() self:showBookActions(fp, info) end, -- S-04: ⋯ in the grid too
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

--- ⋯ / long press on a book: the sheet shared by every LibriMela screen (S-04,
-- librimela/standalone/book_actions). Favourites redraw only with a collection filter on.
function Library:showBookActions(fp, info)
    require("librimela/standalone/book_actions").show(fp, info, {
        screen = self, from = "library",
        refresh = function(kind)
            if not self._shown then return end
            if (kind == "favorites" or kind == "collections") and not self:state().collection then return end
            self:refresh()
        end,
        -- the Libreria rescans: the deleted file is gone from the list
        after_delete = function() if self._shown then self:load(); self:refresh() end end,
    })
end

-- the status, collection and category sheets moved to book_actions (S-04)
local BA = require("librimela/standalone/book_actions")
Library.collectionChoices = BA.collectionChoices
Library.categoryChoices = BA.categoryChoices
Library.CATEGORY_LABELS = BA.CATEGORY_LABELS

--- Head of the filters in the sheet: «Filtri» and at its right «Azzera (2)», or the words
-- that none is on; 44 high in both cases (S-11), over a black rule.
function Library:filtersHead(w, n_active, on_reset) -- luacheck: ignore 212 (self)
    local LeftContainer = require("ui/widget/container/leftcontainer")
    local OverlapGroup = require("ui/widget/overlapgroup")
    local RightContainer = require("ui/widget/container/rightcontainer")
    local VerticalGroup = require("ui/widget/verticalgroup")
    local h = W.px(44)
    local right
    if n_active > 0 then
        right = UI.Tap:new{ name = "filters:reset", callback = on_reset,
            RightContainer:new{ dimen = Geom:new{ w = W.px(130), h = h },
                W.text("Azzera (" .. n_active .. ")", 15, { bold = true }) } }
    else
        right = W.text("Nessuno attivo", 14, { color = W.C.text2 })
    end
    return VerticalGroup:new{ align = "left",
        OverlapGroup:new{ dimen = Geom:new{ w = w, h = h },
            LeftContainer:new{ dimen = Geom:new{ w = w, h = h },
                W.text("Filtri", nil, { face = W.serifFace(W.T.FONT_SIZE.heading, true), bold = true }) },
            RightContainer:new{ dimen = Geom:new{ w = w, h = h }, right } },
        W.heavyRule(w) }
end

--- "Ordina e filtra" sheet: order, view, reading status, format, collection, offline.
-- Every choice applies at once (the Libreria below is redrawn) and is saved.
-- L-2 (4.16.0): the only button for them (the capsules «Recenti», «Filtri» and
-- «Raccolte» are gone). First how the books are shown, then «Filtri» with «Azzera» always
-- in the same place: a choice never moves the rows under the finger. The collections are
-- one of the filters, with KOReader's screen to manage them under it.
function Library:showFilters()
    local Sheet = require("librimela/sheet")
    local VerticalGroup = require("ui/widget/verticalgroup")
    local VerticalSpan = require("ui/widget/verticalspan")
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
        local _, n_active = Library.summary(st)
        table.insert(vg, VerticalSpan:new{ width = W.px(6) })
        table.insert(vg, self:filtersHead(w, n_active, function()
            self:resetFilters()
            sheet:rebuild()
        end))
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
        -- 4.15.0 (A-4): also the collections of the content providers (Tascabile's)
        local colls = Data.collections({ providers = true })
        local from_providers = false
        for _, c in ipairs(colls) do if c.provider then from_providers = true end end
        if #colls > 0 then
            items = { { text = "Tutte", size = 15, selected = st.collection == nil, name = "coll:none",
                callback = apply(function() st.collection = nil end) } }
            for _, c in ipairs(colls) do
                table.insert(items, { text = c.label, size = 15, selected = st.collection == c.id, name = "coll:" .. c.id,
                    callback = apply(function() st.collection = c.id end) })
            end
            sec(from_providers and "Raccolta" or "Raccolta di KOReader", items, 4)
        end
        table.insert(vg, UI.row{ width = w, label = "Gestisci le raccolte (KOReader)", icon = "collections", chevron = true,
            name = "collections:manage", callback = function()
                sheet:close()
                require("librimela/standalone/nav").nativeCollections()
            end })
        table.insert(vg, VerticalSpan:new{ width = W.px(8) })
        if require("librimela/content/registry").hasProviders() then
            sec("Disponibilità", {
                -- one choice at a time (the row looks like a radio button)
                -- 4.10.6: "Scaricati" = chapters downloaded or imported, the count of
                -- the provider's download manager; "Solo offline" also takes the cache
                { text = "Tutto", size = 15, selected = not st.offline and not st.new_only and not st.device,
                  name = "offline:no", callback = apply(function() st.offline, st.new_only, st.device = nil, nil, nil end) },
                { text = "Solo offline", size = 15, selected = st.offline == true, name = "offline:yes",
                  callback = apply(function() st.offline, st.new_only, st.device = true, nil, nil end) },
                { text = "Capitoli scaricati", size = 15, selected = st.device == true, name = "device:yes",
                  callback = apply(function() st.offline, st.new_only, st.device = nil, nil, true end) },
                -- 4.10.16 (group 4, item 5): one row (the second row had no label)
                { text = "Capitoli nuovi", size = 15, selected = st.new_only == true, name = "new:yes",
                  callback = apply(function() st.offline, st.new_only, st.device = nil, true, nil end) },
            }, 4)
            items = { { text = "Tutte", size = 15, selected = st.source == nil, name = "source:any",
                callback = apply(function() st.source = nil end) },
                { text = "Libri tuoi", size = 15, selected = st.source == "local", name = "source:local",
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

function Library:goPage(p)
    local st = self:state()
    p = math.max(1, math.min(p, self.pages or 1))
    if p == st.page then return end
    st.page = p
    self._same_list = true
    self._page_change = true -- 4.10.29: the only refresh that may flash at Forte
    self:refresh()
end

--- Tap on «Pagina 1 di 14»: the number of the page, or the first and the last one.
function Library:choosePage()
    local InputDialog = require("ui/widget/inputdialog")
    local dialog
    local function go(p)
        UIManager:close(dialog)
        self:goPage(p)
    end
    dialog = InputDialog:new{
        title = "Vai a pagina (1–" .. self.pages .. ")",
        input = "", input_hint = tostring(self:state().page), input_type = "number",
        buttons = {
            { { text = "Prima", callback = function() go(1) end },
              { text = "Ultima", callback = function() go(self.pages) end } },
            { { text = "Annulla", id = "close", callback = function() UIManager:close(dialog) end },
              { text = "Vai", is_enter_default = true, callback = function()
                  local p = Library.pageFrom(dialog:getInputText(), self.pages)
                  if p then go(p) end
              end } },
        },
    }
    UIManager:show(dialog)
    dialog:onShowKeyboard()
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
    UI.refresh(self, "ui", { page_change = self._page_change })
    self._page_change = nil
    self:indexMissing()
end

function Library:onShow()
    UI.refresh(self, "flashui")
    self:indexMissing()
    return true
end

function Library:indexMissing()
    -- 4.10.19 (review LM-ui B5): new covers only: same list, unless the order
    -- depends on the new metadata
    W.indexMissing(self, function()
        self._groups = nil -- authors and series may be known now
        local sort = self:state().sort
        self._same_list = sort ~= "author" and sort ~= "title"
        if not self._same_list then self._authors = {} end
    end)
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
            self:load(Data.SCAN_TTL) -- the provider's items changed, not the folder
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
