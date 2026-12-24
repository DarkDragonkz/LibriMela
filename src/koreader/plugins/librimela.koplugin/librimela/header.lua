--[[
LibriMela - running header.

Apple Books shows the book (or chapter) title, small and grey, centred in
the top margin. KOReader has no such element (its "alt status bar" is a
full-width crengine line), so we register a ReaderView *view module*: the
documented way to paint on every page (readerview.lua registerViewModule,
painted right after the page and the footer).

Shown only in page mode, only for reflowable books, only if the top margin
is tall enough, and never together with crengine's own top status bar.
--]]
local Device = require("device")
local Font = require("ui/font")
local TextWidget = require("ui/widget/textwidget")
local Settings = require("librimela/settings")
local util = require("util")
local Screen = Device.screen

local Header = {}

local INTER = "./fonts/applebooks/inter/Inter-Regular.ttf"

Header.FONT_SIZE = 14
-- Top margin (KOReader unscaled units) that leaves room for the header at
-- FONT_SIZE with Inter: ~32 px of text + padding on a 300 dpi screen.
Header.MIN_TOP_MARGIN = 35
Header.ROOM_KEY = "librimela_header_room" -- in the book's settings: its margin was enough, or raised once

local function chapterTitle(ui)
    local page = ui.view and ui.view.state and ui.view.state.page
    local t = page and ui.toc and ui.toc.getTocTitleByPage and ui.toc:getTocTitleByPage(page)
    if t and t ~= "" then return t end
end

local function bookTitle(ui)
    local props = ui.doc_props
    local t = props and (props.display_title or props.title)
    if t and t ~= "" then return t end
end

--- "book_chapter" (default): "Titolo · Capitolo"; "book"; "chapter".
function Header.text(ui)
    local mode = Settings.read("header_mode")
    local book, chapter = bookTitle(ui), chapterTitle(ui)
    if mode == "chapter" then return chapter or book end
    if mode == "book" then return book or chapter end
    if book and chapter and chapter ~= book then
        return book .. "  \u{00B7}  " .. chapter
    end
    return book or chapter
end

function Header.install(plugin)
    local ui = plugin.ui
    local view = ui.view
    if not (view and view.registerViewModule) then return end
    local face_name = util.fileExists(INTER) and INTER or "cfont"
    local mod = { _text = nil, _tw = nil }

    function mod:paintTo(bb, x, y)
        if not Settings.feature("header") then return end
        if not (ui.document and ui.document.provider == "crengine") then return end
        if self.view and self.view.view_mode ~= "page" then return end
        local cfg = ui.document.configurable
        if cfg and cfg.status_line == 0 then return end -- crengine top bar is on
        local page = self.view and self.view.state and self.view.state.page
        if page and Settings.isOn("header_hide_chapter_start") and ui.toc and ui.toc.isChapterStart
                and ui.toc:isChapterStart(page) then
            return -- chapter opener: the big title is already on the page
        end
        -- the TOC lookup runs once per page/mode, not on every repaint. 4.10.21 (review
        -- LM-ui B2): also per layout (crengine's rendering hash changes with font or
        -- margins, when the same page number may fall in another chapter) and per title
        -- 4.10.22: the extended hash, as ReaderRolling:updatePos uses to tell a new rendering
        local okh, hash = pcall(function() return ui.document:getDocumentRenderingHash(true) end)
        local props = ui.doc_props
        local key = tostring(page) .. "|" .. tostring(Settings.read("header_mode")) .. "|" .. tostring(okh and hash)
            .. "|" .. tostring(props and (props.display_title or props.title))
        if key ~= self._key then
            self._key = key
            self._key_text = Header.text(ui)
        end
        local text = self._key_text
        if not text or text == "" then return end
        local margins = ui.typeset and ui.typeset.unscaled_margins
        local top = Screen:scaleBySize(margins and margins[2] or 0)
        -- same colour as the status bar: light grey on a dark page (Scuro by day)
        local color = require("librimela/footer").textColor(ui)
        if self._text ~= text or self._color ~= color or not self._tw then
            if self._tw then self._tw:free() end
            self._color = color
            self._tw = TextWidget:new{
                text = text,
                face = Font:getFace(face_name, Header.FONT_SIZE),
                fgcolor = color,
                max_width = math.floor(Screen:getWidth() * 0.84),
                padding = 0,
            }
            self._text = text
        end
        local sz = self._tw:getSize()
        if sz.h + Screen:scaleBySize(4) > top then return end -- margin too small: no overlap
        self._tw:paintTo(bb, x + math.floor((Screen:getWidth() - sz.w) / 2), y + math.floor((top - sz.h) / 2))
    end

    view:registerViewModule("abx_header", mod)
end

--- If the book's top margin is too small, the header would be hidden (we
-- never paint over text). Raise it once per book (saved with it) and say so: a margin the
-- user lowers afterwards stays. `again`: the header has just been switched on by hand.
function Header.ensureRoom(plugin, again)
    local ui = plugin.ui
    if not (Settings.feature("header") and ui.document and ui.document.provider == "crengine") then return end
    if ui.view and ui.view.view_mode ~= "page" then return end
    local cfg = ui.document.configurable
    if not cfg or cfg.status_line == 0 then return end
    local top = tonumber(cfg.t_page_margin) or 0
    local ds = ui.doc_settings
    if top >= Header.MIN_TOP_MARGIN then
        -- room already there: lowered afterwards, it is the user's choice as well
        if ds and not ds:readSetting(Header.ROOM_KEY) then ds:saveSetting(Header.ROOM_KEY, true) end
        return
    end
    if ds and ds:readSetting(Header.ROOM_KEY) and not again then return end
    local bottom = tonumber(cfg.b_page_margin) or Header.MIN_TOP_MARGIN
    require("librimela/typography").setMargins(ui, nil, Header.MIN_TOP_MARGIN, bottom)
    if ds then ds:saveSetting(Header.ROOM_KEY, true) end
    local UIManager = require("ui/uimanager")
    local Notification = require("ui/widget/notification")
    UIManager:show(Notification:new{ text = "Margine superiore portato a " .. Header.MIN_TOP_MARGIN .. " per mostrare titolo e capitolo." })
end

return Header
