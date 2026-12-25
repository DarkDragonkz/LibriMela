--[[
LibriMela - a part of the plugin class (main.lua): Diagnostica (help for the
bug reports, read only).
--]]
local Device = require("device")
local InfoMessage = require("ui/widget/infomessage")
local UIManager = require("ui/uimanager")
local Settings = require("librimela/settings")
local Themes = require("librimela/themes")
local common = require("librimela/plugin/common")
local lazy = common.lazy
local Comics = lazy("librimela/comics")
local Extras = lazy("librimela/extras")
local ColorFix = lazy("librimela/colorfix")
local HL = lazy("librimela/highlights")

--- Adds the methods to the plugin class.
return function(LibriMela)
    --- Diagnostica: the class hooks of the standalone interface, each installed or not
    -- (none in the native interface: 4.10.7).
    LibriMela.HOOK_MODULES = { "dialogs", "reader_tab", "touch_menu", "config_panel", "annotations",
        "goto_sheet", "selection", "dictionary", "book_search" }
    function LibriMela.hookStatusLines()
        local parts = {}
        for _, m in ipairs(LibriMela.HOOK_MODULES) do
            local on = false
            local name = m == "config_panel" and "reader_tab" or m
            local ok, M = pcall(require, "librimela/" .. name)
            if ok and type(M) == "table" then
                local fn = m == "config_panel" and M.configInstalled or M.installed
                if type(fn) == "function" then
                    local okI, r = pcall(fn)
                    on = okI and r and true or false
                end
            end
            table.insert(parts, m .. " " .. (on and "sì" or "no"))
        end
        return {
            "Hook di classe (" .. (LibriMela.standaloneOn() and "Home di LibriMela" or "interfaccia nativa: nessuno previsto") .. "):",
            "  " .. table.concat(parts, " · "),
        }
    end

    --- What the device really does with refresh and colours (to read photos and
    -- device reports correctly).
    function LibriMela:showDiagnostics()
        local Screen = Device.screen
        local doc = self.ui.document
        local t = Themes.current()
        local bg, fg, link = Themes.documentColors(t)
        local vbg, vfg = Themes.visibleColors(t)
        local function yn(v) return v and "sì" or "no" end
        local function has(m) return Device[m] ~= nil and Device[m](Device) end
        local version = "?"
        pcall(function() version = require("version"):getCurrentRevision() end)
        local profile
        for _, p in ipairs(Extras.SCREEN_PROFILES) do
            if p.id == Extras.currentScreenProfile() then profile = p.name:match("^[^:]+") end
        end
        local lines = {
            "KOReader: " .. tostring(version),
            "Modello: " .. tostring(Device.model),
            "Schermo a colori: " .. yn(Screen.isColorScreen and Screen:isColorScreen())
                .. " · rendering a colori: " .. yn(Screen.isColorEnabled and Screen:isColorEnabled()),
            "Waveform a colori Kaleido: " .. yn(has("hasKaleidoWfm")) .. " · dithering hardware: " .. yn(has("canHWDither")),
            "Modalità notte: " .. yn(Screen.night_mode),
            "Ultimo avvio: " .. (function()
                local okR, Router = pcall(require, "librimela/standalone/router")
                return okR and Router.startText(Settings.read("last_start")) or "?"
            end)(),
        }
        for _, l in ipairs(LibriMela.hookStatusLines()) do table.insert(lines, l) end
        for _, l in ipairs({
            "",
            "Profilo schermo: " .. (profile or "personalizzato")
                .. " (refresh ogni " .. tostring(G_reader_settings:readSetting("full_refresh_count") or "?")
                .. ", notte " .. tostring(G_reader_settings:readSetting("night_full_refresh_count") or "?") .. ")",
            "Refresh sulle pagine con immagini (KOReader): " .. yn(G_reader_settings:nilOrTrue("refresh_on_pages_with_images")),
            "Libri: lampo a colori sulle immagini: " .. yn(Settings.isOn("kaleido_image_flash") or not Settings.feature("calm_images")),
            "Fumetti con colori pieni: refresh completo: " .. yn(Settings.isOn("comic_color_refresh")),
            "Correzione colori: " .. ColorFix.level() .. (ColorFix.active() and "" or " (schermo in grigi: spenta)"),
            "Colori delle evidenziazioni: " .. (HL.mode() == "native" and "nativi di KOReader (modificabili da KOReader)" or "in memoria (KOReader stabile)"),
            "",
        }) do table.insert(lines, l) end
        if doc and Comics.isPaging(self.ui) then
            table.insert(lines, "Documento a pagine (fumetto/PDF):")
            table.insert(lines, "  colori pieni (dithering): " .. yn(Comics.isFullColor(self.ui))
                .. " · colori reali in notte: " .. yn(Comics.nightColorsReal(self.ui)))
            table.insert(lines, "  lettura: " .. (Comics.isRtl(self.ui) and "destra → sinistra" or "sinistra → destra")
                .. " · contrasto " .. tostring(Comics.contrast(self.ui)))
        else
            table.insert(lines, "Pagina del libro a colori: " .. (doc and yn(doc.render_color) or "nessun libro aperto"))
            table.insert(lines, "Pagina neutra (sicura per il refresh): " .. yn(Themes.isNeutral(vbg)))
            table.insert(lines, "Tema: " .. t.name .. (t.warm and (" (calore livello " .. tostring(Settings.read("sepia_level")) .. ")") or ""))
            table.insert(lines, "Colori visibili: sfondo " .. vbg .. ", testo " .. vfg)
            table.insert(lines, "Inviati al libro: sfondo " .. bg .. ", testo " .. fg .. (link and (", link " .. link) or ""))
        end
        table.insert(lines, "Calore della luce frontale: " .. tostring(has("hasNaturalLight") and Device:getPowerDevice():frontlightWarmth() or "n/d"))
        if doc and doc.render_color == false then
            table.insert(lines, "")
            table.insert(lines, "La pagina è in scala di grigi: attiva Impostazioni > Schermo > Rendering a colori e riapri il documento.")
        end
        UIManager:show(InfoMessage:new{ text = table.concat(lines, "\n") })
    end
end
