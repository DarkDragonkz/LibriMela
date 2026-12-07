--[[
LibriMela 4 - glue between main.lua and the standalone interface.

Hooks (only in "standalone" mode and only when SimpleUI is not loaded, so the
two Homes never compete):
  * the house icon of the FileManager title bar (FileManager:onHome, an
    INSTANCE override: it disappears with that FileManager and the original is
    kept as fm._lm_orig_onHome) opens the LibriMela Home. Long-press on the
    icon keeps KOReader's folder menu.
Everything else uses public KOReader calls. See docs/development/ARCHITECTURE.md.
--]]
local UIManager = require("ui/uimanager")
local Router = require("librimela/standalone/router")
local Settings = require("librimela/settings")

local Glue = {}

local function notify(text)
    local Notification = require("ui/widget/notification")
    UIManager:show(Notification:new{ text = text })
end

function Glue.simpleUIActive(fm)
    return type(fm) == "table" and type(fm.simpleui) == "table"
end

--- Install (once per FileManager instance) the house-icon override.
function Glue.hookHomeIcon(plugin)
    local fm = plugin.ui
    if type(fm) ~= "table" then return false end
    if fm._lm_orig_onHome then
        -- still in a later plugin's chain after an unhook: switch it back on
        if fm._lm_home_on == false then fm._lm_home_on = true return true end
        return false
    end
    if type(fm.onHome) ~= "function" then return false end
    fm._lm_orig_onHome = fm.onHome
    -- D6.1: what was on the instance before (another plugin's override, or nothing =
    -- the class method), so unhookHomeIcon puts exactly that back
    fm._lm_prev_onHome = rawget(fm, "onHome") or false
    local orig = fm.onHome
    local wrapper = function(this, ...)
        if this._lm_home_on and Router.isStandalone() and not Glue.simpleUIActive(this) then
            Glue.openHome(plugin)
            return true
        end
        return orig(this, ...)
    end
    fm._lm_home_wrapper = wrapper
    fm._lm_home_on = true
    fm.onHome = wrapper
    return true
end

--- Remove the override (mode switched away from standalone). Puts back what was there
-- before (D6.1: until 4.1.2 always nil, which dropped another plugin's instance
-- override). If someone wrapped onHome after LibriMela, theirs stays in place and
-- LibriMela's wrapper, still in their chain, only passes the call on.
function Glue.unhookHomeIcon(plugin)
    local fm = plugin.ui
    if type(fm) ~= "table" or not fm._lm_orig_onHome then return false end
    if rawget(fm, "onHome") == fm._lm_home_wrapper then
        local prev = fm._lm_prev_onHome
        fm.onHome = prev or nil -- nil = back to FileManager.onHome through the metatable
        fm._lm_orig_onHome, fm._lm_prev_onHome, fm._lm_home_wrapper, fm._lm_home_on = nil, nil, nil, nil
    else
        -- a later override wraps ours: keep the chain, ours becomes a pass-through
        fm._lm_home_on = false
    end
    return true
end

Glue.SCREENS = { home = "librimela/standalone/home", library = "librimela/standalone/library",
    insights = "librimela/standalone/insights", more = "librimela/standalone/more",
    search = "librimela/standalone/search", updates = "librimela/standalone/updates",
    history = "librimela/standalone/history", booklist = "librimela/standalone/booklist" }

--- The LibriMela screen currently shown (at most one), or nil.
function Glue.current()
    local c = Glue._current
    if c and c._shown then return c end
    return nil
end

--- Show a LibriMela screen ("home" | "library" | "insights") above the FileManager.
function Glue.openScreen(plugin, id)
    local c = Glue.current()
    if c and c._lm_screen == id then return c end
    if c then UIManager:close(c) end
    Router.state.native_fm = false -- back in LibriMela: books come back here (D6.1)
    require("librimela/ui").path = plugin.path or require("librimela/ui").path
    local Screen = require(Glue.SCREENS[id] or Glue.SCREENS.home)
    Glue._current = Screen.open(plugin)
    if Glue._current then
        Glue._current._lm_screen = Glue.SCREENS[id] and id or "home"
        Glue.addTopDrawer(Glue._current, plugin)
    end
    return Glue._current
end

