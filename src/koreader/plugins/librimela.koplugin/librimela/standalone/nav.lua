--[[
LibriMela 4 - bottom bar navigation shared by the standalone screens
(Home, Libreria, Cerca, Altro): which tabs exist, what a tap does, the items of «Altro».
Screens are windows above the native FileManager; switching tab closes the
current screen and shows the other one (only one LibriMela screen at a time).
--]]
local Event = require("ui/event")
local UIManager = require("ui/uimanager")
local Router = require("librimela/standalone/router")

local Nav = {}

function Nav.fm()
    local ok, FileManager = pcall(require, "apps/filemanager/filemanager")
    return ok and FileManager.instance or nil
end

--- 4.10.16 (group 4, item 6, D87): «Elimina» deletes the file with KOReader's own
-- dialog (FileManager:showDeleteFileDialog): it asks the confirmation and removes the
-- sidecar, the history entry and the collections. `after` runs once deleted.
function Nav.deleteBook(fp, after)
    local f = Nav.fm()
    if type(fp) ~= "string" or not (f and type(f.showDeleteFileDialog) == "function") then return false end
    local Data = require("librimela/standalone/data")
    if Data.isExt(fp) then return false end
    f:showDeleteFileDialog(fp, function() if after then after() end end)
    return true
end

--- Tascabile installed and loaded in this FileManager?
function Nav.hasTascabile()
    local f = Nav.fm()
    return f ~= nil and type(f.tascabile) == "table"
end

function Nav.tabs()
    local tabs = {
        { id = "home", label = "Home", icon = "home" },
        { id = "library", label = "Libreria", icon = "library" },
    }
    if Nav.hasTascabile() then table.insert(tabs, { id = "explore", label = "Esplora", icon = "explore" }) end
    table.insert(tabs, { id = "search", label = "Cerca", icon = "search" })
    table.insert(tabs, { id = "more", label = "Altro", icon = "more" })
    return tabs
end

