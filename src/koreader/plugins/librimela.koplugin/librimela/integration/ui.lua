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
calling it); a change that breaks a guest raises API_VERSION. Every entry point
is protected: a failure returns nil/false and the guest keeps its own look.
]]

local API = {
    API_VERSION = 1,
    MINOR = 2,        -- additions within version 1 (1: on_refresh; 2: largeTitle, groupCaption, searchField, group, segmented, roundButton, menu icons)
}

API._plugin = nil     -- LibriMela instance of the FileManager (set by main.lua)

function API._setPlugin(plugin) API._plugin = plugin end

local function req(name)
    local ok, m = pcall(require, name)
    return ok and m or nil
end

--- Is LibriMela's interface the one on screen? (standalone mode, plugin
-- enabled, a FileManager, SimpleUI not in charge). Guests check this first.
function API.active()
    local Settings = req("librimela/settings")
    if not (Settings and Settings.read("enabled")) then return false end
    local Router = req("librimela/standalone/router")
    if not (Router and Router.isStandalone()) then return false end
    local p = API._plugin
    if not (p and type(p.ui) == "table") then return false end
    local Glue = req("librimela/standalone/glue")
    if Glue and Glue.simpleUIActive(p.ui) then return false end
    return true
end

--------------------------------------------------------------------------
-- Design tokens: plain data (hex colours, font names, scaled sizes)
--------------------------------------------------------------------------
API.COLORS = {
    bg = "#FFFFFF", text = "#000000", text2 = "#555555", text3 = "#6B6B6B",
    card = "#F2F2F2", card_border = "#CFCFCF", rule = "#D6D6D6", fill = "#EFEFEF",
    border = "#BDBDBD", accent = "#000000", on_accent = "#FFFFFF", track = "#D6D6D6",
    disabled = "#9A9A9A",
}
-- font sizes in points (as Font:getFace takes them)
API.FONT_SIZES = { title = 26, heading = 20, body = 17, caption = 13, tab = 12 }
-- lengths in logical px (scaled below)
API.LENGTHS = { margin = 28, status_h = 36, nav_h = 74, radius_card = 22, radius_button = 28,
    radius_cover = 4, gap = 10, row_h = 52 }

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
    for k, v in pairs(API.FONT_SIZES) do sizes[k] = v end
    return {
        version = API.API_VERSION,
        -- night mode = KOReader's screen inversion (D36): draw with these colours
        night = Screen.night_mode and true or false,
        colors = colors,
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
-- "guest" (o.on_tab handled it), "reselect", "more", "leave" (close the guest
-- and show LibriMela's screen).
function API.tabAction(o, id, handled)
    if handled then return "guest" end
    if id == "more" then return "more" end
    if id == o.tab and id ~= "search" then return "reselect" end
    return "leave"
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
    if action == "more" then
        -- over the guest; items that show a LibriMela screen close the guest first
        local under = require("librimela/standalone/glue").current()
        Nav.showMore(plugin, under, function() o.close() end)
    elseif action == "reselect" then
        if o.on_reselect then pcall(o.on_reselect) end
    else
        pcall(o.close)
        local Glue = require("librimela/standalone/glue")
        local under = Glue.current()
        Nav.go(plugin, id, under, under and under._lm_screen)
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
            W.screenStatusBar(sw - 2 * m, API._plugin) } }
    local nav = W.navBar(sw, Nav.tabs(), o.tab, function(id) onTab(window, id) end)
    window[1] = FrameContainer:new{
        padding = 0, margin = 0, bordersize = 0, background = Blitbuffer.COLOR_WHITE,
        width = sw, height = sh,
        VerticalGroup:new{ align = "left",
            status,
            TopContainer:new{ dimen = Geom:new{ w = area.w, h = area.h }, o.root },
            nav,
        },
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

--- LibriMela changed something the guest draws with (night mode from its quick
-- panel, MINOR 1): the open guest rebuilds itself through `on_refresh`.
function API._hostChanged()
    local g = API._guest
    local o = g and g._lm_ui
    if not (o and o.on_refresh) then return false end
    local ok, err = pcall(o.on_refresh)
    if not ok then require("logger").warn("LibriMela UI API: on_refresh", err) end
    return ok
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

--- Large serif title (40 pt bold, row 72 px logical), left aligned.
function API.largeTitle(text, width)
    if type(text) ~= "string" or not positive(width) then return nil end
    return build_piece("largeTitle", function() return require("librimela/standalone/widgets").largeTitle(text, width) end)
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
function API.group(o)
    if type(o) ~= "table" or not positive(o.width) or type(o.rows) ~= "table" then return nil end
    return build_piece("group", function()
        local UI = require("librimela/ui")
        local rows = {}
        for i, r in ipairs(o.rows) do
            if type(r) == "table" and type(r.label) == "string" and r.label ~= "" then
                local cb = type(r.callback) == "function" and r.callback or nil
                rows[#rows + 1] = UI.row{ width = o.width, label = r.label,
                    icon = type(r.icon) == "string" and r.icon or nil,
                    value = type(r.value) == "string" and r.value or nil,
                    chevron = r.chevron ~= false and cb ~= nil and r.value == nil,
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
-- o = { icon, on_tap, size } ; size in logical px, 46 by default.
function API.roundButton(o)
    if type(o) ~= "table" or type(o.icon) ~= "string" or type(o.on_tap) ~= "function" then return nil end
    return build_piece("roundButton", function()
        return require("librimela/ui").round{ icon = o.icon, size = positive(o.size) and o.size or 46,
            icon_size = 22, name = "guest:round:" .. o.icon, callback = o.on_tap }
    end)
end

return API
