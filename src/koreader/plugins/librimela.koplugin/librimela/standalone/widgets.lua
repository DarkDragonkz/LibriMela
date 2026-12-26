--[[
LibriMela 4 - components of the standalone Home (Apple Books look, E-Ink rules:
neutral greys, thin borders, no shadows/blur/animation). Built only from
KOReader's native widgets and librimela/ui (Tap, face, icon).

The "Continua a leggere" card comes from the 3.x Home (removed in 4.10.23),
made independent of any host plugin: it takes plain
values (title, authors, percent, cover widget, callbacks).
--]]
local Blitbuffer = require("ffi/blitbuffer")
local CenterContainer = require("ui/widget/container/centercontainer")
local Device = require("device")
local Font = require("ui/font")
local FrameContainer = require("ui/widget/container/framecontainer")
local Geom = require("ui/geometry")
local HorizontalGroup = require("ui/widget/horizontalgroup")
local HorizontalSpan = require("ui/widget/horizontalspan")
local LeftContainer = require("ui/widget/container/leftcontainer")
local LineWidget = require("ui/widget/linewidget")
local OverlapGroup = require("ui/widget/overlapgroup")
local RightContainer = require("ui/widget/container/rightcontainer")
local TextWidget = require("ui/widget/textwidget")
local VerticalGroup = require("ui/widget/verticalgroup")
local VerticalSpan = require("ui/widget/verticalspan")
local Widget = require("ui/widget/widget")
local UI = require("librimela/ui")
local Screen = Device.screen

local W = {}

local function hex(c) return Blitbuffer.colorFromString(c) end
W.hex = hex
-- D98: from librimela/tokens
local T = require("librimela/tokens")
W.T = T
W.C = {
    ink = T.COLOR.ink, text2 = T.COLOR.text2, text3 = T.COLOR.text3,
    card = T.COLOR.fill, card_border = T.COLOR.border, rule = T.COLOR.rule,
    placeholder = T.COLOR.placeholder, placeholder_border = T.COLOR.rule, bar = T.COLOR.ink,
    track = T.COLOR.track, surface = T.COLOR.surface,
}

local function px(v) return Screen:scaleBySize(v) end
W.px = px

--- Editorial serif (bundled Source Serif 4 / Literata), UI font as fallback.
function W.serifFace(size, bold)
    local ok, Typo = pcall(require, "librimela/typography")
    local file = ok and Typo and (Typo.fontFile("Source Serif 4", bold and "bold") or Typo.fontFile("Literata", bold and "bold"))
    return Font:getFace(file or "cfont", size)
end

local function text(t, size, opts)
    opts = opts or {}
    return TextWidget:new{
        text = t, face = opts.face or UI.face(size), bold = opts.bold, padding = 0,
        max_width = opts.max_width, fgcolor = opts.color and hex(opts.color) or nil,
    }
end
W.text = text

--- A whole screen of the interface: the content from the top between the side margins
-- `m`, the `bottom` block (pager, tab bar) against the lower edge.
function W.page(sw, sh, m, content, bottom)
    local BottomContainer = require("ui/widget/container/bottomcontainer")
    local TopContainer = require("ui/widget/container/topcontainer")
    return FrameContainer:new{
        padding = 0, margin = 0, bordersize = 0, background = Blitbuffer.COLOR_WHITE,
        OverlapGroup:new{
            dimen = Geom:new{ w = sw, h = sh },
            FrameContainer:new{ padding = 0, padding_left = m, padding_right = m, margin = 0, bordersize = 0,
                TopContainer:new{ dimen = Geom:new{ w = sw - 2 * m, h = sh }, content } },
            BottomContainer:new{ dimen = Geom:new{ w = sw, h = sh }, bottom },
        },
    }
end

--- Size, swipe and keys of a screen with pages (onSwipe, onClose, onNextPage, onPrevPage).
function W.pagedScreen(screen)
    local GestureRange = require("ui/gesturerange")
    screen.dimen = Geom:new{ x = 0, y = 0, w = Screen:getWidth(), h = Screen:getHeight() }
    screen.ges_events = {
        Swipe = { GestureRange:new{ ges = "swipe", range = function() return screen.dimen end } },
    }
    if Device:hasKeys() then
        screen.key_events = {
            Close = { { Device.input.group.Back } },
            NextPage = { { Device.input.group.PgFwd } },
            PrevPage = { { Device.input.group.PgBack } },
        }
    end
end

--- Adds the pager of `screen` (screen.pages, screen:goPage) to the `bottom` group: a thin
-- rule, a round arrow at each edge, «2 / 5» between them. `prefix` of the tap names.
-- opts.arrow = side of the arrows (44: S-11, at least 44), opts.no_rule, opts.on_choose =
-- tap on «Pagina 2 di 5».
function W.pager(bottom, screen, page, w, h, prefix, opts)
    local ab = opts and opts.arrow or 44
    local function arrow(icon, enabled, to, name)
        return CenterContainer:new{ dimen = Geom:new{ w = px(ab + 16), h = h },
            enabled and UI.round{ icon = icon, size = ab, icon_size = 20,
                    name = prefix .. name, callback = function() screen:goPage(to) end }
                or HorizontalSpan:new{ width = px(ab) } }
    end
    if not (opts and opts.no_rule) then
        table.insert(bottom, LineWidget:new{ background = hex(W.C.rule), dimen = Geom:new{ w = w, h = px(1) } })
    end
    local words = CenterContainer:new{ dimen = Geom:new{ w = w - 2 * px(ab + 16), h = h },
        W.pagerText(page, screen.pages, opts and opts.on_choose ~= nil) }
    if opts and opts.on_choose then
        words = UI.Tap:new{ name = prefix .. "page:choose", callback = opts.on_choose, words }
    end
    table.insert(bottom, HorizontalGroup:new{ align = "center",
        arrow("chevron-left", page > 1, page - 1, "prev"),
        words,
        arrow("chevron-right", page < screen.pages, page + 1, "next"),
    })
end

--- The link at the right end of a section line: { label, name, callback }.
local function rightLink(right, w, h)
    local link = W.capsText(right.label, T.FONT_SIZE.label)
    return RightContainer:new{ dimen = Geom:new{ w = w, h = h },
        UI.Tap:new{ name = right.name, callback = right.callback,
            RightContainer:new{ dimen = Geom:new{ w = link:getSize().w + px(16), h = h }, link } } }
end


--------------------------------------------------------------------------
-- Covers
--------------------------------------------------------------------------

--- Plain cover with the title (books without a cached cover).
--- Pure: the width of the title inside a w-wide placeholder, nil when it is too narrow
-- for any text. 4.11.3: the 26-unit thumbnail of a «Continua a leggere» row left 8 units,
-- less than «…»: KOReader's TextBoxWidget then crashed (makeLine, width <= 0) and the
-- Home did not open.
W.PLACEHOLDER_TEXT_MIN = 30
function W.placeholderTextWidth(w)
    local inner_w = w - 2 * px(1) - 2 * px(8)
    if inner_w < px(W.PLACEHOLDER_TEXT_MIN) then return nil end
    return inner_w
end

function W.placeholder(title, authors, w, h)
    local TextBoxWidget = require("ui/widget/textboxwidget")
    local b = px(1)
    local inner_w = W.placeholderTextWidth(w)
    local vg = VerticalGroup:new{ align = "center" }
    -- a thumbnail too narrow for text: the plain grey frame
    if inner_w then table.insert(vg, TextBoxWidget:new{ text = title or "", face = W.serifFace(math.max(10, math.floor(h / px(14))), true),
            width = inner_w, alignment = "center", height = math.floor(h * 0.6), height_adjust = true,
            bgcolor = hex(W.C.placeholder),
            height_overflow_show_ellipsis = true }) end
    if inner_w and authors and authors ~= "" and h > px(120) then
        table.insert(vg, VerticalSpan:new{ width = px(6) })
        table.insert(vg, TextWidget:new{ text = authors, face = UI.face(10), max_width = inner_w,
            fgcolor = hex(W.C.text2), padding = 0 })
    end
    -- 4.15.0 (G-8): `is_placeholder`: the title is already written on it (coverTile)
    return FrameContainer:new{ padding = 0, margin = 0, bordersize = b, is_placeholder = inner_w ~= nil,
        color = hex(W.C.placeholder_border), background = hex(W.C.placeholder),
        CenterContainer:new{ dimen = Geom:new{ w = w - 2 * b, h = h - 2 * b }, vg } }
end