--- Tap on a tab. `current` = the screen widget showing the bar, `here` = its tab id.
function Nav.go(plugin, id, current, here)
    local Glue = require("librimela/standalone/glue")
    if id == here then
        -- Cerca again on Cerca: the keyboard for a new search
        if id == "search" and current and current.ask then current:ask()
        elseif current and current.refresh then current:refresh() end
        return
    end
    if id == "home" or id == "library" then
        Router.go(id)
        if current then UIManager:close(current) end
        Glue.openScreen(plugin, id)
    elseif id == "explore" then
        Router.go("explore")
        local f = Nav.fm()
        if f then f:handleEvent(Event:new("TascabileOpen")) end
    elseif id == "search" or id == "more" then
        -- screens of their own since D5 (were: the Libreria's search dialog, a sheet)
        -- S-06 (14/12/2026): Cerca from the bar opens the keyboard at once
        if id == "search" then Router.state.search_ask = true end
        Router.go(id)
        if current then UIManager:close(current) end
        Glue.openScreen(plugin, id)
    end
end

--- S-06: true once after a tap on Cerca in the bar (the screen then opens the keyboard).
function Nav.takeSearchAsk()
    local ask = Router.state.search_ask == true
    Router.state.search_ask = nil
    return ask
end

--- Items of «Altro» (pure order, tested): the screen groups them by `group`
-- (standalone/more.lua), plugin windows get them as a sheet. `leave` (optional):
-- closes a plugin window shown over LibriMela (UI Integration API) before an item
-- that shows a LibriMela screen or the file browser, which would stay hidden under it.
--- Which bottom tab a secondary screen (Statistiche) belongs to: the tab it was opened
-- from, so the bar does not jump to «Home» when the user came from «Altro».
Nav._parent = {}
function Nav.setParent(id, tab) Nav._parent[id] = tab end
function Nav.parentTab(id, default) return Nav._parent[id] or default end

--- Label of Altro's row for the power sheet: the sheet's own title (4.13.1: on the Kindle
-- «Sospendi, riavvia, esci», there is no «Spegni»).
function Nav.powerLabel()
    local ok, t = pcall(function()
        local C = require("librimela/controls")
        return C.powerTitle(C.powerActions())
    end)
    return ok and t or "Spegni, riavvia, sospendi"
end

function Nav.moreItems(plugin, current, leave)
    local f = Nav.fm()
    local function away(fn) return function() if leave then pcall(leave) end fn() end end
    local list = {
        { text = "Impostazioni di KOReader", icon = "gear", group = "koreader", callback = function()
            Nav.openKOReaderSettings(f) end },
        { text = "Statistiche", icon = "chart", group = "reading", callback = away(function()
            Nav.setParent("insights", "more")
            require("librimela/standalone/glue").openScreen(plugin, "insights") end) },
        { text = "Luce, Wi-Fi, notte", icon = "sun", group = "device", callback = function()
            require("librimela/standalone/quick").show(plugin) end },
        { text = "Cronologia", icon = "clock", group = "reading", callback = away(function()
            -- a screen of its own since 4.6 (mockup «Cronologia»); KOReader's list if it fails
            if current then UIManager:close(current) end
            local Glue = require("librimela/standalone/glue")
            local ok = pcall(Glue.openScreen, plugin, "history")
            if not (ok and Glue.current()) and f and f.history then f.history:onShowHist() end
        end) },
        { text = "Raccolte", icon = "collections", group = "reading", callback = function()
            Nav.showCollections(plugin, current, leave) end },
        Nav.tascabileItem(f, away),
        { text = "File manager di KOReader", icon = "folder", group = "koreader", callback = away(function()
            -- an explicit choice: a book opened from the file list comes back to it (P-003)
            Router.state.native_fm = true
            if current then UIManager:close(current) end end) },
        { text = Nav.powerLabel(), icon = "power", group = "device", callback = function()
            local UI = require("librimela/ui")
            if plugin and plugin.path then UI.path = plugin.path end
            UIManager:show(require("librimela/controls").PowerSheet:new{ above_bar = true })
        end },
        { text = "Aggiornamenti", icon = "update", group = "koreader", callback = away(function()
            -- a screen of its own since 4.2 (versions, state, last check, errors)
            if current then UIManager:close(current) end
            require("librimela/standalone/glue").openScreen(plugin, "updates") end) },
        { text = "Torna all'interfaccia nativa", icon = "native", group = "koreader", callback = away(function()
            -- S-03 (14/12/2026): it deletes nothing, so no question (asked from the D5 audit
            -- to 4.10.35); a notice says how to come back
            require("librimela/standalone/glue").setMode(plugin, "native")
            require("librimela/standalone/book_actions").notify(
                "Interfaccia nativa di KOReader. Per tornare: LibriMela › Home e interfaccia.")
        end) },
    }
    local out = {}
    for _, it in ipairs(list) do if it then out[#out + 1] = it end end
    return out
end

--- «Tascabile E-Ink» in Altro (Tascabile request 8): its own settings method if it
-- offers one (`onTascabileOpenSettings`), else Tascabile itself (`onTascabileOpen`,
-- settings behind its gear). false without Tascabile: Nav.moreItems leaves it out.
function Nav.tascabileItem(f, away)
    local tasc = type(f) == "table" and type(f.tascabile) == "table" and f.tascabile or nil
    if not tasc then return false end
    local method = Nav.callable(tasc.onTascabileOpenSettings) and "onTascabileOpenSettings"
        or Nav.callable(tasc.onTascabileOpen) and "onTascabileOpen" or nil
    if not method then return false end
    away = away or function(fn) return fn end
    return { text = "Tascabile E-Ink", icon = "explore", group = "reading", callback = away(function()
        -- S-11 (14/12/2026): its settings from Altro keep the tab «Altro» (currentTab() of
        -- the UI API), so «indietro» there can come back to Altro
        if method ~= "onTascabileOpenSettings" then Router.go("explore") end
        tasc[method](tasc)
    end) }
end

--- Position of KOReader's settings tab (the gear) among the tabs of its top menu;
-- LibriMela's drawer is the first tab, so it is not a fixed number. Pure, tested.
function Nav.settingsTabIndex(tabs)
    if type(tabs) ~= "table" then return nil end
    for i, t in ipairs(tabs) do
        if type(t) == "table" and t.icon == "appbar.settings" then return i end
    end
    return nil
end

--- «Impostazioni di KOReader»: KOReader's top menu opened on its settings tab
-- (until 4.1.2 on the last tab used, often LibriMela's drawer: audit LM-044).
function Nav.openKOReaderSettings(f)
    local menu = f and f.menu
    if type(menu) ~= "table" or type(menu.onShowMenu) ~= "function" then return false end
    if menu.tab_item_table == nil and type(menu.setUpdateItemTable) == "function" then
        pcall(menu.setUpdateItemTable, menu)
    end
    menu:onShowMenu(Nav.settingsTabIndex(menu.tab_item_table))
    return true
end

--- L-5 (4.16.0): the tab of KOReader's top menu that holds LibriMela's settings and
-- that item (marked `librimela_settings` in main.lua). nil if not there. Pure, tested.
function Nav.librimelaSettingsPlace(tabs)
    if type(tabs) ~= "table" then return nil end
    for i, t in ipairs(tabs) do
        if type(t) == "table" then
            for _, it in ipairs(t) do
                if type(it) == "table" and it.librimela_settings then return i, it end
            end
        end
    end
    return nil
end

--- L-5: LibriMela's settings opened from elsewhere (Tascabile's settings): KOReader's top
-- menu on their tab (Impostazioni in the file browser, Composizione in a book), then into
-- «LibriMela». false if the menu or the item is not there.
function Nav.openLibriMelaSettings(ui)
    local menu = ui and ui.menu
    if type(menu) ~= "table" or type(menu.onShowMenu) ~= "function" then return false end
    if menu.tab_item_table == nil and type(menu.setUpdateItemTable) == "function" then
        pcall(menu.setUpdateItemTable, menu)
    end
    local i, item = Nav.librimelaSettingsPlace(menu.tab_item_table)
    if not i then return false end
    menu:onShowMenu(i)
    local tm = type(menu.menu_container) == "table" and menu.menu_container[1]
    if type(tm) == "table" and type(tm.onMenuSelect) == "function" then tm:onMenuSelect(item) end
    return true
end

--- L-5: the rows at the bottom of LibriMela's settings towards the other two («Impostazioni
-- di Tascabile ›» only with a Tascabile that opens its settings). `ui` is
-- the FileManager or the ReaderUI the menu belongs to. Each opens after the menu closed.
function Nav.otherSettingsItems(ui)
    local items = {}
    local tasc = type(ui) == "table" and type(ui.tascabile) == "table" and ui.tascabile or nil
    if tasc and Nav.callable(tasc.onTascabileOpenSettings) then
        items[#items + 1] = { text = "Impostazioni di Tascabile ›", callback = function()
            UIManager:nextTick(function() tasc:onTascabileOpenSettings() end)
        end }
    end
    items[#items + 1] = { text = "Impostazioni di KOReader ›", callback = function()
        UIManager:nextTick(function() Nav.openKOReaderSettings(ui) end)
    end }
    return items
end

--- Where a tap on the search field landed (audit P-001): "clear" when it is in the
-- ✕ area (`clear_w` px at the right end of the capsule x0..x0+w), else "field". Pure, tested.
function Nav.searchFieldHit(x0, w, x, clear_w)
    if type(x) ~= "number" or type(w) ~= "number" then return "field" end
    return x >= (x0 or 0) + w - (clear_w or 0) and "clear" or "field"
end

--- KOReader's ConfirmBox (drawn with LibriMela's frame by dialogs.lua).
-- Nav.confirm_hook (tests) answers in place of the user.
function Nav.confirm(text, ok_text, on_ok)
    if Nav.confirm_hook then return Nav.confirm_hook(text, ok_text, on_ok) end
    local ConfirmBox = require("ui/widget/confirmbox")
    UIManager:show(ConfirmBox:new{ text = text, ok_text = ok_text, cancel_text = "Annulla", ok_callback = on_ok })
