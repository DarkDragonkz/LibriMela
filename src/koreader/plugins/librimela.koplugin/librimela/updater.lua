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
-- 4.10.7 (S-08): limits on what the package may unpack (today ~115 files, ~1 MB)
Updater.MAX_ENTRIES = 2000
Updater.MAX_UNPACKED = 64 * 1024 * 1024
-- seconds: no data for BLOCK, or the whole transfer longer than TOTAL (S-07)
Updater.BLOCK_TIMEOUT = 15
Updater.TOTAL_TIMEOUT = 120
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
-- 4.10.16: the notes are «summary, Da provare sul Kindle: list, blank line, changes»;
-- the box ends at the blank line after the first list (it went on with the changes
-- when the list was short). A longer list is cut at max_lines and ends with «…».
function Updater.excerpt(notes, max_lines)
    local out, in_list, max = {}, false, max_lines or 8
    for line in (tostring(notes or ""):gsub("\r", "") .. "\n"):gmatch("([^\n]*)\n") do
        if not line:match("%S") then
            if in_list then break end
        else
            if #out >= max then table.insert(out, "…"); break end
            line = line:gsub("^#+%s*", ""):gsub("%*%*", "")
            if line:match("^%s*[-*] ") then in_list = true end
            table.insert(out, line)
        end
    end
    return table.concat(out, "\n")
end

local function safeRelative(path)
    if not (type(path) == "string" and path ~= "" and not path:find("..", 1, true)
        and not path:match("^/") and not path:match("^%a:") and not path:find("\\", 1, true)
        and not path:find("%c")) then return false end -- 4.10.9: no control characters
    -- 4.10.6: no empty or "." segment ("koreader/./settings", "a//b")
    for seg in (path .. "/"):gmatch("([^/]*)/") do
        if seg == "" or seg == "." then return false end
    end
    return true
end
Updater.safeRelative = safeRelative

