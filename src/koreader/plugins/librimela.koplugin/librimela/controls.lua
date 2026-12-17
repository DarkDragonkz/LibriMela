--[[
LibriMela - reading controls, as in Apple Books (iOS 26).

Screens B and C of the approved mockups (docs/archivio/LIBRIMELA-PIANO.md §2):
  * tap in the middle of the page -> "chrome": a strip at the top with the
    pages left in the chapter and a round ✕ (close the book), a strip at the
    bottom with "X di Y" and a round ☰ (reading menu);
  * ☰ -> pills stacked bottom-right: Indice · N %, Segnalibri ed
    evidenziazioni (count), Cerca nel libro, Temi e impostazioni; below, a row
    of round buttons: Vai a pagina, Ruota, Pagine/Scorrimento, Segnalibro, ⏻;
  * ⏻ -> Sospendi, Riavvia KOReader, Esci da KOReader, Spegni (only the ones
    the device supports).
A tap anywhere else closes everything. Links and highlights keep working:
main.lua gives them the tap first.

Every action is a native KOReader event (frontend/dispatcher.lua, master
dec. 2026): ShowToc, ShowBookmark, ShowFulltextSearchInput, ShowGotoDialog,
IterateRotation, SetViewMode (+ ConfigChange view_mode), ToggleBookmark,
Home, RequestSuspend, Restart, Exit, RequestPowerOff. Device events go
through UIManager:sendEvent(), as the Dispatcher does.
--]]
local Blitbuffer = require("ffi/blitbuffer")
local BottomContainer = require("ui/widget/container/bottomcontainer")
local Device = require("device")
local Event = require("ui/event")
local Geom = require("ui/geometry")
local GestureRange = require("ui/gesturerange")
local HorizontalGroup = require("ui/widget/horizontalgroup")
local HorizontalSpan = require("ui/widget/horizontalspan")
local InputContainer = require("ui/widget/container/inputcontainer")
local OverlapGroup = require("ui/widget/overlapgroup")
local RightContainer = require("ui/widget/container/rightcontainer")
local UIManager = require("ui/uimanager")
local VerticalGroup = require("ui/widget/verticalgroup")
local VerticalSpan = require("ui/widget/verticalspan")
local Settings = require("librimela/settings")
local UI = require("librimela/ui")
local Screen = Device.screen

local Controls = InputContainer:extend{
    plugin = nil,
    mode = "chrome", -- "chrome" | "menu" | "power"
}

local function has(method)
    return Device[method] ~= nil and Device[method](Device)
end

--------------------------------------------------------------------------
-- What the strips say
--------------------------------------------------------------------------

--- pages left text, "X di Y", percent read, current page.
function Controls.info(ui)
    local doc = ui.document
    local pageno = (ui.getCurrentPage and ui:getCurrentPage())
        or (ui.view and ui.view.footer and ui.view.footer.pageno) or 1
    local total = doc and doc.getPageCount and doc:getPageCount() or pageno
    local Footer = require("librimela/footer")
    local left, in_chapter = Footer.pagesLeft(ui, pageno) -- 4.10.21: one count with the status bar
    local left_text = ""
    if left then
        if left <= 0 then
            left_text = in_chapter and "Ultima pagina del capitolo" or "Ultima pagina"
        elseif left == 1 then
            left_text = "1 pagina rimanente" .. (in_chapter and " nel capitolo" or "")
        else
            left_text = string.format("%d pagine rimanenti", left) .. (in_chapter and " nel capitolo" or "")
        end
    end
    local page_text = Footer.pageOfTotal({ ui = ui, pageno = pageno, pages = total })
        or string.format("%d di %d", pageno, total)
    local pct = total > 0 and math.floor(pageno / total * 100 + 0.5) or 0
    return { left_text = left_text, page_text = page_text, percent = pct, pageno = pageno, total = total }
end

--- 4.15.0 (A-1): a chapter of Tascabile: { title = «Capitolo 181 · One Piece» (nil
-- when Tascabile does not name it), open = function (nil without its «TascabileOpenSeries»
-- event) }; nil for any other book. Never an error: an older Tascabile gives what it can.
function Controls.tascabileChapter(ui)
    local okC, Comics = pcall(require, "librimela/comics")
    if not okC then return nil end
    local ok, t = pcall(Comics.tascabile, ui)
    if not (ok and t) then return nil end
    local okT, title = pcall(Comics.chapterTitle, ui)
    title = okT and type(title) == "string" and title or nil
    local okO, can = pcall(Comics.canOpenSeries, ui)
    local out = { title = title }
    -- the tap is on the name: without a name there is nothing to touch
    if title and okO and can then
        out.title = title .. "  ›"
        out.open = function() Comics.openSeries(ui) end
    end
    return out
