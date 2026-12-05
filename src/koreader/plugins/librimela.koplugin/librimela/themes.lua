--[[
LibriMela - reading themes (v2.0.0, refresh-safe on Colorsoft).

Device findings (Kindle Colorsoft, KOReader v2026.07.1 and nightly, tests
A-J, docs/10-revisione-qa.md): a white page refreshes normally (full flash
every N pages), while ANY tinted page background - even the palest sepia -
made the panel flash on EVERY page turn, whatever waveform KOReader asked for
(GLR16, GLRC16). So from v2.0.0:

  * the book page is always NEUTRAL (r = g = b): white, neutral greys, black;
  * "Seppia" = white page + WARM FRONT LIGHT (the way Kindle does it): the
    5 intensity levels are front-light warmth values, and leaving the theme
    puts the user's previous warmth back;
  * no coloured links in the page (links take the text colour).

How colours reach the page (KOReader source):
  * page background: CreDocument:setBackgroundColor(0xRRGGBB) -> crengine
    LVDocView::setBackgroundColor (base/cre.cpp). Covers the margins too.
  * text colour: CSS appended to the style-tweak CSS (readertypeset.lua).
Only reflowable documents (crengine) are themed; PDF/DjVu/CBZ never are.

Night themes use KOReader's hardware night mode (menus dark too); the colours
sent to the document are pre-inverted so the page shows the theme colours.
--]]
local Device = require("device")
local Event = require("ui/event")
local UIManager = require("ui/uimanager")
local Settings = require("librimela/settings")
local logger = require("logger")
local Screen = Device.screen

local Themes = {}

-- All page colours are neutral greys. `swatch` = colour of the tile in the
-- "Aa" panel only (UI, never the page). `warm` = uses the warm front light.
Themes.LIST = {
    { id = "original", name = "Originale",          bg = "#FFFFFF", fg = "#1C1C1C" },
    { id = "sepia",    name = "Seppia (luce calda)", bg = "#FFFFFF", fg = "#1C1C1C", warm = true, swatch = "#F6E2BE" },
    { id = "quiet",    name = "Quiete",             bg = "#EBEBEB", fg = "#2E2E2E" },
    { id = "gray",     name = "Grigio",             bg = "#D6D6D6", fg = "#222222" },
    { id = "focus",    name = "Focus",              bg = "#FFFFFF", fg = "#000000" },
    { id = "bold",     name = "Grassetto",          bg = "#FFFFFF", fg = "#000000", weight = 0.5 },
    { id = "night",    name = "Notte",              bg = "#1C1C1C", fg = "#E6E6E6", night = true },
    { id = "black",    name = "Nero",               bg = "#000000", fg = "#FFFFFF", night = true },
}

-- "Seppia (luce calda)": front-light warmth (KOReader scale 0-100) per level.
Themes.WARMTH_LEVELS = { 35, 50, 65, 80, 95 }
Themes.SEPIA_LEVELS = Themes.WARMTH_LEVELS -- kept name for menus/tests

-- Shown in the "Aa" panel, in this order (2 rows of 4).
Themes.PANEL_ORDER = { "original", "sepia", "quiet", "gray", "focus", "bold", "night", "black" }

local by_id = {}
for _, t in ipairs(Themes.LIST) do by_id[t.id] = t end

--- nil for unknown ids (e.g. a v1.x theme): Themes.current() then falls
-- back to the slot default (Seppia by day, Notte by night).
function Themes.byId(id)
    return by_id[id]
end

local function invertHex(hex)
    local r, g, b = hex:match("^#(%x%x)(%x%x)(%x%x)$")
    if not r then return hex end
    return string.format("#%02X%02X%02X", 255 - tonumber(r, 16), 255 - tonumber(g, 16), 255 - tonumber(b, 16))
end
Themes.invertHex = invertHex

--- true if r = g = b (no colour for the Kaleido colour filter to process).
function Themes.isNeutral(hex)
    local r, g, b = hex:match("^#(%x%x)(%x%x)(%x%x)$")
    return r ~= nil and r == g and g == b
end

local function hexToInt(hex)
    return tonumber((hex:gsub("#", "")), 16)
end

--- The theme the user sees right now (day or night slot, following night mode).
function Themes.current()
    local night = Screen.night_mode and true or false
    local t = Themes.byId(Settings.read(night and "night_theme" or "day_theme"))
    if not t then
        t = by_id[night and "night" or "sepia"]
    end
    return t, night
end

--- Final on-screen page colours of a theme.
function Themes.visibleColors(t)
    return t.bg, t.fg
end

--- Colours to hand to the document (pre-inverted when night mode is on).
-- Third value: link colour = text colour (no coloured pixels in the page).
function Themes.documentColors(t)
    local bg, fg = Themes.visibleColors(t)
    if Screen.night_mode then
        bg, fg = invertHex(bg), invertHex(fg)
    end
    return bg, fg, fg
end

local TEXT_SELECTORS = "p, div, span, li, dd, dt, blockquote, h1, h2, h3, h4, h5, h6, "
    .. "td, th, em, i, b, strong, small, cite, q, sub, sup, section, article, aside, figcaption"

--- CSS fragment carrying the theme colours.
function Themes.css()
    local t = Themes.current()
    local bg, fg = Themes.documentColors(t)
    local css = {
        "body { background-color: " .. bg .. " !important; color: " .. fg .. " !important; }",
        -- links (often the chapter titles) in the text colour, not underlined
        "a, a * { color: " .. fg .. " !important; text-decoration: none !important; }",
    }
    if Settings.read("text_color_scope") == "all" then
        table.insert(css, TEXT_SELECTORS .. " { color: " .. fg .. " !important; }")
    end
    return table.concat(css, "\n")