--- 4.10.7 (S-07): an ltn12 sink that stops the transfer past `max` bytes. `sink` is the
--- real one (KOReader's socketutil.table_sink, which also enforces the total timeout).
Updater.TOO_BIG = "too big"
function Updater.limitSink(sink, max)
    local total = 0
    return function(chunk, err)
        if chunk then
            total = total + #chunk
            if total > max then return nil, Updater.TOO_BIG end
        end
        return sink(chunk, err)
    end
end

--- 4.10.7 (S-08): only a real ZIP (local file header "PK\3\4") is opened: libarchive
--- would read any of its formats.
function Updater.isZip(head)
    return type(head) == "string" and head:sub(1, 4) == "PK\3\4"
end

--- 4.10.7 (S-08): entries of the package ({ path, mode, size }) -> list of the files to
--- extract, or nil, message. Only files and folders (no links, devices or other types),
--- safe relative paths, no duplicates, limited count and unpacked size.
function Updater.checkEntries(entries)
    local files, seen, total = {}, {}, 0
    if #entries > Updater.MAX_ENTRIES then return nil, "Troppi file nell'archivio." end
    for _, e in ipairs(entries) do
        if e.mode == "file" then
            if not safeRelative(e.path) then return nil, "Percorso non valido nell'archivio." end
            if seen[e.path] then return nil, "File ripetuto nell'archivio: " .. e.path end
            seen[e.path] = true
            local size = tonumber(e.size)
            if not size or size < 0 then return nil, "Dimensione non valida nell'archivio." end
            total = total + size
            if total > Updater.MAX_UNPACKED then return nil, "Archivio troppo grande una volta estratto." end
            files[#files + 1] = e.path
        elseif e.mode == "directory" then
            -- 4.10.9: folders are never created from the archive, but a bad name still
            -- means a package we did not build ("koreader/" is the usual ZIP form)
            local dir = type(e.path) == "string" and e.path:gsub("/$", "") or nil
            if not safeRelative(dir) then return nil, "Percorso non valido nell'archivio." end
        else
            return nil, "Elemento non consentito nell'archivio: " .. tostring(e.path)
        end
    end
    return files
end

--- 4.10.9 (SEC-001): writes one extracted file, `data` (nil = not read), to dest_dir/rel,
--- creating its folders with `mkdirs`. Only the declared size is accepted.
function Updater.writeExtracted(dest_dir, rel, data, size, mkdirs, open)
    if type(data) ~= "string" or #data ~= size or not safeRelative(rel) then return false end
    local dest = dest_dir .. "/" .. rel
    local parent = dest:match("^(.*)/[^/]*$")
    if parent and parent ~= dest_dir then mkdirs(parent) end
    local f = (open or io.open)(dest, "wb")
    if not f then return false end
    local wok = f:write(data)
    local cok = f:close()
    return (wok and cok) and true or false
end

--------------------------------------------------------------------------
-- I/O (real KOReader implementations; tests pass their own `env`)
--------------------------------------------------------------------------

--- 4.10.9 (SEC-002): may LibriMela connect to `url`? Only "https://<host>[:443]/..." with
--- `host` in HOSTS: the part before the first "/" may hold nothing but the host name and
--- the port, so no "user@" or other text that LuaSec's parser (socket.url) would read
--- differently ("https://github.com:443@evil.example/" was accepted up to 4.10.8).
--- `parse`, when given (socket.url.parse on the device), must find the same host and port.
function Updater.allowedUrl(url, parse)
    if type(url) ~= "string" or url:find("[%c%s\\]") then return false end
    local host, port, rest = url:match("^https://([%w%.%-]+)(:?%d*)(.*)$")
    if not host or (port ~= "" and port ~= ":443") then return false end
    if rest ~= "" and rest:sub(1, 1) ~= "/" then return false end
    host = host:lower()
    if Updater.HOSTS[host] ~= true then return false end
    if parse then
        local ok, u = pcall(parse, url)
        if not ok or type(u) ~= "table" or u.scheme ~= "https" or u.userinfo or u.user or u.password
            or type(u.host) ~= "string" or u.host:lower() ~= host
            or (u.port ~= nil and tostring(u.port) ~= "443") then
            return false
        end
    end
    return true
end

--- 4.10.9 (SEC-003): deletes `path` and, for a folder, all it holds, without ever following
--- a symbolic link: a link is removed as a link, wherever it sits in the tree (ffi/util's
--- purgeDir would empty a linked folder). `fs` = { symlinkattributes, dir, rmdir, remove }.
function Updater.purgeTree(path, fs)
    local mode = fs.symlinkattributes(path, "mode")
    if not mode then return true end
    if mode == "directory" then
        local names = {}
        for name in fs.dir(path) do
            if name ~= "." and name ~= ".." then names[#names + 1] = name end
        end
        for _, name in ipairs(names) do Updater.purgeTree(path .. "/" .. name, fs) end
        return fs.rmdir(path)
    end
    return fs.remove(path)
end

--- Certificates to check GitHub against (4.10.6). KOReader up to v2026.07 does not
--- verify HTTPS peers unless asked: we always ask, with the system bundle KOReader
--- finds (`ssl.get_system_ca`, newer builds) or its own data/ca-bundle.crt. No bundle,
--- no update. The host name is checked by KOReader's LuaSec where it does so
--- (builds after 23/10/2026); older builds check the chain only (KNOWN_LIMITATIONS).
function Updater.caFile(ssl, exists)
    if type(ssl) == "table" and type(ssl.get_system_ca) == "function" then
        local ok, ca = pcall(ssl.get_system_ca)
        if ok and type(ca) == "string" and ca ~= "" then return ca end
    end
    if exists and exists("data/ca-bundle.crt") == "file" then return "data/ca-bundle.crt" end
    return nil
end

--- Files of the package copied outside the plugin folder: only style tweaks.
Updater.EXTRA_PREFIXES = { "koreader/styletweaks/" }

function Updater.isExtraFile(f)
    if not safeRelative(f) then return false end
    for _, pre in ipairs(Updater.EXTRA_PREFIXES) do
        if f:sub(1, #pre) == pre and #f > #pre then return true end
    end
    return false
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
        local okssl, ssl = pcall(require, "ssl")
        local cafile = Updater.caFile(okssl and ssl or nil, env.exists)
        if not cafile then return nil, "Certificati di sistema non trovati: impossibile verificare GitHub." end
        local okurl, socket_url = pcall(require, "socket.url")
        local parse = okurl and type(socket_url) == "table" and socket_url.parse or nil
        local hops = 0
        while true do
            if not Updater.allowedUrl(url, parse) then return nil, "Indirizzo non consentito: " .. tostring(url) end
            local chunks = {}
            -- 4.10.7: KOReader's table_sink enforces the total time, limitSink the size
            socketutil:set_timeout(Updater.BLOCK_TIMEOUT, Updater.TOTAL_TIMEOUT)
            local base = type(socketutil.table_sink) == "function" and socketutil.table_sink(chunks)
                or ltn12.sink.table(chunks)
            local ok, res, code, headers = pcall(https.request, {
                url = url, method = "GET", redirect = false, sink = Updater.limitSink(base, Updater.MAX_ZIP),
                verify = "peer", cafile = cafile,
                headers = { ["User-Agent"] = "LibriMela-KOReader", ["Accept"] = "application/vnd.github+json" },
            })
            socketutil:reset_timeout()
            if not ok then return nil, "Errore di rete." end
            -- a failed connection or certificate check: nil plus LuaSec's message
            if res == nil then
                if code == Updater.TOO_BIG then return nil, "Risposta troppo grande." end
                if code == (socketutil.SINK_TIMEOUT_CODE or "sink timeout") then
                    return nil, "Trasferimento interrotto: più di " .. Updater.TOTAL_TIMEOUT .. " secondi."
                end
                return nil, "Connessione non riuscita (" .. tostring(code) .. ")."
            end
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
        local wok, werr = f:write(body)
        local cok = f:close()
        if not wok or not cok then return nil, "Scrittura non riuscita: " .. tostring(werr) end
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
        local f = io.open(zip_path, "rb")
        local head = f and f:read(4)
        if f then f:close() end
        if not Updater.isZip(head) then return nil, "Il pacchetto non è un archivio ZIP." end
        local Archiver = require("ffi/archiver")
        local arc = Archiver.Reader:new()
        if not arc:open(zip_path) then return nil, "Archivio non leggibile." end
        local entries, sizes = {}, {}
        for entry in arc:iterate() do
            entries[#entries + 1] = { path = entry.path, mode = entry.mode, size = entry.size }
            sizes[entry.path] = tonumber(entry.size)
            if #entries > Updater.MAX_ENTRIES then break end
        end
        local files, cerr = Updater.checkEntries(entries)
        if not files then arc:close(); return nil, cerr end
        -- 4.10.9 (SEC-001): the content is read into memory and written by us, to a path we
        -- build. libarchive never writes to disk: with extractToPath, an archive that only
        -- looks like a ZIP (a tar starting with "PK\3\4") could carry a hard link to an
        -- absolute path that libarchive would have followed.
        for _, p in ipairs(files) do
            local data
            if sizes[p] == 0 then
                data = ""
            else
                local ok, got = pcall(arc.extractToMemory, arc, p)
                data = ok and got or nil
            end
            local wok = Updater.writeExtracted(dest_dir, p, data, sizes[p], env.mkdirs)
            if not wok then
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
        local lfs = require("libs/libkoreader-lfs")
        -- 4.10.6: a symbolic link is removed as a link; 4.10.9 (SEC-003): also inside the tree
        Updater.purgeTree(path, {
            symlinkattributes = lfs.symlinkattributes, dir = lfs.dir, rmdir = lfs.rmdir, remove = os.remove,
        })
    end
    function env.mkdirs(path) require("util").makePath(path) end
    function env.copy(a, b)
        local data = env.readFile(a)
        if not data then return nil, "lettura non riuscita" end
        local f, ferr = io.open(b, "wb")
        if not f then return nil, ferr end
        local wok, werr = f:write(data)
        local cok = f:close()
        if not wok or not cok then return nil, tostring(werr or "scrittura non riuscita") end
        return true
    end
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

--- 4.15.0 (A-6, NEXT_TASKS 7): the daily check without blocking the interface. The
-- request to GitHub runs in a subprocess (KOReader's ffi/util.runInSubProcess, as
-- Trapper:dismissableRunInSubprocess and Tascabile's network/async do); the main process
-- looks at the pipe with UIManager:scheduleIn and reads the answer when it is there, so
-- the Home answers taps meanwhile. The subprocess only downloads (a copy of the memory:
-- nothing it changed would be seen); parsing, settings and dialogs stay here. Past
-- TOTAL_TIMEOUT + ASYNC_GRACE seconds the subprocess is stopped. Without runInSubProcess
-- or scheduleIn (tests, other platforms) the check runs as before, synchronously.
-- done(rel, info) as Updater.check; called once, protected. deps = { ffiutil, UIManager }
-- for the tests.
Updater.ASYNC_GRACE = 15
Updater._checking = false
function Updater.checkInBackground(env, current, done, deps)
    deps = deps or {}
    local finished = false
    local function finish(rel, info)
        if finished then return end
        finished = true
        Updater._checking = false
        if type(done) ~= "function" then return end
        local ok, err = xpcall(function() done(rel, info) end, debug.traceback)
        if not ok then
            local okL, logger = pcall(require, "logger")
            if okL and logger then logger.warn("LibriMela: update check callback", err) end
        end
    end
    if Updater._checking then return false end
    local ffiutil = deps.ffiutil
    if ffiutil == nil then
        local ok, m = pcall(require, "ffi/util")
        ffiutil = ok and m or nil
    end
    local UIManager = deps.UIManager
    if UIManager == nil then
        local ok, m = pcall(require, "ui/uimanager")
        UIManager = ok and m or nil
    end
    local async = type(ffiutil) == "table" and type(ffiutil.runInSubProcess) == "function"
        and type(ffiutil.isSubProcessDone) == "function" and type(ffiutil.readAllFromFD) == "function"
        and type(ffiutil.writeToFD) == "function" and type(ffiutil.getNonBlockingReadSize) == "function"
        and type(UIManager) == "table" and type(UIManager.scheduleIn) == "function"
    Updater._checking = true
    if not async then
        local ok, rel, info = pcall(Updater.check, env, current)
        if not ok then rel, info = nil, "Controllo non riuscito." end
        finish(rel, info)
        return true
    end
    local pid, read_fd = ffiutil.runInSubProcess(function(_, write_fd)
        local ok, text, err = pcall(env.request, Updater.API)
        local payload
        if ok and type(text) == "string" then payload = "1" .. text
        else payload = "0" .. tostring(ok and err or "Errore di rete.") end
        ffiutil.writeToFD(write_fd, payload, true)
    end, true)
    if not pid or not read_fd then
        finish(nil, "Controllo non riuscito: processo non avviato.")
        return true
    end
    -- 4.17.0 (X-2): «Annulla» on the wait: the subprocess is stopped, done is not called
    Updater._cancel = function()
        if finished then return end
        finished = true
        Updater._checking = false
        if type(ffiutil.terminateSubProcess) == "function" then pcall(ffiutil.terminateSubProcess, pid) end
        pcall(ffiutil.readAllFromFD, read_fd)
        UIManager:scheduleIn(2, function() pcall(ffiutil.isSubProcessDone, pid) end)
    end
    local waited, interval = 0, 0.5
    local deadline = Updater.TOTAL_TIMEOUT + Updater.ASYNC_GRACE
    local step
    -- a UIManager task is not protected by KOReader: an error here must not close it
    local function poll()
        local ok, err = pcall(step)
        if not ok then finish(nil, "Controllo non riuscito: " .. tostring(err)) end
    end
    step = function()
        if finished then return end -- stopped with «Annulla»
        local n = ffiutil.getNonBlockingReadSize(read_fd)
        local exited = ffiutil.isSubProcessDone(pid)
        if (n and n > 0) or exited then
            local raw = ffiutil.readAllFromFD(read_fd) or ""
            if not exited then ffiutil.isSubProcessDone(pid, true) end -- it is closing: reap it
            if raw:sub(1, 1) == "1" then
                local text = raw:sub(2)
                local ok, rel, info = pcall(Updater.check, { request = function() return text end,
                    jsonDecode = env.jsonDecode }, current)
                if not ok then rel, info = nil, "Risposta di GitHub non valida." end
                return finish(rel, info)
            end
            local msg = raw:sub(2)
            return finish(nil, msg ~= "" and msg or "Controllo non riuscito.")
        end
        waited = waited + interval
        if waited >= deadline then
            if type(ffiutil.terminateSubProcess) == "function" then pcall(ffiutil.terminateSubProcess, pid) end
            pcall(ffiutil.readAllFromFD, read_fd)
            -- killed: reaped on a later look, never waited for here
            UIManager:scheduleIn(2, function() pcall(ffiutil.isSubProcessDone, pid) end)
            return finish(nil, "Trasferimento interrotto: più di " .. Updater.TOTAL_TIMEOUT .. " secondi.")
        end
        UIManager:scheduleIn(interval, poll)
    end
    UIManager:scheduleIn(interval, poll)
    return true
end

--- 4.17.0 (X-2): stops the check in progress, if any (its done is not called).
function Updater.cancelCheck()
    local cancel = Updater._checking and Updater._cancel
    Updater._cancel = nil
    if type(cancel) == "function" then cancel() return true end
    return false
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
    if not ok then
        env.purge(dir) -- 4.10.18 (review LM-core B5): no partial ZIP left in the cache
        return nil, "Pacchetto non scaricato: " .. tostring(derr)
    end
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
    -- swap the plugin folder, with rollback. 4.10.6: the previous version stays in
    -- "<plugin>.old" (KOReader loads only folders ending in .koplugin) until the
    -- next update, as a manual way back
    local old = plugin_dir .. ".old"
    env.purge(old)
    local ok, rerr = env.rename(plugin_dir, old)
    if not ok then env.purge(dir); return nil, "Impossibile spostare la versione installata: " .. tostring(rerr) end
    ok, rerr = env.rename(new_plugin, plugin_dir)
    if not ok then
        local back, berr = env.rename(old, plugin_dir)
        env.purge(dir)
        if not back then
            return nil, "Installazione non riuscita e ripristino non riuscito (" .. tostring(berr)
                .. "): la versione precedente è in " .. old .. ". Rinomina la cartella in "
                .. Updater.PLUGIN .. " prima di riavviare."
        end
        return nil, "Installazione non riuscita, versione precedente ripristinata: " .. tostring(rerr)
    end
    -- other files the package carries: only style tweaks, copied over, never deleted
    local failed = {}
    for _, f in ipairs(files) do
        if Updater.isExtraFile(f) then
            local target = env.dataDir() .. "/" .. f:sub(#"koreader/" + 1)
            env.mkdirs((target:match("^(.*)/[^/]+$")))
            local cok = env.copy(staging .. "/" .. f, target)
            if not cok then table.insert(failed, f) end
        end
    end
    env.purge(dir)
    if #failed > 0 then return true, "Plugin aggiornato; non copiati: " .. table.concat(failed, ", ") end
    return true
end

return Updater
