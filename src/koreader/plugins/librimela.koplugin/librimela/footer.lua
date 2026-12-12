--[[
LibriMela - status bar.

Uses ONLY public ReaderFooter APIs:
  * footer:addAdditionalFooterContent(func) / removeAdditionalFooterContent(func)
    (same as the core Read timer and SSH plugins)
  * KOReader's native status-bar presets (G_reader_settings "footer_presets"):
    the "LibriMela" layout is saved as a normal preset, and the previous
    layout is saved first as "Prima di LibriMela", so the user can switch
    back from KOReader's own menu even after uninstalling this plugin.

Text produced: "7 pagine alla fine del capitolo  ·  45 di 312"
--]]
local Blitbuffer = require("ffi/blitbuffer")
local UIManager = require("ui/uimanager")
local Notification = require("ui/widget/notification")
local Settings = require("librimela/settings")
local util = require("util")

local Footer = {}

Footer.PRESET_NAME = "LibriMela"
Footer.OLD_PRESET_NAMES = { ["Apple Books"] = "LibriMela", ["Prima di Apple Books"] = "Prima di LibriMela" }
Footer.BACKUP_PRESET_NAME = "Prima di LibriMela"

-- v2.1.0: pages to the end of the chapter (the user asked for pages, not
-- minutes). ReaderToc:getChapterPagesLeft(pageno, true) = screen pages after
-- the current one in this chapter (readertoc.lua).
--- 4.10.21 (review LM-ui B1): pages left after `pageno` and whether they are the
-- chapter's (true) or, without a usable ToC, the book's (false). Shared by the status
-- bar and the reading controls; the ToC is asked inside a pcall.
function Footer.pagesLeft(ui, pageno)
    if not (ui and pageno) then return nil end
    if ui.toc and ui.toc.getChapterPagesLeft then
        local ok, v = pcall(ui.toc.getChapterPagesLeft, ui.toc, pageno, true)
        if ok and v then return v, true end
    end
    local doc = ui.document
    if doc and doc.getTotalPagesLeft then
        local ok, v = pcall(doc.getTotalPagesLeft, doc, pageno)
        if ok and v then return v, false end
    end
    return nil
end

local function chapterPagesLeft(footer)
    local left, in_chapter = Footer.pagesLeft(footer.ui, footer.pageno)
    if not left then return nil end
    local of = in_chapter and "del capitolo" or "del libro"
    if left <= 0 then
        return "Ultima pagina " .. of
    elseif left == 1 then
        return "1 pagina alla fine " .. of
    end
    return string.format("%d pagine alla fine %s", left, of)
end

local function pageOfTotal(footer)
    local ui = footer.ui
    local pageno = footer.pageno
    if not pageno then return nil end
    if ui.pagemap and ui.pagemap:wantsPageLabels() then
        local label = ui.pagemap:getCurrentPageLabel(true)
        local last = ui.pagemap:getLastPageLabel(true)
        if label and last then
            return string.format("%s di %s", label, last)
        end
    end
    local total = footer.pages or ui.document:getPageCount()
    return string.format("%d di %d", pageno, total)
end

-- shared with the reading controls (librimela/controls)
Footer.pageOfTotal = pageOfTotal

--- "page" (iOS: only the page number at rest) or "full" (pages left · X di Y).
-- Default iOS: the controls (tap in the middle) already show the pages left in
-- the chapter and "X di Y", so the full line repeated them. Without the
-- controls the full line stays, or that information would be nowhere.
function Footer.style()
    local s = Settings.read("footer_style")
    if s == "page" or s == "full" then return s end
    return Settings.feature("center_controls") and "page" or "full"
end

