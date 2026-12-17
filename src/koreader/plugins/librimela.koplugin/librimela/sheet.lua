--[[--
LibriMela design system (D4.2/D4.3) - bottom sheet.

The "sheet": a panel that rises from the bottom, with a title,
a "Fine" button and its content (sections of segmented choices, rows, buttons).
Tap outside or Back closes it. Content is built by `build(sheet, width)` and
rebuilt in place after a change (`sheet:rebuild()`), so a choice is applied at
once and shown selected. E-Ink (4.12.0): as wide as the screen, a straight heavy
black rule towards the page, no shadow.

    Sheet:new{ title = "Filtri", build = function(sheet, w) return widget end,
               on_close = fn }
    Sheet.section(label, w)                     small grey heading
    Sheet.choices{ width, items = { {text, selected, callback, name}, ... } }
]]

local Blitbuffer = require("ffi/blitbuffer")
local BottomContainer = require("ui/widget/container/bottomcontainer")
local Device = require("device")
local FrameContainer = require("ui/widget/container/framecontainer")
local Geom = require("ui/geometry")
local GestureRange = require("ui/gesturerange")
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


local Sheet = InputContainer:extend{
    title = nil,
    build = nil,     -- function(sheet, width) -> widget
    on_close = nil,
    from_top = false, -- 4.1.1: the card hangs from the top edge (drawer pulled down)
    name = "librimela_sheet",
    done_text = "Fine", -- 4.13: «Annulla» for a sheet of actions («Spegni, riavvia»)
    bottom_gap = 0,     -- 4.13: px left free under the sheet (LibriMela's tab bar shows)
}

Sheet.PAD = 22
-- 4.12.0 (reader mockups, 15/12/2026): the sheet is as wide as the screen, with a
-- straight heavy black rule on top instead of rounded corners and a grab bar;
-- the page stays visible above it (at least TOP_ROOM).
-- 4.14.4 (screen tour on the Kindle copy, 16/12/2026): 60 cut the serif title of the
-- screen in half («Ordina e filtra» in Libreria). 94 = screen margin 6 + status bar 30 +
-- title row W.LARGE_HEAD_H 50 + 8: a tall sheet lays its rule on the title's rule.
-- 4.16.0 (L-1): the head is lower (row 32 + 6): 74.
Sheet.TOP_ROOM = 6 + 30 + Tok.LENGTH.head_row + Tok.LENGTH.head_gap
Sheet.PAD_TOP = 6
Sheet.PAD_BOTTOM = 16

--- Tallest content that fits on a screen `sh` px high: the page keeps TOP_ROOM above
-- the sheet; the heavy rule, the title row (`th`) and the paddings take the rest
-- (`px` scales logical px).
function Sheet.maxContentHeight(sh, th, px)
    return sh - px(Sheet.TOP_ROOM) - px(Tok.LENGTH.rule_heavy) - px(Sheet.PAD_TOP) - th - px(6)
        - px(Sheet.PAD_BOTTOM)
end

function Sheet:init()
    local sw, sh = Screen:getWidth(), Screen:getHeight()
    local pad = UI.px(Sheet.PAD)
    local inner = sw - 2 * pad
    self.inner_w = inner
    -- the edge towards the page: a straight heavy black rule as wide as the screen
    local edge = UI.Block:new{ width = sw, height = UI.px(Tok.LENGTH.rule_heavy), color = "ink" }
    -- D98 «Mela × giornale»: serif title, «FINE» in capitals, a black rule under them
    local th = UI.px(46)
    local rule_h = UI.px(Tok.LENGTH.rule_row)
    local okW, W = pcall(require, "librimela/standalone/widgets")
    local title_face = okW and type(W) == "table" and W.serifFace and W.serifFace(Tok.FONT_SIZE.heading + 2, true)
        or UI.face(20)
    local done_label = okW and type(W) == "table" and W.capsText and W.capsText(self.done_text or "Fine", Tok.FONT_SIZE.label + 1)
        or UI.text(self.done_text or "Fine", 17, { bold = true })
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
    local max_h = Sheet.maxContentHeight(sh, th, UI.px)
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
        background = Blitbuffer.COLOR_WHITE, bordersize = 0, margin = 0,
        padding = pad, padding_top = UI.px(Sheet.PAD_TOP), padding_bottom = UI.px(Sheet.PAD_BOTTOM),
        VerticalGroup:new{ align = "left", title_row, VerticalSpan:new{ width = UI.px(6) }, content },
    }
    if self.from_top then
        -- drawer: the sheet hangs from the top edge, the heavy rule at its bottom (swipe up closes)
        -- (review of 4.12.0: the area to repaint must hold the rule too, or a rebuild or
        -- closing left it on the page)
        self.frame.padding_top = pad
        self.backdrop = FrameContainer:new{ bordersize = 0, margin = 0, padding = 0,
            VerticalGroup:new{ align = "left", self.frame, edge } }
        self[1] = self.backdrop
    else
        -- the page above, then the rule and the sheet down to the bottom edge
        self.backdrop = FrameContainer:new{ bordersize = 0, margin = 0, padding = 0,
            VerticalGroup:new{ align = "left", edge, self.frame } }
        local bottom = self.backdrop
        if (self.bottom_gap or 0) > 0 then
            bottom = VerticalGroup:new{ align = "left", self.backdrop, VerticalSpan:new{ width = self.bottom_gap } }
        end
        self[1] = BottomContainer:new{
            dimen = Geom:new{ x = 0, y = 0, w = sw, h = sh },
            bottom,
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

--- The region the sheet covers, its black rule included.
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
