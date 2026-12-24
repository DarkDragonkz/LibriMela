--[[
LibriMela - comics, manga and PDF (paged documents).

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
  * Colour refresh: a new page of a paged document with hardware dithering on needs a
    "full" refresh (flashing Kaleido colour waveform GCC16). v2026.07.1 never asks for
    it (ReaderView:paintTo only sets dialog.dithered); the 2026.07.2 nightly does, but
    once per page and only with the GLOBAL "refresh_on_pages_with_images". So KOReader's
    own request is dropped and we ask, on both, once per page and per frame of the page
    (a tall page read in two frames with the «Larghezza» zoom), with every book screen
    profile, and never with «comic_color_refresh» off.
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
local Settings = require("librimela/settings")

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

-- Who set nightmode_document in this book: "auto" (LibriMela) or "user" (the Aa panel or
-- KOReader's own menu). KOReader writes the VALUE of every option at each close, so a value
-- in the book's settings does not say that anyone chose it.
C.NIGHT_KEY = "librimela_night_colors"

local function markNight(ui, who)
    local ds = ui.doc_settings
    if not (ds and type(ds.saveSetting) == "function") then return end
    if who then ds:saveSetting(C.NIGHT_KEY, who) else ds:delSetting(C.NIGHT_KEY) end
end

--- Note a value chosen by the user (panel, bottom menu, gesture): they all send
-- ConfigChange, which ReaderKoptListener consumes before it reaches the plugins. This
-- reader's instance only.
function C.watchNightChoice(ui)
    local kl = ui.koptlistener
    if not (C.isPaging(ui) and type(kl) == "table" and type(kl.onConfigChange) == "function")
        or rawget(kl, "_abx_night") then return end
    local orig = kl.onConfigChange
    kl.onConfigChange = function(this, name, ...)
        if name == "nightmode_document" then markNight(ui, "user") end
        return orig(this, name, ...)
    end
    kl._abx_night = true
end

--- At ReaderReady (before the first paint, no event: nothing more to refresh when Tascabile
-- chains chapters): a protected document gets nightmode_document = 1; one no longer
-- protected loses the 1 LibriMela had set. A value the user chose for this book, or a
-- default (long-press in the bottom menu), always wins. Returns true when it is ours.
function C.applyNightProtection(plugin)
    local ui, ds = plugin.ui, plugin.ui.doc_settings
    local conf = ui.document and ui.document.configurable
    if not (C.isPaging(ui) and conf and ds) then return false end
    local protected = plugin:isProtectedDocument()
    local default = G_reader_settings:readSetting("kopt_nightmode_document")
    local mark = ds:readSetting(C.NIGHT_KEY)
    if mark == nil and default == nil and conf.nightmode_document == 1 and ds:has("kopt_nightmode_document")
            and (protected or C.isComicFile(ui)) then
        mark = "auto" -- a book closed by an older version: 1 was LibriMela's, 0 nobody's choice
    end
    if mark == "auto" and conf.nightmode_document ~= 1 and ds:has("kopt_nightmode_document") then
        mark = "user" -- changed where we were not looking (LibriMela not loaded)
        markNight(ui, mark)
    end
    if mark == "user" then return false end
    if protected and default == nil then
        conf.nightmode_document = 1
        markNight(ui, "auto")
        return true
    end
    if mark == "auto" then
        conf.nightmode_document = default or 0
        markNight(ui, nil)
    end
    return false
end

function C.nightColorsReal(ui)
    return cfg(ui).nightmode_document == 1
end

function C.setNightColorsReal(ui, on)
    markNight(ui, "user")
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
        if not (ui.document and ui.document.hw_dithering and not this.page_scroll and this.state
                and Settings.isOn("enabled") and require("librimela/ui").colorOn()) then
            return cls_paint(this, bb, x, y)
        end
        -- KOReader's own "full" (the 2026.07.2 nightly) does not go out: see below
        local own = rawget(UIManager, "setDirty")
        local orig = UIManager.setDirty
        UIManager.setDirty = function(uim, widget, mode, ...)
            if widget == nil and mode == "full" then return end
            return orig(uim, widget, mode, ...)
        end
        local ok, err = pcall(cls_paint, this, bb, x, y)
        UIManager.setDirty = own
        if not ok then error(err, 0) end
        -- 4.10.14 (LM-core A3): state.drawn does not tell a new frame (never true in
        -- v2026.07.1, true for the second frame of a page in the nightly). The frame last
        -- refreshed (page and position in the page: moving to the next frame keeps the
        -- page) is remembered.
        local va = this.visible_area
        local key = tostring(this.state.page) .. (va and (":" .. tostring(va.x) .. ":" .. tostring(va.y)) or "")
        if this._abx_full_frame ~= key and Settings.isOn("comic_color_refresh") then
            this._abx_full_frame = key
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
    return Device.canHWDither ~= nil and Device:canHWDither() and require("librimela/ui").colorOn()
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
-- Status bar in comics (v2.2.2)
-- KOReader has ONE status bar for books and comics (G_reader_settings
-- "footer", "reader_footer_mode"): shown for books, it comes back in comics,
-- where ReaderZooming fits the page into "screen height - bar height"
-- (readerzooming.lua) - a smaller manga page. Comics get their own choice,
-- applied to THIS reader only (applyFooterMode() does not save
-- reader_footer_mode, so books keep theirs), then onUpdateFooter(true) lets the
-- footer send ReaderFooterVisibilityChange: ReaderView recomputes the layout
-- (SetDimensions) and the page uses the whole screen. Same calls as
-- Tascabile's hide_footer().
--------------------------------------------------------------------------
C.COMIC_EXT = { cbz = true, cbr = true, cb7 = true, cbt = true,
                jpg = true, jpeg = true, png = true, gif = true, webp = true, svg = true }

function C.isComicFile(ui)
    local file = ui and ui.document and ui.document.file or ""
    local ext = (file:match("%.([^%./\\]+)$") or ""):lower()
    return C.COMIC_EXT[ext] == true
end

function C.footerHidden()
    return Settings.read("comic_footer") ~= "show"
end

--- Show/hide the status bar in this comic; true if something changed.
function C.applyFooter(ui, hide)
    local view = ui.view
    local footer = view and view.footer
    if not (footer and footer.mode_list and type(footer.applyFooterMode) == "function") then return false end
    local visible = view.footer_visible and true or false
    if hide == not visible then return false end
    if hide then
        footer:applyFooterMode(footer.mode_list.off)
    else
        local mode = G_reader_settings:readSetting("reader_footer_mode")
        if not mode or mode == footer.mode_list.off then mode = footer.mode_list.page_progress or 1 end
        footer:applyFooterMode(mode)
    end
    if type(footer.onUpdateFooter) == "function" then footer:onUpdateFooter(true) end
    return true
end

--- At ReaderReady: after the other modules (a tick later, like Tascabile),
-- and one more tick for "show" so an explicit choice made here wins over a
-- plugin that hides the bar in its own chapters.
function C.scheduleFooter(plugin)
    local ui = plugin.ui
    if not C.isComicFile(ui) then return end
    local hide = C.footerHidden()
    local function apply()
        if ui.document then C.applyFooter(ui, hide) end
    end
    if hide then
        UIManager:nextTick(apply)
    else
        UIManager:nextTick(function() UIManager:nextTick(apply) end)
    end
end

function C.setFooterHidden(ui, hide)
    Settings.save("comic_footer", hide and "hide" or "show")
    Settings.flush()
    C.applyFooter(ui, hide)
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

--- 4.15.0 (A-1): «Capitolo 181 · One Piece» for the reading controls, from what the
-- content provider says about this file (Content API describe(): chapter, series), or nil
-- (an older provider, a file it does not describe). A name found is kept for that file;
-- none is asked again at the next opening of the controls (the provider may be ready then).
C._named = { file = nil, text = nil }
function C.chapterTitle(ui)
    local file = ui and ui.document and ui.document.file
    if type(file) ~= "string" then return nil end
    if C._named.file == file and C._named.text then return C._named.text end
    local text
    local okR, R = pcall(require, "librimela/content/registry")
    if okR and type(R) == "table" and type(R.describe) == "function" then
        local ok, d = pcall(R.describe, file)
        if ok and type(d) == "table" and type(d.series) == "string" then
            local chapter = d.chapter
            local okD, Data = pcall(require, "librimela/standalone/data")
            if okD and type(Data.chapterLabel) == "function" then chapter = Data.chapterLabel(chapter) end
            text = (type(chapter) == "string" and chapter ~= "") and (chapter .. " · " .. d.series) or d.series
        end
    end
    if text then C._named = { file = file, text = text } end
    return text
end

--- A plugin's `on…` handler: a function or, as KOReader's plugin loader wraps them, a
-- callable table.
local function callable(m)
    if type(m) == "function" then return true end
    local mt = type(m) == "table" and getmetatable(m) or nil
    return type(mt) == "table" and mt.__call ~= nil
end

--- 4.15.0 (A-1): Tascabile can show the page of the series of this chapter (its event
-- «TascabileOpenSeries»); false with a Tascabile that does not have it.
function C.canOpenSeries(ui)
    local t = C.tascabile(ui)
    return t ~= nil and callable(t.onTascabileOpenSeries)
end

function C.openSeries(ui)
    ui:handleEvent(Event:new("TascabileOpenSeries"))
end

return C
