--[[
LibriMela - backup & restore.

Two safety nets:
 1. File copies, made the first time the plugin runs (and on demand):
      koreader/settings/librimela_backup/<date>/settings.reader.lua
      koreader/settings/librimela_backup/<date>/gestures.lua (if present)
      koreader/settings/librimela_backup/<date>/profiles.lua (if present)
    These are plain copies: restoring = copying them back with KOReader closed.
 2. Key snapshots: before the plugin writes any KOReader setting (profile as
    default, highlight palette, status bar), the previous values are stored in
    koreader/settings/librimela.lua and can be restored from the
    menu "Ripristina tutto".

statistics.sqlite3 is opened read-only. Progress, highlights, notes and bookmarks
change only when the user asks (the annotations menu edits a note or removes an item
at once, with a short notice), and only through KOReader's own API. In the *.sdr folders
(4.10.18, review LM-core M11):
 - summary.status, on the user's request (Data.setBookStatus, as KOReader's «Book
   status»; «Da leggere» = "new", set back to "reading" when the book is opened);
 - abx_weight_added, written automatically when a book opens with a bold theme
   (Themes.syncWeight): the weight a theme added to that book, removed with the bold;
   abx_weight_applied: the weight reached, to know one changed by hand since;
 - abx_layout_before / abx_layout_applied (Personalizza's line spacing, margins, word
   spacing and columns); librimela_layout_off: taken off with the themes, to be given again;
 - librimela_night_colors (Comics: who chose the night colours of a comic) and
   librimela_header_room (Header: the top margin was enough, or raised once);
 - the typography events a theme sends (font, weight, spacing): KOReader itself saves
   them in the sidecar, as when the user changes them by hand.
«Elimina…» in the Libreria deletes a book file with KOReader's own dialog, which asks.
--]]
local DataStorage = require("datastorage")
local ffiutil = require("ffi/util")
local lfs = require("libs/libkoreader-lfs")
local util = require("util")
local Settings = require("librimela/settings")
local logger = require("logger")

local Backup = {}

Backup.dir = DataStorage:getSettingsDir() .. "/librimela_backup"

-- KOReader settings the plugin may change, grouped by feature.
Backup.KEYS = {
    profile_default = { "copt_font_size", "copt_line_spacing", "copt_h_page_margins",
                        "copt_t_page_margin", "copt_b_page_margin", "copt_word_spacing",
                        "cre_font", "text_lang_fallback" },
    highlights      = { "highlight_custom_colors", "highlight_color" },
    footer          = { "footer", "reader_footer_mode" },
    library         = { "filemanager_display_mode", "home_dir_display_name" },
    screensaver     = { "screensaver_type", "screensaver_show_message",
                        "screensaver_img_background", "screensaver_stretch_images" },
    eink            = { "full_refresh_count", "night_full_refresh_count",
                        "refresh_on_chapter_boundaries", "no_refresh_on_second_chapter_page",
                        "refresh_on_pages_with_images", "swipe_animations" },
    endofbook       = { "end_document_action" },
    exporter        = { "exporter" },
    wikipedia       = { "wikipedia_languages" },
    ui_font         = { "fontmap" },
}

local function mkdirp(path)
    if lfs.attributes(path, "mode") == "directory" then return true end
    return util.makePath(path)
end

--- Copy KOReader's main settings files once (first run) or on demand.
function Backup.fileBackup(force)
    if not force and Settings.read("file_backup_done") then return true end
    local stamp = os.date("%Y-%m-%d_%H%M%S")
    local dest = Backup.dir .. "/" .. stamp
    if not mkdirp(dest) then
        logger.warn("LibriMela: cannot create backup dir", dest)
        return false
    end
    -- make sure what we copy is what KOReader has in memory
    if G_reader_settings and G_reader_settings.flush then G_reader_settings:flush() end
    local sources = {
        DataStorage:getDataDir() .. "/settings.reader.lua",
        DataStorage:getSettingsDir() .. "/gestures.lua",
        DataStorage:getSettingsDir() .. "/profiles.lua",
    }
    local copied, failed, written = 0, {}, {}
    for _, src in ipairs(sources) do
        if lfs.attributes(src, "mode") == "file" then
            local name = src:match("([^/]+)$")
            written[#written + 1] = dest .. "/" .. name
            if Backup.copyChecked(src, dest .. "/" .. name) then
                copied = copied + 1
            else
                failed[#failed + 1] = name
            end
        end
    end
    if #failed > 0 then
        -- not marked as done: the next start tries again. 4.10.9: the incomplete folder is
        -- removed (only the files written here), so failed attempts do not pile up
        for _, p in ipairs(written) do os.remove(p) end
        if type(lfs.rmdir) == "function" then pcall(lfs.rmdir, dest) end
        logger.warn("LibriMela: backup incomplete, not copied:", table.concat(failed, ", "))
        return false, nil, failed
    end
    Settings.save("file_backup_done", stamp)
    Settings.flush()
    logger.info("LibriMela: backup of", copied, "files in", dest)
    return true, dest
end

--- Copy `src` to `dst` and confirm it: ffi/util.copyFile reports open errors but not write
--- errors (full disk), so the copy counts only if it has the same size as the source.
function Backup.copyChecked(src, dst, copy, attr)
    copy = copy or ffiutil.copyFile
    attr = attr or lfs.attributes
    local ok, err = pcall(copy, src, dst)
    if not ok or err then
        logger.warn("LibriMela: copy failed", src, err)
        return false
    end
    local a, b = attr(src, "size"), attr(dst, "size")
    return a ~= nil and a == b
end

--- Store previous values of a group of keys (first time only, so the
--- snapshot always holds the user's ORIGINAL values).
function Backup.snapshotGlobal(group)
    local skey = "backup_" .. group
    if Settings.read(skey) then return end
    local snap = { _taken = os.date("%Y-%m-%d %H:%M:%S") }
    for _, k in ipairs(Backup.KEYS[group] or {}) do
        local v = G_reader_settings:readSetting(k)
        snap[k] = type(v) == "table" and util.tableDeepCopy(v) or v
        snap["_has_" .. k] = G_reader_settings:has(k)
    end
    Settings.save(skey, snap)
    Settings.flush()
end

function Backup.getGlobal(group)
    return Settings.read("backup_" .. group)
end

--- Put back the original values of a group (deleting keys that did not exist).
function Backup.restoreGlobal(group)
    local snap = Backup.getGlobal(group)
    if not snap then return false end
    for _, k in ipairs(Backup.KEYS[group] or {}) do
        if snap["_has_" .. k] then
            local v = snap[k]
            G_reader_settings:saveSetting(k, type(v) == "table" and util.tableDeepCopy(v) or v)
        else
            G_reader_settings:delSetting(k)
        end
    end
    G_reader_settings:flush()
    Settings.save("backup_" .. group, nil)
    Settings.flush()
    return true
end

--- Restore every snapshot taken by the plugin. Returns the list of groups.
function Backup.restoreAll()
    local done = {}
    for group in pairs(Backup.KEYS) do
        if Backup.restoreGlobal(group) then table.insert(done, group) end
    end
    -- remove only OUR status bar preset; the backup preset stays (harmless)
    local presets = G_reader_settings:readSetting("footer_presets")
    if type(presets) == "table" then
        presets["LibriMela"] = nil
        presets["Apple Books"] = nil -- v2.x name
        G_reader_settings:saveSetting("footer_presets", presets)
    end
    G_reader_settings:flush()
    return done
end

return Backup
