--[[
LibriMela 4 - data for the standalone Home, read from KOReader's own sources
(never a second book database):
  * ReadHistory.hist                  recent books, most recent first
  * BookInfoManager (Cover Browser)   title, authors, cached cover
  * DocSettings / BookList            percent_finished, status (sidecar .sdr)
  * statistics.sqlite3                today's reading time and the streak
Every source is optional: when one is missing the value is nil and the Home
hides what it cannot show (no invented numbers).
APIs checked on KOReader master (dec. 2026): frontend/readhistory.lua,
frontend/ui/widget/booklist.lua, frontend/docsettings.lua,
plugins/coverbrowser.koplugin/bookinfomanager.lua,
plugins/statistics.koplugin/main.lua (page_stat_data: start_time, duration).
--]]
local logger = require("logger")

local Data = {}

local function req(name)
    local ok, m = pcall(require, name)
    if ok and type(m) == "table" then return m end
    return nil
end

local function fileExists(path)
    local lfs = req("libs/libkoreader-lfs")
    if lfs and lfs.attributes then return lfs.attributes(path, "mode") == "file" end
    local f = io.open(path, "rb")
    if f then f:close(); return true end
    return false
end
Data._fileExists = fileExists

--- "Libro" | "Fumetto" | "PDF" from the extension.
-- Content providers (librimela/content/registry): items get a pseudo path
-- "librimela-ext://<provider>/<key>" so the lists can mix them with files.
-- Nothing is ever written at that path.
Data.EXT = "librimela-ext://"
local function registry() return req("librimela/content/registry") end
local function encodeKey(k)
    return (tostring(k):gsub("[^%w%-_.:]", function(c) return string.format("%%%02X", c:byte()) end))
