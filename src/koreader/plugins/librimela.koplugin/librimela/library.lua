--[[
LibriMela - library / home screen.

This plugin does NOT build a second library: it reuses KOReader's metadata
(BookInfoManager cache, history, collections, statistics) through the
library plugin the user prefers.

Verified incompatibility (source code, nov. 2026):
  * ProjectTitle  main.lua: returns { disabled = true } unless the core
    "coverbrowser" plugin is DISABLED.
  * Bookshelf     README/_meta: needs the core "coverbrowser" plugin ENABLED.
  => ProjectTitle and Bookshelf can never run together. Pick one.

Modes:
  "bookshelf"    -> recommended: Home, Continue reading, shelves, series,
                    collections, reading goal/streak micro-modules. Use the
                    "Apple Books" theme pack shipped in opzionali/.
  "coverbrowser" -> lightweight: native mosaic grid + our rounded-covers patch.
  "projecttitle" -> alternative file browser (needs coverbrowser disabled).
--]]
local Settings = require("librimela/settings")
local UIManager = require("ui/uimanager")
local InfoMessage = require("ui/widget/infomessage")
local ConfirmBox = require("ui/widget/confirmbox")
local logger = require("logger")

local Library = {}

local function pluginDisabled(name)
    local d = G_reader_settings:readSetting("plugins_disabled")
    return type(d) == "table" and d[name] == true
end

--- What is installed/active, from the running UI and KOReader's settings.
function Library.detect(ui)
    local cb = ui.coverbrowser
    local cb_path = cb and cb.path or ""
    local real_cb = cb ~= nil and cb_path:match("coverbrowser%.koplugin/?$") ~= nil
    return {
        coverbrowser = real_cb,
        coverbrowser_disabled = pluginDisabled("coverbrowser"),
        projecttitle = (cb ~= nil and not real_cb) or package.loaded["ptutil"] ~= nil,
        bookshelf = ui.bookshelf ~= nil,
    }
end

function Library.describe(ui)
    local d = Library.detect(ui)
    local lines = {
        "Libreria rilevata:",
        "• Cover Browser (nativo): " .. (d.coverbrowser and "attivo" or (d.coverbrowser_disabled and "disattivato" or "non attivo")),
        "• Bookshelf: " .. (d.bookshelf and "attivo" or "non installato/attivo"),
        "• ProjectTitle: " .. (d.projecttitle and "attivo" or "non installato/attivo"),
        "",
    }
    if d.bookshelf and d.projecttitle then
        table.insert(lines, "ATTENZIONE: Bookshelf e ProjectTitle non possono funzionare insieme (Bookshelf richiede Cover Browser attivo, ProjectTitle lo richiede disattivato). Disattivane uno da Strumenti > Gestione plugin.")
    elseif d.bookshelf then
        table.insert(lines, "Consigliato: Bookshelf > Tema > «Apple Books» (cartella opzionali/bookshelf-theme del pacchetto) e Impostazioni > Avvia con: bookshelf.")
    elseif d.projecttitle then
        table.insert(lines, "ProjectTitle attivo: la griglia di copertine è gestita da ProjectTitle.")
    elseif d.coverbrowser then
        table.insert(lines, "Puoi applicare la «Griglia LibriMela» (copertine 3×3 con avanzamento). Per gli angoli arrotondati copia opzionali/patches/2-applebooks-covers.lua in koreader/patches/.")
    end
    return table.concat(lines, "\n")
end

local CB_KEYS = { "filemanager_display_mode", "history_display_mode", "collection_display_mode",
                  "unified_display_mode", "show_progress_in_mosaic", "nb_cols_portrait",
                  "nb_rows_portrait", "nb_cols_landscape", "nb_rows_landscape", "hide_file_info" }

local function getBIM()
    local ok, BIM = pcall(require, "bookinfomanager")
    if ok and BIM and BIM.getSetting and BIM.saveSetting then return BIM end
end

--- Apple-like grid with the native Cover Browser (FileManager only).
function Library.applyCoverGrid(plugin)
    local ui = plugin.ui
    local d = Library.detect(ui)
    if not d.coverbrowser then
        UIManager:show(InfoMessage:new{ text = "Cover Browser nativo non attivo: con Bookshelf o ProjectTitle la griglia è gestita da loro." })
        return
    end
    local BIM = getBIM()
    if not BIM then
        UIManager:show(InfoMessage:new{ text = "Impossibile accedere alle impostazioni di Cover Browser." })
        return
    end
    if not Settings.read("backup_coverbrowser") then
        -- 4.10.7 (S-14): a value set to false by the user stays false (not "absent")
        local snap = { v = 2, values = {}, absent = {} }
        for _, k in ipairs(CB_KEYS) do
            local v = BIM:getSetting(k)
            if v == nil then snap.absent[k] = true else snap.values[k] = v end
        end
        Settings.save("backup_coverbrowser", snap)
        Settings.flush()
    end
    BIM:saveSetting("unified_display_mode", true)
    BIM:saveSetting("show_progress_in_mosaic", true)
    BIM:saveSetting("hide_file_info", true)
    BIM:saveSetting("nb_cols_portrait", 3)
    BIM:saveSetting("nb_rows_portrait", 3)
    BIM:saveSetting("nb_cols_landscape", 5)
    BIM:saveSetting("nb_rows_landscape", 2)
    BIM:saveSetting("history_display_mode", "mosaic_image")
    BIM:saveSetting("collection_display_mode", "mosaic_image")
    BIM:saveSetting("filemanager_display_mode", "mosaic_image")
    UIManager:show(ConfirmBox:new{
        text = "Griglia «LibriMela» salvata.\nRiavviare KOReader ora per applicarla?",
        ok_text = "Riavvia",
        cancel_text = "Più tardi",
        ok_callback = function()
            UIManager:askForRestart()
        end,
    })
end

--- 4.10.18 (review LM-core B3): `quiet` from «Ripristina tutto», whose own window
--- already says what was restored and asks for the restart.
--- 4.10.22: true = restored; nil = no copy to restore; false = a copy that cannot go
-- back now (Cover Browser off), kept for a later try.
function Library.restoreCoverGrid(_plugin, quiet)
    local snap = Settings.read("backup_coverbrowser")
    if not snap then
        if not quiet then UIManager:show(InfoMessage:new{ text = "Nessun backup della griglia da ripristinare." }) end
        return nil
    end
    local BIM = getBIM()
    if not BIM then
        if not quiet then
            UIManager:show(InfoMessage:new{ text = "Griglia non ripristinata: Cover Browser non è attivo. Attivalo tra i plugin di KOReader e riprova." })
        end
        return false
    end
    for _, k in ipairs(CB_KEYS) do
        local v
        if snap.v == 2 then
            if not (snap.absent and snap.absent[k]) and snap.values then v = snap.values[k] end
        else
            v = snap[k] ~= false and snap[k] or nil -- snapshot of an older version
        end
        BIM:saveSetting(k, v)
    end
    Settings.save("backup_coverbrowser", nil)
    Settings.flush()
    logger.info("LibriMela: cover browser settings restored")
    if not quiet then
        UIManager:show(InfoMessage:new{ text = "Impostazioni originali di Cover Browser ripristinate. Riavvia KOReader." })
    end
    return true
end

return Library
