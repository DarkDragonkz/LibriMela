--[[
LibriMela - "Personalizza tema" (screen E of the approved mockups).

As on iOS 26: a preview of the page on top ("Aa" + a few lines of the book in
the chosen font and line spacing), then
  Testo:   Font ›  ·  Testo grassetto
  Opzioni di accessibilità e layout:  Personalizza (switch)
     Spaziatura righe 1,00-2,00 · caratteri -5..20 % · parole -50..100 %
     · margini -50..100 %
  Colonne (Automatico / 1 / 2) · Giustifica il testo
  Ripristina tema
✕ cancels, ✓ saves for THIS theme only (librimela/themes setCustom) and
applies it to the book once (one re-layout on E-Ink, not one per tap).
The preview text comes from the current page (CreDocument:getTextFromPositions).
--]]
local Blitbuffer = require("ffi/blitbuffer")
local CenterContainer = require("ui/widget/container/centercontainer")
local Device = require("device")
local Font = require("ui/font")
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
local TextWidget = require("ui/widget/textwidget")
local UIManager = require("ui/uimanager")
local VerticalGroup = require("ui/widget/verticalgroup")
local VerticalSpan = require("ui/widget/verticalspan")
local Themes = require("librimela/themes")
local UI = require("librimela/ui")
local util = require("util")
local Tok = require("librimela/tokens")
local Screen = Device.screen

local Personalize = InputContainer:extend{
    plugin = nil,
    theme_id = nil,
    covers_fullscreen = true,
}

-- slider definitions: key, label, min, max, step, text
Personalize.SLIDERS = {
    { key = "line", label = "Spaziatura righe", min = 100, max = 200, step = 5,
      fmt = function(v) return (string.format("%.2f", v / 100):gsub("%.", ",")) end },
    { key = "chars", label = "Spaziatura caratteri", min = -5, max = 20, step = 5, origin = 0, fmt = function(v) return v .. "%" end },
    { key = "words", label = "Spaziatura parole", min = -50, max = 100, step = 10, origin = 0, fmt = function(v) return v .. "%" end },
    { key = "margins", label = "Margini", min = -50, max = 100, step = 10, origin = 0, fmt = function(v) return v .. "%" end },
}
Personalize.SAMPLE = "«Che fai?» mia moglie mi domandò, vedendomi insolitamente indugiare davanti allo specchio. «Niente,» le risposi, «mi guardo qua, dentro il naso, in questa narice.»"

local function hex(c) return Blitbuffer.colorFromString(c) end

--- A few lines of the current page (or a sample).
function Personalize.sampleText(ui)
    local doc = ui and ui.document
    if doc and doc.getTextFromPositions then
        local ok, res = pcall(doc.getTextFromPositions, doc, { x = 0, y = 0 },
            { x = Screen:getWidth(), y = math.floor(Screen:getHeight() / 2) }, true)
        local text = ok and type(res) == "table" and res.text
        if type(text) == "string" then
            text = util.cleanupSelectedText and util.cleanupSelectedText(text) or text
            text = text:gsub("%s+", " ")
            if #text > 40 then return text:sub(1, 260) end
        end
    end
    return Personalize.SAMPLE
end

--- Editable state: the theme's customisation with every field filled in. `unset`: the
-- sliders the theme does not set, shown at a starting value but not saved until moved.
function Personalize.state(ui, id)
    local t = Themes.byId(id)
    local c = util.tableDeepCopy(Themes.custom(id))
    local cfg = ui and ui.document and ui.document.configurable or {}
    if c.bold == nil then c.bold = t.bold and true or false end
    c.custom = c.custom and true or false
    c.unset = {}
    for _, d in ipairs(Personalize.SLIDERS) do c.unset[d.key] = not tonumber(c[d.key]) or nil end
    c.line = tonumber(c.line) or tonumber(cfg.line_spacing) or 120
    c.chars = tonumber(c.chars) or 0
    c.words = tonumber(c.words) or 0
    c.margins = tonumber(c.margins) or 0
    if c.justify == nil then c.justify = true end
    return c
end

