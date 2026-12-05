--[[
LibriMela - "Aa" panel ("Temi e impostazioni").

A bottom sheet inspired by Apple Books' Themes & Settings panel:
  contents, bookmarks, "back" (location stack); font size A- / A+, font,
  8 theme swatches, Seppia warm-light level, brightness & warmth (KOReader's
  native light dialog), line spacing, margins, link to KOReader's full
  settings. For comics/manga/PDF: reading direction, zoom, page/scroll,
  contrast, full colour, night colours (librimela/comics) and, for a Tascabile
  chapter, previous/next chapter.

E-Ink rules followed: no animation, no shadow, no transparency, no blur;
one "ui" refresh when shown, one "full" flash after a theme change.
--]]
local Blitbuffer = require("ffi/blitbuffer")
local BottomContainer = require("ui/widget/container/bottomcontainer")
local ButtonDialog = require("ui/widget/buttondialog")
local ButtonTable = require("ui/widget/buttontable")
local CenterContainer = require("ui/widget/container/centercontainer")
local Device = require("device")
local Event = require("ui/event")
local Font = require("ui/font")
local FrameContainer = require("ui/widget/container/framecontainer")
local Geom = require("ui/geometry")
local GestureRange = require("ui/gesturerange")
local HorizontalGroup = require("ui/widget/horizontalgroup")
local HorizontalSpan = require("ui/widget/horizontalspan")
local InputContainer = require("ui/widget/container/inputcontainer")
local LineWidget = require("ui/widget/linewidget")
local Size = require("ui/size")
local TextBoxWidget = require("ui/widget/textboxwidget")
local TextWidget = require("ui/widget/textwidget")
local UIManager = require("ui/uimanager")
local VerticalGroup = require("ui/widget/verticalgroup")
local VerticalSpan = require("ui/widget/verticalspan")
local Comics = require("librimela/comics")
local Settings = require("librimela/settings")
local Themes = require("librimela/themes")
local Typo = require("librimela/typography")
local Screen = Device.screen

--------------------------------------------------------------------------
-- Swatch: a rounded tile painted with the theme colours ("Aa" + name)
--------------------------------------------------------------------------
local Swatch = InputContainer:extend{
    theme = nil,
    selected = false,
    tile_w = 0,
    tile_h = 0,
    callback = nil,
}

local function screenColor(hex)
    -- The whole framebuffer is inverted in night mode: pre-invert so the
    -- tile shows the real theme colour.
    if Screen.night_mode then hex = Themes.invertHex(hex) end
    return Blitbuffer.colorFromString(hex)
end

function Swatch:init()
    local bg, fg = Themes.visibleColors(self.theme)
    bg = self.theme.swatch or bg -- UI tile only: the page itself stays neutral
    -- FrameContainer sizes itself from its content: keep the outer size
    -- constant whatever the border width (selected tile = thicker border).
    local bs = self.selected and Size.border.thick * 2 or Size.border.thin
    local tile = FrameContainer:new{
        padding = 0,
        margin = 0,
        radius = Screen:scaleBySize(10),
        bordersize = bs,
        color = self.selected and Blitbuffer.COLOR_BLACK or Blitbuffer.COLOR_DARK_GRAY,
        background = screenColor(bg),
        CenterContainer:new{
            dimen = Geom:new{ w = self.tile_w - 2 * bs, h = self.tile_h - 2 * bs },
            TextWidget:new{
                text = "Aa",
                face = Font:getFace("cfont", 22),
                bold = self.theme.weight ~= nil,
                fgcolor = screenColor(fg),
                padding = 0,
            },
        },
    }
    local label = TextWidget:new{
        text = self.theme.name,
        face = Font:getFace("xx_smallinfofont"),
        bold = self.selected,
        max_width = self.tile_w, -- never wider than the tile: the row must fit the sheet
    }
    self[1] = VerticalGroup:new{
        align = "center",
        tile,
        VerticalSpan:new{ width = Size.padding.small },
        label,
    }
    self.ges_events = {
        TapSwatch = {
            GestureRange:new{
                ges = "tap",
                range = function() return self.dimen end,
            },
        },
    }
end

function Swatch:onTapSwatch()
    if self.callback then self.callback(self.theme.id) end
    return true
end

--------------------------------------------------------------------------
-- Panel
--------------------------------------------------------------------------
local Panel = InputContainer:extend{
    plugin = nil,
    width = nil,
}

-- Same values as the reading profiles (Compatto / Classico / Arioso).
Panel.LINE = { 105, 120, 130 }
Panel.MARGIN = { 20, 40, 55 }

local function title(text)
    return TextWidget:new{
        text = text,
        face = Font:getFace("smallinfofontbold"),
        bold = true,
    }
end

