--[[
LibriMela - typography.

Two independent layers:
 1. Editorial CSS blocks (css/*.css in this plugin). The very same files are
    shipped in koreader/styletweaks/AppleBooks/ so they can also be used
    WITHOUT this plugin, from KOReader's native "Style tweaks" menu.
    If the user enabled one natively, the plugin does not inject it twice.
 2. Reading profiles: font, size, line spacing, margins, hyphenation language.
    They are applied through KOReader's own events (the same ones the bottom
    configuration panel sends), so KOReader stores them as usual.
--]]
local Event = require("ui/event")
local FontList = require("fontlist")
local Notification = require("ui/widget/notification")
local UIManager = require("ui/uimanager")
local Settings = require("librimela/settings")
local logger = require("logger")

local Typo = {}

-- id = file name (in css/ and in koreader/styletweaks/AppleBooks/), setting key
Typo.BLOCKS = {
    { key = "css_paragraphs", file = "AB-01_Paragrafi_editoriali.css",  name = "Paragrafi editoriali (rientro, niente spazi)" },
    { key = "css_justify",    file = "AB-02_Giustificato_e_sillabato.css", name = "Testo giustificato e sillabato" },
    { key = "css_headings",   file = "AB-03_Titoli_dei_capitoli.css",    name = "Titoli dei capitoli in stile Apple" },
    { key = "css_images",     file = "AB-04_Immagini_e_didascalie.css",  name = "Immagini e didascalie" },
    { key = "css_links",      file = "AB-05_Link_discreti.css",          name = "Link senza sottolineatura (stile Apple)" },
    { key = "css_dropcaps",   file = "AB-06_Capolettera.css",            name = "Capolettera (opzionale)" },
}

local css_cache = {}

local function readFile(path)
    local f = io.open(path, "r")
    if not f then return nil end
    local data = f:read("*all")
    f:close()
    return data
end

function Typo.blockCss(plugin_path, block)
    if css_cache[block.file] == nil then
        css_cache[block.file] = readFile(plugin_path .. "/css/" .. block.file) or false
        if not css_cache[block.file] then
            logger.warn("LibriMela: missing CSS", block.file)
        end
    end
    return css_cache[block.file] or nil
end

--- CSS of all enabled blocks (skipping those already enabled natively).
function Typo.css(plugin)
    if not Settings.feature("typography_css") then return "" end
    local st = plugin.ui.styletweak
    local out = {}
    for _, b in ipairs(Typo.BLOCKS) do
        -- global_tweaks/doc_tweaks exist only after ReaderStyleTweak:onReadSettings
        local native_on = st and st.global_tweaks and st.doc_tweaks and st:isTweakEnabled(b.file)
        if Settings.isOn(b.key) and not native_on then
            local css = Typo.blockCss(plugin.path, b)
            if css then table.insert(out, css) end
        end
    end
    return table.concat(out, "\n")
end

--------------------------------------------------------------------------
-- Fonts
--------------------------------------------------------------------------

-- Open-source alternatives bundled in koreader/fonts/applebooks/ (SIL OFL 1.1).
-- "similar_to" = the Apple Books font it stands in for. See docs/04-tipografia.md
Typo.FONTS = {
    { face = "Literata",          label = "Literata",          similar_to = "New York / Iowan Old Style" },
    { face = "Charis SIL",        label = "Charis SIL",        similar_to = "Charter" },
    { face = "Source Serif 4",    label = "Source Serif 4",    similar_to = "New York" },
    { face = "Gelasio",           label = "Gelasio",           similar_to = "Georgia" },
    { face = "EB Garamond",       label = "EB Garamond",       similar_to = "Garamond / Athelas" },
    { face = "Libre Baskerville", label = "Libre Baskerville", similar_to = "Baskerville" },
    { face = "Inter",             label = "Inter",             similar_to = "San Francisco" },
}

--- File of an installed font family, for drawing UI text in that font
-- (theme tiles, Personalizza preview, Home titles). style = nil | "bold".
-- nil if the family is not installed.
-- A-10: titles of the Home, the Libreria and the lists ask for the same faces again and
-- again, and each lookup walks every installed font. KOReader fills FontList.fontinfo at
-- start; the memo is dropped whenever that table is replaced.
local font_memo, font_memo_src = {}, nil

function Typo.fontFile(face, style)
    if not face then return nil end
    if FontList.fontinfo ~= font_memo_src then font_memo, font_memo_src = {}, FontList.fontinfo end
    local key = face .. "|" .. tostring(style)
    local hit = font_memo[key]
    if hit ~= nil then return hit or nil end
    local best = Typo._findFont(face, style)
    font_memo[key] = best or false
    return best
end

function Typo._findFont(face, style)
    local want_bold = style == "bold"
    local best
    for path, fontinfos in pairs(FontList.fontinfo or {}) do
        for _, fi in ipairs(fontinfos) do
            local is_bold = fi.bold and true or (path:find("Bold", 1, true) ~= nil and not path:find("Italic", 1, true) and not path:find("It%.") )
            if fi.name == face and not fi.italic and (want_bold == (is_bold and true or false)) then
                if not best or path:find(want_bold and "Bold" or "Regular", 1, true) then best = path end
            end
        end
    end
    return best
end

function Typo.fontAvailable(face)
    for _, fontinfos in pairs(FontList.fontinfo or {}) do
        for _, fi in ipairs(fontinfos) do
            if fi.name == face then return true end
        end
    end
    return false
end

--------------------------------------------------------------------------
-- Reading profiles
--------------------------------------------------------------------------
-- Units are KOReader's: font_size in KOReader points (scaled by DPI),
-- margins in unscaled pixels (as in the bottom menu), line spacing in % of
-- the font's natural line height (100 = font default, ~1.2 em).
Typo.PROFILES = {
    {
        id = "classic", name = "Classico (predefinito)",
        font = "Literata", font_size = 22, line_spacing = 120,
        h_margins = { 40, 40 }, t_margin = 45, b_margin = 20,
        word_spacing = { 95, 75 },
    },
    {
        id = "compact", name = "Compatto",
        font = "Charis SIL", font_size = 20, line_spacing = 105,
        h_margins = { 20, 20 }, t_margin = 35, b_margin = 15,
        word_spacing = { 95, 75 },
    },
    {
        id = "airy", name = "Arioso",
        font = "Source Serif 4", font_size = 22, line_spacing = 125,
        h_margins = { 55, 55 }, t_margin = 50, b_margin = 25,
        word_spacing = { 100, 75 },
    },
    {
        id = "large", name = "Accessibile (grande)",
        font = "Literata", font_size = 28, line_spacing = 120,
        h_margins = { 25, 25 }, t_margin = 45, b_margin = 20,
        word_spacing = { 100, 75 },
    },
}

function Typo.profileById(id)
    for _, p in ipairs(Typo.PROFILES) do
        if p.id == id then return p end
    end
end

--- Margins through ReaderTypeset events. Those handlers only update
-- unscaled_margins (readertypeset.lua 477-511), unlike ReaderFont's: we also
-- write the configurable fields so ReaderConfig saves them with the book and
-- the bottom menu shows the right values.
function Typo.setMargins(ui, h, t, b)
    local cfg = ui.document and ui.document.configurable
    if h then
        if cfg then cfg.h_page_margins = { h[1], h[2] } end
        ui:handleEvent(Event:new("SetPageHorizMargins", { h[1], h[2] }))
    end
    if t and b then
        if cfg then
            cfg.t_page_margin = t
            cfg.b_page_margin = b
            if t ~= b then cfg.sync_t_b_page_margins = 0 end
        end
        ui:handleEvent(Event:new("SetPageTopAndBottomMargin", { t, b }))
    end
end

--- Several values, one layout. 4.10.19 (review LM-core M6): the settings go in one batch,
-- as KOReader's Dispatcher does: ReaderRolling lays the book out once, at the end, instead
-- of once per value, and KOReader's own per-value notifications stay quiet.
-- fn receives b: b.send(event, value), or b.start() before events sent by itself. The batch
-- opens at the first of them (nothing to send = no layout) and is closed also after an
-- error. Returns ok, err.
function Typo.batch(ui, fn)
    local open = false
    local silent = type(UIManager.setSilentMode) == "function"
    local was_silent -- a gesture with several actions (KOReader's Dispatcher) is silent already
    local b = {}
    function b.start()
        if open then return end
        open = true
        ui:handleEvent(Event:new("BatchedUpdate"))
        if silent then
            was_silent = UIManager.silent_mode
            UIManager:setSilentMode(true)
        end
    end
    function b.send(name, value)
        b.start()
        ui:handleEvent(Event:new(name, value))
    end
    local ok, err = pcall(fn, b)
    if open then
        if silent then UIManager:setSilentMode(was_silent) end
        ui:handleEvent(Event:new("BatchedUpdateDone"))
    end
    return ok, err
end

--- Apply a profile to the open book (rolling documents only).
-- as_default: also store it as KOReader's default for every new book.
function Typo.applyProfile(plugin, profile, as_default)
    local ui = plugin.ui
    if not (ui.document and ui.document.provider == "crengine") then
        UIManager:show(Notification:new{ text = "I profili tipografici valgono per EPUB/FB2/MOBI/TXT." })
        return
    end
    local missing_font = profile.font and not Typo.fontAvailable(profile.font)
    local ok, err = Typo.batch(ui, function(b)
        if profile.font and not missing_font then
            b.send("SetFont", profile.font)
        end
        b.send("SetFontSize", profile.font_size)
        b.send("SetLineSpace", profile.line_spacing)
        Typo.setMargins(ui, profile.h_margins, profile.t_margin, profile.b_margin)
        if profile.word_spacing then
            b.send("SetWordSpacing", profile.word_spacing)
        end
    end)
    if not ok then
        logger.warn("LibriMela: profile not applied:", err)
        UIManager:show(Notification:new{ text = "Profilo «" .. profile.name .. "» non applicato." })
        return
    end
    if as_default then
        require("librimela/backup").snapshotGlobal("profile_default")
        G_reader_settings:saveSetting("copt_font_size", profile.font_size)
        G_reader_settings:saveSetting("copt_line_spacing", profile.line_spacing)
        G_reader_settings:saveSetting("copt_h_page_margins", profile.h_margins)
        G_reader_settings:saveSetting("copt_t_page_margin", profile.t_margin)
        G_reader_settings:saveSetting("copt_b_page_margin", profile.b_margin)
        if profile.word_spacing then
            G_reader_settings:saveSetting("copt_word_spacing", profile.word_spacing)
        end
        if profile.font and not missing_font then
            G_reader_settings:saveSetting("cre_font", profile.font)
        end
        -- Books without a language tag get Italian hyphenation.
        G_reader_settings:saveSetting("text_lang_fallback", "it")
        G_reader_settings:flush()
    end
    if missing_font then
        UIManager:show(Notification:new{
            text = "Font " .. profile.font .. " non trovato: copia koreader/fonts/applebooks e riavvia.",
        })
    else
        UIManager:show(Notification:new{ text = "Profilo «" .. profile.name .. "» applicato." })
    end
end

--- Italian hyphenation for the current book (books without a language tag).
function Typo.setItalianHyphenation(plugin)
    plugin.ui:handleEvent(Event:new("SetTypographyLanguage", "it"))
end

return Typo
