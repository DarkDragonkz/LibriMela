--[[
LibriMela - updates from GitHub Releases.

Rules (asked by the owner, 05/12/2026: "se facciamo la release voglio che si
aggiorni dalla release di GitHub"):
  * only the LATEST PUBLISHED release of Updater.REPO (never drafts,
    pre-releases or a branch);
  * the automatic check runs at most once a day and only when Wi-Fi is
    ALREADY connected (it never switches Wi-Fi on); installing always asks;
  * the update ZIP is installed only if its SHA-256 equals the release's
    .sha256 file, it holds the plugin with its essential files, and the
    version written in its _meta.lua equals the release tag;
  * install = extract into a staging folder, swap the plugin folder (the old
    one is put back if anything fails), then copy style tweaks / fonts the
    ZIP carries; then KOReader restarts. Settings, books and notes are never
    touched. The only request is to GitHub's public API: no user data.

KOReader APIs (koreader master, dec. 2026): ssl.https + ltn12 (download),
socketutil (timeouts), json (decode), ffi/sha2 (sha256), ffi/archiver
(Reader:open/iterate/extractToPath, as the core ArchiveViewer plugin),
NetworkMgr:isConnected/runWhenOnline, UIManager:restartKOReader.

Release assets (tools/build.py, .github/workflows/release.yml):
  librimela-update-vX.Y.Z.zip         koreader/plugins/librimela.koplugin/...
                                      koreader/styletweaks/AppleBooks/...
  librimela-update-vX.Y.Z.zip.sha256  "<64 hex>  librimela-update-vX.Y.Z.zip"
--]]
local Updater = {}

Updater.REPO = "DarkDragonkz/LibriMela"
Updater.API = "https://api.github.com/repos/" .. Updater.REPO .. "/releases/latest"
-- the API and github.com redirect asset downloads to GitHub's file hosts
Updater.HOSTS = {
    ["api.github.com"] = true, ["github.com"] = true,
    ["objects.githubusercontent.com"] = true, ["release-assets.githubusercontent.com"] = true,
}
Updater.MAX_ZIP = 25 * 1024 * 1024
Updater.CHECK_INTERVAL = 24 * 3600
Updater.PLUGIN = "librimela.koplugin"
Updater.REQUIRED = { "main.lua", "_meta.lua", "librimela/settings.lua", "librimela/updater.lua" }

--------------------------------------------------------------------------
-- Pure helpers
--------------------------------------------------------------------------

--- "v1.2.3", "1.2.3" or "1.2.3-alpha.1" -> { 1, 2, 3, pre = "alpha.1" }, else nil.
function Updater.parseVersion(text)
    local a, b, c, pre = tostring(text or ""):match("^v?(%d+)%.(%d+)%.(%d+)%-?([%w%.]*)$")
    if not a then return nil end
    return { tonumber(a), tonumber(b), tonumber(c), pre = pre ~= "" and pre or nil }
end

--- Is version `a` newer than `b`? A prerelease (4.0.0-alpha.1) comes before
-- its stable version (4.0.0), as in semver.
function Updater.newer(a, b)
    local va, vb = Updater.parseVersion(a), Updater.parseVersion(b)
    if not va or not vb then return false end
    for i = 1, 3 do
        if va[i] ~= vb[i] then return va[i] > vb[i] end
    end
    if va.pre and vb.pre then return Updater.preNewer(va.pre, vb.pre) end
    return vb.pre ~= nil and va.pre == nil
end

--- Semver order of two prerelease tags: dot-separated parts, numbers compared as
-- numbers (alpha.12 after alpha.9), a number before a word, more parts after fewer.
function Updater.preNewer(a, b)
    local pa, pb = {}, {}
    for p in a:gmatch("[^%.]+") do pa[#pa + 1] = p end
    for p in b:gmatch("[^%.]+") do pb[#pb + 1] = p end
    for i = 1, math.max(#pa, #pb) do
        local x, y = pa[i], pb[i]
        if x == nil then return false end
        if y == nil then return true end
        if x ~= y then
            local nx, ny = tonumber(x), tonumber(y)
            if nx and ny then return nx > ny end
            if nx then return false end
            if ny then return true end
            return x > y
        end
    end
    return false
end

--- Useful fields of a `releases/latest` answer, or nil, message.
function Updater.parseRelease(data)
    if type(data) ~= "table" or type(data.tag_name) ~= "string" then
        return nil, "Risposta di GitHub non valida."
    end
    if data.draft == true or data.prerelease == true then
        return nil, "Nessuna versione stabile pubblicata."
    end
    local tag = data.tag_name
    if not tag:match("^v") or not Updater.parseVersion(tag) then
        return nil, "Versione della release non valida: " .. tag
    end
    local rel = { tag = tag, version = tag:sub(2), notes = type(data.body) == "string" and data.body or "" }
    rel.zip_name = "librimela-update-" .. tag .. ".zip"
    for _, asset in ipairs(type(data.assets) == "table" and data.assets or {}) do
        if type(asset) == "table" and type(asset.browser_download_url) == "string" then
            if asset.name == rel.zip_name then
                rel.zip_url, rel.zip_size = asset.browser_download_url, tonumber(asset.size)
            elseif asset.name == rel.zip_name .. ".sha256" then
                rel.sha_url = asset.browser_download_url
            end
        end
    end
    if not rel.zip_url or not rel.sha_url then
        return nil, "La release " .. tag .. " non contiene il pacchetto di aggiornamento."
    end
    if rel.zip_size and rel.zip_size > Updater.MAX_ZIP then
        return nil, "Pacchetto troppo grande."
    end
    return rel
end

--- "<hex>  <name>" -> hex, name (lower-case hex), else nil.
function Updater.parseSha(text)
    local hex, name = tostring(text or ""):match("^%s*(%x+)%s+%*?(%S+)")
    if not hex or #hex ~= 64 then return nil end
    return hex:lower(), name
end

--- First lines of the release notes, for the confirmation box.
function Updater.excerpt(notes, max_lines)
    local out = {}
    for line in tostring(notes or ""):gsub("\r", ""):gmatch("[^\n]+") do
        line = line:gsub("^#+%s*", ""):gsub("%*%*", "")
        if line:match("%S") then table.insert(out, line) end
        if #out >= (max_lines or 8) then break end
    end
    return table.concat(out, "\n")
end

local function safeRelative(path)
    return type(path) == "string" and path ~= "" and not path:find("..", 1, true)
        and not path:match("^/") and not path:match("^%a:") and not path:find("\\", 1, true)
end
Updater.safeRelative = safeRelative

--------------------------------------------------------------------------
-- I/O (real KOReader implementations; tests pass their own `env`)
--------------------------------------------------------------------------

local function hostOf(url)
    return url:match("^https://([^/:]+)")
end

--- The real environment, built lazily on the device.
function Updater.defaultEnv()
    local env = {}
    -- Body in memory (the update ZIP is small); redirects followed by hand,
    -- https only and only to GitHub's hosts.
    function env.request(url)
        local https = require("ssl.https")
        local ltn12 = require("ltn12")
        local socketutil = require("socketutil")
        local hops = 0
        while true do
            local host = hostOf(url)
            if not host or not Updater.HOSTS[host] then return nil, "Indirizzo non consentito: " .. tostring(url) end
            local chunks = {}
            socketutil:set_timeout(socketutil.FILE_BLOCK_TIMEOUT, socketutil.FILE_TOTAL_TIMEOUT)
            local ok, _, code, headers = pcall(https.request, {
                url = url, method = "GET", redirect = false, sink = ltn12.sink.table(chunks),
                headers = { ["User-Agent"] = "LibriMela-KOReader", ["Accept"] = "application/vnd.github+json" },
            })
            socketutil:reset_timeout()
            if not ok then return nil, "Errore di rete." end
            if (code == 301 or code == 302 or code == 303 or code == 307 or code == 308) and headers and headers.location then
                hops = hops + 1
                if hops > 5 then return nil, "Troppi reindirizzamenti." end
                url = headers.location
            elseif code == 200 then
                local body = table.concat(chunks)
                if #body > Updater.MAX_ZIP then return nil, "Risposta troppo grande." end
                return body
            else
                return nil, "GitHub ha risposto " .. tostring(code) .. "."
            end
        end
    end
    function env.download(url, path)
        local body, err = env.request(url)
        if not body then return nil, err end
        local f, ferr = io.open(path, "wb")
        if not f then return nil, ferr end
        f:write(body)
        f:close()
        return true
    end
    function env.jsonDecode(text)
        local ok, data = pcall(function() return require("json").decode(text) end)
        return ok and data or nil
    end
    function env.sha256File(path)
        local f = io.open(path, "rb")
        if not f then return nil end
        local content = f:read("*a")
        f:close()
        return require("ffi/sha2").sha256(content):lower()
    end
    function env.extract(zip_path, dest_dir)
        local Archiver = require("ffi/archiver")
        local arc = Archiver.Reader:new()
        if not arc:open(zip_path) then return nil, "Archivio non leggibile." end
        local files = {}
        for entry in arc:iterate() do
            if entry.mode == "file" then
                if not safeRelative(entry.path) then arc:close(); return nil, "Percorso non valido nell'archivio." end
                table.insert(files, entry.path)
            end
        end
        for _, p in ipairs(files) do
            if not arc:extractToPath(p, dest_dir .. "/" .. p) then
                arc:close()
                return nil, "Estrazione non riuscita: " .. p
            end
        end
        arc:close()
        return files
    end
    function env.exists(path)
        return require("libs/libkoreader-lfs").attributes(path, "mode")
    end
    function env.readFile(path)
        local f = io.open(path, "rb")
        if not f then return nil end
        local s = f:read("*a")
        f:close()
        return s
    end
    function env.rename(a, b) return os.rename(a, b) end
    function env.purge(path)
        if env.exists(path) then require("ffi/util").purgeDir(path) end
    end
    function env.mkdirs(path) require("util").makePath(path) end
    function env.copy(a, b) require("ffi/util").copyFile(a, b) end
    function env.tempDir()
        return require("datastorage"):getDataDir() .. "/cache/librimela-update"
    end
    function env.dataDir()
        return require("datastorage"):getDataDir()
    end
    return env
end

--------------------------------------------------------------------------
-- Steps
--------------------------------------------------------------------------

--- rel (newer than `current`), or false (up to date), or nil, message.
function Updater.check(env, current)
    local text, err = env.request(Updater.API)
    if not text then return nil, err end
    local rel, perr = Updater.parseRelease(env.jsonDecode(text))
    if not rel then return nil, perr end
    if not Updater.newer(rel.version, current) then return false, rel end
    return rel
end

--- Download + verify. Returns the local ZIP path, or nil, message.
function Updater.download(env, rel)
    local sha_text, err = env.request(rel.sha_url)
    if not sha_text then return nil, "File .sha256 non scaricato: " .. tostring(err) end
    local expected, name = Updater.parseSha(sha_text)
    if not expected or name ~= rel.zip_name then return nil, "File .sha256 della release non valido." end
    local dir = env.tempDir()
    env.purge(dir)
    env.mkdirs(dir)
    local zip = dir .. "/" .. rel.zip_name
    local ok, derr = env.download(rel.zip_url, zip)
    if not ok then return nil, "Pacchetto non scaricato: " .. tostring(derr) end
    local actual = env.sha256File(zip)
    if actual ~= expected then
        env.purge(dir)
        return nil, "Il pacchetto scaricato è danneggiato (SHA-256 diverso): aggiornamento annullato."
    end
    return zip
end

--- Version written in a _meta.lua text.
function Updater.metaVersion(text)
    return tostring(text or ""):match('version%s*=%s*"(%d+%.%d+%.%d+[%w%.%-]*)"')
end

--- Extract, check, swap. `plugin_dir` = the folder of the running plugin.
-- Returns true, or nil, message (the running plugin is then untouched or restored).
function Updater.install(env, zip, rel, plugin_dir)
    local dir = env.tempDir()
    local staging = dir .. "/staging"
    env.purge(staging)
    env.mkdirs(staging)
    local files, err = env.extract(zip, staging)
    if not files then env.purge(dir); return nil, err end
    local new_plugin = staging .. "/koreader/plugins/" .. Updater.PLUGIN
    for _, f in ipairs(Updater.REQUIRED) do
        if env.exists(new_plugin .. "/" .. f) ~= "file" then
            env.purge(dir)
            return nil, "Pacchetto incompleto (manca " .. f .. "): aggiornamento annullato."
        end
    end
    local v = Updater.metaVersion(env.readFile(new_plugin .. "/_meta.lua"))
    if v ~= rel.version then
        env.purge(dir)
        return nil, "La versione nel pacchetto (" .. tostring(v) .. ") non coincide con la release " .. rel.tag .. "."
    end
    -- swap the plugin folder, with rollback
    local old = plugin_dir .. ".old"
    env.purge(old)
    local ok, rerr = env.rename(plugin_dir, old)
    if not ok then env.purge(dir); return nil, "Impossibile spostare la versione installata: " .. tostring(rerr) end
    ok, rerr = env.rename(new_plugin, plugin_dir)
    if not ok then
        env.rename(old, plugin_dir)
        env.purge(dir)
        return nil, "Installazione non riuscita, versione precedente ripristinata: " .. tostring(rerr)
    end
    env.purge(old)
    -- other files the package carries (style tweaks, fonts): copied over, never deleted
    local prefix = "koreader/"
    local plugin_prefix = prefix .. "plugins/" .. Updater.PLUGIN .. "/"
    for _, f in ipairs(files) do
        if f:sub(1, #prefix) == prefix and f:sub(1, #plugin_prefix) ~= plugin_prefix
                and not f:match("^koreader/plugins/") and not f:match("^koreader/settings") then
            local rel_path = f:sub(#prefix + 1)
            local target = env.dataDir() .. "/" .. rel_path
            env.mkdirs((target:match("^(.*)/[^/]+$")))
            env.copy(staging .. "/" .. f, target)
        end
    end
    env.purge(dir)
    return true
end

return Updater
