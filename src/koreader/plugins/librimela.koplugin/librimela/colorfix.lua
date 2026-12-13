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
CF.PAPER_MAX_TINT = 0.35 -- warm tint (share of the luma) still taken for paper (4.10.31, R2)
CF.FRINGE_PX = 1      -- neighbours looked at to tell a colour area from a fringe (4.10.31, R3; 1 px since 4.10.32, S5)
CF.PAPER_UNIFORM = 0.85 -- share of the light points with the paper's tint: an even paper of any hue (4.10.32, S2)
CF.PAPER_PALER = 0.01 -- light points less coloured than an even tint: then it is a fill (4.10.32)
CF.PAPER_MAX_COOL = 0.2 -- strongest even tint, not warm, still taken for paper (4.10.32, S2)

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
-- read only (about a millisecond). Opponent axes r-g and (r+g)/2-b, compared with the luma.
-- - The saturation bb was drawn with (`sat`) is undone point by point, so the verdict is
--   the one of the original pixels and the page is not drawn again to be judged (4.10.31,
--   R1). KOReader moves each channel away from the luma by `sat` and clips it to 0-255: a
--   clipped channel is taken as 255 or 0, the value it had at most, so a light colour near
--   white keeps its verdict at every saturation (4.10.32, review of 4.10.31, S1).
-- - The tint of the paper is not colour (4.10.30, N1). The paper is the least coloured
--   third of the light points near the edges (of the whole page when there are few). It
--   is paper when it is a weak warm tint (4.10.31, R2), or when the same tint covers
--   nearly all the light points (4.10.32, S2: bluish, pink, dark sepia scans): a warm one
--   up to the vivid tint, any other up to CF.PAPER_MAX_COOL. A page with more tints, or
--   with light colours on white or yellowed paper, is measured against its paper.
-- - A point at least CF.MIN_SPREAD away from the segment that goes from neutral grey to
--   the paper's tint is colour (ink, screentone and paper are near it).
-- - A coloured point counts only with a neighbour of the same colour CF.FRINGE_PX away
--   both across and along (4.10.31, R3: a scanner's misaligned channels leave thin fringes
--   along the ink; 4.10.32, S5: 1 px, so lines and strokes of 2 px count).
-- - A page whose average tint is vivid is colour.
function CF.isColorBB(bb, x, y, w, h, sat)
    if not (isRGB(bb) and type(bb.getPixel) == "function") then return false end
    w, h = math.min(w, bb:getWidth() - x), math.min(h, bb:getHeight() - y)
    if w <= 0 or h <= 0 then return false end
    sat = tonumber(sat) or 1.0
    if sat <= 0 then sat = 1.0 end
    local W, H = bb:getWidth(), bb:getHeight()
    local function read(px, py)
        if px < 0 or py < 0 or px >= W or py >= H then return nil end
        local ok, c = pcall(function() return bb:getPixel(px, py):getColorRGB32() end)
        if not (ok and c) then return nil end
        local r, g, bl = c.r, c.g, c.b
        local l = (4898 * r + 9618 * g + 1869 * bl) / 16384
        if sat ~= 1.0 then
            local function undo(v)
                if sat > 1 and v >= 255 then return 255 end
                if sat > 1 and v <= 0 then return 0 end
                return l + (v - l) / sat
            end
            r, g, bl = undo(r), undo(g), undo(bl)
        end
        return r - g, (r + g) / 2 - bl, l
    end
    local G = CF.GRID
    local A, B, Lt, PX, PY, ring = {}, {}, {}, {}, {}, {}
    local sa, sb, sl, lmax = 0, 0, 0, 0
    for j = 0, G - 1 do
        local py = y + math.floor((j + 0.5) * h / G)
        for i = 0, G - 1 do
            local px = x + math.floor((i + 0.5) * w / G)
            local ca, cb, l = read(px, py)
            if ca then
                local n = #A + 1
                A[n], B[n], Lt[n], PX[n], PY[n] = ca, cb, l, px, py
                ring[n] = i < 3 or j < 3 or i >= G - 3 or j >= G - 3
                sa, sb, sl = sa + ca, sb + cb, sl + l
                if l > lmax then lmax = l end
            end
        end
    end
    local n = #A
    if n == 0 then return false end
    if sl > 0 and (sa * sa + sb * sb) / (sl * sl) >= CF.VIVID_TINT * CF.VIVID_TINT then return true end
    -- the paper: the least coloured third of the light points of the edges (of the whole
    -- page when the edges have few): a pastel panel near a margin is not paper
    local function light(only_ring)
        local idx = {}
        for k = 1, n do
            if Lt[k] >= 0.8 * lmax and Lt[k] > 0 and (not only_ring or ring[k]) then idx[#idx + 1] = k end
        end
        return idx
    end
    local idx = light(true)
    if #idx < 20 then idx = light(false) end
    local function chroma(k) return (A[k] * A[k] + B[k] * B[k]) / (Lt[k] * Lt[k]) end
    table.sort(idx, function(i, j) return chroma(i) < chroma(j) end)
    local pa, pb, pl = 0, 0, 0
    for q = 1, math.max(1, math.floor(#idx / 3)) do
        local k = idx[q]
        if k then pa, pb, pl = pa + A[k], pb + B[k], pl + Lt[k] end
    end
    local ta, tb = 0, 0
    if pl > 0 then ta, tb = pa / pl, pb / pl end
    local tn = math.sqrt(ta * ta + tb * tb)
    local S = CF.MIN_SPREAD
    -- the paper's tint covers nearly all the light points of the page, and nothing light is
    -- less coloured than it (a pastel fill with the paper only in the gutters and a thin
    -- border, as KOReader shows a page with its margins cropped, is not paper; ink mixed
    -- with the paper keeps its tint, a drawing is more coloured)
    local function uniform()
        local all, near, paler = light(false), 0, 0
        for _, k in ipairs(all) do
            local da, db = A[k] - ta * Lt[k], B[k] - tb * Lt[k]
            local dd = da * da + db * db
            if dd < S * S / 4 then
                near = near + 1
            elseif dd >= S * S and chroma(k) < tn * tn then
                paler = paler + 1
            end
        end
        return #all > 0 and near >= CF.PAPER_UNIFORM * #all and paler < CF.PAPER_PALER * n
    end
    local warm = tb > 0 and math.abs(ta) <= tb
    local paper = tn >= 0.02 and ((warm and tn <= CF.PAPER_MAX_TINT)
        or ((warm and tn < CF.VIVID_TINT or tn <= CF.PAPER_MAX_COOL) and uniform()))
    if not paper then ta, tb, tn = 0, 0, 0 end
    local ua, ub = 0, 0
    if tn > 0 then ua, ub = ta / tn, tb / tn end
    -- colour: at least S away from the segment that goes from neutral grey to the paper's
    -- tint at the point's lightness (a light lavender on yellowed paper is on the cool
    -- side of grey: close to both axes, far from the segment)
    local function hit(ca, cb, l)
        if tn == 0 then return ca * ca + cb * cb >= S * S end
        local along, across = ca * ua + cb * ub, ca * ub - cb * ua
        local top = tn * l
        local over = along < 0 and -along or (along > top and along - top or 0)
        return over * over + across * across >= S * S
    end
    -- a neighbour of the same colour (its distance from the paper points the same way)
    local function alike(k, ox, oy)
        local ca, cb, l = read(PX[k] + ox, PY[k] + oy)
        if not (ca and hit(ca, cb, l)) then return false end
        return (A[k] - ta * Lt[k]) * (ca - ta * l) + (B[k] - tb * Lt[k]) * (cb - tb * l) > 0
    end
    local need, hits, d = CF.MIN_SHARE * n, 0, CF.FRINGE_PX
    for k = 1, n do
        -- a colour area goes on across both axes; a fringe along a line is thin across it
        if hit(A[k], B[k], Lt[k]) and (alike(k, d, 0) or alike(k, -d, 0)) and (alike(k, 0, d) or alike(k, 0, -d)) then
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
        local color = nil
        if p.id ~= "off" then color = st.pages[key] end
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
            local d = this.dimen
            local w = d and d.w or (bb.getWidth and bb:getWidth()) or 0
            local h = d and d.h or (bb.getHeight and bb:getHeight()) or 0
            color = CF.isColorBB(bb, d and d.x or x or 0, d and d.y or y or 0, w, h, st.sat or bookSaturation(ui))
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
