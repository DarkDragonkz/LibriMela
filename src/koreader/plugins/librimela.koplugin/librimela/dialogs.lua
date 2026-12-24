--[[--
LibriMela 4 - KOReader's windows with LibriMela's look (D4.8).

1. Windows. KOReader's dialogs - ButtonDialog (lists of choices), ConfirmBox
   and MultiConfirmBox (confirmations), InfoMessage (messages), InputDialog
   (text), SpinWidget / DoubleSpinWidget / DateTimeWidget (numbers, times),
   RadioButtonWidget - are
   all a FrameContainer with KOReader's window radius and a black border,
   inside a MovableContainer. After KOReader builds one (init, or update for
   the pickers, which rebuild their frame there), this module only changes how
   that frame is painted: LibriMela's card radius, a black border (4.14.0, as the
   selection card), light grey lines between buttons. Sizes, buttons, texts, callbacks, keyboard and
   moving the window stay KOReader's (nothing is added or rebuilt). The black
   line under a window title (TitleBar) becomes grey as well.
2. Icons. KOReader's generic icons shared by many windows (expand / collapse
   triangles of trees such as the table of contents, page arrows of lists,
   "close", the menu icon of title bars) are drawn with LibriMela's icons:
   IconWidget is given LibriMela's svg file instead of looking the name up.

3. Inside the windows (D4.9): bordered buttons (number pickers, light) become
   LibriMela's grey pills (▲▼ as chevrons), bars of a ProgressWidget a rounded
   black-on-grey bar, rows of buttons (ButtonProgressWidget) KOReader's thin
   grey style, text fields rounded with a grey border (black while typing),
   notifications a rounded card, titles of full-screen windows (book
   information, Book map, Page browser, lists) in LibriMela's serif with a
   light line. The light window (FrontLightWidget) and the dictionary
   (DictQuickLookup) get the window frame too. The virtual keyboard is
   KOReader's, with rounded keys and a grey border.

Both only in the standalone interface with "Menu e finestre di KOReader
ridisegnati" on (setting menu_restyle, shared with touch_menu.lua). Any error
leaves KOReader's look (pcall). Hooks are class-level, installed once,
reversible (uninstall restores what is still ours).
]]

local logger = require("logger")

local DL = {}

-- KOReader icon name -> LibriMela icon (icons/lm-<name>.svg)
DL.ICONS = {
    ["control.expand"] = "chevron-right",
    ["control.collapse"] = "chevron-down",
    ["chevron.left"] = "chevron-left",
    ["chevron.right"] = "chevron-right",
    ["chevron.first"] = "chevron-first",
    ["chevron.last"] = "chevron-last",
    ["chevron.up"] = "chevron-up",
    ["chevron.down"] = "chevron-down",
    ["close"] = "close",
    ["appbar.menu"] = "menu",
    -- 4.14.0: the dictionary's header (dictionary.lua)
    ["librimela.mark"] = "mark",
    ["librimela.mark.accent"] = "mark-accent",
    ["librimela.fine"] = "fine",
    -- D98 (EX-06, reopened by the user): the zoom modes of PDFs and comics
    ["zoom.page"] = "zoom-page",
    ["zoom.content"] = "zoom-content",
    ["zoom.column"] = "zoom-column",
    ["zoom.row"] = "zoom-row",
    ["zoom.manual"] = "zoom-manual",
    -- D98 (Wi-Fi list, reopened by the user): the signal in LibriMela's arcs, the
    -- bars not reached in light grey, a padlock on protected networks
    ["wifi.open.0"] = "wifi-open-0", ["wifi.open.25"] = "wifi-open-25", ["wifi.open.50"] = "wifi-open-50",
    ["wifi.open.75"] = "wifi-open-75", ["wifi.open.100"] = "wifi-open-100",
    ["wifi.secure.0"] = "wifi-secure-0", ["wifi.secure.25"] = "wifi-secure-25", ["wifi.secure.50"] = "wifi-secure-50",
    ["wifi.secure.75"] = "wifi-secure-75", ["wifi.secure.100"] = "wifi-secure-100",
}

-- KOReader windows and the method after which their frame exists
-- ("alert": confirmations and messages drawn as an iOS alert, see DL.restyleAlert)
DL.WINDOWS = {
    { "ui/widget/buttondialog", "init" },
    { "ui/widget/confirmbox", "init", "alert" },
    { "ui/widget/multiconfirmbox", "init", "alert" },
    { "ui/widget/infomessage", "init", "alert" },
    { "ui/widget/inputdialog", "init" },
    { "ui/widget/spinwidget", "update" },
    { "ui/widget/doublespinwidget", "update" },
    { "ui/widget/radiobuttonwidget", "update" },
    { "ui/widget/datetimewidget", "createLayout" },
    { "ui/widget/frontlightwidget", "layout" },
    { "ui/widget/dictquicklookup", "init", "dict" }, -- D98 (EX-03): the word in the serif
    { "ui/widget/networksetting", "init", "network" },   -- 4.1.0: Wi-Fi network list
    -- 4.10.5: long texts (descriptions, translations, «Visualizza») and the
    -- «Vai a» page skimmer: same window frame as the others (Size.radius.window)
    { "ui/widget/textviewer", "init" },
    { "ui/widget/skimtowidget", "init" },
}

-- D98: from librimela/tokens
local Tok = require("librimela/tokens")
DL.COLOR = { border = Tok.COLOR.border, line = Tok.COLOR.rule, fill = Tok.COLOR.fill, ink = Tok.COLOR.ink,
    text2 = Tok.COLOR.text2 }
DL.RADIUS = Tok.LENGTH.radius_sheet -- logical px, as UI.SIZE.radius_card
DL.RADIUS_CONTROL = Tok.LENGTH.radius_control -- buttons, fields, notifications
-- 4.14.0 (reader mockups): windows framed as the selection card, black border 2 units
DL.WINDOW_BORDER = 2

-- text of a KOReader button -> LibriMela icon (number pickers)
DL.BUTTON_ICONS = { ["▲"] = "chevron.up", ["▼"] = "chevron.down" }

