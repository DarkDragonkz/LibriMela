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
CF.BOOK_KEY = "librimela_color_book" -- «Questo libro»: nil (automatico) | "color" | "grey" (4.10.34)
CF.GRID = 24          -- sample points per side
CF.EDGE = 0.04        -- share of each side of the page left out: scanner borders, margins (4.10.34)
CF.MIN_SPREAD = 24    -- a tint: at least this far from neutral grey (opponent axes)
CF.VIVID_SPREAD = 48  -- a vivid colour: at least this far from every possible paper (4.10.34)
CF.PAPER_TINT = 0.45  -- the strongest warm tint of a paper (share of the luma): dark sepia ~0.43
CF.MIN_SHARE = 0.03   -- share of the page's points for a colour signal
CF.CACHE_MAX = 2000   -- verdicts kept per document (review of 4.10.29, N7)
CF.FRINGE_PX = 1      -- neighbours looked at to tell a colour area from a fringe (4.10.31, R3; 1 px since 4.10.32, S5)
-- the hue of yellowed, sepia and pinkish papers (about 55°: yellowed ~64°, sepia ~60°, pinkish ~43°)
local WARM_A, WARM_B = 0.574, 0.819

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
-- read only (a few milliseconds). Opponent axes r-g and (r+g)/2-b, compared with the luma.
-- 4.10.34 (review of 4.10.33, the user's choice «Semplificare»): in doubt a page is black
-- and white. Colour needs a strong signal, on at least CF.MIN_SHARE of the points:
-- - a vivid colour, at least CF.VIVID_SPREAD away from every possible paper (from neutral
--   grey to a warm tint of CF.PAPER_TINT of the luma: white, yellowed, sepia, dark sepia,
--   pinkish; bluish and lavender papers are closer to grey than that);
-- - or two tints (at least CF.MIN_SPREAD from grey) of clearly different hues: one tint
--   alone looks like a tinted paper, however much of the page it covers (very pale pastel
--   pages stay grey: L-05, «Questo libro: a colori»).
-- Nothing depends on the lightest points: white bands, scanner borders and dust are neutral.
-- - The edges (CF.EDGE of each side) are left out: scanner borders and margins.
-- - The saturation bb was drawn with (`sat`) is undone point by point (4.10.31, R1): where
--   KOReader clipped a channel the colour found is less vivid than the original, never more.
-- - A point counts only with a neighbour of the same kind CF.FRINGE_PX away both across and
--   along (4.10.31, R3: a scanner's misaligned channels leave thin fringes along the ink).
function CF.isColorBB(bb, x, y, w, h, sat)
    if not (isRGB(bb) and type(bb.getPixel) == "function") then return false end
    local W, H = bb:getWidth(), bb:getHeight()
    local ex, ey = math.floor(w * CF.EDGE), math.floor(h * CF.EDGE)
    x, y, w, h = x + ex, y + ey, w - 2 * ex, h - 2 * ey
    w, h = math.min(w, W - x), math.min(h, H - y)
    if w <= 0 or h <= 0 then return false end
    sat = tonumber(sat) or 1.0
    if sat <= 0 then sat = 1.0 end
    local function read(px, py)
        if px < 0 or py < 0 or px >= W or py >= H then return nil end
        local ok, c = pcall(function() return bb:getPixel(px, py):getColorRGB32() end)
        if not (ok and c) then return nil end
        local r, g, bl = c.r, c.g, c.b
        local l = (4898 * r + 9618 * g + 1869 * bl) / 16384
        r, g, bl = l + (r - l) / sat, l + (g - l) / sat, l + (bl - l) / sat
        return r - g, (r + g) / 2 - bl, l
    end
    local S, V = CF.MIN_SPREAD, CF.VIVID_SPREAD
    local function tint(ca, cb) return ca * ca + cb * cb >= S * S end
    local function vivid(ca, cb, l)
        local along, across = ca * WARM_A + cb * WARM_B, ca * WARM_B - cb * WARM_A
        local top = CF.PAPER_TINT * l
        local over = along < 0 and -along or (along > top and along - top or 0)
        return over * over + across * across >= V * V
    end
    -- a colour area goes on across both axes; a fringe along a line is thin across it
    local d = CF.FRINGE_PX
    local function area(ca, cb, px, py, kind)
        local function alike(ox, oy)
            local na, nb, nl = read(px + ox, py + oy)
            return na ~= nil and kind(na, nb, nl) and ca * na + cb * nb > 0
        end
        return (alike(d, 0) or alike(-d, 0)) and (alike(0, d) or alike(0, -d))
    end
    local atan2 = math.atan2 or math.atan
    local G, n, vivids, hues = CF.GRID, 0, 0, {}
    for s = 0, 11 do hues[s] = 0 end -- tints by hue, in sectors of 30°
    for j = 0, G - 1 do
        local py = y + math.floor((j + 0.5) * h / G)
        for i = 0, G - 1 do
            local px = x + math.floor((i + 0.5) * w / G)
            local ca, cb, l = read(px, py)
            if ca then
                n = n + 1
                if tint(ca, cb) and area(ca, cb, px, py, tint) then
                    local s = math.floor((atan2(cb, ca) / (2 * math.pi) + 1) * 12) % 12
                    hues[s] = hues[s] + 1
                    if vivid(ca, cb, l) and area(ca, cb, px, py, vivid) then vivids = vivids + 1 end
                end
            end
        end
    end
    if n == 0 then return false end
    local need = CF.MIN_SHARE * n
    if vivids >= need then return true end
    -- the commonest hue group (3 sectors, 90°) and another group 4 to 8 sectors on: in degrees
    -- from 60° to 120° apart, depending on the hues (review of 4.10.34, D4)
    local function around(c) return hues[(c - 1) % 12] + hues[c % 12] + hues[(c + 1) % 12] end
    local m = 0
    for c = 1, 11 do if around(c) > around(m) then m = c end end
    for c = m + 4, m + 8 do
        if around(c) >= need then return true end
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
-- 4.10.35 (review of 4.10.34, D2): the mark false = given back to LibriMela from «Questo
-- libro», whatever KOReader's settings of the book say.
local function chosen(ui)
    local ds = ui.doc_settings
    local mark = ds and type(ds.readSetting) == "function" and ds:readSetting(CF.CHOICE_KEY)
    if mark == true then return true end
    if mark == false then return false end
    local conf = ui.document and ui.document.configurable or {}
    if tonumber(conf.hw_dithering) == 1 then return true end
    local sat = tonumber(conf.saturation)
    return sat ~= nil and sat ~= 1.0
end

--- The colours of this book were set by hand (the correction leaves it alone).
function CF.handChosen(ui)
    if not ui then return false end
    local st = ui.view and ui.view._abx_colorfix
    return (st and st.chosen) or chosen(ui) or false
end

--- Give a book with its colours set by hand back to the correction (4.10.35, review of
-- 4.10.34, D2): the mark becomes false, until the next choice by hand. False without book
-- settings.
function CF.giveBack(ui)
    local ds = ui and ui.doc_settings
    if not (ds and type(ds.saveSetting) == "function") then return false end
    ds:saveSetting(CF.CHOICE_KEY, false)
    local st = ui.view and ui.view._abx_colorfix
    if st then st.chosen = false end
    return true
end

--- «Questo libro» (4.10.34, the user's choice): "auto" (LibriMela decides page by page),
-- "color" (every page gets the level's correction) or "grey" (none). In the book's settings.
function CF.bookMode(ui)
    local ds = ui and ui.doc_settings
    local v = ds and type(ds.readSetting) == "function" and ds:readSetting(CF.BOOK_KEY)
    return (v == "color" or v == "grey") and v or "auto"
end

--- Save «Questo libro» ("auto" takes the setting away); the verdicts kept are forgotten.
-- Returns false without book settings. The caller redraws the book.
function CF.setBookMode(ui, mode)
    local ds = ui and ui.doc_settings
    if not (ds and type(ds.saveSetting) == "function") then return false end
    if mode == "color" or mode == "grey" then
        ds:saveSetting(CF.BOOK_KEY, mode)
    elseif type(ds.delSetting) == "function" then
        ds:delSetting(CF.BOOK_KEY)
    else
        ds:saveSetting(CF.BOOK_KEY, nil)
    end
    local st = ui.view and ui.view._abx_colorfix
    if st then st.pages, st.page_sat, st.count, st.last_key = {}, {}, 0, nil end
    return true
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

-- The page as KOReader places it on the screen (ReaderView:getScreenPageArea), without the
-- bands around it (zoom «Pagina intera», a page narrower than the screen): 4.10.34 (review
-- of 4.10.33, T1). In continuous view the pages' width, all the height.
local function pageRect(view, bb, x, y)
    local d = view.dimen
    local X, Y = d and d.x or x or 0, d and d.y or y or 0
    local W = d and d.w or (bb.getWidth and bb:getWidth()) or 0
    local H = d and d.h or (bb.getHeight and bb:getHeight()) or 0
    local ps = view.page_scroll and type(view.page_states) == "table" and view.page_states[1] or nil
    local off = ps and ps.offset or (not view.page_scroll and view.state and view.state.offset)
    local va = ps and ps.visible_area or (not view.page_scroll and view.visible_area)
    if type(off) == "table" and type(va) == "table" then
        local ox, ow = tonumber(off.x), tonumber(va.w)
        if ox and ow then X, W = X + ox, math.min(W - ox, ow) end
        local oy, oh = tonumber(off.y), tonumber(va.h)
        if not view.page_scroll and oy and oh then Y, H = Y + oy, math.min(H - oy, oh) end
    end
    return X, Y, W, H
end

--- Paint hook for documents with pages (comics, PDF), decided page by page (4.10.29,
-- review of 4.10.28 A1/M1). 4.10.30 (review of 4.10.29): the verdict ignores an even
-- paper tint (N1); the level's saturation goes to colour pages (N1); a colour page is
-- drawn with it at once, in the same paint (N4); continuous view keys on what is on the
-- screen (N5); a colour page or frame flashes every time you arrive on it (N6); at most
-- CF.CACHE_MAX verdicts (N7).
-- 4.10.32 (review of 4.10.31, S3): in view by page, another frame of a page already drawn,
-- and a grey page seen again, keep the saturation the page was first drawn with (it is
-- rendered already): only a colour page after grey ones is drawn twice.
-- 4.10.31 (review of 4.10.30, R1): a page not judged yet is drawn with the saturation
-- in force, the one KOReader prepared it with (hint), and judged dividing its colour by
-- it: no render more than KOReader's own. Only the first colour page after grey ones is
-- drawn a second time (with the level's saturation). After a grey page the book's
-- saturation is set again for the next ones; that grey page itself stays as drawn (grey
-- pages do not change with the saturation, a yellowed paper a little).
-- The document's own dithering is never forced. The level is read at every paint; a
-- choice made by hand in the book stops the correction.
function CF.install(plugin)
    local ui = plugin and plugin.ui
    local view = ui and ui.view
    if not (ui and ui.paging and view and view.paintTo) or rawget(view, "_abx_colorfix") then return end
    local st = { pages = {}, count = 0, sat = nil, started = false, last_key = nil, page_sat = {} }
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
        -- 4.10.34: «Questo libro: a colori / bianco e nero» decides without looking
        local color = nil
        if p.id ~= "off" then
            local mode = CF.bookMode(ui)
            if mode == "color" then
                color = true
            elseif mode == "grey" then
                color = false
            else
                color = st.pages[key]
            end
        end
        -- 4.10.32 (review of 4.10.31, S3): the saturation each page (not frame) was first
        -- drawn with, in view by page: KOReader has it rendered
        local pk = not this.page_scroll and this.state and this.state.page or nil
        local drawn = nil -- false: the book's saturation
        if pk ~= nil then drawn = st.page_sat[pk] end
        -- saturation before drawing: the level's on a page known to be in colour; on a
        -- grey page, or another frame of a page already drawn, the one the page was drawn
        -- with (the book's when unknown); a page not drawn yet keeps the one in force (at
        -- the first page of the book: the level's, as for a colour page)
        local want = st.sat
        if p.id == "off" then
            want = nil
        elseif color == true or (color == nil and drawn == nil and not st.started) then
            want = level_sat
        elseif drawn ~= nil then
            want = drawn or nil
        elseif color == false then
            want = nil
        end
        st.started = true
        if want ~= st.sat then
            setSaturation(this, want or bookSaturation(ui))
            st.sat = want
        end
        cls_paint(this, bb, x, y)
        if pk ~= nil and drawn == nil then st.page_sat[pk] = st.sat or false end
        if p.id == "off" then return end
        if color == nil then
            local px, py, pw, ph = pageRect(this, bb, x, y)
            color = CF.isColorBB(bb, px, py, pw, ph, st.sat or bookSaturation(ui))
            if st.count >= CF.CACHE_MAX then st.pages, st.count, st.page_sat = {}, 0, {} end
            st.pages[key] = color
            st.count = st.count + 1
            if color and level_sat and st.sat ~= level_sat then
                -- the first colour page after grey ones: drawn again at once with the
                -- level's saturation, in this same paint (nothing asked to UIManager)
                setSaturation(this, level_sat)
                st.sat = level_sat
                cls_paint(this, bb, x, y)
                if pk ~= nil then st.page_sat[pk] = level_sat end
            end
        end
        if color == false and st.sat ~= nil then
            -- a grey page: the next pages are prepared with the book's saturation
            setSaturation(this, bookSaturation(ui))
            st.sat = nil
        end
        local wave = color and p.doc_waveform and canWaveform()
        if wave then this.dialog.dithered = true end
        local flash = wave and first and not this.page_scroll and Settings.isOn("comic_color_refresh")
        if flash then UIManager:setDirty(nil, "full") end
    end
end

return CF
