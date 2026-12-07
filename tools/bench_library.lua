-- G3: Libreria scan and sort with LibriMela's code, one library per process.
-- Run from the isolated KOReader folder: ./luajit bench_library.lua N PLUGIN_DIR LIB_PARENT
-- (the test libraries are LIB_PARENT/lib<N>, made with fake EPUB files)
local N, PLUG, LIBS = tonumber(arg[1]), arg[2], arg[3] or os.getenv("LM_BENCH_LIBS") or "."
package.path = PLUG .. "/?.lua;frontend/?.lua;common/?.lua;" .. package.path
package.cpath = "common/?.so;libs/?.so;" .. package.cpath
package.loaded.logger = { warn = function() end, info = function() end, dbg = function() end, err = function() end }
package.loaded["librimela/settings"] = { read = function() return nil end }
local ffi = require("ffi")
ffi.cdef[[ typedef struct { long tv_sec; long tv_nsec; } lm_ts2; int clock_gettime(int, lm_ts2 *); ]]
local ts = ffi.new("lm_ts2")
local function now() ffi.C.clock_gettime(1, ts); return tonumber(ts.tv_sec) * 1000 + tonumber(ts.tv_nsec) / 1e6 end
local Data = require("librimela/standalone/data")
local env = { has_provider = function(p) return p:match("%.epub$") ~= nil end }
local root = LIBS .. "/lib" .. N
local function median(t) table.sort(t); return t[math.ceil(#t / 2)] end
local a = now()
local items, info = Data.scanBooks(root, env)
local first = now() - a
local t = {}
for i = 1, 5 do a = now(); items, info = Data.scanBooks(root, env); t[i] = now() - a end
local warm = median(t)
local function measure(fn) local r = {}; for i = 1, 3 do local b = now(); fn(); r[i] = now() - b end; return median(r) end
local title = measure(function() Data.arrange(items, "all", "title", {}) end)
local recent = measure(function() Data.arrange(items, "all", "recent", {}) end)
local mem = collectgarbage("count")
print(string.format("%d\t%d\t%s\t%.1f\t%.1f\t%.1f\t%.1f\t%.0f", N, #items, tostring(info and info.truncated or false),
    first, warm, title, recent, mem))
