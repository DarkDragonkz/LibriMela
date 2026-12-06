--[[
LibriMela 4 - quick panel (D2): Wi-Fi, front light, warmth, night mode, full
screen refresh, light settings and ⏻, opened by a tap on the status bar of the
LibriMela screens or from Altro.

Only public KOReader calls, the same the Dispatcher and the native menus use:
  * light / warmth: Device:getPowerDevice() — setIntensity / turnOffFrontlight /
    toggleFrontlight / updateResumeFrontlightState, frontlightWarmth / setWarmth
    (KOReader scale 0-100), like DeviceListener:onSetFlIntensity / onSetFlWarmth;
  * night mode and refresh: the FileManager's DeviceListener (events
    "ToggleNightMode", "FullRefresh");
  * Wi-Fi: NetworkMgr:toggleWifiOn / toggleWifiOff (interactive, like the menu).
Nothing is shown for what the device does not have (no light, no warmth, no Wi-Fi).
--]]
local Event = require("ui/event")
local UIManager = require("ui/uimanager")
local logger = require("logger")

local Quick = {}

Quick.STEPS = 10 -- light: 10 steps over the device range; warmth: steps of 10

--------------------------------------------------------------------------
-- Pure helpers (tested)
--------------------------------------------------------------------------
local function clamp(v, lo, hi) return math.max(lo, math.min(hi, v)) end

--- Native intensity -> 0..100.
function Quick.percent(v, lo, hi)
    v, lo, hi = tonumber(v) or 0, tonumber(lo) or 0, tonumber(hi) or 0
    if hi <= lo then return 0 end
    return math.floor(100 * (clamp(v, lo, hi) - lo) / (hi - lo) + 0.5)
end

--- Next native intensity one step up (dir 1) or down (dir -1).
function Quick.nextIntensity(cur, lo, hi, dir)
    local step = math.max(1, math.floor((hi - lo) / Quick.STEPS + 0.5))
    return clamp((tonumber(cur) or lo) + dir * step, lo, hi)
end

--- Next warmth (0..100) on the grid of 10.
function Quick.nextWarmth(cur, dir)
    cur = tonumber(cur) or 0
    local grid = dir > 0 and math.floor(cur / 10) * 10 + 10 or math.ceil(cur / 10) * 10 - 10
    return clamp(grid, 0, 100)
end

--------------------------------------------------------------------------
-- Device state (every call protected: the emulator and old devices differ)
--------------------------------------------------------------------------
local function env()
    local Device = require("device")
    local okN, NetworkMgr = pcall(require, "ui/network/manager")
    return Device, okN and NetworkMgr or nil
end

local function call(obj, name, ...)
    if type(obj) ~= "table" or type(obj[name]) ~= "function" then return nil end
    local ok, res = pcall(obj[name], obj, ...)
    if ok then return res end
    logger.warn("LibriMela quick panel:", name, res)
    return nil
end

--- { wifi = bool|nil, light = { on, pct }|nil, warmth = pct|nil, night = bool }
-- `nil` = the device does not have it.
function Quick.state(Device, NetworkMgr)
    if not Device then Device, NetworkMgr = env() end
    local st = { night = G_reader_settings and G_reader_settings:isTrue("night_mode") or false }
    if NetworkMgr and call(Device, "hasWifiToggle") then
        st.wifi = call(NetworkMgr, "isWifiOn") and true or false
    end
    local powerd = call(Device, "getPowerDevice")
    if powerd and call(Device, "hasFrontlight") then
        local on = call(powerd, "isFrontlightOn") and true or false
        local cur = on and call(powerd, "frontlightIntensity") or powerd.fl_min
        st.light = { on = on, pct = Quick.percent(cur, powerd.fl_min, powerd.fl_max) }
        if call(Device, "hasNaturalLight") then
            st.warmth = tonumber(call(powerd, "frontlightWarmth")) or 0
        end
    end
    return st
end

--- Labels of the buttons that change (ids: wifi, light, warmth, night).
function Quick.labels(st)
    return {
        wifi = st.wifi ~= nil and (st.wifi and "Wi-Fi: acceso" or "Wi-Fi: spento") or nil,
        light = st.light and (st.light.on and ("Luce " .. st.light.pct .. "%") or "Luce spenta") or nil,
        warmth = st.warmth and ("Calore " .. st.warmth .. "%") or nil,
        night = st.night and "Modalità notte: attiva" or "Modalità notte: spenta",
    }
end

