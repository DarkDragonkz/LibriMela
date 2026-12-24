--[[--
LibriMela 4.14.0 - KOReader's dictionary as a sheet of the reader (mockup
«Dizionario», approved 15/12/2026).

KOReader's DictQuickLookup stays: results, swipes between dictionaries, the
results menu, editing the word, Wikipedia, HTML dictionaries, scrolling and
every callback are KOReader's. Only the look changes, before and after it
builds the window:

* as wide as the screen, against the bottom edge with a heavy black rule on
  top (against the top edge, rule at the bottom, when the word would be
  covered); KOReader's own placement when neither fits;
* header: the dictionary's name as a capital label after a small square
  (orange on the Colorsoft), «FINE» in capitals instead of ✕;
* the word in the serif, larger;
* the buttons as capsules: Evidenzia, Wikipedia, Nel libro in a row (‹ › at
  its ends with more than one result), then «Aggiungi al vocabolario» as the
  black capsule. «Chiudi» goes (FINE, a tap outside). A layout the user set
  in KOReader keeps its order and only gets the capsules.

Only with "Menu e finestre di KOReader ridisegnati" on (touch_menu.enabled).
Any error leaves KOReader's window (pcall).
]]

local logger = require("logger")

local Dict = {}

Dict.WORD_SIZE = 34
Dict.TEXT_SIZE = 17
Dict.ROW = { "highlight", "wikipedia", "search" }
Dict.LABELS = { search = "Nel libro" }
-- KOReader's buttons that the sheet does without (FINE and a tap outside close it)
Dict.DROP = { close = true }

Dict._building = nil

function Dict.enabled()
    local ok, TMR = pcall(require, "librimela/touch_menu")
    return ok and TMR.enabled() or false
end

--- The window KOReader is building right now (TitleBar and ButtonTable look it up).
function Dict.isBuilding(w)
    return w ~= nil and Dict._building ~= nil and w == Dict._building
end

local function copy(e)
    local c = {}
    for k, v in pairs(e) do c[k] = v end
    return c
end

