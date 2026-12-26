--[[
LibriMela 4 - data of the interface (librimela/standalone/data.lua): reading status, search,
filters, collections, groups and the shelves of the Home.
--]]
local logger = require("logger")
local Data = require("librimela/standalone/data/base")
local req = Data._req
local fileExists = Data._fileExists
local registry = Data._registry

-- Reading status, as KOReader's BookList: "new" (never opened, no sidecar),
-- "reading", "abandoned" (on hold), "complete".
Data.STATUSES = { "any", "reading", "new", "abandoned", "complete" }
Data.STATUS_LABELS = { any = "Tutti gli stati", reading = "In lettura", new = "Da leggere",
    abandoned = "Abbandonati", complete = "Completati" }
--- The same statuses for one book (rows, cards): singular. 4.17.0 (X-5, choice of the
-- user): one name in both plugins, Tascabile's and AniList's (before «Finito», «In
-- pausa»); only the words, KOReader's values stay "complete" and "abandoned".
Data.STATUS_ROW = { reading = "In lettura", new = "Da leggere", abandoned = "Abbandonato", complete = "Completato" }
-- a series (provider item)
Data.STATUS_ROW_SERIES = { reading = "In lettura", new = "Da leggere", abandoned = "Abbandonata", complete = "Completata" }

--- Pure: the status of `info` (Data.bookInfo) in words: a series agrees with «la serie»,
-- and the provider's own word wins (Content API MINOR 6: a series «In pausa» on
-- AniList is not abandoned, KOReader has one status for both).
function Data.statusText(info)
    if type(info) ~= "table" or not info.status then return nil end
    if not info.ext then return Data.STATUS_ROW[info.status] end
    return info.own_status or Data.STATUS_ROW_SERIES[info.status]
end

--- 4.10.3: the statuses a reader can give a book (KOReader's «Book status»;
-- «Da leggere» is only a book never opened).
Data.SET_STATUSES = { "reading", "abandoned", "complete" }

