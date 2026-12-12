--[[
LibriMela - settings store.

All plugin state lives in ONE file: koreader/settings/librimela.lua
Nothing is written into KOReader's own settings unless the user explicitly
applies a profile/preset, and every such write is backed up first (librimela/backup).
Deleting this file resets the plugin to its defaults.
--]]
local DataStorage = require("datastorage")
local LuaSettings = require("luasettings")
local util = require("util")

local M = {}

M.file = DataStorage:getSettingsDir() .. "/librimela.lua"

M.DEFAULTS = {
    enabled = true,                 -- master switch

    -- Independent features (each can be switched off on its own)
    feature_themes = true,          -- page/text colours for EPUB/FB2/TXT/HTML (CRe)
    feature_typography_css = true,  -- editorial CSS (paragraphs, headings, images...)
    feature_footer = true,          -- page number (iOS) or "7 pagine alla fine del capitolo · 45 di 312" (librimela/footer Footer.style)
    feature_selection_menu = true,  -- Apple-like order of the selection menu
    feature_comic_guard = true,     -- comics keep their real colours in night mode (native "Invert Document")
    feature_center_controls = true, -- tap in the middle: reading controls as on iPhone (librimela/controls)

    -- Themes
    day_theme = "sepia",            -- v2.x slot, read once and converted (librimela/themes currentId)
    night_theme = "night",          -- v2.x, unused since 3.2 (each theme has its night look)
    sepia_level = 3,                -- warm light level 1..5 for Rilassante
    sepia_warm_light = true,        -- Rilassante sets the front-light warmth
    text_color_scope = "body",      -- "body" (respect book colours) | "all" (force everywhere)
    protect_pdf = false,            -- also real colours for PDF/DjVu in night mode

    -- Comics / manga (librimela/comics): full colour refresh on each new page when
    -- "colori pieni" (hardware dithering) is on, even if books do not flash
    comic_color_refresh = true,
    comic_footer = "hide",          -- "hide" (manga on the whole screen) | "show"; books unaffected

    -- Editorial CSS blocks (librimela/typography)
    css_paragraphs = true,
    css_justify = true,
    css_headings = true,
    css_images = true,
    css_links = true,
    css_dropcaps = false,

    -- Running header (top margin): "book_chapter" | "book" | "chapter"
    feature_header = true,
    header_mode = "book_chapter",
    header_hide_chapter_start = true, -- like Apple: no running head on a chapter opener

    -- Ribbon bookmark instead of KOReader's triangular dog-ear
    feature_ribbon = true,

    -- Kaleido colour waveform (cyan/pink flash) on book pages with pictures
    feature_calm_images = true,
    kaleido_image_flash = false,

    -- Footer
    footer_show_time = true,
    footer_show_page = true,

    -- Highlights
    highlight_palette = "eink",     -- "eink" | "apple"

    -- Library: read by the optional user patch 2-applebooks-covers.lua
    rounded_covers = true,

    -- Updates from GitHub Releases (librimela/updater)
    auto_update_check = true,       -- once a day, only with Wi-Fi already on; install always asks

    -- LibriMela 4 interface (librimela/standalone/router): "native" | "standalone" | "simpleui"
    ui_mode = "native",             -- nothing changes until the user picks the Home
    home_at_start = true,           -- standalone: KOReader starts in the Home
    home_daily_goal_min = 0,        -- 0 = no goal ring, only today's minutes
    home_yearly_goal_books = 0,     -- 0 = no yearly goal, only the books finished (D3)
    -- Reader drawer (librimela/reader_tab, D4.1): first tab of the top menu, standalone mode
    reader_tab = true,
    reader_tab_open_first = true,   -- the top menu opens on the drawer
    reader_tab_separate_menus = true, -- top gesture = top menu only (KOReader opens both)
    config_restyle = true,            -- D4.4: bottom menu (ConfigDialog) drawn by LibriMela, native panel as fallback
    menu_restyle = true,              -- D4.7: top menu (TouchMenu) rows/tab bar redrawn, KOReader's rows as fallback
    annotations_screen = true,        -- D7 M-2: «Indice e annotazioni» screen instead of KOReader's lists (lists as fallback)
    reader_tab_actions = nil,       -- nil = reader_tab.DEFAULT_ACTIONS
}

