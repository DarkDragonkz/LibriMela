--[[
LibriMela 4.12.0 - «Vai a» (reader mockups approved on 15/12/2026).

A sheet over the page, with the page still visible above it:
  Vai a ............................................. FINE
  Pagina   Percentuale   Capitolo                      (tabs)
  128  di 312                         [ ↶ Torna a p. 97 ]
  −  ───────●──────────  +                             (the book; tap or drag)
            3 · IL SENTIERO
  [1][2][3] [4][5][6] [7][8][9] [⌫][0][Vai]
The bar and − / + move the page behind the sheet at once, so you see where you
land; the keypad types a page (or a percentage, or a chapter number) and «Vai»
goes there and closes. «Torna a p. N» goes back to where you were before.

Everything is KOReader's: the GotoPage event (ReaderRolling / ReaderPaging), the
location stack of ReaderLink (addCurrentLocationToStack before the first jump, as
ReaderGoto does; GoBackLink to come back), ReaderToc for the chapters. Opened
instead of KOReader's own «Vai a» window by a reversible class hook on
ReaderGoto:onShowGotoDialog, only in the standalone interface with the windows
restyled (setting menu_restyle); any error leaves KOReader's window.
--]]
local Event = require("ui/event")
local logger = require("logger")

local Goto = {}

--------------------------------------------------------------------------
-- Pure helpers (tested)
--------------------------------------------------------------------------

function Goto.clamp(n, lo, hi)
    if n < lo then return lo end
    if n > hi then return hi end
    return n
end

--- The keypad: a digit added to `input` (at most `max_len` digits, no leading 0);
-- "back" removes the last one.
function Goto.type(input, key, max_len)
    input = input or ""
    if key == "back" then return input:sub(1, -2) end
    if not tostring(key):match("^%d$") then return input end
    if input == "" and key == "0" then return input end
    if #input >= (max_len or 6) then return input end
    return input .. key
end

--- How many digits the keypad takes in a mode.
function Goto.maxLen(mode, pages, chapters)
    if mode == "percent" then return 3 end
    if mode == "chapter" then return #tostring(math.max(1, chapters or 1)) end
    return #tostring(math.max(1, pages or 1))
end

--- The page a typed number means, or nil. d = { pages, ticks = { first page of each chapter } }.
function Goto.target(mode, input, d)
    local n = tonumber(input)
    if not (n and d and d.pages and d.pages > 0) then return nil end
    if mode == "percent" then
        n = Goto.clamp(n, 0, 100)
        return Goto.clamp(math.floor(d.pages * n / 100 + 0.5), 1, d.pages)
    elseif mode == "chapter" then
        local p = d.ticks and d.ticks[n]
        return p and Goto.clamp(p, 1, d.pages) or nil
    end
    return Goto.clamp(math.floor(n), 1, d.pages)
end

--- Number of the chapter (1-based) a page is in, or nil.
function Goto.chapterOf(ticks, page)
    if type(ticks) ~= "table" or not page then return nil end
    local idx
    for i, p in ipairs(ticks) do
        if p <= page then idx = i else break end
    end
    return idx
end

--- What the big number shows when nothing is typed: the page, the percentage or
-- the chapter where the book is now.
function Goto.shown(mode, d)
    if mode == "percent" then return tostring(math.floor((d.page / math.max(1, d.pages)) * 100 + 0.5)) end
    if mode == "chapter" then return tostring(Goto.chapterOf(d.ticks, d.page) or 1) end
    return tostring(d.page)
end

--- The words after the big number.
function Goto.unit(mode, d)
    if mode == "percent" then return "%" end
    if mode == "chapter" then return "di " .. #(d.ticks or {}) end
    return "di " .. d.pages
end

--------------------------------------------------------------------------
-- KOReader side
--------------------------------------------------------------------------
local function call(obj, name, ...)
    if type(obj) ~= "table" or type(obj[name]) ~= "function" then return nil end
    local ok, r = pcall(obj[name], obj, ...)
    if ok then return r end
    return nil
end

--- The page «Vai» goes to: only what was typed (review of 4.12.0: with nothing typed,
-- «Vai» moved the page by the percent's rounding or to the chapter's start). nil = none.
function Goto.goTarget(mode, input, d)
    if input == nil or input == "" then return nil end
    return Goto.target(mode, input, d)
end

