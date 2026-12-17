--[[
LibriMela 4.8 - pure part of the «Più letti» and «Finiti» screens (LM-114/115):
periods, the finished books of a year, labels and pages. No KOReader module.
--]]
local BM = {}

BM.MODES = { "top", "finished" }
BM.PERIODS = { "week", "month", "year", "all" }
BM.PERIOD_LABELS = { week = "7 giorni", month = "Questo mese", year = "Quest'anno", all = "Sempre" }
BM.PERIOD_TEXT = { week = "negli ultimi 7 giorni", month = "questo mese",
    year = "quest'anno", all = "da quando ci sono le statistiche" }
BM.MONTHS = { "gennaio", "febbraio", "marzo", "aprile", "maggio", "giugno", "luglio",
    "agosto", "settembre", "ottobre", "novembre", "dicembre" }

function BM.validMode(m)
    for _, v in ipairs(BM.MODES) do if v == m then return m end end
    return "top"
end

function BM.validPeriod(p)
    return BM.PERIOD_LABELS[p] and p or "month"
end

local function midnight(t, days_back)
    local d = os.date("*t", t)
    return os.time{ year = d.year, month = d.month, day = d.day - (days_back or 0), hour = 0, min = 0, sec = 0 }
end

--- First second of a period (unix time); "all" = 0.
function BM.periodStart(period, now)
    now = now or os.time()
    if period == "week" then return midnight(now, 6) end
    if period == "month" then
        local d = os.date("*t", now)
        return os.time{ year = d.year, month = d.month, day = 1, hour = 0, min = 0, sec = 0 }
    end
    if period == "year" then
        return os.time{ year = tonumber(os.date("%Y", now)), month = 1, day = 1, hour = 0, min = 0, sec = 0 }
    end
    return 0
end

--- "2 h 05 min · 120 pagine" (pages only when known); L-4 (4.16.0): a series of
-- chapters (merged entry with `md5s`, one per chapter) «· 3 capitoli» instead.
function BM.topLine(e, format_duration)
    local secs = tonumber(e and e.secs) or 0
    local parts = { (secs > 0 and secs < 30) and "meno di 1 min" or format_duration(secs) }
    local c = e and e.series and type(e.md5s) == "table" and #e.md5s or 0
    local p = tonumber(e and e.pages) or 0
    if c > 0 then
        table.insert(parts, c == 1 and "1 capitolo" or (c .. " capitoli"))
    elseif p > 0 then
        table.insert(parts, p == 1 and "1 pagina" or (p .. " pagine"))
    end
    return table.concat(parts, " · ")
end

--- "2026-12-05" -> "Finito il 5 dicembre"; nil for a malformed date.
function BM.finishedLabel(date)
    local _, m, d = tostring(date or ""):match("^(%d%d%d%d)-(%d%d)-(%d%d)")
    m, d = tonumber(m), tonumber(d)
    if not (m and d and BM.MONTHS[m]) then return nil end
    return "Finito il " .. d .. " " .. BM.MONTHS[m]
end

--- Finished books of `year` (entries of Data.finishedEntries), the last finished first.
function BM.finishedList(entries, year)
    local prefix = tostring(year) .. "-"
    local out = {}
    for _, e in ipairs(entries or {}) do
        if e.status == "complete" and type(e.modified) == "string" and e.modified:sub(1, #prefix) == prefix then
            table.insert(out, e)
        end
    end
    table.sort(out, function(a, b)
        if a.modified ~= b.modified then return a.modified > b.modified end
        return tostring(a.title or a.file or "") < tostring(b.title or b.file or "")
    end)
    return out
end

--- Years with finished books, newest first, always with `current`; at most `max`.
function BM.finishedYears(entries, current, max)
    local seen, years = { [current] = true }, { current }
    for _, e in ipairs(entries or {}) do
        local y = e.status == "complete" and type(e.modified) == "string" and tonumber(e.modified:match("^(%d%d%d%d)-"))
        if y and not seen[y] then seen[y] = true; table.insert(years, y) end
    end
    table.sort(years, function(a, b) return a > b end)
    max = max or 4
    while #years > max do table.remove(years) end
    return years
end

--- Rows per page (at least 1) and number of pages (at least 1).
function BM.perPage(avail, row_h)
    if not (row_h and row_h > 0) then return 1 end
    return math.max(1, math.floor((avail or 0) / row_h))
end

function BM.pageCount(n, per)
    return math.max(1, math.ceil((n or 0) / math.max(1, per or 1)))
end

--- Items of page `page` (1-based), each with its rank in the whole list.
function BM.slice(list, per, page)
    local out = {}
    local first = (page - 1) * per + 1
    for i = first, math.min(#(list or {}), first + per - 1) do
        table.insert(out, { item = list[i], rank = i })
    end
    return out
end

--- Title of the screen.
function BM.title(mode, year)
    if mode == "finished" then return "Finiti nel " .. tostring(year) end
    return "Più letti"
end

--- "3 libri" / "1 libro" / "Nessun libro".
function BM.countLabel(n)
    if (n or 0) == 0 then return "Nessun libro" end
    return n == 1 and "1 libro" or (n .. " libri")
end

return BM
