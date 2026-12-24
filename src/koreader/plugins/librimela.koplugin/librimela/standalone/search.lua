--[[
LibriMela 4 - «Cerca» screen (D5.3), standalone.

Until alpha.12 the Cerca tab opened the Libreria with KOReader's input dialog on
top. Now it is a screen of its own, as in Apple Books: large title, a grey search
field, the recent searches, the results of the library (same matching as the
Libreria: title, authors, file name) and the other places to search (KOReader's
file search, the online sources of the content providers). The keyboard stays
KOReader's (documented exception).
--]]
local Blitbuffer = require("ffi/blitbuffer")
local Device = require("device")
local Geom = require("ui/geometry")
local InputContainer = require("ui/widget/container/inputcontainer")
local UIManager = require("ui/uimanager")
local logger = require("logger")
local Data = require("librimela/standalone/data")
local Settings = require("librimela/settings")
local UI = require("librimela/ui")
local W = require("librimela/standalone/widgets")
local Screen = Device.screen

local Search = InputContainer:extend{
    name = "librimela_search",
    covers_fullscreen = true,
    plugin = nil,
}

Search.MARGIN = 28
Search.RECENT_KEY = "search_recent"

Search.pushRecent = require("librimela/standalone/nav").pushRecent -- pure, tested in nav.lua

function Search.recent()
    local r = Settings.read(Search.RECENT_KEY)
    return type(r) == "table" and r or {}
end

Search.summary = require("librimela/standalone/nav").searchSummary

function Search:init()
    local sw, sh = Screen:getWidth(), Screen:getHeight()
    self.dimen = Geom:new{ x = 0, y = 0, w = sw, h = sh }
    if Device:hasKeys() then
        self.key_events = { Close = { { Device.input.group.Back } } }
    end
    -- D6.1: the query survives a trip to another tab, a book, a provider's results
    local Router = require("librimela/standalone/router")
    self.query = self.query or Router.state.search_query
    -- 4.15.0 (G-6): opened from the bar, the keyboard comes at once (S-06): the first
    -- drawing is already without the page's field, the dialog's is the only one
    if Router.state.search_ask == true then self._asking = true end
    self:build()
end

--- Library items, scanned once per opening of the screen (and after a deleted book).
function Search:items()
    if not self.all then
        local max_age = self._max_age or 0
        self._max_age = Data.SCAN_TTL
        local ok, all = pcall(Data.libraryItems, Data.homeDir(), max_age, self.plugin and self.plugin.ui)
        self.all = ok and all or {}
        if not ok then logger.warn("LibriMela: search scan failed", all) end
    end
    return self.all
end

--- The books found for the query of the screen: looked for again only when the query or
-- the list changes (the screen is drawn again when the keyboard opens and closes).
function Search:results()
    local items = self:items()
    local f = self._found
    if not (f and f.items == items and f.query == self.query) then
        self._texts = self._texts or {}
        f = { items = items, query = self.query,
            list = Data.select(items, { status = "any", query = self.query, memo = self._texts }) }
        f.sign = Search.signature(f.list)
        self._found = f
    end
    return f.list
end

