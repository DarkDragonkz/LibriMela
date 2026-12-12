--[[
LibriMela 4 - «Altro» screen (D5.2), standalone.

Until alpha.12 «Altro» was a sheet shown over the current screen, while the tab
bar still pointed at the previous tab. Now it is a screen of its own, like the
other tabs: large serif title, grouped rows with an icon and a chevron (as the
iOS settings), the two versions at the bottom. The actions are the same items
as the sheet (Nav.moreItems, which plugin windows still get as a sheet), here
grouped by their `group`.
--]]
local Blitbuffer = require("ffi/blitbuffer")
local Device = require("device")
local Geom = require("ui/geometry")
local InputContainer = require("ui/widget/container/inputcontainer")
local UIManager = require("ui/uimanager")
local logger = require("logger")
local UI = require("librimela/ui")
local W = require("librimela/standalone/widgets")
local Screen = Device.screen

local More = InputContainer:extend{
    name = "librimela_more",
    covers_fullscreen = true,
    plugin = nil,
}

More.MARGIN = 28
local NavL = require("librimela/standalone/nav")
More.grouped = NavL.moreGroups       -- pure helpers live in nav.lua (unit-tested there)
More.versionLine = NavL.versionLine

function More:init()
    local sw, sh = Screen:getWidth(), Screen:getHeight()
    self.dimen = Geom:new{ x = 0, y = 0, w = sw, h = sh }
    if Device:hasKeys() then
        self.key_events = { Close = { { Device.input.group.Back } } }
    end
    self:build()
end

