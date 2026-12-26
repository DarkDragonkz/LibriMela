--[[
LibriMela for KOReader
Target: Amazon Kindle Colorsoft (KOReader model "KindleColorSoft"), works on
any KOReader device with a stable release of the last 12 months (v2026.03 or newer,
tools/koreader-versions.txt, checked in CI); tuned for the nightly builds.

Architecture (see docs/development/ARCHITECTURE.md):
  librimela/settings     single settings file (koreader/settings/librimela.lua)
  librimela/themes       page/text colours (reflowable books only)
  librimela/typography   editorial CSS + reading profiles
  librimela/panel        "Aa" bottom sheet (Temi e impostazioni), books AND comics
  librimela/comics       comics/manga/PDF: native per-document options, night colours
  librimela/footer       status bar text + native preset
  librimela/header       running header "Titolo · Capitolo"
  librimela/highlights   highlight palette + Apple-ordered selection menu
  librimela/library      gives back the Cover Browser settings of the old LibriMela grid
  librimela/backup       file backup + key snapshots, full restore
  librimela/extras       screen profiles and small native settings ("Accortezze")

  librimela/plugin/      the other parts of this class: updates, actions, menu, diagnostics

Modules other than settings/themes are loaded on first use (lazy), so the
file browser and comics only pay for what they use.

Nothing here modifies KOReader's code, the Kindle firmware, KUAL or the
jailbreak. Disabling the plugin (Tools > Plugin management) or deleting its
folder returns KOReader to its standard behaviour; "Ripristina tutto" also
puts back the few KOReader settings the plugin may have changed.

License: GPL-3.0-or-later (see LICENSE in the package).
--]]
local Device = require("device")
local Dispatcher = require("dispatcher")
local InfoMessage = require("ui/widget/infomessage")
local UIManager = require("ui/uimanager")
local WidgetContainer = require("ui/widget/container/widgetcontainer")
local logger = require("logger")
local util = require("util")

local Settings = require("librimela/settings")
-- Content Provider API: loaded now so that plugins initialised after LibriMela
-- (Tascabile) find it in package.loaded (docs/development/CONTENT_API.md)
require("librimela/content/registry")
-- UI Integration API (D4.5): same reason (docs/development/UI_API.md)
require("librimela/integration/ui")
local Themes = require("librimela/themes")

local common = require("librimela/plugin/common")
local lazy = common.lazy -- the real module is required on the first field access
local Backup = lazy("librimela/backup")
local Comics = lazy("librimela/comics")
local Extras = lazy("librimela/extras")
local ColorFix = lazy("librimela/colorfix")
local Footer = lazy("librimela/footer")
local Header = lazy("librimela/header")
local HL = lazy("librimela/highlights")
local Ribbon = lazy("librimela/ribbon")
local Typo = lazy("librimela/typography")

local VERSION = "4.19.0"

local LibriMela = WidgetContainer:extend{
    name = "librimela",
    is_doc_only = false,
    version = VERSION, -- shown in «Altro» (D5)
}

local FIXED_EXT = { pdf = true, djvu = true, xps = true, oxps = true }

local notify = common.notify

--------------------------------------------------------------------------
-- Life cycle
--------------------------------------------------------------------------

-- Put our menu entry at the top of the "Typeset" tab (reader) and of the
-- "Settings" tab (file browser) instead of the generic "More tools".
local function placeInMenuOrder()
    local function insertOnce(order_module, tab)
        local ok, order = pcall(require, order_module)
        if not ok or type(order) ~= "table" or type(order[tab]) ~= "table" then return end
        for _, id in ipairs(order[tab]) do
            if id == "librimela" then return end
        end
        table.insert(order[tab], 1, "librimela")
        table.insert(order[tab], 2, "----------------------------")
    end
    insertOnce("ui/elements/reader_menu_order", "typeset")
    insertOnce("ui/elements/filemanager_menu_order", "setting")
end

--- Every module under `root` ("standalone/home", ...), read from disk: 4.10.6, the
--- fixed list it replaced had fallen behind (history, booklist, annotations...).
--- 4.10.22: second result true when a subfolder could not be listed (partial list).
function LibriMela.moduleNames(root, lfs)
    local out, incomplete = {}, false
    local function walk(dir, prefix)
        local ok, iter, obj = pcall(lfs.dir, dir)
        if not ok or not iter then
            if dir ~= root then incomplete = true end
            return
        end
        for name in iter, obj do
            if name ~= "." and name ~= ".." then
                local p = dir .. "/" .. name
                local mode = lfs.attributes(p, "mode")
                if mode == "directory" then walk(p, prefix .. name .. "/")
                elseif mode == "file" and name:match("%.lua$") then table.insert(out, prefix .. (name:gsub("%.lua$", ""))) end
            end
        end
    end
    walk(root, "")
    table.sort(out)
    return out, incomplete
