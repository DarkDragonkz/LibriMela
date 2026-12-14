-- Tests of the Colorsoft simulation for the emulator (tools/colorsoft_sim, development only).
-- Run: python -I tools/run_tests.py <lupa> src/koreader/plugins/librimela.koplugin test_colorsoft_sim.lua
local ROOT = PLUGIN_DIR:gsub("/src/koreader/plugins/librimela%.koplugin/?$", "")
local DIR = ROOT .. "/tools/colorsoft_sim"
local ffi = require("ffi")

local passed, failed = 0, 0
local function check(name, cond)
    if cond then passed = passed + 1 else failed = failed + 1; print("FAIL: " .. name) end
end

local cfg = dofile(DIR .. "/colorsoft_sim.lua")
local W = dofile(DIR .. "/waveform.lua")
local P = dofile(DIR .. "/panel.lua")

-- calibration: the values of the model prepared in the notes (simcolori.py)
check("calibrazione: carta L* 72, nero L* 18", cfg.paper_L == 72 and cfg.ink_L == 18)
check("calibrazione: croma 0.24 normale, 0.33 a colori", cfg.chroma.normale == 0.24 and cfg.chroma.colori == 0.33)
check("calibrazione: 16 livelli, colore a 150 ppi, Bayer coi colori, LUT 32^3",
    cfg.levels == 16 and cfg.half_res_color and cfg.bayer_colori and cfg.lut_bits == 5)

-- waveform decision (framebuffer_mxcfb.lua, Kindle MTK with colour panel)
local SW, SH = 1272, 1696
local CTX = { width = SW, height = SH, color = true }
local function d(kind, w, h, dither, ctx) return W.decide(kind, w, h, dither, ctx or CTX) end
local r
r = d("partial", SW, SH, false)
check("partial senza dither: GLR16, niente colore né lampo", r.waveform == "GLR16" and not r.color and not r.flash)
r = d("partial", SW, SH, true)
check("partial con dither: GLRC16 a colori, senza lampo nero (REAGL)", r.waveform == "GLRC16" and r.color and not r.flash)
r = d("partial", 100, 100, true)
check("partial con dither anche piccolo: GLRC16", r.waveform == "GLRC16")
r = d("flashpartial", SW, SH, true)
check("flashpartial con dither: GLRC16, nessun lampo nero", r.waveform == "GLRC16" and r.color and not r.flash)
r = d("ui", SW, SH, true)
check("ui con dither: il dither cade, GL16 senza colore", r.waveform == "GL16" and not r.color and not r.flash)
r = d("flashui", SW, SH * 0.1, true)
check("flashui con dither sotto il 25%: AUTO, lampo, senza colore", r.waveform == "AUTO" and r.flash and not r.color)
r = d("flashui", SW, SH * 0.3, true)
check("flashui con dither oltre il 25%: diventa full, GCC16 con lampo", r.waveform == "GCC16" and r.color and r.flash)
r = d("flashui", SW, SH / 4, true)
check("flashui con dither esattamente al 25%: GCC16 (>=)", r.waveform == "GCC16")
r = d("flashui", SW, SH, false)
check("flashui senza dither a schermo intero: AUTO con lampo", r.waveform == "AUTO" and r.flash and not r.color)
r = d("flashui", SW, SH, true, { width = SW, height = SH, color = false })
check("flashui con dither ma colori spenti: resta AUTO", r.waveform == "AUTO" and not r.color)
r = d("full", SW, SH, true)
check("full con dither: GCC16 con lampo", r.waveform == "GCC16" and r.color and r.flash)
r = d("full", SW, SH, false)
check("full senza dither: GC16 con lampo, senza colore", r.waveform == "GC16" and r.flash and not r.color)
r = d("full", SW, SH, true, { width = SW, height = SH, color = false })
check("full con dither ma colori spenti: GC16", r.waveform == "GC16" and not r.color)
r = d("partial", SW, SH, true, { width = SW, height = SH, color = false })
check("partial con dither ma colori spenti: GLR16", r.waveform == "GLR16" and not r.color)
r = d("fast", SW, SH, true)
check("fast con dither: DU, il dither cade", r.waveform == "DU" and not r.color and not r.flash)
r = d("a2", SW, SH, true)
check("a2: A2 senza colore", r.waveform == "A2" and not r.color)
check("tipo di refresh sconosciuto: errore", not pcall(W.decide, "boh", 1, 1, true, CTX))
check("soglia dei refresh flashui grandi: 25% come KINDLE_CFA_UI_MIN_AREA", W.CFA_UI_MIN_AREA == 0.25)

