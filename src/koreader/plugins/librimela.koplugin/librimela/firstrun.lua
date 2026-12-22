--[[
LibriMela - what a first start sets in KOReader (L-6, L-7 of the UX interview, 23/12/2026).

Two settings of KOReader, each only when it is missing:
  * home_dir (Kindle only): without it the library would be the whole Kindle. The folder
    is «books» in the Kindle's root, created if it is not there (an existing «Books» is used).
    A home folder already chosen is never touched.
  * virtual_keyboard_enabled (touch screens, new installations only, once): KOReader hides
    the keyboard on the screen when it sees a physical one, and it can be wrong.
--]]
local Settings = require("librimela/settings")

local M = {}

M.BOOKS = "books"

local function lfsEnv()
    local lfs = require("libs/libkoreader-lfs")
    return {
        isDir = function(p) return lfs.attributes(p, "mode") == "directory" end,
        names = function(p)
            local out = {}
            local ok, iter, state = pcall(lfs.dir, p)
            if ok and iter then for name in iter, state do out[#out + 1] = name end end
            return out
        end,
        mkdir = function(p) return lfs.mkdir(p) end,
    }
end

--- The folder of the books under `root`: an existing one whatever its capitals, or a new
--- «books». nil when it cannot be created. env (tests): { isDir, names, mkdir }
function M.booksFolder(root, env)
    env = env or lfsEnv()
    root = root:gsub("/+$", "")
    local found
    for _, name in ipairs(env.names(root)) do
        if name:lower() == M.BOOKS and env.isDir(root .. "/" .. name)
            and (found == nil or name == M.BOOKS) then found = name end
    end
    if found then return root .. "/" .. found end
    local path = root .. "/" .. M.BOOKS
    pcall(env.mkdir, path)
    return env.isDir(path) and path or nil
end

--- L-7: the home folder of a Kindle that has none. Returns the folder set, or nil.
function M.ensureHome(gs, device, env)
    local home = gs:readSetting("home_dir")
    if type(home) == "string" and home ~= "" then return nil end
    if not (device.isKindle and device:isKindle() and type(device.home_dir) == "string") then return nil end
    local path = M.booksFolder(device.home_dir, env)
    if not path then return nil end
    gs:saveSetting("home_dir", path)
    return path
end

--- L-6: the keyboard on the screen, once and only on a new installation. Turning the
--- option off, KOReader deletes the setting: "missing" also means "turned off by the
--- user", so LibriMela keeps its own mark. An installation being updated gets the mark only.
function M.ensureKeyboard(gs, device, fresh)
    if Settings.read("keyboard_checked") then return false end
    Settings.save("keyboard_checked", true)
    if not fresh or not (device.isTouchDevice and device:isTouchDevice()) then return false end
    if gs:readSetting("virtual_keyboard_enabled") ~= nil then return false end
    gs:saveSetting("virtual_keyboard_enabled", true)
    return true
end

--- A new installation: LibriMela never started here (to be asked before its first backup).
function M.isFresh()
    return not Settings.read("file_backup_done") and not Settings.read("welcome_shown")
end

function M.run(fresh)
    local device, gs = require("device"), G_reader_settings
    local keyboard = M.ensureKeyboard(gs, device, fresh)
    local home = M.ensureHome(gs, device)
    -- said on the next Home: in the welcome, or on its own after an update
    if home then Settings.save("home_created", home) end
    if keyboard or home then
        Settings.flush()
        if gs.flush then gs:flush() end
    end
end

--- What to say about the new home folder (pure).
function M.homeText(path)
    local name = path:match("([^/]+)/*$") or path
    return "I tuoi libri vanno nella cartella «" .. name .. "» del Kindle: copiali lì e compaiono nella Libreria. "
        .. "Se li tieni in un'altra cartella, sceglila nel gestore dei file di KOReader come cartella HOME."
end

return M
