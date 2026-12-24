--[[
LibriMela 4.14.0 - the menu of a text selection as a card (reader mockup «Selezione»,
approved on 15/12/2026).

  ● ● ● ● ●                                  [ ✎ | U | ▭ ]   (colour, style)
  ┌──────────────────────────────────────────────────────────┐
  │  Evidenzia     Nota      Copia    Dizionario    Altro      │  (black capsule)
  └──────────────────────────────────────────────────────────┘
  12 parole                                 Altro: Cerca, Traduci, Wikipedia

A white card with a black border, next to the selection (below it when it fits,
else above, else in the middle). The colour and the style are kept on the selection
(selected_text.color / .drawer, which ReaderHighlight:saveHighlight reads before its
own defaults); the five actions are KOReader's own buttons (_highlight_buttons:
02_highlight, 04_add_note, 03_copy, 06_dictionary), called as KOReader's menu calls
them; «Altro» opens KOReader's own menu, with every button (Seleziona, Cerca,
Traduci, Wikipedia and those of other plugins). A tap outside closes the card and
clears the selection, as KOReader's menu does.

Opened instead of KOReader's menu by a reversible class hook on
ReaderHighlight:onShowHighlightMenu, only in the standalone interface with the
windows restyled (setting menu_restyle); any error leaves KOReader's menu.
--]]
local logger = require("logger")

local Sel = {}

--------------------------------------------------------------------------
-- Pure helpers (tested)
--------------------------------------------------------------------------

--- Words in the selected text.
function Sel.wordCount(text)
    if type(text) ~= "string" then return 0 end
    local n = 0
    for _ in text:gmatch("%S+") do n = n + 1 end
    return n
end

--- The caption on the left (pure): no «0 parole» when the selection has no text.
-- 4.14.1: no «trascina le stanghette» (KOReader has no handles to drag; to change the
-- selection there is «Seleziona» in «Altro»).
function Sel.caption(n)
    if not n or n < 1 then return "" end
    return n == 1 and "1 parola" or (n .. " parole")
end

--- Top of a card `card_h` high on a screen `screen_h` high, next to the selection
-- boxes (screen coordinates): below them when it fits, else above, else in the middle.
function Sel.cardY(boxes, screen_h, card_h, pad)
    local middle = math.floor((screen_h - card_h) / 2)
    if type(boxes) ~= "table" or #boxes == 0 then return middle end
    local y0, y1 = math.huge, -math.huge
    for _, b in ipairs(boxes) do
        if type(b) == "table" and tonumber(b.y) and tonumber(b.h) then
            y0 = math.min(y0, b.y)
            y1 = math.max(y1, b.y + b.h)
        end
    end
    if y0 == math.huge then return middle end
    if y1 + pad + card_h <= screen_h - pad then return y1 + pad end
    if y0 - pad - card_h >= pad then return y0 - pad - card_h end
    return middle
end

-- the mockup's colours, for KOReader's names (on the Colorsoft); gray is KOReader's
-- colour for black and white screens, always there
Sel.COLORS = {
    { name = "yellow", hex = "#F2C230" },
    { name = "orange", hex = "#E4570F" },
    { name = "green", hex = "#3E9A55" },
    { name = "blue", hex = "#2F6FC0" },
    { name = "gray", hex = "#999999" },
}

