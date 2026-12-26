--[[
Integration test for librimela.koplugin, run on LuaJIT 2.1
(the VM KOReader uses) with STUBBED KOReader modules.

What it proves: every code path below runs without Lua errors, calls the
KOReader APIs with the expected names/arguments, and produces the expected
colours/CSS/menu/footer text. What it does NOT prove: rendering on the real
device (crengine, e-ink refresh, Kaleido colours) -> see docs checklist.

Usage: lua test_librimela.lua <plugin_dir>
--]]
local PLUGIN = assert(arg and arg[1] or PLUGIN_DIR, "plugin dir required")
package.path = PLUGIN .. "/?.lua;" .. package.path

local calls = {}       -- recorded KOReader interactions
local function rec(...) table.insert(calls, table.concat({ ... }, " ")) end
local function called(pat)
    for _, c in ipairs(calls) do if c:find(pat, 1, true) then return true end end
    return false
end
local passed, failed = 0, 0
local function check(name, cond, extra)
    if cond then passed = passed + 1; print("  ok   " .. name)
    else failed = failed + 1; print("  FAIL " .. name .. (extra and ("  -> " .. tostring(extra)) or "")) end
end

--------------------------------------------------------------------------
-- Generic stubs
--------------------------------------------------------------------------
local function class(base)
    local c = base or {}
    c.__index = c
    function c:extend(o) o = o or {}; o.__index = o; return setmetatable(o, self) end
    function c:new(o)
        o = o or {}
        setmetatable(o, self)
        if o.init then o:init() end
        return o
    end
    function c:free() end
    function c:getSize() return { w = 100, h = 40 } end
    return setmetatable(c, { __index = function() return nil end })
end
local function widget() return class({}) end

local mem_settings = {}
local LuaSettings = {}
LuaSettings.__index = LuaSettings
function LuaSettings:open(path)
    local o = mem_settings[path] or setmetatable({ data = {}, file = path, flushed = 0 }, LuaSettings)
    mem_settings[path] = o
    return o
end
function LuaSettings:readSetting(k, default)
    if default ~= nil and self.data[k] == nil then self.data[k] = default end
    return self.data[k]
end
function LuaSettings:saveSetting(k, v) self.data[k] = v; return self end
function LuaSettings:delSetting(k) self.data[k] = nil; return self end
function LuaSettings:has(k) return self.data[k] ~= nil end
function LuaSettings:isTrue(k) return self.data[k] == true end
function LuaSettings:flush() self.flushed = self.flushed + 1 end
function LuaSettings:makeFalse(k) self.data[k] = false; return self end
function LuaSettings:nilOrTrue(k) return self.data[k] == nil or self.data[k] == true end
function LuaSettings:makeTrue(k) self.data[k] = true; return self end
function LuaSettings:reset(t) self.data = t; return self end

G_reader_settings = LuaSettings:open("settings.reader.lua")

local function deepcopy(o, seen)
    if type(o) ~= "table" then return o end
    seen = seen or {}
    if seen[o] then return seen[o] end
    local c = {}; seen[o] = c
    for k, v in pairs(o) do c[deepcopy(k, seen)] = deepcopy(v, seen) end
    return c
end

local Screen = { night_mode = false }
function Screen:scaleBySize(x) return math.floor(x * 1.875 + 0.5) end
function Screen:getWidth() return 1272 end
function Screen:getHeight() return 1696 end

local Device = {
    screen = Screen,
    input = { group = { Back = { "Back" } } },
}
function Device:hasFrontlight() return true end
function Device:hasNaturalLight() return true end
function Device:hasKeys() return true end
-- Kindle Colorsoft (device/kindle/device.lua, master): both "yes"
function Device:hasKaleidoWfm() return true end
function Device:canHWDither() return true end
function Device:isTouchDevice() return true end
function Device:canSuspend() return true end
function Device:canRestart() return true end
function Device:canPowerOff() return true end
function Screen:isColorEnabled() return true end
function Screen:isColorScreen() return true end
local fake_powerd = { warmth = 20 }
function fake_powerd:frontlightWarmth() return self.warmth end
function fake_powerd:setWarmth(v) self.warmth = v; rec("setWarmth", tostring(v)) end
fake_powerd.fl_min, fake_powerd.fl_max, fake_powerd.intensity = 0, 24, 12
function fake_powerd:frontlightIntensity() return self.intensity end
function fake_powerd:setIntensity(v) self.intensity = v; rec("setIntensity", tostring(v)) end
-- like the Kindle Colorsoft: warmth 0-24 natively, KOReader scale 0-100 (generic/powerd.lua)
fake_powerd.fl_warmth_max = 24
local function round(x) return math.floor(x + 0.5) end
function fake_powerd:toNativeWarmth(k) return round(k / (100 / self.fl_warmth_max)) end
function fake_powerd:fromNativeWarmth(n) return round(n * (100 / self.fl_warmth_max)) end
function fake_powerd:updateResumeFrontlightState() rec("updateResumeFrontlightState") end
function Device:getPowerDevice() return fake_powerd end

local shown = {}
local UIManager = {}
function UIManager:show(w) table.insert(shown, w); rec("show", w.text or w.title or "widget") end
function UIManager:close(w) rec("close") end
function UIManager:setDirty(w, mode)
    rec("setDirty", type(mode) == "string" and mode or "func")
    rec("setDirty-on", w == "all" and "all" or (type(w) == "table" and w.document and "reader") or "widget")
end
local ticks = {}
function UIManager:nextTick(f) table.insert(ticks, f) end
function UIManager:broadcastEvent(ev) rec("broadcast", ev.name, tostring(ev.args[1])) end
function UIManager:sendEvent(ev) rec("sendEvent", ev.name) end
function UIManager:askForRestart() rec("askForRestart") end
function UIManager:askForPowerOff() rec("askForPowerOff") end
function UIManager:suspend() rec("suspend") end
function UIManager:quit() rec("quit") end
function UIManager:setRefreshRate(d, n)
    rec("setRefreshRate", tostring(d), tostring(n))
    G_reader_settings:saveSetting("full_refresh_count", d)
    G_reader_settings:saveSetting("night_full_refresh_count", n)
end
local function runTicks() local t = ticks; ticks = {}; for _, f in ipairs(t) do f() end end

local Event = {}
function Event:new(name, ...) return { name = name, args = { ... } } end

local dispatcher_actions = {}
local Dispatcher = { registerAction = function(_, id, def) dispatcher_actions[id] = def end }

local logger = { info = function() end, warn = function(...) rec("warn", ...) end, dbg = function() end, err = function() end }

local util = {
    tableDeepCopy = deepcopy,
    fileExists = function(p) return p:find("Inter%-Regular") ~= nil or p:find("Inter%-Bold") ~= nil or p:find("ribbon%.svg") ~= nil end,
    makePath = function() return true end,
    getFileNameSuffix = function(f) return f:match("%.([^%.]+)$") end,
}

local lfs = { attributes = function(p, what)
    if what == "size" then return 10 end
    if what == "mode" then
        if p:find("librimela_backup") then return "directory" end
        if p:find("settings.reader.lua") or p:find("gestures.lua") then return "file" end
    end
    return nil
end }

local copied = {}
local ffiutil = { copyFile = function(a, b) table.insert(copied, b) end, template = function(s) return s end }

-- Blitbuffer
local Blitbuffer = {
    COLOR_BLACK = "black", COLOR_WHITE = "white", COLOR_DARK_GRAY = "dgray", COLOR_LIGHT_GRAY = "lgray",
    gray = function(v) return "gray" .. v end,
    colorFromString = function(hex) assert(hex:match("^#%x%x%x%x%x%x$"), "bad hex " .. tostring(hex)); return "rgb" .. hex end,
    HIGHLIGHT_COLORS = { red = "#FF3300", yellow = "#FFFF33", green = "#00AA66", blue = "#0066FF", purple = "#EE00FF" },
}
-- master-like ReaderHighlight (class field custom_colors); set to nil to emulate v2026.07.1
local ReaderHighlightClass = { custom_colors = {} }

local FontList = { fontinfo = {
    ["./fonts/applebooks/literata/Literata-Regular.ttf"] = { { name = "Literata" } },
    ["./fonts/applebooks/charis/CharisSIL-Regular.ttf"] = { { name = "Charis SIL" } },
} }

local stubs = {
    ["datastorage"] = { getSettingsDir = function() return "./settings" end, getDataDir = function() return "." end },
    ["luasettings"] = LuaSettings,
    ["util"] = util,
    ["logger"] = logger,
    ["device"] = Device,
    ["ui/event"] = Event,
    ["ui/uimanager"] = UIManager,
    ["dispatcher"] = Dispatcher,
    ["ffi/util"] = ffiutil,
    ["ffi/blitbuffer"] = Blitbuffer,
    ["libs/libkoreader-lfs"] = lfs,
    ["fontlist"] = FontList,
    ["ui/font"] = { getFace = function(_, name, size) return { name = name, size = size } end },
    ["ui/size"] = { border = { thin = 1, thick = 3, window = 3, button = 3 }, padding = { small = 4, default = 9, large = 19 },
                    radius = { window = 13 }, line = { thin = 1 } },
    ["ui/geometry"] = { new = function(_, o) o = o or {}; o.notIntersectWith = function() return true end; return o end },
    ["ui/gesturerange"] = { new = function(_, o) return o end },
    ["ui/widget/container/widgetcontainer"] = widget(),
    ["ui/widget/container/inputcontainer"] = widget(),
    ["ui/widget/container/framecontainer"] = widget(),
    ["ui/widget/container/scrollablecontainer"] = widget(),
    ["ui/widget/container/centercontainer"] = widget(),
    ["ui/widget/container/bottomcontainer"] = widget(),
    ["ui/widget/horizontalgroup"] = widget(),
    ["ui/widget/verticalgroup"] = widget(),
    ["ui/widget/horizontalspan"] = widget(),
    ["ui/widget/verticalspan"] = widget(),
    ["ui/widget/textwidget"] = widget(),
    ["ui/widget/textboxwidget"] = widget(),
    ["ui/widget/overlapgroup"] = widget(),
    ["ui/widget/widget"] = widget(),
    ["ui/widget/container/leftcontainer"] = widget(),
    ["ui/widget/container/rightcontainer"] = widget(),
    ["ui/widget/linewidget"] = widget(),
    ["ui/widget/buttontable"] = widget(),
    ["ui/widget/buttondialog"] = widget(),
    ["ui/widget/infomessage"] = widget(),
    ["ui/widget/confirmbox"] = widget(),
    ["ui/widget/notification"] = widget(),
    ["ui/widget/iconwidget"] = widget(),
    ["apps/reader/modules/readerhighlight"] = ReaderHighlightClass,
    ["apps/reader/modules/readerstyletweak"] = { getCssText = function(this) return this.css_text end },
    ["ui/elements/reader_menu_order"] = { typeset = { "document_settings" } },
    ["ui/elements/filemanager_menu_order"] = { setting = { "filemanager_settings" } },
    ["ui/network/manager"] = { connected = true,
        isConnected = function(self) return self.connected end,
        runWhenOnline = function(self, cb) rec("runWhenOnline"); cb() end },
    ["readhistory"] = { hist = { { file = "/mnt/us/books/Ultimo libro.epub" } } },
    ["apps/reader/readerui"] = { showReader = function(_, f) rec("showReader", f) end },
}
util.fileExists_orig = util.fileExists
util.fileExists = function(p)
    if p == "/mnt/us/books/Ultimo libro.epub" then return true end
    return util.fileExists_orig(p)
end
for name, mod in pairs(stubs) do package.preload[name] = function() return mod end end

--------------------------------------------------------------------------
-- Fake ReaderUI / FileManager
--------------------------------------------------------------------------
local function makeHighlight()
    local hl = { _highlight_buttons = {} }
    for _, k in ipairs({ "01_select", "02_highlight", "03_copy", "04_add_note", "05_wikipedia",
                         "06_dictionary", "07_translate", "12_search", "08_share_text", "09_view_html",
                         "10_user_dict", "11_follow_link", "12_generate_qr_code" }) do
        hl._highlight_buttons[k] = function() return { text = k } end
    end
    return hl
end

local function makeReader(file, provider)
    local ui
    local doc = {
        file = file, provider = provider,
        configurable = { line_spacing = 115, h_page_margins = { 30, 30 }, font_base_weight = 0,
            word_spacing = { 100, 90 }, visible_pages = 2 },
        setBackgroundColor = function(_, v) rec("setBackgroundColor", string.format("%06X", v)) end,
        resetCallCache = function() rec("resetCallCache") end,
        getPageCount = function() return 312 end,
        getTotalPagesLeft = function(_, p) return 312 - p end,
    }
    if provider ~= "crengine" then
        -- KoptOptions defaults (koptoptions.lua): nightmode_document 0, contrast 1.0, hw_dithering 0
        doc.configurable = { nightmode_document = 0, contrast = 1.0, hw_dithering = 0, page_scroll = 0 }
        doc.hw_dithering = false
    end
    local footer_funcs = {}
    local presets_loaded = {}
    ui = {
        document = doc,
        paging = provider ~= "crengine" and {} or nil,
        link = { location_stack = {} },
        doc_settings = LuaSettings:open(file .. ".sdr"),
        menu = { registerToMainMenu = function(_, p) rec("registerToMainMenu") end },
        styletweak = provider == "crengine" and {
            css_text = "/* user tweaks */",
            global_tweaks = {}, doc_tweaks = {},
            isTweakEnabled = function(self, id) return self.global_tweaks[id] == true end,
            updateCssText = function(self, apply) rec("updateCssText", tostring(apply)) end,
        } or nil,
        font = { font_face = "Literata", configurable = doc.configurable },
        highlight = makeHighlight(),
        exporter = {
            targets = { markdown = { enabled = false,
                isEnabled = function(self) return self.enabled end,
                toggleEnabled = function(self) self.enabled = not self.enabled end } },
            default_clipping_dir = "/mnt/us/koreader/clipboard",
            onExportCurrentNotes = function() rec("exportCurrentNotes") end,
        },
        annotation = { hasAnnotations = function() return true end },
        toc = { getChapterPagesLeft = function(_, p) return 7 end,
                isChapterStart = function(_, p) return p == 1 end,
                getTocTitleByPage = function(_, p) return "Keeping It in Gear" end },
        statistics = { settings = { is_enabled = true }, avg_time = 60 },
        doc_props = { display_title = "The Steps" },
        typeset = { unscaled_margins = { 40, 45, 40, 20 } },
        view = {
            view_mode = "page",
            zoom_mode = "page", inverse_reading_order = false, page_scroll = false,
            state = { page = 45, drawn = false },
            dialog = {},
            -- as KOReader v2026.07.2 for paged documents (readerview.lua:267-290): state.drawn
            -- becomes true only in the CRe branch, so it stays false here (LM-core A3)
            paintTo = function(self) rec("core paintTo") end,
            view_modules = {},
            registerViewModule = function(self, name, w) w.view = self; self.view_modules[name] = w end,
            dogear = (function()
                local d = { dogear_size = 40 }
                d.icon = { name = "dogear.alpha", free = function() end }
                d.vgroup = { "top_pad", d.icon, resetLayout = function() end }
                d.setupDogear = function(self) end
                return d
            end)(),
            footer = {
                ui = nil, pageno = 45, pages = 312,
                addAdditionalFooterContent = function(_, f) table.insert(footer_funcs, f) end,
                removeAdditionalFooterContent = function(_, f)
                    for i, v in ipairs(footer_funcs) do if v == f then table.remove(footer_funcs, i) end end
                end,
                buildPreset = function() return { footer = { page_progress = true, time = true }, reader_footer_mode = 1 } end,
                loadPreset = function(_, p) table.insert(presets_loaded, p) end,
                refreshFooter = function() rec("refreshFooter") end,
                footer_text = {},
                footer_content = { background = "white" },
                updateFooterContainer = function(self) self.footer_content = { background = "white" } end,
            },
        },
        gestures = { data = { gesture_reader = {} }, settings = { flush = function() rec("gestures.flush") end } },
        handleEvent = function(self, ev)
            rec("event", ev.name, tostring(ev.args[1]))
            if ev.name == "SetNightMode" then
                local want = ev.args[1]
                if want ~= G_reader_settings:isTrue("night_mode") then
                    Screen.night_mode = want
                    G_reader_settings:saveSetting("night_mode", want)
                end
            -- core modules, as in koreader master
            elseif ev.name == "ConfigChange" then          -- ReaderKoptListener
                if self.koptlistener then return self.koptlistener:onConfigChange(ev.args[1], ev.args[2]) end
                self.document.configurable[ev.args[1]] = ev.args[2]
            elseif ev.name == "SetLineSpace" then          -- ReaderFont:onSetLineSpace
                self.document.configurable.line_spacing = ev.args[1]
            elseif ev.name == "SetWordSpacing" then        -- ReaderFont:onSetWordSpacing
                self.document.configurable.word_spacing = ev.args[1]
            elseif ev.name == "SetFontBaseWeight" then     -- ReaderFont:onSetFontBaseWeight
                self.document.configurable.font_base_weight = ev.args[1]
            elseif ev.name == "SetFont" then               -- ReaderFont:onSetFont
                self.font.font_face = ev.args[1]
            elseif ev.name == "ToggleEmbeddedFonts" then   -- ReaderTypeset:onToggleEmbeddedFonts
                self.document.configurable.embedded_fonts = ev.args[1] and 1 or 0
            elseif ev.name == "SetVisiblePages" then       -- ReaderRolling:onSetVisiblePages
                self.document.configurable.visible_pages = ev.args[1]
            elseif ev.name == "ToggleReadingOrder" then    -- ReaderView
                self.view.inverse_reading_order = ev.args[1]
            elseif ev.name == "SetZoomMode" then           -- ReaderZooming
                self.view.zoom_mode = ev.args[1]
            elseif ev.name == "SetScrollMode" then         -- ReaderView
                self.view.page_scroll = ev.args[1]
            elseif ev.name == "HWDitheringUpdate" then     -- ReaderView
                self.document.hw_dithering = ev.args[1]
            end
            -- deliver to the plugin, as ReaderUI does for its children
            local h = self._plugin and self._plugin["on" .. ev.name]
            if h then h(self._plugin, table.unpack and table.unpack(ev.args) or unpack(ev.args)) end
        end,
    }
    if provider ~= "crengine" then
        -- ReaderKoptListener (readerkoptlistener.lua:91-99): it consumes ConfigChange
        ui.koptlistener = { onConfigChange = function(_, name, value)
            doc.configurable[name] = value
            return true
        end }
    end
    ui.view.footer.ui = ui
    ui._footer_funcs = footer_funcs
    ui._presets_loaded = presets_loaded
    return ui
end

local function newPlugin(ui)
    package.loaded["main"] = nil
    local AB = dofile(PLUGIN .. "/main.lua")
    AB.path = PLUGIN
    local p = AB:new{ ui = ui, path = PLUGIN }
    ui._plugin = p
    return p
end

--------------------------------------------------------------------------
print("== Lazy loading (library start)")
do
    local fm0 = { menu = { registerToMainMenu = function() end } }
    local p0 = newPlugin(fm0)
    local loaded = {}
    for _, m in ipairs({ "panel", "comics", "library", "typography", "footer", "header", "ribbon", "highlights", "sleepscreen", "extras", "updater" }) do
        if package.loaded["librimela/" .. m] then table.insert(loaded, m) end
    end
    check("library start loads only settings, themes and backup", #loaded == 0, table.concat(loaded, ","))
    check("abx_open is a general action (library and reader)", dispatcher_actions.abx_open and dispatcher_actions.abx_open.general == true)
    ticks = {} -- welcome: tested later
    -- LM-007a: the first-start text speaks of the 4.x Home, not of the 3.x controls
    local wt = p0.welcomeText("9.9.9")
    check("LM-007a: welcome names the version and where to turn the Home on", wt:find("LibriMela 9.9.9 installato", 1, true) == 1
        and wt:find("Home e interfaccia", 1, true) and wt:find("Home LibriMela", 1, true)
        and wt:find("librimela_backup", 1, true) and not wt:find("come su iPhone", 1, true))
    -- review LM-core B4 (4.10.18): no "copy saved" when there is no copy
    local wt2 = p0.welcomeText("9.9.9", false)
    check("B4: no copy -> the welcome does not say it was saved, says where to make one",
        not wt2:find("è stata salvata", 1, true) and wt2:find("Backup e ripristino", 1, true) ~= nil, wt2)
    check("guard: B4: a copy -> the welcome says where it is", p0.welcomeText("9.9.9", true):find("è stata salvata", 1, true) ~= nil)
end

print("== Settings")
local Settings = require("librimela/settings")
check("default theme is Rilassante (2.x Seppia, warm light)", require("librimela/themes").currentId() == "rilassante")
check("feature themes on by default", Settings.feature("themes"))

print("== Themes (the six of iOS 26, day and night)")
-- review LM-core B7 (4.10.18): no function that would wipe the snapshots «Ripristina tutto» needs
check("B7: Settings.resetAll is gone", rawget(Settings, "resetAll") == nil)
local Themes = require("librimela/themes")
check("six themes in panel order", #Themes.PANEL_ORDER == 6 and Themes.PANEL_ORDER[1] == "originale" and Themes.PANEL_ORDER[6] == "focalizzato")
Screen.night_mode = false
local t = Themes.current()
check("current theme = Rilassante", t.id == "rilassante" and t.warm == true)
local bg, fg = Themes.documentColors(t)
check("Rilassante keeps a white page (warmth from the light)", bg == "#FFFFFF" and fg == "#1C1C1C", bg .. " " .. fg)
Screen.night_mode = true
local tn = Themes.current()
local nbg, nfg = Themes.documentColors(tn)
check("night look pre-inverted (#1C1C1C -> #E3E3E3)", tn.night and nbg == "#E3E3E3" and nfg == "#191919", nbg .. " " .. nfg)
Screen.night_mode = false
check("css carries bg and fg", Themes.css():find("#FFFFFF", 1, true) and Themes.css():find("#1C1C1C", 1, true))
check("links in the text colour, no underline (no coloured pixels)", Themes.css():find("a, a * { color: #1C1C1C !important; text-decoration: none !important; }", 1, true) ~= nil)
check("every page, day and night, is neutral grey (refresh-safe on Colorsoft)", (function()
    for _, th in ipairs(Themes.LIST) do
        for _, look in ipairs({ th.day, th.night }) do
            if not (Themes.isNeutral(look.bg) and Themes.isNeutral(look.fg)) then return false end
            assert(look.bg:match("^#%x%x%x%x%x%x$") and look.fg:match("^#%x%x%x%x%x%x$"), th.id)
        end
    end
    return true end)())
check("2.x ids map to the new themes", Themes.byId("sepia").id == "rilassante" and Themes.byId("quiet").id == "stampato"
    and Themes.byId("bold").id == "nitido" and Themes.byId("focus").id == "focalizzato" and Themes.byId("original").id == "originale")
Settings.save("day_theme", "quiet")
check("2.x setting day_theme=quiet read as Stampato", Themes.currentId() == "stampato")
Settings.save("day_theme", nil)
check("invertHex", Themes.invertHex("#000000") == "#FFFFFF")
check("Nitido is bold, Stampato and Rilassante bring their font", Themes.byId("nitido").bold and Themes.byId("stampato").font == "Source Serif 4" and Themes.byId("rilassante").font == "Literata")
do
    Themes.setCustom("stampato", { chars = 5, custom = true, justify = false, line = 150 })
    Settings.save("theme", "stampato")
    local css = Themes.css()
    check("Personalizza: letter spacing and left alignment in the CSS", css:find("letter-spacing: 0.050em", 1, true) and css:find("text-align: left", 1, true), css)
    check("customised theme is marked", Themes.isCustomized("stampato") and not Themes.isCustomized("nitido"))
    Themes.setCustom("stampato", nil)
    Settings.save("theme", nil)
    check("customisation removed", not Themes.isCustomized("stampato") and not Themes.css():find("letter-spacing", 1, true))
    -- 4.10.15 (LM-core A1): Nitido with «Testo grassetto» switched off in Personalizza
    Themes.setCustom("nitido", { bold = false })
    check("Nitido, bold switched off in Personalizza -> not bold", Themes.resolve(Themes.byId("nitido"), false).bold == false)
    Themes.setCustom("nitido", nil)
    check("Nitido without customisation -> bold", Themes.resolve(Themes.byId("nitido"), false).bold == true)
    Themes.setCustom("originale", { bold = true })
    check("another theme, bold switched on -> bold", Themes.resolve(Themes.byId("originale"), false).bold == true)
    Themes.setCustom("originale", nil)
end

print("== Reader (EPUB) init")
calls = {}
local ui = makeReader("/mnt/us/books/Il nome della rosa.epub", "crengine")
local plugin = newPlugin(ui)
check("menu registered", called("registerToMainMenu"))
check("dispatcher actions registered", dispatcher_actions.abx_panel and dispatcher_actions.abx_set_theme and dispatcher_actions.abx_cycle_theme)
check("set_theme args match themes", #dispatcher_actions.abx_set_theme.args == #Themes.LIST)
check("background pushed before first render", called("setBackgroundColor FFFFFF"))
check("first-run backup copied settings", #copied >= 1, #copied)
check("menu order: entry inserted in typeset tab", require("ui/elements/reader_menu_order").typeset[1] == "librimela")
check("footer content installed", #ui._footer_funcs == 1)

local css = ui.styletweak:getCssText()
check("css hook keeps user tweaks", css:find("/* user tweaks */", 1, true) ~= nil)
check("css hook adds editorial paragraphs", css:find("text-indent: 1.2em", 1, true) ~= nil)
check("css hook adds theme colours last", css:find("color: #1C1C1C", 1, true) and css:find("color: #1C1C1C", 1, true) > css:find("text-indent", 1, true))
ui.styletweak.global_tweaks["AB-01_Paragrafi_editoriali.css"] = true
check("native-enabled tweak not injected twice", ui.styletweak:getCssText():find("text-indent: 1.2em", 1, true) == nil)
ui.styletweak.global_tweaks["AB-01_Paragrafi_editoriali.css"] = nil

print("== Running header")
local hdr = ui.view.view_modules.abx_header
check("header registered as view module", hdr ~= nil)
check("header text = book · chapter", require("librimela/header").text(ui) == "The Steps  \u{00B7}  Keeping It in Gear", require("librimela/header").text(ui))
Settings.save("header_mode", "chapter")
check("header mode chapter", require("librimela/header").text(ui) == "Keeping It in Gear")
Settings.save("header_mode", nil)
local painted = false
local fakebb = {}
local TW = require("ui/widget/textwidget")
TW.getSize = function() return { w = 300, h = 24 } end
TW.paintTo = function() painted = true end
hdr:paintTo(fakebb, 0, 0)
check("header painted in top margin (84 px > 24 px)", painted)
painted = false; ui.view.view_mode = "scroll"; hdr:paintTo(fakebb, 0, 0); ui.view.view_mode = "page"
check("header not painted in scroll mode", not painted)
do -- review LM-ui B2 (4.10.21): same page number after a new layout or a new title -> new text
    local saved_toc, saved_hash = ui.toc.getTocTitleByPage, ui.document.getDocumentRenderingHash
    local chapter, hash = "Capitolo uno", 1
    ui.toc.getTocTitleByPage = function() return chapter end
    -- 4.10.22: as ReaderRolling:updatePos, the extended hash (true) tells a new rendering;
    -- the plain one (cache validity) may stay the same, e.g. during partial rerendering
    ui.document.getDocumentRenderingHash = function(_, extended) return extended == true and hash or 0 end
    Settings.save("header_mode", "chapter")
    hdr:paintTo(fakebb, 0, 0)
    local t1 = hdr._key_text
    chapter, hash = "Capitolo due", 2 -- bigger font: the same page number falls in the next chapter
    hdr:paintTo(fakebb, 0, 0)
    check("B2: new layout, same page number -> the header follows", t1 == "Capitolo uno" and hdr._key_text == "Capitolo due",
        tostring(hdr._key_text))
    Settings.save("header_mode", "book")
    local props = ui.doc_props
    local old_title = props.display_title
    hdr:paintTo(fakebb, 0, 0)
    props.display_title = "Titolo nuovo" -- changed in the book information
    hdr:paintTo(fakebb, 0, 0)
    check("B2: new book title -> the header follows", hdr._key_text == "Titolo nuovo", tostring(hdr._key_text))
    props.display_title = old_title
    Settings.save("header_mode", nil)
    ui.toc.getTocTitleByPage, ui.document.getDocumentRenderingHash = saved_toc, saved_hash
end

print("== Footer colours")
Settings.save("day_theme", "quiet")
local Footer = require("librimela/footer"); Footer.applyColors(ui)
check("footer strip takes the page colour (no white band)", ui.view.footer.footer_content.background == "rgb#EBEBEB", ui.view.footer.footer_content.background)
ui.view.footer:updateFooterContainer()
check("footer strip recoloured after KOReader rebuilds it", ui.view.footer.footer_content.background == "rgb#EBEBEB")
Settings.save("day_theme", "sepia")
check("footer text darker", ui.view.footer.footer_text.fgcolor == "gray0.8")
print("== Header room")
calls = {}
ui.document.configurable.t_page_margin = 15
ui.document.configurable.b_page_margin = 15
require("librimela/header").ensureRoom(plugin)
check("header: small top margin raised to 35, bottom kept", called("event SetPageTopAndBottomMargin") and ui.document.configurable.t_page_margin == 35 and ui.document.configurable.b_page_margin == 15)
calls = {}
require("librimela/header").ensureRoom(plugin)
check("header: no change when room is enough", not called("SetPageTopAndBottomMargin"))

do -- L5: raised once per book; a margin lowered by the user afterwards stays
    local H = require("librimela/header")
    ui.document.configurable.t_page_margin = 20 -- the user, by hand (or after an older version raised it)
    calls = {}
    H.ensureRoom(plugin)
    check("L5: raised once already: the user's lower margin stays", ui.document.configurable.t_page_margin == 20
        and not called("SetPageTopAndBottomMargin") and not called("show Margine"))
    ui.doc_settings:delSetting("librimela_header_room")
    H.ensureRoom(plugin)
    check("guard: L5: a book without the mark: one more raise", ui.document.configurable.t_page_margin == 35)
    ui.document.configurable.t_page_margin = 20
    H.ensureRoom(plugin, true)
    check("guard: L5: the header switched on by hand makes its room again", ui.document.configurable.t_page_margin == 35)
    ui.doc_settings:delSetting("librimela_header_room")
    ui.document.configurable.t_page_margin = 45 -- room from the start
    H.ensureRoom(plugin)
    ui.document.configurable.t_page_margin = 10 -- then the user
    H.ensureRoom(plugin)
    check("L5: enough at the start, then lowered: it stays too", ui.document.configurable.t_page_margin == 10)
    ui.document.configurable.t_page_margin = 35
end

print("== No Kaleido colour flash in books")
do
    local v = ui.view
    v.dialog = {}
    v.paintTo = v.paintTo or nil
    -- emulate ReaderView:paintTo setting the hint on a page with pictures
    local plug_extras = require("librimela/extras")
    local fakeView = { dialog = {}, paintTo = function(self) self.dialog.dithered = true end }
    local saved = ui.view
    ui.view = fakeView
    plug_extras.installCalmImages(plugin)
    -- 4.10.28: from «Correzione colori» Media (the default) pictures keep the colour
    -- refresh (see below); calm images are what Spenta and Leggera keep
    Settings.save("color_fix", "light")
    fakeView:paintTo({}, 0, 0)
    check("book page with pictures: colour-waveform hint cleared (Leggera)", fakeView.dialog.dithered == nil)
    -- L6: KOReader sets the hint also for a coloured highlight (readerview.lua:264-296)
    fakeView.img_coverage = 0.02
    fakeView:paintTo({}, 0, 0)
    check("L6: page without pictures, coloured highlights: the hint stays", fakeView.dialog.dithered == true)
    fakeView.img_coverage = 0.075
    fakeView:paintTo({}, 0, 0)
    check("guard: L6: pictures on 7.5 % of the page: hint cleared", fakeView.dialog.dithered == nil)
    fakeView.img_coverage = nil
    Settings.save("kaleido_image_flash", true)
    fakeView:paintTo({}, 0, 0)
    check("option on: hint kept (full colour waveform)", fakeView.dialog.dithered == true)
    Settings.save("kaleido_image_flash", nil)
    Settings.save("color_fix", nil)
    ui.view = saved
end

print("== Correzione colori (4.10.28)")
do
    Blitbuffer.TYPE_BB8, Blitbuffer.TYPE_BBRGB32 = "bb8", "rgb32"
    local CF = require("librimela/colorfix")
    -- a page w x h: coloured pixels where colored(x, y) is true, grey elsewhere
    local function page(w, h, colored, bbtype)
        local bb = { sat = {} }
        function bb.getType() return bbtype or "rgb32" end
        function bb.getWidth() return w end
        function bb.getHeight() return h end
        function bb.getPixel(_, x, y)
            local c = colored(x, y) and { r = 200, g = 60, b = 40 } or { r = 128, g = 128, b = 128 }
            return { getColorRGB32 = function() return c end }
        end
        function bb.adjustSaturation(self, s) table.insert(self.sat, s) end
        return bb
    end
    local none = function() return false end
    local all = function() return true end
    local saveLevel = function(l) Settings.save("color_fix", l) end

    -- 4.10.28: the user chose Media as the starting level (after a simulation on Kaleido 3)
    check("default level: Media (the user's choice)", CF.level() == "medium", tostring(CF.level()))
    check("the settings default is Media too", Settings.DEFAULTS.color_fix == "medium")
    local i = CF.info()
    check("info at Media: saturation 1.35, screens unchanged",
        i.level == "medium" and i.saturation == 1.35 and i.screen_refresh == "ui", i.level .. " " .. tostring(i.saturation))
    saveLevel("light"); i = CF.info()
    check("info at Leggera: saturation 1.2, screens unchanged",
        i.level == "light" and i.saturation == 1.2 and i.screen_refresh == "ui", i.level .. " " .. tostring(i.saturation))
    for _, c in ipairs({ { "medium", 1.35, "ui" }, { "strong", 1.5, "flashui" }, { "off", 1.0, "ui" } }) do
        saveLevel(c[1]); i = CF.info()
        check("info at " .. c[1], i.level == c[1] and i.saturation == c[2] and i.screen_refresh == c[3],
            i.level .. " " .. tostring(i.saturation) .. " " .. i.screen_refresh)
    end
    saveLevel("strong")
    local colorOn = Screen.isColorEnabled
    Screen.isColorEnabled = function() return false end
    i = CF.info()
    check("grey screen: always off", i.level == "off" and i.saturation == 1.0 and not CF.active(), i.level)
    check("grey screen: a cover is not touched", (function() local b = page(10, 10, all); CF.saturate(b); return #b.sat == 0 end)())
    Screen.isColorEnabled = colorOn
    saveLevel("unknown")
    check("an unknown value is the default (Media)", CF.level() == "medium")
    saveLevel("light")

    -- colour detection: a 24 x 24 grid, at least 3% of the points with max-min >= 24
    check("grey page: not colour", not CF.isColorBB(page(240, 240, none), 0, 0, 240, 240))
    check("colour page: colour", CF.isColorBB(page(240, 240, all), 0, 0, 240, 240))
    check("2% coloured: not colour (a small logo)",
        not CF.isColorBB(page(1000, 1000, function(x, y) return x < 20 and y < 1000 end), 0, 0, 1000, 1000))
    check("6% coloured: colour",
        CF.isColorBB(page(1000, 1000, function(x) return x < 60 end), 0, 0, 1000, 1000))
    -- 4.10.35 (review of 4.10.34, D6/M4): the edge is left out at the top and bottom too
    check("guard: a colour strip at the top, inside the edge: not colour",
        not CF.isColorBB(page(1000, 1000, function(_, y) return y < 35 end), 0, 0, 1000, 1000))
    check("guard: a colour strip at the bottom, inside the edge: not colour",
        not CF.isColorBB(page(1000, 1000, function(_, y) return y >= 965 end), 0, 0, 1000, 1000))
    check("8-bit grey page: never colour", not CF.isColorBB(page(240, 240, all, "bb8"), 0, 0, 240, 240))
    local faint = { getType = function() return "rgb32" end, getWidth = function() return 99 end, getHeight = function() return 99 end,
        getPixel = function() return { getColorRGB32 = function() return { r = 140, g = 128, b = 125 } end } end }
    check("faint tint (max-min 15, sepia paper): not colour", not CF.isColorBB(faint, 0, 0, 99, 99))

    -- covers
    local b = page(10, 10, all); CF.saturate(b)
    check("cover at Leggera: saturation 1.2", b.sat[1] == 1.2 and #b.sat == 1, tostring(b.sat[1]))
    b = page(10, 10, all, "bb8"); CF.saturate(b)
    check("grey cover: untouched", #b.sat == 0)
    saveLevel("off"); b = page(10, 10, all); CF.saturate(b)
    check("Spenta: cover untouched", #b.sat == 0)
    saveLevel("light")
    check("nil cover: no error", CF.saturate(nil) == nil)

    -- screens: at Forte only a page change of a screen with covers flashes
    -- (review of 4.10.28, M4: not every redraw)
    saveLevel("strong")
    check("Forte: a page change of a screen with covers flashes in colour", CF.refreshMode("ui", true, true) == "flashui")
    check("Forte: any other redraw of a screen with covers keeps ui", CF.refreshMode("ui", true) == "ui")
    check("Forte: a screen without covers keeps ui", CF.refreshMode("ui", false, true) == "ui")
    saveLevel("medium")
    check("Media: screens unchanged", CF.refreshMode("ui", true, true) == "ui")
    saveLevel("light")
    check("Leggera: screens unchanged", CF.refreshMode("ui", true, true) == "ui")
    check("an opening flashui stays flashui", CF.refreshMode("flashui", false) == "flashui")
    do
        local UIs = require("librimela/ui")
        local UIM0 = package.loaded["ui/uimanager"]
        local od, got = UIM0.setDirty, {}
        UIM0.setDirty = function(_, _w, f) table.insert(got, (f())) end
        saveLevel("strong")
        local w = { has_images = true, dimen = {} }
        UIs.refresh(w, "ui")
        UIs.refresh(w, "ui", { page_change = true })
        UIM0.setDirty = od
        check("UI.refresh: a plain redraw stays ui at Forte", got[1] == "ui", tostring(got[1]))
        check("UI.refresh: a page change flashes at Forte", got[2] == "flashui", tostring(got[2]))
        saveLevel("light")
    end

    -- documents with pages (comics, PDF): the paint hook decides page by page
    -- (review of 4.10.28, A1/M1): only a colour page gets the colour waveform and its flash
    local function reader(conf, choice)
        local r = { dirty = {}, saved = {} }
        r.view = { state = { drawn = false, page = 1, saturation = 1.0 }, dialog = {},
            paintTo = function(this) this.state.drawn = true; this.dialog.dithered = nil; r.drawn_sat = this.state.saturation end }
        function r.view:onSaturationUpdate(s) self.state.saturation = s end
        r.ui = { paging = {}, view = r.view, document = { hw_dithering = false,
            configurable = conf or { saturation = 1.0, hw_dithering = 0 } },
            doc_settings = { readSetting = function(_, k)
                if k == "librimela_color_choice" and r.saved[k] == nil then return choice end
                return r.saved[k]
            end,
                             saveSetting = function(_, k, v) r.saved[k] = v end,
                             delSetting = function(_, k) r.saved[k] = nil end } }
        return r
    end
    -- 4.10.30 (review of 4.10.29, N4): as UIManager, a redraw of the widget being painted
    -- asked inside its paint is dropped; nextTick work runs after the paint, and a redraw of
    -- the reader asked there paints it again
    local in_paint, painting, dropped, redraw = false, nil, 0, false
    local function paint(r, bb, pg)
        r.view.state.page = pg or r.view.state.page
        for _ = 1, 3 do
            r.view.state.drawn = false
            in_paint, painting, redraw = true, r.view.dialog, false
            r.view:paintTo(bb, 0, 0)
            in_paint = false
            while #ticks > 0 do table.remove(ticks, 1)() end
            if not redraw then break end
        end
    end
    local UIM = package.loaded["ui/uimanager"]
    local origDirty = UIM.setDirty
    local dirty = {}
    UIM.setDirty = function(_, w, mode)
        if w ~= nil and w == painting then
            if in_paint then dropped = dropped + 1; return end
            redraw = true
        end
        table.insert(dirty, mode)
    end
    local function fulls() local n = 0; for _, m in ipairs(dirty) do if m == "full" then n = n + 1 end end; return n end

    local r = reader()
    local drawn_sat = {}
    local cls0 = r.view.paintTo
    r.view.paintTo = function(this, ...) drawn_sat[#drawn_sat + 1] = this.state.saturation or 1.0; return cls0(this, ...) end
    CF.install({ ui = r.ui })
    paint(r, page(240, 240, all))
    check("colour comic at Leggera: saturation 1.2 in memory", r.view.state.saturation == 1.2, tostring(r.view.state.saturation))
    check("Leggera: no colour waveform", r.ui.document.hw_dithering == false and r.view.dialog.dithered ~= true)
    -- 4.10.31 (review of 4.10.30, R1): the first page is drawn once, with the level's
    -- saturation, and judged on its colours divided by it; nothing asked to UIManager
    check("Leggera: the first colour page is drawn once, with 1.2, no redraw asked, no flash",
        #drawn_sat == 1 and drawn_sat[1] == 1.2 and #dirty == 0 and fulls() == 0,
        table.concat(drawn_sat, ",") .. " / " .. table.concat(dirty, ","))
    paint(r, page(240, 240, all))
    check("guard: the same page again: drawn once, with 1.2", #drawn_sat == 2 and drawn_sat[2] == 1.2)
    check("the sidecar value is not changed", r.ui.document.configurable.saturation == 1.0)

    saveLevel("medium"); dirty = {}
    r = reader(); CF.install({ ui = r.ui })
    paint(r, page(240, 240, all))
    check("Media: saturation 1.35 on a colour page", r.view.state.saturation == 1.35)
    check("Media: the colour page is redrawn with the colour waveform (one full)", fulls() == 1, table.concat(dirty, ","))
    paint(r, page(240, 240, all)) -- the redraw asked for
    check("Media: a colour page is dithered (colour waveform)", r.view.dialog.dithered == true)
    check("Media: the document's dithering is never forced (per page only)", r.ui.document.hw_dithering == false)
    check("Media: the sidecar keeps Colori normali", r.ui.document.configurable.hw_dithering == 0)
    check("Media: a redraw of the same page does not flash again", fulls() == 1, table.concat(dirty, ","))
    dirty = {}
    paint(r, page(240, 240, all), 2)
    check("Media: the next colour page flashes once", fulls() == 1 and r.view.dialog.dithered == true, table.concat(dirty, ","))

    -- A1: colour cover, then black and white pages: no flash and no dithering after the cover
    dirty = {}
    r = reader(); CF.install({ ui = r.ui })
    paint(r, page(240, 240, all), 1)
    paint(r, page(240, 240, all), 1)
    local after_cover = fulls()
    for p = 2, 6 do paint(r, page(240, 240, none), p) end
    check("A1: colour cover, grey pages: no flash after the cover", fulls() == after_cover, table.concat(dirty, ","))
    check("A1: grey page after a colour cover: not dithered", r.view.dialog.dithered ~= true)
    check("A1: grey page after a colour cover: the document is not dithered", r.ui.document.hw_dithering == false)
    paint(r, page(240, 240, all), 1)
    check("back on the colour cover: dithered and one flash", r.view.dialog.dithered == true and fulls() == after_cover + 1)

    -- M1: a colour page late in the document is recognised too
    dirty = {}
    r = reader(); CF.install({ ui = r.ui })
    for p = 1, 4 do paint(r, page(240, 240, none), p) end
    check("black and white manga: nothing changes", r.view.state.saturation == 1.0 and r.view.dialog.dithered ~= true and #dirty == 0)
    paint(r, page(240, 240, all), 30)
    check("M1: a colour page after the first ones gets the correction", r.view.state.saturation == 1.35 and fulls() == 1)
    -- the colour verdict is kept per page: no new look at a page already seen
    local looked = 0
    local pb = page(240, 240, all)
    local gp = pb.getPixel
    pb.getPixel = function(...) looked = looked + 1; return gp(...) end
    paint(r, pb, 30)
    check("a page already seen is not looked at again", looked == 0, tostring(looked))
    check("with comic_color_refresh off: dithered, no flash", (function()
        Settings.save("comic_color_refresh", false); dirty = {}
        local r2 = reader(); CF.install({ ui = r2.ui })
        paint(r2, page(240, 240, all)); paint(r2, page(240, 240, all))
        Settings.save("comic_color_refresh", nil)
        return r2.view.dialog.dithered == true and fulls() == 0
    end)())
    check("scroll mode: dithered, no flash", (function()
        dirty = {}
        local r2 = reader(); CF.install({ ui = r2.ui }); r2.view.page_scroll = true
        paint(r2, page(240, 240, all)); paint(r2, page(240, 240, all))
        return r2.view.dialog.dithered == true and fulls() == 0
    end)())
    check("no Kaleido waveform on the device: saturation only, no flash", (function()
        dirty = {}
        local k = Device.hasKaleidoWfm
        Device.hasKaleidoWfm = function() return false end
        local r2 = reader(); CF.install({ ui = r2.ui })
        paint(r2, page(240, 240, all)); paint(r2, page(240, 240, all))
        Device.hasKaleidoWfm = k
        return r2.view.state.saturation == 1.35 and r2.view.dialog.dithered ~= true and fulls() == 0
    end)())

    -- 4.10.30 (review of 4.10.29, N1): the verdict is on the page's own pixels and ignores
    -- an even paper tint; the level's saturation goes to colour pages only
    local function sat(v, c, s) local m = (c.r + c.g + c.b) / 3; return math.floor(m + (v - m) * s + 0.5) end
    local function scan(view, ink, paper, colour)
        paper = paper or { r = 236, g = 229, b = 218 } -- yellowed paper of a scanned manga
        local bb = page(240, 240, none)
        function bb.getPixel(_, px, py)
            local c = (colour and colour(px, py)) and { r = 200, g = 60, b = 40 }
                or ((ink and ink(px, py)) and { r = 30, g = 28, b = 25 } or paper)
            local s = view and view.state.saturation or 1.0
            local o = { r = sat(c.r, c, s), g = sat(c.g, c, s), b = sat(c.b, c, s) }
            return { getColorRGB32 = function() return o end }
        end
        return bb
    end
    local inkf = function(px, py) return (px + py) % 7 == 0 end
    check("N1: yellowed paper with ink is not colour", not CF.isColorBB(scan(nil, inkf), 0, 0, 240, 240))
    check("N1: the same paper saturated 1.35 or 1.5 is not colour either", (function()
        local v = { state = { saturation = 1.35 } }
        local a = CF.isColorBB(scan(v, inkf), 0, 0, 240, 240)
        v.state.saturation = 1.5
        return not a and not CF.isColorBB(scan(v, inkf), 0, 0, 240, 240)
    end)())
    check("N1: strong sepia paper is not colour", not CF.isColorBB(scan(nil, inkf, { r = 230, g = 200, b = 160 }), 0, 0, 240, 240))
    -- the simulation of 4.10.30: a neutral grey screentone on strong sepia paper is not colour
    local function toned(paper)
        local bb = scan(nil, inkf, paper)
        local gp = bb.getPixel
        bb.getPixel = function(self, px, py)
            if py < 120 and (px + py) % 3 == 0 then
                local c = { r = 120, g = 116, b = 110 }
                return { getColorRGB32 = function() return c end }
            end
            return gp(self, px, py)
        end
        return bb
    end
    check("N1: grey screentone on strong sepia paper is not colour", not CF.isColorBB(toned({ r = 230, g = 200, b = 160 }), 0, 0, 240, 240))
    -- 4.10.31 (review of 4.10.30, R2): a light colour over most of the page is not paper
    local function pastel(colour, share)
        local bb = page(240, 240, none)
        bb.getPixel = function(_, px, py)
            local c = py < 240 * share and colour or { r = 250, g = 250, b = 248 }
            if (px + py) % 7 == 0 then c = { r = 30, g = 28, b = 25 } end
            return { getColorRGB32 = function() return c end }
        end
        return bb
    end
    -- 4.10.34 (review of 4.10.33, the user's choice «Semplificare»): in doubt a page is black
    -- and white. One light colour alone looks like a tinted paper, whatever its share: grey
    -- (L-05; «Questo libro: a colori» fixes such a book). A colour far from every paper is colour.
    for _, share in ipairs({ 0.5, 0.7, 0.9, 1.0 }) do
        check("sky blue (far from every paper) over " .. math.floor(share * 100) .. "% of the page is colour",
            CF.isColorBB(pastel({ r = 150, g = 200, b = 240 }, share), 0, 0, 240, 240))
    end
    for _, c in ipairs({ { "pink", { r = 255, g = 205, b = 215 } }, { "mint", { r = 200, g = 235, b = 210 } },
        { "lavender", { r = 220, g = 210, b = 240 } } }) do
        for _, share in ipairs({ 0.5, 0.7, 0.9, 1.0 }) do
            check("prudent: " .. c[1] .. " alone over " .. math.floor(share * 100) .. "% of the page is grey (a tinted paper)",
                not CF.isColorBB(pastel(c[2], share), 0, 0, 240, 240))
        end
    end
    -- S1: KOReader's saturation (luma weights, clipped to 0-255, rounded)
    local function kosat(c, s)
        if s == 1.0 then return c end
        local gray = (4898 * c.r + 9618 * c.g + 1869 * c.b) / 16384
        local function ch(v) return math.max(0, math.min(255, math.floor(gray + (v - gray) * s + 0.5))) end
        return { r = ch(c.r), g = ch(c.g), b = ch(c.b) }
    end
    local function drawn(fn, s) -- fn(px, py) -> original colour; the page as drawn with saturation s
        local bb = page(240, 240, none)
        bb.getPixel = function(_, px, py)
            local o = kosat(fn(px, py), s)
            return { getColorRGB32 = function() return o end }
        end
        return bb
    end
    local INK, WHITE, YELLOW = { r = 30, g = 28, b = 25 }, { r = 250, g = 250, b = 248 }, { r = 236, g = 229, b = 218 }
    local function mix(colour, share, paper)
        return function(px, py)
            if (px + py) % 7 == 0 then return INK end
            return py < 240 * share and colour or paper
        end
    end
    local cases = {
        { "pale pink 70% on white (one light tint: grey)", mix({ r = 255, g = 228, b = 232 }, 0.7, WHITE), false },
        { "pale pink 30% on yellowed paper", mix({ r = 255, g = 228, b = 232 }, 0.3, YELLOW), false },
        { "pale sky blue 50% on white", mix({ r = 215, g = 232, b = 250 }, 0.5, WHITE), false },
        { "lavender 70% on white", mix({ r = 220, g = 210, b = 240 }, 0.7, WHITE), false },
        { "yellow 40% on white", mix({ r = 250, g = 230, b = 0 }, 0.4, WHITE), true },
        { "dark blue 40% on white (a channel clipped to 0)", mix({ r = 10, g = 20, b = 200 }, 0.4, WHITE), true },
        { "sky blue 40% on white", mix({ r = 150, g = 200, b = 240 }, 0.4, WHITE), true },
        { "mint and pink, 40% each, on white (two tints)", function(px, py)
            if (px + py) % 7 == 0 then return INK end
            if py < 96 then return { r = 200, g = 235, b = 210 } end
            if py >= 144 then return { r = 255, g = 205, b = 215 } end
            return WHITE
        end, true },
        { "yellowed paper", mix(YELLOW, 1.0, YELLOW), false },
        { "strong sepia paper", mix({ r = 230, g = 200, b = 160 }, 1.0, WHITE), false },
        { "white paper", mix(WHITE, 1.0, WHITE), false },
    }
    for _, cs in ipairs(cases) do
        local v = {}
        for _, sv in ipairs({ 1.0, 1.2, 1.35, 1.5 }) do v[#v + 1] = CF.isColorBB(drawn(cs[2], sv), 0, 0, 240, 240, sv) end
        local want = cs[3]
        if want == nil then want = v[1] end
        check("S1: " .. cs[1] .. ": the same verdict drawn at 1.0, 1.2, 1.35 and 1.5",
            v[1] == want and v[2] == want and v[3] == want and v[4] == want, tostring(v[1]) .. tostring(v[2]) .. tostring(v[3]) .. tostring(v[4]))
    end
    -- 4.10.35 (review of 4.10.34, D6/M2): the second tint counts over a group of three
    -- 30° sectors: a green that spreads over 135°-195° is one tint, enough only as a group
    check("guard: two tints: a soft pink and a green spread over three hue sectors is colour", CF.isColorBB(drawn(function(px, py)
        if py < 100 then return { r = 220, g = 191, b = 197 } end
        if py >= 148 and py < 158 then
            if px < 80 then return { r = 189, g = 210, b = 178 } end
            if px < 160 then return { r = 182, g = 211, b = 189 } end
            return { r = 180, g = 209, b = 203 }
        end
        return WHITE
    end, 1.0), 0, 0, 240, 240, 1.0))
    -- S2: a coloured paper covering the page evenly is paper, whatever its hue
    local PAPERS = { { "bluish", { r = 205, g = 218, b = 240 } }, { "grey-blue", { r = 215, g = 225, b = 242 } },
        { "pinkish old", { r = 245, g = 222, b = 212 } }, { "dark sepia", { r = 220, g = 180, b = 130 } },
        { "aged", { r = 235, g = 225, b = 205 } }, { "sepia", { r = 230, g = 200, b = 160 } },
        { "yellowed", YELLOW }, { "white", WHITE }, { "pale pink", { r = 255, g = 228, b = 232 } },
        { "blue near the old limit", { r = 204, g = 214, b = 248 } }, { "lavender near the old limit", { r = 210, g = 210, b = 250 } },
        { "cool light", { r = 228, g = 234, b = 245 } } }
    for _, pc in ipairs(PAPERS) do
        for _, sv in ipairs({ 1.0, 1.35 }) do
            check("S2: manga on " .. pc[1] .. " paper, drawn at " .. sv .. ", is not colour",
                not CF.isColorBB(drawn(mix(pc[2], 1.0, pc[2]), sv), 0, 0, 240, 240, sv))
        end
        check("S2: " .. pc[1] .. " paper with a grey screentone is not colour", not CF.isColorBB(drawn(function(px, py)
            if (px + py) % 7 == 0 then return INK end
            if py < 120 and (px + py) % 3 == 0 then return { r = 120, g = 116, b = 110 } end
            return pc[2]
        end, 1.0), 0, 0, 240, 240))
        check("S2: " .. pc[1] .. " paper with a red picture is colour", CF.isColorBB(drawn(function(px, py)
            if px < 70 and py < 70 then return { r = 200, g = 40, b = 40 } end
            return mix(pc[2], 1.0, pc[2])(px, py)
        end, 1.0), 0, 0, 240, 240))
    end
    -- 4.10.32 (simulation): a pastel fill behind the panels with paper only in a thin border
    -- and the gutters (KOReader crops the page margins: about 8-11 % of the light points)
    -- is not paper
    for _, c in ipairs({ { "mint", { r = 200, g = 235, b = 210 } }, { "lavender", { r = 220, g = 210, b = 240 } },
        { "sky blue", { r = 150, g = 200, b = 240 } }, { "pink", { r = 255, g = 205, b = 215 } } }) do
        for _, pp in ipairs({ { "yellowed", YELLOW }, { "white", WHITE } }) do
            local v = {}
            for _, sv in ipairs({ 1.0, 1.35, 1.5 }) do
                v[#v + 1] = CF.isColorBB(drawn(function(px, py)
                    if (px + py) % 7 == 0 then return INK end
                    -- a border under the grid's first samples, the gutters between the panels on them
                    if px < 3 or px >= 237 or py < 3 or py >= 237 or (px >= 112 and px < 118) or (py >= 112 and py < 118) then
                        return pp[2]
                    end
                    return c[2]
                end, sv), 0, 0, 240, 240, sv)
            end
            -- 4.10.34: only sky blue is far from every paper; the others are one light tint
            local want = c[1] == "sky blue"
            check(c[1] .. " fill with a thin " .. pp[1] .. " paper border: " .. (want and "colour" or "grey") .. " at 1.0, 1.35 and 1.5",
                v[1] == want and v[2] == want and v[3] == want, tostring(v[1]) .. tostring(v[2]) .. tostring(v[3]))
        end
    end
    check("S2: bluish paper with scattered specks more coloured than it (noise) is not colour", not CF.isColorBB(drawn(function(px, py)
        if (px + py) % 7 == 0 then return INK end
        if px % 40 == 5 and py % 40 == 5 then return { r = 170, g = 200, b = 255 } end
        return { r = 205, g = 218, b = 240 }
    end, 1.0), 0, 0, 240, 240))
    check("S2: bluish paper with paler unevenness close to its tint is not colour", not CF.isColorBB(drawn(function(px, py)
        if (px + py) % 7 == 0 then return INK end
        if px % 80 == 45 then return { r = 218, g = 225, b = 234 } end -- about 18 from the tint, on 12 % of the samples, off the edges
        return { r = 205, g = 218, b = 240 }
    end, 1.0), 0, 0, 240, 240))
    check("prudent: mint fill with the paper on about 2 % of the samples is grey (one light tint)",
        not CF.isColorBB(drawn(function(px, py)
            if (px + py) % 7 == 0 then return INK end
            if py >= 112 and py < 118 and px < 120 then return YELLOW end
            return { r = 200, g = 235, b = 210 }
        end, 1.35), 0, 0, 240, 240, 1.35))
    check("prudent: peach over 70% with white margins is grey (the tint of a paper)", not (function()
        local bb = page(240, 240, none)
        bb.getPixel = function(_, px, py)
            local inside = px > 20 and px < 220 and py > 20 and py < 220
            local c = inside and { r = 250, g = 215, b = 185 } or { r = 250, g = 250, b = 248 }
            return { getColorRGB32 = function() return c end }
        end
        return CF.isColorBB(bb, 0, 0, 240, 240)
    end)())
    check("prudent: peach panels with a narrow margin of yellowed paper are grey", not (function()
        local bb = page(240, 240, none)
        bb.getPixel = function(_, px, py)
            local inside = px > 12 and px < 228 and py > 12 and py < 228
            local c = inside and { r = 250, g = 215, b = 185 } or { r = 236, g = 229, b = 218 }
            if (px + 3 * py) % 11 == 0 then c = { r = 28, g = 26, b = 24 } end
            return { getColorRGB32 = function() return c end }
        end
        return CF.isColorBB(bb, 0, 0, 240, 240)
    end)())
    check("prudent: lavender panels on yellowed paper are grey (manga-pastello, page 5)", not (function()
        local bb = page(240, 240, none)
        bb.getPixel = function(_, px, py)
            local inside = px > 12 and px < 228 and py > 12 and py < 228
            local c = inside and { r = 220, g = 210, b = 240 } or { r = 236, g = 229, b = 218 }
            if (px + 3 * py) % 11 == 0 then c = { r = 28, g = 26, b = 24 } end
            return { getColorRGB32 = function() return c end }
        end
        return CF.isColorBB(bb, 0, 0, 240, 240)
    end)())
    check("R2: four light panels (blue, pink, green, cream) are colour", (function()
        local bb = page(240, 240, none)
        local cols = { { r = 170, g = 210, b = 240 }, { r = 250, g = 200, b = 210 }, { r = 200, g = 235, b = 200 }, { r = 250, g = 240, b = 210 } }
        bb.getPixel = function(_, px, py)
            local c = cols[(px < 120 and 1 or 2) + (py < 120 and 0 or 2)]
            if px < 8 or py < 8 or px > 232 or py > 232 then c = { r = 250, g = 250, b = 248 } end
            return { getColorRGB32 = function() return c end }
        end
        return CF.isColorBB(bb, 0, 0, 240, 240)
    end)())
    -- 4.10.34 (review of 4.10.33, T1): white bands of the zoom «Pagina intera» (wider than
    -- the edge left out) and white or black scanner borders never make a paper colour
    local function framed(paper, band, border, sides)
        return function(px, py)
            if px < band or px >= 240 - band then return WHITE end
            local right, bottom = px >= 240 - band - border, py >= 240 - border
            local all4 = sides == 4 and (px < band + border or py < border)
            if border > 0 and (right or (sides >= 2 and bottom) or all4) then
                return sides == -1 and { r = 15, g = 15, b = 15 } or WHITE
            end
            if (px + py) % 7 == 0 then return INK end
            return paper
        end
    end
    for _, pc in ipairs(PAPERS) do
        local v = {}
        for _, geo in ipairs({ { 14, 0, 0 }, { 14, 12, 1 }, { 0, 12, 2 }, { 0, 12, 4 }, { 14, 8, 4 }, { 0, 12, -1 } }) do
            for _, sv in ipairs({ 1.0, 1.2, 1.35, 1.5 }) do
                if CF.isColorBB(drawn(framed(pc[2], geo[1], geo[2], geo[3]), sv), 0, 0, 240, 240, sv) then
                    v[#v + 1] = table.concat(geo, "/") .. "@" .. sv
                end
            end
        end
        check("T1: " .. pc[1] .. " paper with white bands or scanner borders: grey at every saturation", #v == 0, table.concat(v, " "))
    end
    -- T2: one white point of the grid (dust, a retouch) does not change a dark sepia page
    check("T2: dark sepia with white specks on the grid is grey", not CF.isColorBB(drawn(function(px, py)
        if (px + py) % 7 == 0 then return INK end
        if (px == 120 or px == 121) and (py == 120 or py == 121) then return WHITE end
        if px % 50 == 25 and py % 50 == 25 then return WHITE end
        return { r = 220, g = 180, b = 130 }
    end, 1.0), 0, 0, 240, 240))
    -- T3: noisy cool papers near the old limit keep their verdict at every saturation
    for _, pc in ipairs({ { r = 205, g = 218, b = 240 }, { r = 204, g = 214, b = 248 }, { r = 210, g = 210, b = 250 }, { r = 205, g = 214, b = 244 } }) do
        local v = {}
        for _, sv in ipairs({ 1.0, 1.2, 1.35, 1.5 }) do
            v[#v + 1] = tostring(CF.isColorBB(drawn(function(px, py)
                if (px + py) % 7 == 0 then return INK end
                local e = (px * 7 + py * 13) % 9 - 4
                return { r = pc.r + e, g = pc.g - e, b = math.min(255, pc.b + e) }
            end, sv), 0, 0, 240, 240, sv))
        end
        check("T3: noisy paper " .. pc.r .. "," .. pc.g .. "," .. pc.b .. ": grey at 1.0, 1.2, 1.35 and 1.5",
            table.concat(v, " ") == "false false false false", table.concat(v, " "))
    end
    -- the edges of the page are not judged (a scanner's colour strip or a tab at the border)
    check("edges: a red strip along the border, 3% of the page, is not judged", not CF.isColorBB(drawn(function(px, py)
        if px >= 233 then return { r = 200, g = 40, b = 40 } end
        if (px + py) % 7 == 0 then return INK end
        return YELLOW
    end, 1.0), 0, 0, 240, 240))
    -- two tints of near hues (a pale pink stain on dark sepia paper, about 40° apart) are one paper
    check("two tints: pale pink areas on dark sepia paper are grey", not CF.isColorBB(drawn(function(px, py)
        if (px + py) % 7 == 0 then return INK end
        if py < 80 then return { r = 255, g = 228, b = 232 } end
        return { r = 220, g = 180, b = 130 }
    end, 1.0), 0, 0, 240, 240))
    -- a normal colour comic stays colour at every saturation, with the bands and a border too
    local function comic(px, py)
        if (px + py) % 7 == 0 then return INK end
        if px < 120 and py < 120 then return { r = 200, g = 40, b = 40 } end
        if px >= 120 and py < 120 then return { r = 40, g = 90, b = 200 } end
        if py >= 120 and py < 180 then return { r = 250, g = 215, b = 185 } end
        return YELLOW
    end
    for _, sv in ipairs({ 1.0, 1.2, 1.35, 1.5 }) do
        check("colour comic drawn at " .. sv .. " is colour", CF.isColorBB(drawn(comic, sv), 0, 0, 240, 240, sv))
        check("colour comic with white bands drawn at " .. sv .. " is colour", CF.isColorBB(drawn(function(px, py)
            if px < 14 or px >= 226 then return WHITE end
            return comic(px, py)
        end, sv), 0, 0, 240, 240, sv))
    end
    -- R3: thin colour fringes along the ink (scanner channels misaligned) are not colour
    check("R3: red and cyan fringes along black lines on white paper are not colour", (function()
        local bb = page(240, 240, none)
        bb.getPixel = function(_, px)
            local m = px % 7 -- not a multiple of the sampling step (10 px here)
            local c = { r = 250, g = 250, b = 248 }
            if m == 3 then c = { r = 25, g = 25, b = 25 } elseif m == 2 then c = { r = 200, g = 120, b = 110 }
            elseif m == 4 then c = { r = 120, g = 190, b = 200 } end
            return { getColorRGB32 = function() return c end }
        end
        return not CF.isColorBB(bb, 0, 0, 240, 240)
    end)())
    -- S5: coloured lines and strokes 2 px wide are colour (the neighbour is 1 px away)
    check("S5: red lines 2 px wide on white paper are colour", (function()
        local bb = page(240, 240, none)
        bb.getPixel = function(_, px)
            local c = (px % 9 <= 1) and { r = 200, g = 40, b = 40 } or ((px % 9 == 5) and { r = 25, g = 25, b = 25 } or { r = 250, g = 250, b = 248 })
            return { getColorRGB32 = function() return c end }
        end
        return CF.isColorBB(bb, 0, 0, 240, 240)
    end)())
    check("S5: blue horizontal strokes 2 px tall (text) are colour", (function()
        local bb = page(240, 240, none)
        bb.getPixel = function(_, px, py)
            local c = (py % 10 >= 4 and py % 10 <= 5 and px % 9 ~= 0) and { r = 40, g = 70, b = 190 } or { r = 250, g = 250, b = 248 }
            return { getColorRGB32 = function() return c end }
        end
        return CF.isColorBB(bb, 0, 0, 240, 240)
    end)())
    check("R3: the same colours in areas wider than the fringe are colour", (function()
        local bb = page(240, 240, none)
        bb.getPixel = function(_, px)
            local m = px % 40
            local c = { r = 250, g = 250, b = 248 }
            if m < 10 then c = { r = 200, g = 120, b = 110 } elseif m < 20 then c = { r = 120, g = 190, b = 200 } end
            return { getColorRGB32 = function() return c end }
        end
        return CF.isColorBB(bb, 0, 0, 240, 240)
    end)())
    -- R1: judged on the original colours: yellowed paper drawn at 1.35 or 1.5 stays grey,
    -- a colour page drawn at 1.35 stays colour
    check("R1: the saturation the page was drawn with is divided out", (function()
        local v = { state = { saturation = 1.35 } }
        local g1 = CF.isColorBB(scan(v, inkf), 0, 0, 240, 240, 1.35)
        v.state.saturation = 1.5
        local g2 = CF.isColorBB(scan(v, inkf, { r = 230, g = 200, b = 160 }), 0, 0, 240, 240, 1.5)
        local c1 = CF.isColorBB(scan(v, inkf, nil, function(px, py) return px < 60 and py < 60 end), 0, 0, 240, 240, 1.5)
        return not g1 and not g2 and c1
    end)())
    check("N1: grey screentone on yellowed paper is not colour", not CF.isColorBB(toned(), 0, 0, 240, 240))
    check("N1: a red patch on strong sepia paper is colour", CF.isColorBB(scan(nil, inkf, { r = 230, g = 200, b = 160 },
        function(px, py) return px < 60 and py < 60 end), 0, 0, 240, 240))
    check("N1: a page of paper more saturated than its own tint in places is colour (an orange patch on sepia)",
        (function()
            local bb = scan(nil, inkf, { r = 230, g = 200, b = 160 })
            local gp = bb.getPixel
            bb.getPixel = function(self, px, py)
                if px < 60 and py < 60 then local c = { r = 250, g = 150, b = 30 }; return { getColorRGB32 = function() return c end } end
                return gp(self, px, py)
            end
            return CF.isColorBB(bb, 0, 0, 240, 240)
        end)())
    check("N1: a red patch on yellowed paper is colour",
        CF.isColorBB(scan(nil, inkf, nil, function(px, py) return px < 60 and py < 60 end), 0, 0, 240, 240))
    check("N1: a page in one vivid colour (a blue cover) is colour",
        CF.isColorBB(scan(nil, nil, { r = 40, g = 80, b = 200 }), 0, 0, 240, 240))
    check("guard: a grey page with a small colour picture is colour",
        CF.isColorBB(page(240, 240, function(px, py) return px < 60 and py < 60 end), 0, 0, 240, 240))
    dirty = {}
    r = reader(); CF.install({ ui = r.ui })
    paint(r, page(240, 240, all), 1)
    local cover_fulls = fulls()
    local sats = {}
    for pg = 2, 7 do paint(r, scan(r.view, inkf), pg); sats[#sats + 1] = r.view.state.saturation end
    check("N1: colour cover, then yellowed scans: no flash after the cover", fulls() == cover_fulls, table.concat(dirty, ","))
    check("N1: yellowed scans after a colour cover: no colour waveform", r.view.dialog.dithered ~= true)
    -- 4.10.31 (R1): the page after a colour one is drawn with the level's saturation (the
    -- one KOReader prepared it with) and judged dividing it out: strong sepia at Forte
    Settings.save("color_fix", "strong")
    local fr = reader(); CF.install({ ui = fr.ui })
    paint(fr, page(240, 240, all), 1)
    local f0 = fulls()
    local sep_sat = {}
    for pg = 2, 5 do
        paint(fr, scan(fr.view, inkf, { r = 230, g = 200, b = 160 }), pg)
        sep_sat[#sep_sat + 1] = fr.view.state.saturation
    end
    check("R1: Forte, colour cover then strong sepia drawn at 1.5: no flash, back to the book's saturation",
        fulls() == f0 and fr.view.dialog.dithered ~= true and sep_sat[1] == 1.0, table.concat(sep_sat, ","))
    Settings.save("color_fix", "medium")
    check("N1: yellowed scans keep the book's saturation (only colour pages get the level's)",
        (function() for _, v in ipairs(sats) do if v ~= 1.0 then return false end end; return true end)(), table.concat(sats, ","))
    paint(r, page(240, 240, all), 1)
    check("N1: back on the colour cover: the level's saturation before drawing", r.view.state.saturation == 1.35)
    -- N4: the first colour page is shown with the level's saturation at once, and no
    -- redraw is asked to UIManager (4.10.31: drawn once, with it)
    dirty, dropped = {}, 0
    r = reader(); CF.install({ ui = r.ui })
    paint(r, page(240, 240, all), 3)
    check("N4: the first colour page is shown with the level's saturation, nothing dropped",
        dropped == 0 and r.view.state.saturation == 1.35 and fulls() == 1, table.concat(dirty, ",") .. " dropped " .. dropped)
    -- 4.10.31 (review of 4.10.30, R1): KOReader prepares the next pages (hint) with the
    -- saturation in force after a paint; a page drawn with another one is a render more.
    -- Model: a page cache by page and saturation, filled by the paint and by the hint.
    local function renders(level, kinds, frames, back)
        local before = Settings.read("color_fix")
        Settings.save("color_fix", level)
        local rr = reader()
        local cache, n, draws = {}, 0, {}
        local cls1 = rr.view.paintTo
        rr.view.paintTo = function(this, ...)
            local k = this.state.page .. "@" .. tostring(this.state.saturation or 1.0)
            if not cache[k] then cache[k] = true; n = n + 1 end
            draws[this.state.page] = (draws[this.state.page] or 0) + 1
            return cls1(this, ...)
        end
        CF.install({ ui = rr.ui })
        local function show(pg, y)
            if frames then rr.view.visible_area = { x = 0, y = y } end
            local kind = kinds[pg]
            local bb = kind == "c" and page(240, 240, all) or scan(rr.view, inkf)
            paint(rr, bb, pg)
            cache[(pg + 1) .. "@" .. tostring(rr.view.state.saturation or 1.0)] = true -- ReaderHinting
        end
        for pg = 1, #kinds do
            show(pg, 0)
            if frames then show(pg, 900) end
        end
        if back then
            for pg = #kinds, 1, -1 do
                if frames then show(pg, 900) end
                show(pg, 0)
            end
        end
        Settings.save("color_fix", before)
        return n, draws
    end
    local colour8 = { "c", "c", "c", "c", "c", "c", "c", "c" }
    local scans = { "c", "g", "g", "g", "g", "g", "g" }
    local mixed = { "c", "g", "g", "g", "c", "g", "g" }
    local n_off = renders("off", colour8)
    local n_med = renders("medium", colour8)
    check("R1: colour comic at Media: one render per page, as at Spenta (the hint is used)",
        n_med == n_off and n_med == 1, n_med .. " vs " .. n_off)
    local n_scan = renders("medium", scans)
    check("R1: colour cover then yellowed scans at Media: no render more than at Spenta", n_scan == renders("off", scans), tostring(n_scan))
    local n_mix, draws = renders("medium", mixed)
    check("R1: a colour page after grey ones: the only page drawn twice (one render more)",
        n_mix == renders("off", mixed) + 1 and draws[5] == 2 and draws[2] == 1 and draws[6] == 1, tostring(n_mix))
    for _, lv in ipairs({ "light", "strong" }) do
        check("R1: " .. lv .. ": colour comic, one render per page", (renders(lv, colour8)) == 1)
    end
    -- 4.10.32 (review of 4.10.31, S3): two frames per page (zoom «Larghezza»): the second
    -- frame of a page is drawn with the saturation of the first (already rendered), and a
    -- grey page seen again keeps it; only a colour page after grey ones costs a render more
    local alt = { "c", "g", "c", "g", "c", "g", "c", "g" }
    local off_f = renders("off", alt, true, true)
    local med_f = renders("medium", alt, true, true)
    check("S3: alternating colour and grey pages, two frames each, forward and back: one render more per colour page after a grey one",
        med_f == off_f + 3, med_f .. " vs " .. off_f)
    local _, dr = renders("medium", alt, true, false)
    check("S3: a colour page after a grey one: its first frame is drawn twice, its second once", dr[3] == 3, tostring(dr[3]))
    check("S3: colour comic with frames, forward and back: as at Spenta", renders("medium", colour8, true, true) == renders("off", colour8, true, true))
    check("S3: colour cover then grey scans with frames, forward and back: as at Spenta",
        renders("medium", { "c", "g", "g", "g", "g", "g" }, true, true) == renders("off", { "c", "g", "g", "g", "g", "g" }, true, true))
    -- N5: continuous view: the verdict is on the pages shown, not on KOReader's page number
    dirty = {}
    r = reader(); CF.install({ ui = r.ui }); r.view.page_scroll = true
    r.view.page_states = { { page = 3, visible_area = { x = 0, y = 900 } }, { page = 4, visible_area = { x = 0, y = 0 } } }
    paint(r, page(240, 240, all), 4)
    local d1 = r.view.dialog.dithered
    r.view.page_states = { { page = 4, visible_area = { x = 0, y = 300 } } }
    paint(r, page(240, 240, none), 4)
    check("N5: continuous view, same page number, other part on screen: judged again",
        d1 == true and r.view.dialog.dithered ~= true and fulls() == 0,
        tostring(d1) .. " " .. tostring(r.view.dialog.dithered) .. " " .. table.concat(dirty, ","))
    -- 4.10.34 (review of 4.10.33, T1): the verdict is on the page as KOReader places it on
    -- the screen (state.offset, visible_area), not on the bands around it
    local function banded(inside)
        local bb = page(240, 240, none)
        bb.getPixel = function(_, px, py)
            local c = (px < 30 or px >= 210) and { r = 200, g = 40, b = 40 } or (inside and inside(px, py) or { r = 236, g = 229, b = 218 })
            return { getColorRGB32 = function() return c end }
        end
        return bb
    end
    dirty = {}
    r = reader(); CF.install({ ui = r.ui })
    r.view.dimen = { x = 0, y = 0, w = 240, h = 240 }
    r.view.state.offset = { x = 30, y = 0 }
    r.view.visible_area = { x = 0, y = 0, w = 180, h = 240 }
    paint(r, banded(), 1)
    check("T1: only the page on screen is judged: coloured bands around a grey page change nothing",
        r.view.dialog.dithered ~= true and r.view.state.saturation == 1.0 and fulls() == 0, table.concat(dirty, ","))
    paint(r, banded(function() return { r = 40, g = 90, b = 200 } end), 2)
    check("T1: a colour page between the bands is colour", r.view.dialog.dithered == true and fulls() == 1, table.concat(dirty, ","))
    dirty = {}
    r = reader(); CF.install({ ui = r.ui }); r.view.page_scroll = true
    r.view.dimen = { x = 0, y = 0, w = 240, h = 240 }
    r.view.page_states = { { page = 1, offset = { x = 30, y = 0 }, visible_area = { x = 0, y = 0, w = 180, h = 240 } } }
    paint(r, banded(), 1)
    check("T1: continuous view: the bands beside the pages are not judged", r.view.dialog.dithered ~= true, tostring(r.view.dialog.dithered))

    -- 4.10.34 (the user's choice): «Questo libro: automatico / a colori / bianco e nero»,
    -- kept in the book's settings
    r = reader(); CF.install({ ui = r.ui })
    check("book switch: automatico by default", CF.bookMode(r.ui) == "auto")
    check("book switch: a colori is saved in the book", CF.setBookMode(r.ui, "color") and r.saved.librimela_color_book == "color"
        and CF.bookMode(r.ui) == "color", tostring(r.saved.librimela_color_book))
    dirty = {}
    looked = 0
    local gb = scan(r.view, inkf)
    local ggp = gb.getPixel
    gb.getPixel = function(...) looked = looked + 1; return ggp(...) end
    paint(r, gb, 1)
    check("book switch a colori: a grey page gets the level's saturation and the colour waveform, no pixel read",
        r.view.state.saturation == 1.35 and r.view.dialog.dithered == true and fulls() == 1 and looked == 0,
        tostring(r.view.state.saturation) .. " " .. table.concat(dirty, ",") .. " looked " .. looked)
    for pg = 2, 3 do paint(r, scan(r.view, inkf), pg) end
    check("book switch a colori: every page", r.view.state.saturation == 1.35 and r.view.dialog.dithered == true and fulls() == 3)
    CF.setBookMode(r.ui, "grey"); dirty = {}
    paint(r, page(240, 240, all), 4)
    check("book switch bianco e nero: a colour page gets nothing",
        r.saved.librimela_color_book == "grey" and r.view.state.saturation == 1.0 and r.view.dialog.dithered ~= true and fulls() == 0,
        tostring(r.view.state.saturation))
    paint(r, scan(r.view, inkf), 2)
    check("guard: book switch bianco e nero: a page drawn before with the level's saturation is drawn with the book's",
        r.drawn_sat == 1.0 and r.view.state.saturation == 1.0 and r.view.dialog.dithered ~= true,
        tostring(r.drawn_sat) .. " " .. tostring(r.view.state.saturation))
    CF.setBookMode(r.ui, "auto"); dirty = {}
    paint(r, page(240, 240, all), 4)
    check("book switch automatico: the setting goes and the page is judged again",
        r.saved.librimela_color_book == nil and CF.bookMode(r.ui) == "auto" and r.view.dialog.dithered == true and fulls() == 1)
    -- kept per book: a book opened again with the switch on a colori
    r = reader(); r.saved.librimela_color_book = "color"; CF.install({ ui = r.ui }); dirty = {}
    paint(r, scan(r.view, inkf), 1)
    check("book switch: kept in the book's settings, applied from the first page", r.view.state.saturation == 1.35 and r.view.dialog.dithered == true)
    r = reader(); r.saved.librimela_color_book = "rubbish"
    check("book switch: an unknown value is automatico", CF.bookMode(r.ui) == "auto")
    saveLevel("off")
    r = reader(); r.saved.librimela_color_book = "color"; CF.install({ ui = r.ui }); dirty = {}
    paint(r, scan(r.view, inkf), 1)
    check("book switch a colori at Spenta: nothing changes", r.view.state.saturation == 1.0 and r.view.dialog.dithered ~= true and #dirty == 0)
    saveLevel("medium")
    r = reader(nil, true); r.saved.librimela_color_book = "color"; CF.install({ ui = r.ui }); dirty = {}
    paint(r, scan(r.view, inkf), 1)
    check("book switch: colours set by hand in the book still win", r.view.state.saturation == 1.0 and r.view.dialog.dithered ~= true)
    check("book switch: no book settings, nothing saved", CF.setBookMode({}, "color") == false and CF.bookMode({}) == "auto")
    -- 4.10.35 (review of 4.10.34, D2): a book with its colours set by hand can be given back
    r = reader(nil, nil); CF.install({ ui = r.ui }); CF.noteChoice(r.ui); dirty = {}
    check("give back: a choice made by hand is seen", CF.handChosen(r.ui) and r.saved.librimela_color_choice == true)
    CF.giveBack(r.ui)
    paint(r, page(240, 240, all), 1)
    check("give back: the mark says so, and the correction works again",
        r.saved.librimela_color_choice == false and not CF.handChosen(r.ui) and r.view.state.saturation == 1.35
        and r.view.dialog.dithered == true, tostring(r.saved.librimela_color_choice) .. " " .. tostring(r.view.state.saturation))
    CF.noteChoice(r.ui)
    check("give back: a new choice by hand is seen again", CF.handChosen(r.ui) and r.saved.librimela_color_choice == true)
    r = reader({ saturation = 1.2, hw_dithering = 0 }); CF.install({ ui = r.ui })
    check("give back: a saturation set by hand before 4.10.28 is a choice", CF.handChosen(r.ui))
    CF.giveBack(r.ui)
    check("give back: ... and once given back it is not", not CF.handChosen(r.ui) and r.saved.librimela_color_choice == false)
    check("give back: no book settings, false", CF.giveBack({}) == false)

    -- N7: the cache of verdicts has a ceiling
    local cmax = CF.CACHE_MAX
    CF.CACHE_MAX = 3
    r = reader(); CF.install({ ui = r.ui })
    for pg = 1, 7 do paint(r, page(240, 240, none), pg) end
    CF.CACHE_MAX = cmax
    check("N7: at most CF.CACHE_MAX verdicts kept", r.view._abx_colorfix.count <= 3, tostring(r.view._abx_colorfix.count))
    check("N7: default ceiling 2000", CF.CACHE_MAX == 2000)

    -- M2: a manual choice made before 4.10.28 (no doc key) is a choice too
    r = reader({ saturation = 1.4, hw_dithering = 0 }); CF.install({ ui = r.ui }); dirty = {}
    paint(r, page(240, 240, all))
    check("a saturation chosen in the book: the book is left alone", r.view.state.saturation == 1.0 and r.view.dialog.dithered ~= true and #dirty == 0)
    r = reader({ saturation = 1.0, hw_dithering = 1 }); CF.install({ ui = r.ui }); dirty = {}
    paint(r, page(240, 240, all))
    check("M2: «Colori pieni» set before 4.10.28: no saturation added", r.view.state.saturation == 1.0 and #dirty == 0)
    r = reader(nil, true); CF.install({ ui = r.ui }); dirty = {}
    paint(r, page(240, 240, all))
    check("a colour choice made in the book: the book is left alone",
        r.view.state.saturation == 1.0 and r.view.dialog.dithered ~= true and #dirty == 0)

    -- B2 (surviving mutations M7/M8): a choice made while the correction is on wins at once
    r = reader(); CF.install({ ui = r.ui }); dirty = {}
    paint(r, page(240, 240, all)); paint(r, page(240, 240, all))
    CF.noteChoice(r.ui) -- e.g. «Colori normali» in the bottom menu; this doc_settings does not keep it
    dirty = {}
    paint(r, page(240, 240, all), 2)
    check("B2: after a choice in the book: no colour waveform from the correction", r.view.dialog.dithered ~= true and fulls() == 0)
    check("B2: after a choice in the book: the book's saturation is back", r.view.state.saturation == 1.0, tostring(r.view.state.saturation))
    check("B1/M3b: the correction never writes the sidecar (only the choice mark)",
        r.saved.librimela_color_choice == true and next(r.saved, "librimela_color_choice") == nil
        and (function() local n = 0; for _ in pairs(r.saved) do n = n + 1 end; return n == 1 end)())
    r = reader(); CF.install({ ui = r.ui })
    for p = 1, 3 do paint(r, page(240, 240, all), p) end
    check("M3b: paints never write the sidecar", next(r.saved) == nil)

    -- M3: a level changed while the book is open applies at the next paint
    r = reader(); CF.install({ ui = r.ui })
    paint(r, page(240, 240, all)); paint(r, page(240, 240, all))
    saveLevel("off"); dirty = {}
    paint(r, page(240, 240, all))
    check("M3: Spenta while reading: saturation back to the book's", r.view.state.saturation == 1.0)
    check("M3: Spenta while reading: no colour waveform", r.view.dialog.dithered ~= true and fulls() == 0)
    saveLevel("light")
    paint(r, page(240, 240, all))
    check("M3: Leggera while reading: saturation 1.2, no waveform", r.view.state.saturation == 1.2 and r.view.dialog.dithered ~= true)
    saveLevel("medium")
    local colorOn2 = Screen.isColorEnabled
    Screen.isColorEnabled = function() return false end
    paint(r, page(240, 240, all))
    Screen.isColorEnabled = colorOn2
    check("M3: colours off in KOReader: the correction goes away", r.view.state.saturation == 1.0 and r.view.dialog.dithered ~= true)

    saveLevel("off")
    r = reader(); CF.install({ ui = r.ui }); dirty = {}
    paint(r, page(240, 240, all))
    check("Spenta: nothing changes", r.view.state.saturation == 1.0 and r.view.dialog.dithered ~= true and #dirty == 0)
    saveLevel("light")

    local saved_s = {}
    r = reader()
    r.ui.doc_settings.saveSetting = function(_, k, v) saved_s[k] = v end
    CF.noteChoice(r.ui)
    check("a choice of Colori pieni / normali or saturation is remembered in the book", saved_s.librimela_color_choice == true)
    UIM.setDirty = origDirty

    -- books (EPUB): from Media pictures keep the colour waveform only when they have colour (M5)
    local plug_extras = require("librimela/extras")
    local fv = { dialog = {}, dimen = { x = 0, y = 0, w = 240, h = 240 }, paintTo = function(self) self.dialog.dithered = true end }
    local saved = ui.view
    ui.view = fv
    plug_extras.installCalmImages(plugin)
    saveLevel("medium")
    fv:paintTo(page(240, 240, all), 0, 0)
    check("Media: colour book pictures keep the colour waveform", fv.dialog.dithered == true)
    fv:paintTo(page(240, 240, none), 0, 0)
    check("M5: Media: black and white book pictures stay calm", fv.dialog.dithered == nil)
    saveLevel("light")
    fv:paintTo(page(240, 240, all), 0, 0)
    check("Leggera: book pictures stay calm", fv.dialog.dithered == nil)
    -- 4.10.29: KOReader asks the first full refresh of a picture page from inside its paint,
    -- while the hint is still set: UIManager reads it there, so the hint must go before
    -- (otherwise GCC16, the colour flash, even at Spenta)
    local UIMc = package.loaded["ui/uimanager"]
    local odc, at_call = UIMc.setDirty, {}
    local capture = function(_, w, mode) if w == nil and mode == "full" then table.insert(at_call, fv.dialog.dithered == true) end end
    UIMc.setDirty = capture
    local fv2 = { dialog = {}, dimen = fv.dimen, paintTo = function(self)
        self.dialog.dithered = true
        UIMc:setDirty(nil, "full")
    end }
    ui.view = fv2
    plug_extras.installCalmImages(plugin)
    fv = fv2
    saveLevel("off")
    fv2:paintTo(page(240, 240, all), 0, 0)
    saveLevel("medium")
    fv2:paintTo(page(240, 240, none), 0, 0)
    fv2:paintTo(page(240, 240, all), 0, 0)
    local given_back = UIMc.setDirty == capture
    UIMc.setDirty = odc
    check("calm pictures: the full refresh asked in the paint has no colour hint (Spenta)", at_call[1] == false, tostring(at_call[1]))
    check("M5: a black and white picture at Media: its full refresh has no colour hint", at_call[2] == false, tostring(at_call[2]))
    check("Media: a colour picture keeps the hint in its full refresh", at_call[3] == true, tostring(at_call[3]))
    check("calm pictures: UIManager.setDirty is given back after the paint", given_back)
    saveLevel("light")
    ui.view = saved

    -- main.lua: a colour set by hand in the book is a choice; KOReader's own at opening is not
    local ds_saved, marks = ui.doc_settings, {}
    ui.doc_settings = { saveSetting = function(_, k, v) marks[k] = v end, readSetting = function() end }
    plugin:onSaturationUpdate(1.0, true)
    check("SaturationUpdate sent by KOReader at opening: not a choice", marks.librimela_color_choice == nil)
    plugin:onSaturationUpdate(1.4)
    check("Saturation changed in the book: a choice", marks.librimela_color_choice == true)
    marks = {}
    plugin:onHWDitheringUpdate(false)
    check("«Colori normali» / Dithering changed in the book: a choice", marks.librimela_color_choice == true)
    ui.doc_settings = ds_saved

    local m = plugin:colorFixMenu()
    local radios, names = 0, {}
    for _, it in ipairs(m.sub_item_table_func()) do
        if it.radio then radios = radios + 1; table.insert(names, it.text) end
    end
    check("menu: four levels, Media recommended", radios == 4 and names[3]:find("Media", 1, true) ~= nil
        and names[3]:find("consigliato", 1, true) ~= nil and not names[2]:find("consigliato", 1, true), table.concat(names, "|"))
    check("menu: the title shows the level", m.text_func() == "Correzione colori: Leggera", m.text_func())
    Settings.save("color_fix", nil)
    check("menu: never chosen -> the title shows Media", m.text_func() == "Correzione colori: Media", m.text_func())
    local APIu = require("librimela/integration/ui")
    local origHC, told = APIu._hostChanged, 0
    APIu._hostChanged = function() told = told + 1; return true end
    local UIMm = package.loaded["ui/uimanager"]
    local odm, redrawn = UIMm.setDirty, nil
    UIMm.setDirty = function(_, w, mode) if w == plugin.ui.dialog then redrawn = mode end end
    local dlg0, doc0 = plugin.ui.dialog, plugin.ui.document
    plugin.ui.dialog = plugin.ui.dialog or {}
    plugin.ui.document = plugin.ui.document or {}
    m.sub_item_table_func()[4].callback()
    UIMm.setDirty = odm
    plugin.ui.dialog, plugin.ui.document = dlg0, doc0
    check("M3: a level chosen with a book open redraws the book", redrawn == "partial", tostring(redrawn))
    APIu._hostChanged = origHC
    check("menu: choosing Forte saves it", CF.level() == "strong")
    check("menu: the open guest (Tascabile) is told, as for the tokens (on_refresh)", told == 1, tostring(told))
    -- 4.10.30 (Tascabile 0.38.0's note): end to end, the open guest receives on_refresh
    -- at every change of level (not only for the night mode)
    local got = {}
    local guest = { _lm_ui = { on_refresh = function() got[#got + 1] = CF.level() end } }
    local oldGuest = APIu._guest
    APIu._watch(guest)
    m.sub_item_table_func()[2].callback()
    m.sub_item_table_func()[1].callback()
    APIu._guest = oldGuest
    check("guard: changing level, the open guest receives on_refresh with the new level already saved",
        #got == 2 and got[1] == "light" and got[2] == "off", table.concat(got, ","))
    -- 4.10.34: «Questo libro» in the menu, only in a book with pages and with a level on
    local function bookItem()
        for _, it in ipairs(m.sub_item_table_func()) do
            if it.text_func and it.sub_item_table and it.text_func():find("Questo libro", 1, true) then return it end
        end
    end
    local pg0, ds0, dlg1, doc1 = plugin.ui.paging, plugin.ui.doc_settings, plugin.ui.dialog, plugin.ui.document
    local bs = {}
    plugin.ui.paging, plugin.ui.dialog, plugin.ui.document = {}, {}, {}
    plugin.ui.doc_settings = { readSetting = function(_, k) return bs[k] end, saveSetting = function(_, k, v) bs[k] = v end,
        delSetting = function(_, k) bs[k] = nil end }
    Settings.save("color_fix", "off")
    check("menu: Spenta: no «Questo libro»", bookItem() == nil)
    Settings.save("color_fix", "medium")
    local bi = bookItem()
    check("menu: Media, comic open: «Questo libro: automatico» with three choices",
        bi ~= nil and bi.text_func() == "Questo libro: automatico" and #bi.sub_item_table == 3, bi and bi.text_func())
    local redrawn2
    local odm2 = UIMm.setDirty
    UIMm.setDirty = function(_, w, mode) if w == plugin.ui.dialog then redrawn2 = mode end end
    bi.sub_item_table[2].callback()
    UIMm.setDirty = odm2
    check("menu: «A colori» is saved in the book and redraws it", bs.librimela_color_book == "color" and redrawn2 == "partial"
        and bi.text_func() == "Questo libro: a colori" and bi.sub_item_table[2].checked_func(), tostring(redrawn2))
    bi.sub_item_table[3].callback()
    check("menu: «Bianco e nero»", bs.librimela_color_book == "grey" and bi.text_func() == "Questo libro: bianco e nero")
    bi.sub_item_table[1].callback()
    check("menu: «Automatico» takes the setting away", bs.librimela_color_book == nil and bi.sub_item_table[1].checked_func())
    -- 4.10.35 (review of 4.10.34, D2): colours set by hand in KOReader: the label says so,
    -- the choices stay on and none is ticked; choosing one gives the book back to LibriMela
    bs.librimela_color_book = "color"; bs.librimela_color_choice = true
    bi = bookItem()
    local on, ticked = 0, 0
    for _, it in ipairs(bi.sub_item_table) do
        if it.enabled_func == nil or it.enabled_func() then on = on + 1 end
        if it.checked_func() then ticked = ticked + 1 end
    end
    check("menu: colours set by hand: the label says so, three choices on, none ticked",
        bi.text_func() == "Questo libro: colori scelti a mano" and on == 3 and ticked == 0, bi.text_func() .. " " .. on .. " " .. ticked)
    bi.sub_item_table[1].callback()
    check("menu: «Automatico» after a choice by hand gives the book back",
        bs.librimela_color_choice == false and bs.librimela_color_book == nil and bi.text_func() == "Questo libro: automatico"
        and bi.sub_item_table[1].checked_func(), tostring(bs.librimela_color_choice) .. " " .. bi.text_func())
    -- 4.10.35 (review of 4.10.34, D3): the open list follows a change of level
    local list = m.sub_item_table_func()
    local tm = { item_table = list }
    local function hasBook()
        for _, it in ipairs(list) do
            if it.text_func and it.sub_item_table and it.text_func():find("Questo libro", 1, true) then return true end
        end
        return false
    end
    check("menu: open list at Media has «Questo libro»", hasBook())
    list[1].callback(tm)
    check("menu: Spenta chosen with the list open: «Questo libro» goes at once", not hasBook() and #list == 5, tostring(#list))
    list[3].callback(tm)
    check("menu: Media chosen with the list open: «Questo libro» comes back", hasBook() and #list == 6
        and list[6].text == "Consiglio: la luce frontale", tostring(#list))
    plugin.ui.paging = nil
    check("menu: a book without pages (EPUB): no «Questo libro»", bookItem() == nil)
    plugin.ui.paging, plugin.ui.doc_settings, plugin.ui.dialog, plugin.ui.document = pg0, ds0, dlg1, doc1
    Settings.save("color_fix", nil)
end

print("== Ribbon bookmark")
local dg = ui.view.dogear
check("dog-ear replaced by the ribbon icon", dg.icon._abx_ribbon == true and dg.vgroup[2] == dg.icon and dg.icon.file:find("ribbon.svg", 1, true) ~= nil)

print("== Header on chapter opener")
do
    local painted2 = false
    local TW = require("ui/widget/textwidget")
    TW.getSize = function() return { w = 300, h = 24 } end
    TW.paintTo = function() painted2 = true end
    ui.view.state.page = 1
    hdr:paintTo({}, 0, 0)
    check("header hidden on the first page of a chapter", not painted2)
    ui.view.state.page = 45
    hdr:paintTo({}, 0, 0)
    check("header shown on the other pages", painted2)
end

print("== Footer text")
check("default footer = iOS, only the page number (the controls show pages left and X di Y: no repetition)",
    ui._footer_funcs[1]() == "45", tostring(ui._footer_funcs[1]()))
Settings.save("feature_center_controls", false)
check("without the tap-in-the-middle controls the full line stays the default", (ui._footer_funcs[1]() or ""):find("45 di 312", 1, true) ~= nil)
Settings.save("feature_center_controls", nil)
Settings.save("footer_style", "full")
local txt = ui._footer_funcs[1]()
check("footer: pages to the end of the chapter + page (no minutes)", txt == "7 pagine alla fine del capitolo  \u{00B7}  45 di 312", txt)
ui.statistics = nil
txt = ui._footer_funcs[1]()
check("footer: same text without reading statistics", txt == "7 pagine alla fine del capitolo  \u{00B7}  45 di 312", txt)
ui.toc.getChapterPagesLeft = function() return 0 end
check("footer: last page of the chapter", ui._footer_funcs[1]():find("Ultima pagina del capitolo", 1, true) == 1)
do -- review LM-ui B1 (4.10.21): without a ToC the number is the book's, and the line says so
    local saved_tl = ui.document.getTotalPagesLeft
    ui.document.getTotalPagesLeft = function() return 30 end
    ui.toc.getChapterPagesLeft = function() return nil end
    local t = ui._footer_funcs[1]() or ""
    check("B1: no ToC -> «30 pagine alla fine del libro»", t:find("30 pagine alla fine del libro", 1, true) == 1, t)
    ui.toc.getChapterPagesLeft = function() error("toc broken") end
    t = ui._footer_funcs[1]() or ""
    check("B1: a ToC that errors -> the book's pages, no error", t:find("30 pagine alla fine del libro", 1, true) == 1, t)
    ui.document.getTotalPagesLeft = function() return 0 end
    ui.toc.getChapterPagesLeft = function() return nil end
    t = ui._footer_funcs[1]() or ""
    check("B1: no ToC, last page -> «Ultima pagina del libro»", t:find("Ultima pagina del libro", 1, true) == 1, t)
    ui.document.getTotalPagesLeft = saved_tl
    local Fo = require("librimela/footer")
    check("B1: the unused export is gone, one shared count", Fo.chapterPagesLeftText == nil and type(Fo.pagesLeft) == "function")
end
ui.toc.getChapterPagesLeft = function() return 7 end
ui.statistics = { settings = { is_enabled = true }, avg_time = 60 }
Settings.save("footer_style", "page")
txt = ui._footer_funcs[1]()
check("footer style iOS: only the page number", txt == "45", txt)
Settings.save("footer_style", "full")
check("footer style back to the full line", ui._footer_funcs[1]():find("45 di 312", 1, true) ~= nil)
Settings.save("footer_style", nil)
do
    local Footer = require("librimela/footer")
    local Themes = require("librimela/themes")
    local saved_theme = Settings.read("theme")
    Settings.save("theme", "scuro")
    check("status bar text light on the dark Scuro page", Footer.textColor(ui) == Footer.TEXT_COLOR_ON_DARK)
    Settings.save("theme", "originale")
    check("status bar text dark grey on a white page", Footer.textColor(ui) == Footer.TEXT_COLOR)
    Settings.save("theme", saved_theme)
    local _ = Themes
end

-- 4.10.32 (review of 4.10.31, M7): opening a book frees the covers kept for the screens
do
    local Data = require("librimela/standalone/data")
    local freed = 0
    local function kept() return { free = function() freed = freed + 1 end, copy = function() end } end
    Data._images = { { key = "a", bb = kept(), bytes = 10 }, { key = "b", bb = kept(), bytes = 10 }, { key = "c", bb = false, bytes = 0 } }
    plugin:onReaderReady()
    check("guard: R5: onReaderReady frees the provider covers kept for the screens", freed == 2 and #Data._images == 0, freed .. " " .. #Data._images)
end

print("== Selection menu")
plugin:onReaderReady()
local b = ui.highlight._highlight_buttons
local keys = {}
for k, v in pairs(b) do assert(type(v) == "function", "non-function in buttons: " .. k); table.insert(keys, k) end
table.sort(keys)
check("iOS 26 order: Evidenzia, Nota, Traduci, Dizionario (Cerca), Copia",
    keys[1] == "01_highlight" and keys[2] == "02_add_note" and keys[3] == "03_translate" and keys[4] == "04_dictionary" and keys[5] == "05_copy",
    table.concat(keys, ","))
check("third-party buttons untouched", b["12_generate_qr_code"] ~= nil)
check("same number of buttons (13)", #keys == 13, #keys)
plugin:onReaderReady()
local n2 = 0; for _ in pairs(b) do n2 = n2 + 1 end
check("reorder is idempotent", n2 == 13)

-- find a tappable piece of a widget tree by its name
local function findTap(w, name, seen)
    if type(w) ~= "table" then return nil end
    seen = seen or {}
    if seen[w] then return nil end
    seen[w] = true
    if w.name == name and w.callback then return w end
    for _, c in ipairs(w) do local r = findTap(c, name, seen) if r then return r end end
    for _, k in ipairs({ "top", "bottom", "menu", "frame" }) do
        if rawget(w, k) then local r = findTap(w[k], name, seen) if r then return r end end
    end
    return nil
end

print("== Theme selection")
calls = {}
plugin:onABXSetTheme("night") -- 2.x id (gestures): the night look
check("2.x 'night' = night look, theme kept", G_reader_settings:isTrue("night_mode") and Screen.night_mode and Themes.currentId() == "rilassante")
check("theme change re-renders once (updateCssText)", called("updateCssText true"))
check("pre-inverted background sent", called("setBackgroundColor E3E3E3"))
check("full refresh after theme change", called("setDirty full"))
calls = {}
plugin:onABXSetTheme("stampato")
check("picking a theme at night keeps the night look", Screen.night_mode and Themes.currentId() == "stampato" and called("setBackgroundColor DCDCDC"))
calls = {}
Themes.setAppearance(plugin, false)
check("☀: night mode off, Stampato day page", not Screen.night_mode and called("setBackgroundColor EBEBEB"))
check("a theme font not installed is not forced", not called("event SetFont Source Serif 4"))
calls = {}
plugin:onABXSetTheme("nitido")
check("Nitido adds font weight", called("event SetFontBaseWeight 0.5"))
calls = {}
plugin:onABXSetTheme("originale")
check("leaving Nitido removes the weight", called("event SetFontBaseWeight 0"))
calls = {}
plugin:onABXCycleTheme()
check("cycle theme moves to the next panel theme", Themes.currentId() == "scuro", Themes.currentId())
check("Scuro by day: dark neutral page without night mode", not Screen.night_mode and called("setBackgroundColor 3A3A3A"))
-- review LM-core M1 (4.10.18): with LibriMela off a theme gesture or menu changes nothing
do
    Settings.save("enabled", false)
    local before, warmth = Themes.currentId(), fake_powerd and fake_powerd.warmth
    calls = {}
    plugin:onABXSetTheme("nitido")
    plugin:onABXCycleTheme()
    Themes.select(plugin, "rilassante")
    check("M1: LibriMela off -> no theme, font, weight or warmth change", Themes.currentId() == before
        and not called("event Set") and not called("setBackgroundColor")
        and (fake_powerd == nil or fake_powerd.warmth == warmth), table.concat(calls, ", "))
    check("M1: LibriMela off -> the gesture says so", called("LibriMela è disattivato"), table.concat(calls, ", "))
    -- 4.10.20 (review of block A): the «Tema di lettura» menu is greyed out while off
    local items = {}
    plugin:addToMainMenu(items)
    local theme_item
    for _, it in ipairs(items.librimela.sub_item_table_func()) do
        if it.text == "Tema di lettura" then theme_item = it end
    end
    check("M1: LibriMela off -> «Tema di lettura» greyed out", theme_item and type(theme_item.enabled_func) == "function"
        and theme_item.enabled_func() == false)
    Settings.save("enabled", true)
    check("M1: LibriMela on -> «Tema di lettura» usable", theme_item and theme_item.enabled_func and theme_item.enabled_func() == true)
end
-- Rilassante = warm front light + Literata; the user's warmth is saved and given back
fake_powerd.warmth = 20
Settings.save("warmth_before_sepia", nil)
plugin:onABXSetTheme("originale")
ui.font.font_face, ui.document.configurable.embedded_fonts = "Charis SIL", 1
calls = {}
plugin:onABXSetTheme("rilassante")
check("Rilassante: warm light (level 3 = 65), white page, Literata", fake_powerd.warmth == 65 and called("setBackgroundColor FFFFFF")
    and called("event SetFont Literata") and called("event ToggleEmbeddedFonts false"))
require("librimela/themes").setSepiaLevel(plugin, 5)
check("warmth level 5 = 95, no re-render", fake_powerd.warmth == 95)
plugin:onABXSetTheme("originale")
check("leaving Rilassante gives the previous warmth back", fake_powerd.warmth == 20 and Settings.read("warmth_before_sepia") == nil)
require("librimela/themes").setSepiaLevel(plugin, 3)
plugin:onABXSetTheme("rilassante")
-- 4.10.15 (LM-core M2): «Rilassante regola la luce calda» switched off afterwards
do
    local Th = require("librimela/themes")
    check("Rilassante again: warm light, the user's 20 saved", fake_powerd.warmth == 65 and Settings.read("warmth_before_sepia") == 20)
    Settings.save("sepia_warm_light", false)
    plugin:onABXSetTheme("originale")
    check("switch off, then another theme: the user's warmth comes back", fake_powerd.warmth == 20
        and Settings.read("warmth_before_sepia") == nil, tostring(fake_powerd.warmth))
    Settings.save("sepia_warm_light", nil)
    plugin:onABXSetTheme("rilassante")
    check("setWarmLight exists", type(Th.setWarmLight) == "function")
    if type(Th.setWarmLight) == "function" then
        Th.setWarmLight(false)
        check("switching it off while in Rilassante gives the warmth back at once", fake_powerd.warmth == 20
            and Settings.read("warmth_before_sepia") == nil and not Settings.isOn("sepia_warm_light"))
        Th.setWarmLight(true)
        check("switching it on again while in Rilassante: warm light", fake_powerd.warmth == 65
            and Settings.read("warmth_before_sepia") == 20 and Settings.isOn("sepia_warm_light"))
    end
end

print("== Manual night toggle follows")
calls = {}
plugin:onToggleNightMode()
runTicks()
check("manual toggle schedules a refresh", called("updateCssText true"))

print("== Temi e impostazioni (iOS 26 sheet)")
local Panel = require("librimela/panel")
require("librimela/ui").path = PLUGIN
local ok, perr = pcall(function() return Panel:new{ plugin = plugin } end)
check("panel builds in day mode", ok, perr)
Screen.night_mode = true
ok, perr = pcall(function() return Panel:new{ plugin = plugin } end)
check("panel builds in night mode", ok, perr)
Screen.night_mode = false
local panel = Panel:new{ plugin = plugin }
local missing = {}
for _, n in ipairs({ "close", "size_down", "size_up", "day", "night", "brightness", "warmth", "personalize",
                     "theme_originale", "theme_scuro", "theme_stampato", "theme_nitido", "theme_rilassante", "theme_focalizzato" }) do
    if not findTap(panel, n) then table.insert(missing, n) end
end
check("sheet: ✕, A|A, ☀|☾, light, warmth, 6 themes, Personalizza", #missing == 0, table.concat(missing, ","))
calls = {}
findTap(panel, "size_up").callback()
check("A (big) -> ChangeSize +1", called("event ChangeSize 1"))
findTap(panel, "theme_nitido").callback(); runTicks()
check("theme tile selects the theme and rebuilds", Themes.currentId() == "nitido")
findTap(panel, "night").callback(); runTicks()
check("☾ -> night look", Screen.night_mode)
findTap(panel, "day").callback(); runTicks()
check("☀ -> day look", not Screen.night_mode)
calls = {}
findTap(panel, "brightness_more").callback()
check("light + -> powerd:setIntensity (native frontlight)", called("setIntensity 13"))
findTap(panel, "theme_rilassante").callback(); runTicks()
calls = {}
findTap(panel, "warmth_more").callback()
check("warmth + -> setWarmth, remembered for Rilassante", called("setWarmth") and Settings.read("warm_value") ~= nil)
fake_powerd.warmth = 20; panel:rebuild(); calls = {}
findTap(panel, "warmth_more").callback()
check("warmth moves one native step of 25 (Colorsoft 0-24): 20 % = 5 -> 6 = 25 %, stored on the 0-100 scale",
    called("setWarmth 25") and Settings.read("warm_value") == 25, tostring(fake_powerd.warmth))
do -- every one of the 25 native levels can be reached with + (the old step of 5 skipped some)
    local seen = {}
    fake_powerd.warmth = 0; panel:rebuild()
    for _ = 1, 30 do
        seen[fake_powerd:toNativeWarmth(fake_powerd.warmth)] = true
        findTap(panel, "warmth_more").callback()
    end
    local n = 0
    for lvl = 0, 24 do if seen[lvl] then n = n + 1 end end
    check("warmth: all 25 native levels reachable, stops at the maximum", n == 25 and fake_powerd.warmth == 100, n .. " " .. fake_powerd.warmth)
end
calls = {}
fake_powerd.intensity = 1; panel:rebuild()
findTap(panel, "brightness_less").callback()
check("light at the minimum: setIntensity 0 (off) + resume state remembered, like KOReader's dialog",
    called("setIntensity 0") and called("updateResumeFrontlightState") and fake_powerd.intensity == 0)
calls = {}
findTap(panel, "brightness_less").callback()
check("light already at 0: nothing more to do", not called("setIntensity"))
do -- a tap on the track sets the value where the finger is
    local track = findTap(panel, "brightness")
    track.dimen = { x = 100, y = 0, w = 400, h = 40 }
    calls = {}
    track.callback({ pos = { x = 100 + 300, y = 10 } }, track)
    local tw = track[1] and track[1].dimen and track[1].dimen.w
    check("tap on the brightness track sets that level", called("setIntensity") and fake_powerd.intensity > 0, tostring(fake_powerd.intensity) .. " tw=" .. tostring(tw))
end
do -- dragging the knob: the value follows where the finger lifts
    local function track()
        local t = findTap(panel, "brightness")
        t.dimen = { x = 100, y = 0, w = 400, h = 40 }
        return t
    end
    local t = track()
    check("the slider track listens to swipe, slow drag and press-and-drag",
        t.ges_events.SlideSwipe and t.ges_events.SlidePan and t.ges_events.SlideHold and true or false)
    calls = {}
    local ok = t:onSlideSwipe(nil, { pos = { x = 150, y = 10 }, end_pos = { x = 100 + 5000, y = 14 }, direction = "east" })
    check("quick drag to the right end = maximum light", ok == true and called("setIntensity 24") and fake_powerd.intensity == 24, tostring(fake_powerd.intensity))
    t = track(); calls = {}
    ok = t:onSlideSwipe(nil, { pos = { x = 450, y = 10 }, end_pos = { x = 100, y = 12 }, direction = "west" })
    check("quick drag to the left end = light off", ok == true and called("setIntensity 0"), tostring(fake_powerd.intensity))
    t = track(); calls = {}
    ok = t:onSlideSwipe(nil, { pos = { x = 300, y = 10 }, end_pos = { x = 310, y = 300 }, direction = "south" })
    check("vertical swipe on the slider is left to the page (scrolling)", ok == false and not called("setIntensity"))
    t = track(); calls = {}
    t:onSlidePan(nil, { pos = { x = 100 + 300 } })
    local mid = fake_powerd.intensity
    check("slow drag released inside the track = a level in between", called("setIntensity") and mid > 0 and mid < 24, tostring(mid))
    t = track(); calls = {}
    t:onSlideHold(nil, { pos = { x = 100 + 100 } })
    check("press-and-drag released further left = lower light", called("setIntensity") and fake_powerd.intensity > 0 and fake_powerd.intensity < mid, tostring(fake_powerd.intensity))
end
fake_powerd.intensity, fake_powerd.warmth = 12, 20
Settings.save("warm_value", nil)
shown = {}
findTap(panel, "personalize").callback()
check("Personalizza opens the customisation page", shown[#shown] and shown[#shown].theme_id == "rilassante")

print("== Personalizza tema")
do
    local P = require("librimela/personalize")
    local pz = shown[#shown]
    check("starts from the book's line spacing, theme not bold", pz.s.line == 115 and pz.s.bold == false and pz.s.custom == false)
    check("sliders hidden until 'Personalizza' is on", findTap(pz, "slider_line_more") == nil)
    findTap(pz, "custom").callback()
    pz = pz -- rebuilt in place
    check("'Personalizza' on: four sliders", findTap(pz, "slider_line_more") and findTap(pz, "slider_chars_more") and findTap(pz, "slider_words_more") and findTap(pz, "slider_margins_more"))
    -- LM-064b: 0 % is the origin of the spacing and margin sliders (fill from 0, tick at 0)
    local UIx = require("librimela/ui")
    check("LM-064b: chars, words, margins have their origin at 0", P.SLIDERS[2].origin == 0 and P.SLIDERS[3].origin == 0
        and P.SLIDERS[4].origin == 0 and P.SLIDERS[1].origin == nil)
    check("LM-064b: origin x on the track, none at the ends", UIx.sliderOriginX(300, -50, 100, 0) == 100
        and UIx.sliderOriginX(300, 0, 100, 0) == nil and UIx.sliderOriginX(300, 0, 100, nil) == nil)
    local fx, fw = UIx.sliderFill(300, -50, 100, 0, 0, 8)
    check("LM-064b: value at the origin = a stub centred on the tick", fw == 8 and fx == 96)
    fx, fw = UIx.sliderFill(300, -50, 100, 50, 0, 8)
    check("LM-064b: positive value fills from the origin to the right", fx == 100 and fw == 100)
    fx, fw = UIx.sliderFill(300, -50, 100, -50, 0, 8)
    check("LM-064b: negative value fills from the value to the origin", fx == 0 and fw == 100)
    fx, fw = UIx.sliderFill(300, 0, 100, 50, nil, 8)
    check("slider without origin fills from the start", fx == 0 and fw == 150)
    findTap(pz, "slider_line_more").callback()
    findTap(pz, "slider_chars_more").callback()
    findTap(pz, "slider_words_more").callback()
    findTap(pz, "slider_margins_more").callback()
    findTap(pz, "bold").callback()
    findTap(pz, "columns").callback()
    findTap(pz, "justify").callback()
    check("values follow the controls", pz.s.line == 120 and pz.s.chars == 5 and pz.s.words == 10 and pz.s.margins == 10
        and pz.s.bold == true and pz.s.columns == 1 and pz.s.justify == false)
    findTap(pz, "font").callback()
    local sheet = pz.font_sheet
    findTap(sheet, "font_Charis SIL").callback()
    check("Font › lists installed fonts; pick Charis SIL", pz.s.font == "Charis SIL")
    calls = {}
    findTap(pz, "done").callback()
    local c = Themes.custom("rilassante")
    check("✓ saves for this theme only", c.custom and c.line == 120 and c.font == "Charis SIL" and c.bold == true and not Themes.isCustomized("stampato"))
    check("✓ applies once: font, weight, line, margins, word spacing, columns, CSS", called("event SetFont Charis SIL") and called("event SetFontBaseWeight")
        and called("event SetLineSpace 120") and called("event SetPageHorizMargins") and called("event SetWordSpacing") and called("event SetVisiblePages 1")
        and called("updateCssText true"))
    check("margins +10 % of 40 = 44", ui.document.configurable.h_page_margins[1] == 44)
    check("CSS: letter spacing 5 % and left aligned text", Themes.css():find("letter-spacing: 0.050em", 1, true) and Themes.css():find("text-align: left", 1, true))
    check("tile marked with *", Themes.isCustomized("rilassante"))
    check("nothing changed = nothing stored", next(P.diff("nitido", P.state(ui, "nitido"))) == nil)
    shown = {}
    plugin:onABXShowPanel()
    findTap(shown[#shown], "personalize").callback()
    local cfgp = ui.document.configurable
    check("before Ripristina: the customised layout is in the book", cfgp.line_spacing == 120 and cfgp.h_page_margins[1] == 44
        and cfgp.visible_pages == 1 and cfgp.word_spacing[1] == 110)
    calls = {}
    findTap(shown[#shown], "reset").callback()
    check("Ripristina tema clears the customisation", not Themes.isCustomized("rilassante"))
    -- 4.10.15 (LM-core M3): every option goes back to the book's own value, not only
    -- the CSS ones (letter spacing, alignment)
    check("Ripristina tema: line spacing, margins, word spacing and columns back to the book's own",
        cfgp.line_spacing == 115 and cfgp.h_page_margins[1] == 30 and cfgp.h_page_margins[2] == 30
        and cfgp.word_spacing[1] == 100 and cfgp.word_spacing[2] == 90 and cfgp.visible_pages == 2,
        string.format("%s %s %s %s", tostring(cfgp.line_spacing), tostring(cfgp.h_page_margins[1]),
            tostring(cfgp.word_spacing[1]), tostring(cfgp.visible_pages)))
    check("Ripristina tema: nothing left to restore in the book", ui.doc_settings:readSetting("abx_layout_before") == nil)
    -- 4.10.15 review (M2): a value the user changes by hand after the theme wins; only
    -- the values still as LibriMela set them go back
    local L = { layout = { line = 120, margins = 10, words = 10, columns = 1 } }
    local ds = ui.doc_settings
    Themes.applyTypography(ui, L)
    check("layout kept once: the book's own values", ds:readSetting("abx_layout_before").line_spacing == 115)
    Themes.applyTypography(ui, L)
    check("B1: a second ✓ leaves the book's own values as they were",
        ds:readSetting("abx_layout_before").line_spacing == 115 and ds:readSetting("abx_layout_before").h_page_margins[1] == 30)
    cfgp.line_spacing = 130; cfgp.h_page_margins = { 60, 60 }      -- the user, from KOReader's bottom menu
    Themes.applyTypography(ui, {})
    check("M2: Ripristina tema keeps line spacing and margins changed by hand after the theme",
        cfgp.line_spacing == 130 and cfgp.h_page_margins[1] == 60,
        tostring(cfgp.line_spacing) .. " " .. tostring(cfgp.h_page_margins[1]))
    check("M2: ...and puts back the values still as the theme set them",
        cfgp.word_spacing[1] == 100 and cfgp.visible_pages == 2)
    check("M2: nothing left in the book", ds:readSetting("abx_layout_before") == nil and ds:readSetting("abx_layout_applied") == nil)
    Themes.applyTypography(ui, L)
    cfgp.line_spacing = 140
    Themes.applyTypography(ui, L)
    Themes.applyTypography(ui, {})
    check("M2: changed by hand, then the theme again: Ripristina goes back to the hand value",
        cfgp.line_spacing == 140, tostring(cfgp.line_spacing))
    check("M2: columns left on Automatico are not kept nor sent back", (function()
        Themes.applyTypography(ui, { layout = { line = 120 } })
        local b = ds:readSetting("abx_layout_before")
        cfgp.visible_pages = 1
        Themes.applyTypography(ui, {})
        return b.visible_pages == nil and cfgp.visible_pages == 1
    end)())
    cfgp.visible_pages = 2
    -- B1: Ripristina tema done in another book: this book gets its layout back when it opens
    Themes.applyTypography(ui, L)
    Themes.setCustom("rilassante", nil)
    Themes.syncWeight(ui)
    check("B1: book reopened after Ripristina in another book: its own layout back",
        cfgp.line_spacing == 140 and cfgp.visible_pages == 2 and ds:readSetting("abx_layout_before") == nil,
        tostring(cfgp.line_spacing) .. " " .. tostring(cfgp.visible_pages))
    Themes.setCustom("rilassante", nil)
end

print("== Personalizza and themes: what the book keeps (L2, L3, L9, L10, L14)")
do
    local P = require("librimela/personalize")
    local cfg, ds = ui.document.configurable, ui.doc_settings
    local saved_theme = Settings.read("theme")
    Settings.save("theme", "originale")
    -- L2: Colonne and Giustifica are saved only with «Personalizza» on
    for _, name in ipairs({ "columns", "justify" }) do
        local pz = P:new{ plugin = plugin, theme_id = "originale" }
        findTap(pz, name).callback()
        local d = P.diff("originale", pz.s)
        check("L2: «" .. name .. "» tapped with Personalizza off: on, and saved", pz.s.custom == true and d.custom == true
            and (name == "columns" and d.columns == 1 or d.justify == false), tostring(pz.s.custom))
    end
    do -- the margins and spacing of the book are not touched by a tap on the other two
        local pz = P:new{ plugin = plugin, theme_id = "originale" }
        findTap(pz, "justify").callback()
        local d = P.diff("originale", pz.s)
        check("L2: the sliders nobody moved are not saved", d.line == nil and d.chars == nil and d.words == nil and d.margins == nil,
            tostring(d.line) .. " " .. tostring(d.margins))
        pz.s.words, pz.s.unset.words = 20, nil -- as the slider does
        d = P.diff("originale", pz.s)
        check("L2: only the one moved", d.words == 20 and d.margins == nil)
        Themes.setCustom("originale", d)
        d = P.diff("originale", P.state(ui, "originale"))
        check("L2: the same after closing and opening the page", d.words == 20 and d.margins == nil and d.line == nil)
        Themes.setCustom("originale", nil)
        pz = P:new{ plugin = plugin, theme_id = "originale" }
        findTap(pz, "custom").callback()
        d = P.diff("originale", pz.s)
        check("guard: L2: «Personalizza» switched on by hand saves what it shows", tonumber(d.line) and d.margins == 0 and d.words == 0)
    end
    do -- the sliders that appear above: the page scrolls with them
        local pz = P:new{ plugin = plugin, theme_id = "originale" }
        pz._options_h = (pz._options_h or 0) - 100
        pz._follow = true
        pz:init()
        check("L2: the row tapped stays where it was", pz._scroll_y == 100 and pz._follow == nil, tostring(pz._scroll_y))
    end

    -- L3: from 2 columns to «Automatico», the layout still on
    cfg.line_spacing, cfg.h_page_margins, cfg.word_spacing, cfg.visible_pages = 115, { 30, 30 }, { 100, 90 }, 1
    Themes.applyTypography(ui, { layout = { line = 120, columns = 2 } })
    check("guard: L3: two columns set", cfg.visible_pages == 2 and ds:readSetting("abx_layout_before").visible_pages == 1)
    Themes.applyTypography(ui, { layout = { line = 120 } })
    check("L3: «Automatico» gives the book its own columns back, the rest stays", cfg.visible_pages == 1 and cfg.line_spacing == 120,
        tostring(cfg.visible_pages))
    check("L3: the columns are forgotten, the line spacing is not", ds:readSetting("abx_layout_before") and ds:readSetting("abx_layout_before").visible_pages == nil
        and ds:readSetting("abx_layout_applied").visible_pages == nil and ds:readSetting("abx_layout_before").line_spacing == 115)
    Themes.applyTypography(ui, { layout = { line = 120, columns = 2 } })
    cfg.visible_pages = 1; cfg.line_spacing = 135                    -- the user, by hand
    Themes.applyTypography(ui, { layout = { columns = 2 } })
    check("L3: a value changed by hand is not taken back", cfg.line_spacing == 135 and cfg.visible_pages == 2)
    Themes.applyTypography(ui, {})
    check("guard: L3: no layout: nothing left in the book", cfg.visible_pages == 1 and ds:readSetting("abx_layout_before") == nil)

    -- L9: the weight and the layout do not stay with the themes off
    cfg.line_spacing, cfg.font_base_weight = 115, 0
    Settings.save("theme", "nitido")
    Themes.setCustom("nitido", { custom = true, line = 150 })
    Themes.applyTypography(ui, Themes.current())
    check("guard: L9: Nitido with a layout: bold and 150 %", cfg.font_base_weight == 0.5 and cfg.line_spacing == 150)
    local spare = {}
    for _, it in ipairs(plugin:spareMenu()) do spare[it.text] = it end
    spare["Temi di lettura"].callback()
    check("L9: themes switched off: the book's own weight and spacing at once", cfg.font_base_weight == 0 and cfg.line_spacing == 115
        and ds:readSetting("abx_weight_added") == nil and ds:readSetting("abx_layout_before") == nil,
        tostring(cfg.font_base_weight) .. " " .. tostring(cfg.line_spacing))
    spare["Temi di lettura"].callback()
    check("L9: switched on again: the theme's weight and layout are back", cfg.font_base_weight == 0.5 and cfg.line_spacing == 150)
    spare["LibriMela attivo"].callback()
    check("L9: LibriMela switched off: given back too", cfg.font_base_weight == 0 and cfg.line_spacing == 115
        and not Settings.isOn("enabled"))
    spare["LibriMela attivo"].callback()
    check("guard: L9: LibriMela on again: Nitido", cfg.font_base_weight == 0.5 and cfg.line_spacing == 150 and Settings.isOn("enabled"))
    Settings.save("enabled", false) -- switched off in another book: this one opens later
    plugin:onReaderReady()
    check("L9: a book opened with LibriMela off gets its own weight and layout back", cfg.font_base_weight == 0
        and cfg.line_spacing == 115, tostring(cfg.font_base_weight) .. " " .. tostring(cfg.line_spacing))
    Settings.save("enabled", true)
    Themes.syncWeight(ui)
    check("guard: L9: bold again at open", cfg.font_base_weight == 0.5)
    check("L9: ...and the layout it had is back too", cfg.line_spacing == 150 and ds:readSetting("librimela_layout_off") == nil,
        tostring(cfg.line_spacing))
    Themes.applyTypography(ui, {})
    cfg.line_spacing = 115
    spare["Temi di lettura"].callback()
    spare["Temi di lettura"].callback()
    check("L9: off and on in a book that never had the theme's layout: its own stays", cfg.line_spacing == 115
        and ds:readSetting("abx_layout_before") == nil, tostring(cfg.line_spacing))
    Themes.syncWeight(ui)
    cfg.font_base_weight = 1 -- the user, from KOReader's bottom menu
    Settings.save("theme", "originale")
    Themes.syncWeight(ui)
    check("L9: a weight changed by hand under a bold theme is not lowered", cfg.font_base_weight == 1
        and ds:readSetting("abx_weight_added") == nil, tostring(cfg.font_base_weight))
    ds:saveSetting("abx_weight_added", 0.5) -- a book left bold by an older version: no value kept
    Themes.syncWeight(ui)
    check("guard: L9: a book of an older version: 0.5 taken off, as before", cfg.font_base_weight == 0.5)
    cfg.font_base_weight = 0
    Themes.setCustom("nitido", nil)

    -- L10: a theme chosen with «Temi di lettura» off changes nothing, and says so
    Settings.save("feature_themes", false)
    calls = {}
    plugin:onABXSetTheme("nitido")
    plugin:onABXCycleTheme()
    check("L10: themes off -> no theme, weight or font change", Themes.currentId() == "originale" and not called("event Set"),
        table.concat(calls, ", "))
    check("L10: ...the user is told, and no «Tema: …»", called("show I temi di lettura sono spenti.") and not called("show Tema:"))
    Themes.saveCustom(plugin, "originale", { custom = true, line = 160 })
    check("L10: Personalizza saved with the themes off: not sent to the book", cfg.line_spacing == 115
        and Themes.custom("originale").line == 160)
    Themes.setCustom("originale", nil)
    Settings.save("feature_themes", nil)

    -- L14: a theme with everything lays the book out once, with nothing new not at all
    local LAYOUT = { SetFont = true, ToggleEmbeddedFonts = true, SetFontBaseWeight = true, SetLineSpace = true,
        SetPageHorizMargins = true, SetWordSpacing = true, SetVisiblePages = true }
    local function layouts()
        local depth, n = 0, 0
        for _, c in ipairs(calls) do
            local name = c:match("^event (%S+)")
            if name == "BatchedUpdate" then depth = depth + 1
            elseif name == "BatchedUpdateDone" then
                depth = depth - 1
                if depth == 0 then n = n + 1 end
            elseif name and LAYOUT[name] and depth == 0 then n = n + 1 end
        end
        return n, depth
    end
    ui.font.font_face, cfg.embedded_fonts = "Charis SIL", 1
    local all = { font = "Literata", bold = true, layout = { line = 130, margins = 10, words = 10, columns = 2 } }
    calls = {}
    Themes.applyTypography(ui, all)
    local n, depth = layouts()
    check("L14: font, weight and layout of a theme: one layout of the book (was 7)", n == 1 and depth == 0
        and cfg.line_spacing == 130 and cfg.visible_pages == 2 and cfg.font_base_weight == 0.5, "layouts=" .. n)
    calls = {}
    Themes.applyTypography(ui, all)
    n = layouts()
    check("L14: the same theme again: nothing to lay out", n == 0, "layouts=" .. n)
    local UIM = require("ui/uimanager")
    local set_silent, was = UIM.setSilentMode, UIM.silent_mode
    UIM.setSilentMode = function(this, v) this.silent_mode = v or nil end
    UIM.silent_mode = true -- a gesture with several actions
    Themes.applyTypography(ui, { font = "Literata", bold = true, layout = { line = 135 } })
    check("L14: inside a silent gesture KOReader stays silent", UIM.silent_mode == true)
    UIM.silent_mode = nil
    Themes.applyTypography(ui, all)
    check("guard: L14: elsewhere the silence ends", UIM.silent_mode == nil)
    UIM.setSilentMode, UIM.silent_mode = set_silent, was
    local he = ui.handleEvent
    ui.handleEvent = function(self, ev)
        if ev.name == "SetVisiblePages" then error("boom") end
        return he(self, ev)
    end
    calls = {}
    local okA = pcall(Themes.applyTypography, ui, {})
    ui.handleEvent = he
    n, depth = layouts()
    check("L14: a value that fails: the batch is closed all the same", okA and depth == 0 and n == 1, tostring(depth))
    ds:delSetting("abx_layout_before"); ds:delSetting("abx_layout_applied")
    ds:delSetting("abx_weight_added"); ds:delSetting("abx_weight_applied")
    cfg.line_spacing, cfg.h_page_margins, cfg.word_spacing, cfg.visible_pages = 140, { 60, 60 }, { 100, 90 }, 2
    cfg.font_base_weight = 0
    ui.font.font_face = "Literata"
    Settings.save("theme", saved_theme)
end

print("== Book menu quick row: «Home» always goes to the Home (4.10.16, group 4, item 7)")
do
    local RT = require("librimela/reader_tab")
    local Router = require("librimela/standalone/router")
    local saved_std, saved_ret = Router.isStandalone, Router.state.return_to
    Router.isStandalone = function() return true end
    Router.state.return_to = "library"
    local icon, label = RT.actionLook("home")
    check("G4-7: book opened from the Libreria -> the row still says «Home» with the house icon",
        icon == "home" and label == "Home", tostring(icon) .. " " .. tostring(label))
    Router.state.return_to = "home"
    icon, label = RT.actionLook("home")
    check("G4-7: book opened from the Home -> «Home»", icon == "home" and label == "Home")
    local fh = io.open(PLUGIN .. "/librimela/reader_tab.lua", "r"); local src = fh:read("*a"); fh:close()
    check("G4-7: the «Home» action marks the Home as the screen to show after the book",
        src:find('if id == "home" then', 1, true) ~= nil and src:find('markGoHome()', 1, true) ~= nil)
    Router.isStandalone, Router.state.return_to = saved_std, saved_ret
    -- review LM-ui M1 (4.10.19): the drawer's cover cache frees what it replaces and,
    -- when the menu closes, what it still holds
    check("M1: RT.coverCache exists", type(rawget(RT, "coverCache")) == "function")
    if type(rawget(RT, "coverCache")) == "function" then
        local freed, loads = {}, 0
        local function bb(name) return { name = name, free = function(b) freed[#freed + 1] = b.name end,
            copy = function(b) return { name = b.name .. "-copy" } end } end
        local closed_orig = 0
        local menu = { onCloseWidget = function() closed_orig = closed_orig + 1 end }
        local function load() loads = loads + 1; return bb("img" .. loads) end
        local c1 = RT.coverCache(menu, "/a.epub", 88, false, load)
        local c2 = RT.coverCache(menu, "/a.epub", 88, false, load)
        check("M1: same book, size and colour -> read once", c1 == c2 and loads == 1 and #freed == 0)
        RT.coverCache(menu, "/a.epub", 88, true, load)
        check("M1: colour changed -> the old image freed", loads == 2 and freed[1] == "img1", table.concat(freed, ","))
        menu:onCloseWidget()
        check("M1: menu closed -> the cached image freed, KOReader's own onCloseWidget still runs",
            freed[2] == "img2" and menu._lm_rt_cover == nil and closed_orig == 1, table.concat(freed, ","))
        RT.coverCache(menu, "/a.epub", 88, true, load)
        menu:onCloseWidget()
        check("M1: hook installed once", closed_orig == 2 and freed[3] == "img3")
    end
end

print("== Menu in basso: a tab taller than the room scrolls (4.10.16, group 4, item 10, LM-ui A2)")
do
    local h = io.open(PLUGIN .. "/librimela/config_panel.lua", "r"); local src = h:read("*a"); h:close()
    check("G4-10: options still taller than the room after the compact rows -> ScrollableContainer `room` high",
        src:find("if total > room then", 1, true) ~= nil
        and src:find("scrollablecontainer", 1, true) ~= nil
        and src:find("h = room }", 1, true) ~= nil)
    check("G4-10: the rows of a scrolling tab leave room for the scroll bar",
        src:find("optionRows(true, inner - sbw)", 1, true) ~= nil)
end

print("== Annotazioni: installed() tells the truth (review LM-core B1, 4.10.21)")
do
    local AN = require("librimela/annotations")
    local saved = AN._hooks
    AN._hooks = nil
    local r = AN.install({}) -- neither ReaderToc nor ReaderBookmark: nothing to hook
    check("B1: no hook installed -> install false, installed() false", r == false and AN.installed() == false)
    local native = function() return "native" end
    local Toc = { onShowToc = native }
    local r2 = AN.install({ Toc = Toc })
    check("B1: …a later try still runs and hooks what is there", r2 == true and AN.installed() == true
        and Toc.onShowToc ~= native)
    AN.uninstall()
    AN._hooks = saved
end

print("== Indice e annotazioni: KOReader's lists reopened from inside (4.10.15, LM-core A2)")
do
    local AN = require("librimela/annotations")
    local UIM = require("ui/uimanager")
    local saved_tick, saved_enabled, saved_open = UIM.nextTick, AN.enabled, AN.open
    local ticks = {}
    UIM.nextTick = function(_, f) ticks[#ticks + 1] = f end
    local function runTicks() local t = ticks; ticks = {}; for _, fn in ipairs(t) do fn() end end
    local opened, native = 0, 0
    AN.enabled = function() return true end
    AN.open = function() opened = opened + 1 return {} end
    -- KOReader's ReaderBookmark (v2026.07.2): the list's close_callback clears the filters
    -- (readerbookmark.lua:1075-1082); filter and «All» close it and call onShowBookmark()
    -- again (:931-946); the search from the main menu sets match_table first (:1544-1562)
    local BM = {}
    function BM:onShowBookmark()
        native = native + 1
        local bm_menu = {}
        bm_menu.close_callback = function() self.bookmark_menu = nil; self.match_table = nil end
        self.bookmark_menu = { bm_menu }
        return true
    end
    local wrapped = AN.wrap(BM.onShowBookmark, "bookmarks")
    local bm = setmetatable({ ui = {} }, { __index = BM })
    wrapped(bm)
    check("A2: Segnalibri -> LibriMela's screen", opened == 1 and native == 0)
    AN.native(nil, function() wrapped(bm) end)
    check("A2: ⋯ › Segnalibri di KOReader -> KOReader's list", native == 1 and opened == 1)
    bm.bookmark_menu[1].close_callback(); bm.match_table = { highlight = true }; wrapped(bm); runTicks()
    check("A2: a filter in KOReader's list reopens KOReader's list, filtered", native == 2 and opened == 1)
    bm.bookmark_menu[1].close_callback(); wrapped(bm); runTicks()
    check("A2: «All (reset filters)» reopens KOReader's list", native == 3 and opened == 1)
    bm.bookmark_menu[1].close_callback(); runTicks()
    wrapped(bm)
    check("A2: list closed, Segnalibri again -> LibriMela's screen, no filter left", opened == 2 and native == 3
        and bm.match_table == nil)
    bm.match_table = { search_str = "mare", highlight = true }
    wrapped(bm)
    check("A2: a search from KOReader's menu (filter set) -> KOReader's filtered list", native == 4 and opened == 2)
    bm.bookmark_menu[1].close_callback(); runTicks()
    -- ReaderToc: the search and «Show full ToC» (ReaderToc:searchToc, readertoc.lua:1048-1100)
    local TC = {}
    function TC:onShowToc()
        native = native + 1
        self.toc_menu = { close_callback = function() end }
        return true
    end
    local wtoc = AN.wrap(TC.onShowToc, "toc")
    local toc = setmetatable({ ui = {} }, { __index = TC })
    AN.native(nil, function() wtoc(toc) end)
    toc.toc_menu.close_callback(); toc.search_string = "cap"; wtoc(toc); runTicks()
    check("A2: ToC search inside KOReader's list -> KOReader's list", native == 6 and opened == 2)
    toc.toc_menu.close_callback(); toc.search_string = nil; wtoc(toc); runTicks()
    check("A2: «Show full ToC» -> KOReader's list", native == 7 and opened == 2)
    toc.toc_menu.close_callback(); runTicks()
    wtoc(toc)
    check("A2: ToC closed, Indice again -> LibriMela's screen", opened == 3 and native == 7)
    -- review M1: KOReader keeps search_string after the list closes (only «Show full ToC»
    -- and a new search change it, ReaderToc:searchToc): a search, a chapter tapped, then
    -- «Indice» must still open LibriMela's screen
    AN.native(nil, function() wtoc(toc) end)
    toc.toc_menu.close_callback(); toc.search_string = "cap"; wtoc(toc); runTicks()
    toc.toc_menu.close_callback(); runTicks()          -- a chapter tapped: search_string stays "cap"
    wtoc(toc)
    check("M1: after a search in KOReader's ToC, Indice -> LibriMela's screen", opened == 4 and native == 9,
        "opened=" .. opened .. " native=" .. native)
    UIM.nextTick, AN.enabled, AN.open = saved_tick, saved_enabled, saved_open
end

print("== Menus")
ok, perr = pcall(function()
    local items = {}
    plugin:addToMainMenu(items)
    local menu = items.librimela.sub_item_table_func()
    local function walk(list)
        for _, it in ipairs(list) do
            if it.sub_item_table_func then walk(it.sub_item_table_func()) end
            if it.sub_item_table then walk(it.sub_item_table) end
            if it.checked_func then it.checked_func() end
            if it.enabled_func then it.enabled_func() end
        end
    end
    walk(menu)
    return #menu
end)
check("reader menu tree builds", ok, perr)

print("== Profiles / footer preset / palette / gesture")
calls = {}
local Typo = require("librimela/typography")
Typo.applyProfile(plugin, Typo.profileById("classic"), true)
check("profile sends font + sizes", called("event SetFont Literata") and called("event SetFontSize 22") and called("event SetLineSpace 120"))
check("profile margins: one top+bottom event, configurable updated", called("event SetPageTopAndBottomMargin") and ui.document.configurable.t_page_margin == 45 and ui.document.configurable.b_page_margin == 20)
check("profile as default writes copt_* and Italian fallback", G_reader_settings:readSetting("copt_font_size") == 22 and G_reader_settings:readSetting("text_lang_fallback") == "it")
check("defaults snapshot taken before writing", Settings.read("backup_profile_default") ~= nil)
do -- review LM-core M6 (4.10.19): a profile re-lays the book out once
    -- ReaderRolling (koreader master, readerrolling.lua:970-1012): every layout event
    -- re-lays the book out, unless it comes between BatchedUpdate and
    -- BatchedUpdateDone; the last BatchedUpdateDone lays it out once.
    -- Before 4.10.19 the classic profile cost 6 layouts.
    local LAYOUT = { SetFont = true, SetFontSize = true, SetLineSpace = true, SetPageHorizMargins = true,
        SetPageTopAndBottomMargin = true, SetWordSpacing = true }
    local depth, layouts = 0, 0
    for _, c in ipairs(calls) do
        local name = c:match("^event (%S+)")
        if name == "BatchedUpdate" then depth = depth + 1
        elseif name == "BatchedUpdateDone" then
            depth = depth - 1
            if depth == 0 then layouts = layouts + 1 end
        elseif name and LAYOUT[name] and depth == 0 then layouts = layouts + 1 end
    end
    check("M6: the classic profile lays the book out once (was 6)", layouts == 1 and depth == 0, "layouts=" .. layouts)
    -- a value that fails: the batch is closed all the same, the user is told, no success message
    local saved_he = ui.handleEvent
    ui.handleEvent = function(self, ev)
        if ev.name == "SetLineSpace" then error("boom") end
        return saved_he(self, ev)
    end
    calls = {}
    Typo.applyProfile(plugin, Typo.profileById("classic"))
    ui.handleEvent = saved_he
    check("M6: a failing value -> batch closed, «non applicato», no «applicato.»",
        called("event BatchedUpdateDone") and called("show Profilo «Classico (predefinito)» non applicato.")
        and not called("show Profilo «Classico (predefinito)» applicato."))
end
local Footer = require("librimela/footer")
Footer.applyPreset(plugin)
local presets = G_reader_settings:readSetting("footer_presets")
check("status bar: backup preset saved", presets["Prima di LibriMela"] ~= nil)
check("status bar: LibriMela preset only additional content", presets["LibriMela"].footer.additional_content == true and presets["LibriMela"].footer.page_progress == false and presets["LibriMela"].footer.disable_progress_bar == true)
check("status bar: Inter font used when present", presets["LibriMela"].footer.text_font_face:find("Inter") ~= nil)
check("status bar: taller container + bottom margin (no clipping)", presets["LibriMela"].footer.container_height == 30 and presets["LibriMela"].footer.container_bottom_padding == 10)
check("status bar: preset loaded", #ui._presets_loaded == 1)
local HL = require("librimela/highlights")
do -- L7: the cards of «Indice e annotazioni» use the user's own codes first, as KOReader
    local AN = require("librimela/annotations")
    local saved_cc = ReaderHighlightClass.custom_colors
    ReaderHighlightClass.custom_colors = { yellow = { name = "Giallo", code = "#FFCC00" }, orange = { code = "#FF6600" },
        green = { name = "Verde" } }
    local p = type(rawget(AN, "palette")) == "function" and AN.palette() or Blitbuffer.HIGHLIGHT_COLORS
    check("L7: custom code first, KOReader's colour without one", p.yellow == "#FFCC00" and p.orange == "#FF6600" and p.green == "#00AA66")
    check("guard: L7: KOReader's own table is not changed", Blitbuffer.HIGHLIGHT_COLORS.yellow == "#FFFF33")
    ReaderHighlightClass.custom_colors = nil
    p = type(rawget(AN, "palette")) == "function" and AN.palette() or Blitbuffer.HIGHLIGHT_COLORS
    check("guard: L7: v2026.07.1: Blitbuffer's colours", p.yellow == "#FFFF33")
    ReaderHighlightClass.custom_colors = saved_cc
end
HL.applyPalette("eink")
check("palette (master): yellow renamed + recoloured", G_reader_settings:readSetting("highlight_custom_colors").yellow.code == "#FFCC00")
ReaderHighlightClass.custom_colors = nil -- emulate KOReader v2026.07.1
HL.applyPalette("apple")
check("palette (v2026.07.1): in-memory Blitbuffer colours", Blitbuffer.HIGHLIGHT_COLORS.yellow == "#FFE36E" and Settings.read("runtime_palette") == "apple")
HL.restorePalette()
check("palette (v2026.07.1): original colours back", Blitbuffer.HIGHLIGHT_COLORS.yellow == "#FFFF33" and Settings.read("runtime_palette") == nil)
ReaderHighlightClass.custom_colors = {}
plugin:assignGestures({ "panel" })
check("gesture: bottom-right corner -> panel", ui.gestures.data.gesture_reader.tap_right_bottom_corner.abx_panel == true and called("gestures.flush"))
ui.gestures.data.gesture_reader.tap_top_left_corner = { toggle_page_flipping = true }
calls = {}
plugin:assignGestures({ "panel", "toc" }, true)
check("gestures: top-left corner -> Indice (native toc action)", ui.gestures.data.gesture_reader.tap_top_left_corner.toc == true and ui.gestures.data.gesture_reader.tap_top_left_corner.toggle_page_flipping == nil)
-- (3.1+) Indice and Segnalibri live in the reading menu ☰: see "Reading controls"

print("== Sleep screen")
do
    local Sleep = require("librimela/sleepscreen")
    G_reader_settings:saveSetting("screensaver_type", "disable")
    G_reader_settings:saveSetting("screensaver_show_message", true)
    Sleep.applyCover("black")
    check("sleep screen: book cover, no message", G_reader_settings:readSetting("screensaver_type") == "cover" and G_reader_settings:readSetting("screensaver_show_message") == false and Sleep.isCover())
    Sleep.restore()
    check("sleep screen: previous values restored", G_reader_settings:readSetting("screensaver_type") == "disable" and G_reader_settings:readSetting("screensaver_show_message") == true)
end
print("== Accortezze")
do
    local X = require("librimela/extras")
    calls = {}
    X.applyEinkProfile()
    check("default screen profile = balanced 8/6, flash only on chapter's 1st page", called("setRefreshRate 8 6") and G_reader_settings:isTrue("refresh_on_chapter_boundaries") and G_reader_settings:isTrue("no_refresh_on_second_chapter_page") and G_reader_settings:readSetting("swipe_animations") == false and X.currentScreenProfile() == "balanced")
    check("balanced profile switches the image-page flash off", G_reader_settings:readSetting("refresh_on_pages_with_images") == false)
    X.applyScreenProfile("minimal")
    check("minimal profile: 12/8, no chapter flash", called("setRefreshRate 12 8") and not G_reader_settings:isTrue("refresh_on_chapter_boundaries") and X.currentScreenProfile() == "minimal")
    X.applyScreenProfile("clean")
    check("clean profile: 4/3, flash on 1st and 2nd chapter page", called("setRefreshRate 4 3") and G_reader_settings:isTrue("refresh_on_chapter_boundaries") and not G_reader_settings:isTrue("no_refresh_on_second_chapter_page") and X.currentScreenProfile() == "clean")
    X.applyBookStatusAtEnd()
    check("end of book: book status", G_reader_settings:readSetting("end_document_action") == "book_status")
    X.applyInterUi(false)
    local fm = G_reader_settings:readSetting("fontmap")
    check("menus in Inter (native fontmap), mono fonts untouched", fm.cfont == "applebooks/inter/Inter-Regular.ttf" and fm.tfont == "applebooks/inter/Inter-Bold.ttf" and fm.infont == nil)
    calls = {}
    X.exportHighlights(ui)
    check("export: markdown target enabled and current notes exported", ui.exporter.targets.markdown.enabled and called("exportCurrentNotes"))
    -- review LM-core B2 (4.10.18): no success message of our own (KOReader's Exporter
    -- reports the real folder, the book's one included), nothing exported when not ready
    do
        local function texts()
            local t = {}
            for _, w in ipairs(shown) do if type(w) == "table" and w.text then t[#t + 1] = w.text end end
            return table.concat(t, " | ")
        end
        shown = {}
        X.exportHighlights(ui)
        check("B2: LibriMela announces no success (the Exporter does)", not texts():find("esportate", 1, true), texts())
        ui.exporter.isReadyToExport = function() return false end
        calls, shown = {}, {}
        X.exportHighlights(ui)
        check("B2: not ready to export -> nothing exported, a message", not called("exportCurrentNotes")
            and texts():find("non", 1, true) ~= nil, texts())
        ui.exporter.isReadyToExport = nil
        local real = ui.exporter.onExportCurrentNotes
        ui.exporter.onExportCurrentNotes = function() error("disk full") end
        shown = {}
        X.exportHighlights(ui)
        ui.exporter.onExportCurrentNotes = real
        check("B2: an export that fails says so", texts():find("non riuscita", 1, true) ~= nil, texts())
    end
    local items = X.dictionaryMenu(ui)
    items[#items].callback()
    check("Wikipedia languages it, en", G_reader_settings:readSetting("wikipedia_languages")[1] == "it")
    local an = X.autoNightMenu(ui)
    check("auto night menu falls back to instructions without the plugin", #an == 1)
    ui.autowarmth = { addToMainMenu = function(_, t) t.autowarmth = { sub_item_table = { { text = "native" } } } end }
    an = X.autoNightMenu(ui)
    check("auto night menu embeds the native AutoWarmth menu", #an == 2 and an[2].text == "native")
    -- restore
    local Backup = require("librimela/backup")
    for _, g in ipairs({ "eink", "endofbook", "exporter", "wikipedia", "ui_font" }) do Backup.restoreGlobal(g) end
    check("accortezze restored", G_reader_settings:readSetting("fontmap") == nil and G_reader_settings:readSetting("end_document_action") == nil and G_reader_settings:readSetting("wikipedia_languages") == nil)
    -- auto night from AutoWarmth: refresh only when the state really changed
    calls = {}
    Screen.night_mode = not Screen.night_mode
    plugin:onAutoNightModeActivated(); runTicks()
    check("AutoWarmth night switch re-applies the theme", called("updateCssText true"))
    calls = {}
    plugin:onAutoNightModeActivated(); runTicks()
    check("AutoWarmth broadcast without change: no re-render", not called("updateCssText"))
    Screen.night_mode = not Screen.night_mode
    Themes.refresh(ui)
end

print("== Restore keeps user's own original highlight colours")
do
    -- fresh state: user had a custom colour before installing
    Settings.save("backup_highlights", nil)
    local custom = G_reader_settings:readSetting("highlight_custom_colors", {})
    for k in pairs(custom) do custom[k] = nil end
    custom.orange = { name = "Mio arancio", code = "#FF6600" }
    HL.applyPalette("eink")
    plugin:restoreEverything()
    -- the ConfirmBox stub: run its ok_callback
    local box = shown[#shown]; shown = {}; box.ok_callback()
    local c = G_reader_settings:readSetting("highlight_custom_colors")
    check("user's custom colour survives 'Ripristina tutto'", c.orange and c.orange.code == "#FF6600" and c.yellow == nil)
    -- 4.10.15 (LM-core M5): the corners LibriMela assigned get their own action back
    local gr = ui.gestures.data.gesture_reader
    check("'Ripristina tutto': top-left corner back to the user's action (sfoglia pagine)",
        type(gr.tap_top_left_corner) == "table" and gr.tap_top_left_corner.toggle_page_flipping == true
        and gr.tap_top_left_corner.toc == nil)
    check("'Ripristina tutto': bottom-right corner empty again, as before", gr.tap_right_bottom_corner == nil)
    check("'Ripristina tutto': nothing left to restore", Settings.read("gestures_before") == nil)
    -- review LM-core B3 (4.10.18): one window for one action, no grid message under it
    -- (the status bar and palette toasts are Notifications, not windows)
    local infos = {}
    for _, w in ipairs(shown) do
        if type(w) == "table" and type(w.text) == "string" and (w.text:find("griglia", 1, true)
            or w.text:find("Cover Browser", 1, true)) then infos[#infos + 1] = w.text end
    end
    check("B3: 'Ripristina tutto' shows no second message about the grid", #infos == 0, table.concat(infos, " | "))
    local done = shown[#shown]
    check("guard: 'Ripristina tutto': all back -> «Ripristino completato»", done and type(done.text) == "string"
        and done.text:find("Ripristino completato", 1, true) ~= nil, done and done.text)
    -- review of block A, problem 2 (4.10.20): a part that fails is named, logged, and no
    -- «completato» is announced
    Settings.save("enabled", true)
    local LibM = require("librimela/library")
    local saved_rcg = LibM.restoreCoverGrid
    LibM.restoreCoverGrid = function() error("database is locked") end
    calls = {}
    plugin:restoreEverything()
    box = shown[#shown]; shown = {}; box.ok_callback()
    LibM.restoreCoverGrid = saved_rcg
    local res = shown[#shown]
    check("Ripristina tutto (4.10.20): the grid fails -> named in the window, no «completato», logged",
        res and type(res.text) == "string" and res.text:find("griglia", 1, true) ~= nil
        and not res.text:find("Ripristino completato", 1, true) and called("warn LibriMela: «Ripristina tutto»"),
        res and res.text)
    check("guard: Ripristina tutto (4.10.20): the plugin is off all the same", Settings.read("enabled") == false)
    Settings.save("enabled", true)
    -- review of 4.10.28 (B5, 4.10.30): a damaged copy of the grid is named with its reason;
    -- keys left as the user set them are listed in the window
    LibM.restoreCoverGrid = function() return false, nil, "backup non valido, Cover Browser non toccato" end
    plugin:restoreEverything()
    box = shown[#shown]; shown = {}; box.ok_callback()
    res = shown[#shown]
    check("B5: damaged grid copy -> «non tornati: griglia della libreria (backup non valido…)», no «completato»",
        res and res.text:find("griglia della libreria (backup non valido", 1, true) ~= nil
        and not res.text:find("Ripristino completato", 1, true), res and res.text)
    Settings.save("enabled", true)
    LibM.restoreCoverGrid = function() return true, { "nb_cols_portrait" } end
    plugin:restoreEverything()
    box = shown[#shown]; shown = {}; box.ok_callback()
    res = shown[#shown]
    check("B5: keys of the grid left as the user set them are listed in «Ripristina tutto»",
        res and res.text:find("Ripristino completato", 1, true) ~= nil and res.text:find("colonne in verticale", 1, true) ~= nil,
        res and res.text)
    LibM.restoreCoverGrid = saved_rcg
    Settings.save("enabled", true)
    -- review of 4.10.19-21, problem 1 (4.10.22): a copy that is there but cannot go back
    -- (Cover Browser or Gestures plugin off) returns false with no error: «non tornato» too
    local saved_rg = plugin.restoreGestures
    LibM.restoreCoverGrid = function() return false end
    plugin.restoreGestures = function() return false end
    plugin:restoreEverything()
    box = shown[#shown]; shown = {}; box.ok_callback()
    res = shown[#shown]
    check("4.10.22: grid and gestures not back (plugins off) -> both named, no «completato»",
        res and type(res.text) == "string" and res.text:find("griglia", 1, true) ~= nil
        and res.text:find("gesti", 1, true) ~= nil and not res.text:find("Ripristino completato", 1, true), res and res.text)
    Settings.save("enabled", true)
    LibM.restoreCoverGrid = function() return nil end -- nothing was saved: nothing to give back
    plugin.restoreGestures = function() return nil end
    plugin:restoreEverything()
    box = shown[#shown]; shown = {}; box.ok_callback()
    res = shown[#shown]
    check("guard: 4.10.22: nothing to restore -> still «Ripristino completato»", res and type(res.text) == "string"
        and res.text:find("Ripristino completato", 1, true) ~= nil, res and res.text)
    LibM.restoreCoverGrid, plugin.restoreGestures = saved_rcg, saved_rg
    Settings.save("enabled", true)
    -- the two functions themselves: nil = no copy, false = a copy that could not go back
    Settings.save("backup_coverbrowser", nil)
    check("4.10.22: restoreCoverGrid with no copy -> nil", LibM.restoreCoverGrid(plugin, true) == nil)
    local saved_bim = package.loaded["bookinfomanager"]
    package.loaded["bookinfomanager"] = false
    Settings.save("backup_coverbrowser", { v = 2, values = { nb_cols_portrait = 4 } })
    local okb, rb = pcall(LibM.restoreCoverGrid, plugin, true)
    check("guard: 4.10.22: restoreCoverGrid with a copy but no Cover Browser -> false, copy kept",
        okb and rb == false and Settings.read("backup_coverbrowser") ~= nil, tostring(rb))
    package.loaded["bookinfomanager"] = saved_bim
    Settings.save("backup_coverbrowser", nil)
    Settings.save("gestures_before", nil)
    check("4.10.22: restoreGestures with no copy -> nil", plugin:restoreGestures() == nil)
    Settings.save("gestures_before", { tap_top_left_corner = false })
    local saved_gest = plugin.ui.gestures
    plugin.ui.gestures = nil
    check("guard: 4.10.22: restoreGestures with a copy but no Gestures plugin -> false, copy kept",
        plugin:restoreGestures() == false and Settings.read("gestures_before") ~= nil)
    plugin.ui.gestures = saved_gest
    Settings.save("gestures_before", nil)
end
print("== Gesture corners: the user's latest choice wins (review of 4.10.15: B1, B2)")
do
    local gr = ui.gestures.data.gesture_reader
    -- B1: a corner the user changed by hand after LibriMela is left as it is
    gr.tap_top_left_corner = { toggle_page_flipping = true }
    gr.tap_right_bottom_corner = nil
    plugin:assignGestures({ "toc" }, true)
    gr.tap_top_left_corner = { toggle_bookmark = true }          -- the user, from KOReader's menu
    plugin:restoreGestures()
    check("B1: corner changed by hand -> 'Ripristina tutto' leaves the user's action",
        gr.tap_top_left_corner.toggle_bookmark == true and gr.tap_top_left_corner.toggle_page_flipping == nil)
    -- B2: LibriMela, then the user's own action, then LibriMela again ("Sostituisci"):
    -- 'Ripristina tutto' gives back the user's latest action, not the one abandoned
    gr.tap_top_left_corner = { toggle_page_flipping = true }
    plugin:assignGestures({ "toc" }, true)
    gr.tap_top_left_corner = { toggle_bookmark = true }
    plugin:assignGestures({ "toc" }, true)
    check("B2: assigned again over the user's action", gr.tap_top_left_corner.toc == true)
    plugin:restoreGestures()
    check("B2: 'Ripristina tutto' -> the action the corner had before the last replacement",
        gr.tap_top_left_corner.toggle_bookmark == true and gr.tap_top_left_corner.toggle_page_flipping == nil,
        "flipping=" .. tostring(gr.tap_top_left_corner.toggle_page_flipping) .. " bookmark="
        .. tostring(gr.tap_top_left_corner.toggle_bookmark))
    check("B2: assigned twice with no change in between: the first 'before' stays", (function()
        gr.tap_top_left_corner = { toggle_page_flipping = true }
        plugin:assignGestures({ "toc" }, true)
        plugin:assignGestures({ "toc" }, true)
        plugin:restoreGestures()
        return gr.tap_top_left_corner.toggle_page_flipping == true and gr.tap_top_left_corner.toc == nil
    end)())
    check("nothing left to restore", Settings.read("gestures_before") == nil)
end
print("== Disable themes now")
calls = {}
Settings.save("feature_themes", false)
Themes.disableNow(ui)
check("themes off: white page + CSS rebuilt", called("setBackgroundColor FFFFFF") and called("updateCssText true"))
check("themes off: no theme colours in CSS", not ui.styletweak:getCssText():find("background-color: #", 1, true))
Settings.save("feature_themes", true)
print("== Restore everything")
-- (the previous block already ran "Ripristina tutto": verify its effect)
local Backup = require("librimela/backup")
local groups = Backup.restoreAll()
check("restore puts back missing keys as absent", G_reader_settings:readSetting("copt_font_size") == nil and G_reader_settings:readSetting("text_lang_fallback") == nil)
check("restore removes our footer preset", G_reader_settings:readSetting("footer_presets")["Apple Books"] == nil)
-- L1: the copy was used up by "Ripristina tutto": the user's own colours are not touched
HL.restorePalette()
check("L1: no LibriMela palette applied -> «Ripristina colori» leaves the user's own colours",
    (G_reader_settings:readSetting("highlight_custom_colors").orange or {}).code == "#FF6600")
do
    local custom = G_reader_settings:readSetting("highlight_custom_colors", {})
    HL.applyPalette("eink")
    HL.restorePalette()
    check("L1: palette applied, then restored: the user's colours, in the same table", custom.orange ~= nil and custom.yellow == nil
        and G_reader_settings:readSetting("highlight_custom_colors") == custom)
    check("L1: KOReader's default colour, set by LibriMela only, goes too", G_reader_settings:readSetting("highlight_color") == nil)
    custom.green = { name = "Mio verde", code = "#00FF00" } -- the user, after the restore
    HL.restorePalette()
    check("L1: a second restore keeps the colours chosen after the first", custom.green ~= nil and custom.orange ~= nil)
    HL.applyPalette("eink")
    HL.restorePalette()
    check("L1: palette applied again: its copy is the latest one", (custom.green or {}).code == "#00FF00" and custom.yellow == nil)
    HL.applyPalette("eink")
    custom.blue = { name = "Mio blu", code = "#0000FF" } -- chosen while the palette is on
    HL.restorePalette()
    check("L1: a colour chosen over the palette stays, the others go back", (custom.blue or {}).code == "#0000FF"
        and custom.yellow == nil and (custom.green or {}).code == "#00FF00")
    -- a copy left behind by 4.18.0, whose restore did not use it up
    Settings.save("backup_highlights", { highlight_custom_colors = {}, _has_highlight_color = true })
    HL.restorePalette()
    check("L1: an old copy does not take the user's colours away", custom.green ~= nil and custom.blue ~= nil and custom.orange ~= nil)
    custom.green, custom.blue = nil, nil
end

print("== Comics in night mode (native Invert Document)")
Settings.save("enabled", true)
plugin:onABXSetTheme("night")
check("night on before comic", Screen.night_mode)
calls = {}
local cui = makeReader("/mnt/us/Tascabile/One Piece/Capitolo 180.cbz", "mupdf")
local cplugin = newPlugin(cui)
cplugin:onReaderReady()
check("comic: night mode stays on (no flip, no flash)", Screen.night_mode and not called("event SetNightMode"))
check("comic: real colours via nightmode_document = 1", cui.document.configurable.nightmode_document == 1)
check("comic: no 'Tema notte sospeso' notification", not called("show Tema notte sospeso"))
check("comic: no recolouring of fixed-layout doc", not called("setBackgroundColor"))
check("comic: no header / calm-images hooks on paged documents", cui.view.view_modules.abx_header == nil and rawget(cui.view, "_abx_calm") == nil)
check("comic: footer content installed (pages left = pages left in the chapter file)", #cui._footer_funcs == 1)
calls = {}
cplugin:onABXSetTheme("black")
check("comic: a night theme applies right away", Screen.night_mode)
plugin:onABXSetTheme("night")
-- Tascabile: next chapter through ReaderUI:switchDocument (close + new ReaderUI)
calls = {}
if cplugin.onCloseDocument then cplugin:onCloseDocument() end
local cui2 = makeReader("/mnt/us/Tascabile/One Piece/Capitolo 181.cbz", "mupdf")
local cplugin2 = newPlugin(cui2)
cplugin2:onReaderReady()
runTicks()
check("Tascabile chapter switch: no night-mode flip at all", not called("event SetNightMode") and Screen.night_mode)
check("Tascabile chapter switch: next chapter also in real colours", cui2.document.configurable.nightmode_document == 1)
-- L4: who set «Inverti documento» in a book. KOReader writes the value at every close
-- (Configurable:saveSettings), so the value alone does not say that the user chose it
do
    local C = require("librimela/comics")
    -- one opening of `file`, then `during`, then the close
    local function open(file, during)
        local r = makeReader(file, "mupdf")
        local saved = r.doc_settings:readSetting("kopt_nightmode_document") -- Configurable:loadSettings
        r.document.configurable.nightmode_document = saved or G_reader_settings:readSetting("kopt_nightmode_document") or 0
        newPlugin(r):onReaderReady()
        local shown_as = r.document.configurable.nightmode_document
        if during then during(r) end
        r.doc_settings:saveSetting("kopt_nightmode_document", r.document.configurable.nightmode_document)
        return shown_as
    end
    local bottom = function(v) return function(r) r:handleEvent(Event:new("ConfigChange", "nightmode_document", v)) end end
    local f = "/mnt/us/comics/Prima.cbz"
    Settings.save("feature_comic_guard", false)
    check("guard: L4: feature off: KOReader's value (0)", open(f) == 0)
    Settings.save("feature_comic_guard", nil)
    check("L4: a comic opened with the feature off is protected at the next opening", open(f) == 1)
    check("guard: L4: ...and again", open(f) == 1)
    Settings.save("feature_comic_guard", false)
    check("L4: feature off again: the 1 LibriMela had set goes", open(f) == 0)
    Settings.save("feature_comic_guard", nil)
    check("guard: L4: back on", open(f, bottom(0)) == 1)
    check("guard: L4: inverted from KOReader's bottom menu: the user's choice stays", open(f) == 0)
    f = "/mnt/us/comics/Scelto.cbz"
    open(f, function(r) C.setNightColorsReal(r, false) end)
    check("guard: L4: «Notte: invertito» in the Aa panel stays", open(f) == 0)
    open(f, function(r) C.setNightColorsReal(r, true) end)
    Settings.save("feature_comic_guard", false)
    check("guard: L4: real colours chosen by the user stay with the feature off", open(f) == 1)
    Settings.save("feature_comic_guard", nil)
    f = "/mnt/us/comics/Vecchio.cbz" -- closed by an older version, no mark
    LuaSettings:open(f .. ".sdr"):saveSetting("kopt_nightmode_document", 1)
    Settings.save("feature_comic_guard", false)
    check("L4: an old book with 1: LibriMela's, given back with the feature off", open(f) == 0)
    Settings.save("feature_comic_guard", nil)
    f = "/mnt/us/docs/Suo.pdf" -- «protect_pdf» off: LibriMela never touched it
    LuaSettings:open(f .. ".sdr"):saveSetting("kopt_nightmode_document", 1)
    check("guard: L4: an old PDF with 1 and protect_pdf off: the user's, kept", open(f) == 1)
    f = "/mnt/us/comics/Spento.cbz"
    open(f)
    Settings.save("enabled", false)
    check("L4: LibriMela off: given back", open(f, bottom(1)) == 0)
    check("guard: L4: LibriMela off: the user's choice from the bottom menu is kept", open(f) == 1)
    Settings.save("enabled", true)
    calls = {}
    open("/mnt/us/comics/Concatenato.cbz")
    check("guard: L4: protection sends no event and asks no refresh (chained chapters)", not called("event ") and not called("setDirty"),
        table.concat(calls, ", "))
end
G_reader_settings:saveSetting("kopt_nightmode_document", 0)
local cui4 = makeReader("/mnt/us/comics/Default.cbz", "mupdf")
newPlugin(cui4):onReaderReady()
check("comic: user's default from the bottom menu respected", cui4.document.configurable.nightmode_document == 0)
G_reader_settings:delSetting("kopt_nightmode_document")
local pui = makeReader("/mnt/us/docs/manuale.pdf", "mupdf")
newPlugin(pui):onReaderReady()
check("PDF: inverted in night mode by default (protect_pdf off)", pui.document.configurable.nightmode_document == 0)
Settings.save("protect_pdf", true)
local pui2 = makeReader("/mnt/us/docs/rivista.pdf", "mupdf")
newPlugin(pui2):onReaderReady()
check("PDF: real colours with protect_pdf", pui2.document.configurable.nightmode_document == 1)
Settings.save("protect_pdf", nil)

print("== v2.1 night pause: no longer resumed (4.10.24, D89)")
Screen.night_mode = false; G_reader_settings:saveSetting("night_mode", false)
Settings.save("night_suspended", true)
calls = {}
local lui = makeReader("/mnt/us/books/Dopo.epub", "crengine")
newPlugin(lui)
check("4.10.24: a v2.1 night_suspended flag no longer turns night mode on", not Screen.night_mode)
Settings.save("night_suspended", nil)
-- the next tests start in night mode (as the old resume left them)
Screen.night_mode = true; G_reader_settings:saveSetting("night_mode", true)

print("== Comics: colour refresh (Kaleido)")
do
    local v = cui2.view
    G_reader_settings:makeFalse("refresh_on_pages_with_images") -- books: Bilanciato profile
    calls = {}
    v.state.drawn = false
    v:paintTo({}, 0, 0)
    check("normal colours: no extra flash", not called("setDirty full"))
    cui2.document.configurable.hw_dithering, cui2.document.hw_dithering = 1, true -- as KOReader's own panel does
    calls = {}
    v.state.drawn = false
    v:paintTo({}, 0, 0)
    check("full colour: one full refresh on a new page", called("core paintTo") and called("setDirty full"))
    calls = {}
    v:paintTo({}, 0, 0)
    check("same page repainted: no extra flash", not called("setDirty full"))
    calls = {}
    v:paintTo({}, 0, 0); v:paintTo({}, 0, 0)
    check("same page repainted again (state.drawn still false): no extra flash", not called("setDirty full"))
    calls = {}
    v.state.page = v.state.page + 1
    v:paintTo({}, 0, 0)
    check("next page: one full refresh again", called("setDirty full"))
    -- 4.10.14 (review B1): «Larghezza» zoom, a tall page read in two frames. Moving
    -- to the next frame (ReaderPaging:onGotoPageRel -> PanningUpdate) keeps the page:
    -- the new frame is new colour content, so it gets its own full refresh
    v.visible_area = { x = 0, y = 0, w = 1272, h = 1696 }
    calls = {}
    v:paintTo({}, 0, 0)
    check("zoom Larghezza, first frame of the page: one full refresh", called("setDirty full"))
    calls = {}
    v:paintTo({}, 0, 0)
    check("same frame repainted: no extra flash", not called("setDirty full"))
    calls = {}
    v.visible_area = { x = 0, y = 1500, w = 1272, h = 1696 }
    v:paintTo({}, 0, 0)
    check("next frame of the same page: one full refresh", called("setDirty full"))
    v.visible_area = nil
    v.state.page = v.state.page - 1
    -- 4.10.14 (review M1): KOReader v2026.07.2 requests the "full" of pages with
    -- images only for CRe (readerview.lua:267-290); for paged documents it only sets
    -- dialog.dithered. So the «Pulito» profile (setting on) needs LibriMela's flash too
    G_reader_settings:delSetting("refresh_on_pages_with_images")
    calls = {}
    v.state.page = v.state.page + 2
    v:paintTo({}, 0, 0)
    check("refresh_on_pages_with_images on (Pulito): the core does not flash paged documents, LibriMela does",
        called("setDirty full"))
    G_reader_settings:makeFalse("refresh_on_pages_with_images")
    Settings.save("comic_color_refresh", false)
    calls = {}
    v.state.page = v.state.page + 1
    v:paintTo({}, 0, 0)
    check("option off: no extra flash", not called("setDirty full"))
    v.state.page = v.state.page - 3
    Settings.save("comic_color_refresh", nil)
    G_reader_settings:delSetting("refresh_on_pages_with_images")
end

print("== Comics: one full refresh per frame on every KOReader (L8)")
do
    -- the 2026.07.2 nightly (readerview.lua:266-297): ReaderView asks the "full" itself, once
    -- per page, only with refresh_on_pages_with_images, and sets state.drawn
    local r = makeReader("/mnt/us/comics/Nightly.cbz", "mupdf")
    local v = r.view
    v.paintTo = function(self)
        self.dialog.dithered = r.document.hw_dithering or nil
        if r.document.hw_dithering and not self.page_scroll and self.state.drawn == false
                and G_reader_settings:nilOrTrue("refresh_on_pages_with_images") then
            UIManager:setDirty(nil, "full")
        end
        self.state.drawn = true
    end
    r.document.hw_dithering = true
    require("librimela/comics").installRefresh({ ui = r })
    local function fulls(page, y)
        calls = {}
        if v.state.page ~= page then v.state.page, v.state.drawn = page, false end
        v.visible_area = { x = 0, y = y, w = 1272, h = 1696 }
        v:paintTo({}, 0, 0)
        local n = 0
        for _, c in ipairs(calls) do if c == "setDirty full" then n = n + 1 end end
        return n
    end
    check("L8: nightly, a new page: one full refresh, not two", fulls(1, 0) == 1)
    check("guard: L8: the same frame again: none", fulls(1, 0) == 0)
    check("L8: nightly, the second frame of a tall page: one", fulls(1, 1500) == 1)
    G_reader_settings:makeFalse("refresh_on_pages_with_images")
    check("guard: L8: nightly, books without flash (Bilanciato): the comic still gets it", fulls(2, 0) == 1)
    G_reader_settings:delSetting("refresh_on_pages_with_images")
    Settings.save("comic_color_refresh", false)
    check("L8: option off: no full refresh, KOReader's own neither", fulls(3, 0) == 0)
    Settings.save("comic_color_refresh", nil)
    r.document.hw_dithering = false
    check("guard: L8: no dithering: none", fulls(4, 0) == 0)
    check("guard: L8: UIManager.setDirty is given back", rawget(UIManager, "setDirty") ~= nil and fulls(4, 0) == 0
        and (function() calls = {}; UIManager:setDirty(nil, "full"); return called("setDirty full") end)())
end

print("== Comics: Aa panel")
do
    local P = require("librimela/panel")
    local C = require("librimela/comics")
    local ok2, perr2 = pcall(function() return P:new{ plugin = cplugin2 } end)
    check("comic panel builds (night mode)", ok2, perr2)
    local pn = P:new{ plugin = cplugin2 }
    local miss = {}
    for _, n in ipairs({ "day", "night", "rtl_off", "rtl_on", "zoom_page", "zoom_pagewidth", "zoom_pageheight",
                         "view_page", "view_scroll", "contrast_less", "contrast_more", "cf_off", "cf_strong", "book_auto",
                         "night_real", "night_invert", "footer_hide", "footer_show", "all_settings" }) do
        if not findTap(pn, n) then table.insert(miss, n) end
    end
    check("comic panel: day/night, direction, zoom, view, contrast, colour, night colours, status bar", #miss == 0, table.concat(miss, ","))
    check("comic panel: no text size / Personalizza / theme grid (fits the screen)", findTap(pn, "size_up") == nil and findTap(pn, "personalize") == nil and findTap(pn, "theme_originale") == nil)
    calls = {}
    findTap(pn, "rtl_on").callback()
    check("manga: right-to-left through ToggleReadingOrder", cui2.view.inverse_reading_order == true and called("event ToggleReadingOrder true"))
    findTap(pn, "zoom_pagewidth").callback()
    check("zoom: page width through SetZoomMode", cui2.view.zoom_mode == "pagewidth")
    findTap(pn, "view_scroll").callback()
    check("view: continuous through page_scroll + SetScrollMode", cui2.document.configurable.page_scroll == 1 and cui2.view.page_scroll == true)
    cui2.document.configurable.contrast = 1.0
    findTap(pn, "contrast_more").callback()
    check("contrast + : 1.0 -> 1.5 (config + GammaUpdate)", cui2.document.configurable.contrast == 1.5 and called("event GammaUpdate 1.5"))
    cui2.document.configurable.contrast = 6.0
    check("contrast set higher in the bottom menu: + does not lower it", C.stepContrast(cui2, 1) == 6.0 and cui2.document.configurable.contrast == 6.0)
    cui2.document.configurable.contrast = 1.0
    findTap(pn, "night_invert").callback()
    check("night: inverted through native nightmode_document", cui2.document.configurable.nightmode_document == 0)
    C.setNightColorsReal(cui2, true)
    check("comic panel: no Tascabile row outside Tascabile", findTap(pn, "chapter_prev") == nil)
    cui2.tascabile = { tracking = function() return { key = "one-piece", chapter = 181 } end }
    local pt = P:new{ plugin = cplugin2 }
    check("comic panel: Tascabile previous/next chapter row", findTap(pt, "chapter_prev") ~= nil and findTap(pt, "chapter_next") ~= nil)
    calls = {}
    findTap(pt, "chapter_next").callback()
    check("next chapter = Tascabile's own event", called("event TascabileNextChapter"))
    cui2.tascabile = { tracking = function() return nil end }
    check("Tascabile installed but other file: no chapter row", C.tascabile(cui2) == nil)
    -- the sheet fits the screen (2.2.1 bug: a one-line caption made it wider)
    check("sheet narrower than the screen", pn.width <= Screen:getWidth())
end

print("== S-02: Correzione colori and «Questo libro» in the comic's Aa panel (14/12/2026)")
do
    local P = require("librimela/panel")
    local CF = require("librimela/colorfix")
    local UIm = require("librimela/ui")
    local seg0 = UIm.segmented
    local rows -- the segmented rows of the last panel built: { names, selected }
    UIm.segmented = function(o)
        local r = { names = {}, sel = {} }
        for _, it in ipairs(o.items or {}) do
            if it.name then table.insert(r.names, it.name); if it.selected then r.sel[it.name] = true end end
        end
        table.insert(rows, r)
        return seg0(o)
    end
    local function build()
        rows = {}
        return P:new{ plugin = cplugin2 }
    end
    local function row(first)
        local found -- the last one: the panel builds itself again after a tap
        for _, r in ipairs(rows) do if r.names[1] == first then found = r end end
        return found
    end
    local level0 = Settings.read(CF.KEY)
    Settings.save(CF.KEY, nil)
    local ds = cplugin2.ui.doc_settings
    -- false: not set by hand (an earlier test turned «Colori pieni» on for this comic)
    CF.giveBack(cplugin2.ui); ds:saveSetting(CF.BOOK_KEY, nil)
    local pn = build()
    check("S-02: no more «Colori normali / pieni»", findTap(pn, "color_normal") == nil and findTap(pn, "color_full") == nil)
    local lv = row("cf_off")
    check("S-02: a row with the four levels", lv and table.concat(lv.names, ",") == "cf_off,cf_light,cf_medium,cf_strong")
    check("S-02: the level in use is selected (Media)", lv and lv.sel.cf_medium and not lv.sel.cf_off)
    local bk = row("book_auto")
    check("S-02: a row «Questo libro» with the three choices", bk and table.concat(bk.names, ",") == "book_auto,book_color,book_grey")
    check("S-02: Automatico selected", bk and bk.sel.book_auto)
    calls = {}
    pn = build()
    findTap(pn, "cf_strong").callback()
    check("S-02: a level is saved for all books (as in the menu)", Settings.read(CF.KEY) == "strong")
    check("S-02: ... and the page is drawn again", called("setDirty"))
    lv = row("cf_off")
    check("S-02: the panel shows the new level", lv and lv.sel.cf_strong and not lv.sel.cf_medium)
    findTap(pn, "book_color").callback()
    check("S-02: «A colori» saved for this book", CF.bookMode(cplugin2.ui) == "color")
    bk = row("book_auto")
    check("S-02: «A colori» selected", bk and bk.sel.book_color and not bk.sel.book_auto)
    rows = {}
    findTap(pn, "cf_off").callback()
    check("S-02: Spenta: no «Questo libro» row", Settings.read(CF.KEY) == "off" and row("cf_off") ~= nil
        and row("book_auto") == nil)
    Settings.save(CF.KEY, nil)
    -- colours set by hand in KOReader (Saturazione, Dithering): none selected, and a choice gives it back
    ds:saveSetting(CF.CHOICE_KEY, true)
    pn = build()
    bk = row("book_auto")
    check("S-02: colours set by hand: no choice selected", bk and not bk.sel.book_auto and not bk.sel.book_color
        and not bk.sel.book_grey)
    findTap(pn, "book_auto").callback()
    check("S-02: a choice gives the book back to LibriMela", not CF.handChosen(cplugin2.ui)
        and CF.bookMode(cplugin2.ui) == "auto")
    UIm.segmented = seg0
    ds:saveSetting(CF.CHOICE_KEY, nil); ds:saveSetting(CF.BOOK_KEY, nil)
    Settings.save(CF.KEY, level0)
end

print("== Status bar in comics (whole-screen manga)")
do
    -- ReaderFooter as in koreader master: applyFooterMode() sets view.footer_visible,
    -- onUpdateFooter(true) is what sends ReaderFooterVisibilityChange (relayout)
    local function fakeFooter(ui)
        local footer = ui.view.footer
        footer.mode_list = { off = 0, page_progress = 1 }
        footer._log = {}
        footer.applyFooterMode = function(self, m) table.insert(self._log, "mode " .. m); ui.view.footer_visible = (m ~= 0) end
        footer.onUpdateFooter = function(self, force) table.insert(self._log, "update " .. tostring(force)) end
        return footer
    end
    G_reader_settings:saveSetting("reader_footer_mode", 1) -- bar shown for books
    local mui = makeReader("/mnt/us/Tascabile/Berserk/Capitolo 1.cbz", "mupdf")
    local footer = fakeFooter(mui)
    mui.view.footer_visible = true
    local mp = newPlugin(mui)
    mp:onReaderReady(); runTicks()
    check("comic (default): bar hidden for this reader + relayout (whole screen)",
        footer._log[1] == "mode 0" and footer._log[2] == "update true" and mui.view.footer_visible == false, table.concat(footer._log, ","))
    check("books keep their bar (reader_footer_mode not saved)", G_reader_settings:readSetting("reader_footer_mode") == 1)
    -- Tascabile already hid it: nothing more to do (no extra relayout/refresh)
    local tui = makeReader("/mnt/us/Tascabile/Berserk/Capitolo 2.cbz", "mupdf")
    local tfooter = fakeFooter(tui)
    tui.view.footer_visible = false
    newPlugin(tui):onReaderReady(); runTicks()
    check("bar already hidden (e.g. by Tascabile): no extra relayout", #tfooter._log == 0)
    -- panel: "Con barra di stato" shows it again, saved for comics only
    local P = require("librimela/panel")
    local cp = P:new{ plugin = mp }
    check("Aa panel (comic): status bar row", findTap(cp, "footer_hide") ~= nil and findTap(cp, "footer_show") ~= nil)
    footer._log = {}
    findTap(cp, "footer_show").callback()
    check("'Con barra di stato': bar back with the books' mode + relayout, choice saved",
        footer._log[1] == "mode 1" and footer._log[2] == "update true" and Settings.read("comic_footer") == "show", table.concat(footer._log, ","))
    -- with "show", an explicit choice wins over a plugin hiding it in its chapters (applied a tick later)
    local sui2 = makeReader("/mnt/us/Tascabile/Berserk/Capitolo 3.cbz", "mupdf")
    local sfooter = fakeFooter(sui2)
    sui2.view.footer_visible = true
    newPlugin(sui2):onReaderReady()
    UIManager:nextTick(function() sfooter:applyFooterMode(0) end) -- another plugin hides it
    runTicks(); runTicks()
    check("'show' applied after the other plugin's tick", sui2.view.footer_visible == true)
    Settings.save("comic_footer", nil)
    -- PDF and books: never touched
    local pdf = makeReader("/mnt/us/docs/manuale2.pdf", "mupdf")
    local pfooter = fakeFooter(pdf)
    pdf.view.footer_visible = true
    newPlugin(pdf):onReaderReady(); runTicks()
    check("PDF: status bar untouched", #pfooter._log == 0)
    local eb = makeReader("/mnt/us/books/Barra.epub", "crengine")
    local efooter = fakeFooter(eb)
    eb.view.footer_visible = true
    newPlugin(eb):onReaderReady(); runTicks()
    check("EPUB: status bar untouched", #efooter._log == 0)
    G_reader_settings:delSetting("reader_footer_mode")
end

print("== Continua a leggere (open) and SimpleUI loaded")
do
    calls = {}
    local fm1 = { menu = { registerToMainMenu = function() end }, simpleui = {} }
    local p1 = newPlugin(fm1)
    p1:open()
    check("library: open() reopens the last book", called("showReader /mnt/us/books/Ultimo libro.epub"))
    copied = {}
    runTicks()
    check("4.10.23: SimpleUI loaded -> no icon copied into its folder", (function()
        for _, d in ipairs(copied) do if d:find("simpleui", 1, true) then return false end end
        return true end)())
    check("4.10.23: the SimpleUI module is gone from the plugin", io.open(PLUGIN .. "/librimela/simpleui.lua") == nil)
    -- 14/12/2026 (final test of 4.10.35, O3): KOReader 2026.07+ takes a plugin's name from
    -- its folder and logs a WARN for "name" in _meta.lua; older ones take it from main.lua
    do
        local mh = io.open(PLUGIN .. "/_meta.lua", "r"); local msrc = mh:read("*a"); mh:close()
        local meta = (loadstring or load)(msrc)()
        check("_meta.lua has no deprecated name (no PluginLoader WARN), and keeps fullname and version",
            meta.name == nil and meta.fullname == "LibriMela" and type(meta.version) == "string", tostring(meta.name))
        local mm = io.open(PLUGIN .. "/main.lua", "r"); local main_src = mm:read("*a"); mm:close()
        check("guard: main.lua names the plugin librimela, like its folder (older KOReader)",
            main_src:find('WidgetContainer:extend{\n    name = "librimela",', 1, true) ~= nil)
    end
    shown = {}
    cplugin2:open()
    check("reader: open() shows the Aa panel", shown[#shown] and shown[#shown].plugin == cplugin2)
end

print("== Highlights: native colours after updating to nightly")
do
    Settings.save("runtime_palette", "eink")
    local custom = G_reader_settings:readSetting("highlight_custom_colors", {})
    for k in pairs(custom) do custom[k] = nil end
    newPlugin(makeReader("/mnt/us/books/Nightly.epub", "crengine"))
    check("in-memory palette moved once to highlight_custom_colors", G_reader_settings:readSetting("highlight_custom_colors").yellow.code == "#FFCC00" and Settings.read("runtime_palette") == nil)
end

-- every text and help of a menu tree (4.10.23: SimpleUI named nowhere)
local function menuTexts(t, out, depth)
    for _, it in ipairs(t or {}) do
        if type(it) == "table" then
            table.insert(out, tostring(it.text) .. " " .. tostring(it.help_text))
            if depth < 4 then
                local sub = it.sub_item_table
                if not sub and type(it.sub_item_table_func) == "function" then
                    local okf, r = pcall(it.sub_item_table_func); sub = okf and r or nil
                end
                menuTexts(sub, out, depth + 1)
            end
        end
    end
    return out
end
print("== Menu layout")
do
    local items = {}
    plugin:addToMainMenu(items)
    local menu = items.librimela.sub_item_table_func()
    local names = {}
    for _, it in ipairs(menu) do names[it.text] = true end
    -- 4.16.0 (L-5): + «Impostazioni di KOReader ›» at the bottom (no Tascabile here)
    check("reader menu: 14 grouped entries (with Home e interfaccia, the way to KOReader's)", #menu == 14
        and menu[14].text == "Impostazioni di KOReader ›" and menu[13].separator == true, #menu)
    local all = table.concat(menuTexts(menu, {}, 0), "\n")
    check("4.10.23: the LibriMela menu names SimpleUI nowhere", not all:find("SimpleUI", 1, true),
        all:match("[^\n]*SimpleUI[^\n]*"))
    check("reader menu groups", names["Fumetti e manga"] and names["Schermo e refresh"] and names["Salvaschermo e libreria"] and names["Avanzate"] and names["Barra di stato e intestazione"])
    local citems = {}
    cplugin2:addToMainMenu(citems)
    local cmenu = citems.librimela.sub_item_table_func()
    local cnames = {}
    for _, it in ipairs(cmenu) do cnames[it.text] = true end
    check("comic menu: no typography or status-bar groups", not cnames["Tipografia"] and not cnames["Barra di stato e intestazione"] and cnames["Fumetti e manga"])
end

print("== File manager")
calls = {}
local fm = { menu = { registerToMainMenu = function() rec("registerToMainMenu") end }, coverbrowser = { path = "plugins/coverbrowser.koplugin" } }
local fplugin = newPlugin(fm)
ok, perr = pcall(function()
    local items = {}
    fplugin:addToMainMenu(items)
    return items.librimela.sub_item_table_func()
end)
check("file manager menu builds", ok, perr)
do
    local items = {}
    fplugin:addToMainMenu(items)
    local all = table.concat(menuTexts(items.librimela.sub_item_table_func(), {}, 0), "\n")
    check("4.10.23: the library's LibriMela menu names SimpleUI nowhere", not all:find("SimpleUI", 1, true),
        all:match("[^\n]*SimpleUI[^\n]*"))
end
print("== Native library: only «Ripristina griglia precedente» is left (4.10.27, D89)")
do
    local Library = require("librimela/library")
    check("4.10.27: no grid, detection or library status left",
        Library.applyCoverGrid == nil and Library.describe == nil and Library.detect == nil
        and type(Library.restoreCoverGrid) == "function")
    local items = {}
    fplugin:addToMainMenu(items)
    local all = table.concat(menuTexts(items.librimela.sub_item_table_func(), {}, 0), "\n")
    check("4.10.27: menu without «Griglia «LibriMela»», «Stato dei plugin libreria», «Copertine arrotondate»",
        not all:find("Griglia «LibriMela»", 1, true) and not all:find("Stato dei plugin libreria", 1, true)
        and not all:find("Copertine arrotondate", 1, true))
    check("guard: 4.10.27: «Ripristina griglia precedente» still in the menu", all:find("Ripristina griglia precedente", 1, true) ~= nil)
    check("4.10.27: no rounded_covers default", require("librimela/settings").DEFAULTS.rounded_covers == nil)
    local src = PLUGIN .. "/../../.."
    local function present(rel) local h = io.open(src .. "/" .. rel, "r"); if h then h:close() end; return h ~= nil end
    check("4.10.27: no rounded-covers patch, no Bookshelf theme in the package sources",
        not present("opzionali/patches/2-applebooks-covers.lua")
        and not present("opzionali/bookshelf-theme/Apple Books/theme/theme.json"))
    check("guard: the sources path is right (the calibration book is there)", present("opzionali/Calibrazione Apple Books.epub")
        or present("../tools/build.py"))

    -- a Cover Browser with KOReader's own semantics (bookinfomanager.lua): true is stored
    -- as "Y", false and nil as NULL, numbers come back through tonumber
    local cbdata, fail_at, writes = {}, nil, 0
    local BIM = {
        getSetting = function(_, k) local v = cbdata[k]; return tonumber(v) or v end,
        saveSetting = function(_, k, v)
            writes = writes + 1
            if fail_at and writes == fail_at then error("database is locked") end
            if v == false then v = nil elseif v == true then v = "Y" end
            cbdata[k] = v ~= nil and tostring(v) or nil
        end,
    }
    package.loaded["bookinfomanager"] = BIM
    -- what applyCoverGrid wrote, from 4.0 (9cf47db) to 4.10.26
    local function gridApplied()
        for k in pairs(cbdata) do cbdata[k] = nil end
        for _, k in ipairs({ "unified_display_mode", "show_progress_in_mosaic", "hide_file_info" }) do cbdata[k] = "Y" end
        cbdata.nb_cols_portrait, cbdata.nb_rows_portrait = "3", "3"
        cbdata.nb_cols_landscape, cbdata.nb_rows_landscape = "5", "2"
        for _, k in ipairs({ "history_display_mode", "collection_display_mode", "filemanager_display_mode" }) do cbdata[k] = "mosaic_image" end
        cbdata.series_mode = "series_in_separate_line" -- not a grid key: never touched
    end
    -- the shape of a real copy saved by an older LibriMela (13/12/2026, copy of the user's Kindle):
    -- false = the key was absent
    local function oldCopy()
        Settings.save("backup_coverbrowser", {
            collection_display_mode = "mosaic_image", filemanager_display_mode = "mosaic_image",
            hide_file_info = false, history_display_mode = "mosaic_image", nb_cols_landscape = false,
            nb_cols_portrait = 3, nb_rows_landscape = false, nb_rows_portrait = 2,
            show_progress_in_mosaic = false, unified_display_mode = false })
    end
    gridApplied(); oldCopy()
    local okr, kept = Library.restoreCoverGrid({ ui = {} }, true)
    check("guard: older copy restored", okr == true)
    check("guard: older copy: values back, false keys absent, copy removed, other keys untouched",
        BIM:getSetting("filemanager_display_mode") == "mosaic_image" and BIM:getSetting("nb_cols_portrait") == 3
        and BIM:getSetting("nb_rows_portrait") == 2 and BIM:getSetting("hide_file_info") == nil
        and BIM:getSetting("unified_display_mode") == nil and BIM:getSetting("nb_cols_landscape") == nil
        and cbdata.series_mode == "series_in_separate_line" and Settings.read("backup_coverbrowser") == nil)
    check("nothing changed by hand: nothing kept", type(kept) == "table" and #kept == 0)

    -- P1 (review of 4.10.27): what the user changed in Cover Browser after the grid stays
    gridApplied(); oldCopy()
    cbdata.nb_cols_portrait = "4"   -- 4 columns chosen after the grid
    cbdata.hide_file_info = nil     -- file info shown again
    okr, kept = Library.restoreCoverGrid({ ui = {} }, true)
    check("P1: a value changed after the grid stays (4 columns, file info shown)",
        BIM:getSetting("nb_cols_portrait") == 4 and BIM:getSetting("hide_file_info") == nil, tostring(BIM:getSetting("nb_cols_portrait")))
    check("P1: the keys still at the grid value go back", BIM:getSetting("nb_rows_portrait") == 2
        and BIM:getSetting("unified_display_mode") == nil and BIM:getSetting("nb_rows_landscape") == nil)
    check("P1: the kept keys are reported, the copy is removed", okr == true and #kept == 2
        and Settings.read("backup_coverbrowser") == nil, table.concat(kept or {}, ","))
    shown = {}
    gridApplied(); oldCopy(); cbdata.nb_cols_portrait = "4"
    Library.restoreCoverGrid({ ui = {} })
    local msg = shown[#shown] and shown[#shown].text or ""
    check("P1: the message says what was left as the user set it", msg:find("Lasciat", 1, true) ~= nil
        and msg:find("colonne", 1, true) ~= nil, msg)

    -- 4.10.7 (S-14): a v = 2 copy: absent stays absent, numbers back
    gridApplied()
    Settings.save("backup_coverbrowser", { v = 2, values = { hide_file_info = false, nb_cols_portrait = 4 },
        absent = { unified_display_mode = true } })
    Library.restoreCoverGrid({ ui = {} }, true)
    check("guard: v = 2 copy: false back as off, absent stays absent, numbers back",
        BIM:getSetting("hide_file_info") == nil and BIM:getSetting("nb_cols_portrait") == 4
        and BIM:getSetting("unified_display_mode") == nil)

    -- P3: a damaged copy touches nothing
    for _, bad in ipairs({ "rotta", 7, true }) do
        gridApplied(); writes = 0
        Settings.save("backup_coverbrowser", bad)
        local okb, rb = pcall(Library.restoreCoverGrid, { ui = {} }, true)
        local _, _, why = Library.restoreCoverGrid({ ui = {} }, true)
        -- review of 4.10.28 (B5, 4.10.30): «not restored», with the reason, not «nothing to restore»
        check("P3/B5: a damaged copy (" .. type(bad) .. "): no error, nothing written, copy left, «not restored»",
            okb and rb == false and type(why) == "string" and writes == 0 and Settings.read("backup_coverbrowser") == bad, tostring(rb))
    end

    -- P4: an error halfway (database busy) keeps the copy; a second try completes
    gridApplied(); oldCopy(); writes = 0; fail_at = 4
    local okf = pcall(Library.restoreCoverGrid, { ui = {} }, true)
    check("P4: error at the 4th key: the error comes out, the copy stays",
        not okf and type(Settings.read("backup_coverbrowser")) == "table")
    fail_at = nil
    check("P4: a second try completes", Library.restoreCoverGrid({ ui = {} }, true) == true
        and BIM:getSetting("nb_rows_portrait") == 2 and Settings.read("backup_coverbrowser") == nil)

    -- P2: the menu item does not let an error out
    local items2 = {}
    fplugin:addToMainMenu(items2)
    local function find(t, text, depth)
        for _, it in ipairs(t or {}) do
            if type(it) == "table" then
                if it.text == text then return it end
                local sub = it.sub_item_table
                if not sub and type(it.sub_item_table_func) == "function" then
                    local okf2, r = pcall(it.sub_item_table_func); sub = okf2 and r or nil
                end
                if depth < 4 then local f = find(sub, text, depth + 1); if f then return f end end
            end
        end
    end
    local item = find(items2.librimela.sub_item_table_func(), "Ripristina griglia precedente", 0)
    local orig = Library.restoreCoverGrid
    Library.restoreCoverGrid = function() error("database is locked") end
    shown = {}
    local okm = item and pcall(item.callback)
    Library.restoreCoverGrid = orig
    local mmsg = shown[#shown] and shown[#shown].text or ""
    check("P2: «Ripristina griglia precedente» with a database error: no crash, a message",
        okm == true and mmsg:find("non ripristinata", 1, true) ~= nil, mmsg)
    package.loaded["bookinfomanager"] = nil
end

print("== Settings file: no 2.x import (4.10.24, D89); unreadable files kept aside")
do
    local S = require("librimela/settings")
    local old = LuaSettings:open(require("datastorage"):getSettingsDir() .. "/applebooks_experience.lua")
    old.data = { day_theme = "quiet", comic_footer = "show", backup_footer = { footer = { a = 1 } } }
    check("4.10.24: no 2.x import code left", S.migrate == nil and S.OLD_FILE == nil)
    do -- 4.10.7 (S-12): an existing but unreadable librimela.lua is kept aside, never replaced by the 2.x values
        local kept = {}
        local function fs(exists, readable)
            return { exists = function() return exists end, readable = function() return readable end,
                     keepCorrupt = function(p) kept[#kept + 1] = p; return p .. ".corrupt" end }
        end
        S._kept = {}
        local s1 = S.openStore("./settings/corrupt-librimela.lua", fs(true, false))
        S.openSafe("./settings/corrupt-librimela.lua", fs(true, false))
        check("unreadable settings: copy kept once, 2.x values not imported", #kept == 1 and s1.data.day_theme == nil and s1.data.migrated_from == nil)
        local s2 = S.openStore("./settings/empty-librimela.lua", fs(true, true))
        check("valid but empty settings: nothing copied, nothing imported", #kept == 1 and s2.data.migrated_from == nil)
        local s3 = S.openStore("./settings/new-librimela.lua", fs(false, false))
        check("4.10.24: no settings file yet, a 2.x file present: nothing imported, the new file starts empty",
            #kept == 1 and s3.data.migrated_from == nil and s3.data.day_theme == nil and s3.data.comic_footer == nil)
        -- the real checks on real files
        local tmp = os.tmpname()
        local f = io.open(tmp, "w"); f:write("return {"); f:close()
        local bad_readable = S.fs.readable(tmp)
        local copy = S.fs.keepCorrupt(tmp)
        local cf = copy and io.open(copy, "r")
        local copied_text = cf and cf:read("*a"); if cf then cf:close() end
        f = io.open(tmp, "w"); f:write("return {}"); f:close()
        check("real files: broken Lua unreadable, copy kept byte for byte, empty table readable",
            bad_readable == false and copied_text == "return {" and S.fs.readable(tmp) == true and S.fs.readable(tmp .. ".none") == false)
        os.remove(tmp); if copy then os.remove(copy) end
        -- review LM-core M10 (4.10.18): a copy that cannot be written is not announced,
        -- the partial copy goes away and the next start tries again
        tmp = os.tmpname()
        f = io.open(tmp, "w"); f:write("return {"); f:close()
        local real_open, real_remove = io.open, os.remove
        local removed = {}
        io.open = function(p, m)
            if m == "wb" then return { write = function() return nil, "No space left on device" end,
                close = function() return true end } end
            return real_open(p, m)
        end
        os.remove = function(p) removed[#removed + 1] = p; return real_remove(p) end
        local okk, copy2 = pcall(S.fs.keepCorrupt, tmp)
        io.open, os.remove = real_open, real_remove
        check("M10: copy not written -> nil, partial copy removed", okk and copy2 == nil
            and #removed == 1 and removed[1]:find(".corrupt-", 1, true), tostring(copy2))
        os.remove(tmp)
        kept = {}
        S._kept = {}
        local failing = { exists = function() return true end, readable = function() return false end,
            keepCorrupt = function(p) kept[#kept + 1] = p; return nil end }
        S.openSafe("./settings/full-librimela.lua", failing)
        S.openSafe("./settings/full-librimela.lua", failing)
        check("M10: copy failed -> tried again at the next open", #kept == 2)
        -- review of block A, problem 1 (4.10.20): librimela.lua is opened once per session,
        -- so a failed copy must not leave the broken file to the first flush
        S._kept = {}
        local moved = {}
        local n_shown = #shown
        local movable = { exists = function() return true end, readable = function() return false end,
            keepCorrupt = function() return nil end,
            moveCorrupt = function(p) moved[#moved + 1] = p; return p .. ".corrupt-20261212-1200" end }
        local sm = S.openSafe("./settings/moved-librimela.lua", movable)
        local before = sm.flushed
        sm:flush()
        local msg = shown[#shown]
        check("M10 (4.10.20): copy failed -> the broken file is moved aside (rename needs no space), the user is told where",
            #moved == 1 and sm.flushed == before + 1 and #shown == n_shown + 1 and msg and type(msg.text) == "string"
            and msg.text:find("moved-librimela.lua.corrupt-20261212-1200", 1, true) ~= nil, msg and msg.text)
        S._kept = {}
        n_shown = #shown
        local stuck = { exists = function() return true end, readable = function() return false end,
            keepCorrupt = function() return nil end, moveCorrupt = function() return nil end }
        local ss = S.openSafe("./settings/stuck-librimela.lua", stuck)
        S.openSafe("./settings/stuck-librimela.lua", stuck) -- opened again (the aliases file is): told once
        local fb = ss.flushed
        ss:saveSetting("x", 1)
        ss:flush(); ss:flush()
        msg = shown[#shown]
        check("M10 (4.10.20): neither copy nor move -> never written over, values kept in memory, the user is told",
            ss.flushed == fb and ss:readSetting("x") == 1 and #shown == n_shown + 1 and msg
            and type(msg.text) == "string" and msg.text:find("in memoria", 1, true) ~= nil, msg and msg.text)
        -- review of 4.10.19-21, problem 2 (4.10.22): librimela_finished.lua and the aliases
        -- file are opened again at every use; the values kept in memory must be there next time
        S._kept = {}
        local LS = require("luasettings")
        local saved_open = LS.open
        LS.open = function(cls, path) -- as KOReader's: an unreadable file gives a new, empty store each time
            return setmetatable({ data = {}, file = path, flushed = 0 }, cls)
        end
        local st1 = S.openSafe("./settings/stuck-finished.lua", stuck)
        st1:saveSetting("book", "complete")
        st1:flush()
        local st2 = S.openSafe("./settings/stuck-finished.lua", stuck)
        LS.open = saved_open
        check("4.10.22: neither copy nor move -> the next open gives the same values kept in memory",
            st2:readSetting("book") == "complete" and st2.flush ~= nil and st2:flush() == false)
        -- …and when the move works later (space freed), the same store writes again, values kept
        local n_s = #shown
        local later = { exists = function() return true end, readable = function() return false end,
            keepCorrupt = function() return nil end, moveCorrupt = function(p) return p .. ".corrupt-x" end }
        local st3 = S.openSafe("./settings/stuck-finished.lua", later)
        local f0 = st3.flushed
        st3:flush()
        local m3 = shown[#shown]
        check("4.10.22: moved aside later -> same store, now written, the user is told where and that nothing is lost",
            st3 == st2 and st3:readSetting("book") == "complete" and st3.flushed == f0 + 1 and #shown == n_s + 1
            and m3 and m3.text:find("corrupt-x", 1, true) ~= nil and m3.text:find("vengono salvate", 1, true) ~= nil,
            m3 and m3.text)
        S._memory["./settings/stuck-librimela.lua"] = nil
        -- the real move, on a real file
        local tmpm = os.tmpname()
        local fm = io.open(tmpm, "w"); fm:write("return {"); fm:close()
        local dm = S.fs.moveCorrupt and S.fs.moveCorrupt(tmpm)
        local gone = io.open(tmpm, "r")
        local md = dm and io.open(dm, "r")
        local mt = md and md:read("*a"); if md then md:close() end
        check("M10 (4.10.20): real move keeps the bytes under .corrupt-<date>", dm ~= nil and gone == nil
            and mt == "return {" and dm:find(".corrupt-", 1, true) ~= nil)
        if gone then gone:close() end
        os.remove(tmpm); if dm then os.remove(dm) end
    end
    old.data = {}
    -- 4.10.24 (D89): the 2.x status-bar presets are no longer renamed at the first start
    local F = require("librimela/footer")
    G_reader_settings:saveSetting("footer_presets", { ["Apple Books"] = { x = 1 }, ["Prima di Apple Books"] = { y = 2 } })
    S.save("migrated_v3", nil)
    newPlugin(makeReader("/mnt/us/books/Preset.epub", "crengine"))
    local pr = G_reader_settings:readSetting("footer_presets")
    check("4.10.24: the 2.x presets are left as they are at start", F.migratePresetNames == nil and F.OLD_PRESET_NAMES == nil
        and pr["Apple Books"] and pr["Apple Books"].x == 1 and pr["Prima di LibriMela"] == nil)
    G_reader_settings:delSetting("footer_presets")
end

print("== Updater: pure helpers")
local U = require("librimela/updater")
check("parseVersion / newer", U.parseVersion("v3.0.1")[3] == 1 and U.newer("3.0.1", "3.0.0") and U.newer("3.1.0", "3.0.9")
    and not U.newer("3.0.0", "3.0.0") and not U.newer("2.9.9", "3.0.0") and not U.newer("abc", "3.0.0"))
local function releaseJson(tag, extra)
    local d = { tag_name = tag, body = "## Novità\n- Pannello nuovo\n- **Spegni**", assets = {
        { name = "librimela-update-" .. tag .. ".zip", browser_download_url = "https://github.com/x/zip", size = 75000 },
        { name = "librimela-update-" .. tag .. ".zip.sha256", browser_download_url = "https://github.com/x/sha" },
    } }
    for k, v in pairs(extra or {}) do d[k] = v end
    return d
end
local rel = U.parseRelease(releaseJson("v3.0.1"))
check("parseRelease: version, assets", rel and rel.version == "3.0.1" and rel.zip_url == "https://github.com/x/zip" and rel.sha_url == "https://github.com/x/sha")
check("parseRelease: drafts and pre-releases refused", U.parseRelease(releaseJson("v3.0.1", { prerelease = true })) == nil and U.parseRelease(releaseJson("v3.0.1", { draft = true })) == nil)
check("parseRelease: a release without the update ZIP refused", U.parseRelease({ tag_name = "v3.0.1", assets = {} }) == nil)
check("parseRelease: bad tag refused", U.parseRelease(releaseJson("latest")) == nil)
check("parseSha", U.parseSha(string.rep("A", 64) .. "  librimela-update-v3.0.1.zip\n") == string.rep("a", 64) and U.parseSha("123 x") == nil)
check("excerpt of the notes, without markdown marks", U.excerpt("## Novità\n- **Spegni**") == "Novità\n- Spegni")
-- 4.10.16: the Kindle shows the summary and «Da provare sul Kindle», not the list of
-- changes after the blank line (it went on with them when the list was short)
do
    local notes = "Release di prova: temi.\n\nDa provare sul Kindle:\n- Uno.\n- Due.\n\n- **Tema.** Una modifica.\n- **Altro.** Due."
    check("excerpt: stops at the blank line after «Da provare sul Kindle»",
        U.excerpt(notes) == "Release di prova: temi.\nDa provare sul Kindle:\n- Uno.\n- Due.")
    check("excerpt: notes without a list of things to try -> first lines as before",
        U.excerpt("Uno\n\n- **A.** a\n- b") == "Uno\n- A. a\n- b")
    local long = "Riassunto.\n\nDa provare sul Kindle:\n- 1\n- 2\n- 3\n- 4\n- 5\n- 6\n- 7\n- 8\n\n- **X.** x"
    -- 4.10.31 (Tascabile's updater cut its dialog at a «## [» in the middle of a line):
    -- LibriMela never looks for headings, a «#» in a line is text
    check("guard: excerpt: «## » or «### [4.10.29]» in the middle of a line does not cut the notes",
        U.excerpt("Corretto il difetto della ### [4.10.29] e del ## titolo.\nDa provare sul Kindle:\n- Uno ## due.\n- Tre.\n\nAltro")
            == "Corretto il difetto della ### [4.10.29] e del ## titolo.\nDa provare sul Kindle:\n- Uno ## due.\n- Tre.")
    check("guard: excerpt: a heading line inside the notes is kept as text, the list goes on",
        U.excerpt("Sintesi.\n### [4.10.29]\n- Uno.\n## Altro\n- Due.\n\nFine")
            == "Sintesi.\n[4.10.29]\n- Uno.\nAltro\n- Due.")
    local e = U.excerpt(long)
    check("excerpt: a long list is cut at max_lines, then «…»",
        select(2, e:gsub("\n", "")) == 8 and e:sub(-3) == "…")
end
check("unsafe archive paths refused", not U.safeRelative("../x") and not U.safeRelative("/etc/x") and not U.safeRelative("a\\b") and U.safeRelative("koreader/plugins/x.lua"))
-- 4.10.6
check("'.' and empty segments refused", not U.safeRelative("koreader/./settings/x") and not U.safeRelative("a//b")
    and not U.safeRelative("./a") and not U.safeRelative("a/") and U.safeRelative("a/.hidden"))
check("control characters refused (4.10.9)", not U.safeRelative("PK\3\4pad") and not U.safeRelative("a/b\n") and not U.safeRelative("a\0b"))

do -- 4.10.7 (S-07, S-08): size limit while downloading, real ZIP only, archive entries checked
    local got = {}
    local base = function(chunk) if chunk then got[#got + 1] = chunk end; return 1 end
    local sink = U.limitSink(base, 10)
    local r1 = sink("12345")
    local r2, e2 = sink("678901")
    check("limitSink: passes data up to the limit, stops past it", r1 == 1 and r2 == nil and e2 == U.TOO_BIG and #got == 1)
    check("limitSink: end of data and errors reach the real sink", U.limitSink(function(c, e) return c == nil and e == "x" end, 5)(nil, "x"))
    check("isZip: local file header only", U.isZip("PK\3\4") and not U.isZip("Rar!") and not U.isZip("\31\139\8\0") and not U.isZip(nil))
    local files = U.checkEntries({
        { path = "koreader", mode = "directory", size = 0 },
        { path = "koreader/plugins/librimela.koplugin/main.lua", mode = "file", size = 10 },
        { path = "koreader/styletweaks/AppleBooks/a.css", mode = "file", size = 5 },
    })
    check("checkEntries: files listed, folders skipped", files and #files == 2 and files[1]:find("main.lua", 1, true))
    local _, e1 = U.checkEntries({ { path = "koreader/x", mode = "link", size = 0 } })
    local _, e3 = U.checkEntries({ { path = "koreader/x", mode = "other", size = 0 } })
    check("checkEntries: links and other types refused", e1 and e1:find("non consentito", 1, true) and e3 ~= nil)
    local _, e4 = U.checkEntries({ { path = "a/b", mode = "file", size = 1 }, { path = "a/b", mode = "file", size = 1 } })
    check("checkEntries: duplicate paths refused", e4 and e4:find("ripetuto", 1, true))
    local _, e5 = U.checkEntries({ { path = "../b", mode = "file", size = 1 } })
    check("checkEntries: unsafe path refused", e5 and e5:find("Percorso", 1, true))
    local _, e6 = U.checkEntries({ { path = "a", mode = "file", size = U.MAX_UNPACKED }, { path = "b", mode = "file", size = 1 } })
    check("checkEntries: unpacked size limited", e6 and e6:find("troppo grande", 1, true))
    local many = {}
    for i = 1, U.MAX_ENTRIES + 1 do many[i] = { path = "f" .. i, mode = "file", size = 0 } end
    local _, e7 = U.checkEntries(many)
    check("checkEntries: number of entries limited", e7 and e7:find("Troppi", 1, true))
    local _, e8 = U.checkEntries({ { path = "a", mode = "file", size = -1 } })
    check("checkEntries: negative size refused", e8 ~= nil)
    -- 4.10.9 (SEC-001): folder names checked too, "x/" accepted
    check("checkEntries: 'koreader/' folder accepted", U.checkEntries({ { path = "koreader/", mode = "directory", size = 0 } }) ~= nil)
    local _, e9 = U.checkEntries({ { path = "/etc/", mode = "directory", size = 0 } })
    local _, e10 = U.checkEntries({ { path = "../up", mode = "directory", size = 0 } })
    check("checkEntries: unsafe folder names refused", e9 and e9:find("Percorso", 1, true) and e10 ~= nil)
end

do -- 4.10.9 (SEC-001): extracted files are written by LibriMela, at the declared size only
    local written, made = {}, {}
    local function open(path)
        return { write = function(_, d) written[path] = d; return true end, close = function() return true end }
    end
    local function mkdirs(p) made[#made + 1] = p end
    check("writeExtracted: file written under the folder, parents created",
        U.writeExtracted("/tmp/st", "koreader/plugins/x.lua", "abc", 3, mkdirs, open)
        and written["/tmp/st/koreader/plugins/x.lua"] == "abc" and made[1] == "/tmp/st/koreader/plugins")
    check("writeExtracted: wrong size refused", not U.writeExtracted("/tmp/st", "a", "abcd", 3, mkdirs, open))
    check("writeExtracted: content not read refused", not U.writeExtracted("/tmp/st", "a", nil, 3, mkdirs, open))
    check("writeExtracted: unsafe path refused", not U.writeExtracted("/tmp/st", "../a", "x", 1, mkdirs, open))
    check("writeExtracted: open failure reported", not U.writeExtracted("/tmp/st", "a", "x", 1, mkdirs, function() return nil end))
    made = {}
    check("writeExtracted: top-level file needs no new folder",
        U.writeExtracted("/tmp/st", "a.txt", "", 0, mkdirs, open) and #made == 0)
end

do -- 4.10.9 (SEC-002): only https://<GitHub host>[:443]/..., the same host for socket.url
    check("allowedUrl: GitHub hosts", U.allowedUrl(U.API) and U.allowedUrl("https://github.com/x/releases/download/v1/a.zip")
        and U.allowedUrl("https://objects.githubusercontent.com/a?sig=x&b=c") and U.allowedUrl("https://api.github.com:443/x")
        and U.allowedUrl("https://GitHub.com/x"))
    check("allowedUrl: userinfo refused (the 4.10.8 bypass)", not U.allowedUrl("https://github.com:443@evil.example/x")
        and not U.allowedUrl("https://github.com@evil.example/") and not U.allowedUrl("https://user:pw@github.com/"))
    check("allowedUrl: http, other ports, other hosts refused", not U.allowedUrl("http://github.com/x")
        and not U.allowedUrl("https://github.com:8443/x") and not U.allowedUrl("https://github.com.evil.example/x")
        and not U.allowedUrl("https://evil.example/github.com") and not U.allowedUrl("https://github.com?@evil.example/")
        and not U.allowedUrl("https://github.com#@evil.example/") and not U.allowedUrl("//github.com/x"))
    check("allowedUrl: spaces, controls, backslashes and non-strings refused", not U.allowedUrl("https://github.com/a b")
        and not U.allowedUrl("https://github.com\\@evil.example/") and not U.allowedUrl("https://github.com/\n")
        and not U.allowedUrl(nil) and not U.allowedUrl(42))
    local same = function() return { scheme = "https", host = "github.com" } end
    local other = function() return { scheme = "https", host = "evil.example" } end
    local withUser = function() return { scheme = "https", host = "github.com", userinfo = "a" } end
    local badPort = function() return { scheme = "https", host = "github.com", port = "8443" } end
    check("allowedUrl: socket.url must agree", U.allowedUrl("https://github.com/x", same)
        and not U.allowedUrl("https://github.com/x", other) and not U.allowedUrl("https://github.com/x", withUser)
        and not U.allowedUrl("https://github.com/x", badPort) and not U.allowedUrl("https://github.com/x", function() error("x") end))
end

do -- 4.10.9 (SEC-003): purge never follows a symbolic link, at any depth
    local tree = {
        ["/c"] = "directory", ["/c/a.txt"] = "file", ["/c/sub"] = "directory", ["/c/sub/b"] = "file",
        ["/c/sub/ln"] = "link", ["/target"] = "directory", ["/target/precious"] = "file",
    }
    local removed, rmdirs = {}, {}
    local fs = {
        symlinkattributes = function(p) return tree[p] end,
        dir = function(p)
            local names = {}
            for k in pairs(tree) do
                local name = k:match("^" .. p:gsub("%p", "%%%0") .. "/([^/]+)$")
                if name then names[#names + 1] = name end
            end
            table.insert(names, 1, "."); table.insert(names, 2, "..")
            local i = 0
            return function() i = i + 1; return names[i] end
        end,
        rmdir = function(p) rmdirs[#rmdirs + 1] = p; tree[p] = nil; return true end,
        remove = function(p) removed[#removed + 1] = p; tree[p] = nil; return true end,
    }
    check("purgeTree: tree removed, link removed as a link", U.purgeTree("/c", fs) and tree["/c"] == nil
        and tree["/c/sub/ln"] == nil and #rmdirs == 2 and rmdirs[2] == "/c")
    check("purgeTree: the link's target untouched", tree["/target"] == "directory" and tree["/target/precious"] == "file")
    tree["/top"] = "link"
    check("purgeTree: a top-level link removed as a link", U.purgeTree("/top", fs) and tree["/top"] == nil and tree["/target/precious"])
    check("purgeTree: missing path is fine", U.purgeTree("/nothing", fs) == true)
end
check("extra files: style tweaks only", U.isExtraFile("koreader/styletweaks/AppleBooks/AB-01.css")
    and not U.isExtraFile("koreader/styletweaks/") and not U.isExtraFile("koreader/patches/2-x.lua")
    and not U.isExtraFile("koreader/settings.reader.lua") and not U.isExtraFile("koreader/./styletweaks/x.css")
    and not U.isExtraFile("koreader/plugins/other.koplugin/main.lua") and not U.isExtraFile("koreader/history.lua"))
check("CA: system bundle first", U.caFile({ get_system_ca = function() return "/etc/ssl/ca.pem" end }, function() return "file" end) == "/etc/ssl/ca.pem")
check("CA: KOReader's bundle when the system one is unknown", U.caFile({}, function(p) return p == "data/ca-bundle.crt" and "file" or nil end) == "data/ca-bundle.crt"
    and U.caFile(nil, function() return "file" end) == "data/ca-bundle.crt")
check("CA: none found -> nil (no update)", U.caFile({ get_system_ca = function() error("x") end }, function() return nil end) == nil)
check("metaVersion", U.metaVersion('return { version = "3.0.1", }') == "3.0.1")

print("== Updater: download, verify, install (fake GitHub and file system)")
local function fakeEnv(opts)
    opts = opts or {}
    local V = opts.version or "3.0.1"
    local fs = { ["/k/plugins/librimela.koplugin/main.lua"] = "old main", ["/k/plugins/librimela.koplugin/_meta.lua"] = 'version = "3.0.0"' }
    local env = { fs = fs, requests = {} }
    local zip_files = opts.zip or {
        ["koreader/plugins/librimela.koplugin/main.lua"] = "new main",
        ["koreader/plugins/librimela.koplugin/_meta.lua"] = 'version = "' .. V .. '"',
        ["koreader/plugins/librimela.koplugin/librimela/settings.lua"] = "s",
        ["koreader/plugins/librimela.koplugin/librimela/updater.lua"] = "u",
        ["koreader/styletweaks/AppleBooks/AB-01.css"] = "css",
    }
    function env.request(url)
        table.insert(env.requests, url)
        if url == U.API then return "RELEASE" end
        if url == "https://github.com/x/sha" then return (opts.sha or string.rep("b", 64)) .. "  librimela-update-v" .. V .. ".zip\n" end
        return nil, "404"
    end
    function env.jsonDecode(t) return t == "RELEASE" and releaseJson(opts.tag or ("v" .. V)) or nil end
    function env.download(url, path) fs[path] = "ZIPDATA"; return true end
    function env.sha256File(path) return fs[path] and string.rep("b", 64) or nil end
    function env.extract(zip, dest)
        local list = {}
        for p, c in pairs(zip_files) do fs[dest .. "/" .. p] = c; table.insert(list, p) end
        return list
    end
    local function under(prefix) local r = {} for k in pairs(fs) do if k == prefix or k:sub(1, #prefix + 1) == prefix .. "/" then table.insert(r, k) end end return r end
    function env.exists(p)
        if fs[p] then return "file" end
        return #under(p) > 0 and "directory" or nil
    end
    function env.readFile(p) return fs[p] end
    env.fail_rename = opts.fail_rename
    function env.rename(a, b)
        if env.fail_rename and b == "/k/plugins/librimela.koplugin" and a ~= "/k/plugins/librimela.koplugin.old" then return nil, "disco pieno" end
        local keys = under(a)
        if #keys == 0 then return nil, "manca" end
        for _, k in ipairs(keys) do fs[b .. k:sub(#a + 1)] = fs[k]; fs[k] = nil end
        return true
    end
    function env.purge(p) for _, k in ipairs(under(p)) do fs[k] = nil end end
    function env.mkdirs() end
    function env.copy(a, b) if opts.fail_copy then return nil, "pieno" end fs[b] = fs[a]; return fs[a] ~= nil end
    function env.tempDir() return "/k/cache/librimela-update" end
    function env.dataDir() return "/k" end
    return env
end
do
    local env = fakeEnv()
    local r = U.check(env, "3.0.0")
    check("check: newer release found", r and r.version == "3.0.1")
    check("check: same version = up to date", U.check(env, "3.0.1") == false)
    local zip = U.download(env, r)
    check("download: SHA-256 verified", zip == "/k/cache/librimela-update/librimela-update-v3.0.1.zip")
    local ok, err = U.install(env, zip, r, "/k/plugins/librimela.koplugin")
    check("install: plugin folder replaced, style tweaks copied, temp cleaned", ok and env.fs["/k/plugins/librimela.koplugin/main.lua"] == "new main"
        and env.fs["/k/styletweaks/AppleBooks/AB-01.css"] == "css"
        and env.fs["/k/plugins/librimela.koplugin.old/main.lua"] == "old main" -- 4.10.6: kept as a backup
        and env.exists("/k/cache/librimela-update") == nil, err)
    check("only GitHub was contacted", #env.requests == 3 and env.requests[1]:find("api.github.com/repos/DarkDragonkz/LibriMela/releases/latest", 1, true))
end
do
    local env = fakeEnv({ sha = string.rep("c", 64) })
    local zip, err = U.download(env, U.check(env, "3.0.0"))
    check("wrong SHA-256: nothing installed", zip == nil and tostring(err):find("SHA-256", 1, true) and env.fs["/k/plugins/librimela.koplugin/main.lua"] == "old main")
end
do -- review LM-core B5 (4.10.18): a download that fails half way leaves no partial ZIP
    local env = fakeEnv()
    function env.download(_, path) env.fs[path] = "ZIPD"; return nil, "Scrittura non riuscita: disco pieno" end
    local zip, err = U.download(env, U.check(env, "3.0.0"))
    check("B5: failed download -> message, the partial ZIP removed", zip == nil and tostring(err):find("non scaricato", 1, true)
        and env.exists("/k/cache/librimela-update") == nil, err)
end
do
    local env = fakeEnv({ zip = { ["koreader/plugins/librimela.koplugin/main.lua"] = "new main", ["koreader/plugins/librimela.koplugin/_meta.lua"] = 'version = "3.0.1"' } })
    local r = U.check(env, "3.0.0")
    local ok, err = U.install(env, U.download(env, r), r, "/k/plugins/librimela.koplugin")
    check("incomplete package: refused, installed version untouched", not ok and tostring(err):find("incompleto", 1, true) and env.fs["/k/plugins/librimela.koplugin/main.lua"] == "old main")
end
do
    local env = fakeEnv({ zip = {
        ["koreader/plugins/librimela.koplugin/main.lua"] = "new main",
        ["koreader/plugins/librimela.koplugin/_meta.lua"] = 'version = "3.0.2"',
        ["koreader/plugins/librimela.koplugin/librimela/settings.lua"] = "s",
        ["koreader/plugins/librimela.koplugin/librimela/updater.lua"] = "u" } })
    local r = U.check(env, "3.0.0")
    local ok, err = U.install(env, U.download(env, r), r, "/k/plugins/librimela.koplugin")
    check("version inside the package differs from the tag: refused", not ok and tostring(err):find("non coincide", 1, true) and env.fs["/k/plugins/librimela.koplugin/main.lua"] == "old main")
end
do
    local env = fakeEnv({ fail_rename = true })
    local r = U.check(env, "3.0.0")
    local ok, err = U.install(env, U.download(env, r), r, "/k/plugins/librimela.koplugin")
    check("swap fails: previous version restored", not ok and tostring(err):find("ripristinata", 1, true) and env.fs["/k/plugins/librimela.koplugin/main.lua"] == "old main")
end
do -- 4.10.6: the rollback fails too -> said plainly, with where the old version is
    local env = fakeEnv()
    local r = U.check(env, "3.0.0")
    local zip = U.download(env, r)
    local real = env.rename
    env.rename = function(a, b)
        if b == "/k/plugins/librimela.koplugin" then return nil, "disco pieno" end
        return real(a, b)
    end
    local ok, err = U.install(env, zip, r, "/k/plugins/librimela.koplugin")
    check("rollback fails: not called restored, old folder named", not ok and not tostring(err):find("ripristinata", 1, true)
        and tostring(err):find("librimela.koplugin.old", 1, true) and env.fs["/k/plugins/librimela.koplugin.old/main.lua"] == "old main", err)
end
do -- 4.10.6: files outside the style tweaks are never copied out of the package
    local env = fakeEnv({ zip = {
        ["koreader/plugins/librimela.koplugin/main.lua"] = "new main",
        ["koreader/plugins/librimela.koplugin/_meta.lua"] = 'version = "3.0.1"',
        ["koreader/plugins/librimela.koplugin/librimela/settings.lua"] = "s",
        ["koreader/plugins/librimela.koplugin/librimela/updater.lua"] = "u",
        ["koreader/patches/2-evil.lua"] = "evil", ["koreader/history.lua"] = "x",
        ["koreader/plugins/other.koplugin/main.lua"] = "other",
        ["koreader/styletweaks/AppleBooks/AB-02.css"] = "css2" } })
    local r = U.check(env, "3.0.0")
    local ok = U.install(env, U.download(env, r), r, "/k/plugins/librimela.koplugin")
    check("package: only style tweaks copied", ok and env.fs["/k/styletweaks/AppleBooks/AB-02.css"] == "css2"
        and env.fs["/k/patches/2-evil.lua"] == nil and env.fs["/k/history.lua"] == nil and env.fs["/k/plugins/other.koplugin/main.lua"] == nil)
end
do -- 4.10.6: a copy that fails is reported, the plugin is still updated
    local env = fakeEnv({ fail_copy = true })
    local r = U.check(env, "3.0.0")
    local ok, note = U.install(env, U.download(env, r), r, "/k/plugins/librimela.koplugin")
    check("copy failure: plugin updated, note names the file", ok and env.fs["/k/plugins/librimela.koplugin/main.lua"] == "new main"
        and tostring(note):find("AB-01.css", 1, true))
end
do -- 4.10.6: modules listed from disk before the swap (fake lfs)
    local tree = { ["/p/librimela"] = { "ui.lua", "standalone", "notes.txt" }, ["/p/librimela/standalone"] = { "history.lua", "home.lua" } }
    local lfs = {
        dir = function(d)
            local list, i = tree[d], 0
            if not list then error("no dir") end
            local items = { ".", ".." }
            for _, n in ipairs(list) do table.insert(items, n) end
            return function() i = i + 1; return items[i] end, nil
        end,
        attributes = function(p, what) return (tree[p] or p == "/p/librimela/content") and "directory" or "file" end,
    }
    local AB = dofile(PLUGIN .. "/main.lua")
    local names = AB.moduleNames("/p/librimela", lfs)
    check("moduleNames: every .lua, subfolders included, sorted", table.concat(names, ",") == "standalone/history,standalone/home,ui", table.concat(names, ","))
    check("moduleNames: missing folder -> empty", #AB.moduleNames("/nope", lfs) == 0)
    -- 4.10.22 (review of 4.10.19-21, check 2): a subfolder that cannot be listed makes the
    -- list partial; the second result says so, and the update must not go on with it
    tree["/p/librimela"] = { "ui.lua", "standalone", "content" }
    local part, incomplete = AB.moduleNames("/p/librimela", lfs)
    check("4.10.22: unlistable subfolder -> list marked incomplete", incomplete == true
        and table.concat(part, ",") == "standalone/history,standalone/home,ui", table.concat(part, ","))
    tree["/p/librimela"] = { "ui.lua", "standalone" }
    local _, inc2 = AB.moduleNames("/p/librimela", lfs)
    check("guard: 4.10.22: every folder listed -> complete", not inc2)
end

print("== Updater in the plugin (menu, automatic check)")
do
    local fmu = { menu = { registerToMainMenu = function() end } }
    local pu = newPlugin(fmu)
    pu.path = "/k/plugins/librimela.koplugin"
    pu._updater_env = fakeEnv({ version = "99.0.0" }) -- always newer than the plugin
    local Settings = require("librimela/settings")
    Settings.save("last_update_check", nil)
    Settings.save("update_skipped", nil)
    shown = {}
    pu:autoCheckUpdates()
    local box = shown[#shown]
    check("automatic check (Wi-Fi on): offers the new version with the notes", box and box.text and box.text:find("99.0.0", 1, true) and box.text:find("Pannello nuovo", 1, true) and box.ok_text == "Aggiorna")
    local nreq = #pu._updater_env.requests
    pu:autoCheckUpdates()
    check("automatic check at most once a day", #pu._updater_env.requests == nreq)
    if box.cancel_callback then box.cancel_callback() end -- KOReader's default does nothing
    -- S-11 (14/12/2026): «Non ora» postpones to the next automatic check (a day later)
    check("'Non ora' on the automatic offer: no version skipped", Settings.read("update_skipped") == nil)
    -- 4.15.1 (review of 4.15.0, N3 and problem 4): the offer only over LibriMela's own screen
    do
        local UIMgr = require("ui/uimanager")
        local origTop = UIMgr.getTopmostVisibleWidget
        local okR, ReaderUI = pcall(require, "apps/reader/readerui")
        local function offered(top, reader)
            UIMgr.getTopmostVisibleWidget = top
            if okR and type(ReaderUI) == "table" then ReaderUI.instance = reader end
            Settings.save("last_update_check", nil)
            shown = {}
            pu:autoCheckUpdates()
            if okR and type(ReaderUI) == "table" then ReaderUI.instance = nil end
            UIMgr.getTopmostVisibleWidget = origTop
            local b = shown[#shown]
            return b ~= nil and b.ok_text == "Aggiorna"
        end
        local guest = { name = "Tascabile" }
        check("4.15.1: a book open: no offer (N3)", not offered(nil, { document = {} }))
        check("4.15.1: Tascabile's window on top: no offer", not offered(function() return guest end))
        check("4.15.1: nothing visible on top: no offer", not offered(function() return nil end))
        check("4.15.1: the file manager on top (native interface): the offer", offered(function() return fmu end))
        local Glue = require("librimela/standalone/glue")
        local screen = { _shown = true }
        local cur = Glue._current
        Glue._current = screen
        check("4.15.1: LibriMela's Home on top: the offer", offered(function() return screen end))
        -- 4.15.2 (review of 4.15.1, O-A): Tascabile over LibriMela's Home, the real case
        check("4.15.2: Tascabile over LibriMela's Home: no offer (O-A)", not offered(function() return guest end))
        -- 4.15.2 (review of 4.15.1, problem 6): not offered now = offered when LibriMela is
        -- on top again, in this session, not the next day
        local cls = getmetatable(pu).__index
        local tasks = {}
        local origSched = UIMgr.scheduleIn
        UIMgr.scheduleIn = function(_, sec, f) tasks[#tasks + 1] = { s = sec, f = f } end
        cls._lm_live = pu
        local toast = { toast = true }
        local top = toast
        UIMgr.getTopmostVisibleWidget = function() return top end
        local function run_tasks()
            local list = tasks
            tasks = {}
            for _, t in ipairs(list) do t.f() end
        end
        local ok, err = pcall(function()
            Settings.save("last_update_check", nil)
            shown = {}
            pu:autoCheckUpdates()
            check("4.15.2: a toast on top: no offer yet", #shown == 0 and cls.pending_offer ~= nil)
            check("4.15.2: tried again in a few seconds", #tasks == 1 and tasks[1].s == cls.OFFER_RETRY)
            top = guest
            run_tasks()
            check("4.15.2: Tascabile still on top: still waiting", #shown == 0 and #tasks == 1)
            top = screen
            run_tasks()
            local b = shown[#shown]
            check("4.15.2: back on the Home: the offer, the same day", b ~= nil and b.ok_text == "Aggiorna"
                and b.text:find("99.0.0", 1, true) ~= nil)
            check("4.15.2: offered once, nothing more waiting", cls.pending_offer == nil and #tasks == 0)
            -- a book open: no timer while reading; the next Home (new FileManager) shows it
            shown = {}
            cls.pending_offer = { version = "99.0.0", notes = "" }
            if okR and type(ReaderUI) == "table" then
                ReaderUI.instance = { document = {} }
                pu:offerPending()
                ReaderUI.instance = nil
                check("4.15.2: a book open: no offer and no timer", #shown == 0 and #tasks == 0
                    and cls.pending_offer ~= nil)
            end
            local fm2 = { menu = { registerToMainMenu = function() end } }
            local pu2 = setmetatable({ ui = fm2, path = pu.path, _updater_env = pu._updater_env }, getmetatable(pu))
            -- a timer of a FileManager closed meanwhile stops, even with the Home on top:
            -- the live FileManager shows the offer
            top = toast
            pu:offerPending()
            check("4.15.2: (guard) the old FileManager waits", #tasks == 1)
            cls._lm_live = pu2
            top = screen
            run_tasks()
            check("4.15.2: a timer of a closed FileManager stops", #shown == 0 and #tasks == 0)
            pu2:offerPending()
            check("4.15.2: the next Home shows the waiting offer", #shown == 1 and cls.pending_offer == nil)
            -- skipped meanwhile (Altro › Aggiornamenti): nothing
            shown = {}
            cls.pending_offer = { version = "99.0.0", notes = "" }
            Settings.save("update_skipped", "99.0.0")
            pu2:offerPending()
            check("4.15.2: a version skipped meanwhile is not offered", #shown == 0 and cls.pending_offer == nil)
            Settings.save("update_skipped", nil)
        end)
        UIMgr.scheduleIn, UIMgr.getTopmostVisibleWidget = origSched, origTop
        cls._lm_live, cls.pending_offer = nil, nil
        assert(ok, err)
        Glue._current = cur
        check("4.15.1: without getTopmostVisibleWidget (older KOReader): the offer, as in 4.15.0", offered(nil))
        check("4.15.1: the check is noted for Altro › Aggiornamenti even without the offer",
            Settings.read("last_update_check") ~= nil)
        nreq = #pu._updater_env.requests
    end
    require("ui/network/manager").connected = false
    Settings.save("last_update_check", nil)
    pu:autoCheckUpdates()
    check("Wi-Fi off: no automatic check (Wi-Fi never switched on)", #pu._updater_env.requests == nreq)
    require("ui/network/manager").connected = true
    shown = {}
    calls = {}
    pu:checkUpdatesNow()
    check("'Controlla ora' asks KOReader to go online, then offers the update", called("runWhenOnline") and shown[#shown].ok_text == "Aggiorna")
    -- review LM-core B8 (4.10.21): no fixed module list to fall back on; when the plugin's
    -- own files cannot be listed the update stops with a message, before downloading
    local lfsStub = require("libs/libkoreader-lfs")
    shown = {}
    local nreq0 = #pu._updater_env.requests
    local refused = pu:installUpdate(U.check(pu._updater_env, "3.0.0"))
    local nreq1 = #pu._updater_env.requests
    local rtext = shown[#shown] and shown[#shown].text or ""
    check("B8: plugin files not listable -> not installed, message, nothing downloaded", refused == false
        and rtext:find("Aggiornamento non installato", 1, true) ~= nil and nreq1 == nreq0 + 1, rtext)
    lfsStub.dir = function(dir)
        local list = dir == "/k/plugins/librimela.koplugin/librimela" and { "ui.lua" } or {}
        local i = 0
        return function() i = i + 1; return list[i] end
    end
    local saved_attr = lfsStub.attributes
    lfsStub.attributes = function(p, what)
        if what == "mode" and p == "/k/plugins/librimela.koplugin/librimela/ui.lua" then return "file" end
        if what == "mode" and p == "/k/plugins/librimela.koplugin/librimela/standalone" then return "directory" end
        return saved_attr(p, what)
    end
    -- 4.10.22 (review of 4.10.19-21, check 2): a subfolder that cannot be listed -> partial
    -- list -> the update stops as well, before downloading
    local okdir = lfsStub.dir
    lfsStub.dir = function(dir)
        if dir == "/k/plugins/librimela.koplugin/librimela" then
            local list, i = { "ui.lua", "standalone" }, 0
            return function() i = i + 1; return list[i] end
        end
        error("cannot open " .. dir)
    end
    shown = {}
    local nreq2 = #pu._updater_env.requests
    local refused2 = pu:installUpdate(U.check(pu._updater_env, "3.0.0"))
    local rtext2 = shown[#shown] and shown[#shown].text or ""
    check("4.10.22: a subfolder not listable -> not installed, message, nothing downloaded", refused2 == false
        and rtext2:find("Aggiornamento non installato", 1, true) ~= nil and #pu._updater_env.requests == nreq2 + 1, rtext2)
    lfsStub.dir = okdir
    shown = {}
    local inst = pu:installUpdate(U.check(pu._updater_env, "3.0.0"))
    lfsStub.dir, lfsStub.attributes = nil, saved_attr
    local last_text = shown[#shown] and shown[#shown].text or ""
    check("install from the menu", inst == true and shown[#shown].ok_text == "Riavvia"
        and pu._updater_env.fs["/k/plugins/librimela.koplugin/main.lua"] == "new main", (last_text:gsub("%c", " | ")))
    -- 4.14.7: installed, KOReader not restarted: «Aggiornamenti» says «Da riavviare» (not «Aggiorna»)
    local pst = pu:updateStatus()
    check("4.14.7: after the install, the status waits for the restart", pst.state == "restart"
        and pst.latest == pu.installed_pending, tostring(pst.state))
    local cls = getmetatable(pu) and getmetatable(pu).__index
    if type(cls) == "table" then cls.installed_pending = nil end
    check("4.14.7: without an install in this session, the saved check as before", pu:updateStatus().state ~= "restart")
    local items = {}
    pu:addToMainMenu(items)
    local found = false
    for _, it in ipairs(items.librimela.sub_item_table_func()) do
        if it.text == "Avanzate" then for _, a in ipairs(it.sub_item_table_func()) do if a.text == "Aggiornamenti" then found = true end end end
    end
    check("menu: Avanzate > Aggiornamenti", found)
    Settings.save("update_skipped", nil)
end

print("== Reading controls (tap in the middle, as on iPhone)")
do
    local rui = makeReader("/mnt/us/books/Uno, nessuno e centomila.epub", "crengine")
    rui.registerTouchZones = function(self, zones) self._zones = zones end
    rui.getCurrentPage = function() return 45 end
    rui.bookmark = { marked = false,
        getCurrentPageNumber = function() return 45 end,
        isPageBookmarked = function(self) return self.marked end }
    rui.annotation = { getNumberOfAnnotations = function() return 3 end }
    rui.link = { hit = false, onTap = function(self) return self.hit end }
    rui.highlight.onTap = function() return false end
    local rp = newPlugin(rui)
    rp.path = PLUGIN
    local z = rui._zones and rui._zones[1]
    check("center tap zone registered before page turns", z and z.id == "librimela_center_tap" and z.ges == "tap"
        and z.overrides[1] == "tap_forward" and z.overrides[2] == "tap_backward"
        and z.screen_zone.ratio_x == 0.25 and z.screen_zone.ratio_w == 0.5)
    shown = {}
    rui.link.hit = true
    check("a link under the finger keeps working (no controls)", z.handler({ pos = {} }) == true and #shown == 0)
    rui.link.hit = false
    check("tap in the middle: controls shown", z.handler({ pos = {} }) == true and shown[#shown] and shown[#shown].mode == "chrome")
    local ctl = shown[#shown]
    do -- ✕ and ☰ keep a margin from the screen edge (on the Kindle they touched the bezel)
        local U = require("librimela/ui")
        local e, h = U.px(U.SIZE.edge), U.px(U.SIZE.band_h)
        check("top strip: margin above ✕, same total height (covers no more text)", ctl.top.padding_top == e and (ctl.top.padding_bottom or 0) == 0 and ctl.top.height == h)
        check("bottom strip: margin below ☰, same total height", ctl.bottom.padding_bottom == e and (ctl.bottom.padding_top or 0) == 0 and ctl.bottom.height == h)
        check("small round buttons fit with the margin", U.px(U.SIZE.round_small) <= h - e)
    end
    local C = require("librimela/controls")
    check("D6.1 power sheet: a tap right after opening does nothing", C.tapReady(10.0, 10.1) == false)
    check("D6.1 power sheet: later taps act; no clock -> act", C.tapReady(10.0, 10.5) == true and C.tapReady(nil, 1) == true)
    local info = C.info(rui)
    check("top strip: pages left in the chapter", info.left_text == "7 pagine rimanenti nel capitolo", info.left_text)
    check("bottom strip: page X of Y and percent", info.page_text == "45 di 312" and info.percent == 14, info.page_text .. " " .. info.percent)
    rui.toc.getChapterPagesLeft = function() return 0 end
    check("last page of the chapter", C.info(rui).left_text == "Ultima pagina del capitolo")
    rui.toc.getChapterPagesLeft = function() return 7 end
    local function find(w, name)
        if type(w) ~= "table" then return nil end
        if w.name == name and w.callback then return w end
        for _, c in ipairs(w) do local r = find(c, name) if r then return r end end
        for _, k in ipairs({ "top", "bottom", "menu" }) do if rawget(w, k) then local r = find(w[k], name) if r then return r end end end
        return nil
    end
    check("chrome: ✕ and ☰ buttons", find(ctl, "close") and find(ctl, "menu"))
    find(ctl, "menu").callback()
    check("☰ opens the reading menu", ctl.mode == "menu")
    local names = {}
    for _, n in ipairs({ "toc", "bookmarks", "search", "themes", "goto", "rotate", "viewmode", "bookmark", "power" }) do
        if not find(ctl, n) then table.insert(names, n) end
    end
    check("menu: Indice, Segnalibri, Cerca, Temi + Vai a pagina, Ruota, Pagine/Scorrimento, Segnalibro, ⏻", #names == 0, table.concat(names, ","))
    calls = {}
    find(ctl, "toc").callback()
    check("Indice -> KOReader's table of contents, menu closed", called("event ShowToc") and called("close"))
    calls = {}
    find(ctl, "search").callback()
    check("Cerca nel libro -> full-text search", called("event ShowFulltextSearchInput"))
    local file0 = rui.document.file
    rui.document.file = "/mnt/us/comics/Fumetto.cbz"
    ctl:rebuild()
    check("comic (CBZ): no «Cerca nel libro», the other pills stay",
        find(ctl, "search") == nil and find(ctl, "toc") and find(ctl, "themes") and find(ctl, "goto"))
    rui.document.file = file0
    ctl:rebuild()
    check("book again: «Cerca nel libro» back", find(ctl, "search") ~= nil)
    check("menu width: same in portrait and landscape (78% of the short side)",
        C.menuWidth(1272, 1696) == 992 and C.menuWidth(1696, 1272) == 992)
    calls = {}
    find(ctl, "goto").callback()
    check("Vai a pagina -> go-to dialog", called("event ShowGotoDialog"))
    calls = {}
    find(ctl, "rotate").callback()
    check("Ruota -> IterateRotation (device event)", called("sendEvent IterateRotation"))
    calls = {}
    find(ctl, "bookmark").callback()
    check("Segnalibro -> ToggleBookmark", called("event ToggleBookmark"))
    calls = {}
    find(ctl, "viewmode").callback()
    check("Pagine/Scorrimento (book) -> view_mode config + SetViewMode scroll", called("event ConfigChange") and called("event SetViewMode scroll"))
    calls = {}
    find(ctl, "power").callback()
    check("⏻ repaints the page under the menu (no pills left on screen)", called("setDirty-on reader"))
    check("⏻ shows the power card", ctl.mode == "power" and find(ctl, "suspend") and find(ctl, "restart") and find(ctl, "exit") and find(ctl, "poweroff"))
    calls = {}
    find(ctl, "poweroff").callback()
    check("Spegni: card closed first, nothing sent to the window on top", called("close") and not called("sendEvent RequestPowerOff"))
    runTicks()
    check("Spegni -> UIManager:askForPowerOff (as KOReader's Exit menu)", called("askForPowerOff"))
    calls = {}
    find(ctl, "suspend").callback()
    runTicks()
    check("Sospendi -> UIManager:suspend", called("suspend") and not called("sendEvent RequestSuspend"))
    calls = {}
    find(ctl, "restart").callback()
    runTicks()
    check("Riavvia -> Restart broadcast to every window (DeviceListener of FM or reader)", called("broadcast Restart"))
    calls = {}
    find(ctl, "exit").callback()
    runTicks()
    check("Esci -> Exit broadcast", called("broadcast Exit"))
    runTicks(); runTicks()
    check("Esci: KOReader's windows gone -> quit (LibriMela's windows kept it open)", called("quit"))
    do
        local um = { quit = function() rec("quit") end }
        calls = {}
        check("Esci: FileManager still open -> no quit", C.finishExit(um, { instance = {} }, {}) == false and not called("quit"))
        check("Esci: reader still open -> no quit", C.finishExit(um, {}, { instance = {} }) == false and not called("quit"))
        check("Esci: neither open -> quit", C.finishExit(um, {}, {}) == true and called("quit"))
    end
    ctl:setMode("chrome")
    calls = {}
    find(ctl, "close").callback()
    check("✕ closes the book (Home)", called("event Home"))
    check("no back arrow without a previous position", findTap(ctl, "back") == nil)
    rui.link.location_stack = { { page = 3 } }
    ctl:rebuild()
    calls = {}
    findTap(ctl, "back").callback()
    check("back arrow top-left -> previous position (GoBackLink, iOS 26)", called("event GoBackLink true"))
    rui.link.location_stack = nil
    calls = {}
    ctl:onTapClose()
    check("tap elsewhere closes the controls", called("close"))
    require("librimela/settings").save("feature_center_controls", false)
    shown = {}
    check("option off: the middle tap turns the page again", z.handler({ pos = {} }) == false and #shown == 0)
    require("librimela/settings").save("feature_center_controls", nil)
    -- comics: view mode goes through the paged-document option
    local cmx = makeReader("/mnt/us/Tascabile/Berserk/Capitolo 9.cbz", "mupdf")
    cmx.getCurrentPage = function() return 3 end
    local cpm = newPlugin(cmx)
    cpm.path = PLUGIN
    cpm:showControls("menu")
    local cctl = shown[#shown]
    calls = {}
    find(cctl, "viewmode").callback()
    check("Pagine/Scorrimento (comic) -> page_scroll config + SetScrollMode", cmx.view.page_scroll == true and called("event SetScrollMode true"))
    check("actions: controls, menu and ⏻ (⏻ also from the library)", dispatcher_actions.librimela_controls and dispatcher_actions.librimela_menu
        and dispatcher_actions.librimela_power and dispatcher_actions.librimela_power.general == true)
    local fmp = newPlugin({ menu = { registerToMainMenu = function() end } })
    fmp.path = PLUGIN
    shown = {}
    fmp:onLibriMelaPower()
    local sheet = shown[#shown]
    check("library: ⏻ opens the power sheet (4.13: «Annulla» is the sheet's own)", sheet and find(sheet, "poweroff") and find(sheet, "sheet_done"))
    calls = {}
    find(sheet, "exit").callback()
    runTicks()
    check("library: Esci da KOReader -> Exit broadcast", called("broadcast Exit"))
    runTicks(); runTicks()
    check("library: Esci da KOReader -> KOReader quits", called("quit"))
end

print("== UI pieces for API 1.3")
do
    local UI = require("librimela/ui")
    check("badgeText: numbers > 0, 99+, strings, nothing for 0/nil/''",
        UI.badgeText(3) == "3" and UI.badgeText(120) == "99+" and UI.badgeText("new") == "new"
        and UI.badgeText(0) == nil and UI.badgeText(nil) == nil and UI.badgeText("") == nil and UI.badgeText(-2) == nil)
    -- UI API 1.5 (Tascabile requests 10, 11)
    check("1.5: a count written as digits is a number (\"294\" -> 99+)", UI.badgeText("294") == "99+"
        and UI.badgeText("7") == "7" and UI.badgeText("0") == nil and UI.badgeText("new") == "new")
    check("1.5: orange of the tokens = UI.ACCENT", UI.ACCENT == "#C2410C")
    -- X-3 (4.17.0): thicker orange marks with the colours on only
    do
        local T, was = require("librimela/tokens"), UI.colorOn
        UI.colorOn = function() return false end
        check("X-3: black and white: today's lengths", UI.len("accent_bar") == 3 and UI.len("mark") == 9 and UI.len("track_h") == 5)
        UI.colorOn = function() return true end
        check("X-3: colours on: thicker marks", UI.len("accent_bar") == 5 and UI.len("mark") == 12 and UI.len("track_h") == 7
            and UI.len("rule_heavy") == T.LENGTH.rule_heavy)
        UI.colorOn = was
    end
    local okb, errb = pcall(function()
        local inside = UI.round{ icon = "search", size = 46, icon_size = 22, badge = 294, callback = function() end }
        local outside = UI.round{ icon = "search", size = 46, icon_size = 22, badge = 294, badge_outside = true, callback = function() end }
        assert(inside and outside)
        local si, so = inside[1].dimen, outside[1].dimen
        assert(si and so and so.w > si.w and so.h > si.h, "badge_outside: larger by half the disc")
    end)
    check("1.5: badge outside the icon builds and grows the widget", okb, errb)
    local ok, err = pcall(function()
        assert(UI.round{ icon = "search", size = 46, icon_size = 22, badge = "7", callback = function() end })
        assert(UI.round{ icon = "search", size = 46, icon_size = 22, callback = function() end })
        assert(UI.progress{ width = 400, value = 0.5 })
        assert(UI.progress{ width = 400, value = 2, show_percent = true })
        assert(UI.progress{ width = 400, value = 0 })
        assert(UI.emptyState{ width = 600, icon = "warning", title = "Errore", text = "Riprova più tardi",
            action_label = "Riprova", on_action = function() end })
        assert(UI.emptyState{ width = 600, height = 400, title = "Vuoto" })
        assert(UI.backButton{ callback = function() end, label = "Indietro" })
        assert(UI.backButton{ callback = function() end })
        assert(UI.row{ width = 600, label = "Fonte", subtitle = "MangaDex", switch = true })
    end)
    check("round badge, progress, empty/error state, back button, row subtitle build", ok, err)
    local r = UI.row{ width = 600, label = "Fonte", subtitle = "x" }
    check("row with subtitle is taller (66 px)", r.dimen and r.dimen.h == UI.px(66))
end

print("== D7 accent (mockup Colorsoft)")
do
    local UI = require("librimela/ui")
    check("invertHex: orange <-> its inverse, bad input untouched", UI.invertHex("#E8590C") == "#17A6F3"
        and UI.invertHex("#17A6F3") == "#E8590C" and UI.invertHex("nero") == "nero")
    check("isChromatic: orange yes, greys no", UI.isChromatic("#E8590C") and not UI.isChromatic("#D2D2D2")
        and not UI.isChromatic("#000000") and not UI.isChromatic("x"))
    check("paintHex: grey mode -> nil (ink), colour day -> itself, night -> inverted (stays orange on screen)",
        UI.paintHex("#E8590C", false, false) == nil and UI.paintHex("#E8590C", true, false) == "#E8590C"
        and UI.paintHex("#E8590C", true, true) == "#17A6F3")
    check("paintHex: greys follow the night (never pre-inverted)", UI.paintHex("#E6E6E6", true, true) == "#E6E6E6")
    local ok, err = pcall(function()
        local t = UI.Track:new{ width = 100, height = 4, value = 0.3 }
        assert(t:getSize().w == 100 and t:getSize().h == 4)
        assert(UI.trackWithPercent(200, 0.42))
        assert(UI.capsuleButton{ text = "Filtri · 2", width = 150, active = true, callback = function() end })
        assert(UI.capsuleButton{ text = "Recenti", width = 150, callback = function() end })
        assert(UI.Tint:new{ UI.icon("library", 28) })
    end)
    check("D7 pieces build (track, track with %, capsules, tint)", ok, err)
    -- mutation of the review 4.10.37 + 0.43.2 (15/12/2026): the bar's percent keeps its name
    local okP, named, plain = pcall(function()
        local a, b2 = UI.trackWithPercent(200, 0.17, { label = "serie" }), UI.trackWithPercent(200, 0.17)
        return a[2][1].text, b2[2][1].text
    end)
    check("guard: trackWithPercent: «serie 17%» with a label, «17%» without", okP and named == "serie 17%" and plain == "17%",
        tostring(named) .. " / " .. tostring(plain))
    -- the slider's filled part is a frame around an empty span (0 x 0): the tint
    -- must use the size it is given, or it falls back to black (seen in the emulator)
    local okT, tint = pcall(function()
        local FrameContainer = require("ui/widget/container/framecontainer")
        local VerticalSpan = require("ui/widget/verticalspan")
        return UI.Tint:new{ width = 120, height = 8,
            FrameContainer:new{ width = 120, height = 8, padding = 0, bordersize = 0, VerticalSpan:new{ width = 0 } } }
    end)
    check("tint: explicit size wins over the child's", okT and tint:getSize().w == 120 and tint:getSize().h == 8, tint)
    local okS, sl = pcall(UI.slider, { width = 600, value = 22, min = 12, max = 40, left_text = "A−", right_text = "A+",
        on_change = function() end })
    check("slider: builds with A− / A+", okS and sl ~= nil, sl)
    do -- L12: the real value is between two steps: tapping the step shown sets it
        local got
        local function mid(between)
            got = nil
            local s = UI.slider({ width = 600, name = "l12", value = 5, min = 1, max = 9, between = between,
                on_change = function(v) got = v end })
            findTap(s, "l12").callback() -- no position: the middle of the track = step 5
            return got
        end
        check("L12: a tap on the step shown counts when the real value is another one", mid(true) == 5)
        check("guard: L12: it does nothing when the value is that step", mid(nil) == nil)
        local s = UI.slider({ width = 600, name = "l12", value = 9, min = 1, max = 9, between = true,
            on_change = function(v) got = v end })
        got = nil
        findTap(s, "l12_more").callback()
        check("guard: L12: «+» at the end of the scale does not go back to the last step", got == nil)
    end
    local okW, W = pcall(require, "librimela/standalone/widgets")
    check("widgets module loads", okW, W)
    if okW and type(W) == "table" and W.listByline then
        check("row byline: author · source for provider items",
            W.listByline({ authors = "Eiichiro Oda", source = "MangaWorld", ext = true }) == "Eiichiro Oda · MangaWorld"
            and W.listByline({ authors = "Frank Herbert", source = "x" }) == "Frank Herbert" and W.listByline({}) == nil)
        check("row density: 6 rows on the Colorsoft page", W.LIST_ROW_H <= 76)
    end
end

print("== Home: titoli e autori accorciati meglio (4.10.2)")
do
    local W = require("librimela/standalone/widgets")
    check("authors: one", W.authorsText("Frank Herbert") == "Frank Herbert")
    check("authors: several -> first e altri", W.authorsText("Neil Gaiman\nTerry Pratchett") == "Neil Gaiman e altri"
        and W.authorsText("\n  A  \n\nB\n") == "A e altri")
    check("authors: blank -> empty, not a string -> as is", W.authorsText("\n \n") == "" and W.authorsText(nil) == nil)
    local function upto(n) return function(t) return #t <= n end end
    -- the one pager of Libreria, Cronologia, Titoli and Annotazioni (W.pager)
    do
        local PW, PUI = W, require("librimela/ui")
        local round, drawn, went = PUI.round, {}, {}
        PUI.round = function(o) drawn[#drawn + 1] = o; return round(o) end
        local screen = { pages = 3, goPage = function(_, n) went[#went + 1] = n end }
        local function pager(page, opts)
            drawn = {}
            local bottom = {}
            PW.pager(bottom, screen, page, 1000, 60, "x:", opts)
            local names = {}
            for i, o in ipairs(drawn) do names[i] = o.name .. "/" .. o.size end
            return table.concat(names, " "), #bottom
        end
        local first, parts = pager(1)
        check("S-11: page arrows of 44, first page: only the next one", first == "x:next/44" and parts == 2, first)
        check("pager: last page: only the previous one", pager(3) == "x:prev/44")
        check("pager: middle page: both, each goes to its page", pager(2) == "x:prev/44 x:next/44"
            and (function() drawn[1].callback(); drawn[2].callback(); return went[1] == 1 and went[2] == 3 end)())
        local small, only = pager(2, { arrow = 40, no_rule = true })
        check("pager of the annotations: arrows of 40, no rule", small == "x:prev/40 x:next/40" and only == 1, small)
        PUI.round = round
    end
    check("fitParts: whole parts, no …", W.fitParts("1 nuovo · Cap. 180 · 25%", upto(20)) == "1 nuovo · Cap. 180")
    check("fitParts: fits -> unchanged; first part always stays",
        W.fitParts("Libro · 8%", upto(40)) == "Libro · 8%" and W.fitParts("Fumetto · 17%", upto(3)) == "Fumetto")
    local function read(f) local h = io.open(PLUGIN .. "/" .. f, "r"); local t = h and h:read("*a") or ""; if h then h:close() end; return t end
    local src = read("librimela/standalone/widgets.lua")
    -- 4.10.16 (group 4, item 11): the kind stays, it gives way only without room
    -- D98: the big card of the Home
    check("card: two-line title with ellipsis, the card grows with it (never cuts the button)",
        src:find("height_adjust = true, height_overflow_show_ellipsis = true", 1, true)
        and src:find("local inner_h = math.max(ch, info:getSize().h)", 1, true) and true or false)
    check("card: authors via authorsText; tile caption via fitParts",
        src:find("W.authorsText(o.authors)", 1, true)
        and src:find("W.fitParts(o.caption or", 1, true) and true or false)
end

do -- backup: a copy counts only if it really happened (S-11)
    local B = require("librimela/backup")
    local sizes = { ["/a"] = 5, ["/b"] = 5, ["/c"] = 3 }
    local attr = function(p) return sizes[p] end
    check("backup copy: same size counts", B.copyChecked("/a", "/b", function() return nil end, attr))
    check("backup copy: an error from copyFile fails", not B.copyChecked("/a", "/b", function() return "no space" end, attr))
    check("backup copy: a raising copy fails", not B.copyChecked("/a", "/b", function() error("boom") end, attr))
    check("backup copy: a short copy fails", not B.copyChecked("/a", "/c", function() return nil end, attr))
    check("backup copy: a missing destination fails", not B.copyChecked("/a", "/z", function() return nil end, attr))

    local real = B.copyChecked
    local done_before = Settings.read("file_backup_done")
    Settings.save("file_backup_done", nil)
    B.copyChecked = function() return false end
    local rmdirs = {}
    lfs.rmdir = function(p) rmdirs[#rmdirs + 1] = p; return true end
    local ok, gone_dest, failed_names = B.fileBackup()
    lfs.rmdir = nil
    B.copyChecked = real
    check("backup: a failed copy is not marked as done", ok == false and Settings.read("file_backup_done") == nil
        and type(failed_names) == "table" and #failed_names >= 1, failed_names and #failed_names)
    check("backup: the incomplete folder is removed (4.10.9)", gone_dest == nil and #rmdirs == 1
        and rmdirs[1]:find("librimela_backup/", 1, true))
    local ok2 = B.fileBackup()
    check("backup: retried and marked when the copies succeed", ok2 == true and Settings.read("file_backup_done") ~= nil)
    if done_before then Settings.save("file_backup_done", done_before) end
end

do -- 4.10.7: in the native interface no class hook of the standalone one is installed
    local Router = require("librimela/standalone/router")
    local before = Settings.read("ui_mode")
    Settings.save("ui_mode", "native")
    local TMR = package.loaded["librimela/touch_menu"]
    local hooks_before = TMR and TMR._hooks
    check("native: standaloneOn false, class hooks and drawer skipped",
        Router.isStandalone() == false and plugin.standaloneOn() == false
        and plugin:installClassHooks() == false and plugin:installDrawer() == false
        and plugin:installStandaloneHooks() == false
        and (package.loaded["librimela/touch_menu"] == nil or package.loaded["librimela/touch_menu"]._hooks == hooks_before))
    Settings.save("ui_mode", before)
end

print("== Ricerca dei font ricordata (A-10)")
do
    local FL = require("fontlist")
    local Typo = require("librimela/typography")
    local saved = FL.fontinfo
    FL.fontinfo = { ["/f/Prova-Regular.ttf"] = { { name = "Prova" } }, ["/f/Prova-Bold.ttf"] = { { name = "Prova", bold = true } } }
    check("fontFile: regular and bold found", Typo.fontFile("Prova") == "/f/Prova-Regular.ttf"
        and Typo.fontFile("Prova", "bold") == "/f/Prova-Bold.ttf")
    FL.fontinfo["/f/Prova-Regular.ttf"] = nil
    check("fontFile: same list -> remembered answer", Typo.fontFile("Prova") == "/f/Prova-Regular.ttf")
    check("fontFile: a missing face is remembered as missing", Typo.fontFile("Assente") == nil and Typo.fontFile("Assente") == nil)
    FL.fontinfo = { ["/g/Prova-Regular.ttf"] = { { name = "Prova" } } }
    check("fontFile: new list -> looked up again", Typo.fontFile("Prova") == "/g/Prova-Regular.ttf"
        and Typo.fontFile("Prova", "bold") == nil)
    FL.fontinfo = saved
end

print("== Un solo helper per gli hook di classe (librimela/hooks)")
do
    local H = require("librimela/hooks")
    local list = {}
    local C = { a = function() return "orig" end }
    check("hooks: missing class -> false", H.hook(list, nil, "a", function(o) return o end) == false and #list == 0)
    check("hooks: missing method -> false", H.hook(list, C, "zz", function(o) return o end) == false and #list == 0)
    local orig = C.a
    check("hooks: wrap recorded with its original",
        H.hook(list, C, "a", function(o) return function() return "mine:" .. o() end end) and C.a() == "mine:orig" and list[1][3] == orig)
    local theirs = function() return "theirs" end
    C.a = theirs -- another plugin wrapped on top of ours
    H.unhook(list)
    check("hooks: unhook leaves a wrapper of others in place", C.a == theirs)
    local list2, D = {}, { b = function() end }
    local origB = D.b
    H.hook(list2, D, "b", function(o) return function() return o() end end)
    H.unhook(list2)
    check("hooks: unhook puts the original back", D.b == origB)
    local function read(f)
        local fh = io.open(PLUGIN .. "/librimela/" .. f, "r"); local s = fh and fh:read("*a") or ""; if fh then fh:close() end; return s
    end
    local copies = 0
    for _, f in ipairs({ "dialogs.lua", "touch_menu.lua", "annotations.lua" }) do
        local s = read(f)
        if s:find("table.insert(%u+%._hooks, {") or s:find("h%[1%]%[h%[2%]%] = h%[3%]") then copies = copies + 1 end
    end
    check("hooks: dialogs, touch_menu and annotations use the shared helper (no copies)", copies == 0, copies)
end

print("== Diagnostica: stato degli hook di classe")
do
    package.loaded["main"] = nil
    local AB = dofile(PLUGIN .. "/main.lua")
    local mods = { dialogs = "installed", reader_tab = "installed", touch_menu = "installed", annotations = "installed" }
    local saved = {}
    local state = { dialogs = true, reader_tab = true, touch_menu = false, annotations = true, config = false }
    for m, fn in pairs(mods) do
        local M = require("librimela/" .. m)
        saved[m] = M[fn]
        M[fn] = function() return state[m] end
    end
    local RT = require("librimela/reader_tab")
    local savedC = RT.configInstalled
    RT.configInstalled = function() return state.config end
    local lines = AB.hookStatusLines()
    local text = table.concat(lines, "\n")
    check("diagnostica: one entry per hook module, installed or not",
        text:find("dialogs sì", 1, true) and text:find("reader_tab sì", 1, true) and text:find("touch_menu no", 1, true)
            and text:find("config_panel no", 1, true) and text:find("annotations sì", 1, true), text)
    check("diagnostica: goto_sheet, selection, dictionary, book_search listed too",
        text:find("goto_sheet ", 1, true) and text:find("selection ", 1, true) and text:find("dictionary ", 1, true)
            and text:find("book_search ", 1, true), text)
    RT.configInstalled = function() error("boom") end
    check("diagnostica: an error in a check reads «no», never breaks the window",
        table.concat(AB.hookStatusLines(), "\n"):find("config_panel no", 1, true) ~= nil)
    for m, fn in pairs(mods) do require("librimela/" .. m)[fn] = saved[m] end
    RT.configInstalled = savedC
    -- real reader_tab: the ConfigDialog hook is reported with the drawer
    local CD = { update = function() end }
    local RM = { setUpdateItemTable = function() end, onShowMenu = function() end, _getTabIndexFromLocation = function() return 1 end }
    local TM = { updateItems = function() end }
    local was = RT.installed()
    if not was then
        RT.install({ path = PLUGIN }, RM, TM, CD)
        check("diagnostica: config_panel installed with reader_tab's ConfigDialog hook", RT.configInstalled() == true)
        RT.uninstall()
        check("diagnostica: config_panel off after uninstall", RT.configInstalled() == false)
    end
    local p = newPlugin({ menu = { registerToMainMenu = function() end } })
    local ok, err = pcall(p.showDiagnostics, p)
    check("diagnostica: the window opens with the hook lines", ok, err)
end

print("== Metodi di KOReader agganciati: tools/koreader-hooks.txt generato dai moduli")
do
    -- Every hook module is installed with recording classes: each KOReader module it asks
    -- for is a table where any method exists, so the conditional hooks are installed too.
    -- The methods it replaced are the list the CI checks on the supported KOReader tags
    -- (.github/workflows/ci.yml, job koreader-hooks). LM_WRITE_HOOKS=1 rewrites the file.
    local real_require = require
    local proxies = {}
    local function proxy(path)
        if not proxies[path] then
            proxies[path] = setmetatable({}, { __index = function(_, k)
                if type(k) == "string" then return function() end end
            end })
        end
        return proxies[path]
    end
    local mods = { "dialogs", "touch_menu", "annotations", "reader_tab", "goto_sheet", "selection", "dictionary", "book_search" }
    for _, m in ipairs(mods) do real_require("librimela/" .. m).uninstall() end
    require = function(path) -- luacheck: ignore 121
        if type(path) == "string" and not path:find("^librimela") then return proxy(path) end
        return real_require(path)
    end
    local ok, err = pcall(function()
        local DL, TMR, AN, RT = real_require("librimela/dialogs"), real_require("librimela/touch_menu"),
            real_require("librimela/annotations"), real_require("librimela/reader_tab")
        assert(DL.install(), "dialogs")
        assert(TMR.install(), "touch_menu")
        assert(AN.install(), "annotations")
        assert(RT.installFM({ path = PLUGIN }), "reader_tab")
        assert(real_require("librimela/goto_sheet").install(), "goto_sheet")
        assert(real_require("librimela/selection").install(), "selection")
        assert(real_require("librimela/dictionary").install(), "dictionary")
        assert(real_require("librimela/book_search").install(), "book_search")
    end)
    require = real_require -- luacheck: ignore 121
    local lines = {}
    for path, P in pairs(proxies) do
        for k, v in pairs(P) do
            if type(v) == "function" then table.insert(lines, path .. " " .. k) end
        end
    end
    table.sort(lines)
    local status = table.concat(plugin.hookStatusLines(), "\n")
    check("diagnostica: the hooks installed read «sì»", status:find("goto_sheet sì", 1, true) and status:find("selection sì", 1, true)
        and status:find("dictionary sì", 1, true) and status:find("book_search sì", 1, true), status)
    for _, m in ipairs(mods) do real_require("librimela/" .. m).uninstall() end
    check("hook list: every module installed on recording classes", ok and #lines > 0, err)
    local text = "# KOReader methods wrapped by LibriMela's class hooks (module path, method).\n"
        .. "# Generated by tools/test_librimela.lua from the hook modules: LM_WRITE_HOOKS=1 rewrites it.\n"
        .. table.concat(lines, "\n") .. "\n"
    local file = PLUGIN .. "/../../../../tools/koreader-hooks.txt"
    if os.getenv("LM_WRITE_HOOKS") == "1" then
        local fh = assert(io.open(file, "wb")); fh:write(text); fh:close()
        print("  written: tools/koreader-hooks.txt (" .. #lines .. " methods)")
    end
    local fh = io.open(file, "rb"); local cur = fh and fh:read("*a") or ""; if fh then fh:close() end
    check("hook list: tools/koreader-hooks.txt matches the hook modules (LM_WRITE_HOOKS=1 to update)", cur == text,
        #lines .. " methods")
    for _, need in ipairs({ "apps/reader/modules/readermenu _getTabIndexFromLocation", "ui/widget/keyvaluepage _populateItems",
                            "ui/widget/button _undoFeedbackHighlight" }) do
        local found = false
        for _, l in ipairs(lines) do if l == need then found = true end end
        check("hook list: " .. need, found)
    end
end

print("== Header of backup.lua says what the plugin touches (review LM-core M11, 4.10.18)")
do
    local f = io.open(PLUGIN .. "/librimela/backup.lua", "r")
    local src = f and f:read("*a") or ""; if f then f:close() end
    local head = src:match("^%-%-%[%[(.-)%]%]") or ""
    check("M11: the copy of profiles.lua is listed", head:find("profiles.lua", 1, true) ~= nil)
    check("M11: no 'never modified' for highlights and notes", not head:find("never modified", 1, true))
    for _, k in ipairs({ "KOReader's own API", "abx_layout_before" }) do
        check("M11: the header names " .. k, head:find(k, 1, true) ~= nil)
    end
    -- 4.10.20 (review of block A): the two keys the old header already named, checked on
    -- what M11 corrected: abx_weight_added is written by itself (not on request), and
    -- summary.status covers «Da leggere» and the way back to "reading"
    check("M11: abx_weight_added is said to be written automatically",
        head:find("abx_weight_added, written automatically", 1, true) ~= nil)
    check("M11: summary.status covers «Da leggere» and the way back",
        head:find('«Da leggere» = "new", set back to "reading"', 1, true) ~= nil)
end

print("== Back from a book: one full refresh (final test of 4.10.35, O2)")
do
    -- the reader closes with a "full" refresh and shows a new FileManager; LibriMela's Home
    -- (or another screen) must be shown when the FileManager is (its Show event), so both
    -- go in the same repaint, not one tick later with a second flash
    local G = require("librimela/standalone/glue")
    local APIu2 = require("librimela/integration/ui")
    local orig, prev_plugin = G.onFileManager, APIu2._plugin
    local n = 0
    G.onFileManager = function() n = n + 1 end
    local fm = setmetatable({ ui = {}, path = PLUGIN, installDrawer = function() end, autoCheckUpdates = function() end },
        { __index = plugin })
    local saved_welcome = Settings.read("welcome_shown")
    Settings.save("welcome_shown", true)
    ticks = {}
    fm:initFileManager()
    check("O2: nothing shown while the FileManager is being built", n == 0)
    if fm.onShow then fm:onShow() end
    check("O2: the screen is shown with the FileManager's Show event, in the same repaint", n == 1, tostring(n))
    runTicks()
    check("O2: ... and not a second time on the next tick", n == 1, tostring(n))
    local fm2 = setmetatable({ ui = {}, path = PLUGIN, installDrawer = function() end, autoCheckUpdates = function() end },
        { __index = plugin })
    fm2:initFileManager()
    runTicks()
    check("O2: without a Show event, the next tick still shows it (as before)", n == 2, tostring(n))
    if fm2.onShow then fm2:onShow() end
    check("O2: a later Show event does not show it again", n == 2, tostring(n))
    if plugin.onShow then plugin:onShow() end
    check("O2: the reader's own Show event shows nothing", n == 2, tostring(n))
    G.onFileManager = orig
    APIu2._setPlugin(prev_plugin)
    Settings.save("welcome_shown", saved_welcome)
end

print("== S-10: one entry per setting, the fallbacks in «Se qualcosa non va» (14/12/2026)")
do
    local items = {}
    plugin:addToMainMenu(items)
    local all = {} -- text -> list of items, the whole tree
    local function walk(list, depth)
        if depth > 6 or type(list) ~= "table" then return end
        for _, it in ipairs(list) do
            local text = it.text or (it.text_func and it.text_func()) or ""
            all[text] = all[text] or {}
            table.insert(all[text], it)
            local sub = it.sub_item_table
            if not sub and it.sub_item_table_func then
                local ok, r = pcall(it.sub_item_table_func)
                sub = ok and r or nil
            end
            walk(sub, depth + 1)
        end
    end
    walk(items.librimela.sub_item_table_func(), 1)
    local function count(text) return all[text] and #all[text] or 0 end
    for _, gone in ipairs({ "Intestazione in alto (titolo · capitolo)", "Menu di selezione come Apple Books",
                            "Fumetti a colori reali in modalità notte", "Niente lampo a colori sulle immagini (libri)",
                            "Esporta evidenziazioni e note (Markdown)", "Tendina del libro" }) do
        check("S-10: no more «" .. gone .. "»", count(gone) == 0)
    end
    for _, kept in ipairs({ "Intestazione in alto (come Apple Books)", "Ordine del menu di selezione come Apple Books",
                            "Colori reali in modalità notte", "Libri: lampo a colori sulle pagine con immagini" }) do
        check("S-10: «" .. kept .. "» once", count(kept) == 1, tostring(count(kept)))
    end
    local spare = all["Se qualcosa non va"] and all["Se qualcosa non va"][1]
    check("S-10: a submenu «Se qualcosa non va»", spare ~= nil and count("Se qualcosa non va") == 1)
    local inside = {}
    if spare then
        local sub = spare.sub_item_table or spare.sub_item_table_func()
        for _, it in ipairs(sub) do inside[it.text] = true end
    end
    for _, sw in ipairs({ "LibriMela attivo", "Temi di lettura", "CSS editoriale", "Tendina del libro nel menu in alto",
                          "Apri il menu in alto sulla tendina", "Menu in alto e in basso separati",
                          "Menu inferiore del lettore ridisegnato", "Menu e finestre di KOReader ridisegnati" }) do
        check("S-10: «" .. sw .. "» only in «Se qualcosa non va»", inside[sw] and count(sw) == 1, tostring(count(sw)))
    end
    check("S-10: «Azioni rapide» still in the menu", count("Azioni rapide") == 1)
    -- the image flash: one switch for the two old keys, the saved values give its state
    local flash = all["Libri: lampo a colori sulle pagine con immagini"][1]
    local k0, c0 = Settings.read("kaleido_image_flash"), Settings.read("feature_calm_images")
    Settings.save("kaleido_image_flash", nil); Settings.save("feature_calm_images", nil)
    check("S-10: flash off by default (as before: calm images on)", flash.checked_func() == false)
    Settings.save("feature_calm_images", false) -- «Niente lampo…» switched off on the Kindle
    check("S-10: «Niente lampo» off kept: the flash shows on", flash.checked_func() == true)
    flash.callback()
    check("S-10: switched off: no flash with both keys", flash.checked_func() == false
        and Settings.feature("calm_images") and not Settings.isOn("kaleido_image_flash"))
    flash.callback()
    check("S-10: switched on: the flash", flash.checked_func() == true and Settings.isOn("kaleido_image_flash"))
    Settings.save("kaleido_image_flash", k0); Settings.save("feature_calm_images", c0)
    -- the export: the button of «Indice e annotazioni» does what the menu entry did
    local X = require("librimela/extras")
    local AN = require("librimela/annotations")
    local x0, got = X.exportHighlights, nil
    X.exportHighlights = function(u) got = u end
    local fake = setmetatable({ ui = plugin.ui }, { __index = AN })
    pcall(AN.export, fake)
    X.exportHighlights = x0
    check("S-10: «Esporta annotazioni» = the Markdown export of the menu (one export)", got == plugin.ui)
end

print("== S-03 / S-09 / S-11: confirmations and updates (UX analysis, 14/12/2026)")
do
    local Settings = require("librimela/settings")
    -- S-03: deleting an annotation deletes no file: at once, with a notice
    local AN = require("librimela/annotations")
    local Act = require("librimela/actions")
    local Nav = require("librimela/standalone/nav")
    local BA = require("librimela/standalone/book_actions")
    local a = { text = "una frase", drawer = "lighten", chapter = "Uno", pos0 = "x", page = 3 }
    local removed, asked, said, items
    local fake = setmetatable({ ui = { bookmark = {
            removeItem = function(_, item, i) removed = { item, i } end } },
        annotations = function() return { a } end, refresh = function() end }, { __index = AN })
    local s_show, s_notify = Act.show, BA.notify
    Act.show = function(o) items = o.items end
    BA.notify = function(t) said = t end
    Nav.confirm_hook = function() asked = true end
    pcall(AN.showItemMenu, fake, a)
    local del
    for _, it in ipairs(items or {}) do if it.text == "Elimina" then del = it end end
    if del then pcall(del.callback) end
    Act.show, BA.notify, Nav.confirm_hook = s_show, s_notify, nil
    check("S-03: «Elimina» of an annotation: at once, no confirmation", del ~= nil and not asked
        and removed and removed[1] == a and removed[2] == 1)
    check("S-03: a notice says what was deleted", type(said) == "string" and said:find("eliminat", 1, true) ~= nil, said)

    -- S-11: «Non ora» postpones (the next automatic check is a day later); skipping a
    -- version is its own button
    local fmu = { menu = { registerToMainMenu = function() end } }
    local pu = newPlugin(fmu)
    pu.path = "/k/plugins/librimela.koplugin"
    pu._updater_env = fakeEnv({ version = "99.0.0" })
    Settings.save("update_skipped", nil)
    shown = {}
    pu:offerUpdate({ version = "99.0.0", notes = "" }, true)
    local box = shown[#shown]
    if box.cancel_callback then box.cancel_callback() end -- KOReader's default does nothing
    check("S-11: «Non ora» skips no version", Settings.read("update_skipped") == nil and box.cancel_text == "Non ora")
    local skip
    for _, row in ipairs(box.other_buttons or {}) do
        for _, b in ipairs(row) do if b.text == "Salta questa versione" then skip = b end end
    end
    check("S-11: «Salta questa versione», a button of its own", skip ~= nil)
    if skip then skip.callback() end
    check("S-11: «Salta questa versione» skips it", Settings.read("update_skipped") == "99.0.0")
    Settings.save("update_skipped", nil)
    shown = {}
    pu:offerUpdate({ version = "99.0.0", notes = "" }, false)
    check("S-11: the offer after «Controlla» has no skip button", shown[#shown].other_buttons == nil)

    -- S-09: «Aggiorna» on a row that already says so installs at once
    local installed
    pu.installUpdate = function(_, rel) installed = rel end
    shown = {}
    pu:checkUpdatesNow(nil, { install = true })
    local offered = false
    for _, b in ipairs(shown) do if b.ok_text == "Aggiorna" then offered = true end end
    check("S-09: install at once (no second question)", installed and installed.version == "99.0.0" and not offered)
    local UC = require("librimela/standalone/update_center")
    local args
    local stub = { updateStatus = function() return { state = "available", latest = "99.0.0", installed = "4.10.36" } end,
        checkUpdatesNow = function(_, done, o) args = { done = done, o = o } end }
    local rows = UC.components(stub, nil, nil)
    rows[1].action(function() end)
    check("S-09: the «Aggiorna» row asks for the installation", rows[1].action_label == "Aggiorna"
        and args and type(args.o) == "table" and args.o.install == true)
    stub.updateStatus = function() return { state = "current" } end
    rows = UC.components(stub, nil, nil)
    rows[1].action(function() end)
    check("S-09: «Controlla» only checks", rows[1].action_label == "Controlla" and not (args.o and args.o.install))
end

print("== Aa panel taller than the screen: the title stays, the rest scrolls (14/12/2026)")
do
    local Panel = require("librimela/panel")
    local function w(h) return { getSize = function() return { w = 400, h = h } end } end
    local rows = setmetatable({ w(50), w(16), w(900), w(900) }, { __index = {
        getSize = function() return { w = 400, h = 1866 } end } })
    local same = Panel.fit(rows, 2000, {})
    check("fits: rows as they are", same == rows)
    local out = Panel.fit(rows, 1500, {})
    check("too tall: another group, scrollbar width given", out ~= rows and type(out.scrollbar_w) == "number")
    local head = out[1]
    check("too tall: the title row stays on top", head and head[1] == rows[1] and head[2] == rows[2])
    local sc = out[2]
    check("too tall: the rest in a scrolling box as high as the room left", sc and sc.dimen and sc[1] and sc[1][1] and sc[1][1][1] == rows[3])
end

print("== Content API MINOR 4: items() is told that LibriMela shows the new chapters (S-12, 15/12/2026)")
do
    local R = require("librimela/content/registry")
    local got
    R.register({ id = "nb_test", items = function(o) got = o; return { { key = "a", title = "A" } } end, open = function() end })
    R.changed("nb_test")
    local list = R.items("nb_test")
    check("items(opts): new_badge = true", type(got) == "table" and got.new_badge == true and #list == 1)
    check("Content API MINOR 4", R.MINOR >= 4)
    local old_items_ok = R.register({ id = "nb_old", items = function() return { { key = "b", title = "B" } } end, open = function() end })
    check("a provider that ignores opts works as before", old_items_ok and #R.items("nb_old") == 1)
    R.unregister("nb_test"); R.unregister("nb_old")
end

print("== Aa panel: a choice keeps the rows where they were (review 4.10.37 + 0.43.2, 15/12/2026)")
do
    local Panel = require("librimela/panel")
    local function box(y)
        local s = { y = y }
        function s:getScrolledOffset() return { x = 0, y = self.y } end
        function s:setScrolledOffset(p) self.y = p.y end
        return s
    end
    local fake = { _scroll = box(240), _scroll_max = 600, free = function() end }
    fake.init = function(self) self._scroll = box(0); self._scroll_max = self.next_max or 600 end
    Panel.rebuild(fake)
    check("rebuild: the rows stay scrolled as before", fake._scroll.y == 240)
    fake._scroll, fake.next_max = box(500), 300
    Panel.rebuild(fake)
    check("rebuild: never past the end when the rows got shorter", fake._scroll.y == 300)
    fake._scroll = nil
    Panel.rebuild(fake)
    check("rebuild: a panel that did not scroll starts at the top", fake._scroll.y == 0)
    local function w(h) return { getSize = function() return { w = 400, h = h } end } end
    local rows = setmetatable({ w(50), w(16), w(900), w(900) }, { __index = {
        getSize = function() return { w = 400, h = 1866 } end } })
    local parent = {}
    local out = Panel.fit(rows, 1500, parent)
    check("fit: the scrolling box is kept on the panel, with its end",
        parent._scroll == out[2] and type(parent._scroll_max) == "number" and parent._scroll_max >= 0)
    Panel.fit(rows, 2000, parent)
    check("fit: rows that fit leave no box behind", parent._scroll == nil)
end

print("== S-11: touch areas and names under the controls (UX analysis, 14/12/2026)")
do
    local UI = require("librimela/ui")
    local Geom = require("ui/geometry")
    local function rangeOf(tap)
        if not tap.ges_events and tap.init then tap:init() end
        return tap.ges_events.TapSelect[1].range()
    end
    local t = UI.Tap:new{ grow_y = 4, grow_bottom = 14 }
    t.dimen = Geom:new{ x = 0, y = 100, w = 50, h = 30 }
    local r = rangeOf(t)
    check("S-11: a tap area can be taller than what it draws", r.y == 96 and r.h == 52 and r.w == 50 and r.x == 0)
    local plain = UI.Tap:new{}
    plain.dimen = Geom:new{ x = 1, y = 2, w = 3, h = 4 }
    check("S-11: without growth, the area is the widget", rangeOf(plain) == plain.dimen)
    local seg = UI.segmented{ width = 400, height = 46, items = {
        { text = "a", name = "seg_a", callback = function() end }, { text = "b", name = "seg_b", callback = function() end } } }
    local sa = findTap(seg, "seg_a")
    -- D98: a tab fills its row (46 less the thin rule): no growth needed
    check("S-11: a segment answers on the whole height of its row (46, was 38)",
        sa and sa[1] and sa[1].dimen and sa[1].dimen.h == UI.px(46) - UI.px(1))
    -- D98: a Tap inside another answers only the gestures inside it (the outer card's
    -- long press reached the «Riprendi» button inside it and was lost)
    do
        local outer_hold, inner_tap = 0, 0
        local inner = UI.Tap:new{ name = "inner", callback = function() inner_tap = inner_tap + 1 end }
        inner.dimen = Geom:new{ x = 100, y = 100, w = 50, h = 20 }
        local outer = UI.Tap:new{ name = "outer", hold_callback = function() outer_hold = outer_hold + 1 end }
        outer.dimen = Geom:new{ x = 0, y = 0, w = 400, h = 300 }
        local far = { pos = Geom:new{ x = 10, y = 10, w = 0, h = 0 } }
        check("D98: a nested Tap lets a long press outside it go back to its parent",
            inner:onHoldSelect(nil, far) == false and outer:onHoldSelect(nil, far) == true and outer_hold == 1)
        check("D98: a nested Tap ignores a tap outside it", inner:onTapSelect(nil, far) == false and inner_tap == 0)
        local near = { pos = Geom:new{ x = 110, y = 105, w = 0, h = 0 } }
        check("D98: a tap inside it still works", inner:onTapSelect(nil, near) == true and inner_tap == 1)
        check("D98: without a position (a test, a key) the Tap answers", inner:onTapSelect() == true and inner_tap == 2)
    end
    -- review 4.10.37 + 0.43.2 (15/12/2026): the status bar's extra 14 under it took the top
    -- of the «‹» row below it; where something answers below, «‹» wins
    do
        local W = require("librimela/standalone/widgets")
        local top = UI.Tap:new{ grow_top = 6 }
        top.dimen = Geom:new{ x = 0, y = 100, w = 50, h = 30 }
        local rt = rangeOf(top)
        check("status bar: a tap area can grow upwards only", rt.y == 94 and rt.h == 36)
        local free = W.statusBar(400, function() end)
        check("status bar: empty space below -> it answers 14 lower too", free.grow_bottom == W.px(14))
        local busy = W.statusBar(400, function() end, { below_free = false })
        check("status bar: «‹» below -> it does not answer on it, only on the space above",
            (busy.grow_bottom or 0) == 0 and busy.grow_top == W.px(6))
        local function read(f) local h = io.open(PLUGIN .. "/" .. f, "r"); local t = h and h:read("*a") or ""; if h then h:close() end; return t end
        local ok = true
        for _, f in ipairs({ "librimela/standalone/booklist.lua", "librimela/standalone/history.lua",
                "librimela/standalone/insights.lua", "librimela/standalone/updates.lua", "librimela/integration/ui.lua" }) do
            if not read(f):find("screenStatusBar%([^)]*below_free = false") then ok = false; print("    no below_free in " .. f) end
        end
        check("status bar: the screens with «‹» (or a guest) right under it say so", ok)
    end
    -- 26/12/2026 (user): the bar says in words if the Wi-Fi is off, on, or on a network
    do
        local W = require("librimela/standalone/widgets")
        local UIM = require("ui/uimanager")
        local savedNet, savedDirty = package.loaded["ui/network/manager"], UIM.setDirty
        local nm = { on = true, connected = true }
        function nm:isWifiOn() return self.on end
        function nm:isConnected() return self.connected end
        package.loaded["ui/network/manager"] = nm
        local function wifi() local _, right = W.statusText(); return right:match("^(Wi%-Fi[^·]-)%s*·") or right end
        check("Wi-Fi on and on a network: «Wi-Fi connesso»", wifi() == "Wi-Fi connesso", wifi())
        nm.connected = nil -- ifHasAnAddress (Kindle): nil while the interface has no address
        check("Wi-Fi on without a network: «Wi-Fi non connesso»", wifi() == "Wi-Fi non connesso", wifi())
        nm.on, nm.connected = false, true
        check("Wi-Fi off: «Wi-Fi spento», whatever isConnected says", wifi() == "Wi-Fi spento", wifi())
        nm.on, nm.isConnected = true, function() error("no interface") end
        check("connection unknown: «Wi-Fi acceso», no guess", wifi() == "Wi-Fi acceso", wifi())
        nm.isConnected = nil
        check("no isConnected: «Wi-Fi acceso»", wifi() == "Wi-Fi acceso", wifi())
        nm.isWifiOn = function() error("no Wi-Fi") end
        check("guard: Wi-Fi state unreadable: nothing about it", wifi():find("Wi-Fi", 1, true) == nil, wifi())
        -- the bar on screen follows the connection by itself, redrawing only its own strip
        nm.isWifiOn = function(self) return self.on end
        nm.isConnected = function(self) return self.connected end
        nm.on, nm.connected = true, false
        for name, tap in pairs({ plain = false, tappable = function() end }) do
            nm.connected = false
            local w = W.statusBar(400, tap or nil)
            local bar = tap and w[1] or w
            local label, dirty = bar[2][1], {}
            label.setText = function(self, s) self.text = s end
            UIM.setDirty = function(_, what, fn) dirty[#dirty + 1] = { what = what, fn = fn } end
            bar.dimen.x, bar.dimen.y = 30, 12 -- as painted
            bar:onNetworkConnected()
            check(name .. ": unchanged state -> no redraw", #dirty == 0)
            nm.connected = true
            local handled = bar:onNetworkConnected()
            local kind, region
            if dirty[1] then kind, region = dirty[1].fn() end
            check(name .. ": connected -> the text changes", label.text:find("Wi-Fi connesso", 1, true) == 1, label.text)
            check(name .. ": one «ui» refresh of the strip alone", #dirty == 1 and kind == "ui"
                and region.x == 30 and region.y == 12 and region.w == 400 and region.h == W.px(30))
            check(name .. ": the event goes on to the others", not handled)
            nm.on = false
            bar:onNetworkDisconnected()
            check(name .. ": Wi-Fi turned off -> «Wi-Fi spento»", label.text:find("Wi-Fi spento", 1, true) == 1 and #dirty == 2, label.text)
            nm.on = true
        end
        UIM.setDirty = savedDirty
        package.loaded["ui/network/manager"] = savedNet
    end
    local lb = UI.labelledButton{ icon = "restart", label = "Nome", name = "lbx", callback = function() end }
    check("S-11: the name under a round button answers too", findTap(lb, "lbx:label") ~= nil)
    local rui = makeReader("/mnt/us/books/Uno, nessuno e centomila.epub", "crengine")
    local C = require("librimela/controls")
    local fake = setmetatable({ plugin = { ui = rui }, mode = "menu" }, { __index = C })
    local ok, row = pcall(C.buttonRow, fake, 500)
    local found = {}
    local function collect(w, seen)
        if type(w) ~= "table" or seen[w] then return end
        seen[w] = true
        if type(w.text) == "string" then found[w.text] = true end
        for _, c in ipairs(w) do collect(c, seen) end
    end
    if ok then collect(row, {}) end
    check("S-11: names under the five controls", ok and found["Vai a"] and found["Ruota"]
        and (found["Scorrimento"] or found["Pagine"]) and found["Segnalibro"] and found["Spegni"], tostring(row))
    local g = ok and findTap(row, "goto")
    local inside = {}
    if g then
        local function c2(w, seen)
            if type(w) ~= "table" or seen[w] then return end
            seen[w] = true
            if type(w.text) == "string" then inside[w.text] = true end
            for _, x in ipairs(w) do c2(x, seen) end
        end
        c2(g, {})
    end
    check("S-11: the name is inside the button (the whole button answers)", inside["Vai a"] == true)
end

print("== 4.13.1: the fixes of the 4.12.0 and 4.13.0 reviews, through the code that uses them")
do
    local Goto = require("librimela/goto_sheet")
    local Sheet = require("librimela/sheet")
    local UI = require("librimela/ui")
    local Controls = require("librimela/controls")
    local function texts(w, out, seen)
        out, seen = out or {}, seen or {}
        if type(w) ~= "table" or seen[w] then return out end
        seen[w] = true
        if type(w.text) == "string" then out[#out + 1] = w.text end
        for _, c in ipairs(w) do texts(c, out, seen) end
        for _, k in ipairs({ "frame", "backdrop" }) do if rawget(w, k) then texts(w[k], out, seen) end end
        return out
    end
    local function gotoUi(o)
        o = o or {}
        return {
            document = { getPageCount = function() return 200 end, hasHiddenFlows = function() return o.flows end },
            pagemap = o.labels and { wantsPageLabels = function() return true end } or nil,
            getCurrentPage = function() return 10 end,
            toc = { getTocTicksFlattened = function() return { 1, 50, 100, 150 } end,
                getTocTitleByPage = function() return "Capitolo" end },
            link = { location_stack = {}, addCurrentLocationToStack = function() rec("stack") end },
            doc_settings = { has = function(_, k) return o.pinned and k == "pinned_page" end },
            handleEvent = function(_, ev) rec("event", ev.name, tostring(ev.args[1])) end,
        }
    end
    local function fakeRg()
        return {
            onPinPage = function(_, p, remove) rec(remove and "unpin" or "pin") end,
            onGoToPinnedPage = function() rec("gotopinned") end,
            onShowSkimtoDialog = function() rec("skim") end,
        }
    end
    local function show(ui, rg)
        shown = {}
        local res = Goto.show(ui, rg)
        return res, shown[#shown]
    end

    -- R1: «Vai» with nothing typed does not move the page (Percentuale and Capitolo too)
    for _, mode in ipairs({ "percent", "chapter", "page" }) do
        calls = {}
        local _, sh = show(gotoUi(), fakeRg())
        local tab = sh and findTap(sh, "goto_tab_" .. mode)
        if tab and mode ~= "page" then tab.callback() end
        local go = sh and findTap(sh, "goto_go")
        if go then go.callback() end
        check("R1 «Vai a» " .. mode .. ": «Vai» with nothing typed closes, no GotoPage",
            go ~= nil and not called("event GotoPage") and called("close"))
    end
    calls = {}
    do
        local _, sh = show(gotoUi(), fakeRg())
        findTap(sh, "goto_key_2").callback()
        findTap(sh, "goto_key_5").callback()
        findTap(sh, "goto_go").callback()
        check("R1 «Vai a»: «2» «5» «Vai» goes to page 25, the place left saved first (Torna a p. N)",
            called("event GotoPage 25") and calls[1] ~= nil and called("stack"))
    end
    -- R2: publisher's page numbers or hidden flows: KOReader's window
    local r_labels, s_labels = show(gotoUi({ labels = true }), fakeRg())
    local r_flows = Goto.show(gotoUi({ flows = true }), fakeRg())
    check("R2 «Vai a»: publisher's numbers / hidden flows -> no sheet (KOReader's window)",
        r_labels == nil and s_labels == nil and r_flows == nil)
    -- R3: «Fissa pagina», long press to remove, «Vai alla fissata», «Scorri»
    calls = {}
    local _, sp = show(gotoUi({ pinned = true }), fakeRg())
    findTap(sp, "goto_pin").callback()
    check("R3 «Fissa pagina» pins the page", called("pin") and not called("unpin"))
    calls = {}
    _, sp = show(gotoUi({ pinned = true }), fakeRg())
    findTap(sp, "goto_pin").hold_callback()
    local box = shown[#shown]
    if box and box.ok_callback then box.ok_callback() end
    check("R3b long press on «Fissa pagina» asks, then removes the pin", box ~= sp and called("unpin"))
    calls = {}
    _, sp = show(gotoUi({ pinned = true }), fakeRg())
    local gp = findTap(sp, "goto_pinned")
    if gp then gp.callback() end
    check("R3 «Vai alla fissata» with a pinned page", gp ~= nil and called("gotopinned"))
    local _, snp = show(gotoUi(), fakeRg())
    local function anyNamed(w, name, seen)
        seen = seen or {}
        if type(w) ~= "table" or seen[w] then return false end
        seen[w] = true
        if w.name == name then return true end
        for _, c in ipairs(w) do if anyNamed(c, name, seen) then return true end end
        return false
    end
    local off
    for _, b in ipairs(Goto.extraButtons(gotoUi(), fakeRg(), function() end)) do
        if b.name == "goto_pinned" then off = b end
    end
    check("N9 / 4.13.0 #4: without a pinned page «Vai alla fissata» is off: no callback, no tap area",
        off and off.disabled == true and off.callback == nil
        and not anyNamed(snp, "goto_pinned") and findTap(snp, "goto_pin") ~= nil)
    calls = {}
    findTap(snp, "goto_skim").callback()
    check("4.13.0 #1: «Scorri» opens KOReader's skim window", called("skim"))
    -- R3c and «Altro…»: the hook passes ReaderGoto to the sheet, «Altro…» opens KOReader's window
    Goto.uninstall()
    local RG = { onShowGotoDialog = function() rec("native goto") end }
    Goto.install(RG)
    local saved_enabled = Goto.enabled
    Goto.enabled = function() return true end
    local rg = setmetatable({ ui = gotoUi() }, { __index = function(_, k) return fakeRg()[k] or RG[k] end })
    calls = {}
    shown = {}
    RG.onShowGotoDialog(rg)
    local hs = shown[#shown]
    check("R3c the hook shows the sheet with ReaderGoto's buttons", hs and findTap(hs, "goto_pin") ~= nil
        and not called("native goto"))
    local nat = hs and findTap(hs, "goto_native")
    if nat then nat.callback() end
    check("4.13.0 #1: «Altro…» opens KOReader's own window (+20, −5, decimals)", nat ~= nil and called("native goto"))
    Goto.enabled = saved_enabled
    Goto.uninstall()
    -- 4.13.0 #3: in landscape the sheet fits (no scrolling, «⌫ 0 Vai» on screen)
    local saved_w, saved_h = Screen.getWidth, Screen.getHeight
    Screen.getWidth, Screen.getHeight = function() return 1696 end, function() return 1272 end
    local used
    local saved_m = Goto.metrics
    Goto.metrics = function(...) used = { ... }; return saved_m(...) end
    show(gotoUi(), fakeRg())
    Goto.metrics = saved_m
    check("4.13.0 #3 «Vai a» in landscape: the build takes the landscape sizes, which fit in 463",
        used and used[1] == 1696 and used[2] == 1272
        and Goto.contentHeight(Goto.metrics(1696, 1272)) <= 463 and Goto.contentHeight(Goto.metrics(1272, 1696)) > 463)

    -- R8: the «Libro» tab takes RT.layout (cover 84 in landscape, 132 upright)
    local RT = require("librimela/reader_tab")
    local W = require("librimela/standalone/widgets")
    local function coverH()
        local got
        local saved_cover = W.cover
        W.cover = function(_, _, _, _, h) got = h; error("stop here") end
        pcall(RT.buildPanel, { width = 1200 }, { path = PLUGIN, ui = { document = { file = "/a.epub" } } })
        W.cover = saved_cover
        return got
    end
    local land = coverH()
    Screen.getWidth, Screen.getHeight = saved_w, saved_h
    local up = coverH()
    local bd = RT.bookData({ document = { file = "/a.epub", provider = "crengine", getPageCount = function() return 400 end },
        getCurrentPage = function() return 10 end,
        toc = { getTocTicks = function(_, l) return l == 1 and { 1, 200 } or nil end,
            getTocTicksFlattened = function() return { 1, 50, 100, 200, 300 } end } })
    check("4.13.0 #6 «Libro» tab: the bar's marks are the first-level chapters",
        bd and bd.bar_ticks and #bd.bar_ticks == 2 and #bd.ticks == 5)
    check("R8 «Libro» tab: cover 84 in landscape, 132 upright", land == Screen:scaleBySize(84)
        and up == Screen:scaleBySize(132), tostring(land) .. " " .. tostring(up))

    -- R4: an error inside a top-menu tab face draws KOReader's icon instead
    local TMR = require("librimela/touch_menu")
    local orig = { getSize = function() return { w = 200, h = 200 } end, paintTo = function() rec("orig paint") end }
    local ib = { width = 200, height = 200, image = orig, horizontal_group = { "span", orig }, menu = { cur_tab = 1 } }
    local made = TMR.faceButton(ib, "book", "Libro", 1, 220)
    ib.image.icon = setmetatable({}, { __index = function() error("broken icon") end })
    calls = {}
    local okp = pcall(ib.image.paintTo, ib.image, {}, 0, 0)
    check("R4 tab face: an error while painting -> KOReader's icon, KOReader keeps going",
        made and okp and called("orig paint"))
    -- review of 4.13.0 (low): the fallback draws KOReader's icon centred in the box, and
    -- free() releases what the face holds (its icon, KOReader's and the two names)
    local at
    local small = { getSize = function() return { w = 100, h = 60 } end, paintTo = function(_, _, x, y) at = { x, y } end }
    local ib2 = { width = 200, height = 200, image = small, horizontal_group = { "span", small }, menu = { cur_tab = 1 } }
    TMR.faceButton(ib2, "book", "Libro", 1, 220)
    local face = ib2.image
    face.icon = setmetatable({}, { __index = function() error("broken icon") end })
    pcall(face.paintTo, face, {}, 10, 20)
    check("4.13.2 tab face fallback: KOReader's icon centred in the box", at and at[1] == 10 + 50 and at[2] == 20 + 70,
        at and (at[1] .. "," .. at[2]))
    local freed = {}
    local function freeable(n) return { free = function() freed[#freed + 1] = n end } end
    face.icon, face.orig, face.label, face.label_on = freeable("icon"), freeable("orig"), freeable("label"), freeable("label_on")
    face:free()
    table.sort(freed)
    check("4.13.2 tab face: free() releases icon, KOReader's icon and both names",
        table.concat(freed, ",") == "icon,label,label_on,orig", table.concat(freed, ","))
    -- review of 4.13.0 (low): Cerca counted its lists as rows only
    local one = Screen:scaleBySize(1)
    check("4.13.2 UI.groupHeight: black rule + every row with its grey rule", type(UI.groupHeight) == "function"
        and UI.groupHeight(3, UI.px(52)) == UI.px(2) + 3 * (UI.px(52) + one)
        and UI.groupHeight(0, UI.px(52)) == UI.px(2))
    -- R5: the dictionary frame: an error in our rule -> KOReader's frame
    local DL = require("librimela/dialogs")
    local frame = { radius = 5, bordersize = 2, dimen = { w = 100 }, paintTo = function() rec("frame paint") end }
    local restyled = DL.restyleSheetFrame({ movable = { frame } })
    calls = {}
    local okd = pcall(frame.paintTo, frame, { paintRect = function() error("broken rule") end }, 0, 0)
    check("R5 dictionary frame: an error in the rule -> KOReader's frame, no error out",
        restyled == true and frame.radius == 0 and okd and called("frame paint"))

    -- R6: the drawer from the top repaints its black rule too
    local dr = Sheet:new{ from_top = true, title = "T", build = function() return {} end }
    dr.backdrop.dimen, dr.frame.dimen = { tag = "all" }, { tag = "card" }
    check("R6 drawer: the area repainted is the card and its rule", dr:area().tag == "all"
        and dr[1] == dr.backdrop and dr.backdrop[1][1] == dr.frame and dr.backdrop[1][2] ~= nil)
    -- R7: the band's text leaves room for the real buttons
    local wide = { getSize = function() return { w = 300, h = 40 } end }
    local band = UI.band{ width = 1200, text = "Capitolo 4", button = wide, left_button = wide }
    local maxw
    local function findText(w, seen)
        seen = seen or {}
        if type(w) ~= "table" or seen[w] then return end
        seen[w] = true
        if w.text == "Capitolo 4" then maxw = w.max_width end
        for _, c in ipairs(w) do findText(c, seen) end
    end
    findText(band)
    check("R7 band: the text stays out of «CHIUDI» / «‹ INDIETRO»", maxw ~= nil and maxw <= 1200 - 2 * 300, tostring(maxw))

    -- N4-N7 and the power sheet's title
    local ps = Controls.PowerSheet:new{ above_bar = true }
    check("N4 power sheet in the Home: the whole bar free under it (black line included)",
        ps.bottom_gap == Screen:scaleBySize(76))
    local gs = Sheet:new{ title = "T", bottom_gap = 50, build = function() return {} end }
    local col = gs[1] and gs[1][1]
    check("N5 Sheet: bottom_gap leaves that space under the sheet", col and col[1] == gs.backdrop and col[2]
        and col[2].width == 50)
    local acts = { { icon = "exit", label = "Esci", name = "exit", callback = function() end } }
    local c_top, c_no = UI.actionCard{ width = 500, actions = acts }, UI.actionCard{ width = 500, actions = acts, no_top = true }
    check("N6 actionCard: the black rule on top, none with no_top (under a sheet's title)",
        c_top[1][1].callback == nil and c_no[1][1].callback ~= nil)
    local done = findTap(ps, "sheet_done")
    local has_annulla = false
    for _, t in ipairs(texts(done)) do if t:lower() == "annulla" then has_annulla = true end end
    check("N7 power sheet: «ANNULLA», not «FINE»", has_annulla)
    check("4.13.0 #5: the title follows the actions", Controls.powerTitle({ { name = "suspend" }, { name = "restart" },
        { name = "exit" } }) == "Sospendi, riavvia, esci"
        and Controls.powerTitle({ { name = "suspend" }, { name = "restart" }, { name = "exit" }, { name = "poweroff" } })
            == "Spegni, sospendi, riavvia, esci"
        and ps.title == Controls.powerTitle(Controls.powerActions()))
end

print("== 4.14.0: no double black rule under a sheet's title")
do
    -- emulator, 15/12: the book's sheet (long press on a cover) had the sheet's rule
    -- under the title and the list's own heavy rule right below it
    local UIg = require("librimela/ui")
    local rows = { { name = "r1" } }
    local with, without = UIg.group{ width = 500, rows = rows }, UIg.group{ width = 500, rows = rows, no_top = true }
    check("UI.group: black rule on top, none with no_top", with[1][1].name ~= "r1" and without[1][1].name == "r1")
    local fh = io.open(PLUGIN .. "/librimela/actions.lua", "r"); local asrc = fh:read("*a"); fh:close()
    check("actions sheet: the list right under the title has no rule of its own",
        asrc:find("UI.group{ width = w, rows = list, no_top = not long }", 1, true) ~= nil)
end

print("== 4.14.0: the dictionary as a sheet (mockup «Dizionario»)")
do
    local Dict = require("librimela/dictionary")
    local Tok = require("librimela/tokens")
    local function e(id, text) return { id = id, text = text or id } end
    local koreader = { { e("vocabulary") }, { e("prev_dict"), e("highlight"), e("next_dict") },
        { e("wikipedia"), e("search", "Cerca"), e("close") } }
    local function ids(rows)
        local out = {}
        for _, r in ipairs(rows) do
            local t = {}
            for _, x in ipairs(r) do t[#t + 1] = x.id or x.text end
            out[#out + 1] = table.concat(t, ",")
        end
        return table.concat(out, " | ")
    end
    local one = Dict.arrange(koreader, { multi = false })
    check("dictionary buttons: Evidenzia, Wikipedia, Nel libro, then the vocabulary; no Chiudi, no ‹ › with one result",
        ids(one) == "highlight,wikipedia,search | vocabulary" and one[1][3].text == "Nel libro"
        and koreader[3][2].text == "Cerca", ids(one))
    local many = Dict.arrange(koreader, { multi = true, nav_w = 120 })
    check("dictionary buttons: ‹ › at the ends of the row with more results, narrow",
        ids(many) == "prev_dict,highlight,wikipedia,search,next_dict | vocabulary"
        and many[1][1].width == 120 and many[1][5].width == 120 and koreader[2][1].width == nil, ids(many))
    local extra = Dict.arrange({ { e("highlight"), e("close") }, { e("translate"), e("link"), e("x1"), e("x2") } }, {})
    check("dictionary buttons: other plugins' buttons kept after, three per row",
        ids(extra) == "highlight | translate,link,x1 | x2", ids(extra))

    check("dictionary placement: against the bottom when the word is above it",
        Dict.dock({ { y = 300, h = 40 } }, 1696, 900, 8) == "bottom")
    check("dictionary placement: against the top when the word is low on the page",
        Dict.dock({ { y = 1500, h = 40 } }, 1696, 900, 8) == "top")
    check("dictionary placement: neither edge leaves the word visible -> the edge farther from it",
        Dict.dock({ { y = 600, h = 40 }, { y = 650, h = 40 } }, 1696, 900, 8) == "bottom"
        and Dict.dock({ { y = 900, h = 40 } }, 1696, 900, 8) == "top")
    check("dictionary placement: no word (look-up typed) -> against the bottom", Dict.dock(nil, 1696, 900) == "bottom"
        and Dict.dock({}, 1696, 900) == "bottom")

    -- capsules: a ButtonTable with two rows and grey separators
    local function fakeButton(name)
        local b = { name = name, label_widget = { free = function() end }, margin = 0, bordersize = 0 }
        function b:init()
            self.inits = (self.inits or 0) + 1
            self.frame = { getSize = function() return { w = 200, h = 60 + 2 * self.margin } end }
        end
        b:init()
        return b
    end
    local function line() return { dimen = { w = 2, h = 40 }, background = "gray", paintTo = function() end } end
    local resets = 0
    local function group(...)
        local g = { ... }
        g.resetLayout = function() resets = resets + 1 end
        return g
    end
    local hl, voc = fakeButton("hl"), fakeButton("voc")
    local l1, l2 = line(), line()
    local bt = { container = group(l1, group(hl, l2, fakeButton("wiki")), group(voc)), button_by_id = { vocabulary = voc } }
    local nb = Dict.capsules(bt, "vocabulary")
    check("dictionary capsules: grey outline with a gap, radius half the height, lines hidden",
        nb == 3 and hl.margin > 0 and hl.bordersize > 0 and hl.radius == 30 and hl._lm_pill == 30
        and hl._lm_border == "rgb" .. Tok.COLOR.border and l1.background == "white" and l2.background == "white"
        and hl.text_font_size == Dict.TEXT_SIZE
        and resets == 3)
    check("dictionary capsules: the vocabulary is the black capsule with white text",
        voc.background == "black" and voc._lm_fg == "white" and voc.bordersize == 0 and voc._lm_border == nil)
    do -- 4.14.4: the fill keeps inside the margin (the black capsule was wider than the outlined ones)
        local seen_bg
        local f = { margin = 5, radius = 25, background = "black",
            getSize = function() return { w = 200, h = 60 } end,
            paintTo = function(self) seen_bg = self.background end }
        local rect
        check("dictionary capsules: the fill is wrapped once", Dict.insetFill(f) and not Dict.insetFill(f))
        f:paintTo({ paintRoundedRect = function(_, x, y, w, h, c, r) rect = { x, y, w, h, c, r } end }, 10, 20)
        check("dictionary capsules: the fill inside the margin, with the radius; KOReader paints the rest without it",
            rect and rect[1] == 15 and rect[2] == 25 and rect[3] == 190 and rect[4] == 50 and rect[5] == "black"
            and rect[6] == 25 and seen_bg == nil and f.background == "black")
        check("dictionary capsules: a frame without paintTo is left alone", Dict.insetFill({}) == false)
        -- a KOReader colour (cdata) compared to nil raises: the Button hook tests the type
        local f2 = io.open(PLUGIN .. "/librimela/dialogs.lua", "r")
        local src = f2 and f2:read("*a") or ""
        if f2 then f2:close() end
        check("dictionary capsules: the rebuilt button's colours are tested with type(), never compared to nil",
            src:find('type(fg) ~= "nil" or type(border) ~= "nil"', 1, true) ~= nil
            and src:find("fg ~= nil", 1, true) == nil and src:find("border ~= nil", 1, true) == nil)
    end
    -- tap feedback: only the capsule, back as it was (KOReader's inverted the whole rectangle)
    local UIm = require("ui/uimanager")
    UIm.widgetRepaint = UIm.widgetRepaint or function() rec("repaint") end
    hl.text, hl.enabled = "Evidenzia", true
    hl[1] = { dimen = { x = 0, y = 0, w = 200, h = 60 }, background = "white" }
    hl.label_widget.fgcolor = "black"
    calls = {}
    hl:_doFeedbackHighlight()
    local during = hl[1].background .. "/" .. hl.label_widget.fgcolor
    hl:_undoFeedbackHighlight()
    check("dictionary capsules: tap feedback inverts the capsule only and puts it back",
        during == "black/white" and hl[1].background == "white" and hl.label_widget.fgcolor == "black"
        and hl[1].invert == nil, during)
    local nav = fakeButton("nav")
    Dict.capsules({ container = group(nav) })
    nav.enabled = false
    nav[1] = { dimen = { x = 0, y = 0 }, background = "white" }
    nav:_doFeedbackHighlight()
    local inv = nav.label_widget.invert
    nav:_undoFeedbackHighlight()
    check("dictionary capsules: an icon capsule (‹ ›) inverts its icon, then not",
        inv == true and nav.label_widget.invert == nil and nav[1].background == "white")
    -- 4.14.1: an error in our feedback (inside a tap) gives KOReader's back, it does not stop KOReader
    local bad = fakeButton("bad")
    Dict.capsules({ container = group(bad) })
    local native_fb = {}
    setmetatable(bad, { __index = { _doFeedbackHighlight = function() native_fb[#native_fb + 1] = "on" end,
        _undoFeedbackHighlight = function() native_fb[#native_fb + 1] = "off" end } })
    bad[1] = { dimen = { x = 0, y = 0, w = 10, h = 10 } }
    bad.label_widget = setmetatable({}, { __newindex = function() error("boom") end })
    bad.text = "Wikipedia"
    local okF = pcall(function() bad:_doFeedbackHighlight(); bad:_undoFeedbackHighlight() end)
    check("dictionary capsules: an error in the feedback -> KOReader's feedback, no error out",
        okF and native_fb[1] == "on" and native_fb[2] == "off" and rawget(bad, "_doFeedbackHighlight") == nil,
        table.concat(native_fb, ","))

    -- the hooks around KOReader's window
    local DQL, BT = {}, {}
    local seen = {}
    function DQL.init(self)
        seen.building = Dict.isBuilding(self)
        seen.width = self.width
        seen.word_h = self.word_line_height
        local b = { show_parent = self, buttons = koreader, width = 1200 }
        BT.init(b)
        seen.rows = ids(b.buttons)
        seen.bt = b
        self.height = 900
        self.dict_frame = { radius = 8, color = "black", getSize = function(f) return { w = 1272, h = 880 + (f.padding_bottom or 0) } end }
        self[1] = { align = "center", dimen = {} }
        self.dict_title = nil
    end
    function BT.init() end
    local saved_enabled, saved_caps = Dict.enabled, Dict.capsules
    local capsuled
    Dict.capsules = function(t) capsuled = t; return 0 end
    Dict.enabled = function() return true end
    check("dictionary: hooks installed", Dict.install({ DictQuickLookup = DQL, ButtonTable = BT }) == true)
    local function inst(o) return setmetatable(o, { __index = DQL }) end
    local dq = inst{ results = { 1, 2 }, word_boxes = { { y = 200, h = 40 } } }
    DQL.init(dq)
    check("dictionary: built as wide as the screen, the word's height of the serif",
        seen.building == true and seen.width == Screen:getWidth() and type(seen.word_h) == "number")
    check("dictionary: buttons in the sheet's order while KOReader builds it, capsules on its ButtonTable",
        seen.rows == "prev_dict,highlight,wikipedia,search,next_dict | vocabulary" and capsuled == seen.bt)
    check("dictionary: against the bottom edge, square, no side edges, rule on top",
        dq.align == "bottom" and dq[1].align == "bottom" and dq.region.h == Screen:getHeight()
        and dq.dict_frame.radius == 0 and dq.dict_frame.color == "white" and dq._lm_rule_bottom == false
        and dq.dict_frame.padding_bottom > 0)
    check("dictionary: nothing marked as being built afterwards", Dict.isBuilding(dq) == false)
    -- 4.14.1: the status bar of the book stays visible (as KOReader's window leaves it)
    local dqf = inst{ results = { 1 }, word_boxes = { { y = 200, h = 40 } },
        ui = { view = { footer_visible = true, footer = { getHeight = function() return 40 end } } } }
    DQL.init(dqf)
    check("dictionary: the status bar stays visible under the sheet", dqf.region.y == 0
        and dqf.region.h == Screen:getHeight() - 40, dqf.region and dqf.region.h)
    -- «Finestra grande» (KOReader's setting): KOReader's window as it is
    G_reader_settings:saveSetting("dict_largewindow", true)
    local dql = inst{ results = { 1 }, word_boxes = { { y = 200, h = 40 } } }
    DQL.init(dql)
    G_reader_settings:delSetting("dict_largewindow")
    check("dictionary: «Finestra grande» keeps KOReader's window", dql.align == nil and dql.region == nil
        and dql.dict_frame.radius == 8)
    -- 4.14.3 (review of 4.14.1, M1): a long press that opens the large window just this once
    local dqt = inst{ results = { 1 }, word_boxes = { { y = 200, h = 40 } }, temp_large_window = true }
    DQL.init(dqt)
    check("dictionary: the large window of a long press keeps KOReader's window", dqt.align == nil
        and dqt.region == nil and Dict.isLarge(dqt) == true and Dict.isLarge({}) == false)
    G_reader_settings:saveSetting("dict_button_config", { layout = {} })
    local dq2 = inst{ word_boxes = { { y = 1500, h = 40 } } }
    capsuled = nil
    DQL.init(dq2)
    check("dictionary: a layout set in KOReader keeps its order (capsules only); word low -> against the top",
        seen.rows == ids(koreader) and capsuled ~= nil and dq2.align == "top" and dq2._lm_rule_bottom == true)
    G_reader_settings:delSetting("dict_button_config")
    Dict.enabled = function() return false end
    local dq3 = inst{ word_boxes = {} }
    capsuled = nil
    DQL.init(dq3)
    check("dictionary: switch off -> KOReader's window as it is",
        dq3.width == nil and dq3.align == nil and capsuled == nil and seen.rows == ids(koreader))
    Dict.uninstall()
    check("dictionary: uninstall restores KOReader's methods", DQL.init ~= nil and Dict._hooks == nil)
    Dict.enabled, Dict.capsules = saved_enabled, saved_caps

    -- header
    local DL = require("librimela/dialogs")
    local tb = { title = "Dizionario italiano", left_icon = "appbar.menu", with_bottom_line = true }
    local owner = {}
    tb.show_parent = owner
    Dict._building = owner
    DL.prepareTitle(tb)
    Dict._building = nil
    check("dictionary header: the name in capitals, the square and FINE, no line under it",
        tb.title == "DIZIONARIO ITALIANO" and (tb.left_icon == "librimela.mark" or tb.left_icon == "librimela.mark.accent")
        and tb.with_bottom_line == false
        and DL.icon("librimela.fine") == "fine" and DL.icon("librimela.mark") == "mark", tostring(tb.title))
    local other = { title = "Impostazioni" }
    DL.prepareTitle(other)
    check("other windows' titles stay in the serif, not in capitals", other.title == "Impostazioni" and other.right_icon == nil)
    local set_to
    local rb = { height = 50, init = function(self) self.inited = self.width end }
    local tw = { bold = false, _face_adjusted = true, free = function(self) self.freed = true end }
    local tb2 = { title_widget = tw, right_button = rb, setTitle = function(_, t) set_to = t end }
    Dict.finishTitle(tb2)
    tb2:setTitle("Wordnet")
    check("dictionary header: label bold, next results' names in capitals too, FINE as wide as its letters",
        tw.bold == true and tw.freed and tw._face_adjusted == nil and set_to == "WORDNET"
        and rb.icon == "librimela.fine" and rb.inited == math.floor(50 * Dict.FINE_RATIO))

    -- the rule along the bottom when the sheet hangs from the top
    local frame = { radius = 5, bordersize = 2, dimen = { w = 100, h = 300 }, paintTo = function() end }
    local win = { movable = { frame }, _lm_rule_bottom = true }
    DL.restyleSheetFrame(win)
    local ry
    frame.paintTo(frame, { paintRect = function(_, _, y) ry = y end }, 0, 10)
    check("dictionary against the top: the heavy rule along its bottom edge",
        ry == 10 + 300 - Screen:scaleBySize(Tok.LENGTH.rule_heavy), tostring(ry))
end

print("== 4.14.0: the dictionary word in the serif, shaped again")
do
    -- emulator, 15/12: the word came out as «ẤẬDẬẾẾẬDÆ»: KOReader's TextWidget:setText does
    -- nothing for the same text, so the glyphs shaped with KOReader's font were drawn
    -- with the serif face; the shaping must be dropped (free) after the face changes
    local DLd = require("librimela/dialogs")
    local tw = { text = "caratteri", face = { orig_size = 22 }, _xtext = { free = function() rec("xtext free") end } }
    function tw:setText(t) if t == self.text then return end self.text = t; self:free() end
    function tw:free() if self._xtext then self._xtext:free(); self._xtext = nil end self._updated = false end
    local old_face = tw.face
    calls = {}
    local done = DLd.restyleDictWord({ lookup_word_text = tw })
    check("dictionary word: serif face and the old shaping dropped", done == true and tw.face ~= old_face
        and tw._xtext == nil and called("xtext free"))
end

print("== 4.14.0: the selection menu as a card (mockup «Selezione», 15/12)")
do
    local ok_mod, Sel = pcall(require, "librimela/selection")
    check("selection module loads", ok_mod and type(Sel) == "table", Sel)
    if ok_mod and type(Sel) == "table" then
        check("caption: no «0 parole» when the selection has no text (some PDFs)",
            Sel.caption(0) == "" and Sel.caption(1) == "1 parola" and Sel.caption(12) == "12 parole")
        check("words in the selection", Sel.wordCount("uno  due\ntre") == 3 and Sel.wordCount("") == 0
            and Sel.wordCount(nil) == 0)
        -- below the selection when it fits, else above, else in the middle
        check("card below the selection", Sel.cardY({ { y = 100, h = 30 } }, 1000, 300, 10) == 140)
        check("card above when there is no room below", Sel.cardY({ { y = 800, h = 30 } }, 1000, 300, 10) == 490)
        check("card in the middle without boxes or room", Sel.cardY(nil, 1000, 300, 10) == 350
            and Sel.cardY({ { y = 200, h = 700 } }, 1000, 300, 10) == 350)
        local names = {}
        for _, c in ipairs(Sel.colors()) do names[#names + 1] = c.name end
        check("only colours KOReader knows (and gray)", table.concat(names, ",") == "yellow,green,blue,gray",
            table.concat(names, ","))

        local function button(key, text, extra)
            return function(this)
                local b = { text = text, callback = function() rec("btn " .. key .. " " .. tostring(this.selected_text.color)
                    .. " " .. tostring(this.selected_text.drawer)); this:onClose() end }
                for k, v in pairs(extra or {}) do b[k] = v end
                return b
            end
        end
        local function fakeRh()
            local rh = {
                selected_text = { text = "uno due tre", sboxes = { { x = 100, y = 300, w = 400, h = 40 } } },
                view = { highlight = { saved_color = "yellow", saved_drawer = "lighten" } },
                hold_pos = { x = 1, y = 1 },
                _highlight_buttons = {
                    ["01_select"] = button("select", "Seleziona"),
                    ["02_highlight"] = button("highlight", "Evidenzia"),
                    ["03_copy"] = button("copy", "Copia"),
                    ["04_add_note"] = button("note", "Aggiungi nota"),
                    ["05_wikipedia"] = button("wiki", "Wikipedia", { show_in_highlight_dialog_func = function() return false end }),
                    ["06_dictionary"] = button("dict", "Dizionario"),
                    ["07_translate"] = button("translate", "Traduci"),
                    ["12_search"] = button("search", "Cerca"),
                },
            }
            function rh:onClose() rec("rh onClose"); UIManager:close(self.highlight_dialog); self.highlight_dialog = nil end
            function rh:clear() rec("rh clear") end
            return rh
        end
        local function allTexts(w, out, seen)
            out, seen = out or {}, seen or {}
            if type(w) ~= "table" or seen[w] then return out end
            seen[w] = true
            if type(w.text) == "string" then out[#out + 1] = w.text end
            for _, c in ipairs(w) do allTexts(c, out, seen) end
            if rawget(w, "card") then allTexts(w.card, out, seen) end
            return out
        end
        local function has(list, t) for _, x in ipairs(list) do if x == t then return true end end return false end

        local rh = fakeRh()
        shown, calls = {}, {}
        local card = Sel.show(rh)
        check("the card is shown and is the reader's highlight_dialog", card ~= nil and shown[#shown] == card
            and rh.highlight_dialog == card)
        local tx = card and allTexts(card) or {}
        check("caption: words and what «Altro» holds", has(tx, "3 parole")
            and has(tx, "Altro: Seleziona, Traduci, Cerca"), table.concat(tx, " | "))
        check("five actions with names", has(tx, "Evidenzia") and has(tx, "Nota") and has(tx, "Copia")
            and has(tx, "Dizionario") and has(tx, "Altro"))
        findTap(card, "sel_color_green").callback()
        findTap(rh.highlight_dialog, "sel_style_underscore").callback()
        check("colour and style kept on the selection", rh.selected_text.color == "green"
            and rh.selected_text.drawer == "underscore" and rh.highlight_dialog ~= nil)
        calls = {}
        findTap(rh.highlight_dialog, "sel_highlight").callback()
        check("«Evidenzia» = KOReader's own button, with the colour and style chosen",
            called("btn highlight green underscore") and called("rh onClose"))
        for key, name in pairs({ note = "sel_note", copy = "sel_copy", dict = "sel_dict" }) do
            local r2 = fakeRh()
            Sel.show(r2)
            calls = {}
            findTap(r2.highlight_dialog, name).callback()
            check("«" .. key .. "» = KOReader's own button", called("btn " .. key .. " "))
        end
        -- LibriMela's own reorder (highlights.lua, Apple Books order) renames the keys:
        -- the card finds the buttons by their name after the number
        local rk = fakeRh()
        local HLm = require("librimela/highlights")
        HLm.reorderSelectionMenu({ highlight = rk })
        local ck = Sel.show(rk)
        local tk = ck and allTexts(ck) or {}
        calls = {}
        local hk = ck and findTap(ck, "sel_highlight")
        if hk then hk.callback() end
        check("keys renamed by LibriMela (01_highlight…): the four actions still in the capsule",
            hk ~= nil and called("btn highlight ") and findTap(ck, "sel_note") and findTap(ck, "sel_copy")
            and findTap(ck, "sel_dict") and has(tk, "Altro: Traduci, Cerca, Seleziona"), table.concat(tk, " | "))
        -- «Altro»: KOReader's menu with every button
        local r3 = fakeRh()
        Sel.show(r3)
        local saved_native = Sel._native
        Sel._native = function(this, index) rec("native menu " .. tostring(this == r3)) end
        calls = {}
        findTap(r3.highlight_dialog, "sel_more").callback()
        check("«Altro» closes the card and opens KOReader's menu", called("native menu true") and called("close"))
        Sel._native = saved_native
        -- a tap outside the card: closed, the selection cleared (as KOReader's menu does)
        local r4 = fakeRh()
        local c4 = Sel.show(r4)
        calls = {}
        local handled = c4:onTapOutside(nil, { pos = { x = 2, y = 2 } })
        check("a tap outside closes the card and clears the selection", handled and called("close") and called("rh clear"))
        -- 4.14.1 (review of the 4.14.0 code): a tap inside is not a tap outside
        local r4b = fakeRh()
        local c4b = Sel.show(r4b)
        local reg = c4b.region
        calls = {}
        local handled_in = c4b:onTapOutside(nil, { pos = { x = reg.x + 5, y = reg.y + 5 } })
        check("a tap inside the card does not close it", handled_in == true and not called("close")
            and not called("rh clear") and r4b.highlight_dialog == c4b)
        -- «…» on a highlight already made: KOReader turns «Evidenzia» and «Aggiungi nota» off
        -- (no hold_pos); the card must not offer them (a second, equal highlight)
        local r6 = fakeRh()
        r6.hold_pos = nil
        r6._highlight_buttons["02_highlight"] = button("highlight", "Evidenzia", { enabled = false })
        r6._highlight_buttons["04_add_note"] = button("note", "Aggiungi nota", { enabled = false })
        local c6 = Sel.show(r6)
        check("buttons KOReader turns off are not in the card", c6 and not findTap(c6, "sel_highlight")
            and not findTap(c6, "sel_note") and findTap(c6, "sel_copy") and findTap(c6, "sel_dict"))
        -- an error while painting or drawing again: the card closes, KOReader's menu opens
        local saved_native2 = Sel._native
        Sel._native = function() rec("native menu") end
        local r7 = fakeRh()
        local c7 = Sel.show(r7)
        c7[1].paintTo = function() error("boom") end
        calls = {}
        local okP = pcall(c7.paintTo, c7, {})
        runTicks()
        check("paint error: no error out, the card closes, KOReader's menu", okP and called("close") and called("native menu"))
        local r8 = fakeRh()
        local c8 = Sel.show(r8)
        local saved_build = Sel.build
        Sel.build = function() error("boom") end
        calls = {}
        local okR = pcall(function() findTap(c8, "sel_color_green").callback() end)
        Sel.build = saved_build
        check("error after a colour tap: no error out, the card closes, KOReader's menu", okR and called("close")
            and called("native menu"))
        Sel._native = saved_native2
        -- night mode: KOReader inverts the screen, the discs are painted inverted so they look right
        local UIc = require("librimela/ui")
        G_reader_settings:saveSetting("night_mode", true)
        local c9 = Sel.show(fakeRh())
        local green
        for _, c in ipairs(Sel.colors()) do if c.name == "green" then green = c.hex end end
        local disc9 = c9 and findTap(c9, "sel_color_green")
        G_reader_settings:delSetting("night_mode")
        check("night mode: a colour disc is painted inverted (as KOReader's highlights)",
            disc9 and disc9[1] and disc9[1].background == Blitbuffer.colorFromString(UIc.invertHex(green)),
            disc9 and disc9[1] and tostring(disc9[1].background))
        -- nothing to build -> nil (KOReader's menu)
        check("no buttons -> KOReader's menu", Sel.show({ selected_text = { text = "x" }, view = { highlight = {} } }) == nil)

        -- the hook: the card when the redesign is on, KOReader's menu otherwise
        local RH = { onShowHighlightMenu = function(this) rec("native menu") end }
        Sel.uninstall()
        Sel.install(RH)
        local saved_enabled = Sel.enabled
        Sel.enabled = function() return true end
        local r5 = setmetatable(fakeRh(), { __index = RH })
        calls, shown = {}, {}
        RH.onShowHighlightMenu(r5)
        check("hook: the card instead of KOReader's menu", not called("native menu") and r5.highlight_dialog ~= nil)
        Sel.enabled = function() return false end
        calls = {}
        RH.onShowHighlightMenu(fakeRh())
        check("hook: redesign off -> KOReader's menu", called("native menu"))
        Sel.enabled = function() return true end
        calls = {}
        RH.onShowHighlightMenu({ selected_text = { text = "x" }, view = { highlight = {} } })
        check("hook: an error or nothing to show -> KOReader's menu", called("native menu"))
        Sel.enabled = saved_enabled
        Sel.uninstall()
        check("uninstall puts KOReader's method back", RH.onShowHighlightMenu ~= nil and Sel._hooks == nil)
    end
end

print("== 4.14.0: «Cerca nel libro» (mockup «Cerca»)")
do
    local BS = require("librimela/book_search")
    local toc = {
        { title = "Prologo", page = 1, depth = 1 },
        { title = "Il porto", page = 5, depth = 1 },
        { title = "Una sezione", page = 7, depth = 2 },
        { title = "Il sentiero", page = 20, depth = 1 },
        { title = "Il faro", page = 40, depth = 1 },
    }
    local n, title = BS.chapterOf(toc, 8)
    check("chapterOf: the top-level chapter (a section counts in its chapter)", n == 2 and title == "Il porto", n)
    check("chapterOf: the first page of a chapter", (BS.chapterOf(toc, 20)) == 3)
    check("chapterOf: no table of contents / page before it -> nil",
        BS.chapterOf(nil, 3) == nil and BS.chapterOf({ { title = "A", page = 4, depth = 1 } }, 2) == nil)
    check("chapterOf: depths starting at 2 still give the top level", (BS.chapterOf({ { title = "A", page = 1, depth = 2 },
        { title = "B", page = 9, depth = 3 }, { title = "C", page = 10, depth = 2 } }, 11)) == 2)

    local chap = function(p) return BS.chapterOf(toc, p) end
    local items = { { idx = 1, page = 2 }, { idx = 2, page = 6 }, { idx = 3, page = 24 }, { idx = 4, page = 21 },
        { idx = 5, page = 45 }, { idx = 6, page = 6 } }
    local g = BS.group(items, chap, 22)
    check("group: the chapter you are in first, marked", g[1].n == 3 and g[1].here == true and g[2].here == false)
    check("group: then by the nearest result (5 at page 6, 6 at 45: 16 vs 23; 1 at 2: 20)",
        g[2].n == 2 and g[3].n == 1 and g[4].n == 4, g[2].n .. g[3].n .. g[4].n)
    check("group: inside a chapter by page, then by order found",
        g[1].items[1].idx == 4 and g[1].items[2].idx == 3 and g[2].items[1].idx == 2 and g[2].items[2].idx == 6)
    local none = BS.group({ { idx = 1, page = 3 } }, function() return nil end, 1)
    check("group: no chapters -> one group without number", #none == 1 and none[1].n == nil and none[1].here == false)
    check("showLabels: none without chapters, shown with them", BS.showLabels(none) == false and BS.showLabels(g) == true
        and BS.showLabels({ { n = 1 } }) == true)

    check("summary: counts", BS.summary(14, 4) == "14 risultati in 4 capitoli" and BS.summary(1, 1) == "1 risultato"
        and BS.summary(3, 1) == "3 risultati" and BS.summary(0, 0) == "Nessun risultato")
    check("groupLabel: number, title, «dove sei»", BS.groupLabel({ n = 3, title = "Il sentiero", here = true })
        == "3 · Il sentiero · dove sei" and BS.groupLabel({ n = 1, title = "Prologo" }) == "1 · Prologo"
        and BS.groupLabel({}) == "Prima dei capitoli")

    local PTF = { header = "H", bold_start = "<", bold_end = ">" }
    check("snippet: KOReader's Poor Text Formatting, the word in bold",
        BS.snippet({ prev_text = "il", matched_text = "mar", matched_word_suffix = "e", next_text = ", poi" }, PTF)
            == "Hil <mare>, poi"
        and BS.snippet({ prev_text = "il ", matched_text = "mare", next_text = "blu" }, PTF) == "Hil <mare> blu")
    check("snippet: one flow, no space before an empty context",
        BS.snippet({ prev_text = "", matched_text = "Capitolo", next_text = " 2\nQuesto è" }, PTF) == "H<Capitolo> 2 Questo è"
        and BS.snippet({ prev_text = "reale.\n", matched_text = "Capitolo" }, PTF) == "Hreale. <Capitolo>")

    check("options: v2026.03 has only the case", BS.options({}).case and not BS.options({}).whole)
    local o = BS.options({ whole_words = false, search_types = { { flags = 0x01FF } } })
    check("options: v2026.07+ whole words and accents", o.whole and o.accents)

    -- hooks: the page instead of KOReader's dialog and list; KOReader's on error or when off
    local RS = {}
    function RS.onShowFulltextSearchInput() rec("native input") end
    function RS.onShowFindAllResults() rec("native list") end
    local saved_show, saved_enabled = BS.show, BS.enabled
    local shown
    BS.show = function(rs, q, cached) shown = { rs = rs, q = q, cached = cached } end
    BS.enabled = function() return true end
    check("install on ReaderSearch", BS.install(RS) == true)
    local rs = setmetatable({ ui = { document = {} } }, { __index = RS })
    calls = {}
    check("hook: the search opens the page", rs:onShowFulltextSearchInput("mare") == true and shown.q == "mare"
        and not called("native input"))
    shown = nil
    rs:onShowFindAllResults()
    check("hook: no results yet -> KOReader's list (that asks)", shown == nil and called("native list"))
    rs.findall_results, rs.last_search_text = { {} }, "mare"
    calls = {}
    rs:onShowFindAllResults()
    check("hook: last results -> the page, cached", shown and shown.cached == true and shown.q == "mare"
        and not called("native list"))
    BS.show = function() error("boom") end
    calls = {}
    rs:onShowFulltextSearchInput()
    check("hook: an error -> KOReader's dialog", called("native input"))
    BS.show = saved_show
    BS.enabled = function() return false end
    calls = {}
    rs:onShowFulltextSearchInput()
    check("hook: restyle off -> KOReader's dialog", called("native input"))
    BS.enabled = saved_enabled
    BS.uninstall()
    check("uninstall puts KOReader's methods back", BS._hooks == nil and rawget(RS, "onShowFulltextSearchInput") ~= nil)
end

print("== 4.14.1: «Cerca nel libro», la pagina vera (stub) e il ↺ della barra")
do
    local BS = require("librimela/book_search")
    -- modules this page needs that the generic stubs lack (given back at the end)
    local saved_mods = {}
    local function use(name, mod) saved_mods[name] = { package.loaded[name] }; package.loaded[name] = mod end
    local InputDialogS = widget()
    function InputDialogS:getInputText() return self.input end
    function InputDialogS:onShowKeyboard() rec("keyboard", self.input or "") end
    use("ui/widget/inputdialog", InputDialogS)
    use("ui/widget/container/topcontainer", widget())
    use("ui/trapper", { wrap = function(_, f) f() end,
        dismissableRunInSubprocess = function(_, f) return true, f() end })
    use("ffi/utf8proc", { normalize_NFC = function(s) return s end })
    local UIM = package.loaded["ui/uimanager"]
    local open = {}
    local o_show, o_close, o_force = UIM.show, UIM.close, UIM.forceRePaint
    UIM.forceRePaint = function() end
    UIM.show = function(self, w) open[w] = true; return o_show(self, w) end
    local close_mode = {}
    UIM.close = function(self, w, mode)
        if w then open[w] = nil; close_mode[w] = mode or false end
        return o_close(self, w, mode)
    end

    -- a fake rolling book: one result every 3 pages, «page» = the number in the xpointer
    local pos = "/body/p[10]"
    local stack = {}
    local hits = 7
    local doc = { file = "/books/Il mare.epub" }
    function doc.getXPointer() return pos end
    local page_calls = 0
    function doc.getPageFromXPointer(_, x) page_calls = page_calls + 1; return tonumber(x:match("%[(%d+)%]")) end
    function doc.getTextFromXPointers() end
    function doc.findAllText(_, text, _ci, _nb, max)
        rec("findAllText", text)
        local r = {}
        for i = 1, math.min(hits, max) do
            r[i] = { start = "/body/p[" .. (i * 3) .. "]", prev_text = "il ", matched_text = text, next_text = " blu" }
        end
        return r
    end
    local ui = { document = doc, doc_props = { display_title = "Il mare" }, view = { state = {} },
        rolling = { onGotoXPointer = function(_, x) pos = x end },
        link = { addCurrentLocationToStack = function() stack[#stack + 1] = pos end,
                 popFromLocationStack = function() table.remove(stack) end },
        annotation = { getPageRef = function() return nil end },
        toc = { toc = { { title = "Uno", page = 1, depth = 1 }, { title = "Due", page = 9, depth = 1 } } } }
    function ui.getCurrentPage() return doc:getPageFromXPointer(pos) end
    -- KOReader's ReaderSearch, the parts the page uses (readersearch.lua, v2026.07.2)
    local RS = { findall_max_hits = 5000, findall_nb_context_words = 3 }
    RS.__index = RS
    function RS:onShowFulltextSearchInput(s) rec("native input", s or "") end
    function RS:onShowFindAllResults() rec("native list") end
    function RS:gotoResultsItem(idx, save)
        local item = self.result_menu.item_table[idx]
        if save then self.ui.link:addCurrentLocationToStack() end
        self.ui.rolling:onGotoXPointer(item.start)
        self.findall_results_item_index = idx
    end
    function RS:onGoToStartPage()
        if self.start_page then self.ui.rolling:onGotoXPointer(self.start_page) end
    end
    -- ↺ of the «1 / N» bar (readersearch.lua:1039-1043)
    local function undo(rs) rs:onGoToStartPage(); rs.ui.link:popFromLocationStack() end
    local saved_enabled = BS.enabled
    BS.enabled = function() return true end
    BS.install(RS)
    local rs = setmetatable({ ui = ui, view = ui.view, case_insensitive = true,
        start_page = "/body/p[99]", last_search_hash = "mare" .. "true" }, RS)   -- left by KOReader's dialog

    local function find(w, name, seen)
        seen = seen or {}
        if type(w) ~= "table" or seen[w] then return nil end
        seen[w] = true
        if w.name == name then return w end
        for k, v in pairs(w) do
            if type(v) == "table" and k ~= "ui" and k ~= "rs" and k ~= "show_parent" and k ~= "dimen" then
                local f = find(v, name, seen)
                if f then return f end
            end
        end
    end

    calls = {}
    local okS, page = pcall(BS.show, rs, "mare")
    check("page: opens and searches without errors", okS and page and called("findAllText mare"), tostring(page))
    check("page: 7 results, shown", okS and page.results and #page.results == 7 and open[page])
    check("page: the start page is where the search began (p. 10, not p. 99 of an older search)",
        rs.start_page == "/body/p[10]", tostring(rs.start_page))
    check("page: KOReader's cache key cleared (its list must not reuse other results)", rs.last_search_hash == nil)
    local row = okS and find(page, "booksearch:result:2")
    check("page: the rows can be tapped", row ~= nil and type(row.callback) == "function")
    local okT, errT = pcall(function() row.callback() end)
    check("tap on a result: KOReader jumps there with its own bar", okT and pos ~= "/body/p[10]"
        and rs.result_menu and rs.result_menu.item_table == rs.findall_results and not open[page], tostring(errT))
    check("tap on a result: the start is in the location stack («Indietro»)", #stack == 1 and stack[1] == "/body/p[10]")
    undo(rs)
    check("↺ of the bar: back to the page where the search began", pos == "/body/p[10]", pos)
    check("↺ of the bar: the location stack as before the search", #stack == 0, #stack)

    -- the counter «2 / 7» reopens the page; the same word keeps the start, a new word starts
    -- where the reader is (4.14.3, review of 4.14.1: as KOReader's searchCallback)
    if row then row.callback() end
    calls = {}
    local before_pages = page_calls
    local again = BS.show(rs, rs.last_search_text, true)
    check("counter: the page again, results not searched again", again.results and #again.results == 7
        and not called("findAllText"))
    check("counter: the pages of the results not computed again (5000 with many results)",
        page_calls - before_pages <= 1, page_calls - before_pages)
    check("counter: reopened, the start of the first search", rs.start_page == "/body/p[10]", tostring(rs.start_page))
    local here_now = pos
    again:setQuery("blu")
    check("counter: a new word starts where the reader is", rs.start_page == here_now, tostring(rs.start_page))
    again:onClose()

    -- review of 4.14.1, E1: «Ultimi risultati» after reading on, a new word, a jump, ↺
    pos, stack = "/body/p[10]", {}
    local first = BS.show(rs, "mare")
    local r1 = find(first, "booksearch:result:2")
    if r1 then r1.callback() end
    undo(rs)
    pos = "/body/p[80]"                       -- read on to p. 80
    local last_res = BS.show(rs, rs.last_search_text, true)
    last_res:setQuery("sole")
    local r2 = find(last_res, "booksearch:result:2")
    if r2 then r2.callback() end
    undo(rs)
    check("E1: ↺ after a new word from «Ultimi risultati» goes back to the page being read",
        pos == "/body/p[80]" and #stack == 0, pos .. " " .. #stack)

    -- review of 4.14.3, 1 (R1, R2): from «Ultimi risultati» after reading on, the SAME word
    -- again, or an option touched, starts where the reader is too (as KOReader)
    local function from_last_results(act)
        pos, stack = "/body/p[10]", {}
        local s1 = BS.show(rs, "mare")
        local a = find(s1, "booksearch:result:2")
        if a then a.callback() end
        undo(rs)
        pos = "/body/p[80]"
        local lr = BS.show(rs, rs.last_search_text, true)
        act(lr)
        local b = find(lr, "booksearch:result:2")
        if b then b.callback() end
        undo(rs)
        return pos, #stack
    end
    local p1, n1 = from_last_results(function(lr) lr:setQuery("mare") end)
    check("R2: the same word again from «Ultimi risultati», ↺ goes back to the page being read",
        p1 == "/body/p[80]" and n1 == 0, p1 .. " " .. n1)
    local p2, n2 = from_last_results(function(lr)
        local chip = find(lr, "booksearch:case")
        if chip then chip.callback() end
    end)
    check("R1: «Maiuscole uguali» touched in «Ultimi risultati», ↺ goes back to the page being read",
        p2 == "/body/p[80]" and n2 == 0, p2 .. " " .. n2)
    rs.case_insensitive = true

    do -- L13: an option or a word changed, then the search cancelled: as the page still shows
        local T = package.loaded["ui/trapper"]
        local run = T.dismissableRunInSubprocess
        local pc = BS.show(rs, "mare")
        local res = pc.results
        local start = rs.start_page
        T.dismissableRunInSubprocess = function() return false end
        local chip = find(pc, "booksearch:case")
        chip.callback()
        check("L13: option changed and search cancelled: the option goes back", rs.case_insensitive == true)
        pc:setQuery("sole")
        check("L13: word changed and search cancelled: word of the results shown", pc.query == "mare"
            and rs.last_search_text == "mare" and pc.results == res and rs.start_page == start)
        T.dismissableRunInSubprocess = run
        chip.callback()
        check("guard: L13: search completed: the option stays", rs.case_insensitive == false)
        rs.case_insensitive = true
        pc:onClose()
    end

    -- review of 4.14.3, LM2: after a change of font (other page count) the pages of the
    -- results are computed again when the counter reopens the page
    pos = "/body/p[10]"
    local npages = 300
    doc.getPageCount = function() return npages end
    local f1 = BS.show(rs, "mare")
    f1:onClose()
    local c0 = page_calls
    BS.show(rs, rs.last_search_text, true):onClose()
    check("LM2: same font, the pages of the results are not computed again", page_calls - c0 <= 1, page_calls - c0)
    npages = 420
    c0 = page_calls
    BS.show(rs, rs.last_search_text, true):onClose()
    check("LM2: another page count (font changed), the pages of the results computed again",
        page_calls - c0 >= 7, page_calls - c0)
    doc.getPageCount = nil

    -- 4.14.7 (review of 4.14.3, 6): KOReader's list shows the pages after the one being read in
    -- grey, as when KOReader prepares the results; one line says what the long press does
    local dimp = BS.show(rs, "mare")
    local o_cur = ui.getCurrentPage
    local cur_page = math.huge
    for _, e in ipairs(dimp.results or {}) do cur_page = math.min(cur_page, e.page) end
    ui.getCurrentPage = function() return cur_page end
    local dim_ok, n_after, n_before = true, 0, 0
    for _, e in ipairs(dimp.results or {}) do
        local f = e.item.mandatory_dim_func
        local d = type(f) == "function" and f()
        if d ~= (e.page > cur_page) then dim_ok = false end
        if e.page > cur_page then n_after = n_after + 1 else n_before = n_before + 1 end
    end
    cur_page = 10000
    local none_after = true
    for _, e in ipairs(dimp.results or {}) do if type(e.item.mandatory_dim_func) ~= "function" or e.item.mandatory_dim_func() then none_after = false end end
    ui.getCurrentPage = o_cur
    check("6: KOReader's list, pages after the current one in grey, the others not",
        dim_ok and n_after > 0 and n_before > 0 and none_after, n_after .. " " .. n_before)
    local function hasText(wd, t, seen)
        if type(wd) ~= "table" then return false end
        seen = seen or {}
        if seen[wd] then return false end
        seen[wd] = true
        if type(rawget(wd, "text")) == "string" and wd.text:find(t, 1, true) then return true end
        for _, c in ipairs(wd) do if hasText(c, t, seen) then return true end end
        return false
    end
    check("6: a line under the results says what the long press does", hasText(dimp, "Tieni premuto"))
    dimp:onClose()

    -- review of 4.14.1, E2: the book opened again, «Cerca nel libro» from the menu
    local saved_text = rs.last_search_text
    rs.last_search_text = nil
    ui.doc_settings = { readSetting = function(_, k) return k == "fulltext_search_last_search_text" and "faro" or nil end,
        saveSetting = function() end }
    calls = {}
    local reopened = BS.show(rs)
    runTicks()
    check("E2: after reopening the book the field shows the last search", reopened.query == "faro"
        and called("keyboard faro"), tostring(reopened.query))
    reopened:onClose()
    ui.doc_settings, rs.last_search_text = nil, saved_text

    -- long press on a result: KOReader's own list at that result (its ☰ menu, its long press)
    local lp = BS.show(rs, "mare")
    local r3 = find(lp, "booksearch:result:3")
    -- the result of that row (rows are «nearest first», not in the book's order)
    local row3_idx
    for k, e in ipairs(lp.groups and (function() local f = {} for _, g in ipairs(lp.groups) do for _, it in ipairs(g.items) do f[#f + 1] = it.idx end end return f end)() or {}) do
        if k == 3 then row3_idx = e end
    end
    calls = {}
    if r3 and r3.hold_callback then r3.hold_callback() end
    check("long press on a result: the page closes, KOReader's list at that result",
        r3 and not open[lp] and called("native list") and row3_idx ~= nil and rs.findall_results_item_index == row3_idx
        and rs.last_search_hash ~= nil)
    -- review of 4.14.3, 6 (R5): without KOReader's list the long press leaves the page open
    local lp2 = BS.show(rs, "mare")
    local r5 = find(lp2, "booksearch:result:3")
    local saved_list = BS._orig_list
    BS._orig_list = nil
    if r5 and r5.hold_callback then pcall(r5.hold_callback) end
    BS._orig_list = saved_list
    check("R5: long press without KOReader's list, the page stays open", r5 ~= nil and open[lp2] == true)
    lp2:onClose()

    -- opened from the menu or from the 🔍 of the bar: the last search already written
    calls = {}
    local menu = BS.show(rs)
    runTicks()
    check("menu: the field shows the last search", menu.query == "mare", tostring(menu.query))
    check("menu: the keyboard opens with the last search", called("keyboard mare"))
    menu:onClose()

    -- the limit of KOReader (findall_max_hits): said, not silent
    rs.findall_max_hits, hits = 4, 9
    calls = {}
    local capped = BS.show(rs, "mare")
    check("limit: KOReader's «too many» notice", called("show Troppi risultati"))
    check("limit: the summary says these are the first ones", BS.summary(4, 2, true) == "Primi 4 risultati in 2 capitoli"
        and BS.summary(4, 1, true) == "Primi 4 risultati" and BS.summary(4, 2) == "4 risultati in 2 capitoli")
    capped:onClose()
    -- review of 4.14.1, E3: results of KOReader's «Tutti» (or reopened) at the limit
    calls = {}
    local capped2 = BS.show(rs, rs.last_search_text, true)
    check("E3: the limit said for results not searched by the page too", capped2.capped == true
        and called("show Troppi risultati"))
    capped2:onClose()
    rs.findall_max_hits, hits = 5000, 7

    -- «Altro…»: KOReader's own dialog (◁ ▷, regular expressions), not this page again
    local p2 = BS.show(rs, "mare")
    local more = find(p2, "booksearch:native")
    check("«Altro…»: present", more ~= nil and type(more.callback) == "function")
    calls = {}
    if more then more.callback() end
    check("«Altro…»: the page closes and KOReader's dialog opens with the word", not open[p2] and called("native input mare"))
    -- emulator, 15/12: closed with no refresh, the page stayed on screen around KOReader's dialog
    check("«Altro…»: the whole screen refreshed as the page closes", close_mode[p2] == "ui", tostring(close_mode[p2]))

    -- an error after the page is open: back to KOReader's dialog, the page closed
    local p3 = BS.show(rs, "mare")
    local orig_build = p3.build
    p3.build = function() error("boom") end
    calls = {}
    local okE = pcall(function() p3:setQuery("faro") end)
    -- 4.14.3: results already there -> KOReader's list of them (its dialog otherwise)
    check("error while drawing again: no error out, KOReader's list, page closed",
        okE and called("native list") and not open[p3])
    p3.build = orig_build

    -- review of 4.14.1, E4: opened without a word, the drawing fails: no keyboard of the
    -- closed page over KOReader's dialog
    local saved_last = rs.last_search_text
    rs.last_search_text = nil
    local Pg = BS.pageClass()
    local ob4, or4 = Pg.build, Pg.refresh
    local fail_next = false
    Pg.refresh = function(self) if fail_next then return self:fallback("boom") end return or4(self) end
    calls = {}
    local e4 = BS.show(rs)
    e4:fallback("boom")
    runTicks()
    check("E4: after an error only KOReader's dialog, not the keyboard of the closed page",
        called("native input") and not called("keyboard"))
    Pg.build, Pg.refresh = ob4, or4
    rs.last_search_text = saved_last

    -- review of 4.14.1, M2: an error while painting the page does not stop KOReader
    local p5 = BS.show(rs, "mare")
    local InputContainerS = package.loaded["ui/widget/container/inputcontainer"]
    local oip = InputContainerS.paintTo
    InputContainerS.paintTo = function() error("paint boom") end
    calls = {}
    local okP5 = pcall(function() p5:paintTo({}, 0, 0) end)
    InputContainerS.paintTo = oip
    runTicks()
    check("M2: an error while painting: no error out, KOReader's list or dialog instead",
        okP5 and p5._lm_broken == true and (called("native input") or called("native list")))

    -- an error while building: the page is never shown (no broken page under KOReader's)
    local Page = BS.pageClass()
    local ob = Page.build
    Page.build = function() error("boom") end
    local before = 0
    for _ in pairs(open) do before = before + 1 end
    local okB = pcall(BS.show, rs, "mare")
    local after = 0
    for _ in pairs(open) do after = after + 1 end
    check("error while building: BS.show fails before showing anything", not okB and after == before)
    Page.build = ob

    BS.uninstall()
    BS.enabled = saved_enabled
    UIM.show, UIM.close, UIM.forceRePaint = o_show, o_close, o_force
    for name, v in pairs(saved_mods) do package.loaded[name] = v[1] end
end

print("== 4.15.0 A-1: a chapter of Tascabile in the reading controls")
do
    local Controls = require("librimela/controls")
    local Comics = require("librimela/comics")
    local R = require("librimela/content/registry")
    local file = "/mnt/us/Tascabile/cache/online/x9f3.cbz"
    local tui = makeReader(file, "mupdf")
    tui.getCurrentPage = function() return 1 end
    tui.document.getPageCount = function() return 20 end
    local tp = newPlugin(tui)
    local function find(w, name, seen)
        seen = seen or {}
        if type(w) ~= "table" or seen[w] then return nil end
        seen[w] = true
        if w.name == name and w.callback then return w end
        for _, c in ipairs(w) do local r = find(c, name, seen) if r then return r end end
        for _, k in ipairs({ "top", "bottom", "menu" }) do if rawget(w, k) then local r = find(w[k], name, seen) if r then return r end end end
        return nil
    end
    local function texts(w, out, seen)
        out, seen = out or {}, seen or {}
        if type(w) ~= "table" or seen[w] then return out end
        seen[w] = true
        if type(w.text) == "string" then out[#out + 1] = w.text end
        for _, c in ipairs(w) do texts(c, out, seen) end
        return out
    end
    local function topText(ctl) return table.concat(texts(ctl.top), "|") end
    -- a normal book: nothing changes
    local book = Controls:new{ plugin = tp, mode = "chrome" }
    local plain_top = topText(book)
    check("A-1: a book: no chapter buttons, no series name", find(book, "chapter_prev") == nil
        and find(book, "chapter_next") == nil and find(book, "series") == nil and find(book, "menu") ~= nil)
    -- an older Tascabile: tracking only (no describe, no TascabileOpenSeries)
    Comics._named = {}
    tui.tascabile = { tracking = function() return { key = "op", chapter = 181 } end }
    local old = Controls:new{ plugin = tp, mode = "chrome" }
    check("A-1: an older Tascabile: the top strip says what it said before, no tap on it",
        topText(old) == plain_top and find(old, "series") == nil, topText(old))
    check("A-1: ◀ Capitolo / Capitolo ▶ in the bottom strip, «Menu» stays",
        find(old, "chapter_prev") ~= nil and find(old, "chapter_next") ~= nil and find(old, "menu") ~= nil)
    calls = {}
    find(old, "chapter_next").callback()
    check("A-1: Capitolo ▶ = Tascabile's own event, the controls close", called("event TascabileNextChapter") and called("close"))
    calls = {}
    find(old, "chapter_prev").callback()
    check("A-1: ◀ Capitolo = TascabilePrevChapter", called("event TascabilePrevChapter"))
    -- Tascabile names the chapter (Content API describe)
    R.register({ id = "tasc_a1", items = function() return {} end, open = function() end,
        owns = function(p) return p == file end,
        describe = function() return { series = "One Piece", chapter = "Capitolo 181" } end })
    Comics._named = {}
    local named = Controls:new{ plugin = tp, mode = "chrome" }
    check("A-1: the top strip names the chapter and the series", topText(named):find("Capitolo 181 · One Piece", 1, true) ~= nil
        and topText(named):find("›", 1, true) == nil and topText(named):find("pagine", 1, true) == nil, topText(named))
    check("A-1: without TascabileOpenSeries the name is not a button", find(named, "series") == nil)
    -- a Tascabile with the event: the name opens the series' page
    tui.tascabile.onTascabileOpenSeries = function() end
    local open = Controls:new{ plugin = tp, mode = "chrome" }
    local s = find(open, "series")
    check("A-1: with TascabileOpenSeries the name is a button (with ›)", s ~= nil
        and topText(open):find("Capitolo 181 · One Piece", 1, true) ~= nil, topText(open))
    calls = {}
    if s then s.callback() end
    check("A-1: a tap on the name: controls closed, TascabileOpenSeries sent", called("close") and called("event TascabileOpenSeries"))
    -- a callable table (KOReader's plugin loader wraps on… handlers) counts too
    tui.tascabile.onTascabileOpenSeries = setmetatable({}, { __call = function() end })
    check("A-1: a wrapped handler counts", Comics.canOpenSeries(tui) == true)
    -- describe failing: no error, the strip of before
    R.unregister("tasc_a1")
    R.register({ id = "tasc_a1b", items = function() return {} end, open = function() end,
        owns = function(p) return p == file end, describe = function() error("broken") end })
    Comics._named = {}
    local okB, broken = pcall(Controls.new, Controls, { plugin = tp, mode = "chrome" })
    check("A-1: a describe() that fails: no error, pages left as before", okB and topText(broken) == plain_top)
    R.unregister("tasc_a1b")
    -- the reading menu: the bottom strip keeps only its text
    local menu = Controls:new{ plugin = tp, mode = "menu" }
    check("A-1: the reading menu: no chapter buttons in the strip under it", find(menu, "chapter_prev") == nil)
    tui.tascabile = nil
    Comics._named = {}
end

print("== 4.15.0 A-6: the daily update check in a subprocess")
do
    local env = fakeEnv({ version = "99.0.0" })
    -- the subprocess: run at once here, its answer kept in a fake pipe
    local pipe, waited = nil, {}
    local ff = {
        runInSubProcess = function(fn) fn(1, 7); return 4242, 9 end,
        writeToFD = function(_, data) pipe = data; return true end,
        getNonBlockingReadSize = function() return pipe and #pipe or 0 end,
        isSubProcessDone = function(_, wait) if wait then waited[#waited + 1] = true end; return pipe ~= nil end,
        readAllFromFD = function() local d = pipe; return d end,
        terminateSubProcess = function() rec("terminate") end,
    }
    local tasks = {}
    local um = { scheduleIn = function(_, s, f) tasks[#tasks + 1] = { s = s, f = f } end }
    local function runTasks(max)
        for _ = 1, max or 100 do
            local t = table.remove(tasks, 1)
            if not t then return end
            t.f()
        end
    end
    local got
    U._checking = false
    local started = U.checkInBackground(env, "3.0.0", function(rel, info) got = { rel = rel, info = info } end,
        { ffiutil = ff, UIManager = um })
    check("A-6: the check starts and returns at once (nothing answered yet)", started == true and got == nil and #tasks == 1)
    runTasks()
    check("A-6: GitHub's answer read from the subprocess, parsed in KOReader", got and got.rel and got.rel.version == "99.0.0",
        got and tostring(got.info))
    check("A-6: only the release page asked, in the subprocess", #env.requests == 1 and env.requests[1] == U.API)
    -- a network error comes back as nil + message
    pipe, got, tasks = nil, nil, {}
    local env2 = { request = function() return nil, "Connessione non riuscita (timeout)." end, jsonDecode = env.jsonDecode }
    U.checkInBackground(env2, "3.0.0", function(rel, info) got = { rel = rel, info = info } end, { ffiutil = ff, UIManager = um })
    runTasks()
    check("A-6: a network error: nil and the message", got and got.rel == nil and got.info == "Connessione non riuscita (timeout).")
    -- a subprocess that never answers is stopped
    local silent = {}
    for k, v in pairs(ff) do silent[k] = v end
    silent.runInSubProcess = function() return 4243, 10 end
    silent.getNonBlockingReadSize = function() return 0 end
    silent.isSubProcessDone = function() return false end
    silent.readAllFromFD = function() return "" end
    got, tasks, calls = nil, {}, {}
    U.checkInBackground(env, "3.0.0", function(rel, info) got = { rel = rel, info = info } end, { ffiutil = silent, UIManager = um })
    local n = 0
    while #tasks > 0 and n < 1000 and not got do n = n + 1; runTasks(1) end
    check("A-6: no answer within the time: subprocess stopped, an error", got and got.rel == nil and called("terminate")
        and tostring(got.info):find("120", 1, true) ~= nil, got and tostring(got.info))
    -- X-2 (4.17.0): «Annulla» stops the subprocess, done is not called, a new check starts
    got, tasks, calls = nil, {}, {}
    U.checkInBackground(env, "3.0.0", function(rel, info) got = { rel = rel, info = info } end, { ffiutil = silent, UIManager = um })
    check("X-2: cancelCheck stops the check", U.cancelCheck() == true and called("terminate") and U._checking == false)
    n = 0
    while #tasks > 0 and n < 20 do n = n + 1; runTasks(1) end
    check("X-2: stopped: no answer, nothing left running", got == nil and #tasks == 0 and U.cancelCheck() == false)
    -- one check at a time
    U._checking = true
    check("A-6: a second check while one runs does not start", U.checkInBackground(env, "3.0.0", function() end,
        { ffiutil = ff, UIManager = um }) == false)
    U._checking = false
    -- an error in the callback does not escape (a UIManager task is not protected)
    pipe, tasks = nil, {}
    U.checkInBackground(env, "3.0.0", function() error("boom") end, { ffiutil = ff, UIManager = um })
    local okT = pcall(runTasks)
    check("A-6: an error in the callback stays inside", okT and U._checking == false)
    -- without runInSubProcess (tests, other platforms): synchronous, as before
    got = nil
    U.checkInBackground(env, "3.0.0", function(rel) got = rel end, { ffiutil = {}, UIManager = um })
    check("A-6: without a subprocess: the check of before, at once", got and got.version == "99.0.0")
    -- the plugin waits for the Home before checking
    local src = io.open(PLUGIN .. "/main.lua"):read("*a")
        .. io.open(PLUGIN .. "/librimela/plugin/updates.lua"):read("*a")
    check("A-6: main.lua: the automatic check after the Home, in the background",
        src:find("UIManager:scheduleIn(LibriMela.AUTO_CHECK_DELAY, check)", 1, true) ~= nil
        and src:find("Updater.checkInBackground(self:updaterEnv(), VERSION", 1, true) ~= nil)
    -- 4.15.2: the new Home (after a book) shows an offer that waited, and is the live one
    check("4.15.2: main.lua: the Home's start shows a waiting offer",
        src:find("pcall(self.offerPending, self)\n", 1, true) ~= nil
        and src:find("LibriMela._lm_live = self", 1, true) ~= nil)
end

print("== 4.15.0 G-5 / G-8: a head as tall as its right part, the title once on the shelf")
do
    local W = require("librimela/standalone/widgets")
    local tall = { getSize = function() return { w = 300, h = 160 } end }
    local short = { getSize = function() return { w = 300, h = 20 } end }
    check("G-5: headRowHeight: grows to a taller right part (+2)", W.headRowHeight(tall, true) == 160 + W.px(2))
    -- 4.16.0 (L-1): the row grows to a taller right part also without grow (nothing
    -- overflows above the lower row)
    check("G-5 / L-1: headRowHeight: a lower right part or none, the row; a taller one also without grow",
        W.headRowHeight(tall, false) == 160 + W.px(2) and W.headRowHeight(short, true) == W.px(W.LARGE_HEAD_H)
        and W.headRowHeight(short, false) == W.px(W.LARGE_HEAD_H) and W.headRowHeight(nil, true) == W.px(W.LARGE_HEAD_H))
    local function rowH(head) return head[1] and head[1][1] and head[1][1].dimen and head[1][1].dimen.h end
    check("G-5: screenHead with grow: the title row is as tall as the buttons", rowH(W.screenHead("Esplora", 1000, { right = tall, grow = true })) == 160 + W.px(2))
    check("L-1: screenHead without grow: as tall as the buttons too", rowH(W.screenHead("Esplora", 1000, { right = tall })) == 160 + W.px(2))
    check("L-1: screenHead with a short right part: the lower row", rowH(W.screenHead("Esplora", 1000, { right = short })) == W.px(W.LARGE_HEAD_H))
    local API = require("librimela/integration/ui")
    check("G-5: UI API MINOR 11", (tonumber(API.MINOR) or 0) >= 11)
    -- G-8: a cover without a picture on the Home's shelf
    local function tileTexts(t)
        local out = {}
        local function walk(w, seen)
            if type(w) ~= "table" or seen[w] then return end
            seen[w] = true
            if type(w.text) == "string" then out[#out + 1] = w.text end
            for _, c in ipairs(w) do walk(c, seen) end
        end
        walk(t[3], {}) -- the text under the cover
        return table.concat(out, "|")
    end
    local ph = W.coverTile{ title = "Dune", authors = "Frank Herbert", kind = "Libro", width = 200, compact = true,
        cover = function(cw, ch) return W.cover(nil, "Dune", nil, cw, ch) end }
    check("G-8: shelf, no picture: under the placeholder the author, not the title again", tileTexts(ph) == "Frank Herbert", tileTexts(ph))
    local ph2 = W.coverTile{ title = "Dune", kind = "Libro", width = 200, compact = true,
        cover = function(cw, ch) return W.cover(nil, "Dune", nil, cw, ch) end }
    check("G-8: no author: an empty line, the tile keeps its height", tileTexts(ph2) == " ")
    local img = W.coverTile{ title = "Dune", authors = "Frank Herbert", kind = "Libro", width = 200, compact = true,
        cover = function() return {} end }
    check("G-8: a cover with a picture: the title under it, as before", tileTexts(img) == "Dune")
    local lib = W.coverTile{ title = "Dune", authors = "Frank Herbert", kind = "Libro", width = 200,
        cover = function(cw, ch) return W.cover(nil, "Dune", nil, cw, ch) end }
    check("G-8: the Libreria's grid (not compact) keeps title and caption", tileTexts(lib):find("^Dune|") ~= nil, tileTexts(lib))
    -- G-7: a cover smaller than its place sits on the base, over the title (Home and Libreria)
    local bb = { getWidth = function() return 100 end, getHeight = function() return 80 end }
    local saved_iw = package.loaded["ui/widget/imagewidget"]
    package.loaded["ui/widget/imagewidget"] = saved_iw or widget()
    local cov = W.cover(bb, "Dune", nil, 200, 300)
    package.loaded["ui/widget/imagewidget"] = saved_iw
    local BC = require("ui/widget/container/bottomcontainer")
    check("G-7: a shorter cover is drawn at the bottom of its place (same base as the others)",
        getmetatable(cov) == BC and cov.dimen.h == 300)
    local function read(f) local h = io.open(PLUGIN .. "/" .. f, "r"); local t = h and h:read("*a") or ""; if h then h:close() end; return t end
    check("G-7: the Libreria and the Home build their tiles with the same cover function",
        read("librimela/standalone/library.lua"):find("return W.cover(bb, info.title, info.authors, cw, ch)", 1, true) ~= nil
        and read("librimela/standalone/library.lua"):find("W.coverTile{", 1, true) ~= nil
        and read("librimela/standalone/home.lua"):find("W.coverTile{", 1, true) ~= nil)
end

do -- 4.17.1 (L-6, L-7): what a first start sets in KOReader
    local FR, S = require("librimela/firstrun"), require("librimela/settings")
    local function disk(dirs, ok)
        local made = {}
        return { made = made, names = function() local o = {}; for d in pairs(dirs) do o[#o + 1] = d:match("([^/]+)$") end; return o end,
            isDir = function(p) return dirs[p] == true end,
            mkdir = function(p) made[#made + 1] = p; if ok ~= false then dirs[p] = true end end }
    end
    local kindle = { home_dir = "/mnt/us", isKindle = function() return true end, isTouchDevice = function() return true end }
    local kobo = { home_dir = "/mnt/onboard", isKindle = function() return false end, isTouchDevice = function() return true end }
    local function gs(t) local s = LuaSettings:open("fr-" .. tostring(t)); s.data = t; return s end

    local g, d = gs({}), disk({ ["/mnt/us/documents"] = true })
    check("L-7: a Kindle without home folder gets /mnt/us/books", FR.ensureHome(g, kindle, d) == "/mnt/us/books"
        and g.data.home_dir == "/mnt/us/books" and #d.made == 1)
    check("L-7: only once", FR.ensureHome(g, kindle, d) == nil and #d.made == 1)
    g, d = gs({}), disk({ ["/mnt/us/Books"] = true })
    check("L-7: an existing Books is used, nothing created", FR.ensureHome(g, kindle, d) == "/mnt/us/Books" and #d.made == 0)
    g, d = gs({ home_dir = "/mnt/us/documents" }), disk({})
    check("L-7: a home folder already chosen is not touched", FR.ensureHome(g, kindle, d) == nil
        and g.data.home_dir == "/mnt/us/documents" and #d.made == 0)
    g, d = gs({}), disk({}, false)
    check("L-7: folder not created: nothing saved", FR.ensureHome(g, kindle, d) == nil and g.data.home_dir == nil)
    g, d = gs({}), disk({})
    check("L-7: other readers keep KOReader's default", FR.ensureHome(g, kobo, d) == nil and g.data.home_dir == nil and #d.made == 0)
    check("L-7: the welcome says where the books go", dofile(PLUGIN .. "/main.lua").welcomeText("1", true, "/mnt/us/books"):find("«books»", 1, true) ~= nil
        and dofile(PLUGIN .. "/main.lua").welcomeText("1", true):find("«books»", 1, true) == nil)

    local saved = S.read("keyboard_checked")
    local function start(t, fresh) local s = gs(t); return FR.ensureKeyboard(s, kindle, fresh), s.data.virtual_keyboard_enabled end
    S.save("keyboard_checked", nil)
    local set, v = start({}, true)
    check("L-6: new installation: keyboard on the screen on", set and v == true)
    set, v = start({}, true)
    check("L-6: turned off by the user (setting deleted): stays off", not set and v == nil)
    S.save("keyboard_checked", nil)
    set, v = start({ virtual_keyboard_enabled = false }, true)
    check("L-6: a value already there is not touched", not set and v == false)
    S.save("keyboard_checked", nil)
    set, v = start({}, false)
    check("L-6: an update changes nothing, and marks it done", not set and v == nil and S.read("keyboard_checked") == true)
    S.save("keyboard_checked", saved)
end

print("== Libreria: controllo del 26/12/2026 (gruppi, griglia, foglio, bollino, pagina)")
do
    local W, UI, Data = require("librimela/standalone/widgets"), require("librimela/ui"), require("librimela/standalone/data")
    local Router = require("librimela/standalone/router")
    local okL, Lib = pcall(require, "librimela/standalone/library")
    check("library.lua loads", okL and type(Lib) == "table", Lib)
    local function texts(w)
        local out, seen = {}, {}
        local function walk(x)
            if type(x) ~= "table" or seen[x] then return end
            seen[x] = true
            if type(x.text) == "string" then out[#out + 1] = x.text end
            for _, c in ipairs(x) do walk(c) end
        end
        walk(w)
        return table.concat(out, "|")
    end

    -- 2. groups of one title: together, before «Autore sconosciuto»
    local function g(label, n, unknown)
        local t = { label = label, items = {}, unknown = unknown }
        for i = 1, n do t.items[i] = { file = label .. i } end
        return t
    end
    local function names(list)
        local t = {}
        for _, x in ipairs(list) do t[#t + 1] = x.label .. ":" .. #x.items end
        return table.concat(t, "|")
    end
    local m = Data.mergeSingles({ g("Asimov", 1), g("Herbert", 3), g("King", 1), g("Autore sconosciuto", 1, true) }, "author")
    check("groups: the authors with one title share one group, the unknown ones stay last",
        names(m) == "Herbert:3|Autori con un solo titolo:2|Autore sconosciuto:1", names(m))
    check("groups: the titles keep the order of their authors", m[2].items[1].file == "Asimov1" and m[2].items[2].file == "King1")
    check("groups: series have their own words", names(Data.mergeSingles({ g("A", 1), g("B", 1) }, "series"))
        == "Serie con un solo titolo:2")
    check("groups: a lone author keeps the name", names(Data.mergeSingles({ g("Asimov", 1), g("Herbert", 3) }, "author"))
        == "Asimov:1|Herbert:3")
    local by = Data.group({ { file = "/a" }, { file = "/b" } }, "author",
        function(f) return { authors = f == "/a" and "Asimov" or nil } end)
    check("groups: Data.group marks the unknown one", by[1].unknown == nil and by[2].unknown == true)

    -- 2, 5, 6. size of the covers. Logical units: 600 wide, 797 to 811 high (every Paperwhite and Colorsoft)
    local function th(w) return math.floor(w * 3 / 2) + 50 end
    local HEAD, GAP = 58, 18
    for _, sh in ipairs({ 797, 800, 811 }) do
        for _, filtered in ipairs({ false, true }) do
            local avail = sh - 76 - 54 - (6 + 30 + 49 + 46) - (filtered and 44 or 16) - Lib.BOTTOM_ROOM
            for cols = 3, 5 do
                local gap = cols == 5 and 14 or GAP
                local where = cols .. " columns, " .. sh .. (filtered and ", filter on" or "")
                local tw, tile_h, cg = Lib.gridFit(544, cols, avail, gap, th)
                check("grid: two rows, " .. where, 2 * tile_h + gap <= avail, tw .. " " .. tile_h .. " in " .. avail)
                check("grid: the row keeps the full width, " .. where, cols * tw + (cols - 1) * cg <= 544
                    and cols * tw + (cols - 1) * cg > 544 - cols)
                if cols > 3 then
                    local gtw, gth = Lib.gridFit(544, cols, avail, gap, th, HEAD)
                    check("groups: two of them on a page, " .. where, 2 * (gth + HEAD) + gap <= avail, gtw .. " " .. gth)
                end
            end
        end
    end
    -- landscape: title of the group and its covers on the same page
    for cols = 3, 5 do
        local avail = 600 - 76 - 54 - 131 - 16 - Lib.BOTTOM_ROOM
        local _, gth = Lib.gridFit(744, cols, avail, GAP, th, HEAD)
        check("groups: landscape, " .. cols .. " columns: the title never alone", gth + HEAD <= avail, gth .. " in " .. avail)
    end

    -- the whole screen, with the widgets of the tests
    local saved = { items = Data.libraryItems, info = Data.bookInfo, home = Data.homeDir, prefs = Lib.savePrefs,
        tile = W.coverTile, row = W.listRow, head = W.groupHeader, st = Router.state.library, coll = Data.collections }
    local books = {}
    for i = 1, 40 do books[i] = { file = "/b/" .. i .. ".epub", text = "Libro " .. i } end
    Data.libraryItems = function() return books end
    Data.homeDir = function() return "/b" end
    Data.bookInfo = function(f)
        local i = tonumber(f:match("(%d+)%.epub$")) or 0
        return { title = "Libro " .. i, authors = i <= 4 and "Asimov" or ("Autore " .. i), kind = "Libro", status = "new",
            percent = 0.1, indexed = true }
    end
    Lib.savePrefs = function() end
    local tiles, heads, rows = 0, {}, 0
    W.coverTile = function(o) tiles = tiles + 1; return saved.tile(o) end
    W.listRow = function(o) rows = rows + 1; return saved.row(o) end
    W.groupHeader = function(l, n, w) heads[#heads + 1] = l .. ":" .. n; return saved.head(l, n, w) end
    local s_top = package.loaded["ui/widget/container/topcontainer"]
    package.loaded["ui/widget/container/topcontainer"] = s_top or widget()
    local function open(st)
        st._restored, st.filter = true, st.filter or "all"
        st.sort = st.sort or "title"
        Router.state.library = st
        tiles, heads, rows = 0, {}, 0
        local ok, scr = pcall(function()
            local s = Lib:new{}
            if not s.all then Lib.init(s) end
            return s
        end)
        check("Libreria builds", ok, scr)
        return ok and scr or { page_ranges = {}, items = {} }
    end
    local scr = open({ group = "author", cols = 4 })
    check("groups, grid: the authors with one title together", table.concat(heads, "|"):find("Asimov:4", 1, true) ~= nil
        and scr.pages and scr.pages <= 7, tostring(scr.pages) .. " " .. table.concat(heads, "|"))
    open({ group = "author", view = "list" })
    check("groups, list: every author keeps the name", heads[2] == "Autore 10:1", table.concat(heads, "|"))

    -- 4. an empty tab says so
    local e = Data.emptyLibraryText(true, nil, "/x", "comics")
    check("empty Comics: its own words, no filter to blame", e.title == "Nessun comic in Libreria"
        and e.text == "Quelli che aggiungi compariranno qui.")
    check("empty Libri, Manga", Data.emptyLibraryText(true, nil, "/x", "books").title == "Nessun libro in Libreria"
        and Data.emptyLibraryText(true, nil, "/x", "manga").title == "Nessun manga in Libreria")
    check("a search in a tab keeps its words", Data.emptyLibraryText(true, "dune", "/x", "comics").title == "Nessun risultato")
    check("Comics without comics", texts(open({ filter = "comics" })):find("Nessun comic in Libreria", 1, true) ~= nil)
    check("Comics with a filter on: the filter is named",
        texts(open({ filter = "comics", format = "pdf" })):find("Nessun libro con questi filtri", 1, true) ~= nil)

    -- 6. «⋯» and «Azzera» end at the right margin
    local RC = require("ui/widget/container/rightcontainer")
    local tile = W.coverTile{ name = "t", title = "Dune", kind = "Libro", width = 300, more_callback = function() end,
        cover = function() return {} end }
    local function has(w, class)
        if type(w) ~= "table" then return false end
        for _, c in ipairs(w) do if getmetatable(c) == class or has(c, class) then return true end end
        return false
    end
    local more = findTap(tile, "t:more")
    check("grid: ⋯ flush with the right edge of the cover", more ~= nil and has(more, RC))
    local filtered = open({ status = "new" })
    local reset = findTap(filtered[1], "filters:reset")
    check("«Azzera» flush with the right margin, 44 high", reset ~= nil and getmetatable(reset[1]) == RC
        and reset[1].dimen.h == W.px(44))
    -- 7. the search term once
    local found = texts(open({ query = "Libro 1" }))
    check("search: the term once, in the count", select(2, found:gsub("«Libro 1»", "")) == 1, found)
    check("search: «Azzera» stays", found:find("Azzera", 1, true) ~= nil)

    -- 7. new chapters on the cover; «In libreria» only elsewhere
    local function tileText(n, compact)
        return texts(saved.tile{ title = "One Piece", kind = "Manga", caption = "Cap. 181 · 5%", new_count = n, width = 300,
            compact = compact, cover = function() return {} end })
    end
    check("grid: the number of new chapters on the cover, not in the caption", tileText(3) == "3|One Piece|Cap. 181 · 5%", tileText(3))
    check("grid: no number without news", tileText(0) == "One Piece|Cap. 181 · 5%" and tileText(nil) == tileText(0))
    check("Home's shelf: as before", tileText(3, true) == "One Piece", tileText(3, true))
    local row_o
    W.listRow = function(o) row_o = o; return {} end
    local function rowFor(storage, label, offline)
        local info = Data.bookInfo
        Data.bookInfo = function() return { title = "One Piece", ext = true, caption = "Cap. 1", kind = "Manga", status = "reading",
            storage = storage, storage_label = label, offline = offline } end
        Lib.row(setmetatable({ missing = {} }, { __index = Lib }), { file = "x" }, 500)
        Data.bookInfo = info
        return W.listMeta(row_o)
    end
    check("list: «In libreria» is not said in the Libreria, nor «Solo online» in its place",
        rowFor("saved", "In libreria", false) == "Cap. 1", W.listMeta(row_o or {}))
    check("list: «Scaricato» stays", rowFor("downloaded", "Scaricato", true) == "Cap. 1 · Scaricato")
    W.listRow = saved.row

    -- 8. «Pagina 1 di 14» chooses the page
    check("page: a number inside the pages", Lib.pageFrom("7", 14) == 7 and Lib.pageFrom(" 7 ", 14) == 7)
    check("page: out of range = the nearest one", Lib.pageFrom("99", 14) == 14 and Lib.pageFrom("0", 14) == 1)
    check("page: not a number = nothing", Lib.pageFrom("", 14) == nil and Lib.pageFrom("abc", 14) == nil
        and Lib.pageFrom("2.5", 14) == nil)
    local paged = open({ cols = 4 })
    local jump = findTap(paged[1], "page:choose")
    check("page: «Pagina 1 di N» answers to a tap", jump ~= nil and texts(jump):find("Pagina 1 di " .. tostring(paged.pages), 1, true) ~= nil,
        jump and texts(jump))
    check("page: the finger is still said", texts(jump or {}):find("scorri col dito", 1, true) ~= nil)
    local dialog
    local s_id = package.loaded["ui/widget/inputdialog"]
    package.loaded["ui/widget/inputdialog"] = { new = function(_, o)
        dialog = o
        o.typed = "3"
        o.getInputText = function(d) return d.typed end
        o.onShowKeyboard = function() end
        return o
    end }
    local went = {}
    paged.goPage = function(_, p) went[#went + 1] = p end
    if jump then jump.callback() end
    local byText = {}
    for _, r in ipairs(dialog and dialog.buttons or {}) do for _, b in ipairs(r) do byText[b.text] = b end end
    check("page: the window asks for a number", dialog ~= nil and dialog.input_type == "number")
    check("page: Prima, Ultima, Vai", byText["Prima"] ~= nil and byText["Ultima"] ~= nil and byText["Vai"] ~= nil
        and byText["Annulla"] ~= nil)
    if byText["Vai"] then
        byText["Vai"].callback(); byText["Ultima"].callback(); byText["Prima"].callback()
        check("page: each goes to its page", went[1] == 3 and went[2] == paged.pages and went[3] == 1, table.concat(went, ","))
        dialog.typed = "abc"; byText["Vai"].callback()
        check("page: «Vai» without a number changes nothing", #went == 3)
    end
    package.loaded["ui/widget/inputdialog"] = s_id
    local other = {}
    W.pager(other, { pages = 3, goPage = function() end }, 1, 1000, 60, "history:")
    check("page: the other screens keep their words, no tap", findTap(other, "page:choose") == nil
        and texts(other):find("Pagina 1 di 3 · scorri col dito", 1, true) ~= nil, texts(other))

    -- 3. the sheet «Ordina e filtra»
    local Sheet = require("librimela/sheet")
    local s_new, sheet_o = Sheet.new, nil
    Sheet.new = function(_, o) sheet_o = o; o.rebuild = function() end; o.close = function() end; return o end
    Data.collections = function() return { { id = "favorites", label = "Preferiti" } } end
    local function sheetFor(st)
        local s = open(st)
        s.refresh = function() end
        s:showFilters()
        return sheet_o.build(sheet_o, 500)
    end
    local function place(vg, name) -- what comes before the row with that tap, as a list of heights
        for i, c in ipairs(vg) do if findTap(c, name) or texts(c):upper():find("FILTRI", 1, true) then return i end end
    end
    local off, on = sheetFor({}), sheetFor({ status = "new" })
    check("sheet: «Azzera» only with a filter on, 44 high", findTap(off, "filters:reset") == nil
        and findTap(on, "filters:reset") ~= nil and texts(off):find("Nessuno attivo", 1, true) ~= nil)
    check("sheet: choosing a filter moves nothing", #off == #on and place(off, "filters:reset") == place(on, "filters:reset"),
        #off .. " " .. #on)
    local t = texts(on)
    check("sheet: order, view and groups first, then the filters",
        (t:find("Ordina per", 1, true) or 1e9) < (t:find("Vista", 1, true) or 0)
        and (t:find("Raggruppa per", 1, true) or 1e9) < (t:upper():find("FILTRI", 1, true) or 0)
        and (t:upper():find("FILTRI", 1, true) or 1e9) < (t:find("|Stato|", 1, true) or 0), t)
    check("sheet: the collections once, with the way to manage them", findTap(on, "collections") == nil
        and findTap(on, "coll:favorites") ~= nil and findTap(on, "collections:manage") ~= nil)
    Data.collections = function() return {} end
    check("sheet: no collection yet: the way to create them stays", findTap(sheetFor({}), "collections:manage") ~= nil)
    Sheet.new = s_new

    Data.libraryItems, Data.bookInfo, Data.homeDir, Data.collections = saved.items, saved.info, saved.home, saved.coll
    package.loaded["ui/widget/container/topcontainer"] = s_top
    Lib.savePrefs, Router.state.library = saved.prefs, saved.st
    W.coverTile, W.listRow, W.groupHeader = saved.tile, saved.row, saved.head
    -- tabs level with the button beside them
    local seg = UI.segmented{ width = 400, height = 46, level = true, items = { { text = "Tutti", selected = true } } }
    local cell = seg[1][1][1][1]
    check("tabs: the words in the middle of the whole height", cell and cell[1] and cell[1].width == UI.px(UI.len("accent_bar")) + UI.px(W.T.LENGTH.rule),
        cell and cell[1] and tostring(cell[1].width))
end

print(string.format("\n%d passati, %d falliti", passed, failed))
if failed > 0 then error("test falliti: " .. failed) end