end

local function isCre(ui)
    return ui and ui.document and ui.document.provider == "crengine"
end
Themes.isCre = isCre

--- Push the page background to crengine (cheap, no re-layout by itself).
function Themes.applyBackground(ui)
    if not isCre(ui) or not ui.document.setBackgroundColor then return end
    ui._abx_night = Screen.night_mode and true or false -- what we painted for
    local bg = Themes.documentColors(Themes.current())
    ui.document:setBackgroundColor(hexToInt(bg))
end

--- Re-apply colours to the open book (re-render: ~1-3 s on long books).
function Themes.refresh(ui)
    if not isCre(ui) or not Settings.feature("themes") then return end
    Themes.applyBackground(ui)
    if ui.document.resetCallCache then
        ui.document:resetCallCache()
    end
    if ui.styletweak then
        ui.styletweak:updateCssText(true) -- -> ApplyStyleSheet -> re-render
    end
    require("librimela/footer").applyColors(ui) -- footer strip = page colour
    UIManager:setDirty(nil, "full") -- one clean flash: no ghosting after a theme change
end

--- Make KOReader's night mode match the theme (only if it differs).
local function ensureNightMode(ui, want_night)
    local is_night = G_reader_settings:isTrue("night_mode")
    if want_night ~= is_night then
        -- DeviceListener:onSetNightMode (device/devicelistener.lua)
        ui:handleEvent(Event:new("SetNightMode", want_night))
    end
end
Themes.ensureNightMode = ensureNightMode

--------------------------------------------------------------------------
-- Warm front light for "Seppia (luce calda)"
-- powerd:frontlightWarmth() / powerd:setWarmth(v), KOReader scale 0-100
-- (device/generic/powerd.lua). The user's own warmth is saved first and put
-- back when another theme is chosen, so colour and warmth stay independent
-- for every other theme.
--------------------------------------------------------------------------
local function powerd()
    if not (Device.hasNaturalLight and Device:hasNaturalLight()) then return nil end
    return Device:getPowerDevice()
end

function Themes.canWarm()
    return powerd() ~= nil and Settings.isOn("sepia_warm_light")
end

function Themes.warmthForLevel(lvl)
    lvl = math.max(1, math.min(5, tonumber(lvl) or 3))
    return Themes.WARMTH_LEVELS[lvl]
end

local function applyWarmth(t)
    local pd = powerd()
    if not pd or not Settings.isOn("sepia_warm_light") then return end
    if t.warm then
        if Settings.read("warmth_before_sepia") == nil then
            Settings.save("warmth_before_sepia", pd:frontlightWarmth() or 0)
        end
        pd:setWarmth(Themes.warmthForLevel(Settings.read("sepia_level")))
    else
        local before = Settings.read("warmth_before_sepia")
        if before ~= nil then
            pd:setWarmth(before)
            Settings.save("warmth_before_sepia", nil)
        end
    end
    Settings.flush()
end
Themes.applyWarmth = applyWarmth

--- Remember which font weight the "Grassetto" theme added, to undo it later.
local function applyWeight(ui, t)
    if not isCre(ui) or not ui.font then return end
    local added = ui.doc_settings and ui.doc_settings:readSetting("abx_weight_added")
    if t.weight then
        if not added then
            local cur = (ui.font.configurable and ui.font.configurable.font_base_weight) or 0
            ui:handleEvent(Event:new("SetFontBaseWeight", cur + t.weight))
            ui.doc_settings:saveSetting("abx_weight_added", t.weight)
        end
    elseif added then
        local cur = (ui.font.configurable and ui.font.configurable.font_base_weight) or 0
        ui:handleEvent(Event:new("SetFontBaseWeight", cur - added))
        ui.doc_settings:delSetting("abx_weight_added")
    end
end

--- At book open: make this book's weight match the current theme.
function Themes.syncWeight(ui)
    if Settings.feature("themes") then applyWeight(ui, Themes.current()) end
end

--- User picked a theme (panel, menu or gesture).
function Themes.select(plugin, id)
    local ui = plugin.ui
    local t = Themes.byId(id)
    if not t then
        logger.warn("AppleBooks: unknown theme", id)
        return
    end
    id = t.id
    Settings.save(t.night and "night_theme" or "day_theme", id)
    Settings.flush()
    -- (v2.2) comics no longer pause night mode: they keep their real colours
    -- through KOReader's "Invert Document" (librimela/comics.lua), so night themes
    -- apply everywhere, comics included.
    plugin._abx_switching = true
    ensureNightMode(ui, t.night and true or false)
    plugin._abx_switching = nil
    applyWeight(ui, t)
    -- night themes leave the front light to the user / Auto warmth
    if not t.night then applyWarmth(t) end
    Themes.refresh(ui)
end

--- Feature switched off: white page and no theme CSS, right now.
function Themes.disableNow(ui)
    applyWarmth({}) -- give the user's warmth back
    if not isCre(ui) then return end
    if ui.document.setBackgroundColor then ui.document:setBackgroundColor(0xFFFFFF) end
    if ui.styletweak then ui.styletweak:updateCssText(true) end
    require("librimela/footer").applyColors(ui)
    UIManager:setDirty(nil, "full")
end

--- "Seppia −/+": warmth level of the warm light (page colour never changes).
function Themes.setSepiaLevel(plugin, lvl)
    Settings.save("sepia_level", math.max(1, math.min(5, lvl)))
    Settings.flush()
    local t = Themes.current()
    if t.warm then applyWarmth(t) end
end

return Themes