--------------------------------------------------------------------------
-- Actions
--------------------------------------------------------------------------
function Quick.stepLight(dir, Device)
    Device = Device or env()
    local powerd = call(Device, "getPowerDevice")
    if not powerd then return end
    local cur = call(powerd, "isFrontlightOn") and call(powerd, "frontlightIntensity") or powerd.fl_min
    local new = Quick.nextIntensity(cur, powerd.fl_min, powerd.fl_max, dir)
    if new <= powerd.fl_min then
        call(powerd, "turnOffFrontlight")
    else
        call(powerd, "setIntensity", new)
    end
    call(powerd, "updateResumeFrontlightState")
end

function Quick.toggleLight(Device)
    Device = Device or env()
    local powerd = call(Device, "getPowerDevice")
    if not powerd then return end
    call(powerd, "toggleFrontlight")
    call(powerd, "updateResumeFrontlightState")
end

function Quick.stepWarmth(dir, Device)
    Device = Device or env()
    local powerd = call(Device, "getPowerDevice")
    if not powerd then return end
    call(powerd, "setWarmth", Quick.nextWarmth(call(powerd, "frontlightWarmth"), dir))
end

--- Wi-Fi on/off with KOReader's own NetworkMgr (it asks/connects as usual).
-- Shared by this sheet and the reader drawer (librimela/reader_tab).
function Quick.toggleWifi(done)
    local _, NetworkMgr = env()
    if not NetworkMgr then return end
    if NetworkMgr:isWifiOn() then
        NetworkMgr:toggleWifiOff(done, true)
    else
        NetworkMgr:toggleWifiOn(done, nil, true)
    end
end

--- Send an event to the FileManager's listeners (DeviceListener, NetworkListener).
local function fmEvent(name)
    local fm = require("librimela/standalone/nav").fm()
    if fm then
        fm:handleEvent(Event:new(name))
    else
        UIManager:broadcastEvent(Event:new(name))
    end
end

--------------------------------------------------------------------------
-- The sheet (a native ButtonDialog; labels updated in place)
--------------------------------------------------------------------------
function Quick.show(plugin)
    local ButtonDialog = require("ui/widget/buttondialog")
    local W = require("librimela/standalone/widgets")
    local dialog
    local function refreshScreen()
        local cur = require("librimela/standalone/glue").current()
        if cur and cur.refresh then cur:refresh() end
    end
    local function update()
        if not dialog then return end
        for id, label in pairs(Quick.labels(Quick.state())) do
            local b = dialog:getButtonById(id)
            if b then b:setText(label, b.width) end
        end
        UIManager:setDirty(dialog, "ui")
    end
    local function act(fn) return function() fn(); update() end end
    local function closeThen(fn) return function() UIManager:close(dialog); dialog = nil; fn() end end

    local st = Quick.state()
    local labels = Quick.labels(st)
    local buttons = {}
    if labels.wifi then
        table.insert(buttons, { { id = "wifi", text = labels.wifi, callback = closeThen(function()
            Quick.toggleWifi(function() UIManager:nextTick(refreshScreen) end)
        end) } })
    end
    if labels.light then
        table.insert(buttons, {
            { text = "−", callback = act(function() Quick.stepLight(-1) end) },
            { id = "light", text = labels.light, callback = act(Quick.toggleLight) },
            { text = "+", callback = act(function() Quick.stepLight(1) end) },
        })
    end
    if labels.warmth then
        table.insert(buttons, {
            { text = "−", callback = act(function() Quick.stepWarmth(-1) end) },
            { id = "warmth", text = labels.warmth, callback = function() end },
            { text = "+", callback = act(function() Quick.stepWarmth(1) end) },
        })
    end
    table.insert(buttons, {
        { id = "night", text = labels.night, callback = act(function() fmEvent("ToggleNightMode") end) },
    })
    local last = { { text = "Aggiorna lo schermo", callback = closeThen(function()
        UIManager:nextTick(function() fmEvent("FullRefresh") end) end) } }
    if labels.light then
        table.insert(last, { text = "Altre regolazioni", callback = closeThen(function()
            local Device = env()
            call(Device, "showLightDialog")
        end) })
    end
    table.insert(buttons, last)
    table.insert(buttons, { { text = "Spegni, riavvia, sospendi (⏻)", callback = closeThen(function()
        local UI = require("librimela/ui")
        if plugin and plugin.path then UI.path = plugin.path end
        UIManager:show(require("librimela/controls").PowerSheet:new{})
    end) } })

    local time, right = W.statusText()
    dialog = ButtonDialog:new{
        title = right ~= "" and (time .. "  ·  " .. right) or time,
        title_align = "center",
        buttons = buttons,
    }
    UIManager:show(dialog)
    return dialog
end

return Quick