-- A build may ship librimela/defaults_override.lua (e.g. the "minimal" test build,
-- where only themes and the Aa panel start enabled). Saved user choices still win.
do
    local ok, over = pcall(require, "librimela/defaults_override")
    if ok and type(over) == "table" then
        for k, v in pairs(over) do M.DEFAULTS[k] = v end
    end
end

-- v2.x (Apple Books Experience) kept its settings here: copied once into
-- librimela.lua the first time LibriMela runs; the old file is left untouched.
M.OLD_FILE = DataStorage:getSettingsDir() .. "/applebooks_experience.lua"

local store

--- Copy every key of the old settings into an EMPTY new store. true if done.
function M.migrate(new)
    local ok, old = pcall(LuaSettings.open, LuaSettings, M.OLD_FILE)
    if not ok or type(old) ~= "table" or type(old.data) ~= "table" or next(old.data) == nil then
        return false
    end
    for k, v in pairs(old.data) do
        new:saveSetting(k, type(v) == "table" and util.tableDeepCopy(v) or v)
    end
    new:saveSetting("migrated_from", "applebooks_experience")
    new:flush()
    return true
end

--- File checks used when the store opens (tests pass their own).
M.fs = {
    exists = function(path)
        local ok, lfs = pcall(require, "libs/libkoreader-lfs")
        return ok and lfs.attributes(path, "mode") == "file"
    end,
    -- the file is valid Lua returning a table (an empty one included)
    readable = function(path)
        local chunk = loadfile(path)
        if not chunk then return false end
        local ok, t = pcall(chunk)
        return ok and type(t) == "table"
    end,
    -- a copy of an unreadable file, kept before it is written again
    keepCorrupt = function(path)
        local f = io.open(path, "rb")
        if not f then return nil end
        local data = f:read("*a")
        f:close()
        local dest = path .. ".corrupt-" .. os.date("%Y%m%d-%H%M%S")
        local out = io.open(dest, "wb")
        if not out then return nil end
        -- 4.10.18 (review LM-core M10): a full disk is the usual cause of a broken file;
        -- a copy that cannot be written is removed and not announced
        local wrote = out:write(data)
        local closed = out:close()
        if not (wrote and closed) then
            os.remove(dest)
            return nil
        end
        return dest
    end,
    -- 4.10.20 (review of block A, problem 1): when the copy cannot be written (full
    -- disk), the broken file is moved aside instead: a rename needs no free space
    moveCorrupt = function(path)
        local dest = path .. ".corrupt-" .. os.date("%Y%m%d-%H%M%S")
        local ok = os.rename(path, dest)
        return ok and dest or nil
    end,
}

--- Tell the user, once per file and session, what happened to a broken file.
M._told = {}
local function tellUser(path, text)
    if M._told[path] then return end
    M._told[path] = true
    local okU, UIManager = pcall(require, "ui/uimanager")
    local okI, InfoMessage = pcall(require, "ui/widget/infomessage")
    if okU and okI and UIManager and InfoMessage then
        pcall(function() UIManager:show(InfoMessage:new{ text = text }) end)
    end
end

--- Open librimela.lua. 4.10.7 (S-12): the 2.x settings are imported only when the file
--- does not exist yet. A file that exists but cannot be read (KOReader's LuaSettings
--- then gives an empty store, its .old copy too) is copied to librimela.lua.corrupt-<date>
--- before anything is written again: the snapshots of KOReader's original values it
--- holds stay recoverable, and old 2.x values do not replace the user's.
M._kept = {}

