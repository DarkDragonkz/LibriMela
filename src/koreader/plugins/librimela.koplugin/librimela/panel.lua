--[[
LibriMela - "Temi e impostazioni" (screen D of the approved mockups).

As the sheet of Apple Books on iOS 26:
  ✕  Temi e impostazioni
  [ A | A ]  [ ☀ | ☾ ]            text size · day / night look
  ☼ ───────●────── ☀             brightness   (+ warmth on Colorsoft)
  [Originale][Scuro][Stampato]     the six themes, "Aa" in their font,
  [Nitido][Rilassante][Focaliz.]   * = customised
  [ ⚙ Personalizza ]               -> librimela/personalize.lua
Comics, manga and PDF keep their own rows below the themes (reading
direction, zoom, page/scroll, contrast, colour, night colours, status bar,
Tascabile chapters), built from the same kit (librimela/ui.lua).

Native KOReader calls: ChangeSize (A−/A+), powerd:setIntensity/setWarmth
(frontlight, as FrontLightWidget), SetNightMode (via librimela/themes),
ShowConfigMenu. E-Ink: one "ui" refresh when shown or rebuilt.
--]]
local Blitbuffer = require("ffi/blitbuffer")
local BottomContainer = require("ui/widget/container/bottomcontainer")
local Device = require("device")
local Event = require("ui/event")
local FrameContainer = require("ui/widget/container/framecontainer")
local Geom = require("ui/geometry")
local GestureRange = require("ui/gesturerange")
local HorizontalGroup = require("ui/widget/horizontalgroup")
local HorizontalSpan = require("ui/widget/horizontalspan")
local InputContainer = require("ui/widget/container/inputcontainer")
local LeftContainer = require("ui/widget/container/leftcontainer")
local OverlapGroup = require("ui/widget/overlapgroup")
local RightContainer = require("ui/widget/container/rightcontainer")
local TextBoxWidget = require("ui/widget/textboxwidget")
local UIManager = require("ui/uimanager")
local VerticalGroup = require("ui/widget/verticalgroup")
local VerticalSpan = require("ui/widget/verticalspan")
local Comics = require("librimela/comics")
local Settings = require("librimela/settings")
local Themes = require("librimela/themes")
local UI = require("librimela/ui")
local Tok = require("librimela/tokens")
local Screen = Device.screen

local Panel = InputContainer:extend{
    plugin = nil,
    width = nil,
}

local function powerd()
    if not (Device.hasFrontlight and Device:hasFrontlight()) then return nil end
    return Device:getPowerDevice()
end

local function hasWarmth()
    return Device.hasNaturalLight ~= nil and Device:hasNaturalLight()
end

--- Font file for a theme tile: its own font, a serif for serif themes.
local function tileFace(t)
    if t.tile.sans then return nil end
    local ok, Typo = pcall(require, "librimela/typography")
    if not ok then return nil end
    return Typo.fontFile(t.font or "Literata")
end

