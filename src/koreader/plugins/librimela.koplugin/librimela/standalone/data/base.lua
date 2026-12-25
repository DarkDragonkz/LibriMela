--[[
LibriMela 4 - data of the interface (librimela/standalone/data.lua): the table every part adds to,
KOReader modules when present, the items of the content providers, kind and title of a file.
--]]
local Data = {}

local function req(name)
    local ok, m = pcall(require, name)
    if ok and type(m) == "table" then return m end
    return nil
end

Data._req = req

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
Data._registry = registry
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

return Data
