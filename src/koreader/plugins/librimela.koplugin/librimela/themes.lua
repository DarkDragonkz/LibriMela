--[[
LibriMela - reading themes (v3.2: the six themes of Apple Books, iOS 26).

Originale · Scuro · Stampato · Nitido · Rilassante · Focalizzato, each with a
DAY and a NIGHT look (the moon button = KOReader's hardware night mode, menus
dark too), as in the "Temi e impostazioni" sheet of iOS 26 (user screenshots,
05/12/2026; theme names confirmed by the iPhone User Guide for iOS 26).

Kindle Colorsoft rule, measured on the user's device (v2.0.0, tests A-J): any
TINTED page background flashes on EVERY page turn. So the PAGE is always a
neutral grey (r = g = b); a theme's character comes from its font, weight,
contrast and the WARM FRONT LIGHT (Rilassante). Only the tiles of the panel
(UI, never the page) show Apple's tones.

Per-theme customisation ("Personalizza tema", librimela/personalize.lua),
stored in Settings "theme_custom"[id]:
  font = face name | "publisher" | nil (theme default), bold = bool,
  custom = bool (layout options on), line (100-200, % = KOReader line_spacing),
  chars (-5..20 %, CSS letter-spacing), words (-50..100 %, KOReader word
  spacing scale), margins (-50..100 % of 40 px), columns (nil | 1 | 2),
  justify = bool.

How things reach the book (KOReader source, master dec. 2026):
  * background: CreDocument:setBackgroundColor(0xRRGGBB) (covers the margins);
  * text colour, letter spacing, justification: CSS appended to the style
    tweaks (main.lua installCssHook);
  * font: events SetFont + ToggleEmbeddedFonts (ReaderFont); weight:
    SetFontBaseWeight; line spacing: SetLineSpace; word spacing:
    SetWordSpacing {scale %, reduction %}; columns: SetVisiblePages;
    margins: librimela/typography setMargins.
--]]
local Device = require("device")
local Event = require("ui/event")
local UIManager = require("ui/uimanager")
local Notification = require("ui/widget/notification")
local Settings = require("librimela/settings")
local logger = require("logger")
local util = require("util")
local Screen = Device.screen

local Themes = {}

-- page = neutral greys only; tile = the panel tile (UI); font = nil -> the
-- book's own font is left alone; "publisher" -> embedded fonts on.
Themes.LIST = {
    { id = "originale", name = "Originale",
      day = { bg = "#FFFFFF", fg = "#1C1C1C" }, night = { bg = "#1C1C1C", fg = "#E6E6E6" },
      tile = { bg = "#FFFFFF", fg = "#1C1C1C", sans = true } },
    { id = "scuro", name = "Scuro",
      day = { bg = "#3A3A3A", fg = "#D8D8D8" }, night = { bg = "#000000", fg = "#C8C8C8" },
      tile = { bg = "#4A4A4A", fg = "#C8C8C8" } },
    { id = "stampato", name = "Stampato", font = "Source Serif 4",
      day = { bg = "#EBEBEB", fg = "#1C1C1C" }, night = { bg = "#232323", fg = "#E0E0E0" },
      tile = { bg = "#EBEBEB", fg = "#1C1C1C" } },
    { id = "nitido", name = "Nitido", bold = true,
      day = { bg = "#FFFFFF", fg = "#000000" }, night = { bg = "#000000", fg = "#FFFFFF" },
      tile = { bg = "#FFFFFF", fg = "#000000", sans = true, bold = true } },
    { id = "rilassante", name = "Rilassante", font = "Literata", warm = true,
      day = { bg = "#FFFFFF", fg = "#1C1C1C" }, night = { bg = "#1C1C1C", fg = "#E6E6E6" },
      tile = { bg = "#EFE6D6", fg = "#2B2B2B" } },
    { id = "focalizzato", name = "Focalizzato",
      day = { bg = "#FFFFFF", fg = "#111111" }, night = { bg = "#111111", fg = "#F0F0F0" },
      tile = { bg = "#FAFAFA", fg = "#111111", sans = true } },
}
Themes.PANEL_ORDER = { "originale", "scuro", "stampato", "nitido", "rilassante", "focalizzato" }
Themes.DEFAULT = "rilassante"

-- v2.x ids (settings, gestures) -> v3 themes; night/black = the night look.
Themes.LEGACY = {
    original = "originale", sepia = "rilassante", quiet = "stampato", gray = "stampato",
    focus = "focalizzato", bold = "nitido",
    sepia_eink = "rilassante", paper = "rilassante", calm = "rilassante",
}
Themes.LEGACY_NIGHT = { night = true, black = true, calm_night = true }

