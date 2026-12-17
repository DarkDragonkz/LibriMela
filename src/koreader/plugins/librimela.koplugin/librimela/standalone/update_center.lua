--[[
LibriMela 4.2 - update centre model (D6.1): pure logic behind the «Aggiornamenti»
screen (standalone/updates.lua), without widgets, so it is unit-tested.
--]]
local UC = {}

UC.STATE_TEXT = {
    current = "Aggiornato", available = "Aggiornamento disponibile", error = "Controllo non riuscito",
    unknown = "Mai controllato", offline = "Senza connessione", incompatible = "Versione non compatibile",
    -- 4.14.7: installed, KOReader not restarted yet (the row offers «Riavvia», not «Aggiorna»)
    restart = "Da riavviare",
}

--- 4.14.7: installed and waiting for a restart? `restart` state, or (Tascabile 0.44.3 and
-- older) «available» with its note «Installata la X: riavvia KOReader».
function UC.needsRestart(st)
    if type(st) ~= "table" then return false end
    if st.state == "restart" then return true end
    return st.state == "available" and type(st.note) == "string" and st.note:find("riavvia KOReader", 1, true) ~= nil
end

--- Restart KOReader (as the dialog after an update does). 4.15.0 (code review of 4.14.8):
-- through KOReader's «Restart» event, as its own menu does: DeviceListener:onRestart goes
-- through menu:exitOrRestart, which closes an open book first (position, sidecar and
-- statistics saved). The bare restartKOReader quit with the book still open. If nobody
-- handles the event (no listener yet), the bare restart follows after RESTART_FALLBACK
-- seconds; after a real restart the loop is over and that task never runs.
UC.RESTART_FALLBACK = 3
function UC.restart()
    local UIManager = require("ui/uimanager")
    local function bare()
        if type(UIManager.restartKOReader) == "function" then UIManager:restartKOReader() else UIManager:askForRestart() end
    end
    local okE, Event = pcall(require, "ui/event")
    local okD, Device = pcall(require, "device")
    local can = okD and type(Device) == "table" and type(Device.canRestart) == "function"
        and Device:canRestart() == true
    if okE and can and type(UIManager.broadcastEvent) == "function" then
        UIManager:broadcastEvent(Event:new("Restart"))
        if type(UIManager.scheduleIn) == "function" then UIManager:scheduleIn(UC.RESTART_FALLBACK, bare) end
        return
    end
    bare()
end

--- "oggi 12:05", "ieri 21:10", "3 dic 2026" (pure, tested; `now` for the tests).
UC.MONTHS = { "gen", "feb", "mar", "apr", "mag", "giu", "lug", "ago", "set", "ott", "nov", "dic" }
function UC.when(t, now)
    t = tonumber(t)
    if not t or t <= 0 then return nil end
    now = now or os.time()
    local d, n = os.date("*t", t), os.date("*t", now)
    local function day(x) return os.time{ year = x.year, month = x.month, day = x.day, hour = 12 } end
    local diff = math.floor((day(n) - day(d)) / 86400 + 0.5)
    local hm = string.format("%02d:%02d", d.hour, d.min)
    if diff == 0 then return "oggi " .. hm end
    if diff == 1 then return "ieri " .. hm end
    return string.format("%d %s %d", d.day, UC.MONTHS[d.month], d.year)
end

