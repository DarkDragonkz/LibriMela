--[[--
LibriMela UI Integration API, version 1 (D4.5). Contract: docs/development/UI_API.md

Lets another plugin (today Tascabile) show its own window *inside* LibriMela:
LibriMela's status bar on top (tap = quick panel), LibriMela's bottom bar with
its tab lit, LibriMela's colours, fonts and sizes, LibriMela's context menu
(action sheet) and quick panel. Separate from the Content Provider API
(librimela/content/registry), which is about *what* is listed, not how it looks.

Discovery without dependencies (LibriMela loads this module with its plugin):

    local api = package.loaded["librimela/integration/ui"]
    if type(api) == "table" and api.API_VERSION == 1 and api.active() then ... end

Version rules: additions keep API_VERSION = 1 (check a function exists before
calling it); a change that breaks a guest raises API_VERSION. Almost every entry
point is protected: a failure returns nil/false, goes to the log, and the guest keeps
its own look. No internal pcall in `tokens`, `area`, `iconFile`, `active`, `available`
and `enableTopDrawer`: they practically never fail, but a careful guest calls them
inside its own pcall (UI_API.md, review LM-core B9).
]]

local API = {
    API_VERSION = 1,
    MINOR = 12,       -- additions within version 1 (1: on_refresh; 2: largeTitle, groupCaption, searchField, group, segmented, roundButton, menu icons;
                      -- 3: switch, progressBar, emptyState, errorState, backButton, group subtitle/switch, roundButton count, confirm, alert, toast, input;
                      -- 4: global top drawer (isTopDrawerGesture, openTopDrawer, enableTopDrawer, automatic in attach),
                      --    «Altro» from a guest = LibriMela's Altro screen, currentTab, palette;
                      -- 5: tokens colors.highlight + highlight_on, roundButton badge_outside,
                      --    menu items `checked`, numeric strings as counts;
                      -- 6: available() - the building blocks also inside a book, where active() is false;
                      -- 7: «Correzione colori» - colorFix, saturate, refreshMode;
                      -- 8: homeAfterReader;
                      -- 9: D98 «Mela × giornale» - screenHead, sectionLabel, tabs; tokens
                      --    lengths rule_heavy, accent_bar, mark; font_sizes title_large, label, number;
                      -- 10: autoUpdateCheck;
                      -- 11: screenHead o.grow, the head as tall as a taller `right`;
                      -- 12: lower head (L-1): title_large 28, lengths head_row, head_button,
                      --     large_title_h from the tokens; the head always as tall as its `right`;
                      --     openSettings("librimela" | "koreader"), L-5)
}

API._plugin = nil     -- LibriMela instance of the FileManager (set by main.lua)

function API._setPlugin(plugin) API._plugin = plugin end

local function req(name)
    local ok, m = pcall(require, name)
    return ok and m or nil
end

--- MINOR 6: is LibriMela the interface the user chose? (plugin enabled, standalone
-- mode; 4.10.26, D89: SimpleUI is no longer looked for). True inside a book too: there LibriMela's Home is
-- not on screen (active() is false) but its look is still the one in use, so a guest
-- may use the building blocks (menu, tokens, iconFile, confirm, alert...) for the
-- sheets it shows over the reader. Bars and screens (attach) still need active().
function API.available()
    local Settings = req("librimela/settings")
    if not (Settings and Settings.read("enabled")) then return false end
    local Router = req("librimela/standalone/router")
    return (Router and Router.isStandalone()) and true or false
end

--- Is LibriMela's interface the one on screen? (available(), and its FileManager is
-- the live one). Guests check this before attach.
function API.active()
    if not API.available() then return false end
    local p = API._plugin
    if not (p and type(p.ui) == "table") then return false end
    -- 4.10.14 (LM-core A4): only while that FileManager is the live one. Opening a book
    -- closes it (FileManager.instance = nil) but API._plugin still holds the old plugin.
    local FM = package.loaded["apps/filemanager/filemanager"]
    return type(FM) == "table" and FM.instance == p.ui
end

--------------------------------------------------------------------------
-- Design tokens: plain data (hex colours, font names, scaled sizes)
--------------------------------------------------------------------------
-- D98: from librimela/tokens (accent stays ink here: the orange is colors.highlight)
local Tok = require("librimela/tokens")
API.COLORS = {
    bg = Tok.COLOR.surface, text = Tok.COLOR.ink, text2 = Tok.COLOR.text2, text3 = Tok.COLOR.text3,
    card = Tok.COLOR.fill, card_border = Tok.COLOR.border, rule = Tok.COLOR.rule, fill = Tok.COLOR.fill,
    border = Tok.COLOR.border, accent = Tok.COLOR.ink, on_accent = Tok.COLOR.on_accent, track = Tok.COLOR.track,
    disabled = Tok.COLOR.disabled,
}
-- font sizes in points (as Font:getFace takes them)
API.FONT_SIZES = { title = 26, heading = 20, body = 17, caption = 13, tab = 12,
    title_large = Tok.FONT_SIZE.title_large, label = Tok.FONT_SIZE.label, number = Tok.FONT_SIZE.number }
