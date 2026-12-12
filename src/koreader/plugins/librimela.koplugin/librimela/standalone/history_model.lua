--[[
LibriMela 4.6 - «Cronologia» model (D7, mockup «03 Cronologia»): pure logic
behind standalone/history.lua, without widgets, so it is unit-tested.

KOReader's own history (ReadHistory.hist, newest first: { file, time, dim })
grouped by day ("Oggi", "Ieri", "Lunedì 1 dicembre"), each entry with the time
it was last read, laid out on pages where a day that goes on from the previous
page repeats its title at the top.
--]]
local HM = {}

HM.DAYS = { "domenica", "lunedì", "martedì", "mercoledì", "giovedì", "venerdì", "sabato" }
HM.MONTHS = { "gennaio", "febbraio", "marzo", "aprile", "maggio", "giugno", "luglio", "agosto",
    "settembre", "ottobre", "novembre", "dicembre" }

local function noon(t)
    local d = os.date("*t", t)
    return os.time{ year = d.year, month = d.month, day = d.day, hour = 12 }
end

--- Whole days between the day of `t` and the day of `now` (0 = same day).
function HM.daysAgo(t, now)
    return math.floor((noon(now or os.time()) - noon(t)) / 86400 + 0.5)
end

--- Title of a day: "Oggi", "Ieri", "Lunedì 1 dicembre" (with the year when it is
-- not this year), "Senza data" for entries without a time.
function HM.dayLabel(t, now)
    t = tonumber(t)
    if not t or t <= 0 then return "Senza data" end
    now = now or os.time()
    local diff = HM.daysAgo(t, now)
    if diff == 0 then return "Oggi" end
    if diff == 1 then return "Ieri" end
    local d, n = os.date("*t", t), os.date("*t", now)
    local s = (HM.DAYS[d.wday]:gsub("^%l", string.upper)) .. " " .. d.day .. " " .. HM.MONTHS[d.month]
    if d.year ~= n.year then s = s .. " " .. d.year end
    return s
end

--- "15:32" (nil without a time).
function HM.time(t)
    t = tonumber(t)
    if not t or t <= 0 then return nil end
    local d = os.date("*t", t)
    return string.format("%02d:%02d", d.hour, d.min)
end

--- Entries to show, in KOReader's order (newest first): { file, time }. Files
-- KOReader marks as gone (dim) or that `exists` says are gone are left out; with
-- `filter` other than "all", only that category (category_of(file) -> "books" …).
function HM.entries(hist, filter, category_of, exists)
    local out = {}
    for _, it in ipairs(type(hist) == "table" and hist or {}) do
        if type(it) == "table" and type(it.file) == "string" and not it.dim
            and (not exists or exists(it.file)) then
            if filter == nil or filter == "all" or (category_of and category_of(it.file) == filter) then
                out[#out + 1] = { file = it.file, time = tonumber(it.time) or 0 }
            end
        end
    end
    return out
end

--- Blocks: { header = label, count = n } before each day's first entry, then
-- { entry = e } for every entry.
function HM.blocks(entries, now)
    local blocks, head = {}, nil
    for _, e in ipairs(entries or {}) do
        local label = HM.dayLabel(e.time, now)
        if not head or head.header ~= label then
            head = { header = label, count = 0 }
            blocks[#blocks + 1] = head
        end
        head.count = head.count + 1
        blocks[#blocks + 1] = { entry = e }
    end
    return blocks
end

--- Pages of blocks for a page `avail` high (rows `row_h`, titles `head_h`): a
-- title is never the last line of a page, and a day that goes on from the
-- previous page repeats its title ({ header, count, cont = true }).
function HM.pages(blocks, avail, row_h, head_h)
    local pages = {}
    local cur, used, rows, day
    local function newPage()
        cur, used, rows = {}, 0, 0
        pages[#pages + 1] = cur
    end
    newPage()
    -- a new page only when this one already has a row: titles never stand alone
    for _, b in ipairs(blocks or {}) do
        if b.header then
            day = b
            if rows > 0 and used + head_h + row_h > avail then newPage() end
            cur[#cur + 1] = b
            used = used + head_h
        else
            if rows > 0 and used + row_h > avail then
                newPage()
                if day then
                    cur[#cur + 1] = { header = day.header, count = day.count, cont = true }
                    used = head_h
                end
            end
            cur[#cur + 1] = b
            used = used + row_h
            rows = rows + 1
        end
    end
    return pages
end

--- 4.10.16 (group 4, item 9, D86): the short notices after removing from the history
-- (no confirmation: the books stay on the Kindle).
function HM.removedText() return "Tolto dalla cronologia" end

function HM.clearMissingText(n)
    n = tonumber(n) or 0
    if n <= 0 then return "Nessun libro da togliere" end
    if n == 1 then return "Tolto 1 libro che non c'è più" end
    return "Tolti " .. n .. " libri che non ci sono più"
end

return HM