--- The colours to offer: those KOReader knows (Blitbuffer.HIGHLIGHT_COLORS) and gray.
function Sel.colors()
    local ok, BB = pcall(require, "ffi/blitbuffer")
    local known = ok and type(BB) == "table" and BB.HIGHLIGHT_COLORS or {}
    local out = {}
    for _, c in ipairs(Sel.COLORS) do
        if c.name == "gray" or known[c.name] then out[#out + 1] = c end
    end
    return out
end

Sel.STYLES = { "lighten", "underscore", "invert" }

-- KOReader's buttons in the black capsule, in the mockup's order, by the name after the
-- number of their key: KOReader's «02_highlight» and LibriMela's reorder «01_highlight»
-- (highlights.lua, Apple Books order) are the same button
Sel.ACTIONS = {
    { id = "highlight", label = "Evidenzia", icon = "sel-highlight", name = "sel_highlight" },
    { id = "add_note", label = "Nota", icon = "sel-note", name = "sel_note" },
    { id = "copy", label = "Copia", icon = "sel-copy", name = "sel_copy" },
    { id = "dictionary", label = "Dizionario", icon = "sel-dict", name = "sel_dict" },
}

--- «02_highlight» -> «highlight» (pure).
function Sel.buttonId(key)
    return (tostring(key):gsub("^%d+_", ""))
end

local function sortedKeys(t)
    local keys = {}
    for k in pairs(t) do keys[#keys + 1] = k end
    table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
    return keys
end

--- KOReader's buttons of this selection, in its order: { key, button }, only those it
-- would show (show_in_highlight_dialog_func).
function Sel.buttons(rh, index)
    local list = {}
    local all = type(rh) == "table" and rh._highlight_buttons
    if type(all) ~= "table" then return list end
    for _, key in ipairs(sortedKeys(all)) do
        local fn = all[key]
        local ok, b = pcall(fn, rh, index)
        if ok and type(b) == "table" and (not b.show_in_highlight_dialog_func or b.show_in_highlight_dialog_func()) then
            list[#list + 1] = { key = key, button = b }
        end
    end
    return list
end

--- The caption on the right: what «Altro» holds besides the four actions.
function Sel.moreText(list)
    local main, names = {}, {}
    for _, a in ipairs(Sel.ACTIONS) do main[a.id] = true end
    for _, e in ipairs(list) do
        local t = e.button.text
        if not main[Sel.buttonId(e.key)] and type(t) == "string" and t ~= "" then names[#names + 1] = t end
    end
    if #names == 0 then return nil end
    return "Altro: " .. table.concat(names, ", ")
end

--------------------------------------------------------------------------
-- The card
--------------------------------------------------------------------------

local function hex(c) return require("ffi/blitbuffer").colorFromString(c) end
-- 4.14.1: a highlight colour as KOReader paints its highlights (inverted in night mode, so
-- that the screen's inversion gives it back)
local function hlHex(c)
    local UI = require("librimela/ui")
    return hex(UI.paintHex(c, true, UI.nightMode()) or c)
end

local function selectionBoxes(rh)
    local st = rh.selected_text
    if type(st) ~= "table" then return nil end
    if type(st.sboxes) == "table" then return st.sboxes end
    -- PDFs and comics: page boxes, turned into screen boxes as KOReader does
    if type(st.pboxes) == "table" and rh.view and rh.view.pageToScreenTransform and st.pos0 then
        local out = {}
        for _, b in ipairs(st.pboxes) do
            local ok, s = pcall(rh.view.pageToScreenTransform, rh.view, st.pos0.page, b)
            if ok and s then out[#out + 1] = s end
        end
        return out
    end
    return nil
end

local Card -- lazily made InputContainer class

local function cardClass()
    if Card then return Card end
    local InputContainer = require("ui/widget/container/inputcontainer")
    local GestureRange = require("ui/gesturerange")
    local Geom = require("ui/geometry")
    local UIManager = require("ui/uimanager")
    Card = InputContainer:extend{ rh = nil, index = nil, region = nil, name = "librimela_selection" }

    function Card:init()
        local Screen = require("device").screen
        self.ges_events = {
            TapOutside = { GestureRange:new{ ges = "tap", range = function()
                return Geom:new{ x = 0, y = 0, w = Screen:getWidth(), h = Screen:getHeight() }
            end } },
        }
        self:rebuild()
    end

    function Card:rebuild()
        local Screen = require("device").screen
        local card = Sel.build(self.rh, self.index, self)
        self[1] = card
        local size = card:getSize()
        local sw, sh = Screen:getWidth(), Screen:getHeight()
        local pad = require("librimela/ui").px(8)
        local y = Sel.cardY(selectionBoxes(self.rh), sh, size.h, pad)
        self.region = Geom:new{ x = math.floor((sw - size.w) / 2), y = y, w = size.w, h = size.h }
        self.dimen = self.region
    end

    --- 4.14.1: an error while painting or drawing again closes the card and opens
    -- KOReader's menu (it would stop KOReader at each repaint, or inside a tap).
    function Card:fallback(err)
        logger.warn("LibriMela selection card: KOReader's menu instead:", err)
        self._lm_broken = true
        local rh, index = self.rh, self.index
        self:dismiss(false)
        if Sel._native then pcall(Sel._native, rh, index) end
    end

    function Card:paintTo(bb)
        local r = self.region
        if self._lm_broken or not (self[1] and r) then return end
        local ok, err = pcall(self[1].paintTo, self[1], bb, r.x, r.y)
        if not ok then
            self._lm_broken = true
            UIManager:nextTick(function() self:fallback(err) end)
        end
    end

    --- After a colour or a style: the card drawn again in place.
    function Card:refresh()
        local old = self.region
        local ok, err = pcall(self.rebuild, self)
        if not ok then return self:fallback(err) end
        UIManager:setDirty(self, function() return "ui", old and old:combine(self.region) or self.region end)
    end

    function Card:inside(pos)
        local r = self.region
        return r and pos and pos.x >= r.x and pos.y >= r.y and pos.x <= r.x + r.w and pos.y <= r.y + r.h
    end

    function Card:onTapOutside(_, ges)
        if ges and self:inside(ges.pos) then return true end
        self:dismiss(true)
        return true
    end

    --- Close the card; `clear` = also the selection (a tap outside, Back).
    function Card:dismiss(clear)
        local rh = self.rh
        UIManager:close(self)
        if rh and rh.highlight_dialog == self then rh.highlight_dialog = nil end
        if clear and rh and rh.hold_pos and rh.clear then rh:clear() end
    end

    function Card:onClose()
        self:dismiss(true)
        return true
    end

    function Card:onCloseWidget()
        local r = self.region
        if r then UIManager:setDirty(nil, function() return "ui", r end) end
    end

    return Card
end

--- The card's content for the selection of `rh` (a widget), or an error.
function Sel.build(rh, index, card)
    local FrameContainer = require("ui/widget/container/framecontainer")
    local CenterContainer = require("ui/widget/container/centercontainer")
    local HorizontalGroup = require("ui/widget/horizontalgroup")
    local VerticalGroup = require("ui/widget/verticalgroup")
    local HorizontalSpan = require("ui/widget/horizontalspan")
    local VerticalSpan = require("ui/widget/verticalspan")
    local TextWidget = require("ui/widget/textwidget")
    local OverlapGroup = require("ui/widget/overlapgroup")
    local Geom = require("ui/geometry")
    local UI = require("librimela/ui")
    local Tok = require("librimela/tokens")
    local Screen = require("device").screen
    local px = UI.px

    local list = Sel.buttons(rh, index)
    local by_key = {}
    for _, e in ipairs(list) do by_key[Sel.buttonId(e.key)] = e.button end
    local st = rh.selected_text
    local hl = rh.view and rh.view.highlight or {}
    local color = st.color or hl.saved_color
    local drawer = st.drawer or hl.saved_drawer

    local w = math.min(Screen:getWidth() - 2 * px(16), px(600))
    local pad = px(14)
    local inner = w - 2 * pad
    local thin = Screen:scaleBySize(1)
    local vg = VerticalGroup:new{ align = "left" }

    -- colours on the left, the style on the right
    local row = HorizontalGroup:new{ align = "center" }
    local d, dgap = px(36), px(10)
    local used = 0
    for i, c in ipairs(Sel.colors()) do
        local on = c.name == color
        local ring = px(2)
        local function disc(size, bg, border, bw)
            return FrameContainer:new{ width = size, height = size, padding = 0, margin = 0,
                radius = math.floor(size / 2), bordersize = bw, color = border and hex(border) or nil,
                -- KOReader's FrameContainer takes its size from its content, not `width`
                background = bg == Tok.COLOR.surface and hex(bg) or hlHex(bg), CenterContainer:new{ dimen = Geom:new{ w = size - 2 * bw, h = size - 2 * bw },
                    VerticalSpan:new{ width = 0 } } }
        end
        local dot
        if on then
            -- the chosen one: a black ring, white gap, the colour inside (mockup)
            local core = disc(d - 4 * ring, c.hex, nil, 0)
            core.overlap_offset = { 2 * ring, 2 * ring }
            dot = OverlapGroup:new{ dimen = Geom:new{ w = d, h = d },
                disc(d, Tok.COLOR.surface, Tok.COLOR.ink, ring), core }
        else
            -- a thin grey edge: a pale yellow on white stays visible on e-ink
            dot = disc(d, c.hex, Tok.COLOR.border, thin)
        end
        table.insert(row, UI.Tap:new{ name = "sel_color_" .. c.name, dot, callback = function()
            st.color = c.name
            if card then card:refresh() end
        end })
        used = used + d
        if i < #Sel.colors() then table.insert(row, HorizontalSpan:new{ width = dgap }); used = used + dgap end
    end
    local sh, sb = px(40), px(46)
    local seg = HorizontalGroup:new{ align = "center" }
    for _, s in ipairs(Sel.STYLES) do
        local on = s == drawer
        local ih = sh - 2 * px(3)
        local btn = FrameContainer:new{
            width = sb, height = ih, padding = 0, margin = 0, radius = math.floor(ih / 2), bordersize = 0,
            background = on and hex(Tok.COLOR.ink) or nil,
            CenterContainer:new{ dimen = Geom:new{ w = sb, h = ih }, UI.icon("style-" .. s .. (on and "-on" or ""), 20) },
        }
        table.insert(seg, UI.Tap:new{ name = "sel_style_" .. s, btn, callback = function()
            st.drawer = s
            if card then card:refresh() end
        end })
    end
    local segw = #Sel.STYLES * sb + 2 * px(3)
    local seg_box = FrameContainer:new{
        width = segw, height = sh, padding = 0, margin = 0, radius = math.floor(sh / 2), bordersize = 0,
        background = hex(Tok.COLOR.fill),
        CenterContainer:new{ dimen = Geom:new{ w = segw, h = sh }, seg },
    }
    table.insert(row, HorizontalSpan:new{ width = math.max(px(8), inner - used - segw) })
    table.insert(row, seg_box)
    table.insert(vg, row)
    table.insert(vg, VerticalSpan:new{ width = px(14) })

    -- the black capsule: KOReader's four buttons and «Altro»
    local acts = {}
    for _, a in ipairs(Sel.ACTIONS) do
        local b = by_key[a.id]
        -- 4.14.1: not the buttons KOReader turns off («…» on a highlight already made has no
        -- «Evidenzia» or «Aggiungi nota»: they would make a second, equal highlight)
        local on = b and b.enabled
        if type(on) == "function" then
            local okE, v = pcall(on)
            on = okE and v
        end
        if b and b.callback and on ~= false then
            acts[#acts + 1] = { label = a.label, icon = a.icon, name = a.name, callback = function() b.callback() end }
        end
    end
    acts[#acts + 1] = { label = "Altro", icon = "sel-more", name = "sel_more", callback = function()
        if card then card:dismiss(false) end
        if Sel._native then Sel._native(rh, index) end
    end }
    local bh = px(60)
    local cw = math.floor(inner / #acts)
    local bar = HorizontalGroup:new{ align = "center" }
    for _, a in ipairs(acts) do
        local cell = CenterContainer:new{ dimen = Geom:new{ w = cw, h = bh },
            VerticalGroup:new{ align = "center",
                UI.icon(a.icon, 20),
                VerticalSpan:new{ width = px(2) },
                TextWidget:new{ text = a.label, face = UI.face(12), bold = true, padding = 0,
                    max_width = cw - px(4), fgcolor = hex(Tok.COLOR.surface) } } }
        table.insert(bar, UI.Tap:new{ name = a.name, callback = a.callback, cell })
    end
    table.insert(vg, FrameContainer:new{
        width = inner, height = bh, padding = 0, margin = 0, radius = math.floor(bh / 2), bordersize = 0,
        background = hex(Tok.COLOR.ink), bar })
    table.insert(vg, VerticalSpan:new{ width = px(10) })

    -- the caption: how much is selected, and what «Altro» holds
    local n = Sel.wordCount(st.text)
    local left = TextWidget:new{ text = Sel.caption(n),
        face = UI.face(12), padding = 0, max_width = math.floor(inner / 2) - px(4), fgcolor = hex(Tok.COLOR.text2) }
    local cap = HorizontalGroup:new{ align = "center", HorizontalSpan:new{ width = px(6) }, left }
    local more = Sel.moreText(list)
    if more then
        local right = TextWidget:new{ text = more, face = UI.face(12), padding = 0,
            max_width = math.floor(inner / 2) - px(8), fgcolor = hex(Tok.COLOR.text2) }
        table.insert(cap, HorizontalSpan:new{ width = math.max(px(4), inner - px(12) - left:getSize().w - right:getSize().w) })
        table.insert(cap, right)
    end
    table.insert(vg, cap)

    return FrameContainer:new{
        width = w, padding = pad, margin = 0, radius = px(20), bordersize = px(2),
        color = hex(Tok.COLOR.ink), background = hex(Tok.COLOR.surface), vg }
end

--- Show the card for the selection of ReaderHighlight `rh`; nil when there is nothing
-- of KOReader's to build it from (KOReader's menu then).
function Sel.show(rh, index)
    if type(rh) ~= "table" or type(rh.selected_text) ~= "table" then return nil end
    if #Sel.buttons(rh, index) == 0 then return nil end
    local card = cardClass():new{ rh = rh, index = index }
    rh.highlight_dialog = card
    require("ui/uimanager"):show(card, function() return "ui", card.region end)
    return card
end

--------------------------------------------------------------------------
-- Hook (class level, once; reversible)
--------------------------------------------------------------------------
Sel._hooks = nil

function Sel.enabled()
    local ok, TMR = pcall(require, "librimela/touch_menu")
    return ok and TMR.enabled() or false
end

function Sel.install(ReaderHighlight)
    if Sel._hooks then return true end
    if ReaderHighlight == nil then
        local ok, C = pcall(require, "apps/reader/modules/readerhighlight")
        ReaderHighlight = ok and C or nil
    end
    Sel._hooks = {}
    require("librimela/hooks").hook(Sel._hooks, ReaderHighlight, "onShowHighlightMenu", function(orig)
        -- «Altro» in the card opens KOReader's own menu
        Sel._native = orig
        return function(self, index, ...)
            if Sel.enabled() and self.selected_text then
                local ok, res = pcall(Sel.show, self, index)
                if ok and res then return true end
                if not ok then
                    logger.warn("LibriMela selection: KOReader's menu kept:", res)
                    self.highlight_dialog = nil
                end
            end
            return orig(self, index, ...)
        end
    end)
    return true
end

function Sel.installed() return Sel._hooks ~= nil end

function Sel.uninstall()
    require("librimela/hooks").unhook(Sel._hooks)
    Sel._hooks = nil
    Sel._native = nil
end

return Sel
