-- Colorsoft simulation, live mode: entry point. DEVELOPMENT TOOL ONLY, never in the zip.
--
-- Loaded by LuaJIT before reader.lua through the environment:
--   COLORSOFT_SIM=1 LUA_INIT=@/path/to/tools/colorsoft_sim/boot.lua ./luajit reader.lua ...
-- (tools/emulatore.sh does it with COLORSOFT_SIM=1). Neither KOReader nor the profile is
-- changed: a module searcher patches the emulator device and the SDL framebuffer when
-- KOReader requires them. Without COLORSOFT_SIM=1 it does nothing.
if os.getenv("COLORSOFT_SIM") ~= "1" then return end

local dir = debug.getinfo(1, "S").source:match("^@(.*)[/\\][^/\\]*$") or "."
local cache = {}
local function mod(name)
    if not cache[name] then cache[name] = dofile(dir .. "/" .. name .. ".lua") end
    return cache[name]
end
package.loaded["colorsoft_sim.boot"] = { dir = dir, mod = mod }

local hooks = {
    ["device/sdl/device"] = function(m) return mod("live").device(m) end,
    ["ffi/framebuffer_SDL3"] = function(m) return mod("live").framebuffer(m) end,
    ["ffi/framebuffer_SDL2_0"] = function(m) return mod("live").framebuffer(m) end,
}

local loaders = package.loaders or package.searchers -- luacheck: ignore 143
table.insert(loaders, 1, function(name)
    local hook = hooks[name]
    if not hook then return nil end
    for i = 2, #loaders do
        local loader = loaders[i](name)
        if type(loader) == "function" then
            return function(...) return hook(loader(...)) end
        end
    end
    return nil
end)
io.stderr:write("ColorsoftSim: simulazione dello schermo Colorsoft attiva (", dir, ")\n")
