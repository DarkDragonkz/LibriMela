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
    local LeftContainer = require("ui/widget/container/leftcontainer")
    local OverlapGroup = require("ui/widget/overlapgroup")
    local TopContainer = require("ui/widget/container/topcontainer")
    local VerticalGroup = require("ui/widget/verticalgroup")
    local VerticalSpan = require("ui/widget/verticalspan")
    local Nav = require("librimela/standalone/nav")

    local sw, sh = self.dimen.w, self.dimen.h
    local m = W.px(More.MARGIN)
    local w = sw - 2 * m
    local content = VerticalGroup:new{ align = "left" }
    table.insert(content, VerticalSpan:new{ width = W.px(6) })
    table.insert(content, W.screenStatusBar(w, self.plugin))
    local th = W.px(72)
    table.insert(content, LeftContainer:new{ dimen = Geom:new{ w = w, h = th },
        W.text("Altro", nil, { face = W.serifFace(40, true), bold = true }) })

    for _, g in ipairs(More.grouped(Nav.moreItems(self.plugin, self))) do
        table.insert(content, VerticalSpan:new{ width = W.px(14) })
        table.insert(content, FrameContainer:new{ padding = 0, padding_left = W.px(16), padding_bottom = W.px(6),
            margin = 0, bordersize = 0, W.text(g.label, 14, { color = W.C.text2 }) })
        local rows = {}
        for i, it in ipairs(g.items) do
            table.insert(rows, UI.row{ width = w, icon = it.icon, label = it.text, chevron = true,
                name = "more:" .. g.label .. ":" .. i,
                -- the items close this screen themselves when they show another
                -- LibriMela screen or the file list; the others open on top of it
                callback = it.callback })
        end
        table.insert(content, UI.group{ width = w, rows = rows })
    end

    local KoVersion
    pcall(function() KoVersion = require("version"):getCurrentRevision() end)
    local line = More.versionLine(self.plugin and self.plugin.version, KoVersion)
    if line ~= "" then
        table.insert(content, VerticalSpan:new{ width = W.px(18) })
        table.insert(content, CenterContainer:new{ dimen = Geom:new{ w = w, h = W.px(24) },
            W.text(line, 13, { color = W.C.text2, max_width = w }) })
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

function More:refresh()
    self:free()
    self:build()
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
        return nil
    end
    scr._shown = true
    UIManager:show(scr)
    return scr
end

return More