-- Rilassante: front-light warmth (KOReader scale 0-100) per level.
Themes.WARMTH_LEVELS = { 35, 50, 65, 80, 95 }

local by_id = {}
for _, t in ipairs(Themes.LIST) do by_id[t.id] = t end

function Themes.byId(id)
    return by_id[id] or by_id[Themes.LEGACY[id] or ""]
end

local function invertHex(hex)
    local r, g, b = hex:match("^#(%x%x)(%x%x)(%x%x)$")
    if not r then return hex end
    return string.format("#%02X%02X%02X", 255 - tonumber(r, 16), 255 - tonumber(g, 16), 255 - tonumber(b, 16))
end
Themes.invertHex = invertHex

function Themes.isNeutral(hex)
    local r, g, b = hex:match("^#(%x%x)(%x%x)(%x%x)$")
    return r ~= nil and r == g and g == b
end

local function hexToInt(hex)
    return tonumber((hex:gsub("#", "")), 16)
end

--------------------------------------------------------------------------
-- Current theme and its customisation
--------------------------------------------------------------------------

--- Id of the selected theme. A `day_theme` written by 2.x (still in some librimela.lua
--- files) is read through Themes.LEGACY, which also serves gestures saved with 2.x ids.
function Themes.currentId()
    local id = Settings.read("theme")
    if id and by_id[id] then return id end
    local old = Settings.read("day_theme")
    local t = Themes.byId(old)
    return t and t.id or Themes.DEFAULT
end

function Themes.custom(id)
    local all = Settings.read("theme_custom")
    local c = type(all) == "table" and all[id or Themes.currentId()]
    return type(c) == "table" and c or {}
end

function Themes.setCustom(id, c)
    local all = Settings.read("theme_custom")
    if type(all) ~= "table" then all = {} end
    all[id] = (c and next(c)) and util.tableDeepCopy(c) or nil
    Settings.save("theme_custom", all)
    Settings.flush()
end

function Themes.isCustomized(id)
    return next(Themes.custom(id)) ~= nil
end

--- Theme + customisation, for the current appearance (day/night).
function Themes.resolve(t, night)
    local c = Themes.custom(t.id)
    local look = night and t.night or t.day
    local r = {
        id = t.id, name = t.name, night = night and true or false,
        bg = look.bg, fg = look.fg,
        warm = t.warm and true or false,
        font = c.font or t.font,
        tile = t.tile,
    }
    -- 4.10.15 (LM-core A1): not `a and b or c`, which with c.bold == false gave the
    -- theme's own bold back (Nitido stayed bold with «Testo grassetto» switched off)
    if c.bold ~= nil then
        r.bold = c.bold and true or false
    else
        r.bold = t.bold and true or false
    end
    if c.custom then
        r.layout = {
            line = c.line, chars = c.chars, words = c.words, margins = c.margins,
            columns = c.columns, justify = c.justify,
        }
    end
    return r
end

--- The theme the user sees right now (follows night mode).
function Themes.current()
    local night = Screen.night_mode and true or false
    return Themes.resolve(by_id[Themes.currentId()], night), night
end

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

--- CSS fragment: colours, and the CSS parts of "Personalizza".
function Themes.css()
    local t = Themes.current()
    local bg, fg = Themes.documentColors(t)
    local css = {
        "body { background-color: " .. bg .. " !important; color: " .. fg .. " !important; }",
        "a, a * { color: " .. fg .. " !important; text-decoration: none !important; }",
    }
    if Settings.read("text_color_scope") == "all" then
        table.insert(css, TEXT_SELECTORS .. " { color: " .. fg .. " !important; }")
    end
    local l = t.layout
    if l then
        if tonumber(l.chars) and l.chars ~= 0 then
            table.insert(css, string.format("body { letter-spacing: %.3fem !important; }", l.chars / 100))
        end
        if l.justify == false then
            table.insert(css, "p, li, blockquote { text-align: left !important; }")
        end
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

--- Re-apply colours/CSS to the open book (re-render: ~1-3 s on long books).
function Themes.refresh(ui)
    if not isCre(ui) or not Settings.feature("themes") then return end
    Themes.applyBackground(ui)
    if ui.document.resetCallCache then ui.document:resetCallCache() end
    if ui.styletweak then ui.styletweak:updateCssText(true) end
    require("librimela/footer").applyColors(ui)
    UIManager:setDirty(nil, "full") -- one clean flash: no ghosting after a theme change
end

