--[[
LibriMela - design kit (iOS 26 look, translated for E-Ink).

Every LibriMela screen is built from these few pieces, so they all share the
same shapes, sizes and greys (docs/LIBRIMELA-PIANO.md §4):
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
local Screen = Device.screen

local UI = {}

UI.path = "." -- plugin folder, set by main.lua

local function hex(c) return Blitbuffer.colorFromString(c) end

-- Tokens (logical px are scaled with Screen:scaleBySize)
UI.COLOR = {
    ink = "#000000",
    text2 = "#555555",     -- secondary text (pages left, "X di Y")
    fill = "#EFEFEF",      -- pills and round buttons (the iOS "glass")
    card = "#FFFFFF",
    border = "#BDBDBD",
    rule = "#E2E2E2",
}
UI.SIZE = { pill_h = 56, round = 56, round_small = 48, gap = 10, band_h = 60, pad = 22, radius_card = 22 }

function UI.px(v) return Screen:scaleBySize(v) end

function UI.face(size, bold)
    -- cfont = the UI font (Inter when "Menu in font Inter" is on)
    return Font:getFace(bold and "cfont" or "cfont", size)
end

function UI.text(text, size, opts)
    opts = opts or {}
    return TextWidget:new{
        text = text,
        face = UI.face(size or 17),
        bold = opts.bold,
        fgcolor = opts.color and hex(opts.color) or nil,
        max_width = opts.max_width,
        padding = 0,
    }
end

function UI.icon(name, size)
    local s = UI.px(size or 24)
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

function Tap:init()
    self.ges_events = {
        TapSelect = { GestureRange:new{ ges = "tap", range = function() return self.dimen end } },
        HoldSelect = { GestureRange:new{ ges = "hold", range = function() return self.dimen end } },
    }
end

function Tap:onTapSelect()
    if self.callback then self.callback() end
    return true
end

function Tap:onHoldSelect()
    if self.hold_callback then self.hold_callback() end
    return true
end
UI.Tap = Tap

--------------------------------------------------------------------------
-- Components
--------------------------------------------------------------------------

--- Round icon button; with `width` (px) it becomes a capsule of that width.
function UI.round(o)
    local size = UI.px(o.size or UI.SIZE.round)
    local w = o.width or size
    local bs = Screen:scaleBySize(1)
    local frame = FrameContainer:new{
        width = w, height = size,
        padding = 0, margin = 0,
        radius = math.floor(size / 2),
        bordersize = bs,
        color = hex(UI.COLOR.border),
        background = hex(o.selected and UI.COLOR.card or UI.COLOR.fill),
        CenterContainer:new{
            dimen = Geom:new{ w = w - 2 * bs, h = size - 2 * bs }, -- frame size = exactly w x size
            UI.icon(o.icon, o.icon_size or 24),
        },
    }
    return Tap:new{ callback = o.callback, name = o.name, frame }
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
    local content = row
    if o.progress then
        local bar = math.max(1, math.floor((w - 2) * math.max(0, math.min(1, o.progress))))
        content = VerticalGroup:new{
            align = "left",
            CenterContainer:new{ dimen = Geom:new{ w = inner, h = h - 2 * bs - UI.px(4) }, row },
            LeftContainer:new{
                dimen = Geom:new{ w = inner, h = UI.px(4) },
                LineWidget:new{ background = hex(UI.COLOR.ink), dimen = Geom:new{ w = math.min(inner, bar), h = UI.px(4) } },
            },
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
function UI.band(o)
    local w, h = o.width, UI.px(o.height or UI.SIZE.band_h)
    local pad = UI.px(UI.SIZE.pad)
    local OverlapGroup = require("ui/widget/overlapgroup")
    local group = OverlapGroup:new{
        dimen = Geom:new{ w = w, h = h },
        CenterContainer:new{
            dimen = Geom:new{ w = w, h = h },
            UI.text(o.text or "", 15, { color = UI.COLOR.text2, max_width = w - 2 * (UI.px(UI.SIZE.round) + pad) }),
        },
    }
    if o.button then
        table.insert(group, RightContainer:new{
            dimen = Geom:new{ w = w - pad, h = h },
            o.button,
        })
    end
    return FrameContainer:new{
        width = w, height = h,
        padding = 0, margin = 0, bordersize = 0,
        background = o.bg or Blitbuffer.COLOR_WHITE,
        group,
    }
end

--- Card of actions: { {icon=, label=, callback=, bold=}, ... }.
function UI.actionCard(o)
    local w = o.width
    local row_h = UI.px(52)
    local pad = UI.px(20)
    local bs = Screen:scaleBySize(1)
    local iw = w - 2 * bs
    local group = VerticalGroup:new{ align = "left" }
    for i, a in ipairs(o.actions) do
        local row = HorizontalGroup:new{
            align = "center",
            UI.icon(a.icon, 22),
            HorizontalSpan:new{ width = UI.px(14) },
            UI.text(a.label, 17, { bold = a.bold, max_width = w - 2 * pad - UI.px(40) }),
        }
        table.insert(group, Tap:new{
            callback = a.callback, name = a.name,
            LeftContainer:new{ dimen = Geom:new{ w = iw, h = row_h }, HorizontalGroup:new{ HorizontalSpan:new{ width = pad }, row } },
        })
        if i < #o.actions then
            table.insert(group, LineWidget:new{ background = hex(UI.COLOR.rule), dimen = Geom:new{ w = iw, h = bs } })
        end
    end
    return FrameContainer:new{
        width = w,
        padding = 0, margin = 0,
        radius = UI.px(UI.SIZE.radius_card),
        bordersize = bs,
        color = hex("#9C9C9C"),
        background = hex(UI.COLOR.card),
        group,
    }
end

return UI
