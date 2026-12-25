--[[
LibriMela 4 - data of the interface (librimela/standalone/data.lua): goals, finished books, the
labels of the days and the heat map.
--]]
local Data = require("librimela/standalone/data/base")
local req = Data._req
local registry = Data._registry
local withStats = Data._withStats
local parseDay = Data._parseDay

Data.DAILY_GOALS = { 0, 5, 10, 15, 20, 30, 45, 60 }   -- minutes (setting home_daily_goal_min)
Data.YEARLY_GOALS = { 0, 6, 12, 24, 36, 52 }         -- books (setting home_yearly_goal_books)

--- Text of a goal choice.
function Data.goalLabel(kind, v)
    if kind == "daily" then
        return v == 0 and "Nessun obiettivo (solo i minuti di oggi)" or (v .. " minuti al giorno")
    end
    return v == 0 and "Nessun obiettivo (solo i libri finiti)" or (v .. " libri all'anno")
end

-- 4.10.21 (review LM-core B10): one table of month names, booklist_model's
Data.MONTHS = require("librimela/standalone/booklist_model").MONTHS
Data.WEEKDAYS = { "lunedì", "martedì", "mercoledì", "giovedì", "venerdì", "sabato", "domenica" }

local function splitDay(day)
    if not parseDay(day) then return nil end
    local y, m, d = tostring(day):match("^(%d+)-(%d+)-(%d+)$")
    y, m, d = tonumber(y), tonumber(m), tonumber(d)
    if m < 1 or m > 12 or d < 1 or d > 31 then return nil end
    return y, m, d
end

--- "2026-12-05" -> "sabato 5 dicembre 2026" (nil for an invalid day).
function Data.dayLabel(day)
    local y, m, d = splitDay(day)
    if not y then return nil end
    return string.format("%s %d %s %d", Data.WEEKDAYS[Data.weekday(day)], d, Data.MONTHS[m], y)
end

--- Books finished in `year` and their titles, newest first: entries = { { status,
-- modified = "YYYY-MM-DD", title } } (KOReader writes summary.modified when the status
-- changes). 4.10.21 (review LM-core B10): the «Finiti» list's own filter, so the
-- Statistics number and the list agree.
function Data.countFinished(entries, year)
    local list = require("librimela/standalone/booklist_model").finishedList(entries, year)
    local titles = {}
    for i, e in ipairs(list) do titles[i] = e.title end
    return #list, titles
end

Data.FINISHED_MAX = 2000 -- history entries looked at (sidecars are small, but on E-Ink time counts)

--- Status entries of the books in KOReader's history (sidecar summary, read only).
function Data.historyStatuses()
    local RH, DS = req("readhistory"), req("docsettings")
    local out = {}
    if not (RH and type(RH.hist) == "table" and DS) then return out end
    -- KOReader keeps the status of each book for the session: only the sidecars of the
    -- finished ones are opened again
    local BookList = req("ui/widget/booklist")
    local status = BookList and type(BookList.getBookStatus) == "function" and BookList.getBookStatus or nil
    local function maybeFinished(fp)
        if not status then return true end
        local ok, st = pcall(status, fp)
        return not ok or st == "complete"
    end
    -- chapters of a provider are not books (as Data.recordClosedBook)
    local okR, R = pcall(registry)
    local owns = okR and R and type(R.owns) == "function" and R.owns or nil
    for i, item in ipairs(RH.hist) do
        if i > Data.FINISHED_MAX then break end
        local fp = type(item) == "table" and item.file
        if type(fp) == "string" and not Data.isExt(fp) and maybeFinished(fp) and not (owns and owns(fp))
                and DS:hasSidecarFile(fp) then
            local ok, ds = pcall(DS.open, DS, fp)
            local summary = ok and ds and ds:readSetting("summary")
            if type(summary) == "table" and summary.status == "complete" then
                local props = ds:readSetting("doc_props")
                local title = type(props) == "table" and props.title ~= "" and props.title or nil
                local md5 = ds:readSetting("partial_md5_checksum")
                table.insert(out, { file = fp, status = summary.status, modified = summary.modified,
                    title = title or Data.fileTitle(fp), md5 = type(md5) == "string" and md5 ~= "" and md5 or nil })
            end
        end
    end
    return out
