-- Colorsoft simulation for the emulator: calibration. DEVELOPMENT TOOL ONLY, never in the zip.
--
-- The only file to retune when the simulation is compared with the real Kindle Colorsoft
-- (Kaleido 3). The values are estimates from specifications and reviews (model of
-- copia-kindle/colori-simulazione/simcolori.py in the session notes), not lab measurements.
return {
    -- paper is not white and black is not full black (CIE L*)
    paper_L = 72,
    ink_L = 18,
    -- chroma kept by the panel (multiplier of CIE a* and b*), per waveform family:
    --   normale = GL16 / GLR16 / GC16 / DU (16 levels, no dithering)
    --   colori  = GCC16 / GLRC16 (the Kaleido waveforms, Bayer 4x4 dithering)
    chroma = { normale = 0.24, colori = 0.33 },
    -- grey levels of the panel (the grey layer stays at 300 ppi)
    levels = 16,
    -- the colour filter has half the resolution (150 ppi): chroma averaged on 2x2 blocks
    half_res_color = true,
    -- Bayer 4x4 dithering with the colour waveforms
    bayer_colori = true,
    -- 3D lookup table: 2^lut_bits steps per channel (5 = 32x32x32)
    lut_bits = 5,
    -- flashing refreshes (GC16, GCC16, flashing AUTO): inverted frame shown for this many
    -- ms before the new content (0 = only counted in the log). Env: COLORSOFT_SIM_FLASH_MS
    flash_ms = 0,
}
