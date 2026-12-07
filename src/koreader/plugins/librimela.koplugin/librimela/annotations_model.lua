--[[
LibriMela 4.7 - pure part of the «Indice e annotazioni» screen (D7, mockup «02»):
tabs, which annotations each tab shows, order, counts in Italian, clipped texts,
page labels, table-of-contents rows and pages of cards. No KOReader widgets here:
tested in tools/test_standalone.lua.

Annotations are KOReader's own (ReaderAnnotation.annotations, read-only here):
a page bookmark has no `drawer`; a highlight has a `drawer`; a highlight with a
`note` is a note (same rule as ReaderBookmark.getBookmarkType).
--]]
local AM = {}

AM.TABS = { "toc", "bookmarks", "notes", "highlights" }
AM.TAB_LABELS = { toc = "Indice", bookmarks = "Segnalibri", notes = "Note", highlights = "Evidenziazioni" }
AM.SORTS = { "page", "date" }
AM.SORT_LABELS = { page = "Per pagina", date = "Dalla più recente" }

function AM.validTab(t)
    for _, v in ipairs(AM.TABS) do if v == t then return t end end
    return nil
end

--- "bookmark" | "highlight" | "note" (as KOReader).
function AM.kind(a)
    if type(a) ~= "table" then return nil end
    if a.drawer then return a.note and "note" or "highlight" end
    return "bookmark"
end

--- Does annotation `a` belong to `tab`? Notes are highlights too.
function AM.inTab(a, tab)
    local k = AM.kind(a)
    if not k then return false end
    if tab == "bookmarks" then return k == "bookmark" end
    if tab == "notes" then return k == "note" end
    if tab == "highlights" then return k ~= "bookmark" end
    return false
end

--- { {item = a, index = i}, ... } of one tab, in KOReader's order (position in the book).
function AM.filter(annotations, tab)
    local out = {}
    for i, a in ipairs(type(annotations) == "table" and annotations or {}) do
        if AM.inTab(a, tab) then table.insert(out, { item = a, index = i }) end
    end
    return out
end

--- Counts of the three annotation tabs.
function AM.counts(annotations)
    local c = { bookmarks = 0, notes = 0, highlights = 0 }
    for _, a in ipairs(type(annotations) == "table" and annotations or {}) do
        for t in pairs(c) do if AM.inTab(a, t) then c[t] = c[t] + 1 end end
    end
    return c
end

local function stamp(a) return tostring(a.datetime_updated or a.datetime or "") end

--- "page": the book's order (as given); "date": last created or edited first.
function AM.sort(list, mode)
    local out = {}
    for i, e in ipairs(list or {}) do out[i] = e end
    if mode == "date" then
        table.sort(out, function(x, y)
            local sx, sy = stamp(x.item), stamp(y.item)
            if sx ~= sy then return sx > sy end
            return x.index < y.index
        end)
    end
    return out
end

local WORDS = {
    toc = { "capitolo", "capitoli" },
    bookmarks = { "segnalibro", "segnalibri" },
    notes = { "nota", "note" },
    highlights = { "evidenziazione", "evidenziazioni" },
}
--- "1 nota", "2 note", "Nessuna nota"…
function AM.countLabel(n, tab)
    local w = WORDS[tab] or { "elemento", "elementi" }
    n = tonumber(n) or 0
    if n == 0 then
        local none = (tab == "notes" or tab == "highlights") and "Nessuna " or "Nessun "
        return none .. w[1]
    end
    return n .. " " .. (n == 1 and w[1] or w[2])
end

--- Whitespace collapsed, trimmed, at most `max` characters (UTF-8) with "…".
function AM.clip(s, max)
    if type(s) ~= "string" then return nil end
    s = s:gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
    if s == "" then return nil end
    max = max or 300
    local n, cut = 0, nil
    for pos in s:gmatch("()[^\128-\191][\128-\191]*") do
        n = n + 1
        if n == max then cut = pos end
        if n > max then
            return s:sub(1, cut - 1):gsub(" $", "") .. "…"
        end
    end
    return s
end

--- "Pag. 12" from KOReader's page reference (labels of the book) or number.
function AM.pageLabel(a)
    if type(a) ~= "table" then return nil end
    local p = a.pageref or a.pageno
    if p == nil or p == "" then
        if type(a.page) == "number" then p = a.page else return nil end
    end
    return "Pag. " .. tostring(p)
end

