--[[
Apple Books Experience - comics, manga and PDF (paged documents).

Everything here drives KOReader's OWN per-document options, the same way the
bottom menu (ConfigDialog) does: a "ConfigChange" event (ReaderKoptListener
stores the value in document.configurable, saved with the book) followed by
the option's own event. Sources verified in koreader master (dec. 2026):

  * Night mode: KoptOptions "nightmode_document" ("Invert Document", also in
    v2026.07.1). KoptInterface:drawPage() draws the page inverted when it is
    1 AND night mode is on: on the inverted screen the comic shows its REAL
    colours while menus stay dark. No night-mode flip, so no full-screen
    flash and no notification when Tascabile chains chapters with
    ReaderUI:switchDocument() (v2.1 flipped night mode off/on at every file).
  * Colour refresh: ReaderView:paintTo() requests a "full" refresh (flashing
    Kaleido colour waveform GCC16) on the first paint of a page of a paged
    document with hardware dithering on, only if the GLOBAL
    "refresh_on_pages_with_images" is on. Our book screen profiles switch that
    off for books, so we request the same refresh for comics ourselves.
  * Reading order: "ToggleReadingOrder" (ReaderView, saved per book).
  * Zoom: "SetZoomMode" (ReaderZooming, Dispatcher "zoom").
  * View mode: config "page_scroll" + "SetScrollMode" (KoptOptions).
  * Colour: config "hw_dithering" + "HWDitheringUpdate" (KoptOptions).
  * Contrast: config "contrast" + "GammaUpdate" (KoptOptions).
  * Tascabile (if installed): its events "TascabilePrevChapter" /
    "TascabileNextChapter" (registered Dispatcher actions).
--]]
local Device = require("device")
local Event = require("ui/event")
local UIManager = require("ui/uimanager")
local Settings = require("abx/settings")
local Screen = Device.screen

local C = {}

C.CONTRAST = { 0.8, 1.0, 1.5, 2.0, 4.0 }
C.ZOOM = {
    { mode = "page",       label = "Pagina intera" },
    { mode = "pagewidth",  label = "Larghezza" },
    { mode = "pageheight", label = "Altezza" },
}

--- Paged document (PDF, DjVu, CBZ/CBR, images): anything crengine does not lay out.
function C.isPaging(ui)
    return ui ~= nil and ui.document ~= nil and ui.document.provider ~= "crengine"
end

local function cfg(ui)
    return ui.document and ui.document.configurable or {}
end

local function config(ui, name, value, event, arg)
    ui:handleEvent(Event:new("ConfigChange", name, value))
    if event then ui:handleEvent(Event:new(event, arg)) end
end

--------------------------------------------------------------------------
-- Night mode: real colours for comics (native "Invert Document")
--------------------------------------------------------------------------

--- At ReaderReady (before the first paint): a protected document gets
-- nightmode_document = 1 unless the user chose a value for this book or a
-- default (long-press in the bottom menu) - their choice always wins.
-- Returns true when we set it.
function C.applyNightProtection(plugin)
    local ui = plugin.ui
    if not (plugin:isProtectedDocument() and ui.document.configurable) then return false end
    if ui.doc_settings and ui.doc_settings:has("kopt_nightmode_document") then return false end
    if G_reader_settings:has("kopt_nightmode_document") then return false end
    ui.document.configurable.nightmode_document = 1
    return true
end

function C.nightColorsReal(ui)
    return cfg(ui).nightmode_document == 1
end

function C.setNightColorsReal(ui, on)
    config(ui, "nightmode_document", on and 1 or 0)
end

--------------------------------------------------------------------------
-- Colour refresh for comics (Kaleido)
--------------------------------------------------------------------------
function C.installRefresh(plugin)
    local ui = plugin.ui
    local view = ui.view
    if not (C.isPaging(ui) and view and view.paintTo) or rawget(view, "_abx_comic_refresh") then return end
    if not (Device.hasKaleidoWfm and Device:hasKaleidoWfm()) then return end
    local cls_paint = view.paintTo
    view.paintTo = function(this, bb, x, y)
        local first = this.state ~= nil and this.state.drawn == false
        cls_paint(this, bb, x, y)
        if first and Settings.isOn("comic_color_refresh")
                and not G_reader_settings:nilOrTrue("refresh_on_pages_with_images") -- core already does it
                and ui.document and ui.document.hw_dithering and not this.page_scroll
                and Screen.isColorEnabled and Screen:isColorEnabled() then
            UIManager:setDirty(nil, "full")
        end
    end
    view._abx_comic_refresh = true
end

--------------------------------------------------------------------------
-- "Aa" panel controls
--------------------------------------------------------------------------
function C.isRtl(ui)
    return ui.view and ui.view.inverse_reading_order == true
end

function C.setRtl(ui, rtl)
    ui:handleEvent(Event:new("ToggleReadingOrder", rtl and true or false))
end

function C.zoomMode(ui)
    return ui.view and ui.view.zoom_mode
end

function C.setZoom(ui, mode)
    ui:handleEvent(Event:new("SetZoomMode", mode))
end

function C.isScroll(ui)
    return ui.view and ui.view.page_scroll == true
end

function C.setScroll(ui, on)
    config(ui, "page_scroll", on and 1 or 0, "SetScrollMode", on and true or false)
end

function C.canFullColor()
    return Device.canHWDither ~= nil and Device:canHWDither() and Screen.isColorEnabled ~= nil and Screen:isColorEnabled()
end

function C.isFullColor(ui)
    return ui.document and ui.document.hw_dithering == true
end

function C.setFullColor(ui, on)
    config(ui, "hw_dithering", on and 1 or 0, "HWDitheringUpdate", on and true or false)
end

function C.contrast(ui)
    return tonumber(cfg(ui).contrast) or 1.0
end

--- Next/previous step of C.CONTRAST from the current value.
function C.stepContrast(ui, dir)
    local cur = C.contrast(ui)
    local idx = 1
    for i, v in ipairs(C.CONTRAST) do
        if v <= cur + 1e-6 then idx = i end
    end
    idx = math.max(1, math.min(#C.CONTRAST, idx + dir))
    local v = C.CONTRAST[idx]
    -- a value set outside our steps (bottom menu) never moves the wrong way
    if (dir > 0 and v <= cur) or (dir < 0 and v >= cur) then return cur end
    config(ui, "contrast", v, "GammaUpdate", v)
    return v
end

--------------------------------------------------------------------------
-- Tascabile
--------------------------------------------------------------------------
--- The Tascabile plugin instance if THIS file is one of its chapters.
function C.tascabile(ui)
    local t = ui and ui.tascabile
    if not (t and type(t.tracking) == "function") then return nil end
    local ok, tracked = pcall(t.tracking, t)
    if ok and tracked then return t end
    return nil
end

function C.chapter(ui, step)
    ui:handleEvent(Event:new(step < 0 and "TascabilePrevChapter" or "TascabileNextChapter"))
end

return C