--- Cover widget from a blitbuffer (freed with the widget), else placeholder.
--- Pure: the size of a bw x bh image fitted in maxw x maxh, aspect ratio kept.
function W.fitSize(bw, bh, maxw, maxh)
    local s = math.min(maxw / bw, maxh / bh)
    return math.max(1, math.floor(bw * s + 0.5)), math.max(1, math.floor(bh * s + 0.5))
end

function W.cover(bb, title, authors, w, h)
    if bb then
        local ImageWidget = require("ui/widget/imagewidget")
        local bw, bh = bb:getWidth(), bb:getHeight()
        local maxw, maxh = w - 2 * px(1), h - 2 * px(1)
        local img
        if bw > maxw or bh > maxh then
            -- not scaled by the caller (e.g. scaling failed): fit it here, never past the box.
            -- 4.10.16 (group 4, item 11): the widget is as big as the fitted image, so the
            -- border hugs it (a landscape PDF page looked squashed in a portrait frame)
            local fw, fh = W.fitSize(bw, bh, maxw, maxh)
            img = ImageWidget:new{ image = bb, image_disposable = true, width = fw, height = fh, scale_factor = 0 }
        else
            img = ImageWidget:new{ image = bb, image_disposable = true, width = bw, height = bh }
        end
        -- thin border like the 3.x cards, bottom-aligned in the w x h box
        local framed = FrameContainer:new{ padding = 0, margin = 0, bordersize = px(1), color = hex(W.C.card_border), img }
        local BottomContainer = require("ui/widget/container/bottomcontainer")
        return BottomContainer:new{ dimen = Geom:new{ w = w, h = h }, framed }
    end
    return W.placeholder(title, authors, w, h)
end

--- True for a non-blank string (authors line shown only then).
function W.hasText(s)
    return type(s) == "string" and s:find("%S") ~= nil
end