end

--- KOReader's native collections screen (create, rename, sort the collections).
function Nav.nativeCollections()
    local f = Nav.fm()
    local c = f and f.collections
    if not c then return end
    if type(c.onShowCollList) == "function" then c:onShowCollList() else c:onShowColl() end
end

--- Items of the «Raccolte» sheet (pure order, tested): KOReader's collections, each
-- opening the Libreria filtered on it (D4.6), then KOReader's screen to manage them.
-- 4.15.0 (A-4): also the collections of the content providers (Content API MINOR 5).
function Nav.collectionItems(plugin, current, leave)
    local Data = require("librimela/standalone/data")
    local items = {}
    for _, c in ipairs(Data.collections({ providers = true })) do
        items[#items + 1] = { text = c.label, icon = c.id == "favorites" and "bookmark-on" or "collections", callback = function()
            if leave then pcall(leave) end
            Nav.openCollection(plugin, current, c.id)
        end }
    end
    items[#items + 1] = { text = "Gestisci le raccolte (KOReader)", icon = "gear", callback = Nav.nativeCollections }
    return items
end

--- Libreria on every kind of book, filtered on one collection (the filter shows in its summary row).
function Nav.openCollection(plugin, current, id)
    local st = Router.state.library
    if type(st) ~= "table" then return end
    -- read the saved preferences first, so the restore does not overwrite this choice
    local okL, Library = pcall(require, "librimela/standalone/library")
    if okL and Library.state then pcall(Library.state, Library) end
    -- 4.10.16 (group 4, item 3): every book of the collection, not only those passing
    -- the saved status and format
    Router.clearLibraryFilters(st)
    st.filter, st.collection = "all", id
    if okL and Library.savePrefs then pcall(Library.savePrefs, Library) end
    Nav.go(plugin, "library", current, current and current._lm_screen)
end

function Nav.showCollections(plugin, current, leave)
    local items = Nav.collectionItems(plugin, current, leave)
    if #items == 1 then return Nav.nativeCollections() end -- no collection yet: KOReader's screen
    return require("librimela/actions").show{ title = "Raccolte", items = items }
end

--- A plugin's `on…` method: KOReader wraps them in a callable table (HandlerSandbox
-- in frontend/pluginloader.lua), so type() is "table", not "function".
function Nav.callable(m)
    if type(m) == "function" then return true end
    local mt = type(m) == "table" and getmetatable(m) or nil
    return type(mt) == "table" and mt.__call ~= nil
