--[[
LibriMela 4 - data of the interface (librimela/standalone/data.lua): title, authors and
cover of a book (Cover Browser's database, read only), images in memory.
--]]
local logger = require("logger")
local Data = require("librimela/standalone/data/base")
local req = Data._req
local fileExists = Data._fileExists
local registry = Data._registry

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
Data._providerCoverFile = providerCoverFile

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