--- LM-111 (4.8.1): KOReader's «Color rendering» switch broadcasts ColorRenderingUpdate;
-- the screen shown was built with the old colours (accent, bars, calendar), so it
-- is rebuilt at once instead of at the next redraw. Returns true if one was.
function Glue.refreshCurrent()
    local c = Glue.current()
    if not (c and type(c.refresh) == "function") then return false end
    local ok, err = pcall(c.refresh, c)
    if not ok then
        require("logger").warn("LibriMela: refresh after colour change", err)
        return false
    end
    return true
end

--- 4.1.1: a swipe down that starts at the top of a LibriMela screen pulls down the
-- quick panel (light, warmth, Wi-Fi, night, power) - what the top gesture does in a
-- book, where it opens the reader drawer. Instance only, once per screen.
Glue.TOP_ZONE = 1 / 8 -- of the screen height
function Glue.topZone()
    local Screen = require("device").screen
    local Geom = require("ui/geometry")
    return Geom:new{ x = 0, y = 0, w = Screen:getWidth(), h = math.floor(Screen:getHeight() * Glue.TOP_ZONE) }
end

--- KOReader's top menu of the library with LibriMela's drawer as first tab (light,
-- Wi-Fi, night, power, then every KOReader settings tab); the quick panel from the
-- top if that menu is not there (drawer switched off, menu not available).
function Glue.openTopMenu(plugin)
    local okRT, RT = pcall(require, "librimela/reader_tab")
    local menu = plugin and plugin.ui and plugin.ui.menu
    if okRT and RT._fm_installed and RT.enabled() and type(menu) == "table" and type(menu.onShowMenu) == "function" then
        local ok, err = pcall(menu.onShowMenu, menu)
        if ok then
            Glue.swallowTaps(menu.menu_container)
            return "menu"
        end
        require("logger").warn("LibriMela: library top menu failed:", err)
    end
    require("librimela/standalone/quick").show(plugin, { from_top = true })
    return "quick"
end

--- D6.1: a tap outside the drawer closes it and stops there. KOReader's TouchMenu
-- closes on such a tap without consuming it (onTapCloseAllMenus returns nothing), so
-- UIManager handed the same tap to the windows below that are always active - a
-- guest window (Tascabile) then opened the row under the finger. Every tap while the
-- drawer is up belongs to the drawer. Instance only, idempotent.
function Glue.swallowTaps(container)
    if type(container) ~= "table" or type(container.handleEvent) ~= "function" or container._lm_swallow then
        return false
    end
    container._lm_swallow = true
    local orig = container.handleEvent
    container.handleEvent = function(w, ev)
        local r = orig(w, ev)
        if type(ev) == "table" and ev.handler == "onGesture" and type(ev.args) == "table"
                and type(ev.args[1]) == "table" and ev.args[1].ges == "tap" then
            return true
        end
        return r
    end
    return true
end

function Glue.addTopDrawer(screen, plugin)
    if type(screen) ~= "table" or screen._lm_top_drawer then return false end
    local okG, GestureRange = pcall(require, "ui/gesturerange")
    if not okG then return false end
    screen._lm_top_drawer = true
    screen.ges_events = screen.ges_events or {}
    screen.ges_events.LMTopDrawer = { GestureRange:new{ ges = "swipe", range = Glue.topZone } }
    screen.onLMTopDrawer = function(_, _, ges)
        if not (ges and ges.direction == "south") then return false end
        Glue.openTopMenu(plugin)
        return true
    end
    return true
end

function Glue.openHome(plugin) return Glue.openScreen(plugin, "home") end