end

-- 4.10.27: Nav.updateItems / Nav.showUpdates removed (no caller; the screen is update_center.lua)

--- «Altro» as a sheet: what plugin windows (UI Integration API) show for their tab.
function Nav.showMore(plugin, current, leave)
    return require("librimela/actions").show{ title = "Altro", items = Nav.moreItems(plugin, current, leave) }
end

--- Open a book from a LibriMela screen; closing the book comes back to `screen`.
function Nav.openBook(fp, current, screen)
    local Data = require("librimela/standalone/data")
    if Data.isExt(fp) then
        -- a provider's item (a series of Tascabile…): the provider shows it over
        -- this screen, which stays underneath for the way back
        local p, it = Data.extLookup(fp)
        if p and it then
            require("librimela/content/registry").open(p, it.key, screen)
        else
            local InfoMessage = require("ui/widget/infomessage")
            UIManager:show(InfoMessage:new{ text = "Questo contenuto non è più disponibile.", timeout = 3 })
            if current and current.refresh then current:refresh() end
        end
        return
    end
    if not Data._fileExists(fp) then
        local InfoMessage = require("ui/widget/infomessage")
        UIManager:show(InfoMessage:new{ text = "Il file non esiste più:\n" .. fp, timeout = 4 })
        return
    end
    Router.markReturn(screen)
    if current then UIManager:close(current) end
    local f = Nav.fm()
    if f and type(f.openFile) == "function" then
        f:openFile(fp)
    else
        require("apps/reader/readerui"):showReader(fp)
    end
