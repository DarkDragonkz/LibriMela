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

Modules other than settings/themes are loaded on first use (lazy), so the
file browser and comics only pay for what they use.

Nothing here modifies KOReader's code, the Kindle firmware, KUAL or the
jailbreak. Disabling the plugin (Tools > Plugin management) or deleting its
folder returns KOReader to its standard behaviour; "Ripristina tutto" also
puts back the few KOReader settings the plugin may have changed.

License: GPL-3.0-or-later (see LICENSE in the package).
--]]
local ConfirmBox = require("ui/widget/confirmbox")
local Device = require("device")
local Dispatcher = require("dispatcher")
local Event = require("ui/event")
local InfoMessage = require("ui/widget/infomessage")
local Notification = require("ui/widget/notification")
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

--- Module proxy: the real module is required on the first field access.
local function lazy(name)
    return setmetatable({}, { __index = function(_, k) return require(name)[k] end })
end
local Backup = lazy("librimela/backup")
local Comics = lazy("librimela/comics")
local Extras = lazy("librimela/extras")
local ColorFix = lazy("librimela/colorfix")
local Footer = lazy("librimela/footer")
local Header = lazy("librimela/header")
local HL = lazy("librimela/highlights")
local Library = lazy("librimela/library")
local Ribbon = lazy("librimela/ribbon")
local Sleep = lazy("librimela/sleepscreen")
local Typo = lazy("librimela/typography")
local Updater = lazy("librimela/updater")

local VERSION = "4.18.1"

local LibriMela = WidgetContainer:extend{
    name = "librimela",
    is_doc_only = false,
    version = VERSION, -- shown in «Altro» (D5)
}

local FIXED_EXT = { pdf = true, djvu = true, xps = true, oxps = true }

local function notify(text) UIManager:show(Notification:new{ text = text }) end
local function nextBook() notify("Valido dal prossimo libro aperto.") end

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

--------------------------------------------------------------------------
-- Updates from GitHub Releases (librimela/updater.lua)
--------------------------------------------------------------------------

--- Library start: at most once a day, only if Wi-Fi is ALREADY connected.
function LibriMela:autoCheckUpdates()
    if not Settings.isOn("auto_update_check") then return end
    local now = os.time()
    if now - (tonumber(Settings.read("last_update_check")) or 0) < Updater.CHECK_INTERVAL then return end
    local ok, NetworkMgr = pcall(require, "ui/network/manager")
    if not ok or type(NetworkMgr.isConnected) ~= "function" or not NetworkMgr:isConnected() then return end
    Settings.save("last_update_check", now)
    Settings.flush()
    -- 4.15.0 (A-6, NEXT_TASKS 7): in a subprocess, the interface keeps answering (before,
    -- up to 120 s of a slow network froze the Home); the offer comes when GitHub answers
    Updater.checkInBackground(self:updaterEnv(), VERSION, function(rel, info)
        self:noteUpdateCheck(rel, info)
        if rel and Settings.read("update_skipped") ~= rel.version then
            LibriMela.pending_offer = rel
            self:offerPending()
        end
    end)
end

--- 4.15.2 (revisione 4.15.1, problema 6): a book, Tascabile, a dialog or a toast opened
-- meanwhile: no dialog over it (4.15.1), and the offer is not lost until the next day.
-- It waits in this KOReader session: retried every OFFER_RETRY seconds while this
-- FileManager is the live one, and at the start of the next Home (after a book).
LibriMela.OFFER_RETRY = 15
LibriMela.OFFER_RETRY_MAX = 240 -- an hour; then the next Home or Altro › Aggiornamenti
function LibriMela:offerPending(tries)
    local rel = LibriMela.pending_offer
    if type(rel) ~= "table" then return end
    -- skipped, installed or out of date meanwhile (Altro › Aggiornamenti): nothing to offer
    local pending = LibriMela.installed_pending
    if Settings.read("update_skipped") == rel.version or not Updater.newer(rel.version, VERSION)
        or (type(pending) == "string" and not Updater.newer(rel.version, pending)) then
        LibriMela.pending_offer = nil
        return
    end
    if self:updateOfferNow() then
        LibriMela.pending_offer = nil
        return self:offerUpdate(rel, true)
    end
    -- a book open: no timer while reading, the Home that follows it shows the offer
    local okR, ReaderUI = pcall(require, "apps/reader/readerui")
    if okR and type(ReaderUI) == "table" and ReaderUI.instance then return end
    tries = (tonumber(tries) or 0) + 1
    if tries > LibriMela.OFFER_RETRY_MAX or type(UIManager.scheduleIn) ~= "function" then return end
    UIManager:scheduleIn(LibriMela.OFFER_RETRY, function()
        -- a FileManager closed meanwhile (a book opened): the next Home takes it over
        if LibriMela._lm_live ~= self then return end
        pcall(self.offerPending, self, tries)
    end)
end