end
function Data.isExt(f) return type(f) == "string" and f:sub(1, #Data.EXT) == Data.EXT end
function Data.extPath(pid, key) return Data.EXT .. pid .. "/" .. encodeKey(key) end

--- provider, item of a pseudo path (nil when the provider or the item is gone).
function Data.extLookup(f)
    if not Data.isExt(f) then return nil end
    local R = registry()
    if not R then return nil end
    local pid, enc = f:sub(#Data.EXT + 1):match("^([^/]+)/(.*)$")
    local p = pid and R.get(pid)
    if not p then return nil end
    for _, it in ipairs(R.items(pid)) do
        if encodeKey(it.key) == enc then return p, it end
    end
end

--- Library entries of every provider: { file, mtime, ext = { provider, item } }.
function Data.externalEntries()
    local R = registry()
    local out = {}
    if not R then return out end
    for _, e in ipairs(R.allItems()) do
        table.insert(out, { file = Data.extPath(e.provider.id, e.item.key),
            mtime = tonumber(e.item.added_time) or 0, ext = e })
    end
    return out
end

function Data.kind(fp)
    if Data.isExt(fp) then
        local _, it = Data.extLookup(fp)
        return (it and (it.kind == "manga" or it.kind == "comic")) and "Fumetto" or "Libro"
    end
    local ext = (tostring(fp):match("%.([^%./]+)$") or ""):lower()
    if ext == "cbz" or ext == "cbr" or ext == "cb7" or ext == "cbt" then return "Fumetto" end
    if ext == "pdf" or ext == "djvu" then return "PDF" end
    return "Libro"
end

function Data.fileTitle(fp)
    if Data.isExt(fp) then
        local _, it = Data.extLookup(fp)
        return it and it.title or ""
    end
    return (tostring(fp):match("([^/]+)%.[^%./]+$")) or tostring(fp):match("([^/]+)$") or tostring(fp)
end

--------------------------------------------------------------------------
-- Recent books
--------------------------------------------------------------------------

--- Up to n existing files from the reading history, most recent first.
function Data.recentFiles(n)
    local RH = req("readhistory")
    local out = {}
    if not (RH and type(RH.hist) == "table") then return out end
    for _, item in ipairs(RH.hist) do
        if #out >= n then break end
        local fp = type(item) == "table" and item.file
        if type(fp) == "string" and not item.dim and fileExists(fp) then
            table.insert(out, fp)
        end
    end
    return out
end

local function bim()
    -- the Cover Browser plugin folder is on package.path once it is loaded
    return req("bookinfomanager")
end
Data._bim = bim

--- Title, authors, percent (0..1 or nil), status, kind.
function Data.bookInfo(fp)
    if Data.isExt(fp) then
        local _, it = Data.extLookup(fp)
        it = it or {}
        return { title = it.title or "", authors = it.authors, percent = nil, caption = it.caption,
            status = it.unread and "new" or "reading", kind = Data.kind(fp), search_text = it.search_text,
            has_cover = it.cover_file ~= nil, indexed = true, ext = true }
    end
    local info = { file = fp, kind = Data.kind(fp) }
    local BIM = bim()
    if BIM and type(BIM.getBookInfo) == "function" then
        local ok, bi = pcall(BIM.getBookInfo, BIM, fp, false)
        if ok and type(bi) == "table" then
            info.title = bi.title
            info.authors = bi.authors
            info.has_cover = bi.has_cover and true or false
            info.indexed = true
        end
    end
    local BookList = req("ui/widget/booklist")
    if BookList and type(BookList.getBookInfo) == "function" then
        local ok, b = pcall(BookList.getBookInfo, fp)
        if ok and type(b) == "table" then
            info.percent = tonumber(b.percent_finished)
            info.status = b.been_opened and b.status or "new"
        end
    end
    if info.percent == nil or not info.title then
        local DS = req("docsettings")
        if DS and type(DS.hasSidecarFile) == "function" and DS:hasSidecarFile(fp) then
            local ok, ds = pcall(DS.open, DS, fp)
            if ok and ds then
                if info.percent == nil then info.percent = tonumber(ds:readSetting("percent_finished")) end
                local props = ds:readSetting("doc_props")
                if not info.title and type(props) == "table" then
                    info.title = props.title
                    info.authors = info.authors or props.authors
                end
                if not info.status then
                    local summary = ds:readSetting("summary")
                    info.status = type(summary) == "table" and summary.status or "reading"
                end
            end
        end
    end
    if type(info.title) ~= "string" or info.title == "" then info.title = Data.fileTitle(fp) end
    if type(info.authors) == "string" then
        info.authors = info.authors:gsub("\n", ", ")
    else
        info.authors = nil
    end
    return info
end

--- Cover blitbuffer scaled to fit w x h (caller owns it), or nil.
-- Only the Cover Browser cache is used: no document is opened here.
function Data.cover(fp, w, h)
    if Data.isExt(fp) then
        local _, it = Data.extLookup(fp)
        return Data.imageFile(it and it.cover_file, w, h)
    end
    local BIM = bim()
    if not (BIM and type(BIM.getBookInfo) == "function") then return nil end
    local ok, bi = pcall(BIM.getBookInfo, BIM, fp, true)
    if not (ok and type(bi) == "table" and bi.cover_bb) then return nil end
    local bb = bi.cover_bb
    local RenderImage = req("ui/renderimage")
    local bw, bh = bb:getWidth(), bb:getHeight()
    if RenderImage and bw > 0 and bh > 0 then
        local s = math.min(w / bw, h / bh)
        local nw, nh = math.max(1, math.floor(bw * s)), math.max(1, math.floor(bh * s))
        local ok2, scaled = pcall(RenderImage.scaleBlitBuffer, RenderImage, bb, nw, nh, true)
        if ok2 and scaled then return scaled end
    end
    return bb
end

--- Image file (provider covers) scaled to fit w×h, or nil. Local files only.
function Data.imageFile(path, w, h)
    if type(path) ~= "string" or path == "" or not fileExists(path) then return nil end
    local RenderImage = req("ui/renderimage")
    if not RenderImage then return nil end
    local ok, bb = pcall(RenderImage.renderImageFile, RenderImage, path, false)
    if not (ok and bb) then return nil end
    local bw, bh = bb:getWidth(), bb:getHeight()
    if bw <= 0 or bh <= 0 then return bb end
    local s = math.min(w / bw, h / bh)
    local nw, nh = math.max(1, math.floor(bw * s)), math.max(1, math.floor(bh * s))
    local ok2, scaled = pcall(RenderImage.scaleBlitBuffer, RenderImage, bb, nw, nh, true)
    return ok2 and scaled or bb
end

--- Ask the Cover Browser to index files not in its cache yet (background
-- subprocess, as the mosaic view does). Returns true if a job started.
function Data.indexInBackground(files, cover_w, cover_h)
    local BIM = bim()
    if not (BIM and type(BIM.extractInBackground) == "function") or #files == 0 then return false end
    local list = {}
    for _, fp in ipairs(files) do
        table.insert(list, { filepath = fp, cover_specs = { max_cover_w = cover_w, max_cover_h = cover_h } })
    end
    local ok, launched = pcall(BIM.extractInBackground, BIM, list)
    if not ok then logger.warn("LibriMela: background indexing failed", launched) end
    return ok and launched and true or false
end

function Data.isIndexing()
    local BIM = bim()
    if not (BIM and type(BIM.isExtractingInBackground) == "function") then return false end
    local ok, r = pcall(BIM.isExtractingInBackground, BIM)
    return ok and r and true or false
end

--------------------------------------------------------------------------
-- Local library: scan of the home folder (read only, rebuilt on demand)
--------------------------------------------------------------------------
Data.SCAN_MAX_FILES = 3000
Data.SCAN_MAX_DEPTH = 8

--- Books under `root`: { { file, mtime }, ... } (no order).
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
    local out = {}
    if not (dir and attr and type(root) == "string") then return out end
    local function walk(path, depth)
        if depth > Data.SCAN_MAX_DEPTH or #out >= Data.SCAN_MAX_FILES then return end
        local ok, iter, state = pcall(dir, path)
        if not ok or not iter then return end
        for name in iter, state do
            if #out >= Data.SCAN_MAX_FILES then break end
            if name ~= "." and name ~= ".." and name:sub(1, 1) ~= "." then
                local full = path .. "/" .. name
                local a = attr(full)
                if a and a.mode == "directory" then
                    -- sidecar folders are KOReader's, not books
                    if not name:match("%.sdr$") then walk(full, depth + 1) end
                elseif a and a.mode == "file" and has_provider(full) then
                    table.insert(out, { file = full, mtime = tonumber(a.modification) or 0 })
                end
            end
        end
    end
    walk(root:gsub("/$", ""), 0)
    return out
end

-- D4.3: main filters as Apple Books' library (PDF are books; the format is a
-- secondary filter). Manga vs comics: a provider says it (item.kind); a local
-- comic file is a manga when its path says so or KOReader reads it right-to-left.
Data.FILTERS = { "all", "books", "manga", "comics" }
Data.FILTER_LABELS = { all = "Tutti", books = "Libri", manga = "Manga", comics = "Comics" }
Data.SORTS = { "recent", "title", "author", "added" }
Data.SORT_LABELS = { recent = "Recenti", title = "Titolo", author = "Autore", added = "Aggiunti" }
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
function Data.rtlSetting(fp)
    local DS = req("docsettings")
    if not (DS and type(DS.hasSidecarFile) == "function" and DS:hasSidecarFile(fp)) then return nil end
    local ok, ds = pcall(DS.open, DS, fp)
    if not (ok and ds) then return nil end
    return ds:readSetting("inverse_reading_order")
end

--- "books" | "manga" | "comics". rtl_of(fp) (default Data.rtlSetting) is asked
-- only for local comic files whose path doesn't say "manga".
function Data.category(fp, rtl_of)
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
    local function title(it) return Data.fileTitle(it.file):lower() end
    if sort == "title" then
        table.sort(out, function(a, b) return title(a) < title(b) end)
    elseif sort == "author" then
        -- by author (accents and case ignored), then title; books without an author last
        authors_of = authors_of or function(f) return (Data.bookInfo(f) or {}).authors end
        local key = {}
        for _, it in ipairs(out) do
            local au = authors_of(it.file)
            key[it] = (type(au) == "string" and au ~= "") and Data.fold(au) or "­"
        end
        table.sort(out, function(a, b)
            if key[a] ~= key[b] then return key[a] < key[b] end
            return title(a) < title(b)
        end)
    elseif sort == "added" then
        table.sort(out, function(a, b)
            if a.mtime ~= b.mtime then return a.mtime > b.mtime end
            return title(a) < title(b)
        end)
    else -- recent: read books first (most recent), then the others by date added
        local function rt(it) return last_read[it.file] or (it.ext and tonumber(it.ext.item.recent_time)) or 0 end
        table.sort(out, function(a, b)
            local ra, rb = rt(a), rt(b)
            if ra ~= rb then return ra > rb end
            if a.mtime ~= b.mtime then return a.mtime > b.mtime end
            return title(a) < title(b)
        end)
    end
    return out
end

-- Reading status, as KOReader's BookList: "new" (never opened, no sidecar),
-- "reading", "abandoned" (on hold), "complete".
Data.STATUSES = { "any", "reading", "new", "complete" }
Data.STATUS_LABELS = { any = "Tutti gli stati", reading = "In lettura", new = "Da leggere", complete = "Terminati" }

function Data.status(fp)
    if Data.isExt(fp) then
        local _, it = Data.extLookup(fp)
        return (it and it.unread) and "new" or "reading"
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
local ACCENTS = { ["à"] = "a", ["á"] = "a", ["â"] = "a", ["ä"] = "a", ["è"] = "e", ["é"] = "e", ["ê"] = "e",
    ["ë"] = "e", ["ì"] = "i", ["í"] = "i", ["î"] = "i", ["ï"] = "i", ["ò"] = "o", ["ó"] = "o", ["ô"] = "o",
    ["ö"] = "o", ["ù"] = "u", ["ú"] = "u", ["û"] = "u", ["ü"] = "u", ["ç"] = "c", ["ñ"] = "n",
    ["À"] = "a", ["Á"] = "a", ["È"] = "e", ["É"] = "e", ["Ì"] = "i", ["Í"] = "i", ["Ò"] = "o", ["Ó"] = "o",
    ["Ù"] = "u", ["Ú"] = "u" }
function Data.fold(s)
    s = tostring(s or ""):lower()
    for k, v in pairs(ACCENTS) do s = s:gsub(k, v) end
    return s
end

--- Items matching a reading status and a text query (title, authors, file name).
-- opts = { status = "any"|..., query = string|nil,
--          status_of = fn(file) (default Data.status), info_of = fn(file) (default Data.bookInfo) }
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
            local info = info_of(it.file) or {}
            local hay = Data.fold(table.concat({ info.title or "", info.authors or "", info.search_text or "",
                Data.fileTitle(it.file) }, " "))
            for _, w in ipairs(words) do
                if not hay:find(w, 1, true) then ok = false; break end
            end
        end
        if ok then table.insert(out, it) end
    end
    return out
end

--- Secondary filters (the "Filtri" sheet). opts = { format = "any"|"epub"|"pdf"|"other",
-- collection = name|nil, in_collection = fn(file, name) -> bool, offline_only = bool }
-- Provider items have no format and no collection: a format or a collection hides
-- them; "offline only" hides those whose provider said offline = false.
function Data.refine(items, opts)
    opts = opts or {}
    local fmt = Data.FORMAT_LABELS[opts.format] and opts.format or "any"
    local coll = opts.collection
    if fmt == "any" and not coll and not opts.offline_only then return items end
    local out = {}
    for _, it in ipairs(items) do
        local ok = true
        if fmt ~= "any" then ok = Data.format(it.file) == fmt end
        if ok and coll then ok = not it.ext and opts.in_collection ~= nil and opts.in_collection(it.file, coll) == true end
        if ok and opts.offline_only and it.ext then ok = it.ext.item.offline ~= false end
        if ok then table.insert(out, it) end
    end
    return out
end

--- KOReader's collections, read only: { { id, label }, ... } ("favorites" first).
function Data.collections()
    local RC = req("readcollection")
    if not (RC and type(RC.coll) == "table") then return {} end
    local out = {}
    for name in pairs(RC.coll) do
        if name ~= "favorites" then table.insert(out, { id = name, label = name }) end
    end
    table.sort(out, function(a, b) return Data.fold(a.label) < Data.fold(b.label) end)
    if RC.coll.favorites then table.insert(out, 1, { id = "favorites", label = "Preferiti" }) end
    return out
end

function Data.inCollection(fp, name)
    local RC = req("readcollection")
    if not (RC and type(RC.isFileInCollection) == "function") then return false end
    local ok, yes = pcall(RC.isFileInCollection, RC, fp, name)
    return ok and yes or false
end

--- Add to / remove from KOReader's Favorites (the user's own tap). Returns the new state.
function Data.toggleFavorite(fp)
    local RC = req("readcollection")
    if not (RC and type(RC.coll) == "table" and RC.coll.favorites) or Data.isExt(fp) then return nil end
    if Data.inCollection(fp, "favorites") then
        RC:removeItem(fp, "favorites")
        return false
    end
    local ok = pcall(RC.addItem, RC, fp, "favorites")
    if not ok then return nil end
    RC:write({ favorites = true })
    return true
