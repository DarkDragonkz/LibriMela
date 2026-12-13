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

-- What applyCoverGrid wrote, as Cover Browser reads it back: true is stored as "Y",
-- numbers come back through tonumber. The same values in every version that had the
-- grid (review of 4.10.28, checked on all 101): Apple Books Experience 2.x (1bc327b,
-- abx/library.lua, whose copy is migrated) and LibriMela from 3.0.0 (9cf47db) to 4.10.26.
Library.GRID = {
    filemanager_display_mode = "mosaic_image", history_display_mode = "mosaic_image",
    collection_display_mode = "mosaic_image", unified_display_mode = "Y",
    show_progress_in_mosaic = "Y", hide_file_info = "Y", nb_cols_portrait = 3,
    nb_rows_portrait = 3, nb_cols_landscape = 5, nb_rows_landscape = 2,
}
Library.KEY_NAMES = {
    filemanager_display_mode = "vista del file manager", history_display_mode = "vista della cronologia",
    collection_display_mode = "vista delle raccolte", unified_display_mode = "stessa vista ovunque",
    show_progress_in_mosaic = "avanzamento nel mosaico", hide_file_info = "informazioni sui file",
    nb_cols_portrait = "colonne in verticale", nb_rows_portrait = "righe in verticale",
    nb_cols_landscape = "colonne in orizzontale", nb_rows_landscape = "righe in orizzontale",
}

local function asStored(v)
    if v == true then return "Y" end
    return tonumber(v) or v
end

--- 4.10.18 (review LM-core B3): `quiet` from «Ripristina tutto», whose own window
--- already says what was restored and asks for the restart.
--- 4.10.22: true = restored; nil = no copy to restore; false = a copy that cannot go
-- back now (Cover Browser off), kept for a later try.
--- 4.10.28 (review of 4.10.27): like the gestures, a key goes back only while it still
-- holds the grid's value: what the user changed in Cover Browser afterwards stays. The
-- second value lists the keys left as they were. A damaged copy (not a table) touches
-- nothing. The copy is removed only after every key is written (an error keeps it).
--- 4.10.30 (review of 4.10.28, B5): a damaged copy returns false, nil and the reason,
-- so «Ripristina tutto» names it instead of announcing «completato».
function Library.restoreCoverGrid(_plugin, quiet)
    local snap = Settings.read("backup_coverbrowser")
    if snap ~= nil and type(snap) ~= "table" then
        logger.warn("LibriMela: backup_coverbrowser is not a table, left as it is:", type(snap))
        if not quiet then UIManager:show(InfoMessage:new{ text = "Backup della griglia non valido: Cover Browser non è stato toccato." }) end
        return false, nil, "backup non valido, Cover Browser non toccato"
    end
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
    local kept = {}
    for _, k in ipairs(CB_KEYS) do
        if asStored(BIM:getSetting(k)) ~= Library.GRID[k] then
            -- changed after the grid (by the user; an empty value is also how Cover
            -- Browser stores an option turned off, or a database made again)
            table.insert(kept, k)
        else
            local v
            if snap.v == 2 then
                if not (snap.absent and snap.absent[k]) and snap.values then v = snap.values[k] end
            else
                v = snap[k] ~= false and snap[k] or nil -- snapshot of an older version
            end
            BIM:saveSetting(k, v)
        end
    end
    Settings.save("backup_coverbrowser", nil)
    Settings.flush()
    logger.info("LibriMela: cover browser settings restored; left as set by the user:", table.concat(kept, ","))
    if not quiet then
        local text = "Impostazioni originali di Cover Browser ripristinate. Riavvia KOReader."
        if #kept > 0 then
            local names = {}
            for _, k in ipairs(kept) do table.insert(names, Library.KEY_NAMES[k] or k) end
            text = text .. "\n\nLasciate come sono ora, perché non avevano più il valore della griglia: " .. table.concat(names, ", ") .. "."
        end
        UIManager:show(InfoMessage:new{ text = text })
    end
    return true, kept
end

return Library