--------------------------------------------------------------------------
-- 4.10.2: shorter texts that stay readable (Home)
--------------------------------------------------------------------------
--- Pure: KOReader keeps several authors one per line; the Home shows the first
-- one and «e altri». Blank lines are skipped.
function W.authorsText(authors)
    if type(authors) ~= "string" then return authors end
    local list = {}
    for a in authors:gmatch("[^\n]+") do
        a = a:match("^%s*(.-)%s*$")
        if a ~= "" then list[#list + 1] = a end
    end
    if #list == 0 then return "" end
    return #list == 1 and list[1] or (list[1] .. " e altri")
end

--- Pure: a «a · b · c» line without the last parts that do not fit (whole
-- parts, no «…»: «1 nuovo · Cap. 180»). The first part always stays.
function W.fitParts(text, fits, sep) -- luacheck: ignore 431
    sep = sep or " · "
    if type(text) ~= "string" or fits(text) then return text end
    local parts, i = {}, 1
    while true do
        local a, b = text:find(sep, i, true)
        if not a then parts[#parts + 1] = text:sub(i); break end
        parts[#parts + 1] = text:sub(i, a - 1)
        i = b + 1
    end
    for n = #parts - 1, 1, -1 do
        local t = table.concat(parts, sep, 1, n)
        if fits(t) then return t end
    end
    return parts[1]
end

--- Pure: «1 nuovo» / «3 nuovi» for a provider's new chapters; nil when there are none.
function W.newText(n)
    n = tonumber(n) or 0
    if n <= 0 then return nil end
    return n == 1 and "1 nuovo" or (n .. " nuovi")
end

--- Pure: `line` with the new chapters as its last part, so that a short line drops
-- them before the chapter's percent (S-12, review 4.10.37 + 0.43.2). Content API
-- MINOR 4: the provider leaves them out of its caption (items{ new_badge = true }).
function W.withNew(line, n)
    local nt = W.newText(n)
    if not nt then return line end
    if not W.hasText(line) then return nt end
    return line .. " · " .. nt
end

--- fits(text) for one line of `face` (bold or not) within max_w pixels.
function W.fitsLine(face, bold, max_w)
    return function(t)
        local tw = TextWidget:new{ text = t, face = face, bold = bold, padding = 0 }
        local w = tw:getSize().w
        tw:free()
        return w <= max_w
    end
end

--- X-6 (4.17.0): the words of a page bar; the finger turns the page too, and it says so.
-- `button`: the page can be tapped too, in black and bold as the other words to tap.
function W.pagerText(page, pages, button)
    local where, finger = "Pagina " .. page .. " di " .. pages, " · scorri col dito"
    if not button then return W.text(where .. finger, 15, { color = W.C.text2 }) end
    return HorizontalGroup:new{ align = "center",
        W.text(where, 15, { bold = true }), W.text(finger, 15, { color = W.C.text2 }) }
end

--- T-1 (4.17.0, UX interview 18/12/2026): the cover opens the series, the rest the
-- chapter. `cover` with a touch area of its own when o.cover_callback is given (a
-- provider's series; a book has one action only), `w` x `h` px, else the cover as it is.
local function coverTap(o, cover, w, h)
    if not o.cover_callback then return cover end
    return UI.Tap:new{ name = o.name and (o.name .. ":cover") or nil, callback = o.cover_callback,
        hold_callback = o.hold_callback, w and LeftContainer:new{ dimen = Geom:new{ w = w, h = h }, cover } or cover }
end

--- X-4 (4.17.0): the small ⋯ of an element that has a long press: the same actions,
-- touch area `w` x `h` px (at least 44 units where the row allows it).
local function moreTap(o, w, h, size)
    return UI.Tap:new{ name = o.name and (o.name .. ":more") or nil, callback = o.more_callback,
        CenterContainer:new{ dimen = Geom:new{ w = w, h = h }, UI.icon("more", size or 20) } }
end

--- New chapters on the top-right corner of a cover, as on Esplora's (Tascabile
-- Grid.cell, C.round_badge): black disc, white number. The cover as it is without them.
local function withNewBadge(cover, n, w, h)
    local label = UI.badgeText(n)
    if not label then return cover end
    local num = TextWidget:new{ text = label, face = UI.face(14), bold = true, fgcolor = hex(W.C.surface), padding = 0 }
    local bh = math.max(px(26), num:getSize().h + px(4))
    local bw = math.max(bh, num:getSize().w + px(10))
    local badge = FrameContainer:new{ padding = 0, margin = 0, bordersize = 0, radius = math.floor(bh / 2),
        width = bw, height = bh, background = hex(W.C.ink),
        CenterContainer:new{ dimen = Geom:new{ w = bw, h = bh }, num } }
    badge.overlap_offset = { w - bw - px(10), px(6) }
    return OverlapGroup:new{ dimen = Geom:new{ w = w, h = h }, cover, badge }
end

--------------------------------------------------------------------------
-- Cover tile (grid of recent books): cover, title, "Libro · 40%"
--------------------------------------------------------------------------
function W.coverTile(o)
    local cover_h = math.floor(o.width * 3 / 2)
    local pct = o.percent and math.floor(o.percent * 100 + 0.5) or nil
    -- S-04 (14/12/2026): ⋯ right of the title and caption (the book's actions), as in the
    -- rows of the list; its touch area is 44 units high (S-11)
    local more_w = o.more_callback and px(44) or 0
    local text_w = math.max(px(W.MIN_TEXT_W), o.width - more_w)
    local cover_w = o.cover(o.width, cover_h)
    -- X-4: on the Home's shelf ⋯ is level with the title, which stops before it
    local first_w = (o.compact and o.more_callback) and math.max(px(W.MIN_TEXT_W), o.width - px(28)) or o.width
    -- 4.15.0 (G-8): on the Home's shelf a cover without a picture already shows the title:
    -- under it only the author (o.authors), or an empty line of the same height
    local first
    if o.compact and type(cover_w) == "table" and cover_w.is_placeholder then
        first = TextWidget:new{ text = W.hasText(o.authors) and o.authors or " ", face = UI.face(13),
            fgcolor = hex(W.C.text2), max_width = first_w, padding = 0 }
    else
        first = TextWidget:new{ text = o.title, face = UI.face(13), bold = true, max_width = first_w, padding = 0 }
    end
    local texts = VerticalGroup:new{
        align = "left",
        -- 16/12/2026: the title takes the whole width, ⋯ sits on the caption's line
        first,
    }
    -- D98: the Home's shelf shows the title only (o.compact), as the mockup
    if not o.compact then
        -- up to ⋯ (drawn at the edge, 20 wide), over the left part of its touch area
        local cap_w = math.max(px(W.MIN_TEXT_W), o.width - (o.more_callback and px(24) or 0))
        table.insert(texts, TextWidget:new{ text = W.fitParts(o.caption or (o.kind .. (pct and (" · " .. pct .. "%") or "")),
                W.fitsLine(UI.face(12), false, cap_w)), face = UI.face(12),
            fgcolor = hex(W.C.text2), max_width = cap_w, padding = 0 })
        cover_w = withNewBadge(cover_w, o.new_count, o.width, cover_h)
    end
    local cover = UI.Tap:new{ name = o.name, callback = o.cover_callback or o.callback, hold_callback = o.hold_callback,
        cover_w }
    local under
    if o.more_callback and o.compact then
        -- the shelf's line is 20 units high: the touch area of ⋯ (44 x 44) goes up over the
        -- corner of the cover; first in the group, so it gets the tap before the cover
        local th = px(20)
        local tile = VerticalGroup:new{ align = "left", cover, VerticalSpan:new{ width = px(6) },
            UI.Tap:new{ name = o.name and (o.name .. ":text") or nil, callback = o.callback, hold_callback = o.hold_callback,
                LeftContainer:new{ dimen = Geom:new{ w = o.width, h = th }, texts } } }
        local h = tile:getSize().h
        local a = px(44)
        local icon = UI.icon("more", 20)
        local more = UI.Tap:new{ name = o.name and (o.name .. ":more") or nil, callback = o.more_callback,
            overlap_offset = { o.width - a, h - a },
            VerticalGroup:new{ align = "right", VerticalSpan:new{ width = a - th },
                RightContainer:new{ dimen = Geom:new{ w = a, h = th }, icon } } }
        return OverlapGroup:new{ dimen = Geom:new{ w = o.width, h = h }, more, tile }
    elseif o.more_callback then
        local th = math.max(px(44), texts:getSize().h)
        -- the text's touch area stops before ⋯ (the title may run on over it: painted,
        -- not touched); ⋯ is level with the second line
        local top = math.floor((th - texts:getSize().h) / 2)
        local title_h = texts[1]:getSize().h
        local cap_h = texts:getSize().h - title_h
        local icon = UI.icon("more", 20)
        local ih = icon:getSize().h
        local icon_top = math.max(0, math.min(th - ih, top + title_h + math.floor((cap_h - ih) / 2)))
        under = HorizontalGroup:new{ align = "top",
            UI.Tap:new{ name = o.name and (o.name .. ":text") or nil, callback = o.callback, hold_callback = o.hold_callback,
                LeftContainer:new{ dimen = Geom:new{ w = text_w, h = th }, texts } },
            UI.Tap:new{ name = o.name and (o.name .. ":more") or nil, callback = o.more_callback,
                VerticalGroup:new{ align = "center", VerticalSpan:new{ width = icon_top },
                    RightContainer:new{ dimen = Geom:new{ w = more_w, h = ih }, icon },
                    VerticalSpan:new{ width = math.max(0, th - icon_top - ih) } } } }
    else
        under = UI.Tap:new{ name = o.name and (o.name .. ":text") or nil, callback = o.callback, hold_callback = o.hold_callback, texts }
    end
    return VerticalGroup:new{ align = "left", cover, VerticalSpan:new{ width = px(6) }, under }
end

--------------------------------------------------------------------------
-- List row (Libreria, vista Elenco), D4.10: bigger cover; title, author, one line
-- of facts (kind · status, or source · caption · offline for provider items) and,
-- when KOReader knows it, the progress bar with the percentage at its right.
--------------------------------------------------------------------------
W.LIST_COVER_W, W.LIST_ROW_H = 44, 70 -- D7 (mockup): 6 rows on a 1272x1696 page

--- Facts line of a list row (pure): { "Libro", "In lettura" } or
-- { "MangaWorld", caption, "Solo online" }. o = listRow options.
function W.listMeta(o)
    local parts = {}
    if o.ext then
        if W.hasText(o.source) then table.insert(parts, o.source) end
        if W.hasText(o.caption) then table.insert(parts, o.caption) end
        if W.newText(o.new_count) then table.insert(parts, W.newText(o.new_count)) end
        if W.hasText(o.status_label) then table.insert(parts, o.status_label) end
        if W.hasText(o.storage_label) then table.insert(parts, o.storage_label)
        elseif o.offline == true then table.insert(parts, "Scaricato")
        elseif o.offline == false then table.insert(parts, "Solo online") end
    else
        if W.hasText(o.kind) then table.insert(parts, o.kind) end
        if W.hasText(o.status_label) then table.insert(parts, o.status_label) end
    end
    return table.concat(parts, " · ")
end

--- Second line of a list row (pure): the author, and for provider items the
-- source after it ("Eiichiro Oda · MangaWorld", mockup); nil when there is nothing.
function W.listByline(o)
    local parts = {}
    if W.hasText(o.authors) then table.insert(parts, o.authors) end
    if o.ext and W.hasText(o.source) then table.insert(parts, o.source) end
    return #parts > 0 and table.concat(parts, " · ") or nil
end

-- o = { name, title, authors, kind, percent, caption, status_label, ext, source,
--       offline, storage_label, new_count, cover = function(cw, ch), width, callback,
--       hold_callback, more_callback }
-- D7 (mockup «Libreria unificata»): cover, title, author · source, then the facts
-- on the left and the accent bar with the percentage on the right of the last line.
function W.listRow(o)
    local row_h = px(W.LIST_ROW_H)
    local cover_w = px(W.LIST_COVER_W)
    local cover_h = math.min(math.floor(cover_w * 3 / 2), row_h - px(8))
    local more_w = o.more_callback and px(52) or 0
    local gap = px(16)
    local text_w = math.max(px(W.MIN_TEXT_W), o.width - cover_w - gap - more_w - px(6))
    local pct = o.percent and math.floor(o.percent * 100 + 0.5) or nil -- provider items: only the provider's own progress (Content API 1.1)
    local info = VerticalGroup:new{ align = "left",
        TextWidget:new{ text = o.title, face = UI.face(16), bold = true, max_width = text_w, padding = 0 } }
    local function add(widget, space)
        table.insert(info, VerticalSpan:new{ width = px(space or 2) })
        table.insert(info, widget)
    end
    local by = W.listByline(o)
    if by then
        add(TextWidget:new{ text = by, face = UI.face(13), max_width = text_w, fgcolor = hex(T.COLOR.text2), padding = 0 })
    end
    local meta_o = {}
    for k, v in pairs(o) do meta_o[k] = v end
    meta_o.source = nil -- already on the second line
    local meta = W.listMeta(meta_o)
    local bar_w = pct and math.floor(text_w * 0.46) or 0
    local meta_w = math.max(px(W.MIN_TEXT_W), text_w - (pct and (bar_w + px(12)) or 0))
    local last = HorizontalGroup:new{ align = "center" }
    if meta ~= "" then
        -- new chapters from the provider: the line in black and bold
        local fresh = (tonumber(o.new_count) or 0) > 0
        local mw = TextWidget:new{ text = meta, face = UI.face(12), bold = fresh, max_width = meta_w,
            fgcolor = hex(fresh and W.C.ink or W.C.text2), padding = 0 }
        table.insert(last, mw)
        if pct then table.insert(last, HorizontalSpan:new{ width = math.max(px(12), text_w - bar_w - mw:getSize().w) }) end
    elseif pct then
        table.insert(last, HorizontalSpan:new{ width = math.max(0, text_w - bar_w) })
    end
    if pct then table.insert(last, UI.trackWithPercent(bar_w, pct / 100, { percent_w = 44 })) end
    if #last > 0 then add(last, 4) end
    local main = UI.Tap:new{ name = o.name, callback = o.callback, hold_callback = o.hold_callback,
        LeftContainer:new{ dimen = Geom:new{ w = o.width - more_w, h = row_h - px(1) },
            HorizontalGroup:new{ align = "center",
                coverTap(o, o.cover(cover_w, cover_h), cover_w + gap, row_h - px(1)),
                HorizontalSpan:new{ width = o.cover_callback and 0 or gap }, info } } }
    local line = HorizontalGroup:new{ main }
    if o.more_callback then
        -- ⋯ at the end of the row (Apple Books): the book's actions
        table.insert(line, UI.Tap:new{ name = o.name and (o.name .. ":more") or nil, callback = o.more_callback,
            CenterContainer:new{ dimen = Geom:new{ w = more_w, h = row_h - px(1) }, UI.icon("more", 24) } })
    end
    return VerticalGroup:new{
        align = "left",
        line,
        LineWidget:new{ background = hex(W.C.rule), dimen = Geom:new{ w = o.width, h = px(1) } },
    }
end

--- Title of a group in the Libreria (author or series) with the number of titles.
W.GROUP_H = 50
function W.groupHeader(label, count, w)
    local h = px(W.GROUP_H)
    local n = count == 1 and "1 titolo" or (count .. " titoli")
    -- D98: serif name, the count in grey capitals, a thin rule under them
    local rh = px(T.LENGTH.rule)
    return VerticalGroup:new{ align = "left",
        OverlapGroup:new{ dimen = Geom:new{ w = w, h = h - rh },
            LeftContainer:new{ dimen = Geom:new{ w = w, h = h - rh },
                TextWidget:new{ text = label, face = W.serifFace(T.FONT_SIZE.heading, true), bold = true, padding = 0,
                    max_width = math.max(px(W.MIN_TEXT_W), w - px(130)) } },
            RightContainer:new{ dimen = Geom:new{ w = w, h = h - rh },
                W.capsText(n, T.FONT_SIZE.label_small, { color = W.C.text2 }) } },
        W.rule(w, rh) }
end

-- S-04: the text under the cover is 44 units high when it has ⋯ (before 40, for the text only)
-- D98: compact = title only (the Home's shelf), 20 units under the cover
function W.tileHeight(width, compact)
    return math.floor(width * 3 / 2) + px(6) + px(compact and 20 or 44)
end

--------------------------------------------------------------------------
-- D98 «Mela × giornale» (15/12/2026): the pieces every screen shares
--------------------------------------------------------------------------
--- Pure-ish: the text in capitals, accented letters too (KOReader's utf8proc;
-- string.upper when it is missing).
function W.caps(s)
    if type(s) ~= "string" then return s end
    local ok, U = pcall(require, "ffi/utf8proc")
    if ok and type(U) == "table" and type(U.uppercase_dumb) == "function" then
        local ok2, out = pcall(U.uppercase_dumb, s)
        if ok2 and type(out) == "string" then return out end
    end
    return s:upper()
end

--- Small capital label («CONTINUA A LEGGERE», «OGGI»): bold, size T.FONT_SIZE.label.
function W.capsText(s, size, opts)
    opts = opts or {}
    return TextWidget:new{ text = W.caps(s), face = UI.face(size or T.FONT_SIZE.label), bold = true, padding = 0,
        max_width = opts.max_width, fgcolor = hex(opts.color or W.C.ink) }
end

--- The black line under a large title (3 units).
function W.heavyRule(w)
    return UI.Block:new{ width = w, height = px(T.LENGTH.rule_heavy), color = "ink" }
end

--- Thin grey separator.
function W.rule(w, h)
    return LineWidget:new{ background = hex(W.C.rule), dimen = Geom:new{ w = w, h = h or px(T.LENGTH.rule) } }
end

--- Section label: orange square + capital label; `right` (optional) = { label, callback, name }
-- drawn at the right as a capital link («TUTTI ›»). Height W.SECTION_LABEL_H.
W.SECTION_LABEL_H = 30
function W.sectionLabel(label, w, right)
    local h = px(W.SECTION_LABEL_H)
    local m = px(UI.len("mark"))
    local left = HorizontalGroup:new{ align = "center",
        UI.Block:new{ width = m, height = m, color = "accent" },
        HorizontalSpan:new{ width = px(8) },
        W.capsText(label, T.FONT_SIZE.label, { max_width = math.max(px(W.MIN_TEXT_W), w - px(120)) }) }
    local group = OverlapGroup:new{ dimen = Geom:new{ w = w, h = h },
        LeftContainer:new{ dimen = Geom:new{ w = w, h = h }, left } }
    if right then table.insert(group, rightLink(right, w, h)) end
    return group
end

--- Big number with a capital label under it («12/30 min» over «OGGI»).
function W.statNumber(value, label, opts)
    opts = opts or {}
    return VerticalGroup:new{ align = opts.align or "left",
        TextWidget:new{ text = tostring(value), face = UI.face(opts.size or T.FONT_SIZE.stat), bold = true, padding = 0 },
        VerticalSpan:new{ width = px(4) },
        W.capsText(label, T.FONT_SIZE.label_small, { color = W.C.text2 }) }
end

--- L-1 (4.16.0): a number and its capital label on one line («12/30 min OGGI»), for
-- the right of a head: as low as the title row.
function W.statInline(value, label)
    return HorizontalGroup:new{ align = "bottom",
        TextWidget:new{ text = tostring(value), face = UI.face(T.FONT_SIZE.head_stat), bold = true, padding = 0 },
        HorizontalSpan:new{ width = px(6) },
        VerticalGroup:new{ align = "left",
            W.capsText(label, T.FONT_SIZE.head_label, { color = W.C.text2 }),
            VerticalSpan:new{ width = px(3) } } }
end

--- Large title of a screen: serif title at the left, `right` (a widget) at the
-- right, bottom-aligned; then the heavy black rule. Height W.LARGE_HEAD_H.
-- 4.15.0 (G-5, UI API MINOR 11): with `grow`, a `right` taller than the title row makes
-- the row taller, so the rule runs under it (Tascabile's Esplora: «Download» and
-- «Impostazioni» with their names under them); the title stays on the rule.
-- 4.16.0 (L-1, UI API MINOR 12): a lower head (row 32, title 26, was 50 and 42); the
-- row always grows to a taller `right`, so nothing at the right overflows above it.
W.LARGE_HEAD_H = T.LENGTH.head_row
W.HEAD_GAP = T.LENGTH.head_gap
function W.headRowHeight(right, grow) -- luacheck: ignore 212 (grow: before 4.16 only on request)
    local h = px(W.LARGE_HEAD_H)
    if right and type(right.getSize) == "function" then
        h = math.max(h, right:getSize().h + px(2))
    end
    return h
end
function W.largeHead(title, w, right, grow)
    local BottomContainer = require("ui/widget/container/bottomcontainer")
    local h = W.headRowHeight(right, grow)
    local group = OverlapGroup:new{ dimen = Geom:new{ w = w, h = h },
        BottomContainer:new{ dimen = Geom:new{ w = w, h = h },
            LeftContainer:new{ dimen = Geom:new{ w = w, h = px(W.LARGE_HEAD_H) },
                TextWidget:new{ text = title, face = W.serifFace(T.FONT_SIZE.title_large, true), bold = true,
                    padding = 0, max_width = right and math.floor(w * 0.55) or w } } } }
    if right then
        table.insert(group, BottomContainer:new{ dimen = Geom:new{ w = w, h = h - px(2) },
            RightContainer:new{ dimen = Geom:new{ w = w, h = right:getSize().h }, right } })
    end
    return VerticalGroup:new{ align = "left", group, VerticalSpan:new{ width = px(W.HEAD_GAP) }, W.heavyRule(w) }
end
W.LARGE_HEAD_FULL_H = W.LARGE_HEAD_H + W.HEAD_GAP + T.LENGTH.rule_heavy

--- Serif tabs with an orange line under the active one; `right` = { label,
-- callback, name } as in sectionLabel. items = { { id, label } }. Height W.TABS_H.
W.TABS_H = 38
function W.tabs(items, active, on_tap, w, right)
    local h = px(W.TABS_H)
    local row = HorizontalGroup:new{ align = "bottom" }
    for i, it in ipairs(items) do
        if i > 1 then table.insert(row, HorizontalSpan:new{ width = px(24) }) end
        local on = it.id == active
        local label = TextWidget:new{ text = it.label, face = W.serifFace(T.FONT_SIZE.tab, true), bold = true,
            padding = 0, fgcolor = hex(on and W.C.ink or W.C.text2) }
        local lw = label:getSize().w
        local look = VerticalGroup:new{ align = "left", label, VerticalSpan:new{ width = px(4) },
            on and UI.Block:new{ width = lw, height = px(UI.len("accent_bar")), color = "accent" }
                or VerticalSpan:new{ width = px(UI.len("accent_bar")) } }
        table.insert(row, UI.Tap:new{ name = "tab:" .. it.id, callback = function() on_tap(it.id) end,
            require("ui/widget/container/bottomcontainer"):new{ dimen = Geom:new{ w = lw, h = h }, look } })
    end
    local group = OverlapGroup:new{ dimen = Geom:new{ w = w, h = h },
        LeftContainer:new{ dimen = Geom:new{ w = w, h = h }, row } }
    if right then table.insert(group, rightLink(right, w, h)) end
    return group
end

--- Black capsule button with white text («Riprendi · Numero 2 →»).
function W.inkButton(label, width, callback, opts)
    opts = opts or {}
    local h = px(opts.height or T.LENGTH.button_h)
    local tw = TextWidget:new{ text = label, face = UI.face(opts.size or T.FONT_SIZE.body), bold = true, padding = 0,
        fgcolor = hex(T.COLOR.on_accent), max_width = math.max(px(8), width - 2 * px(16)) }
    local w = math.min(width, opts.fit and (tw:getSize().w + 2 * px(22)) or width)
    local frame = FrameContainer:new{ width = w, height = h, padding = 0, margin = 0, bordersize = 0,
        radius = math.floor(h / 2), background = hex(W.C.ink),
        CenterContainer:new{ dimen = Geom:new{ w = w, h = h }, tw } }
    return UI.Tap:new{ name = opts.name, callback = callback, frame }
end

--- Pure: the two numbers of a card from a book's info. Returns a list of
-- { pct = 0..100, label = "NUMERO 2" | "SERIE" | "LETTO", fill = "accent"|"ink" }.
-- A provider caption «Numero 2 · 12%» gives the chapter's percent first, then the
-- series' (S-12); a book has one: its own percent.
--- Pure: «Numero 2», 12 from «Numero 2 · 12%»: the parts before the first «NN%»
-- part, and that percent. Whatever follows («· 1 nuovo») does not count (15/12/2026).
function W.captionPercent(cap)
    if type(cap) ~= "string" then return nil end
    local head = {}
    for part in (cap .. " · "):gmatch("(.-)%s*·%s*") do
        local p = part:match("^%s*(%d+)%%%s*$")
        if p then
            if #head == 0 then return nil end
            return table.concat(head, " · "), tonumber(p)
        end
        if part ~= "" then table.insert(head, part) end
    end
    return nil
end

function W.cardStats(info)
    local out = {}
    local head, p = W.captionPercent(info.caption)
    if head then
        table.insert(out, { pct = p, label = head, fill = "accent" })
    end
    if info.percent then
        local pct = math.floor(info.percent * 100 + 0.5)
        local label = info.percent_label or (#out == 0 and "letto" or nil)
        table.insert(out, { pct = pct, label = label or "", fill = #out == 0 and "accent" or "ink" })
    end
    return out
end

--- Pure: the button's label: «Riprendi · Numero 2» when the caption names where to go on;
-- `short` = only «Riprendi» (when the numbers need the room, 4.12.0).
function W.resumeLabel(info, short)
    local head = not short and W.captionPercent(info.caption)
    if head then return "Riprendi · " .. head .. "  →" end
    return "Riprendi  →"
end

--- Pure (review 4.11.3 + 0.43.4): which numbers and labels of a card fit in `left_w`.
-- items = { { num = width, label = natural width or 0 }, ... } (at most two), g = {
-- between (space between two stats), label_gap (number to label) }. Returns one
-- { label = width (0 = no label) } per stat shown, from the first. A label is never
-- cut («CAP.…» told nothing): both stats with their labels, or the first alone with
-- its label, or its number alone, or nothing; two numbers without names would not
-- say which is which. Everything shown fits in left_w.
function W.statsFit(left_w, items, g)
    left_w = tonumber(left_w) or 0
    local function width(k, labels)
        local w = 0
        for i = 1, k do
            w = w + items[i].num + (i > 1 and g.between or 0)
            if labels and (items[i].label or 0) > 0 then w = w + g.label_gap + items[i].label end
        end
        return w
    end
    local function out(k, labels)
        local t = {}
        for i = 1, k do t[i] = { label = labels and (items[i].label or 0) or 0 } end
        return t
    end
    local n = math.min(#items, 2)
    if n == 2 and width(2, true) <= left_w then return out(2, true) end
    if n >= 1 and width(1, true) <= left_w then return out(1, true) end
    if n >= 1 and width(1, false) <= left_w then return out(1, false) end
    return {}
end

--- Pure: width of the text column of the reading card, never under READING_MIN_TEXT_W
-- (review 4.11.3 + 0.43.4: with a narrow card TextBoxWidget stopped in makeLine, and
-- narrower still it ran out of memory).
W.READING_MIN_TEXT_W = 140
--- Smallest width any text of these widgets is given (review 4.11.3 + 0.43.4: a width
-- computed by subtraction went under zero with custom DPI, and TextBoxWidget stopped).
W.MIN_TEXT_W = 40
function W.readingTextWidth(width)
    local w = (tonumber(width) or 0) - 2 * px(W.READING_PAD) - px(W.READING_COVER_W) - px(20)
    return math.max(px(W.READING_MIN_TEXT_W), w)
end

--- D98: the big «Continua a leggere» card. o = { name, title, authors, kind, caption,
-- percent, percent_label, cover = function(cw, ch), width, callback, hold_callback,
-- cover_callback (T-1: the series), more_callback (X-4: ⋯ in the top corner) }.
-- The card grows with a two-line title.
W.READING_COVER_W, W.READING_COVER_H, W.READING_PAD = 120, 170, 16
function W.readingCard(o)
    local TextBoxWidget = require("ui/widget/textboxwidget")
    local pad = px(W.READING_PAD)
    local cw, ch = px(W.READING_COVER_W), px(W.READING_COVER_H)
    local gap = px(20)
    local text_w = W.readingTextWidth(o.width)
    local info = VerticalGroup:new{ align = "left" }
    -- X-4: the title stops before ⋯, on the card's top corner
    local title_w = o.more_callback and math.max(px(W.READING_MIN_TEXT_W), text_w - px(30)) or text_w
    table.insert(info, TextBoxWidget:new{ text = o.title or "", face = W.serifFace(T.FONT_SIZE.title, true), bold = true,
        width = title_w, height = px(64), height_adjust = true, height_overflow_show_ellipsis = true,
        bgcolor = hex(W.C.card) })
    local by = {}
    if W.hasText(o.authors) then table.insert(by, W.authorsText(o.authors)) end
    if W.hasText(o.kind) then table.insert(by, o.kind) end
    if W.newText(o.new_count) then table.insert(by, W.newText(o.new_count)) end
    if #by > 0 then
        local face = UI.face(15)
        table.insert(info, VerticalSpan:new{ width = px(4) })
        table.insert(info, TextWidget:new{ text = W.fitParts(table.concat(by, " · "), W.fitsLine(face, false, text_w)),
            face = face, max_width = text_w, fgcolor = hex(W.C.text2), padding = 0 })
    end
    if W.hasText(o.note) then
        -- «Aperto oggi alle 21:40»: when the book was last open (16/12/2026, the room
        -- between the names and the progress line)
        table.insert(info, VerticalSpan:new{ width = px(10) })
        table.insert(info, W.capsText(o.note, T.FONT_SIZE.label_small, { color = W.C.text2, max_width = text_w }))
    end
    -- 16/12/2026 (user: «tutto messo uno sopra l'altro»): the bottom of the column is
    -- one line across its whole width, under it the percent on the left and «Riprendi»
    -- on the right, both on the bottom edge of the cover
    local stats = W.cardStats(o)
    local g = { between = px(16), label_gap = px(6) }
    local nums, items = {}, {}
    for i, st in ipairs(stats) do
        if i > 2 then break end
        nums[i] = TextWidget:new{ text = st.pct .. "%", face = UI.face(T.FONT_SIZE.number), bold = true, padding = 0 }
        items[i] = { num = nums[i]:getSize().w,
            label = W.hasText(st.label) and W.capsText(st.label, T.FONT_SIZE.label_small):getSize().w or 0 }
    end
    local function layout(short)
        local b = W.inkButton(W.resumeLabel(o, short), math.floor(text_w * 0.62), o.callback,
            { name = o.name and (o.name .. ":resume"), fit = true })
        local lw = math.max(0, text_w - b:getSize().w - px(12))
        return b, lw, W.statsFit(lw, items, g)
    end
    local function whole(fit)
        if #fit < #items then return false end
        for i, f in ipairs(fit) do if f.label < items[i].label then return false end end
        return true
    end
    -- review 4.11.3 + 0.43.4: «Riprendi · Numero 2» gives its room to the numbers first
    local button, left_w, fit = layout(false)
    if not whole(fit) and W.resumeLabel(o) ~= W.resumeLabel(o, true) then
        button, left_w, fit = layout(true)
    end
    local bh = button:getSize().h
    local left = HorizontalGroup:new{ align = "center" }
    for i, f in ipairs(fit) do
        if i > 1 then table.insert(left, HorizontalSpan:new{ width = g.between }) end
        table.insert(left, nums[i])
        if f.label > 0 then
            table.insert(left, HorizontalSpan:new{ width = g.label_gap })
            table.insert(left, W.capsText(stats[i].label, T.FONT_SIZE.label_small, { max_width = f.label }))
        end
    end
    if #stats == 0 and W.hasText(o.caption) and left_w > px(40) then
        table.insert(left, TextWidget:new{ text = o.caption, face = UI.face(14), max_width = left_w,
            fgcolor = hex(W.C.text2), padding = 0 })
    end
    local lh = math.max(bh, left:getSize().h)
    local bottom = OverlapGroup:new{ dimen = Geom:new{ w = text_w, h = lh },
        LeftContainer:new{ dimen = Geom:new{ w = text_w, h = lh }, left },
        RightContainer:new{ dimen = Geom:new{ w = text_w, h = lh }, button } }
    local foot = VerticalGroup:new{ align = "left" }
    if #stats > 0 then
        table.insert(foot, UI.Track:new{ width = text_w, height = px(UI.len("track_h")), value = stats[1].pct / 100,
            fill = stats[1].fill })
        table.insert(foot, VerticalSpan:new{ width = px(10) })
    end
    table.insert(foot, bottom)
    local free = ch - info:getSize().h - foot:getSize().h
    table.insert(info, VerticalSpan:new{ width = math.max(px(10), free) })
    table.insert(info, foot)
    info:resetLayout() -- measured above: the cached offsets must include the new rows
    -- the card grows with its text (a two-line title), never cuts the button
    local inner_h = math.max(ch, info:getSize().h)
    local frame = FrameContainer:new{
        width = math.max(o.width, 2 * pad + cw + gap + text_w), height = inner_h + 2 * pad, padding = pad, margin = 0,
        radius = px(T.LENGTH.radius_card), bordersize = 0, background = hex(W.C.card),
        HorizontalGroup:new{ align = "top", coverTap(o, o.cover(cw, ch)), HorizontalSpan:new{ width = gap }, info },
    }
    local card = UI.Tap:new{ name = o.name, callback = o.callback, hold_callback = o.hold_callback, frame }
    if not o.more_callback then return card end
    local fw, a = frame.width, px(44)
    local fh = inner_h + 2 * pad
    local more = moreTap(o, a, a)
    more.overlap_offset = { fw - a - px(4), px(4) }
    -- `more` comes first to get the tap before the card, which then paints over it: the
    -- icon again on top
    local icon = CenterContainer:new{ dimen = Geom:new{ w = a, h = a }, UI.icon("more", 20) }
    icon.overlap_offset = more.overlap_offset
    return OverlapGroup:new{ dimen = Geom:new{ w = fw, h = fh }, more, card, icon }
end

--- D98: a «giornale» row of a book in reading: small cover, title, kind, percent at the
-- right; the line under it is the progress bar. Height W.READING_ROW_H + rule.
W.READING_ROW_H = 41
function W.readingRow(o)
    local h = px(W.READING_ROW_H)
    local cw, ch = px(26), px(36)
    local gap = px(18) -- T-1: the cover and this space are 44 units to touch
    local pct = o.percent and math.floor(o.percent * 100 + 0.5) or nil
    local more_w = o.more_callback and px(44) or 0 -- X-4
    local pct_w = (pct and px(52) or 0) + more_w
    local text_w = math.max(px(W.MIN_TEXT_W), o.width - cw - gap - pct_w)
    local title = TextWidget:new{ text = o.title or "", face = UI.face(T.FONT_SIZE.body), bold = true, padding = 0,
        max_width = math.floor(text_w * 0.7) }
    local rest = text_w - title:getSize().w - px(12)
    local meta = W.withNew((o.caption and o.caption ~= "") and o.caption or o.kind, o.new_count)
    local line = HorizontalGroup:new{ align = "center",
        coverTap(o, o.cover(cw, ch), cw + gap, h), HorizontalSpan:new{ width = o.cover_callback and 0 or gap }, title }
    if W.hasText(meta) and rest > px(40) then
        table.insert(line, HorizontalSpan:new{ width = px(12) })
        -- whole parts: the new chapters give way first, the chapter's percent stays (15/12/2026)
        table.insert(line, TextWidget:new{ text = W.fitParts(meta, W.fitsLine(UI.face(T.FONT_SIZE.caption), false, rest)),
            face = UI.face(T.FONT_SIZE.caption), padding = 0, max_width = rest, fgcolor = hex(W.C.text2) })
    end
    local group = OverlapGroup:new{ dimen = Geom:new{ w = o.width, h = h },
        LeftContainer:new{ dimen = Geom:new{ w = o.width, h = h }, line } }
    if pct then
        table.insert(group, RightContainer:new{ dimen = Geom:new{ w = o.width - more_w, h = h },
            TextWidget:new{ text = pct .. "%", face = UI.face(T.FONT_SIZE.body), bold = true, padding = 0 } })
    end
    if o.more_callback then
        table.insert(group, RightContainer:new{ dimen = Geom:new{ w = o.width, h = h }, moreTap(o, more_w, h) })
    end
    local bar = UI.RuleProgress:new{ width = o.width, rule_h = px(T.LENGTH.rule_row), bar_h = px(UI.len("accent_bar")),
        start = cw + gap, value = pct and pct / 100 or 0 }
    return UI.Tap:new{ name = o.name, callback = o.callback, hold_callback = o.hold_callback,
        VerticalGroup:new{ align = "left", group, bar } }
end

--------------------------------------------------------------------------
-- Section title ("Continua a leggere", "Recenti")
--------------------------------------------------------------------------
-- D98: the section label of the Home (orange square, capitals), 46 high
function W.sectionTitle(label, w)
    return require("ui/widget/container/bottomcontainer"):new{ dimen = Geom:new{ w = w, h = px(46) },
        W.sectionLabel(label, w) }
end

--------------------------------------------------------------------------
-- Status bar: time left, Wi-Fi and battery right (text only)
--------------------------------------------------------------------------
--- The Wi-Fi in words (user, 26/12/2026: «Wi-Fi» alone did not say if it was only on
-- or on a network). «connesso» = the interface has an address (KOReader's isConnected),
-- not that the internet answers. nil when KOReader cannot tell if it is on.
function W.wifiText()
    local okN, NetworkMgr = pcall(require, "ui/network/manager")
    if not (okN and type(NetworkMgr) == "table" and type(NetworkMgr.isWifiOn) == "function") then return nil end
    local ok, on = pcall(NetworkMgr.isWifiOn, NetworkMgr)
    if not ok then return nil end
    if not on then return "Wi-Fi spento" end
    if type(NetworkMgr.isConnected) ~= "function" then return "Wi-Fi acceso" end
    local okC, connected = pcall(NetworkMgr.isConnected, NetworkMgr)
    if not okC then return "Wi-Fi acceso" end
    return connected and "Wi-Fi connesso" or "Wi-Fi non connesso"
end

function W.statusText()
    local right = { W.wifiText() }
    if Device.hasBattery and Device:hasBattery() then
        local ok, cap = pcall(function() return Device:getPowerDevice():getCapacity() end)
        if ok and tonumber(cap) then table.insert(right, tostring(cap) .. "%") end
    end
    return W.clockText(), table.concat(right, "  ·  ")
end

--- 4.10.21 (review LM-ui M4): the time as KOReader's own clocks show it, 12-hour
-- setting included (datetime.secondsToHour); HH:MM when datetime is not there.
function W.clockText()
    local okD, datetime = pcall(require, "datetime")
    if okD and type(datetime) == "table" and type(datetime.secondsToHour) == "function" then
        local twelve = false
        pcall(function() twelve = G_reader_settings:isTrue("twelve_hour_clock") end) -- luacheck: ignore
        local ok, t = pcall(datetime.secondsToHour, os.time(), twelve)
        if ok and type(t) == "string" then return t end
    end
    return os.date("%H:%M")
end

-- on_tap (optional): a tap anywhere on the bar (LibriMela: the quick panel).
-- o.below_free = false: something answers right under the bar (a «‹», a guest's screen).
function W.statusBar(w, on_tap, o)
    local h = px(30)
    local left, right = W.statusText()
    local label = text(right, 13, { color = W.C.text2 })
    local bar = OverlapGroup:new{
        dimen = Geom:new{ w = w, h = h },
        LeftContainer:new{ dimen = Geom:new{ w = w, h = h }, text(left, 13, { bold = true }) },
        RightContainer:new{ dimen = Geom:new{ w = w, h = h }, label },
    }
    -- OverlapGroup does not keep where it was painted: the strip to refresh needs it
    function bar:paintTo(bb, x, y)
        self.dimen.x, self.dimen.y = x, y
        OverlapGroup.paintTo(self, bb, x, y)
    end
    -- KOReader broadcasts these to every window: the Wi-Fi in the bar stays true without
    -- a redraw of the screen. No return value: the event goes on to the others.
    function bar:onNetworkConnected()
        local _, now = W.statusText()
        if now == right then return end
        right = now
        label:setText(now)
        require("ui/uimanager"):setDirty("all", function() return "ui", self.dimen end)
    end
    bar.onNetworkDisconnected = bar.onNetworkConnected
    if not on_tap then return bar end
    -- S-11: it draws 30 and answers on 44: 6 above (the margin of the screen) and 14 under it,
    -- but only when that space is empty; else «‹» wins (review 4.10.37 + 0.43.2, 15/12/2026)
    local below = not (o and o.below_free == false)
    return UI.Tap:new{ name = "status", callback = on_tap, grow_top = px(6), grow_bottom = below and px(14) or nil, bar }
end

--- Status bar of a LibriMela screen: a tap opens the quick panel.
function W.screenStatusBar(w, plugin, o)
    return W.statusBar(w, function() require("librimela/standalone/quick").show(plugin) end, o)
end

--------------------------------------------------------------------------
-- 4.10.16 (group 4): a screen's content stays in the height it gets. Taller than
-- `avail` (landscape, small screens): KOReader's ScrollableContainer, `avail` high,
-- never under the tab bar. Returns the widget and, when it scrolls, the container
-- (the screen keeps it as its cropping_widget, as Altro does).
--------------------------------------------------------------------------
function W.scrollIfTaller(content, w, avail, parent)
    local ok, size = pcall(function() return content:getSize() end)
    local h = ok and type(size) == "table" and tonumber(size.h) or 0
    if h <= avail then return content, nil end
    local sc = require("librimela/standalone/more").scrolling(content, w, avail, parent)
    if sc == content then return content, nil end
    return sc, sc
end

--------------------------------------------------------------------------
-- Bottom navigation bar: icon over label, active tab in the accent (black in grey mode)
--------------------------------------------------------------------------
-- tabs = { { id, label, icon } ... }, active = id, on_tap(id)
W.NAV_H = T.LENGTH.nav_h -- D98: 76, with the black line on top

function W.navBar(w, tabs, active, on_tap)
    local h = px(W.NAV_H)
    local n = #tabs
    local tw = math.floor(w / n)
    local row = HorizontalGroup:new{ align = "center" }
    for _, t in ipairs(tabs) do
        local on = t.id == active
        local look = VerticalGroup:new{ align = "center",
            UI.icon(t.icon, 28),
            VerticalSpan:new{ width = px(3) },
            TextWidget:new{ text = t.label, face = UI.face(T.FONT_SIZE.nav), bold = on, padding = 0,
                fgcolor = hex(on and W.C.ink or W.C.text2) },
        }
        -- D7 (mockup): the active tab in the accent (colour mode), black otherwise
        local cell = CenterContainer:new{
            dimen = Geom:new{ w = tw, h = h - px(T.LENGTH.nav_rule) },
            on and UI.Tint:new{ look } or look,
        }
        table.insert(row, UI.Tap:new{ name = "tab:" .. t.id, callback = function() on_tap(t.id) end, cell })
    end
    -- D98: a black line on top (the «giornale» rule), white under it
    return FrameContainer:new{ padding = 0, margin = 0, bordersize = 0, background = Blitbuffer.COLOR_WHITE,
        VerticalGroup:new{ align = "center",
            UI.Block:new{ width = w, height = px(T.LENGTH.nav_rule), color = "ink" },
            row,
        } }
end

--------------------------------------------------------------------------
-- Reading charts (own painters: flat grey rectangles, E-Ink friendly)
--------------------------------------------------------------------------
-- Calendar shades, level 0 (no reading) to 4 (an hour or more).
W.HEAT = { "#E6E6E6", "#BDBDBD", "#8C8C8C", "#555555", "#1C1C1C" }

-- 4.1.1: with KOReader's colour rendering on (the Colorsoft's colour mode) the charts
-- use an orange scale, saturated enough for the Kaleido filter; greys otherwise.
W.HEAT_COLOR = { "#E6E6E6", "#FFD8A8", "#FFA94D", "#F76707", "#C2410C" }
W.CHART_COLOR = { today = T.COLOR.accent, day = "#FFA94D", ring = T.COLOR.accent }
W.CHART_GREY = { today = "#000000", day = "#9A9A9A", ring = "#1C1C1C" }

-- 4.10.19 (review LM-ui B3): one colour check for every screen, UI.colorOn
function W.colorOn() return UI.colorOn ~= nil and UI.colorOn() or false end
--- 4.10.19 (review LM-ui B5): covers not in the Cover Browser cache, for every
-- screen with covers. Indexed in the background; when the job is done (at most
-- ~30 s of polling) and the screen is still shown, on_done(screen) runs (the
-- Libreria decides whether the list stays the same), then screen:refresh(). A longer job
-- goes on: what is ready is shown every ~30 s, but it is not started again (Cover Browser
-- would drop the book it is reading, and give it up after three times).
-- The screen keeps `missing`, `_indexing`, `_shown` and `_poll` (unscheduled on close).
W.INDEX_MAX_S = 330 -- Cover Browser stops a stuck job after 300 s
function W.indexMissing(screen, on_done)
    if #screen.missing == 0 or screen._indexing then return end
    local Data = require("librimela/standalone/data")
    local UIManager = require("ui/uimanager")
    local cw = W.px(150)
    if not Data.indexInBackground(screen.missing, cw, math.floor(cw * 3 / 2)) then return end
    screen._indexing = true
    local tries = 0
    local function poll()
        tries = tries + 1
        if not screen._shown then return end
        local going = Data.isIndexing() and tries < W.INDEX_MAX_S
        if going and tries % 30 ~= 0 then
            UIManager:scheduleIn(1, poll)
            return
        end
        if not going then screen._indexing = nil end
        Data.forgetBookCovers()
        if on_done then on_done(screen) end
        screen:refresh()
        if going then UIManager:scheduleIn(1, poll) end
    end
    screen._poll = poll
    UIManager:scheduleIn(1, poll)
end

function W.heatColors() return W.colorOn() and W.HEAT_COLOR or W.HEAT end

--- Filled rectangle, `color` = "#RRGGBB": in colour mode through paintRectRGB32
-- (as KOReader's coloured highlights; the plain paintRect turns any colour into
-- its grey), and at night a colour is painted inverted so that it stays itself
-- (D7, LM-008/027/118: the orange used to come out blue); greys follow the night.
function W.fill(bb, x, y, w, h, color)
    if W.colorOn() and type(bb.paintRectRGB32) == "function" then
        local c = UI.paintHex and UI.paintHex(color, true, UI.nightMode and UI.nightMode()) or color
        return bb:paintRectRGB32(x, y, w, h, hex(c))
    end
    return bb:paintRect(x, y, w, h, hex(color))
end
function W.chartColors() return W.colorOn() and W.CHART_COLOR or W.CHART_GREY end

--- One bar of the 7-day chart: bottom-aligned, `frac` of the height.
local function barCell(w, h, frac, color)
    local cell = Widget:extend{ dimen = Geom:new{ w = w, h = h } }
    function cell:getSize() return self.dimen end
    function cell:paintTo(bb, x, y)
        self.dimen.x, self.dimen.y = x, y
        local bw = math.max(px(8), math.floor(w * 0.46))
        local bh = frac > 0 and math.max(px(4), math.floor(h * math.min(1, frac))) or px(2)
        W.fill(bb, x + math.floor((w - bw) / 2), y + h - bh, bw, bh, frac > 0 and color or W.C.rule)
    end
    return cell:new{}
end

--- Bars of the last days. days = { { secs, letter, today }, ... }, oldest first.
-- Today in black, the other days in grey; minutes over each bar that has some.
-- on_tap(day) (optional): a tap on a column.
function W.barChart(days, w, h, on_tap)
    local n = math.max(1, #days)
    local slot = math.floor(w / n)
    local top_h, label_h = px(22), px(26)
    local bar_h = math.max(px(20), h - top_h - label_h)
    local max = 0
    for _, d in ipairs(days) do if (d.secs or 0) > max then max = d.secs end end
    local pal = W.chartColors()
    local row = HorizontalGroup:new{ align = "bottom" }
    for _, d in ipairs(days) do
        local secs = d.secs or 0
        local mins = math.floor(secs / 60 + 0.5)
        local col = VerticalGroup:new{ align = "center",
            CenterContainer:new{ dimen = Geom:new{ w = slot, h = top_h },
                text(mins > 0 and tostring(mins) or " ", 12, { bold = d.today, color = d.today and W.C.ink or W.C.text2 }) },
            barCell(slot, bar_h, max > 0 and secs / max or 0, d.today and pal.today or pal.day),
            CenterContainer:new{ dimen = Geom:new{ w = slot, h = label_h },
                text(d.letter or "", 14, { bold = d.today, color = d.today and W.C.ink or W.C.text2 }) },
        }
        if on_tap then
            col = UI.Tap:new{ name = "day:" .. tostring(d.day), callback = function() on_tap(d.day) end, col }
        end
        table.insert(row, col)
    end
    return row
end

--- Calendar heatmap: heat = { weeks, cells[col][row] = { day, secs } | false },
-- columns = weeks (Monday on top), `level_of(secs)` -> 0..4, `today` = "YYYY-MM-DD"
-- gets a black outline. Returns the widget, its cell size and the gap.
function W.heatmap(heat, w, max_h, level_of, today)
    local weeks = math.max(1, heat.weeks or #heat.cells)
    local gap = px(4)
    local c = math.floor((w - gap * (weeks - 1)) / weeks)
    c = math.max(px(8), math.min(c, math.floor((max_h - gap * 6) / 7)))
    local gw, gh = weeks * c + (weeks - 1) * gap, 7 * c + 6 * gap
    local shades = W.heatColors()
    local grid = Widget:extend{ dimen = Geom:new{ w = gw, h = gh } }
    function grid:getSize() return self.dimen end
    function grid:paintTo(bb, x, y)
        self.dimen.x, self.dimen.y = x, y
        for col = 1, weeks do
            local column = heat.cells[col] or {}
            for r = 1, 7 do
                local cell = column[r]
                if cell then
                    local cx, cy = x + (col - 1) * (c + gap), y + (r - 1) * (c + gap)
                    W.fill(bb, cx, cy, c, c, shades[(level_of(cell.secs) or 0) + 1])
                    if cell.day == today then bb:paintBorder(cx - px(2), cy - px(2), c + px(4), c + px(4), px(2), hex(W.C.ink)) end
                end
            end
        end
    end
    return grid:new{}, c, gap
end

--- "Meno ■■■■■ Più" legend for the heatmap.
function W.heatLegend(c)
    local row = HorizontalGroup:new{ align = "center", text("Meno", 12, { color = W.C.text2 }), HorizontalSpan:new{ width = px(8) } }
    local shades = W.heatColors()
    for i = 1, #shades do
        local sq = Widget:extend{ dimen = Geom:new{ w = c, h = c } }
        function sq:getSize() return self.dimen end
        function sq:paintTo(bb, x, y) W.fill(bb, x, y, c, c, shades[i]) end
        table.insert(row, sq:new{})
        table.insert(row, HorizontalSpan:new{ width = px(4) })
    end
    table.insert(row, HorizontalSpan:new{ width = px(4) })
    table.insert(row, text("Più", 12, { color = W.C.text2 }))
    return row
end

--------------------------------------------------------------------------
-- Pieces shared by the screens with a large title (Altro, Cerca) and offered to
-- other plugins through the UI Integration API (MINOR 2).
--------------------------------------------------------------------------

W.LARGE_TITLE_H = T.LENGTH.head_h -- 72 until 4.15 (L-1)
W.SEARCH_FIELD_H = 52

--- Head of a screen (D98 «Mela × giornale»): the serif title over the heavy
-- black rule, W.LARGE_TITLE_H high (the room below the rule included).
-- o = { right = text (grey caption) | widget, back = callback (a «‹» before the
-- title, the title answers too), back_name, grow = true (4.15.0, UI API MINOR 11: a
-- `right` taller than the title row makes the head taller, the rule runs under it) }.
function W.screenHead(text, w, o) -- luacheck: ignore 431
    o = o or {}
    local right = o.right
    if type(right) == "string" then
        -- L-1 (4.16.0): smaller (was caption, 14)
        right = right ~= "" and W.text(right, T.FONT_SIZE.small, { color = W.C.text2, max_width = math.floor(w * 0.4) }) or nil
    end
    local head = W.largeHead(text or "", w, right, o.grow == true)
    if o.back then
        -- the title row becomes a button: «‹ Statistiche»
        local BottomContainer = require("ui/widget/container/bottomcontainer")
        local h = W.headRowHeight(right, o.grow == true)
        -- 4.14.4 (screen tour, 16/12/2026): the title takes the room the right part leaves
        -- (was 60 % of the width: «Impostazioni Tascabile» became «Impostazioni…»)
        local chev = W.text("‹", nil, { face = W.serifFace(T.FONT_SIZE.title_large), color = W.C.text2 })
        local room = w - chev:getSize().w - px(10) - (right and (right:getSize().w + px(16)) or 0)
        local title = HorizontalGroup:new{ align = "center",
            chev,
            HorizontalSpan:new{ width = px(10) },
            W.text(text or "", nil, { face = W.serifFace(T.FONT_SIZE.title_large, true), bold = true,
                max_width = math.max(math.floor(w * 0.4), room) }) }
        local tw = title:getSize().w
        local row = OverlapGroup:new{ dimen = Geom:new{ w = w, h = h },
            UI.Tap:new{ name = o.back_name or "back", callback = o.back,
                BottomContainer:new{ dimen = Geom:new{ w = tw, h = h }, title } } }
        if right then
            table.insert(row, BottomContainer:new{ dimen = Geom:new{ w = w, h = h - px(2) },
                RightContainer:new{ dimen = Geom:new{ w = w, h = right:getSize().h }, right } })
        end
        head = VerticalGroup:new{ align = "left", row, VerticalSpan:new{ width = px(W.HEAD_GAP) }, W.heavyRule(w) }
    end
    return VerticalGroup:new{ align = "left", head,
        VerticalSpan:new{ width = px(W.LARGE_TITLE_H) - px(W.LARGE_HEAD_FULL_H) } }
end

--- Large title (API MINOR 2): since D98 the screen head, serif over the black rule.
function W.largeTitle(text, w) -- luacheck: ignore 431
    return W.screenHead(text, w)
end

--- Caption above a group of rows («LETTURA», «DISPOSITIVO»…): D98, grey capitals.
function W.groupCaption(label, w)
    -- 4.13: flush with the list's black rule under it (the rows are no longer a card)
    return FrameContainer:new{ padding = 0, padding_left = px(4), padding_bottom = px(6),
        margin = 0, bordersize = 0,
        W.capsText(label or "", T.FONT_SIZE.label, { color = W.C.text2, max_width = math.max(px(W.MIN_TEXT_W), w - px(4)) }) }
end

W.CLEAR_W = 56 -- the ✕ area at the right end of the search field
--- Search field: grey capsule with the magnifier. o = { width, text, placeholder,
-- on_tap, on_clear, name, outline }. With text and on_clear, a ✕ on the right clears it.
-- `outline` (4.14.0, «Cerca nel libro»): white with the black outline, the ✕ in a grey circle.
function W.searchField(o)
    local w, fh = o.width, px(W.SEARCH_FIELD_H)
    local has = type(o.text) == "string" and o.text ~= ""
    local b = o.outline and px(2) or 0
    local field = FrameContainer:new{
        width = w, height = fh, padding = 0, margin = 0, bordersize = b,
        color = o.outline and hex(W.C.ink) or nil,
        radius = math.floor(fh / 2), background = hex(o.outline and W.C.surface or UI.COLOR.fill),
        LeftContainer:new{ dimen = Geom:new{ w = w - 2 * b, h = fh - 2 * b },
            HorizontalGroup:new{ align = "center",
                HorizontalSpan:new{ width = px(16) }, UI.icon("search", 22), HorizontalSpan:new{ width = px(12) },
                W.text(has and o.text or (o.placeholder or "Cerca"), o.outline and 18 or 17,
                    { color = has and W.C.ink or W.C.text2, max_width = math.max(px(W.MIN_TEXT_W), w - px(120)) }) } },
    }
    -- D6.1 (audit P-001): the field's tap covers the whole capsule and comes first,
    -- so the ✕ never got its tap: the field decides by where the finger landed
    local tap
    tap = UI.Tap:new{ name = o.name or "search:field", field, callback = function(ges)
        local x0 = tap and tap.dimen and tap.dimen.x or 0
        if has and o.on_clear and require("librimela/standalone/nav").searchFieldHit(x0, w, ges and ges.pos and ges.pos.x, px(W.CLEAR_W)) == "clear" then
            return o.on_clear()
        end
        if o.on_tap then return o.on_tap() end
    end }
    local row = OverlapGroup:new{ dimen = Geom:new{ w = w, h = fh }, tap }
    if has and o.on_clear then
        table.insert(row, RightContainer:new{ dimen = Geom:new{ w = w - px(8), h = fh },
            UI.Tap:new{ name = o.clear_name or "search:clear", callback = o.on_clear,
                CenterContainer:new{ dimen = Geom:new{ w = px(44), h = fh }, o.outline
                    and FrameContainer:new{ padding = 0, margin = 0, bordersize = 0, radius = px(18),
                        background = hex(UI.COLOR.fill),
                        CenterContainer:new{ dimen = Geom:new{ w = px(36), h = px(36) }, UI.icon("close", 16) } }
                    or UI.icon("close", 18) } } })
    end
    return row
end

return W
