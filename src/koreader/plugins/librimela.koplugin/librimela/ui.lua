--[[
LibriMela - design kit (iOS 26 look, translated for E-Ink).

Every LibriMela screen is built from these few pieces, so they all share the
same shapes, sizes and greys (docs/archivio/LIBRIMELA-PIANO.md §4):
  * pill        rounded row: label left, icon or count right, optional
                progress line (the "Indice · 39 %" pill)
  * round       round icon button (✕, ☰, ⏻ ...)
  * band        full-width strip with centred grey text and an optional
                round button on the right (top / bottom of the reading controls)
  * actionCard  white card of icon + label rows (the ⏻ sheet)
E-Ink rules: neutral greys only, thin borders instead of shadows or blur,
no animation. Icons are this plugin's own SVGs (icons/lm-*.svg), drawn with
original_in_nightmode = false so they invert with the rest of the UI.

KOReader widgets used (frontend/ui/widget, master dec. 2026): FrameContainer
(radius, bordersize, background, width/height), Center/Left/RightContainer,
Horizontal/VerticalGroup + spans, TextWidget, LineWidget, IconWidget (`file`),
InputContainer + GestureRange (tap).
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
local IconWidget = require("ui/widget/iconwidget")
local InputContainer = require("ui/widget/container/inputcontainer")
local LeftContainer = require("ui/widget/container/leftcontainer")
local LineWidget = require("ui/widget/linewidget")
local RightContainer = require("ui/widget/container/rightcontainer")
local TextWidget = require("ui/widget/textwidget")
local VerticalGroup = require("ui/widget/verticalgroup")
local OverlapGroup = require("ui/widget/overlapgroup")
local VerticalSpan = require("ui/widget/verticalspan")
local Screen = Device.screen

local UI = {}

-- Plugin folder, from this file's own path (".../librimela.koplugin/librimela/ui.lua").
-- It used to be "." until main.lua set it, and only some entry points did: the
-- panel opened from the corner gesture looked for ./icons/ and showed empty
-- squares (seen in the emulator). main.lua still sets it (same value).
UI.path = (function()
    local src = debug and debug.getinfo and debug.getinfo(1, "S")
    src = src and src.source or ""
    local dir = src:match("^@(.+)/librimela/ui%.lua$")
    return dir or "."
end)()

local function hex(c) return Blitbuffer.colorFromString(c) end

-- Tokens (logical px are scaled with Screen:scaleBySize). D98: the values come
-- from librimela/tokens, the one table of the plugin.
local T = require("librimela/tokens")
UI.T = T
UI.COLOR = {
    ink = T.COLOR.ink,
    text2 = T.COLOR.text2,   -- secondary text (pages left, "X di Y")
    text3 = T.COLOR.text3,
    fill = T.COLOR.fill,     -- pills and round buttons
    card = T.COLOR.surface,
    border = T.COLOR.border,
    rule = T.COLOR.rule,
}
UI.SIZE = { pill_h = 56, round = 56, round_small = 48, gap = 10, band_h = 60, edge = 10, pad = 22,
    radius_card = T.LENGTH.radius_sheet }

function UI.px(v) return Screen:scaleBySize(v) end

--------------------------------------------------------------------------
-- Accent (D7, mockup Colorsoft): orange for progress and the active tab, only
-- with KOReader's colour rendering on; black in grey mode (E-Ink rules).
-- Night mode inverts the screen (software: the buffer pre-inverts every colour;
-- Kindle: the controller inverts the panel), which turned the orange into blue
-- (audit LM-008/027/118). Chromatic colours are therefore painted inverted at
-- night, so they come out as themselves; greys keep following the night mode.
--------------------------------------------------------------------------
UI.ACCENT = T.COLOR.accent
UI.TRACK = T.COLOR.track

--- "#RRGGBB" -> its inverse "#rrggbb" (pure).
function UI.invertHex(c)
    local r, g, b = tostring(c):match("^#(%x%x)(%x%x)(%x%x)$")
    if not r then return c end
    return string.format("#%02X%02X%02X", 255 - tonumber(r, 16), 255 - tonumber(g, 16), 255 - tonumber(b, 16))
end
--- Is "#RRGGBB" a colour (not a grey)? (pure)
function UI.isChromatic(c)
    local r, g, b = tostring(c):match("^#(%x%x)(%x%x)(%x%x)$")
    return r ~= nil and not (r:upper() == g:upper() and g:upper() == b:upper())
end
--- The hex to paint for `c` (pure): nil in grey mode; inverted at night if chromatic.
function UI.paintHex(c, color_on, night)
    if not color_on then return nil end
    if night and UI.isChromatic(c) then return UI.invertHex(c) end
    return c
end

function UI.colorOn()
    return (Screen.isColorEnabled ~= nil and Screen:isColorEnabled()) and true or false
end
--- 4.10.19 (review LM-ui M2): the one dithering rule of LibriMela's screens:
-- dither when the screen shows covers (w.has_images) or renders in colour (the
-- accent of the tab bar and the charts are coloured).
function UI.dither(w)
    if w and w.has_images then return true end
    return UI.colorOn() and true or false
end

--- Refresh a whole screen ("ui" or "flashui") with UI.dither. The function form
-- is read after the paint, so covers drawn while painting count. 4.10.28: at
-- «Correzione colori» Forte a page change of a screen with covers is a flashui;
-- 4.10.29: only when opts.page_change says so (the screens' goPage).
function UI.refresh(w, mode, opts)
    local page_change = opts and opts.page_change or false
    require("ui/uimanager"):setDirty(w, function()
        return require("librimela/colorfix").refreshMode(mode, w.has_images, page_change), w.dimen, UI.dither(w)
    end)
end

function UI.nightMode()
    local ok, on = pcall(function() return G_reader_settings:isTrue("night_mode") end) -- luacheck: ignore
    return ok and on and true or false
end
--- Accent to paint now ("#RRGGBB") or nil (grey mode: use ink).
function UI.accent() return UI.paintHex(UI.ACCENT, UI.colorOn(), UI.nightMode()) end

--- 4.17.0 (X-3): a length of the tokens for the screen in use: with the colours on
-- the orange marks (accent_bar, mark, track_h) are thicker.
function UI.len(name) return UI.colorOn() and T.COLOR_LENGTH[name] or T.LENGTH[name] end

--- Flat progress track: `value` 0..1, done part in the accent (ink in grey mode)
-- on a light grey track. Drawn with paintRectRGB32 in colour mode (paintRect
-- would turn the orange into its grey).
local Widget = require("ui/widget/widget")
UI.Track = Widget:extend{ width = 0, height = 0, value = 0 }
function UI.Track:getSize() return Geom:new{ w = self.width, h = self.height } end
function UI.Track:paintTo(bb, x, y)
    self.dimen = Geom:new{ x = x, y = y, w = self.width, h = self.height }
    bb:paintRect(x, y, self.width, self.height, hex(UI.TRACK))
    local v = math.max(0, math.min(1, tonumber(self.value) or 0))
    local done = v > 0 and math.max(1, math.floor(self.width * v)) or 0
    if done == 0 then return end
    local a = self.fill ~= "ink" and UI.accent() -- D98: fill = "ink" for the second bar of a card
    if a and type(bb.paintRectRGB32) == "function" then
        bb:paintRectRGB32(x, y, done, self.height, hex(a))
    else
        bb:paintRect(x, y, done, self.height, hex(UI.COLOR.ink))
    end
end

--- D98: a solid rectangle. color = "accent" (orange with colour rendering on, ink
-- otherwise), "ink", or a "#RRGGBB" grey. The accent is blitted as RGB32 (paintRect
-- would turn it into its grey).
function UI.paintBlock(bb, x, y, w, h, color)
    if w <= 0 or h <= 0 then return end
    if color == "accent" then
        local a = UI.accent()
        if a and type(bb.paintRectRGB32) == "function" then
            return bb:paintRectRGB32(x, y, w, h, hex(a))
        end
        return bb:paintRect(x, y, w, h, hex(UI.COLOR.ink))
    end
    bb:paintRect(x, y, w, h, hex((color == nil or color == "ink") and UI.COLOR.ink or color))
end
UI.Block = Widget:extend{ width = 0, height = 0, color = "ink" }
function UI.Block:getSize() return Geom:new{ w = self.width, h = self.height } end
function UI.Block:paintTo(bb, x, y)
    self.dimen = Geom:new{ x = x, y = y, w = self.width, h = self.height }
    UI.paintBlock(bb, x, y, self.width, self.height, self.color)
end

--- D98: a line that is also a progress bar: grey rule over the whole width, the
-- part done (from `start` px) in the accent and `bar_h` px thick, centred on it.
UI.RuleProgress = Widget:extend{ width = 0, rule_h = 2, bar_h = 3, start = 0, value = 0, rule_color = nil }
function UI.RuleProgress:getSize() return Geom:new{ w = self.width, h = math.max(self.rule_h, self.bar_h) } end
function UI.RuleProgress:paintTo(bb, x, y)
    local h = math.max(self.rule_h, self.bar_h)
    self.dimen = Geom:new{ x = x, y = y, w = self.width, h = h }
    bb:paintRect(x, y + math.floor((h - self.rule_h) / 2), self.width, self.rule_h,
        hex(self.rule_color or UI.COLOR.rule))
    local v = math.max(0, math.min(1, tonumber(self.value) or 0))
    local span = self.width - self.start
    local done = v > 0 and math.max(1, math.floor(span * v)) or 0
    if done <= 0 then return end
    UI.Block:new{ width = done, height = self.bar_h, color = "accent" }:paintTo(bb, x + self.start,
        y + math.floor((h - self.bar_h) / 2))
end

--- Track with the percentage at its right ("42%"), as in the Libreria rows.
function UI.trackWithPercent(width, value, o)
    o = o or {}
    local pw = UI.px(o.percent_w or 50)
    local v = math.max(0, math.min(1, tonumber(value) or 0))
    local text = math.floor(v * 100 + 0.5) .. "%"
    -- S-12: `o.label` names the percent («serie 17%») when the card shows two
    if type(o.label) == "string" and o.label ~= "" then text = o.label .. " " .. text end
    local tw = TextWidget:new{ text = text, face = UI.face(o.size or 12), bold = true, padding = 0 }
    local need = tw:getSize().w + UI.px(6)
    if need > pw then pw = math.min(need, math.floor(width / 2)) end
    return HorizontalGroup:new{ align = "center",
        UI.Track:new{ width = math.max(1, width - pw), height = UI.px(o.height or (UI.colorOn() and 6 or 4)), value = v },
        RightContainer:new{ dimen = Geom:new{ w = pw, h = UI.px(18) }, tw } }
end

--- Paints its child in the accent (text, icon): the child is drawn black on a
-- white 8-bit buffer, which, inverted, is the alpha mask of a colour blit.
-- Grey mode or no RGB blitter: the child as it is. `width` / `height` give the
-- size when the child cannot (a FrameContainer around an empty span measures 0 x 0).
local WidgetContainer = require("ui/widget/container/widgetcontainer")
UI.Tint = WidgetContainer:extend{}
function UI.Tint:getSize()
    if self.width and self.height then return Geom:new{ w = self.width, h = self.height } end
    return self[1]:getSize()
end
function UI.Tint:paintTo(bb, x, y)
    local child = self[1]
    local s = self:getSize()
    self.dimen = Geom:new{ x = x, y = y, w = s.w, h = s.h }
    local a = UI.accent()
    if not a or type(bb.colorblitFromRGB32) ~= "function" or s.w <= 0 or s.h <= 0 then
        return child:paintTo(bb, x, y)
    end
    local tmp = Blitbuffer.new(s.w, s.h, Blitbuffer.TYPE_BB8)
    tmp:fill(Blitbuffer.COLOR_WHITE)
    child:paintTo(tmp, 0, 0)
    tmp:invertRect(0, 0, s.w, s.h)
    bb:colorblitFromRGB32(tmp, x, y, 0, 0, s.w, s.h, hex(a))
    tmp:free()
end

function UI.face(size)
    -- cfont = the UI font (Inter when "Menu in font Inter" is on); bold is the
    -- TextWidget's own `bold`
    return Font:getFace("cfont", size)
end

function UI.text(text, size, opts)
    opts = opts or {}
    return TextWidget:new{
        text = text,
        face = opts.face or UI.face(size or 17), -- D98: opts.face (a serif title)
        bold = opts.bold,
        fgcolor = opts.color and hex(opts.color) or nil,
        max_width = opts.max_width,
        padding = 0,
    }
end

--- D98: the serif face of titles (the screens' one), the sans when it is missing.
function UI.titleFace(size)
    local ok, W = pcall(require, "librimela/standalone/widgets")
    if ok and type(W) == "table" and W.serifFace then
        local okf, face = pcall(W.serifFace, size, true)
        if okf and face then return face end
    end
    return UI.face(size)
end

function UI.icon(name, size)
    return UI.iconPx(name, UI.px(size or 24))
end

--- An icon whose size is already in pixels (not scaled again).
function UI.iconPx(name, s)
    return IconWidget:new{
        file = UI.path .. "/icons/lm-" .. name .. ".svg",
        width = s, height = s,
        alpha = true,
        original_in_nightmode = false, -- follow night mode like the rest of the UI
    }
end

--------------------------------------------------------------------------
-- Tap target: any widget made tappable
--------------------------------------------------------------------------
local Tap = InputContainer:extend{ callback = nil, hold_callback = nil }

--- S-11 (14/12/2026): `grow_y` (above and below) and `grow_bottom` make the area that
-- answers taller than what is drawn, for targets of at least 44 (segments, status bar).
-- `grow_top` (15/12/2026): above only, for the status bar over a «‹».
function Tap:range()
    local d = self.dimen
    local gy, gb, gt = self.grow_y or 0, self.grow_bottom or 0, self.grow_top or 0
    if not d or (gy == 0 and gb == 0 and gt == 0) then return d end
    return Geom:new{ x = d.x, y = d.y - gy - gt, w = d.w, h = d.h + 2 * gy + gb + gt }
end

function Tap:init()
    self.ges_events = {
        TapSelect = { GestureRange:new{ ges = "tap", range = function() return self:range() end } },
        HoldSelect = { GestureRange:new{ ges = "hold", range = function() return self:range() end } },
    }
end

--- D98: KOReader hands a matched gesture down to the children as an event, so a
-- Tap inside another (the «Riprendi» button inside the reading card) got the outer
-- one's taps and long presses from anywhere in it and swallowed them. A Tap answers
-- only a gesture inside its own area; outside, the event goes back to its parent.
function Tap:owns(ges)
    if not (ges and ges.pos) then return true end
    local r, p = self:range(), ges.pos
    if r == nil then return true end
    return p.x >= r.x and p.y >= r.y and p.x <= r.x + r.w and p.y <= r.y + r.h
end

function Tap:onTapSelect(_, ges)
    if not self:owns(ges) then return false end
    if self.callback then self.callback(ges, self) end
    return true
end

function Tap:onHoldSelect(_, ges)
    if not self:owns(ges) then return false end
    if self.hold_callback then self.hold_callback() end
    return true
end
UI.Tap = Tap

--------------------------------------------------------------------------
-- Components
--------------------------------------------------------------------------

--- Round icon button; with `width` (px) it becomes a capsule of that width.
-- `selected` = white (chosen among options), `active` = black with a white icon
-- (a toggle that is on: Wi-Fi, light, night mode; icons with a white "-on"
-- variant in icons/, others fall back to `selected`).
UI.ACTIVE_ICONS = { wifi = true, sun = true, moon = true }
function UI.round(o)
    if o.active and not UI.ACTIVE_ICONS[o.icon] then o.selected, o.active = true, nil end
    local size = UI.px(o.size or UI.SIZE.round)
    local w = o.width or size
    local bs = Screen:scaleBySize(1)
    local radius = math.floor(size / 2)
    local icon = UI.icon(o.active and (o.icon .. "-on") or o.icon, o.icon_size or 24)
    if o.label then
        -- S-11 (14/12/2026): a name under the icon, inside the button (readable over a page)
        icon = VerticalGroup:new{ align = "center", icon, VerticalSpan:new{ width = UI.px(2) },
            UI.text(o.label, 11, { color = o.active and T.COLOR.surface or UI.COLOR.text2, max_width = w - UI.px(8) }) }
        size = size + UI.px(14)
    end
    local frame = FrameContainer:new{
        width = w, height = size,
        padding = 0, margin = 0,
        radius = radius,
        bordersize = bs,
        color = hex(o.active and UI.COLOR.ink or UI.COLOR.border),
        background = hex(o.active and UI.COLOR.ink or (o.selected and UI.COLOR.card or UI.COLOR.fill)),
        CenterContainer:new{
            dimen = Geom:new{ w = w - 2 * bs, h = size - 2 * bs }, -- frame size = exactly w x size
            icon,
        },
    }
    local label = UI.badgeText(o.badge)
    if label then
        -- counter (API 1.3): black disc with the white number, on the top-right edge;
        -- badge_outside (API 1.5): smaller, on the corner outside the icon
        local out = o.badge_outside == true
        local d = UI.px(out and 18 or 20)
        local bw = math.max(d, UI.px(out and 8 or 10) + #label * UI.px(out and 7 or 8))
        local badge = FrameContainer:new{
            width = bw, height = d, padding = 0, margin = 0, radius = math.floor(d / 2), bordersize = 0,
            background = hex(UI.COLOR.ink),
            CenterContainer:new{ dimen = Geom:new{ w = bw, h = d },
                TextWidget:new{ text = label, face = UI.face(out and 10 or 11), bold = true, fgcolor = hex(T.COLOR.surface), padding = 0 } },
        }
        if out then
            local ov = math.floor(d / 2)
            frame.overlap_offset = { 0, ov }
            badge.overlap_offset = { w + ov - bw, 0 }
            frame = OverlapGroup:new{ dimen = Geom:new{ w = w + ov, h = size + ov }, frame, badge }
        else
            badge.overlap_offset = { w - bw, 0 }
            frame = OverlapGroup:new{ dimen = Geom:new{ w = w, h = size }, frame, badge }
        end
    end
    return Tap:new{ callback = o.callback, name = o.name, frame }
end

--- Text of a counter: nil for nothing / 0, "99+" above 99 (pure).
function UI.badgeText(n)
    if type(n) == "string" then
        -- a count written as text ("294") is still a count (Tascabile request 11)
        if n:match("^%d+$") then n = tonumber(n) else return n ~= "" and n or nil end
    end
    if type(n) ~= "number" or n <= 0 then return nil end
    n = math.floor(n)
    return n > 99 and "99+" or tostring(n)
end

--- Round icon button with a small grey label below (reader drawer, bottom menu,
-- quick panel). `selected` = a toggle that is on: black with a white icon.
function UI.labelledButton(o)
    local btn = UI.round{ icon = o.icon, size = o.size or 52, active = o.selected, name = o.name,
        callback = o.callback }
    -- S-11: the name answers too (the circle takes its own taps first)
    return Tap:new{ name = o.name and (o.name .. ":label"), callback = o.callback,
        VerticalGroup:new{ align = "center", btn, VerticalSpan:new{ width = UI.px(3) },
            UI.text(o.label, 12, { color = UI.COLOR.text2 }) } }
end

--- Buttons spread evenly over `width` (one cell each); nil for an empty list.
function UI.buttonRow(list, width, size)
    if #list == 0 then return nil end
    local cell = math.floor(width / #list)
    local hg = HorizontalGroup:new{ align = "top" }
    for _, b in ipairs(list) do
        table.insert(hg, CenterContainer:new{ dimen = Geom:new{ w = cell, h = UI.px(size or 52) + UI.px(3) + UI.px(22) }, b })
    end
    return hg
end

--- Pill row: label on the left, icon / count / short text on the right.
function UI.pill(o)
    local w = o.width
    local h = UI.px(UI.SIZE.pill_h)
    local bs = Screen:scaleBySize(1)
    local inner = w - 2 * UI.px(UI.SIZE.pad) - 2 * bs -- FrameContainer sizes itself from its content
    local right
    if o.icon then
        right = UI.icon(o.icon, 22)
    elseif o.right then
        right = UI.text(o.right, 17, { bold = true })
    end
    local right_w = right and right:getSize().w or 0
    local label = UI.text(o.label, 17, { max_width = inner - right_w - UI.px(12) })
    local row = HorizontalGroup:new{
        align = "center",
        label,
        HorizontalSpan:new{ width = math.max(0, inner - label:getSize().w - right_w) },
        right,
    }
    local content
    if o.progress then
        -- a real progress bar inside the pill: grey track + black part, off the border
        -- (the old 4 px line sat on the bottom border and read as a stray underline)
        local bar_h, bar_gap = UI.px(UI.len("accent_bar")), UI.px(9)
        local bar = math.max(1, math.floor(inner * math.max(0, math.min(1, o.progress))))
        -- D98: the part read in the accent (ink in black and white), as everywhere
        local track = HorizontalGroup:new{ UI.Block:new{ width = bar, height = bar_h, color = "accent" } }
        if inner - bar > 0 then
            table.insert(track, LineWidget:new{ background = hex(T.COLOR.track), dimen = Geom:new{ w = inner - bar, h = bar_h } })
        end
        content = VerticalGroup:new{
            align = "left",
            CenterContainer:new{ dimen = Geom:new{ w = inner, h = h - 2 * bs - bar_h - bar_gap }, row },
            track,
            LeftContainer:new{ dimen = Geom:new{ w = inner, h = bar_gap }, HorizontalSpan:new{ width = 0 } },
        }
    else
        content = CenterContainer:new{ dimen = Geom:new{ w = inner, h = h - 2 * bs }, row }
    end
    local frame = FrameContainer:new{
        width = w, height = h,
        padding = 0, padding_left = UI.px(UI.SIZE.pad), padding_right = UI.px(UI.SIZE.pad),
        margin = 0,
        radius = math.floor(h / 2),
        bordersize = bs,
        color = hex(UI.COLOR.border),
        background = hex(UI.COLOR.fill),
        content,
    }
    return Tap:new{ callback = o.callback, name = o.name, frame }
end

--- Full-width strip: centred grey text, optional round button on the right.
-- `bg` = the page colour (so the strip hides the running header / footer).
--- 4.12.0 (reader mockups): a word in capitals that is a button («CHIUDI», «MENU»,
-- «FINE»), instead of a round icon; the tap area is `height` high (round_small).
function UI.capsButton(o)
    local okW, W = pcall(require, "librimela/standalone/widgets")
    local caps = okW and type(W) == "table" and W.caps or string.upper
    local label = UI.text(caps(o.label or ""), T.FONT_SIZE.label + 1, { bold = true })
    local h = o.height_px or UI.px(o.height or UI.SIZE.round_small)
    local w = label:getSize().w + 2 * UI.px(12)
    return UI.Tap:new{ name = o.name, callback = o.callback,
        CenterContainer:new{ dimen = Geom:new{ w = w, h = h }, label } }
end

--- Pure: width left to the band's centred text between its buttons (review of 4.12.0:
-- «CHIUDI» and «‹ INDIETRO» are wider than the round buttons and covered it). The text
-- is centred, so the wider side counts on both. Never under 0.
function UI.bandTextWidth(w, left_w, right_w, pad, gap)
    local side = math.max(left_w or 0, right_w or 0)
    return math.max(0, w - 2 * (side + (pad or 0) + (gap or 0)))
end

function UI.band(o)
    -- `edge` = the screen edge the strip sits on: room there, so ✕ and ☰ don't
    -- touch the bezel (iOS keeps them inside the safe area). The strip keeps its
    -- total height (it must not cover the first or last line of text): the
    -- buttons in it use the small round size.
    -- 4.14.2: `height_px` = total height in pixels (the reading controls give the room
    -- above the text, so a small top margin keeps the first line uncovered)
    local total = o.height_px or UI.px(o.height or UI.SIZE.band_h)
    local edge = o.edge and math.min(UI.px(UI.SIZE.edge), math.floor(total / 5)) or 0
    local w, h = o.width, total - edge
    local pad = UI.px(UI.SIZE.pad)
    local label = UI.text(o.text or "", 15, { color = UI.COLOR.text2, max_width = math.max(UI.px(20), UI.bandTextWidth(w,
        o.left_button and o.left_button:getSize().w or UI.px(UI.SIZE.round),
        o.button and o.button:getSize().w or UI.px(UI.SIZE.round), pad, UI.px(8))) })
    -- 4.15.0 (A-1): `text_callback` = the text answers a tap (a chapter of Tascabile: the
    -- name of the series opens its page); the touch area is the text, as tall as the strip
    if o.text_callback then
        label = Tap:new{ name = o.text_name, callback = o.text_callback,
            CenterContainer:new{ dimen = Geom:new{ w = label:getSize().w, h = h }, label } }
    end
    local group = OverlapGroup:new{
        dimen = Geom:new{ w = w, h = h },
        CenterContainer:new{ dimen = Geom:new{ w = w, h = h }, label },
    }
    if o.left_button then
        table.insert(group, LeftContainer:new{
            dimen = Geom:new{ w = w, h = h },
            HorizontalGroup:new{ HorizontalSpan:new{ width = pad }, o.left_button },
        })
    end
    if o.button then
        table.insert(group, RightContainer:new{
            dimen = Geom:new{ w = w - pad, h = h },
            o.button,
        })
    end
    return FrameContainer:new{
        width = w, height = h + edge,
        padding = 0, margin = 0, bordersize = 0,
        padding_top = o.edge == "top" and edge or 0,
        padding_bottom = o.edge == "bottom" and edge or 0,
        background = o.bg or Blitbuffer.COLOR_WHITE,
        group,
    }
end

--- Card of actions: { {icon=, label=, callback=, bold=}, ... }.
function UI.actionCard(o)
    -- 4.13 «Mela × giornale»: a list under a black rule, grey rules between the rows
    -- (was a rounded card); white, so it reads over the page too
    local w = o.width
    local row_h = UI.px(52)
    local pad = UI.px(4)
    -- `no_top`: under a sheet's title, whose black rule is already there
    local group = VerticalGroup:new{ align = "left", not o.no_top and UI.listRule(w, true) or nil }
    for _, a in ipairs(o.actions) do
        local row = HorizontalGroup:new{
            align = "center",
            UI.icon(a.icon, 22),
            HorizontalSpan:new{ width = UI.px(14) },
            UI.text(a.label, 17, { bold = a.bold, max_width = math.max(UI.px(40), w - 2 * pad - UI.px(40)) }),
        }
        table.insert(group, Tap:new{
            callback = a.callback, name = a.name,
            LeftContainer:new{ dimen = Geom:new{ w = w, h = row_h }, HorizontalGroup:new{ HorizontalSpan:new{ width = pad }, row } },
        })
        table.insert(group, UI.listRule(w))
    end
    return FrameContainer:new{ width = w, padding = 0, margin = 0, bordersize = 0,
        background = hex(UI.COLOR.card), group }
end

--------------------------------------------------------------------------
-- Controls of "Temi e impostazioni" and "Personalizza tema"
--------------------------------------------------------------------------

local function capsule(w, h, bg, border, child)
    return FrameContainer:new{
        width = w, height = h, padding = 0, margin = 0,
        radius = math.floor(h / 2),
        bordersize = border and Screen:scaleBySize(1) or 0,
        color = border and hex(border) or nil,
        background = bg and hex(bg) or nil,
        child,
    }
end

--- Grey capsule with centred text (D7, mockup: «Recenti», «Filtri», «Raccolte»).
-- o = { text, width, height (46), size (15), name, callback, active, outline }: `active` =
-- something is applied (black capsule, white text); `outline` (4.14.0, «Cerca nel libro»):
-- when off, white with a grey outline instead of grey.
function UI.capsuleButton(o)
    local h = UI.px(o.height or 46)
    local w = o.width
    local bs = Screen:scaleBySize(1)
    local fg = o.disabled and T.COLOR.text3 or (o.active and T.COLOR.surface or UI.COLOR.ink)
    local label = TextWidget:new{ text = o.text, face = UI.face(o.size or 15), bold = true, padding = 0,
        max_width = math.max(UI.px(10), w - 2 * UI.px(10)), fgcolor = hex(fg) }
    local bordered = o.active or o.outline
    local frame = capsule(w, h, o.active and UI.COLOR.ink or (o.outline and T.COLOR.surface or UI.COLOR.fill),
        o.active and UI.COLOR.ink or (o.outline and UI.COLOR.rule or nil),
        CenterContainer:new{ dimen = Geom:new{ w = w - (bordered and 2 * bs or 0), h = h - (bordered and 2 * bs or 0) }, label })
    -- 4.13.1: a button that is off is only drawn (grey text, no tap)
    if o.disabled then return frame end
    return Tap:new{ callback = o.callback, name = o.name, frame }
end

--- Horizontal slider: tap anywhere on the track (or on − / +) to set the
-- value, or drag the knob (applied where the finger lifts).
-- Options: on_change(v); on_less / on_more replace the − / + steps (fine tune);
-- hold_callback(v) = long press on the track (the value under the finger),
-- hold_less / hold_more = long press on − / +; enabled = false greys it out;
-- between = the real value is not the step shown: a tap on that step counts too.
--- x of the origin on a track `tw` wide, or nil (no origin, or at an end). Pure.
function UI.sliderOriginX(tw, min, max, origin)
    if type(origin) ~= "number" or not (max > min) or origin <= min or origin >= max then return nil end -- luacheck: ignore 581 (also false for NaN)
    return math.floor(tw * (origin - min) / (max - min) + 0.5)
end

--- Filled part of a slider track: x offset and width (at least `th`, the
-- height, so the capsule stays round). From the start, or from the origin. Pure.
function UI.sliderFill(tw, min, max, v, origin, th)
    th = th or 0
    local frac = (max > min) and (v - min) / (max - min) or 0
    local ox = UI.sliderOriginX(tw, min, max, origin)
    if not ox then return 0, math.max(th, math.floor(tw * frac)) end
    local vx = math.floor(tw * frac + 0.5)
    local x0, x1 = math.min(ox, vx), math.max(ox, vx)
    local w = x1 - x0
    if w < th then
        x0 = math.max(0, math.min(tw - th, math.floor((x0 + x1 - th) / 2)))
        w = th
    end
    return x0, w
end

function UI.slider(o)
    local w = o.width
    local h = UI.px(44)
    -- the icons at the ends are − / + buttons: a wide target (36 was about 3 mm on
    -- the Colorsoft, and a finger that missed it landed on the track and jumped there)
    local side = UI.px(o.side or 60)
    local gap = UI.px(4)
    local tw = w - 2 * (side + gap)
    local th = UI.px(8)
    local min, max, step = o.min or 0, o.max or 100, o.step or 1
    local v = math.max(min, math.min(max, o.value or min))
    local frac = (max > min) and (v - min) / (max - min) or 0
    -- LM-064b: with `origin` (e.g. 0 on a −50…100 scale) the fill goes from the
    -- origin to the value and a tick marks the origin: 0 % reads as "unchanged"
    local fill_x, fill_w = UI.sliderFill(tw, min, max, v, o.origin, th)
    local knob_w, knob_h = UI.px(34), UI.px(26)
    local fill = capsule(fill_w, th, o.enabled == false and T.COLOR.border or (o.fill or UI.COLOR.ink), nil, VerticalSpan:new{ width = 0 })
    -- D7 (mockup): the filled part in the accent (orange with colours on, black otherwise)
    if o.enabled ~= false and not o.fill then fill = UI.Tint:new{ width = fill_w, height = th, fill } end
    local track = OverlapGroup:new{
        dimen = Geom:new{ w = tw, h = h },
        capsule(tw, th, T.COLOR.track, nil, VerticalSpan:new{ width = 0 }),
        fill,
        capsule(knob_w, knob_h, UI.COLOR.card, T.COLOR.border, VerticalSpan:new{ width = 0 }),
    }
    -- vertical centring and knob position
    track[1].overlap_offset = { 0, math.floor((h - th) / 2) }
    track[2].overlap_offset = { fill_x, math.floor((h - th) / 2) }
    local tick_x = UI.sliderOriginX(tw, min, max, o.origin)
    if tick_x then
        local tick_w, tick_h = UI.px(2), th + UI.px(10)
        local tick = LineWidget:new{ background = hex(T.COLOR.text3), dimen = Geom:new{ w = tick_w, h = tick_h } }
        tick.overlap_offset = { math.max(0, math.min(tw - tick_w, tick_x - math.floor(tick_w / 2))), math.floor((h - tick_h) / 2) }
        table.insert(track, 3, tick)
    end
    track[#track].overlap_offset = { math.max(0, math.min(tw - knob_w, math.floor(tw * frac - knob_w / 2))), math.floor((h - knob_h) / 2) }
    local track_tap
    local function set(nv, tapped)
        nv = math.floor((nv - min) / step + 0.5) * step + min
        nv = math.max(min, math.min(max, nv))
        if (nv ~= v or (tapped and o.between)) and o.on_change and o.enabled ~= false then o.on_change(nv) end
    end
    local function valueAt(abs_x)
        local x = (abs_x and track_tap and track_tap.dimen and track_tap.dimen.x)
            and (abs_x - track_tap.dimen.x) or tw / 2
        local nv = min + (max - min) * math.max(0, math.min(1, x / tw))
        return math.max(min, math.min(max, math.floor((nv - min) / step + 0.5) * step + min))
    end
    local function setAt(abs_x)
        local x = (abs_x and track_tap.dimen and track_tap.dimen.x) and (abs_x - track_tap.dimen.x) or tw / 2
        set(min + (max - min) * math.max(0, math.min(1, x / tw)), true)
        return true
    end
    track_tap = Tap:new{ name = o.name, callback = function(ges) setAt(ges and ges.pos and ges.pos.x) end, track }
    -- dragging the knob, as on iPhone: the value is set where the finger lifts
    -- (quick drag = swipe with end_pos, slow drag = pan_release, press-and-drag = hold_release)
    local function range() return track_tap.dimen end
    track_tap.ges_events.SlideSwipe = { GestureRange:new{ ges = "swipe", range = range } }
    track_tap.ges_events.SlidePan = { GestureRange:new{ ges = "pan_release", range = range } }
    if o.hold_callback then
        -- long press = "set as default" (KOReader's bottom menu): no press-and-drag then
        function track_tap:onHoldSelect(_, ges)
            o.hold_callback(valueAt(ges and ges.pos and ges.pos.x))
            return true
        end
    else
        track_tap.ges_events.SlideHold = { GestureRange:new{ ges = "hold_release", range = range } }
    end
    function track_tap:onSlideSwipe(_, ges)
        local e = ges and ges.end_pos
        if not (e and ges.pos) or math.abs(e.x - ges.pos.x) < math.abs(e.y - ges.pos.y) then
            return false -- vertical swipe: not ours
        end
        return setAt(e.x)
    end
    function track_tap:onSlidePan(_, ges) return setAt(ges and ges.pos and ges.pos.x) end
    function track_tap:onSlideHold(_, ges) return setAt(ges and ges.pos and ges.pos.x) end
    local function sideButton(content, delta, name, action, hold)
        return Tap:new{ name = name, hold_callback = hold,
            callback = function()
                if o.enabled == false then return end
                if action then action() else set(v + delta) end
            end,
            CenterContainer:new{ dimen = Geom:new{ w = side, h = UI.px(56) }, content } }
    end
    return HorizontalGroup:new{
        align = "center",
        sideButton(o.left_icon and UI.icon(o.left_icon, 18) or UI.text(o.left_text or "−", o.left_size or 20,
            { bold = o.left_text ~= nil }), -step, o.name and (o.name .. "_less"),
            o.on_less, o.hold_less),
        HorizontalSpan:new{ width = gap },
        track_tap,
        HorizontalSpan:new{ width = gap },
        sideButton(o.right_icon and UI.icon(o.right_icon, 24) or UI.text(o.right_text or "+", o.right_size or 20,
            { bold = o.right_text ~= nil }), step, o.name and (o.name .. "_more"),
            o.on_more, o.hold_more),
    }
end

--- Segmented choice: { {text= | icon=, selected=, callback=, name=}, ... }.
-- D98 «Mela × giornale»: tabs of equal width over a thin rule, the chosen one in
-- ink with the orange line under it (ink in black and white), the others grey.
-- `level`: the words in the middle of the whole height, lines included (Libreria: level
-- with the button beside them).
function UI.segmented(o)
    local w, h = o.width, UI.px(o.height or 50)
    local n = #o.items
    local iw = math.floor(w / n)
    local bar_h = UI.px(UI.len("accent_bar"))
    local rule_h = UI.px(T.LENGTH.rule)
    local ih = h - rule_h
    local row = HorizontalGroup:new{ align = "top" }
    for i, it in ipairs(o.items) do
        local cw = i < n and iw or (w - iw * (n - 1))
        local content = it.icon and UI.icon(it.icon, it.icon_size or 22)
            or UI.text(it.text, it.size or 18, { bold = true, color = it.selected and UI.COLOR.ink or UI.COLOR.text2,
                max_width = cw - UI.px(8) })
        local cell = VerticalGroup:new{ align = "center",
            CenterContainer:new{ dimen = Geom:new{ w = cw, h = ih - bar_h - (o.level and bar_h + rule_h or 0) }, content } }
        if o.level then table.insert(cell, 1, VerticalSpan:new{ width = bar_h + rule_h }) end
        local lw = math.min(cw - UI.px(8), content:getSize().w + UI.px(12))
        table.insert(cell, it.selected and UI.Block:new{ width = lw, height = bar_h, color = "accent" }
            or VerticalSpan:new{ width = bar_h })
        table.insert(row, Tap:new{ name = it.name, callback = it.callback, -- S-11: the cell is the whole height
            CenterContainer:new{ dimen = Geom:new{ w = cw, h = ih }, cell } })
    end
    return VerticalGroup:new{ align = "left", row,
        LineWidget:new{ background = hex(UI.COLOR.rule), dimen = Geom:new{ w = w, h = rule_h } } }
end

--- iOS switch.
function UI.switch(on)
    local w, h = UI.px(50), UI.px(30)
    local k = UI.px(24)
    local g = OverlapGroup:new{
        dimen = Geom:new{ w = w, h = h },
        capsule(w, h, on and UI.COLOR.ink or T.COLOR.track, nil, VerticalSpan:new{ width = 0 }),
        capsule(k, k, UI.COLOR.card, on and nil or T.COLOR.border, VerticalSpan:new{ width = 0 }),
    }
    g[2].overlap_offset = { on and (w - k - UI.px(3)) or UI.px(3), math.floor((h - k) / 2) }
    return g
end

--- Theme tile: "Aa" and the name in the theme's font and colours.
function UI.themeTile(o)
    local w, h = o.width, o.height
    local bs = o.selected and UI.px(3) or Screen:scaleBySize(1)
    local fg = o.fg or UI.COLOR.ink
    local face_aa = Font:getFace(o.face or "cfont", 26)
    local face_name = Font:getFace(o.face or "cfont", 13)
    local content = VerticalGroup:new{
        align = "center",
        TextWidget:new{ text = "Aa", face = face_aa, bold = o.bold, fgcolor = hex(fg), padding = 0 },
        TextWidget:new{ text = o.name, face = face_name, bold = o.bold, fgcolor = hex(fg), padding = 0, max_width = w - 2 * bs - UI.px(8) },
    }
    local inner = OverlapGroup:new{
        dimen = Geom:new{ w = w - 2 * bs, h = h - 2 * bs },
        CenterContainer:new{ dimen = Geom:new{ w = w - 2 * bs, h = h - 2 * bs }, content },
    }
    if o.custom then
        local star = UI.text("*", 18, { color = fg })
        star.overlap_offset = { w - 2 * bs - UI.px(18), UI.px(2) }
        table.insert(inner, star)
    end
    local frame = FrameContainer:new{
        width = w, height = h, padding = 0, margin = 0,
        radius = UI.px(18), bordersize = bs,
        color = hex(o.selected and UI.COLOR.ink or UI.COLOR.border),
        background = hex(o.bg or UI.COLOR.card),
        inner,
    }
    return Tap:new{ name = o.name_id, callback = o.callback, frame }
end

--- Row of a grouped list: label, optional left glyph, right value / switch.
function UI.row(o)
    local nsub = type(o.subtitle) == "table" and #o.subtitle or (o.subtitle and 1 or 0)
    local w, h = o.width, UI.px(o.height or (nsub > 0 and (46 + 20 * nsub) or 52))
    -- 4.13: rows sit on the rules of a list, not inside a card: a small inset
    local pad = UI.px(o.pad or 4)
    local left = HorizontalGroup:new{ align = "center" }
    if o.icon then
        -- LibriMela svg icon in a fixed column, so labels of a group line up (D5)
        table.insert(left, CenterContainer:new{ dimen = Geom:new{ w = UI.px(30), h = h }, UI.icon(o.icon, 24) })
        table.insert(left, HorizontalSpan:new{ width = UI.px(14) })
    elseif o.glyph then
        table.insert(left, CenterContainer:new{ dimen = Geom:new{ w = UI.px(30), h = h }, UI.text(o.glyph, 18, { bold = true }) })
        table.insert(left, HorizontalSpan:new{ width = UI.px(10) })
    end
    local label_w = math.floor(w * (o.value and 0.6 or 0.8))
    local label = UI.text(o.label, 17, { color = o.color, bold = o.bold, max_width = label_w })
    if o.subtitle then
        -- second line in grey (API 1.3: rows with a subtitle); 4.2: a list = several grey lines
        label = VerticalGroup:new{ align = "left", label }
        for _, line in ipairs(type(o.subtitle) == "table" and o.subtitle or { o.subtitle }) do
            table.insert(label, VerticalSpan:new{ width = UI.px(2) })
            table.insert(label, UI.text(line, 14, { color = UI.COLOR.text2, max_width = label_w }))
        end
    end
    table.insert(left, label)
    local right
    if o.switch ~= nil then
        right = UI.switch(o.switch)
    elseif o.value then
        right = UI.text(o.value .. (o.chevron and "  ›" or ""), 17, { color = UI.COLOR.text2, max_width = math.floor(w * 0.45) })
    elseif o.chevron then
        right = UI.icon("chevron-right", 18)
    end
    local row = OverlapGroup:new{
        dimen = Geom:new{ w = w, h = h },
        LeftContainer:new{ dimen = Geom:new{ w = w, h = h }, HorizontalGroup:new{ HorizontalSpan:new{ width = pad }, left } },
    }
    if right then
        table.insert(row, RightContainer:new{ dimen = Geom:new{ w = w - pad, h = h }, right })
    end
    if o.center then
        row = CenterContainer:new{ dimen = Geom:new{ w = w, h = h }, UI.text(o.label, 17, { color = o.color }) }
    end
    if o.callback then
        return Tap:new{ name = o.name, callback = o.callback, row }
    end
    return row
end

--- 4.13 «Mela × giornale»: the rule of a list, as wide as it. `heavy`: the black rule
-- on top of a list; otherwise the thin grey one between and under its rows.
function UI.listRule(w, heavy)
    local h = heavy and UI.px(T.LENGTH.rule_row) or Screen:scaleBySize(1)
    return LineWidget:new{ background = hex(heavy and UI.COLOR.ink or UI.COLOR.rule), dimen = Geom:new{ w = w, h = h } }
end

--- Height of a UI.group of `n` rows `row_h` px high (screen px): its black rule and,
-- under every row, a grey one (4.13.2: Cerca counted the rows only).
function UI.groupHeight(n, row_h)
    return UI.px(T.LENGTH.rule_row) + (tonumber(n) or 0) * ((tonumber(row_h) or 0) + Screen:scaleBySize(1))
end

--- Rows of a list (was a white rounded card): a black rule on top, a grey rule
-- under each row; white, so it reads over the page too. `no_top`: no black rule
-- (4.14.0: a list right under a sheet's title, which has its own black rule).
function UI.group(o)
    local w = o.width
    local v = VerticalGroup:new{ align = "left" }
    if not o.no_top then table.insert(v, UI.listRule(w, true)) end
    for _, r in ipairs(o.rows) do
        table.insert(v, r)
        table.insert(v, UI.listRule(w))
    end
    return FrameContainer:new{ width = w, padding = 0, margin = 0, bordersize = 0,
        background = hex(UI.COLOR.card), v }
end

--- Progress bar (Libreria and Home style, API 1.3): black on light grey, rounded;
-- o = { width, value (0..1), height (logical px, 6), show_percent }.
function UI.progress(o)
    local w = o.width
    local v = math.max(0, math.min(1, tonumber(o.value) or 0))
    local h = UI.px(o.height or (UI.colorOn() and 8 or 6))
    local pw = o.show_percent and UI.px(48) or 0
    local bw = w - pw
    local done = v > 0 and math.max(h, math.floor(bw * v)) or 0
    local bar = OverlapGroup:new{ dimen = Geom:new{ w = bw, h = h },
        capsule(bw, h, T.COLOR.track, nil, VerticalSpan:new{ width = 0 }) }
    if done > 0 then
        -- D7: the accent in colour mode (a flat part, paintRect has no RGB rounded variant)
        table.insert(bar, UI.accent() and UI.Track:new{ width = math.min(bw, done), height = h, value = 1 }
            or capsule(math.min(bw, done), h, UI.COLOR.ink, nil, VerticalSpan:new{ width = 0 }))
    end
    if not o.show_percent then return bar end
    return HorizontalGroup:new{ align = "center", bar,
        RightContainer:new{ dimen = Geom:new{ w = pw, h = UI.px(20) },
            TextWidget:new{ text = math.floor(v * 100 + 0.5) .. "%", face = UI.face(13), bold = true, padding = 0 } } }
end

--- Empty or error state (API 1.3): icon, bold title, grey text, optional button,
-- centred in `width` x `height`. o = { width, height, icon, title, text,
-- action_label, on_action, name }.
function UI.emptyState(o)
    local TextBoxWidget = require("ui/widget/textboxwidget")
    local w = o.width
    local inner = math.min(w - UI.px(40), UI.px(560))
    local vg = VerticalGroup:new{ align = "center" }
    if o.icon then
        table.insert(vg, UI.icon(o.icon, 48))
        table.insert(vg, VerticalSpan:new{ width = UI.px(14) })
    end
    if o.title then
        table.insert(vg, TextBoxWidget:new{ text = o.title, face = UI.face(20), bold = true, width = inner, alignment = "center" })
    end
    if o.text then
        table.insert(vg, VerticalSpan:new{ width = UI.px(6) })
        table.insert(vg, TextBoxWidget:new{ text = o.text, face = UI.face(15), width = inner, alignment = "center",
            fgcolor = hex(UI.COLOR.text2) })
    end
    if o.action_label and o.on_action then
        table.insert(vg, VerticalSpan:new{ width = UI.px(18) })
        -- D98: the black button (as «Riprendi» in the Home)
        local label = UI.text(o.action_label, 16, { bold = true, color = T.COLOR.on_accent })
        local bw = label:getSize().w + UI.px(44)
        table.insert(vg, Tap:new{ name = o.name or "empty:action", callback = o.on_action,
            capsule(bw, UI.px(44), UI.COLOR.ink, nil,
                CenterContainer:new{ dimen = Geom:new{ w = bw, h = UI.px(44) }, label }) })
    end
    local h = o.height or (vg:getSize().h + UI.px(40))
    return CenterContainer:new{ dimen = Geom:new{ w = w, h = h }, vg }
end

--- Back button (API 1.3): chevron, optional label ("Indietro"), large target.
function UI.backButton(o)
    local hg = HorizontalGroup:new{ align = "center", UI.icon("chevron-left", o.icon_size or 26) }
    if o.label then
        table.insert(hg, HorizontalSpan:new{ width = UI.px(4) })
        table.insert(hg, UI.text(o.label, 17))
    end
    local size = hg:getSize()
    local h = math.max(UI.px(48), size.h)
    return Tap:new{ name = o.name or "back", callback = o.callback,
        LeftContainer:new{ dimen = Geom:new{ w = size.w + UI.px(12), h = h }, hg } }
end

--- 4.10.17 (review of group 4, problem 3): a ScrollableContainer about to be replaced
-- frees its canvas (a screen-sized blitbuffer, ~8.6 MB in RGB32 on the Colorsoft): its
-- free() does not, only onCloseWidget / reset do. Returns its scroll offset (or nil).
function UI.releaseScroller(sc)
    if type(sc) ~= "table" then return nil end
    local off
    if type(sc.getScrolledOffset) == "function" then
        local ok, o = pcall(sc.getScrolledOffset, sc)
        if ok and type(o) == "table" then off = { x = o.x or 0, y = o.y or 0 } end
    end
    if type(sc.onCloseWidget) == "function" then pcall(sc.onCloseWidget, sc) end
    return off
end

--- The new scroller starts where the old one was (problem 4), never past the end of
-- its content.
function UI.restoreScroll(sc, off)
    if type(sc) ~= "table" or type(off) ~= "table" or type(sc.setScrolledOffset) ~= "function" then return end
    local max_y = off.y or 0
    local ok, size = pcall(function() return sc[1]:getSize() end)
    if ok and type(size) == "table" and sc.dimen and sc.dimen.h then
        max_y = math.max(0, math.min(max_y, size.h - sc.dimen.h))
    end
    pcall(sc.setScrolledOffset, sc, { x = off.x or 0, y = max_y })
end

return UI