--- true when the book needs KOReader's own window: it shows the publisher's page
-- numbers, or has hidden flows («[x]y» pages), which this sheet does not know.
function Goto.useNative(ui)
    local pm, doc = ui and ui.pagemap, ui and ui.document
    if pm and call(pm, "wantsPageLabels") then return true end
    if doc and call(doc, "hasHiddenFlows") then return true end
    return false
end

--- true when the book has a page pinned with «Fissa pagina».
function Goto.hasPinned(ui)
    local ds = ui and ui.doc_settings
    return (ds and call(ds, "has", "pinned_page")) and true or false
end

--- The function that moves the page: the place left goes on KOReader's location stack
-- once, before the first jump, as ReaderGoto does («Torna a p. N» comes back to it).
-- `send(page)` (tests) replaces the GotoPage event.
function Goto.jumper(ui, state, send)
    send = send or function(page) ui:handleEvent(Event:new("GotoPage", page)) end
    return function(page)
        if not state.pushed and ui.link then
            call(ui.link, "addCurrentLocationToStack")
            state.pushed = true
        end
        send(page)
    end
end

--- Page of the newest place in KOReader's location stack, or nil.
function Goto.backPage(ui)
    local stack = ui and ui.link and ui.link.location_stack
    local loc = type(stack) == "table" and stack[#stack]
    if type(loc) ~= "table" then return nil end
    if loc.xpointer and ui.document then
        return tonumber(call(ui.document, "getPageFromXPointer", loc.xpointer))
    end
    if type(loc[1]) == "table" and loc[1].page then return tonumber(loc[1].page) end
    return tonumber(loc.page)
end

--- Data about the open book: { page, pages, ticks, titles }.
function Goto.data(ui)
    local doc = ui and ui.document
    if not doc then return nil end
    local d = {}
    d.page = tonumber(call(ui, "getCurrentPage"))
    d.pages = tonumber(call(doc, "getPageCount"))
    if not (d.page and d.pages and d.pages > 0) then return nil end
    local ticks = ui.toc and call(ui.toc, "getTocTicksFlattened")
    if type(ticks) == "table" and #ticks > 0 then d.ticks = ticks end
    return d
end

local function chapterTitle(ui, page)
    return ui.toc and call(ui.toc, "getTocTitleByPage", page) or nil
end

--- Sizes of the sheet (logical px). Review of 4.13.0: in landscape (about 463 units
-- for the content on the Colorsoft) the sheet scrolled and the «⌫ 0 Vai» row was off
-- screen: there everything is lower.
function Goto.metrics(sw, sh)
    if tonumber(sw) and tonumber(sh) and sw > sh then
        return { tabs = 38, tabs_gap = 6, big = 32, head = 48, head_gap = 4, chap = 22, chap_gap = 6,
            btn = 36, btn_gap = 8, key = 40, key_gap = 6 }
    end
    return { tabs = 44, tabs_gap = 12, big = 40, head = 60, head_gap = 10, chap = 26, chap_gap = 14,
        btn = 42, btn_gap = 12, key = 50, key_gap = 8 }
end

--- Height of the content with sizes `m` (logical px, slider 44): to check it fits.
function Goto.contentHeight(m)
    return m.tabs + m.tabs_gap + m.head + m.head_gap + 44 + m.chap + m.chap_gap + m.btn + m.btn_gap
        + 4 * m.key + 3 * m.key_gap
end

--- Show the sheet for the book open in `ui`. Returns the sheet, or nil when the
-- book gives no page numbers, or shows the publisher's or has hidden flows (KOReader's
-- window is used then). `rg` = KOReader's ReaderGoto («Fissa pagina», «Vai alla
-- pagina fissata»).
function Goto.show(ui, rg)
    if Goto.useNative(ui) then return nil end
    local d = Goto.data(ui)
    if not d then return nil end
    local Sheet = require("librimela/sheet")
    local state = { mode = "page", input = "", pushed = false }

    local sheet
    local function refresh()
        d = Goto.data(ui) or d
        sheet:rebuild()
    end
    local jump = Goto.jumper(ui, state)
    sheet = Sheet:new{
        title = "Vai a",
        name = "librimela_goto",
        build = function(_, w) return Goto.build(ui, w, d, state, jump, refresh, function() sheet:close() end, rg) end,
    }
    require("ui/uimanager"):show(sheet)
    return sheet
end

