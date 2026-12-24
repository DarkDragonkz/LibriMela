--[[--
LibriMela Content Provider API (API_VERSION 1).

Other plugins (Tascabile first) list their own content in LibriMela's Home,
Libreria and Cerca without LibriMela knowing anything about them, and without
fake documents on disk. The contract started from SimpleUI's external content
extension (API 1); LibriMela no longer integrates SimpleUI (4.10.23, D89).
Full description: docs/development/CONTENT_API.md.

How a plugin finds it (no require, no dependency):

    local reg = package.loaded["librimela/content/registry"]
    if reg and reg.API_VERSION == 1 then reg.register(provider) end

LibriMela loads it when its own plugin is loaded, i.e. before Tascabile's
init (plugins are initialised in path order).

Provider:
  id            word (letters, digits, _ or -), unique        required
  label         string shown in Cerca                         optional
  items()       -> { item, ... }: from memory/local files only, no network;
                cached until changed(id)                       required
  open(key, ctx) tap on an item; ctx = { origin = "library"|"home"|"search" }  required
  actions(key, ctx)  1.0 rows { text, callback }: ignored since 4.10.25 (D89), use
                item_actions + run (MINOR 1)
  owns(path)    -> bool: a local file that belongs to one of its items; such
                files are left out of LibriMela's lists       optional
  menu()        -> { { text, callback }, ... }                 optional
  describe(path) -> { series, chapter, source, cover_file }: what an owned
                file is, for the reader drawer (D4.1); no network optional
  search_online(query), search_label ("%1" = query)            optional
  cover_dir     string: the folder of its cover files (4.10.30); without it
                <KOReader settings>/<id>. A cover_file elsewhere is not used  optional

Item: key (required), title (required), kind "book"|"manga"|"comic",
caption (LibriMela never computes a percentage for an item), authors,
cover_file, recent_time, added_time, offline, search_text, unread;
since 4.0 D4.10 (optional, API 1 unchanged): source (name of the item's source,
e.g. "MangaWorld": homonymous series of two sources stay apart and the Libreria
filters on it) and new_count (number of new chapters, for "Con capitoli nuovi").
since 4.10.10 (MINOR 2, optional): updated_time (seconds, last new content), for
the Libreria order "Aggiornati"; without it the item counts as updated when added.
since 4.11.1 (MINOR 4): items(opts) gets opts = { new_badge = true }: LibriMela shows
new_count itself («1 nuovo», «3 nuovi»), so the caption need not repeat it.
]]

local logger = require("logger")

local R = {}

R.API_VERSION = 1

local providers = {} -- registration order
local cache = {}     -- [id] = items
local listeners = {} -- fn(id)

local function validate(p)
    if type(p) ~= "table" then return "provider must be a table" end
    if type(p.id) ~= "string" or not p.id:match("^[%w_%-]+$") then
        return "provider.id must be a non-empty word (letters, digits, _ or -)"
    end
    if type(p.items) ~= "function" then return "provider.items must be a function" end
    if type(p.open) ~= "function" then return "provider.open must be a function" end
    if p.cover_dir ~= nil and type(p.cover_dir) ~= "string" then return "provider.cover_dir must be a string when provided" end
    for _, k in ipairs({ "actions", "owns", "menu", "search_online", "describe", "item_actions", "run" }) do
        if p[k] ~= nil and type(p[k]) ~= "function" then
            return "provider." .. k .. " must be a function when provided"
        end
    end
end

--- Add a provider (a second registration with the same id replaces the first).
-- Returns true, or nil and the reason.
function R.register(provider)
    local err = validate(provider)
    if err then
        -- 4.10.28: one clear line; the provider's files then show as ordinary books (D89: no fallback)
        local id = type(provider) == "table" and tostring(provider.id) or "?"
        logger.warn("LibriMela: content provider " .. id .. " refused (" .. err
            .. "): its files show as ordinary books until it registers")
        return nil, err
    end
    -- 4.10.31 (review of 4.10.30, R4): a cover folder that is relative or "/" holds no
    -- cover LibriMela uses; the provider is kept, the log says why its covers are missing
    local cd = provider.cover_dir
    if type(cd) == "string" and (cd:sub(1, 1) ~= "/" or cd:gsub("/+$", "") == "") then
        logger.warn("LibriMela: content provider " .. provider.id .. ": cover_dir " .. cd
            .. " is not an absolute folder other than /: its covers are not used")
    end
    for i, p in ipairs(providers) do
        if p.id == provider.id then table.remove(providers, i); break end
    end
    table.insert(providers, provider)
    cache[provider.id] = nil
    R.changed(provider.id)
    return true