-- D98 (EX-07, reopened by the user): the four buttons that move the ends of a
-- selection (ReaderHighlight: "◁▒▒" start back, "▷☓▒" start on, "▒☓◁" end back,
-- "▒▒▷" end on) say in words which end moves and where
DL.BUTTON_TEXTS = { ["◁▒▒"] = "‹ Inizio", ["▷☓▒"] = "Inizio ›", ["▒☓◁"] = "‹ Fine", ["▒▒▷"] = "Fine ›" }
function DL.buttonText(text) return type(text) == "string" and DL.BUTTON_TEXTS[text] or nil end

--------------------------------------------------------------------------
-- Pure helpers (tested)
--------------------------------------------------------------------------

function DL.enabled()
    local ok, TMR = pcall(require, "librimela/touch_menu")
    return ok and TMR.enabled() or false
end

--- LibriMela icon for a KOReader icon name, or nil.
function DL.icon(name) return type(name) == "string" and DL.ICONS[name] or nil end

--- Is this widget a window frame? (a FrameContainer with rounded corners and
-- a border: KOReader's windows use Size.radius.window; full-screen ones have
-- radius 0 and are left alone)
function DL.isFrame(w)
    return type(w) == "table" and type(w.radius) == "number" and w.radius > 0
        and type(w.bordersize) == "number" and w.bordersize > 0
        and type(w.paintTo) == "function"
end