--- Make KOReader's night mode match (only if it differs).
local function ensureNightMode(ui, want_night)
    local is_night = G_reader_settings:isTrue("night_mode")
    if want_night ~= is_night then
        ui:handleEvent(Event:new("SetNightMode", want_night))
    end
end
Themes.ensureNightMode = ensureNightMode

--------------------------------------------------------------------------
-- Warm front light (Rilassante). powerd:frontlightWarmth()/setWarmth(v),
-- KOReader 0-100. The user's own warmth is saved first and given back when
-- another theme is chosen.
--------------------------------------------------------------------------
local function powerd()
    if not (Device.hasNaturalLight and Device:hasNaturalLight()) then return nil end
    return Device:getPowerDevice()
end

function Themes.warmthForLevel(lvl)
    lvl = math.max(1, math.min(5, tonumber(lvl) or 3))
    return Themes.WARMTH_LEVELS[lvl]
end

local function applyWarmth(t)
    local pd = powerd()
    if not pd then return end
    -- 4.10.15 (LM-core M2): the switch decides only whether Rilassante warms the light;
    -- giving the user's own warmth back never depends on it
    if t.warm and Settings.isOn("sepia_warm_light") then
        if Settings.read("warmth_before_sepia") == nil then
            Settings.save("warmth_before_sepia", pd:frontlightWarmth() or 0)
        end
        -- the warmth slider of the panel stores its exact value; else the level
        pd:setWarmth(tonumber(Settings.read("warm_value")) or Themes.warmthForLevel(Settings.read("sepia_level")))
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

--- «Rilassante regola la luce calda» switched on/off: the current theme's light at once
-- (off while in Rilassante = the user's warmth comes back now, not at the next theme).
function Themes.setWarmLight(on)
    Settings.save("sepia_warm_light", on and true or false)
    Settings.flush()
    applyWarmth(Themes.current())
end

--------------------------------------------------------------------------
-- Typography that belongs to a theme
--------------------------------------------------------------------------

local function configurable(ui)
    return ui.document and ui.document.configurable or {}
end

--- Font weight (Nitido / "Testo grassetto"); what we added is remembered per book, with the
-- weight it gave: a weight the user changed by hand since then stays.
local function applyWeight(ui, bold, b)
    if not isCre(ui) or not ui.font then return end
    local ds = ui.doc_settings
    local added = ds and ds:readSetting("abx_weight_added")
    local cur = (ui.font.configurable and ui.font.configurable.font_base_weight) or 0
    if bold then
        if not added then
            b.send("SetFontBaseWeight", cur + 0.5)
            ds:saveSetting("abx_weight_added", 0.5)
            ds:saveSetting("abx_weight_applied", cur + 0.5)
        end
    elseif added then
        -- books made bold by an older version have no abx_weight_applied: taken off as before
        local applied = tonumber(ds:readSetting("abx_weight_applied"))
        if not applied or math.abs(cur - applied) < 0.01 then
            b.send("SetFontBaseWeight", cur - added)
        end
        ds:delSetting("abx_weight_added")
        ds:delSetting("abx_weight_applied")
    end
end

-- 4.10.15 (LM-core M3): Personalizza's layout options are KOReader's own per-book
-- options. Before LibriMela changes one, the book's value is kept in
-- abx_layout_before; the value LibriMela set goes in abx_layout_applied. When the
-- theme does not set a key any more («Ripristina tema», Personalizza switched off, columns
-- on «Automatico», another theme, the themes switched off, the book reopened after that)
-- it goes back only if it still holds LibriMela's value: a
-- value the user changed by hand afterwards wins (review of 4.10.15, M2), and it is
-- also the one kept if the theme is applied again.
-- (keys: line_spacing, h_page_margins, word_spacing, visible_pages)

local function copyValue(v)
    if type(v) == "table" then return { v[1], v[2] } end
    return v
end

local function sameValue(a, b)
    if type(a) == "table" and type(b) == "table" then return a[1] == b[1] and a[2] == b[2] end
    return a == b
end

--- Before LibriMela sets `keys`: keep the book's (or the user's latest) value of each.
local function rememberLayout(ui, keys)
    local ds = ui.doc_settings
    if not ds then return end
    local cfg = configurable(ui)
    local before = ds:readSetting("abx_layout_before")
    local applied = ds:readSetting("abx_layout_applied")
    if type(before) ~= "table" then before, applied = {}, {} end
    if type(applied) ~= "table" then applied = {} end
    for _, k in ipairs(keys) do
        local cur = cfg[k]
        if applied[k] == nil or not sameValue(cur, applied[k]) then
            before[k] = copyValue(cur)      -- never set by LibriMela, or changed by hand since
        end
    end
    ds:saveSetting("abx_layout_before", before)
