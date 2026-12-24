--[[
LibriMela 4.7 - «Indice e annotazioni» (D7, mockup «02 Indice e annotazioni»).

A full screen over the book: ‹ and the book's title, «Indice e annotazioni», the
tabs Indice · Segnalibri · Note · Evidenziazioni, «2 note · Ordina ›», the table
of contents as rows (current chapter in bold) or the annotations as cards
(chapter, «Pag. 12», the highlighted text on its colour, the note, ⋯),
«Esporta annotazioni» (KOReader's exporter) and «Torna alla lettura».

Data and actions are KOReader's own: ReaderToc.toc, ReaderAnnotation.annotations
(read-only here), ReaderBookmark:gotoBookmark / setBookmarkNote / removeItem,
GotoXPointer / GotoPage, Exporter:onExportCurrentNotes. Nothing is written
by LibriMela.

Opened instead of KOReader's lists by a reversible class hook on
ReaderToc:onShowToc and ReaderBookmark:onShowBookmark (every way in: the icons of
the bottom menu, the top menu, gestures, keys), only in the standalone interface
with the switch on (`annotations_screen`). Any error → KOReader's list. The ⋯ of
the screen opens KOReader's own lists. Pure part: annotations_model.lua.
--]]
local Blitbuffer = require("ffi/blitbuffer")
local Device = require("device")
local Event = require("ui/event")
local Geom = require("ui/geometry")
local GestureRange = require("ui/gesturerange")
local InputContainer = require("ui/widget/container/inputcontainer")
local UIManager = require("ui/uimanager")
local WidgetContainer = require("ui/widget/container/widgetcontainer")
local logger = require("logger")
local AM = require("librimela/annotations_model")
local UI = require("librimela/ui")
local W = require("librimela/standalone/widgets")
local Tok = require("librimela/tokens")
local Screen = Device.screen

local AN = InputContainer:extend{
    name = "librimela_annotations",
    covers_fullscreen = true,
    ui = nil,
}

AN.MARGIN = 28
AN.CARD_GAP = 12
-- kept for the session: the order and the last annotation tab; the search of one book.
-- AN.open starts from the first page, or from the chapter being read
AN.state = { tab = "toc", sort = "page", page = 1, annot_tab = "bookmarks", query = nil, query_file = nil }

local function hex(c) return Blitbuffer.colorFromString(c) end

--------------------------------------------------------------------------
-- Colour wash behind the highlighted text (the highlight's own colour, pale);
-- light grey in grey mode and at night (the inverted screen would put white
-- text on a pale colour).
--------------------------------------------------------------------------
local Wash = WidgetContainer:extend{ width = 0, height = 0, color = nil }
function Wash:getSize() return Geom:new{ w = self.width, h = self.height } end
-- KOReader's text boxes paint their own white background: the child is drawn on
-- a white 8-bit buffer, which, inverted, is the alpha mask of a black blit over
-- the colour (as UI.Tint). Without a blitter: the child as it is.
function Wash:paintTo(bb, x, y)
    local w, h = self.width, self.height
    self.dimen = Geom:new{ x = x, y = y, w = w, h = h }
    local c = self.color
    if c and UI.colorOn() and not UI.nightMode() and type(bb.paintRectRGB32) == "function" then
        bb:paintRectRGB32(x, y, w, h, hex(c))
    else
        bb:paintRect(x, y, w, h, hex(Tok.COLOR.fill))
    end
    local child = self[1]
    if not child then return end
    if w <= 0 or h <= 0 or type(bb.colorblitFrom) ~= "function" then return child:paintTo(bb, x, y) end
    local tmp = Blitbuffer.new(w, h, Blitbuffer.TYPE_BB8)
    tmp:fill(Blitbuffer.COLOR_WHITE)
    child:paintTo(tmp, 0, 0)
    tmp:invertRect(0, 0, w, h)
    bb:colorblitFrom(tmp, x, y, 0, 0, w, h, Blitbuffer.COLOR_BLACK)
    tmp:free()
end
AN.Wash = Wash

--------------------------------------------------------------------------
-- Data from the reader
--------------------------------------------------------------------------
function AN:annotations()
    local a = self.ui and self.ui.annotation
    return a and type(a.annotations) == "table" and a.annotations or {}
end

function AN:bookTitle()
    local ui = self.ui
    local props = ui and ui.doc_props
    local t = props and (props.display_title or props.title)
    if not W.hasText(t) and ui and ui.document and ui.document.file then
        local name = tostring(ui.document.file):match("([^/]+)$")
        t = name and (name:gsub("%.[^.]+$", "")) or nil
    end
    return W.hasText(t) and t or "Libro"
end

function AN:currentLocation()
    local ui = self.ui
    if ui.paging then return ui.paging.current_page end
    local ok, xp = pcall(function() return ui.document:getXPointer() end)
    return ok and xp or nil
end

--- Page number of the place being read (as the footer shows it), or nil.
function AN:currentPageNumber()
    local ui = self.ui
    local ok, p = pcall(function()
        if ui.paging then return ui.paging.current_page end
        return ui.document:getCurrentPage()
    end)
    return ok and tonumber(p) or nil
end

function AN:tocData()
    local toc = self.ui and self.ui.toc
    if not toc then return {}, nil end
    pcall(toc.fillToc, toc)
    local cur
    local loc = self:currentLocation()
    if loc then
        local ok, i = pcall(toc.getTocIndexByPage, toc, loc)
        if ok then cur = i end
    end
    return AM.tocRows(toc.toc, cur), cur
end

function AN:pageString(row)
    local bm = self.ui and self.ui.bookmark
    local where = self.ui.rolling and row.xpointer or row.page
    if bm and where and type(bm.getBookmarkPageString) == "function" then
        local ok, s = pcall(bm.getBookmarkPageString, bm, where)
        if ok and s then return tostring(s) end
    end
    return row.page and tostring(row.page) or ""
end

--------------------------------------------------------------------------
-- Screen
--------------------------------------------------------------------------
function AN:init()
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

--- Heights of the parts of a card (real px), from the faces actually used.
function AN:metrics(w)
    local px = W.px
    local m = { pad = px(14), border = Screen:scaleBySize(1), head = px(28), gap = px(8),
        wash_pad = px(10), more = px(36), note_icon = px(22) }
    m.text_face, m.note_face = UI.face(16), UI.face(15)
    m.text_lh = math.floor(1.3 * m.text_face.size + 0.5)
    m.note_lh = math.floor(1.3 * m.note_face.size + 0.5)
    m.text_lines, m.note_lines = 3, 2
    m.inner = w - 2 * (m.pad + m.border)
    return m
end

--- Largest height a card of annotation `a` can take (pagination, pure arithmetic).
function AN.slotHeight(a, m)
    local h = 2 * (m.pad + m.border) + m.head + m.more
    if a.drawer and W.hasText(a.text) then h = h + m.gap + 2 * m.wash_pad + m.text_lines * m.text_lh end
    if W.hasText(a.note) then h = h + m.gap + m.note_lines * m.note_lh end
    return h
end

function AN:build()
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
    local px = W.px

    local st = AN.state
    st.tab = AM.validTab(st.tab) or "toc"
    -- the search belongs to one book
    local file = self.ui and self.ui.document and self.ui.document.file
    if st.query_file ~= file then st.query, st.query_file = nil, file end
    local query = AM.hasQuery(st.query) and st.query or nil
    local sw, sh = self.dimen.w, self.dimen.h
    local m = px(AN.MARGIN)
    local w = sw - 2 * m

    local content = VerticalGroup:new{ align = "left" }
    local used = 0
    local function add(widget, h) table.insert(content, widget); used = used + h end
    add(VerticalSpan:new{ width = px(6) }, px(6))
    add(W.statusBar(w), px(30))

    -- ‹ book title (back to the book), ⋯ (KOReader's lists)
    local bh = px(52)
    local more_w = px(48 + 54) -- 4.10.3: the lens and ⋯
    local back = HorizontalGroup:new{ align = "center",
        UI.icon("chevron-left", 26), HorizontalSpan:new{ width = px(8) },
        W.text(self:bookTitle(), nil, { face = W.serifFace(26, true), bold = true, max_width = w - more_w - px(50) }) }
    add(OverlapGroup:new{ dimen = Geom:new{ w = w, h = bh },
        LeftContainer:new{ dimen = Geom:new{ w = w - more_w, h = bh },
            UI.Tap:new{ name = "annot:back", callback = function() self:onClose() end,
                LeftContainer:new{ dimen = Geom:new{ w = back:getSize().w + px(8), h = bh }, back } } },
        RightContainer:new{ dimen = Geom:new{ w = w, h = bh },
            HorizontalGroup:new{ align = "center",
                UI.round{ icon = "search", size = 44, icon_size = 22, name = "annot:search",
                    callback = function() self:askSearch() end },
                HorizontalSpan:new{ width = px(10) },
                UI.round{ icon = "more", size = 44, icon_size = 22, name = "annot:more",
                    callback = function() self:showMenu() end } } },
    }, bh)
    -- D98: the screen head of LibriMela (serif over the black rule)
    local th = px(W.LARGE_TITLE_H)
    add(W.screenHead("Indice e annotazioni", w), th)

    local seg = {}
    for _, t in ipairs(AM.TABS) do
        table.insert(seg, { text = AM.TAB_LABELS[t], size = 15, selected = st.tab == t,
            name = "annot:tab:" .. t, callback = function() self:setTab(t) end })
    end
    add(UI.segmented{ width = w, height = 46, items = seg }, px(46))

    -- the list of this tab
    local rows, cur, items
    local lower = AN.lower()
    if st.tab == "toc" then
        rows, cur = self:tocData()
        rows = AM.searchToc(rows, query, lower)
    else
        items = AM.searchItems(AM.sort(AM.filter(self:annotations(), st.tab), st.sort), query, lower)
    end
    local n = rows and #rows or #items

    -- «2 note» · «Ordina ›» (annotations) or «Capitolo attuale ›» (contents)
    local ih = px(44)
    local right
    if query then
        right = UI.Tap:new{ name = "annot:clear", callback = function() self:setQuery(nil) end,
            W.text("Mostra tutto ›", 15, { bold = true }) }
    elseif st.tab == "toc" and cur then
        right = UI.Tap:new{ name = "annot:current", callback = function() self:goToCurrent() end,
            W.text("Capitolo attuale ›", 15, { bold = true }) }
    elseif st.tab ~= "toc" and n > 1 then
        right = UI.Tap:new{ name = "annot:sort", callback = function() self:showSort() end,
            W.text("Ordina ›", 15, { bold = true }) }
    end
    add(OverlapGroup:new{ dimen = Geom:new{ w = w, h = ih },
        LeftContainer:new{ dimen = Geom:new{ w = w, h = ih },
            W.text(query and AM.resultsLabel(n, query) or AM.countLabel(n, st.tab), 15,
                { color = W.C.text2, max_width = w - px(150) }) },
        right and RightContainer:new{ dimen = Geom:new{ w = w, h = ih }, right } or nil,
    }, ih)

    -- bottom: pager, «Esporta annotazioni», «Torna alla lettura»
    local back_h, export_h, pager_h = px(64), px(66), px(54)
    local show_export = st.tab ~= "toc" and #self:annotations() > 0
    local fixed_bottom = back_h + (show_export and export_h or 0)
    local avail = sh - used - fixed_bottom - px(8)

    local met = self:metrics(w)
    local heights = {}
    if rows then
        local rh = px(56)
        for i = 1, n do heights[i] = rh end
    else
        for i, e in ipairs(items) do heights[i] = AN.slotHeight(e.item, met) end
    end
    local gap = rows and 0 or px(AN.CARD_GAP)
    local pages = AM.pages(heights, avail, gap)
    if #pages > 1 then pages = AM.pages(heights, avail - pager_h, gap) end
    self.page_list = pages
    self.pages = math.max(1, #pages)
    if self._open_on_current and rows and cur then
        st.page = AM.pageOf(pages, AM.rowOf(rows, cur))
    end
    self._open_on_current = nil
    st.page = math.max(1, math.min(st.page or 1, self.pages))

    if n == 0 and query then
        add(UI.emptyState{ width = w, height = math.max(px(200), avail - px(40)), icon = "search",
            title = "Nessun risultato", text = "Prova con un'altra parola, oppure cerca nel testo del libro.",
            action_label = "Cerca nel libro", on_action = function() self:searchBook(query) end }, px(200))
    elseif n == 0 then
        local empty = {
            toc = { "toc", "Nessun indice", "Questo libro non ha un indice." },
            bookmarks = { "bookmark", "Nessun segnalibro", "Tocca l'angolo in alto a destra della pagina per aggiungere un segnalibro." },
            notes = { "text", "Nessuna nota", "Seleziona del testo e scegli «Nota» per scrivere una nota." },
            highlights = { "text", "Nessuna evidenziazione", "Seleziona del testo e scegli «Evidenzia»." },
        }
        local e = empty[st.tab]
        add(UI.emptyState{ width = w, height = math.max(px(200), avail - px(40)), icon = e[1], title = e[2], text = e[3] }, px(200))
    else
        local r = pages[st.page] or { 1, 0 }
        add(VerticalSpan:new{ width = px(4) }, px(4))
        for i = r[1], r[2] do
            if rows then
                add(self:tocRow(rows[i], w), heights[i])
            else
                if i > r[1] then add(VerticalSpan:new{ width = gap }, gap) end
                add(self:card(items[i], w, met), heights[i])
            end
        end
    end

    local bottom = VerticalGroup:new{ align = "center" }
    if self.pages > 1 then
        local ab = 40
        local function arrow(icon, enabled, cb, name)
            return CenterContainer:new{ dimen = Geom:new{ w = px(ab + 16), h = pager_h },
                enabled and UI.round{ icon = icon, size = ab, icon_size = 20, name = name, callback = cb }
                    or HorizontalSpan:new{ width = px(ab) } }
        end
        table.insert(bottom, HorizontalGroup:new{ align = "center",
            arrow("chevron-left", st.page > 1, function() self:goPage(st.page - 1) end, "annot:prev"),
            CenterContainer:new{ dimen = Geom:new{ w = w - 2 * px(ab + 16), h = pager_h },
                W.pagerText(st.page, self.pages) },
            arrow("chevron-right", st.page < self.pages, function() self:goPage(st.page + 1) end, "annot:next"),
        })
    end
    if show_export then
        table.insert(bottom, CenterContainer:new{ dimen = Geom:new{ w = sw, h = export_h },
            UI.capsuleButton{ text = "Esporta annotazioni", width = w, height = 50, size = 16,
                name = "annot:export", callback = function() self:export() end } })
    end
    local back_row = HorizontalGroup:new{ align = "center",
        UI.icon("page", 24), HorizontalSpan:new{ width = px(12) }, W.text("Torna alla lettura", 17, { bold = true }) }
    table.insert(bottom, LineWidget:new{ background = hex(W.C.rule), dimen = Geom:new{ w = sw, h = px(1) } })
    table.insert(bottom, UI.Tap:new{ name = "annot:read", callback = function() self:onClose() end,
        CenterContainer:new{ dimen = Geom:new{ w = sw, h = back_h - px(1) }, back_row } })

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

--- One chapter of the table of contents: indented by depth, page on the right,
-- the chapter being read in bold.
function AN:tocRow(row, w)
    local HorizontalGroup = require("ui/widget/horizontalgroup")
    local HorizontalSpan = require("ui/widget/horizontalspan")
    local LeftContainer = require("ui/widget/container/leftcontainer")
    local LineWidget = require("ui/widget/linewidget")
    local OverlapGroup = require("ui/widget/overlapgroup")
    local RightContainer = require("ui/widget/container/rightcontainer")
    local VerticalGroup = require("ui/widget/verticalgroup")
    local px = W.px
    local h = px(56)
    local indent = math.min(row.depth - 1, 4) * px(22)
    local page = self:pageString(row)
    local pw = px(70)
    local title
    if row.current then
        -- 4.12.0 (mockup «Indice»): the chapter being read on grey, with the orange
        -- square and «SEI QUI · PAGINA 128» under its title
        local VerticalGroupT = require("ui/widget/verticalgroup")
        local m = px(UI.len("mark"))
        local tw = w - pw - indent - m - px(18)
        local here = "Sei qui"
        local cp = self:currentPageNumber()
        if cp then here = here .. " · pagina " .. cp end
        title = HorizontalGroup:new{ align = "center", HorizontalSpan:new{ width = indent },
            UI.Block:new{ width = m, height = m, color = "accent" }, HorizontalSpan:new{ width = px(10) },
            VerticalGroupT:new{ align = "left",
                W.text(row.title, 17, { bold = true, max_width = tw }),
                W.capsText(here, Tok.FONT_SIZE.label_small, { max_width = tw, color = W.C.text2 }) } }
    else
        title = HorizontalGroup:new{ align = "center", HorizontalSpan:new{ width = indent },
            W.text(row.title, 17, { max_width = w - pw - indent - px(8),
                color = row.depth > 1 and W.C.text2 or nil }) }
    end
    local line = OverlapGroup:new{ dimen = Geom:new{ w = w, h = h - px(1) },
        LeftContainer:new{ dimen = Geom:new{ w = w - pw, h = h - px(1) }, title },
        RightContainer:new{ dimen = Geom:new{ w = w, h = h - px(1) },
            W.text(page, 15, { color = W.C.text2 }) },
    }
    if row.current then
        local FrameContainer = require("ui/widget/container/framecontainer")
        line = FrameContainer:new{ padding = 0, margin = 0, bordersize = 0,
            background = hex(Tok.COLOR.fill), line }
    end
    return UI.Tap:new{ name = "annot:toc:" .. row.index, callback = function() self:gotoChapter(row) end,
        VerticalGroup:new{ align = "left", line,
            LineWidget:new{ background = hex(W.C.rule), dimen = Geom:new{ w = w, h = px(1) } } } }
end

--- KOReader's highlight colours by name, the user's own codes first (custom_colors, recent
-- builds), as ReaderHighlight:getHighlightColorCode. Gray has no colour there either.
function AN.palette()
    local p = {}
    local okB, known = pcall(function() return Blitbuffer.HIGHLIGHT_COLORS end)
    if okB and type(known) == "table" then
        for k, code in pairs(known) do p[k] = code end
    end
    local okR, RH = pcall(require, "apps/reader/modules/readerhighlight")
    local custom = okR and type(RH) == "table" and RH.custom_colors
    if type(custom) == "table" then
        for k, c in pairs(custom) do
            if k ~= "gray" and type(c) == "table" and type(c.code) == "string" then p[k] = c.code end
        end
    end
    return p
end

--- One annotation as a card: chapter and page, the highlighted text on its
-- colour, the note, ⋯.
function AN:card(e, w, m)
    local FrameContainer = require("ui/widget/container/framecontainer")
    local HorizontalGroup = require("ui/widget/horizontalgroup")
    local HorizontalSpan = require("ui/widget/horizontalspan")
    local LeftContainer = require("ui/widget/container/leftcontainer")
    local OverlapGroup = require("ui/widget/overlapgroup")
    local RightContainer = require("ui/widget/container/rightcontainer")
    local TextBoxWidget = require("ui/widget/textboxwidget")
    local VerticalGroup = require("ui/widget/verticalgroup")
    local VerticalSpan = require("ui/widget/verticalspan")
    local px = W.px
    local a = e.item
    local inner = m.inner
    local page = AM.pageLabel(a) or ""
    local pw = px(90)
    local chapter = AM.clip(a.chapter, 120) or (a.drawer and "Evidenziazione" or "Segnalibro")
    local vg = VerticalGroup:new{ align = "left",
        OverlapGroup:new{ dimen = Geom:new{ w = inner, h = m.head },
            LeftContainer:new{ dimen = Geom:new{ w = inner - pw, h = m.head },
                W.text(chapter, 17, { bold = true, max_width = inner - pw - px(8) }) },
            RightContainer:new{ dimen = Geom:new{ w = inner, h = m.head }, W.text(page, 13, { color = W.C.text2 }) },
        },
    }
    local text = a.drawer and AM.clip(a.text, 600) or nil
    if text then
        local color = AM.pale(AM.highlightHex(a.color, AN.palette()), 0.45)
        local tb = TextBoxWidget:new{ text = text, face = m.text_face, width = math.max(px(40), inner - 2 * m.wash_pad),
            height = m.text_lines * m.text_lh, height_adjust = true, height_overflow_show_ellipsis = true }
        local tbh = tb:getSize().h
        table.insert(vg, VerticalSpan:new{ width = m.gap })
        table.insert(vg, Wash:new{ width = inner, height = tbh + 2 * m.wash_pad, color = color,
            FrameContainer:new{ padding = m.wash_pad, margin = 0, bordersize = 0, tb } })
    end
    local note = AM.clip(a.note, 400)
    if note then
        table.insert(vg, VerticalSpan:new{ width = m.gap })
        table.insert(vg, HorizontalGroup:new{ align = "top",
            UI.icon("text", 20), HorizontalSpan:new{ width = px(10) },
            TextBoxWidget:new{ text = note, face = m.note_face, width = math.max(px(40), inner - px(20) - px(10)),
                height = m.note_lines * m.note_lh, height_adjust = true, height_overflow_show_ellipsis = true } })
    end
    table.insert(vg, RightContainer:new{ dimen = Geom:new{ w = inner, h = m.more },
        UI.Tap:new{ name = "annot:item:more:" .. e.index, callback = function() self:showItemMenu(a) end,
            LeftContainer:new{ dimen = Geom:new{ w = px(48), h = m.more }, UI.icon("more", 22) } } })
    local frame = FrameContainer:new{
        width = w, padding = m.pad, margin = 0, bordersize = m.border, radius = px(14),
        color = hex(W.C.card_border), background = Blitbuffer.COLOR_WHITE, vg,
    }
    return UI.Tap:new{ name = "annot:item:" .. e.index,
        callback = function() self:gotoAnnotation(a) end,
        hold_callback = function() self:showItemMenu(a) end,
        frame }
end

--------------------------------------------------------------------------
-- Actions
--------------------------------------------------------------------------
function AN:setTab(t)
    local st = AN.state
    if st.tab == t then return end
    st.tab, st.page = t, 1
    if t ~= "toc" then st.annot_tab = t else self._open_on_current = true end
    self:refresh()
end

function AN:goPage(p)
    local st = AN.state
    p = math.max(1, math.min(p, self.pages or 1))
    if p == st.page then return end
    st.page = p
    self:refresh()
end

function AN:goToCurrent()
    self._open_on_current = true
    self:refresh()
end

function AN:showSort()
    local items = {}
    for _, s in ipairs(AM.SORTS) do
        table.insert(items, { text = AM.SORT_LABELS[s], icon = AN.state.sort == s and "check" or nil,
            callback = function()
                if AN.state.sort ~= s then AN.state.sort, AN.state.page = s, 1; self:refresh() end
            end })
    end
    require("librimela/actions").show{ title = "Ordina", items = items }
end

--- KOReader's UTF-8 lower case, or nil (then string.lower in the model).
function AN.lower()
    local ok, util = pcall(require, "util")
    return ok and util and util.stringLower or nil
end

--- 4.10.3: the lens. KOReader's keyboard; «Cerca» filters this screen, «Nel libro»
-- opens KOReader's full-text search with the same words.
function AN:askSearch()
    local InputDialog = require("ui/widget/inputdialog")
    local st = AN.state
    local dlg
    local function text()
        local t = dlg:getInputText()
        return AM.hasQuery(t) and t or nil
    end
    dlg = InputDialog:new{
        title = st.tab == "toc" and "Cerca nell'indice" or "Cerca in " .. AM.TAB_LABELS[st.tab]:lower(),
        input = st.query or "",
        buttons = { {
            { text = "Annulla", id = "close", callback = function() UIManager:close(dlg) end },
            { text = "Nel libro", callback = function()
                local q = text()
                UIManager:close(dlg)
                self:searchBook(q)
            end },
            { text = "Cerca", is_enter_default = true, callback = function()
                local q = text()
                UIManager:close(dlg)
                self:setQuery(q)
            end },
        } },
    }
    UIManager:show(dlg)
    dlg:onShowKeyboard()
end

function AN:setQuery(q)
    local st = AN.state
    st.query = AM.hasQuery(q) and q or nil
    st.query_file = self.ui and self.ui.document and self.ui.document.file
    st.page = 1
    self:refresh()
end

--- KOReader's full-text search (ReaderSearch), with the words already typed.
function AN:searchBook(q)
    local search = self.ui and self.ui.search
    if not (search and search.onShowFulltextSearchInput) then return end
    self:close()
    local ok, err = pcall(search.onShowFulltextSearchInput, search, q)
    if not ok then logger.warn("LibriMela: full-text search", err) end
end

--- ⋯ next to the title: KOReader's own lists.
function AN:showMenu()
    local ui = self.ui
    local items = {}
    if ui.toc then
        table.insert(items, { text = "Indice di KOReader", icon = "native", callback = function()
            AN.native(self, function() ui.toc:onShowToc() end) end })
    end
    if ui.bookmark then
        table.insert(items, { text = "Segnalibri di KOReader", icon = "native", callback = function()
            AN.native(self, function() ui.bookmark:onShowBookmark() end) end })
    end
    require("librimela/actions").show{ title = "Indice e annotazioni", items = items }
end

--- Close the screen and open one of KOReader's lists (the hook lets it through).
function AN.native(scr, fn)
    if scr then scr:close() end
    AN._native = true
    local ok, err = pcall(fn)
    AN._native = nil
    if not ok then logger.warn("LibriMela: native list", err) end
end

function AN:indexOf(a)
    for i, v in ipairs(self:annotations()) do if v == a then return i end end
    return nil
end

function AN:showItemMenu(a)
    local ui = self.ui
    local kind = AM.kind(a)
    local items = {
        { text = "Vai al punto del libro", icon = "goto", callback = function() self:gotoAnnotation(a) end },
    }
    if ui.bookmark and type(ui.bookmark.setBookmarkNote) == "function" then
        table.insert(items, { text = W.hasText(a.note) and "Modifica la nota" or "Aggiungi una nota", icon = "text",
            callback = function()
                local i = self:indexOf(a)
                if not i then return end
                local ok, err = pcall(ui.bookmark.setBookmarkNote, ui.bookmark, i, nil, nil, function()
                    if self._shown then self:refresh() end
                end)
                if not ok then logger.warn("LibriMela: note", err) end
            end })
    end
    if ui.bookmark and type(ui.bookmark.removeItem) == "function" then
        -- S-03 (14/12/2026): no file is deleted, so no question; a notice says what went
        local done = kind == "bookmark" and "Segnalibro eliminato"
            or (kind == "note" and "Nota ed evidenziazione eliminate" or "Evidenziazione eliminata")
        table.insert(items, { text = "Elimina", icon = "close", callback = function()
            local i = self:indexOf(a)
            if not i then return end
            local ok, err = pcall(ui.bookmark.removeItem, ui.bookmark, a, i)
            if not ok then logger.warn("LibriMela: remove annotation", err); return end
            if self._shown then self:refresh() end
            require("librimela/standalone/book_actions").notify(done)
        end })
    end
    local title = AM.clip(a.drawer and a.text or a.chapter, 60) or AM.TAB_LABELS[AN.state.tab]
    require("librimela/actions").show{ title = title, items = items }
end

function AN:gotoAnnotation(a)
    local ui = self.ui
    self:close()
    if ui.link and type(ui.link.addCurrentLocationToStack) == "function" then
        pcall(ui.link.addCurrentLocationToStack, ui.link)
    end
    if ui.bookmark and type(ui.bookmark.gotoBookmark) == "function" then
        local ok, err = pcall(ui.bookmark.gotoBookmark, ui.bookmark, a.page, a.pos0)
        if not ok then logger.warn("LibriMela: goto annotation", err) end
    end
end

function AN:gotoChapter(row)
    local ui = self.ui
    self:close()
    if ui.link and type(ui.link.addCurrentLocationToStack) == "function" then
        pcall(ui.link.addCurrentLocationToStack, ui.link)
    end
    if row.xpointer then
        ui:handleEvent(Event:new("GotoXPointer", row.xpointer, row.xpointer))
    elseif row.page then
        ui:handleEvent(Event:new("GotoPage", row.page))
    end
end

--- S-10 (14/12/2026): the one export of LibriMela (it was also in Accortezze, with
-- another path): KOReader's exporter, Markdown turned on when no format is chosen.
function AN:export()
    require("librimela/extras").exportHighlights(self.ui)
end

function AN:onSwipe(_, ges)
    local dir = ges and ges.direction
    if dir == "west" then self:goPage(AN.state.page + 1); return true end
    if dir == "east" then self:goPage(AN.state.page - 1); return true end
    return false
end
function AN:onNextPage() self:goPage(AN.state.page + 1); return true end
function AN:onPrevPage() self:goPage(AN.state.page - 1); return true end

--------------------------------------------------------------------------
-- Life cycle
--------------------------------------------------------------------------
function AN:refresh()
    self:free()
    local ok, err = pcall(self.build, self)
    if not ok then
        logger.warn("LibriMela: Indice e annotazioni", err)
        self:close()
        return
    end
    UIManager:setDirty(self, function() return "ui", self.dimen end)
end

function AN:onShow()
    UIManager:setDirty(self, function() return "flashui", self.dimen end)
    return true
end

function AN:close()
    if not self._shown then return end
    self._shown = false
    UIManager:close(self, "flashui")
    if AN._current == self then AN._current = nil end
end

function AN:onClose() self:close(); return true end
function AN:onCloseWidget() self._shown = false; self:free() end
-- the book closes or another one opens: nothing to show any more
function AN:onCloseDocument() self:close() end

--- Open on `tab` ("toc" or an annotation tab; "bookmarks" = the last annotation tab).
function AN.open(ui, tab)
    if not (ui and ui.document) then return nil end
    local st = AN.state
    if tab == "toc" then st.tab, st.page = "toc", 1
    else st.tab, st.page = AM.validTab(st.annot_tab) or "bookmarks", 1 end
    if ui.annotation and type(ui.annotation.updatePageNumbers) == "function" then
        pcall(ui.annotation.updatePageNumbers, ui.annotation)
    end
    if AN._current then AN._current:close() end
    local ok, scr = pcall(AN.new, AN, { ui = ui, _open_on_current = tab == "toc" })
    if not ok then
        logger.warn("LibriMela: Indice e annotazioni failed", scr)
        return nil
    end
    scr._shown = true
    AN._current = scr
    UIManager:show(scr)
    return scr
end

--------------------------------------------------------------------------
-- Hook (class level, once; reversible)
--------------------------------------------------------------------------
AN._hooks = nil

function AN.enabled()
    local okS, Settings = pcall(require, "librimela/settings")
    if not okS or Settings.read("annotations_screen") == false then return false end
    local okT, TMR = pcall(require, "librimela/touch_menu")
    return okT and TMR.enabled() or false
end

-- 4.10.15 (LM-core A2): KOReader's own list, once open, reopens itself from inside:
-- a filter and «All (reset filters)» (readerbookmark.lua:931-946 in v2026.07.2),
-- «Show full ToC» and the ToC search (ReaderToc:searchToc, readertoc.lua:1048-1100)
-- close the list and call onShowBookmark()/onShowToc() again in the same callback. Those calls must reach
-- KOReader's list, not LibriMela's screen (which left the filter in memory). So the
-- native list stays "sticky" until it closes and is not reopened before the next tick.
AN._sticky = {}
AN._gen = 0

--- A filter or search set on KOReader's bookmarks: the request is for its filtered list
-- (the search from the main menu, readerbookmark.lua:1544-1562). The list's
-- close_callback clears these (:1075-1082), so they are never left over.
-- Not for the ToC: KOReader keeps search_string after the list closes (review of
-- 4.10.15, M1); its search runs from inside the list, which the sticky rule covers.
function AN.filtered(mod, tab)
    if type(mod) ~= "table" or tab ~= "bookmarks" then return false end
    return (mod.match_table or mod.show_edited_only or mod.show_drawer_only or mod.show_color_only) and true or false
end

--- Watch the close of the native list just shown (once per menu).
function AN.watchNative(mod, tab)
    local menu = tab == "bookmarks" and type(mod.bookmark_menu) == "table" and mod.bookmark_menu[1] or mod.toc_menu
    if type(menu) ~= "table" or menu._lm_watched then return end
    menu._lm_watched = true
    local orig_close = menu.close_callback
    menu.close_callback = function(...)
        local gen = AN._gen
        UIManager:nextTick(function()
            -- not reopened from inside since: the list is really closed
            if AN._gen == gen then AN._sticky[tab] = nil end
        end)
        if orig_close then return orig_close(...) end
    end
end

--- The wrapper of one of KOReader's list methods: LibriMela's screen when on,
-- KOReader's list otherwise or when the screen cannot be built.
function AN.wrap(orig, tab)
    return function(self, ...)
        if not AN.enabled() then return orig(self, ...) end
        if not (AN._native or AN._sticky[tab] or AN.filtered(self, tab)) then
            local ok, scr = pcall(AN.open, self.ui, tab)
            if ok and scr then return true end
            if not ok then logger.warn("LibriMela: Indice e annotazioni, KOReader's list kept:", scr) end
            return orig(self, ...)
        end
        -- KOReader's list (from ⋯, a filter, a reopen from inside): it stays KOReader's
        -- until really closed
        AN._sticky[tab] = true
        AN._gen = AN._gen + 1
        local r = orig(self, ...)
        pcall(AN.watchNative, self, tab)
        return r
    end
end

function AN.install(classes)
    if AN._hooks then return true end
    if classes == nil then
        classes = {}
        for k, path in pairs({ Toc = "apps/reader/modules/readertoc", Bookmark = "apps/reader/modules/readerbookmark" }) do
            local ok, C = pcall(require, path)
            if ok and type(C) == "table" then classes[k] = C end
        end
    end
    AN._hooks = {}
    for _, h in ipairs({ { classes.Toc, "onShowToc", "toc" }, { classes.Bookmark, "onShowBookmark", "bookmarks" } }) do
        local tab = h[3]
        require("librimela/hooks").hook(AN._hooks, h[1], h[2], function(orig) return AN.wrap(orig, tab) end)
    end
    -- 4.10.21 (review LM-core B1): nothing hooked -> not installed, a later try runs again
    if #AN._hooks == 0 then
        AN._hooks = nil
        return false
    end
    return true
end

function AN.uninstall()
    if not AN._hooks then return end
    require("librimela/hooks").unhook(AN._hooks)
    AN._hooks = nil
end

function AN.installed() return AN._hooks ~= nil end

return AN