--- The window frame: breadth-first from the window (or its movable), at most
-- `depth` levels down; nil if there is none.
function DL.findFrame(root, depth)
    depth = depth or 5
    local level, seen = { root }, {}
    for _ = 0, depth do
        local nextl = {}
        for _, w in ipairs(level) do
            if type(w) == "table" and not seen[w] then
                seen[w] = true
                if DL.isFrame(w) then return w end
                for _, c in ipairs(w) do nextl[#nextl + 1] = c end
            end
        end
        if #nextl == 0 then return nil end
        level = nextl
    end
    return nil
end

--- Thin lines (LineWidget: tables with a `style`) under `root` whose colour
-- is one of `colors`: given colour `new` (returns how many). Only lines at
-- most `max_thick` high or wide (separators, not bars).
function DL.recolorLines(root, colors, new, max_thick, depth)
    local n, seen = 0, {}
    local function match(c)
        if type(c) == "nil" then return false end
        for _, k in ipairs(colors) do if c == k then return true end end
        return false
    end
    local function walk(w, d)
        if type(w) ~= "table" or seen[w] or d > (depth or 20) then return end
        seen[w] = true
        if w.style ~= nil and not rawget(w, "_lm_keep") and match(w.background) and type(w.dimen) == "table"
                and ((w.dimen.h or 99) <= max_thick or (w.dimen.w or 99) <= max_thick) then
            w.background = new
            n = n + 1
        end
        for _, c in ipairs(w) do walk(c, d + 1) end
        -- ButtonTable keeps its rows in .container
        if type(w.container) == "table" then walk(w.container, d + 1) end
    end
    walk(root, 0)
    return n
end

--- What kind of control a widget is (duck typing on KOReader's fields), or nil.
-- "button": Button (label_widget, frame as its only child); "buttonrow":
-- ButtonProgressWidget; "bar": ProgressWidget.
function DL.controlKind(w)
    if type(w) ~= "table" then return nil end
    if type(w.label_widget) == "table" and type(w.frame) == "table" and rawget(w, 1) == w.frame then
        return "button"
    end
    -- type(), not == nil: colours are cdata, and LuaJIT calls their __eq with nil
    if type(w.num_buttons) == "number" and type(w.buttonprogress_frame) == "table" then return "buttonrow" end
    if type(w.percentage) == "number" and type(w.fillcolor) ~= "nil" and type(w.bgcolor) ~= "nil"
            and type(w.paintTo) == "function" then
        return "bar"
    end
    return nil
end

--- Controls under `root` (breadth first, not inside a button or a row of
-- buttons, each once): { button = {...}, buttonrow = {...}, bar = {...} }.
function DL.findControls(root, depth)
    local found = { button = {}, buttonrow = {}, bar = {} }
    local level, seen = { root }, {}
    for _ = 0, depth or 16 do
        local nextl = {}
        for _, w in ipairs(level) do
            if type(w) == "table" and not seen[w] then
                seen[w] = true
                local k = DL.controlKind(w)
                if k then table.insert(found[k], w) end
                if not k then
                    for _, c in ipairs(w) do nextl[#nextl + 1] = c end
                    if type(w.container) == "table" then nextl[#nextl + 1] = w.container end
                end
            end
        end
        if #nextl == 0 then break end
        level = nextl
    end
    return found
end

--- Should this button become a pill? Only bordered, uncoloured ones (in
-- ButtonTable rows buttons have no border and stay as they are).
function DL.wantsPill(b)
    return type(b.bordersize) == "number" and b.bordersize > 0 and type(b.background) == "nil"
        and not rawget(b, "_lm_pill")
end

--- Alignment of an alert's text: centred as on iOS when it is a short
-- sentence, KOReader's left alignment for long texts and lists (release notes).
DL.ALERT_CENTER_MAX = 160
function DL.alertAlignment(text)
    if type(text) ~= "string" then return nil end
    if #text > DL.ALERT_CENTER_MAX or text:find("\n", 1, true) then return "left" end
    return "center"
end

--- "Question?\n\nExplanation" -> title, message (iOS alert: bold title, centred
-- message), when both are short and the message is not a list; else nil.
DL.ALERT_MESSAGE_MAX = 320
function DL.alertParts(text)
    if type(text) ~= "string" then return nil end
    local title, msg = text:match("^([^\n]+)\n\n(.+)$")
    if not title or #title > DL.ALERT_CENTER_MAX or #msg > DL.ALERT_MESSAGE_MAX then return nil end
    if msg:find("\n%s*[-•*]") or msg:match("^%s*[-•*]") then return nil end
    return title, msg
end

local function isTextBox(w)
    return type(w) == "table" and type(w.text) == "string" and type(w.face) == "table"
        and type(w.dialog) == "nil" -- ScrollTextWidget (scrolling InfoMessage) keeps its layout
end

--- The row KOReader puts at the top of ConfirmBox / MultiConfirmBox / InfoMessage:
-- { icon (or an empty widget), span, text (TextBoxWidget, or ConfirmBox's group
-- with the text first) }. Returns row, text widget, group (or nil), else nil.
function DL.findAlertRow(root, depth)
    depth = depth or 6
    if type(root) ~= "table" or depth < 0 then return nil end
    if #root == 3 and type(root[2]) == "table" and type(root[2].width) == "number" and root[2][1] == nil then
        local third = root[3]
        if isTextBox(third) then return root, third, nil end
        if type(third) == "table" and isTextBox(third[1]) then return root, third[1], third end
    end
    for _, c in ipairs(root) do
        local r, t, g = DL.findAlertRow(c, depth - 1)
        if r then return r, t, g end
    end
    return nil
end

--------------------------------------------------------------------------
-- Restyle (KOReader widgets, required when drawing)
--------------------------------------------------------------------------
local function req(name) return require(name) end
local function hex(c) return req("ffi/blitbuffer").colorFromString(c) end
local function px(v) return req("device").screen:scaleBySize(v) end

--- A bordered KOReader button as a LibriMela pill: grey fill, no black
-- border (same thickness, so the same size), rounded; ▲▼ become chevrons of
-- the same height. KOReader rebuilds the button (Button:init / setIcon).
function DL.pill(b)
    if not DL.wantsPill(b) then return false end
    b.background = hex(DL.COLOR.fill)
    b.radius = px(DL.RADIUS_CONTROL)
    b._lm_pill = b.radius
    local icon = b.text and DL.BUTTON_ICONS[b.text]
    if icon and type(b.setIcon) == "function" and b.label_widget.getSize then
        local h = b.label_widget:getSize().h
        b.icon_width, b.icon_height = h, h
        b.text = nil
        b:setIcon(icon, b.width)
    else
        if type(b.label_widget.free) == "function" then b.label_widget:free() end
        b:init()
    end
    return true
end

--- A ProgressWidget as LibriMela's bar: black fill on grey, rounded, grey edge.
function DL.bar(p)
    p.bordercolor = hex(DL.COLOR.border)
    p.bgcolor = hex(DL.COLOR.fill)
    p.fillcolor = hex(DL.COLOR.ink)
    if type(p.height) == "number" then p.radius = math.floor(p.height / 2) end
end

--- The controls inside a window (see DL.findControls).
function DL.restyleControls(root)
    local c = DL.findControls(root)
    for _, b in ipairs(c.button) do pcall(DL.pill, b) end
    for _, p in ipairs(c.bar) do pcall(DL.bar, p) end
    for _, r in ipairs(c.buttonrow) do
        if not r.thin_grey_style and type(r.update) == "function" then
            r.thin_grey_style = true
            pcall(r.update, r)
        end
    end
    return c
end

--- ToggleSwitches under `root` (KOReader's segmented choice: toggle_frame +
-- toggle_content), each once, not looking inside them.
function DL.findToggles(root, depth)
    local found, seen = {}, {}
    local function walk(w, d)
        if type(w) ~= "table" or seen[w] or d > (depth or 20) then return end
        seen[w] = true
        if type(w.toggle_frame) == "table" and type(w.toggle_content) == "table" and type(w.update) == "function" then
            found[#found + 1] = w
            return
        end
        for _, c in ipairs(w) do walk(c, d + 1) end
    end
    walk(root, 0)
    return found
end

--- A ToggleSwitch as LibriMela's segmented control (4.10.5): grey track, the
-- chosen item a black pill with white text, the others on the track. Sizes,
-- texts, taps and callbacks stay KOReader's (ToggleSwitch:update repaints the
-- items with these colours at every change).
function DL.restyleToggle(sw)
    if not (type(sw) == "table" and type(sw.toggle_frame) == "table" and type(sw.toggle_content) == "table"
            and type(sw.update) == "function") then return false end
    local fill, r = hex(DL.COLOR.fill), px(DL.RADIUS_CONTROL)
    sw.toggle_frame.background = fill
    sw.toggle_frame.color = fill
    sw.toggle_frame.radius = r
    sw.fgcolor = hex(DL.COLOR.ink)
    sw.bgcolor = fill
    for _, row in ipairs(sw.toggle_content) do
        if type(row) == "table" then
            for _, cell in ipairs(row) do if type(cell) == "table" then cell.radius = r end end
        end
    end
    sw:update()
    return true
end

--- «Stato di lettura del libro» (BookStatusWidget, also at the end of a book,
-- 4.10.5): progress as LibriMela's bar, the review box rounded with a grey
-- edge, the status (Lettura / In attesa / Finito) as a segmented control.
-- Stars, statistics, texts, review dialog and saving stay KOReader's.
function DL.restyleBookStatus(w)
    if type(w) ~= "table" or type(w[1]) ~= "table" then return false end
    DL.restyleControls(w[1])
    local nf = w.note_frame
    if type(nf) == "table" and type(nf.paintTo) == "function" then
        nf.radius = px(DL.RADIUS_CONTROL)
        nf.color = hex(DL.COLOR.border)
    end
    for _, sw in ipairs(DL.findToggles(w[1])) do pcall(DL.restyleToggle, sw) end
    return true
end

--- 4.14.4 (screen tour): the grey headings between two grey lines of KOReader's book
-- status («Statistiche», «Recensione», «Aggiorna stato») and reading progress
-- («Settimana scorsa», «Sessione | Oggi») become LibriMela's section labels: orange
-- square and capitals, on the left. `vg` is KOReader's heading (spans around a row);
-- the row is replaced by labels of its own height, so the page keeps its layout.
-- `titles`: one or two texts (two: side by side, each over half of the width).
function DL.sectionHeading(vg, titles, width, pad)
    if type(vg) ~= "table" or type(titles) ~= "table" or #titles == 0 then return false end
    local idx
    for i, c in ipairs(vg) do
        if type(c) == "table" and type(c.getSize) == "function" and #c > 1 then idx = i break end
    end
    if not idx then return false end
    local W = req("librimela/standalone/widgets")
    local h = vg[idx]:getSize().h
    pad = pad or 0
    local n = #titles
    local lw = math.floor((width - pad * (n + 1)) / n)
    local HorizontalGroup = req("ui/widget/horizontalgroup")
    local HorizontalSpan = req("ui/widget/horizontalspan")
    local CenterContainer = req("ui/widget/container/centercontainer")
    local Geom = req("ui/geometry")
    local row = HorizontalGroup:new{ align = "center" }
    for _, t in ipairs(titles) do
        table.insert(row, HorizontalSpan:new{ width = pad })
        table.insert(row, W.sectionLabel(tostring(t or ""), lw))
    end
    -- 4.14.8 (review of the 4.14.6 code, 5): KOReader's row height, also when it is
    -- lower than the label (ReaderProgress in landscape: screen_height / 25), so the
    -- full-screen page that does not scroll keeps its last rows; the label is centred
    vg[idx] = CenterContainer:new{ dimen = Geom:new{ w = width, h = (h > 0) and h or px(W.SECTION_LABEL_H) },
        HorizontalGroup:new{ align = "center", row, HorizontalSpan:new{ width = pad } } }
    if type(vg.resetLayout) == "function" then vg:resetLayout() end
    return true
end

--- 4.14.4: ReaderProgress lives in the statistics plugin (`readerprogress`, loaded
-- with it): its headings are hooked once the plugin is there (onReaderReady).
function DL.hookProgress(RP)
    RP = RP or package.loaded["readerprogress"]
    if not DL._hooks or type(RP) ~= "table" or rawget(RP, "_lm_headings") then return false end
    if type(RP.genSingleHeader) ~= "function" or type(RP.genDoubleHeader) ~= "function" then return false end
    RP._lm_headings = true
    DL._progress = RP
    local function heading(n)
        return function(orig) return function(self, ...)
            local r = orig(self, ...)
            if DL.enabled() then
                local titles = { ... }
                for i = #titles, n + 1, -1 do titles[i] = nil end
                local ok, err = pcall(DL.sectionHeading, r, titles, self.screen_width or req("device").screen:getWidth(), self.padding)
                if not ok then logger.warn("LibriMela reading progress: KOReader's heading kept:", err) end
            end
            return r
        end end
    end
    local H = req("librimela/hooks")
    H.hook(DL._hooks, RP, "genSingleHeader", heading(1))
    H.hook(DL._hooks, RP, "genDoubleHeader", heading(2))
    return true
end

--- One window, after KOReader built it. Returns true if restyled. 4.14.0: the frame
-- of the selection card (black, 2 units); `kind` "dict": the dictionary sheet keeps
-- KOReader's border width (dictionary.lua paints it white).
function DL.restyleWindow(win, kind)
    if type(win) ~= "table" then return false end
    local frame = DL.findFrame(win.movable or win, 5)
    if not frame then return false end
    local Blitbuffer = req("ffi/blitbuffer")
    frame.radius = px(DL.RADIUS)
    frame.color = hex(DL.COLOR.ink)
    if kind ~= "dict" then
        frame.bordersize = px(DL.WINDOW_BORDER)
        DL.borderOnTop(frame)
    end
    DL.restyleControls(frame)
    DL.recolorLines(frame, { Blitbuffer.COLOR_GRAY, Blitbuffer.COLOR_BLACK },
        hex(DL.COLOR.line), px(4))
    return true
end

--- 4.14.0: KOReader paints a frame's border before what is inside it, so the square
-- buttons at the bottom of a window covered its rounded black corners: the border is
-- painted again on top (once per frame; at the first error, KOReader's paint).
function DL.borderOnTop(frame)
    if rawget(frame, "_lm_border_top") then return false end
    frame._lm_border_top = true
    local paint = frame.paintTo
    frame.paintTo = req("librimela/hooks").guardPaint(function(self, bb, x, y)
        paint(self, bb, x, y)
        local bs = self.bordersize or 0
        if bs > 0 and (self.radius or 0) > 0 then
            -- 4.14.1: the size of now (dimen keeps the one of the first paint). 4.14.3 (review
            -- of 4.14.1, 8): a fixed width or height wins, as in KOReader's FrameContainer
            local size = self:getSize()
            local fw, fh = self.width or size.w, self.height or size.h
            local m = self.margin or 0
            bb:paintBorder(x + m, y + m, fw - 2 * m, fh - 2 * m, bs, self.color, self.radius, true)
        end
    end, paint, "window border")
    return true
end

--- Wi-Fi network list (NetworkSetting, 4.1.0). Its frame (`popup`) has a thick
-- black border and square corners, so restyleWindow does not find it: rounded black
-- frame (4.14.0: as the other windows), with an inner margin that keeps the square rows (zebra stripes, page bar)
-- inside the corners. Rows, signal icons, paging and callbacks stay KOReader's.
function DL.restyleNetworkList(win)
    local p = type(win) == "table" and win.popup or nil
    if not (type(p) == "table" and type(p.paintTo) == "function") then return false end
    if p._lm_network then return false end
    p._lm_network = true
    local r = px(DL.RADIUS)
    p.radius = r
    p.color = hex(DL.COLOR.ink)
    p.bordersize = px(DL.WINDOW_BORDER)
    p.padding = math.floor(r / 2)
    pcall(DL.restyleNetworkRows, win, p)
    return true
end

--- 4.14.7 (screen tour): the inside of the Wi-Fi list as LibriMela's lists. White rows with a
-- light rule under each (not KOReader's grey stripes), a title «Reti Wi-Fi» in the serif in
-- place of the grey page bar; the bar stays, under the title, only with more than one page.
DL.NETWORK_TITLE = "Reti Wi-Fi"
function DL.restyleNetworkRows(win, p)
    local group = p[1]
    if type(group) ~= "table" then return false end
    local list, bar
    for _, w in ipairs(group) do
        if type(w) == "table" and type(w.items) == "table" then list = w
        elseif w == win.pagination then bar = w end
    end
    if not list then return false end
    local Blitbuffer = req("ffi/blitbuffer")
    local rule = hex(DL.COLOR.line)
    local thin = math.max(1, px(1))
    for _, item in ipairs(list.items) do
        if type(item) == "table" then
            item.background = Blitbuffer.COLOR_WHITE -- KOReader builds the row again from it
            if type(item[1]) == "table" then item[1].background = Blitbuffer.COLOR_WHITE end
            local paint = item.paintTo
            if type(paint) == "function" and not rawget(item, "_lm_rule") then
                item._lm_rule = true
                item.paintTo = function(this, bb, x, y)
                    paint(this, bb, x, y)
                    local d = this.dimen or this:getSize()
                    if d and d.w and d.h then bb:paintRect(x, y + d.h - thin, d.w, thin, rule) end
                end
            end
        end
    end
    local TitleBar = req("ui/widget/titlebar")
    local title = TitleBar:new{ width = list.width or group:getSize().w, title = DL.NETWORK_TITLE,
        with_bottom_line = true, show_parent = win, align = "left" }
    local new = { title }
    if bar and (tonumber(list.pages) or 1) > 1 then new[#new + 1] = bar end
    new[#new + 1] = list
    for k = #group, 1, -1 do group[k] = nil end
    for k, w in ipairs(new) do group[k] = w end
    if type(group.resetLayout) == "function" then group:resetLayout() else group._size = nil end
    return true
end

--- ConfirmBox / MultiConfirmBox / InfoMessage as an iOS alert: no "?" / "i"
-- icon, the text over the whole width (same window width, so the buttons do not
-- move), centred when short, more room above it. Texts, buttons and callbacks
-- stay KOReader's. Windows with a picture (InfoMessage image) are left alone.
function DL.restyleAlert(win)
    if type(win) ~= "table" or win.image then return false end
    local frame = DL.findFrame(win.movable or win, 5)
    if not frame then return false end
    local row, tw, group = DL.findAlertRow(frame[1] or frame)
    if not row then return false end
    local w = row:getSize().w
    local inner = w - 2 * px(10) -- side margins inside the same window width
    local TextBoxWidget = req("ui/widget/textboxwidget")
    local function box(text, alignment, bold)
        return TextBoxWidget:new{
            text = text, face = tw.face, width = inner, alignment = alignment, bold = bold,
            lang = tw.lang, para_direction_rtl = tw.para_direction_rtl, auto_para_direction = tw.auto_para_direction,
        }
    end
    local new
    local title, msg = DL.alertParts(tw.text)
    if title then
        local VerticalGroup = req("ui/widget/verticalgroup")
        local VerticalSpan = req("ui/widget/verticalspan")
        new = VerticalGroup:new{ align = "center", box(title, "center", true),
            VerticalSpan:new{ width = px(8) }, box(msg, "center") }
        new.alignment = "center"
    else
        new = box(tw.text, DL.alertAlignment(tw.text) or tw.alignment)
    end
    local CenterContainer = req("ui/widget/container/centercontainer")
    new = CenterContainer:new{ dimen = req("ui/geometry"):new{ w = w, h = new:getSize().h },
        new, alignment = new.alignment }
    if type(tw.free) == "function" then pcall(tw.free, tw) end
    if group then
        group[1] = new
        if new.alignment == "center" then group.align = "center" end
        if type(group.resetLayout) == "function" then group:resetLayout() end
        row[1], row[2], row[3] = group, nil, nil
    else
        row[1], row[2], row[3] = new, nil, nil
    end
    if type(row.resetLayout) == "function" then row:resetLayout() end
    local pad = px(14)
    -- ConfirmBox: { row, span, buttons }: the span between text and buttons as tall as the top
    local body = frame[1]
    if type(body) == "table" and body ~= row and type(body[2]) == "table" and type(body[2].width) == "number"
            and body[2][1] == nil and body[2].width < pad then
        body[2].width = pad
        if type(body.resetLayout) == "function" then body:resetLayout() end
    end
    if (frame.padding_top or frame.padding or 0) < pad then frame.padding_top = pad end
    if frame.padding_bottom == nil and (frame.padding or 0) < pad then frame.padding_bottom = pad end
    return true
end

--- Text field (InputText): rounded, grey border when not typing.
function DL.restyleField(it, focused)
    local f = it._frame_textwidget
    if type(f) ~= "table" then return false end
    f.radius = px(DL.RADIUS_CONTROL)
    if focused == nil then focused = it.focused end
    if not focused then f.color = hex(DL.COLOR.border) end
    return true
end

--- Virtual keyboard (4.1.0): the outer frame has no colour set, so KOReader draws
-- it black; LibriMela's grey instead. Keys, layers, hold popups and the tap
-- feedback stay KOReader's (the keyboard is rebuilt at every layer change: the
-- hook runs after each addKeys).
function DL.restyleKeyboard(kb)
    local frame = type(kb) == "table" and type(kb[1]) == "table" and kb[1][1] or nil
    if not (type(frame) == "table" and type(frame.bordersize) == "number" and type(frame.paintTo) == "function") then
        return false
    end
    frame.color = hex(DL.COLOR.border)
    -- D98 (EX-01, reopened by the user): rounded keys, as LibriMela's buttons
    DL.roundKeys(frame, px(DL.KEY_RADIUS))
    return true
end

--- D98: give every key's frame under `root` a radius (VirtualKey: a `keyboard`, a
-- `key` or `label`, and a FrameContainer as its only child). Returns how many.
DL.KEY_RADIUS = 6
function DL.roundKeys(root, radius, depth)
    local n, seen = 0, {}
    local function walk(w, d)
        if type(w) ~= "table" or seen[w] or d > (depth or 10) then return end
        seen[w] = true
        if type(w.keyboard) == "table" and (w.key ~= nil or w.label ~= nil) and type(w[1]) == "table"
                and type(w[1].bordersize) == "number" then
            w[1].radius = radius
            n = n + 1
            return
        end
        for _, c in ipairs(w) do walk(c, d + 1) end
    end
    walk(root, 0)
    return n
end

--- D98 (EX-05, reopened by the user): KOReader's check box (CheckMark, the
-- glyphs "▢" and "✓") drawn as LibriMela's: a rounded box, the check icon inside
-- when ticked; same size as KOReader's, so rows keep their layout.
--- Pure: side and border of the box, size of the ✓ inside it, all in pixels, for a
-- CheckMark of w × h (review 4.11.3 + 0.43.4: the ✓ fits inside the border).
function DL.checkBoxSizes(w, h)
    local side = math.min(math.min(w, h), math.max(px(10), math.floor(math.min(w, h) * 0.72)))
    local bs = math.min(px(2), math.floor(side / 6))
    return side, bs, math.max(1, math.floor((side - 2 * bs) * 0.8))
end

function DL.restyleCheckMark(cm)
    if not (type(cm) == "table" and cm.checkable and type(cm.dimen) == "table") then return false end
    local w, h = cm.dimen.w or 0, cm.dimen.h or 0
    if w <= 0 or h <= 0 then return false end
    local UI = req("librimela/ui")
    local Geom = req("ui/geometry")
    local FrameContainer = req("ui/widget/container/framecontainer")
    local CenterContainer = req("ui/widget/container/centercontainer")
    local LeftContainer = req("ui/widget/container/leftcontainer")
    local VerticalSpan = req("ui/widget/verticalspan")
    local side, bs, icon = DL.checkBoxSizes(w, h)
    local on = cm.checked and true or false
    local box = FrameContainer:new{ width = side, height = side, padding = 0, margin = 0, bordersize = bs,
        radius = px(4), color = hex(cm.enabled == false and DL.COLOR.border or DL.COLOR.ink),
        background = hex(Tok.COLOR.surface),
        CenterContainer:new{ dimen = Geom:new{ w = side - 2 * bs, h = side - 2 * bs },
            on and UI.iconPx("check", icon) or VerticalSpan:new{ width = 0 } } }
    cm[1] = LeftContainer:new{ dimen = Geom:new{ w = w, h = h }, box }
    return true
end

--- D98 (EX-03, reopened by the user): the looked-up word in LibriMela's serif
-- (the definitions are in KOReader's sans, the same as LibriMela's text).
function DL.restyleDictWord(dq)
    local tw = type(dq) == "table" and dq.lookup_word_text or nil
    if not (type(tw) == "table" and tw.face and type(tw.setText) == "function") then return false end
    local okW, W = pcall(req, "librimela/standalone/widgets")
    if not (okW and type(W) == "table" and W.serifFace) then return false end
    local okD, Dict = pcall(req, "librimela/dictionary")
    local size = (okD and Dict.isBuilding(dq) and Dict.WORD_SIZE) or tw.face.orig_size or 22
    local okf, face = pcall(W.serifFace, size, true)
    if not (okf and face) then return false end
    tw.face = face
    -- 4.14.0: KOReader's setText does nothing for the same text, so the glyphs shaped
    -- with its font were drawn with the serif (the word came out as «ẤẬDẬẾẾẬDÆ»):
    -- free() drops that shaping and the next paint shapes the word with the serif
    if type(tw.free) == "function" then tw:free() else tw:setText(tw.text) end
    return true
end

--- 4.12.0 (reader mockups): the dictionary looks like the sheets of the reader:
-- square corners and a heavy black rule along its top edge (KOReader keeps
-- placing it above or below the word, so the word stays visible).
function DL.restyleSheetFrame(win)
    local frame = type(win) == "table" and DL.findFrame(win.movable or win, 5)
    if not frame or rawget(frame, "_lm_sheet") then return false end
    frame.radius = 0
    frame._lm_sheet = true
    local paint = frame.paintTo
    -- review of the 4.12.0 code: at the first error, the frame as KOReader paints it
    frame.paintTo = req("librimela/hooks").guardPaint(function(self, bb, x, y)
        paint(self, bb, x, y)
        local d = self.dimen
        if d and d.w then
            -- 4.14.0: against the top edge (dictionary.lua) the rule faces the page below
            local rh = px(Tok.LENGTH.rule_heavy)
            local ry = rawget(win, "_lm_rule_bottom") and d.h and (y + d.h - rh) or y
            bb:paintRect(x, ry, d.w, rh, hex(DL.COLOR.ink))
        end
    end, paint, "dictionary frame")
    return true
end

--- Notification (the small message at the top): a rounded card, black border (4.14.0).
function DL.restyleNotification(n)
    local f = n.frame
    if type(f) ~= "table" then return false end
    f.radius = px(DL.RADIUS_CONTROL)
    f.color = hex(DL.COLOR.ink)
    return true
end

--- Key/value rows (book information, statistics: KeyValuePage): the key in
-- LibriMela's secondary grey, the value black (bold and sizes stay KOReader's).
function DL.restyleKeyValue(item)
    if type(item.key) == "nil" then return false end
    local level, seen = { item }, {}
    for _ = 0, 6 do
        local nextl = {}
        for _, w in ipairs(level) do
            if type(w) == "table" and not seen[w] then
                seen[w] = true
                if w ~= item and w.text == item.key and type(w.face) ~= "nil" then
                    w.fgcolor = hex(DL.COLOR.text2)
                    return true
                end
                for _, c in ipairs(w) do nextl[#nextl + 1] = c end
            end
        end
        if #nextl == 0 then break end
        level = nextl
    end
    return false
end

--- After KeyValuePage:_populateItems: every row of the page shown.
function DL.restyleKeyValuePage(page)
    local n = 0
    for _, w in ipairs(type(page.main_content) == "table" and page.main_content or {}) do
        if type(w) == "table" and type(w.key) ~= "nil" and DL.restyleKeyValue(w) then n = n + 1 end
    end
    return n
end

--- Before TitleBar:init: titles in LibriMela's serif (D98: the windows' titles
-- too, smaller); the line under them black, as under the screens' titles
-- (D98 «Mela × giornale»; it was light grey before).
-- 4.14.4 (screen tour, 16/12/2026): full-screen windows 28, as KOReader's lists
-- restyled by touch_menu (Indice, raccolte), nearer to the screens' large titles.
DL.TITLE_SIZE = { fullscreen = 28, window = 20 }

--- After TitleBar:init: its line stays black (the windows' thin lines turn grey,
-- DL.recolorLines skips the ones marked here). Returns how many were marked.
-- 4.14.4: under a full-screen title the line is the screens' heavy black rule
-- (Tok.LENGTH.rule_heavy). KOReader's line keeps its size (the title bar's height and
-- what is laid out under it stay KOReader's): the rule is painted upward from its
-- bottom edge, over the empty padding between the title and the line.
function DL.heavyLine(line, h, color)
    local orig = line.paintTo
    -- 4.14.8 (review of the 4.14.6 code, 6): at the first error, KOReader's line
    line.paintTo = req("librimela/hooks").guardPaint(function(l, bb, x, y)
        local lh = type(l.dimen) == "table" and l.dimen.h or 0
        if lh <= 0 or lh >= h or type(bb.paintRect) ~= "function" then return orig(l, bb, x, y) end
        bb:paintRect(x, y + lh - h, l.dimen.w, h, color)
    end, orig, "title rule")
end

--- 4.14.4: a title across the whole screen (KOReader's `fullscreen`, or as wide as the
-- screen: SortWidget, «Ordina») is a screen's title, not a window's.
function DL.fullTitle(tb)
    if tb.fullscreen then return true end
    local w = tonumber(tb.width)
    if not w then return false end
    local ok, sw = pcall(function() return req("device").screen:getWidth() end)
    return ok and type(sw) == "number" and w >= sw
end

function DL.keepTitleLine(tb)
    local n, seen = 0, {}
    local heavy = DL.fullTitle(tb) and tb.with_bottom_line
    local function walk(w, d)
        if type(w) ~= "table" or seen[w] or d > 6 then return end
        seen[w] = true
        if w.style ~= nil and type(w.dimen) == "table" and type(w.background) ~= "nil" then -- (a colour compared to nil raises)
            w._lm_keep = true
            n = n + 1
            if heavy and type(w.paintTo) == "function" then
                w.background = hex(DL.COLOR.ink)
                DL.heavyLine(w, px(Tok.LENGTH.rule_heavy), w.background)
            end
        end
        for _, c in ipairs(w) do walk(c, d + 1) end
    end
    walk(tb, 0)
    return n
end
--- 4.14.4 (screen tour): KOReader's file manager (its title bar: home on the left,
-- «+» on the right) had no line under its title: the black rule as the other full-screen
-- titles, painted inside the bar (the list under it keeps its place).
function DL.isFileManagerTitle(tb)
    return type(tb) == "table" and tb.fullscreen and not tb.with_bottom_line
        and tb.left_icon == "home" and tb.right_icon == "plus"
end

function DL.fileManagerRule(tb)
    if not DL.isFileManagerTitle(tb) or rawget(tb, "_lm_rule") or type(tb.paintTo) ~= "function" then return false end
    tb._lm_rule = true
    local paint = tb.paintTo
    local h, color = px(Tok.LENGTH.rule_heavy), hex(DL.COLOR.ink)
    tb.paintTo = req("librimela/hooks").guardPaint(function(self, bb, x, y)
        paint(self, bb, x, y)
        if not DL.enabled() then return end
        local size = self:getSize()
        if size.h > h then bb:paintRect(x, y + size.h - h, size.w, h, color) end
    end, paint, "file manager title")
    return true
end

function DL.prepareTitle(tb)
    local okD, Dict = pcall(req, "librimela/dictionary")
    if okD and Dict.isBuilding(tb.show_parent) then return Dict.prepareTitle(tb) end
    if type(tb.title_face) == "nil" then
        local okW, W = pcall(require, "librimela/standalone/widgets")
        if okW and W.serifFace then
            tb.title_face = W.serifFace(DL.fullTitle(tb) and DL.TITLE_SIZE.fullscreen or DL.TITLE_SIZE.window, true)
        end
    end
    if type(tb.bottom_line_color) == "nil" then tb.bottom_line_color = hex(DL.COLOR.ink) end
    -- 4.14.4: KeyValuePage (book information, statistics) asks for dark grey: a
    -- full-screen title always ends on black, as the screens
    if DL.fullTitle(tb) and tb.with_bottom_line then tb.bottom_line_color = hex(DL.COLOR.ink) end
end

--------------------------------------------------------------------------
-- Hooks
--------------------------------------------------------------------------
DL._hooks = nil

local function hook(Class, name, make) return require("librimela/hooks").hook(DL._hooks, Class, name, make) end

local installAll

--- Install once. `classes` (tests): { IconWidget = C, windows = { { C, method }, ... } }.
-- D4.11: all or nothing; an error half-way puts back every method already hooked.
function DL.install(classes)
    if DL._hooks then return true end
    DL._hooks = {}
    local ok, err = pcall(installAll, classes)
    if ok then
        pcall(DL.hookProgress)
        -- the file manager is built before the plugins: its title bar already exists
        pcall(function()
            local FM = package.loaded["apps/filemanager/filemanager"]
            if type(FM) == "table" and FM.instance then DL.fileManagerRule(FM.instance.title_bar) end
        end)
        return true
    end
    DL.uninstall()
    logger.warn("LibriMela windows: not installed, KOReader's look kept:", err)
    return false
end

installAll = function(classes)
    if classes == nil then
        classes = { windows = {} }
        for k, path in pairs({ IconWidget = "ui/widget/iconwidget", InputText = "ui/widget/inputtext",
                               Notification = "ui/widget/notification", TitleBar = "ui/widget/titlebar",
                               NumberPicker = "ui/widget/numberpickerwidget",
                               KeyValuePage = "ui/widget/keyvaluepage", Button = "ui/widget/button",
                               VirtualKeyboard = "ui/widget/virtualkeyboard", CheckMark = "ui/widget/checkmark",
                               BookStatusWidget = "ui/widget/bookstatuswidget" }) do
            local ok, C = pcall(require, path)
            if ok and type(C) == "table" then classes[k] = C end
        end
        for _, w in ipairs(DL.WINDOWS) do
            local okW, C = pcall(require, w[1])
            if okW and type(C) == "table" then table.insert(classes.windows, { C, w[2], w[3] }) end
        end
    end
    hook(classes.IconWidget, "init", function(orig) return function(self, ...)
        if not (self.image or self.file) then
            local name = DL.icon(self.icon)
            if name and DL.enabled() then
                local ok, UI = pcall(require, "librimela/ui")
                if ok and UI.path then
                    self.file = UI.path .. "/icons/lm-" .. name .. ".svg"
                    self.alpha = true
                end
            end
        end
        return orig(self, ...)
    end end)
    local function after(Class, name, fn, what)
        hook(Class, name, function(orig) return function(self, ...)
            local r = orig(self, ...)
            if DL.enabled() then
                local ok, err = pcall(fn, self)
                if not ok then logger.warn("LibriMela " .. what .. ": KOReader's look kept:", err) end
            end
            return r
        end end)
    end
    -- TitleBar: options before KOReader builds it
    hook(classes.TitleBar, "init", function(orig) return function(self, ...)
        local on = DL.enabled()
        if on then pcall(DL.prepareTitle, self) end
        local r = orig(self, ...)
        if on then pcall(DL.keepTitleLine, self) end
        pcall(DL.fileManagerRule, self)
        return r
    end end)
    -- number pickers: ▲▼ as pills with chevrons (also when the picker is alone)
    after(classes.NumberPicker, "init", function(self) DL.restyleControls(self) end, "number picker")
    after(classes.InputText, "initTextBox", function(self) DL.restyleField(self) end, "text field")
    after(classes.InputText, "unfocus", function(self) DL.restyleField(self, false) end, "text field")
    after(classes.Notification, "init", DL.restyleNotification, "notification")
    after(classes.VirtualKeyboard, "addKeys", DL.restyleKeyboard, "keyboard")
    after(classes.CheckMark, "init", DL.restyleCheckMark, "check box")
    -- D98 (EX-07): the selection buttons in words (before KOReader builds the label)
    hook(classes.Button, "init", function(orig) return function(self, ...)
        if DL.enabled() then
            local t = DL.buttonText(rawget(self, "text"))
            if t then self.text = t end
        end
        local r = orig(self, ...)
        -- 4.14.0: the dictionary's capsules (dictionary.lua) keep their colours when rebuilt
        local fg, border = rawget(self, "_lm_fg"), rawget(self, "_lm_border")
        if fg and type(self.label_widget) == "table" then self.label_widget.fgcolor = fg end
        if border and type(self.frame) == "table" then self.frame.color = border end
        -- 4.14.4: a rebuilt dictionary capsule keeps its fill inside the margin
        -- (type(): a colour compared to nil raises, LuaJIT calls __eq on cdata)
        if type(fg) ~= "nil" or type(border) ~= "nil" then
            pcall(function() req("librimela/dictionary").insetFill(self.frame) end)
        end
        return r
    end end)
    after(classes.KeyValuePage, "_populateItems", DL.restyleKeyValuePage, "book information")
    after(classes.BookStatusWidget, "init", DL.restyleBookStatus, "book status")
    -- 4.14.4: its headings («Statistiche», «Recensione») as section labels
    hook(classes.BookStatusWidget, "genHeader", function(orig) return function(self, title, ...)
        local r = orig(self, title, ...)
        if DL.enabled() then
            local ok, err = pcall(DL.sectionHeading, r, { title }, req("device").screen:getWidth(), self.padding)
            if not ok then logger.warn("LibriMela book status: KOReader's heading kept:", err) end
        end
        return r
    end end)
    -- KOReader's tap feedback on a coloured button ends with square corners
    -- (radius = nil): our pills get their radius back and are repainted
    hook(classes.Button, "_undoFeedbackHighlight", function(orig) return function(self, ...)
        local r = orig(self, ...)
        local radius = rawget(self, "_lm_pill")
        if type(radius) == "number" and type(self[1]) == "table" and self[1].radius ~= radius then
            self[1].radius = radius
            local okU, UIManager = pcall(require, "ui/uimanager")
            if okU and self[1].dimen then UIManager:widgetRepaint(self[1], self[1].dimen.x, self[1].dimen.y) end
        end
        return r
    end end)
    for _, w in ipairs(classes.windows or {}) do
        hook(w[1], w[2], function(orig) return function(self, ...)
            local r = orig(self, ...)
            if DL.enabled() then
                if w[3] == "alert" then
                    local okA, errA = pcall(DL.restyleAlert, self)
                    if not okA then logger.warn("LibriMela alert: KOReader's layout kept:", errA) end
                elseif w[3] == "network" then
                    local okN, errN = pcall(DL.restyleNetworkList, self)
                    if not okN then logger.warn("LibriMela Wi-Fi list: KOReader's look kept:", errN) end
                elseif w[3] == "dict" then
                    local okD, errD = pcall(DL.restyleDictWord, self)
                    if not okD then logger.warn("LibriMela dictionary: KOReader's word kept:", errD) end
                end
                local ok, err = pcall(DL.restyleWindow, self, w[3])
                if not ok then logger.warn("LibriMela windows: KOReader's look kept:", err) end
                if ok and w[3] == "dict" then
                    local okS, errS = pcall(DL.restyleSheetFrame, self)
                    if not okS then logger.warn("LibriMela dictionary: KOReader's frame kept:", errS) end
                end
            end
            return r
        end end)
    end
    return true
end

function DL.uninstall()
    if not DL._hooks then return end
    require("librimela/hooks").unhook(DL._hooks)
    if type(DL._progress) == "table" then DL._progress._lm_headings = nil end
    DL._progress = nil
    DL._hooks = nil
end

function DL.installed() return DL._hooks ~= nil end

return DL
