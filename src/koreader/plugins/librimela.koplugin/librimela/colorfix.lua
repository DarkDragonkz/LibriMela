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
CF.MIN_SPREAD = 24    -- distance of a coloured point from the page's tint (opponent axes)
CF.MIN_SHARE = 0.03   -- share of coloured points for a colour page
CF.VIVID_TINT = 0.5   -- tint of the whole page (share of its lightness) that is colour by itself;
                      -- yellowed paper is ~0.07, strong sepia ~0.3, a blue cover >1
CF.CACHE_MAX = 2000   -- verdicts kept per document (review of 4.10.29, N7)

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
-- read only (well under a millisecond). 4.10.30 (review of 4.10.29, N1): an even tint
-- of the whole page (yellowed or sepia paper of a scan) is not colour. Opponent axes
-- r-g and (r+g)/2-b; the page's tint is a share of the lightness. A point between
-- neutral grey and that tint (black ink, grey screentone, the paper) is not colour; one
-- of another hue, or more saturated than the paper, is. A page whose dominant tint is
-- itself vivid (a cover in one strong colour) counts as colour.
function CF.isColorBB(bb, x, y, w, h)
    if not (isRGB(bb) and type(bb.getPixel) == "function") then return false end
    w, h = math.min(w, bb:getWidth() - x), math.min(h, bb:getHeight() - y)
    if w <= 0 or h <= 0 then return false end
    local A, B, Lt = {}, {}, {}
    local sa, sb, sl = 0, 0, 0
    for j = 0, CF.GRID - 1 do
        local py = y + math.floor((j + 0.5) * h / CF.GRID)
        for i = 0, CF.GRID - 1 do
            local px = x + math.floor((i + 0.5) * w / CF.GRID)
            local ok, c = pcall(function() return bb:getPixel(px, py):getColorRGB32() end)
            if ok and c then
                local r, g, bl = c.r, c.g, c.b
                local ca, cb, l = r - g, (r + g) / 2 - bl, (r + g + bl) / 3
                local n = #A + 1
                A[n], B[n], Lt[n] = ca, cb, l
                sa, sb, sl = sa + ca, sb + cb, sl + l
            end
        end
    end
    local n = #A
    if n == 0 then return false end
    local ta, tb = 0, 0 -- the page's tint per unit of lightness
    if sl > 0 then ta, tb = sa / sl, sb / sl end
    if ta * ta + tb * tb >= CF.VIVID_TINT * CF.VIVID_TINT then return true end
    -- a point is colour when it leaves the segment from neutral grey to the paper's tint
    -- at its lightness: another hue (across the tint), or the tint's hue more saturated
    -- than the paper, or the opposite hue. Ink, screentone and paper of any tint stay grey.
    local need, hits, S = CF.MIN_SHARE * n, 0, CF.MIN_SPREAD
    local tn = math.sqrt(ta * ta + tb * tb)
    local ua, ub = 0, 0
    if tn >= 0.02 then ua, ub = ta / tn, tb / tn end
    for k = 1, n do
        local ca, cb = A[k], B[k]
        local hit
        if ua == 0 and ub == 0 then
            hit = ca * ca + cb * cb >= S * S
        else
            local along, across = ca * ua + cb * ub, ca * ub - cb * ua
            hit = math.abs(across) >= S or along <= -S or along >= tn * Lt[k] + S
        end
        if hit then
            hits = hits + 1
            if hits >= need then return true end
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

-- Page (and frame, with the zoom «Larghezza») on screen: same key as Comics. 4.10.30
-- (review of 4.10.29, N5): in continuous view, every page shown and its visible part,
-- so the verdict is on what is on the screen.
local function frameKey(view)
    if view.page_scroll and type(view.page_states) == "table" and #view.page_states > 0 then
        local parts = { "s" }
        for _, ps in ipairs(view.page_states) do
            local va = type(ps) == "table" and ps.visible_area
            parts[#parts + 1] = tostring(type(ps) == "table" and ps.page)
                .. (va and (":" .. tostring(va.x) .. ":" .. tostring(va.y)) or "")
        end
        return table.concat(parts, "|")
    end
    local stt, va = view.state, view.visible_area
    return tostring(stt and stt.page) .. (va and (":" .. tostring(va.x) .. ":" .. tostring(va.y)) or "")
end

--- Paint hook for documents with pages (comics, PDF), decided page by page (4.10.29,
-- review of 4.10.28 A1/M1). 4.10.30 (review of 4.10.29):
-- - N1: a page not seen yet is drawn with the book's own saturation and judged on those
--   pixels, with a check that ignores an even paper tint; the level's saturation then
--   applies to colour pages only (set before drawing a page already judged).
-- - N4: a page judged in colour is drawn again with the level's saturation in the same
--   paint (a redraw asked to UIManager inside paintTo is dropped, and one asked after it
--   added a second flash when a book opens on a colour cover).
-- - N6: a colour page (or frame) gets its full refresh (one flash, GCC16 on the
--   Colorsoft) every time you arrive on it, as Comics did; grey pages never.
-- - N7: at most CF.CACHE_MAX verdicts, then the cache starts again.
-- The document's own dithering is never forced, so neither KOReader nor Comics flash
-- the grey pages. The level is read at every paint (a level changed while reading
-- applies at once); a choice made by hand in the book stops the correction.
function CF.install(plugin)
    local ui = plugin and plugin.ui
    local view = ui and ui.view
    if not (ui and ui.paging and view and view.paintTo) or rawget(view, "_abx_colorfix") then return end
    local st = { pages = {}, count = 0, sat = nil, last_key = nil }
    view._abx_colorfix = st
    local cls_paint = view.paintTo
    view.paintTo = function(this, bb, x, y)
        if not ui.document then return cls_paint(this, bb, x, y) end
        local UIManager = require("ui/uimanager")
        if not st.chosen and chosen(ui) then st.chosen = true end
        local p = st.chosen and byId("off") or CF.params()
        local key = frameKey(this)
        local first = key ~= st.last_key
        st.last_key = key
        local level_sat = (p.id ~= "off" and p.saturation ~= 1.0) and p.saturation or nil
        local color = nil
        if p.id ~= "off" then color = st.pages[key] end
        -- saturation before drawing: the level's on a page known to be in colour, the
        -- book's otherwise (a page not judged yet is judged on its own pixels)
        local want = color == true and level_sat or nil
        if want ~= st.sat then
            setSaturation(this, want or bookSaturation(ui))
            st.sat = want
        end
        cls_paint(this, bb, x, y)
        if p.id == "off" then return end
        if color == nil then
            local d = this.dimen
            local w = d and d.w or (bb.getWidth and bb:getWidth()) or 0
            local h = d and d.h or (bb.getHeight and bb:getHeight()) or 0
            color = CF.isColorBB(bb, d and d.x or x or 0, d and d.y or y or 0, w, h)
            if st.count >= CF.CACHE_MAX then st.pages, st.count = {}, 0 end
            st.pages[key] = color
            st.count = st.count + 1
            if color and level_sat and st.sat ~= level_sat then
                -- judged in colour on the book's saturation: drawn again at once with the
                -- level's, in this same paint (no second refresh, nothing asked to UIManager)
                setSaturation(this, level_sat)
                st.sat = level_sat
                cls_paint(this, bb, x, y)
            end
        end
        local wave = color and p.doc_waveform and canWaveform()
        if wave then this.dialog.dithered = true end
        local flash = wave and first and not this.page_scroll and Settings.isOn("comic_color_refresh")
        if flash then UIManager:setDirty(nil, "full") end
    end
end

return CF
