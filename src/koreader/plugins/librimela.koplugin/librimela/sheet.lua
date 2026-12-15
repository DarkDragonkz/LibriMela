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
local Tok = require("librimela/tokens")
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

--- Tallest content that fits on a screen `sh` px high: the card keeps its margins, the
-- handle, the title row (`th`) and its paddings (`px` scales logical px).
function Sheet.maxContentHeight(sh, margin, pad, bs, th, px)
    return sh - 2 * margin - px(8) - pad - 2 * bs - px(14) - th - px(6)
end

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
            radius = UI.px(3), background = hex(Tok.COLOR.border), VerticalSpan:new{ width = 0 } } }
    -- D98 «Mela × giornale»: serif title, «FINE» in capitals, a black rule under them
    local th = UI.px(46)
    local rule_h = UI.px(Tok.LENGTH.rule_row)
    local okW, W = pcall(require, "librimela/standalone/widgets")
    local title_face = okW and type(W) == "table" and W.serifFace and W.serifFace(Tok.FONT_SIZE.heading + 2, true)
        or UI.face(20)
    local done_label = okW and type(W) == "table" and W.capsText and W.capsText("Fine", Tok.FONT_SIZE.label + 1)
        or UI.text("Fine", 17, { bold = true })
    local done = UI.Tap:new{ name = "sheet_done", callback = function() self:close() end,
        RightContainer:new{ dimen = Geom:new{ w = UI.px(80), h = th - rule_h }, done_label } }
    local title_row = VerticalGroup:new{ align = "left",
        OverlapGroup:new{ dimen = Geom:new{ w = inner, h = th - rule_h },
            LeftContainer:new{ dimen = Geom:new{ w = inner, h = th - rule_h },
                UI.text(self.title or "", nil, { face = title_face, bold = true, max_width = inner - UI.px(100) }) },
            RightContainer:new{ dimen = Geom:new{ w = inner, h = th - rule_h }, done },
        },
        UI.Block:new{ width = inner, height = rule_h, color = "ink" },
    }
    local function build(width)
        local ok, w = pcall(self.build, self, width)
        if not ok then
            require("logger").warn("LibriMela sheet:", w)
            w = UI.text("Non disponibile.", 16, { color = UI.COLOR.text2 })
        end
        return w
    end
    local content = build(inner)
    -- 4.10.10: content taller than the screen (Ordina e filtra in landscape) scrolls inside
    -- the card, so the title and «Fine» stay on screen
    local max_h = Sheet.maxContentHeight(sh, margin, pad, bs, th, UI.px)
    local okh, size = pcall(function() return content:getSize() end)
    if okh and size and size.h > max_h then
        local ScrollableContainer = require("ui/widget/container/scrollablecontainer")
        local sbw = ScrollableContainer:getScrollbarWidth()
        if content.free then content:free() end
        content = ScrollableContainer:new{
            dimen = Geom:new{ w = inner, h = max_h },
            show_parent = self,
            build(inner - sbw),
        }
        -- a choice rebuilds the sheet: keep the place the user scrolled to
        if self._scroll_offset then UI.restoreScroll(content, self._scroll_offset) end
        self.scroller = content
    else
        self.scroller = nil
    end
    self.frame = FrameContainer:new{
        background = Blitbuffer.COLOR_WHITE,
        bordersize = bs, color = hex(Tok.COLOR.border),
        radius = UI.px(Tok.LENGTH.radius_sheet), padding = pad, padding_top = UI.px(8), margin = 0,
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
        -- 4.10.16 (group 4, item 5): a white backdrop as wide as the screen, from the
        -- card's top to the bottom edge: the tab bar no longer peeks beside the card
        self.backdrop = FrameContainer:new{
            background = Blitbuffer.COLOR_WHITE, bordersize = 0, margin = 0, padding = 0,
            padding_bottom = margin,
            HorizontalGroup:new{ HorizontalSpan:new{ width = margin }, self.frame, HorizontalSpan:new{ width = margin } },
        }
        self[1] = BottomContainer:new{
            dimen = Geom:new{ x = 0, y = 0, w = sw, h = sh },
            self.backdrop,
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

--- The region the sheet covers: the backdrop (bottom sheets) or the card (drawer).
function Sheet:area()
    return (self.backdrop and self.backdrop.dimen) or self.frame.dimen
end

function Sheet:onShow()
    UIManager:setDirty(self, function() return "ui", self:area() end)
end

function Sheet:onCloseWidget()
    UIManager:setDirty(nil, function() return "ui", self:area() end)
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
    local old_d = self.frame and self:area()
    local old = old_d and old_d.copy and old_d:copy()
    -- 4.10.19 (review LM-ui A1): the scroller being replaced frees its canvas (a
    -- screen-sized blitbuffer) and gives its place to the new one
    if self.scroller then
        self._scroll_offset = UI.releaseScroller(self.scroller)
        self.scroller = nil
    end
    self:free()
    self:init()
    UIManager:setDirty(self, function()
        local d = self:area()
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