end

--- The strips take the page colour, so they hide the running header/footer.
function Controls.pageColor(ui)
    if Settings.feature("themes") and ui.document and ui.document.provider == "crengine" then
        local Themes = require("librimela/themes")
        return Blitbuffer.colorFromString((Themes.documentColors(Themes.current())))
    end
    return Blitbuffer.COLOR_WHITE
end

--- 4.14.2: pixels above the first line of text (KOReader's header and the top margin)
-- in paged EPUB, FB2…; nil elsewhere (PDF, comics, scroll mode). The top strip was 60
-- tall whatever the book: with a small top margin it covered half of the first line,
-- as if the page had slid down.
function Controls.topRoom(ui)
    local doc = ui and ui.document
    if not (doc and doc.provider == "crengine") or Controls.isScroll(ui) then return nil end
    if type(doc.getPageMargins) ~= "function" then return nil end
    local ok, m = pcall(doc.getPageMargins, doc)
    if not (ok and type(m) == "table" and type(m.top) == "number") then return nil end
    local header = 0
    if type(doc.getHeaderHeight) == "function" then
        local okh, hh = pcall(doc.getHeaderHeight, doc)
        if okh and type(hh) == "number" and hh > 0 then header = hh end
    end
    return math.floor(m.top + header)
end

--- Pure: height of the top strip: the usual one, lower when the text starts higher, but
-- never so low that its line of text does not fit.
function Controls.topBandHeight(band, room, min)
    if type(room) ~= "number" then return band end
    return math.max(min, math.min(band, room))
end

function Controls.annotationCount(ui)
    if ui.annotation and ui.annotation.getNumberOfAnnotations then
        local ok, n = pcall(ui.annotation.getNumberOfAnnotations, ui.annotation)
        if ok and n then return n end
    end
    return nil
end

function Controls.isBookmarked(ui)
    local b = ui.bookmark
    if not (b and b.isPageBookmarked and b.getCurrentPageNumber) then return false end
    local ok, v = pcall(function() return b:isPageBookmarked(b:getCurrentPageNumber()) end)
    return ok and v and true or false
end

function Controls.isScroll(ui)
    if ui.document and ui.document.provider == "crengine" then
        return ui.view and ui.view.view_mode == "scroll"
    end
    return ui.view and ui.view.page_scroll == true
end

--------------------------------------------------------------------------
-- Widget
--------------------------------------------------------------------------

function Controls:init()
    local ui = self.plugin.ui
    local sw, sh = Screen:getWidth(), Screen:getHeight()
    self.dimen = Geom:new{ x = 0, y = 0, w = sw, h = sh }
    local info = Controls.info(ui)
    self.info = info
    local bg = Controls.pageColor(ui)
    local chrome = self.mode == "chrome"

    -- iOS 26: round arrow top-left = back to the previous position (after a
    -- link, the index, a search): KOReader's location stack, GoBackLink
    local stack = ui.link and ui.link.location_stack
    local can_go_back = chrome and type(stack) == "table" and #stack > 0
    local top_h = Controls.topBandHeight(UI.px(UI.SIZE.band_h), Controls.topRoom(ui), UI.px(30))
    local top_edge = math.min(UI.px(UI.SIZE.edge), math.floor(top_h / 5))
    local caps_h = math.min(UI.px(UI.SIZE.round_small), top_h - top_edge)
    -- 4.15.0 (A-1): a chapter of Tascabile says which one it is («Capitolo 181 · One
    -- Piece», from the Content API describe()), and a tap on it opens the series' page when
    -- Tascabile has the event; the bottom strip has «◀ Capitolo» and «Capitolo ▶» (they were
    -- only in Temi e impostazioni). Without a name (an older Tascabile) the strip says what
    -- it said before.
    local tasc = Controls.tascabileChapter(ui)
    self.top = UI.band{
        width = sw, text = tasc and tasc.title or info.left_text, bg = bg, edge = "top", height_px = top_h,
        -- the controls close first, so Tascabile's page goes over the book
        text_callback = tasc and tasc.open and function() self:close(); tasc.open() end or nil, text_name = "series",
        -- 4.12.0 (reader mockups): words in capitals instead of round ✕ / ☰ / ‹
        left_button = can_go_back and UI.capsButton{ label = "‹ Indietro", name = "back", height_px = caps_h, callback = function() self:run("GoBackLink", true) end } or nil,
        button = chrome and UI.capsButton{ label = "Chiudi", name = "close", height_px = caps_h, callback = function() self:closeBook() end } or nil,
    }
    local menu_button = chrome and UI.capsButton{ label = "Menu", name = "menu", callback = function() self:setMode("menu") end } or nil
    local prev_button
    if tasc and chrome then
        prev_button = UI.capsButton{ label = "◀ Capitolo", name = "chapter_prev", callback = function() self:chapter(-1) end }
        menu_button = HorizontalGroup:new{ align = "center",
            UI.capsButton{ label = "Capitolo ▶", name = "chapter_next", callback = function() self:chapter(1) end },
            HorizontalSpan:new{ width = UI.px(8) }, menu_button }
    end
    self.bottom = UI.band{
        width = sw, text = info.page_text, bg = bg, edge = "bottom",
        left_button = prev_button, button = menu_button,
    }

    local pad = UI.px(UI.SIZE.pad)
    local gap = UI.px(UI.SIZE.gap)
    local column = VerticalGroup:new{ align = "right" }
    if self.mode ~= "chrome" then
        local w = Controls.menuWidth(sw, sh)
        if self.mode == "menu" then
            for _, p in ipairs(self:menuPills(w, info)) do
                table.insert(column, p)
                table.insert(column, VerticalSpan:new{ width = gap })
            end
        else
            table.insert(column, UI.actionCard{ width = w, actions = Controls.powerActions(function() self:close() end) })
            table.insert(column, VerticalSpan:new{ width = gap })
        end
        table.insert(column, self:buttonRow(w))
    end
    self.menu = column

    local bottom_part = VerticalGroup:new{
        align = "right",
        RightContainer:new{
            dimen = Geom:new{ w = sw, h = column:getSize().h },
            HorizontalGroup:new{ column, HorizontalSpan:new{ width = pad } },
        },
        VerticalSpan:new{ width = self.mode == "chrome" and 0 or gap },
        self.bottom,
    }
    self[1] = OverlapGroup:new{
        dimen = Geom:new{ w = sw, h = sh },
        self.top,
        BottomContainer:new{ dimen = Geom:new{ w = sw, h = sh }, bottom_part },
    }

    self.ges_events = {
        TapClose = { GestureRange:new{ ges = "tap", range = Geom:new{ x = 0, y = 0, w = sw, h = sh } } },
    }
    if Device:hasKeys() then
        self.key_events = { Close = { { Device.input.group.Back } } }
    end
end

--- Width of the reading menu: 78% of the short side, so in landscape it keeps the
-- portrait width instead of stretching across the page.
function Controls.menuWidth(sw, sh)
    return math.floor(math.min(sw, sh) * 0.78)
end

function Controls:menuPills(w, info)
    local ui = self.plugin.ui
    local count = Controls.annotationCount(ui)
    local okC, Comics = pcall(require, "librimela/comics")
    local pictures = okC and Comics.isComicFile(ui) -- CBZ, images: no text to search
    local pills = {
        UI.pill{ width = w, name = "toc", label = "Indice · " .. info.percent .. "%", icon = "toc",
                 progress = info.percent / 100, callback = function() self:run("ShowToc") end },
        UI.pill{ width = w, name = "bookmarks", label = "Segnalibri ed evidenziazioni",
                 right = count and tostring(count) or nil, icon = (not count) and "bookmark" or nil,
                 callback = function() self:run("ShowBookmark") end },
        not pictures and UI.pill{ width = w, name = "search", label = "Cerca nel libro", icon = "search",
                 callback = function() self:run("ShowFulltextSearchInput") end } or false,
        UI.pill{ width = w, name = "themes", label = "Temi e impostazioni", icon = "themes",
                 callback = function() self:close(); self.plugin:onABXShowPanel() end },
    }
    local out = {}
    for _, p in ipairs(pills) do if p then out[#out + 1] = p end end
    return out
end

function Controls:buttonRow(w)
    local ui = self.plugin.ui
    local gap = UI.px(UI.SIZE.gap)
    local n = 5
    local bw = math.floor((w - (n - 1) * gap) / n)
    local scroll = Controls.isScroll(ui)
    local defs = {
        { icon = "goto", name = "goto", label = "Vai a", cb = function() self:run("ShowGotoDialog") end },
        { icon = "rotate", name = "rotate", label = "Ruota", cb = function() self:close(); UIManager:sendEvent(Event:new("IterateRotation")) end },
        { icon = scroll and "page" or "scroll", name = "viewmode", label = scroll and "Pagine" or "Scorrimento", cb = function() self:toggleViewMode() end },
        { icon = Controls.isBookmarked(ui) and "bookmark-on" or "bookmark", name = "bookmark", label = "Segnalibro", cb = function()
            ui:handleEvent(Event:new("ToggleBookmark"))
            self:rebuild()
        end },
        { icon = "power", name = "power", label = "Spegni", selected = self.mode == "power",
          cb = function() self:setMode(self.mode == "power" and "menu" or "power") end },
    }
    -- S-11 (14/12/2026): a name under each icon, inside the button (over a page it
    -- would not be readable); the whole button answers
    local row = HorizontalGroup:new{ align = "center" }
    for i, d in ipairs(defs) do
        table.insert(row, UI.round{ icon = d.icon, name = d.name, width = bw, selected = d.selected,
            label = d.label, callback = d.cb })
        if i < n then table.insert(row, HorizontalSpan:new{ width = gap }) end
    end
    return row
end

--- End of «Esci da KOReader». KOReader's Exit closes its FileManager (or the reader)
-- and quits only when no window is left; the Home and the screens of LibriMela sit
-- above the FileManager, so KOReader stayed open with nothing happening. Once
-- KOReader's own windows are gone, quit as KOReader would (exit code 0). Returns
-- true when it quit. FM and RUI default to KOReader's modules (passed in by tests).
function Controls.finishExit(ui_manager, FM, RUI)
    local function instance(mod, given)
        if given ~= nil then return given.instance end
        local ok, m = pcall(require, mod)
        return ok and type(m) == "table" and m.instance or nil
    end
    if instance("apps/filemanager/filemanager", FM) or instance("apps/reader/readerui", RUI) then
        return false
    end
    ui_manager:quit()
    return true
end

--- Sospendi / Riavvia / Esci / Spegni, only those the device can do.
-- Same calls as KOReader's own Exit menu (ui/elements/common_exit_menu_table.lua):
-- UIManager:suspend() / askForPowerOff() directly, Restart / Exit broadcast to every
-- window. A plain sendEvent stopped at the window on top (the Home, a LibriMela
-- screen), which has no DeviceListener, so nothing happened.
function Controls.powerActions(before)
    local function run(fn)
        return function()
            if before then before() end
            -- after the sheet has closed and the screen under it is back
            UIManager:nextTick(fn)
        end
    end
    local function broadcast(ev) return run(function() UIManager:broadcastEvent(Event:new(ev)) end) end
    local function exit()
        UIManager:broadcastEvent(Event:new("Exit"))
        -- two ticks: the reader closes itself on its own next tick (ReaderMenu:exitOrRestart)
        UIManager:nextTick(function() UIManager:nextTick(function() Controls.finishExit(UIManager) end) end)
    end
    local list = {}
    if has("canSuspend") then table.insert(list, { icon = "sleep", label = "Sospendi", name = "suspend",
        callback = run(function() UIManager:suspend() end) }) end
    if has("canRestart") then table.insert(list, { icon = "restart", label = "Riavvia KOReader", name = "restart",
        callback = broadcast("Restart") }) end
    table.insert(list, { icon = "exit", label = "Esci da KOReader", name = "exit", callback = run(exit) })
    if has("canPowerOff") then table.insert(list, { icon = "power", label = "Spegni", name = "poweroff", bold = true,
        callback = run(function() UIManager:askForPowerOff() end) }) end
    return list
end

--- Title of the sheet from the actions it shows (review of 4.13.0: on the Kindle there is
-- no «Spegni», and the title said it): «Sospendi, riavvia, esci», with «Spegni» first
-- where the device can power off (pure, tested).
Controls.POWER_WORDS = { poweroff = "spegni", suspend = "sospendi", restart = "riavvia", exit = "esci" }
function Controls.powerTitle(list)
    local words = {}
    for _, a in ipairs(list or {}) do
        if a.name == "poweroff" then table.insert(words, 1, Controls.POWER_WORDS.poweroff)
        elseif Controls.POWER_WORDS[a.name] then words[#words + 1] = Controls.POWER_WORDS[a.name] end
    end
    if #words == 0 then return "Esci" end
    local t = table.concat(words, ", ")
    return t:sub(1, 1):upper() .. t:sub(2)
end

--------------------------------------------------------------------------
-- Behaviour
--------------------------------------------------------------------------

function Controls:run(event, arg)
    self:close()
    self.plugin.ui:handleEvent(Event:new(event, arg))
end

--- 4.15.0 (A-1): ◀ / ▶ in the bottom strip: Tascabile's own events (as in Temi e impostazioni).
function Controls:chapter(step)
    self:close()
    require("librimela/comics").chapter(self.plugin.ui, step)
end

function Controls:closeBook()
    self:close()
    self.plugin.ui:handleEvent(Event:new("Home"))
end

function Controls:toggleViewMode()
    local ui = self.plugin.ui
    local scroll = not Controls.isScroll(ui)
    self:close()
    if ui.document and ui.document.provider == "crengine" then
        -- same two events as the bottom menu (ConfigDialog): config value, then the option's event
        ui:handleEvent(Event:new("ConfigChange", "view_mode", scroll and 1 or 0))
        ui:handleEvent(Event:new("SetViewMode", scroll and "scroll" or "page"))
    else
        require("librimela/comics").setScroll(ui, scroll)
    end
end

function Controls:setMode(mode)
    self.mode = mode
    self:rebuild()
end

function Controls:rebuild()
    self:free()
    self:init()
    -- repaint the page underneath too (UIManager repaints the dirty window and all
    -- above it): the ⏻ sheet is shorter than the pills, which otherwise stayed on screen
    local ui = self.plugin and self.plugin.ui
    UIManager:setDirty(ui or "all", "ui")
end

function Controls:onShow()
    UIManager:setDirty(self, "ui")
end

function Controls:onCloseWidget()
    -- give the page under the strips and the menu back
    UIManager:setDirty(nil, "ui")
end

function Controls:close()
    UIManager:close(self)
end

function Controls:onClose()
    self:close()
    return true
end

function Controls:onTapClose()
    -- buttons and pills handle their own taps first (children before parent)
    self:close()
    return true
end

--------------------------------------------------------------------------
-- ⏻ on its own (library / gesture, no book open)
--------------------------------------------------------------------------
local PowerSheet = require("librimela/sheet"):extend{
    -- 4.13 «Mela × giornale»: a LibriMela sheet (serif title, «ANNULLA», rows on rules),
    -- no more a rounded card with an «Annulla» pill
    title = nil, name = "librimela_power", done_text = "Annulla", above_bar = false,
}

--- Seconds on a monotonic clock (KOReader's ui/time), or nil when it is missing.
function Controls.clock()
    local ok, t = pcall(require, "ui/time")
    if ok and type(t) == "table" and type(t.now) == "function" and type(t.to_s) == "function" then
        local okN, v = pcall(function() return t.to_s(t.now()) end)
        if okN then return v end
    end
    return nil
end

--- A tap may act on a destructive sheet only GUARD_S after it opened (pure, tested).
Controls.GUARD_S = 0.4
function Controls.tapReady(shown_at, now)
    if not shown_at then return true end
    now = now or Controls.clock()
    if not now then return true end
    return now - shown_at >= Controls.GUARD_S
end

function PowerSheet:init()
    -- D6.1: no action for a tap that arrives right after the sheet opened (a second tap
    -- meant for the bar or the row under it): Riavvia and Esci act without asking
    local actions = Controls.powerActions(function() UIManager:close(self) end)
    for _, a in ipairs(actions) do
        local cb = a.callback
        a.callback = function(...) if Controls.tapReady(self._shown_at) then return cb(...) end end
    end
    self.title = Controls.powerTitle(actions)
    self.build = function(_, w) return UI.actionCard{ width = w, actions = actions, no_top = true } end
    -- D6.1 (audit LM-036): above LibriMela's bottom bar, not over its tabs; 4.13.1: the
    -- whole bar, its black line included (review of 4.13.0: 74 of 76 covered the line)
    self.bottom_gap = self.above_bar and UI.px(require("librimela/tokens").LENGTH.nav_h) or 0
    require("librimela/sheet").init(self)
    self._shown_at = self._shown_at or Controls.clock()
end

Controls.PowerSheet = PowerSheet

return Controls