end

--- Finished books log (D4.10): settings/librimela_finished.lua, { books =
-- { [file] = { date = "YYYY-MM-DD", title } } }. Written only when a book is
-- closed in the reader with KOReader's status "complete" (date = the day
-- KOReader wrote in summary.modified, else today) and cleared when it is
-- closed with another status. A book stays counted after it leaves the
-- history. Books finished before this log existed are counted only while
-- they are in the history (nothing is reconstructed).
Data.FINISHED_FILE = "librimela_finished.lua"

--- 4.10.4: a book keeps its identity when it is renamed or moved: KOReader's
-- partial MD5 (`partial_md5_checksum` in the sidecar, the same value the
-- statistics use) is stored with the entry. Pure: the key of `log` for this
-- book, by path first, then by md5 (the book renamed or moved since).
function Data.finishedKey(log, fp, md5)
    if log[fp] then return fp end
    if type(md5) ~= "string" or md5 == "" then return nil end
    for k, e in pairs(log) do
        if type(e) == "table" and e.md5 == md5 then return k end
    end
    return nil
end

--- Pure: update `log` for a book closed with `summary`. Returns true if changed.
-- A book found under its old path (same md5) moves to the new one, date kept.
function Data.noteStatus(log, fp, summary, title, today, md5)
    if type(log) ~= "table" or type(fp) ~= "string" then return false end
    if type(md5) ~= "string" or md5 == "" then md5 = nil end
    local st = type(summary) == "table" and summary.status or nil
    local key = Data.finishedKey(log, fp, md5)
    if st == "complete" then
        if key then
            local e, changed = log[key], false
            if key ~= fp then log[key], log[fp], changed = nil, e, true end
            if md5 and e.md5 ~= md5 then e.md5, changed = md5, true end
            return changed
        end
        local d = type(summary.modified) == "string" and summary.modified:match("^%d%d%d%d%-%d%d%-%d%d") or today
        log[fp] = { date = d, title = title, md5 = md5 }
        return true
    elseif key then
        log[key] = nil
        return true
    end
    return false
end

local function finishedStore()
    local DataStorage, LuaSettings = req("datastorage"), req("luasettings")
    if not (DataStorage and LuaSettings) then return nil end
    local path = DataStorage:getSettingsDir() .. "/" .. Data.FINISHED_FILE
    -- 4.10.7 (S-12): an unreadable file is copied aside before it is written again
    local S = req("librimela/settings")
    if S and type(S.openSafe) == "function" then return (S.openSafe(path)) end
    return LuaSettings:open(path)
end

--- Reader closing a book (main.lua onCloseDocument): note its status.
-- `md5` = the book's partial_md5_checksum (identity across renames and moves).
function Data.recordClosedBook(fp, summary, title, md5)
    if type(fp) ~= "string" or Data.isExt(fp) then return false end
    local okR, R = pcall(registry)
    if okR and R and R.owns and R.owns(fp) then return false end -- chapters of a provider are not books
    local store = finishedStore()
    if not store then return false end
    local log = store:readSetting("books") or {}
    if Data.noteStatus(log, fp, summary, title, os.date("%Y-%m-%d"), md5) then
        store:saveSetting("books", log)
        store:flush()
        return true
    end
    return false
end

--- Pure: finished entries from the log, then the history ones not in the log.
-- 4.10.4: a history book is the same as a log entry by path, by md5, or (log
-- entries written before 4.10.4, without md5) when the logged file is gone and
-- title and finishing day are the same: a book renamed or moved counts once.
-- `exists(file)` (optional) says whether a logged file is still there.
function Data.mergeFinished(log, history, exists)
    local out, seen, seen_md5, gone = {}, {}, {}, {}
    for fp, e in pairs(log or {}) do
        if type(e) == "table" then
            table.insert(out, { file = fp, status = "complete", modified = e.date, title = e.title, md5 = e.md5 })
            seen[fp] = true
            if e.md5 then seen_md5[e.md5] = true
            elseif exists and not exists(fp) and e.title and e.date then
                gone[e.title .. "\n" .. e.date] = true
            end
        end
    end
    for _, e in ipairs(history or {}) do
        local day = type(e.modified) == "string" and e.modified:match("^%d%d%d%d%-%d%d%-%d%d") or nil
        local same = (e.file and seen[e.file]) or (e.md5 and seen_md5[e.md5])
            or (e.title and day and gone[e.title .. "\n" .. day])
        if not same then table.insert(out, e) end
    end
    return out