function More:build()
    local BottomContainer = require("ui/widget/container/bottomcontainer")
    local CenterContainer = require("ui/widget/container/centercontainer")
    local FrameContainer = require("ui/widget/container/framecontainer")
    local OverlapGroup = require("ui/widget/overlapgroup")
    local TopContainer = require("ui/widget/container/topcontainer")
    local VerticalGroup = require("ui/widget/verticalgroup")
    local VerticalSpan = require("ui/widget/verticalspan")
    local Nav = require("librimela/standalone/nav")

    local sw, sh = self.dimen.w, self.dimen.h
    local m = W.px(More.MARGIN)
    local w = sw - 2 * m
    local KoVersion
    pcall(function() KoVersion = require("version"):getCurrentRevision() end)
    local line = More.versionLine(self.plugin and self.plugin.version, KoVersion)
    local items = More.grouped(Nav.moreItems(self.plugin, self))
    local function compose(gap, vgap, row_h)
        local content = VerticalGroup:new{ align = "left" }
        table.insert(content, VerticalSpan:new{ width = W.px(6) })
        table.insert(content, W.screenStatusBar(w, self.plugin))
        table.insert(content, W.largeTitle("Altro", w))
        for _, g in ipairs(items) do
            table.insert(content, VerticalSpan:new{ width = W.px(gap) })
            table.insert(content, W.groupCaption(g.label, w))
            local rows = {}
            for i, it in ipairs(g.items) do
                table.insert(rows, UI.row{ width = w, height = row_h, icon = it.icon, label = it.text, chevron = true,
                    name = "more:" .. g.label .. ":" .. i,
                    -- the items close this screen themselves when they show another
                    -- LibriMela screen or the file list; the others open on top of it
                    callback = it.callback })
            end
            table.insert(content, UI.group{ width = w, rows = rows })
        end
        if line ~= "" and vgap then
            table.insert(content, VerticalSpan:new{ width = W.px(vgap) })
            table.insert(content, CenterContainer:new{ dimen = Geom:new{ w = w, h = W.px(24) },
                W.text(line, 13, { color = W.C.text2, max_width = w }) })
        end
        return content
    end
    -- 4.1.1: with «Aggiornamenti» the list is longer; the versions must stay above
    -- the tab bar: tighter gaps first, then (smaller screens) without the version line
    -- 4.10.2: then shorter rows; and when nothing fits (small screen, landscape) the
    -- tightest layout scrolls inside the space above the tab bar, never under it
    local avail = sh - W.px(W.NAV_H) - W.px(6)
    local content
    for _, try in ipairs(More.LAYOUTS) do
        content = compose(try[1], try[2], try[3])
        if More.fits(content, avail) then break end
        content:free()
        content = nil
    end
    self.cropping_widget = nil
    if not content then
        local last = More.LAYOUTS[#More.LAYOUTS]
        content = More.scrolling(compose(last[1], last[2], last[3]), w, avail, self)
        self.cropping_widget = content
    end
    local bottom = W.navBar(sw, Nav.tabs(), "more",
        function(id) Nav.go(self.plugin, id, self, "more") end)
    self[1] = FrameContainer:new{
        padding = 0, margin = 0, bordersize = 0, background = Blitbuffer.COLOR_WHITE,
        OverlapGroup:new{
            dimen = Geom:new{ w = sw, h = sh },
            FrameContainer:new{ padding = 0, padding_left = m, padding_right = m, margin = 0, bordersize = 0,
                TopContainer:new{ dimen = Geom:new{ w = w, h = sh }, content } },
            BottomContainer:new{ dimen = Geom:new{ w = sw, h = sh }, bottom },
        },
    }
end

--- { gap between groups, gap above the version line, row height (nil = UI.row's
-- 52) }, roomiest first. The last one scrolls if it does not fit. 4.10.16 (group 4,
-- item 12): the version line is never dropped (with Tascabile's row it was).
More.LAYOUTS = { { 14, 18 }, { 8, 6 }, { 6, 4 }, { 6, 4, 48 }, { 4, 4, 44 } }

--- The content in KOReader's ScrollableContainer, `avail` high: what is below
-- scrolls instead of going under the tab bar. The screen keeps it as its
-- `cropping_widget` (UIManager limits the rows' tap feedback to it).
function More.scrolling(content, w, avail, parent)
    local ok, SC = pcall(require, "ui/widget/container/scrollablecontainer")
    if not ok or not SC then return content end
    local okw, bar = pcall(function() return SC:getScrollbarWidth() end)
    bar = okw and tonumber(bar) or 0
    -- 4.10.6: the measured width, not only the wanted one: a content a few pixels
    -- wider than `w` made KOReader add a horizontal scroll bar (black band at the
    -- bottom in landscape)
    local okc, size = pcall(function() return content:getSize() end)
    local cw = okc and type(size) == "table" and tonumber(size.w) or w
    return SC:new{ dimen = Geom:new{ w = math.max(w, cw) + bar, h = avail }, show_parent = parent, content }
end

function More.fits(widget, avail)
    local ok, size = pcall(function() return widget:getSize() end)
    return not ok or type(size) ~= "table" or (tonumber(size.h) or 0) <= avail
end

function More:refresh()
    local off = UI.releaseScroller(self.cropping_widget) -- 4.10.19 (review LM-ui A1)
    self.cropping_widget = nil
    self:free()
    self:build()
    UI.restoreScroll(self.cropping_widget, off)
    UIManager:setDirty(self, "ui", self.dimen)
end

function More:onShow()
    UIManager:setDirty(self, "flashui", self.dimen)
    return true
end

function More:onShowingReader()
    require("librimela/standalone/router").markReturn("home")
    UIManager:close(self)
end

function More:onCloseWidget()
    self._shown = false
    self:free()
end

--- Back key: the Home, as from the other tabs.
function More:onClose()
    local Glue = require("librimela/standalone/glue")
    require("librimela/standalone/router").go("home")
    UIManager:close(self)
    Glue.openScreen(self.plugin, "home")
    return true
end

function More:onResume()
    if self._shown then self:refresh() end
end

function More.open(plugin)
    local ok, scr = pcall(More.new, More, { plugin = plugin })
    if not ok then
        logger.warn("LibriMela: Altro failed", scr)
        -- 4.10.18 (review LM-ui B4): the screen before is already closed; say so, as the
        -- Home and the Libreria do
        UIManager:show(require("ui/widget/infomessage"):new{
            text = "La schermata «Altro» di LibriMela non si è aperta: resta la libreria di KOReader." })
        return nil
    end
    scr._shown = true
    UIManager:show(scr)
    return scr
end

return More