--- Writes summary.status of a local book as KOReader's file manager does
-- (filemanagerutil.saveSummary + BookList's cache). Only summary.status changes:
-- the rest of the summary (note, rating, date) and of the sidecar (progress,
-- bookmarks, highlights, notes) is kept.
local function writeStatus(fp, status)
    local DS, FMU = req("docsettings"), req("apps/filemanager/filemanagerutil")
    if not (DS and FMU and type(FMU.saveSummary) == "function") then return false end
    local rec
    local ok, err = pcall(function()
        local ds = DS:open(fp)
        local summary = ds:readSetting("summary")
        if type(summary) ~= "table" then summary = {} end
        summary.status = status
        FMU.saveSummary(ds, summary)
        local props = ds:readSetting("doc_props")
        rec = { summary = summary, md5 = ds:readSetting("partial_md5_checksum"),
                title = type(props) == "table" and props.title ~= "" and props.title or nil }
    end)
    if not ok then
        logger.warn("LibriMela: book status not saved", err)
        return false
    end
    -- 4.10.5: the finished log follows at once (as when the book is closed),
    -- not only at the next opening.
    if rec then pcall(Data.recordClosedBook, fp, rec.summary, rec.title, rec.md5) end
    local BL = req("ui/widget/booklist")
    if BL and type(BL.setBookInfoCacheProperty) == "function" then
        pcall(BL.setBookInfoCacheProperty, fp, "status", status)
    end
    return true
end

--- Set the reading status of a local book (KOReader's statuses). Provider items: false.
function Data.setBookStatus(fp, status)
    local ok_status = false
    for _, s in ipairs(Data.SET_STATUSES) do if s == status then ok_status = true end end
    if not ok_status or type(fp) ~= "string" or Data.isExt(fp) then return false end
    return writeStatus(fp, status)
end

--- «Da leggere» (D87, 4.10.17): a STATUS, never a deletion. summary.status = "new",
-- which KOReader knows (BookList.getBookStatus, status_strings); progress, bookmarks,
-- highlights and notes stay. No confirmation: nothing is deleted. When the book is
-- opened again, onReaderReady turns «new» into «reading» (Data.reopenedStatus).
-- 4.10.16 used KOReader's Reset here, which deleted them: never again.
-- `status` is the current one: already «new» -> nothing to do (false). Provider items: false.
function Data.markUnread(fp, status)
    if type(fp) ~= "string" or Data.isExt(fp) or status == "new" then return false end
    return writeStatus(fp, "new")
end

--- Pure: a book marked «Da leggere» is opened again -> «reading» (ReaderUI keeps
-- «new», a status it knows). Only that value changes. True when changed.
function Data.reopenedStatus(summary, today)
    if type(summary) ~= "table" or summary.status ~= "new" then return false end
    summary.status = "reading"
    summary.modified = today or os.date("%Y-%m-%d")
    return true
end

--- Provider status (Content API 1.1 `status`, or 1.0 `unread`) as a LibriMela status.
Data.EXT_STATUS = { unread = "new", reading = "reading", finished = "complete", abandoned = "abandoned" }
function Data.extStatus(it)
    local R = req("librimela/content/registry")
    local st = R and R.itemStatus and R.itemStatus(it) or ((type(it) == "table" and it.unread) and "unread" or "reading")
    return Data.EXT_STATUS[st] or "reading"
end

function Data.status(fp)
    if Data.isExt(fp) then
        local _, it = Data.extLookup(fp)
        return Data.extStatus(it)
    end
    local BookList = req("ui/widget/booklist")
    if BookList and type(BookList.getBookStatus) == "function" then
        local ok, st = pcall(BookList.getBookStatus, fp)
        if ok and type(st) == "string" then return st end
    end
    local DS = req("docsettings")
    if DS and type(DS.hasSidecarFile) == "function" then
        if not DS:hasSidecarFile(fp) then return "new" end
        local ok, ds = pcall(DS.open, DS, fp)
        local summary = ok and ds and ds:readSetting("summary")
        return type(summary) == "table" and summary.status or "reading"
    end
    return "new"
end

--- Lower-case text without accents, for searching ("Città" matches "citta").
-- Letters that are not an accented one (æ ð ø þ) only lose the capital.
local ACCENTS = {}
for base, list in pairs({ a = "ÀÁÂÃÄÅàáâãäå", c = "Çç", e = "ÈÉÊËèéêë", i = "ÌÍÎÏìíîï", n = "Ññ",
    o = "ÒÓÔÕÖòóôõö", u = "ÙÚÛÜùúûü", y = "Ýýÿ", ["æ"] = "Æ", ["ð"] = "Ð", ["ø"] = "Ø", ["þ"] = "Þ" }) do
    for ch in list:gmatch("\195[\128-\191]") do ACCENTS[ch] = base end
end
function Data.fold(s)
    return (tostring(s or ""):lower():gsub("\195[\128-\191]", ACCENTS)) -- all of them start with byte 195
end

--- Items matching a reading status and a text query (title, authors, file name).
-- opts = { status = "any"|..., query = string|nil,
--          status_of = fn(file) (default Data.status), info_of = fn(file) (default Data.bookInfo),
--          memo = table kept by the caller: the text of each book of the device, read once }
function Data.select(items, opts)
    opts = opts or {}
    local status = opts.status or "any"
    local query = opts.query and Data.fold(opts.query):gsub("^%s+", ""):gsub("%s+$", "") or ""
    if status == "any" and query == "" then return items end
    local status_of = opts.status_of or Data.status
    local info_of = opts.info_of or Data.bookInfo
    local words = {}
    for w in query:gmatch("%S+") do table.insert(words, w) end
    local out = {}
    for _, it in ipairs(items) do
        local ok = true
        if status ~= "any" then ok = status_of(it.file) == status end
        if ok and #words > 0 then
            local hay = opts.memo and opts.memo[it.file]
            if not hay then
                local info = info_of(it.file) or {}
                hay = Data.fold(table.concat({ info.title or "", info.authors or "", info.search_text or "",
                    Data.fileTitle(it.file) }, " "))
                if opts.memo and not it.ext then opts.memo[it.file] = hay end
            end
            for _, w in ipairs(words) do
                if not hay:find(w, 1, true) then ok = false; break end
            end
        end
        if ok then table.insert(out, it) end
    end
    return out
end

--- Secondary filters (the "Filtri" sheet). opts = { format = "any"|"epub"|"pdf"|"other",
-- collection = name|nil, in_collection = fn(file, name) -> bool, offline_only = bool,
-- source = nil | "local" (files on the device) | a source name (Data.sourceOf),
-- new_only = bool (provider items whose provider reports new_count > 0),
-- device_only = bool (books on the device and series with chapters downloaded or imported) }
-- Provider items have no format and no KOReader collection: a format or a collection
-- hides them, except "Preferiti", which also shows the series the provider marks as
-- favourite (4.10.6), and (4.15.0, Content API MINOR 5) a collection named in the item's
-- own `collections`; "offline only" hides those not readable without network.
function Data.refine(items, opts)
    opts = opts or {}
    local fmt = Data.FORMAT_LABELS[opts.format] and opts.format or "any"
    local coll = opts.collection
    local src = type(opts.source) == "string" and opts.source ~= "" and opts.source or nil
    if fmt == "any" and not coll and not opts.offline_only and not src and not opts.new_only
        and not opts.device_only then return items end
    local R = req("librimela/content/registry")
    local out = {}
    for _, it in ipairs(items) do
        local ok = true
        if fmt ~= "any" then ok = Data.format(it.file) == fmt end
        if ok and coll then
            if it.ext then
                ok = (coll == "favorites" and it.ext.item.favorite == true)
                    or (R ~= nil and type(R.inItemCollection) == "function" and R.inItemCollection(it.ext.item, coll))
            else ok = opts.in_collection ~= nil and opts.in_collection(it.file, coll) == true end
        end
        if ok and opts.offline_only and it.ext then
            local off = R and R.isOffline and R.isOffline(it.ext.item)
            if off == nil then off = it.ext.item.offline ~= false end
            ok = off
        end
        if ok and opts.device_only and it.ext then
            local dev = R and R.onDevice and R.onDevice(it.ext.item)
            if dev == nil then dev = it.ext.item.offline == true end
            ok = dev
        end
        if ok and src then
            if src == "local" then ok = not it.ext else ok = Data.sourceOf(it) == src end
        end
        if ok and opts.new_only then ok = it.ext ~= nil and (tonumber(it.ext.item.new_count) or 0) > 0 end
        if ok then table.insert(out, it) end
    end
    return out
end

--- KOReader's collections, read only: { { id, label }, ... } ("favorites" first).
-- 4.15.0 (A-4, Content API MINOR 5): with o.providers, also the names of the collections
-- the content providers give in their items' `collections` (Tascabile's «Raccolte…»),
-- marked `provider = true` when KOReader has no collection of that name; a name in both
-- is one entry, whose filter shows the books and the series. Only for the filters and
-- the «Raccolte» sheet: adding a book to a collection stays KOReader's (BA.collectionChoices).
function Data.collections(o)
    local RC = req("readcollection")
    local kc = RC and type(RC.coll) == "table" and RC.coll or {}
    local out, seen = {}, {}
    for name in pairs(kc) do
        if name ~= "favorites" then table.insert(out, { id = name, label = name }); seen[name] = true end
    end
    if type(o) == "table" and o.providers then
        local R = registry()
        if R and type(R.allItems) == "function" and type(R.itemCollections) == "function" then
            local ok, all = pcall(R.allItems)
            for _, e in ipairs(ok and type(all) == "table" and all or {}) do
                for _, name in ipairs(R.itemCollections(e.item)) do
                    if not seen[name] and name ~= "favorites" then
                        seen[name] = true
                        table.insert(out, { id = name, label = name, provider = true })
                    end
                end
            end
        end
    end
    table.sort(out, function(a, b) return Data.fold(a.label) < Data.fold(b.label) end)
    if kc.favorites then table.insert(out, 1, { id = "favorites", label = "Preferiti" }) end
    return out
end

function Data.inCollection(fp, name)
    local RC = req("readcollection")
    if not (RC and type(RC.isFileInCollection) == "function") then return false end
    local ok, yes = pcall(RC.isFileInCollection, RC, fp, name)
    return ok and yes or false
end

--- Add to / remove from one of KOReader's collections (the user's own tap; KOReader
-- writes its collection file). Returns the new state, nil when nothing changed.
function Data.toggleCollection(fp, name)
    local RC = req("readcollection")
    if Data.isExt(fp) or not (RC and type(RC.coll) == "table" and RC.coll[name]) then return nil end
    if Data.inCollection(fp, name) then
        if not pcall(RC.removeItem, RC, fp, name) then return nil end
        return false
    end
    local ok = pcall(function()
        if type(RC.addItemsMultiple) == "function" then
            RC:addItemsMultiple({ [fp] = true }, { [name] = true }) -- real path, as KOReader's own menu
        else
            RC:addItem(fp, name)
        end
        RC:write({ [name] = true })
    end)
    return ok and true or nil
