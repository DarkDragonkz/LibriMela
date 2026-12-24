--[[
LibriMela - highlights and selection menu.

* Palette, two paths depending on the KOReader version:
  - recent builds (nightly / master after v2026.07.1) support renaming/recolouring the
    9 highlight colours natively (G_reader_settings "highlight_custom_colors",
    class field ReaderHighlight.custom_colors): we fill that table after a
    backup, and names become Giallo/Verde/Blu/Rosa/Viola.
  - v2026.07.1 and older have no such setting: ReaderHighlight resolves
    colours at draw time through Blitbuffer.colorFromName() ->
    Blitbuffer.HIGHLIGHT_COLORS (verified in koreader v2026.07.1 and
    koreader-base). We change those entries IN MEMORY at every start while
    the option is on; nothing is written in KOReader's settings, and names
    stay KOReader's (Rosso for the "red" slot).
  Existing highlights keep their colour NAME, so they simply show the new
  shade; nothing in the book's annotations is rewritten.
* Selection menu: ReaderHighlight builds its popup from _highlight_buttons,
  ordered by key (ffiUtil.orderedPairs). We only re-key the core buttons to
  get the iOS 26 order: Evidenzia, Nota, Traduci, Dizionario, Copia, Cerca,
  Condividi, Seleziona. Buttons added by other plugins are left untouched.
--]]
local Blitbuffer = require("ffi/blitbuffer")
local Settings = require("librimela/settings")
local UIManager = require("ui/uimanager")
local Notification = require("ui/widget/notification")
local util = require("util")

local HL = {}

-- name, slot (KOReader colour id), Apple-faithful code, Colorsoft-tuned code
-- The E-Ink codes are more saturated: Kaleido 3 colour filters roughly halve
-- the perceived chroma, pastel Apple tints would look grey. To be checked on
-- the device with the calibration book (docs/archivio/09-checklist-test.md).
HL.PALETTE = {
    { slot = "yellow", name = "Giallo", apple = "#FFE36E", eink = "#FFCC00" },
    { slot = "green",  name = "Verde",  apple = "#A8E6A1", eink = "#6FD86A" },
    { slot = "blue",   name = "Blu",    apple = "#A8D1FF", eink = "#5AAEFF" },
    { slot = "red",    name = "Rosa",   apple = "#FFB3CF", eink = "#FF77AA" },
    { slot = "purple", name = "Viola",  apple = "#D6BBFB", eink = "#B784FF" },
}

function HL.supportsCustomColors()
    local ok, RH = pcall(require, "apps/reader/modules/readerhighlight")
    return ok and type(RH) == "table" and type(rawget(RH, "custom_colors")) == "table"
end

local original_bb_colors -- Blitbuffer.HIGHLIGHT_COLORS before our runtime change

--- Older KOReader: recolour in memory (re-applied by main.lua at each start).
function HL.applyRuntime(which)
    local t = Blitbuffer.HIGHLIGHT_COLORS
    if type(t) ~= "table" then return false end
    if not original_bb_colors then
        original_bb_colors = {}
        for k, v in pairs(t) do original_bb_colors[k] = v end
    end
    for _, c in ipairs(HL.PALETTE) do
        t[c.slot] = (which == "apple") and c.apple or c.eink
    end
    return true
end

function HL.restoreRuntime()
    local t = Blitbuffer.HIGHLIGHT_COLORS
    if original_bb_colors and type(t) == "table" then
        for k, v in pairs(original_bb_colors) do t[k] = v end
    end
end

--- At start-up, only when a palette was applied in memory (older KOReader).
-- After an update to a build with native custom colours (nightly), the
-- palette moves ONCE into KOReader's own "highlight_custom_colors" (with
-- backup), where the user can then rename/recolour it from KOReader itself.
function HL.syncRuntime(which)
    if HL.supportsCustomColors() then
        HL.applyPalette(which, true)
    else
        HL.applyRuntime(which)
    end
end