-- lengths in logical px (scaled below)
API.LENGTHS = { margin = Tok.LENGTH.margin, status_h = Tok.LENGTH.status_h, nav_h = Tok.LENGTH.nav_h,
    radius_card = Tok.LENGTH.radius_card, radius_button = Tok.LENGTH.radius_button,
    radius_cover = Tok.LENGTH.radius_cover, gap = Tok.LENGTH.gap, row_h = Tok.LENGTH.row_h,
    rule_heavy = Tok.LENGTH.rule_heavy, accent_bar = Tok.LENGTH.accent_bar, mark = Tok.LENGTH.mark,
    large_title_h = Tok.LENGTH.head_h, section_label_h = 30, tabs_h = 38, -- MINOR 9: heights of screenHead, sectionLabel, tabs
    head_row = Tok.LENGTH.head_row, head_button = Tok.LENGTH.head_button } -- MINOR 12 (L-1)

function API.highlightOn()
    local UI = req("librimela/ui")
    if not (UI and type(UI.colorOn) == "function") then return false end
    local ok, on = pcall(UI.colorOn)
    return ok and on == true
end

--- MINOR 7 (4.10.28): «Correzione colori» of LibriMela, one setting for both
-- plugins. { level = "off"|"light"|"medium"|"strong", saturation = number,
-- screen_refresh = "ui"|"flashui" }; level "off" on a grey screen.
function API.colorFix()
    local CF = req("librimela/colorfix")
    if not CF then return { level = "off", saturation = 1.0, screen_refresh = "ui" } end
    local ok, i = pcall(CF.info)
    return ok and i or { level = "off", saturation = 1.0, screen_refresh = "ui" }
end

--- MINOR 7: saturate a colour cover (blitbuffer) in place before drawing it; a
-- grey one, or level "off", is left as it is. Returns bb.
function API.saturate(bb)
    local CF = req("librimela/colorfix")
    if not (CF and bb) then return bb end
    pcall(CF.saturate, bb)
    return bb
end

--- MINOR 7: the refresh for a whole screen ("ui" or "flashui"): at Forte a page
-- change ("ui") of a screen with covers becomes "flashui" (keep dither true).
-- 4.10.29: page_change (optional, default true as documented in MINOR 7) false for
-- any other redraw, which then stays "ui".
function API.refreshMode(mode, has_images, page_change)
    local CF = req("librimela/colorfix")
    if not CF then return mode end
    local ok, m = pcall(CF.refreshMode, mode, has_images, page_change ~= false)
    return ok and m or mode
end

function API.tokens()
    local Screen = require("device").screen
    local lengths = {}
    for k, v in pairs(API.LENGTHS) do lengths[k] = Screen:scaleBySize(v) end
    local serif, serif_bold
    local Typo = req("librimela/typography")
    if Typo and Typo.fontFile then
        serif = Typo.fontFile("Source Serif 4") or Typo.fontFile("Literata")
        serif_bold = Typo.fontFile("Source Serif 4", "bold") or Typo.fontFile("Literata", "bold")
    end
    local colors, sizes = {}, {}
    for k, v in pairs(API.COLORS) do colors[k] = v end
    local UIm = req("librimela/ui")
    colors.highlight = UIm and type(UIm.ACCENT) == "string" and UIm.ACCENT or Tok.COLOR.accent
    for k, v in pairs(API.FONT_SIZES) do sizes[k] = v end
    return {
        version = API.API_VERSION,
        -- night mode = KOReader's screen inversion (D36): draw with these colours
        night = Screen.night_mode and true or false,
        colors = colors,
        -- MINOR 5: LibriMela's orange (colors.highlight) and whether LibriMela uses it
        -- now (colours on: Colorsoft with «Resa dei colori»); off -> draw in black
        highlight_on = API.highlightOn(),
        fonts = { ui = "cfont", serif = serif, serif_bold = serif_bold },
        font_sizes = sizes,
        lengths = lengths,
    }
end