end

function R.unregister(id)
    for i, p in ipairs(providers) do
        if p.id == id then
            table.remove(providers, i)
            cache[id] = nil
            R.changed(id)
            return true
        end
    end
    return false
end

function R.providers() return providers end
function R.hasProviders() return #providers > 0 end

function R.get(id)
    for _, p in ipairs(providers) do
        if p.id == id then return p end
    end
end

--- 4.10.30 (review of 4.10.29, N8): the folder of a provider's cover files
-- (provider.cover_dir, else <KOReader settings>/<id>, where Tascabile keeps them).
function R.coverDir(p)
    if type(p) ~= "table" then return nil end
    local dir = p.cover_dir
    if type(dir) ~= "string" or dir == "" then
        local ok, DataStorage = pcall(require, "datastorage")
        if not (ok and type(DataStorage) == "table" and DataStorage.getSettingsDir) then return nil end
        dir = DataStorage:getSettingsDir() .. "/" .. tostring(p.id)
    end
    return (dir:gsub("/+$", ""))
end

-- 4.10.31 (review of 4.10.30, R4): the real path, links followed (KOReader's
-- ffi/util.realpath). A file not there yet (a cover still to download): its folder's
-- real path and its name. nil when the folder is not there either, or (4.10.32, S6) when
-- the path is a link to nothing. Without realpath,
-- the path as written.
local function realPath(path)
    local ok, util = pcall(require, "ffi/util")
    if not (ok and type(util) == "table" and type(util.realpath) == "function") then return path end
    local function rp(p)
        local okr, r = pcall(util.realpath, p)
        if okr and type(r) == "string" and r ~= "" then return r end
    end
    local r = rp(path)
    if r then return r end
    -- 4.10.32 (review of 4.10.31, S6): a link whose target is not there is refused (the
    -- target could appear later, outside the folder)
    local okl, lfs = pcall(require, "libs/libkoreader-lfs")
    if okl and type(lfs) == "table" and type(lfs.symlinkattributes) == "function" then
        local oks, a = pcall(lfs.symlinkattributes, path)
        if oks and type(a) == "table" and a.mode == "link" then return nil end
    end
    local dir, name = path:match("^(.*)/([^/]+)$")
    local rd = dir and dir ~= "" and rp(dir)
    return rd and (rd:gsub("/+$", "") .. "/" .. name) or nil
end

