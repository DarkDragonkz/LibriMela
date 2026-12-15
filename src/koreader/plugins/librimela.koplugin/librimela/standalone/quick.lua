--[[
LibriMela 4 - quick panel (D2, redrawn in D4.2): Wi-Fi, front light, warmth,
night mode, full screen refresh, light settings and ⏻, opened by a tap on the
status bar of the LibriMela screens or from Altro. A LibriMela sheet with round
buttons and draggable sliders; light and warmth use every native level (the
Colorsoft's 0-24 warmth), with the same services as the reader drawer.

Only public KOReader calls, the same the Dispatcher and the native menus use:
  * light / warmth: Device:getPowerDevice() — setIntensity / turnOffFrontlight /
    toggleFrontlight / updateResumeFrontlightState, frontlightWarmth / setWarmth
    (KOReader scale 0-100) with toNativeWarmth / fromNativeWarmth (native levels,
    fl_warmth_max), like KOReader's FrontLightWidget;
  * night mode and refresh: the FileManager's DeviceListener (events
    "ToggleNightMode", "FullRefresh");
  * Wi-Fi: NetworkMgr:toggleWifiOn / toggleWifiOff (interactive, like the menu).
Nothing is shown for what the device does not have (no light, no warmth, no Wi-Fi).
--]]
local Tok = require("librimela/tokens")
local Event = require("ui/event")
local UIManager = require("ui/uimanager")
local logger = require("logger")

local Quick = {}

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

--------------------------------------------------------------------------
-- Actions
--------------------------------------------------------------------------
function Quick.toggleLight(Device)
    Device = Device or env()
    local powerd = call(Device, "getPowerDevice")
    if not powerd then return end
    call(powerd, "toggleFrontlight")
    call(powerd, "updateResumeFrontlightState")
end

--- Front light on the device's own scale, or nil: { min, max, value, on }.
-- `value` is `min` while the light is off (the slider sits at the left end).
function Quick.lightRange(Device)
    Device = Device or env()
    if not call(Device, "hasFrontlight") then return nil end
    local powerd = call(Device, "getPowerDevice")
    if not powerd then return nil end
    local lo, hi = tonumber(powerd.fl_min) or 0, tonumber(powerd.fl_max) or 0
    if hi <= lo then return nil end
    local on = call(powerd, "isFrontlightOn") and true or false
    local cur = on and tonumber(call(powerd, "frontlightIntensity")) or lo
    return { min = lo, max = hi, value = clamp(cur, lo, hi), on = on }
end

--- Set the light (native value); the bottom of the range turns it off, as KOReader does.
function Quick.setLight(v, Device)
    Device = Device or env()
    local powerd = call(Device, "getPowerDevice")
    if not powerd then return end
    local lo, hi = tonumber(powerd.fl_min) or 0, tonumber(powerd.fl_max) or 0
    v = clamp(tonumber(v) or lo, lo, hi)
    if v <= lo then
        call(powerd, "turnOffFrontlight")
    else
        call(powerd, "setIntensity", v)
    end
    call(powerd, "updateResumeFrontlightState")
end