end

--- Hooks that only draw in the standalone interface. Every one of them is switched off at
--- run time outside it (touch_menu/dialogs/annotations/reader_tab/config_panel .enabled),
--- so in the native interface they are not installed at all (4.10.7, ARCHITECTURE
--- «Modalità esclusive»): KOReader's classes stay untouched. Choosing the standalone
--- interface installs them at once (Glue.setMode / homeAction); every install is
--- idempotent. Leaving it does not remove them: they go quiet until the next restart.
function LibriMela.standaloneOn()
    local ok, Router = pcall(require, "librimela/standalone/router")
    return ok and Router.isStandalone() or false
end

function LibriMela:installClassHooks()
    if not LibriMela.standaloneOn() then return false end
    -- D4.7 top menu rows; D7 M-2 «Indice e annotazioni» (after touch_menu: its list look
    -- stays for the native lists behind it); D4.8 KOReader's windows and generic icons
    -- 4.12.0: «Vai a» as a sheet of LibriMela (goto_sheet); 4.14.0: the selection menu as a card,
    -- the dictionary as a sheet (dictionary, after dialogs: it wraps its restyle), «Cerca nel libro»
    for _, m in ipairs({ "touch_menu", "annotations", "dialogs", "goto_sheet", "selection", "dictionary", "book_search" }) do
        local ok, err = pcall(function() require("librimela/" .. m).install() end)
        if not ok then logger.warn("LibriMela: " .. m .. " not installed:", err) end
    end
    return true
end

