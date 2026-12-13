-- Colorsoft simulation, screenshot mode. DEVELOPMENT TOOL ONLY, never in the zip.
--
-- Passes a normal screenshot (raw RGB, 8 bit per channel) through the same panel model as
-- the live mode. A screenshot does not say which waveform each area got: the whole image
-- uses one family, "normale" (GL16/GLR16/GC16) or "colori" (GCC16/GLRC16).
--   luajit shot.lua IN.rgb OUT.rgb WIDTH HEIGHT [normale|colori] [bench]
-- tools/emulatore.sh shot NAME --colorsoft[=colori] converts the PNG with ImageMagick around it.
local dir = arg[0]:match("^(.*)[/\\][^/\\]*$") or "."
local cfg = dofile(dir .. "/colorsoft_sim.lua")
local Panel = dofile(dir .. "/panel.lua")
local ffi = require("ffi")

local inp, out, w, h, family, bench = arg[1], arg[2], tonumber(arg[3]), tonumber(arg[4]), arg[5] or "normale", arg[6]
assert(inp and out and w and h, "uso: luajit shot.lua IN.rgb OUT.rgb LARGHEZZA ALTEZZA [normale|colori]")
assert(cfg.chroma[family], "famiglia di waveform sconosciuta: " .. family)
local fh = assert(io.open(inp, "rb"))
local data = fh:read("*a")
fh:close()
assert(#data == w * h * 3, string.format("dimensione %d, attesa %d", #data, w * h * 3))
local buf = ffi.new("uint8_t[?]", #data)
ffi.copy(buf, data, #data)
local t0 = os.clock()
local tables = Panel.tables(cfg, family)
local t1 = os.clock()
Panel.apply(buf, w * 3, buf, w * 3, 3, 0, 0, w, h, w, h, tables)
local t2 = os.clock()
if bench then
    -- the live mode works on RGBA: time a full-screen pass there too
    local rgba = ffi.new("uint8_t[?]", w * h * 4)
    local t3 = os.clock()
    Panel.apply(rgba, w * 4, rgba, w * 4, 4, 0, 0, w, h, w, h, tables)
    io.stderr:write(string.format("tabelle %.0f ms, schermo intero RGB %.1f ms, RGBA %.1f ms\n",
        (t1 - t0) * 1000, (t2 - t1) * 1000, (os.clock() - t3) * 1000))
end
fh = assert(io.open(out, "wb"))
fh:write(ffi.string(buf, #data))
fh:close()