--- LuaSettings:open(path), keeping a copy of the file first when it exists but cannot be
--- read (once per session). Also used for librimela_finished.lua and the aliases file
--- (standalone/data.lua), which cannot be rebuilt. Returns the store and whether the
--- file existed.
-- 4.10.22 (review of 4.10.19-21, problem 2): the stores kept in memory only, by path.
-- librimela_finished.lua and the aliases file are opened again at every use: they get
-- this same store back, so the changes really stay in memory. Each open tries the copy
-- (or the move) again; once it works the store writes again, with what it holds.
M._memory = {}

function M.openSafe(path, fs)
    fs = fs or M.fs
    local mem = M._memory[path]
    local existed = mem ~= nil or fs.exists(path)
    local s = mem or LuaSettings:open(path)
    if mem or (existed and type(s.data) == "table" and next(s.data) == nil and not M._kept[path]
        and not fs.readable(path)) then
        local ok, dest = pcall(fs.keepCorrupt, path)
        local okL, logger = pcall(require, "logger")
        local name = path:match("([^/]+)$") or path
        local function writable() -- a store kept in memory may write again: the file is safe
            if mem then s.flush, s.close, M._memory[path] = nil, nil, nil end
        end
        if ok and dest then
            M._kept[path] = true
            writable()
            if okL then logger.warn("LibriMela: file unreadable, copy kept in", dest) end
        else
            if okL then logger.warn("LibriMela: file unreadable, copy NOT kept:", path, ok and "" or dest) end
            -- 4.10.20 (review of block A, problem 1): librimela.lua is opened once per
            -- session, so the first flush would write over the broken file. Move it aside;
            -- if even that fails, this store never writes and the values stay in memory.
            local okm, moved = false, nil
            if type(fs.moveCorrupt) == "function" then okm, moved = pcall(fs.moveCorrupt, path) end
            if okm and moved then
                M._kept[path] = true
                writable()
                M._told[path] = nil -- the user was told «in memoria»: now where the file went
                if okL then logger.warn("LibriMela: unreadable file moved to", moved) end
                tellUser(path, "Il file " .. name .. " non si leggeva: è stato messo da parte come "
                    .. (moved:match("([^/]+)$") or moved) .. (mem
                        and ". Le modifiche fatte nel frattempo vengono salvate."
                        or ". LibriMela riparte dalle impostazioni predefinite."))
            else
                if okL then logger.warn("LibriMela: unreadable file neither copied nor moved, kept in memory only:", path) end
                s.flush = function() return false end -- this store never writes over the broken file
                s.close = function() return false end
                M._memory[path] = s
                tellUser(path, "Il file " .. name .. " non si legge e non si è potuto mettere da parte (memoria piena?). "
                    .. "LibriMela non lo riscrive: fino al riavvio le modifiche restano in memoria.")
            end
        end
    end
    return s, existed
end

function M.openStore(path, fs)
    local s, existed = M.openSafe(path, fs)
    if not existed and type(s.data) == "table" and next(s.data) == nil then pcall(M.migrate, s) end
    return s
end

function M.get()
    if not store then store = M.openStore(M.file) end
    return store
end

function M.read(key)
    local v = M.get():readSetting(key)
    if v == nil then
        v = M.DEFAULTS[key]
        if type(v) == "table" then
            v = util.tableDeepCopy(v)
        end
    end
    return v
end

function M.isOn(key)
    return M.read(key) == true
end

--- A redesign switch of the standalone interface (A-06): plugin enabled, `key` not turned
-- off by the user, standalone mode active. Shared by the class hooks of reader_tab,
-- touch_menu and config_panel, so the three agree on when they act.
function M.standaloneSwitch(key)
    if not M.read("enabled") then return false end
    if M.read(key) == false then return false end
    local ok, Router = pcall(require, "librimela/standalone/router")
    return ok and Router.isStandalone() or false
end

function M.save(key, value)
    M.get():saveSetting(key, value)
    M.dirty = true
end

function M.toggle(key)
    M.save(key, not M.isOn(key))
    return M.isOn(key)
end

function M.flush()
    if M.dirty and store then
        store:flush()
        M.dirty = false
    end
end

--- Plugin enabled AND the given feature enabled.
function M.feature(name)
    return M.isOn("enabled") and M.isOn("feature_" .. name)
end

return M