function Footer.makeContentFunc(plugin)
    return function()
        if not Settings.feature("footer") then return nil end
        local footer = plugin.ui.view and plugin.ui.view.footer
        if not footer then return nil end
        -- "page": as iOS with the controls hidden, only the page number (the
        -- pages left and "X di Y" appear with a tap in the middle)
        if Footer.style() == "page" then
            local ui = footer.ui
            if ui and ui.pagemap and ui.pagemap.wantsPageLabels and ui.pagemap:wantsPageLabels() then
                local label = ui.pagemap:getCurrentPageLabel(true)
                if label then return tostring(label) end
            end
            return footer.pageno and tostring(footer.pageno) or nil
        end
        local parts = {}
        if Settings.isOn("footer_show_time") then
            local s = chapterPagesLeft(footer)
            if s then table.insert(parts, s) end
        end
        if Settings.isOn("footer_show_page") then
            local s = pageOfTotal(footer)
            if s then table.insert(parts, s) end
        end
        if #parts == 0 then return nil end
        return table.concat(parts, "  \u{00B7}  ")
    end
end

-- Grey text like Apple Books' page number. ReaderFooter has no colour
-- option: we set fgcolor on its TextWidget, and again whenever
-- updateFooterFont() recreates it (instance-level wrapper, this book only).
-- #333 instead of a light grey: readable on E-Ink (user feedback on device).
Footer.TEXT_COLOR = Blitbuffer.COLOR_GRAY_3 or Blitbuffer.gray(0.8)
-- On a dark page (Scuro by day) the dark grey was invisible (seen in the
-- emulator): light grey instead. Night mode inverts the whole screen, and
-- documentColors() is already pre-inverted, so the same test works there.
Footer.TEXT_COLOR_ON_DARK = Blitbuffer.gray(0.3)

--- Status bar / header text colour for the current page colour.
function Footer.textColor(ui)
    if Settings.feature("themes") and ui and ui.document and ui.document.provider == "crengine" then
        local Themes = require("librimela/themes")
        local ok, bg = pcall(function() return (Themes.documentColors(Themes.current())) end)
        local r, g, b
        if ok and type(bg) == "string" then r, g, b = bg:match("^#(%x%x)(%x%x)(%x%x)$") end
        if r then
            local luma = (0.299 * tonumber(r, 16) + 0.587 * tonumber(g, 16) + 0.114 * tonumber(b, 16)) / 255
            if luma < 0.5 then return Footer.TEXT_COLOR_ON_DARK end
        end
    end
    return Footer.TEXT_COLOR
end

-- ReaderFooter paints its strip on a hard-coded WHITE FrameContainer
-- (readerfooter.lua, updateFooterContainer: background = COLOR_WHITE), which
-- showed as a white band under a sepia page. We give it the page colour
-- (pre-inverted in night mode, like the page itself).
local function themeBackground(ui)
    if not (Settings.feature("themes") and ui and ui.document and ui.document.provider == "crengine") then
        return nil
    end
    local Themes = require("librimela/themes")
    local bg = Themes.documentColors(Themes.current())
    return Blitbuffer.colorFromString(bg)
end

function Footer.applyColors(ui)
    local footer = ui and ui.view and ui.view.footer
    if not footer then return end
    if Settings.feature("footer") and footer.footer_text then
        footer.footer_text.fgcolor = Footer.textColor(ui)
    end
    if footer.footer_content then
        footer.footer_content.background = themeBackground(ui) or Blitbuffer.COLOR_WHITE
    end
end

local function wrap(footer, method, ui)
    local cls_fn = footer[method]
    if type(cls_fn) ~= "function" then return end
    footer[method] = function(this, ...)
        local r = cls_fn(this, ...)
        Footer.applyColors(ui)
        return r
    end
end

function Footer.install(plugin)
    local footer = plugin.ui.view and plugin.ui.view.footer
    if not footer or not footer.addAdditionalFooterContent then return end
    plugin._abx_footer_func = plugin._abx_footer_func or Footer.makeContentFunc(plugin)
    footer:addAdditionalFooterContent(plugin._abx_footer_func)
    if not rawget(footer, "_abx_colors") then
        -- both rebuild the widgets we recolour
        wrap(footer, "updateFooterFont", plugin.ui)
        wrap(footer, "updateFooterContainer", plugin.ui)
        footer._abx_colors = true
    end
    Footer.applyColors(plugin.ui)
end

