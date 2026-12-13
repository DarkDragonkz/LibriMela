-- Colorsoft simulation, live mode: patches of the emulator. DEVELOPMENT TOOL ONLY, never in the zip.
--
-- * device: the emulator says it can dither in hardware and has the Kaleido waveforms, like
--   the Colorsoft, so UIManager keeps the dither hints (it drops them when hw_dithering is off)
--   and LibriMela/KOReader take the same paths as on the Kindle;
-- * framebuffer: each refresh gets the waveform the Colorsoft would use (waveform.lua), and
--   the refreshed area goes through the panel model (panel.lua) into a shadow buffer that is
--   what the SDL window shows. Counts of waveforms and flashes go to the log.
local ffi = require("ffi")
local boot = package.loaded["colorsoft_sim.boot"]
local cfg = boot.mod("colorsoft_sim")
local Waveform = boot.mod("waveform")
local Panel = boot.mod("panel")

local L = {}

local logger
local function log(...)
    if logger == nil then
        local ok, l = pcall(require, "logger")
        logger = ok and l or false
    end
    if logger then logger.info("ColorsoftSim:", ...) else print("ColorsoftSim:", ...) end
end

function L.device(m)
    m.canHWDither = function() return true end
    m.hasKaleidoWfm = function() return true end
    return m
end

local KINDS = {
    refreshPartial = "partial", refreshNoMergePartial = "partial",
    refreshFlashPartial = "flashpartial",
    refreshUI = "ui", refreshNoMergeUI = "ui",
    refreshFlashUI = "flashui",
    refreshFull = "full",
    refreshFast = "fast", refreshA2 = "a2",
}

local ORDER = { "GCC16", "GLRC16", "GC16", "AUTO", "GL16", "GLR16", "DU", "A2" }

function L.framebuffer(M)
    local flash_ms = tonumber(os.getenv("COLORSOFT_SIM_FLASH_MS") or "") or cfg.flash_ms or 0
    local verbose = os.getenv("COLORSOFT_SIM_LOG") == "all"
    local t0 = os.clock()
    local tables = { normale = Panel.tables(cfg, "normale"), colori = Panel.tables(cfg, "colori") }
    log(string.format("tabelle pronte in %.0f ms (LUT %d^3)", (os.clock() - t0) * 1000, 2 ^ (cfg.lut_bits or 5)))
    local stats = { n = 0, flash = 0, wf = {}, ms = 0, ms_max = 0, ms_full = nil }

    local function summary()
        local parts = {}
        for _, wf in ipairs(ORDER) do
            if stats.wf[wf] then parts[#parts + 1] = wf .. " " .. stats.wf[wf] end
        end
        return string.format("refresh %d, lampi %d (%s); modello %.1f ms in media, max %.1f%s",
            stats.n, stats.flash, table.concat(parts, ", "),
            stats.n > 0 and stats.ms / stats.n or 0, stats.ms_max,
            stats.ms_full and string.format(", schermo intero %.1f ms", stats.ms_full) or "")
    end

    for name, kind in pairs(KINDS) do
        local orig = M[name]
        M[name] = function(self, x, y, w, h, d)
            local sw, sh = self:getWidth(), self:getHeight()
            local rw, rh = w or sw, h or sh
            if rw > sw then rw = sw end
            if rh > sh then rh = sh end
            local dec = Waveform.decide(kind, rw, rh, d, {
                width = sw, height = sh, color = not self.isColorEnabled or self:isColorEnabled() })
            self._csim = dec
            stats.n = stats.n + 1
            stats.wf[dec.waveform] = (stats.wf[dec.waveform] or 0) + 1
            if dec.flash then stats.flash = stats.flash + 1 end
            if verbose or dec.flash or dec.color then
                log(string.format("%s %s %dx%d%s%s | %s", kind, dec.waveform, rw, rh,
                    d and " dither" or "", dec.flash and " LAMPO" or "", summary()))
            end
            return orig(self, x, y, w, h, d)
        end
    end

    local orig_render = M._render
    M._render = function(self, bb, x, y, w, h)
        local dec = self._csim or { color = false }
        local sim = self._csim_bb
        if not sim or sim.w ~= bb.w or sim.h ~= bb.h or sim:getType() ~= bb:getType() then
            if sim then sim:free() end
            sim = require("ffi/blitbuffer").new(bb.w, bb.h, bb:getType())
            self._csim_bb = sim
        end
        sim:setRotation(bb:getRotation())
        local px, py, pw, ph = bb:getPhysicalRect(x, y, w, h)
        local c0 = os.clock()
        Panel.apply(bb.data, bb.stride, sim.data, sim.stride, 4, px, py, pw, ph, bb.w, bb.h,
            tables[dec.color and "colori" or "normale"])
        local ms = (os.clock() - c0) * 1000
        stats.ms = stats.ms + ms
        if ms > stats.ms_max then stats.ms_max = ms end
        if pw * ph >= bb.w * bb.h then stats.ms_full = ms end
        if dec.flash and flash_ms > 0 then
            sim:invertRect(x, y, w, h)
            orig_render(self, sim, x, y, w, h)
            ffi.C.usleep(flash_ms * 1000)
            sim:invertRect(x, y, w, h)
        end
        return orig_render(self, sim, x, y, w, h)
    end

    local orig_close = M.close
    M.close = function(self, ...)
        log("riepilogo: " .. summary())
        return orig_close(self, ...)
    end
    return M
end

pcall(ffi.cdef, "int usleep(unsigned int usec);")

return L