-- panel model
local function lum(r, g, b) return 0.2126 * r + 0.7152 * g + 0.0722 * b end
local wr, wg, wb = P.panelColor(255, 255, 255, 0.24, cfg)
check("bianco: grigio neutro (carta)", math.abs(wr - wg) < 1 and math.abs(wg - wb) < 1)
check("bianco: carta più scura del bianco del PC (L* 72)", wg > 160 and wg < 190)
local kr = P.panelColor(0, 0, 0, 0.24, cfg)
check("nero: non pieno (L* 18)", kr > 35 and kr < 60)
local rr, rg = P.panelColor(255, 0, 0, 0.24, cfg)
local cr, cg = P.panelColor(255, 0, 0, 0.33, cfg)
check("rosso: croma ridotta sul pannello", rr - rg < 255 * 0.6)
check("rosso: più croma col waveform a colori", (cr - cg) > (rr - rg))
check("quantizzazione: 16 livelli multipli di 17", P.quantize(100, 0, 16) % 17 == 0 and P.quantize(255, 0, 16) == 255)
check("quantizzazione: Bayer sposta la soglia", P.quantize(110, 0.45, 16) ~= P.quantize(110, -0.45, 16))

local tn, tc = P.tables(cfg, "normale"), P.tables(cfg, "colori")
check("tabelle: LUT 32^3 e Bayer solo coi colori", tn.bits == 5 and not tn.bayer and tc.bayer)

local function buffer(w, h, bpp, fill)
    local b = ffi.new("uint8_t[?]", w * h * bpp)
    for y = 0, h - 1 do
        for x = 0, w - 1 do
            local c = fill(x, y)
            local o = (y * w + x) * bpp
            b[o], b[o + 1], b[o + 2] = c[1], c[2], c[3]
            if bpp == 4 then b[o + 3] = 255 end
        end
    end
    return b
end
local function px(b, w, bpp, x, y) local o = (y * w + x) * bpp; return b[o], b[o + 1], b[o + 2] end

-- uniform mid colour: flat with the normal waveform, dithered with the colour waveform
local mid = function() return { 150, 110, 60 } end
local bn, bc = buffer(8, 8, 3, mid), buffer(8, 8, 3, mid)
P.apply(bn, 24, bn, 24, 3, 0, 0, 8, 8, 8, 8, tn)
P.apply(bc, 24, bc, 24, 3, 0, 0, 8, 8, 8, 8, tc)
local flat, varied = true, false
local r0, g0, b0 = px(bn, 8, 3, 0, 0)
local c0r, c0g, c0b = px(bc, 8, 3, 0, 0)
for y = 0, 7 do
    for x = 0, 7 do
        local a, b2, c = px(bn, 8, 3, x, y)
        if a ~= r0 or b2 ~= g0 or c ~= b0 then flat = false end
        a, b2, c = px(bc, 8, 3, x, y)
        if a ~= c0r or b2 ~= c0g or c ~= c0b then varied = true end
    end
end
check("normale: colore uniforme resta uniforme (niente dithering)", flat)
check("colori: colore uniforme con dithering Bayer", varied)
check("grigio: uscita neutra", (function()
    local g = buffer(2, 2, 3, function() return { 128, 128, 128 } end)
    P.apply(g, 6, g, 6, 3, 0, 0, 2, 2, 2, 2, tn)
    local a, b2, c = px(g, 2, 3, 1, 1)
    return a == b2 and b2 == c
end)())

