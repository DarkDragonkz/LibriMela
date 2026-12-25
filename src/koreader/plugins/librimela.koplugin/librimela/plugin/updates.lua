--[[
LibriMela - a part of the plugin class (main.lua): updates from GitHub Releases
(librimela/updater.lua): automatic check, offer, installation.
--]]
local ConfirmBox = require("ui/widget/confirmbox")
local InfoMessage = require("ui/widget/infomessage")
local UIManager = require("ui/uimanager")
local logger = require("logger")
local Settings = require("librimela/settings")
local common = require("librimela/plugin/common")
local lazy = common.lazy
local Updater = lazy("librimela/updater")

--- Adds the methods to the plugin class.
return function(LibriMela)
    local VERSION = LibriMela.version

    --- Library start: at most once a day, only if Wi-Fi is ALREADY connected.
    function LibriMela:autoCheckUpdates()
        if not Settings.isOn("auto_update_check") then return end
        local now = os.time()
        if now - (tonumber(Settings.read("last_update_check")) or 0) < Updater.CHECK_INTERVAL then return end
        local ok, NetworkMgr = pcall(require, "ui/network/manager")
        if not ok or type(NetworkMgr.isConnected) ~= "function" or not NetworkMgr:isConnected() then return end
        Settings.save("last_update_check", now)
        Settings.flush()
        -- 4.15.0 (A-6, NEXT_TASKS 7): in a subprocess, the interface keeps answering (before,
        -- up to 120 s of a slow network froze the Home); the offer comes when GitHub answers
        Updater.checkInBackground(self:updaterEnv(), VERSION, function(rel, info)
            self:noteUpdateCheck(rel, info)
            if rel and Settings.read("update_skipped") ~= rel.version then
                LibriMela.pending_offer = rel
                self:offerPending()
            end
        end)
    end

    --- 4.15.2 (revisione 4.15.1, problema 6): a book, Tascabile, a dialog or a toast opened
    -- meanwhile: no dialog over it (4.15.1), and the offer is not lost until the next day.
    -- It waits in this KOReader session: retried every OFFER_RETRY seconds while this
    -- FileManager is the live one, and at the start of the next Home (after a book).
    LibriMela.OFFER_RETRY = 15
    LibriMela.OFFER_RETRY_MAX = 240 -- an hour; then the next Home or Altro › Aggiornamenti
    function LibriMela:offerPending(tries)
        local rel = LibriMela.pending_offer
        if type(rel) ~= "table" then return end
        -- skipped, installed or out of date meanwhile (Altro › Aggiornamenti): nothing to offer
        local pending = LibriMela.installed_pending
        if Settings.read("update_skipped") == rel.version or not Updater.newer(rel.version, VERSION)
            or (type(pending) == "string" and not Updater.newer(rel.version, pending)) then
            LibriMela.pending_offer = nil
            return
        end
        if self:updateOfferNow() then
            LibriMela.pending_offer = nil
            return self:offerUpdate(rel, true)
        end
        -- a book open: no timer while reading, the Home that follows it shows the offer
        local okR, ReaderUI = pcall(require, "apps/reader/readerui")
        if okR and type(ReaderUI) == "table" and ReaderUI.instance then return end
        tries = (tonumber(tries) or 0) + 1
        if tries > LibriMela.OFFER_RETRY_MAX or type(UIManager.scheduleIn) ~= "function" then return end
        UIManager:scheduleIn(LibriMela.OFFER_RETRY, function()
            -- a FileManager closed meanwhile (a book opened): the next Home takes it over
            if LibriMela._lm_live ~= self then return end
            pcall(self.offerPending, self, tries)
        end)
    end

    --- 4.15.1 (revisione 4.15.0, problema 4): the automatic offer appears only over a screen
    -- of LibriMela (or KOReader's file manager in the native interface): never over an open
    -- book (4.15.0), a window of Tascabile or another dialog, which the answer of a slow
    -- network (up to 135 s) could otherwise interrupt. Without getTopmostVisibleWidget (an
    -- older KOReader) only the book is checked, as in 4.15.0.
    function LibriMela:updateOfferNow()
        local okR, ReaderUI = pcall(require, "apps/reader/readerui")
        if okR and type(ReaderUI) == "table" and ReaderUI.instance then return false end
        if type(UIManager.getTopmostVisibleWidget) ~= "function" then return true end
        local okT, top = pcall(UIManager.getTopmostVisibleWidget, UIManager)
        if not okT then return true end
        if top == nil then return false end
        local okG, Glue = pcall(require, "librimela/standalone/glue")
        local screen = okG and type(Glue) == "table" and type(Glue.current) == "function" and Glue.current() or nil
        if screen and top == screen then return true end
        return top == self.ui
    end

    --- 4.15.0 (A-6): seconds after the Home is shown before the daily check starts, so it
    -- never delays the first drawing.
    LibriMela.AUTO_CHECK_DELAY = 5

    function LibriMela:updaterEnv()
        return self._updater_env or Updater.defaultEnv()
    end

    --- Remember the outcome of a check for the «Aggiornamenti» screen (4.2): latest
    -- version seen, state, time, error. rel = release table | false (up to date) | nil (error).
    function LibriMela:noteUpdateCheck(rel, info, now)
        local rec = { checked = now or os.time() }
        if rel then rec.state, rec.latest = "available", rel.version
        elseif rel == false then rec.state, rec.latest = "current", VERSION
        else rec.state, rec.error = "error", info and tostring(info) or nil end
        Settings.save("update_last", rec)
        Settings.flush()
        return rec
    end

    --- { installed, latest, state, checked, error } for the «Aggiornamenti» screen.
    function LibriMela:updateStatus()
        local rec = Settings.read("update_last")
        local st = { installed = VERSION, state = "unknown",
            checked = tonumber(Settings.read("last_update_check")) }
        if type(rec) == "table" then
            st.checked = tonumber(rec.checked) or st.checked
            st.state, st.error = rec.state or "unknown", rec.error
            st.latest = rec.latest
            -- updated since that check (or the check found this very version): up to date
            if st.state == "available" and rec.latest and not Updater.newer(rec.latest, VERSION) then
                st.state, st.latest = "current", VERSION
            end
        end
        -- 4.14.7: installed in this session, KOReader not restarted yet
        local pending = LibriMela.installed_pending
        if type(pending) == "string" and Updater.newer(pending, VERSION) then
            st.state, st.latest, st.error = "restart", pending, nil
        end
        return st
    end

    --- Menu: check now (asks to switch Wi-Fi on if needed, KOReader's own dialog).
    -- `done` (optional): called after the check, e.g. to redraw the «Aggiornamenti» screen.
    -- `o.install` (S-09): the row already said «Aggiorna»: install without asking again.
    function LibriMela:checkUpdatesNow(done, o)
        local run = function()
            -- 4.17.0 (X-2): the request runs in a subprocess (before, KOReader stood still until
            -- GitHub answered) and the wait says so, with «Annulla»
            local ButtonDialog = require("ui/widget/buttondialog")
            local wait
            wait = ButtonDialog:new{
                title = "Controllo degli aggiornamenti…\nIn attesa di GitHub", title_align = "center", dismissable = false,
                buttons = { { { text = "Annulla", callback = function()
                    Updater.cancelCheck()
                    UIManager:close(wait)
                end } } },
            }
            UIManager:show(wait)
            -- the daily check may be running: this one, asked by hand, takes its place
            Updater.cancelCheck()
            Updater.checkInBackground(self:updaterEnv(), VERSION, function(rel, info)
                UIManager:close(wait)
                Settings.save("last_update_check", os.time())
                self:noteUpdateCheck(rel, info)
                if type(done) == "function" then pcall(done) end
                if rel and type(o) == "table" and o.install then
                    self:installUpdate(rel)
                elseif rel then
                    self:offerUpdate(rel, false)
                elseif rel == false then
                    UIManager:show(InfoMessage:new{ text = "LibriMela è aggiornato: versione " .. VERSION .. "." })
                else
                    UIManager:show(InfoMessage:new{ text = "Controllo non riuscito.\n" .. tostring(info) })
                end
            end)
        end
        local ok, NetworkMgr = pcall(require, "ui/network/manager")
        if ok and type(NetworkMgr.runWhenOnline) == "function" then
            NetworkMgr:runWhenOnline(run)
        else
            run()
        end
    end

    function LibriMela:offerUpdate(rel, automatic)
        local notes = Updater.excerpt(rel.notes)
        UIManager:show(ConfirmBox:new{
            text = "LibriMela " .. rel.version .. " è disponibile (hai la " .. VERSION .. ").\n\n"
                .. (notes ~= "" and (notes .. "\n\n") or "")
                .. "Scaricare e installare ora? Impostazioni, libri, note e avanzamento non vengono toccati.",
            ok_text = "Aggiorna",
            cancel_text = automatic and "Non ora" or "Annulla",
            ok_callback = function() self:installUpdate(rel) end,
            -- S-11 (14/12/2026): «Non ora» only postpones (the automatic check is once a day);
            -- not offering that version again is a button of its own
            other_buttons = automatic and { { { text = "Salta questa versione", callback = function()
                Settings.save("update_skipped", rel.version) -- «Controlla» still finds it
                Settings.flush()
            end } } } or nil,
        })
    end

    function LibriMela:installUpdate(rel)
        local msg = InfoMessage:new{ text = "Download di LibriMela " .. rel.version .. "…" }
        UIManager:show(msg)
        if UIManager.forceRePaint then UIManager:forceRePaint() end
        -- every module is loaded before the folder is swapped, so that this session keeps
        -- running the version it started with until the restart. 4.10.21 (review LM-core B8):
        -- no fixed list to fall back on (it had fallen behind): if the plugin's own files
        -- cannot be listed, the update stops here, before downloading
        local okl, lfs = pcall(require, "libs/libkoreader-lfs")
        local names, incomplete = {}, false
        if okl and type(lfs) == "table" and lfs.dir then
            names, incomplete = LibriMela.moduleNames(self.path .. "/librimela", lfs)
        end
        if #names == 0 or incomplete then -- 4.10.22: a partial list would mix two versions too
            UIManager:close(msg)
            logger.warn("LibriMela: update stopped, the plugin's files could not be listed in", self.path)
            UIManager:show(InfoMessage:new{ text = "Aggiornamento non installato.\nLibriMela non riesce a leggere i propri file: riavvia KOReader e riprova." })
            return false
        end
        for _, m in ipairs(names) do pcall(require, "librimela/" .. m) end
        local env = self:updaterEnv()
        local ok, err, note
        local zip
        -- 4.10.6: an unexpected error stays a message, it never takes KOReader down
        local pok, perr = pcall(function()
            zip, err = Updater.download(env, rel)
            if zip then ok, note = Updater.install(env, zip, rel, self.path); if not ok then err = note; note = nil end end
        end)
        if not pok then ok, err = nil, "Errore imprevisto: " .. tostring(perr) end
        UIManager:close(msg)
        if not ok then
            UIManager:show(InfoMessage:new{ text = "Aggiornamento non installato.\n" .. tostring(err) })
            return false
        end
        Settings.save("update_skipped", nil)
        Settings.flush()
        -- 4.14.7: «Aggiornamenti» offers «Riavvia» until the restart (not «Aggiorna» again)
        LibriMela.installed_pending = rel.version
        UIManager:show(ConfirmBox:new{
            text = "LibriMela aggiornato alla versione " .. rel.version .. " (SHA-256 verificato)."
                .. (note and ("\n" .. note) or "") .. "\nRiavviare KOReader ora per usarla?",
            ok_text = "Riavvia",
            cancel_text = "Più tardi",
            ok_callback = function()
                -- 4.15.0: KOReader's «Restart» path, an open book is closed and saved first
                require("librimela/standalone/update_center").restart()
            end,
        })
        return true
    end
end