end

--- Scan of `root`, reused for `max_age` seconds (0 = always fresh; the Libreria
-- rescans on every open, the Home reuses that result).
Data.SCAN_TTL = 300
function Data.scanCached(root, max_age, env)
    local now = os.time()
    local c = Data._scan
    if c and c.root == root and max_age and max_age > 0 and now - c.at <= max_age then return c.items end
    local items = Data.scanBooks(root, env)
    Data._scan = { root = root, at = now, items = items }
    return items
end

--- Home shelves: newest additions first (file date), optionally only books never
-- opened. opts = { n, unread_only, last_read, status_of, exclude = fn(file) -> bool }
function Data.shelf(items, opts)
    opts = opts or {}
    local n = opts.n or 8
    local last_read = opts.last_read or {}
    local status_of = opts.status_of or Data.status
    local sorted = {}
    for i, it in ipairs(items or {}) do sorted[i] = it end
    local function title(it) return Data.fileTitle(it.file):lower() end
    table.sort(sorted, function(a, b)
        if a.mtime ~= b.mtime then return a.mtime > b.mtime end
        return title(a) < title(b)
    end)
    local out = {}
    for _, it in ipairs(sorted) do
        if #out >= n then break end
        local ok = not (opts.exclude and opts.exclude(it.file))
        if ok and opts.unread_only then
            ok = not last_read[it.file] and status_of(it.file) == "new"
        end
        if ok then table.insert(out, it.file) end
    end
    return out