--- Only what differs from the theme's own defaults is stored.
function Personalize.diff(id, s)
    local t = Themes.byId(id)
    local out = {}
    if s.font and s.font ~= t.font then out.font = s.font end
    if s.bold ~= (t.bold and true or false) then out.bold = s.bold end
    if s.custom then
        out.custom = true
        for _, d in ipairs(Personalize.SLIDERS) do
            if not (s.unset and s.unset[d.key]) then out[d.key] = s[d.key] end
        end
        out.columns, out.justify = s.columns, s.justify
    end
    return out
end

function Personalize:init()
    local ui = self.plugin.ui
    self.theme_id = self.theme_id or Themes.currentId()
    self.s = self.s or Personalize.state(ui, self.theme_id)
    self.sample = self.sample or Personalize.sampleText(ui)
    local t = Themes.byId(self.theme_id)
    local sw, sh = Screen:getWidth(), Screen:getHeight()
    self.dimen = Geom:new{ x = 0, y = 0, w = sw, h = sh }
    local pad = UI.px(18)
    local w = sw - 2 * pad
    local Typo = require("librimela/typography")
    local font_face = self.s.font ~= "publisher" and (self.s.font or t.font) or nil
    local face_file = Typo.fontFile(font_face or "Literata")

    -- header: ✕  Personalizza tema  ✓ (white tick on a dark circle), then the preview
    local done_btn = UI.Tap:new{ name = "done", callback = function() self:done() end,
        FrameContainer:new{
            width = UI.px(44), height = UI.px(44), padding = 0, margin = 0, bordersize = 0,
            radius = UI.px(22), background = hex(Tok.COLOR.ink),
            CenterContainer:new{ dimen = Geom:new{ w = UI.px(44), h = UI.px(44) },
                TextWidget:new{ text = "✓", face = UI.face(20), fgcolor = Blitbuffer.COLOR_WHITE, padding = 0 } },
        } }
    local header_row = OverlapGroup:new{
        dimen = Geom:new{ w = w, h = UI.px(48) },
        LeftContainer:new{ dimen = Geom:new{ w = w, h = UI.px(48) },
            UI.round{ icon = "close", name = "cancel", size = 44, icon_size = 18, callback = function() self:close() end } },
        CenterContainer:new{ dimen = Geom:new{ w = w, h = UI.px(48) }, UI.text("Personalizza tema", 18, { bold = true }) },
        RightContainer:new{ dimen = Geom:new{ w = w, h = UI.px(48) }, done_btn },
    }

    local size = 16
    local preview = VerticalGroup:new{
        align = "left",
        TextWidget:new{ text = "Aa", face = Font:getFace(face_file or "cfont", 30), bold = self.s.bold, padding = 0 },
        VerticalSpan:new{ width = UI.px(6) },
        TextBoxWidget:new{
            text = self.sample,
            face = Font:getFace(face_file or "cfont", size),
            bold = self.s.bold,
            width = w,
            height = UI.px(112),
            alignment = "left",
            justified = self.s.justify,
            line_height = math.max(0, (self.s.custom and self.s.line or 120) / 100 * 1.2 - 1),
        },
    }
    local header = FrameContainer:new{
        width = sw, padding = pad, padding_top = UI.px(14), margin = 0, bordersize = 0,
        background = Blitbuffer.COLOR_WHITE,
        VerticalGroup:new{ align = "left", header_row, VerticalSpan:new{ width = UI.px(10) }, preview },
    }

    -- Testo
    local font_label = (self.s.font == "publisher" or not (self.s.font or t.font)) and "Originale" or (self.s.font or t.font)
    local text_group = UI.group{ width = w, rows = {
        UI.row{ width = w, glyph = "Aa", label = "Font", value = font_label, chevron = true, name = "font",
                callback = function() self:chooseFont() end },
        UI.row{ width = w, glyph = "B", label = "Testo grassetto", switch = self.s.bold, name = "bold",
                callback = function() self.s.bold = not self.s.bold; self:rebuild() end },
    } }

    -- Opzioni di accessibilità e layout
    local opt_rows = {
        UI.row{ width = w, label = "Personalizza", switch = self.s.custom, name = "custom",
                callback = function() self.s.custom, self.s.unset = not self.s.custom, {}; self:rebuild() end },
    }
    if self.s.custom then
        for _, d in ipairs(Personalize.SLIDERS) do
            local label_w = math.floor(w * 0.36)
            local v = self.s[d.key]
            table.insert(opt_rows, HorizontalGroup:new{
                align = "center",
                HorizontalSpan:new{ width = UI.px(16) },
                LeftContainer:new{ dimen = Geom:new{ w = label_w, h = UI.px(56) },
                    VerticalGroup:new{ align = "left",
                        UI.text(d.label, 13, { color = UI.COLOR.text2 }),
                        UI.text(d.fmt(v), 17, { bold = true }) } },
                UI.slider{ width = w - label_w - UI.px(28), min = d.min, max = d.max, step = d.step, value = v,
                    origin = d.origin,
                    name = "slider_" .. d.key,
                    on_change = function(nv) self.s[d.key], self.s.unset[d.key] = nv, nil; self:rebuild() end },
            })
        end
    end
    local opt_group = UI.group{ width = w, rows = opt_rows }

    -- the two are saved only with «Personalizza» on (Personalize.diff): a tap turns it on,
    -- without saving the sliders nobody moved: the book keeps its margins and spacing
    local function layoutTap(change)
        return function()
            if not self.s.custom then self.s.custom, self._follow = true, true end
            change()
            self:rebuild()
        end
    end
    local col_label = ({ [1] = "1", [2] = "2 (in orizzontale)" })[self.s.columns] or "Automatico"
    local layout_group = UI.group{ width = w, rows = {
        UI.row{ width = w, label = "Colonne", value = col_label, chevron = true, name = "columns",
                callback = layoutTap(function()
                    self.s.columns = (self.s.columns == nil) and 1 or (self.s.columns == 1 and 2 or nil)
                end) },
        UI.row{ width = w, label = "Giustifica il testo", switch = self.s.justify, name = "justify",
                callback = layoutTap(function() self.s.justify = not self.s.justify end) },
    } }

    local reset = UI.group{ width = w, rows = {
        UI.row{ width = w, label = "Ripristina tema", center = true, color = Tok.COLOR.danger, name = "reset",
                callback = function() self:reset() end },
    } }

    local body = VerticalGroup:new{
        align = "left",
        UI.text("Testo", 17, { bold = true }),
        VerticalSpan:new{ width = UI.px(8) },
        text_group,
        VerticalSpan:new{ width = UI.px(14) },
        UI.text("Opzioni di accessibilità e layout", 17, { bold = true }),
        VerticalSpan:new{ width = UI.px(8) },
        opt_group,
        VerticalSpan:new{ width = UI.px(12) },
        layout_group,
        VerticalSpan:new{ width = UI.px(12) },
        reset,
    }
    -- the options scroll under the fixed preview (as on iOS): with "Personalizza" on,
    -- the four sliders pushed Colonne / Giustifica / Ripristina off the screen
    local gap_top = UI.px(12)
    local avail_h = sh - header:getSize().h - gap_top
    local options = FrameContainer:new{
        width = sw, padding = 0, padding_left = pad, padding_bottom = UI.px(18), margin = 0, bordersize = 0,
        background = hex(Tok.COLOR.fill), -- the scroller paints on white: keep the page grey
        body,
    }
    local options_size = options:getSize()
    local options_h = options_size.h
    -- the sliders just shown above do not push the row tapped from under the finger
    if self._follow then self._scroll_y = (self._scroll_y or 0) + options_h - (self._options_h or options_h) end
    self._follow, self._options_h = nil, options_h
    local ok_sc, ScrollableContainer = pcall(require, "ui/widget/container/scrollablecontainer")
    if ok_sc and ScrollableContainer and options_h > avail_h then
        self.scroller = ScrollableContainer:new{
            dimen = Geom:new{ w = sw, h = avail_h },
            show_parent = self,
            -- the bar takes 3 x its width on the right: size it from the space our content
            -- leaves (Colorsoft: 1264 - 1232 = 32 -> 10), else a horizontal bar shows up
            scroll_bar_width = math.max(2, math.floor((sw - options_size.w) / 3)),
            options,
        }
        -- keep the scroll position across rebuilds (every switch / slider rebuilds the page)
        self.scroller._scroll_offset_y = math.max(0, math.min(self._scroll_y or 0, options_h - avail_h))
        options = self.scroller
    else
        self.scroller = nil
    end
    self[1] = FrameContainer:new{
        width = sw, height = sh, padding = 0, margin = 0, bordersize = 0,
        background = hex(Tok.COLOR.fill),
        VerticalGroup:new{
            align = "left",
            header,
            VerticalSpan:new{ width = gap_top },
            options,
        },
    }
    self.ges_events = {
        -- swallow taps outside the controls (full-screen page)
        TapIgnore = { GestureRange:new{ ges = "tap", range = Geom:new{ x = 0, y = 0, w = sw, h = sh } } },
    }
    if Device:hasKeys() then
        self.key_events = { Close = { { Device.input.group.Back } } }
    end
