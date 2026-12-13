--[[
LibriMela - «Correzione colori» (4.10.28): one setting, four levels, for colour
screens only (UI.colorOn()). Study: correzioni/colori-studio.md of the notes.

  Spenta  : nothing changes.
  Leggera : saturation 1.2 in comics/PDF that have colour pages (KOReader's own
            page saturation, in memory only) and for LibriMela's covers. No flash added.
  Media   : the default (the user's choice, D90). Saturation 1.35, plus the Kaleido
            colour waveform on colour pages only (4.10.29, decided page by page: a
            grey page after a colour cover does not flash); pictures of books keep
            their colour refresh only when they have colour (extras.installCalmImages).
  Forte   : saturation 1.5, plus screens with covers refresh in colour (flashui,
            GCC16 on the Colorsoft) when their page changes (not on every redraw).

What the user chose in a book wins: a book whose colours were set by hand
(«Colori pieni»/«Colori normali», KOReader's Dithering or Saturation) is left
alone. The mark is one doc setting, "librimela_color_choice", written by
noteChoice only when the user changes colours by hand; books with «Colori pieni»
or a saturation set before 4.10.28 count as chosen too. The correction itself
writes nothing: configurable and the sidecar keep their values.

Why (KOReader framebuffer_mxcfb.lua, Kindle MTK): the colour waveforms GLRC16 and
GCC16 are used only for dithered refreshes; "ui" refreshes never are, and the
driver does not detect colour content by itself. Too much saturation spoils the
contrast on GCC16 (koreader#11756): hence 1.5 at most.
]]

local Settings = require("librimela/settings")

local CF = {}

CF.KEY = "color_fix"
CF.DEFAULT = "medium" -- the user's choice (13/12/2026, simulation of the four levels on Kaleido 3)
CF.LEVELS = {
    { id = "off",    name = "Spenta", saturation = 1.0,  doc_waveform = false, screen_flash = false },
    { id = "light",  name = "Leggera", saturation = 1.2, doc_waveform = false, screen_flash = false },
    { id = "medium", name = "Media",  saturation = 1.35, doc_waveform = true,  screen_flash = false },
    { id = "strong", name = "Forte",  saturation = 1.5,  doc_waveform = true,  screen_flash = true },
}
CF.CHOICE_KEY = "librimela_color_choice"
CF.GRID = 24          -- sample points per side
CF.MIN_SPREAD = 24    -- max-min of r, g, b for a coloured point (sepia paper is ~15)
CF.MIN_SHARE = 0.03   -- share of coloured points for a colour page

local function byId(id)
    for _, l in ipairs(CF.LEVELS) do
        if l.id == id then return l end
    end
end

local function colorOn()
    local ok, UI = pcall(require, "librimela/ui")
    return ok and UI and type(UI.colorOn) == "function" and UI.colorOn() or false
end

--- The level chosen ("off" | "light" | "medium" | "strong"); an unknown value is the default.
function CF.level()
    local v = Settings.read(CF.KEY)
    return byId(v) and v or CF.DEFAULT
end

--- The level in force now: "off" on a grey screen.
function CF.params()
    if not colorOn() then return byId("off") end
    return byId(CF.level())
end

function CF.active() return CF.params().id ~= "off" end

--- For the UI API (MINOR 7): { level, saturation, screen_refresh }.
function CF.info()
    local p = CF.params()
    return { level = p.id, saturation = p.saturation, screen_refresh = p.screen_flash and "flashui" or "ui" }
end

--- Mode for the refresh of a whole screen: at Forte a page change ("ui") of a
-- screen with covers becomes "flashui" (the colour waveform; dither stays on).
-- 4.10.29 (review of 4.10.28, M4): only a page change (page_change true), not every
-- redraw (wake-up, a download that ends, a filter).
function CF.refreshMode(mode, has_images, page_change)
    if mode == "ui" and has_images and page_change and CF.params().screen_flash then return "flashui" end
    return mode
end

local function isRGB(bb)
    local okB, Blitbuffer = pcall(require, "ffi/blitbuffer")
    if not (okB and Blitbuffer and bb and type(bb.getType) == "function") then return false end
    local t = bb:getType()
    for _, k in ipairs({ "TYPE_BBRGB16", "TYPE_BBRGB24", "TYPE_BBRGB32" }) do
        if Blitbuffer[k] ~= nil and t == Blitbuffer[k] then return true end
    end
    return false
end

--- Saturate a colour blitbuffer in place (a cover, before it is drawn). Returns bb.
function CF.saturate(bb)
    if not bb then return nil end
    local s = CF.params().saturation
    if s ~= 1.0 and isRGB(bb) and type(bb.adjustSaturation) == "function" then
        pcall(bb.adjustSaturation, bb, s)
    end
    return bb
end

--- Is the area x, y, w, h of bb in colour? A grid of CF.GRID x CF.GRID points,
-- read only (well under a millisecond).
function CF.isColorBB(bb, x, y, w, h)
    if not (isRGB(bb) and type(bb.getPixel) == "function") then return false end
    w, h = math.min(w, bb:getWidth() - x), math.min(h, bb:getHeight() - y)
    if w <= 0 or h <= 0 then return false end
    local n, hits = 0, 0
    local need = CF.MIN_SHARE * CF.GRID * CF.GRID
    for j = 0, CF.GRID - 1 do
        local py = y + math.floor((j + 0.5) * h / CF.GRID)
        for i = 0, CF.GRID - 1 do
            local px = x + math.floor((i + 0.5) * w / CF.GRID)
            local ok, c = pcall(function() return bb:getPixel(px, py):getColorRGB32() end)
            if ok and c then
                n = n + 1
                local r, g, b = c.r, c.g, c.b
                if math.max(r, g, b) - math.min(r, g, b) >= CF.MIN_SPREAD then
                    hits = hits + 1
                    if hits >= need then return true end
                end
            end
        end
    end
    return false
end

--- The user set the colours of this book by hand: the correction leaves it alone.
function CF.noteChoice(ui)
    local ds = ui and ui.doc_settings
    if ds and type(ds.saveSetting) == "function" then ds:saveSetting(CF.CHOICE_KEY, true) end
    local st = ui and ui.view and ui.view._abx_colorfix
    if st then st.chosen = true end
end

--- A colour choice made by hand in this book: with LibriMela 4.10.28 or later (the
-- doc setting written by noteChoice) or before it (review of 4.10.28, M2): «Colori
-- pieni» (hw_dithering 1) or a saturation other than 1.0 in the book's settings.
-- «Colori normali» chosen before 4.10.28 is KOReader's default value: it cannot be
-- told apart.
local function chosen(ui)
    local ds = ui.doc_settings
    if ds and type(ds.readSetting) == "function" and ds:readSetting(CF.CHOICE_KEY) == true then return true end
    local conf = ui.document and ui.document.configurable or {}
    if tonumber(conf.hw_dithering) == 1 then return true end
    local sat = tonumber(conf.saturation)
    return sat ~= nil and sat ~= 1.0
end

--- The device can show the Kaleido colour waveform (Kindle Colorsoft): it needs
-- the dither hint, so hardware dithering too.
local function canWaveform()
    local ok, Device = pcall(require, "device")
    return ok and Device and Device.hasKaleidoWfm ~= nil and Device:hasKaleidoWfm()
        and Device.canHWDither ~= nil and Device:canHWDither() and true or false
end

-- The book's own saturation (what KOReader would use without the correction).
local function bookSaturation(ui)
    local conf = ui.document and ui.document.configurable or {}
    return tonumber(conf.saturation) or 1.0
end

local function setSaturation(view, s)
    if type(view.onSaturationUpdate) == "function" then
        view:onSaturationUpdate(s, true)
    elseif view.state then
        view.state.saturation = s -- KOReader before page saturation (v2026.03): no effect
    end
end

-- Page (and frame, with the zoom «Larghezza») on screen: same key as Comics.
local function frameKey(view)
    local stt, va = view.state, view.visible_area
    return tostring(stt and stt.page) .. (va and (":" .. tostring(va.x) .. ":" .. tostring(va.y)) or "")
end

--- Paint hook for documents with pages (comics, PDF). 4.10.29 (review of 4.10.28,
-- A1/M1): the decision is taken page by page. Every new page is looked at once, after
-- it is drawn (the verdict is kept per page); only a colour page gets the colour
-- waveform (dither hint) and, the first time it is shown, its full refresh (one
-- flash, GCC16 on the Colorsoft). The document's own dithering is never forced, so
-- neither KOReader nor Comics flash the grey pages. The saturation applies to the
-- whole document once a colour page has been seen (it does nothing to grey pages).
-- The level is read at every paint, so a level changed while reading applies at once
-- (M3); a choice made by hand in the book stops the correction (B2).
function CF.install(plugin)
    local ui = plugin and plugin.ui
    local view = ui and ui.view
    if not (ui and ui.paging and view and view.paintTo) or rawget(view, "_abx_colorfix") then return end
    local st = { pages = {}, color_doc = false, sat = nil, last_key = nil }
    view._abx_colorfix = st
    local cls_paint = view.paintTo
    view.paintTo = function(this, bb, x, y)
        cls_paint(this, bb, x, y)
        if not ui.document then return end
        local UIManager = require("ui/uimanager")
        if not st.chosen and chosen(ui) then st.chosen = true end
        local p = st.chosen and byId("off") or CF.params()
        local key = frameKey(this)
        local first = key ~= st.last_key
        st.last_key = key
        local color = false
        if p.id ~= "off" then
            color = st.pages[key]
            if color == nil then
                local d = this.dimen
                local w = d and d.w or (bb.getWidth and bb:getWidth()) or 0
                local h = d and d.h or (bb.getHeight and bb:getHeight()) or 0
                color = CF.isColorBB(bb, d and d.x or x or 0, d and d.y or y or 0, w, h)
                st.pages[key] = color
            end
            if color then st.color_doc = true end
        end
        local wave = color and p.doc_waveform and canWaveform()
        if wave then this.dialog.dithered = true end
        local flash = wave and first and not this.page_scroll and Settings.isOn("comic_color_refresh")
        -- saturation: the level's once a colour page was seen, the book's otherwise
        local want = (p.id ~= "off" and st.color_doc and p.saturation ~= 1.0) and p.saturation or nil
        if want ~= st.sat then
            setSaturation(this, want or bookSaturation(ui))
            st.sat = want
            -- the page is drawn again with the new saturation; a colour page with the waveform
            -- gets its one full refresh there
            UIManager:setDirty(this.dialog, flash and "full" or "ui")
            return
        end
        if flash then UIManager:setDirty(nil, "full") end
    end
end

return CF
