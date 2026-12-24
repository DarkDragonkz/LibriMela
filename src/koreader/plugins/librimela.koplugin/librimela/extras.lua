--[[
LibriMela - "Accortezze": small native KOReader settings that
make the device feel like Apple Books. Everything here only writes KOReader's
OWN settings, always after a snapshot (librimela/backup), and every entry has a
way back. Sources verified in koreader master (nov. 2026) and v2026.07.1:

 1. E-Ink screen profile   UIManager:setRefreshRate(day, night)  (uimanager.lua)
                           refresh_on_chapter_boundaries / refresh_on_pages_with_images
                           (devicelistener.lua, readerview.lua), swipe_animations
                           (readerview.lua onTogglePageChangeAnimation)
 2. End of book            end_document_action = "book_status" (readerstatus.lua)
 5. Automatic night theme  core AutoWarmth plugin: it calls DeviceListener:onSetNightMode()
                           directly and broadcasts "AutoNightModeActivated"
                           (autowarmth main.lua setWarmth) -> main.lua listens to it.
 6. Export highlights      core Exporter plugin: targets.markdown:toggleEnabled(),
                           Exporter:onExportCurrentNotes() (exporter main.lua)
 7. Dictionary / Wikipedia ReaderDictionary:_genDownloadDictionariesMenu() (list
                           includes "reader.dict Italian", MIT), wikipedia_languages
 8. Inter in the menus     G_reader_settings "fontmap", applied by reader.lua at
                           start-up (native "User fonts override"); restart needed.
--]]
local Backup = require("librimela/backup")
local Settings = require("librimela/settings")
local InfoMessage = require("ui/widget/infomessage")
local Notification = require("ui/widget/notification")
local UIManager = require("ui/uimanager")
local util = require("util")

local X = {}

local function notify(text) UIManager:show(Notification:new{ text = text }) end
local function info(text) UIManager:show(InfoMessage:new{ text = text }) end

--------------------------------------------------------------------------
-- 1. E-Ink screen profile
--------------------------------------------------------------------------
-- The black flash is the e-ink FULL refresh (KOReader promotes a page turn
-- to "full" every FULL_REFRESH_COUNT pages - uimanager.lua _refresh -, on
-- chapter boundaries - readertoc.lua onPageUpdate - and on/after pages with
-- large images - readerview.lua paintTo). More flashes = less ghosting.
-- "clean" 4/3 removed the grey-ramp ghosting seen on the user's Colorsoft but
-- flashed too often for them: "balanced" is the default.
X.SCREEN_PROFILES = {
    { id = "clean",    name = "Pulito: lampo ogni 4 pagine (3 di notte), capitoli e immagini",
      day = 4,  night = 3, chapters = true,  second = true,  images = true },
    { id = "balanced", name = "Bilanciato: ogni 8 pagine (6 di notte), solo 1ª pagina del capitolo",
      day = 8,  night = 6, chapters = true,  second = false, images = false },
    { id = "minimal",  name = "Minimo lampeggio: ogni 12 pagine (8 di notte), niente lampi extra",
      day = 12, night = 8, chapters = false, second = false, images = false },
}
X.DEFAULT_SCREEN_PROFILE = "balanced"

local function profileById(id)
    for _, p in ipairs(X.SCREEN_PROFILES) do
        if p.id == id then return p end
    end
end

function X.currentScreenProfile()
    local day = G_reader_settings:readSetting("full_refresh_count")
    local night = G_reader_settings:readSetting("night_full_refresh_count")
    for _, p in ipairs(X.SCREEN_PROFILES) do
        if day == p.day and night == p.night
                and (G_reader_settings:isTrue("refresh_on_chapter_boundaries") == p.chapters)
                and (G_reader_settings:isTrue("no_refresh_on_second_chapter_page") == (p.chapters and not p.second))
                and (G_reader_settings:nilOrTrue("refresh_on_pages_with_images") == p.images)
                and not G_reader_settings:isTrue("swipe_animations") then
            return p.id
        end
    end
end

