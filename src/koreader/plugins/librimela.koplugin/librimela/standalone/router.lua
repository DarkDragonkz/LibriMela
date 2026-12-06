--[[
LibriMela 4 - standalone router: interface mode, where to go back after the
reader, start-up decision and crash guard. Pure logic (no widgets), so it is
unit-tested on its own (tools/test_standalone.lua).

Interface modes (setting "ui_mode"), mutually exclusive:
  "native"      KOReader's own file browser, LibriMela only adds reading features
                (default: nothing changes until the user picks the Home)
  "standalone"  LibriMela Home over the native file browser, without SimpleUI
  "simpleui"    legacy: LibriMela modules inside SimpleUI's Home (3.x)

State that must survive a FileManager <-> ReaderUI switch lives in this module
(Lua modules stay loaded for the whole KOReader session); nothing is written to
disk except the user's settings and the boot guard.
--]]
local Settings = require("librimela/settings")

local Router = {}

Router.MODES = { "standalone", "simpleui", "native" }
Router.TABS = { "home", "library", "explore", "search", "more" }

-- session state (reset only by a KOReader restart)
Router.state = {
    started = false,       -- a FileManager has already been shown in this session
    return_to = nil,       -- "home" | "library": screen the reader was opened from
    tab = "home",          -- active tab
    history = {},          -- previous tabs (most recent last), bounded
    library = { page = 1, filter = "all", sort = "recent", status = "any", query = nil, view = "grid" }, -- Library screen position
    home_shelf = "recent", -- Home shelf: "recent" | "unread" | "added"
    pending_screen = nil,  -- screen to show when a plugin window on top closes (integration/ui, D4.6)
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

--- Read and clear the return target.
function Router.consumeReturn()
    local r = Router.state.return_to
    Router.state.return_to = nil
    return r
end

--- Should a freshly created FileManager show the Home on top?
-- @param simpleui_active  SimpleUI is loaded in this FileManager (it owns the start screen)
-- @return show (bool), reason (string), screen ("home" | "library")
function Router.decideOnFileManager(simpleui_active)
    local first = not Router.state.started
    Router.state.started = true
    local ret = Router.consumeReturn()
    if not Router.isStandalone() then return false, "mode" end
    if simpleui_active then return false, "simpleui" end
    if ret then return true, "return", ret end
    if first then
        if Settings.read("home_boot_pending") then
            -- the Home did not finish showing last time: native library once
            Settings.save("home_boot_pending", nil)
            Settings.flush()
            return false, "guard"
        end
        if Settings.isOn("home_at_start") then return true, "start", "home" end
    end
    return false, "none"
end

--- Crash guard around the first Home of a session.
function Router.bootBegin()
    Settings.save("home_boot_pending", true)
    Settings.flush()
end

function Router.bootDone()
    if Settings.read("home_boot_pending") then
        Settings.save("home_boot_pending", nil)
        Settings.flush()
    end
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

--- Test helper: forget the session state.
function Router._reset()
    Router.state = { started = false, return_to = nil, tab = "home", history = {},
                     library = { page = 1, filter = "all", sort = "recent", status = "any", query = nil, view = "grid" },
                     home_shelf = "recent" }
end

return Router