function Footer.uninstall(plugin)
    local footer = plugin.ui.view and plugin.ui.view.footer
    if footer and plugin._abx_footer_func and footer.removeAdditionalFooterContent then
        footer:removeAdditionalFooterContent(plugin._abx_footer_func)
    end
end

--- Clean status bar: only our line, centred, no progress bar, no icons.
function Footer.applyPreset(plugin)
    local footer = plugin.ui.view and plugin.ui.view.footer
    if not (footer and footer.buildPreset and footer.loadPreset) then
        UIManager:show(Notification:new{ text = "Barra di stato non disponibile in questa versione." })
        return
    end
    require("librimela/backup").snapshotGlobal("footer")
    local presets = G_reader_settings:readSetting("footer_presets", {})
    -- 1. keep the user's current layout as a native preset (only once)
    if not presets[Footer.BACKUP_PRESET_NAME] then
        local backup = footer:buildPreset()
        -- our own content (registered at init) switched additional_content on:
        -- the user's original layout did not have it unless another plugin adds content
        local n = footer.additional_footer_content and #footer.additional_footer_content or 0
        if n <= 1 then backup.footer.additional_content = nil end
        presets[Footer.BACKUP_PRESET_NAME] = backup
    end
    -- 2. build the Apple Books layout from the current one
    local p = footer:buildPreset()
    local s = p.footer
    for _, k in ipairs({ "page_progress", "pages_left_book", "time", "pages_left", "battery",
                        "percentage", "book_time_to_read", "chapter_time_to_read", "frontlight",
                        "mem_usage", "wifi_status", "book_title", "book_chapter", "bookmark_count",
                        "chapter_progress", "frontlight_warmth", "custom_text", "book_author",
                        "page_turning_inverted" }) do
        s[k] = false
    end
    s.additional_content = true
    s.all_at_once = true
    s.disable_progress_bar = true
    s.toc_markers = false
    s.align = "center"
    s.item_prefix = "compact_items"
    s.items_separator = "none"
    s.bottom_horizontal_separator = false
    s.text_font_size = 14
    s.text_font_bold = false
    -- The default container (DMINIBAR_CONTAINER_HEIGHT = 14) is too short for
    -- Inter's line height: the text overflowed below the screen edge (seen on
    -- a Colorsoft). Taller container + real bottom margin.
    s.container_height = 30
    s.container_bottom_padding = 10
    s.hide_empty_generators = true
    s.reclaim_height = false
    local inter = "./fonts/applebooks/inter/Inter-Regular.ttf"
    if util.fileExists(inter) then
        s.text_font_face = inter
        s.text_font_face_index = 0
    end
    p.reader_footer_mode = 1
    presets[Footer.PRESET_NAME] = p
    G_reader_settings:saveSetting("footer_presets", presets)
    footer:loadPreset(p)
    UIManager:show(Notification:new{ text = "Barra di stato «LibriMela» attiva." })
end

function Footer.restorePreset(plugin)
    local footer = plugin.ui.view and plugin.ui.view.footer
    local presets = G_reader_settings:readSetting("footer_presets", {})
    local backup = presets[Footer.BACKUP_PRESET_NAME]
    if footer and backup then
        footer:loadPreset(backup)
        UIManager:show(Notification:new{ text = "Barra di stato originale ripristinata." })
        return true
    end
    UIManager:show(Notification:new{ text = "Nessun backup della barra di stato trovato." })
    return false
end

--- v2.x saved the presets as "Apple Books" / "Prima di Apple Books": rename
-- them once (an existing new name is never overwritten). Returns the count.
function Footer.migratePresetNames()
    local presets = G_reader_settings:readSetting("footer_presets")
    if type(presets) ~= "table" then return 0 end
    local n = 0
    for old, new in pairs(Footer.OLD_PRESET_NAMES) do
        if presets[old] ~= nil and presets[new] == nil then
            presets[new] = presets[old]
            presets[old] = nil
            n = n + 1
        end
    end
    if n > 0 then
        G_reader_settings:saveSetting("footer_presets", presets)
        G_reader_settings:flush()
    end
    return n
end

return Footer