--- «ultima X» only when X is newer than the installed version (review of 4.13.0: an
-- old check left Tascabile 0.43.4 with «ultima 0.36.2»). Versions that are not
-- x.y.z (KOReader's 2026.07.2-363): when they differ, as before.
function UC.showLatest(installed, latest)
    if not latest or latest == installed then return false end
    local U = require("librimela/updater")
    if installed and U.parseVersion(installed) and U.parseVersion(latest) then
        return U.newer(latest, installed)
    end
    return true
end

--- Grey lines of a row from a status table (pure, tested):
-- { installed, latest, state, checked, error, note } ->
-- { "Installata 4.2.0 · ultima 4.3.0", "Aggiornamento disponibile · controllo oggi 12:05", note / error }.
function UC.lines(st, now)
    if type(st) ~= "table" then return {} end
    local lines = {}
    local v = {}
    if st.installed then v[#v + 1] = "Installata " .. st.installed end
    if UC.showLatest(st.installed, st.latest) then v[#v + 1] = "ultima " .. st.latest end
    if #v > 0 then lines[#lines + 1] = table.concat(v, " · ") end
    local s = {}
    local w = UC.when(st.checked, now)
    local state = st.state
    if state == "unknown" and w then state = nil end -- checked, outcome not recorded (before 4.2)
    if state and UC.STATE_TEXT[state] then s[#s + 1] = UC.STATE_TEXT[state] end
    if w then s[#s + 1] = "controllo " .. w end
    if #s > 0 then lines[#lines + 1] = table.concat(s, " · ") end
    if st.state == "error" and st.error then lines[#lines + 1] = tostring(st.error) end
    if st.note then lines[#lines + 1] = st.note end
    return lines
end

--- The same on one line (tests, logs).
function UC.subtitle(st, now) return table.concat(UC.lines(st, now), " · ") end

--- Text of every row, to notice a change of state (pure).
function UC.signature(rows)
    local parts = {}
    for _, r in ipairs(rows or {}) do
        parts[#parts + 1] = tostring(r.id) .. "=" .. UC.subtitle(r.status or {}) .. "|" .. tostring(r.action_label)
    end
    return table.concat(parts, "\n")
end

--- A plugin method that may be wrapped by KOReader (HandlerSandbox): callable?
local function callable(m) return require("librimela/standalone/nav").callable(m) end

--- Rows (pure enough to test: plugin, FileManager and Device are passed in).
-- Each row: { id, label, status = {...}, action_label, action = function or nil }.
function UC.components(plugin, f, Dev)
    local rows = {}
    if plugin and type(plugin.updateStatus) == "function" then
        local ok, st = pcall(plugin.updateStatus, plugin)
        local restart = ok and UC.needsRestart(st)
        rows[#rows + 1] = { id = "librimela", label = "LibriMela", status = ok and st or { state = "error", error = st },
            action_label = restart and "Riavvia" or ((ok and st and st.state == "available") and "Aggiorna" or "Controlla"),
            -- S-09 (14/12/2026): a row that says «Aggiorna» installs, without a second question
            action = restart and function() UC.restart() end
                or type(plugin.checkUpdatesNow) == "function" and function(done)
                plugin:checkUpdatesNow(done, (ok and st and st.state == "available") and { install = true } or nil)
            end or nil }
    end
    local tasc = type(f) == "table" and type(f.tascabile) == "table" and f.tascabile or nil
    if tasc then
        local st
        if callable(tasc.librimelaUpdateStatus) then
            local ok, r = pcall(function() return tasc:librimelaUpdateStatus() end)
            st = ok and type(r) == "table" and r or { state = "error", error = ok and "stato non leggibile" or r }
        else
            local ctx = package.loaded["tascabile/core/context"]
            st = { installed = type(ctx) == "table" and type(ctx.VERSION) == "string" and ctx.VERSION or nil }
        end
        local row = { id = "tascabile", label = "Tascabile E-Ink", status = st }
        if UC.needsRestart(st) then
            -- 4.14.7: installed, waiting for the restart: «Aggiorna» would install it again
            row.action_label = "Riavvia"
            row.action = function() UC.restart() end
        elseif callable(tasc.onTascabileCheckUpdates) then
            row.action_label = st.state == "available" and "Aggiorna" or "Controlla"
            -- `done` for a Tascabile that calls it back; the screen also re-reads the
            -- state while the check runs (Tascabile request 7: its check is asynchronous)
            row.action = function(done) tasc:onTascabileCheckUpdates(done) end
            row.watch = true
        end -- 4.10.25 (D89): no row action for Tascabile 0.13 and older (no public check)
        rows[#rows + 1] = row
    end
    local ko_version
    pcall(function() ko_version = require("version"):getShortVersion() end)
    local ko = { id = "koreader", label = "KOReader", status = { installed = ko_version } }
    if type(Dev) == "table" and type(Dev.hasOTAUpdates) == "function" and Dev:hasOTAUpdates() then
        ko.action_label = "Controlla"
        ko.action = function()
            -- KOReader's own manager: it asks before downloading and installing
            local OTAManager = require("ui/otamanager")
            local okN, NetworkMgr = pcall(require, "ui/network/manager")
            local run = function() OTAManager:fetchAndProcessUpdate() end
            if okN and type(NetworkMgr.runWhenOnline) == "function" then NetworkMgr:runWhenOnline(run) else run() end
        end
    else
        ko.status.note = "Aggiornamento integrato non disponibile su questo dispositivo"
    end
    rows[#rows + 1] = ko
    return rows
end

return UC
