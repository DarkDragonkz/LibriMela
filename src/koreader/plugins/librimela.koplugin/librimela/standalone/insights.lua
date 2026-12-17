--[[
LibriMela 4 - "Lettura" screen (Reading Insights), standalone.

Read-only view of KOReader's statistics database (statistics.sqlite3, written
by the Statistics plugin): today / last 7 days / streak, a 7-day bar chart, a
12-week calendar, month and year totals with the number of books, the books
read most in the last 7 days. Nothing is written; without the database (or
with the Statistics plugin never used) an explanation replaces the charts.
Opened from the Home header (minutes and streak) and from Altro.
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

local Insights = InputContainer:extend{
    name = "librimela_insights",
    covers_fullscreen = true,
    plugin = nil,
}

Insights.MARGIN = 28

function Insights:init()
    Data.newScreen() -- 4.10.30 (N3): the provider is asked again for this screen
    local sw, sh = Screen:getWidth(), Screen:getHeight()
    self.dimen = Geom:new{ x = 0, y = 0, w = sw, h = sh }
    if Device:hasKeys() then
        self.key_events = { Close = { { Device.input.group.Back } } }
    end
    self:loadData()
    self:build()
end

function Insights:loadData()
    self.data = Data.readingInsights()
    self.year = tonumber(os.date("%Y"))
    local ok, n = pcall(function() return (Data.countFinished(Data.finishedEntries(), self.year)) end)
    self.finished = ok and n or nil
    if not ok then logger.warn("LibriMela: finished books not readable", n) end
end

Insights.STAT_H = 84
Insights.STAT_SUB_H = 104 -- L-4: with the pages or chapters under the label

--- One "big number over a label" block; `sub` (L-4, 4.16.0): a grey line under the label
-- («42 pagine · 3 capitoli»), `h` the height of the row of blocks.
local function stat(value, label, w, sub, h)
    local CenterContainer = require("ui/widget/container/centercontainer")
    local VerticalGroup = require("ui/widget/verticalgroup")
    local VerticalSpan = require("ui/widget/verticalspan")
    local vg = VerticalGroup:new{ align = "center",
        -- D98: the big number in the sans (as the Home), the label in grey capitals
        W.text(value, nil, { face = UI.face(W.T.FONT_SIZE.number), bold = true, max_width = w }),
        VerticalSpan:new{ width = W.px(6) },
        W.capsText(label, W.T.FONT_SIZE.label_small, { color = W.C.text2, max_width = w }) }
    if sub or (h or 0) > W.px(Insights.STAT_H) then
        -- the blocks without a line keep its room, so the three numbers stay on one line
        local line = W.text(sub or " ", 13, { color = W.C.text2, max_width = w - W.px(8) })
        table.insert(vg, VerticalSpan:new{ width = W.px(4) })
        table.insert(vg, sub and line or VerticalSpan:new{ width = line:getSize().h })
    end
    return CenterContainer:new{ dimen = Geom:new{ w = w, h = h or W.px(Insights.STAT_H) }, vg }
end

local function plural(n, one, many) return n .. " " .. (n == 1 and one or many) end

function Insights:build()
    local BottomContainer = require("ui/widget/container/bottomcontainer")
    local FrameContainer = require("ui/widget/container/framecontainer")
    local HorizontalGroup = require("ui/widget/horizontalgroup")
    local HorizontalSpan = require("ui/widget/horizontalspan")
    local LeftContainer = require("ui/widget/container/leftcontainer")
    local LineWidget = require("ui/widget/linewidget")
    local OverlapGroup = require("ui/widget/overlapgroup")
    local TopContainer = require("ui/widget/container/topcontainer")
    local VerticalGroup = require("ui/widget/verticalgroup")
    local VerticalSpan = require("ui/widget/verticalspan")
    local Nav = require("librimela/standalone/nav")

    local sw, sh = self.dimen.w, self.dimen.h
    local m = W.px(Insights.MARGIN)
    local w = sw - 2 * m
    local nav_h = W.px(W.NAV_H)
    local used = 0
    local content = VerticalGroup:new{ align = "left" }
    local function add(widget, h) table.insert(content, widget); used = used + h end

    add(VerticalSpan:new{ width = W.px(6) }, W.px(6))
    add(W.screenStatusBar(w, self.plugin, { below_free = false }), W.px(30)) -- «‹ Statistiche» under it

    -- header: "‹ Lettura" goes back to the tab it was opened from (Home or Altro)
    -- D98: the screen head, «‹ Statistiche» (S-07) and «OBIETTIVI ›» at the right
    local th = W.px(W.LARGE_TITLE_H)
    local goals_label = W.capsText("Obiettivi ›", W.T.FONT_SIZE.label)
    local goals = UI.Tap:new{ name = "goals", callback = function() self:showGoals() end,
        require("ui/widget/container/centercontainer"):new{ dimen = Geom:new{ w = goals_label:getSize().w + W.px(16),
            h = W.px(W.LARGE_HEAD_H) - W.px(2) }, goals_label } } -- L-1: as tall as the lower title row
    add(W.screenHead("Statistiche", w, { right = goals, back = function() self:goBack() end, back_name = "back" }), th)

    local d = self.data
    local avail = sh - nav_h - W.px(10)
    if not d or not d.summary then
        add(VerticalSpan:new{ width = W.px(30) }, W.px(30))
        local TextBoxWidget = require("ui/widget/textboxwidget")
        add(TextBoxWidget:new{ width = w, face = UI.face(16), fgcolor = W.hex(W.C.text2),
            text = "Nessuna statistica di lettura disponibile.\n\n"
                .. "Il tempo di lettura viene registrato dal plugin Statistiche di KOReader "
                .. "(Strumenti > Statistiche di lettura). Apri un libro e leggi qualche pagina: "
                .. "i dati compariranno qui." }, W.px(160))
    else
        local s = d.summary
        -- three numbers
        local cw = math.floor(w / 3)
        local goal_min = tonumber(Settings.read("home_daily_goal_min")) or 0
        local today_label = goal_min > 0 and ("oggi · obiettivo " .. goal_min .. " min") or "oggi"
        local streak_label = (s.streak == 1 and "giorno di fila" or "giorni di fila")
            .. ((s.best_streak or 0) > s.streak and (" · record " .. s.best_streak) or "")
        -- L-4 (4.16.0, UX interview 18/12/2026): the pages (chapters of a series) under the minutes
        local today_sub, week_sub = Data.amountText(d.today_read), Data.amountText(d.week_read)
        local stat_h = (today_sub or week_sub) and W.px(Insights.STAT_SUB_H) or W.px(Insights.STAT_H)
        add(HorizontalGroup:new{ align = "center",
            UI.Tap:new{ name = "goal:daily", callback = function() self:chooseGoal("daily") end,
                stat(Data.formatDuration(s.today_secs), today_label, cw, today_sub, stat_h) },
            stat(Data.formatDuration(s.week_secs), "ultimi 7 giorni", cw, week_sub, stat_h),
            stat(tostring(s.streak), streak_label, w - 2 * cw, nil, stat_h) }, stat_h)
        add(VerticalSpan:new{ width = W.px(14) }, W.px(14))
        add(LineWidget:new{ background = W.hex(W.C.rule), dimen = Geom:new{ w = w, h = W.px(1) } }, W.px(1))

        -- last 7 days
        add(W.sectionTitle("Ultimi 7 giorni", w), W.px(46))
        local bars_h = W.px(150)
        add(W.barChart(s.week, w, bars_h, function(day) self:showDay(day) end), bars_h)
        add(VerticalSpan:new{ width = W.px(8) }, W.px(8))

        -- calendar (left) and the books read most in the last 7 days (right)
        add(W.sectionTitle("Calendario", w), W.px(46))
        local totals_h, legend_h = W.px(16) + W.px(56), W.px(30)
        local letters_w, side_gap = W.px(24), W.px(28)
        local today = s.week[#s.week] and s.week[#s.week].day
        -- 4.10.16: in landscape the room left can be tiny or negative: the calendar
        -- keeps a readable size and the screen scrolls (below)
        local grid_max_h = math.max(W.px(96), math.min(W.px(160), avail - used - totals_h - legend_h))
        -- 16/12/2026: alone, the calendar takes the whole width (half a year); with
        -- «Più letti» at its side, the last 12 weeks
        local has_top = d.top and #d.top > 0
        local heat = has_top and Data.heatTail(s.heat, 12) or s.heat
        local grid, c, gap = W.heatmap(heat, (has_top and math.floor(w * 0.56) or w) - letters_w, grid_max_h,
            Data.heatLevel, today)
        local gsize = grid:getSize()
        local letters = VerticalGroup:new{ align = "left" }
        for r = 1, 7 do
            if r > 1 then table.insert(letters, VerticalSpan:new{ width = W.px(4) }) end
            table.insert(letters, LeftContainer:new{ dimen = Geom:new{ w = letters_w, h = c },
                W.text((r % 2 == 1) and Data.WEEKDAY_LETTERS[r] or "", 12, { color = W.C.text2 }) })
        end
        local cal = VerticalGroup:new{ align = "left",
            HorizontalGroup:new{ align = "top", letters, UI.Tap:new{ name = "calendar",
                callback = function(ges)
                    local pos, gd = ges and ges.pos, grid.dimen
                    if not (pos and gd and gd.x) then return end
                    local cell = Data.heatCellAt(heat, pos.x - gd.x, pos.y - gd.y, c, gap)
                    if cell then self:showDay(cell.day) end
                end, grid } },
            LeftContainer:new{ dimen = Geom:new{ w = letters_w + gsize.w, h = legend_h },
                HorizontalGroup:new{ align = "center", HorizontalSpan:new{ width = letters_w }, W.heatLegend(W.px(12)) } } }
        local block = HorizontalGroup:new{ align = "top", cal }
        local side_w = w - letters_w - gsize.w - side_gap
        if has_top and side_w >= W.px(150) then
            local row_h = W.px(46)
            -- L-4: the time of each title and what was read of it (was «Più letti», author · time)
            local side = VerticalGroup:new{ align = "left",
                W.text("Per titolo · ultimi 7 giorni ›", 13, { color = W.C.text2, max_width = side_w }),
                VerticalSpan:new{ width = W.px(10) } }
            local room = gsize.h + legend_h - W.px(30)
            for _, b in ipairs(d.top) do
                if room < row_h then break end
                room = room - row_h
                local amount = Data.amountText(b)
                local line2 = Data.formatDuration(b.secs) .. (amount and (" · " .. amount) or "")
                table.insert(side, LeftContainer:new{ dimen = Geom:new{ w = side_w, h = row_h },
                    VerticalGroup:new{ align = "left",
                        W.text(b.title ~= "" and b.title or "Senza titolo", 15, { bold = true, max_width = side_w }),
                        W.text(line2, 12, { color = W.C.text2, max_width = side_w }) } })
            end
            table.insert(block, HorizontalSpan:new{ width = side_gap })
            -- LM-114 (4.8): the whole list opens «Più letti»
            table.insert(block, UI.Tap:new{ name = "top:week", callback = function() self:openList("top", "week") end,
                side })
        end
        add(block, gsize.h + legend_h)
        add(VerticalSpan:new{ width = W.px(16) }, W.px(16))

        -- month / year / books finished this year (tap: yearly goal)
        local third = math.floor(w / 3)
        local function total(label, value, col_w)
            return LeftContainer:new{ dimen = Geom:new{ w = col_w, h = W.px(56) },
                VerticalGroup:new{ align = "left",
                    W.text(label, 13, { color = W.C.text2, max_width = col_w - W.px(10) }),
                    W.text(value, 18, { bold = true, max_width = col_w - W.px(10) }) } }
        end
        local goal_books = tonumber(Settings.read("home_yearly_goal_books")) or 0
        local fin = self.finished
        local fin_value = fin == nil and "—" or (goal_books > 0 and (fin .. " di " .. goal_books) or tostring(fin))
        -- LM-114/115 (4.8): month and year open «Più letti», «Finiti nel» the finished
        -- books (the yearly goal stays in Obiettivi, top right)
        add(HorizontalGroup:new{ align = "center",
            UI.Tap:new{ name = "top:month", callback = function() self:openList("top", "month") end,
                total("Questo mese · " .. plural(d.books_month or 0, "libro", "libri") .. " ›", Data.formatDuration(s.month_secs), third) },
            UI.Tap:new{ name = "top:year", callback = function() self:openList("top", "year") end,
                total("Quest'anno · " .. plural(d.books_year or 0, "libro", "libri") .. " ›", Data.formatDuration(s.year_secs), third) },
            UI.Tap:new{ name = "finished", callback = function() self:openList("finished") end,
                total((fin == 1 and "Finito nel " or "Finiti nel ") .. self.year .. " ›", fin_value, w - 2 * third) },
        }, W.px(56))
    end

    local bottom = W.navBar(sw, Nav.tabs(), Nav.parentTab("insights", "home"),
        function(id) Nav.go(self.plugin, id, self, "insights") end)

    -- 4.10.16 (group 4, item 1): in landscape the content went under the tab bar
    local body
    body, self.cropping_widget = W.scrollIfTaller(content, w, sh - nav_h, self)
    self[1] = FrameContainer:new{
        padding = 0, margin = 0, bordersize = 0, background = Blitbuffer.COLOR_WHITE,
        OverlapGroup:new{
            dimen = Geom:new{ w = sw, h = sh },
            FrameContainer:new{ padding = 0, padding_left = m, padding_right = m, margin = 0, bordersize = 0,
                TopContainer:new{ dimen = Geom:new{ w = w, h = sh }, body } },
            BottomContainer:new{ dimen = Geom:new{ w = sw, h = sh }, bottom },
        },
    }
end

--------------------------------------------------------------------------
-- Goals and days (D3)
--------------------------------------------------------------------------
Insights.GOALS = {
    daily = { key = "home_daily_goal_min", title = "Obiettivo giornaliero" },
    yearly = { key = "home_yearly_goal_books", title = "Libri all'anno" },
}

--- Short text of a goal value in the sheet's segmented choices.
function Insights.goalChoice(kind, v)
    if not v or v == 0 then return "Nessuno" end
    return kind == "daily" and (v .. " min") or tostring(v)
end

--- Goals sheet (D4.8): the LibriMela bottom sheet with both goals as segmented
-- choices (was KOReader's ButtonDialog). A choice is saved at once and shown
-- selected; the screen underneath is rebuilt when the sheet closes.
function Insights:showGoals()
    local Sheet = require("librimela/sheet")
    local changed = false
    UIManager:show(Sheet:new{
        title = "Obiettivi",
        name = "librimela_goals",
        build = function(sheet, w)
            local VerticalGroup = require("ui/widget/verticalgroup")
            local VerticalSpan = require("ui/widget/verticalspan")
            local vg = VerticalGroup:new{ align = "left" }
            for _, kind in ipairs({ "daily", "yearly" }) do
                local g = Insights.GOALS[kind]
                local cur = tonumber(Settings.read(g.key)) or 0
                local items = {}
                for _, v in ipairs(kind == "daily" and Data.DAILY_GOALS or Data.YEARLY_GOALS) do
                    table.insert(items, {
                        text = Insights.goalChoice(kind, v), selected = v == cur,
                        name = "goal:" .. kind .. ":" .. v,
                        callback = function()
                            Settings.save(g.key, v)
                            Settings.flush()
                            changed = true
                            sheet:rebuild()
                        end,
                    })
                end
                table.insert(vg, Sheet.section(g.title .. " · " .. Data.goalLabel(kind, cur), w))
                table.insert(vg, Sheet.choices{ width = w, items = items, max = kind == "daily" and 4 or 6 })
                table.insert(vg, VerticalSpan:new{ width = UI.px(16) })
            end
            return vg
        end,
        on_close = function()
            if changed and self._shown then self:refresh() end
        end,
    })
end

--- A tap on one goal (today's minutes, books of the year) opens the same sheet.
function Insights:chooseGoal() self:showGoals() end

--- Text of one day: date, minutes, pages, books with their minutes.
function Insights.dayText(day, detail)
    local lines = { Data.dayLabel(day) or day }
    if not detail or (detail.secs or 0) <= 0 then
        table.insert(lines, "")
        table.insert(lines, "Nessuna lettura registrata.")
        return table.concat(lines, "\n")
    end
    local function dur(secs) return secs < 30 and "meno di 1 min" or Data.formatDuration(secs) end
    table.insert(lines, dur(detail.secs)
        .. (detail.pages > 0 and (" · " .. plural(detail.pages, "pagina", "pagine")) or ""))
    table.insert(lines, "")
    for _, b in ipairs(detail.books) do
        table.insert(lines, "• " .. (b.title ~= "" and b.title or "Senza titolo") .. " — " .. dur(b.secs))
    end
    return table.concat(lines, "\n")
end

function Insights:showDay(day)
    local InfoMessage = require("ui/widget/infomessage")
    UIManager:show(InfoMessage:new{ text = Insights.dayText(day, Data.dayDetail(day)), show_icon = false })
end

--- «Più letti» (mode "top", with a period) or «Finiti nel» (mode "finished").
function Insights:openList(mode, period)
    UIManager:close(self)
    require("librimela/standalone/booklist").show(self.plugin, mode, period)
end

--- 4.10.16 (group 4, item 2, LM-ui A4): the tab Lettura was opened from (Altro or
-- the Home); «‹» and Back go there, as Cronologia goes back to Altro.
function Insights.backTab()
    return require("librimela/standalone/nav").parentTab("insights", "home") == "more" and "more" or "home"
end

function Insights:goBack()
    local Glue = require("librimela/standalone/glue")
    local tab = Insights.backTab()
    require("librimela/standalone/router").go(tab)
    UIManager:close(self)
    Glue.openScreen(self.plugin, tab)
end

--------------------------------------------------------------------------
-- Life cycle
--------------------------------------------------------------------------
function Insights:refresh()
    self:loadData()
    local off = UI.releaseScroller(self.cropping_widget) -- 4.10.17: canvas freed, place kept
    self.cropping_widget = nil
    self:free()
    self:build()
    UI.restoreScroll(self.cropping_widget, off)
    UI.refresh(self, "ui")
end

function Insights:onShow()
    UI.refresh(self, "flashui")
    return true
end

function Insights:onShowingReader()
    require("librimela/standalone/router").markReturn("home")
    UIManager:close(self)
end

function Insights:onCloseWidget()
    self._shown = false
    self:free()
end

function Insights:onClose()
    self:goBack()
    return true
end

function Insights:onResume()
    if self._shown then self:refresh() end
end

function Insights.open(plugin)
    local ok, scr = pcall(Insights.new, Insights, { plugin = plugin })
    if not ok then
        logger.warn("LibriMela: Lettura failed", scr)
        local InfoMessage = require("ui/widget/infomessage")
        UIManager:show(InfoMessage:new{ text = "Le statistiche di LibriMela non si sono aperte.\n\n" .. tostring(scr) })
        return nil
    end
    scr._shown = true
    UIManager:show(scr)
    return scr
end

return Insights
