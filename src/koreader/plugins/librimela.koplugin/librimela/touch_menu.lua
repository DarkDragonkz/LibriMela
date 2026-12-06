--[[--
LibriMela 4 - KOReader's top menu (TouchMenu) redrawn (D4.7).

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
Switch: "Menu in alto ridisegnato" (setting menu_restyle), standalone only.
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

TMR.COLOR = { ink = "#000000", text_off = "#8C8C8C", chevron = "#6B6B6B",
              hair = "#E2E2E2", group = "#BDBDBD", tab_rule = "#D6D6D6", box = "#A8A8A8" }

--------------------------------------------------------------------------
-- Pure helpers (tested)
--------------------------------------------------------------------------

--- Is the restyle on? (standalone interface, setting not turned off)
function TMR.enabled()
    local okS, Settings = pcall(require, "librimela/settings")
    if not okS then return false end
    if not Settings.read("enabled") then return false end
    if Settings.read("menu_restyle") == false then return false end
    local okR, Router = pcall(require, "librimela/standalone/router")
    return okR and Router.isStandalone() or false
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
        local hair = math.max(1, math.floor(self.height / 3))
        bb:paintRect(x, y + self.height - hair, self.width, hair, hex(TMR.COLOR.tab_rule))
        -- KOReader keeps the current tab's place in bar_sep.empty_segments
        -- (updated by its own tab callbacks): underline it
        local sep = self.bar and self.bar.bar_sep
        local seg = sep and sep.empty_segments and sep.empty_segments[1]
        if seg and seg.e and seg.s and seg.e > seg.s then
            local inset = math.floor((seg.e - seg.s) / 5)
            bb:paintRect(x + seg.s + inset, y, seg.e - seg.s - 2 * inset, self.height, hex(TMR.COLOR.ink))
        end
    end
    return TabLine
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
    local IconWidget = req("ui/widget/iconwidget")
    local UI = req("librimela/ui")
    local drawer = false
    for _, tab in ipairs(menu.tab_item_table or {}) do
        if tab._lm_reader_tab then drawer = true end
    end
    for i, ib in ipairs(bar.icon_widgets or {}) do
        local tab = menu.tab_item_table and menu.tab_item_table[i]
        local name = tab and TMR.icon(tab.icon, drawer)
        if name and ib.horizontal_group and ib.image and ib.horizontal_group[2] == ib.image then
            local img = IconWidget:new{
                file = UI.path .. "/icons/lm-" .. name .. ".svg",
                width = ib.width, height = ib.height, alpha = true,
                original_in_nightmode = false,
            }
            ib.image = img
            ib.horizontal_group[2] = img
        end
    end
    vg[2] = tabLineClass():new{ bar = bar, width = bar.bar_sep.dimen.w, height = bar.bar_sep.dimen.h }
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
            background = hex(k.checked and fg or "#FFFFFF"),
            CenterContainer:new{ dimen = Geom:new{ w = s - 2 * px(2), h = s - 2 * px(2) },
                k.checked and UI.text("✓", 14, { bold = true, color = "#FFFFFF" }) or HorizontalSpan:new{ width = 0 } },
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
    if menu.menu_frame and not menu._lm_frame then
        menu.menu_frame.color = hex(TMR.COLOR.group)
        menu._lm_frame = true
    end
end

--------------------------------------------------------------------------
-- Hook (class level, once; reversible)
--------------------------------------------------------------------------
TMR._orig, TMR._mine, TMR._class = nil, nil, nil

function TMR.install(TM)
    if TMR._orig then return true end
    TM = TM or require("ui/widget/touchmenu")
    if type(TM.updateItems) ~= "function" then return false end
    local orig = TM.updateItems
    TMR._orig, TMR._class = orig, TM
    TMR._mine = function(self, ...)
        local r = orig(self, ...)
        -- the reader drawer (reader_tab) draws its own panel: only the bar there
        local t = self.item_table
        if t and (t._lm_reader_tab or #t > 0) and TMR.enabled() then
            local fn = t._lm_reader_tab and TMR.restyleBar or TMR.restyle
            local ok, err = pcall(fn, self)
            if not ok then logger.warn("LibriMela top menu: KOReader's rows kept:", err) end
        end
        return r
    end
    TM.updateItems = TMR._mine
    return true
end

--- Restore KOReader's method (only if nobody wrapped on top of ours).
function TMR.uninstall()
    if not TMR._orig then return end
    if TMR._class.updateItems == TMR._mine then TMR._class.updateItems = TMR._orig end
    TMR._orig, TMR._mine, TMR._class = nil, nil, nil
end

function TMR.installed() return TMR._orig ~= nil end

return TMR