end

--- After LibriMela set `keys`: what it set, to tell later if the user changed it.
local function markApplied(ui, keys)
    local ds = ui.doc_settings
    if not ds then return end
    local cfg = configurable(ui)
    local applied = ds:readSetting("abx_layout_applied")
    if type(applied) ~= "table" then applied = {} end
    for _, k in ipairs(keys) do applied[k] = copyValue(cfg[k]) end
    ds:saveSetting("abx_layout_applied", applied)
end

local LAYOUT_KEYS = { "line_spacing", "h_page_margins", "word_spacing", "visible_pages" }
local LAYOUT_EVENTS = { line_spacing = "SetLineSpace", word_spacing = "SetWordSpacing", visible_pages = "SetVisiblePages" }

--- Set one layout option of the book, only if it changes.
local function setLayoutKey(ui, k, v, b)
    if sameValue(configurable(ui)[k], v) then return end
    if k == "h_page_margins" then
        b.start()
        require("librimela/typography").setMargins(ui, v)
    else
        b.send(LAYOUT_EVENTS[k], v)
    end
end

--- The options a theme sets in the book, as KOReader's own values (none without a layout).
local function layoutValues(ui, l)
    local set = {}
    if not l then return set end
    if tonumber(l.line) then set.line_spacing = l.line end
    if tonumber(l.margins) then
        local m = math.floor(40 * (1 + l.margins / 100) + 0.5)
        set.h_page_margins = { m, m }
    end
    if tonumber(l.words) then
        local cur = configurable(ui).word_spacing
        local reduction = type(cur) == "table" and cur[2] or 75
        set.word_spacing = { math.floor(100 * (1 + l.words / 100) + 0.5), reduction }
    end
    if l.columns == 1 or l.columns == 2 then set.visible_pages = l.columns end
    return set
end

--- Give back the options the theme does not set (`set`: the ones it does, layoutValues),
-- and forget them: all of them without a layout, only the columns with «Automatico».
local function restoreLayout(ui, set, b)
    local ds = ui.doc_settings
    local before = ds and ds:readSetting("abx_layout_before")
    if type(before) ~= "table" then return end
    local applied = ds:readSetting("abx_layout_applied")
    if type(applied) ~= "table" then applied = {} end
    local cfg = configurable(ui)
    for _, k in ipairs(LAYOUT_KEYS) do
        if set[k] == nil then
            local v = before[k]
            local valid
            if k == "line_spacing" then valid = tonumber(v)
            elseif k == "visible_pages" then valid = v == 1 or v == 2
            else valid = type(v) == "table" and tonumber(v[1]) and tonumber(v[2]) end
            if valid and applied[k] ~= nil and sameValue(cfg[k], applied[k]) then
                setLayoutKey(ui, k, copyValue(v), b)
            end
            before[k], applied[k] = nil, nil
        end
    end
    if next(set) == nil then
        ds:delSetting("abx_layout_before")
        ds:delSetting("abx_layout_applied")
    else
        ds:saveSetting("abx_layout_before", before)
        ds:saveSetting("abx_layout_applied", applied)
    end
end

--- Themes off: the book's own layout back. That it had a theme's one is remembered in the
-- book (librimela_layout_off), to give it again only there when the themes are on again.
local function takeLayoutOff(ui, b)
    local ds = ui.doc_settings
    if not (ds and type(ds:readSetting("abx_layout_before")) == "table") then return end
    restoreLayout(ui, {}, b)
    ds:saveSetting("librimela_layout_off", true)
end