-- Wrapped to the panel width: a one-line TextWidget longer than the screen
-- made the whole sheet wider than the screen (cut on both sides, v2.2.0).
local function caption(text, width)
    return TextBoxWidget:new{
        text = text,
        face = Font:getFace("xx_smallinfofont"),
        fgcolor = Blitbuffer.COLOR_DARK_GRAY,
        width = width,
        alignment = "center",
    }
end

function Panel:init()
    local ui = self.plugin.ui
    self.is_cre = Themes.isCre(ui)
    local sw, sh = Screen:getWidth(), Screen:getHeight()
    self.width = math.floor(math.min(sw, sh) * 0.96)
    local inner_w = self.width - 2 * Size.padding.large - 2 * Size.border.window

    local current = Themes.current()
    local rows = VerticalGroup:new{ align = "left" }

    -- header
    table.insert(rows, HorizontalGroup:new{
        align = "center",
        title("Temi e impostazioni"),
    })
    table.insert(rows, VerticalSpan:new{ width = Size.padding.large })

    -- like Apple Books' reading controls: contents, bookmarks/highlights and
    -- "back to where I was" (KOReader's location stack, Dispatcher "previous_location")
    local stack = ui.link and ui.link.location_stack
    table.insert(rows, ButtonTable:new{
        width = inner_w,
        zero_sep = true,
        show_parent = self,
        buttons = {{
            { text = "☰  Indice", callback = function()
                self:close()
                ui:handleEvent(Event:new("ShowToc"))
            end },
            { text = "Segnalibri e note", callback = function()
                self:close()
                ui:handleEvent(Event:new("ShowBookmark"))
            end },
            { text = "↶  Indietro", enabled = type(stack) == "table" and #stack > 0, callback = function()
                self:close()
                ui:handleEvent(Event:new("GoBackLink", true))
            end },
        }},
    })
    table.insert(rows, VerticalSpan:new{ width = Size.padding.default })

    -- a Tascabile chapter: previous / next chapter of the series
    if not self.is_cre and Comics.tascabile(ui) then
        table.insert(rows, ButtonTable:new{
            width = inner_w,
            zero_sep = true,
            show_parent = self,
            buttons = {{
                { text = "◀  Capitolo precedente", callback = function() self:close(); Comics.chapter(ui, -1) end },
                { text = "Capitolo successivo  ▶", callback = function() self:close(); Comics.chapter(ui, 1) end },
            }},
        })
        table.insert(rows, VerticalSpan:new{ width = Size.padding.default })
    end

    -- font size + font (reflowable books only: PDF/comics have their own zoom)
    if self.is_cre then
        local font_name = (ui.font and ui.font.font_face) or "—"
        table.insert(rows, ButtonTable:new{
            width = inner_w,
            zero_sep = true,
            show_parent = self,
            buttons = {{
                { text = "A−", callback = function() self:fontSize(-1) end },
                { text = "A+", callback = function() self:fontSize(1) end },
                { text = font_name .. "  ›", callback = function() self:chooseFont() end },
            }},
        })
    end
    table.insert(rows, VerticalSpan:new{ width = Size.padding.large })

    -- theme swatches (2 rows x 4)
    local gap = Size.padding.large
    local tile_w = math.floor((inner_w - 3 * gap) / 4)
    local tile_h = math.floor(tile_w * 0.62)
    local function swatchRow(from, to)
        local hg = HorizontalGroup:new{ align = "top" }
        for i = from, to do
            local t = Themes.byId(Themes.PANEL_ORDER[i])
            if t then
                table.insert(hg, Swatch:new{
                    theme = t,
                    selected = (t.id == current.id),
                    tile_w = tile_w,
                    tile_h = tile_h,
                    callback = function(id) self:selectTheme(id) end,
                })
                if i < to then table.insert(hg, HorizontalSpan:new{ width = gap }) end
            end
        end
        return hg
    end
    local n = #Themes.PANEL_ORDER
    for first = 1, n, 4 do
        if first > 1 then table.insert(rows, VerticalSpan:new{ width = gap }) end
        table.insert(rows, swatchRow(first, math.min(first + 3, n)))
    end
    if not self.is_cre then
        table.insert(rows, VerticalSpan:new{ width = Size.padding.small })
        table.insert(rows, caption("Fumetti e PDF: i temi chiari non cambiano la pagina; Notte e Nero scuriscono i menu.", inner_w))
    end
    table.insert(rows, VerticalSpan:new{ width = Size.padding.large })

    -- Seppia: warm front-light level (only when it is the active theme)
    if current.warm and Themes.canWarm() then
        local lvl = tonumber(Settings.read("sepia_level")) or 3
        local dots = string.rep("●", lvl) .. string.rep("○", 5 - lvl)
        table.insert(rows, ButtonTable:new{
            width = inner_w,
            zero_sep = true,
            show_parent = self,
            buttons = {{
                { text = "Calore −", enabled = lvl > 1, callback = function() self:sepia(lvl - 1) end },
                { text = dots, enabled = false, callback = function() end },
                { text = "Calore +", enabled = lvl < 5, callback = function() self:sepia(lvl + 1) end },
            }},
        })
        table.insert(rows, VerticalSpan:new{ width = Size.padding.default })
    end

    -- light (brightness + warmth): KOReader's own dialog
    local light_row = {}
    if Device:hasFrontlight() then
        table.insert(light_row, {
            text = Device:hasNaturalLight() and "☀  Luminosità e calore" or "☀  Luminosità",
            callback = function()
                self:close()
                ui:handleEvent(Event:new("ShowFlDialog"))
            end,
        })
    end
    if #light_row > 0 then
        table.insert(rows, ButtonTable:new{ width = inner_w, zero_sep = true, show_parent = self, buttons = { light_row } })
        table.insert(rows, VerticalSpan:new{ width = Size.padding.default })
    end

    -- line spacing and margins (reflowable books only). The ✓ follows the
    -- value actually in use, by range, so profile values (e.g. 120 %, 40) count.
    if self.is_cre then
        table.insert(rows, LineWidget:new{
            background = Blitbuffer.COLOR_LIGHT_GRAY,
            dimen = Geom:new{ w = inner_w, h = Size.line.thin },
        })
        table.insert(rows, VerticalSpan:new{ width = Size.padding.default })
        local cfg = ui.document and ui.document.configurable or {}
        local ls = tonumber(cfg.line_spacing) or 100
        local hm = type(cfg.h_page_margins) == "table" and tonumber(cfg.h_page_margins[1]) or 10
        local function mark(on, s) return on and (s .. "  ✓") or s end
        table.insert(rows, ButtonTable:new{
            width = inner_w,
            zero_sep = true,
            show_parent = self,
            buttons = {
                {
                    { text = mark(ls < 110, "Interlinea stretta"), callback = function() self:lineSpace(Panel.LINE[1]) end },
                    { text = mark(ls >= 110 and ls < 128, "Normale"), callback = function() self:lineSpace(Panel.LINE[2]) end },
                    { text = mark(ls >= 128, "Ampia"), callback = function() self:lineSpace(Panel.LINE[3]) end },
                },
                {
                    { text = mark(hm < 30, "Margini stretti"), callback = function() self:margins(Panel.MARGIN[1]) end },
                    { text = mark(hm >= 30 and hm < 50, "Normali"), callback = function() self:margins(Panel.MARGIN[2]) end },
                    { text = mark(hm >= 50, "Ampi"), callback = function() self:margins(Panel.MARGIN[3]) end },
                },
                {
                    { text = "Profili tipografici…", callback = function() self:close(); self.plugin:showProfiles() end },
                    { text = "Tutte le impostazioni…", callback = function()
                        self:close()
                        ui:handleEvent(Event:new("ShowConfigMenu"))
                    end },
                },
            },
        })
    else
        self:addComicRows(rows, inner_w)
    end

    self.frame = FrameContainer:new{
        background = Blitbuffer.COLOR_WHITE,
        bordersize = Size.border.window,
        radius = Size.radius.window * 2,
        padding = Size.padding.large,
        padding_bottom = Size.padding.large * 2,
        rows,
    }
    self[1] = BottomContainer:new{
        dimen = Geom:new{ x = 0, y = 0, w = sw, h = sh },
        self.frame,
    }

    self.ges_events = {
        TapClose = {
            GestureRange:new{
                ges = "tap",
                range = Geom:new{ x = 0, y = 0, w = sw, h = sh },
            },
        },
    }
    if Device:hasKeys() then
        self.key_events = { Close = { { Device.input.group.Back } } }
    end
end

--- Comics, manga and PDF: KOReader's own per-document options (librimela/comics),
-- the ones Tascabile also prepares when it opens a chapter.
function Panel:addComicRows(rows, inner_w)
    local ui = self.plugin.ui
    local function mark(on, s) return on and (s .. "  ✓") or s end
    table.insert(rows, LineWidget:new{
        background = Blitbuffer.COLOR_LIGHT_GRAY,
        dimen = Geom:new{ w = inner_w, h = Size.line.thin },
    })
    table.insert(rows, VerticalSpan:new{ width = Size.padding.default })
    local rtl, scroll, zoom = Comics.isRtl(ui), Comics.isScroll(ui), Comics.zoomMode(ui)
    local zoom_row = {}
    for _, z in ipairs(Comics.ZOOM) do
        table.insert(zoom_row, { text = mark(zoom == z.mode, z.label), callback = function()
            Comics.setZoom(ui, z.mode); self:rebuild()
        end })
    end
    local buttons = {
        {
            { text = mark(not rtl, "Sinistra → destra"), callback = function() Comics.setRtl(ui, false); self:rebuild() end },
            { text = mark(rtl, "Destra → sinistra (manga)"), callback = function() Comics.setRtl(ui, true); self:rebuild() end },
        },
        zoom_row,
        {
            { text = mark(not scroll, "Una pagina"), callback = function() Comics.setScroll(ui, false); self:rebuild() end },
            { text = mark(scroll, "Scorrimento continuo"), callback = function() Comics.setScroll(ui, true); self:rebuild() end },
        },
        {
            { text = "Contrasto −", callback = function() Comics.stepContrast(ui, -1); self:rebuild() end },
            { text = string.format("%.1f", Comics.contrast(ui)), enabled = false, callback = function() end },
            { text = "Contrasto +", callback = function() Comics.stepContrast(ui, 1); self:rebuild() end },
        },
    }
    if Comics.canFullColor() then
        local full = Comics.isFullColor(ui)
        table.insert(buttons, {
            { text = mark(not full, "Colori normali"), callback = function() Comics.setFullColor(ui, false); self:rebuild() end },
            { text = mark(full, "Colori pieni"), callback = function() Comics.setFullColor(ui, true); self:rebuild() end },
        })
    end
    if Screen.night_mode then
        local real = Comics.nightColorsReal(ui)
        table.insert(buttons, {
            { text = mark(real, "Notte: colori reali"), callback = function() Comics.setNightColorsReal(ui, true); self:rebuild() end },
            { text = mark(not real, "Notte: invertito"), callback = function() Comics.setNightColorsReal(ui, false); self:rebuild() end },
        })
    end
    if Comics.isComicFile(ui) then
        -- comics only: hidden bar = the page uses the whole screen (books keep their bar)
        local hidden = Comics.footerHidden()
        table.insert(buttons, {
            { text = mark(hidden, "Senza barra (pagina intera)"), callback = function()
                Comics.setFooterHidden(ui, true); self:rebuild()
            end },
            { text = mark(not hidden, "Con barra di stato"), callback = function()
                Comics.setFooterHidden(ui, false); self:rebuild()
            end },
        })
    end
    table.insert(buttons, {
        { text = "Tutte le impostazioni…", callback = function()
            self:close()
            ui:handleEvent(Event:new("ShowConfigMenu"))
        end },
    })
    table.insert(rows, ButtonTable:new{ width = inner_w, zero_sep = true, show_parent = self, buttons = buttons })
end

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

function Panel:onTapClose(arg, ges)
    if self.frame.dimen and ges.pos:notIntersectWith(self.frame.dimen) then
        self:close()
    end
    return true
end

--- Rebuild in place (after a change) without closing.
function Panel:rebuild()
    self:free()
    self:init()
    UIManager:setDirty(self, "ui")
end

function Panel:selectTheme(id)
    Themes.select(self.plugin, id)
    -- night mode may have flipped: rebuild with the right swatch colours
    UIManager:nextTick(function() self:rebuild() end)
end

function Panel:sepia(lvl)
    Themes.setSepiaLevel(self.plugin, lvl)
    UIManager:nextTick(function() self:rebuild() end)
end

function Panel:fontSize(delta)
    self.plugin.ui:handleEvent(Event:new("ChangeSize", delta))
end

function Panel:lineSpace(v)
    self.plugin.ui:handleEvent(Event:new("SetLineSpace", v))
    self:rebuild()
end

function Panel:margins(v)
    Typo.setMargins(self.plugin.ui, { v, v })
    self:rebuild()
end

function Panel:chooseFont()
    local ui = self.plugin.ui
    local dialog
    local buttons = {}
    table.insert(buttons, {{
        text = "Originale (font dell'editore)",
        callback = function()
            UIManager:close(dialog)
            ui:handleEvent(Event:new("ToggleEmbeddedFonts", true))
            self:rebuild()
        end,
    }})
    for _, f in ipairs(Typo.FONTS) do
        if Typo.fontAvailable(f.face) then table.insert(buttons, {{
            text = f.label .. "   (come " .. f.similar_to .. ")",
            callback = function()
                UIManager:close(dialog)
                ui:handleEvent(Event:new("SetFont", f.face))
                -- Apple Books applies the chosen font to the whole book:
                -- ignore fonts embedded by the publisher.
                ui:handleEvent(Event:new("ToggleEmbeddedFonts", false))
                self:rebuild()
            end,
        }}) end
    end
    dialog = ButtonDialog:new{
        title = "Font",
        title_align = "center",
        buttons = buttons,
    }
    UIManager:show(dialog)
end

return Panel
