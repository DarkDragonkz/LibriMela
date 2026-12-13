--[[
LibriMela - Cover Browser settings given back.

Up to 4.10.26 LibriMela could apply its own grid to KOReader's Cover Browser
(«Griglia «LibriMela»») and saved the original values in `backup_coverbrowser`.
4.10.27 (D89) removed the grid, the library status and the rounded-covers patch;
only the way back stays, for whoever applied the grid: «Ripristina griglia
precedente» and its part in «Ripristina tutto».
--]]
local Settings = require("librimela/settings")
local UIManager = require("ui/uimanager")
local InfoMessage = require("ui/widget/infomessage")
local logger = require("logger")

local Library = {}

local CB_KEYS = { "filemanager_display_mode", "history_display_mode", "collection_display_mode",
                  "unified_display_mode", "show_progress_in_mosaic", "nb_cols_portrait",
                  "nb_rows_portrait", "nb_cols_landscape", "nb_rows_landscape", "hide_file_info" }

local function getBIM()
    local ok, BIM = pcall(require, "bookinfomanager")
    if ok and BIM and BIM.getSetting and BIM.saveSetting then return BIM end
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