--- Layout of a resolved theme, sent to the open book.
local function applyLayout(ui, l, b)
    if ui.doc_settings then ui.doc_settings:delSetting("librimela_layout_off") end
    local set = layoutValues(ui, l)
    restoreLayout(ui, set, b)
    if not l then return end
    local keys = {}
    for _, k in ipairs(LAYOUT_KEYS) do
        if set[k] ~= nil then keys[#keys + 1] = k end
    end
    rememberLayout(ui, keys)
    for _, k in ipairs(keys) do setLayoutKey(ui, k, set[k], b) end
    markApplied(ui, keys)
end

--- Several values in one layout of the book (Typo.batch).
local function batch(ui, fn)
    local ok, err = require("librimela/typography").batch(ui, fn)
    if not ok then logger.warn("LibriMela: theme typography not applied:", err) end
end

--- The layout taken off by takeLayoutOff again; a book that had none keeps its own.
local function layoutOnAgain(ui, l, b)
    if ui.doc_settings and ui.doc_settings:readSetting("librimela_layout_off") then applyLayout(ui, l, b) end
end

--- At book open: this book's weight follows the current theme; with the themes off it goes
-- back, and so does the layout. No batch: ReaderRolling lays the book out once, after this.
function Themes.syncWeight(ui)
    if not isCre(ui) then return end
    local on = Settings.feature("themes")
    local t = on and Themes.current() or {}
    local b = {
        start = function() end,
        send = function(name, value) ui:handleEvent(Event:new(name, value)) end,
    }
    applyWeight(ui, t.bold, b)
    if not on then return takeLayoutOff(ui, b) end
    layoutOnAgain(ui, t.layout, b)
    -- a book customised before «Ripristina tema» (done in another book) gets its own
    -- layout back when it opens again
    restoreLayout(ui, layoutValues(ui, t.layout), b)
end

--- Font + layout of a resolved theme, sent to the open book: only what changes, in one batch.
function Themes.applyTypography(ui, t)
    if not isCre(ui) then return end
    batch(ui, function(b)
        local embedded = configurable(ui).embedded_fonts
        if t.font == "publisher" then
            if embedded ~= 1 then b.send("ToggleEmbeddedFonts", true) end
        elseif t.font then
            local ok, Typo = pcall(require, "librimela/typography")
            if not ok or Typo.fontAvailable(t.font) then
                if not (ui.font and ui.font.font_face == t.font) then b.send("SetFont", t.font) end
                if embedded ~= 0 then b.send("ToggleEmbeddedFonts", false) end
            end
        end
        applyWeight(ui, t.bold, b)
        applyLayout(ui, t.layout, b)
    end)
end

--- Themes switched on again: the weight and the layout disableNow took off the open book.
function Themes.enableNow(ui)
    if not isCre(ui) or not Settings.feature("themes") then return end
    local t = Themes.current()
    batch(ui, function(b)
        applyWeight(ui, t.bold, b)
        layoutOnAgain(ui, t.layout, b)
    end)
end

--------------------------------------------------------------------------
-- User actions
--------------------------------------------------------------------------

--- Giorno / Notte (the moon button).
function Themes.setAppearance(plugin, night)
    plugin._abx_switching = true
    ensureNightMode(plugin.ui, night and true or false)
    plugin._abx_switching = nil
    Themes.refresh(plugin.ui)
end

--- User picked a theme (panel, menu or gesture). v2 ids are accepted.
function Themes.select(plugin, id)
    -- 4.10.18 (review LM-core M1): LibriMela off = no font, weight, spacing or light change
    if not Settings.isOn("enabled") then return false end
    local ui = plugin.ui
    if Themes.LEGACY_NIGHT[id] then
        return Themes.setAppearance(plugin, true)
    end
    local base = Themes.byId(id)
    if not base then
        logger.warn("LibriMela: unknown theme", id)
        return
    end
    -- «Temi di lettura» off: nothing to apply, as in Themes.refresh
    if not Settings.feature("themes") then
        UIManager:show(Notification:new{ text = "I temi di lettura sono spenti." })
        return false
    end
    Settings.save("theme", base.id)
    Settings.flush()
    local t = Themes.current()
    Themes.applyTypography(ui, t)
    applyWarmth(t)
    Themes.refresh(ui)
end

--- "Personalizza tema" confirmed (or reset): store and apply.
function Themes.saveCustom(plugin, id, c)
    Themes.setCustom(id, c)
    if id == Themes.currentId() and Settings.feature("themes") then
        local t = Themes.current()
        Themes.applyTypography(plugin.ui, t)
        Themes.refresh(plugin.ui)
    end
end

--- Feature switched off: white page, no theme CSS, the book's own weight and layout, right now.
function Themes.disableNow(ui)
    applyWarmth({}) -- give the user's warmth back
    if not isCre(ui) then return end
    batch(ui, function(b)
        applyWeight(ui, false, b)
        takeLayoutOff(ui, b)
    end)
    if ui.document.setBackgroundColor then ui.document:setBackgroundColor(0xFFFFFF) end
    if ui.styletweak then ui.styletweak:updateCssText(true) end
    require("librimela/footer").applyColors(ui)
    UIManager:setDirty(nil, "full")
end

--- Rilassante: warmth level of the warm light (page colour never changes).
function Themes.setSepiaLevel(_plugin, lvl)
    Settings.save("sepia_level", math.max(1, math.min(5, lvl)))
    Settings.save("warm_value", nil) -- a level chosen from the menu wins over the slider
    Settings.flush()
    local t = Themes.current()
    if t.warm then applyWarmth(t) end
end

return Themes
