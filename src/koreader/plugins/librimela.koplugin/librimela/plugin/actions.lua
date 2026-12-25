--[[
LibriMela - a part of the plugin class (main.lua): reading profiles, corner
gestures, first start, «Ripristina tutto».
--]]
local ConfirmBox = require("ui/widget/confirmbox")
local InfoMessage = require("ui/widget/infomessage")
local UIManager = require("ui/uimanager")
local logger = require("logger")
local Settings = require("librimela/settings")
local Themes = require("librimela/themes")
local common = require("librimela/plugin/common")
local lazy = common.lazy
local Backup = lazy("librimela/backup")
local Extras = lazy("librimela/extras")
local Footer = lazy("librimela/footer")
local HL = lazy("librimela/highlights")
local Library = lazy("librimela/library")
local Sleep = lazy("librimela/sleepscreen")
local Typo = lazy("librimela/typography")

--- Adds the methods to the plugin class.
return function(LibriMela)
    local VERSION = LibriMela.version

    function LibriMela:showProfiles()
        local ButtonDialog = require("ui/widget/buttondialog")
        local dialog
        local buttons = {}
        for _, p in ipairs(Typo.PROFILES) do
            table.insert(buttons, {
                {
                    text = p.name .. " · " .. p.font .. " " .. p.font_size,
                    callback = function()
                        UIManager:close(dialog)
                        Typo.applyProfile(self, p, false)
                    end,
                    hold_callback = function()
                        UIManager:close(dialog)
                        self:confirmProfileDefault(p)
                    end,
                },
            })
        end
        table.insert(buttons, {{
            text = "Tieni premuto un profilo per usarlo come predefinito",
            enabled = false,
        }})
        dialog = ButtonDialog:new{
            title = "Profili tipografici",
            title_align = "center",
            buttons = buttons,
        }
        UIManager:show(dialog)
    end

    function LibriMela:confirmProfileDefault(p)
        UIManager:show(ConfirmBox:new{
            text = "Usare «" .. p.name .. "» come impostazione predefinita per tutti i libri nuovi?\n\n"
                .. "I valori attuali vengono salvati e si possono ripristinare da LibriMela > Avanzate > Backup e ripristino.",
            ok_text = "Imposta",
            ok_callback = function() Typo.applyProfile(self, p, true) end,
        })
    end

    -- Gesture presets (Dispatcher action ids: ours + KOReader's native "toc").
    LibriMela.GESTURES = {
        panel = { zone = "tap_right_bottom_corner", action = "abx_panel", where = "in basso a destra", what = "Temi e impostazioni (Aa)" },
        toc   = { zone = "tap_top_left_corner",     action = "toc",       where = "in alto a sinistra", what = "Indice" },
    }

    --- Assign one or more gesture presets. `confirmed` skips the "replace?" box
    --- (used by the recommended setup, where the user already accepted the list).
    function LibriMela:assignGestures(keys, confirmed)
        local g = self.ui.gestures
        if not (g and g.data and g.data.gesture_reader) then
            UIManager:show(InfoMessage:new{ text = "Plugin Gesti non disponibile. Assegna le azioni «LibriMela: pannello…» e «Indice» da Impostazioni > Tocchi e gesti." })
            return
        end
        local list, busy = {}, {}
        for _, k in ipairs(keys) do
            local p = LibriMela.GESTURES[k]
            table.insert(list, p)
            local cur = g.data.gesture_reader[p.zone]
            if type(cur) == "table" and next(cur) ~= nil and not cur[p.action] then
                table.insert(busy, "l'angolo " .. p.where)
            end
        end
        local function doAssign()
            -- fresh copy of gestures.lua first; without it nothing is changed
            if not Backup.fileBackup(true) then
                UIManager:show(InfoMessage:new{ text = "Copia di sicurezza delle impostazioni non riuscita: gli angoli non sono stati assegnati." })
                return
            end
            local done = {}
            -- 4.10.15 (LM-core M5): what each corner did before (false = nothing), so
            -- «Ripristina tutto» can give it back. A corner already holding LibriMela's
            -- action keeps the value saved then; any other action is the user's latest
            -- choice and becomes the one to give back (review of 4.10.15, B2)
            local before = Settings.read("gestures_before")
            if type(before) ~= "table" then before = {} end
            for _, p in ipairs(list) do
                local cur = g.data.gesture_reader[p.zone]
                if not (type(cur) == "table" and cur[p.action]) then
                    if type(cur) == "table" and next(cur) ~= nil then
                        local copy = {}
                        for k, v in pairs(cur) do copy[k] = v end
                        before[p.zone] = copy
                    else
                        before[p.zone] = false
                    end
                end
            end
            Settings.save("gestures_before", next(before) and before or nil)
            Settings.flush()
            for _, p in ipairs(list) do
                g.data.gesture_reader[p.zone] = { [p.action] = true }
                table.insert(done, "angolo " .. p.where .. " = " .. p.what)
            end
            g.updated = true
            if g.settings and g.settings.flush then g.settings:flush() end
            UIManager:show(ConfirmBox:new{
                text = "Gesti assegnati:\n• " .. table.concat(done, "\n• ") .. "\nRiavviare KOReader per attivarli?",
                ok_text = "Riavvia",
                cancel_text = "Più tardi",
                ok_callback = function() UIManager:askForRestart() end,
            })
        end
        if #busy > 0 and not confirmed then
            UIManager:show(ConfirmBox:new{
                text = "Hanno già un'azione: " .. table.concat(busy, ", ") .. ". Sostituirla?\n(Il file gestures.lua viene salvato prima.)",
                ok_text = "Sostituisci",
                ok_callback = doAssign,
            })
        else
            doAssign()
        end
    end

    --- «Ripristina tutto»: the corners still holding LibriMela's action get back what they
    -- did before (a corner the user changed again afterwards is left alone).
    --- true = given back; nil = LibriMela changed no corner (nothing to give back); false =
    -- the copy is there but the Gestures plugin is not, so the corners did not come back
    -- and the copy stays for a later try (4.10.22, review of 4.10.19-21, problem 1).
    function LibriMela:restoreGestures()
        local before = Settings.read("gestures_before")
        if type(before) ~= "table" then return nil end
        local g = self.ui and self.ui.gestures
        if not (g and g.data and g.data.gesture_reader) then return false end
        local ours = {}
        for _, p in pairs(LibriMela.GESTURES) do ours[p.zone] = p.action end
        for zone, prev in pairs(before) do
            local cur = g.data.gesture_reader[zone]
            local action = ours[zone]
            local n = 0
            if type(cur) == "table" then for _ in pairs(cur) do n = n + 1 end end
            if action and type(cur) == "table" and cur[action] and n == 1 then
                g.data.gesture_reader[zone] = prev or nil
            end
        end
        g.updated = true
        if g.settings and g.settings.flush then g.settings:flush() end
        Settings.save("gestures_before", nil)
        Settings.flush()
        return true
    end

    --- LM-007a: the first-start text, for the 4.x interface (pure, tested).
    --- 4.10.18 (review LM-core B4): backed_up == false (the first copy failed, e.g. disk
    --- full) says so instead of "copy saved".
    function LibriMela.welcomeText(version, backed_up, home)
        local copy = backed_up == false
            and "La copia delle tue impostazioni non è riuscita: puoi rifarla da Avanzate › Backup e ripristino."
            or "Una copia delle tue impostazioni è stata salvata in koreader/settings/librimela_backup/."
        return "LibriMela " .. tostring(version) .. " installato.\n\n"
            .. (home and "• " .. require("librimela/firstrun").homeText(home) .. "\n" or "")
            .. "• La Home di LibriMela: menu in alto › scheda Impostazioni › LibriMela › Home e interfaccia › «Home LibriMela». Lì c'è anche «Avvia KOReader nella Home».\n"
            .. "• Nel libro: tocca in alto per il menu (la scheda «Libro» ha luce, Wi-Fi e notte); scorri dal basso per «Testo e pagina».\n"
            .. "• Per tema, barra di stato e gesti in un colpo: nel libro, menu in alto › scheda Testo › LibriMela › «Configurazione consigliata».\n\n"
            .. copy
    end

    function LibriMela:showWelcome(after)
        local home = Settings.read("home_created")
        Settings.save("home_created", nil)
        Settings.save("welcome_shown", true)
        Settings.flush()
        UIManager:show(InfoMessage:new{
            text = LibriMela.welcomeText(VERSION, Settings.read("file_backup_done") ~= nil, home),
            dismiss_callback = after and function() UIManager:nextTick(after) end,
        })
    end

    --- L-7: after an update, the home folder LibriMela has just set (a new installation reads
    --- it in the welcome).
    function LibriMela:showHomeNotice()
        local home = Settings.read("home_created")
        if not home then return end
        Settings.save("home_created", nil)
        Settings.flush()
        UIManager:show(InfoMessage:new{ text = require("librimela/firstrun").homeText(home) })
    end

    --- One tap setup (reader only): status bar + palette + gesture + theme.
    function LibriMela:recommendedSetup()
        UIManager:show(ConfirmBox:new{
            text = "Configurazione consigliata:\n• tema Rilassante (pagina bianca, luce calda)\n• barra di stato «LibriMela»\n• colori delle evidenziazioni per E-Ink\n• profilo tipografico Classico per questo libro\n• gesti: angolo in basso a destra = Temi e impostazioni (Aa), angolo in alto a sinistra = Indice (al posto di «sfoglia pagine»)\n• salvaschermo: copertina del libro, senza scritta\n• profilo schermo Bilanciato e scheda di fine libro\n• menu in font Inter\n\nTutto è reversibile da Avanzate > Backup e ripristino.",
            ok_text = "Applica",
            ok_callback = function()
                Themes.select(self, "rilassante")
                Footer.applyPreset(self)
                HL.applyPalette("eink")
                local p = Typo.profileById("classic")
                if p then Typo.applyProfile(self, p, false) end
                Sleep.applyCover("black")
                Extras.applyEinkProfile()
                Extras.applyBookStatusAtEnd()
                Extras.applyInterUi(false) -- the gesture step below asks for the restart
                self:assignGestures({ "panel", "toc" }, true)
            end,
        })
    end

    function LibriMela:restoreEverything()
        UIManager:show(ConfirmBox:new{
            text = "Ripristinare le impostazioni originali di KOReader modificate dal plugin (profilo predefinito, evidenziazioni, barra di stato, griglia, angoli dei gesti) e disattivare il plugin?\n\n"
                .. "Libri, avanzamento, note, segnalibri e statistiche non vengono toccati.",
            ok_text = "Ripristina",
            ok_callback = function()
                if self.ui.view and self.ui.view.footer then Footer.restorePreset(self) end
                -- palette first: in place, in the table ReaderHighlight uses; it consumes its copy
                local palette = HL.restorePalette()
                -- 4.10.20 (review of block A, problem 2): each part that does not come back is
                -- logged and named in the window, which then says nothing of «completato»
                local failed = {}
                -- 4.10.22: `false` without an error (the Cover Browser or Gestures plugin is off,
                -- the copy stays) is «non tornato» as well; nil means there was nothing to restore
                -- 4.10.30 (review of 4.10.28, B5): a third value is the reason (a damaged copy),
                -- named next to the part; the second value of the grid lists the keys left
                local function try(label, fn, ...)
                    local ok, r, extra, why = pcall(fn, ...)
                    if not ok or r == false then
                        logger.warn("LibriMela: «Ripristina tutto»:", label, "not restored:",
                            ok and (why or "its plugin is off") or r)
                        table.insert(failed, (ok and type(why) == "string") and (label .. " (" .. why .. ")") or label)
                    end
                    return ok and r, extra
                end
                try("luce calda", Themes.applyWarmth, {}) -- give back the warmth saved by Rilassante
                try("angoli dei gesti", self.restoreGestures, self) -- the corners of «Configurazione consigliata»
                local groups = Backup.restoreAll()
                if palette then table.insert(groups, "highlights") end
                local grid_ok, grid_kept = try("griglia della libreria", Library.restoreCoverGrid, self, true) -- quiet: the window below says it all
                Settings.save("enabled", false)
                Settings.flush()
                local head = #failed == 0
                    and ("Ripristino completato (" .. #groups .. " gruppi di impostazioni).")
                    or ("Ripristino non completo, non tornati: " .. table.concat(failed, ", ")
                        .. ". Il resto è tornato (" .. #groups .. " gruppi di impostazioni).")
                if grid_ok == true and type(grid_kept) == "table" and #grid_kept > 0 then
                    local names = {}
                    for _, k in ipairs(grid_kept) do names[#names + 1] = Library.KEY_NAMES[k] or k end
                    head = head .. "\nGriglia: lasciate come sono ora, perché non avevano più il valore della griglia: "
                        .. table.concat(names, ", ") .. "."
                end
                UIManager:show(ConfirmBox:new{
                    text = head .. "\nIl plugin è ora disattivato. Riavviare KOReader?",
                    ok_text = "Riavvia",
                    cancel_text = "Più tardi",
                    ok_callback = function() UIManager:askForRestart() end,
                })
            end,
        })
    end
end
