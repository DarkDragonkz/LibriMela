--[[
LibriMela - «Correzione colori» (4.10.28): one setting, four levels, for colour
screens only (UI.colorOn()). Study: correzioni/colori-studio.md of the notes.

  Spenta  : nothing changes.
  Leggera : saturation 1.2 for colour pages of comics/PDF (KOReader's own page
            saturation, in memory only) and for LibriMela's covers. No flash added.
  Media   : the default (the user's choice, D90). Saturation 1.35, plus the Kaleido colour waveform: colour comics/PDF
            get KOReader's hardware dithering in memory («Colori pieni»), pictures
            of books keep their colour refresh (see extras.installCalmImages).
  Forte   : saturation 1.5, plus screens with covers refresh in colour (flashui,
            GCC16 on the Colorsoft) when their page changes.

What the user chose in a book wins: a book whose colours were set by hand
(«Colori pieni»/«Colori normali», KOReader's Dithering or Saturation) is left
alone (doc setting "librimela_color_choice", written by noteChoice). Nothing is
written to the sidecar by the correction itself: configurable keeps its values.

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
CF.MIN_SPREAD = 24    -- max-min of r, g, b for a coloured point (sepia paper is ~15)
CF.MIN_SHARE = 0.03   -- share of coloured points for a colour page
CF.PAGES = 3          -- pages looked at before a document counts as black and white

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
function CF.refreshMode(mode, has_images)
    if mode == "ui" and has_images and CF.params().screen_flash then return "flashui" end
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
-- read only (well under a millisecond).
function CF.isColorBB(bb, x, y, w, h)
    if not (isRGB(bb) and type(bb.getPixel) == "function") then return false end
    w, h = math.min(w, bb:getWidth() - x), math.min(h, bb:getHeight() - y)
    if w <= 0 or h <= 0 then return false end
    local n, hits = 0, 0
    local need = CF.MIN_SHARE * CF.GRID * CF.GRID
    for j = 0, CF.GRID - 1 do
        local py = y + math.floor((j + 0.5) * h / CF.GRID)
        for i = 0, CF.GRID - 1 do
            local px = x + math.floor((i + 0.5) * w / CF.GRID)
            local ok, c = pcall(function() return bb:getPixel(px, py):getColorRGB32() end)
            if ok and c then
                n = n + 1
                local r, g, b = c.r, c.g, c.b
                if math.max(r, g, b) - math.min(r, g, b) >= CF.MIN_SPREAD then
                    hits = hits + 1
                    if hits >= need then return true end
                end
            end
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

local function chosen(ui)
    local ds = ui.doc_settings
    return ds and type(ds.readSetting) == "function" and ds:readSetting(CF.CHOICE_KEY) == true
end

local function apply(view, ui, p, st)
    local conf = ui.document.configurable or {}
    local redraw = nil
    if p.saturation ~= 1.0 and (tonumber(conf.saturation) or 1.0) == 1.0 then
        if type(view.onSaturationUpdate) == "function" then
            view:onSaturationUpdate(p.saturation, true)
        else
            view.state.saturation = p.saturation
        end
        redraw = "ui"
    end
    if p.doc_waveform and not ui.document.hw_dithering then
        st.waveform = true
        ui.document.hw_dithering = true
        if view.dialog then view.dialog.dithered = true end
        redraw = "full"
    end
    if redraw then
        local UIManager = require("ui/uimanager")
        UIManager:setDirty(view.dialog, redraw)
    end
end

--- Paint hook for documents with pages (comics, PDF): the first CF.PAGES pages
-- are looked at; a colour one turns the level on for the document.
function CF.install(plugin)
    local ui = plugin and plugin.ui
    local view = ui and ui.view
    if not (ui and ui.paging and view and view.paintTo) or rawget(view, "_abx_colorfix") then return end
    local st = { seen = {}, n = 0 }
    view._abx_colorfix = st
    local cls_paint = view.paintTo
    view.paintTo = function(this, bb, x, y)
        -- KOReader's DitheringUpdate puts the sidecar value back: keep ours
        if st.waveform and not st.chosen and ui.document then ui.document.hw_dithering = true end
        local first = this.state and this.state.drawn == false
        cls_paint(this, bb, x, y)
        if st.done or st.chosen or not first or not ui.document then return end
        local page = this.state.page
        if st.seen[page] then return end
        if chosen(ui) then st.chosen = true; return end
        local p = CF.params()
        if p.id == "off" then return end
        st.seen[page] = true
        st.n = st.n + 1
        local d = this.dimen
        local w = d and d.w or (bb.getWidth and bb:getWidth()) or 0
        local h = d and d.h or (bb.getHeight and bb:getHeight()) or 0
        if CF.isColorBB(bb, d and d.x or x or 0, d and d.y or y or 0, w, h) then
            st.done, st.color = true, true
            apply(this, ui, p, st)
        elseif st.n >= CF.PAGES then
            st.done = true
        end
    end
end

return CF
