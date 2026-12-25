--[[
LibriMela 4 - data of the interface (librimela/standalone/data.lua): the books of the home
folder (scan, read only), their category and their order.
--]]
local logger = require("logger")
local Data = require("librimela/standalone/data/base")
local req = Data._req
local bim = Data._bim

-- E (4.9): 10000 files (3000 before). Measured on a PC: 71 ms for the scan and
-- 85 ms for the sort of 10000 books, see TEST_RESULTS «Fase E».
Data.SCAN_MAX_FILES = 10000
Data.SCAN_MAX_DEPTH = 8
-- entries looked at, in all, to tell whether folders below SCAN_MAX_DEPTH hold books
Data.DEEP_BUDGET = 2000

-- 4.17.1 (L-7): what KOReader can open and is not a book: pictures, logs, scripts
Data.NOT_BOOKS = {}
for ext in ("png jpg jpeg gif webp svg bmp tif tiff jp2 j2k jxr hdp wdp pam pbm pgm pnm ppm log sh py"):gmatch("%S+") do
    Data.NOT_BOOKS[ext] = true
end
function Data.isBookName(name)
    local lower = name:lower()
    return not (Data.NOT_BOOKS[lower:match("%.([^%.]+)$") or ""] or lower:match("%.log%.zip$"))
end

-- folders of the Kindle's system and of its extensions, in its root
Data.KINDLE_SYSTEM = { system = true, extensions = true, mrpackages = true, libkh = true, mkk = true, usbnet = true,
    linkss = true, linkfonts = true, fonts = true, voice = true, screenshots = true, python = true, python3 = true }

--- Folders the scan never enters: fn(full, name, depth) -> bool. KOReader's own (program
-- and data, wherever they are) and, from the Kindle's root, the system's. `attr` as in scanBooks.
function Data.skipFolder(root, attr)
    local own = {}
    local ffiutil, DS, lfs = req("ffi/util"), req("datastorage"), req("libs/libkoreader-lfs")
    local function add(p)
        if type(p) ~= "string" then return end
        own[p] = true
        if ffiutil and ffiutil.realpath then
            local ok, r = pcall(ffiutil.realpath, p)
            if ok and r then own[r] = true end
        end
    end
    if DS and DS.getDataDir then add(DS:getDataDir()) end
    if lfs and lfs.currentdir then add(lfs.currentdir()) end
    local Device = req("device")
    local kindle = Device and Device.isKindle and Device:isKindle() and Device.home_dir == root
    return function(full, name, depth)
        if own[full] then return true end
        if kindle and depth == 0 and Data.KINDLE_SYSTEM[name:lower()] then return true end
        -- another copy, or the same one seen through another path
        return name:lower() == "koreader"
            and (attr(full .. "/reader.lua") or attr(full .. "/settings.reader.lua")) ~= nil
    end
end