--- Pure: KOReader's rows of buttons (entries with an `id`) in the mockup's order.
-- o = { multi = more than one result, nav_w = width of ‹ and › }.
function Dict.arrange(rows, o)
    o = o or {}
    local by, order = {}, {}
    for _, row in ipairs(rows or {}) do
        for _, e in ipairs(row) do
            if type(e) == "table" then
                if e.id and by[e.id] == nil then by[e.id] = e end
                order[#order + 1] = e
            end
        end
    end
    local used = {}
    local function take(id)
        local e = by[id]
        if not e or used[id] then return nil end
        used[id] = true
        local c = copy(e)
        if Dict.LABELS[id] and c.text then c.text = Dict.LABELS[id] end
        return c
    end
    local main = {}
    for _, id in ipairs(Dict.ROW) do
        local e = take(id)
        if e then main[#main + 1] = e end
    end
    if o.multi then
        local prev, nxt = take("prev_dict"), take("next_dict")
        if prev then prev.width = o.nav_w; table.insert(main, 1, prev) end
        if nxt then nxt.width = o.nav_w; main[#main + 1] = nxt end
    else
        used.prev_dict, used.next_dict = true, true
    end
    local out = {}
    if #main > 0 then out[#out + 1] = main end
    local vocab = take("vocabulary")
    if vocab then out[#out + 1] = { vocab } end
    -- anything else (a link, buttons of other plugins), three per row, as KOReader had them
    local rest = {}
    for _, e in ipairs(order) do
        if not (e.id and (used[e.id] or Dict.DROP[e.id])) then
            if e.id then used[e.id] = true end
            rest[#rest + 1] = e
            if #rest == 3 then out[#out + 1] = rest; rest = {} end
        end
    end
    if #rest > 0 then out[#out + 1] = rest end
    return out
end

--- Pure: where the sheet goes so the word stays visible. `boxes` = the word's
-- boxes on screen; "bottom" or "top". When neither edge leaves the whole word
-- visible (a tall sheet, a word split over two lines), the edge farther from it.
function Dict.dock(boxes, screen_h, sheet_h, gap)
    gap = gap or 0
    if type(boxes) ~= "table" or #boxes == 0 then return "bottom" end
    local top, bottom
    for _, b in ipairs(boxes) do
        if type(b) == "table" and b.y and b.h then
            top = (top == nil or b.y < top) and b.y or top
            bottom = (bottom == nil or b.y + b.h > bottom) and (b.y + b.h) or bottom
        end
    end
    if not top then return "bottom" end
    if bottom + gap <= screen_h - sheet_h then return "bottom" end
    if top - gap >= sheet_h then return "top" end
    return (top + bottom) / 2 < screen_h / 2 and "bottom" or "top"
end

local function isButton(w)
    return type(w) == "table" and type(w.label_widget) == "table" and type(w.init) == "function"
        and type(w.frame) == "table"
end

local function isLine(w)
    -- (type(): a colour compared to nil raises, LuaJIT calls __eq on cdata)
    return type(w) == "table" and w[1] == nil and type(w.dimen) == "table" and type(w.background) ~= "nil"
        and type(w.paintTo) == "function" and not isButton(w)
end

--- KOReader's ButtonTable as capsules: the buttons keep their width (the gap
-- comes from their margin), grey outline; `primary` (the vocabulary) black with
-- white text (_lm_fg / _lm_border: dialogs.lua puts them back when KOReader
-- rebuilds a button); the grey lines between them are painted white. Returns how
-- many buttons changed.
function Dict.capsules(bt, primary_id)
    local Blitbuffer = require("ffi/blitbuffer")
    local Screen = require("device").screen
    local Tok = require("librimela/tokens")
    local primary = primary_id and type(bt.button_by_id) == "table" and bt.button_by_id[primary_id] or nil
    local n, seen, groups = 0, {}, {}
    local function walk(w, d)
        if type(w) ~= "table" or seen[w] or d > 4 then return end
        seen[w] = true
        if isButton(w) then
            local main = w == primary
            w.margin = Screen:scaleBySize(5)
            -- the mockup's 15 px text (KOReader's 20 cut «Non evidenziare» in a capsule)
            w.text_font_size = Dict.TEXT_SIZE
            w.bordersize = main and 0 or Screen:scaleBySize(1.5)
            w.background = main and Blitbuffer.COLOR_BLACK or nil
            w._lm_fg = main and Blitbuffer.COLOR_WHITE or nil
            w._lm_border = not main and Blitbuffer.colorFromString(Tok.COLOR.border) or nil
            if type(w.label_widget.free) == "function" then w.label_widget:free() end
            w:init()
            local h = w.frame:getSize().h - 2 * w.margin
            w.radius = math.floor(h / 2)
            w._lm_pill = w.radius
            if type(w.label_widget.free) == "function" then w.label_widget:free() end
            w:init()
            Dict.insetFill(w.frame)
            w._doFeedbackHighlight = Dict.guardFeedback(Dict.feedbackOn, "_doFeedbackHighlight")
            w._undoFeedbackHighlight = Dict.guardFeedback(Dict.feedbackOff, "_undoFeedbackHighlight")
            n = n + 1
            return
        end
        if isLine(w) then
            w.background = Blitbuffer.COLOR_WHITE
            return
        end
        if type(w.resetLayout) == "function" then groups[#groups + 1] = w end
        for _, c in ipairs(w) do walk(c, d + 1) end
    end
    walk(bt.container or bt[1], 0)
    for i = #groups, 1, -1 do groups[i]:resetLayout() end
    return n
end

--- 4.14.4 (screen tour): KOReader fills a frame's background over its margin too, while
-- the outline stays inside it: the black «Aggiungi al vocabolario personale» was wider
-- than the outlined capsules above it, and a tapped capsule flashed wider than itself.
-- The fill keeps inside the margin, with the capsule's radius.
function Dict.insetFill(f)
    if type(f) ~= "table" or type(f.paintTo) ~= "function" or rawget(f, "_lm_inset") then return false end
    f._lm_inset = true
    local paint = f.paintTo
    f.paintTo = require("librimela/hooks").guardPaint(function(self, bb, x, y)
        local bg, m = self.background, self.margin or 0
        if type(bg) == "nil" or m <= 0 then return paint(self, bb, x, y) end
        local s = self:getSize()
        local w, h = self.width or s.w, self.height or s.h
        local okB, Blitbuffer = pcall(require, "ffi/blitbuffer")
        local rgb = okB and type(Blitbuffer.isColor8) == "function" and not Blitbuffer.isColor8(bg)
        local fill = rgb and bb.paintRoundedRectRGB32 or bb.paintRoundedRect
        fill(bb, x + m, y + m, w - 2 * m, h - 2 * m, bg, self.radius)
        self.background = nil
        local ok, err = pcall(paint, self, bb, x, y)
        self.background = bg
        if not ok then error(err, 0) end
    end, paint, "capsule fill")
    return true
end

--- 4.14.1: the feedback runs inside a tap; at an error, KOReader's own feedback for this
-- button from then on (the error would stop KOReader).
function Dict.guardFeedback(mine, field)
    return function(b, ...)
        local ok, err = pcall(mine, b, ...)
        if ok then return end
        logger.warn("LibriMela dictionary: KOReader's tap feedback kept:", err)
        rawset(b, "_doFeedbackHighlight", nil)
        rawset(b, "_undoFeedbackHighlight", nil)
        local native = b[field]
        if type(native) == "function" then pcall(native, b, ...) end
    end
end

--- Tap feedback of a capsule: only the capsule changes colour. KOReader's own
-- inverts the button's whole rectangle, margins included, and when the tap
-- disables the button (‹ › at the last result) the black corners stayed.
function Dict.feedbackOn(b)
    local f = b[1]
    if not (type(f) == "table" and f.dimen) then return end
    local Blitbuffer = require("ffi/blitbuffer")
    local UIManager = require("ui/uimanager")
    local dark = rawget(b, "_lm_fg") ~= nil
    b._lm_fb = f
    f.background = dark and Blitbuffer.COLOR_WHITE or Blitbuffer.COLOR_BLACK
    if b.text and type(b.label_widget) == "table" then
        b.label_widget.fgcolor = dark and Blitbuffer.COLOR_BLACK or Blitbuffer.COLOR_WHITE
    elseif type(b.label_widget) == "table" then
        b.label_widget.invert = true
    end
    UIManager:widgetRepaint(f, f.dimen.x, f.dimen.y)
    UIManager:setDirty(nil, "fast", f.dimen)
end

function Dict.feedbackOff(b)
    local f = b[1]
    if not (type(f) == "table" and f.dimen) then return end
    local Blitbuffer = require("ffi/blitbuffer")
    local UIManager = require("ui/uimanager")
    if rawget(b, "_lm_fb") == f then
        local dark = rawget(b, "_lm_fg") ~= nil
        f.background = dark and Blitbuffer.COLOR_BLACK or Blitbuffer.COLOR_WHITE
        if b.text and type(b.label_widget) == "table" then
            b.label_widget.fgcolor = dark and b._lm_fg
                or (b.enabled and Blitbuffer.COLOR_BLACK or Blitbuffer.COLOR_DARK_GRAY)
        elseif type(b.label_widget) == "table" then
            b.label_widget.invert = nil
        end
    end
    b._lm_fb = nil
    UIManager:widgetRepaint(f, f.dimen.x, f.dimen.y)
    UIManager:setDirty(nil, b.enabled and "fast" or "ui", f.dimen)
end

--- Before TitleBar:init, for the dictionary being built: the name in capitals,
-- the small square on the left (results menu, as KOReader's ☰), «FINE» on the
-- right, no line under it.
function Dict.prepareTitle(tb)
    local okW, W = pcall(require, "librimela/standalone/widgets")
    local UI = require("librimela/ui")
    local Tok = require("librimela/tokens")
    if okW and type(tb.title) == "string" then tb.title = W.caps(tb.title) end
    tb.title_face = UI.face(Tok.FONT_SIZE.label)
    tb.with_bottom_line = false
    if tb.left_icon ~= nil then
        tb.left_icon = (type(UI.accent) == "function" and UI.accent()) and "librimela.mark.accent" or "librimela.mark"
    end
    -- «FINE»: KOReader sets its ✕ in init (close_callback), finishTitle changes it
end

--- After TitleBar:init: the label bold, titles of other results in capitals too,
-- «FINE» as wide as its letters.
function Dict.finishTitle(tb)
    if type(tb) ~= "table" then return false end
    local tw = tb.title_widget
    if type(tw) == "table" and tw.bold ~= true then
        tw.bold = true
        -- KOReader picks the bold face once, at the first measure (TitleBar measured it)
        tw._face_adjusted = nil
        if type(tw.free) == "function" then tw:free() end
    end
    if rawget(tb, "_lm_caps") == nil and type(tb.setTitle) == "function" then
        local set = tb.setTitle
        tb._lm_caps = true
        tb.setTitle = function(self, t, ...)
            local okW, W = pcall(require, "librimela/standalone/widgets")
            return set(self, okW and W.caps(t) or t, ...)
        end
    end
    local rb = tb.right_button
    if type(rb) == "table" and type(rb.init) == "function" and type(rb.height) == "number" then
        rb.icon = "librimela.fine"
        rb.width = math.floor(rb.height * Dict.FINE_RATIO)
        rb:init()
    end
    return true
end
Dict.FINE_RATIO = 1.4 -- icons/lm-fine.svg is 42 × 30

--- KOReader's «Finestra grande» (its own test in DictQuickLookup:init, a local there).
function Dict.isLarge(dq)
    if dq.is_wiki_fullpage or dq.temp_large_window then return true end
    local ok, on = pcall(function() return G_reader_settings:isTrue("dict_largewindow") end) -- luacheck: ignore
    return ok and on == true
end

--- The sheet in place: full width, docked; the rule along the edge that faces the page.
-- 4.14.1: above the book's status bar when it is shown (KOReader's window leaves it).
function Dict.place(dq)
    local Screen = require("device").screen
    local Geom = require("ui/geometry")
    if Dict.isLarge(dq) or type(dq[1]) ~= "table" then return false end
    local sw, sh = Screen:getWidth(), Screen:getHeight()
    local view = dq.ui and dq.ui.view
    if type(view) == "table" and view.footer_visible and type(view.footer) == "table" then
        local okF, fh = pcall(view.footer.getHeight, view.footer)
        if okF and type(fh) == "number" and fh > 0 and fh < sh / 4 then sh = sh - fh end
    end
    local frame = dq.dict_frame
    if type(frame) ~= "table" then return false end
    -- room under the last capsule (KOReader's window ends on its buttons)
    frame.padding_bottom = Screen:scaleBySize(10)
    local h = frame:getSize().h
    local where = Dict.dock(dq.word_boxes, sh, h, Screen:scaleBySize(4))
    dq.region = Geom:new{ x = 0, y = 0, w = sw, h = sh }
    dq.align = where
    dq[1].align = where
    dq[1].dimen = dq.region
    dq._lm_rule_bottom = where == "top"
    frame.radius = 0
    frame.color = require("ffi/blitbuffer").COLOR_WHITE -- no side edges: the sheet touches the screen's
    return true
end

--------------------------------------------------------------------------
-- Hooks
--------------------------------------------------------------------------
Dict._hooks = nil

--- `classes` (tests): { DictQuickLookup = C, ButtonTable = C }.
function Dict.install(classes)
    if Dict._hooks then return true end
    if classes == nil then
        classes = {}
        local okD, D = pcall(require, "ui/widget/dictquicklookup")
        local okB, B = pcall(require, "ui/widget/buttontable")
        classes.DictQuickLookup = okD and D or nil
        classes.ButtonTable = okB and B or nil
    end
    local DQL, BT = classes.DictQuickLookup, classes.ButtonTable
    if type(DQL) ~= "table" or type(BT) ~= "table" then return false end
    local H = require("librimela/hooks")
    Dict._hooks = {}
    H.hook(Dict._hooks, DQL, "init", function(orig) return function(self, ...)
        if not Dict.enabled() then return orig(self, ...) end
        local okP, errP = pcall(function()
            local Screen = require("device").screen
            self.width = self.width or Screen:getWidth()
            -- the word's height for KOReader's layout: the serif at Dict.WORD_SIZE
            local okW, W = pcall(require, "librimela/standalone/widgets")
            if okW and W.serifFace and not self.word_line_height then
                local TextWidget = require("ui/widget/textwidget")
                local t = TextWidget:new{ text = "z", face = W.serifFace(Dict.WORD_SIZE, true) }
                self.word_line_height = t:getSize().h
                t:free()
            end
        end)
        if not okP then logger.warn("LibriMela dictionary: KOReader's size kept:", errP) end
        Dict._building = self
        local ok, r = pcall(orig, self, ...)
        Dict._building = nil
        if not ok then error(r, 0) end
        local okT, errT = pcall(Dict.finishTitle, self.dict_title)
        if not okT then logger.warn("LibriMela dictionary: KOReader's title kept:", errT) end
        local okS, errS = pcall(Dict.place, self)
        if not okS then logger.warn("LibriMela dictionary: KOReader's placement kept:", errS) end
        return r
    end end)
    -- the buttons KOReader gives its ButtonTable, in the sheet's order, then the capsules
    -- (in the ButtonTable: DictQuickLookup:buildButtonLayout only exists since v2026.07)
    H.hook(Dict._hooks, BT, "init", function(orig) return function(self, ...)
        local dq = self.show_parent
        local building = Dict.isBuilding(dq)
        if building and type(self.buttons) == "table" and not (dq.is_wiki or dq.is_wiki_fullpage)
                and not (G_reader_settings and G_reader_settings:has("dict_button_config")) then
            local ok, new = pcall(Dict.arrange, self.buttons, {
                multi = type(dq.results) == "table" and #dq.results > 1,
                nav_w = math.floor((self.width or 0) * 0.1),
            })
            if ok and type(new) == "table" and #new > 0 then self.buttons = new
            elseif not ok then logger.warn("LibriMela dictionary: KOReader's buttons kept:", new) end
        end
        local r = orig(self, ...)
        if building then
            local ok, err = pcall(Dict.capsules, self, "vocabulary")
            if not ok then logger.warn("LibriMela dictionary: KOReader's buttons kept:", err) end
        end
        return r
    end end)
    return true
end

function Dict.installed() return Dict._hooks ~= nil end

function Dict.uninstall()
    if not Dict._hooks then return end
    require("librimela/hooks").unhook(Dict._hooks)
    Dict._hooks = nil
    Dict._building = nil
end

return Dict