end

--- T-1 (4.17.0): a tap on the cover of a provider's series opens its page (the action
-- «info» of the Content API, «Apri la scheda della serie»); a provider without it opens
-- the item as before.
function Nav.openSeries(fp, current, screen)
    local Data = require("librimela/standalone/data")
    local R = require("librimela/content/registry")
    local p, it = Data.extLookup(fp)
    if p and it then
        for _, a in ipairs(R.itemActions(p, it.key, screen)) do
            if a.id == "info" then return Nav.runAction(p, it, a, screen) end
        end
    end
    return Nav.openBook(fp, current, screen)
end

--- The cover's own action: nil for a local book (the whole element opens it).
function Nav.coverCallback(fp, current, screen)
    if not require("librimela/standalone/data").isExt(fp) then return nil end
    return function() Nav.openSeries(fp, current, screen) end
end

--- Long press on a provider item: its own actions ("Continua cap. 12"…).
-- 4.15.0 (A-5): `extra` = the screen's own items after them («Togli dalla cronologia»).
function Nav.showActions(fp, screen, extra)
    local Data = require("librimela/standalone/data")
    local R = require("librimela/content/registry")
    local p, it = Data.extLookup(fp)
    if not (p and it) then return end
    local items = {}
    for _, a in ipairs(R.itemActions(p, it.key, screen)) do
        table.insert(items, { text = a.text, icon = a.icon, callback = function() Nav.runAction(p, it, a, screen) end })
    end
    for _, e in ipairs(type(extra) == "table" and extra or {}) do table.insert(items, e) end
    return require("librimela/actions").show{ title = it.title .. ((p.label and p.label ~= "") and (" · " .. p.label) or ""),
        items = items }
end

--- What to tell the user after an action (pure, tested): nil, or the text of
-- a short message. Errors always speak; a success only with the provider's message.
function Nav.actionFeedback(action, res)
    if type(res) ~= "table" then return nil end
    if res.ok == false then
        local what = type(action) == "table" and action.text or "Azione"
        what = tostring(what):gsub("…$", "")
        return what .. " non riuscita" .. ((type(res.error) == "string" and res.error ~= "") and (": " .. res.error) or "")
    end
    if type(res.message) == "string" and res.message ~= "" then return res.message end
end

--- Text of the confirmation of an action (pure, tested): the provider's
-- title/text, else "Togli dalla libreria?" and the item's title.
function Nav.confirmText(a, it)
    local c = type(a.confirm) == "table" and a.confirm or {}
    local title = type(it) == "table" and it.title or ""
    local text = type(c.text) == "string" and c.text ~= "" and c.text
        or ((tostring(a.text):gsub("…$", "")) .. "?\n\n" .. title)
    if type(c.title) == "string" and c.title ~= "" then text = c.title .. "\n\n" .. text end
    return text
end

--- Run a declared action (Content API 1.1): confirmation first when the action
-- asks for it (or is destructive), then the provider; a short message after.
function Nav.runAction(p, it, a, screen)
    local R = require("librimela/content/registry")
    local function go()
        R.run(p, it.key, a, screen, function(res)
            local text = Nav.actionFeedback(a, res)
            if text then
                local ok, InfoMessage = pcall(require, "ui/widget/infomessage")
                if ok then UIManager:show(InfoMessage:new{ text = text, timeout = res.ok == false and 4 or 2 }) end
            end
        end)
    end
    if not a.confirm then return go() end
    local c = a.confirm
    local ok, ConfirmBox = pcall(require, "ui/widget/confirmbox")
    if not ok then return go() end
    local text = Nav.confirmText(a, it)
    UIManager:show(ConfirmBox:new{ text = text,
        ok_text = type(c.ok_label) == "string" and c.ok_label or (a.text:gsub("…$", "")),
        cancel_text = "Annulla", ok_callback = go })
