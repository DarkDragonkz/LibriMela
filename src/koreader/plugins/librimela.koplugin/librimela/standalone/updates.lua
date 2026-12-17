--[[
LibriMela 4.2 - «Aggiornamenti» screen (D6.1), opened from Altro.

One row per component that can be updated from here, each with what is known:
installed version, latest version, state, last check, last error, and the action.
Nothing is updated here: every action calls the component's own updater (LibriMela's
GitHub updater, Tascabile's `onTascabileCheckUpdates`, KOReader's OTA manager with its
own confirmation). Tascabile reports its state through the optional public method
`librimelaUpdateStatus()` (UPDATE contract, docs/development/CONTENT_API.md); older
Tascabile versions get an honest row that opens Tascabile.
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

local Updates = InputContainer:extend{
    name = "librimela_updates",
    covers_fullscreen = true,
    plugin = nil,
}

Updates.MARGIN = 28

local UC = require("librimela/standalone/update_center")
Updates.when, Updates.subtitle, Updates.components = UC.when, UC.subtitle, UC.components

function Updates:init()
    local sw, sh = Screen:getWidth(), Screen:getHeight()
    self.dimen = Geom:new{ x = 0, y = 0, w = sw, h = sh }
    if Device:hasKeys() then
        self.key_events = { Close = { { Device.input.group.Back } } }
    end
    self:build()
end

function Updates:build()
    local BottomContainer = require("ui/widget/container/bottomcontainer")
    local FrameContainer = require("ui/widget/container/framecontainer")
    local OverlapGroup = require("ui/widget/overlapgroup")
    local TopContainer = require("ui/widget/container/topcontainer")
    local VerticalGroup = require("ui/widget/verticalgroup")
    local VerticalSpan = require("ui/widget/verticalspan")
    local Nav = require("librimela/standalone/nav")
    local sw, sh = self.dimen.w, self.dimen.h
    local m = W.px(Updates.MARGIN)
    local w = sw - 2 * m
    local content = VerticalGroup:new{ align = "left" }
    table.insert(content, VerticalSpan:new{ width = W.px(6) })
    table.insert(content, W.screenStatusBar(w, self.plugin, { below_free = false })) -- «‹ Aggiornamenti» under it
    -- L-1 (4.16.0): one lower head, «‹ Aggiornamenti» as «‹ Statistiche» (was a row
    -- «‹ Altro» over the head); back goes to Altro
    table.insert(content, W.screenHead("Aggiornamenti", w, { back = function() self:onClose() end, back_name = "updates:back" }))
    table.insert(content, VerticalSpan:new{ width = W.px(8) })
    -- 4.14.5: a caption between the title's rule and the list's, as in Altro (the
    -- two black rules were drawn one under the other)
    table.insert(content, W.groupCaption("Componenti", w))
    local rows = {}
    for _, c in ipairs(Updates.components(self.plugin, Nav.fm(), Device)) do
        local action = c.action
        rows[#rows + 1] = UI.row{ width = w, label = c.label, subtitle = UC.lines(c.status),
            value = action and c.action_label or nil, chevron = action ~= nil, name = "updates:" .. c.id,
            callback = action and function()
                local ok, err = pcall(action, function() if self._shown then self:refresh() end end)
                if not ok then logger.warn("LibriMela: update action", c.id, err) end
                if c.watch then self:watchStatus() end
            end or nil }
    end
    table.insert(content, UI.group{ width = w, rows = rows })
    table.insert(content, VerticalSpan:new{ width = W.px(14) })
    table.insert(content, require("ui/widget/textboxwidget"):new{ width = w, face = UI.face(14),
        fgcolor = Blitbuffer.colorFromString(W.C.text2),
        text = "Ogni componente usa il proprio aggiornamento: nulla si installa senza conferma. "
            .. "Libri, note, avanzamento e impostazioni non vengono toccati." })
    local bottom = W.navBar(sw, Nav.tabs(), "more", function(id) Nav.go(self.plugin, id, self, "updates") end)
    -- 4.10.16 (group 4, item 1): taller than the space (landscape, small screens):
    -- it scrolls above the tab bar instead of going under it
    local shown
    shown, self.cropping_widget = W.scrollIfTaller(content, w, sh - W.px(W.NAV_H), self)
    self[1] = FrameContainer:new{
        padding = 0, margin = 0, bordersize = 0, background = Blitbuffer.COLOR_WHITE,
        OverlapGroup:new{
            dimen = Geom:new{ w = sw, h = sh },
            FrameContainer:new{ padding = 0, padding_left = m, padding_right = m, margin = 0, bordersize = 0,
                TopContainer:new{ dimen = Geom:new{ w = w, h = sh }, shown } },
            BottomContainer:new{ dimen = Geom:new{ w = sw, h = sh }, bottom },
        },
    }
end

--- Re-reads the rows every second while a component checks on its own (Tascabile:
-- the result comes when its message is closed) and redraws when something changed.
Updates.WATCH_SECS = 120
function Updates:watchStatus()
    if self._watch then UIManager:unschedule(self._watch) end
    local Nav = require("librimela/standalone/nav")
    local function sig()
        local ok, s = pcall(function() return UC.signature(Updates.components(self.plugin, Nav.fm(), Device)) end)
        return ok and s or nil
    end
    local last, left = sig(), Updates.WATCH_SECS
    local function tick()
        self._watch = nil
        if not self._shown then return end
        left = left - 1
        local now = sig()
        if now and now ~= last then last = now; self:refresh() end
        if left > 0 then self._watch = tick; UIManager:scheduleIn(1, tick) end
    end
    self._watch = tick
    UIManager:scheduleIn(1, tick)
end

function Updates:refresh()
    local off = UI.releaseScroller(self.cropping_widget) -- 4.10.17: canvas freed, place kept
    self.cropping_widget = nil
    self:free()
    self:build()
    UI.restoreScroll(self.cropping_widget, off)
    UI.refresh(self, "ui")
end

function Updates:onShow()
    UI.refresh(self, "flashui")
    return true
end

function Updates:onShowingReader()
    require("librimela/standalone/router").markReturn("more")
    UIManager:close(self)
end

function Updates:onCloseWidget()
    self._shown = false
    if self._watch then UIManager:unschedule(self._watch); self._watch = nil end
    self:free()
end

--- Back (‹ Altro or the Back key): the Altro screen.
function Updates:onClose()
    local Glue = require("librimela/standalone/glue")
    UIManager:close(self)
    Glue.openScreen(self.plugin, "more")
    return true
end

function Updates:onResume()
    if self._shown then self:refresh() end
end

function Updates.open(plugin)
    local ok, scr = pcall(Updates.new, Updates, { plugin = plugin })
    if not ok then
        logger.warn("LibriMela: Aggiornamenti failed", scr)
        -- 4.10.20 (review of block A, problem 4): «Altro» is already closed; say so,
        -- as Cerca, Cronologia and Altro do
        UIManager:show(require("ui/widget/infomessage"):new{
            text = "La schermata «Aggiornamenti» di LibriMela non si è aperta: resta la libreria di KOReader." })
        return nil
    end
    scr._shown = true
    UIManager:show(scr)
    return scr
end

return Updates
