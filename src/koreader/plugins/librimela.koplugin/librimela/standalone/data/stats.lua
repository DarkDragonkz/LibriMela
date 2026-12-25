--[[
LibriMela 4 - data of the interface (librimela/standalone/data.lua): reading time, streak and
insights (statistics.sqlite3, read only).
--]]
local logger = require("logger")
local Data = require("librimela/standalone/data/base")
local req = Data._req
local fileExists = Data._fileExists
local registry = Data._registry
local providerCoverFile = Data._providerCoverFile

--- Consecutive days ending today (or yesterday, if nothing read yet today).
-- @param days  list of "YYYY-MM-DD" (any order, duplicates allowed)
-- @param today "YYYY-MM-DD"
-- @param day_before function(day) -> previous day string
function Data.streak(days, today, day_before)
    local set = {}
    for _, d in ipairs(days) do set[d] = true end
    local d = today
    if not set[d] then d = day_before(d) end
    local n = 0
    while set[d] do
        n = n + 1
        d = day_before(d)
    end
    return n
end

--- Local midnight of the day holding time `t` (default now). os.time() works
-- out the clock from the date fields, so a day of 23 or 25 hours (summer
-- time) still starts at 00:00, unlike "now - hours*3600 - min*60 - sec".
-- `days_back` (optional) moves the date first (6 = the 7-day window).
function Data.dayStart(t, days_back)
    local d = os.date("*t", t or os.time())
    return os.time{ year = d.year, month = d.month, day = d.day - (days_back or 0), hour = 0, min = 0, sec = 0 }
end

local function dayBefore(d)
    local y, m, dd = d:match("^(%d+)-(%d+)-(%d+)$")
    local t = os.time{ year = tonumber(y), month = tonumber(m), day = tonumber(dd), hour = 12 }
    return os.date("%Y-%m-%d", t - 86400)
end
Data._dayBefore = dayBefore

--- 4.10.6: runs fn(conn) on statistics.sqlite3 and closes the connection even when a
--- query fails. Returns fn's result, or nil when the database is missing or unreadable.
--- 4.10.13: opened read only ("ro", SQLITE_OPEN_READONLY of lua-ljsqlite3, as KOReader's
--- kindle/device.lua does for appreg.db): a write is refused by SQLite itself. Tried with
--- KOReader's ljsqlite3 on a WAL database, with and without the -wal/-shm files.
local function withStats(fn)
    local DataStorage = req("datastorage")
    if not DataStorage then return nil end
    local db = DataStorage:getSettingsDir() .. "/statistics.sqlite3"
    if not fileExists(db) then return nil end
    local SQ3 = req("lua-ljsqlite3/init")
    if not SQ3 then return nil end
    local conn
    local ok, res = pcall(function()
        conn = SQ3.open(db, "ro")
        return fn(conn)
    end)
    if conn then pcall(conn.close, conn) end
    if not ok then
        logger.warn("LibriMela: statistics not readable", res)
        return nil
    end
    return res
end
Data._withStats = withStats