function Panel:init()
    local ui = self.plugin.ui
    self.is_cre = Themes.isCre(ui)
    local sw, sh = Screen:getWidth(), Screen:getHeight()
    -- 4.12.0 (reader mockups): as wide as the screen, under a straight heavy rule
    self.width = sw
    local pad = UI.px(UI.SIZE.pad)
    local rule_h = UI.px(Tok.LENGTH.rule_heavy)
    local inner_w = self.width - 2 * pad
    local gap = UI.px(12)
    local night = Screen.night_mode and true or false
    local current_id = Themes.currentId()

    local rows = VerticalGroup:new{ align = "left" }
    local function add(w, space)
        table.insert(rows, w)
        table.insert(rows, VerticalSpan:new{ width = space or UI.px(16) })
    end

    -- Temi e impostazioni ........ FINE (4.12.0: «FINE» in capitals, as every sheet)
    local head_h = UI.px(48)
    local okW, W = pcall(require, "librimela/standalone/widgets")
    local done = okW and type(W) == "table" and W.capsText and W.capsText("Fine", Tok.FONT_SIZE.label + 1)
        or UI.text("FINE", 15, { bold = true })
    add(OverlapGroup:new{ dimen = Geom:new{ w = inner_w, h = head_h },
        LeftContainer:new{ dimen = Geom:new{ w = inner_w, h = head_h },
            UI.text("Temi e impostazioni", nil, { bold = true, face = UI.titleFace(21), -- D98: serif title
                max_width = inner_w - UI.px(100) }) },
        RightContainer:new{ dimen = Geom:new{ w = inner_w, h = head_h },
            UI.Tap:new{ name = "close", callback = function() self:close() end,
                RightContainer:new{ dimen = Geom:new{ w = UI.px(88), h = head_h }, done } } },
    }, UI.px(10))

    -- [ A | A ]  [ ☀ | ☾ ]
    local day_night = {
        { icon = "sun", name = "day", selected = not night, callback = function() self:setNight(false) end },
        { icon = "moon", name = "night", selected = night, callback = function() self:setNight(true) end },
    }
    if self.is_cre then
        local w_size = math.floor((inner_w - gap) * 0.58)
        add(HorizontalGroup:new{
            align = "center",
            UI.segmented{ width = w_size, items = {
                { text = "A", size = 15, name = "size_down", callback = function() self:fontSize(-1) end },
                { text = "A", size = 22, name = "size_up", callback = function() self:fontSize(1) end },
            } },
            HorizontalSpan:new{ width = gap },
            UI.segmented{ width = inner_w - gap - w_size, items = day_night },
        })
    else
        add(UI.segmented{ width = inner_w, items = day_night })
    end

    -- light sliders (KOReader's own power device, like the frontlight dialog)
    local pd = powerd()
    if pd then
        local fl_min, fl_max = pd.fl_min or 0, pd.fl_max or 24
        add(UI.slider{
            width = inner_w, name = "brightness", min = fl_min, max = fl_max, step = 1,
            value = pd:frontlightIntensity() or fl_min,
            left_icon = "sun-low", right_icon = "sun",
            on_change = function(v)
                pd:setIntensity(v) -- 0 = off (the HW layer updates the on/off state)
                -- as KOReader's light dialog: remember on/off for resume (Kobo, reMarkable…)
                if pd.updateResumeFrontlightState then pd:updateResumeFrontlightState() end
                self:rebuild()
            end,
        }, UI.px(8))
        if hasWarmth() then
            -- native steps (Colorsoft: 0-24), like KOReader's light dialog: with steps of
            -- 5 on the 0-100 scale some of the 25 levels could not be reached
            local nat_max = pd.fl_warmth_max or 100
            local function native(ko) return pd.toNativeWarmth and pd:toNativeWarmth(ko) or ko end
            local function ko(nat) return pd.fromNativeWarmth and pd:fromNativeWarmth(nat) or nat end
            add(UI.slider{
                width = inner_w, name = "warmth", min = 0, max = nat_max, step = nat_max <= 50 and 1 or 5,
                value = native(pd:frontlightWarmth() or 0),
                left_icon = "cool", right_icon = "warm", fill = Tok.COLOR.text3,
                on_change = function(v)
                    pd:setWarmth(ko(v))
                    local set = pd:frontlightWarmth() -- KOReader scale 0-100, as stored
                    if Themes.current().warm then Settings.save("warm_value", set); Settings.flush() end
                    self:rebuild()
                end,
            })
        else
            table.insert(rows, VerticalSpan:new{ width = UI.px(8) })
        end
    end

    -- the six themes, 3 x 2 (books only: in comics they don't change the page,
    -- and without them the comic rows fit on the screen)
    if self.is_cre then
    local tile_w = math.floor((inner_w - 2 * gap) / 3)
    local tile_h = UI.px(88)
    local grid = VerticalGroup:new{ align = "left" }
    for r = 0, 1 do
        local line = HorizontalGroup:new{ align = "top" }
        for c = 1, 3 do
            local t = Themes.byId(Themes.PANEL_ORDER[r * 3 + c])
            local tile_bg, tile_fg = t.tile.bg, t.tile.fg
            if night then -- the screen is inverted: pre-invert so the tile shows its night look
                tile_bg, tile_fg = Themes.invertHex(t.night.bg), Themes.invertHex(t.night.fg)
            end
            table.insert(line, UI.themeTile{
                width = tile_w, height = tile_h,
                name = t.name, name_id = "theme_" .. t.id,
                bg = tile_bg, fg = tile_fg,
                face = tileFace(t), bold = t.tile.bold,
                selected = t.id == current_id, custom = Themes.isCustomized(t.id),
                callback = function() self:selectTheme(t.id) end,
            })
            if c < 3 then table.insert(line, HorizontalSpan:new{ width = gap }) end
        end
        table.insert(grid, line)
        if r == 0 then table.insert(grid, VerticalSpan:new{ width = gap }) end
    end
    add(grid)
    end

    if self.is_cre then
        add(UI.pill{ width = inner_w, name = "personalize", label = "Personalizza", icon = "gear",
            callback = function() self:personalize() end }, 0)
    else
        table.insert(rows, TextBoxWidget:new{
            -- 14/12/2026: one line (it fits better); the night row explains itself
            text = "Fumetti e PDF: la pagina resta com'è; ☾ scurisce i menu.",
            face = UI.face(13), width = inner_w, alignment = "center",
            fgcolor = Blitbuffer.colorFromString(UI.COLOR.text2),
            bgcolor = Blitbuffer.COLOR_WHITE, -- the panel's own white (4.12.0)
        })
        table.insert(rows, VerticalSpan:new{ width = UI.px(14) })
        self:addComicRows(rows, inner_w)
    end

    -- 14/12/2026: taller than the screen (a comic at night, with a chapter of Tascabile,
    -- «Correzione colori» and «Questo libro»): the title stays, the rest scrolls, as in
    -- KOReader's ButtonDialog. Before, the top of the panel (✕ and title) went off screen.
    local top_room = UI.px(60) -- the page stays visible above the panel
    local content, pad_right = Panel.fit(rows, sh - top_room - rule_h - UI.px(8) - pad, self), pad
    if content ~= rows then pad_right = math.max(0, pad - content.scrollbar_w) end
    self.frame = FrameContainer:new{ background = Blitbuffer.COLOR_WHITE, bordersize = 0, padding = 0, margin = 0,
        VerticalGroup:new{ align = "left",
            UI.Block:new{ width = sw, height = rule_h, color = "ink" },
            FrameContainer:new{
                background = Blitbuffer.COLOR_WHITE, bordersize = 0, margin = 0,
                padding = pad, padding_top = UI.px(8), padding_right = pad_right,
                width = sw,
                content,
            } } }
    self[1] = BottomContainer:new{
        dimen = Geom:new{ x = 0, y = 0, w = sw, h = sh },
        self.frame,
    }
    self.ges_events = {
        TapClose = { GestureRange:new{ ges = "tap", range = Geom:new{ x = 0, y = 0, w = sw, h = sh } } },
    }
    if Device:hasKeys() then
        self.key_events = { Close = { { Device.input.group.Back } } }
    end
end

--- `rows` as they are when they fit in `max_h`; else the title row (and its space)
-- above a ScrollableContainer with the rest (`scrollbar_w` set on the result).
function Panel.fit(rows, max_h, parent)
    if parent then parent._scroll, parent._scroll_max = nil, nil end
    local ok, size = pcall(function() return rows:getSize() end)
    if not ok or not size or size.h <= max_h or #rows < 3 then return rows end
    local okS, ScrollableContainer = pcall(require, "ui/widget/container/scrollablecontainer")
    if not okS or not ScrollableContainer then return rows end
    local head = VerticalGroup:new{ align = "left", rows[1], rows[2] }
    local body = VerticalGroup:new{ align = "left" }
    for i = 3, #rows do table.insert(body, rows[i]) end
    local sbw = ScrollableContainer.getScrollbarWidth and ScrollableContainer:getScrollbarWidth() or UI.px(8)
    local bh = max_h - head:getSize().h
    -- the box keeps its own buffer: the panel's grey under the rows (not white)
    local bg = FrameContainer:new{ padding = 0, margin = 0, bordersize = 0,
        background = Blitbuffer.COLOR_WHITE, body }
    local scroll = ScrollableContainer:new{
        dimen = Geom:new{ w = body:getSize().w + sbw, h = math.max(UI.px(100), bh) },
        show_parent = parent, bg }
    local out = VerticalGroup:new{ align = "left", head, scroll }
    out.scrollbar_w = sbw
    if parent then -- Panel:rebuild puts the rows back where they were
        parent._scroll, parent._scroll_max = scroll, math.max(0, body:getSize().h - scroll.dimen.h)
    end
    return out
end

--- Comics, manga and PDF: KOReader's own per-document options (librimela/comics).
function Panel:addComicRows(rows, inner_w)
    local ui = self.plugin.ui
    local function seg(items)
        table.insert(rows, UI.segmented{ width = inner_w, height = 46, items = items })
        table.insert(rows, VerticalSpan:new{ width = UI.px(10) })
    end
    local function opt(text, name, selected, cb)
        return { text = text, size = 15, name = name, selected = selected, callback = function() cb(); self:rebuild() end }
    end
    if Comics.tascabile(ui) then
        seg({
            { text = "◀  Capitolo", size = 15, name = "chapter_prev", callback = function() self:close(); Comics.chapter(ui, -1) end },
            { text = "Capitolo  ▶", size = 15, name = "chapter_next", callback = function() self:close(); Comics.chapter(ui, 1) end },
        })
    end
    local rtl = Comics.isRtl(ui)
    seg({
        opt("Sinistra → destra", "rtl_off", not rtl, function() Comics.setRtl(ui, false) end),
        opt("Destra → sinistra", "rtl_on", rtl, function() Comics.setRtl(ui, true) end),
    })
    local zoom = Comics.zoomMode(ui)
    local zitems = {}
    for _, z in ipairs(Comics.ZOOM) do
        table.insert(zitems, opt(z.label, "zoom_" .. z.mode, zoom == z.mode, function() Comics.setZoom(ui, z.mode) end))
    end
    seg(zitems)
    local scroll = Comics.isScroll(ui)
    seg({
        opt("Una pagina", "view_page", not scroll, function() Comics.setScroll(ui, false) end),
        opt("Scorrimento", "view_scroll", scroll, function() Comics.setScroll(ui, true) end),
    })
    seg({
        opt("Contrasto −", "contrast_less", false, function() Comics.stepContrast(ui, -1) end),
        { text = string.format("%.1f", Comics.contrast(ui)), size = 15, name = "contrast_value" },
        opt("Contrasto +", "contrast_more", false, function() Comics.stepContrast(ui, 1) end),
    })
    -- S-02 (14/12/2026, choice of the user): «Correzione colori» and «Questo libro» take the
    -- place of «Colori normali / Colori pieni», which gave the book to "colours set by hand"
    -- without a word. The same settings as in the menu (LibriMela › Schermo e refresh).
    local plugin = self.plugin
    if Comics.canFullColor() and type(plugin.setColorFix) == "function" then
        local ColorFix = require("librimela/colorfix")
        local level = ColorFix.level()
        local function caption(text)
            table.insert(rows, UI.text(text, 14, { color = Tok.COLOR.text2 }))
            table.insert(rows, VerticalSpan:new{ width = UI.px(4) })
        end
        caption("Correzione colori")
        local litems = {}
        for _, l in ipairs(ColorFix.LEVELS) do
            table.insert(litems, opt(l.name, "cf_" .. l.id, level == l.id, function() plugin:setColorFix(l.id) end))
        end
        seg(litems)
        if level ~= "off" then
            local hand = ColorFix.handChosen(ui)
            local mode = ColorFix.bookMode(ui)
            caption(hand and "Questo libro: colori scelti a mano" or "Questo libro")
            local bitems = {}
            for _, b in ipairs(plugin.COLOR_BOOK or {}) do
                table.insert(bitems, opt(b.text, "book_" .. b.id, not hand and mode == b.id,
                    function() plugin:setColorBook(b.id) end))
            end
            seg(bitems)
        end
    end
    if Screen.night_mode then
        local real = Comics.nightColorsReal(ui)
        seg({
            opt("Notte: colori reali", "night_real", real, function() Comics.setNightColorsReal(ui, true) end),
            opt("Notte: invertito", "night_invert", not real, function() Comics.setNightColorsReal(ui, false) end),
        })
    end
    if Comics.isComicFile(ui) then
        local hidden = Comics.footerHidden()
        seg({
            opt("Senza barra", "footer_hide", hidden, function() Comics.setFooterHidden(ui, true) end),
            opt("Con barra di stato", "footer_show", not hidden, function() Comics.setFooterHidden(ui, false) end),
        })
    end
    table.insert(rows, UI.pill{ width = inner_w, name = "all_settings", label = "Tutte le impostazioni…", icon = "gear",
        callback = function() self:close(); ui:handleEvent(Event:new("ShowConfigMenu")) end })
end

--------------------------------------------------------------------------
-- Behaviour
--------------------------------------------------------------------------

function Panel:onShow()
    UIManager:setDirty(self, function() return "ui", self.frame.dimen end)
end

function Panel:onCloseWidget()
    UIManager:setDirty(nil, function() return "ui", self.frame.dimen end)
end

function Panel:close()
    UIManager:close(self)
end

function Panel:onClose()
    self:close()
    return true
end

function Panel:onTapClose(_, ges)
    if self.frame.dimen and ges and ges.pos and ges.pos:notIntersectWith(self.frame.dimen) then
        self:close()
    end
    return true
end

--- Rebuild in place (after a change) without closing. A panel that scrolls keeps
-- its rows where they were (review 4.10.37: each choice went back to the top).
function Panel:rebuild()
    local off = self._scroll and self._scroll.getScrolledOffset and self._scroll:getScrolledOffset()
    self:free()
    self:init()
    if off and self._scroll and self._scroll.setScrolledOffset then
        self._scroll:setScrolledOffset({ x = 0, y = math.min(off.y or 0, self._scroll_max or 0) })
    end
    UIManager:setDirty(self, "ui")
end

function Panel:selectTheme(id)
    Themes.select(self.plugin, id)
    UIManager:nextTick(function() self:rebuild() end)
end

function Panel:setNight(night)
    if (Screen.night_mode and true or false) == night then return end
    Themes.setAppearance(self.plugin, night)
    UIManager:nextTick(function() self:rebuild() end)
end

function Panel:fontSize(delta)
    self.plugin.ui:handleEvent(Event:new("ChangeSize", delta))
end

function Panel:personalize()
    self:close()
    local Personalize = require("librimela/personalize")
    UIManager:show(Personalize:new{ plugin = self.plugin, theme_id = Themes.currentId() })
end

return Panel