--- The buttons of the row under the bar: { text, name, callback, hold_callback, disabled }.
-- Without a pinned page «Vai alla fissata» is shown off, with no callback (review of
-- 4.13.0: wrapped in an AlphaContainer it took the taps at the screen's top left).
function Goto.extraButtons(ui, rg, close)
    local out = {}
    if not rg then return out end
    if type(rg.onPinPage) == "function" then
        out[#out + 1] = { text = "Fissa pagina", name = "goto_pin",
            callback = function() close(); rg:onPinPage() end,
            hold_callback = function()
                if not Goto.hasPinned(ui) then return end
                local ConfirmBox = require("ui/widget/confirmbox")
                require("ui/uimanager"):show(ConfirmBox:new{ text = "Togliere la pagina fissata?", ok_text = "Togli",
                    ok_callback = function() close(); rg:onPinPage(nil, true) end })
            end }
        local has = Goto.hasPinned(ui) and type(rg.onGoToPinnedPage) == "function"
        out[#out + 1] = { text = "Vai alla fissata", name = "goto_pinned", disabled = not has,
            callback = has and function() close(); rg:onGoToPinnedPage() end or nil }
    end
    if type(rg.onShowSkimtoDialog) == "function" then
        out[#out + 1] = { text = "Scorri", name = "goto_skim",
            callback = function() close(); rg:onShowSkimtoDialog() end }
    end
    if Goto._native then
        out[#out + 1] = { text = "Altro…", name = "goto_native",
            callback = function() close(); Goto._native(rg) end }
    end
    return out
end

function Goto.build(ui, w, d, state, jump, refresh, close, rg)
    local Geom = require("ui/geometry")
    local HorizontalGroup = require("ui/widget/horizontalgroup")
    local HorizontalSpan = require("ui/widget/horizontalspan")
    local LeftContainer = require("ui/widget/container/leftcontainer")
    local CenterContainer = require("ui/widget/container/centercontainer")
    local OverlapGroup = require("ui/widget/overlapgroup")
    local RightContainer = require("ui/widget/container/rightcontainer")
    local TextWidget = require("ui/widget/textwidget")
    local VerticalGroup = require("ui/widget/verticalgroup")
    local VerticalSpan = require("ui/widget/verticalspan")
    local UI = require("librimela/ui")
    local Tok = require("librimela/tokens")
    local W = require("librimela/standalone/widgets")
    local px = UI.px
    local Screen = require("device").screen
    local m = Goto.metrics(Screen and Screen:getWidth(), Screen and Screen:getHeight())
    local vg = VerticalGroup:new{ align = "left" }
    local function add(widget, gap)
        table.insert(vg, widget)
        if gap then table.insert(vg, VerticalSpan:new{ width = gap }) end
    end

    -- tabs
    local tabs = {
        { text = "Pagina", mode = "page" },
        { text = "Percentuale", mode = "percent" },
    }
    if d.ticks and #d.ticks > 1 then table.insert(tabs, { text = "Capitolo", mode = "chapter" }) end
    local items = {}
    for _, t in ipairs(tabs) do
        table.insert(items, { text = t.text, size = 16, selected = state.mode == t.mode, name = "goto_tab_" .. t.mode,
            callback = function()
                if state.mode ~= t.mode then state.mode, state.input = t.mode, ""; refresh() end
            end })
    end
    add(UI.segmented{ width = w, height = m.tabs, items = items }, px(m.tabs_gap))

    -- the big number, «di 312», and «Torna a p. N»
    local shown = state.input ~= "" and state.input or Goto.shown(state.mode, d)
    local big = TextWidget:new{ text = shown, face = UI.face(m.big), bold = true, padding = 0 }
    local num = HorizontalGroup:new{ align = "bottom",
        big, HorizontalSpan:new{ width = px(10) },
        UI.text(Goto.unit(state.mode, d), 18, { color = Tok.COLOR.text2 }) }
    local row_h = math.max(px(m.head), num:getSize().h)
    local head = OverlapGroup:new{ dimen = Geom:new{ w = w, h = row_h },
        LeftContainer:new{ dimen = Geom:new{ w = w, h = row_h }, num } }
    local back = Goto.backPage(ui)
    if back then
        local label = "Torna a p. " .. back
        local bw = math.min(math.floor(w / 2), TextWidget:new{ text = label, face = UI.face(15), bold = true }:getSize().w + px(36))
        table.insert(head, RightContainer:new{ dimen = Geom:new{ w = w, h = row_h },
            UI.capsuleButton{ text = label, width = bw, height = m.btn, size = 15, name = "goto_back",
                callback = function()
                    ui:handleEvent(Event:new("GoBackLink"))
                    state.pushed, state.input = false, ""
                    refresh()
                end } })
    end
    add(head, px(m.head_gap))

    -- the book: − / + one page, tap or drag anywhere; the page behind moves at once
    add(UI.slider{ width = w, name = "goto_slider", min = 1, max = math.max(2, d.pages), step = 1, value = d.page,
        on_change = function(v)
            state.input = ""
            jump(v)
            refresh()
        end })
    local chapter = chapterTitle(ui, d.page)
    if chapter and chapter ~= "" then
        local n = Goto.chapterOf(d.ticks, d.page)
        add(CenterContainer:new{ dimen = Geom:new{ w = w, h = px(m.chap) },
            W.capsText((n and (n .. " · ") or "") .. chapter, Tok.FONT_SIZE.label, { max_width = w }) }, px(m.chap_gap))
    else
        add(VerticalSpan:new{ width = px(m.chap_gap) })
    end

    -- «Fissa pagina» (long press: remove it), «Vai alla fissata», «Scorri» and «Altro…»,
    -- as in KOReader's window (reviews of 4.12.0 and 4.13.0): «Altro…» opens that window,
    -- for what the sheet does not do (+20 / −5, a percent with decimals)
    local extra = Goto.extraButtons(ui, rg, close)
    if #extra > 0 then
        local bg = px(8)
        local bw = math.floor((w - (#extra - 1) * bg) / #extra)
        local row = HorizontalGroup:new{ align = "center" }
        for i, b in ipairs(extra) do
            local btn = UI.capsuleButton{ text = b.text, width = bw, height = m.btn, size = 14, name = b.name,
                callback = b.callback, disabled = b.disabled }
            if b.hold_callback and btn.callback then btn.hold_callback = b.hold_callback end
            table.insert(row, btn)
            if i < #extra then table.insert(row, HorizontalSpan:new{ width = bg }) end
        end
        add(row, px(m.btn_gap))
    end

    -- keypad
    local gap = px(m.key_gap)
    local kw = math.floor((w - 2 * gap) / 3)
    local kh = m.key
    local max_len = Goto.maxLen(state.mode, d.pages, d.ticks and #d.ticks)
    local function key(label, k)
        return UI.capsuleButton{ text = label, width = kw, height = kh, size = 22, name = "goto_key_" .. k,
            callback = function()
                state.input = Goto.type(state.input, k, max_len)
                refresh()
            end }
    end
    local go_label = "Vai"
    local go = UI.capsuleButton{ text = go_label, width = kw, height = kh, size = 18, active = true, name = "goto_go",
        callback = function()
            local page = Goto.goTarget(state.mode, state.input, d)
            if page and page ~= d.page then jump(page) end
            close()
        end }
    local rows = { { "1", "2", "3" }, { "4", "5", "6" }, { "7", "8", "9" }, { "⌫", "0", "go" } }
    for r, keys in ipairs(rows) do
        local hg = HorizontalGroup:new{ align = "center" }
        for i, k in ipairs(keys) do
            if k == "go" then
                table.insert(hg, go)
            elseif k == "⌫" then
                table.insert(hg, key("⌫", "back"))
            else
                table.insert(hg, key(k, k))
            end
            if i < #keys then table.insert(hg, HorizontalSpan:new{ width = gap }) end
        end
        add(hg, r < #rows and gap or nil)
    end
    return vg
end

--------------------------------------------------------------------------
-- Hook (class level, once; reversible)
--------------------------------------------------------------------------
Goto._hooks = nil

function Goto.enabled()
    local ok, TMR = pcall(require, "librimela/touch_menu")
    return ok and TMR.enabled() or false
end

function Goto.install(ReaderGoto)
    if Goto._hooks then return true end
    if ReaderGoto == nil then
        local ok, C = pcall(require, "apps/reader/modules/readergoto")
        ReaderGoto = ok and C or nil
    end
    Goto._hooks = {}
    require("librimela/hooks").hook(Goto._hooks, ReaderGoto, "onShowGotoDialog", function(orig)
        -- «Altro…» in the sheet opens KOReader's own window
        Goto._native = orig
        return function(self, ...)
            if Goto.enabled() then
                local ok, res = pcall(Goto.show, self.ui, self)
                if ok and res then return true end
                if not ok then logger.warn("LibriMela «Vai a»: KOReader's window kept:", res) end
            end
            return orig(self, ...)
        end
    end)
    return true
end

function Goto.installed() return Goto._hooks ~= nil end

function Goto.uninstall()
    require("librimela/hooks").unhook(Goto._hooks)
    Goto._hooks = nil
    Goto._native = nil
end

return Goto
