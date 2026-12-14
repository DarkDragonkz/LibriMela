-- Colorsoft simulation: screen model of the Kaleido 3 panel. DEVELOPMENT TOOL ONLY, never in the zip.
--
-- Same model as simcolori.py (session notes), as a 3D lookup table so that a refresh costs
-- little: sRGB -> CIE Lab, L* compressed between ink and paper, a* and b* scaled by the
-- chroma of the waveform family, back to sRGB. Per pixel:
--   * first the 16 grey levels the panel is driven with, with Bayer 4x4 dithering for the
--     colour waveforms: they are levels of the input, each then shown between ink and paper
--     (14/12/2026, O1 of the final test of 4.10.35: quantizing after the mapping left about
--     9 useful levels, so near-white greys vanished into the paper and Bayer made some
--     points brighter than the paper);
--   * colour at 150 ppi: the chroma (RGB minus luma) is averaged on aligned 2x2 blocks,
--     the luma stays at 300 ppi (simcolori.py halves a* and b*: same idea, cheaper).
local ffi = require("ffi")
local bit = require("bit")
local band, bor, lshift, rshift = bit.band, bit.bor, bit.lshift, bit.rshift
local floor = math.floor

local P = {}

local BAYER = { 0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5 }
local WHITE = { 0.95047, 1.0, 1.08883 }
local E, K = 216 / 24389, 24389 / 27

local function tolin(c)
    c = c / 255
    if c <= 0.04045 then return c / 12.92 end
    return ((c + 0.055) / 1.055) ^ 2.4
end

local function tosrgb(c)
    if c <= 0 then return 0 end
    if c >= 1 then return 255 end
    if c <= 0.0031308 then return 12.92 * c * 255 end
    return (1.055 * c ^ (1 / 2.4) - 0.055) * 255
end

local function f(t)
    if t > E then return t ^ (1 / 3) end
    return (K * t + 16) / 116
end

local function finv(t)
    local t3 = t * t * t
    if t3 > E then return t3 end
    return (116 * t - 16) / K
end

-- one colour through the panel, before quantization: r, g, b in 0..255 (floats out)
function P.panelColor(r, g, b, chroma, cfg)
    local lr, lg, lb = tolin(r), tolin(g), tolin(b)
    local x = (0.4124 * lr + 0.3576 * lg + 0.1805 * lb) / WHITE[1]
    local y = (0.2126 * lr + 0.7152 * lg + 0.0722 * lb) / WHITE[2]
    local z = (0.0193 * lr + 0.1192 * lg + 0.9505 * lb) / WHITE[3]
    local fx, fy, fz = f(x), f(y), f(z)
    local L, A, B = 116 * fy - 16, 500 * (fx - fy), 200 * (fy - fz)
    L = cfg.ink_L + L * (cfg.paper_L - cfg.ink_L) / 100
    A, B = A * chroma, B * chroma
    fy = (L + 16) / 116
    fx, fz = fy + A / 500, fy - B / 200
    x, y, z = finv(fx) * WHITE[1], finv(fy) * WHITE[2], finv(fz) * WHITE[3]
    return tosrgb(3.2406 * x - 1.5372 * y - 0.4986 * z),
           tosrgb(-0.9689 * x + 1.8758 * y + 0.0415 * z),
           tosrgb(0.0557 * x - 0.2040 * y + 1.0570 * z)
end

-- quantization to the panel levels; t = Bayer threshold in -0.5..0.5 (0 = none)
function P.quantize(v, t, levels)
    local step = 255 / (levels - 1)
    local q = floor(v / step + t + 0.5) * step
    if q < 0 then return 0 end
    if q > 255 then return 255 end
    return floor(q + 0.5)
end