--- Books under `root`: { { file, mtime }, ... } (no order), and what the limits left out:
-- { truncated = more files than SCAN_MAX_FILES, too_deep = folders below SCAN_MAX_DEPTH }
-- (4.10.7, G3: no book disappears without a word, see Data.limitNotice).
-- env (tests): { dir = iterator(path), attr = function(path) -> {mode, modification}, has_provider = fn }
function Data.scanBooks(root, env)
    env = env or {}
    local lfs = req("libs/libkoreader-lfs")
    local dir = env.dir or (lfs and lfs.dir)
    local attr = env.attr or (lfs and function(p) return lfs.attributes(p) end)
    local has_provider = env.has_provider
    if not has_provider then
        local DR = req("document/documentregistry")
        has_provider = DR and function(p) return DR:hasProvider(p) end or function() return false end
    end
    local out, info = {}, { truncated = false, too_deep = false }
    if not (dir and attr and type(root) == "string") then return out, info end
    root = root:gsub("(.)/+$", "%1")
    local skip = Data.skipFolder(root, attr)
    -- 4.10.9: is there a book in this folder or below? (stops at the first one; after
    -- DEEP_BUDGET entries it answers yes, so a book is never left out without a word)
    local budget = Data.DEEP_BUDGET
    local function hasBook(path)
        local ok, iter, state = pcall(dir, path)
        if not ok or not iter then return false end
        local subdirs = {}
        for name in iter, state do
            if name:sub(1, 1) ~= "." and not name:match("%.sdr$") then
                budget = budget - 1
                if budget < 0 then return true end
                local full = path .. "/" .. name
                local a = attr(full)
                if a and a.mode == "directory" then
                    if not skip(full, name) then subdirs[#subdirs + 1] = full end
                elseif a and a.mode == "file" and Data.isBookName(name) and has_provider(full) then
                    return true
                end
            end
        end
        for _, sub in ipairs(subdirs) do
            if hasBook(sub) then return true end
        end
        return false
    end
    local function walk(path, depth)
        if depth > Data.SCAN_MAX_DEPTH then
            -- 4.10.9: said only when the folder left out holds books
            if not info.too_deep and hasBook(path) then info.too_deep = true end
            return
        end
        -- 4.10.9: at the limit the walk goes on until a further book is found (the check in
        -- the loop): an empty folder after the last book is not "more files"
        local ok, iter, state = pcall(dir, path)
        if not ok or not iter then return end
        for name in iter, state do
            -- sidecar folders are KOReader's, not books: told by the name, before asking the disk
            if name:sub(1, 1) ~= "." and not name:match("%.sdr$") then
                local full = path .. "/" .. name
                local a = attr(full)
                if a and a.mode == "directory" then
                    if not skip(full, name, depth) then walk(full, depth + 1) end
                elseif a and a.mode == "file" and Data.isBookName(name) and has_provider(full) then
                    if #out >= Data.SCAN_MAX_FILES then info.truncated = true; break end
                    table.insert(out, { file = full, mtime = tonumber(a.modification) or 0 })
                end
            end
            if info.truncated then break end
        end
    end
    walk(root, 0)
    return out, info
end

--- One line for the Libreria when a limit left books out, or nil.
function Data.limitNotice(info)
    if type(info) ~= "table" then return nil end
    local parts = {}
    if info.truncated then
        parts[#parts + 1] = string.format("Mostrati i primi %s file: la cartella dei libri ne contiene di più",
            Data.thousands(Data.SCAN_MAX_FILES))
    end
    if info.too_deep then
        parts[#parts + 1] = string.format("cartelle oltre %d livelli non lette", Data.SCAN_MAX_DEPTH)
    end
    if #parts == 0 then return nil end
    local s = table.concat(parts, "; ")
    return s:sub(1, 1):upper() .. s:sub(2) .. "."
end

--- 10000 -> "10 000" (Italian thousands, thin space not available in every font).
function Data.thousands(n)
    local s = tostring(math.floor(tonumber(n) or 0))
    local out = s:reverse():gsub("(%d%d%d)", "%1 "):reverse()
    return (out:gsub("^ ", ""))
end

-- D4.3: main filters as Apple Books' library (PDF are books; the format is a
-- secondary filter). Manga vs comics: a provider says it (item.kind); a local
-- comic file is a manga when its path says so or KOReader reads it right-to-left.
Data.FILTERS = { "all", "books", "manga", "comics" }
Data.FILTER_LABELS = { all = "Tutti", books = "Libri", manga = "Manga", comics = "Comics" }
-- 4.10.10: «Aggiornati» (T-05, parity with the Libreria of Tascabile)
Data.SORTS = { "recent", "title", "author", "added", "updated" }
Data.SORT_LABELS = { recent = "Recenti", title = "Titolo", author = "Autore", added = "Aggiunti",
    updated = "Aggiornati" }
Data.FORMATS = { "any", "epub", "pdf", "other" }
Data.FORMAT_LABELS = { any = "Tutti", epub = "EPUB", pdf = "PDF", other = "Altri" }
Data.COLS = { 3, 4, 5 }

--- File format: "epub" | "pdf" | "other" (provider items: nil, they are not files).
function Data.format(fp)
    if Data.isExt(fp) then return nil end
    local ext = (tostring(fp):match("%.([^%./]+)$") or ""):lower()
    if ext == "epub" or ext == "kepub" then return "epub" end
    if ext == "pdf" then return "pdf" end
    return "other"
end

--- A local comic read right-to-left in KOReader (sidecar, read only), or nil.
-- 4.10.19 (review LM-core M8): the reading direction of each comic, remembered
-- with its sidecar's path, mtime and size: filters, sorts and searches read the
-- sidecar again only when KOReader saved it again.
Data._rtl_memo = {}
function Data.rtlSetting(fp)
    local DS = req("docsettings")
    if not DS then return nil end
    local sidecar
    if type(DS.findSidecarFile) == "function" then sidecar = DS:findSidecarFile(fp)
    elseif type(DS.hasSidecarFile) == "function" then sidecar = DS:hasSidecarFile(fp) end
    if not sidecar then return nil end
    local lfs = type(sidecar) == "string" and req("libs/libkoreader-lfs")
    local a = lfs and type(lfs.attributes) == "function" and lfs.attributes(sidecar)
    local m = Data._rtl_memo[fp]
    if type(a) == "table" and m and m.sidecar == sidecar and m.mtime == a.modification and m.size == a.size then
        return m.value
    end
    local ok, ds = pcall(DS.open, DS, fp)
    if not (ok and ds) then return nil end
    local v = ds:readSetting("inverse_reading_order")
    if type(a) == "table" then
        Data._rtl_memo[fp] = { sidecar = sidecar, mtime = a.modification, size = a.size, value = v }
    end
    return v
end

--- "books" | "manga" | "comics". rtl_of(fp) (default Data.rtlSetting) is asked
-- only for local comic files whose path doesn't say "manga".
function Data.category(fp, rtl_of)
    local forced = Data.categoryOverride(fp)
    if forced then return forced end
    if Data.isExt(fp) then
        local _, it = Data.extLookup(fp)
        local k = it and it.kind
        if k == "manga" then return "manga" end
        if k == "comic" then return "comics" end
        return "books"
    end
    if Data.kind(fp) ~= "Fumetto" then return "books" end
    if Data.fold(fp):find("manga", 1, true) then return "manga" end
    if (rtl_of or Data.rtlSetting)(fp) == true then return "manga" end
    return "comics"
end

--- Category chosen by the user for a local file (D4.10, "Categoria" in the book's
-- actions), or nil = automatic. Saved in librimela.lua (library_category).
Data.CATEGORY_KEY = "library_category"
Data.CATEGORIES = { "books", "manga", "comics" }
local function validCategory(c) return c == "books" or c == "manga" or c == "comics" end
function Data.categoryOverride(fp)
    local S = req("librimela/settings")
    local t = S and S.read(Data.CATEGORY_KEY)
    local c = type(t) == "table" and t[fp] or nil
    return validCategory(c) and c or nil
end

--- Set (or clear with nil) the category of a local file; provider items keep their
-- provider's kind. Returns true when saved.
function Data.setCategory(fp, cat)
    local S = req("librimela/settings")
    if not S or Data.isExt(fp) or type(fp) ~= "string" then return false end
    local t = S.read(Data.CATEGORY_KEY)
    local n = {}
    if type(t) == "table" then for k, v in pairs(t) do n[k] = v end end
    n[fp] = validCategory(cat) and cat or nil
    S.save(Data.CATEGORY_KEY, next(n) and n or nil)
    S.flush()
    return true
end

--- Kind shown under a cover: "Manga", "Fumetto", "PDF" or "Libro" (follows the category).
function Data.kindLabel(fp, rtl_of)
    local cat = Data.category(fp, rtl_of)
    if cat == "manga" then return "Manga" end
    if cat == "comics" then return "Fumetto" end
    local k = Data.kind(fp)
    return k == "Fumetto" and "Libro" or k
end

--- Filter by kind and sort. `last_read` = { [file] = time } from the history.
-- `authors_of(file)` (sort "author"; default: Data.bookInfo) is asked once per item.
function Data.arrange(items, filter, sort, last_read, authors_of, rtl_of)
    local out = {}
    local valid = Data.FILTER_LABELS[filter] and filter ~= "all"
    for _, it in ipairs(items) do
        if not valid or Data.category(it.file, rtl_of) == filter then
            table.insert(out, it)
        end
    end
    last_read = last_read or {}
    -- E (4.9): keys computed once per book, not at every comparison (10000 books:
    -- 1.3-1.9 s of sorting on a PC before, see TEST_RESULTS «Fase E»)
    local tk = Data.titleKeys(out, (sort == "title" or sort == "author") and Data.shownTitles() or nil)
    local function byTitle(a, b) return tk[a] < tk[b] end
    if sort == "title" then
        table.sort(out, byTitle)
    elseif sort == "author" then
        -- by author (accents and case ignored), then title; books without an author last
        authors_of = authors_of or function(f) return (Data.bookInfo(f) or {}).authors end
        local key = {}
        for _, it in ipairs(out) do
            local au = authors_of(it.file)
            key[it] = (type(au) == "string" and au ~= "") and Data.fold(au) or "\255"
        end
        table.sort(out, function(a, b)
            if key[a] ~= key[b] then return key[a] < key[b] end
            return tk[a] < tk[b]
        end)
    elseif sort == "added" then
        table.sort(out, function(a, b)
            if a.mtime ~= b.mtime then return a.mtime > b.mtime end
            return tk[a] < tk[b]
        end)
    elseif sort == "updated" then
        -- 4.10.10: a provider's item by its last new content (updated_time), a local
        -- file by its modification time; an item without updated_time by date added
        local uk = {}
        for _, it in ipairs(out) do uk[it] = tonumber(it.updated) or it.mtime or 0 end
        table.sort(out, function(a, b)
            if uk[a] ~= uk[b] then return uk[a] > uk[b] end
            return tk[a] < tk[b]
        end)
    else -- recent: read books first (most recent), then the others by date added
        local rk = {}
        for _, it in ipairs(out) do
            rk[it] = last_read[it.file] or (it.ext and tonumber(it.ext.item.recent_time)) or 0
        end
        table.sort(out, function(a, b)
            local ra, rb = rk[a], rk[b]
            if ra ~= rb then return ra > rb end
            if a.mtime ~= b.mtime then return a.mtime > b.mtime end
            return tk[a] < tk[b]
        end)
    end
    return out
end

--- authors_of for Data.arrange that remembers each book's authors in `memo`
-- (E, 4.9.1: one metadata read per book while a Libreria stays open; ~0.5 s at
-- 10000 books in the emulator). info_fn(file) -> { authors } (default Data.bookInfo).
function Data.authorsMemo(memo, info_fn)
    info_fn = info_fn or Data.bookInfo
    return function(f)
        local a = memo[f]
        if a == nil then
            a = (info_fn(f) or {}).authors
            if type(a) ~= "string" then a = false end
            memo[f] = a
        end
        return a or nil
    end
end

--- { [file] = title } of the books KOReader's Cover Browser has already looked at: the
-- title the lists show, read in one query (no file is opened, no query per book). A book
-- not looked at yet is missing: it goes by its file name until then. {} without that plugin.
function Data.shownTitles()
    local out = {}
    local BIM = bim()
    if not (BIM and type(BIM.openDbConnection) == "function") then return out end
    local ok, err = pcall(function()
        BIM:openDbConnection()
        local r = BIM.db_conn:exec("SELECT directory, filename, title FROM bookinfo WHERE title IS NOT NULL AND title <> '';")
        for i = 1, r and r[1] and #r[1] or 0 do
            out[tostring(r[1][i]) .. tostring(r[2][i])] = tostring(r[3][i])
        end
    end)
    if not ok then logger.warn("LibriMela: titles not read, file names used", err) end
    return out
end

--- { [item] = title for sorting, no capitals nor accents }, computed once per item.
-- `titles` = Data.shownTitles(); without it (or for a book not in it) the file name.
function Data.titleKeys(items, titles)
    local tk = {}
    for _, it in ipairs(items or {}) do
        tk[it] = Data.fold(titles and titles[it.file] or Data.fileTitle(it.file))
    end
    return tk
end
