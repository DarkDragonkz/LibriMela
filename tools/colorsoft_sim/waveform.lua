-- Colorsoft simulation: which waveform the Kindle Colorsoft (MTK, Kaleido 3) uses for a
-- KOReader refresh. DEVELOPMENT TOOL ONLY, never in the zip.
--
-- Port of KOReader's base/ffi/framebuffer_mxcfb.lua as on the Kindle (225adba):
--   * init, isMTK + hasColorScreen: ui = GL16, flashui = AUTO, partial = REAGL (GLR16),
--     full = GC16, fast = DU, a2 = A2, colour modes GCC16 and GLRC16;
--   * refresh_mtk: a dithered flashui covering at least 25% of the screen is sent as full;
--     dithering is dropped on non-flashing updates that are not REAGL;
--   * mxc_update: with dither and colour enabled, REAGL becomes GLRC16 and GC16 becomes GCC16.
-- Night mode is not modelled (the simulation is for day mode).
local W = {}

W.CFA_UI_MIN_AREA = 0.25 -- KINDLE_CFA_UI_MIN_AREA in framebuffer_mxcfb.lua

-- KOReader refresh -> { is_flashing, waveform } on the Colorsoft
W.KINDS = {
    partial = { false, "GLR16" },
    flashpartial = { true, "GLR16" },
    ui = { false, "GL16" },
    flashui = { true, "AUTO" },
    full = { true, "GC16" },
    fast = { false, "DU" },
    a2 = { false, "A2" },
}

-- kind: one of W.KINDS; w, h: size of the refreshed area; dither: the refresh's dither hint;
-- ctx = { width, height (screen), color (colour rendering enabled, default true) }.
-- Returns { waveform, color (Kaleido waveform), flash (visible black/white flash), flashing }.
function W.decide(kind, w, h, dither, ctx)
    local k = W.KINDS[kind]
    if not k then error("unknown refresh kind: " .. tostring(kind)) end
    local flashing, wf = k[1], k[2]
    dither = dither and true or false
    local color = ctx.color ~= false
    -- refresh_mtk: large dithered flashui -> full (so that mxc_update promotes it to GCC16)
    if dither and flashing and color and wf == "AUTO"
      and w * h >= W.CFA_UI_MIN_AREA * ctx.width * ctx.height then
        wf = "GC16"
    end
    -- refresh_mtk: on colour panels, dithering partial (non-flashing) updates is dropped unless REAGL
    if dither and not flashing and wf ~= "GLR16" then
        dither = false
    end
    -- mxc_update: promotion to the Kaleido waveforms
    local cfa = false
    if dither and color then
        if wf == "GLR16" then
            wf, cfa = "GLRC16", true
        elseif wf == "GC16" then
            wf, cfa = "GCC16", true
        end
    end
    -- GC16 and GCC16 go through black; a flashing AUTO on the colour panel picks GC16.
    -- REAGL (GLR16, GLRC16) is sent as a full update but does not flash.
    local flash = wf == "GC16" or wf == "GCC16" or (wf == "AUTO" and flashing)
    return { waveform = wf, color = cfa, flash = flash, flashing = flashing }
end

return W
