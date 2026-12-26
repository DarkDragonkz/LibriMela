--[[--
LibriMela 4 - KOReader's top menu (TouchMenu) redrawn, Indice and Segnalibri restyled (D4.7).

The top menu of the reader and of the file browser is KOReader's TouchMenu:
a bar of tab icons, then the rows of the current tab (TouchMenuItem), then a
footer (up arrow, page, clock). KOReader builds the rows at every
TouchMenu:updateItems from the menu tables of KOReader and of every plugin.

This module runs AFTER KOReader's updateItems and only changes how the rows
look; it never builds its own rows nor reads the menu tables in its own way:
  * each TouchMenuItem keeps its own frame, size, tap and hold handlers
    (TouchMenuItem:onTapSelect -> menu:onMenuSelect(item, tap_on_checkmark),
    onHoldSelect -> menu:onMenuHold), so callbacks, sub-menus, checkmark
    callbacks, help on long press and focus stay KOReader's;
  * only the inside of the frame (checkmark + text) is replaced, with the
    values KOReader itself computed (its CheckMark/RadioMark widget: enabled,
    checkable, checked; its TextWidget: text, truncation);
  * the left column keeps KOReader's width, so a tap on it is still
    "tap_on_checkmark" (items with both a checkbox and a sub-menu);
  * sizes stay the same (row height, separator height), so pages, paging and
    the refresh region computed by updateItems stay right.
Looks: iOS list rows - text in the UI font, a switch on the right for on/off
options, "›" for sub-menus, "✓" for the chosen value of a list, a filled box
for "on/off + sub-menu" items; hairlines between rows, a darker line between
groups; LibriMela icons in the tab bar and a black underline under the current
tab instead of KOReader's boxed tab.
If anything is not as expected (another version of KOReader, a plugin that
changed the rows) the restyle gives up for that page and KOReader's rows stay
(pcall in the hook). Right-to-left layouts keep KOReader's rows.
Indice and Segnalibri (KOReader's Menu) get a lighter restyle, see below.
Switch: "Menu e finestre di KOReader ridisegnati" (setting menu_restyle), standalone only.
]]

local logger = require("logger")

local TMR = {}

-- KOReader tab icons (readermenu.lua, filemanagermenu.lua) -> LibriMela icons
TMR.ICONS = {
    ["appbar.navigation"] = "toc",
    ["appbar.typeset"] = "text",
    ["appbar.settings"] = "gear",
    ["appbar.tools"] = "more",
    ["appbar.search"] = "search",
    ["appbar.filebrowser"] = "library",
    ["appbar.menu"] = "menu",
}

-- 4.12.0 (reader mockups, 15/12/2026): every tab has its name under the icon
TMR.LABELS = {
    ["appbar.navigation"] = "Indice",
    ["appbar.typeset"] = "Testo",
    ["appbar.settings"] = "Impostazioni",
    ["appbar.tools"] = "Strumenti",
    ["appbar.search"] = "Cerca",
    ["appbar.menu"] = "Menu",
}

--- Pure: the name under a tab icon, or nil (no name: the icon alone, as before).
-- `tab` = KOReader's tab table; `in_reader` = the reader's menu (not the file browser's):
-- there the «file browser» tab leaves the book for the Home.
function TMR.label(tab, in_reader)
    if type(tab) ~= "table" then return nil end
    if tab._lm_reader_tab then return "Libro" end
    if tab.icon == "appbar.filebrowser" then return in_reader and "Home" or "File" end
    return TMR.LABELS[tab.icon]
end

-- D98: from librimela/tokens
local Tok = require("librimela/tokens")
TMR.COLOR = { ink = Tok.COLOR.ink, text_off = Tok.COLOR.text3, chevron = Tok.COLOR.text3,
              hair = Tok.COLOR.rule, group = Tok.COLOR.border, tab_rule = Tok.COLOR.ink, -- D98: black, as the tab bar of the screens
              box = Tok.COLOR.border, number = Tok.COLOR.text2 }

--------------------------------------------------------------------------
-- Pure helpers (tested)
--------------------------------------------------------------------------

--- Is the restyle on? (standalone interface, setting not turned off)
function TMR.enabled()
    local okS, Settings = pcall(require, "librimela/settings")
    return okS and Settings.standaloneSwitch("menu_restyle") or false
end

--- What a row shows, from the item and the state KOReader computed for it
-- (state = its CheckMark/RadioMark: enabled, checkable, checked).
-- Returns { enabled, checked, sub, left = "tick"|"box"|nil, right = "switch"|"chevron"|nil }
function TMR.kind(item, state)
    state = state or {}
    local k = {
        enabled = state.enabled ~= false,
        checked = state.checked and true or false,
        sub = item.sub_item_table ~= nil or item.sub_item_table_func ~= nil,
    }
    if item.radio then
        k.left = "tick"                          -- a choice in a list: ✓ when chosen
    elseif state.checkable and (k.sub or item.checkmark_callback) then
        k.left = "box"                           -- on/off and more: the tap on the left toggles
    elseif state.checkable then
        k.right = "switch"                       -- plain on/off option
    elseif k.checked then
        k.left = "tick"                          -- fixed "checked" (no checked_func)
    end
    if k.sub then k.right = "chevron" end
    return k
end

--- KOReader's row text without the sub-menu arrow (Menu.getMenuText adds
-- " ▸", wrapped in LRI/PDI by BD.ltr in some layouts).
function TMR.stripArrow(s)
    if type(s) ~= "string" then return s end
    s = s:gsub("\226\129\169$", "")   -- PDI
    s = s:gsub("\226\150\184$", "")   -- ▸
    s = s:gsub("\226\129\166$", "")   -- LRI
    s = s:gsub("%s+$", "")
    return s
end

--- Pure (4.12.0 reader mockups): «Carattere: Noto Serif» -> "Carattere", "Noto Serif"
-- (the value is drawn at the right of the row); nil when the text has no «name: value».
function TMR.splitValue(s)
    if type(s) ~= "string" then return nil end
    local base, count = s:match("^(.-)%s+%((%d+)%)$") -- «Ritocchi di stile (3)» -> "3"
    if base and base ~= "" then return base, count end
    local name, value = s:match("^([^:]-):%s+(.-)%s*$")
    if not name or name == "" or value == "" or #name > 48 then return nil end
    return name, value
end

--- Is a book open (the reader's menu, not the file browser's)?
function TMR.inReader()
    local ok, ReaderUI = pcall(require, "apps/reader/readerui")
    return ok and type(ReaderUI) == "table" and ReaderUI.instance ~= nil or false
end

--- LibriMela icon for a KOReader tab icon, or nil (KOReader's stays).
-- With the reader drawer (its tab already shows the library icon) KOReader's
-- "file browser" tab of the reader, which leaves the book, shows the house.
function TMR.icon(native, drawer)
    if drawer and native == "appbar.filebrowser" then return "home" end
    return TMR.ICONS[native]
end

--------------------------------------------------------------------------
-- Widgets (KOReader's, required when drawing)
--------------------------------------------------------------------------
local function req(name) return require(name) end
local function hex(c) return req("ffi/blitbuffer").colorFromString(c) end
local function px(v) return req("device").screen:scaleBySize(v) end

local TabLine -- lazily made Widget class: the line under the tab bar

local function tabLineClass()
    if TabLine then return TabLine end
    local Widget = req("ui/widget/widget")
    local Geom = req("ui/geometry")
    TabLine = Widget:extend{ bar = nil, width = 0, height = 0 }
    function TabLine:getSize() return Geom:new{ w = self.width, h = self.height } end
    function TabLine:paintTo(bb, x, y)
        self.dimen = Geom:new{ x = x, y = y, w = self.width, h = self.height }
        -- D98: a 2-unit black rule, as the tab bar of the screens
        local hair = math.max(1, math.min(px(Tok.LENGTH.nav_rule), math.floor(self.height / 2)))
        bb:paintRect(x, y + self.height - hair, self.width, hair, hex(TMR.COLOR.tab_rule))
        -- KOReader keeps the current tab's place in bar_sep.empty_segments
        -- (updated by its own tab callbacks): underline it (D98: in the accent,
        -- ink in black and white, as the tabs of the screens)
        local sep = self.bar and self.bar.bar_sep
        local seg = sep and sep.empty_segments and sep.empty_segments[1]
        if seg and seg.e and seg.s and seg.e > seg.s then
            local inset = math.floor((seg.e - seg.s) / 5)
            req("librimela/ui").paintBlock(bb, x + seg.s + inset, y, seg.e - seg.s - 2 * inset, self.height, "accent")
        end
    end
    return TabLine
end

local TabFace -- lazily made Widget class: icon + name inside a tab button's box

local function tabFaceClass()
    if TabFace then return TabFace end
    local Widget = req("ui/widget/widget")
    local Geom = req("ui/geometry")
    TabFace = Widget:extend{ width = 0, height = 0, icon = nil, label = nil, label_on = nil, menu = nil, index = 0,
        orig = nil }
    function TabFace:getSize() return Geom:new{ w = self.width, h = self.height } end
    -- review of the 4.12.0 code: an error here would stop KOReader at each opening of
    -- the top menu; at the first one the button's own icon is drawn instead
    TabFace.paintTo = req("librimela/hooks").guardPaint(function(self, bb, x, y)
        self.dimen = Geom:new{ x = x, y = y, w = self.width, h = self.height }
        local on = self.menu and self.menu.cur_tab == self.index
        local text = on and self.label_on or self.label
        local is = self.icon:getSize()
        local ts = text:getSize()
        local gap = math.max(1, math.floor(self.height / 20))
        local top = y + math.max(0, math.floor((self.height - is.h - gap - ts.h) / 2))
        self.icon:paintTo(bb, x + math.floor((self.width - is.w) / 2), top)
        -- the name may be wider than the icon's box: centred under it, over the free space around
        text:paintTo(bb, x + math.floor((self.width - ts.w) / 2), top + is.h + gap)
    end, function(self, bb, x, y)
        self.dimen = Geom:new{ x = x, y = y, w = self.width, h = self.height }
        local o = self.orig
        if not o then return end
        -- review of 4.13.0: centred in the box, as KOReader draws it in its button
        local s = o.getSize and o:getSize() or { w = self.width, h = self.height }
        o:paintTo(bb, x + math.max(0, math.floor((self.width - s.w) / 2)), y + math.max(0, math.floor((self.height - s.h) / 2)))
    end, "top menu tab")
    -- review of 4.13.0: everything the face holds (KOReader frees the button's image,
    -- which is now this face: its own icon is in `orig`)
    function TabFace:free()
        for _, k in ipairs({ "icon", "orig", "label", "label_on" }) do
            local w = rawget(self, k)
            if type(w) == "table" and type(w.free) == "function" then pcall(w.free, w) end
        end
    end
    return TabFace
end

--- 4.12.0: icon and name in a KOReader IconButton, in the box of its image (same
-- size: the bar, its line and the menu below keep KOReader's measures; tap, hold
-- and highlight stay the button's). `slot_w` = the room of one tab in the bar.
-- False when the button is not built as expected (the caller swaps the icon only).
function TMR.faceButton(ib, name, label, index, slot_w)
    if not (name and label and ib and ib.horizontal_group and ib.image and ib.horizontal_group[2] == ib.image) then
        return false
    end
    local IconWidget = req("ui/widget/iconwidget")
    local TextWidget = req("ui/widget/textwidget")
    local UI = req("librimela/ui")
    local size = ib.image:getSize()
    local w, h = ib.width or size.w, ib.height or size.h
    local face = UI.face(Tok.FONT_SIZE.label_small)
    local text_h = TextWidget:new{ text = "Ag", face = face, padding = 0 }:getSize().h
    local s = math.floor(math.min(w, h - text_h) * 0.86)
    if s < px(16) then return false end
    local max_w = math.max(w, (slot_w or w) - px(4))
    local img = tabFaceClass():new{
        width = w, height = h, menu = ib.menu, index = index, orig = ib.image,
        icon = IconWidget:new{ file = UI.path .. "/icons/lm-" .. name .. ".svg", width = s, height = s,
            alpha = true, original_in_nightmode = false },
        label = TextWidget:new{ text = label, face = face, padding = 0, max_width = max_w,
            fgcolor = hex(Tok.COLOR.text2) },
        label_on = TextWidget:new{ text = label, face = face, bold = true, padding = 0, max_width = max_w,
            fgcolor = hex(Tok.COLOR.ink) },
    }
    ib.image = img
    ib.horizontal_group[2] = img
    return true
end

--- Put a LibriMela icon in a KOReader IconButton (same size, same button:
-- tap, hold and highlight stay the button's). False when the button is not
-- built as expected (KOReader's icon stays).
function TMR.swapIcon(ib, name)
    if not (name and ib and ib.horizontal_group and ib.image and ib.horizontal_group[2] == ib.image) then
        return false
    end
    local IconWidget = req("ui/widget/iconwidget")
    local UI = req("librimela/ui")
    local size = ib.image:getSize()
    local img = IconWidget:new{
        file = UI.path .. "/icons/lm-" .. name .. ".svg",
        width = ib.width or size.w, height = ib.height or size.h, alpha = true,
        original_in_nightmode = false,
    }
    ib.image = img
    ib.horizontal_group[2] = img
    return true
end

--- The tab bar: no boxes around the current tab, LibriMela icons, underline.
function TMR.restyleBar(menu)
    local bar = menu and menu.bar
    if not bar then return end
    for _, sep in ipairs(bar.icon_seps or {}) do sep.style = "none" end
    if bar._lm_restyled then return end
    local frame = bar[1]
    local vg = frame and frame[1]
    if not (vg and vg[2] and vg[2] == bar.bar_sep and bar.bar_sep.dimen) then
        error("tab bar: unknown layout")
    end
    local drawer = false
    for _, tab in ipairs(menu.tab_item_table or {}) do
        if tab._lm_reader_tab then drawer = true end
    end
    local in_reader = drawer or TMR.inReader()
    local icons = bar.icon_widgets or {}
    local slot_w = #icons > 0 and math.floor((bar.width or 0) / #icons) or 0
    for i, ib in ipairs(icons) do
        local tab = menu.tab_item_table and menu.tab_item_table[i]
        -- the drawer's tab already shows LibriMela's library icon
        local name = tab and (tab._lm_reader_tab and "library" or TMR.icon(tab.icon, drawer))
        if not TMR.faceButton(ib, name, TMR.label(tab, in_reader), i, slot_w) and not (tab and tab._lm_reader_tab) then
            TMR.swapIcon(ib, name)
        end
    end
    -- D98: at least the accent bar's thickness plus the rule (the orange line must read)
    vg[2] = tabLineClass():new{ bar = bar, width = bar.bar_sep.dimen.w,
        height = math.max(bar.bar_sep.dimen.h, px(req("librimela/ui").len("accent_bar") + 1)) }
    bar._lm_restyled = true
end

-- the new inside of one TouchMenuItem frame (nil: leave this row as it is)
local function buildRow(tmi)
    local frame = tmi.item_frame
    local hg = frame and frame[1]
    local col, tw = hg and hg[1], hg and hg[2]
    local mark = col and col[1]
    if not (tmi.item and mark and tw and col.dimen and tw.text ~= nil and tmi.dimen) then
        error("menu row: unknown layout")
    end
    local Geom = req("ui/geometry")
    local Size = req("ui/size")
    local HorizontalGroup = req("ui/widget/horizontalgroup")
    local HorizontalSpan = req("ui/widget/horizontalspan")
    local CenterContainer = req("ui/widget/container/centercontainer")
    local LeftContainer = req("ui/widget/container/leftcontainer")
    local RightContainer = req("ui/widget/container/rightcontainer")
    local OverlapGroup = req("ui/widget/overlapgroup")
    local FrameContainer = req("ui/widget/container/framecontainer")
    local TextWidget = req("ui/widget/textwidget")
    local UI = req("librimela/ui")

    local item = tmi.item
    local k = TMR.kind(item, { enabled = mark.enabled, checkable = mark.checkable, checked = mark.checked })
    local inner_w = tmi.dimen.w - 2 * (frame.padding or Size.padding.default)
    -- the height of KOReader's own content: the row's UnderlineContainer paints
    -- its (white, unfocused) underline right below it, so a taller content
    -- would push that line over the separator under the row
    local h = hg:getSize().h
    local left_w = col.dimen.w
    local fg = k.enabled and TMR.COLOR.ink or TMR.COLOR.text_off

    local left
    if k.left == "tick" and k.checked then
        left = UI.text("✓", 20, { bold = true, color = fg })
    elseif k.left == "box" then
        local s = px(22)
        left = FrameContainer:new{
            width = s, height = s, padding = 0, margin = 0, radius = px(5),
            bordersize = px(2),
            color = hex(k.checked and fg or TMR.COLOR.box),
            background = hex(k.checked and fg or Tok.COLOR.surface),
            CenterContainer:new{ dimen = Geom:new{ w = s - 2 * px(2), h = s - 2 * px(2) },
                k.checked and UI.text("✓", 14, { bold = true, color = Tok.COLOR.surface }) or HorizontalSpan:new{ width = 0 } },
        }
    end

    local right
    if k.right == "switch" then
        right = UI.switch(k.checked)
    elseif k.right == "chevron" then
        right = UI.text("›", 24, { color = k.enabled and TMR.COLOR.chevron or TMR.COLOR.text_off })
    end
    local right_w = right and (right:getSize().w + px(12)) or 0

    local gap = px(6)
    local text_w = math.max(px(40), inner_w - left_w - gap - right_w)
    local label = k.sub and TMR.stripArrow(tw.text) or tw.text
    -- 4.12.0: «name: value» -> the value at the right, in grey (not for the font list)
    local value
    if not item.font_func then
        local n, v = TMR.splitValue(label)
        if n then
            value = TextWidget:new{ text = v, face = UI.face(18), padding = 0,
                max_width = math.floor(text_w * 0.45), fgcolor = hex(k.enabled and TMR.COLOR.number or TMR.COLOR.text_off) }
            label = n
            text_w = math.max(px(40), text_w - value:getSize().w - px(12))
        end
    end
    local text = TextWidget:new{
        text = label,
        -- font_func items (the font list) keep their own face, as in KOReader
        face = item.font_func and tw.face or UI.face(20),
        forced_baseline = tw.forced_baseline, forced_height = tw.forced_height,
        max_width = text_w, padding = 0,
        fgcolor = hex(fg),
    }

    local row = OverlapGroup:new{
        dimen = Geom:new{ w = inner_w, h = h },
        LeftContainer:new{ dimen = Geom:new{ w = inner_w, h = h }, HorizontalGroup:new{ align = "center",
            CenterContainer:new{ dimen = Geom:new{ w = left_w, h = h }, left or HorizontalSpan:new{ width = 0 } },
            HorizontalSpan:new{ width = gap },
            text,
        } },
    }
    if right then
        table.insert(row, RightContainer:new{ dimen = Geom:new{ w = inner_w - px(4), h = h }, right })
    end
    if value then
        table.insert(row, RightContainer:new{ dimen = Geom:new{ w = inner_w - px(4) - right_w, h = h }, value })
    end
    return row
end

-- line between rows: same height as KOReader's, hairline (or group line) inside
local function splitLine(menu, group)
    local Geom = req("ui/geometry")
    local Size = req("ui/size")
    local HorizontalGroup = req("ui/widget/horizontalgroup")
    local HorizontalSpan = req("ui/widget/horizontalspan")
    local LineWidget = req("ui/widget/linewidget")
    local VerticalGroup = req("ui/widget/verticalgroup")
    local VerticalSpan = req("ui/widget/verticalspan")
    local h = menu.split_height or Size.line.medium
    local w = menu.item_width or menu.width
    local indent = group and Size.span.horizontal_default or (menu._lm_text_x or Size.span.horizontal_default)
    local lh = group and h or math.max(1, math.floor(h / 2))
    local line = HorizontalGroup:new{
        HorizontalSpan:new{ width = indent },
        LineWidget:new{ background = hex(group and TMR.COLOR.group or TMR.COLOR.hair),
            dimen = Geom:new{ w = w - indent - Size.span.horizontal_default, h = lh } },
    }
    if lh == h then return line end
    return VerticalGroup:new{ align = "left", line, VerticalSpan:new{ width = h - lh } }
end

--- Restyle the rows KOReader just built. All rows are built first, then
-- swapped: an error leaves the page as KOReader drew it.
function TMR.restyle(menu)
    TMR.restyleBar(menu)
    local BD = req("ui/bidi")
    if BD.mirroredUILayout() then return end
    local group = menu.item_group
    if not group then return end
    local rows, splits = {}, {}
    for i, w in ipairs(group) do
        if type(w) == "table" and w.item_frame and w.item and not w._lm_restyled then
            table.insert(rows, { tmi = w, inner = buildRow(w) })
            if not menu._lm_text_x then
                local col = w.item_frame[1][1]
                menu._lm_text_x = (w.item_frame.padding or 0) + col.dimen.w + px(6)
            end
        elseif w == menu.split_line or w == menu.split_span then
            splits[#splits + 1] = { i = i, group = (w == menu.split_line) }
        end
    end
    for _, r in ipairs(rows) do
        r.tmi.item_frame[1] = r.inner
        r.tmi._lm_restyled = true
    end
    if #rows > 0 then
        menu._lm_split = menu._lm_split or splitLine(menu, true)
        menu._lm_hair = menu._lm_hair or splitLine(menu, false)
        for _, s in ipairs(splits) do
            group[s.i] = s.group and menu._lm_split or menu._lm_hair
        end
        -- updateItems already measured the group (getSize caches each child's
        -- x offset: KOReader's empty span was 0 wide, so centred): measure again.
        -- Same heights, so the menu size it computed stays right.
        if type(group.resetLayout) == "function" then group:resetLayout() end
    end
    TMR.restyleFrame(menu)
end

--- The menu's outer border. Shared with the drawer tab of reader_tab.lua.
-- 4.14.4 (screen tour on the Kindle copy, 16/12/2026): a grey hairline ended the menu
-- over the page, against the new style (D98: what hangs from the top ends on the heavy
-- black rule, as the sheets and the screen titles). KOReader's border goes white (its
-- size, and so the menu's height and refresh area, stay as KOReader computed them) and
-- a heavy black rule is drawn at the bottom, inside the frame.
function TMR.heavyBottom(frame, h, color)
    local orig = frame.paintTo
    -- 4.14.8 (review of the 4.14.6 code, 6): at the first error, KOReader's menu frame
    frame.paintTo = req("librimela/hooks").guardPaint(function(f, bb, x, y)
        orig(f, bb, x, y)
        local okS, size = pcall(f.getSize, f)
        if okS and size and size.h > h then bb:paintRect(x, y + size.h - h, size.w, h, color) end
    end, orig, "top menu rule")
end

function TMR.restyleFrame(menu)
    if menu and menu.menu_frame and not menu._lm_frame then
        local frame = menu.menu_frame
        frame.color = hex(Tok.COLOR.surface)
        if type(frame.paintTo) == "function" then
            TMR.heavyBottom(frame, px(Tok.LENGTH.rule_heavy), hex(TMR.COLOR.ink))
        end
        menu._lm_frame = true
    end
end

--------------------------------------------------------------------------
-- Indice (ReaderToc) and Segnalibri (ReaderBookmark): KOReader's Menu
--------------------------------------------------------------------------
-- Both lists are KOReader's Menu widget, created inside ReaderToc:onShowToc and
-- ReaderBookmark:onShowBookmark. While one of those runs, TMR._list says which
-- list it is; Menu:init then gets LibriMela's look through the Menu's own
-- options (title face, line colours, line under the title) and LibriMela icons
-- in its title bar. Rows, numbers, expand/collapse, paging, the left menu
-- (settings of the list) and every action stay KOReader's.

--- Line between rows: a hairline where KOReader draws a dark line (bookmarks
-- with "Show separator between items") or none at all (table of contents);
-- bookmarks with the separator turned off keep none (the user's choice).
-- current: "dark" | "white" | other. Returns "hair" or nil (unchanged).
function TMR.listLine(kind, current)
    if current == "dark" then return "hair" end
    if current == "white" and kind == "toc" then return "hair" end
    return nil
end

local function colorName(c)
    local Blitbuffer = req("ffi/blitbuffer")
    if c == Blitbuffer.COLOR_DARK_GRAY then return "dark" end
    if c == Blitbuffer.COLOR_WHITE then return "white" end
    return nil
end

--- Before Menu:init: the Menu's own options.
function TMR.prepareList(m, kind)
    if TMR.listLine(kind, colorName(m.line_color)) then m.line_color = hex(TMR.COLOR.tab_rule) end
    m.with_bottom_line = true
    m.bottom_line_color = hex(TMR.COLOR.tab_rule)
    local okW, W = pcall(require, "librimela/standalone/widgets")
    if okW and W.serifFace then m.title_face = W.serifFace(28, true) end -- 4.12.0: as the screens
    m._lm_list = kind
end

--- LM-129 (4.8.2): a long title of a KOReader list (the folder chooser's «Premi a
-- lungo sul nome della cartella per sceglierla») goes on two lines instead of
-- being cut with «…»: TitleBar's own title_multilines, which wraps only when the
-- title does not fit. Not when the caller chose (multilines, shrink, own bar).
function TMR.prepareTitle(m)
    if type(m) ~= "table" or type(m.title) ~= "string" or m.title == "" then return false end
    if rawget(m, "title_multilines") ~= nil or m.title_shrink_font_to_fit or m.custom_title_bar then return false end
    m.title_multilines = true
    return true
end

--- After Menu:init: LibriMela icons in the title bar.
function TMR.finishList(m)
    local tb = m.title_bar
    if not tb then return end
    if m.title_bar_left_icon == "appbar.menu" then TMR.swapIcon(tb.left_button, "menu") end
    TMR.swapIcon(tb.right_button, "close")
end

--- D4.10: the parts of one KOReader MenuItem that LibriMela may recolour, found
-- in the widget tree MenuItem:init builds (menu.lua): the "mandatory" text on
-- the right (page number) and, when the ToC shows dot leaders, the dots before
-- it. Both are TextWidgets, which take fgcolor at paint time: changing it keeps
-- faces, sizes and positions exactly KOReader's. Returns nil when the tree is
-- not the expected one (another KOReader version): the row stays as it is.
function TMR.itemParts(item)
    local uc = item and item._underline_container
    local ov = uc and uc[1] and uc[1][1]
    local right = ov and ov[3] and ov[3][1]
    if type(right) ~= "table" then return nil end
    local dots, number = nil, right
    if type(right[1]) == "table" and type(right[1].text) == "string"
            and right[1].text:match("^%.+$") and type(right[3]) == "table" then
        dots, number = right[1], right[3]
    end
    if type(number.text) ~= "string" then return nil end
    return { dots = dots, number = number }
end

--- Colours of one row: dot leaders light grey (less ink between title and
-- number); in the table of contents the page numbers of the other chapters
-- dark grey and the current chapter's (bold, KOReader's mark) black. In the
-- bookmarks KOReader's own grey for the pages after the current one stays:
-- it carries meaning there. Returns true when something changed.
function TMR.listItemColors(kind, item)
    local parts = TMR.itemParts(item)
    if not parts then return false end
    if parts.dots then parts.dots.fgcolor = hex(TMR.COLOR.group) end
    if kind == "toc" and parts.number.text ~= "" and not item.bold then
        parts.number.fgcolor = hex(TMR.COLOR.number)
    end
    return true
end

function TMR.restyleListItems(menu)
    local kind = rawget(menu, "_lm_list")
    if not (kind == "toc" or kind == "bookmarks") then return 0 end
    local n = 0
    for _, item in ipairs(menu.item_group or {}) do
        if TMR.listItemColors(kind, item) then n = n + 1 end
    end
    return n
end

--------------------------------------------------------------------------
-- Hook (class level, once; reversible)
--------------------------------------------------------------------------
TMR._hooks = nil -- { { Class, name, original, ours }, ... } while installed
TMR._list = nil  -- "toc" | "bookmarks" | "collection" | "collections" while that list is being created

local function hook(Class, name, make) return require("librimela/hooks").hook(TMR._hooks, Class, name, make) end

--- Width the clock can use without covering anything: a third of the footer minus
-- the span after it (touchmenu.lua: footer_width * 0.33, HorizontalSpan
-- horizontal_default); with one page the centre ("‹ Pagina 1 di 2 ›") is empty and
-- the clock may use it too. nil when the menu has no width (not laid out yet).
function TMR.footerSlot(menu)
    local w = type(menu.width) == "number" and menu.width or 0
    local fw = w - 2 * (tonumber(menu.padding) or 0)
    if fw <= 0 then return nil end
    local okS, Size = pcall(require, "ui/size")
    local span = okS and type(Size) == "table" and Size.span and tonumber(Size.span.horizontal_default) or 0
    local cols = (tonumber(menu.page_num) or 1) > 1 and 0.33 or 0.66
    return math.floor(fw * cols) - span
end

--- D4.10: the clock at the bottom right of the menu with the text of the Home and
-- Library status bar ("22:35  ·  Wi-Fi connesso  ·  80%"); the time_info button (tap =
-- date, hold = battery statistics) stays KOReader's.
function TMR.statusFooter(menu)
    local ti = menu and menu.time_info
    if not (ti and type(ti.setText) == "function") then return false end
    local left, right = require("librimela/standalone/widgets").statusText()
    if not left then return false end
    -- 4.1.0: KOReader gives the clock a third of the footer (RightContainer); the
    -- longer text ran over "‹ Pagina 1 di 2 ›" and hid its right arrow. Shorten it
    -- until it fits: without "Wi-Fi", then the time alone.
    local texts = { left }
    if right and right ~= "" then
        local battery = right:match("([^·%s]+%%)%s*$")
        table.insert(texts, 1, left .. "  ·  " .. right)
        if battery and battery ~= right then table.insert(texts, 2, left .. "  ·  " .. battery) end
    end
    local avail = TMR.footerSlot(menu)
    for i, t in ipairs(texts) do
        ti:setText(t)
        if not avail or i == #texts or type(ti.getSize) ~= "function" or ti:getSize().w <= avail then break end
    end
    -- the footer groups cache their size: measure them again
    if menu.device_info and menu.device_info.resetLayout then menu.device_info:resetLayout() end
    if menu.footer and menu.footer.resetLayout then menu.footer:resetLayout() end
    return true
end

--- Install the hooks (once): TouchMenu always; Menu, ReaderToc, ReaderBookmark
-- when given or loadable (reader). Tests pass their own classes.
local installAll

-- D4.11: all or nothing; an error half-way puts back every method already hooked.
function TMR.install(TM, classes)
    if TMR._hooks then return true end
    TM = TM or require("ui/widget/touchmenu")
    if type(TM.updateItems) ~= "function" then return false end
    TMR._hooks = {}
    local ok, err = pcall(installAll, TM, classes)
    if ok then return true end
    TMR.uninstall()
    logger.warn("LibriMela menus: not installed, KOReader's look kept:", err)
    return false
end

installAll = function(TM, classes)
    hook(TM, "updateItems", function(orig) return function(self, ...)
        local r = orig(self, ...)
        -- the reader drawer (reader_tab) draws its own panel: only the bar there
        local t = self.item_table
        if t and (t._lm_reader_tab or #t > 0) and TMR.enabled() then
            local fn = t._lm_reader_tab and TMR.restyleBar or TMR.restyle
            local ok, err = pcall(fn, self)
            if not ok then logger.warn("LibriMela top menu: KOReader's rows kept:", err) end
            local okF, errF = pcall(TMR.statusFooter, self)
            if not okF then logger.warn("LibriMela top menu: KOReader's clock kept:", errF) end
        end
        return r
    end end)

    if classes == nil then
        classes = {}
        for k, path in pairs({ Menu = "ui/widget/menu", Toc = "apps/reader/modules/readertoc",
                               Bookmark = "apps/reader/modules/readerbookmark",
                               Collection = "apps/filemanager/filemanagercollection" }) do
            local ok, C = pcall(require, path)
            if ok and type(C) == "table" then classes[k] = C end
        end
    end
    if classes.Menu then
        hook(classes.Menu, "init", function(orig) return function(self, ...)
            local kind = TMR._list
            if kind and TMR.enabled() then
                local ok, err = pcall(TMR.prepareList, self, kind)
                if not ok then logger.warn("LibriMela lists: KOReader's look kept:", err) end
            end
            if TMR.enabled() then pcall(TMR.prepareTitle, self) end
            local r = orig(self, ...)
            if rawget(self, "_lm_list") then
                local ok, err = pcall(TMR.finishList, self)
                if not ok then logger.warn("LibriMela lists: KOReader's icons kept:", err) end
            end
            return r
        end end)
        -- D4.10: each page of rows of the ToC and bookmark lists (rows are built anew
        -- on every page turn, expand/collapse and search)
        hook(classes.Menu, "updateItems", function(orig) return function(self, ...)
            local r = orig(self, ...)
            if rawget(self, "_lm_list") and TMR.enabled() then
                local ok, err = pcall(TMR.restyleListItems, self)
                if not ok then logger.warn("LibriMela lists: KOReader's colours kept:", err) end
            end
            return r
        end end)
        local function flagged(kind) return function(orig) return function(self, ...)
            local prev = TMR._list
            TMR._list = kind
            local ok, r = pcall(orig, self, ...)
            TMR._list = prev
            if not ok then error(r, 0) end
            return r
        end end end
        if classes.Toc then hook(classes.Toc, "onShowToc", flagged("toc")) end
        if classes.Bookmark then hook(classes.Bookmark, "onShowBookmark", flagged("bookmarks")) end
        -- D4.9: collections (one collection, and the list of collections)
        if classes.Collection then
            hook(classes.Collection, "onShowColl", flagged("collection"))
            hook(classes.Collection, "onShowCollList", flagged("collections"))
        end
    end
    return true
end

--- Restore KOReader's methods (each only if nobody wrapped on top of ours).
function TMR.uninstall()
    if not TMR._hooks then return end
    require("librimela/hooks").unhook(TMR._hooks)
    TMR._hooks, TMR._list = nil, nil
end

function TMR.installed() return TMR._hooks ~= nil end

return TMR