function X.applyScreenProfile(id)
    local p = profileById(id or X.DEFAULT_SCREEN_PROFILE) or profileById(X.DEFAULT_SCREEN_PROFILE)
    Backup.snapshotGlobal("eink")
    if UIManager.setRefreshRate then
        UIManager:setRefreshRate(p.day, p.night) -- live value + settings
    else
        G_reader_settings:saveSetting("full_refresh_count", p.day)
        G_reader_settings:saveSetting("night_full_refresh_count", p.night)
    end
    if p.chapters then
        G_reader_settings:makeTrue("refresh_on_chapter_boundaries")
    else
        G_reader_settings:delSetting("refresh_on_chapter_boundaries")
    end
    if p.chapters and not p.second then
        G_reader_settings:makeTrue("no_refresh_on_second_chapter_page")
    else
        G_reader_settings:delSetting("no_refresh_on_second_chapter_page")
    end
    -- v1.6.1: v1.4.0-1.6.0 always switched this back on (nil = on), which
    -- brought the colour flash back on every page with a picture.
    if p.images then
        G_reader_settings:delSetting("refresh_on_pages_with_images")
    else
        G_reader_settings:makeFalse("refresh_on_pages_with_images")
    end
    G_reader_settings:makeFalse("swipe_animations")
    G_reader_settings:flush()
    notify("Schermo: " .. p.name:match("^[^:]+") .. ".")
end

--- Kept for the "recommended setup": the default profile.
function X.applyEinkProfile()
    X.applyScreenProfile(X.DEFAULT_SCREEN_PROFILE)
end