--- A cover_file of provider p that LibriMela uses: an absolute path inside its
-- cover folder, without "." or ".." parts, and (4.10.31, R4) still inside it once links
-- are followed. Other paths are dropped. `real` = table kept by the caller for one list:
-- the cover folder is followed once, not for every item.
function R.coverOk(p, path, real)
    if type(path) ~= "string" or path:sub(1, 1) ~= "/" then return false end
    for part in path:gmatch("[^/]+") do
        if part == "." or part == ".." then return false end
    end
    local dir = R.coverDir(p)
    if not (dir ~= nil and dir ~= "" and path:sub(1, #dir + 1) == dir .. "/") then return false end
    local rdir = real and real[dir]
    if rdir == nil then
        rdir = realPath(dir) or false
        if real then real[dir] = rdir end
    end
    local rpath = rdir and realPath(path)
    if not (rdir and rpath) then return false end
    rdir = rdir:gsub("/+$", "")
    return rdir ~= "" and rpath:sub(1, #rdir + 1) == rdir .. "/"
end

--- Items of one provider (cached; a failing provider gives an empty list).
-- Items without key or title are dropped.
function R.items(id)
    if cache[id] then return cache[id] end
    local p = R.get(id)
    if not p then return {} end
    local ok, list = pcall(p.items, { new_badge = true })
    if not ok then
        logger.warn("LibriMela: provider", id, "items failed:", list)
        list = {}
    end
    local out, real = {}, {}
    for _, it in ipairs(type(list) == "table" and list or {}) do
        if type(it) == "table" and it.key ~= nil and type(it.title) == "string" then
            it.key = tostring(it.key)
            if it.cover_file ~= nil and not R.coverOk(p, it.cover_file, real) then it.cover_file = nil end
            table.insert(out, it)
        end
    end
    cache[id] = out
    return out
end

--- { { provider = p, item = it }, ... } of every provider.
function R.allItems()
    local out = {}
    for _, p in ipairs(providers) do
        for _, it in ipairs(R.items(p.id)) do table.insert(out, { provider = p, item = it }) end
    end
    return out
end

--- The provider that owns a local file, or nil.
function R.owner(path)
    if type(path) ~= "string" then return nil end
    for _, p in ipairs(providers) do
        if p.owns then
            local ok, mine = pcall(p.owns, path)
            if ok and mine then return p end
        end
    end
end

function R.owns(path) return R.owner(path) ~= nil end

--- What a provider says about one of its files: { series=, chapter=, source=, cover_file= }
-- (strings, each optional), or nil. Only providers that own the file are asked.
function R.describe(path)
    local p = R.owner(path)
    if not (p and p.describe) then return nil end
    local ok, d = pcall(p.describe, path)
    if not ok or type(d) ~= "table" then return nil end
    local out = {}
    for _, k in ipairs({ "series", "chapter", "source", "cover_file" }) do
        if type(d[k]) == "string" and d[k] ~= "" then out[k] = d[k] end
    end
    if out.cover_file and not R.coverOk(p, out.cover_file) then out.cover_file = nil end
    return next(out) and out or nil
end

--- Items changed (download, reading, library): drop the cache and tell the
-- screens. `id` nil = every provider.
function R.changed(id)
    if id then cache[id] = nil else cache = {} end
    for _, fn in ipairs(listeners) do pcall(fn, id) end
end

--- Screens listen while they are shown; returns a function that removes the listener.
function R.onChange(fn)
    table.insert(listeners, fn)
    return function()
        for i, f in ipairs(listeners) do
            if f == fn then table.remove(listeners, i); break end
        end
    end
end

--- Open an item / run a provider action, never letting an error escape.
function R.open(p, key, origin)
    local ok, err = pcall(p.open, key, { origin = origin })
    if not ok then logger.warn("LibriMela: provider", p.id, "open failed:", err) end
    return ok
end

--------------------------------------------------------------------------
-- MINOR 1 (LibriMela 4.3.0): declared actions, reading status, storage.
-- 4.10.25 (D89): the 1.0 rows of actions() are no longer shown (Tascabile 0.36
-- declares its actions); a 1.0 provider still registers and opens its items.
--------------------------------------------------------------------------

-- MINOR 2 (LibriMela 4.10.10): optional item field `updated_time` (seconds: when the
-- item last got new content, e.g. a new chapter), for the Libreria order «Aggiornati».
-- MINOR 3 (LibriMela 4.10.37, S-12): optional item field `progress_label` (short name of
-- what `progress` measures, written before the percent of the Continua card); without
-- it a comic or manga is «serie».
-- MINOR 4 (LibriMela 4.11.1): items(opts) with opts.new_badge = true: LibriMela shows
-- new_count itself, the caption need not say «N nuovi» (review 4.10.37 + 0.43.2).
-- MINOR 5 (LibriMela 4.15.0, A-4): optional item field `collections` = list of the names
-- of the provider's collections the item is in; the Libreria's collection filter and the
-- «Raccolte» sheet show them next to KOReader's (before, only «Preferiti» reached them).
-- MINOR 6 (LibriMela 4.17.0, X-5): optional item field `status_label` = the provider's own
-- word for the reading status («In pausa», which `status` can only call "abandoned").
R.MINOR = 6

--- 4.15.0 (MINOR 5): the names of an item's `collections`, as a list of distinct
-- non-empty strings (first one wins); anything else (not a table, names that are not
-- strings) is left out without an error.
function R.itemCollections(it)
    local list = type(it) == "table" and it.collections
    local out, seen = {}, {}
    if type(list) ~= "table" then return out end
    for _, name in ipairs(list) do
        if type(name) == "string" and name ~= "" and not seen[name] then
            seen[name] = true
            out[#out + 1] = name
        end
    end
    return out
end

--- True when `name` is one of the item's `collections` (MINOR 5).
function R.inItemCollection(it, name)
    if type(name) ~= "string" then return false end
    for _, n in ipairs(R.itemCollections(it)) do
        if n == name then return true end
    end
    return false
end

--- Standard action ids, with LibriMela's own text and icon. A provider may
-- give its own `text`; ids outside this list need `text`.
R.ACTION_INFO = {
    open           = { text = "Apri",                    icon = "page" },
    resume         = { text = "Riprendi",                icon = "page" },
    mark_read      = { text = "Segna come letto",        icon = "check" },
    mark_unread    = { text = "Segna come da leggere",   icon = "page" },
    abandon        = { text = "Segna come abbandonata",  icon = "sleep" },
    favorite       = { text = "Aggiungi ai preferiti",   icon = "bookmark" },
    unfavorite     = { text = "Togli dai preferiti",     icon = "bookmark-on" },
    collections    = { text = "Raccolte…",               icon = "collections" },
    library_add    = { text = "Aggiungi alla libreria",  icon = "library" },
    library_remove = { text = "Togli dalla libreria",    icon = "library", destructive = true },
    download       = { text = "Scarica…",                icon = "download" },
    offline        = { text = "Rendi disponibile offline", icon = "download" },
    metadata       = { text = "Modifica i dati…",        icon = "text" },
    info           = { text = "Informazioni",            icon = "more" },
}
R.ACTION_ORDER = { "resume", "open", "mark_read", "mark_unread", "abandon", "favorite", "unfavorite",
    "collections", "library_add", "download", "offline", "metadata", "info", "library_remove" }

--- Reading status of an item: the provider's word, or (1.0) `unread`.
R.STATUSES = { unread = true, reading = true, finished = true, abandoned = true }
function R.itemStatus(it)
    if type(it) ~= "table" then return "reading" end
    if R.STATUSES[it.status] then return it.status end
    return it.unread and "unread" or "reading"
end

--- Where the item lives. saved (kept in the provider's library), downloaded
-- (files on the device), cache (temporary copy, may go), imported (local files
-- the provider adopted), online (nothing on the device). nil = not said;
-- 1.0 `offline` = true/false maps to downloaded/online.
R.STORAGE = { saved = true, downloaded = true, cache = true, imported = true, online = true }
R.STORAGE_LABEL = { saved = "In libreria", downloaded = "Scaricato", cache = "In cache",
    imported = "Importato", online = "Solo online" }
function R.storage(it)
    if type(it) ~= "table" then return nil end
    if R.STORAGE[it.storage] then return it.storage end
    if it.offline == true then return "downloaded" end
    if it.offline == false then return "online" end
end
--- Readable on the device without network? 4.10.6: "saved" is a series in the
--- provider's library *without* chapters on the device, so it is not offline.
function R.isOffline(it)
    local s = R.storage(it)
    if s == nil then return nil end
    return s ~= "online" and s ~= "saved"
end

--- Chapters downloaded or imported on the device (not only cached): the series the
--- provider's own download manager counts. nil when the provider says nothing.
function R.onDevice(it)
    local s = R.storage(it)
    if s == nil then return nil end
    return s == "downloaded" or s == "imported"
end

--- The provider's progress (0..1) or nil: LibriMela shows it, never computes it.
function R.progress(it)
    local v = type(it) == "table" and tonumber(it.progress)
    if v and v >= 0 and v <= 1 then return v end
end

--- Stable id across providers: "<provider>:<key>".
function R.uid(p, key)
    return tostring(type(p) == "table" and p.id or p) .. ":" .. tostring(key)
end

--- What a provider can do: set of action ids. `capabilities` may be a table
-- (list or set) or a function; `open` is always there (4.10.25: actions() is ignored).
function R.capabilities(p)
    local caps = { open = true }
    if type(p) ~= "table" then return caps end
    local c = p.capabilities
    if type(c) == "function" then
        local ok, r = pcall(c)
        c = ok and r or nil
    end
    if type(c) == "table" then
        for k, v in pairs(c) do
            if type(k) == "number" and type(v) == "string" then caps[v] = true
            elseif type(k) == "string" and v then caps[k] = true end
        end
    end
    return caps
end

local function normAction(a)
    if type(a) ~= "table" or type(a.id) ~= "string" or a.id == "" then return nil end
    local info = R.ACTION_INFO[a.id]
    local text = type(a.text) == "string" and a.text ~= "" and a.text or (info and info.text)
    if not text then return nil end
    if a.enabled == false then return nil end
    local confirm = a.confirm
    if confirm == true then confirm = {} end
    if type(confirm) ~= "table" then confirm = nil end
    local destructive = a.destructive
    if destructive == nil then destructive = info and info.destructive or false end
    if destructive and not confirm then confirm = {} end
    return { id = a.id, text = text, icon = type(a.icon) == "string" and a.icon or (info and info.icon),
        destructive = destructive and true or false, confirm = confirm }
end

--- Actions of one item, in LibriMela's order (1.1 declared actions, need `run`;
-- destructive ones last). Never empty: "open".
function R.itemActions(p, key, origin)
    local out, seen = {}, {}
    if type(p) ~= "table" then return out end
    local ctx = { origin = origin }
    if p.item_actions and p.run then
        local ok, list = pcall(p.item_actions, key, ctx)
        if ok and type(list) == "table" then
            local declared = {}
            for _, a in ipairs(list) do
                local n = normAction(a)
                if n and not seen[n.id] then seen[n.id] = true; table.insert(declared, n) end
            end
            local rank = {}
            for i, id in ipairs(R.ACTION_ORDER) do rank[id] = i end
            for i, a in ipairs(declared) do a._i = i end
            table.sort(declared, function(a, b) -- destructive actions always last
                local ra = (a.destructive and 1000 or 0) + (rank[a.id] or 50)
                local rb = (b.destructive and 1000 or 0) + (rank[b.id] or 50)
                if ra ~= rb then return ra < rb end
                return a._i < b._i
            end)
            for _, a in ipairs(declared) do a._i = nil; table.insert(out, a) end
        elseif not ok then
            logger.warn("LibriMela: provider", p.id, "item_actions failed:", list)
        end
    end
    if #out == 0 then table.insert(out, { id = "open", text = R.ACTION_INFO.open.text, icon = "page" }) end
    return out
end

--- A provider error as the user reads it: without "file.lua:12: " in front.
function R.errorText(err)
    local t = tostring(err == nil and "" or err)
    t = t:gsub("^[^\n]-%.lua:%d+: ", "")
    return t
end

--- Run an action. `done(result)` is called once with
-- { ok = bool, error = string?, message = string?, changed = bool? }: when the
-- provider calls back (async), returns a result table (sync) or fails. A
-- provider that returns nothing and never calls back is never waited for.
function R.run(p, key, action, origin, done)
    local fired = false
    local function finish(res)
        if fired then return end
        fired = true
        if type(res) ~= "table" then res = { ok = res ~= false } end
        if res.ok == nil then res.ok = res.error == nil end
        if res.changed and type(p) == "table" then R.changed(p.id) end
        if type(done) == "function" then pcall(done, res) end
    end
    if type(p) ~= "table" or type(action) ~= "table" then return finish{ ok = false, error = "azione non valida" } end
    if action.id == "open" and not (p.run and p.item_actions) then
        return finish{ ok = R.open(p, key, origin) }
    end
    if type(p.run) ~= "function" then return finish{ ok = false, error = "azione non disponibile" } end
    local ok, r = pcall(p.run, key, action.id, { origin = origin }, finish)
    if not ok then
        logger.warn("LibriMela: provider", p.id, "run", action.id, "failed:", r)
        return finish{ ok = false, error = R.errorText(r) }
    end
    if type(r) == "table" then finish(r) end
end

--- Providers that can search their online sources: { { provider, label }, ... }.
function R.onlineSearches(query)
    local out = {}
    for _, p in ipairs(providers) do
        if p.search_online then
            local label = p.search_label or ("Cerca «%1» in " .. (p.label or p.id))
            if query and query ~= "" then
                label = label:gsub("%%1", function() return query end)
            else -- before typing: "Cerca nelle fonti di Tascabile"
                label = label:gsub("%s*«?%%1»?", "")
            end
            table.insert(out, { provider = p, label = label })
        end
    end
    return out
end

--- 4.10.18 (review LM-ui M5): run one online search ({ provider, label } of
-- onlineSearches). A failure goes to the log and the user reads a short message.
-- Returns true, or false when the provider failed.
function R.searchOnline(o, text)
    local p = type(o) == "table" and o.provider
    if type(p) ~= "table" or type(p.search_online) ~= "function" then return false end
    local ok, err = pcall(p.search_online, text)
    if ok then return true end
    logger.warn("LibriMela: provider", p.id, "online search failed:", err)
    local okU, UIManager = pcall(require, "ui/uimanager")
    local okI, InfoMessage = pcall(require, "ui/widget/infomessage")
    if okU and okI then
        UIManager:show(InfoMessage:new{ text = "La ricerca nelle fonti di " .. tostring(p.label or p.id)
            .. " non è riuscita.", timeout = 3 })
    end
    return false
end

--- Test helper.
function R._reset()
    providers, cache, listeners = {}, {}, {}
end

return R
