-- Probe for the UI audit (4.1.0): NOT part of the LibriMela package. Copy this folder into the
-- isolated test profile only (~/koreader-dev/lm-inst/koreader/plugins), use Strumenti › «LM prova: …»
-- to open the Wi-Fi network list with fake networks (the emulator has no wpa_supplicant) and a guest
-- screen built with the UI Integration API 1.3; remove it afterwards.
local InputContainer = require("ui/widget/container/inputcontainer")
local UIManager = require("ui/uimanager")
local WidgetContainer = require("ui/widget/container/widgetcontainer")
local P = WidgetContainer:extend{ name = "lmprobe", is_doc_only = false }

function P:init() self.ui.menu:registerToMainMenu(self) end

local function wifi()
    local NetworkSetting = require("ui/widget/networksetting")
    UIManager:show(NetworkSetting:new{
        network_list = {
            { ssid = "Casa", signal_level = -40, signal_quality = 84, flags = "[WPA2-PSK-CCMP][ESS]" },
            { ssid = "Ospiti", signal_level = -60, signal_quality = 58, flags = "[WPA2-PSK-CCMP][ESS]" },
            { ssid = "Biblioteca", signal_level = -75, signal_quality = 33, flags = "[ESS]" },
        },
        connect_callback = function() end,
    })
end

local function demo(self, empty)
    local api = package.loaded["librimela/integration/ui"]
    if not (api and api.API_VERSION == 1 and api.active() and type(api.progressBar) == "function") then
        UIManager:show(require("ui/widget/infomessage"):new{ text = "UI API 1.3 non attiva" }) return
    end
    local VerticalGroup = require("ui/widget/verticalgroup")
    local VerticalSpan = require("ui/widget/verticalspan")
    local HorizontalGroup = require("ui/widget/horizontalgroup")
    local HorizontalSpan = require("ui/widget/horizontalspan")
    local FrameContainer = require("ui/widget/container/framecontainer")
    local Screen = require("device").screen
    local win = InputContainer:new{ covers_fullscreen = true, dimen = Screen:getSize() }
    local root = VerticalGroup:new{ align = "left" }
    local function close() UIManager:close(win) end
    local area = api.attach(win, { root = root, tab = "explore", close = close })
    if not area then return end
    local t = api.tokens()
    local m = t.lengths.margin
    local w = area.w - 2 * m
    local col = VerticalGroup:new{ align = "left" }
    table.insert(col, api.backButton{ on_tap = close, label = "Esplora" })
    table.insert(col, api.largeTitle("Prova API 1.3", w))
    table.insert(col, HorizontalGroup:new{ align = "center",
        api.roundButton{ icon = "bookmark", on_tap = function() api.toast("Seguiti") end, count = 3 },
        HorizontalSpan:new{ width = 16 },
        api.roundButton{ icon = "folder", on_tap = function() end, count = 128 },
        HorizontalSpan:new{ width = 16 },
        api.roundButton{ icon = "search", on_tap = function() end },
        HorizontalSpan:new{ width = 24 },
        api.switch{ on = true, on_change = function() end },
    })
    table.insert(col, VerticalSpan:new{ width = 18 })
    table.insert(col, api.groupCaption("Fonti", w))
    table.insert(col, api.group{ width = w, rows = {
        { label = "MangaDex", subtitle = "Italiano · Manga", icon = "explore", callback = function() end },
        { label = "Aggiornamenti automatici", subtitle = "Ogni giorno, solo con Wi-Fi", switch = true, on_toggle = function() end },
        { label = "Lingua", value = "Italiano", callback = function() end },
    } })
    table.insert(col, VerticalSpan:new{ width = 18 })
    table.insert(col, api.groupCaption("Download", w))
    table.insert(col, VerticalSpan:new{ width = 6 })
    table.insert(col, api.progressBar{ width = w, value = 0.42, show_percent = true })
    table.insert(col, VerticalSpan:new{ width = 12 })
    table.insert(col, api.progressBar{ width = w, value = 0.8 })
    table.insert(col, VerticalSpan:new{ width = 12 })
    if not empty then
        table.insert(col, api.errorState{ width = w, height = 330, text = "Controlla la connessione e riprova.",
            on_action = function()
                api.confirm{ title = "Riprovare?", text = "I capitoli scaricati restano sul dispositivo.", ok_label = "Riprova" }
            end })
    else
        table.insert(col, api.emptyState{ width = w, height = 330, title = "Nessun capitolo", text = "Segui una serie per vederla qui.",
            icon = "bookmark", action_label = "Rinomina", on_action = function()
                api.input{ title = "Nuovo nome", text = "Raccolta", hint = "Nome della raccolta", on_done = function(t) api.toast("Salvato: " .. t) end }
            end })
    end
    table.insert(root, FrameContainer:new{ padding = 0, padding_left = m, margin = 0, bordersize = 0, col })
    UIManager:show(win)
end

function P:addToMainMenu(items)
    items.lmprobe_wifi = { text = "LM prova: reti Wi-Fi", sorting_hint = "tools", callback = wifi }
    items.lmprobe_api = { text = "LM prova: UI API 1.3", sorting_hint = "tools", callback = function() demo(self) end }
    items.lmprobe_api_empty = { text = "LM prova: UI API 1.3 (vuoto)", sorting_hint = "tools", callback = function() demo(self, true) end }
end

return P