end

function Personalize:onTapIgnore() return true end

function Personalize:chooseFont()
    local Typo = require("librimela/typography")
    local dialog
    local rows = {}
    local function pick(value)
        return function()
            UIManager:close(dialog)
            self.s.font = value
            self:rebuild()
        end
    end
    local w = math.floor(Screen:getWidth() * 0.86)
    table.insert(rows, UI.row{ width = w, label = "Originale (font dell'editore)", name = "font_publisher", callback = pick("publisher") })
    for _, f in ipairs(Typo.FONTS) do
        if Typo.fontAvailable(f.face) then
            local file = Typo.fontFile(f.face)
            local row = UI.row{ width = w, label = f.label, name = "font_" .. f.face, callback = pick(f.face) }
            if file then -- the name drawn in its own font
                row = UI.Tap:new{ name = "font_" .. f.face, callback = pick(f.face),
                    LeftContainer:new{ dimen = Geom:new{ w = w, h = UI.px(52) },
                        HorizontalGroup:new{ HorizontalSpan:new{ width = UI.px(16) },
                            TextWidget:new{ text = f.label, face = Font:getFace(file, 18), padding = 0 } } } }
            end
            table.insert(rows, row)
        end
    end
    local FontSheet = InputContainer:extend{}
    function FontSheet:init()
        local sw, sh = Screen:getWidth(), Screen:getHeight()
        -- 4.13: the list floats over the screen: a straight black border around it
        local box = FrameContainer:new{ padding = 0, margin = 0, bordersize = Screen:scaleBySize(2),
            color = require("ffi/blitbuffer").colorFromString(UI.COLOR.ink), UI.group{ width = w, rows = rows } }
        self[1] = CenterContainer:new{ dimen = Geom:new{ w = sw, h = sh }, box }
        self.ges_events = { TapClose = { GestureRange:new{ ges = "tap", range = Geom:new{ x = 0, y = 0, w = sw, h = sh } } } }
    end
    function FontSheet:onTapClose() UIManager:close(self); return true end
    function FontSheet:onShow() UIManager:setDirty(self, "ui") end
    dialog = FontSheet:new{}
    self.font_sheet = dialog
    UIManager:show(dialog)
end

function Personalize:rebuild()
    self._scroll_y = self.scroller and self.scroller._scroll_offset_y or 0
    -- free() doesn't release the scroller's screen-size canvas, onCloseWidget does
    if self.scroller and self.scroller.onCloseWidget then self.scroller:onCloseWidget() end
    self:free()
    self:init()
    UIManager:setDirty(self, "ui")
end

function Personalize:done()
    Themes.saveCustom(self.plugin, self.theme_id, Personalize.diff(self.theme_id, self.s))
    self:close()
end

function Personalize:reset()
    Themes.saveCustom(self.plugin, self.theme_id, nil)
    self:close()
end

function Personalize:onShow() UIManager:setDirty(self, "ui") end
function Personalize:onCloseWidget() UIManager:setDirty(nil, "ui") end
function Personalize:close() UIManager:close(self) end
function Personalize:onClose() self:close(); return true end

return Personalize
