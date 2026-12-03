--[[
Apple Books Experience - user patch: subtle rounded covers for the NATIVE
Cover Browser mosaic (file browser, history, collections).

Install: copy this file into koreader/patches/ and restart KOReader.
Remove:  delete it from koreader/patches/ and restart.

Use it ONLY with KOReader's native Cover Browser. Not needed with Bookshelf
(it draws its own covers) and not compatible with ProjectTitle (different
mosaic code). If Cover Browser's internals change, the patch disables itself
(the MosaicMenuItem lookup fails) instead of crashing.

Differences from the patch it is based on: smaller Apple-like radius (6 px
at 160 dpi, ~11 px on a 300 dpi Colorsoft), light-grey hairline instead of a
black border, on/off switch from Apple Books' settings file.

Based on 2-rounded-covers.lua by Euphoriyy (GPL-3.0)
https://github.com/Euphoriyy/KOReader.patches - itself based on SeriousHornet's
patch. Distributed under GPL-3.0-or-later.
--]]
local Blitbuffer = require("ffi/blitbuffer")
local DataStorage = require("datastorage")
local LuaSettings = require("luasettings")
local Screen = require("device").screen
local Size = require("ui/size")
local logger = require("logger")
local userpatch = require("userpatch")

-- Respect the plugin's master switch and the "rounded_covers" option
local function enabled()
    local ok, s = pcall(LuaSettings.open, LuaSettings, DataStorage:getSettingsDir() .. "/applebooks_experience.lua")
    if not ok or not s then return true end
    if s:readSetting("enabled") == false then return false end
    return s:readSetting("rounded_covers") ~= false
end

local RADIUS_UNSCALED = 6

local corner_cache = {}
local function cornerMask(r)
    if corner_cache[r] then return corner_cache[r] end
    local mask, r2 = {}, r * r
    for dy = 0, r - 1 do
        for dx = 0, r - 1 do
            -- distance from the corner circle centre (r, r)
            local ex, ey = r - dx - 0.5, r - dy - 0.5
            mask[dy * r + dx + 1] = (ex * ex + ey * ey) > r2
        end
    end
    corner_cache[r] = mask
    return mask
end

-- Paint, outside the rounded corner, the colour found just outside the cover:
-- works on any background (white, Appearance colours, Bookshelf-less themes).
local function clipCorners(bb, x, y, w, h, r)
    if r <= 0 or w < 2 * r or h < 2 * r then return end
    local mask = cornerMask(r)
    -- getPixel() is NOT bounds-checked (blitbuffer.lua): clamp the probes
    local maxx, maxy = bb:getWidth() - 1, bb:getHeight() - 1
    local function probe(px, py)
        return bb:getPixel(math.max(0, math.min(maxx, px)), math.max(0, math.min(maxy, py)))
    end
    local corners = {
        { x, y,                 false, false, probe(x - 1, y - 1) },
        { x + w - r, y,         true,  false, probe(x + w, y - 1) },
        { x, y + h - r,         false, true,  probe(x - 1, y + h) },
        { x + w - r, y + h - r, true,  true,  probe(x + w, y + h) },
    }
    for _, c in ipairs(corners) do
        local cx, cy, flip_x, flip_y, color = c[1], c[2], c[3], c[4], c[5]
        for dy = 0, r - 1 do
            local my = flip_y and (r - 1 - dy) or dy
            for dx = 0, r - 1 do
                local mx = flip_x and (r - 1 - dx) or dx
                if mask[my * r + mx + 1] then
                    bb:setPixelClamped(cx + dx, cy + dy, color)
                end
            end
        end
    end
end

local function patchCovers()
    if not enabled() then return end
    local ok, MosaicMenu = pcall(require, "mosaicmenu")
    if not ok or not MosaicMenu then return end
    local MosaicMenuItem = userpatch.getUpValue(MosaicMenu._updateItemsBuildUI, "MosaicMenuItem")
    if not MosaicMenuItem or MosaicMenuItem._abx_rounded then
        if not MosaicMenuItem then logger.warn("AppleBooks covers patch: MosaicMenuItem not found, patch skipped") end
        return
    end
    MosaicMenuItem._abx_rounded = true

    local orig_paintTo = MosaicMenuItem.paintTo
    local radius = Screen:scaleBySize(RADIUS_UNSCALED)
    local hairline = Size.border.thin
    local border_color = Blitbuffer.COLOR_LIGHT_GRAY

    -- Round the COVER FRAME itself (wrapping its own paintTo), so that the
    -- marks core paints afterwards (collection star, reading status, progress
    -- bar: mosaicmenu.lua paintTo) are drawn on top and never clipped.
    function MosaicMenuItem:paintTo(bb, x, y)
        if not self.is_directory then
            -- same widget path as the core paintTo() uses for its corner marks
            local target = self[1] and self[1][1] and self[1][1][1]
            if target and not rawget(target, "_abx_round") then
                local frame_paint = target.paintTo
                target.paintTo = function(t, b, tx, ty)
                    frame_paint(t, b, tx, ty)
                    local d = t.dimen
                    if d and d.w and d.h then
                        clipCorners(b, tx, ty, d.w, d.h, radius)
                        b:paintBorder(tx, ty, d.w, d.h, math.max(hairline, t.bordersize or 0), border_color, radius, false)
                    end
                end
                target._abx_round = true
            end
        end
        orig_paintTo(self, bb, x, y)
    end
end

userpatch.registerPatchPluginFunc("coverbrowser", patchCovers)