--- Path of a LibriMela icon ("home", "library", "search", "more", "explore",
-- "sun", "moon", "wifi", "filter", ...), nil if it does not exist.
function API.iconFile(name)
    local UI = req("librimela/ui")
    if not (UI and UI.path and type(name) == "string" and name:match("^[%w%-_]+$")) then return nil end
    local f = UI.path .. "/icons/lm-" .. name .. ".svg"
    local lfs = req("libs/libkoreader-lfs")
    if lfs and lfs.attributes(f, "mode") ~= "file" then return nil end
    return f
end

--------------------------------------------------------------------------
-- Frame: LibriMela's bars around a guest window
--------------------------------------------------------------------------

--- Area left to the guest between the bars: { x, y, w, h }.
function API.area()
    local Screen = require("device").screen
    local sw, sh = Screen:getWidth(), Screen:getHeight()
    local top = Screen:scaleBySize(API.LENGTHS.status_h)
    local bottom = Screen:scaleBySize(API.LENGTHS.nav_h)
    return { x = 0, y = top, w = sw, h = sh - top - bottom }
end

--- What a tap on tab `id` does for a guest attached with `o` (pure, tested):
-- "guest" (o.on_tab handled it), "reselect", "leave" (close the guest and show
-- LibriMela's screen). MINOR 4: «Altro» is "leave" too - the same Altro screen as
-- from Home or Libreria (until 4.1.2 a sheet over the guest, which covered the bar:
-- a tap meant for Home landed on «Torna all'interfaccia nativa», audit P-004).
function API.tabAction(o, id, handled)
    if handled then return "guest" end
    if id == o.tab and id ~= "search" and id ~= "more" then return "reselect" end
    return "leave"
end

--------------------------------------------------------------------------
-- Global top drawer (MINOR 4): the swipe down from the top edge opens LibriMela's
-- drawer (KOReader's top menu with LibriMela's tab first, or the quick panel) over
-- any window - LibriMela's screens and the guests'. One implementation, here and in
-- standalone/glue.lua; a guest never draws its own.
--------------------------------------------------------------------------

--- Is `ges` the drawer gesture? A swipe going down whose start lies in the top
-- band (Glue.TOP_ZONE of the screen height). Horizontal swipes, taps, holds, pans
-- and swipes that start lower (lists, sliders) are never taken. Pure, tested.
function API.isTopDrawerGesture(ges, screen_h)
    if type(ges) ~= "table" or ges.ges ~= "swipe" or ges.direction ~= "south" then return false end
    local pos = ges.pos
    if type(pos) ~= "table" or type(pos.y) ~= "number" then return false end
    if not screen_h then
        local okS, h = pcall(function() return require("device").screen:getHeight() end)
        screen_h = okS and tonumber(h) or 0
    end
    local Glue = req("librimela/standalone/glue")
    local zone = Glue and Glue.TOP_ZONE or (1 / 8)
    return pos.y <= math.floor(screen_h * zone)
end

--- Open the drawer now (from any window). true if LibriMela showed it.
function API.openTopDrawer()
    if not API.active() then return false end
    local Glue = req("librimela/standalone/glue")
    if not Glue then return false end
    local ok, r = pcall(Glue.openTopMenu, API._plugin)
    if not ok then require("logger").warn("LibriMela UI API: top drawer", r) return false end
    return r ~= nil
end

--- Let a full-screen window delegate the top swipe to LibriMela: the gesture is
-- looked at before the window's own children (which would otherwise take it for
-- their lists), every other event goes on unchanged. Instance only, idempotent.
-- attach() does it for its window; a guest calls it for its other full-screen
-- windows (Download Manager, settings, catalogues...). true if installed.
function API.enableTopDrawer(window)
    if type(window) ~= "table" or type(window.handleEvent) ~= "function" then return false end
    if window._lm_top_drawer then return true end
    window._lm_top_drawer = true
    local orig = window.handleEvent
    window.handleEvent = function(w, ev)
        if type(ev) == "table" and ev.handler == "onGesture" and type(ev.args) == "table"
                and API.isTopDrawerGesture(ev.args[1]) and API.openTopDrawer() then
            return true
        end
        return orig(w, ev)
    end
    return true
end

--- The LibriMela tab the user is in (where a guest opened from LibriMela belongs):
-- "home" | "library" | "explore" | "search" | "more", or nil.
function API.currentTab()
    local Router = req("librimela/standalone/router")
    return Router and Router.state and Router.state.tab or nil
end

local function onTab(window, id)
    local o = window._lm_ui
    if not o then return end
    local handled = false
    if o.on_tab then
        local ok, r = pcall(o.on_tab, id)
        handled = ok and r == true
    end
    local action = API.tabAction(o, id, handled)
    if action == "guest" then return end
    local plugin = API._plugin
    local Nav = require("librimela/standalone/nav")
    if action == "reselect" then
        if o.on_reselect then pcall(o.on_reselect) end
    else
        pcall(o.close)
        local Glue = require("librimela/standalone/glue")
        local under = Glue.current()
        Nav.go(plugin, id, under, under and under._lm_screen)
    end
end

--- 4.10.14 (group 1, §1.2): nothing clips the guest's content, so a guest taller than
-- area().h paints its last rows under the bottom bar and, getting the events first
-- (WidgetContainer:propagateEvent goes in order), took the taps meant for the bar
-- (Tascabile's Esplora: «Home» opened BatCave). `group` asks `bars` first, then its
-- other children in order.
function API._barsFirst(group, bars)
    local is_bar = {}
    for _, b in ipairs(bars) do is_bar[b] = true end
    group.propagateEvent = function(self, event)
        for _, b in ipairs(bars) do
            if b:handleEvent(event) then return true end
        end
        for _, wd in ipairs(self) do
            if not is_bar[wd] and wd:handleEvent(event) then return true end
        end
        return false
    end
end

local function build(window)
    local o = window._lm_ui
    local Blitbuffer = require("ffi/blitbuffer")
    local FrameContainer = require("ui/widget/container/framecontainer")
    local Geom = require("ui/geometry")
    local TopContainer = require("ui/widget/container/topcontainer")
    local VerticalGroup = require("ui/widget/verticalgroup")
    local VerticalSpan = require("ui/widget/verticalspan")
    local Screen = require("device").screen
    local W = require("librimela/standalone/widgets")
    local Nav = require("librimela/standalone/nav")
    local sw, sh = Screen:getWidth(), Screen:getHeight()
    local area = API.area()
    local m = W.px(API.LENGTHS.margin)
    local status = FrameContainer:new{ padding = 0, padding_left = m, padding_right = m, margin = 0, bordersize = 0,
        VerticalGroup:new{ align = "left", VerticalSpan:new{ width = area.y - W.px(30) },
            W.screenStatusBar(sw - 2 * m, API._plugin, { below_free = false }) } } -- the guest's «‹» may be right under it
    -- painted last and opaque: it covers whatever the guest painted below area()
    local nav = FrameContainer:new{ padding = 0, margin = 0, bordersize = 0, background = Blitbuffer.COLOR_WHITE,
        W.navBar(sw, Nav.tabs(), o.tab, function(id) onTab(window, id) end) }
    local group = VerticalGroup:new{ align = "left",
        status,
        TopContainer:new{ dimen = Geom:new{ w = area.w, h = area.h }, o.root },
        nav,
    }
    API._barsFirst(group, { nav, status })
    window[1] = FrameContainer:new{
        padding = 0, margin = 0, bordersize = 0, background = Blitbuffer.COLOR_WHITE,
        width = sw, height = sh,
        group,
    }
end

--- Put LibriMela's bars around `window` (a widget shown full screen).
-- o = { root = the guest's content widget (it fills area().w × area().h),
--       tab = LibriMela tab to light ("home" | "library" | "explore" | "search" | "more"),
--       close = function() closes the guest (it saves its state) end,
--       on_tab = function(id) -> true if the guest handles that tab itself,
--       on_reselect = function() tap on the lit tab }
-- Returns area() or nil (LibriMela not active, bad arguments, error).
function API.attach(window, o)
    if not API.active() then return nil end
    if type(window) ~= "table" or type(o) ~= "table" or type(o.root) ~= "table" or type(o.close) ~= "function" then
        return nil
    end
    window._lm_ui = { root = o.root, tab = o.tab or "explore", close = o.close,
        on_tab = type(o.on_tab) == "function" and o.on_tab or nil,
        on_reselect = type(o.on_reselect) == "function" and o.on_reselect or nil,
        on_refresh = type(o.on_refresh) == "function" and o.on_refresh or nil }
    local ok, err = pcall(build, window)
    if not ok then
        require("logger").warn("LibriMela UI API: attach", err)
        window._lm_ui = nil
        return nil
    end
    API.enableTopDrawer(window)
    API._watch(window)
    return API.area()
end

--- The guest window attached last, while it is open (internal: the way back from the reader).
API._guest = nil

--- Remember `window` and notice when it closes (one wrapper on the instance, never on its class).
function API._watch(window)
    API._guest = window
    if window._lm_close_watched then return end
    window._lm_close_watched = true
    local orig = window.onCloseWidget
    window.onCloseWidget = function(w, ...)
        if API._guest == w then
            API._guest = nil
            pcall(API._guestClosed)
        end
        if type(orig) == "function" then return orig(w, ...) end
    end
end

--- LibriMela changed something the guest draws with (MINOR 1): the night mode from
-- the quick panel, and (MINOR 7, 4.10.28) the level of «Correzione colori» from the
-- menu. The open guest rebuilds itself through `on_refresh`.
function API._hostChanged()
    local g = API._guest
    local o = g and g._lm_ui
    if not (o and o.on_refresh) then return false end
    local ok, err = pcall(o.on_refresh)
    if not ok then require("logger").warn("LibriMela UI API: on_refresh", err) end
    return ok
end

--- MINOR 8 (S-13, 14/12/2026): the book is closing (or just closed) because the user
-- asked for LibriMela's Home (the house in the reader's top menu, «Home» in the book's
-- menu). A guest that reopens its own window after the book should not: the Home comes.
-- True until LibriMela shows its screen for the new FileManager.
function API.homeAfterReader()
    local ok, Router = pcall(require, "librimela/standalone/router")
    return ok and Router.isStandalone() and Router.state.go_home == true or false
end

--- MINOR 10 (4.11.1, S-05, review 4.10.37 + 0.43.2): LibriMela's «Controlla da solo una
-- volta al giorno» (auto_update_check). Inside LibriMela a guest's own update settings are
-- not shown, so its automatic check follows this switch; its «Controlla» always stays.
function API.autoUpdateCheck()
    local ok, Settings = pcall(require, "librimela/settings")
    if not ok or type(Settings) ~= "table" or type(Settings.isOn) ~= "function" then return true end
    local okv, on = pcall(Settings.isOn, "auto_update_check")
    if not okv then return true end
    return on and true or false
end

--- MINOR 12 (4.16.0, L-5): the other settings from a guest's own («Altre impostazioni:
-- LibriMela › · KOReader ›» at the bottom of Tascabile's). `which` = "librimela" (its
-- item of KOReader's top menu, opened) or "koreader" (the menu on its settings tab), in
-- the book open or else in the file browser. true if they opened; never an error.
function API.openSettings(which)
    if which ~= "librimela" and which ~= "koreader" then return false end
    local ok, opened = pcall(function()
        local RUI = package.loaded["apps/reader/readerui"]
        local FM = package.loaded["apps/filemanager/filemanager"]
        local ui = (type(RUI) == "table" and RUI.instance) or (type(FM) == "table" and FM.instance)
        if not ui then return false end
        local Nav = require("librimela/standalone/nav")
        if which == "librimela" then return Nav.openLibriMelaSettings(ui) end
        return Nav.openKOReaderSettings(ui)
    end)
    return ok and opened == true
end

--- Is a guest window on top of everything (it came back first after the reader)?
function API.guestOnTop()
    local g = API._guest
    if not g then return false end
    local UIManager = require("ui/uimanager")
    local ok, top = pcall(UIManager.getTopmostVisibleWidget, UIManager)
    return ok and top == g or false
end

--- A guest closed: show the LibriMela screen kept for it (Router.state.pending_screen,
-- set when the guest came back from the reader before LibriMela's screen, D4.6).
function API._guestClosed()
    local Router = require("librimela/standalone/router")
    if not Router.state.pending_screen then return end
    local UIManager = require("ui/uimanager")
    UIManager:nextTick(function()
        local screen = Router.state.pending_screen
        if not screen then return end
        Router.state.pending_screen = nil
        local Glue = require("librimela/standalone/glue")
        if Glue.current() or not Router.isStandalone() or not API._plugin then return end
        local okR, ReaderUI = pcall(require, "apps/reader/readerui")
        if okR and ReaderUI.instance then
            -- the guest closed to open a book: back to that screen after the book
            Router.markReturn(screen)
            return
        end
        Glue.openScreen(API._plugin, screen)
    end)
end

--- Rebuild the bars (clock, battery, Wi-Fi), for example when the guest redraws.
function API.update(window)
    if not (type(window) == "table" and window._lm_ui) then return false end
    return (pcall(build, window))
end

--- Light another tab (the guest moved to another section).
function API.setTab(window, id)
    if not (type(window) == "table" and window._lm_ui and type(id) == "string") then return false end
    window._lm_ui.tab = id
    return API.update(window)
end

--------------------------------------------------------------------------
-- Shared controls
--------------------------------------------------------------------------

--- LibriMela's context menu (action sheet).
-- o = { title, items = { { text, callback, enabled, icon }, ... }, on_close }
-- icon (MINOR 2): name of a LibriMela icon (lm-<name>.svg) drawn left of the text.
-- checked (MINOR 5): the current choice, drawn with LibriMela's check on the left
-- (as in its own «Ordina per»); an item with its own icon keeps it.
function API.menu(o)
    if type(o) ~= "table" then return nil end
    local ok, sheet = pcall(function() return require("librimela/actions").show(o) end)
    if not ok then require("logger").warn("LibriMela UI API: menu", sheet) return nil end
    return sheet
end

--- LibriMela's quick panel (light, warmth, Wi-Fi, night, refresh, power).
function API.quickPanel()
    local ok, err = pcall(function() require("librimela/standalone/quick").show(API._plugin) end)
    if not ok then require("logger").warn("LibriMela UI API: quick panel", err) end
    return ok
end

--------------------------------------------------------------------------
-- Building blocks (MINOR 2): the pieces of LibriMela's own screens (Altro, Cerca),
-- so a guest can build the same layout inside its area. They return KOReader
-- widgets; the guest places them in its root. nil on bad arguments or errors.
--------------------------------------------------------------------------

local function build_piece(what, fn)
    local ok, w = pcall(fn)
    if not ok then require("logger").warn("LibriMela UI API: " .. what, w) return nil end
    return w
end

local function positive(n) return type(n) == "number" and n > 0 end

--- Large serif title, row 72 px logical, left aligned (D98: over the black rule, as screenHead).
function API.largeTitle(text, width)
    if type(text) ~= "string" or not positive(width) then return nil end
    return build_piece("largeTitle", function() return require("librimela/standalone/widgets").largeTitle(text, width) end)
end

--- MINOR 9 (D98): head of a screen, the serif title over the black rule, as the
-- screens of LibriMela. o = { right = text | widget, back = function, back_name }.
-- Height: lengths().large_title_h (72 logical px). MINOR 11 (4.15.0, G-5): o.grow = true,
-- a `right` taller than the title row makes the head taller by the difference and the
-- black rule runs under it, across the whole width.
function API.screenHead(text, width, o)
    if type(text) ~= "string" or not positive(width) then return nil end
    if o ~= nil and type(o) ~= "table" then return nil end
    return build_piece("screenHead", function() return require("librimela/standalone/widgets").screenHead(text, width, o) end)
end

--- MINOR 9 (D98): section label, orange square + capitals; right = { label, callback, name }
-- drawn as a capital link («TUTTI ›»).
function API.sectionLabel(label, width, right)
    if type(label) ~= "string" or not positive(width) then return nil end
    if right ~= nil and type(right) ~= "table" then return nil end
    return build_piece("sectionLabel", function() return require("librimela/standalone/widgets").sectionLabel(label, width, right) end)
end

--- MINOR 9 (D98): serif tabs with the orange line under the open one.
-- o = { items = { { id, label } }, active = id, on_tap = function(id), width, right }.
function API.tabs(o)
    if type(o) ~= "table" or type(o.items) ~= "table" or type(o.on_tap) ~= "function" or not positive(o.width) then
        return nil
    end
    return build_piece("tabs", function()
        return require("librimela/standalone/widgets").tabs(o.items, o.active, o.on_tap, o.width, o.right)
    end)
end

--- Grey caption above a group of rows.
function API.groupCaption(label, width)
    if type(label) ~= "string" or not positive(width) then return nil end
    return build_piece("groupCaption", function() return require("librimela/standalone/widgets").groupCaption(label, width) end)
end

--- Search field: grey capsule with the magnifier.
-- o = { width, text, placeholder, on_tap, on_clear }; on_tap opens the guest's own input.
function API.searchField(o)
    if type(o) ~= "table" or not positive(o.width) or type(o.on_tap) ~= "function" then return nil end
    return build_piece("searchField", function()
        return require("librimela/standalone/widgets").searchField{ width = o.width, text = o.text,
            placeholder = o.placeholder, on_tap = o.on_tap,
            on_clear = type(o.on_clear) == "function" and o.on_clear or nil,
            name = "guest:search", clear_name = "guest:search:clear" }
    end)
end

--- Group of rows in a rounded card (Impostazioni style).
-- o = { width, rows = { { label, icon, value, chevron, callback }, ... } }; rows without
-- a label are skipped. A row with a callback and no value shows the chevron.
-- MINOR 3: `subtitle` (grey second line); `switch = true|false` with `on_toggle(new_state)`
-- draws the iOS switch instead of value/chevron (the guest redraws with the new state).
function API.group(o)
    if type(o) ~= "table" or not positive(o.width) or type(o.rows) ~= "table" then return nil end
    return build_piece("group", function()
        local UI = require("librimela/ui")
        local rows = {}
        for i, r in ipairs(o.rows) do
            if type(r) == "table" and type(r.label) == "string" and r.label ~= "" then
                local cb = type(r.callback) == "function" and r.callback or nil
                local sw = nil
                if type(r.switch) == "boolean" then
                    -- MINOR 3: switch row; the whole row toggles, on_toggle(new_state)
                    sw = r.switch
                    local on_toggle = type(r.on_toggle) == "function" and r.on_toggle or nil
                    cb = on_toggle and function() on_toggle(not sw) end or cb
                end
                local value = sw == nil and type(r.value) == "string" and r.value or nil
                rows[#rows + 1] = UI.row{ width = o.width, label = r.label,
                    icon = type(r.icon) == "string" and r.icon or nil,
                    subtitle = type(r.subtitle) == "string" and r.subtitle ~= "" and r.subtitle or nil,
                    value = value, switch = sw,
                    chevron = sw == nil and r.chevron ~= false and cb ~= nil and value == nil,
                    name = "guest:row:" .. i, callback = cb }
            end
        end
        if #rows == 0 then return nil end
        return UI.group{ width = o.width, rows = rows }
    end)
end

--- Segmented capsule (the Libreria's Tutti · Libri · Manga · Comics).
-- o = { width, items = { { id, label }, ... }, selected = id, on_select = function(id) }
function API.segmented(o)
    if type(o) ~= "table" or not positive(o.width) or type(o.items) ~= "table"
        or type(o.on_select) ~= "function" then return nil end
    return build_piece("segmented", function()
        local items = {}
        for _, it in ipairs(o.items) do
            if type(it) == "table" and it.id ~= nil and type(it.label) == "string" then
                local id = it.id
                items[#items + 1] = { text = it.label, size = 15, selected = id == o.selected,
                    name = "guest:seg:" .. tostring(id), callback = function() o.on_select(id) end }
            end
        end
        if #items == 0 then return nil end
        return require("librimela/ui").segmented{ width = o.width, height = 46, items = items }
    end)
end

--- Round icon button (the Libreria's search, collections and filter buttons).
-- o = { icon, on_tap, size, count } ; size in logical px, 46 by default.
-- count (MINOR 3): number (>0, shown "99+" above 99) or short string, drawn as a
-- black badge at the top right; nil, 0 or "" draws no badge.
-- MINOR 5: a string of digits counts as a number ("294" -> "99+"); badge_outside = true
-- puts a smaller disc on the corner, outside the icon: the widget is then larger by
-- half the disc (9 logical px) to the right and on top.
function API.roundButton(o)
    if type(o) ~= "table" or type(o.icon) ~= "string" or type(o.on_tap) ~= "function" then return nil end
    return build_piece("roundButton", function()
        local UI = require("librimela/ui")
        return UI.round{ icon = o.icon, size = positive(o.size) and o.size or 46,
            icon_size = 22, name = "guest:round:" .. o.icon, callback = o.on_tap,
            badge = o.count ~= nil and UI.badgeText and UI.badgeText(o.count) or nil,
            badge_outside = o.badge_outside == true }
    end)
end

--------------------------------------------------------------------------
-- MINOR 3 (API 1.3): switches, progress, empty/error states, back button and
-- wrappers for confirmations, alerts and text input with LibriMela's look.
--------------------------------------------------------------------------

--- iOS switch alone (to place in the guest's own rows).
-- o = { on, on_change = function(new_state), name }. Tapping calls on_change(not on);
-- the guest redraws with the new state.
function API.switch(o)
    if type(o) ~= "table" or type(o.on_change) ~= "function" then return nil end
    return build_piece("switch", function()
        local UI = require("librimela/ui")
        local on = o.on == true
        return UI.Tap:new{ name = type(o.name) == "string" and o.name or "guest:switch",
            callback = function() o.on_change(not on) end, UI.switch(on) }
    end)
end

--- Progress bar of the Libreria and Home (black on light grey, rounded).
-- o = { width, value = 0..1, show_percent, height = 6 }; value is clamped.
function API.progressBar(o)
    if type(o) ~= "table" or not positive(o.width) or type(o.value) ~= "number" then return nil end
    return build_piece("progressBar", function()
        return require("librimela/ui").progress{ width = o.width, value = o.value,
            show_percent = o.show_percent == true, height = positive(o.height) and o.height or 6 }
    end)
end

local function state(what, o, defaults)
    if type(o) ~= "table" or not positive(o.width) then return nil end
    return build_piece(what, function()
        local action = type(o.on_action) == "function" and o.on_action or nil
        return require("librimela/ui").emptyState{ width = o.width,
            height = positive(o.height) and o.height or nil,
            icon = type(o.icon) == "string" and o.icon or defaults.icon,
            title = type(o.title) == "string" and o.title or defaults.title,
            text = type(o.text) == "string" and o.text or nil,
            action_label = action and (type(o.action_label) == "string" and o.action_label or defaults.action) or nil,
            on_action = action, name = "guest:" .. what .. ":action" }
    end)
end

--- Empty state: icon, bold title, grey text, optional button, centred.
-- o = { width, height, icon, title, text, action_label, on_action }
function API.emptyState(o)
    return state("empty", o, { icon = nil, title = nil, action = "OK" })
end

--- Error state: like emptyState, with warning icon, "Si è verificato un errore"
-- and "Riprova" as defaults.
function API.errorState(o)
    return state("error", o, { icon = "warning", title = "Si è verificato un errore", action = "Riprova" })
end

--- Back button: chevron (lm-chevron-left) with an optional label, 48 px target.
-- o = { on_tap, label }
function API.backButton(o)
    if type(o) ~= "table" or type(o.on_tap) ~= "function" then return nil end
    return build_piece("backButton", function()
        return require("librimela/ui").backButton{ callback = o.on_tap,
            label = type(o.label) == "string" and o.label ~= "" and o.label or nil, name = "guest:back" }
    end)
end

local function show(what, fn)
    local ok, w = pcall(fn)
    if not ok then require("logger").warn("LibriMela UI API: " .. what, w) return nil end
    return w
end

--- Confirmation with LibriMela's alert look (bold title, centred text, Annulla / OK).
-- o = { title, text, ok_label, cancel_label, on_ok, on_cancel }. Returns the dialog.
-- Uses KOReader's ConfirmBox, restyled by LibriMela: works without LibriMela too.
function API.confirm(o)
    if type(o) ~= "table" or (type(o.title) ~= "string" and type(o.text) ~= "string") then return nil end
    return show("confirm", function()
        local ConfirmBox = require("ui/widget/confirmbox")
        local UIManager = require("ui/uimanager")
        local title, text = o.title, o.text
        local body = (type(title) == "string" and type(text) == "string") and (title .. "\n\n" .. text)
            or (type(title) == "string" and title or text)
        local box = ConfirmBox:new{ text = body,
            ok_text = type(o.ok_label) == "string" and o.ok_label or "OK",
            cancel_text = type(o.cancel_label) == "string" and o.cancel_label or "Annulla",
            ok_callback = type(o.on_ok) == "function" and o.on_ok or function() end,
            cancel_callback = type(o.on_cancel) == "function" and o.on_cancel or function() end }
        UIManager:show(box)
        return box
    end)
end

--- Alert (InfoMessage with LibriMela's look). o = { text, timeout } (seconds; nil = until tapped).
function API.alert(o)
    if type(o) == "string" then o = { text = o } end
    if type(o) ~= "table" or type(o.text) ~= "string" then return nil end
    return show("alert", function()
        local InfoMessage = require("ui/widget/infomessage")
        local msg = InfoMessage:new{ text = o.text, timeout = type(o.timeout) == "number" and o.timeout or nil }
        require("ui/uimanager"):show(msg)
        return msg
    end)
end

--- Short message that closes itself (2 s unless `timeout` says otherwise).
function API.toast(o)
    if type(o) == "string" then o = { text = o } end
    if type(o) ~= "table" or type(o.text) ~= "string" then return nil end
    return API.alert{ text = o.text, timeout = type(o.timeout) == "number" and o.timeout or 2 }
end

--- Text input (KOReader's InputDialog with Annulla / OK and the keyboard open).
-- o = { title, text, hint, ok_label, cancel_label, input_type, on_done = function(text), on_cancel }
function API.input(o)
    if type(o) ~= "table" or type(o.on_done) ~= "function" then return nil end
    return show("input", function()
        local InputDialog = require("ui/widget/inputdialog")
        local UIManager = require("ui/uimanager")
        local dialog
        dialog = InputDialog:new{
            title = type(o.title) == "string" and o.title or "",
            input = type(o.text) == "string" and o.text or "",
            input_hint = type(o.hint) == "string" and o.hint or nil,
            input_type = type(o.input_type) == "string" and o.input_type or nil,
            buttons = { {
                { text = type(o.cancel_label) == "string" and o.cancel_label or "Annulla", id = "close",
                  callback = function()
                      UIManager:close(dialog)
                      if type(o.on_cancel) == "function" then o.on_cancel() end
                  end },
                { text = type(o.ok_label) == "string" and o.ok_label or "OK", is_enter_default = true,
                  callback = function()
                      local t = dialog:getInputText()
                      UIManager:close(dialog)
                      o.on_done(t)
                  end },
            } },
        }
        UIManager:show(dialog)
        dialog:onShowKeyboard()
        return dialog
    end)
end

return API