--- Warmth on the device's NATIVE scale (Colorsoft: 0-24, every level), or nil:
-- { max, step, value }. KOReader keeps warmth as 0-100; toNativeWarmth /
-- fromNativeWarmth convert (as KOReader's own light dialog does).
function Quick.warmthRange(Device)
    Device = Device or env()
    if not (call(Device, "hasFrontlight") and call(Device, "hasNaturalLight")) then return nil end
    local powerd = call(Device, "getPowerDevice")
    if not powerd then return nil end
    local max = tonumber(powerd.fl_warmth_max) or 100
    local ko = tonumber(call(powerd, "frontlightWarmth")) or 0
    local native = type(powerd.toNativeWarmth) == "function" and tonumber(call(powerd, "toNativeWarmth", ko)) or ko
    return { max = max, step = max <= 50 and 1 or 5, value = clamp(native, 0, max) }
end

--- Set the warmth from a native value.
function Quick.setWarmth(native, Device)
    Device = Device or env()
    local powerd = call(Device, "getPowerDevice")
    if not powerd then return end
    local max = tonumber(powerd.fl_warmth_max) or 100
    native = clamp(tonumber(native) or 0, 0, max)
    local ko = type(powerd.fromNativeWarmth) == "function" and tonumber(call(powerd, "fromNativeWarmth", native)) or native
    call(powerd, "setWarmth", ko)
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
-- The panel (D4.2): a LibriMela sheet with round buttons and draggable sliders
--------------------------------------------------------------------------
--- Value shown next to a slider title: "40%" for the light ("spenta" when off),
-- "12 di 24" for the warmth (its native levels).
function Quick.valueLabels(light, warmth)
    local out = {}
    if light then
        out.light = light.on and (Quick.percent(light.value, light.min, light.max) .. "%") or "spenta"
    end
    if warmth then out.warmth = warmth.value .. " di " .. warmth.max end
    return out
end

--- @param opts { from_top = bool }: drawer pulled down from the top edge (4.1.1)
function Quick.show(plugin, opts)
    local Sheet = require("librimela/sheet")
    local UI = require("librimela/ui")
    local W = require("librimela/standalone/widgets")
    if plugin and plugin.path then UI.path = plugin.path end
    local function refreshScreen()
        local cur = require("librimela/standalone/glue").current()
        if cur and cur.refresh then cur:refresh() end
    end
    local sheet
    local function closeThen(fn)
        return function()
            if sheet then sheet:close() end
            UIManager:nextTick(fn)
        end
    end
    sheet = Sheet:new{
        title = "Controlli",
        name = "librimela_quick",
        from_top = type(opts) == "table" and opts.from_top or false,
        build = function(sh, w)
            local VerticalGroup = require("ui/widget/verticalgroup")
            local VerticalSpan = require("ui/widget/verticalspan")
            local Device = env()
            local st = Quick.state()
            local light, warmth = Quick.lightRange(Device), Quick.warmthRange(Device)
            local values = Quick.valueLabels(light, warmth)
            local time, right = W.statusText()
            local vg = VerticalGroup:new{ align = "left" }
            local function add(widget, gap)
                table.insert(vg, widget)
                if gap then table.insert(vg, VerticalSpan:new{ width = gap }) end
            end
            add(UI.text(right ~= "" and (time .. "  ·  " .. right) or time, 14, { color = UI.COLOR.text2 }), UI.px(14))
            local buttons = {}
            if st.wifi ~= nil then
                table.insert(buttons, UI.labelledButton{ icon = "wifi", label = st.wifi and "Wi-Fi sì" or "Wi-Fi no",
                    selected = st.wifi, name = "quick_wifi", callback = function()
                        Quick.toggleWifi(function() UIManager:nextTick(function()
                            if sheet then sheet:rebuild() end
                            refreshScreen()
                        end) end)
                    end })
            end
            if light then
                table.insert(buttons, UI.labelledButton{ icon = "sun", label = light.on and "Luce sì" or "Luce no",
                    selected = light.on, name = "quick_light", callback = function()
                        Quick.toggleLight(Device); sh:rebuild()
                    end })
            end
            table.insert(buttons, UI.labelledButton{ icon = "moon", label = "Notte", selected = st.night,
                name = "quick_night", callback = function()
                    fmEvent("ToggleNightMode")
                    UIManager:nextTick(function()
                        if sheet then sheet:rebuild() end
                        -- a plugin window under the sheet (Tascabile) redraws with the new mode
                        pcall(function() require("librimela/integration/ui")._hostChanged() end)
                    end)
                end })
            table.insert(buttons, UI.labelledButton{ icon = "restart", label = "Ridisegna", name = "quick_refresh", -- S-07
                callback = closeThen(function() fmEvent("FullRefresh") end) })
            table.insert(buttons, UI.labelledButton{ icon = "power", label = "Spegni", name = "quick_power",
                callback = closeThen(function()
                    UIManager:show(require("librimela/controls").PowerSheet:new{})
                end) })
            add(UI.buttonRow(buttons, w, 52), UI.px(12))
            local function titled(label, value)
                local OverlapGroup = require("ui/widget/overlapgroup")
                local LeftContainer = require("ui/widget/container/leftcontainer")
                local RightContainer = require("ui/widget/container/rightcontainer")
                local Geom = require("ui/geometry")
                local h = UI.px(30)
                return OverlapGroup:new{ dimen = Geom:new{ w = w, h = h },
                    -- 4.12.0: orange square and capitals, as the labels of the reader's menus
                    LeftContainer:new{ dimen = Geom:new{ w = w, h = h },
                        require("librimela/standalone/widgets").sectionLabel(label, w) },
                    RightContainer:new{ dimen = Geom:new{ w = w, h = h }, UI.text(value, 15, { bold = true }) } }
            end
            if light then
                add(titled("Luce", values.light))
                add(UI.slider{ width = w, name = "quick_brightness", min = light.min, max = light.max, step = 1,
                    value = light.value, left_icon = "sun-low", right_icon = "sun",
                    on_change = function(v) Quick.setLight(v, Device); sh:rebuild() end }, UI.px(10))
            end
            if warmth then
                add(titled("Calore", values.warmth))
                add(UI.slider{ width = w, name = "quick_warmth", min = 0, max = warmth.max, step = warmth.step,
                    value = warmth.value, left_icon = "cool", right_icon = "warm", fill = Tok.COLOR.text3,
                    on_change = function(v) Quick.setWarmth(v, Device); sh:rebuild() end }, UI.px(10))
            end
            if light then
                local CenterContainer = require("ui/widget/container/centercontainer")
                local Geom = require("ui/geometry")
                add(UI.Tap:new{ name = "quick_more_light", callback = closeThen(function()
                        call(Device, "showLightDialog")
                    end),
                    CenterContainer:new{ dimen = Geom:new{ w = w, h = UI.px(44) },
                        UI.text("Altre regolazioni della luce", 16, { bold = true }) } })
            end
            return vg
        end,
        on_close = function() sheet = nil end,
    }
    UIManager:show(sheet)
    return sheet
end

return Quick