--- Drawer of the reader or of the library (first tab of the top menu), after the class
--- hooks above (it wraps TouchMenu.updateItems on top of touch_menu's wrapper).
function LibriMela:installDrawer()
    if not LibriMela.standaloneOn() then return false end
    local RT = require("librimela/reader_tab")
    local ok, err = pcall(function()
        if self.ui and self.ui.document then RT.install(self) else RT.installFM(self) end
    end)
    if not ok then logger.warn("LibriMela: drawer not installed:", err) end
    return ok
end

function LibriMela:installStandaloneHooks()
    if not self:installClassHooks() then return false end
    return self:installDrawer()
end

function LibriMela:init()
    placeInMenuOrder()
    self:onDispatcherRegisterActions()
    self.ui.menu:registerToMainMenu(self)

    if not Settings.isOn("enabled") then return end

    local FirstRun = require("librimela/firstrun")
    local fresh = FirstRun.isFresh()
    -- one-time safety copy of KOReader's settings files
    if not Settings.read("file_backup_done") then
        local ok, err = pcall(Backup.fileBackup)
        if not ok then logger.warn("LibriMela: backup failed", err)
        elseif not err then logger.warn("LibriMela: settings backup not saved") end
    end
    -- 4.17.1 (L-6, L-7): home folder and keyboard, after the copy
    local okR, errR = pcall(FirstRun.run, fresh)
    if not okR then logger.warn("LibriMela: first start settings", errR) end

    -- real Inter Bold for bold UI text when the menus use Inter
    local fm = G_reader_settings:readSetting("fontmap")
    if type(fm) == "table" and type(fm.cfont) == "string" and fm.cfont:find("applebooks/inter/", 1, true) then
        Extras.registerInterBold()
    end

    -- palette applied in memory (stable) or moved to native colours (nightly)
    local rp = Settings.read("runtime_palette")
    if rp then HL.syncRuntime(rp) end

    -- class hooks of the standalone interface (menus, Indice e annotazioni, windows);
    -- 4.10.7: none in the native interface, see installStandaloneHooks
    self:installClassHooks()
    -- LM-056-T2, LM-094, LM-106: Italian for KOReader strings left in English
    -- 4.14.8 (review of the 4.14.6 code, 6): an error in fixLanguage does not take
    -- LibriMela's translations away with it
    local okF, errF = pcall(function() require("librimela/l10n").fixLanguage() end)
    if not okF then logger.warn("LibriMela: KOReader language not checked:", errF) end
    local okL, errL = pcall(function() require("librimela/l10n").install() end)
    if not okL then logger.warn("LibriMela: translations not added:", errL) end

    if self.ui.document then
        self:initReader()
    else
        self:initFileManager()
    end
end

function LibriMela:initReader()
    local ui = self.ui
    -- Each part is hooked only where it applies and only if its feature is on
    -- when the document opens: elsewhere KOReader's code stays untouched.
    if Themes.isCre(ui) then
        self:installCssHook()
        -- background before the first render (ReadSettings comes after plugin init)
        if Settings.feature("themes") then Themes.applyBackground(ui) end
        if Settings.feature("header") then Header.install(self) end
        if Settings.feature("calm_images") then Extras.installCalmImages(self) end
    else
        Comics.installRefresh(self)
        ColorFix.install(self) -- 4.10.28: «Correzione colori» on colour pages
    end
    if Settings.feature("footer") then Footer.install(self) end
    if Settings.feature("ribbon") then Ribbon.install(self) end
    -- reader drawer (first tab of the top menu); hooks at class level, idempotent,
    -- the tab itself only appears in the standalone interface (reader_tab.enabled)
    self:installDrawer()
    self:registerCenterTap()
end

--------------------------------------------------------------------------
-- Reading controls (librimela/controls.lua): tap in the middle, as on iPhone
--------------------------------------------------------------------------

-- Middle of the page; the top and bottom eighths stay KOReader's menus.
LibriMela.CENTER_ZONE = { ratio_x = 0.25, ratio_y = 0.25, ratio_w = 0.5, ratio_h = 0.5 }

function LibriMela:registerCenterTap()
    local ui = self.ui
    if not (ui.registerTouchZones and Device:isTouchDevice()) then return end
    ui:registerTouchZones({
        {
            id = "librimela_center_tap",
            ges = "tap",
            screen_zone = LibriMela.CENTER_ZONE,
            -- before page turns (same as ReaderMenu's own zones)
            overrides = { "tap_forward", "tap_backward" },
            handler = function(ges) return self:onCenterTap(ges) end,
        },
    })
end

function LibriMela:onCenterTap(ges)
    if not (Settings.isOn("enabled") and Settings.feature("center_controls")) then return false end
    local ui = self.ui
    -- a link or a highlight under the finger keeps its usual behaviour
    for _, m in ipairs({ ui.link, ui.highlight }) do
        if m and type(m.onTap) == "function" then
            local ok, handled = pcall(m.onTap, m, nil, ges)
            if ok and handled then return true end
        end
    end
    self:showControls("chrome")
    return true
end

function LibriMela:showControls(mode)
    if not self.ui.document then return self:showPowerSheet() end
    require("librimela/ui").path = self.path
    local Controls = require("librimela/controls")
    UIManager:show(Controls:new{ plugin = self, mode = mode or "chrome" })
    return true
end

function LibriMela:showPowerSheet()
    require("librimela/ui").path = self.path
    local Controls = require("librimela/controls")
    if self.ui.document then
        UIManager:show(Controls:new{ plugin = self, mode = "power" })
    else
        UIManager:show(Controls.PowerSheet:new{})
    end
    return true
end

function LibriMela:onLibriMelaControls() return self:showControls("chrome") end
function LibriMela:onLibriMelaMenu() return self:showControls("menu") end
function LibriMela:onLibriMelaPower() return self:showPowerSheet() end
function LibriMela:onLibriMelaHome() return require("librimela/standalone/glue").homeAction(self) end

function LibriMela:initFileManager()
    -- UI Integration API: the FileManager instance (tabs, quick panel, screens)
    pcall(function() require("librimela/integration/ui")._setPlugin(self) end)
    -- 4.15.2: the instance of the FileManager on screen (a waiting update offer goes to it)
    LibriMela._lm_live = self
    -- 4.1.1: the drawer also first in the library's top menu (standalone only, see reader_tab)
    self:installDrawer()
    -- LibriMela 4: standalone Home (librimela/standalone). 14/12/2026 (final test of 4.10.35,
    -- O2): shown when the FileManager is (its Show event, onShow below), so that coming
    -- back from a book the reader's "full" refresh and the Home's go in one repaint, with
    -- one flash; before, on the next tick, the FileManager flashed first. The tick stays
    -- as a fallback.
    self._lm_fm_pending = true
    UIManager:nextTick(function()
        self:showStandalone()
        if not Settings.read("welcome_shown") then self:showWelcome() else self:showHomeNotice() end
        -- 4.15.0 (A-6): after the Home is drawn, not in the same tick
        local function check()
            pcall(self.autoCheckUpdates, self)
            -- 4.15.2: an offer that waited over a book is shown on the new Home
            pcall(self.offerPending, self)
        end
        if type(UIManager.scheduleIn) == "function" then
            UIManager:scheduleIn(LibriMela.AUTO_CHECK_DELAY, check)
        else
            check()
        end
    end)
end

--- The standalone screen for a new FileManager, once (initFileManager).
function LibriMela:showStandalone()
    if not self._lm_fm_pending then return end
    self._lm_fm_pending = nil
    local ok, err = pcall(function() require("librimela/standalone/glue").onFileManager(self) end)
    if not ok then logger.warn("LibriMela: standalone Home", err) end
end

--- UIManager:show sends Show to the window, and the FileManager passes it to its modules:
--- the FileManager is on screen now and not painted yet. Not consumed.
function LibriMela:onShow()
    if self._lm_fm_pending and not (self.ui and self.ui.document) then self:showStandalone() end
    return false
end

--- Wrap ReaderStyleTweak:getCssText() for THIS reader instance only.
-- The class function is looked up at call time, so other plugins that patch
-- the class (e.g. Appearance) keep working; our CSS is appended last, so for
-- equal specificity our rules win.
function LibriMela:installCssHook()
    local st = self.ui.styletweak
    if not st or rawget(st, "_abx_hooked") then return end
    local plugin = self
    local ReaderStyleTweak = require("apps/reader/modules/readerstyletweak")
    st.getCssText = function(this)
        local base = ReaderStyleTweak.getCssText(this)
        if not Settings.isOn("enabled") then return base end
        local extra = {}
        local ok, typo = pcall(Typo.css, plugin)
        if ok and typo and typo ~= "" then table.insert(extra, typo) end
        if Settings.feature("themes") then
            -- re-assert our page colour (another plugin may have set its own)
            pcall(Themes.applyBackground, plugin.ui)
            table.insert(extra, Themes.css())
        end
        if #extra == 0 then return base end
        local our = "/* LibriMela */\n" .. table.concat(extra, "\n")
        if base and base ~= "" then
            return base .. "\n" .. our
        end
        return our
    end
    st._abx_hooked = true
end

--- D4.10: a book closed with KOReader's status "complete" goes in the finished
-- log (Data.recordClosedBook); another status takes it out. Read only of the
-- book's settings; any error leaves everything as it was.
function LibriMela:onCloseDocument()
    if not Settings.isOn("enabled") then return end
    local ui = self.ui
    local ds = ui and ui.doc_settings
    local fp = ui and ui.document and ui.document.file
    if not (ds and fp) then return end
    local ok, err = pcall(function()
        local props = ds:readSetting("doc_props")
        local title = type(props) == "table" and props.title ~= "" and props.title or nil
        require("librimela/standalone/data").recordClosedBook(fp, ds:readSetting("summary"), title,
            ds:readSetting("partial_md5_checksum"))
    end)
    if not ok then logger.warn("LibriMela: finished log not updated:", err) end
end

function LibriMela:onReaderReady()
    -- 4.14.4: the statistics plugin is loaded now: its reading progress headings
    pcall(function() require("librimela/dialogs").hookProgress() end)
    -- 4.10.31 (review of 4.10.30, R5): the provider covers kept for the screens go back
    -- to the reader's memory
    pcall(function() require("librimela/standalone/data").freeImages() end)
    -- D87 (4.10.17): a book marked «Da leggere» (summary.status "new") is being read
    -- again: «reading», as KOReader does for a book without status. ReaderUI keeps
    -- "new" (a status it knows). Done even with LibriMela off: LibriMela wrote "new".
    pcall(function()
        local ds = self.ui and self.ui.doc_settings
        local summary = ds and ds:readSetting("summary")
        if require("librimela/standalone/data").reopenedStatus(summary) then
            ds:saveSetting("summary", summary)
            local okB, BL = pcall(require, "ui/widget/booklist")
            if okB and BL and type(BL.setBookInfoCacheProperty) == "function" and self.ui.document then
                pcall(BL.setBookInfoCacheProperty, self.ui.document.file, "status", "reading")
            end
        end
    end)
    -- bold (Nitido or "Testo grassetto") is per theme, the weight is per book; also with the
    -- themes or LibriMela off: the book gets its own weight and layout back
    Themes.syncWeight(self.ui)
    if self.ui.document and not Themes.isCre(self.ui) then
        -- before the first paint: real colours for comics in night mode (given back when off)
        Comics.watchNightChoice(self.ui)
        Comics.applyNightProtection(self)
    end
    if not Settings.isOn("enabled") then return end
    if Themes.isCre(self.ui) then
        -- after ReaderUI:init: during ReaderReady ReaderRolling ignores
        -- UpdatePos, and the status bar kept the old page total (253 of a
        -- 259 page book, seen in the emulator)
        UIManager:nextTick(function()
            if self.ui and self.ui.document then Header.ensureRoom(self) end
        end)
    else
        -- comics: status bar hidden (whole-screen page) or shown, books untouched
        Comics.scheduleFooter(self)
    end
    if Settings.feature("selection_menu") then
        HL.reorderSelectionMenu(self.ui)
    end
end

--- Does the open document keep its real colours in night mode?
function LibriMela:isProtectedDocument()
    if not (self.ui.document and Settings.feature("comic_guard")) then return false end
    if Themes.isCre(self.ui) then return false end
    local ext = (util.getFileNameSuffix(self.ui.document.file or "") or ""):lower()
    return Comics.COMIC_EXT[ext] or (FIXED_EXT[ext] and Settings.isOn("protect_pdf")) or false
end

-- NOTE: our footer content is NOT removed on close: ReaderFooter:removeAdditionalFooterContent()
-- clears settings.additional_content in the persisted "footer" table, which would hide the
-- "Apple Books" status bar on the next book. The footer dies with this ReaderUI anyway.
-- Nothing else needs undoing on close since v2.2 (no night-mode flip for comics), so
-- Tascabile can chain chapters with switchDocument() without any flash from us.

-- Night mode toggled from KOReader (gesture, menu, dispatcher): the day/night
-- theme slots follow it. Re-apply after DeviceListener flipped the screen.
-- Appearance (if installed) already re-applies the CSS synchronously in its
-- UIManager:ToggleNightMode wrapper (appearance book/book.lua): our hook runs
-- inside that re-render, so a second one would only cost time and a flash.
local function skipNightRefresh(plugin)
    return plugin._abx_switching or not Themes.isCre(plugin.ui) or plugin.ui.appearance ~= nil
end

function LibriMela:onToggleNightMode()
    if skipNightRefresh(self) then return end
    UIManager:nextTick(function() Themes.refresh(self.ui) end)
end

function LibriMela:onSetNightMode()
    if skipNightRefresh(self) then return end
    UIManager:nextTick(function() Themes.refresh(self.ui) end)
end

-- LM-111: KOReader's «Color rendering» switch (screen_color_menu_table.lua) broadcasts
-- ColorRenderingUpdate: the LibriMela screen shown is rebuilt with the new colours.
function LibriMela:onColorRenderingUpdate()
    UIManager:nextTick(function()
        pcall(function() require("librimela/standalone/glue").refreshCurrent() end)
    end)
end

-- The core "Auto warmth and night mode" plugin switches night mode by calling
-- DeviceListener:onSetNightMode() directly (no SetNightMode event reaches us),
-- then broadcasts AutoNightModeActivated - at every warmth step, so we only
-- re-render when the night state really differs from the one we painted.
function LibriMela:onAutoNightModeActivated()
    if not Themes.isCre(self.ui) or self.ui.appearance ~= nil then return end
    UIManager:nextTick(function()
        local Screen = require("device").screen
        if (Screen.night_mode and true or false) ~= (self.ui._abx_night and true or false) then
            Themes.refresh(self.ui)
        end
    end)
end

--- 4.10.28: colours set by hand in a book (Dithering, Saturation, «Colori pieni»
-- or «Colori normali») win over «Correzione colori» for that book. KOReader sends
-- SaturationUpdate with no_notification when it opens a document: not a choice.
function LibriMela:onHWDitheringUpdate()
    if self.ui and self.ui.document then ColorFix.noteChoice(self.ui) end
end

function LibriMela:onSaturationUpdate(_, no_notification)
    if not no_notification and self.ui and self.ui.document then ColorFix.noteChoice(self.ui) end
end

--- The cover or the data of a book were changed in KOReader: the covers kept for the
-- screens are read again (the new picture may have the same size).
function LibriMela:onInvalidateMetadataCache()
    pcall(function() require("librimela/standalone/data").forgetBookCovers() end)
end

function LibriMela:onFlushSettings()
    Settings.flush()
end

--------------------------------------------------------------------------
-- Dispatcher (gestures, profiles, hotkeys)
--------------------------------------------------------------------------

function LibriMela:onDispatcherRegisterActions()
    Dispatcher:registerAction("abx_open", {
        category = "none", event = "ABXOpen",
        title = "LibriMela: continua a leggere / pannello Aa",
        general = true,
    })
    Dispatcher:registerAction("abx_panel", {
        category = "none", event = "ABXShowPanel",
        title = "LibriMela: pannello Temi e impostazioni (Aa)",
        reader = true,
    })
    local ids, names = {}, {}
    for _, t in ipairs(Themes.LIST) do
        table.insert(ids, t.id)
        table.insert(names, t.name)
    end
    Dispatcher:registerAction("abx_set_theme", {
        category = "string", event = "ABXSetTheme",
        title = "LibriMela: tema di lettura",
        args = ids, toggle = names,
        reader = true,
    })
    Dispatcher:registerAction("abx_cycle_theme", {
        category = "none", event = "ABXCycleTheme",
        title = "LibriMela: tema successivo",
        reader = true,
    })
    Dispatcher:registerAction("librimela_controls", {
        category = "none", event = "LibriMelaControls",
        title = "LibriMela: controlli di lettura",
        reader = true,
    })
    Dispatcher:registerAction("librimela_menu", {
        category = "none", event = "LibriMelaMenu",
        title = "LibriMela: menu di lettura",
        reader = true,
    })
    Dispatcher:registerAction("librimela_home", {
        category = "none", event = "LibriMelaHome",
        title = "LibriMela: Home",
        general = true,
    })
    -- general: also from the library
    Dispatcher:registerAction("librimela_power", {
        category = "none", event = "LibriMelaPower",
        title = "LibriMela: spegni e altre azioni (⏻)",
        general = true, separator = true,
    })
end

--- One entry point for the "abx_open" gesture: in a book -> the "Aa" panel; in the library -> reopen
-- the last book read (Apple Books' "Continua a leggere").
function LibriMela:open()
    if self.ui.document then
        return self:onABXShowPanel()
    end
    local ok, ReadHistory = pcall(require, "readhistory")
    local last = ok and type(ReadHistory.hist) == "table" and ReadHistory.hist[1] and ReadHistory.hist[1].file
    if last and util.fileExists(last) then
        require("apps/reader/readerui"):showReader(last)
    else
        UIManager:show(InfoMessage:new{ text = "Nessun libro recente da riaprire.", timeout = 3 })
    end
    return true
end

function LibriMela:onABXOpen()
    return self:open()
end

function LibriMela:onABXShowPanel()
    if not Settings.isOn("enabled") then
        notify("LibriMela è disattivato.")
        return true
    end
    if not self.ui.document then return true end
    if self.path then require("librimela/ui").path = self.path end
    local Panel = require("librimela/panel")
    UIManager:show(Panel:new{ plugin = self })
    return true
end

function LibriMela:onABXSetTheme(id)
    -- 4.10.18 (review LM-core M1): the gestures are registered even when LibriMela is off
    if not Settings.isOn("enabled") then
        notify("LibriMela è disattivato.")
        return true
    end
    Themes.select(self, id)
    return true
end

function LibriMela:onABXCycleTheme()
    if not Settings.isOn("enabled") then
        notify("LibriMela è disattivato.")
        return true
    end
    local cur = Themes.current()
    local order = Themes.PANEL_ORDER
    local idx = 1
    for i, id in ipairs(order) do
        if id == cur.id then idx = i break end
    end
    local next_id = order[idx % #order + 1]
    if Themes.select(self, next_id) == false then return true end -- themes off: already said
    notify("Tema: " .. Themes.byId(next_id).name)
    return true
end

function LibriMela:repaint()
    if self.ui.view then UIManager:setDirty(self.ui.view.dialog or "all", "ui") end
end

function LibriMela:refreshFooter()
    local footer = self.ui.view and self.ui.view.footer
    if footer and footer.refreshFooter then
        footer:refreshFooter(true, true)
    end
end

-- The other parts of the class (librimela/plugin/)
require("librimela/plugin/updates")(LibriMela)
require("librimela/plugin/actions")(LibriMela)
require("librimela/plugin/menu")(LibriMela)
require("librimela/plugin/diagnostics")(LibriMela)

return LibriMela
