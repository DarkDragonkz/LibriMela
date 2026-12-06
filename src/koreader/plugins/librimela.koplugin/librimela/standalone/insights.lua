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
    local sw, sh = Screen:getWidth(), Screen:getHeight()
    self.dimen = Geom:new{ x = 0, y = 0, w = sw, h = sh }
    if Device:hasKeys() then
        self.key_events = { Close = { { Device.input.group.Back } } }
    end
    self.data = Data.readingInsights()
    self:build()
end

--- One "big number over a label" block.
local function stat(value, label, w)
    local CenterContainer = require("ui/widget/container/centercontainer")
    local VerticalGroup = require("ui/widget/verticalgroup")
    local VerticalSpan = require("ui/widget/verticalspan")
    return CenterContainer:new{ dimen = Geom:new{ w = w, h = W.px(84) },
        VerticalGroup:new{ align = "center",
            W.text(value, nil, { face = W.serifFace(32, true), bold = true, max_width = w }),
            VerticalSpan:new{ width = W.px(4) },
            W.text(label, 13, { color = W.C.text2, max_width = w }) } }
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
    add(W.screenStatusBar(w, self.plugin), W.px(30))

    -- header: "‹ Lettura" goes back to the Home
    local th = W.px(72)
    add(UI.Tap:new{ name = "back", callback = function() self:goHome() end,
        LeftContainer:new{ dimen = Geom:new{ w = w, h = th },
            HorizontalGroup:new{ align = "center",
                W.text("‹", nil, { face = W.serifFace(40, true), color = W.C.text2 }),
                HorizontalSpan:new{ width = W.px(12) },
                W.text("Lettura", nil, { face = W.serifFace(40, true), bold = true }) } } }, th)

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
        add(HorizontalGroup:new{ align = "center",
            stat(Data.formatDuration(s.today_secs), today_label, cw),
            stat(Data.formatDuration(s.week_secs), "ultimi 7 giorni", cw),
            stat(tostring(s.streak), streak_label, w - 2 * cw) }, W.px(84))
        add(VerticalSpan:new{ width = W.px(14) }, W.px(14))
        add(LineWidget:new{ background = W.hex(W.C.rule), dimen = Geom:new{ w = w, h = W.px(1) } }, W.px(1))

        -- last 7 days
        add(W.sectionTitle("Ultimi 7 giorni", w), W.px(46))
        local bars_h = W.px(150)
        add(W.barChart(s.week, w, bars_h), bars_h)
        add(VerticalSpan:new{ width = W.px(8) }, W.px(8))

        -- calendar (left) and the books read most in the last 7 days (right)
        add(W.sectionTitle("Calendario", w), W.px(46))
        local totals_h, legend_h = W.px(16) + W.px(56), W.px(30)
        local letters_w, side_gap = W.px(24), W.px(28)
        local today = s.week[#s.week] and s.week[#s.week].day
        local grid_max_h = math.min(W.px(160), avail - used - totals_h - legend_h)
        local grid, c = W.heatmap(s.heat, math.floor(w * 0.56) - letters_w, grid_max_h, Data.heatLevel, today)
        local gsize = grid:getSize()
        local letters = VerticalGroup:new{ align = "left" }
        for r = 1, 7 do
            if r > 1 then table.insert(letters, VerticalSpan:new{ width = W.px(4) }) end
            table.insert(letters, LeftContainer:new{ dimen = Geom:new{ w = letters_w, h = c },
                W.text((r % 2 == 1) and Data.WEEKDAY_LETTERS[r] or "", 12, { color = W.C.text2 }) })
        end
        local cal = VerticalGroup:new{ align = "left",
            HorizontalGroup:new{ align = "top", letters, grid },
            LeftContainer:new{ dimen = Geom:new{ w = letters_w + gsize.w, h = legend_h },
                HorizontalGroup:new{ align = "center", HorizontalSpan:new{ width = letters_w }, W.heatLegend(W.px(12)) } } }
        local block = HorizontalGroup:new{ align = "top", cal }
        local side_w = w - letters_w - gsize.w - side_gap
        if d.top and #d.top > 0 and side_w >= W.px(150) then
            local row_h = W.px(46)
            local side = VerticalGroup:new{ align = "left",
                W.text("Più letti · ultimi 7 giorni", 13, { color = W.C.text2, max_width = side_w }),
                VerticalSpan:new{ width = W.px(10) } }
            local room = gsize.h + legend_h - W.px(30)
            for _, b in ipairs(d.top) do
                if room < row_h then break end
                room = room - row_h
                local who = (b.authors and b.authors ~= "" and b.authors ~= "N/A") and (b.authors:gsub("%c+", ", ")) or nil
                local line2 = (who and (who .. " · ") or "") .. Data.formatDuration(b.secs)
                table.insert(side, LeftContainer:new{ dimen = Geom:new{ w = side_w, h = row_h },
                    VerticalGroup:new{ align = "left",
                        W.text(b.title ~= "" and b.title or "Senza titolo", 15, { bold = true, max_width = side_w }),
                        W.text(line2, 12, { color = W.C.text2, max_width = side_w }) } })
            end
            table.insert(block, HorizontalSpan:new{ width = side_gap })
            table.insert(block, side)
        end
        add(block, gsize.h + legend_h)
        add(VerticalSpan:new{ width = W.px(16) }, W.px(16))

        -- month / year
        local half = math.floor(w / 2)
        local function total(label, secs, books)
            return LeftContainer:new{ dimen = Geom:new{ w = half, h = W.px(56) },
                VerticalGroup:new{ align = "left",
                    W.text(label, 13, { color = W.C.text2, max_width = half - W.px(10) }),
                    W.text(Data.formatDuration(secs) .. " · " .. plural(books or 0, "libro", "libri"), 18,
                        { bold = true, max_width = half - W.px(10) }) } }
        end
        add(HorizontalGroup:new{ align = "center",
            total("Questo mese · " .. plural(s.month_days or 0, "giorno", "giorni") .. " di lettura", s.month_secs, d.books_month),
            total("Quest'anno", s.year_secs, d.books_year) }, W.px(56))
    end

    local bottom = W.navBar(sw, Nav.tabs(), "home",
        function(id) Nav.go(self.plugin, id, self, "insights") end)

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

function Insights:goHome()
    local Glue = require("librimela/standalone/glue")
    require("librimela/standalone/router").go("home")
    UIManager:close(self)
    Glue.openScreen(self.plugin, "home")
end

--------------------------------------------------------------------------
-- Life cycle
--------------------------------------------------------------------------
function Insights:refresh()
    self.data = Data.readingInsights()
    self:free()
    self:build()
    UIManager:setDirty(self, "ui", self.dimen)
end

function Insights:onShow()
    UIManager:setDirty(self, "flashui", self.dimen)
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
    self:goHome()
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