end

--- Everything Data.countFinished needs: log + history (read only).
function Data.finishedEntries()
    local store = finishedStore()
    local log = store and store:readSetting("books") or {}
    return Data.mergeFinished(log, Data.historyStatuses(), Data._fileExists)
end

--- Statuses kept out of "Continua a leggere": finished and set aside (KOReader's
-- "abandoned", shown as «Abbandonato»).
Data.NOT_CONTINUING = { complete = true, abandoned = true }

--- "Continua a leggere": the first n entries that are neither finished nor set
-- aside; second value: the others, in order. 4.10.17 (D87): a book
-- marked «Da leggere» (status "new") is in neither: it is on the «Da leggere» shelf
-- (its entry stays in KOReader's history).
function Data.continueSplit(entries, n, status_of)
    status_of = status_of or Data.status
    local cont, rest = {}, {}
    for _, fp in ipairs(entries or {}) do
        local st = status_of(fp)
        if st ~= "new" then
            if #cont < n and not Data.NOT_CONTINUING[st] then
                table.insert(cont, fp)
            else
                table.insert(rest, fp)
            end
        end
    end
    return cont, rest
end

--- 16/12/2026: the calendar keeps half a year; with «Più letti» at its side the
-- screen shows the last 12 weeks, alone it fills the width with all of them.
Data.HEAT_WEEKS_MAX = 26
--- Pure: the last n weeks of a calendar (the same table when it has no more).
function Data.heatTail(heat, n)
    if type(heat) ~= "table" or type(heat.cells) ~= "table" then return heat end
    local weeks = heat.weeks or #heat.cells
    if weeks <= n then return heat end
    local cells = {}
    for c = weeks - n + 1, weeks do table.insert(cells, heat.cells[c]) end
    return { weeks = n, cells = cells }
end

--- Calendar cell under (x, y), relative to the grid's top-left corner, or nil.
function Data.heatCellAt(heat, x, y, c, gap)
    if x < 0 or y < 0 or c <= 0 then return nil end
    local col, row = math.floor(x / (c + gap)) + 1, math.floor(y / (c + gap)) + 1
    if x - (col - 1) * (c + gap) >= c or y - (row - 1) * (c + gap) >= c then return nil end -- in a gap
    if row > 7 or not heat.cells[col] then return nil end
    return heat.cells[col][row] or nil
end

--- One day of reading: { secs, pages, books = { { title, secs } } } or nil.
function Data.dayDetail(day)
    local y, m, d = splitDay(day)
    if not y then return nil end
    local res = withStats(function(conn)
        local from = os.time{ year = y, month = m, day = d, hour = 0 }
        local to = os.time{ year = y, month = m, day = d + 1, hour = 0 }
        local out = { secs = 0, pages = 0, books = {} }
        local r = conn:exec(string.format([[
            SELECT p.id_book, b.md5, b.title, sum(p.duration) AS s, count(DISTINCT p.page) FROM page_stat_data p
            JOIN book b ON b.id = p.id_book WHERE p.start_time >= %d AND p.start_time < %d
            GROUP BY p.id_book ORDER BY s DESC;]], from, to))
        local rows = {}
        if r and r[1] then
            for i = 1, #r[1] do
                table.insert(rows, { id = r[1][i], md5 = r[2][i] and tostring(r[2][i]) or nil,
                    title = tostring(r[3][i] or ""), secs = tonumber(r[4][i]) or 0, pages = tonumber(r[5][i]) or 0 })
            end
        end
        for _, e in ipairs(Data.mergeBooks(rows, Data.statsAliases(nil, conn))) do
            out.secs = out.secs + e.secs
            out.pages = out.pages + e.pages
            table.insert(out.books, { title = e.title, secs = e.secs })
        end
        return out
    end)
    return res
end