--- Rows of the table of contents: { title, page, depth, index, current }.
-- `current` = index of the chapter being read (KOReader's getTocIndexByPage).
function AM.tocRows(toc, current)
    local rows = {}
    for i, v in ipairs(type(toc) == "table" and toc or {}) do
        if type(v) == "table" then
            local title = AM.clip(v.title, 200) or "—"
            table.insert(rows, { title = title, page = v.page, depth = math.max(1, tonumber(v.depth) or 1),
                index = i, current = i == current, xpointer = v.xpointer })
        end
    end
    return rows
end

--- Position of the row of chapter `index` in `rows` (1 if absent).
function AM.rowOf(rows, index)
    for i, r in ipairs(rows or {}) do if r.index == index then return i end end
    return 1
end

--- Pages of items with heights `heights[i]` in `avail` px; every page holds at
-- least one item. Returns { {first, last}, ... } (empty list: no pages).
function AM.pages(heights, avail, gap)
    gap = gap or 0
    local pages, cur, used = {}, nil, 0
    for i, h in ipairs(heights or {}) do
        if cur and used + gap + h > avail then
            table.insert(pages, cur); cur = nil
        end
        if not cur then cur, used = { i, i }, h
        else cur[2], used = i, used + gap + h end
    end
    if cur then table.insert(pages, cur) end
    return pages
end

--- Page (1-based) that holds item `i`.
function AM.pageOf(pages, i)
    for p, r in ipairs(pages or {}) do if i >= r[1] and i <= r[2] then return p end end
    return 1
end

--- "#RRGGBB" mixed with white: f = share of the colour (0..1). Pure.
function AM.pale(hex, f)
    local r, g, b = tostring(hex):match("^#(%x%x)(%x%x)(%x%x)$")
    if not r then return nil end
    f = math.max(0, math.min(1, f or 0.45))
    local function mix(c) return math.floor(255 - (255 - tonumber(c, 16)) * f + 0.5) end
    return string.format("#%02X%02X%02X", mix(r), mix(g), mix(b))
end

--- Colour of a highlight: KOReader's colour name looked up in `palette`
-- (Blitbuffer.HIGHLIGHT_COLORS), yellow when unknown; already "#RRGGBB" kept.
AM.DEFAULT_HL = "#FFE36E"
function AM.highlightHex(name, palette)
    if type(name) == "string" and name:match("^#%x%x%x%x%x%x$") then return name end
    local p = type(palette) == "table" and palette or {}
    local c = type(name) == "string" and p[name:lower()] or nil
    if type(c) == "string" and c:match("^#%x%x%x%x%x%x$") then return c end
    c = p.yellow
    if type(c) == "string" and c:match("^#%x%x%x%x%x%x$") then return c end
    return AM.DEFAULT_HL
end

--------------------------------------------------------------------------
-- 4.10.3: search inside the screen (contents by title; annotations by their
-- text, note and chapter). Case and accents do not matter.
--------------------------------------------------------------------------
local FOLD = {}
for base, list in pairs({
    a = { "à", "á", "â", "ä", "ã", "å", "À", "Á", "Â", "Ä", "Ã", "Å" },
    e = { "è", "é", "ê", "ë", "È", "É", "Ê", "Ë" },
    i = { "ì", "í", "î", "ï", "Ì", "Í", "Î", "Ï" },
    o = { "ò", "ó", "ô", "ö", "õ", "Ò", "Ó", "Ô", "Ö", "Õ" },
    u = { "ù", "ú", "û", "ü", "Ù", "Ú", "Û", "Ü" },
    c = { "ç", "Ç" }, n = { "ñ", "Ñ" },
}) do
    for _, ch in ipairs(list) do FOLD[ch] = base end
end

--- Pure: lower case (`lower` = KOReader's util.stringLower when given, else
-- string.lower) without the accents of Latin letters, spaces collapsed.
function AM.fold(s, lower)
    if type(s) ~= "string" then return "" end
    s = s:gsub("[\xC3][\x80-\xBF]", FOLD)
    s = (lower or string.lower)(s) or s
    s = s:gsub("[\xC3][\x80-\xBF]", FOLD)
    return (s:gsub("%s+", " "):gsub("^ ", ""):gsub(" $", ""))
end

--- Pure: true when every word of `query` is in one of the strings of `fields`.
function AM.matches(fields, query, lower)
    local q = AM.fold(query, lower)
    if q == "" then return true end
    local hay = {}
    for _, f in pairs(fields) do -- pairs: a missing text or note leaves a hole
        if type(f) == "string" then hay[#hay + 1] = AM.fold(f, lower) end
    end
    hay = table.concat(hay, "\n")
    for word in q:gmatch("%S+") do
        if not hay:find(word, 1, true) then return false end
    end
    return true
end

--- Pure: contents rows whose title matches (the bold current chapter stays bold).
function AM.searchToc(rows, query, lower)
    if not AM.hasQuery(query) then return rows end
    local out = {}
    for _, r in ipairs(rows or {}) do
        if AM.matches({ r.title }, query, lower) then out[#out + 1] = r end
    end
    return out
end

--- Pure: annotation entries ({ item, index }) whose text, note or chapter match.
function AM.searchItems(list, query, lower)
    if not AM.hasQuery(query) then return list end
    local out = {}
    for _, e in ipairs(list or {}) do
        local a = e.item or {}
        if AM.matches({ a.text, a.note, a.chapter }, query, lower) then out[#out + 1] = e end
    end
    return out
end

function AM.hasQuery(q) return type(q) == "string" and q:find("%S") ~= nil end

--- «3 risultati per «drago»» / «Nessun risultato per «drago»».
function AM.resultsLabel(n, query)
    local q = AM.clip(query, 30) or ""
    n = tonumber(n) or 0
    if n == 0 then return "Nessun risultato per «" .. q .. "»" end
    return n .. (n == 1 and " risultato" or " risultati") .. " per «" .. q .. "»"
end

return AM