--- Called by LibriMela:initFileManager (nextTick) for every new FileManager.
function Glue.onFileManager(plugin)
    local fm = plugin.ui
    local sui = Glue.simpleUIActive(fm)
    if Router.isStandalone() and not sui then Glue.hookHomeIcon(plugin) end
    local first = not Router.state.started
    local show, reason, screen = Router.decideOnFileManager(sui)
    if first then pcall(Router.noteStart, show, reason) end
    if show then
        if reason == "start" then Router.bootBegin() end
        local okA, API = pcall(require, "librimela/integration/ui")
        if (reason == "return" or reason == "resume") and okA and API.guestOnTop() then
            -- a plugin window (Tascabile's series page) came back from the reader
            -- first: it stays on top, this screen comes back when it closes (D4.6)
            Router.state.pending_screen = screen
        else
            Glue.openScreen(plugin, screen)
        end
    elseif reason == "guard" then
        notify("La Home di LibriMela non si era aperta due volte: questa volta la libreria di KOReader.")
    elseif reason == "simpleui" and not Settings.read("standalone_sui_warned") then
        Settings.save("standalone_sui_warned", true)
        Settings.flush()
        local InfoMessage = require("ui/widget/infomessage")
        UIManager:show(InfoMessage:new{
            text = "Home autonoma di LibriMela attiva, ma SimpleUI è ancora acceso e gestisce la schermata iniziale.\n\n"
                .. "Per usare la Home di LibriMela: Strumenti > Gestione plugin > togli la spunta a SimpleUI e riavvia KOReader.",
        })
    end
    return show, reason
end

--- Gesture / menu "LibriMela: Home".
-- Opening the Home is a choice of interface (4.1.1): it is saved, so the next start of
-- KOReader opens the Home too. Before, the gesture worked in the native mode as well and
-- a restart went back to the native library. With SimpleUI loaded it stays a one-off.
function Glue.homeAction(plugin)
    if not Router.isStandalone() and not Glue.simpleUIActive(plugin.ui) then
        Router.setMode("standalone")
        Settings.save("standalone_sui_warned", nil)
        Settings.flush()
        Glue.installHooks(plugin)
        if not (plugin.ui and plugin.ui.document) then Glue.hookHomeIcon(plugin) end
    end
    if plugin.ui and plugin.ui.document then
        -- in a book: close it (progress saved by ReaderUI:onClose) and come back to the Home
        Router.markReturnHome()
        local Event = require("ui/event")
        plugin.ui:handleEvent(Event:new("Home"))
    else
        Glue.openHome(plugin)
    end
    return true
end

--- 4.10.7: the standalone interface's hooks are not installed in the native one; choosing
--- it installs them now (menus, windows, drawer), without a restart.
function Glue.installHooks(plugin)
    if plugin and type(plugin.installStandaloneHooks) == "function" then
        local ok, err = pcall(plugin.installStandaloneHooks, plugin)
        if not ok then require("logger").warn("LibriMela: hooks not installed:", err) end
    end
end

function Glue.setMode(plugin, mode)
    Router.setMode(mode)
    if mode == "standalone" then
        Settings.save("standalone_sui_warned", nil)
        Settings.flush()
        Glue.installHooks(plugin)
        if not (plugin.ui and plugin.ui.document) then
            if Glue.simpleUIActive(plugin.ui) then
                notify("Disattiva SimpleUI in Gestione plugin e riavvia per usare la Home di LibriMela.")
            else
                Glue.hookHomeIcon(plugin)
                Glue.openHome(plugin)
            end
        end
    else
        Glue.unhookHomeIcon(plugin)
        local c = Glue.current()
        if c then UIManager:close(c) end
    end
end

--- "Home e interfaccia" submenu.
--- On/off item for a LibriMela setting that is on unless set to false (standalone only).
function Glue.toggle(label, key, help, sep)
    return {
        text = label, help_text = help, separator = sep,
        enabled_func = function() return Router.isStandalone() end,
        checked_func = function() return Settings.read(key) ~= false end,
        callback = function()
            Settings.save(key, Settings.read(key) == false)
            Settings.flush()
        end,
    }
end

--- "Raccolte nella Home": one checkbox per KOReader collection (setting
-- home_collections; nil = Preferiti only).
function Glue.homeCollectionItems()
    local Data = require("librimela/standalone/data")
    local key = Data.HOME_COLLECTIONS_KEY
    local function pinned()
        local t = Settings.read(key)
        return type(t) == "table" and t or { "favorites" }
    end
    local items = {}
    for _, c in ipairs(Data.collections()) do
        table.insert(items, {
            text = c.label,
            checked_func = function()
                for _, id in ipairs(pinned()) do if id == c.id then return true end end
                return false
            end,
            callback = function()
                local out, found = {}, false
                for _, id in ipairs(pinned()) do
                    if id == c.id then found = true else table.insert(out, id) end
                end
                if not found then table.insert(out, c.id) end
                Settings.save(key, out)
                Settings.flush()
            end,
        })
    end
    if #items == 0 then
        table.insert(items, { text = "Nessuna raccolta: creale in «Gestisci le raccolte»", enabled = false })
    end
    return items
end

function Glue.menu(plugin)
    local function mode(label, id, help, sep)
        return {
            text = label, radio = true, help_text = help, separator = sep,
            checked_func = function() return Router.mode() == id end,
            callback = function() Glue.setMode(plugin, id) end,
        }
    end
    local Data = require("librimela/standalone/data")
    local function goalItems(kind, key, values)
        local items = {}
        for _, v in ipairs(values) do
            table.insert(items, {
                text = Data.goalLabel(kind, v), radio = true,
                checked_func = function() return (tonumber(Settings.read(key)) or 0) == v end,
                callback = function() Settings.save(key, v); Settings.flush() end,
            })
        end
        return items
    end
    local goals = goalItems("daily", "home_daily_goal_min", Data.DAILY_GOALS)
    local yearly = goalItems("yearly", "home_yearly_goal_books", Data.YEARLY_GOALS)
    return {
        { text = "Apri la Home", enabled_func = function() return Router.isStandalone() end,
          callback = function() Glue.homeAction(plugin) end, separator = true },
        mode("Home LibriMela (autonoma, alpha)", "standalone",
            "Home in stile Apple Books sopra la libreria di KOReader, senza SimpleUI. La libreria nativa resta sotto: «Libreria» o «Altro > File manager»."),
        mode("Home di SimpleUI con i moduli LibriMela", "simpleui",
            "Come LibriMela 3.x: serve SimpleUI installato e attivo."),
        mode("Interfaccia nativa di KOReader", "native",
            "Nessuna Home: la libreria di KOReader come sempre. Le funzioni di lettura di LibriMela restano attive.",
            true),
        { text = "Avvia KOReader nella Home",
          enabled_func = function() return Router.isStandalone() end,
          checked_func = function() return Settings.isOn("home_at_start") end,
          callback = function() Settings.toggle("home_at_start"); Settings.flush() end },
        -- D4.6: the two reader restylings can be switched off (KOReader's own menus come back)
        -- D4.10: the drawer's settings (on/off, first tab, separate menus, quick actions)
        { text = "Tendina del libro", enabled_func = function() return Router.isStandalone() end,
          sub_item_table = require("librimela/reader_tab").menuItems(Glue.toggle) },
        Glue.toggle("Menu inferiore del lettore ridisegnato", "config_restyle",
            "Il menu in basso del lettore (carattere, margini, pagina) con l'aspetto di LibriMela, con le stesse opzioni di KOReader. Spento: il pannello nativo."),
        -- D4.7: the other tabs of the top menu (reader and library), KOReader's settings included
        -- D4.8: also KOReader's windows (dialogs, confirms, messages, numbers) and generic icons
        Glue.toggle("Menu e finestre di KOReader ridisegnati", "menu_restyle",
            "Le schede del menu in alto (lettore e libreria, comprese le impostazioni di KOReader) con righe, interruttori e icone di LibriMela; Indice e Segnalibri con titolo, linee e icone di LibriMela; finestre di KOReader (scelte, conferme, messaggi, numeri) con angoli, bordi e linee di LibriMela e frecce di LibriMela. Le voci e le azioni restano quelle di KOReader. Spento: l'aspetto nativo.",
            true),
        -- D7 M-2: «Indice e annotazioni» in place of KOReader's lists
        Glue.toggle("Indice e annotazioni di LibriMela", "annotations_screen",
            "Indice, Segnalibri, Note ed Evidenziazioni del libro in una schermata di LibriMela, con le schede in alto, le evidenziazioni nel loro colore e «Esporta annotazioni». Funziona con «Menu e finestre di KOReader ridisegnati» acceso. Spento: gli elenchi di KOReader."),
        { text = "Raccolte nella Home", enabled_func = function() return Router.isStandalone() end,
          help_text = "Le raccolte di KOReader da mostrare in fondo alla Home (solo quelle con almeno un libro). Si creano in «Gestisci le raccolte».",
          sub_item_table_func = function() return Glue.homeCollectionItems() end },
        { text = "Obiettivo di lettura giornaliero", sub_item_table = goals },
        { text = "Obiettivo di libri all'anno", sub_item_table = yearly },
    }
end

return Glue