-- What tells that the statistics changed: day, size and dates of the database and of its
-- -wal file. nil when it cannot be told, or when they were just written (the dates have
-- steps of up to two seconds: a second write could look the same).
local function statsSign()
    local DataStorage, lfs = req("datastorage"), req("libs/libkoreader-lfs")
    if not (DataStorage and lfs and type(lfs.attributes) == "function") then return nil end
    local db = DataStorage:getSettingsDir() .. "/statistics.sqlite3"
    local parts, now = { os.date("%Y-%m-%d") }, os.time()
    for _, path in ipairs({ db, db .. "-wal" }) do
        local ok, a = pcall(lfs.attributes, path)
        a = ok and type(a) == "table" and a or nil
        if not a and path == db then return nil end
        local t = a and tonumber(a.modification) or 0
        if a and (t == 0 or now - t < 3) then return nil end
        parts[#parts + 1] = a and (tostring(a.size) .. ":" .. t) or "-"
    end
    return table.concat(parts, "|")
end

--- { today_secs, streak } or nil if the statistics database is not there. The Home asks at
-- every drawing: read again only when the statistics changed.
function Data.readingStats()
    local sign = statsSign()
    if sign and Data._stats and Data._stats.sign == sign then return Data._stats.res end
    local res = withStats(function(conn)
        local start_today = Data.dayStart()
        local secs = conn:rowexec(string.format(
            "SELECT sum(duration) FROM page_stat_data WHERE start_time >= %d;", start_today))
        local days = {}
        local since = Data.dayStart(nil, 400)
        local rows = conn:exec(string.format(
            "SELECT DISTINCT date(start_time, 'unixepoch', 'localtime') FROM page_stat_data WHERE start_time >= %d;",
            since))
        if rows and rows[1] then
            for _, d in ipairs(rows[1]) do table.insert(days, tostring(d)) end
        end
        return { today_secs = tonumber(secs) or 0,
                 streak = Data.streak(days, os.date("%Y-%m-%d"), dayBefore) }
    end)
    Data._stats = sign and res and { sign = sign, res = res } or nil
    return res
end

--------------------------------------------------------------------------
-- Reading Insights (statistics.sqlite3 of KOReader's Statistics plugin, read only)
--------------------------------------------------------------------------

-- The md5 written in a book's sidecar (nil without it), kept for the session while the
-- sidecar has the same date and size: a tap on a day of the calendar opened again the
-- sidecar of every book of the history. At most Data.FINISHED_MAX books.
Data._md5_memo, Data._md5_count = {}, 0
local function sidecarMd5(DS, fp)
    local sidecar
    if type(DS.findSidecarFile) == "function" then sidecar = DS:findSidecarFile(fp)
    else sidecar = DS:hasSidecarFile(fp) end
    if not sidecar then return nil end
    local lfs = type(sidecar) == "string" and req("libs/libkoreader-lfs")
    local a = lfs and type(lfs.attributes) == "function" and lfs.attributes(sidecar)
    a = type(a) == "table" and a.modification and a or nil
    local m = Data._md5_memo[fp]
    if a and m and m.sidecar == sidecar and m.mtime == a.modification and m.size == a.size then return m.md5 end
    local ok, ds = pcall(DS.open, DS, fp)
    if not (ok and ds) then return nil end
    local md5 = ds:readSetting("partial_md5_checksum")
    md5 = type(md5) == "string" and md5 ~= "" and md5 or nil
    if a then
        if not m then
            if Data._md5_count >= Data.FINISHED_MAX then Data._md5_memo, Data._md5_count = {}, 0 end
            Data._md5_count = Data._md5_count + 1
        end
        Data._md5_memo[fp] = { sidecar = sidecar, mtime = a.modification, size = a.size, md5 = md5 }
    end
    return md5
end

--- Who a book of the statistics really is, for files of a content provider
-- (online chapters of Tascabile: file names are codes, one file per chapter).
-- Statistics keep the partial MD5 of each file (book.md5); KOReader writes the
-- same value in the file's sidecar (partial_md5_checksum). From the history:
-- { [md5] = { key = provider id/series/source, title = series, source } }.
-- Only files the provider owns and describes; nothing is computed or guessed.
-- With want_files, also { [md5] = { file, rank } } of every book of the history
-- (rank 1 = most recent), so a book of the statistics can be opened again.
function Data.scanHistory(want_files)
    local aliases, files = {}, {}
    local RH, DS = req("readhistory"), req("docsettings")
    if not (RH and type(RH.hist) == "table" and DS) then return aliases, files end
    local okR, R = pcall(registry)
    local prov = okR and R and R.hasProviders and R.hasProviders() and R or nil
    for i, item in ipairs(RH.hist) do
        if i > Data.FINISHED_MAX then break end
        local fp = type(item) == "table" and item.file
        if type(fp) == "string" and not Data.isExt(fp) then
            local p = prov and prov.owner(fp)
            local d = p and Data.describe(fp)
            local series = d and d.series
            if series or want_files then
                local md5 = sidecarMd5(DS, fp)
                if md5 then
                    if series then
                        aliases[md5] = { key = tostring(p.id) .. "\n" .. series .. "\n" .. (d.source or ""),
                            title = series, source = d.source, file = fp, chapter = d.chapter }
                    end
                    if want_files and not files[md5] then files[md5] = { file = fp, rank = i } end
                end
            end
        end
    end
    return aliases, files
end

--- LM-116 (4.8): aliases found in the history are kept in
-- settings/librimela_stats_aliases.lua, so the chapters of a series stay under
-- their series after they leave the history. statistics.sqlite3 is not touched.
Data.ALIASES_FILE = "librimela_stats_aliases.lua"

--- Pure: stored aliases plus the ones found now (a found one wins). Returns the
-- merged table and whether it differs from `stored`. 4.10.18 (review LM-core M9):
-- with `known` ({ [md5] = true }, the books of statistics.sqlite3), a stored alias
-- whose book is neither in the statistics nor in the history is dropped, so the file
-- does not grow for ever; without it (statistics not readable) nothing is dropped.
-- 4.10.20 (review of block A, problem 3): `keep` = { loaded = { [provider id] = true },
-- history = { [file] = true } }. An alias goes only when its provider is loaded now
-- (a provider that is off finds nothing in the history) and its file is no longer in
-- KOReader's history; without `keep` nothing is dropped.
local function droppable(md5, a, found, known, keep)
    if type(known) ~= "table" or known[md5] or (found and found[md5]) then return false end
    if type(keep) ~= "table" or type(keep.loaded) ~= "table" then return false end
    local pid = a.key:match("^([^\n]*)")
    if not (pid and keep.loaded[pid]) then return false end
    if type(a.file) == "string" and type(keep.history) == "table" and keep.history[a.file] then return false end
    return true
end

function Data.mergeAliases(stored, found, known, keep)
    local out, changed = {}, false
    for md5, a in pairs(stored or {}) do
        if type(a) == "table" and type(a.key) == "string" then
            if droppable(md5, a, found, known, keep) then
                changed = true
            else
                out[md5] = a
            end
        end
    end
    for md5, a in pairs(found or {}) do
        local s = out[md5]
        -- 4.10.2: also the file and the chapter, so the history can name a chapter
        -- of a provider that is not loaded (a stored file/chapter is kept when the
        -- provider no longer says it)
        local file = a.file or (s and s.file)
        local chapter = a.chapter or (s and s.chapter)
        if not s or s.key ~= a.key or s.title ~= a.title or s.source ~= a.source
            or s.file ~= file or s.chapter ~= chapter then
            out[md5] = { key = a.key, title = a.title, source = a.source, file = file, chapter = chapter }
            changed = true
        end
    end
    return out, changed
end

local function aliasStore()
    local DataStorage, LuaSettings = req("datastorage"), req("luasettings")
    if not (DataStorage and LuaSettings) then return nil end
    local path = DataStorage:getSettingsDir() .. "/" .. Data.ALIASES_FILE
    -- 4.10.7 (S-12): an unreadable file is copied aside before it is written again
    local S = req("librimela/settings")
    if S and type(S.openSafe) == "function" then return (S.openSafe(path)) end
    return LuaSettings:open(path)
end

--- Aliases of the history plus the stored ones (saved when new ones appear);
-- second result: the files of the history by md5 (with want_files). With `conn` (an
-- open statistics.sqlite3), aliases of books no longer there are dropped (M9).
local function statsMd5s(conn)
    if not conn then return nil end
    local ok, r = pcall(conn.exec, conn, "SELECT md5 FROM book;")
    if not ok then return nil end
    local known = {}
    if r and r[1] then
        for i = 1, #r[1] do if r[1][i] then known[tostring(r[1][i])] = true end end
    end
    return known
end
Data._statsMd5s = statsMd5s -- for the tests

--- What must keep an alias (4.10.20): the providers loaded now and every file of
-- KOReader's history (all of it, not only the first FINISHED_MAX).
local function aliasKeep()
    local keep = { loaded = {}, history = {} }
    local okR, R = pcall(registry)
    if okR and R and type(R.providers) == "function" then
        for _, p in ipairs(R.providers()) do if p.id ~= nil then keep.loaded[tostring(p.id)] = true end end
    end
    local RH = req("readhistory")
    for _, item in ipairs(RH and type(RH.hist) == "table" and RH.hist or {}) do
        if type(item) == "table" and type(item.file) == "string" then keep.history[item.file] = true end
    end
    return keep
end

--- 4.10.29 (Tascabile's question, a defect): a stored alias whose chapter the
-- provider (loaded now) describes with another series name gets that name: the
-- provider's current title wins (e.g. a source renamed a series). Only aliases not
-- found in the history this time; returns `found` with the renewed ones added.
-- Nothing is written here, and never to statistics.sqlite3. 4.10.30 (review of 4.10.29,
-- N3): each stored alias is looked at once per KOReader session (Data._renewed), not at
-- every calculation of the statistics.
Data._renewed = {}
function Data.renewAliases(stored, found)
    found = found or {}
    local okR, R = pcall(registry)
    if not (okR and R and R.owner and R.describe) then return found end
    for md5, a in pairs(type(stored) == "table" and stored or {}) do
        if not found[md5] and not Data._renewed[md5] and type(a) == "table" and type(a.file) == "string"
            and type(a.title) == "string" then
            local p = R.owner(a.file)
            local d = p and Data.describe(a.file)
            -- looked at once it answers (4.10.31, review of 4.10.30: a provider whose library
            -- is not ready yet is asked again later; one not loaded is asked when it is)
            if d then Data._renewed[md5] = true end
            if d and d.series and d.series ~= a.title then
                local source = d.source or a.source
                found[md5] = { key = tostring(p.id) .. "\n" .. d.series .. "\n" .. (source or ""),
                    title = d.series, source = source, file = a.file, chapter = d.chapter or a.chapter }
            end
        end
    end
    return found
end

function Data.statsAliases(want_files, conn)
    local found, files = Data.scanHistory(want_files)
    local ok, err = pcall(function()
        local store = aliasStore()
        if not store then return end
        local stored = store:readSetting("aliases")
        found = Data.renewAliases(stored, found)
        local merged, changed = Data.mergeAliases(stored, found, statsMd5s(conn), aliasKeep())
        if changed then
            store:saveSetting("aliases", merged)
            store:flush()
        end
        found = merged
    end)
    if not ok then logger.warn("LibriMela: stats aliases not saved", err) end
    return found, files
end

--- Pure: stored aliases by file path ({ [file] = alias }), for the files whose
-- provider is not loaded now (one path is one chapter).
function Data.aliasesByFile(aliases)
    local out = {}
    for _, a in pairs(aliases or {}) do
        if type(a) == "table" and type(a.file) == "string" and type(a.title) == "string" then
            out[a.file] = a
        end
    end
    return out
end

--- 4.10.2: the name of a chapter of a content provider (Tascabile's online
-- chapters have code file names): { series, chapter, source } from the provider
-- that owns the file, else from the stored alias of that path, else nil.
-- `by_file` = Data.aliasesByFile(...). Nothing is guessed from the file name.
--- S-07 (14/12/2026): a provider's «Issue 2» is shown as «Numero 2» (the series page
-- says «Numeri»); any other name as it is. Pure.
function Data.chapterLabel(s)
    if type(s) ~= "string" then return s end
    local rest = s:match("^[Ii][Ss][Ss][Uu][Ee]%s*#?%s*(%d.*)$")
    return rest and ("Numero " .. rest) or s
end

function Data.providerName(fp, by_file)
    local d = Data.describe(fp)
    if d and d.series then return { series = d.series, chapter = Data.chapterLabel(d.chapter), source = d.source } end
    local a = by_file and by_file[fp]
    if a then return { series = a.title, chapter = Data.chapterLabel(a.chapter), source = a.source } end
    return nil
end

--- 4.10.29: the series cover of a merged statistics entry of a provider: from the
-- file of the history, else from the stored alias (the chapter may be gone from the
-- provider's cache: the provider still describes it). nil otherwise. 4.10.30 (review
-- of 4.10.29, N3): at most two files are asked, the most recent one of the history
-- and the first one of the aliases.
function Data.entryCoverFile(e, files, aliases)
    if not (type(e) == "table" and e.series) then return nil end
    local alias_file
    for _, md5 in ipairs(e.md5s or {}) do
        local a = aliases and aliases[md5]
        if type(a) == "table" and type(a.file) == "string" then alias_file = a.file; break end
    end
    local hist_file = Data.entryFile(e, files)
    for _, fp in ipairs({ hist_file or false, alias_file ~= hist_file and alias_file or false }) do
        if fp then
            local c = providerCoverFile(fp)
            if c then return c end
        end
    end
    return nil
end

--- 4.10.30 (N3): the series cover of an entry of Data.topBooks, asked only when its
-- row is drawn (once per entry).
function Data.entryCover(e)
    if type(e) ~= "table" then return nil end
    if e.cover_file == nil then
        local src = e._cover_src
        e.cover_file = src and Data.entryCoverFile(e, src.files, src.aliases) or false
    end
    return e.cover_file or nil
end

--- Pure: the file of a merged statistics entry (its most recently read file in
-- the history: for a series, the last chapter read), or nil.
function Data.entryFile(e, files)
    local best
    for _, md5 in ipairs(type(e) == "table" and e.md5s or {}) do
        local f = files and files[md5]
        if f and (not best or (f.rank or math.huge) < (best.rank or math.huge)) then best = f end
    end
    return best and best.file or nil
end

--- Books of the statistics merged by who they are: rows = { { id, md5, title,
-- authors, secs, pages } }; chapters of one series of one source become one
-- entry titled with the series (the source as second line); homonymous series
-- of different sources stay apart. Sorted by time, most first.
--- A title that is only a file code (hex name of a provider's chapter, 12+
-- characters): not shown as a title (found in the D5 audit, «Più letti»).
function Data.isCodeTitle(t)
    if type(t) ~= "string" then return false end
    local c = t:gsub("%.%w+$", "")
    return #c >= 12 and c:match("^[%x%-_]+$") ~= nil and c:match("%d") ~= nil
end

function Data.mergeBooks(rows, aliases)
    aliases = aliases or {}
    local by, list = {}, {}
    for _, r in ipairs(rows or {}) do
        local a = r.md5 and aliases[r.md5]
        local key = a and a.key or ("book:" .. tostring(r.id or r.md5 or r.title))
        local e = by[key]
        if not e then
            local title = a and a.title or r.title
            if not a and Data.isCodeTitle(title) then title = "" end -- «Senza titolo» on screen
            e = { key = key, title = title, authors = a and a.source or r.authors,
                  secs = 0, pages = 0, series = a ~= nil, md5s = {} }
            by[key] = e
            table.insert(list, e)
        end
        if r.md5 then table.insert(e.md5s, r.md5) end
        e.secs = e.secs + (tonumber(r.secs) or 0)
        e.pages = e.pages + (tonumber(r.pages) or 0)
    end
    table.sort(list, function(x, y) return x.secs > y.secs end)
    return list
end
local function parseDay(d)
    local y, m, dd = tostring(d):match("^(%d+)-(%d+)-(%d+)$")
    if not y then return nil end
    return os.time{ year = tonumber(y), month = tonumber(m), day = tonumber(dd), hour = 12 }
end
Data._parseDay = parseDay
local function dayAfter(d) return os.date("%Y-%m-%d", parseDay(d) + 86400) end
--- 1 = Monday … 7 = Sunday
function Data.weekday(d)
    local w = os.date("*t", parseDay(d)).wday
    return w == 1 and 7 or w - 1
end
Data.WEEKDAY_LETTERS = { "L", "M", "M", "G", "V", "S", "D" }

--- Pure aggregation of per-day rows { { day = "YYYY-MM-DD", secs, books }, ... }.
-- Returns { today_secs, week = { {day, secs, letter, today}, x7 }, week_secs,
-- month_secs, month_days, year_secs, streak, best_streak,
-- heat = { weeks = n, cells = { [col][row] = { day, secs } | false } } }.
function Data.summarize(rows, today, weeks)
    weeks = weeks or 12
    local by = {}
    for _, r in ipairs(rows or {}) do
        local d = tostring(r.day)
        if parseDay(d) then by[d] = (by[d] or 0) + (tonumber(r.secs) or 0) end
    end
    local out = { today_secs = by[today] or 0, week = {}, week_secs = 0,
        month_secs = 0, month_days = 0, year_secs = 0 }
    -- last 7 days, oldest first
    local d = today
    local list = {}
    for _ = 1, 7 do
        table.insert(list, 1, d)
        d = dayBefore(d)
    end
    for _, day in ipairs(list) do
        local secs = by[day] or 0
        out.week_secs = out.week_secs + secs
        table.insert(out.week, { day = day, secs = secs, letter = Data.WEEKDAY_LETTERS[Data.weekday(day)],
            today = day == today })
    end
    local ym, y = today:sub(1, 7), today:sub(1, 4)
    local days = {}
    for day, secs in pairs(by) do
        if secs > 0 and day <= today then
            table.insert(days, day)
            if day:sub(1, 7) == ym then
                out.month_secs = out.month_secs + secs
                out.month_days = out.month_days + 1
            end
            if day:sub(1, 4) == y then out.year_secs = out.year_secs + secs end
        end
    end
    out.streak = Data.streak(days, today, dayBefore)
    -- best streak in the data
    table.sort(days)
    local best, run, prev = 0, 0, nil
    for _, day in ipairs(days) do
        run = (prev and dayAfter(prev) == day) and run + 1 or 1
        if run > best then best = run end
        prev = day
    end
    out.best_streak = best
    -- calendar: `weeks` columns (Monday first), the last one holds today
    local monday = today
    for _ = 2, Data.weekday(today) do monday = dayBefore(monday) end
    local start = monday
    for _ = 1, (weeks - 1) * 7 do start = dayBefore(start) end
    local cells = {}
    d = start
    for c = 1, weeks do
        cells[c] = {}
        for r = 1, 7 do
            cells[c][r] = d <= today and { day = d, secs = by[d] or 0 } or false
            d = dayAfter(d)
        end
    end
    out.heat = { weeks = weeks, cells = cells }
    return out
end

--- Shade of a calendar cell: 0 nothing, 1 < 15 min, 2 < 30, 3 < 60, 4 an hour or more.
function Data.heatLevel(secs)
    secs = tonumber(secs) or 0
    if secs <= 0 then return 0 end
    if secs < 15 * 60 then return 1 end
    if secs < 30 * 60 then return 2 end
    if secs < 3600 then return 3 end
    return 4
end

--- "2 h 05 min", "45 min", "0 min"
--- Whole minutes of `secs`, rounded: the one count of the Home («min oggi») and of
-- Lettura (4.10.16, group 4, item 8: the Home truncated, Lettura rounded).
function Data.minutes(secs)
    return math.floor((tonumber(secs) or 0) / 60 + 0.5)
end

function Data.formatDuration(secs)
    local m = Data.minutes(secs)
    if m < 60 then return m .. " min" end
    return string.format("%d h %02d min", math.floor(m / 60), m % 60)
end

--- Everything the Statistics screen shows, or nil without the statistics database.
-- { summary (Data.summarize), books_week, books_month, books_year,
--   top = { { title, authors, secs }, ... } (last 7 days, at most 3) }
function Data.readingInsights()
    local res = withStats(function(conn)
        local today = os.date("%Y-%m-%d")
        local t = os.date("*t")
        local aliases = Data.statsAliases(nil, conn)
        -- books read since a time, merged (a series of chapters counts once)
        local function books(since, with_time)
            local r = conn:exec(string.format([[
                SELECT p.id_book, b.md5, b.title, b.authors, sum(p.duration) FROM page_stat_data p
                JOIN book b ON b.id = p.id_book WHERE p.start_time >= %d GROUP BY p.id_book;]], since))
            local rows = {}
            if r and r[1] then
                for i = 1, #r[1] do
                    table.insert(rows, { id = r[1][i], md5 = r[2][i] and tostring(r[2][i]) or nil,
                        title = tostring(r[3][i] or ""), authors = r[4][i] and tostring(r[4][i]) or nil,
                        secs = with_time and tonumber(r[5][i]) or 0 })
                end
            end
            return Data.mergeBooks(rows, aliases)
        end
        local function count(since) return #books(since) end
        local rows = {}
        local r = conn:exec(string.format([[
            SELECT date(start_time, 'unixepoch', 'localtime') AS d, sum(duration)
            FROM page_stat_data WHERE start_time >= %d GROUP BY d;]], Data.dayStart(nil, 400)))
        if r and r[1] then
            for i = 1, #r[1] do table.insert(rows, { day = tostring(r[1][i]), secs = tonumber(r[2][i]) or 0 }) end
        end
        local week_start = Data.dayStart(nil, 6)
        local month_start = os.time{ year = t.year, month = t.month, day = 1, hour = 0 }
        local year_start = os.time{ year = t.year, month = 1, day = 1, hour = 0 }
        local top = {}
        for i, e in ipairs(books(week_start, true)) do
            if i > 3 then break end
            table.insert(top, { title = e.title, authors = e.authors, secs = e.secs })
        end
        local out = { summary = Data.summarize(rows, today, Data.HEAT_WEEKS_MAX), books_week = count(week_start),
            books_month = count(month_start), books_year = count(year_start), top = top }
        return out
    end)
    return res
end

--- LM-114 (4.8): every book read since `since` (unix time; 0 = always), merged
-- as in Data.mergeBooks, most read first, each with the file to open it again
-- when the history still knows it (e.file, else nil). nil without the database.
function Data.topBooks(since)
    local res = withStats(function(conn)
        local r = conn:exec(string.format([[
            SELECT p.id_book, b.md5, b.title, b.authors, sum(p.duration), count(DISTINCT p.page) FROM page_stat_data p
            JOIN book b ON b.id = p.id_book WHERE p.start_time >= %d GROUP BY p.id_book;]], tonumber(since) or 0))
        local rows = {}
        if r and r[1] then
            for i = 1, #r[1] do
                table.insert(rows, { id = r[1][i], md5 = r[2][i] and tostring(r[2][i]) or nil,
                    title = tostring(r[3][i] or ""), authors = r[4][i] and tostring(r[4][i]) or nil,
                    secs = tonumber(r[5][i]) or 0, pages = tonumber(r[6][i]) or 0 })
            end
        end
        local aliases, files = Data.statsAliases(true, conn)
        local list = Data.mergeBooks(rows, aliases)
        local src = { files = files, aliases = aliases }
        for _, e in ipairs(list) do
            e.file = Data.entryFile(e, files)
            e._cover_src = src -- the series cover is asked when the row is drawn (Data.entryCover)
        end
        return list
    end)
    return res
end