-- tables for one waveform family ("normale" or "colori")
function P.tables(cfg, family)
    local bits = cfg.lut_bits or 5
    local n = lshift(1, bits)
    local lut = ffi.new("uint8_t[?]", n * n * n * 3)
    local chroma = cfg.chroma[family]
    local cell = 256 / n
    local function sample(i)
        local v = (i + 0.5) * cell - 0.5
        if v < 0 then return 0 end
        if v > 255 then return 255 end
        return v
    end
    local pos = 0
    for ri = 0, n - 1 do
        for gi = 0, n - 1 do
            for bi = 0, n - 1 do
                local r, g, b = P.panelColor(sample(ri), sample(gi), sample(bi), chroma, cfg)
                lut[pos] = floor(r + 0.5)
                lut[pos + 1] = floor(g + 0.5)
                lut[pos + 2] = floor(b + 0.5)
                pos = pos + 3
            end
        end
    end
    -- q[t * 256 + v]: t = 0..15 Bayer cell, 16 = no dithering
    local bayer = family == "colori" and cfg.bayer_colori ~= false
    local q = ffi.new("uint8_t[?]", 17 * 256)
    for t = 0, 16 do
        local th = t < 16 and (BAYER[t + 1] / 16 - 0.5) or 0
        for v = 0, 255 do
            q[t * 256 + v] = P.quantize(v, th, cfg.levels)
        end
    end
    return { lut = lut, q = q, bits = bits, bayer = bayer, half = cfg.half_res_color ~= false }
end

-- Applies the panel to a rectangle of a raw RGB(A) buffer, from src to dst (may be the same).
-- bpp = bytes per pixel (3 = RGB, 4 = RGBA as KOReader's BBRGB32); strides in bytes;
-- x, y, w, h physical, sw, sh = buffer size. The rectangle grows to even bounds (2x2 blocks).
function P.apply(src, sstride, dst, dstride, bpp, x, y, w, h, sw, sh, t)
    src, dst = ffi.cast("uint8_t*", src), ffi.cast("uint8_t*", dst)
    local x0, y0 = x - x % 2, y - y % 2
    local x1, y1 = x + w, y + h
    x1, y1 = x1 + x1 % 2, y1 + y1 % 2
    if x0 < 0 then x0 = 0 end
    if y0 < 0 then y0 = 0 end
    if x1 > sw then x1 = sw end
    if y1 > sh then y1 = sh end
    local lut, q, bits = t.lut, t.q, t.bits
    local sh8 = 8 - bits
    local bayer, half = t.bayer, t.half
    -- per-block scratch: luma and position of up to 4 pixels
    local Y, PR, PG, PB = {}, {}, {}, {}
    local OX, OY = {}, {}
    for by = y0, y1 - 1, 2 do
        for bx = x0, x1 - 1, 2 do
            local cnt, cr, cg, cb = 0, 0, 0, 0
            for dy = 0, 1 do
                local yy = by + dy
                if yy < y1 then
                    for dx = 0, 1 do
                        local xx = bx + dx
                        if xx < x1 then
                            local s = yy * sstride + xx * bpp
                            local base = bayer and (lshift(band(yy, 3), 2) + band(xx, 3)) * 256 or 4096
                            local i = 3 * bor(lshift(rshift(q[base + src[s]], sh8), 2 * bits),
                                              lshift(rshift(q[base + src[s + 1]], sh8), bits),
                                              rshift(q[base + src[s + 2]], sh8))
                            local r, g, b = lut[i], lut[i + 1], lut[i + 2]
                            local l = rshift(77 * r + 150 * g + 29 * b, 8)
                            cnt = cnt + 1
                            Y[cnt], PR[cnt], PG[cnt], PB[cnt] = l, r - l, g - l, b - l
                            OX[cnt], OY[cnt] = xx, yy
                            cr, cg, cb = cr + r - l, cg + g - l, cb + b - l
                        end
                    end
                end
            end
            cr, cg, cb = cr / cnt, cg / cnt, cb / cnt
            for k = 1, cnt do
                local l = Y[k]
                local r, g, b
                if half then
                    r, g, b = l + cr, l + cg, l + cb
                else
                    r, g, b = l + PR[k], l + PG[k], l + PB[k]
                end
                r = r < 0 and 0 or (r > 255 and 255 or floor(r + 0.5))
                g = g < 0 and 0 or (g > 255 and 255 or floor(g + 0.5))
                b = b < 0 and 0 or (b > 255 and 255 or floor(b + 0.5))
                local xx, yy = OX[k], OY[k]
                local d = yy * dstride + xx * bpp
                dst[d], dst[d + 1], dst[d + 2] = r, g, b
                if bpp == 4 then dst[d + 3] = src[yy * sstride + xx * bpp + 3] end
            end
        end
    end
    return x0, y0, x1 - x0, y1 - y0
end

return P