end

function Data.toggleFavorite(fp) return Data.toggleCollection(fp, "favorites") end


--------------------------------------------------------------------------
-- Sources, homonyms, groups, pages (D4.10)
--------------------------------------------------------------------------

--- Name of the source of a library entry: the provider item's `source` (e.g.
-- "MangaWorld"), else the provider's label or id; nil for files on the device.
function Data.sourceOf(it)
    local e = it and it.ext
    if not e then return nil end
    local s = e.item and e.item.source
    if type(s) == "string" and s ~= "" then return s end
    local p = e.provider or {}
    return p.label or p.id
end

--- Sources present in the entries, sorted: { "MangaWorld", "WeebCentral", ... }.
function Data.sources(items)
    local seen, out = {}, {}
    for _, it in ipairs(items or {}) do
        local s = Data.sourceOf(it)
        if s and not seen[s] then seen[s] = true; table.insert(out, s) end
    end
    table.sort(out, function(a, b) return Data.fold(a) < Data.fold(b) end)
    return out
end

--- Provider entries whose title is also the title of another provider entry
-- (same series from two sources): { [file] = true }. They are never merged: the
-- source is written next to them.
function Data.homonyms(items)
    local by = {}
    for _, it in ipairs(items or {}) do
        if it.ext and it.ext.item then
            local k = Data.fold(it.ext.item.title or "")
            by[k] = by[k] or {}
            table.insert(by[k], it)
        end
    end
    local out = {}
    for _, list in pairs(by) do
        if #list > 1 then for _, it in ipairs(list) do out[it.file] = true end end
    end
    return out
