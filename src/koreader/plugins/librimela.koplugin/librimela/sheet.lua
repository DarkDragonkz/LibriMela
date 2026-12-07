--[[--
LibriMela design system (D4.2/D4.3) - bottom sheet.

The iOS "sheet": a card that rises from the bottom with a grab handle, a title,
a "Fine" button and its content (sections of segmented choices, rows, buttons).
Tap outside or Back closes it. Content is built by `build(sheet, width)` and
rebuilt in place after a change (`sheet:rebuild()`), so a choice is applied at
once and shown selected. E-Ink: white card, grey handle, thin border, no shadow.

    Sheet:new{ title = "Filtri", build = function(sheet, w) return widget end,
               on_close = fn }
    Sheet.section(label, w)                     small grey heading
    Sheet.choices{ width, items = { {text, selected, callback, name}, ... } }
]]

local Blitbuffer = require("ffi/blitbuffer")
local BottomContainer = require("ui/widget/container/bottomcontainer")
local CenterContainer = require("ui/widget/container/centercontainer")
local Device = require("device")
local FrameContainer = require("ui/widget/container/framecontainer")
local Geom = require("ui/geometry")
local GestureRange = require("ui/gesturerange")
local HorizontalGroup = require("ui/widget/horizontalgroup")
local HorizontalSpan = require("ui/widget/horizontalspan")
local InputContainer = require("ui/widget/container/inputcontainer")
local LeftContainer = require("ui/widget/container/leftcontainer")
local OverlapGroup = require("ui/widget/overlapgroup")
local RightContainer = require("ui/widget/container/rightcontainer")
local UIManager = require("ui/uimanager")
local VerticalGroup = require("ui/widget/verticalgroup")
local VerticalSpan = require("ui/widget/verticalspan")
local UI = require("librimela/ui")
local Screen = Device.screen

local function hex(c) return Blitbuffer.colorFromString(c) end

local Sheet = InputContainer:extend{
    title = nil,
    build = nil,     -- function(sheet, width) -> widget
    on_close = nil,
    from_top = false, -- 4.1.1: the card hangs from the top edge (drawer pulled down)
    name = "librimela_sheet",
}

Sheet.MARGIN = 10   -- logical px around the card (as the Aa panel)
Sheet.PAD = 22

function Sheet:init()
    local sw, sh = Screen:getWidth(), Screen:getHeight()
    local margin = UI.px(Sheet.MARGIN)
    local pad = UI.px(Sheet.PAD)
    local bs = Screen:scaleBySize(1)
    local card_w = sw - 2 * margin
    local inner = card_w - 2 * pad - 2 * bs
    self.inner_w = inner

    local handle = CenterContainer:new{ dimen = Geom:new{ w = inner, h = UI.px(14) },
        FrameContainer:new{ width = UI.px(46), height = UI.px(5), padding = 0, margin = 0, bordersize = 0,
            radius = UI.px(3), background = hex("#BDBDBD"), VerticalSpan:new{ width = 0 } } }
    local th = UI.px(46)
    local done = UI.Tap:new{ name = "sheet_done", callback = function() self:close() end,
        CenterContainer:new{ dimen = Geom:new{ w = UI.px(80), h = th }, UI.text("Fine", 17, { bold = true }) } }
    local title_row = OverlapGroup:new{ dimen = Geom:new{ w = inner, h = th },
        LeftContainer:new{ dimen = Geom:new{ w = inner, h = th },
            UI.text(self.title or "", 20, { bold = true, max_width = inner - UI.px(100) }) },
        RightContainer:new{ dimen = Geom:new{ w = inner, h = th }, done },
    }
    local ok, content = pcall(self.build, self, inner)
    if not ok then
        require("logger").warn("LibriMela sheet:", content)
        content = UI.text("Non disponibile.", 16, { color = UI.COLOR.text2 })
    end
    self.frame = FrameContainer:new{
        background = Blitbuffer.COLOR_WHITE,
        bordersize = bs, color = hex("#C4C4C4"),
        radius = UI.px(30), padding = pad, padding_top = UI.px(8), margin = 0,
        VerticalGroup:new{ align = "left", handle, title_row, VerticalSpan:new{ width = UI.px(6) }, content },
    }
    local row = HorizontalGroup:new{ HorizontalSpan:new{ width = margin }, self.frame }
    if self.from_top then
        -- drawer: the card under the top edge, the handle at its bottom (swipe up closes)
        self.frame[1] = VerticalGroup:new{ align = "left", title_row, VerticalSpan:new{ width = UI.px(6) }, content,
            VerticalSpan:new{ width = UI.px(8) }, handle }
        self.frame.padding_top = pad
        self.frame.padding_bottom = UI.px(8)
        self[1] = VerticalGroup:new{ align = "left", VerticalSpan:new{ width = margin }, row }
    else
        self[1] = BottomContainer:new{
            dimen = Geom:new{ x = 0, y = 0, w = sw, h = sh - margin },
            row,
        }
    end
    self.ges_events = {
        TapClose = { GestureRange:new{ ges = "tap", range = Geom:new{ x = 0, y = 0, w = sw, h = sh } } },
        SwipeClose = { GestureRange:new{ ges = "swipe", range = Geom:new{ x = 0, y = 0, w = sw, h = sh } } },
    }
    if Device:hasKeys() then
        self.key_events = { Close = { { Device.input.group.Back } } }
    end
end

function Sheet:onShow()
    UIManager:setDirty(self, function() return "ui", self.frame.dimen end)
end

function Sheet:onCloseWidget()
    UIManager:setDirty(nil, function() return "ui", self.frame.dimen end)
end

function Sheet:close()
    UIManager:close(self)
    if self.on_close then self.on_close() end
end

function Sheet:onClose() self:close(); return true end

function Sheet:onTapClose(_, ges)
    if self.frame.dimen and ges and ges.pos and ges.pos:notIntersectWith(self.frame.dimen) then
        self:close()
    end
    return true
end

--- Swipe down on the sheet closes it (as on iOS), swipe up on a drawer from the top;
-- other swipes are swallowed.
function Sheet:onSwipeClose(_, ges)
    local dir = ges and ges.direction
    if dir == (self.from_top and "north" or "south") then self:close() end
    return true
end

--- Rebuild in place after a change (the new choice shows selected at once).
function Sheet:rebuild()
    local old = self.frame and self.frame.dimen and self.frame.dimen:copy()
    self:free()
    self:init()
    UIManager:setDirty(self, function()
        local d = self.frame.dimen
        return "ui", (old and d) and old:combine(d) or d
    end)
end

--------------------------------------------------------------------------
-- Content helpers
--------------------------------------------------------------------------

--- Small grey heading of a section.
function Sheet.section(label, w)
    return LeftContainer:new{ dimen = Geom:new{ w = w, h = UI.px(34) },
        UI.text(label, 14, { color = UI.COLOR.text2, max_width = w }) }
end

--- Segmented choices; more than `max` items (default 5) wrap on several rows.
function Sheet.choices(o)
    local max = o.max or 5
    local items = o.items
    if #items <= max then
        return UI.segmented{ width = o.width, height = o.height or 46, items = items }
    end
    local vg = VerticalGroup:new{ align = "left" }
    for i = 1, #items, max do
        local chunk = {}
        for j = i, math.min(#items, i + max - 1) do table.insert(chunk, items[j]) end
        if #vg > 0 then table.insert(vg, VerticalSpan:new{ width = UI.px(6) }) end
        local w = math.floor(o.width * #chunk / max)
        table.insert(vg, UI.segmented{ width = w, height = o.height or 46, items = chunk })
    end
    return vg
end

return Sheet
