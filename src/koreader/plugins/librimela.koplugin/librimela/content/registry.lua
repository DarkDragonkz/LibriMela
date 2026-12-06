--[[--
LibriMela Content Provider API (API_VERSION 1).

Other plugins (Tascabile first) list their own content in LibriMela's Home,
Libreria and Cerca without LibriMela knowing anything about them, and without
fake documents on disk. The contract is the same as SimpleUI's external
content extension (API 1), so a provider written for one works with the other.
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
  actions(key, ctx) -> { { text, callback }, ... }  long press   optional
  owns(path)    -> bool: a local file that belongs to one of its items; such
                files are left out of LibriMela's lists       optional
  menu()        -> { { text, callback }, ... }                 optional
  describe(path) -> { series, chapter, source, cover_file }: what an owned
                file is, for the reader drawer (D4.1); no network optional
  search_online(query), search_label ("%1" = query)            optional

Item: key (required), title (required), kind "book"|"manga"|"comic",
caption (LibriMela never computes a percentage for an item), authors,
cover_file, recent_time, added_time, offline, search_text, unread;
since 4.0 D4.10 (optional, API 1 unchanged): source (name of the item's source,
e.g. "MangaWorld": homonymous series of two sources stay apart and the Libreria
filters on it) and new_count (number of new chapters, for "Con capitoli nuovi").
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
    for _, k in ipairs({ "actions", "owns", "menu", "search_online", "describe" }) do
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
        logger.warn("LibriMela: provider refused:", err)
        return nil, err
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

--- Items of one provider (cached; a failing provider gives an empty list).
-- Items without key or title are dropped.
function R.items(id)
    if cache[id] then return cache[id] end
    local p = R.get(id)
    if not p then return {} end
    local ok, list = pcall(p.items)
    if not ok then
        logger.warn("LibriMela: provider", id, "items failed:", list)
        list = {}
    end
    local out = {}
    for _, it in ipairs(type(list) == "table" and list or {}) do
        if type(it) == "table" and it.key ~= nil and type(it.title) == "string" then
            it.key = tostring(it.key)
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

--- SimpleUI compatibility: a fullscreen widget a provider opens from the
-- Libreria. LibriMela keeps its screen underneath, so closing the widget
-- already returns there: nothing to do.
function R.keepLibrary(_widget) end

--- Open an item / run a provider action, never letting an error escape.
function R.open(p, key, origin)
    local ok, err = pcall(p.open, key, { origin = origin })
    if not ok then logger.warn("LibriMela: provider", p.id, "open failed:", err) end
    return ok
end

function R.actions(p, key, origin)
    if not p.actions then return {} end
    local ok, rows = pcall(p.actions, key, { origin = origin })
    if not ok or type(rows) ~= "table" then return {} end
    local out = {}
    for _, r in ipairs(rows) do
        if type(r) == "table" and type(r.text) == "string" and type(r.callback) == "function" then
            table.insert(out, r)
        end
    end
    return out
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

--- Test helper.
function R._reset()
    providers, cache, listeners = {}, {}, {}
end

return R