-- 14/12/2026 (final test of 4.10.35, O1): the 16 levels are the drive levels of the input,
-- then each shows between ink and paper; near-white greys stay apart from the paper
local function grey(v, t)
    local g = buffer(4, 4, 3, function() return { v, v, v } end)
    P.apply(g, 12, g, 12, 3, 0, 0, 4, 4, 4, 4, t)
    local lo, hi = 255, 0
    for y = 0, 3 do for x = 0, 3 do local a = px(g, 4, 3, x, y); lo, hi = math.min(lo, a), math.max(hi, a) end end
    return lo, hi
end
local w0n = grey(255, tn)
local g1n = grey(0xEF, tn)
local g2n = grey(0xE2, tn)
check("normale: grigi quasi bianchi (#EF, #E2) distinti dalla carta e fra loro", g1n < w0n and g2n < g1n)
local w0c = grey(255, tc)
local okc = true
for v = 0, 255, 5 do local _, hi = grey(v, tc); if hi > w0c then okc = false end end
check("colori: con Bayer nessun punto più chiaro della carta", okc)
local _, g1hi = grey(0xEF, tc)
check("guard: colori: il grigio #EF col dithering non è tutto carta", select(1, grey(0xEF, tc)) < w0c or g1hi < w0c)

-- colour at 150 ppi: a red pixel tints its 2x2 block, the luma stays per pixel
local blk = buffer(4, 2, 3, function(x, y) return (x == 0 and y == 0) and { 255, 0, 0 } or { 255, 255, 255 } end)
P.apply(blk, 12, blk, 12, 3, 0, 0, 4, 2, 4, 2, tn)
local ar, ag = px(blk, 4, 3, 1, 1)
local fr, fg = px(blk, 4, 3, 3, 1)
check("colore a 150 ppi: il rosso tinge il suo blocco 2x2", ar > ag)
check("colore a 150 ppi: il blocco accanto resta neutro", fr == fg)
local pr = px(blk, 4, 3, 0, 0)
check("luma a 300 ppi: il pixel rosso resta più scuro del bianco accanto", lum(pr, ag, ag) < lum(ar, ag, ag) + 1)

-- rectangles: odd start grows to the 2x2 block, outside stays untouched; RGBA keeps alpha
local rb = buffer(6, 6, 4, function() return { 0, 0, 255 } end)
local x0, y0, w0, h0 = P.apply(rb, 24, rb, 24, 4, 1, 1, 2, 2, 6, 6, tn)
check("rettangolo dispari: allargato ai blocchi 2x2", x0 == 0 and y0 == 0 and w0 == 4 and h0 == 4)
local ux, uy, uz = px(rb, 6, 4, 5, 5)
check("fuori dal rettangolo: invariato", ux == 0 and uy == 0 and uz == 255)
check("RGBA: alfa conservato", rb[(1 * 6 + 1) * 4 + 3] == 255)
local sx, sy, sw2, sh2 = P.apply(rb, 24, rb, 24, 4, 5, 5, 3, 3, 6, 6, tn)
check("rettangolo al bordo: tagliato allo schermo", sx == 4 and sy == 4 and sw2 == 2 and sh2 == 2)

-- development only: never in the zip, never in the plugin
local function read(p) local f = assert(io.open(p, "rb")); local s = f:read("*a"); f:close(); return s end
local build = read(ROOT .. "/tools/build.py")
check("build.py non include la simulazione", not build:find("colorsoft", 1, true))
local boot = read(DIR .. "/boot.lua")
check("boot.lua: non fa niente senza COLORSOFT_SIM=1", boot:find('os.getenv("COLORSOFT_SIM") ~= "1" then return end', 1, true) ~= nil)
check("boot.lua: aggancia SDL3 e il dispositivo emulatore",
    boot:find('"ffi/framebuffer_SDL3"', 1, true) and boot:find('"device/sdl/device"', 1, true))
local emu = read(ROOT .. "/tools/emulatore.sh")
check("emulatore.sh: COLORSOFT_SIM=1 imposta LUA_INIT su boot.lua", emu:find("LUA_INIT=@", 1, true) and emu:find("colorsoft_sim/boot.lua", 1, true))
check("emulatore.sh: shot --colorsoft", emu:find("--colorsoft", 1, true) ~= nil)

print(string.format("%d passati, %d falliti", passed, failed))
if failed > 0 then error(failed .. " controlli falliti") end
