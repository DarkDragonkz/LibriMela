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

-- 4.10.19 (review LM-core M7): encoded key -> item, built once per item list. The
-- registry keeps one list per provider until R.changed drops it, so a new list
-- gets a new index; weak keys let the old ones go.
local ext_index = setmetatable({}, { __mode = "k" })

--- provider, item of a pseudo path (nil when the provider or the item is gone).
function Data.extLookup(f)
    if not Data.isExt(f) then return nil end
    local R = registry()
    if not R then return nil end
    local pid, enc = f:sub(#Data.EXT + 1):match("^([^/]+)/(.*)$")
    local p = pid and R.get(pid)
    if not p then return nil end
    local list = R.items(pid)
    local idx = ext_index[list]
    if not idx then
        idx = {}
        for _, it in ipairs(list) do
            local k = encodeKey(it.key)
            if idx[k] == nil then idx[k] = it end -- the first one wins, as the scan did
        end
        ext_index[list] = idx
    end
    local it = idx[enc]
    if it then return p, it end
end

--- Library entries of every provider: { file, mtime, ext = { provider, item } }.
function Data.externalEntries()
    local R = registry()
    local out = {}
    if not R then return out end
    for _, e in ipairs(R.allItems()) do
        table.insert(out, { file = Data.extPath(e.provider.id, e.item.key),
            mtime = tonumber(e.item.added_time) or 0, ext = e,
            -- 4.10.10 (Content API MINOR 2): last new content, for «Aggiornati»
            updated = tonumber(e.item.updated_time) })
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
        local prov, it = Data.extLookup(fp)
        it = it or {}
        local R = req("librimela/content/registry") or {}
        local storage = R.storage and R.storage(it)
        -- S-12 (Content API MINOR 3): the bar of a comic or manga of a provider is the
        -- series; the caption can carry the chapter's own percent
        local plabel = type(it.progress_label) == "string" and it.progress_label ~= "" and it.progress_label
            or ((it.kind == "comic" or it.kind == "manga") and "serie" or nil)
        return { title = it.title or "", authors = it.authors, percent = R.progress and R.progress(it) or nil,
            percent_label = plabel,
            own_status = type(it.status_label) == "string" and it.status_label ~= "" and it.status_label or nil,
            caption = it.caption, status = Data.extStatus(it), kind = Data.kindLabel(fp), search_text = it.search_text,
            has_cover = it.cover_file ~= nil, indexed = true, ext = true,
            source = Data.sourceOf({ ext = { item = it, provider = prov or {} } }),
            offline = R.isOffline and R.isOffline(it) or it.offline, storage = storage,
            storage_label = storage and R.STORAGE_LABEL and R.STORAGE_LABEL[storage] or nil,
            favorite = it.favorite == true, new_count = tonumber(it.new_count) }
    end
    local info = { file = fp, kind = Data.kindLabel(fp) }
    local BIM = bim()
    if BIM and type(BIM.getBookInfo) == "function" then
        local ok, bi = pcall(BIM.getBookInfo, BIM, fp, false)
        if ok and type(bi) == "table" then
            info.title = bi.title
            info.authors = bi.authors
            if type(bi.series) == "string" and bi.series ~= "" then info.series = bi.series end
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
                if not info.series and type(props) == "table" and type(props.series) == "string"
                    and props.series ~= "" then info.series = props.series end
                if not info.status then
                    local summary = ds:readSetting("summary")
                    info.status = type(summary) == "table" and summary.status or "reading"
                end
            end
        end
    end
    if type(info.title) ~= "string" or info.title == "" then info.title = Data.fileTitle(fp) end
    if type(info.authors) == "string" then
        -- KOReader writes one author per line: the first as written («King, Stephen»), for the groups
        info.first_author = info.authors:match("^%s*([^\n]+)")
        info.authors = info.authors:gsub("\n", ", ")
    else
        info.authors = nil
    end
    return info
end

--- True when KOReader renders in colour (its «Color rendering» switch).
-- 4.10.19 (review LM-ui B3): UI.colorOn is the one colour check
function Data.colorOn()
    local UI = req("librimela/ui")
    return UI ~= nil and type(UI.colorOn) == "function" and UI.colorOn() and true or false
end

Data.RGB_TYPES = { "TYPE_BBRGB16", "TYPE_BBRGB24", "TYPE_BBRGB32" }

--- LM-111 (4.8.1): with colour rendering off a cover is shown in greys, as
-- everything else (KOReader's ImageWidget paints an RGB image as it is). A colour
-- blitbuffer becomes an 8-bit grey one (the colour one is freed); others stay.
function Data.grayCover(bb, color_on, Blitbuffer)
    if not bb or color_on then return bb end
    Blitbuffer = Blitbuffer or req("ffi/blitbuffer")
    if not (Blitbuffer and type(bb.getType) == "function") then return bb end
    local t, rgb = bb:getType(), false
    for _, k in ipairs(Data.RGB_TYPES) do
        if Blitbuffer[k] ~= nil and t == Blitbuffer[k] then rgb = true end
    end
    if not rgb then return bb end
    local ok, g = pcall(function()
        local w, h = bb:getWidth(), bb:getHeight()
        local out = Blitbuffer.new(w, h, Blitbuffer.TYPE_BB8)
        out:blitFrom(bb, 0, 0, 0, 0, w, h)
        return out
    end)
    if not (ok and g) then return bb end
    if type(bb.free) == "function" then bb:free() end
    return g
end

-- The colours of a cover, for the screen in use.
local function finishCover(bb)
    local color = Data.colorOn()
    bb = Data.grayCover(bb, color)
    -- 4.10.28: «Correzione colori» (the thumbnail is a fresh copy scaled for this cell)
    if bb and color then
        local CF = req("librimela/colorfix")
        if CF then CF.saturate(bb) end
    end
    return bb
end

--- 4.10.29: an image file (a provider's series cover) ready for a cell, as Data.cover.
function Data.coverFile(path, w, h)
    return finishCover(Data.imageFile(path, w, h))
end

--- 4.10.30 (review of 4.10.29, N3): what the content provider says about one of its
-- files, kept for the life of a screen (Data.newScreen, a change of the provider's items),
-- so a screen asks the provider once per file. nil when nobody describes it.
Data._desc = {}
local desc_listening = false
function Data.newScreen() Data._desc = {} end
function Data.describe(fp)
    if type(fp) ~= "string" then return nil end
    local m = Data._desc[fp]
    if m ~= nil then return m or nil end
    local okR, R = pcall(registry)
    if not (okR and R and R.describe) then return nil end
    if not desc_listening and type(R.onChange) == "function" then
        desc_listening = true
        R.onChange(function() Data._desc = {} end)
    end
    local d = R.describe(fp)
    Data._desc[fp] = d or false
    return d
end

--- 4.15.0 (A-5): the provider item (its pseudo path) a file of a content provider
-- belongs to, e.g. the series of a chapter of Tascabile in the Cronologia, so that file
-- gets the same sheet as the series in the Home (S-04). Found by what the provider says
-- (describe(): series and source) among its items (title and source); nil when the
-- provider does not own or describe the file, or when no item or more than one matches.
function Data.extForFile(fp)
    if type(fp) ~= "string" or Data.isExt(fp) then return nil end
    local R = registry()
    if not (R and type(R.owner) == "function" and type(R.items) == "function") then return nil end
    local p = R.owner(fp)
    local d = p and Data.describe(fp)
    if not (d and type(d.series) == "string") then return nil end
    local found
    for _, it in ipairs(R.items(p.id)) do
        if it.title == d.series and (d.source == nil or it.source == nil or it.source == d.source) then
            if found then return nil end -- two series of that name: not guessed
            found = it
        end
    end
    return found and Data.extPath(p.id, found.key) or nil
end

--- 4.10.29 (Tascabile's question, a defect): the series cover a content provider
-- gives for one of its files (describe().cover_file), or nil.
local function providerCoverFile(fp)
    local d = Data.describe(fp)
    return d and d.cover_file or nil
end

-- 4.10.12: a thumbnail cached for a smaller place (Cover Browser's list view keeps
-- squares as tall as a row) was enlarged to the cell, and looked blurred. As the
-- mosaic of Cover Browser does, such a book is extracted again at the size needed,
-- once per session and size (no loop when the new thumbnail is not bigger).
Data._cover_want = {}  -- fp -> { w, h } to ask for at the next indexInBackground
Data._cover_tried = {} -- fp -> widest thumbnail already asked for in this session

function Data.coverStale(BIM, bi, fp, w, h)
    if not (bi.has_cover and not bi.ignore_cover and type(BIM.isCachedCoverInvalid) == "function") then return false end
    local tried = Data._cover_tried[fp]
    if tried and tried >= w then return false end
    local ok, bad = pcall(BIM.isCachedCoverInvalid, bi, { max_cover_w = w, max_cover_h = h })
    if not (ok and bad) then return false end
    local want = Data._cover_want[fp]
    if not want or want.w < w then Data._cover_want[fp] = { w = w, h = h } end
    return true
end

function Data.colorCover(fp, w, h)
    if Data.isExt(fp) then
        local _, it = Data.extLookup(fp)
        return Data.imageFile(it and it.cover_file, w, h)
    end
    -- 4.10.29: a chapter of a content provider shows its series cover, not the
    -- thumbnail of its first page; a missing or unreadable file falls back to it
    local pc = providerCoverFile(fp)
    if pc then
        local bb = Data.imageFile(pc, w, h)
        if bb then return bb end
    end
    local BIM = bim()
    if not (BIM and type(BIM.getBookInfo) == "function") then return nil end
    local ok, bi = pcall(BIM.getBookInfo, BIM, fp, true)
    if ok and bi == nil then -- never indexed: asked at the size of this cell, once
        local want = Data._cover_want[fp]
        if not want or want.w < w then Data._cover_want[fp] = { w = w, h = h } end
    end
    if not (ok and type(bi) == "table" and bi.cover_bb) then return nil end
    local bb = bi.cover_bb
    local stale = Data.coverStale(BIM, bi, fp, w, h)
    local RenderImage = req("ui/renderimage")
    local bw, bh = bb:getWidth(), bb:getHeight()
    if RenderImage and bw > 0 and bh > 0 then
        local s = math.min(w / bw, h / bh)
        local nw, nh = math.max(1, math.floor(bw * s)), math.max(1, math.floor(bh * s))
        local ok2, scaled = pcall(RenderImage.scaleBlitBuffer, RenderImage, bb, nw, nh, true)
        if ok2 and scaled then return scaled, stale end
    end
    return bb, stale
end

--- Image file (provider covers) scaled to fit w×h, or nil (caller owns it). Local
-- files only. 4.10.30 (review of 4.10.29, N2 and N8): files over Data.IMAGE_MAX_BYTES
-- are not decoded; a scaled image is kept (Data.IMAGE_CACHE_MAX of them, by path,
-- size and file date), so the rows of one series decode its cover once.
Data.IMAGE_MAX_BYTES = 4 * 1024 * 1024 -- Tascabile keeps covers up to 2 MB
Data.IMAGE_CACHE_MAX = 24
-- memory of the kept covers (4.10.31, review of 4.10.30, R5). 4.10.32 (review of 4.10.31,
-- S4): a ceiling per cover and a total that holds a screen of the 3-column grid with
-- WebP covers (RGB32, about 825 KB each)
Data.IMAGE_CACHE_BYTES = 16 * 1024 * 1024
Data.IMAGE_ITEM_BYTES = 3 * 1024 * 1024
Data._images = {} -- list, most recent last: { key, bb, bytes }

local function bbBytes(bb)
    if not bb then return 0 end
    local ok, n = pcall(function() return tonumber(bb.stride) * bb:getHeight() end)
    if ok and n and n > 0 then return n end
    local okw, w = pcall(bb.getWidth, bb)
    local okh, h = pcall(bb.getHeight, bb)
    return (okw and okh and tonumber(w) and tonumber(h)) and w * h * 4 or 0
end

local function imagesTrim()
    local total = 0
    for _, c in ipairs(Data._images) do total = total + (c.bytes or 0) end
    while #Data._images > 0 and (#Data._images > Data.IMAGE_CACHE_MAX or total > Data.IMAGE_CACHE_BYTES) do
        local old = table.remove(Data._images, 1)
        total = total - (old.bytes or 0)
        if old.bb and type(old.bb.free) == "function" then pcall(old.bb.free, old.bb) end
    end
end

--- 4.10.31 (R5): free the kept covers (a book opens: the memory goes to the reader).
function Data.freeImages()
    for _, c in ipairs(Data._images) do
        if c.bb and type(c.bb.free) == "function" then pcall(c.bb.free, c.bb) end
    end
    Data._images = {}
end

local function imageCached(key)
    for i, c in ipairs(Data._images) do
        if c.key == key then
            table.remove(Data._images, i)
            table.insert(Data._images, c)
            return c
        end
    end
end

local function imageKeep(key, bb)
    if not (bb and type(bb.copy) == "function") then return end
    local bytes = bbBytes(bb)
    if bytes > Data.IMAGE_ITEM_BYTES or bytes > Data.IMAGE_CACHE_BYTES then return end -- too big to keep
    table.insert(Data._images, { key = key, bb = bb, bytes = bytes })
    imagesTrim()
    return true
end

-- What tells one drawn cover of a book from another: the file, the cell, the thumbnail of
-- the Cover Browser cache and the colours. nil for the covers a provider gives (kept by
-- imageFile) and for books without a thumbnail. Second value: Data.coverStale.
local COVER_SIGN = { "filesize", "filemtime", "cover_sizetag", "cover_w", "cover_h", "ignore_cover" }
local function bookCoverKey(fp, w, h)
    if Data.isExt(fp) or providerCoverFile(fp) then return nil end
    local BIM = bim()
    if not (BIM and type(BIM.getBookInfo) == "function") then return nil end
    local ok, bi = pcall(BIM.getBookInfo, BIM, fp, false) -- without the picture
    if not (ok and type(bi) == "table" and bi.has_cover and bi.cover_w) then return nil end
    local color = Data.colorOn()
    local CF = color and req("librimela/colorfix")
    local parts = { "book", fp, tostring(w), tostring(h), tostring(color), CF and tostring(CF.params().id) or "" }
    for _, k in ipairs(COVER_SIGN) do parts[#parts + 1] = tostring(bi[k]) end
    return table.concat(parts, "\n"), Data.coverStale(BIM, bi, fp, w, h)
end

--- Cover blitbuffer scaled to fit w x h (caller owns it), or nil; second value: true
-- when the cached thumbnail is smaller than w x h and the book should be indexed again
-- (Data.coverStale). Only the Cover Browser cache is used: no document is opened here.
-- The covers of the last screens are kept (Data._images): a redraw does not read them again.
function Data.cover(fp, w, h)
    local key, stale = bookCoverKey(fp, w, h)
    local c = key and imageCached(key)
    if c and c.bb then
        local ok, copy = pcall(c.bb.copy, c.bb)
        if ok and copy then return copy, stale end
    end
    local bb
    bb, stale = Data.colorCover(fp, w, h)
    bb = finishCover(bb)
    if key and bb and imageKeep(key, bb) then
        local ok, copy = pcall(bb.copy, bb)
        if ok and copy then return copy, stale end
        table.remove(Data._images) -- the caller frees it
    end
    return bb, stale
end

--- The thumbnails were made again: the kept covers of the books are not good any more
-- (the same size can hold another picture).
function Data.forgetBookCovers()
    for i = #Data._images, 1, -1 do
        local c = Data._images[i]
        if c.key:sub(1, 5) == "book\n" then
            table.remove(Data._images, i)
            if c.bb and type(c.bb.free) == "function" then pcall(c.bb.free, c.bb) end
        end
    end
end

local function imageDecode(path, w, h)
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

function Data.imageFile(path, w, h)
    if type(path) ~= "string" or path == "" or not fileExists(path) then return nil end
    local lfs = req("libs/libkoreader-lfs")
    local a = lfs and type(lfs.attributes) == "function" and lfs.attributes(path) or nil
    if a and tonumber(a.size) and a.size > Data.IMAGE_MAX_BYTES then return nil end
    local key = table.concat({ path, tostring(w), tostring(h), tostring(a and a.size), tostring(a and a.modification) }, "\n")
    local c = imageCached(key)
    if c then
        if not c.bb then return nil end
        local ok, copy = pcall(c.bb.copy, c.bb)
        if ok and copy then return copy end
    end
    local bb = imageDecode(path, w, h)
    if bb and type(bb.copy) == "function" then
        local bytes = bbBytes(bb)
        if bytes > Data.IMAGE_ITEM_BYTES or bytes > Data.IMAGE_CACHE_BYTES then return bb end
    end
    if not bb then
        table.insert(Data._images, { key = key, bb = false, bytes = 0 }) -- unreadable: not decoded again
        imagesTrim()
        return nil
    end
    imageKeep(key, bb)
    if type(bb.copy) == "function" then
        local ok, copy = pcall(bb.copy, bb)
        if ok and copy then return copy end
    end
    return bb
end

--- Ask the Cover Browser to index files not in its cache yet, or with a thumbnail too
-- small (background subprocess, as the mosaic view does). Returns true if a job started.
function Data.indexInBackground(files, cover_w, cover_h)
    local BIM = bim()
    if not (BIM and type(BIM.extractInBackground) == "function") or #files == 0 then return false end
    local list, bigger = {}, {}
    for _, fp in ipairs(files) do
        local cw, ch = cover_w, cover_h
        local want = Data._cover_want[fp]
        if want then -- thumbnail too small for its cell (Data.coverStale)
            cw, ch = math.max(cw, want.w), math.max(ch, want.h)
            bigger[fp] = want.w
        end
        table.insert(list, { filepath = fp, cover_specs = { max_cover_w = cw, max_cover_h = ch } })
    end
    local ok, launched = pcall(BIM.extractInBackground, BIM, list)
    if not ok then logger.warn("LibriMela: background indexing failed", launched) end
    launched = ok and launched and true or false
    if launched then -- asked once: kept for a later try when no job started
        for fp, w in pairs(bigger) do
            Data._cover_want[fp] = nil
            Data._cover_tried[fp] = math.max(Data._cover_tried[fp] or 0, w)
        end
    end
    return launched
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

--- Number of books in one of KOReader's collections (0 when it does not exist).
function Data.collectionCount(name)
    local RC = req("readcollection")
    local c = RC and type(RC.coll) == "table" and RC.coll[name]
    if type(c) ~= "table" then return 0 end
    local n = 0
    for _ in pairs(c) do n = n + 1 end
    return n
end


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
Data.GROUP_UNKNOWN = { author = "Autore sconosciuto", series = "Senza serie" }

local function trim(s) return (tostring(s):gsub("^%s+", ""):gsub("%s+$", "")) end

--- Entries in groups, keeping their order inside each group. by = "author" (first
-- author) | "series" (local: the book's series; provider item: a group of its
-- own, titled with its source when the provider gives it). Groups sorted by name,
-- the unknown one last. info_of(file) (default Data.bookInfo).
-- Returns { { label, items = { ... } }, ... }.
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
            unknown = unknown or { label = Data.GROUP_UNKNOWN[by] or "Altro", items = {} }
            g = unknown
        end
        table.insert(g.items, it)
    end
    table.sort(groups, function(a, b) return a._key < b._key end)
    for _, g in ipairs(groups) do g._key = nil end
    if unknown then table.insert(groups, unknown) end
    return groups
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


--- Name of a folder for people: its last part ("/mnt/us/documents" -> "documents"). Pure.
function Data.folderName(path)
    if type(path) ~= "string" or path == "" then return nil end
    local name = path:gsub("/+$", ""):match("([^/]+)$")
    return name
end

--- LM-026: texts of the empty Libreria (pure). filtered = there are books, but
-- not with these filters / this search.
function Data.emptyLibraryText(filtered, query, root)
    if filtered then
        if query then
            return { icon = "search", title = "Nessun risultato", text = "Nessun libro corrisponde a «" .. query .. "»." }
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

return Data