end

Data.GROUPS = { "none", "author", "series" }
Data.GROUP_LABELS = { none = "Nessuno", author = "Autore", series = "Serie" }
-- the groups of one title, together in the grid (one cover per page before)
Data.GROUP_SINGLES = { author = "Autori con un solo titolo", series = "Serie con un solo titolo" }
Data.GROUP_UNKNOWN = { author = "Autore sconosciuto", series = "Senza serie" }

local function trim(s) return (tostring(s):gsub("^%s+", ""):gsub("%s+$", "")) end

--- Entries in groups, keeping their order inside each group. by = "author" (first
-- author) | "series" (local: the book's series; provider item: a group of its
-- own, titled with its source when the provider gives it). Groups sorted by name,
-- the unknown one last. info_of(file) (default Data.bookInfo).
-- Returns { { label, items = { ... }, unknown = true for the last one }, ... }.
function Data.group(items, by, info_of)
    info_of = info_of or Data.bookInfo
    local groups, index, unknown = {}, {}, nil
    for _, it in ipairs(items or {}) do
        local label, key
        if by == "author" then
            local info = not (it.ext and it.ext.item and it.ext.item.authors) and info_of(it.file) or {}
            local au = it.ext and it.ext.item and it.ext.item.authors or info.authors
            if type(au) == "string" then
                -- a book: the name as written, comma included («King, Stephen» and «King,
                -- Tabitha» are two authors); elsewhere the authors are a list with commas
                local first = info.first_author or au:match("^([^,\n]+)")
                if first and trim(first) ~= "" then label = trim(first) end
            end
            key = label and Data.fold(label)
        else
            if it.ext and it.ext.item then
                -- each provider item is a series of its own: never in a group with
                -- another item, even with the same title (two sources, or a provider
                -- that does not say the source)
                label = it.ext.item.title
                local src = it.ext.item.source
                key = label and (Data.fold(label) .. "\n" .. it.file)
                if label and type(src) == "string" and src ~= "" then label = label .. " · " .. src end
            else
                local se = (info_of(it.file) or {}).series
                if type(se) == "string" and trim(se) ~= "" then label = trim(se) end
                key = label and Data.fold(label)
            end
        end
        local g
        if key then
            g = index[key]
            if not g then
                g = { label = label, items = {}, _key = key }
                index[key] = g
                table.insert(groups, g)
            end
        else
            unknown = unknown or { label = Data.GROUP_UNKNOWN[by] or "Altro", items = {}, unknown = true }
            g = unknown
        end
        table.insert(g.items, it)
    end
    table.sort(groups, function(a, b) return a._key < b._key end)
    for _, g in ipairs(groups) do g._key = nil end
    if unknown then table.insert(groups, unknown) end
    return groups