--- 4.15.1 (revisione 4.15.0, problema 4): the automatic offer appears only over a screen
-- of LibriMela (or KOReader's file manager in the native interface): never over an open
-- book (4.15.0), a window of Tascabile or another dialog, which the answer of a slow
-- network (up to 135 s) could otherwise interrupt. Without getTopmostVisibleWidget (an
-- older KOReader) only the book is checked, as in 4.15.0.
function LibriMela:updateOfferNow()
    local okR, ReaderUI = pcall(require, "apps/reader/readerui")
    if okR and type(ReaderUI) == "table" and ReaderUI.instance then return false end
    if type(UIManager.getTopmostVisibleWidget) ~= "function" then return true end
    local okT, top = pcall(UIManager.getTopmostVisibleWidget, UIManager)
    if not okT then return true end
    if top == nil then return false end
    local okG, Glue = pcall(require, "librimela/standalone/glue")
    local screen = okG and type(Glue) == "table" and type(Glue.current) == "function" and Glue.current() or nil
    if screen and top == screen then return true end
    return top == self.ui
end

--- 4.15.0 (A-6): seconds after the Home is shown before the daily check starts, so it
-- never delays the first drawing.
LibriMela.AUTO_CHECK_DELAY = 5

function LibriMela:updaterEnv()
    return self._updater_env or Updater.defaultEnv()
end

--- Remember the outcome of a check for the «Aggiornamenti» screen (4.2): latest
-- version seen, state, time, error. rel = release table | false (up to date) | nil (error).
function LibriMela:noteUpdateCheck(rel, info, now)
    local rec = { checked = now or os.time() }
    if rel then rec.state, rec.latest = "available", rel.version
    elseif rel == false then rec.state, rec.latest = "current", VERSION
    else rec.state, rec.error = "error", info and tostring(info) or nil end
    Settings.save("update_last", rec)
    Settings.flush()
    return rec
end

--- { installed, latest, state, checked, error } for the «Aggiornamenti» screen.
function LibriMela:updateStatus()
    local rec = Settings.read("update_last")
    local st = { installed = VERSION, state = "unknown",
        checked = tonumber(Settings.read("last_update_check")) }
    if type(rec) == "table" then
        st.checked = tonumber(rec.checked) or st.checked
        st.state, st.error = rec.state or "unknown", rec.error
        st.latest = rec.latest
        -- updated since that check (or the check found this very version): up to date
        if st.state == "available" and rec.latest and not Updater.newer(rec.latest, VERSION) then
            st.state, st.latest = "current", VERSION
        end
    end
    -- 4.14.7: installed in this session, KOReader not restarted yet
    local pending = LibriMela.installed_pending
    if type(pending) == "string" and Updater.newer(pending, VERSION) then
        st.state, st.latest, st.error = "restart", pending, nil
    end
    return st
end

--- Menu: check now (asks to switch Wi-Fi on if needed, KOReader's own dialog).
-- `done` (optional): called after the check, e.g. to redraw the «Aggiornamenti» screen.
-- `o.install` (S-09): the row already said «Aggiorna»: install without asking again.
function LibriMela:checkUpdatesNow(done, o)
    local run = function()
        -- 4.17.0 (X-2): the request runs in a subprocess (before, KOReader stood still until
        -- GitHub answered) and the wait says so, with «Annulla»
        local ButtonDialog = require("ui/widget/buttondialog")
        local wait
        wait = ButtonDialog:new{
            title = "Controllo degli aggiornamenti…\nIn attesa di GitHub", title_align = "center", dismissable = false,
            buttons = { { { text = "Annulla", callback = function()
                Updater.cancelCheck()
                UIManager:close(wait)
            end } } },
        }
        UIManager:show(wait)
        -- the daily check may be running: this one, asked by hand, takes its place
        Updater.cancelCheck()
        Updater.checkInBackground(self:updaterEnv(), VERSION, function(rel, info)
            UIManager:close(wait)
            Settings.save("last_update_check", os.time())
            self:noteUpdateCheck(rel, info)
            if type(done) == "function" then pcall(done) end
            if rel and type(o) == "table" and o.install then
                self:installUpdate(rel)
            elseif rel then
                self:offerUpdate(rel, false)
            elseif rel == false then
                UIManager:show(InfoMessage:new{ text = "LibriMela è aggiornato: versione " .. VERSION .. "." })
            else
                UIManager:show(InfoMessage:new{ text = "Controllo non riuscito.\n" .. tostring(info) })
            end
        end)
    end
    local ok, NetworkMgr = pcall(require, "ui/network/manager")
    if ok and type(NetworkMgr.runWhenOnline) == "function" then
        NetworkMgr:runWhenOnline(run)
    else
        run()
    end
end

function LibriMela:offerUpdate(rel, automatic)
    local notes = Updater.excerpt(rel.notes)
    UIManager:show(ConfirmBox:new{
        text = "LibriMela " .. rel.version .. " è disponibile (hai la " .. VERSION .. ").\n\n"
            .. (notes ~= "" and (notes .. "\n\n") or "")
            .. "Scaricare e installare ora? Impostazioni, libri, note e avanzamento non vengono toccati.",
        ok_text = "Aggiorna",
        cancel_text = automatic and "Non ora" or "Annulla",
        ok_callback = function() self:installUpdate(rel) end,
        -- S-11 (14/12/2026): «Non ora» only postpones (the automatic check is once a day);
        -- not offering that version again is a button of its own
        other_buttons = automatic and { { { text = "Salta questa versione", callback = function()
            Settings.save("update_skipped", rel.version) -- «Controlla» still finds it
            Settings.flush()
        end } } } or nil,
    })
end

function LibriMela:installUpdate(rel)
    local msg = InfoMessage:new{ text = "Download di LibriMela " .. rel.version .. "…" }
    UIManager:show(msg)
    if UIManager.forceRePaint then UIManager:forceRePaint() end
    -- every module is loaded before the folder is swapped, so that this session keeps
    -- running the version it started with until the restart. 4.10.21 (review LM-core B8):
    -- no fixed list to fall back on (it had fallen behind): if the plugin's own files
    -- cannot be listed, the update stops here, before downloading
    local okl, lfs = pcall(require, "libs/libkoreader-lfs")
    local names, incomplete = {}, false
    if okl and type(lfs) == "table" and lfs.dir then
        names, incomplete = LibriMela.moduleNames(self.path .. "/librimela", lfs)
    end
    if #names == 0 or incomplete then -- 4.10.22: a partial list would mix two versions too
        UIManager:close(msg)
        logger.warn("LibriMela: update stopped, the plugin's files could not be listed in", self.path)
        UIManager:show(InfoMessage:new{ text = "Aggiornamento non installato.\nLibriMela non riesce a leggere i propri file: riavvia KOReader e riprova." })
        return false
    end
    for _, m in ipairs(names) do pcall(require, "librimela/" .. m) end
    local env = self:updaterEnv()
    local ok, err, note
    local zip
    -- 4.10.6: an unexpected error stays a message, it never takes KOReader down
    local pok, perr = pcall(function()
        zip, err = Updater.download(env, rel)
        if zip then ok, note = Updater.install(env, zip, rel, self.path); if not ok then err = note; note = nil end end
    end)
    if not pok then ok, err = nil, "Errore imprevisto: " .. tostring(perr) end
    UIManager:close(msg)
    if not ok then
        UIManager:show(InfoMessage:new{ text = "Aggiornamento non installato.\n" .. tostring(err) })
        return false
    end
    Settings.save("update_skipped", nil)
    Settings.flush()
    -- 4.14.7: «Aggiornamenti» offers «Riavvia» until the restart (not «Aggiorna» again)
    LibriMela.installed_pending = rel.version
    UIManager:show(ConfirmBox:new{
        text = "LibriMela aggiornato alla versione " .. rel.version .. " (SHA-256 verificato)."
            .. (note and ("\n" .. note) or "") .. "\nRiavviare KOReader ora per usarla?",
        ok_text = "Riavvia",
        cancel_text = "Più tardi",
        ok_callback = function()
            -- 4.15.0: KOReader's «Restart» path, an open book is closed and saved first
            require("librimela/standalone/update_center").restart()
        end,
    })
    return true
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

--------------------------------------------------------------------------
-- Helpers used by the menu and the panel
--------------------------------------------------------------------------

function LibriMela:showProfiles()
    local ButtonDialog = require("ui/widget/buttondialog")
    local dialog
    local buttons = {}
    for _, p in ipairs(Typo.PROFILES) do
        table.insert(buttons, {
            {
                text = p.name .. " · " .. p.font .. " " .. p.font_size,
                callback = function()
                    UIManager:close(dialog)
                    Typo.applyProfile(self, p, false)
                end,
                hold_callback = function()
                    UIManager:close(dialog)
                    self:confirmProfileDefault(p)
                end,
            },
        })
    end
    table.insert(buttons, {{
        text = "Tieni premuto un profilo per usarlo come predefinito",
        enabled = false,
    }})
    dialog = ButtonDialog:new{
        title = "Profili tipografici",
        title_align = "center",
        buttons = buttons,
    }
    UIManager:show(dialog)
end

function LibriMela:confirmProfileDefault(p)
    UIManager:show(ConfirmBox:new{
        text = "Usare «" .. p.name .. "» come impostazione predefinita per tutti i libri nuovi?\n\n"
            .. "I valori attuali vengono salvati e si possono ripristinare da LibriMela > Avanzate > Backup e ripristino.",
        ok_text = "Imposta",
        ok_callback = function() Typo.applyProfile(self, p, true) end,
    })
end

-- Gesture presets (Dispatcher action ids: ours + KOReader's native "toc").
LibriMela.GESTURES = {
    panel = { zone = "tap_right_bottom_corner", action = "abx_panel", where = "in basso a destra", what = "Temi e impostazioni (Aa)" },
    toc   = { zone = "tap_top_left_corner",     action = "toc",       where = "in alto a sinistra", what = "Indice" },
}

--- Assign one or more gesture presets. `confirmed` skips the "replace?" box
--- (used by the recommended setup, where the user already accepted the list).
function LibriMela:assignGestures(keys, confirmed)
    local g = self.ui.gestures
    if not (g and g.data and g.data.gesture_reader) then
        UIManager:show(InfoMessage:new{ text = "Plugin Gesti non disponibile. Assegna le azioni «LibriMela: pannello…» e «Indice» da Impostazioni > Tocchi e gesti." })
        return
    end
    local list, busy = {}, {}
    for _, k in ipairs(keys) do
        local p = LibriMela.GESTURES[k]
        table.insert(list, p)
        local cur = g.data.gesture_reader[p.zone]
        if type(cur) == "table" and next(cur) ~= nil and not cur[p.action] then
            table.insert(busy, "l'angolo " .. p.where)
        end
    end
    local function doAssign()
        -- fresh copy of gestures.lua first; without it nothing is changed
        if not Backup.fileBackup(true) then
            UIManager:show(InfoMessage:new{ text = "Copia di sicurezza delle impostazioni non riuscita: gli angoli non sono stati assegnati." })
            return
        end
        local done = {}
        -- 4.10.15 (LM-core M5): what each corner did before (false = nothing), so
        -- «Ripristina tutto» can give it back. A corner already holding LibriMela's
        -- action keeps the value saved then; any other action is the user's latest
        -- choice and becomes the one to give back (review of 4.10.15, B2)
        local before = Settings.read("gestures_before")
        if type(before) ~= "table" then before = {} end
        for _, p in ipairs(list) do
            local cur = g.data.gesture_reader[p.zone]
            if not (type(cur) == "table" and cur[p.action]) then
                if type(cur) == "table" and next(cur) ~= nil then
                    local copy = {}
                    for k, v in pairs(cur) do copy[k] = v end
                    before[p.zone] = copy
                else
                    before[p.zone] = false
                end
            end
        end
        Settings.save("gestures_before", next(before) and before or nil)
        Settings.flush()
        for _, p in ipairs(list) do
            g.data.gesture_reader[p.zone] = { [p.action] = true }
            table.insert(done, "angolo " .. p.where .. " = " .. p.what)
        end
        g.updated = true
        if g.settings and g.settings.flush then g.settings:flush() end
        UIManager:show(ConfirmBox:new{
            text = "Gesti assegnati:\n• " .. table.concat(done, "\n• ") .. "\nRiavviare KOReader per attivarli?",
            ok_text = "Riavvia",
            cancel_text = "Più tardi",
            ok_callback = function() UIManager:askForRestart() end,
        })
    end
    if #busy > 0 and not confirmed then
        UIManager:show(ConfirmBox:new{
            text = "Hanno già un'azione: " .. table.concat(busy, ", ") .. ". Sostituirla?\n(Il file gestures.lua viene salvato prima.)",
            ok_text = "Sostituisci",
            ok_callback = doAssign,
        })
    else
        doAssign()
    end
end

function LibriMela:assignGesture()
    self:assignGestures({ "panel" })
end

--- «Ripristina tutto»: the corners still holding LibriMela's action get back what they
-- did before (a corner the user changed again afterwards is left alone).
--- true = given back; nil = LibriMela changed no corner (nothing to give back); false =
-- the copy is there but the Gestures plugin is not, so the corners did not come back
-- and the copy stays for a later try (4.10.22, review of 4.10.19-21, problem 1).
function LibriMela:restoreGestures()
    local before = Settings.read("gestures_before")
    if type(before) ~= "table" then return nil end
    local g = self.ui and self.ui.gestures
    if not (g and g.data and g.data.gesture_reader) then return false end
    local ours = {}
    for _, p in pairs(LibriMela.GESTURES) do ours[p.zone] = p.action end
    for zone, prev in pairs(before) do
        local cur = g.data.gesture_reader[zone]
        local action = ours[zone]
        local n = 0
        if type(cur) == "table" then for _ in pairs(cur) do n = n + 1 end end
        if action and type(cur) == "table" and cur[action] and n == 1 then
            g.data.gesture_reader[zone] = prev or nil
        end
    end
    g.updated = true
    if g.settings and g.settings.flush then g.settings:flush() end
    Settings.save("gestures_before", nil)
    Settings.flush()
    return true
end

--- LM-007a: the first-start text, for the 4.x interface (pure, tested).
--- 4.10.18 (review LM-core B4): backed_up == false (the first copy failed, e.g. disk
--- full) says so instead of "copy saved".
function LibriMela.welcomeText(version, backed_up, home)
    local copy = backed_up == false
        and "La copia delle tue impostazioni non è riuscita: puoi rifarla da Avanzate › Backup e ripristino."
        or "Una copia delle tue impostazioni è stata salvata in koreader/settings/librimela_backup/."
    return "LibriMela " .. tostring(version) .. " installato.\n\n"
        .. (home and "• " .. require("librimela/firstrun").homeText(home) .. "\n" or "")
        .. "• La Home di LibriMela: menu in alto › scheda Impostazioni › LibriMela › Home e interfaccia › «Home LibriMela». Lì c'è anche «Avvia KOReader nella Home».\n"
        .. "• Nel libro: tocca in alto per il menu (la scheda «Libro» ha luce, Wi-Fi e notte); scorri dal basso per «Testo e pagina».\n"
        .. "• Per tema, barra di stato e gesti in un colpo: nel libro, menu in alto › scheda Testo › LibriMela › «Configurazione consigliata».\n\n"
        .. copy
end

function LibriMela:showWelcome(after)
    local home = Settings.read("home_created")
    Settings.save("home_created", nil)
    Settings.save("welcome_shown", true)
    Settings.flush()
    UIManager:show(InfoMessage:new{
        text = LibriMela.welcomeText(VERSION, Settings.read("file_backup_done") ~= nil, home),
        dismiss_callback = after and function() UIManager:nextTick(after) end,
    })
end

--- L-7: after an update, the home folder LibriMela has just set (a new installation reads
--- it in the welcome).
function LibriMela:showHomeNotice()
    local home = Settings.read("home_created")
    if not home then return end
    Settings.save("home_created", nil)
    Settings.flush()
    UIManager:show(InfoMessage:new{ text = require("librimela/firstrun").homeText(home) })
end

--- One tap setup (reader only): status bar + palette + gesture + theme.
function LibriMela:recommendedSetup()
    UIManager:show(ConfirmBox:new{
        text = "Configurazione consigliata:\n• tema Rilassante (pagina bianca, luce calda)\n• barra di stato «LibriMela»\n• colori delle evidenziazioni per E-Ink\n• profilo tipografico Classico per questo libro\n• gesti: angolo in basso a destra = Temi e impostazioni (Aa), angolo in alto a sinistra = Indice (al posto di «sfoglia pagine»)\n• salvaschermo: copertina del libro, senza scritta\n• profilo schermo Bilanciato e scheda di fine libro\n• menu in font Inter\n\nTutto è reversibile da Avanzate > Backup e ripristino.",
        ok_text = "Applica",
        ok_callback = function()
            Themes.select(self, "rilassante")
            Footer.applyPreset(self)
            HL.applyPalette("eink")
            local p = Typo.profileById("classic")
            if p then Typo.applyProfile(self, p, false) end
            Sleep.applyCover("black")
            Extras.applyEinkProfile()
            Extras.applyBookStatusAtEnd()
            Extras.applyInterUi(false) -- the gesture step below asks for the restart
            self:assignGestures({ "panel", "toc" }, true)
        end,
    })
end

function LibriMela:restoreEverything()
    UIManager:show(ConfirmBox:new{
        text = "Ripristinare le impostazioni originali di KOReader modificate dal plugin (profilo predefinito, evidenziazioni, barra di stato, griglia, angoli dei gesti) e disattivare il plugin?\n\n"
            .. "Libri, avanzamento, note, segnalibri e statistiche non vengono toccati.",
        ok_text = "Ripristina",
        ok_callback = function()
            if self.ui.view and self.ui.view.footer then Footer.restorePreset(self) end
            -- palette first: in place, in the table ReaderHighlight uses; it consumes its copy
            local palette = HL.restorePalette()
            -- 4.10.20 (review of block A, problem 2): each part that does not come back is
            -- logged and named in the window, which then says nothing of «completato»
            local failed = {}
            -- 4.10.22: `false` without an error (the Cover Browser or Gestures plugin is off,
            -- the copy stays) is «non tornato» as well; nil means there was nothing to restore
            -- 4.10.30 (review of 4.10.28, B5): a third value is the reason (a damaged copy),
            -- named next to the part; the second value of the grid lists the keys left
            local function try(label, fn, ...)
                local ok, r, extra, why = pcall(fn, ...)
                if not ok or r == false then
                    logger.warn("LibriMela: «Ripristina tutto»:", label, "not restored:",
                        ok and (why or "its plugin is off") or r)
                    table.insert(failed, (ok and type(why) == "string") and (label .. " (" .. why .. ")") or label)
                end
                return ok and r, extra
            end
            try("luce calda", Themes.applyWarmth, {}) -- give back the warmth saved by Rilassante
            try("angoli dei gesti", self.restoreGestures, self) -- the corners of «Configurazione consigliata»
            local groups = Backup.restoreAll()
            if palette then table.insert(groups, "highlights") end
            local grid_ok, grid_kept = try("griglia della libreria", Library.restoreCoverGrid, self, true) -- quiet: the window below says it all
            Settings.save("enabled", false)
            Settings.flush()
            local head = #failed == 0
                and ("Ripristino completato (" .. #groups .. " gruppi di impostazioni).")
                or ("Ripristino non completo, non tornati: " .. table.concat(failed, ", ")
                    .. ". Il resto è tornato (" .. #groups .. " gruppi di impostazioni).")
            if grid_ok == true and type(grid_kept) == "table" and #grid_kept > 0 then
                local names = {}
                for _, k in ipairs(grid_kept) do names[#names + 1] = Library.KEY_NAMES[k] or k end
                head = head .. "\nGriglia: lasciate come sono ora, perché non avevano più il valore della griglia: "
                    .. table.concat(names, ", ") .. "."
            end
            UIManager:show(ConfirmBox:new{
                text = head .. "\nIl plugin è ora disattivato. Riavviare KOReader?",
                ok_text = "Riavvia",
                cancel_text = "Più tardi",
                ok_callback = function() UIManager:askForRestart() end,
            })
        end,
    })
end

--------------------------------------------------------------------------
-- Menu
--   reader:  Indice · Temi e impostazioni (Aa) · Configurazione consigliata
--            Tema · Tipografia · Barra di stato e intestazione · Evidenziazioni
--            Fumetti e manga · Schermo · Salvaschermo e libreria · Accortezze · Avanzate
--   library: Tema · Fumetti e manga · Schermo · Salvaschermo e libreria · Accortezze · Avanzate
--------------------------------------------------------------------------

function LibriMela:addToMainMenu(menu_items)
    menu_items.librimela = {
        text = "LibriMela",
        librimela_settings = true, -- L-5: found by Nav.openLibriMelaSettings
        -- fallback placement if the menu order could not be extended
        sorting_hint = self.ui.document and "typeset" or "setting",
        sub_item_table_func = function() return self:buildMenu() end,
    }
end

local function featureToggle(label, key, after, help)
    return {
        text = label,
        help_text = help,
        checked_func = function() return Settings.isOn(key) end,
        callback = function()
            Settings.toggle(key)
            Settings.flush()
            if after then after() end
        end,
    }
end

function LibriMela:themeMenu()
    local items = {}
    for _, t in ipairs(Themes.LIST) do
        table.insert(items, {
            text_func = function() return t.name .. (Themes.isCustomized(t.id) and "  *" or "") end,
            radio = true,
            checked_func = function() return Themes.currentId() == t.id end,
            callback = function() Themes.select(self, t.id) end,
            separator = (t.id == "focalizzato"),
        })
    end
    local Screen = Device.screen
    table.insert(items, {
        text = "Aspetto: notte (☾)",
        checked_func = function() return Screen.night_mode and true or false end,
        callback = function() Themes.setAppearance(self, not Screen.night_mode) end,
        help_text = "Ogni tema ha un aspetto di giorno e uno di notte, come su iPhone. Di notte anche menu e finestre diventano scuri.",
    })
    table.insert(items, {
        text = "Personalizza tema…",
        enabled_func = function() return Themes.isCre(self.ui) end,
        callback = function()
            require("librimela/ui").path = self.path
            local Personalize = require("librimela/personalize")
            UIManager:show(Personalize:new{ plugin = self, theme_id = Themes.currentId() })
        end,
        separator = true,
    })
    local levels = {}
    for i = 1, 5 do
        table.insert(levels, {
            text = ({ "1 · appena calda", "2 · leggera", "3 · consigliata", "4 · calda", "5 · molto calda" })[i]
                .. "  (calore " .. Themes.WARMTH_LEVELS[i] .. ")",
            radio = true,
            checked_func = function() return (tonumber(Settings.read("sepia_level")) or 3) == i end,
            callback = function() Themes.setSepiaLevel(self, i) end,
        })
    end
    table.insert(levels, {
        text = "Rilassante regola la luce calda",
        checked_func = function() return Settings.isOn("sepia_warm_light") end,
        callback = function() Themes.setWarmLight(not Settings.isOn("sepia_warm_light")) end,
        help_text = "Su Kindle Colorsoft una pagina colorata lampeggia a ogni cambio pagina: Rilassante tiene la pagina bianca e usa la luce frontale calda. Scegliendo un altro tema, o spegnendo questa opzione, torna il calore che avevi prima.",
        separator = true,
    })
    table.insert(items, { text = "Calore di Rilassante (luce frontale)", sub_item_table = levels })
    local function scope(label, value)
        return {
            text = label,
            radio = true,
            checked_func = function() return (Settings.read("text_color_scope") == "all") == (value == "all") end,
            callback = function() Settings.save("text_color_scope", value); Settings.flush(); Themes.refresh(self.ui) end,
        }
    end
    table.insert(items, {
        text = "Colore del testo",
        sub_item_table = {
            scope("Solo testo principale (rispetta i colori del libro)", "body"),
            scope("Ovunque (come Apple Books)", "all"),
        },
    })
    return items
end

function LibriMela:typographyMenu()
    local blocks = {}
    for _, b in ipairs(Typo.BLOCKS) do
        table.insert(blocks, featureToggle(b.name, b.key, function()
            if self.ui.styletweak then self.ui.styletweak:updateCssText(true) end
        end))
    end
    return {
        { text = "Profili tipografici…", callback = function() self:showProfiles() end },
        { text = "Blocchi CSS editoriali", sub_item_table = blocks },
        { text = "Sillabazione italiana per questo libro", callback = function() Typo.setItalianHyphenation(self) end },
    }
end

function LibriMela:barsMenu()
    return {
        { text = "Attiva barra di stato «LibriMela»", callback = function() Footer.applyPreset(self) end },
        {
            text = "Stile: pagine alla fine del capitolo · X di Y",
            radio = true,
            checked_func = function() return Footer.style() == "full" end,
            callback = function() Settings.save("footer_style", "full"); Settings.flush(); self:refreshFooter() end,
        },
        {
            text = "Stile iOS: solo il numero di pagina",
            radio = true,
            checked_func = function() return Footer.style() == "page" end,
            callback = function() Settings.save("footer_style", "page"); Settings.flush(); self:refreshFooter() end,
            help_text = "Come Apple Books a controlli nascosti: in basso solo il numero di pagina. Le pagine rimanenti nel capitolo e «X di Y» compaiono con un tocco al centro. È lo stile predefinito se il tocco al centro è attivo.",
            separator = true,
        },
        featureToggle("Mostra pagine alla fine del capitolo", "footer_show_time", function() self:refreshFooter() end),
        featureToggle("Mostra «pagina X di Y»", "footer_show_page", function() self:refreshFooter() end),
        { text = "Ripristina barra di stato precedente", callback = function() Footer.restorePreset(self) end, separator = true },
        featureToggle("Intestazione in alto (come Apple Books)", "feature_header", function()
            Header.ensureRoom(self, true)
            self:repaint()
        end),
        self:headerModeItem("Titolo del libro · Capitolo", "book_chapter"),
        self:headerModeItem("Solo titolo del libro", "book"),
        self:headerModeItem("Solo capitolo", "chapter"),
        featureToggle("Nascondi sulla prima pagina del capitolo", "header_hide_chapter_start", function() self:repaint() end),
    }
end

function LibriMela:highlightsMenu()
    return {
        { text = "Colori ottimizzati E-Ink (Colorsoft)", callback = function() HL.applyPalette("eink") end },
        { text = "Colori fedeli ad Apple Books (tenui)", callback = function() HL.applyPalette("apple") end },
        { text = "Ripristina colori originali KOReader", callback = function() HL.restorePalette() end, separator = true },
        featureToggle("Ordine del menu di selezione come Apple Books", "feature_selection_menu", nextBook),
    }
end

function LibriMela:comicsMenu()
    local in_comic = self.ui.document ~= nil and Comics.isPaging(self.ui)
    return {
        {
            text = "Opzioni di questo fumetto (Temi e impostazioni, Aa)",
            enabled_func = function() return in_comic end,
            callback = function() self:onABXShowPanel() end,
            separator = true,
        },
        featureToggle("Colori reali in modalità notte", "feature_comic_guard", nextBook,
            "Con un tema notte, fumetti, manga e immagini non vengono invertiti: restano a colori reali mentre i menu restano scuri. Usa l'opzione nativa di KOReader «Inverti documento», che puoi cambiare per ogni fumetto dal menu in basso (o dal pannello «Temi e impostazioni» (Aa))."),
        featureToggle("Colori reali anche per PDF e DjVu", "protect_pdf", nextBook),
        {
            text = "Nascondi la barra di stato (manga a tutto schermo)",
            help_text = "Solo per fumetti e manga (CBZ, CBR, immagini): la tavola usa tutta l'altezza dello schermo. Nei libri la barra di stato resta come l'hai impostata. Si cambia anche da «Temi e impostazioni» (Aa) del fumetto.",
            checked_func = function() return Comics.footerHidden() end,
            callback = function()
                local hide = not Comics.footerHidden()
                if in_comic and Comics.isComicFile(self.ui) then
                    Comics.setFooterHidden(self.ui, hide)
                else
                    Settings.save("comic_footer", hide and "hide" or "show")
                    Settings.flush()
                end
            end,
        },
        featureToggle("Dithering hardware: refresh completo a ogni pagina", "comic_color_refresh", nil,
            "Su Kindle Colorsoft: con il Dithering hardware di KOReader attivo nel fumetto (Tutte le impostazioni…) ogni pagina nuova (e ogni riquadro nuovo con lo zoom «Larghezza») viene ridisegnata con il waveform a colori Kaleido, con un breve lampo, con qualsiasi profilo schermo. Con «Correzione colori» da Media vale lo stesso, ma solo per le pagine che hanno colore. Spento: niente lampo (nemmeno quello di KOReader), il waveform a colori resta nei refresh normali. Manga in bianco e nero: lascia il Dithering spento e non lampeggia."),
    }
end

--- 4.10.28: «Correzione colori» (librimela/colorfix), only on a colour screen.
LibriMela.COLOR_FIX_HELP = {
    off = "Nessuna correzione: colori come li disegna KOReader.",
    light = "Colori un po' più vivi (saturazione 1.2) nelle pagine a colori di fumetti e PDF e nelle copertine di LibriMela. Nessun lampo in più.",
    medium = "Saturazione 1.35 e waveform a colori Kaleido, solo sulle pagine che hanno colore: nei fumetti e nei PDF un breve lampo ogni volta che arrivi su una pagina (o un riquadro) a colori, nessuno sulle pagine in bianco e nero. Nel dubbio una pagina è in bianco e nero: la carta ingiallita, seppia, azzurrina o rosata delle scansioni, anche con i bordi bianchi, non fa lampi; una pagina con un solo colore chiaro (un fondo pastello) può restare grigia. Per un libro riconosciuto male: «Questo libro» (a colori / bianco e nero). Nei libri il refresh a colori vale solo per le immagini a colori.",
    strong = "Saturazione 1.5, e in più le schermate con copertine (Libreria, Cronologia, elenchi) si ridisegnano a colori quando ne cambi pagina (un lampo). Con troppa saturazione il contrasto cala.",
}

-- 4.10.34 (review of 4.10.33, the user's choice): «Questo libro», in a comic or PDF open
-- and with a level on: automatico / a colori / bianco e nero, kept in the book's settings.
LibriMela.COLOR_BOOK = {
    { id = "auto", name = "automatico", text = "Automatico" },
    { id = "color", name = "a colori", text = "A colori" },
    { id = "grey", name = "bianco e nero", text = "Bianco e nero" },
}

--- «Correzione colori»: a level for all books (the menu below and, S-02, the comic's Aa panel).
function LibriMela:setColorFix(id)
    Settings.save(ColorFix.KEY, id)
    Settings.flush()
    -- 4.10.29 (review of 4.10.28, M3): an open book is drawn again with the new level
    if self.ui and self.ui.document and self.ui.dialog then UIManager:setDirty(self.ui.dialog, "partial") end
    -- an open guest (Tascabile) redraws with the new level, as for the tokens
    pcall(function() require("librimela/integration/ui")._hostChanged() end)
end

--- «Questo libro» (menu and Aa panel): colours set by hand are given back to LibriMela
-- (4.10.35, D2), then the choice is saved for the book and the page drawn again.
function LibriMela:setColorBook(id)
    local ui = self.ui
    if ColorFix.handChosen(ui) then ColorFix.giveBack(ui) end
    if ColorFix.setBookMode(ui, id) and ui.dialog then UIManager:setDirty(ui.dialog, "partial") end
end

function LibriMela:colorBookMenu()
    local ui = self.ui
    local sub = {}
    for _, b in ipairs(LibriMela.COLOR_BOOK) do
        table.insert(sub, {
            text = b.text,
            radio = true,
            -- 4.10.35 (review of 4.10.34, D2): with colours set by hand in KOReader none is
            -- ticked, and choosing one gives the book back to LibriMela
            checked_func = function() return not ColorFix.handChosen(ui) and ColorFix.bookMode(ui) == b.id end,
            callback = function() self:setColorBook(b.id) end,
        })
    end
    return {
        text_func = function()
            if ColorFix.handChosen(ui) then return "Questo libro: colori scelti a mano" end
            local mode = ColorFix.bookMode(ui)
            for _, b in ipairs(LibriMela.COLOR_BOOK) do
                if b.id == mode then return "Questo libro: " .. b.name end
            end
            return "Questo libro"
        end,
        help_text = "Automatico: LibriMela riconosce le pagine a colori e, nel dubbio, le tratta come pagine in bianco e nero (una carta ingiallita, seppia, azzurrina o rosata, anche con i bordi bianchi, non fa lampi; i colori molto tenui possono restare grigi). A colori: la correzione vale per tutte le pagine di questo libro. Bianco e nero: per nessuna. La scelta resta salvata per questo libro. «Colori scelti a mano»: hai cambiato i colori di questo libro in KOReader (Saturazione o Dithering, in Tutte le impostazioni…) e LibriMela lo lascia com'è; scegliendo una delle tre voci lo ridai a LibriMela. Le stesse scelte sono nel pannello Aa del fumetto.",
        sub_item_table = sub,
    }
end

function LibriMela:colorFixMenu()
    local sub = {}
    local fill -- fills a list of the submenu (below)
    for _, l in ipairs(ColorFix.LEVELS) do
        table.insert(sub, {
            text = l.name .. (l.id == ColorFix.DEFAULT and "  (consigliato)" or ""),
            help_text = LibriMela.COLOR_FIX_HELP[l.id],
            radio = true,
            checked_func = function() return ColorFix.level() == l.id end,
            callback = function(touchmenu)
                -- 4.10.35 (review of 4.10.34, D3): the open list shows or hides «Questo libro»
                -- now (TouchMenu redraws its items after the callback of a radio item)
                local list = type(touchmenu) == "table" and touchmenu.item_table
                self:setColorFix(l.id)
                if type(list) == "table" and list._lm_colorfix then fill(list) end
            end,
        })
    end
    sub[#sub].separator = true
    table.insert(sub, {
        text = "Consiglio: la luce frontale",
        keep_menu_open = true,
        callback = function()
            UIManager:show(InfoMessage:new{ text = "La luce frontale calda spegne blu e verdi. Per vedere i colori com'erano pensati, abbassa il calore della luce mentre leggi fumetti o guardi copertine.\n\nI libri a cui hai già cambiato colori a mano («Colori pieni», «Colori normali», Dithering o Saturazione di KOReader) restano come li hai impostati. Solo «Colori normali» scelto prima della 4.10.28 non si riconosce, perché è il valore di partenza di KOReader: sceglilo di nuovo nel libro." })
        end,
    })
    -- 4.10.34: «Questo libro» only in a comic or PDF open, with a level other than Spenta
    fill = function(t)
        for i = #t, 1, -1 do t[i] = nil end
        for i = 1, #ColorFix.LEVELS do t[i] = sub[i] end
        if ColorFix.level() ~= "off" and self.ui and self.ui.paging and self.ui.document then
            local book = self:colorBookMenu()
            book.separator = true
            t[#t + 1] = book
        end
        t[#t + 1] = sub[#sub]
        return t
    end
    return {
        text_func = function()
            local p = ColorFix.LEVELS
            local name = ColorFix.level()
            for _, l in ipairs(p) do if l.id == name then name = l.name end end
            return "Correzione colori: " .. name
        end,
        help_text = "Per gli schermi a colori (Kindle Colorsoft). Vale per fumetti, PDF, copertine e, da «Media», per le immagini dei libri. I libri a cui hai già cambiato colori a mano restano come sono.",
        enabled_func = function() return require("librimela/ui").colorOn() end,
        sub_item_table_func = function() return fill({ _lm_colorfix = true }) end,
    }
end

function LibriMela:screenMenu()
    local t = {}
    for _, p in ipairs(Extras.SCREEN_PROFILES) do
        table.insert(t, {
            text = p.name .. (p.id == Extras.DEFAULT_SCREEN_PROFILE and "  (consigliato)" or ""),
            radio = true,
            checked_func = function() return Extras.currentScreenProfile() == p.id end,
            callback = function() Extras.applyScreenProfile(p.id) end,
        })
    end
    t[#t].separator = true
    table.insert(t, self:colorFixMenu())
    -- S-10 (14/12/2026): one switch for the two old opposite ones, «Libri: lampo a colori…»
    -- (kaleido_image_flash) and «Niente lampo a colori sulle immagini» (feature_calm_images),
    -- read together by extras.lua: its state comes from both, so saved values stay true
    local flash = featureToggle("Libri: lampo a colori sulle pagine con immagini", "kaleido_image_flash", nil,
        "Vale con «Correzione colori» Spenta o Leggera: spento, nei libri le pagine con immagini si aggiornano come le altre, senza il lampo azzurro/rosa del pannello Kaleido; acceso, colori delle immagini più saturi, con lampo colorato. Con «Correzione colori» Media (di partenza) o Forte le immagini dei libri usano già il refresh a colori. Per fumetti e manga vedi «Fumetti e manga».")
    flash.checked_func = function()
        return not (Settings.feature("calm_images") and not Settings.isOn("kaleido_image_flash"))
    end
    flash.callback = function()
        if flash.checked_func() then
            Settings.save("kaleido_image_flash", false)
            Settings.save("feature_calm_images", true)
        else
            Settings.save("kaleido_image_flash", true)
        end
        Settings.flush()
    end
    table.insert(t, flash)
    t[#t].separator = true
    table.insert(t, {
        text = "Perché lo schermo diventa nero?",
        keep_menu_open = true,
        callback = function()
            UIManager:show(InfoMessage:new{ text = "È il refresh completo dell'E-Ink: lo schermo si inverte un istante per cancellare i residui della pagina precedente (ghosting). KOReader lo fa ogni N pagine, ai cambi di capitolo e sulle pagine con immagini grandi. Più lampi = pagine più pulite; meno lampi = più residui grigi.\n\nSul Colorsoft le pagine con immagini possono usare il waveform a colori, il cui lampo passa per azzurro e rosa: lo decide «Correzione colori» (da Media in su le immagini dei libri lo usano).\n\nResidui grigi? Scorri in diagonale sullo schermo per un refresh completo manuale." })
        end,
    })
    return t
end

function LibriMela:sleepLibraryMenu()
    local in_reader = self.ui.document ~= nil
    local function cover(label, bg)
        return {
            text = label,
            radio = true,
            checked_func = function()
                return Sleep.isCover() and G_reader_settings:readSetting("screensaver_img_background") == bg
            end,
            callback = function() Sleep.applyCover(bg) end,
        }
    end
    local sleep_rows = {
        cover("Salvaschermo: copertina, sfondo nero", "black"),
        cover("Salvaschermo: copertina, sfondo bianco", "white"),
        { text = "Ripristina salvaschermo precedente", callback = function() Sleep.restore() end, separator = true },
    }
    local items = sleep_rows
    -- 4.10.27 (D89): the LibriMela grid is gone; the way back stays for whoever applied it
    table.insert(items, { text = "Ripristina griglia precedente", enabled_func = function() return not in_reader end,
        callback = function()
            -- 4.10.28 (review of 4.10.27, P2): a busy or damaged database must not crash
            -- the menu; the copy stays, a second try completes. 4.10.29 (review of 4.10.28,
            -- B6): the message names the likely cause without claiming it
            local ok, err = pcall(Library.restoreCoverGrid, self)
            if not ok then
                logger.warn("LibriMela: cover grid not restored:", err)
                UIManager:show(InfoMessage:new{ text = "Griglia non ripristinata: errore durante la scrittura (di solito il database di Cover Browser occupato; dettagli nel registro). Il backup resta: riprova tra poco." })
            end
        end })
    return items
end

function LibriMela:extrasMenu()
    local ui = self.ui
    return {
        {
            text = "Fine del libro: scheda di stato (letto, voto, nota)",
            checked_func = function() return Extras.isBookStatusAtEnd() end,
            callback = function() Extras.applyBookStatusAtEnd() end,
        },
        {
            text = "Tema notte automatico (tramonto/alba)",
            sub_item_table_func = function() return Extras.autoNightMenu(ui) end,
        },
        -- S-10: «Esporta evidenziazioni e note» is «Esporta annotazioni» in Indice e annotazioni
        {
            text = "Dizionario e Wikipedia in italiano",
            sub_item_table_func = function() return Extras.dictionaryMenu(ui) end,
        },
        {
            text = "Menu in font Inter (stile iOS)",
            checked_func = function() return Extras.isInterUi() end,
            callback = function()
                if Extras.isInterUi() then Extras.restoreInterUi() else Extras.applyInterUi() end
            end,
            separator = true,
        },
        {
            text = "Ripristina le accortezze",
            callback = function()
                local n = 0
                for _, g in ipairs({ "eink", "endofbook", "exporter", "wikipedia", "ui_font" }) do
                    if Backup.restoreGlobal(g) then n = n + 1 end
                end
                if UIManager.setRefreshRate then
                    UIManager:setRefreshRate(G_reader_settings:readSetting("full_refresh_count") or 6,
                        G_reader_settings:readSetting("night_full_refresh_count") or G_reader_settings:readSetting("full_refresh_count") or 6)
                end
                UIManager:show(InfoMessage:new{ text = n .. " gruppi di impostazioni ripristinati. Il font dei menu torna originale al prossimo riavvio." })
            end,
        },
    }
end

--- S-10 (14/12/2026): Avanzate › «Se qualcosa non va»: the switches that only serve when
-- something breaks (on by default), in one place. Before: in «Funzioni attive» and in
-- Home e interfaccia.
function LibriMela:spareMenu()
    local items = {
        featureToggle("LibriMela attivo", "enabled", function()
            if Settings.isOn("enabled") then Themes.enableNow(self.ui) else Themes.disableNow(self.ui) end
            notify("Riapri il libro per applicare tutto.")
        end),
        featureToggle("Temi di lettura", "feature_themes", function()
            if not Settings.feature("themes") then return Themes.disableNow(self.ui) end
            Themes.enableNow(self.ui)
            Themes.refresh(self.ui)
        end),
        featureToggle("CSS editoriale", "feature_typography_css", function()
            if self.ui.styletweak then self.ui.styletweak:updateCssText(true) end
        end),
    }
    items[#items].separator = true
    for _, it in ipairs(require("librimela/standalone/glue").spareItems()) do table.insert(items, it) end
    return items
end

--- S-10: the features one can want off. The duplicates of the other groups (header,
-- selection menu, comics at night, image flash) are gone: each setting has one entry.
function LibriMela:featuresMenu()
    return {
        featureToggle("Barra di stato LibriMela", "feature_footer", nextBook),
        featureToggle("Segnalibro a nastro", "feature_ribbon", nextBook),
        featureToggle("Tocco al centro: controlli di lettura (come iPhone)", "feature_center_controls", nil,
            "Un tocco al centro della pagina mostra le pagine rimanenti nel capitolo, ✕ per chiudere il libro e il menu ☰ (Indice, Segnalibri, Cerca, Temi, ⏻). Spento: il tocco al centro gira pagina come in KOReader."),
    }
end

function LibriMela:advancedMenu()
    local items = {}
    if self.ui.document then
        table.insert(items, { text = "Gesto: angolo in basso a destra = «Aa»", callback = function() self:assignGestures({ "panel" }) end })
        table.insert(items, { text = "Gesto: angolo in alto a sinistra = Indice", callback = function() self:assignGestures({ "toc" }) end, separator = true })
    end
    table.insert(items, {
        text = "Aggiornamenti",
        sub_item_table = {
            { text = "Controlla ora (installata: " .. VERSION .. ")", keep_menu_open = true, callback = function() self:checkUpdatesNow() end },
            featureToggle("Controlla da solo una volta al giorno (solo con Wi-Fi acceso)", "auto_update_check", nil,
                "Le nuove versioni arrivano dalle release di GitHub (DarkDragonkz/LibriMela). Il controllo non accende mai il Wi-Fi e l'installazione chiede sempre conferma. Il pacchetto viene verificato (SHA-256) e, se qualcosa va storto, resta la versione di prima. Vale anche per il controllo automatico di Tascabile E-Ink."),
        },
    })
    table.insert(items, { text = "Funzioni attive", sub_item_table_func = function() return self:featuresMenu() end })
    table.insert(items, { text = "Se qualcosa non va",
        help_text = "Interruttori che servono solo se qualcosa non funziona: spegnendoli tornano i menu e le finestre di KOReader com'erano, o si spegne una parte di LibriMela. Di solito restano tutti accesi.",
        sub_item_table_func = function() return self:spareMenu() end })
    table.insert(items, {
        text = "Backup e ripristino",
        sub_item_table = {
            { text = "Crea ora una copia delle impostazioni", callback = function()
                local ok, dest = Backup.fileBackup(true)
                UIManager:show(InfoMessage:new{ text = ok and ("Copia salvata in:\n" .. tostring(dest)) or "Copia non riuscita." })
            end },
            { text = "Ripristina tutto e disattiva il plugin…", callback = function() self:restoreEverything() end },
        },
        separator = true,
    })
    table.insert(items, { text = "Diagnostica schermo e colori", keep_menu_open = true, callback = function() self:showDiagnostics() end })
    table.insert(items, {
        text = "Informazioni",
        keep_menu_open = true,
        callback = function()
            UIManager:show(InfoMessage:new{
                text = "LibriMela " .. VERSION .. "\n"
                    .. "Ispirato ad Apple Books, non affiliato ad Apple Inc.\n"
                    .. "Nessun font o asset proprietario incluso.\n\n"
                    .. "Impostazioni: koreader/settings/librimela.lua\n"
                    .. "Backup: koreader/settings/librimela_backup/\n"
                    .. "Licenza: GPL-3.0-or-later",
            })
        end,
    })
    return items
end

function LibriMela:buildMenu()
    local in_reader = self.ui.document ~= nil
    local is_cre = Themes.isCre(self.ui)
    local enabled = function() return Settings.isOn("enabled") end
    local menu = {}
    local function add(item) table.insert(menu, item) end

    if in_reader then
        add({ text = "Indice", enabled_func = function() return self.ui.toc ~= nil end,
              callback = function() self.ui:handleEvent(Event:new("ShowToc")) end })
        add({ text = "Pannello Temi e impostazioni (Aa)", enabled_func = enabled,
              callback = function() self:onABXShowPanel() end, separator = not is_cre })
        if is_cre then
            add({ text = "Configurazione consigliata…", enabled_func = enabled,
                  callback = function() self:recommendedSetup() end, separator = true })
        end
    end
    add({ text = "Home e interfaccia", separator = true,
          sub_item_table_func = function() return require("librimela/standalone/glue").menu(self) end })
    add({ text = "Tema di lettura", enabled_func = enabled, sub_item_table_func = function() return self:themeMenu() end })
    if is_cre then
        add({ text = "Tipografia", sub_item_table_func = function() return self:typographyMenu() end })
        add({ text = "Barra di stato e intestazione", sub_item_table_func = function() return self:barsMenu() end })
    end
    if in_reader then
        add({ text = "Evidenziazioni e selezione", sub_item_table_func = function() return self:highlightsMenu() end })
    end
    add({ text = "Fumetti e manga", sub_item_table_func = function() return self:comicsMenu() end })
    add({ text = "Schermo e refresh", sub_item_table_func = function() return self:screenMenu() end })
    add({ text = "Salvaschermo e libreria", sub_item_table_func = function() return self:sleepLibraryMenu() end })
    add({ text = "Accortezze", sub_item_table_func = function() return self:extrasMenu() end, separator = true })
    add({ text = "Avanzate", sub_item_table_func = function() return self:advancedMenu() end })
    -- L-5 (4.16.0, UX interview 18/12/2026): at the bottom, the way to the other settings
    -- (the user did not know in which of the three a setting is)
    menu[#menu].separator = true
    for _, it in ipairs(require("librimela/standalone/nav").otherSettingsItems(self.ui)) do add(it) end
    return menu
end

function LibriMela:headerModeItem(label, mode)
    return {
        text = label,
        radio = true,
        checked_func = function() return Settings.read("header_mode") == mode end,
        callback = function()
            Settings.save("header_mode", mode)
            Settings.flush()
            self:repaint()
        end,
    }
end

function LibriMela:repaint()
    if self.ui.view then UIManager:setDirty(self.ui.view.dialog or "all", "ui") end
end

--- Diagnostica: the class hooks of the standalone interface, each installed or not
-- (none in the native interface: 4.10.7).
LibriMela.HOOK_MODULES = { "dialogs", "reader_tab", "touch_menu", "config_panel", "annotations",
    "goto_sheet", "selection", "dictionary", "book_search" }
function LibriMela.hookStatusLines()
    local parts = {}
    for _, m in ipairs(LibriMela.HOOK_MODULES) do
        local on = false
        local name = m == "config_panel" and "reader_tab" or m
        local ok, M = pcall(require, "librimela/" .. name)
        if ok and type(M) == "table" then
            local fn = m == "config_panel" and M.configInstalled or M.installed
            if type(fn) == "function" then
                local okI, r = pcall(fn)
                on = okI and r and true or false
            end
        end
        table.insert(parts, m .. " " .. (on and "sì" or "no"))
    end
    return {
        "Hook di classe (" .. (LibriMela.standaloneOn() and "Home di LibriMela" or "interfaccia nativa: nessuno previsto") .. "):",
        "  " .. table.concat(parts, " · "),
    }
end

--- What the device really does with refresh and colours (to read photos and
-- device reports correctly).
function LibriMela:showDiagnostics()
    local Screen = Device.screen
    local doc = self.ui.document
    local t = Themes.current()
    local bg, fg, link = Themes.documentColors(t)
    local vbg, vfg = Themes.visibleColors(t)
    local function yn(v) return v and "sì" or "no" end
    local function has(m) return Device[m] ~= nil and Device[m](Device) end
    local version = "?"
    pcall(function() version = require("version"):getCurrentRevision() end)
    local profile
    for _, p in ipairs(Extras.SCREEN_PROFILES) do
        if p.id == Extras.currentScreenProfile() then profile = p.name:match("^[^:]+") end
    end
    local lines = {
        "KOReader: " .. tostring(version),
        "Modello: " .. tostring(Device.model),
        "Schermo a colori: " .. yn(Screen.isColorScreen and Screen:isColorScreen())
            .. " · rendering a colori: " .. yn(Screen.isColorEnabled and Screen:isColorEnabled()),
        "Waveform a colori Kaleido: " .. yn(has("hasKaleidoWfm")) .. " · dithering hardware: " .. yn(has("canHWDither")),
        "Modalità notte: " .. yn(Screen.night_mode),
        "Ultimo avvio: " .. (function()
            local okR, Router = pcall(require, "librimela/standalone/router")
            return okR and Router.startText(Settings.read("last_start")) or "?"
        end)(),
    }
    for _, l in ipairs(LibriMela.hookStatusLines()) do table.insert(lines, l) end
    for _, l in ipairs({
        "",
        "Profilo schermo: " .. (profile or "personalizzato")
            .. " (refresh ogni " .. tostring(G_reader_settings:readSetting("full_refresh_count") or "?")
            .. ", notte " .. tostring(G_reader_settings:readSetting("night_full_refresh_count") or "?") .. ")",
        "Refresh sulle pagine con immagini (KOReader): " .. yn(G_reader_settings:nilOrTrue("refresh_on_pages_with_images")),
        "Libri: lampo a colori sulle immagini: " .. yn(Settings.isOn("kaleido_image_flash") or not Settings.feature("calm_images")),
        "Fumetti con colori pieni: refresh completo: " .. yn(Settings.isOn("comic_color_refresh")),
        "Correzione colori: " .. ColorFix.level() .. (ColorFix.active() and "" or " (schermo in grigi: spenta)"),
        "Colori delle evidenziazioni: " .. (HL.mode() == "native" and "nativi di KOReader (modificabili da KOReader)" or "in memoria (KOReader stabile)"),
        "",
    }) do table.insert(lines, l) end
    if doc and Comics.isPaging(self.ui) then
        table.insert(lines, "Documento a pagine (fumetto/PDF):")
        table.insert(lines, "  colori pieni (dithering): " .. yn(Comics.isFullColor(self.ui))
            .. " · colori reali in notte: " .. yn(Comics.nightColorsReal(self.ui)))
        table.insert(lines, "  lettura: " .. (Comics.isRtl(self.ui) and "destra → sinistra" or "sinistra → destra")
            .. " · contrasto " .. tostring(Comics.contrast(self.ui)))
    else
        table.insert(lines, "Pagina del libro a colori: " .. (doc and yn(doc.render_color) or "nessun libro aperto"))
        table.insert(lines, "Pagina neutra (sicura per il refresh): " .. yn(Themes.isNeutral(vbg)))
        table.insert(lines, "Tema: " .. t.name .. (t.warm and (" (calore livello " .. tostring(Settings.read("sepia_level")) .. ")") or ""))
        table.insert(lines, "Colori visibili: sfondo " .. vbg .. ", testo " .. vfg)
        table.insert(lines, "Inviati al libro: sfondo " .. bg .. ", testo " .. fg .. (link and (", link " .. link) or ""))
    end
    table.insert(lines, "Calore della luce frontale: " .. tostring(has("hasNaturalLight") and Device:getPowerDevice():frontlightWarmth() or "n/d"))
    if doc and doc.render_color == false then
        table.insert(lines, "")
        table.insert(lines, "La pagina è in scala di grigi: attiva Impostazioni > Schermo > Rendering a colori e riapri il documento.")
    end
    UIManager:show(InfoMessage:new{ text = table.concat(lines, "\n") })
end

function LibriMela:refreshFooter()
    local footer = self.ui.view and self.ui.view.footer
    if footer and footer.refreshFooter then
        footer:refreshFooter(true, true)
    end
end

return LibriMela