end

--- Files managed by another plugin, kept out of the Home shelves: today the
-- chapters Tascabile downloads (its download folder, read only). Replaced by
-- the Content Provider API's `owns` in Milestone C. Returns fn(file) or nil.
function Data.externalFiles(fm)
    local ok, dir = pcall(function()
        if not fm then
            local FM = req("apps/filemanager/filemanager")
            fm = FM and FM.instance
        end
        local t = fm and fm.tascabile
        local ctx = t and t._shared and t._shared.ctx
        return ctx and type(ctx.download_dir) == "function" and ctx:download_dir() or nil
    end)
    if not ok or type(dir) ~= "string" or dir == "" then return nil end
    local prefix = dir:gsub("/+$", "") .. "/"
    return function(f) return f:sub(1, #prefix) == prefix end
end

--- fn(file) -> true for files that belong to a provider's item, or nil.
-- A registered "tascabile" provider decides with `owns` (by registered path);
-- an older Tascabile without LibriMela support falls back to its download folder.
function Data.hiddenFn(fm)
    local R = registry()
    local any = R and R.hasProviders()
    local dl = not (R and R.get("tascabile")) and Data.externalFiles(fm) or nil
    if not any and not dl then return nil end
    return function(f) return (any and R.owns(f)) or (dl and dl(f)) or false end
end

--- Scanned books minus provider files, plus one entry per provider item.
function Data.libraryItems(root, max_age, fm)
    local out = {}
    local hide = Data.hiddenFn(fm)
    if root then
        for _, it in ipairs(Data.scanCached(root, max_age)) do
            if not (hide and hide(it.file)) then table.insert(out, it) end
        end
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

--- Home folder of the library (KOReader setting), or nil.
function Data.homeDir()
    local s = rawget(_G, "G_reader_settings")
    local home = s and s.readSetting and s:readSetting("home_dir")
    if type(home) == "string" and home ~= "" then return home end
    local Device = req("device")
    if Device and type(Device.home_dir) == "string" then return Device.home_dir end
    return nil
end

--------------------------------------------------------------------------
-- Reading statistics (statistics plugin database, read only)
--------------------------------------------------------------------------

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

local function dayBefore(d)
    local y, m, dd = d:match("^(%d+)-(%d+)-(%d+)$")
    local t = os.time{ year = tonumber(y), month = tonumber(m), day = tonumber(dd), hour = 12 }
    return os.date("%Y-%m-%d", t - 86400)
end
Data._dayBefore = dayBefore

--- { today_secs, streak } or nil if the statistics database is not there.
function Data.readingStats()
    local DataStorage = req("datastorage")
    if not DataStorage then return nil end
    local db = DataStorage:getSettingsDir() .. "/statistics.sqlite3"
    if not fileExists(db) then return nil end
    local SQ3 = req("lua-ljsqlite3/init")
    if not SQ3 then return nil end
    local ok, res = pcall(function()
        local conn = SQ3.open(db)
        local now_t = os.date("*t")
        local start_today = os.time() - (now_t.hour * 3600 + now_t.min * 60 + now_t.sec)
        local secs = conn:rowexec(string.format(
            "SELECT sum(duration) FROM page_stat_data WHERE start_time >= %d;", start_today))
        local days = {}
        local since = start_today - 400 * 86400
        local rows = conn:exec(string.format(
            "SELECT DISTINCT date(start_time, 'unixepoch', 'localtime') FROM page_stat_data WHERE start_time >= %d;",
            since))
        if rows and rows[1] then
            for _, d in ipairs(rows[1]) do table.insert(days, tostring(d)) end
        end
        conn:close()
        return { today_secs = tonumber(secs) or 0,
                 streak = Data.streak(days, os.date("%Y-%m-%d"), dayBefore) }
    end)
    if not ok then
        logger.warn("LibriMela: statistics not readable", res)
        return nil
    end
    return res
end

--------------------------------------------------------------------------
-- Reading Insights (statistics.sqlite3 of KOReader's Statistics plugin, read only)
--------------------------------------------------------------------------
local function parseDay(d)
    local y, m, dd = tostring(d):match("^(%d+)-(%d+)-(%d+)$")
    if not y then return nil end
    return os.time{ year = tonumber(y), month = tonumber(m), day = tonumber(dd), hour = 12 }
end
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
function Data.formatDuration(secs)
    local m = math.floor((tonumber(secs) or 0) / 60 + 0.5)
    if m < 60 then return m .. " min" end
    return string.format("%d h %02d min", math.floor(m / 60), m % 60)
end

--- Everything the Statistics screen shows, or nil without the statistics database.
-- { summary (Data.summarize), books_week, books_month, books_year,
--   top = { { title, authors, secs }, ... } (last 7 days, at most 3) }
function Data.readingInsights()
    local DataStorage = req("datastorage")
    if not DataStorage then return nil end
    local db = DataStorage:getSettingsDir() .. "/statistics.sqlite3"
    if not fileExists(db) then return nil end
    local SQ3 = req("lua-ljsqlite3/init")
    if not SQ3 then return nil end
    local ok, res = pcall(function()
        local conn = SQ3.open(db)
        local today = os.date("%Y-%m-%d")
        local t = os.date("*t")
        local start_today = os.time() - (t.hour * 3600 + t.min * 60 + t.sec)
        local function count(since)
            return tonumber(conn:rowexec(string.format(
                "SELECT count(DISTINCT id_book) FROM page_stat_data WHERE start_time >= %d;", since))) or 0
        end
        local rows = {}
        local r = conn:exec(string.format([[
            SELECT date(start_time, 'unixepoch', 'localtime') AS d, sum(duration)
            FROM page_stat_data WHERE start_time >= %d GROUP BY d;]], start_today - 400 * 86400))
        if r and r[1] then
            for i = 1, #r[1] do table.insert(rows, { day = tostring(r[1][i]), secs = tonumber(r[2][i]) or 0 }) end
        end
        local week_start = start_today - 6 * 86400
        local month_start = os.time{ year = t.year, month = t.month, day = 1, hour = 0 }
        local year_start = os.time{ year = t.year, month = 1, day = 1, hour = 0 }
        local top = {}
        local tr = conn:exec(string.format([[
            SELECT b.title, b.authors, sum(p.duration) AS s FROM page_stat_data p
            JOIN book b ON b.id = p.id_book WHERE p.start_time >= %d
            GROUP BY p.id_book ORDER BY s DESC LIMIT 3;]], week_start))
        if tr and tr[1] then
            for i = 1, #tr[1] do
                table.insert(top, { title = tostring(tr[1][i] or ""), authors = tr[2][i] and tostring(tr[2][i]) or nil,
                    secs = tonumber(tr[3][i]) or 0 })
            end
        end
        local out = { summary = Data.summarize(rows, today), books_week = count(week_start),
            books_month = count(month_start), books_year = count(year_start), top = top }
        conn:close()
        return out
    end)
    if not ok then
        logger.warn("LibriMela: statistics not readable", res)
        return nil
    end
    return res
end

--------------------------------------------------------------------------
-- Goals and history (D3)
--------------------------------------------------------------------------
Data.DAILY_GOALS = { 0, 5, 10, 15, 20, 30, 45, 60 }   -- minutes (setting home_daily_goal_min)
Data.YEARLY_GOALS = { 0, 6, 12, 24, 36, 52 }         -- books (setting home_yearly_goal_books)

--- Text of a goal choice.
function Data.goalLabel(kind, v)
    if kind == "daily" then
        return v == 0 and "Nessun obiettivo (solo i minuti di oggi)" or (v .. " minuti al giorno")
    end
    return v == 0 and "Nessun obiettivo (solo i libri finiti)" or (v .. " libri all'anno")
end

Data.MONTHS = { "gennaio", "febbraio", "marzo", "aprile", "maggio", "giugno", "luglio",
    "agosto", "settembre", "ottobre", "novembre", "dicembre" }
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

--- Books finished in `year`: entries = { { status, modified = "YYYY-MM-DD", title } }
-- (KOReader writes summary.modified when the status changes). Returns count, titles.
function Data.countFinished(entries, year)
    local prefix = tostring(year) .. "-"
    local n, titles = 0, {}
    for _, e in ipairs(entries or {}) do
        if e.status == "complete" and type(e.modified) == "string" and e.modified:sub(1, #prefix) == prefix then
            n = n + 1
            table.insert(titles, e.title)
        end
    end
    return n, titles
end

Data.FINISHED_MAX = 2000 -- history entries looked at (sidecars are small, but on E-Ink time counts)

--- Status entries of the books in KOReader's history (sidecar summary, read only).
function Data.historyStatuses()
    local RH, DS = req("readhistory"), req("docsettings")
    local out = {}
    if not (RH and type(RH.hist) == "table" and DS) then return out end
    for i, item in ipairs(RH.hist) do
        if i > Data.FINISHED_MAX then break end
        local fp = type(item) == "table" and item.file
        if type(fp) == "string" and not Data.isExt(fp) and DS:hasSidecarFile(fp) then
            local ok, ds = pcall(DS.open, DS, fp)
            local summary = ok and ds and ds:readSetting("summary")
            if type(summary) == "table" and summary.status == "complete" then
                local props = ds:readSetting("doc_props")
                local title = type(props) == "table" and props.title ~= "" and props.title or nil
                table.insert(out, { status = summary.status, modified = summary.modified,
                    title = title or Data.fileTitle(fp) })
            end
        end
    end
    return out
end

--- "Continua a leggere": the first n entries whose status is not "complete";
-- the others (finished ones included) keep their order for the Recenti shelf.
function Data.continueSplit(entries, n, status_of)
    status_of = status_of or Data.status
    local cont, rest = {}, {}
    for _, fp in ipairs(entries or {}) do
        if #cont < n and status_of(fp) ~= "complete" then
            table.insert(cont, fp)
        else
            table.insert(rest, fp)
        end
    end
    return cont, rest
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
    local DataStorage = req("datastorage")
    if not DataStorage then return nil end
    local db = DataStorage:getSettingsDir() .. "/statistics.sqlite3"
    if not fileExists(db) then return nil end
    local SQ3 = req("lua-ljsqlite3/init")
    if not SQ3 then return nil end
    local ok, res = pcall(function()
        local conn = SQ3.open(db)
        local from = os.time{ year = y, month = m, day = d, hour = 0 }
        local to = os.time{ year = y, month = m, day = d + 1, hour = 0 }
        local out = { secs = 0, pages = 0, books = {} }
        local r = conn:exec(string.format([[
            SELECT b.title, sum(p.duration) AS s, count(DISTINCT p.page) FROM page_stat_data p
            JOIN book b ON b.id = p.id_book WHERE p.start_time >= %d AND p.start_time < %d
            GROUP BY p.id_book ORDER BY s DESC;]], from, to))
        if r and r[1] then
            for i = 1, #r[1] do
                local secs = tonumber(r[2][i]) or 0
                out.secs = out.secs + secs
                out.pages = out.pages + (tonumber(r[3][i]) or 0)
                table.insert(out.books, { title = tostring(r[1][i] or ""), secs = secs })
            end
        end
        conn:close()
        return out
    end)
    if not ok then
        logger.warn("LibriMela: day detail not readable", res)
        return nil
    end
    return res
end

return Data
