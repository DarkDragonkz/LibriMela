--[[
LibriMela 4 - standalone router: interface mode, where to go back after the
reader, start-up decision and crash guard. Pure logic (no widgets), so it is
unit-tested on its own (tools/test_standalone.lua).

Interface modes (setting "ui_mode"), mutually exclusive:
  "native"      KOReader's own file browser, LibriMela only adds reading features
                (default: nothing changes until the user picks the Home)
  "standalone"  LibriMela Home over the native file browser
4.10.23 (D89): the 3.x "simpleui" mode is gone; a "simpleui" left in the settings
by 4.10.22 or older is read as "native" (Router.mode), with nothing to ask.

State that must survive a FileManager <-> ReaderUI switch lives in this module
(Lua modules stay loaded for the whole KOReader session); nothing is written to
disk except the user's settings and the boot guard.
--]]
local Settings = require("librimela/settings")

local Router = {}

Router.MODES = { "standalone", "native" }
Router.TABS = { "home", "library", "explore", "search", "more" }

-- session state (reset only by a KOReader restart)
Router.state = {
    started = false,       -- a FileManager has already been shown in this session
    return_to = nil,       -- "home" | "library": screen the reader was opened from
    tab = "home",          -- active tab
    history = {},          -- previous tabs (most recent last), bounded
    library = { page = 1, filter = "all", sort = "recent", status = "any", query = nil, view = "grid" }, -- Library screen position
    home_shelf = "unread", -- Home shelf: "unread" | "added" (D98: no «Recenti»)
    pending_screen = nil,  -- screen to show when a plugin window on top closes (integration/ui, D4.6)
    native_fm = false,     -- the user chose KOReader's file manager (Altro): books come back to it (D6.1)
}

local HISTORY_MAX = 10

function Router.mode()
    local m = Settings.read("ui_mode")
    for _, v in ipairs(Router.MODES) do
        if v == m then return m end
    end
    return "native"
end

function Router.setMode(m)
    Settings.save("ui_mode", m)
    Settings.flush()
end

function Router.isStandalone() return Router.mode() == "standalone" end

--- The reader was opened from the Home (or from a screen above it):
-- closing the book comes back to the Home instead of the file list.
function Router.markReturn(screen) Router.state.return_to = screen or "home" end
function Router.markReturnHome() Router.markReturn("home") end

