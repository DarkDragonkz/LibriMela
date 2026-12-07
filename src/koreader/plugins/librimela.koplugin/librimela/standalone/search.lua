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
    self:build()
end

--- Library items, scanned once per opening of the screen.
function Search:items()
    if not self.all then
        local ok, all = pcall(Data.libraryItems, Data.homeDir(), 0, self.plugin and self.plugin.ui)
        self.all = ok and all or {}
        if not ok then logger.warn("LibriMela: search scan failed", all) end
    end
    return self.all
end

function Search:setQuery(q)
    q = type(q) == "string" and q:gsub("^%s+", ""):gsub("%s+$", "") or ""
    self.query = q ~= "" and q or nil
    if self.query then
        Settings.save(Search.RECENT_KEY, Search.pushRecent(Search.recent(), self.query))
        Settings.flush()
    end
    self:refresh()
end

--- KOReader's input dialog (LibriMela frame) and keyboard.
function Search:ask()
    local InputDialog = require("ui/widget/inputdialog")
    local dialog
    dialog = InputDialog:new{
        title = "Cerca",
        input = self.query or "",
        input_hint = "Titoli, autori, file",
        buttons = { {
            { text = "Annulla", id = "close", callback = function() UIManager:close(dialog) end },
            { text = "Cerca", is_enter_default = true, callback = function()
                local q = dialog:getInputText()
                UIManager:close(dialog)
                self:setQuery(q)
            end },
        } },
    }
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
        for i, o in ipairs(R.onlineSearches(nil)) do
            table.insert(rows, { icon = "explore", label = o.label, name = "search:online:" .. i,
                callback = function()
                    if q then pcall(o.provider.search_online, q) else self:ask() end
                end })
        end
    end
    return rows
end

function Search:build()
    local BottomContainer = require("ui/widget/container/bottomcontainer")
    local CenterContainer = require("ui/widget/container/centercontainer")
    local FrameContainer = require("ui/widget/container/framecontainer")
    local HorizontalGroup = require("ui/widget/horizontalgroup")
    local HorizontalSpan = require("ui/widget/horizontalspan")
    local LeftContainer = require("ui/widget/container/leftcontainer")
    local OverlapGroup = require("ui/widget/overlapgroup")
    local RightContainer = require("ui/widget/container/rightcontainer")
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
        add(FrameContainer:new{ padding = 0, padding_left = W.px(16), padding_bottom = W.px(6), margin = 0, bordersize = 0,
            W.text(label, 14, { color = W.C.text2, max_width = w - W.px(16) }) }, W.px(26))
    end

    add(VerticalSpan:new{ width = W.px(6) }, W.px(6))
    add(W.screenStatusBar(w, self.plugin), W.px(30))
    local th = W.px(72)
    add(LeftContainer:new{ dimen = Geom:new{ w = w, h = th },
        W.text("Cerca", nil, { face = W.serifFace(40, true), bold = true }) }, th)

    -- the search field: grey capsule with the magnifier (tap = keyboard)
    local fh = W.px(52)
    local field = FrameContainer:new{
        width = w, height = fh, padding = 0, margin = 0, bordersize = 0,
        radius = math.floor(fh / 2), background = W.hex(UI.COLOR.fill),
        LeftContainer:new{ dimen = Geom:new{ w = w, h = fh },
            HorizontalGroup:new{ align = "center",
                HorizontalSpan:new{ width = W.px(16) }, UI.icon("search", 22), HorizontalSpan:new{ width = W.px(12) },
                W.text(self.query or "Titoli, autori, file", 17,
                    { color = self.query and W.C.ink or W.C.text2, max_width = w - W.px(120) }) } },
    }
    local field_row = OverlapGroup:new{ dimen = Geom:new{ w = w, h = fh },
        UI.Tap:new{ name = "search:field", callback = function() self:ask() end, field } }
    if self.query then
        table.insert(field_row, RightContainer:new{ dimen = Geom:new{ w = w - W.px(8), h = fh },
            UI.Tap:new{ name = "search:clear", callback = function() self:setQuery(nil) end,
                CenterContainer:new{ dimen = Geom:new{ w = W.px(44), h = fh }, UI.icon("close", 18) } } })
    end
    add(field_row, fh)

    local tail = self:elsewhere()
    local tail_h = W.px(18 + 26) + #tail * (W.px(52) + 1)
    local avail = sh - nav_h - W.px(12)

    if self.query then
        local found = Data.select(self:items(), { status = "any", query = self.query })
        section(Search.summary(#found, self.query))
        local row_h = W.px(W.LIST_ROW_H)
        local room = avail - used - tail_h
        local fit = math.max(0, math.floor(room / row_h))
        local more = #found > fit
        if more then fit = math.max(0, math.floor((room - W.px(52)) / row_h)) end
        for i = 1, math.min(fit, #found) do
            local fp = found[i].file
            local info = Data.bookInfo(fp)
            add(W.listRow{
                name = "search:book:" .. i, title = info.title, authors = info.authors, kind = info.kind,
                percent = info.percent, caption = info.caption,
                status_label = not info.ext and info.status and Data.STATUS_LABELS[info.status] or nil,
                ext = info.ext, source = info.source, offline = info.offline, new_count = info.new_count,
                width = w,
                cover = function(cw, ch)
                    return W.cover(Data.cover(fp, cw - W.px(2), ch - W.px(2)), info.title, info.authors, cw, ch)
                end,
                callback = function() Nav.openBook(fp, self, "search") end,
            }, row_h)
        end
        if more then
            add(UI.row{ width = w, label = "Mostra tutti nella Libreria", chevron = true, name = "search:all",
                callback = function() self:showInLibrary() end }, W.px(52))
        end
    else
        local recent = Search.recent()
        if #recent > 0 then
            section("Ricerche recenti")
            local rows = {}
            for i, q in ipairs(recent) do
                table.insert(rows, UI.row{ width = w, icon = "clock", label = q, chevron = true, name = "search:recent:" .. i,
                    callback = function() self:setQuery(q) end })
            end
            add(UI.group{ width = w, rows = rows }, #rows * (W.px(52) + 1))
        end
    end

    section(self.query and "Cerca anche" or "Altri posti dove cercare")
    local rows = {}
    for _, r in ipairs(tail) do
        table.insert(rows, UI.row{ width = w, icon = r.icon, label = r.label, chevron = true, name = r.name, callback = r.callback })
    end
    add(UI.group{ width = w, rows = rows }, #rows * (W.px(52) + 1))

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
    if type(st) == "table" then st.filter, st.query, st.page = "all", self.query, 1 end
    require("librimela/standalone/nav").go(self.plugin, "library", self, "search")
end

function Search:refresh()
    self:free()
    self:build()
    UIManager:setDirty(self, "ui", self.dimen)
end

function Search:onShow()
    UIManager:setDirty(self, "flashui", self.dimen)
    return true
end

function Search:onShowingReader()
    require("librimela/standalone/router").markReturn("search")
    UIManager:close(self)
end

function Search:onCloseWidget()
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
    if self._shown then self.all = nil; self:refresh() end
end

function Search.open(plugin)
    local ok, scr = pcall(Search.new, Search, { plugin = plugin })
    if not ok then
        logger.warn("LibriMela: Cerca failed", scr)
        return nil
    end
    scr._shown = true
    UIManager:show(scr)
    return scr
end

return Search