function HL.applyPalette(which, silent)
    which = which or Settings.read("highlight_palette")
    if HL.supportsCustomColors() then
        require("librimela/backup").snapshotGlobal("highlights")
        local custom = G_reader_settings:readSetting("highlight_custom_colors", {})
        -- ReaderHighlight keeps a reference to this very table (class field
        -- custom_colors), so we modify it in place for a live update.
        for _, c in ipairs(HL.PALETTE) do
            custom[c.slot] = { name = c.name, code = (which == "apple") and c.apple or c.eink }
        end
        G_reader_settings:saveSetting("highlight_custom_colors", custom)
        Settings.save("runtime_palette", nil)
    else
        HL.applyRuntime(which)
        Settings.save("runtime_palette", which)
    end
    if not G_reader_settings:has("highlight_color") then
        require("librimela/backup").snapshotGlobal("highlights")
        G_reader_settings:saveSetting("highlight_color", "yellow")
    end
    Settings.save("highlight_palette", which)
    Settings.flush()
    if not silent then
        UIManager:show(Notification:new{ text = "Colori delle evidenziazioni aggiornati." })
    end
end

--- "native" on builds with highlight_custom_colors, else "runtime".
function HL.mode()
    return HL.supportsCustomColors() and "native" or "runtime"
end

-- A colour of LibriMela's palette, not one the user chose in its place afterwards.
local function isOurs(slot, colour)
    local code = type(colour) == "table" and type(colour.code) == "string" and colour.code:upper()
    return code and (code == slot.apple or code == slot.eink) or false
end

--- The colours from before LibriMela's palette, only where the palette still is: a colour
-- the user chose in KOReader afterwards stays (also with a copy left by an older version).
-- The copy is used up, and the next palette takes a new one. Returns true when there was a copy. Without one LibriMela never wrote KOReader's
-- table: what is in it is the user's own and stays.
function HL.restorePalette()
    HL.restoreRuntime()
    Settings.save("runtime_palette", nil)
    local saved = require("librimela/backup").getGlobal("highlights")
    if saved then
        if HL.supportsCustomColors() then
            -- in place, as in applyPalette: ReaderHighlight keeps this very table
            local custom = G_reader_settings:readSetting("highlight_custom_colors", {})
            local before = type(saved.highlight_custom_colors) == "table" and saved.highlight_custom_colors or {}
            for _, c in ipairs(HL.PALETTE) do
                if isOurs(c, custom[c.slot]) then
                    custom[c.slot] = before[c.slot] and util.tableDeepCopy(before[c.slot]) or nil
                end
            end
            G_reader_settings:saveSetting("highlight_custom_colors", custom)
        end
        -- applyPalette sets KOReader's default colour only where there was none
        if not saved._has_highlight_color and G_reader_settings:readSetting("highlight_color") == "yellow" then
            G_reader_settings:delSetting("highlight_color")
        end
        G_reader_settings:flush() -- before the copy goes
        Settings.save("backup_highlights", nil)
    end
    Settings.flush()
    UIManager:show(Notification:new{ text = "Colori originali delle evidenziazioni ripristinati." })
    return saved ~= nil
end

-- core key -> key in the order of Apple Books on iOS 26 (iPhone User Guide,
-- "Annotare i libri": Evidenzia, Aggiungi nota, Traduci, then Cerca, Copia,
-- Condividi). KOReader's Dizionario is Apple's "Cerca" (look up); its
-- in-book search follows. Unknown keys (other plugins) are not touched.
HL.REKEY = {
    ["02_highlight"]  = "01_highlight",
    ["04_add_note"]   = "02_add_note",
    ["07_translate"]  = "03_translate",
    ["06_dictionary"] = "04_dictionary",
    ["03_copy"]       = "05_copy",
    ["12_search"]     = "06_search",
    ["08_share_text"] = "07_share_text",
    ["01_select"]     = "08_select",
    ["05_wikipedia"]  = "09_wikipedia",
}

-- Remember which button tables were already re-keyed. NEVER store a flag
-- inside _highlight_buttons itself: every value there is called as a function.
local reordered = setmetatable({}, { __mode = "k" })

function HL.reorderSelectionMenu(ui)
    local hl = ui.highlight
    if not (hl and type(hl._highlight_buttons) == "table") then return end
    local b = hl._highlight_buttons
    if reordered[b] then return end
    local moved = {}
    for old, new in pairs(HL.REKEY) do
        if type(b[old]) == "function" and b[new] == nil then
            moved[new] = b[old]
            b[old] = nil
        end
    end
    for k, fn in pairs(moved) do b[k] = fn end
    reordered[b] = true
end

return HL