end

--- Groups with the ones of a single title joined in one, after the others and before the
-- unknown one; a lone one keeps its name. Pure: the groups given stay as they are.
function Data.mergeSingles(groups, by)
    local out, singles, unknown = {}, {}, nil
    for _, g in ipairs(groups) do
        if g.unknown then unknown = g
        elseif #g.items == 1 then singles[#singles + 1] = g.items[1]
        else out[#out + 1] = g end
    end
    if #singles < 2 then return groups end
    out[#out + 1] = { label = Data.GROUP_SINGLES[by], items = singles }
    if unknown then out[#out + 1] = unknown end
    return out
end

--- Blocks (rows, group titles) on pages of height `avail`. heights[i] = block
-- height, gap_before[i] = space above it when it is not the first of its page,
-- keep[i] = true for a group title (never the last block of a page).
-- Returns { { first, last }, ... } (at least one page).
function Data.paginate(heights, avail, gap_before, keep)
    local pages, i, n = {}, 1, #heights
    gap_before, keep = gap_before or {}, keep or {}
    while i <= n do
        local used, j = 0, i
        while j <= n do
            local h = heights[j] + (j > i and (gap_before[j] or 0) or 0)
            if used + h > avail and j > i then break end
            used = used + h
            j = j + 1
        end
        local last = j - 1
        while last > i and keep[last] do last = last - 1 end
        table.insert(pages, { first = i, last = last })
        i = last + 1
    end
    if #pages == 0 then pages[1] = { first = 1, last = 0 } end
    return pages
end

--- KOReader's statistics limits (its settings "statistics", defaults 5 s and 120 s).
function Data.statsLimits()
    local s = rawget(_G, "G_reader_settings")
    local t = s and s.readSetting and s:readSetting("statistics")
    t = type(t) == "table" and t or {}
    return tonumber(t.min_sec) or 5, tonumber(t.max_sec) or 120
end

--- How «min oggi» is counted (Tascabile request 9, LM-113): KOReader's own rules.
function Data.todayNote(min_sec, max_sec)
    min_sec, max_sec = tonumber(min_sec) or 5, tonumber(max_sec) or 120
    local max_txt = max_sec % 60 == 0 and (max_sec / 60 == 1 and "1 minuto" or (max_sec / 60) .. " minuti")
        or (max_sec .. " secondi")
    return "I minuti di oggi vengono dalle statistiche di KOReader.\n\n"
        .. "Il tempo di una pagina si conta quando la giri. Una pagina rimasta aperta meno di "
        .. min_sec .. " secondi non conta; oltre " .. max_txt .. " conta " .. max_txt .. ".\n\n"
        .. "KOReader salva il tempo quando chiudi il libro o il dispositivo va in sospensione. "
        .. "Le soglie si cambiano nelle impostazioni delle statistiche di lettura di KOReader."
end

--- Milliseconds since `t0` (from Data.now()), for the log: big libraries are
-- measured on the device from crash.log. nil without KOReader's clock (tests).
function Data.now()
    local T = req("ui/time")
    return T and type(T.now) == "function" and T.now() or nil
end
function Data.sinceMs(t0)
    local T = req("ui/time")
    if not (t0 and T and type(T.since) == "function" and type(T.to_ms) == "function") then return nil end
    return T.to_ms(T.since(t0))
end
Data.LOG_MIN_ITEMS = 500

--- Scan of `root`, reused for `max_age` seconds (0 = always fresh; the Libreria
-- rescans on every open, the Home reuses that result).
Data.SCAN_TTL = 300
function Data.scanCached(root, max_age, env)
    local now = os.time()
    local c = Data._scan
    if c and c.root == root and max_age and max_age > 0 and now - c.at <= max_age then return c.items end
    local items, info = Data.scanBooks(root, env)
    Data._scan = { root = root, at = now, items = items, info = info }
    return items
end

--- True when the last scan of `root` is older than SCAN_TTL (or the clock went back).
function Data.scanIsOld(root)
    local c, now = Data._scan, os.time()
    return c ~= nil and c.root == root and (now - c.at > Data.SCAN_TTL or now < c.at)
end

--- Pure: two scans with the same files and dates (in any order).
function Data.sameScan(a, b)
    if #a ~= #b then return false end
    local seen = {}
    for _, it in ipairs(a) do seen[it.file] = it.mtime end
    for _, it in ipairs(b) do if seen[it.file] ~= it.mtime then return false end end
    return true
end

--- The order of the Home shelves: newest additions first (file date), then by title.
function Data.shelfOrder(items)
    local sorted = {}
    for i, it in ipairs(items or {}) do sorted[i] = it end
    local tk = Data.titleKeys(sorted)
    table.sort(sorted, function(a, b)
        if a.mtime ~= b.mtime then return a.mtime > b.mtime end
        return tk[a] < tk[b]
    end)
    return sorted
end

--- Home shelves, in Data.shelfOrder, optionally only books never opened.
-- opts = { n, unread_only, status_of, exclude = fn(file) -> bool, sorted = the items
-- already in order, exists = fn(file) -> bool (a scan of some time ago) }
function Data.shelf(items, opts)
    opts = opts or {}
    local n = opts.n or 8
    local status_of = opts.status_of or Data.status
    local out = {}
    for _, it in ipairs(opts.sorted or Data.shelfOrder(items)) do
        if #out >= n then break end
        local ok = not (opts.exclude and opts.exclude(it.file))
        if ok and opts.unread_only then
            -- 4.10.17 (D87): by status only: a book marked «Da leggere» stays in
            -- KOReader's history and still belongs here
            ok = status_of(it.file) == "new"
        end
        if ok and opts.exists and not Data.isExt(it.file) then ok = opts.exists(it.file) end
        if ok then table.insert(out, it.file) end
    end
    return out
end

--- fn(file) -> true for files that belong to a provider's item, or nil.
-- The registered providers decide with `owns` (by registered path). 4.10.25 (D89): no
-- fallback on Tascabile's download folder (Tascabile 0.36 registers as a provider).
function Data.hiddenFn(_fm)
    local R = registry()
    if not (R and R.hasProviders()) then return nil end
    return function(f) return R.owns(f) or false end
end

--- The books of a scan that no provider owns. Second value: true when a file a provider
-- owned (at the last look at this scan) is nobody's now: chapters deleted, or left to the user.
local function ownBooks(items, hide)
    local scan = Data._scan
    if not hide then return items end
    local out, was, released = {}, scan and scan.items == items and scan.owned or {}, false
    local owned = {}
    for _, it in ipairs(items) do
        if hide(it.file) then
            owned[it.file] = true
        else
            released = released or was[it.file] == true
            out[#out + 1] = it
        end
    end
    if scan and scan.items == items then scan.owned = owned end
    return out, released
end

--- Scanned books minus provider files, plus one entry per provider item. A scan already
-- done is not good after a provider let go of a file (it may be deleted): done again.
function Data.libraryItems(root, max_age, fm)
    local out = {}
    local hide = Data.hiddenFn(fm)
    if root then
        local books, released = ownBooks(Data.scanCached(root, max_age), hide)
        if released then books = ownBooks(Data.scanCached(root, 0), hide) end
        for _, it in ipairs(books) do table.insert(out, it) end
    end
    for _, e in ipairs(Data.externalEntries()) do table.insert(out, e) end
    return out
end

--- Most recently read first: ReadHistory files (provider files left out) merged
-- with provider items by their `recent_time`. Returns up to n paths.
function Data.recentEntries(n, fm)
    local RH = req("readhistory")
    local hide = Data.hiddenFn(fm)
    local list = {}
    if RH and type(RH.hist) == "table" then
        for _, item in ipairs(RH.hist) do
            if #list >= n then break end
            local fp = type(item) == "table" and item.file
            if type(fp) == "string" and not item.dim and not (hide and hide(fp)) and fileExists(fp) then
                table.insert(list, { file = fp, time = tonumber(item.time) or 0, order = #list })
            end
        end
    end
    local base = #list
    for i, e in ipairs(Data.externalEntries()) do
        local t = tonumber(e.ext.item.recent_time)
        if t and t > 0 then table.insert(list, { file = e.file, time = t, order = base + i }) end
    end
    table.sort(list, function(a, b)
        if a.time ~= b.time then return a.time > b.time end
        return a.order < b.order
    end)
    local out = {}
    for i = 1, math.min(n, #list) do out[i] = list[i].file end
    return out
end

--- { [file] = last read time } from ReadHistory.
function Data.lastReadMap()
    local RH = req("readhistory")
    local map = {}
    if RH and type(RH.hist) == "table" then
        for _, item in ipairs(RH.hist) do
            if type(item) == "table" and item.file then map[item.file] = tonumber(item.time) or 0 end
        end
    end
    return map
end

--- Home folder of the library (KOReader setting), or nil. 4.17.1 (L-7): nil also on a Kindle
-- without one (librimela/firstrun could not create «books»), never the whole Kindle.
function Data.homeDir()
    local s = rawget(_G, "G_reader_settings")
    local home = s and s.readSetting and s:readSetting("home_dir")
    if type(home) == "string" and home ~= "" then return home end
    local Device = req("device")
    if Device and Device.isKindle and Device:isKindle() then return nil end
    if Device and type(Device.home_dir) == "string" then return Device.home_dir end
    return nil
end

--- Name of a folder for people: its last part ("/mnt/us/documents" -> "documents"). Pure.
function Data.folderName(path)
    if type(path) ~= "string" or path == "" then return nil end
    local name = path:gsub("/+$", ""):match("([^/]+)$")
    return name
end

--- LM-026: texts of the empty Libreria (pure). filtered = there are books, but
-- not with these filters / this search. tab = "books" | "manga" | "comics" when only
-- the tab narrows the list (no filter to take away).
Data.EMPTY_TAB = { books = "Nessun libro in Libreria", manga = "Nessun manga in Libreria",
    comics = "Nessun comic in Libreria" }
function Data.emptyLibraryText(filtered, query, root, tab)
    if filtered then
        if query then
            return { icon = "search", title = "Nessun risultato", text = "Nessun libro corrisponde a «" .. query .. "»." }
        end
        if Data.EMPTY_TAB[tab] then
            return { icon = "library", title = Data.EMPTY_TAB[tab], text = "Quelli che aggiungi compariranno qui." }
        end
        return { icon = "filter", title = "Nessun libro con questi filtri", text = "Cambia o togli i filtri per vedere gli altri libri." }
    end
    local name = Data.folderName(root)
    if not name then
        return { icon = "folder", title = "Cartella dei libri non impostata",
            text = "Sceglila nel menu di KOReader, alla voce della cartella home." }
    end
    return { icon = "library", title = "La Libreria è vuota",
        text = "Copia i libri nella cartella «" .. name .. "» del lettore: compariranno qui." }
end