--- S-13 (14/12/2026): the user asked for the Home from a book (the house in the top
-- menu, «Home» in the book's menu, the «LibriMela: Home» gesture). Unlike markReturnHome
-- (a book opened from the Home) it also tells a guest that reopens its own window after
-- the book (Tascabile's series page) not to: UI API homeAfterReader, MINOR 8.
function Router.markGoHome()
    Router.markReturn("home")
    Router.state.go_home = true
end

--- Read and clear the return target.
function Router.consumeReturn()
    local r = Router.state.return_to
    Router.state.return_to = nil
    return r
end

--- Should a freshly created FileManager show the Home on top?
-- 4.10.26 (D89): another plugin's Home (SimpleUI) is no longer looked for.
-- @return show (bool), reason (string), screen ("home" | "library")
function Router.decideOnFileManager()
    local first = not Router.state.started
    Router.state.started = true
    local ret = Router.consumeReturn()
    Router.state.go_home = nil
    if not Router.isStandalone() then return false, "mode" end
    if ret then return true, "return", ret end
    if first then
        -- 4.1.1: one interrupted start (KOReader closed or killed while the Home was
        -- being drawn) no longer changes the start screen; the native library comes
        -- only after GUARD_LIMIT starts in a row that did not reach the Home.
        local pending = tonumber(Settings.read("home_boot_pending")) or (Settings.read("home_boot_pending") and 1 or 0)
        if pending >= Router.GUARD_LIMIT then
            Settings.save("home_boot_pending", nil)
            Settings.flush()
            return false, "guard"
        end
        if Settings.isOn("home_at_start") then return true, "start", "home" end
        return false, "none"
    end
    -- D6.1 (audit P-003): a new FileManager later in the session (a book closed from
    -- its top menu's house, a book opened while no LibriMela screen was up) comes back
    -- to LibriMela, unless the user chose KOReader's file manager from «Altro».
    if not Router.state.native_fm then return true, "resume", Router.resumeScreen() end
    return false, "none"
end

--- Screen to show when coming back without a return mark: the last LibriMela tab that
-- is a screen of its own («Esplora» belongs to a plugin), else the Home.
Router.RESUMABLE = { home = true, library = true, search = true, more = true }
function Router.resumeScreen()
    local t = Router.state.tab
    return Router.RESUMABLE[t] and t or "home"
end

Router.GUARD_LIMIT = 2

--- Crash guard around the first Home of a session: counts the starts that did not
-- reach the Home (true from LibriMela <= 4.1.0 counts as 1).
-- 4.10.18 (review LM-core B6): it must be on disk before the Home is built. noteStart
-- only changes the memory, written with the next flush.
-- 15/12/2026 (Tascabile's E-3 on the Kindle copy): bootDone writes too. A restart asked
-- by an update (LibriMela's or Tascabile's «Riavvia», UIManager:restartKOReader) does
-- not save LibriMela's settings: with the clearing only in memory, two of them in a row
-- counted as two interrupted starts and the next one opened KOReader's file manager.
-- So a start to the Home writes twice: the guard before, its clearing after.
function Router.bootBegin()
    local v = Settings.read("home_boot_pending")
    Settings.save("home_boot_pending", (tonumber(v) or (v and 1 or 0)) + 1)
    Settings.flush()
end

function Router.bootDone()
    if Settings.read("home_boot_pending") then
        Settings.save("home_boot_pending", nil)
        Settings.flush()
    end
end

--- 4.1.1: what the last start of KOReader showed and why (LibriMela's diagnostics).
function Router.noteStart(show, reason)
    Settings.save("last_start", { home = show and true or false, reason = tostring(reason), mode = Router.mode(),
        time = os.time() })
end

Router.START_REASONS = {
    start = "Home di LibriMela", mode = "interfaccia nativa scelta nel menu",
    guard = "la Home non si era aperta due volte di fila",
    none = "«Avvia KOReader nella Home» spento",
    resume = "ritorno da un libro o dal file manager",
}
function Router.startText(t)
    if type(t) ~= "table" then return "nessun dato" end
    local why = Router.START_REASONS[t.reason] or tostring(t.reason)
    return (t.home and "Home" or "libreria di KOReader") .. " (" .. why .. ", modalità " .. tostring(t.mode) .. ")"
end

--- Tab switch with a short history (for "back").
function Router.go(tab)
    local st = Router.state
    if tab == st.tab then return tab end
    table.insert(st.history, st.tab)
    if #st.history > HISTORY_MAX then table.remove(st.history, 1) end
    st.tab = tab
    return tab
end

function Router.back()
    local st = Router.state
    local prev = table.remove(st.history)
    if prev then st.tab = prev end
    return st.tab
end

--- 4.10.16 (group 4, item 3, LM-ui A3): the Libreria's secondary filters (status,
-- format, collection, offline, source, «nuovi», «sul dispositivo») and the query,
-- cleared as «Azzera i filtri» does; order and view stay. Used before showing the
-- Libreria for «Mostra tutti nella Libreria» and for a collection.
function Router.clearLibraryFilters(st)
    if type(st) ~= "table" then return end
    st.status, st.format, st.collection, st.offline, st.query, st.page = "any", "any", nil, nil, nil, 1
    st.source, st.new_only, st.device = nil, nil, nil
end

--- Test helper: forget the session state.
function Router._reset()
    Router.state = { started = false, return_to = nil, tab = "home", history = {},
                     library = { page = 1, filter = "all", sort = "recent", status = "any", query = nil, view = "grid" },
                     home_shelf = "unread", native_fm = false }
end

return Router