--- What the rows of the results say, as one text. The cover of a series is left out: its
-- arrival is news to the provider's listeners too (one every 2 s with many missing).
function Search.signature(list)
    local parts = {}
    for _, it in ipairs(list) do
        parts[#parts + 1] = it.file
        local e = it.ext and Data.bookInfo(it.file)
        if e then
            for _, k in ipairs({ "title", "authors", "percent", "caption", "status", "own_status", "source",
                "offline", "new_count" }) do parts[#parts + 1] = tostring(e[k]) end
        end
    end
    return table.concat(parts, "\n")
end

--- The list changed (a book deleted): everything read again, the folder too.
function Search:reload()
    self.all, self._found, self._texts, self._max_age = nil, nil, nil, nil
    self:refresh()
end

--- A provider's items changed (a series read or taken out of the library, a download):
-- the results are looked for again, without the folder, and drawn only when they differ.
function Search:providerChanged()
    local old = self._found
    self.all, self._found = nil, nil
    if not self.query or self._asking then return end -- nothing shown, or drawn when the dialog closes
    self:results()
    if old and old.sign == self._found.sign then return end
    self:refresh()
end

--- As the Libreria: several notices in one turn of the interface are one.
function Search:listen()
    self._unlisten = require("librimela/content/registry").onChange(function()
        if self._reload_pending then return end
        self._reload_pending = true
        UIManager:nextTick(function()
            self._reload_pending = nil
            if self._shown then self:providerChanged() end
        end)
    end)
end

function Search:setQuery(q)
    q = type(q) == "string" and q:gsub("^%s+", ""):gsub("%s+$", "") or ""
    self.query = q ~= "" and q or nil
    self._texts, self._found = nil, nil -- a new question: titles and authors may have changed
    require("librimela/standalone/router").state.search_query = self.query
    if self.query then
        Settings.save(Search.RECENT_KEY, Search.pushRecent(Search.recent(), self.query))
        Settings.flush()
    end
    self:refresh()
end

--- KOReader's input dialog (LibriMela frame) and keyboard. `fresh` (S-06): an empty
-- field for a new search (the field of the screen keeps the last one until then).
-- 4.15.0 (G-6): while the dialog is open the page has no field of its own (two equal
-- fields, «Titoli, autori, file», were visible together): its place stays empty, so
-- nothing moves, and the field comes back when the dialog closes (Annulla, Cerca, Indietro).
function Search:ask(then_search, fresh)
    local InputDialog = require("ui/widget/inputdialog")
    local dialog
    dialog = InputDialog:new{
        title = "Cerca",
        input = not fresh and self.query or "",
        input_hint = "Titoli, autori, file",
        buttons = { {
            { text = "Annulla", id = "close", callback = function() UIManager:close(dialog) end },
            { text = "Cerca", is_enter_default = true, callback = function()
                local q = dialog:getInputText()
                self._asking = nil -- setQuery redraws the page, with its field
                UIManager:close(dialog)
                self:setQuery(q)
                -- asked for a provider's search with an empty field (audit LM-032a/b):
                -- the text goes to that search, not only to the local one
                if then_search and self.query then then_search(self.query) end
            end },
        } },
    }
    local on_close = dialog.onCloseWidget
    dialog.onCloseWidget = function(d, ...)
        local r
        if type(on_close) == "function" then r = on_close(d, ...) end
        if self._asking then
            self._asking = nil
            if self._shown ~= false then self:refresh() end
        end
        return r
    end
    if not self._asking then
        self._asking = true
        if self._shown ~= false then self:refresh() end
    end
    UIManager:show(dialog)
    dialog:onShowKeyboard()
end

--- Other places to search: KOReader's files, the providers' online sources.
function Search:elsewhere()
    local Nav = require("librimela/standalone/nav")
    local q = self.query
    local rows = { { icon = "folder", label = "Nei file del dispositivo (KOReader)", name = "search:files",
        callback = function()
            local f = Nav.fm()
            if f and f.filesearcher and type(f.filesearcher.onShowFileSearch) == "function" then
                UIManager:close(self)
                f.filesearcher:onShowFileSearch(q)
            end
        end } }
    local ok, R = pcall(require, "librimela/content/registry")
    if ok and R and R.onlineSearches then
        -- 4.10.6: with a query the row names it ("Cerca «dune» nelle fonti di Tascabile")
        for i, o in ipairs(R.onlineSearches(q)) do
            table.insert(rows, { icon = "explore", label = o.label, name = "search:online:" .. i,
                callback = function()
                    local function go(text) R.searchOnline(o, text) end
                    if q then go(q) else self:ask(go) end
                end })
        end
    end
    return rows
end

--- A found book. S-04: long press = the sheet of every LibriMela screen (before: nothing).
function Search:bookRow(fp, i, w)
    local Nav = require("librimela/standalone/nav")
    local info = Data.bookInfo(fp)
    local function actions()
        require("librimela/standalone/book_actions").show(fp, info, { screen = self, from = "search",
            after_delete = function() if self._shown then self:reload() end end })
    end
    return W.listRow{
        name = "search:book:" .. i, title = info.title, authors = info.authors, kind = info.kind,
        percent = info.percent, caption = info.caption,
        status_label = not info.ext and Data.statusText(info) or nil,
        ext = info.ext, source = info.source, offline = info.offline, new_count = info.new_count,
        width = w,
        cover = function(cw, ch)
            local bb = Data.cover(fp, cw - W.px(2), ch - W.px(2))
            if bb then self.has_images = true end
            return W.cover(bb, info.title, info.authors, cw, ch)
        end,
        callback = function() Nav.openBook(fp, self, "search") end,
        cover_callback = Nav.coverCallback(fp, self, "search"), -- T-1
        hold_callback = actions,
        more_callback = actions, -- X-4
    }
end

function Search:build()
    self.has_images = false -- 4.10.19 (review LM-ui M2): only the covers of this build count
    local BottomContainer = require("ui/widget/container/bottomcontainer")
    local FrameContainer = require("ui/widget/container/framecontainer")
    local OverlapGroup = require("ui/widget/overlapgroup")
    local TopContainer = require("ui/widget/container/topcontainer")
    local VerticalGroup = require("ui/widget/verticalgroup")
    local VerticalSpan = require("ui/widget/verticalspan")
    local Nav = require("librimela/standalone/nav")

    local sw, sh = self.dimen.w, self.dimen.h
    local m = W.px(Search.MARGIN)
    local w = sw - 2 * m
    local nav_h = W.px(W.NAV_H)
    local used = 0
    local content = VerticalGroup:new{ align = "left" }
    local function add(widget, h) table.insert(content, widget); used = used + h end
    local function section(label)
        add(VerticalSpan:new{ width = W.px(18) }, W.px(18))
        add(W.groupCaption(label, w), W.px(26))
    end

    add(VerticalSpan:new{ width = W.px(6) }, W.px(6))
    add(W.screenStatusBar(w, self.plugin), W.px(30))
    add(W.largeTitle("Cerca", w), W.px(W.LARGE_TITLE_H))

    -- the search field: grey capsule with the magnifier (tap = keyboard); 4.15.0 (G-6):
    -- while the dialog asks, only its room (the dialog's field is the one to write in)
    if self._asking then
        add(VerticalSpan:new{ width = W.px(W.SEARCH_FIELD_H) }, W.px(W.SEARCH_FIELD_H))
    else
        add(W.searchField{ width = w, text = self.query, placeholder = "Titoli, autori, file", name = "search:field",
            on_tap = function() self:ask() end, on_clear = function() self:setQuery(nil) end }, W.px(W.SEARCH_FIELD_H))
    end

    local tail = self:elsewhere()
    local tail_h = W.px(18 + 26) + UI.groupHeight(#tail, W.px(52))
    local avail = sh - nav_h - W.px(12)

    if self.query then
        local found = self:results()
        section(Search.summary(#found, self.query))
        local row_h = W.px(W.LIST_ROW_H)
        local room = avail - used - tail_h
        local fit = math.max(0, math.floor(room / row_h))
        local more = #found > fit
        if more then fit = math.max(0, math.floor((room - W.px(52)) / row_h)) end
        for i = 1, math.min(fit, #found) do
            add(self:bookRow(found[i].file, i, w), row_h)
        end
        if more then
            add(UI.row{ width = w, label = "Mostra tutti nella Libreria", chevron = true, name = "search:all",
                callback = function() self:showInLibrary() end }, W.px(52))
        end
    else
        local recent = Search.recent()
        -- 4.10.6: only the recent searches that fit above "Altri posti dove cercare"
        local fit = Nav.fitRows(#recent, avail - used - tail_h - W.px(18 + 26) - UI.groupHeight(0, 0),
            UI.groupHeight(1, W.px(52)) - UI.groupHeight(0, 0))
        if fit > 0 then
            section("Ricerche recenti")
            local rows = {}
            for i = 1, fit do
                local q = recent[i]
                table.insert(rows, UI.row{ width = w, icon = "clock", label = q, chevron = true, name = "search:recent:" .. i,
                    callback = function() self:setQuery(q) end })
            end
            add(UI.group{ width = w, rows = rows }, UI.groupHeight(#rows, W.px(52)))
        end
    end

    section(self.query and "Cerca anche" or "Altri posti dove cercare")
    local rows = {}
    for _, r in ipairs(tail) do
        table.insert(rows, UI.row{ width = w, icon = r.icon, label = r.label, chevron = true, name = r.name, callback = r.callback })
    end
    add(UI.group{ width = w, rows = rows }, UI.groupHeight(#rows, W.px(52)))

    local bottom = W.navBar(sw, Nav.tabs(), "search",
        function(id) Nav.go(self.plugin, id, self, "search") end)
    self[1] = FrameContainer:new{
        padding = 0, margin = 0, bordersize = 0, background = Blitbuffer.COLOR_WHITE,
        OverlapGroup:new{
            dimen = Geom:new{ w = sw, h = sh },
            FrameContainer:new{ padding = 0, padding_left = m, padding_right = m, margin = 0, bordersize = 0,
                TopContainer:new{ dimen = Geom:new{ w = w, h = sh }, content } },
            BottomContainer:new{ dimen = Geom:new{ w = sw, h = sh }, bottom },
        },
    }
end

--- The whole result list: the Libreria on every kind of book, with this query.
function Search:showInLibrary()
    local Router = require("librimela/standalone/router")
    local st = Router.state.library
    local okL, Library = pcall(require, "librimela/standalone/library")
    if okL and Library.state then pcall(Library.state, Library) end
    -- 4.10.16 (group 4, item 3): the saved filters went on applying (Cerca counted 9
    -- books, the Libreria showed 1): cleared, as «Azzera i filtri», and saved
    if type(st) == "table" then
        Router.clearLibraryFilters(st)
        st.filter, st.query = "all", self.query
        if okL and Library.savePrefs then pcall(Library.savePrefs, Library) end
    end
    require("librimela/standalone/nav").go(self.plugin, "library", self, "search")
end

function Search:refresh()
    self:free()
    self:build()
    UI.refresh(self, "ui")
end

function Search:onShow()
    UI.refresh(self, "flashui")
    -- S-06 (14/12/2026): from the bar, the keyboard at once (one tap less)
    if require("librimela/standalone/nav").takeSearchAsk() then
        UIManager:nextTick(function() if self._shown ~= false then self:ask(nil, true) end end)
    end
    return true
end

function Search:onShowingReader()
    require("librimela/standalone/router").markReturn("search")
    UIManager:close(self)
end

function Search:onCloseWidget()
    if self._unlisten then self._unlisten(); self._unlisten = nil end
    self._shown = false
    self:free()
end

function Search:onClose()
    local Glue = require("librimela/standalone/glue")
    require("librimela/standalone/router").go("home")
    UIManager:close(self)
    Glue.openScreen(self.plugin, "home")
    return true
end

function Search:onResume()
    if self._shown then self:reload() end
end

function Search.open(plugin)
    local ok, scr = pcall(Search.new, Search, { plugin = plugin })
    if not ok then
        logger.warn("LibriMela: Cerca failed", scr)
        -- 4.10.18 (review LM-ui B4): the screen before is already closed; say so, as the
        -- Home and the Libreria do
        UIManager:show(require("ui/widget/infomessage"):new{
            text = "La schermata «Cerca» di LibriMela non si è aperta: resta la libreria di KOReader." })
        return nil
    end
    scr._shown = true
    scr:listen()
    UIManager:show(scr)
    return scr
end

return Search