--------------------------------------------------------------------------
-- 1b. No Kaleido colour flash in books (Colorsoft)
--------------------------------------------------------------------------
-- ReaderView:paintTo() sets dialog.dithered = true on CRe pages whose
-- pictures cover >= 7.5 % (readerview.lua). On Kaleido panels the driver
-- then promotes the refresh to the colour waveforms GLRC16/GCC16
-- (koreader-base framebuffer_mxcfb.lua "Handle promotion to Kaleido
-- waveform modes"), whose flash cycles through the complementary colours
-- of the page: cyan then pink on a warm sepia page (seen on the user's
-- video). We clear the hint as soon as KOReader sets it (4.10.29: before
-- the full refresh it asks while painting), for reflowable books only: refreshes stay the normal black/white ones, pictures are
-- still shown in colour. Comics/PDF keep the full colour waveform.
-- NOTE (v2.0.0): v1.7.1-1.7.4 also tried to make TINTED theme pages refresh
-- without flashing (colour waveform GLRC16, then GL16 page turns). Device
-- tests H/I/J on the user's Colorsoft (stable and nightly) showed a flash on
-- every page turn whatever was requested, so themes now keep the page
-- neutral (librimela/themes.lua) and those experiments were removed.

function X.installCalmImages(plugin)
    local view = plugin.ui.view
    local ui = plugin.ui
    if not (view and view.paintTo) or rawget(view, "_abx_calm") then return end
    local cls_paint = view.paintTo
    view.paintTo = function(this, bb, x, y)
        if not (this.dialog and Settings.feature("calm_images") and not Settings.isOn("kaleido_image_flash")
                and ui.document and ui.document.provider == "crengine") then
            return cls_paint(this, bb, x, y)
        end
        -- 4.10.28: from «Correzione colori» Media up, pictures keep the colour refresh;
        -- 4.10.29 (review of 4.10.28, M5): only pictures with colour, as for comics.
        -- Decided once per paint, on the page already drawn in bb.
        local calm
        local function isCalm()
            if calm == nil then
                -- KOReader sets the hint also for a coloured highlight: it stays, unless
                -- pictures cover the page (KOReader's own test, on what it has just drawn)
                local cover = tonumber(this.img_coverage)
                if cover and cover < 0.075 then calm = false return calm end
                calm = true
                local CF = require("librimela/colorfix")
                if CF.params().doc_waveform then
                    local d = this.dimen
                    local w = d and d.w or (bb and bb.getWidth and bb:getWidth()) or 0
                    local h = d and d.h or (bb and bb.getHeight and bb:getHeight()) or 0
                    calm = not CF.isColorBB(bb, d and d.x or x or 0, d and d.y or y or 0, w, h)
                end
            end
            return calm
        end
        -- 4.10.29: KOReader asks the first full refresh of a picture page inside its paint,
        -- right after setting the hint, and UIManager reads the hint at that call: cleared
        -- only after the paint, the full refresh stayed dithered (GCC16, the colour flash).
        -- So the hint goes away just before that call.
        local own = rawget(UIManager, "setDirty")
        local orig = UIManager.setDirty
        UIManager.setDirty = function(uim, widget, mode, ...)
            if widget == nil and mode == "full" and this.dialog.dithered and isCalm() then
                this.dialog.dithered = nil
            end
            return orig(uim, widget, mode, ...)
        end
        local ok, err = pcall(cls_paint, this, bb, x, y)
        UIManager.setDirty = own
        if not ok then error(err, 0) end
        if this.dialog.dithered and isCalm() then
            this.dialog.dithered = nil -- pictures: no colour-waveform flash
        end
    end
    view._abx_calm = true
end
--------------------------------------------------------------------------
function X.isBookStatusAtEnd()
    return G_reader_settings:readSetting("end_document_action") == "book_status"
end

function X.applyBookStatusAtEnd()
    Backup.snapshotGlobal("endofbook")
    G_reader_settings:saveSetting("end_document_action", "book_status")
    G_reader_settings:flush()
    notify("Fine del libro: scheda di stato (letto, voto, nota).")
end

--------------------------------------------------------------------------
-- 5. Automatic night theme (core AutoWarmth plugin menu, embedded)
--------------------------------------------------------------------------
function X.autoNightMenu(ui)
    local aw = ui.autowarmth
    if aw and aw.addToMainMenu then
        local t = {}
        local ok = pcall(aw.addToMainMenu, aw, t)
        local entry = ok and t.autowarmth
        if entry then
            local items = entry.sub_item_table
            if not items and entry.sub_item_table_func then
                ok, items = pcall(entry.sub_item_table_func)
                if not ok then items = nil end
            end
            if items then
                table.insert(items, 1, {
                    text = "Come funziona con i temi LibriMela",
                    keep_menu_open = true,
                    separator = true,
                    callback = function() X.autoNightHelp() end,
                })
                return items
            end
        end
    end
    return {{
        text = "Plugin «Calore automatico» non disponibile: istruzioni",
        callback = function() X.autoNightHelp() end,
    }}
end

function X.autoNightHelp()
    info("Tema notte automatico\n\n"
        .. "Il plugin di sistema «Calore automatico e modalità notte» accende la modalità notte al tramonto e la spegne all'alba; i temi LibriMela seguono da soli: ogni tema passa al suo aspetto notte (☾) e torna al giorno all'alba.\n\n"
        .. "1. Imposta la posizione (la tua città): la predefinita è in Islanda.\n"
        .. "2. Scegli «Usa la posizione del sole».\n"
        .. "3. Attiva il controllo della modalità notte.\n\n"
        .. "Il calore della luce resta indipendente dal colore della pagina.")
end

--------------------------------------------------------------------------
-- 6. Export highlights (core Exporter plugin, Markdown)
--------------------------------------------------------------------------
function X.exportHighlights(ui)
    local ex = ui.exporter
    if not (ex and ex.targets and ex.onExportCurrentNotes) then
        info("Plugin «Esporta evidenziazioni» non attivo (Strumenti > Gestione plugin).")
        return
    end
    if not (ui.annotation and ui.annotation.hasAnnotations and ui.annotation:hasAnnotations()) then
        notify("Questo libro non ha ancora evidenziazioni o note.")
        return
    end
    local md = ex.targets.markdown
    if md and md.isEnabled and not md:isEnabled() and md.toggleEnabled then
        Backup.snapshotGlobal("exporter")
        md:toggleEnabled()
    end
    -- 4.10.18 (review LM-core B2): KOReader's Exporter reports the result itself, with
    -- the real file (the book's folder when «clipping_dir_book» is on); LibriMela no
    -- longer announces a success it cannot see
    if type(ex.isReadyToExport) == "function" and not ex:isReadyToExport() then
        info("Esportazione non pronta: nessun formato di esportazione attivo per questo libro.")
        return
    end
    local ok, err = pcall(ex.onExportCurrentNotes, ex)
    if not ok then
        require("logger").warn("LibriMela: export highlights failed:", err)
        info("Esportazione non riuscita.")
    end
end

--------------------------------------------------------------------------
-- 7. Dictionary and Wikipedia in Italian
--------------------------------------------------------------------------
function X.dictionaryMenu(ui)
    local items = {
        {
            text = "Consigliato: «reader.dict Italian» (monolingue, licenza MIT)",
            keep_menu_open = true,
            callback = function()
                info("Dizionario italiano\n\nNel menu qui sotto: Italiano > «reader.dict Italian» (circa 294.000 voci, monolingue come il dizionario di Apple Books). Serve il Wi-Fi.\n\n"
                    .. "Facoltativo per i libri in inglese: Inglese > un dizionario inglese-italiano.\n\n"
                    .. "Poi: tieni premuta una parola nel libro > Dizionario.")
            end,
            separator = true,
        },
    }
    local dict = ui.dictionary
    if dict and dict._genDownloadDictionariesMenu then
        table.insert(items, {
            text = "Scarica dizionari (KOReader)",
            sub_item_table_func = function()
                local ok, t = pcall(dict._genDownloadDictionariesMenu, dict)
                return ok and t or {{ text = "Elenco non disponibile in questa versione", enabled = false }}
            end,
        })
    end
    table.insert(items, {
        text = "Wikipedia in italiano (poi inglese)",
        checked_func = function()
            local l = G_reader_settings:readSetting("wikipedia_languages")
            return type(l) == "table" and l[1] == "it"
        end,
        callback = function()
            Backup.snapshotGlobal("wikipedia")
            G_reader_settings:saveSetting("wikipedia_languages", { "it", "en" })
            if ui.wikipedia then ui.wikipedia.wiki_languages = {} end -- re-read on next lookup
            G_reader_settings:flush()
            notify("Wikipedia: italiano, poi inglese.")
        end,
    })
    return items
end

--------------------------------------------------------------------------
-- 8. Inter in KOReader's menus (native "fontmap" override)
--------------------------------------------------------------------------
X.INTER_REGULAR = "applebooks/inter/Inter-Regular.ttf" -- relative to koreader/fonts
X.INTER_BOLD = "applebooks/inter/Inter-Bold.ttf"
local REGULAR_KEYS = { "cfont", "ffont", "smallffont", "largeffont", "rifont", "pgfont",
                       "hfont", "infofont", "smallinfofont", "x_smallinfofont", "xx_smallinfofont" }
local BOLD_KEYS = { "tfont", "smalltfont", "x_smalltfont", "smallinfofontbold" }
-- monospace keys (scfont, hpkfont, infont, smallinfont) are left alone

function X.interInstalled()
    return util.fileExists("./fonts/" .. X.INTER_REGULAR) and util.fileExists("./fonts/" .. X.INTER_BOLD)
end

function X.isInterUi()
    local fm = G_reader_settings:readSetting("fontmap")
    return type(fm) == "table" and fm.cfont == X.INTER_REGULAR
end

local function askRestart(text)
    local ConfirmBox = require("ui/widget/confirmbox")
    UIManager:show(ConfirmBox:new{
        text = text .. "\nRiavviare KOReader ora?",
        ok_text = "Riavvia",
        cancel_text = "Più tardi",
        ok_callback = function() UIManager:askForRestart() end,
    })
end

function X.applyInterUi(ask)
    if not X.interInstalled() then
        info("Font Inter non trovato in koreader/fonts/applebooks/inter/.")
        return
    end
    Backup.snapshotGlobal("ui_font")
    local fm = G_reader_settings:readSetting("fontmap")
    fm = type(fm) == "table" and util.tableDeepCopy(fm) or {}
    for _, k in ipairs(REGULAR_KEYS) do fm[k] = X.INTER_REGULAR end
    for _, k in ipairs(BOLD_KEYS) do fm[k] = X.INTER_BOLD end
    G_reader_settings:saveSetting("fontmap", fm)
    G_reader_settings:flush()
    if ask ~= false then askRestart("Menu in Inter (stile iOS).") end
end

function X.restoreInterUi()
    Backup.restoreGlobal("ui_font")
    askRestart("Font dei menu originale ripristinato.")
end

--- Real Inter Bold for bold=true text (instead of synthesized bold).
-- Font.bold_font_variant is documented as extendable (ui/font.lua).
function X.registerInterBold()
    local ok, Font = pcall(require, "ui/font")
    if not ok or type(Font.bold_font_variant) ~= "table" then return end
    Font.bold_font_variant[X.INTER_REGULAR] = X.INTER_BOLD
    if type(Font.regular_font_variant) == "table" then
        Font.regular_font_variant[X.INTER_BOLD] = X.INTER_REGULAR
    end
end

return X