end

--- Close the screen and show the file in the native file browser
-- (provider items: their actions instead).
function Nav.showInFolder(fp, current, screen)
    if require("librimela/standalone/data").isExt(fp) then
        return Nav.showActions(fp, screen or (current and current._lm_screen))
    end
    if current then UIManager:close(current) end
    local f = Nav.fm()
    if f and f.file_chooser then
        f.file_chooser:changeToPath(fp:match("(.*)/") or "/", fp)
    end
end

--------------------------------------------------------------------------
-- Pure helpers of the «Altro» and «Cerca» screens (D5), tested
--------------------------------------------------------------------------
Nav.MORE_GROUPS = {
    { id = "reading", label = "Lettura" },
    { id = "device", label = "Dispositivo" },
    { id = "koreader", label = "KOReader" },
}

--- Items of Nav.moreItems in groups, in the order of MORE_GROUPS; items without
-- a known group go in the last one; empty groups are dropped.
function Nav.moreGroups(items)
    local by, known = {}, {}
    for _, g in ipairs(Nav.MORE_GROUPS) do by[g.id] = {}; known[g.id] = true end
    local last = Nav.MORE_GROUPS[#Nav.MORE_GROUPS].id
    for _, it in ipairs(items or {}) do
        table.insert(by[known[it.group] and it.group or last], it)
    end
    local out = {}
    for _, g in ipairs(Nav.MORE_GROUPS) do
        if #by[g.id] > 0 then table.insert(out, { label = g.label, items = by[g.id] }) end
    end
    return out
end

--- "LibriMela 4.0.0 · KOReader v2026.07" (only the versions that are known).
function Nav.versionLine(lm, ko)
    local parts = {}
    if type(lm) == "string" and lm ~= "" then table.insert(parts, "LibriMela " .. lm) end
    if type(ko) == "string" and ko ~= "" then
        table.insert(parts, "KOReader " .. (ko:match("^(v?[%d%.]+)") or ko))
    end
    return table.concat(parts, " · ")
end

Nav.RECENT_MAX = 6

local function lower(s) return (s:lower()) end

--- Recent searches with `q` first: trimmed, no duplicates (ignoring case), at most RECENT_MAX.
function Nav.pushRecent(list, q)
    q = type(q) == "string" and q:gsub("^%s+", ""):gsub("%s+$", "") or ""
    local out = {}
    if q ~= "" then table.insert(out, q) end
    for _, v in ipairs(type(list) == "table" and list or {}) do
        if #out >= Nav.RECENT_MAX then break end
        if type(v) == "string" and v ~= "" and lower(v) ~= lower(q) then table.insert(out, v) end
    end
    return out
end

--- "3 risultati per «dune»".
function Nav.searchSummary(n, q)
    local head = n == 0 and "Nessun risultato" or (n == 1 and "1 risultato" or (n .. " risultati"))
    return head .. " per «" .. tostring(q) .. "»"
end

--- How many of `n` rows of height `row_h` fit in `room` pixels (never negative).
--- 4.10.6: Cerca uses it for the recent searches, which in landscape pushed the
--- "Altri posti dove cercare" group under the tab bar (and stole its taps).
function Nav.fitRows(n, room, row_h)
    n, room, row_h = tonumber(n) or 0, tonumber(room) or 0, tonumber(row_h) or 0
    if row_h <= 0 then return 0 end
    return math.max(0, math.min(n, math.floor(room / row_h)))
end

return Nav
