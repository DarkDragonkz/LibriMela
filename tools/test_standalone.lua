--[[
Unit tests for LibriMela 4 standalone logic (router, streak, house-icon hook,
updater prerelease order), on LuaJIT with minimal stubs.
Widgets are verified in the emulator (docs/08-matrice-compatibilita.md; diaries up to 4.10.10
in docs/archivio/TEST_RESULTS.md).
Usage: python -I tools/run_tests.py <lupa dir> <plugin_dir> test_standalone.lua
--]]
local PLUGIN = assert(arg and arg[1] or PLUGIN_DIR, "plugin dir required")
package.path = PLUGIN .. "/?.lua;" .. package.path

local passed, failed = 0, 0
local function check(name, cond, extra)
    if cond then passed = passed + 1; print("  ok   " .. name)
    else failed = failed + 1; print("  FAIL " .. name .. (extra ~= nil and ("  -> " .. tostring(extra)) or "")) end
end

-- stubs ------------------------------------------------------------------
local store = {}
local LuaSettings = {}
LuaSettings.__index = LuaSettings
function LuaSettings:open() return setmetatable({ data = store }, LuaSettings) end
function LuaSettings:readSetting(k) return self.data[k] end
function LuaSettings:saveSetting(k, v) self.data[k] = v; return self end
function LuaSettings:flush() end
function LuaSettings:reset(t) self.data = t end
package.loaded["luasettings"] = LuaSettings
package.loaded["datastorage"] = { getSettingsDir = function() return "/tmp/ko" end }
package.loaded["util"] = { tableDeepCopy = function(t) local c = {}; for k, v in pairs(t) do c[k] = v end; return c end }
package.loaded["logger"] = { warn = function() end, dbg = function() end }
local shown, closed = {}, {}
package.loaded["ui/uimanager"] = {
    show = function(_, w) table.insert(shown, w) end,
    close = function(_, w) table.insert(closed, w) end,
    nextTick = function(_, f) f() end,
}
package.loaded["ui/widget/notification"] = { new = function(_, o) o.kind = "notification"; return o end }
package.loaded["ui/widget/infomessage"] = { new = function(_, o) o.kind = "info"; return o end }
package.loaded["ui/event"] = { new = function(_, name) return { name = name } end }
-- a fake Home module: records opens
local home_opens = 0
package.loaded["librimela/ui"] = { path = ".",
    -- the same check as ui.lua's UI.colorOn (4.10.19: the one every screen asks)
    colorOn = function()
        local ok, Device = pcall(require, "device")
        local Screen = ok and type(Device) == "table" and Device.screen
        return (Screen and Screen.isColorEnabled ~= nil and Screen:isColorEnabled()) and true or false
    end }
package.loaded["librimela/standalone/home"] = {
    open = function() home_opens = home_opens + 1; return { _shown = true } end,
}
local lib_opens = 0
package.loaded["librimela/standalone/library"] = {
    open = function() lib_opens = lib_opens + 1
        return { _shown = true, showSearch = function(self) self.searched = (self.searched or 0) + 1 end }
    end,
}
local ins_opens = 0
package.loaded["librimela/standalone/insights"] = {
    open = function() ins_opens = ins_opens + 1; return { _shown = true } end,
}
local search_opens, more_opens = 0, 0
package.loaded["librimela/standalone/search"] = {
    open = function() search_opens = search_opens + 1
        return { _shown = true, ask = function(self) self.asked = (self.asked or 0) + 1 end }
    end,
}
package.loaded["librimela/standalone/more"] = {
    open = function() more_opens = more_opens + 1; return { _shown = true } end,
}
local last_dialog
package.loaded["ui/widget/buttondialog"] = { new = function(_, o) last_dialog = o; return o end }

local Settings = require("librimela/settings")
local Router = require("librimela/standalone/router")
local Glue = require("librimela/standalone/glue")
local Data = require("librimela/standalone/data")

print("== Router: modes")
check("default mode is native (nothing changes on update)", Router.mode() == "native")
Router.setMode("bogus")
check("unknown mode falls back to native", Router.mode() == "native")
Router.setMode("standalone")
check("standalone mode", Router.isStandalone())

print("== Router: start-up and return decisions")
Router._reset()
local show, why = Router.decideOnFileManager()
check("first FileManager in standalone with home_at_start: Home", show and why == "start", why)
local scr
show, why, scr = Router.decideOnFileManager()
check("D6.1 P-003: later FileManager without return mark: back to LibriMela", show and why == "resume" and scr == "home", why)
Router.go("library")
show, why, scr = Router.decideOnFileManager()
check("D6.1: resume on the last LibriMela tab", show and why == "resume" and scr == "library", tostring(scr))
Router.go("explore")
check("D6.1: Esplora is not a LibriMela screen: resume on the Home", select(3, Router.decideOnFileManager()) == "home")
Router.go("home")
Router.state.native_fm = true
show, why = Router.decideOnFileManager()
check("D6.1: file manager chosen from Altro: books come back to it", not show and why == "none", why)
Router.state.native_fm = false
Router.markReturnHome()
show, why = Router.decideOnFileManager()
check("book opened from the Home: back to the Home", show and why == "return", why)
show, why = Router.decideOnFileManager()
check("return mark consumed once", why ~= "return", why)
Router.markReturnHome()
show, why = Router.decideOnFileManager(true) -- 4.10.26 (D89): the old "SimpleUI loaded" flag is ignored
check("4.10.26: SimpleUI loaded changes nothing (book closed -> back to the Home)", show and why == "return", why)
Router._reset()
Router.setMode("native")
show, why = Router.decideOnFileManager()
check("native mode: never", not show and why == "mode", why)
Settings.save("ui_mode", "simpleui") -- the 3.x mode, still saved by 4.10.22 and older
Router._reset()
check("4.10.23: the «simpleui» mode of 4.10.22 reads as the default (native interface)",
    Router.mode() == "native", Router.mode())
show, why = Router.decideOnFileManager()
check("guard: 4.10.23: ...and the Home does not open", not show and why == "mode", why)
check("4.10.23: no SimpleUI interface mode", not table.concat(Router.MODES, ","):find("simpleui", 1, true),
    table.concat(Router.MODES, ","))

print("== Router: crash guard")
Router.setMode("standalone")
Router._reset()
Router.bootBegin()
show, why = Router.decideOnFileManager()
check("4.1.1: one interrupted start -> still the Home", show and why == "start", why)
Router.bootBegin() -- second start in a row that does not reach the Home
check("4.1.1: interrupted starts counted", Settings.read("home_boot_pending") == 2)
Router._reset()
show, why = Router.decideOnFileManager()
check("Home did not finish twice in a row: native library once", not show and why == "guard", why)
check("guard cleared", Settings.read("home_boot_pending") == nil)
Settings.save("home_boot_pending", true) -- flag written by LibriMela <= 4.1.0
Router._reset()
show, why = Router.decideOnFileManager()
check("4.1.1: old flag (true) counts as one start -> Home", show and why == "start", why)
Settings.save("home_boot_pending", nil)
check("start text: Home", Router.startText({ home = true, reason = "start", mode = "standalone" })
    == "Home (Home di LibriMela, modalità standalone)")
check("start text: native mode / no data", Router.startText({ home = false, reason = "mode", mode = "native" })
    :find("libreria di KOReader (interfaccia nativa", 1, true) ~= nil and Router.startText(nil) == "nessun dato")
Router._reset()
show, why = Router.decideOnFileManager()
check("next start: Home again", show and why == "start", why)
Router.bootBegin(); Router.bootDone()
check("bootDone clears the flag", Settings.read("home_boot_pending") == nil)
do -- review LM-core B6 (4.10.18): librimela.lua is written once per start, not three times
    local real_flush, n = Settings.flush, 0
    Settings.flush = function(...) n = n + 1; return real_flush(...) end
    Router.noteStart(true, "start"); Router.bootBegin(); Router.bootDone()
    local standalone = n
    n = 0
    Router.noteStart(false, "mode")
    local native = n
    Settings.flush = real_flush
    -- 15/12/2026: two writes, the guard's before the Home and its clearing once the Home is up
    check("B6: Home start -> two writes (the crash guard's, before and after the Home), not three", standalone == 2, standalone)
    check("B6: native start -> no write just for the start note", native == 0, native)
    check("guard: B6: the note is still there for the diagnostics", Settings.read("last_start").reason == "mode")
    Settings.save("home_boot_pending", nil)
end
do -- 15/12/2026 (Tascabile's E-3 on the Kindle copy): «Riavvia» after updating LibriMela, then
    -- Tascabile, then another start: KOReader's file manager came, because bootDone cleared
    -- the counter only in memory and a restart asked by an update never wrote it
    local real_flush, disk = Settings.flush, {}
    Settings.flush = function(...) disk.pending = Settings.read("home_boot_pending"); return real_flush(...) end
    local function restart() -- UIManager:restartKOReader(): what is only in memory is lost
        Settings.save("home_boot_pending", disk.pending); Router._reset()
    end
    local function startToHome()
        local s, w = Router.decideOnFileManager()
        if s then Router.bootBegin(); Router.bootDone() end
        return s, w
    end
    Settings.save("home_boot_pending", nil); Settings.flush()
    startToHome()          -- LibriMela updated, «Riavvia»: the Home
    restart()              -- Tascabile updated, its «Riavvia»
    local s1, w1 = startToHome()
    restart()              -- one more restart
    local s2, w2 = Router.decideOnFileManager()
    Settings.flush = real_flush
    check("two update restarts in a row: the Home each time, not KOReader's file manager",
        s1 and w1 == "start" and s2 and w2 == "start", tostring(w1) .. "/" .. tostring(w2))
    check("the Home on screen: the counter is cleared on disk too", disk.pending == nil, disk.pending)
    Settings.save("home_boot_pending", nil)
end
Settings.save("home_at_start", false)
Router._reset()
show, why = Router.decideOnFileManager()
check("home_at_start off: native library at start", not show and why == "none", why)
Settings.save("home_at_start", true)

print("== Router: tabs history")
Router._reset()
Router.go("library"); Router.go("search")
check("go: active tab", Router.state.tab == "search")
check("back: previous tab", Router.back() == "library")
check("back: first tab", Router.back() == "home")
check("back with empty history stays", Router.back() == "home")
for _ = 1, 30 do Router.go("library"); Router.go("home") end
check("history bounded", #Router.state.history <= 10, #Router.state.history)

print("== Data: streak and kinds")
local before = Data._dayBefore
check("day before across a month", before("2026-12-01") == "2026-11-30", before("2026-12-01"))
check("day before across a year", before("2026-01-01") == "2025-12-31")
check("streak: three days ending today", Data.streak({ "2026-12-06", "2026-12-05", "2026-12-04", "2026-12-01" }, "2026-12-06", before) == 3)
check("streak: nothing yet today, counts from yesterday", Data.streak({ "2026-12-05", "2026-12-04" }, "2026-12-06", before) == 2)
check("streak: broken", Data.streak({ "2026-12-03" }, "2026-12-06", before) == 0)
check("streak: empty", Data.streak({}, "2026-12-06", before) == 0)
check("kind cbz", Data.kind("/a/b/One Piece 01.cbz") == "Fumetto")
check("kind pdf", Data.kind("/a/x.PDF") == "PDF")
check("kind epub", Data.kind("/a/x.epub") == "Libro")
check("file title", Data.fileTitle("/mnt/us/Books/Il nome della rosa.epub") == "Il nome della rosa")
check("recentFiles without ReadHistory: empty", #Data.recentFiles(5) == 0)
package.loaded["readhistory"] = { hist = {
    { file = "/nope/a.epub" }, { file = PLUGIN .. "/main.lua" }, { file = PLUGIN .. "/_meta.lua", dim = true },
} }
local rf = Data.recentFiles(5)
check("recentFiles skips missing and dimmed (deleted) files", #rf == 1 and rf[1] == PLUGIN .. "/main.lua", #rf)
check("readingStats without statistics db: nil (Home hides it)", Data.readingStats() == nil)
do -- 4.10.6: the statistics connection is closed even when a query fails
    local saved = { ds = package.loaded["datastorage"], lfs = package.loaded["libs/libkoreader-lfs"],
        sq = package.loaded["lua-ljsqlite3/init"] }
    local closes = 0
    package.loaded["datastorage"] = { getSettingsDir = function() return "/s" end }
    package.loaded["libs/libkoreader-lfs"] = { attributes = function(p) return p == "/s/statistics.sqlite3" and "file" or nil end }
    package.loaded["lua-ljsqlite3/init"] = { open = function()
        return { close = function() closes = closes + 1 end,
                 rowexec = function() error("database is locked") end, exec = function() error("database is locked") end }
    end }
    check("statistics query fails: nil, connection closed", Data.readingStats() == nil and closes == 1)
    check("top books, query fails: closed too", Data.topBooks(0) == nil and closes == 2)
    local v = Data._withStats(function() return 42 end)
    check("withStats: result returned, connection closed", v == 42 and closes == 3)
    -- 4.10.7: a working database gives real numbers (an error inside withStats would be
    -- swallowed by its pcall and leave the Home without statistics)
    local today = os.date("%Y-%m-%d")
    local modes = {}
    package.loaded["lua-ljsqlite3/init"] = { open = function(_, mode)
        table.insert(modes, tostring(mode))
        return { close = function() closes = closes + 1 end,
                 rowexec = function() return 1500 end, exec = function() return { { today } } end }
    end }
    local rs = Data.readingStats()
    check("readingStats with a database: today's seconds and streak", rs and rs.today_secs == 1500 and rs.streak == 1 and closes == 4,
        rs and (rs.today_secs .. "/" .. rs.streak))
    Data.topBooks(0)
    local all_ro = #modes >= 2
    for _, m in ipairs(modes) do if m ~= "ro" then all_ro = false end end
    check("statistics database opened read only (\"ro\") every time", all_ro, table.concat(modes, ","))
    package.loaded["datastorage"], package.loaded["libs/libkoreader-lfs"], package.loaded["lua-ljsqlite3/init"] = saved.ds, saved.lfs, saved.sq
end

print("== Data: library scan, filter, sort")
do
    local tree = {
        ["/b"] = { "a.epub", "Manga", "a.sdr", ".hidden", "notes.txt", "z.pdf" },
        ["/b/Manga"] = { "op1.cbz", "op2.cbz" },
        ["/b/a.sdr"] = { "metadata.epub.lua" },
        ["/b/.hidden"] = { "secret.epub" },
    }
    local mt = { ["/b/a.epub"] = 100, ["/b/z.pdf"] = 300, ["/b/Manga/op1.cbz"] = 200, ["/b/Manga/op2.cbz"] = 250, ["/b/notes.txt"] = 1 }
    local env = {
        dir = function(p)
            local list, i = tree[p] or {}, 0
            return function() i = i + 1; return list[i] end
        end,
        attr = function(p)
            if tree[p] then return { mode = "directory" } end
            if mt[p] or p:match("%.lua$") or p:match("secret") then return { mode = "file", modification = mt[p] or 0 } end
        end,
        has_provider = function(p) return not p:match("%.txt$") and not p:match("%.lua$") end,
    }
    local items = Data.scanBooks("/b/", env)
    local set = {}
    for _, it in ipairs(items) do set[it.file] = true end
    check("scan: 4 books, recursive", #items == 4, #items)
    check("scan: sidecar .sdr and hidden folders skipped", not set["/b/a.sdr/metadata.epub.lua"] and not set["/b/.hidden/secret.epub"])
    check("scan: unsupported files skipped", not set["/b/notes.txt"])
    local _, info0 = Data.scanBooks("/b/", env)
    check("scan: nothing left out, no notice", info0.truncated == false and info0.too_deep == false and Data.limitNotice(info0) == nil)
    local saved = Data.SCAN_MAX_FILES
    Data.SCAN_MAX_FILES = 2
    local capped, info2 = Data.scanBooks("/b", env)
    check("scan: capped and said (G3: never silent)", #capped == 2 and info2.truncated == true
        and Data.limitNotice(info2) == "Mostrati i primi 2 file: la cartella dei libri ne contiene di più.", Data.limitNotice(info2))
    Data.SCAN_MAX_FILES = 4
    local exact, info4 = Data.scanBooks("/b", env)
    check("scan: exactly at the limit is not 'more'", #exact == 4 and info4.truncated == false)
    Data.SCAN_MAX_FILES = saved
    local saved_d = Data.SCAN_MAX_DEPTH
    Data.SCAN_MAX_DEPTH = 0
    local shallow, infod = Data.scanBooks("/b", env)
    check("scan: deeper folders said too", #shallow == 2 and infod.too_deep == true
        and Data.limitNotice(infod):find("oltre 0 livelli", 1, true) ~= nil)
    Data.SCAN_MAX_DEPTH = saved_d
    do -- 4.10.9 (independent review): no notice for folders without books
        local t2 = {
            ["/c"] = { "a.epub", "b.epub", "Vuota", "Cache" },
            ["/c/Vuota"] = {},
            ["/c/Cache"] = { "x" }, ["/c/Cache/x"] = { "y" }, ["/c/Cache/x/y"] = { "data.bin" },
        }
        local env2 = {
            dir = function(p) local list, i = t2[p] or {}, 0; return function() i = i + 1; return list[i] end end,
            attr = function(p) if t2[p] then return { mode = "directory" } end; return { mode = "file", modification = 1 } end,
            has_provider = function(p) return p:match("%.epub$") ~= nil end,
        }
        local saved_f = Data.SCAN_MAX_FILES
        Data.SCAN_MAX_FILES = 2
        local got, i2 = Data.scanBooks("/c", env2)
        check("scan: at the limit, empty folders after the last book are not 'more'", #got == 2 and i2.truncated == false)
        Data.SCAN_MAX_FILES = saved_f
        Data.SCAN_MAX_DEPTH = 1
        local _, i3 = Data.scanBooks("/c", env2)
        check("scan: deep folders without books give no notice", i3.too_deep == false)
        t2["/c/Cache/x/y"] = { "data.bin", "hidden.epub" }
        local _, i4 = Data.scanBooks("/c", env2)
        check("scan: a book deep below the limit is said", i4.too_deep == true)
        local saved_b = Data.DEEP_BUDGET
        Data.DEEP_BUDGET = 1
        t2["/c/Cache/x/y"] = { "data.bin" }
        local _, i5 = Data.scanBooks("/c", env2)
        check("scan: past the look-ahead budget the notice errs on the side of saying", i5.too_deep == true)
        Data.DEEP_BUDGET = saved_b
        Data.SCAN_MAX_DEPTH = saved_d
    end
    check("thousands", Data.thousands(10000) == "10 000" and Data.thousands(999) == "999" and Data.thousands(1234567) == "1 234 567")
    local ltr = function() return nil end
    local manga = Data.arrange(items, "manga", "title", nil, nil, ltr)
    check("filter manga (folder name) + sort title", #manga == 2 and manga[1].file == "/b/Manga/op1.cbz")
    check("filter comics: none here", #Data.arrange(items, "comics", "title", nil, nil, ltr) == 0)
    check("filter books: EPUB and PDF", #Data.arrange(items, "books", "title", nil, nil, ltr) == 2)
    check("unknown filter (old 'pdf'): all", #Data.arrange(items, "pdf", "title", nil, nil, ltr) == 4)
    check("format pdf via refine", #Data.refine(items, { format = "pdf" }) == 1)
    check("format epub via refine", #Data.refine(items, { format = "epub" }) == 1)
    check("format other via refine", #Data.refine(items, { format = "other" }) == 2)
    check("refine without options: same list", Data.refine(items, {}) == items)
    check("format of files", Data.format("/a/x.EPUB") == "epub" and Data.format("/a/x.kepub") == "epub"
        and Data.format("/a/x.pdf") == "pdf" and Data.format("/a/x.cbz") == "other")
    check("category: comic read right to left is manga", Data.category("/c/Batman 1.cbz", function() return true end) == "manga")
    check("category: comic left to right is comics", Data.category("/c/Batman 1.cbz", ltr) == "comics")
    check("category: 'manga' in the path wins, rtl not asked",
        Data.category("/c/MANGA/x.cbz", function() error("asked") end) == "manga")
    check("category: EPUB is a book, rtl not asked", Data.category("/c/x.epub", function() error("asked") end) == "books")
    local coll = { ["/b/a.epub"] = true, ["/b/Manga/op1.cbz"] = true }
    local inc = function(f, name) return name == "favorites" and coll[f] == true end
    check("collection filter", #Data.refine(items, { collection = "favorites", in_collection = inc }) == 2)
    check("collection + format", #Data.refine(items, { collection = "favorites", in_collection = inc, format = "epub" }) == 1)
    check("collection without a checker: nothing", #Data.refine(items, { collection = "favorites" }) == 0)
    local added = Data.arrange(items, "all", "added")
    check("sort added: newest first", added[1].file == "/b/z.pdf" and added[4].file == "/b/a.epub")
    local recent = Data.arrange(items, "all", "recent", { ["/b/a.epub"] = 999 })
    check("sort recent: read books first, then newest", recent[1].file == "/b/a.epub" and recent[2].file == "/b/z.pdf")
    check("scan without root: empty", #Data.scanBooks(nil, env) == 0)
    do -- 4.17.1 (L-7): the whole Kindle as home folder, KOReader's files left out
        local files = {}
        for _, f in ipairs({ "/mnt/us/koreader/reader.lua", "/mnt/us/koreader/crash.log", "/mnt/us/koreader/history/x.epub",
            "/mnt/us/koreader/plugins/librimela.koplugin/icons/lm-check.svg", "/mnt/us/koreader/help/guida.epub",
            "/mnt/us/altro/koreader/settings.reader.lua", "/mnt/us/altro/koreader/cache/copertina.jpg", "/mnt/us/altro/koreader/z.epub",
            "/mnt/us/Libri/koreader/manuale.epub", "/mnt/us/system/version.txt", "/mnt/us/extensions/kual/menu.html",
            "/mnt/us/Libri/system/s.epub", "/mnt/us/documents/a.epub", "/mnt/us/documents/note.txt",
            "/mnt/us/documents/foto.PNG", "/mnt/us/documents/sessione.log", "/mnt/us/documents/sessione.log.zip" }) do files[f] = true end
        local function under(p)
            local names, seen = {}, {}
            for f in pairs(files) do
                local n = f:sub(1, #p + 1) == p .. "/" and f:sub(#p + 2):match("^[^/]+")
                if n and not seen[n] then seen[n] = true; names[#names + 1] = n end
            end
            return names
        end
        local kenv = {
            dir = function(p) local l, i = under(p), 0; return function() i = i + 1; return l[i] end end,
            attr = function(p)
                if files[p] then return { mode = "file", modification = 1 } end
                if #under(p) > 0 then return { mode = "directory" } end
            end,
            has_provider = function(p) return not p:match("%.lua$") end,
        }
        local savedD, savedDS = package.loaded["device"], package.loaded["datastorage"]
        package.loaded["device"] = { home_dir = "/mnt/us", isKindle = function() return true end }
        package.loaded["datastorage"] = { getSettingsDir = function() return "/s" end, getDataDir = function() return "/mnt/us/koreader" end }
        local function list(root)
            local out = {}
            for _, it in ipairs(Data.scanBooks(root, kenv)) do out[#out + 1] = it.file:gsub("^/mnt/us/", "") end
            table.sort(out)
            return table.concat(out, " ")
        end
        check("L-7: /mnt/us as home folder: books only, no KOReader, system, pictures or logs",
            list("/mnt/us/") == "Libri/koreader/manuale.epub Libri/system/s.epub documents/a.epub documents/note.txt", list("/mnt/us/"))
        package.loaded["datastorage"] = { getSettingsDir = function() return "/s" end, getDataDir = function() return "/altrove" end }
        check("L-7: KOReader recognised by its files too, when its path is another",
            list("/mnt/us") == "Libri/koreader/manuale.epub Libri/system/s.epub documents/a.epub documents/note.txt", list("/mnt/us"))
        local savedG = rawget(_G, "G_reader_settings")
        local home
        G_reader_settings = { readSetting = function() return home end }
        check("L-7: a Kindle without home folder is never scanned whole", Data.homeDir() == nil)
        home = "/mnt/us/books"
        check("L-7: the home folder set is used", Data.homeDir() == home)
        G_reader_settings = savedG
        package.loaded["device"], package.loaded["datastorage"] = savedD, savedDS
    end
    local au = { ["/b/a.epub"] = "Zola", ["/b/z.pdf"] = "Àlvarez", ["/b/Manga/op1.cbz"] = "oda" }
    local asked = 0
    local by = Data.arrange(items, "all", "author", {}, function(f) asked = asked + 1; return au[f] end)
    check("sort author: accents/case ignored, no author last",
        by[1].file == "/b/z.pdf" and by[2].file == "/b/Manga/op1.cbz" and by[3].file == "/b/a.epub"
        and by[4].file == "/b/Manga/op2.cbz", by[1].file .. "," .. by[2].file)
    check("sort author: authors asked once per item", asked == 4, asked)
end

print("== Data: status and search")
do
    local items = { { file = "/b/Il Nome della Rosa.epub" }, { file = "/b/dune.epub" }, { file = "/b/Città.epub" }, { file = "/b/x.cbz" } }
    local st = { ["/b/Il Nome della Rosa.epub"] = "complete", ["/b/dune.epub"] = "reading", ["/b/x.cbz"] = "new", ["/b/Città.epub"] = "new" }
    local inf = { ["/b/dune.epub"] = { title = "Dune", authors = "Frank Herbert" }, ["/b/x.cbz"] = { title = "One Piece 1", authors = "Eiichirō Oda" } }
    local o = { status_of = function(f) return st[f] end, info_of = function(f) return inf[f] or { title = Data.fileTitle(f) } end }
    local function sel(status, query) o.status, o.query = status, query; return Data.select(items, o) end
    check("no status, no query: same list", sel("any", nil) == items)
    check("status reading", #sel("reading") == 1 and sel("reading")[1].file == "/b/dune.epub")
    check("status new (Da leggere)", #sel("new") == 2)
    check("status complete", #sel("complete") == 1)
    check("search by author, case-insensitive", #sel("any", "herbert") == 1)
    check("search all words", #sel("any", "nome rosa") == 1 and #sel("any", "nome dune") == 0)
    check("search ignores accents", #sel("any", "citta") == 1 and #sel("any", "CITTÀ") == 1)
    check("search + status combined", #sel("new", "one piece") == 1 and #sel("complete", "one piece") == 0)
    check("blank query ignored", #sel("any", "   ") == 4)
    check("fold", Data.fold("Perché È") == "perche e")
end

print("== Data: Home shelves")
do
    local items = {
        { file = "/b/old.epub", mtime = 10 }, { file = "/b/read.epub", mtime = 50 },
        { file = "/b/new.epub", mtime = 40 }, { file = "/b/done.epub", mtime = 30 },
        { file = "/dl/Tascabile/abc123.cbz", mtime = 60 }, { file = "/b/b.epub", mtime = 40 },
    }
    local st = { ["/b/old.epub"] = "new", ["/b/read.epub"] = "reading", ["/b/new.epub"] = "new",
        ["/b/done.epub"] = "complete", ["/dl/Tascabile/abc123.cbz"] = "new", ["/b/b.epub"] = "new" }
    local ext = function(f) return f:sub(1, 4) == "/dl/" end
    local added = Data.shelf(items, { n = 8, exclude = ext })
    check("Aggiunti: newest first, title on ties, Tascabile chapters left out",
        added[1] == "/b/read.epub" and added[2] == "/b/b.epub" and added[3] == "/b/new.epub" and #added == 5,
        table.concat(added, ","))
    local unread = Data.shelf(items, { n = 8, unread_only = true, exclude = ext,
        status_of = function(f) return st[f] end, last_read = { ["/b/b.epub"] = 99 } })
    -- 4.10.17 (D87): by status only, a book marked «Da leggere» stays in the history
    check("Da leggere: status new, also when in the history (marked «Da leggere»)",
        #unread == 3 and unread[1] == "/b/b.epub" and unread[2] == "/b/new.epub" and unread[3] == "/b/old.epub",
        table.concat(unread, ","))
    check("shelf: at most n", #Data.shelf(items, { n = 2 }) == 2)
    check("shelf: list not reordered in place", items[1].file == "/b/old.epub")
    check("shelf: nothing to show", #Data.shelf({}, { n = 4, unread_only = true }) == 0)

    local calls = 0
    local env = { dir = function() calls = calls + 1; return function() return nil end end,
        attr = function() return nil end, has_provider = function() return true end }
    Data._scan = nil
    Data.scanCached("/r", 300, env); Data.scanCached("/r", 300, env)
    check("scan cache: reused within its age", calls == 1)
    Data.scanCached("/r", 0, env)
    check("scan cache: age 0 rescans (Libreria)", calls == 2)
    Data.scanCached("/other", 300, env)
    check("scan cache: other folder rescans", calls == 3)
    Data._scan = nil

    -- 4.10.25 (D89): Tascabile 0.36 registers as a provider; its download folder is not read
    check("4.10.25: no fallback on Tascabile's download folder", Data.externalFiles == nil)
end

print("== Router: return to the Libreria")
Router.setMode("standalone"); Router._reset()
Router.decideOnFileManager()
Router.markReturn("library")
local s2, w2, scr = Router.decideOnFileManager()
check("book opened from the Libreria: back to the Libreria", s2 and w2 == "return" and scr == "library", tostring(scr))
check("library position kept across the reader", Router.state.library.page == 1 and Router.state.library.filter == "all")

print("== Glue: one screen at a time")
Glue._current = nil
home_opens, lib_opens = 0, 0
closed = {}
local p0 = { ui = setmetatable({}, {}), path = "." }
local h = Glue.openScreen(p0, "home")
Glue.openScreen(p0, "home")
check("same screen not opened twice", home_opens == 1)
Glue.openScreen(p0, "library")
check("switch: Home closed, Libreria opened", lib_opens == 1 and closed[#closed] == h)
check("current screen is the Libreria", Glue.current()._lm_screen == "library")
Glue._current = nil

print("== Nav: Cerca tab")
local Nav = require("librimela/standalone/nav")
Glue._current = nil
home_opens, lib_opens, search_opens = 0, 0, 0
local hs = Glue.openScreen(p0, "home")
Nav.go(p0, "search", hs, "home")
local ss = Glue.current()
check("Cerca from the Home: the Cerca screen (D5), Home closed",
    search_opens == 1 and ss and ss._lm_screen == "search" and closed[#closed] == hs and Router.state.tab == "search")
Nav.go(p0, "search", ss, "search")
check("Cerca on Cerca: same screen, keyboard again", search_opens == 1 and ss.asked == 1)
local ls = Glue.openScreen(p0, "library")
Nav.go(p0, "search", ls, "library")
check("Cerca from the Libreria: the Cerca screen, not the Libreria's dialog",
    search_opens == 2 and ls.searched == nil and Glue.current()._lm_screen == "search")
more_opens = 0
local cur = Glue.current()
Nav.go(p0, "more", cur, "search")
check("Altro tab: a screen of its own (D5), the previous one closed",
    more_opens == 1 and Glue.current()._lm_screen == "more" and closed[#closed] == cur)
Glue._current = nil
Router._reset()
check("library state: no status filter and no query after reset",
    Router.state.library.status == "any" and Router.state.library.query == nil)
check("Home shelf: Da leggere by default (D98)", Router.state.home_shelf == "unread")
Glue._current = nil

print("== Nav: Lettura (statistics)")
Glue._current = nil
home_opens, ins_opens = 0, 0
closed = {}
local stat_btn
for _, b in ipairs(Nav.moreItems(p0, nil)) do
    if b.text == "Statistiche" then stat_btn = b end -- S-07: one name (was «Statistiche di lettura»)
end
check("Altro lists Statistiche", stat_btn ~= nil)
if stat_btn then stat_btn.callback() end
local is = Glue.current()
check("Statistiche di lettura opens the Lettura screen", ins_opens == 1 and is and is._lm_screen == "insights")
Nav.go(p0, "home", is, "insights")
check("Home tab from Lettura: Lettura closed, Home opened",
    home_opens == 1 and closed[#closed] == is and Glue.current()._lm_screen == "home")
Router._reset()
Glue._current = nil

print("== Glue: house icon hook (instance only, reversible)")
local FMClass = {}
FMClass.__index = FMClass
local native_calls = 0
function FMClass:onHome() native_calls = native_calls + 1; return true end
local fm = setmetatable({}, FMClass)
local plugin = { ui = fm, path = "." }
Router.setMode("standalone")
check("hook installed", Glue.hookHomeIcon(plugin))
check("hook idempotent", not Glue.hookHomeIcon(plugin))
home_opens = 0
Glue.openHome(plugin); Glue.openHome(plugin)
check("no duplicate Home while one is shown", home_opens == 1)
Glue._current = nil
home_opens = 0
fm:onHome()
check("house icon opens the LibriMela Home", home_opens == 1 and native_calls == 0)
Router.setMode("native")
fm:onHome()
check("native mode: house icon goes to the home folder again", native_calls == 1)
Glue.unhookHomeIcon(plugin)
check("unhook restores the class method", rawget(fm, "onHome") == nil and fm._lm_orig_onHome == nil)
check("class untouched", FMClass.onHome ~= nil and rawget(FMClass, "_lm_orig_onHome") == nil)

-- D6.1: another plugin's instance override, before and after LibriMela's
local fm3 = setmetatable({}, FMClass)
local other_calls = 0
local function other(this, ...) other_calls = other_calls + 1; return "other" end
fm3.onHome = other
local plugin3 = { ui = fm3, path = "." }
Router.setMode("standalone")
check("D6.1 hook over another plugin's override", Glue.hookHomeIcon(plugin3))
Router.setMode("native")
check("D6.1 native: the call goes to the earlier override", fm3:onHome() == "other" and other_calls == 1)
Glue.unhookHomeIcon(plugin3)
check("D6.1 unhook puts the earlier override back (not nil)", rawget(fm3, "onHome") == other and fm3._lm_orig_onHome == nil)
local fm4 = setmetatable({}, FMClass)
local plugin4 = { ui = fm4, path = "." }
Router.setMode("standalone")
Glue.hookHomeIcon(plugin4)
local ours = rawget(fm4, "onHome")
local later_calls = 0
fm4.onHome = function(this, ...) later_calls = later_calls + 1; return ours(this, ...) end -- a plugin after LibriMela
local later = rawget(fm4, "onHome")
Glue.unhookHomeIcon(plugin4)
native_calls = 0
fm4:onHome()
check("D6.1 unhook keeps a later override; ours only passes the call on",
    rawget(fm4, "onHome") == later and later_calls == 1 and native_calls == 1)
home_opens = 0; Glue._current = nil
check("D6.1 hook again switches ours back on inside the chain", Glue.hookHomeIcon(plugin4))
fm4:onHome()
check("D6.1 ... and the house opens the Home again", home_opens == 1)
Glue._current = nil
Router.setMode("standalone")

print("== Glue: onFileManager")
Router.setMode("standalone"); Router._reset()
local fm2 = setmetatable({}, FMClass)
Glue._current = nil
home_opens = 0
Glue.onFileManager({ ui = fm2 })
check("start: Home opened and boot guard armed", home_opens == 1 and Settings.read("home_boot_pending") == 1)
check("start: reason saved for the diagnostics", type(Settings.read("last_start")) == "table"
    and Settings.read("last_start").home == true and Settings.read("last_start").reason == "start")
Settings.save("home_boot_pending", nil)
Router._reset(); shown = {}
local fm3 = setmetatable({ simpleui = {} }, FMClass)
home_opens = 0; Glue._current = nil
Glue.onFileManager({ ui = fm3 })
check("4.10.26: with SimpleUI loaded: Home and house icon as always, no warning",
    home_opens == 1 and rawget(fm3, "_lm_orig_onHome") ~= nil and #shown == 0,
    home_opens .. "|" .. tostring(rawget(fm3, "_lm_orig_onHome")) .. "|" .. #shown)
Settings.save("home_boot_pending", nil); Glue._current = nil

do -- D4.6: switches for the reader drawer and the redesigned bottom menu
    Router.setMode("standalone")
    local items = Glue.menu({})
    local byText = {}
    for _, it in ipairs(items) do byText[it.text] = it end
    local sui_item
    for _, it in ipairs(items) do
        if tostring(it.text):find("SimpleUI", 1, true) or tostring(it.help_text):find("SimpleUI", 1, true) then sui_item = it.text end
    end
    check("4.10.23: «Home e interfaccia» names SimpleUI nowhere", sui_item == nil, sui_item)
    -- S-10 (14/12/2026): the switches are in Avanzate › «Se qualcosa non va» (Glue.spareItems)
    local spare = {}
    for _, it in ipairs(Glue.spareItems()) do spare[it.text] = it end
    local rt = spare["Tendina del libro nel menu in alto"]
    local cp = spare["Menu inferiore del lettore ridisegnato"]
    check("«Se qualcosa non va»: both switches listed", rt ~= nil and cp ~= nil)
    check("S-10: Home e interfaccia without them, «Azioni rapide» kept", byText["Tendina del libro"] == nil
        and byText["Menu inferiore del lettore ridisegnato"] == nil and byText["Azioni rapide"] ~= nil)
    Settings.save("config_restyle", nil)
    check("switch: on by default", cp.checked_func() == true and cp.enabled_func() == true)
    cp.callback()
    check("switch: off saves false", Settings.read("config_restyle") == false and cp.checked_func() == false)
    cp.callback()
    check("switch: on again", Settings.read("config_restyle") ~= false and cp.checked_func() == true)
    Settings.save("config_restyle", nil)
    Settings.save("reader_tab", nil)
end

print("== Glue: home action from the reader")
Router._reset()
local sent
local reader = { document = {}, handleEvent = function(_, ev) sent = ev.name end }
Glue.homeAction({ ui = reader })
check("in a book: Home event sent and return marked", sent == "Home" and Router.state.return_to == "home")

print("== Glue: opening the Home saves the interface (4.1.1)")
do
    Router.setMode("native"); Router._reset(); Glue._current = nil
    local fmh = setmetatable({}, FMClass)
    home_opens = 0
    Glue.homeAction({ ui = fmh, path = "." })
    check("gesture in native mode: Home opened and standalone saved",
        home_opens == 1 and Settings.read("ui_mode") == "standalone" and rawget(fmh, "_lm_orig_onHome") ~= nil)
    -- the next start of KOReader (new session) opens the Home
    Router._reset(); Glue._current = nil; home_opens = 0
    Settings.save("home_boot_pending", nil)
    Glue.onFileManager({ ui = setmetatable({}, FMClass) })
    check("restart after the gesture: Home at start", home_opens == 1)
    Settings.save("home_boot_pending", nil); Glue._current = nil
    -- from a book in native mode: saved too, the Home comes back when the book closes
    Router.setMode("native"); Router._reset()
    Glue.homeAction({ ui = { document = {}, handleEvent = function() end } })
    local show, reason = Router.decideOnFileManager()
    check("from a book in native mode: saved, Home on return", Router.mode() == "standalone" and show and reason == "return")
    -- 4.10.26 (D89): SimpleUI loaded changes nothing: the gesture saves the choice as always
    Router.setMode("native"); Router._reset(); Glue._current = nil
    Glue.homeAction({ ui = setmetatable({ simpleui = {} }, FMClass) })
    check("4.10.26: with SimpleUI loaded the gesture chooses the Home as always", Router.mode() == "standalone")
    Glue._current = nil
    Router.setMode("standalone"); Router._reset()
end

print("== Glue: drawer pulled down from the top of a LibriMela screen (4.1.1)")
do
    local saved_q, saved_gr = package.loaded["librimela/standalone/quick"], package.loaded["ui/gesturerange"]
    local got
    package.loaded["librimela/standalone/quick"] = { show = function(p, o) got = { p = p, o = o } end }
    package.loaded["ui/gesturerange"] = { new = function(_, o) return o end }
    local scr, plug = {}, { path = "." }
    check("drawer gesture added once", Glue.addTopDrawer(scr, plug) and not Glue.addTopDrawer(scr, plug))
    local ev = scr.ges_events and scr.ges_events.LMTopDrawer
    check("swipe gesture limited to the top zone", ev and ev[1].ges == "swipe" and ev[1].range == Glue.topZone)
    check("swipe east: not taken (pages, shelves)", scr:onLMTopDrawer(nil, { direction = "east" }) == false and got == nil)
    check("swipe south: quick panel from the top",
        scr:onLMTopDrawer(nil, { direction = "south" }) == true and got and got.p == plug and got.o.from_top == true)
    package.loaded["librimela/standalone/quick"], package.loaded["ui/gesturerange"] = saved_q, saved_gr
end

print("== Reading Insights: aggregation")
do
    -- Saturday 2026-12-05 is "today"
    local rows = {
        { day = "2026-12-05", secs = 1800 }, { day = "2026-12-04", secs = 600 }, { day = "2026-12-03", secs = 4000 },
        { day = "2026-12-01", secs = 300 }, { day = "2026-11-30", secs = 1200 },
        { day = "2026-11-10", secs = 100 }, { day = "2026-11-11", secs = 100 }, { day = "2026-11-12", secs = 100 },
        { day = "2026-11-13", secs = 100 }, { day = "2025-12-31", secs = 9999 },
        { day = "2026-12-05", secs = 60 }, { day = "boh", secs = 5 }, { day = "2026-12-09", secs = 77 },
    }
    local S = Data.summarize(rows, "2026-12-05", 4)
    check("today: rows of the same day added", S.today_secs == 1860, S.today_secs)
    check("week: 7 days, oldest first, today last", #S.week == 7 and S.week[1].day == "2026-11-29"
        and S.week[7].day == "2026-12-05" and S.week[7].today)
    check("week letters: Sunday..Saturday", S.week[1].letter == "D" and S.week[2].letter == "L" and S.week[7].letter == "S",
        S.week[1].letter .. S.week[7].letter)
    check("week total", S.week_secs == 1860 + 600 + 4000 + 300 + 1200, S.week_secs)
    check("month: December only, days counted", S.month_secs == 1860 + 600 + 4000 + 300 and S.month_days == 4)
    check("year: 2026 only", S.year_secs == 1860 + 600 + 4000 + 300 + 1200 + 400, S.year_secs)
    check("streak: 3 days (Dec 3-5)", S.streak == 3, S.streak)
    check("best streak: 4 days (Nov 10-13)", S.best_streak == 4, S.best_streak)
    check("future days ignored", S.week_secs < 9999 and S.month_secs == 6760)
    check("calendar: 4 weeks x 7, Monday first", S.heat.weeks == 4 and #S.heat.cells == 4 and #S.heat.cells[1] == 7)
    check("calendar: first cell is a Monday 3 weeks before", S.heat.cells[1][1].day == "2026-11-09", S.heat.cells[1][1] and S.heat.cells[1][1].day)
    check("calendar: today in the last column, Sunday after it empty",
        S.heat.cells[4][6].day == "2026-12-05" and S.heat.cells[4][7] == false)
    check("heat levels", Data.heatLevel(0) == 0 and Data.heatLevel(60) == 1 and Data.heatLevel(1200) == 2
        and Data.heatLevel(2400) == 3 and Data.heatLevel(3600) == 4)
    check("durations", Data.formatDuration(0) == "0 min" and Data.formatDuration(2700) == "45 min"
        and Data.formatDuration(7500) == "2 h 05 min")
    local T26 = Data.summarize(rows, "2026-12-05", 26)
    local tail = Data.heatTail(T26.heat, 12)
    check("calendar 16/12: the last 12 of 26 weeks, today in the last column", tail.weeks == 12 and #tail.cells == 12
        and tail.cells[12] == T26.heat.cells[26] and Data.heatTail(S.heat, 12) == S.heat and Data.HEAT_WEEKS_MAX == 26)
    local E = Data.summarize({}, "2026-12-05")
    check("no data: zeros, 12-week calendar", E.today_secs == 0 and E.streak == 0 and E.best_streak == 0 and E.heat.weeks == 12)
    check("weekday: 2026-12-07 is Monday", Data.weekday("2026-12-07") == 1 and Data.weekday("2026-12-06") == 7)
end

print("== Content Provider API: registry")
local R = require("librimela/content/registry")
R._reset()
-- 4.10.28 (D89): keepLibrary was for SimpleUI and Tascabile never called it
check("registry: no keepLibrary (SimpleUI compatibility gone)", R.keepLibrary == nil)
-- point 3 of the 4.10.24-25 review: a refused registration leaves a clear line in the log
do
    local Lg = package.loaded["logger"]
    local orig, lines = Lg.warn, {}
    Lg.warn = function(...) table.insert(lines, table.concat((function(...) local t = {} for i = 1, select("#", ...) do t[i] = tostring(select(i, ...)) end return t end)(...), " ")) end
    R.register({ id = "tascabile", items = function() return {} end })
    Lg.warn = orig
    local l = lines[#lines] or ""
    check("refused provider: the log names it, the reason and the effect",
        l:find("tascabile", 1, true) ~= nil and l:find("open must be a function", 1, true) ~= nil
        and l:find("ordinary books", 1, true) ~= nil, l)
    R._reset()
end
check("API version 1", R.API_VERSION == 1)
check("refused: no id", R.register({ items = function() return {} end, open = function() end }) == nil)
check("refused: bad id", R.register({ id = "a b", items = function() return {} end, open = function() end }) == nil)
check("refused: no open", R.register({ id = "x", items = function() return {} end }) == nil)
check("refused: owns not a function", R.register({ id = "x", items = function() return {} end, open = function() end, owns = 1 }) == nil)
local calls, opened, heard = 0, nil, {}
local chapters = { ["/b/Tascabile/op/1.cbz"] = true }
local fake = {
    id = "tascabile", label = "Tascabile", search_label = "Cerca «%1» nelle fonti di Tascabile",
    items = function()
        calls = calls + 1
        return {
            { key = "mangaworld:one piece/1", title = "One Piece", authors = "Eiichiro Oda", kind = "manga",
              caption = "Cap. 181 · 10%", recent_time = 500, added_time = 50, unread = false, search_text = "ワンピース" },
            { key = "rco:batman", title = "Batman", kind = "comic", caption = "Da leggere", added_time = 70, unread = true },
            { title = "senza chiave" }, { key = "k" },
        }
    end,
    open = function(key, ctx) opened = key .. "@" .. ctx.origin end,
    owns = function(path) return chapters[path] == true end,
    actions = function(key) return { { text = "Continua cap. 181", callback = function() end }, { text = 3 } } end,
    search_online = function() end,
}
local unlisten = R.onChange(function(id) table.insert(heard, id or "*") end)
check("registered", R.register(fake) == true and R.hasProviders() and R.get("tascabile") == fake)
check("listeners told on register", heard[#heard] == "tascabile")
local its = R.items("tascabile")
check("items without key or title dropped", #its == 2)
R.items("tascabile")
check("items cached", calls == 1)
R.changed("tascabile")
R.items("tascabile")
check("changed: items asked again", calls == 2)
check("owns by path", R.owns("/b/Tascabile/op/1.cbz") and not R.owns("/b/dune.epub"))
check("owner", R.owner("/b/Tascabile/op/1.cbz") == fake)
check("4.10.25: no 1.0 action rows (Tascabile 0.36 declares its actions)", R.actions == nil)
R.open(fake, "rco:batman", "library")
check("open with origin", opened == "rco:batman@library")
check("online search label before typing", R.onlineSearches(nil)[1].label == "Cerca nelle fonti di Tascabile",
    R.onlineSearches(nil)[1].label)
check("online search label with %", R.onlineSearches("50% off")[1].label == "Cerca «50% off» nelle fonti di Tascabile")
-- review LM-ui M5 (4.10.18): a failing online search is logged and the user is told
do
    check("M5: R.searchOnline exists", type(rawget(R, "searchOnline")) == "function")
    if type(rawget(R, "searchOnline")) == "function" then
        shown = {}
        local got
        local okp = R.searchOnline({ provider = { id = "t", label = "Tascabile", search_online = function(q) got = q end } }, "dune")
        check("M5: a working search runs, nothing shown", okp == true and got == "dune" and #shown == 0)
        local bad = R.searchOnline({ provider = { id = "t", label = "Tascabile", search_online = function() error("rete assente") end } }, "dune")
        local msg = shown[#shown]
        check("M5: a failing search -> false and a short message", bad == false and msg and msg.kind == "info"
            and type(msg.text) == "string" and msg.text:find("non è riuscita", 1, true), msg and msg.text)
    end
    for _, f in ipairs({ "library.lua", "search.lua" }) do
        local fh = io.open(PLUGIN_DIR .. "/librimela/standalone/" .. f)
        local src = fh and fh:read("*a") or ""; if fh then fh:close() end
        check("M5: " .. f .. " goes through R.searchOnline", not src:find("pcall(o.provider.search_online", 1, true)
            and src:find("searchOnline(", 1, true) ~= nil)
    end
end
-- review LM-ui B3 (4.10.19): one colour check, UI.colorOn; no copies that may diverge
do
    local function read(f)
        local fh = io.open(PLUGIN_DIR .. "/librimela/" .. f)
        local src = fh and fh:read("*a") or ""; if fh then fh:close() end
        return src
    end
    for _, f in ipairs({ "standalone/widgets.lua", "standalone/data.lua", "reader_tab.lua", "comics.lua", "colorfix.lua" }) do
        check("B3: " .. f .. " asks UI.colorOn, no copy of the screen check", not read(f):find("isColorEnabled", 1, true))
    end
    check("B3: ui.lua's UI.colorOn is the check the test stub mirrors",
        read("ui.lua"):find("return (Screen.isColorEnabled ~= nil and Screen:isColorEnabled()) and true or false", 1, true) ~= nil)
    -- 4.10.28: «Correzione colori» reaches every screen and every cover
    check("colori: UI.refresh asks colorfix.refreshMode", (read("ui.lua"):match("function UI%.refresh.-\nend") or ""):find("refreshMode(mode, w.has_images, page_change)", 1, true) ~= nil)
    -- 4.10.29 (review of 4.10.28, M4): at Forte only the screens' page change may flash
    for _, f in ipairs({ "library", "history", "booklist" }) do
        local src = read("standalone/" .. f .. ".lua")
        check("colori: " .. f .. " marks only goPage as a page change",
            (src:match(":goPage%(p%).-\nend") or ""):find("self._page_change = true", 1, true) ~= nil
            and src:find('UI.refresh(self, "ui", { page_change = self._page_change })\n    self._page_change = nil', 1, true) ~= nil)
    end
    do -- 4.10.29: Data.cover and Data.coverFile share finishCover (grey screen, saturation)
        local d = read("standalone/data.lua")
        check("colori: Data.cover and Data.coverFile saturate the covers",
            (d:match("local function finishCover%(.-\nend") or ""):find("CF.saturate(bb)", 1, true) ~= nil
            and (d:match("function Data%.cover%(.-\nend") or ""):find("finishCover(bb)", 1, true) ~= nil
            and (d:match("function Data%.coverFile%(.-\nend") or ""):find("finishCover(Data.imageFile(", 1, true) ~= nil)
    end
    check("colori: the drawer cover from a provider file too", read("reader_tab.lua"):find('require("librimela/colorfix").saturate(cb)', 1, true) ~= nil)
    check("B3: the drawer uses UI.colorOn", read("reader_tab.lua"):find("UI.colorOn()", 1, true) ~= nil
        and not read("reader_tab.lua"):find("Data.colorOn()", 1, true))
end
local bad = { id = "rotto", items = function() error("boom") end, open = function() error("boom") end,
    owns = function() error("boom") end }
R.register(bad)
check("failing provider: no items, no crash", #R.items("rotto") == 0 and not R.owns("/x") and R.open(bad, "k", "home") == false)
R.unregister("rotto")
unlisten()
local before = #heard
R.changed()
check("listener removed", #heard == before)

print("== Content Provider API: lists")
do
    local p1 = Data.extPath("tascabile", "mangaworld:one piece/1")
    check("pseudo path encodes the key", p1 == "librimela-ext://tascabile/mangaworld:one%20piece%2F1", p1)
    local pp, it = Data.extLookup(p1)
    check("pseudo path found again", pp == fake and it and it.title == "One Piece")
    check("unknown item: nil", Data.extLookup("librimela-ext://tascabile/zzz") == nil and Data.extLookup("/b/a.epub") == nil)
    check("kind manga/comic: Fumetto", Data.kind(p1) == "Fumetto")
    check("title from the provider", Data.fileTitle(p1) == "One Piece")
    local info = Data.bookInfo(p1)
    check("info: caption from the provider, no percentage", info.caption == "Cap. 181 · 10%" and info.percent == nil)
    check("status: unread item is Da leggere", Data.status(Data.extPath("tascabile", "rco:batman")) == "new"
        and Data.status(p1) == "reading")
    -- library: scanned files minus the provider's chapters + one entry per series
    Data._scan = { root = "/b", at = os.time(), items = {
        { file = "/b/dune.epub", mtime = 60 }, { file = "/b/Tascabile/op/1.cbz", mtime = 90 } } }
    local lib = Data.libraryItems("/b", 300)
    local set = {}
    for _, e in ipairs(lib) do set[e.file] = true end
    check("Libreria: chapter file hidden, one entry per series", #lib == 3 and not set["/b/Tascabile/op/1.cbz"]
        and set[p1] and set["/b/dune.epub"])
    do -- review: chapters deleted while the Libreria is open: the kept scan still has them
        local R, saved_cached, saved_items = require("librimela/content/registry"), Data.scanCached, Data._scan
        local owns, scans = R.owns, 0
        Data.scanCached = function(root, age, env)
            if age == 0 then
                scans = scans + 1
                Data._scan = { root = root, at = os.time(), items = { { file = "/b/dune.epub", mtime = 60 } } }
                return Data._scan.items
            end
            return saved_cached(root, age, env)
        end
        Data.libraryItems("/b", 300)
        check("Libreria: provider's files as before: the kept scan is used", scans == 0)
        R.owns = function() return false end
        local after = Data.libraryItems("/b", 300)
        local ghost = false
        for _, e in ipairs(after) do ghost = ghost or e.file == "/b/Tascabile/op/1.cbz" end
        check("Libreria: a chapter just deleted by its provider does not come back as a book", not ghost and scans == 1, tostring(scans))
        Data.libraryItems("/b", 300)
        check("Libreria: the folder is read again once", scans == 1)
        R.owns, Data.scanCached, Data._scan = owns, saved_cached, saved_items
    end
    local found = Data.select(lib, { query = "ワンピース" })
    check("search: provider search_text", #found == 1 and found[1].file == p1)
    check("search: by author", #Data.select(lib, { query = "oda" }) == 1)
    check("filter manga: provider kind manga", #Data.arrange(lib, "manga", "title", nil, nil, function() return nil end) == 1)
    check("filter comics: provider kind comic", #Data.arrange(lib, "comics", "title") == 1)
    check("filter books: local EPUB only", #Data.arrange(lib, "books", "title") == 1)
    check("format filter hides provider series", #Data.refine(lib, { format = "epub" }) == 1)
    check("offline only: series without offline=false kept", #Data.refine(lib, { offline_only = true }) == 3)
    local rec = Data.arrange(lib, "all", "recent", { ["/b/dune.epub"] = 400 })
    check("sort recent: provider recent_time counts", rec[1].file == p1 and rec[2].file == "/b/dune.epub")
    local tbr = Data.shelf(lib, { n = 8, unread_only = true, last_read = {},
        status_of = function(f) return Data.isExt(f) and Data.status(f) or "reading" end })
    check("Da leggere: unread series included", #tbr == 1 and tbr[1] == Data.extPath("tascabile", "rco:batman"))
    -- recent: history without the chapter, merged with the series by time
    package.loaded["readhistory"] = { hist = {
        { file = "/b/Tascabile/op/1.cbz", time = 600 }, { file = "/b/dune.epub", time = 400 } } }
    package.loaded["libs/libkoreader-lfs"] = { attributes = function() return "file" end }
    local recent = Data.recentEntries(5)
    check("Continua/Recenti: series instead of its chapter, by time", #recent == 2 and recent[1] == p1
        and recent[2] == "/b/dune.epub", table.concat(recent, ","))
    package.loaded["readhistory"] = nil
    package.loaded["libs/libkoreader-lfs"] = nil
    -- registered Tascabile: its owns decides, not the download folder
    local fmT = { tascabile = { _shared = { ctx = { download_dir = function() return "/b/Tascabile" end } } } }
    local hide = Data.hiddenFn(fmT)
    check("registered provider: owns decides (series removed from its library = local file)",
        hide("/b/Tascabile/op/1.cbz") and not hide("/b/Tascabile/old/2.cbz"))
    R.unregister("tascabile")
    local hide2 = Data.hiddenFn(fmT)
    check("4.10.25: Tascabile not registered: its download folder hides nothing", not (hide2 and hide2("/b/Tascabile/old/2.cbz")))
    check("no provider, no Tascabile: nothing hidden", Data.hiddenFn({}) == nil)
    Data._scan = nil
end
R._reset()

print("== Quick panel (D2)")
local Quick = require("librimela/standalone/quick")
check("percent: ends and middle", Quick.percent(0, 0, 24) == 0 and Quick.percent(24, 0, 24) == 100
    and Quick.percent(12, 0, 24) == 50)
check("percent: empty range is 0", Quick.percent(5, 3, 3) == 0)
-- fake device: light 0..24, warmth, Wi-Fi
local function fakeDevice(o)
    local powerd = { fl_min = 0, fl_max = 24, fl_intensity = o.intensity or 12, is_fl_on = o.on ~= false,
        fl_warmth = o.warmth or 30, resume_saved = 0 }
    function powerd:isFrontlightOn() return self.is_fl_on end
    function powerd:frontlightIntensity() return self.is_fl_on and self.fl_intensity or 0 end
    function powerd:setIntensity(v) self.fl_intensity = v; self.is_fl_on = v > self.fl_min end
    function powerd:turnOffFrontlight() self.is_fl_on = false end
    function powerd:toggleFrontlight() self.is_fl_on = not self.is_fl_on end
    function powerd:updateResumeFrontlightState() self.resume_saved = self.resume_saved + 1 end
    function powerd:frontlightWarmth() return self.fl_warmth end
    function powerd:setWarmth(v) self.fl_warmth = v end
    local dev = { powerd = powerd }
    function dev:getPowerDevice() return self.powerd end
    function dev:hasFrontlight() return o.light ~= false end
    function dev:hasNaturalLight() return o.natural ~= false end
    function dev:hasWifiToggle() return o.wifi ~= false end
    return dev
end
local net = { on = true }
function net:isWifiOn() return self.on end

local dev = fakeDevice{}
local st = Quick.state(dev, net)
check("state: light 50%, warmth 30, Wi-Fi on", st.light and st.light.on and st.light.pct == 50
    and st.warmth == 30 and st.wifi == true and st.night == false)
local lr = Quick.lightRange(dev)
check("light range: native 0-24, value 12, on", lr and lr.min == 0 and lr.max == 24 and lr.value == 12 and lr.on)
Quick.setLight(20, dev)
check("set light 20: on, resume state saved", dev.powerd.fl_intensity == 20 and dev.powerd.is_fl_on
    and dev.powerd.resume_saved == 1)
Quick.setLight(0, dev)
check("set light to the bottom: turned off, level kept", dev.powerd.is_fl_on == false and dev.powerd.fl_intensity == 20)
check("light off: slider at the left end, label 'spenta'", Quick.lightRange(dev).value == 0
    and Quick.valueLabels(Quick.lightRange(dev)).light == "spenta")
Quick.setLight(99, dev)
check("set light above the range: clamped", dev.powerd.fl_intensity == 24)
Quick.toggleLight(dev)
check("toggle light", dev.powerd.is_fl_on == false)
-- warmth: KOReader scale 0-100 inside, native levels outside (Colorsoft: 24)
dev.powerd.fl_warmth_max = 24
function dev.powerd:toNativeWarmth(v) return math.floor(v * 24 / 100 + 0.5) end
function dev.powerd:fromNativeWarmth(v) return math.floor(v * 100 / 24 + 0.5) end
dev.powerd.fl_warmth = 50
local wr = Quick.warmthRange(dev)
check("warmth range: 24 native levels, step 1, value 12", wr and wr.max == 24 and wr.step == 1 and wr.value == 12)
Quick.setWarmth(13, dev)
check("set warmth 13 (native) -> 54 (KOReader)", dev.powerd.fl_warmth == 54)
Quick.setWarmth(30, dev)
check("set warmth above the levels: clamped to 100", dev.powerd.fl_warmth == 100)
check("value labels: light %, warmth 'x di max'", Quick.valueLabels({ on = true, value = 12, min = 0, max = 24 },
    { value = 13, max = 24 }).light == "50%" and Quick.valueLabels(nil, { value = 13, max = 24 }).warmth == "13 di 24")
local plain = fakeDevice{}
check("warmth without native scale: 0-100 in steps of 5", Quick.warmthRange(plain).max == 100
    and Quick.warmthRange(plain).step == 5 and Quick.warmthRange(plain).value == 30)
local bare = fakeDevice{ light = false, natural = false, wifi = false }
local stb = Quick.state(bare, net)
check("device without light, warmth, Wi-Fi: nothing but night mode", stb.light == nil and stb.warmth == nil
    and stb.wifi == nil and Quick.lightRange(bare) == nil and Quick.warmthRange(bare) == nil)
check("light without warmth", Quick.lightRange(fakeDevice{ natural = false }) ~= nil
    and Quick.warmthRange(fakeDevice{ natural = false }) == nil)
net.on = false
check("Wi-Fi off state", Quick.state(dev, net).wifi == false)
local qb
for _, b in ipairs(Nav.moreItems(p0, nil)) do
    if b.text == "Luce, Wi-Fi, notte" then qb = b end
end
check("Altro lists Luce, Wi-Fi, notte", qb ~= nil)

print("== Goals and history (D3)")
check("day label in Italian", Data.dayLabel("2026-12-05") == "sabato 5 dicembre 2026"
    and Data.dayLabel("2026-01-01") == "giovedì 1 gennaio 2026")
check("day label: invalid day", Data.dayLabel("2026-13-01") == nil and Data.dayLabel("ieri") == nil)
local fin, titles = Data.countFinished({
    { status = "complete", modified = "2026-03-02", title = "A" },
    { status = "complete", modified = "2025-12-31", title = "B" },
    { status = "reading", modified = "2026-05-01", title = "C" },
    { status = "complete", title = "D" },
    { status = "complete", modified = "2026-11-30", title = "E" },
}, 2026)
check("finished in 2026: only complete with a 2026 date, newest first", fin == 2 and titles[1] == "E" and titles[2] == "A")
check("finished: empty list", Data.countFinished(nil, 2026) == 0)
do -- review LM-core B10 (4.10.21): one «finished in the year» filter, one table of month names
    local BMf = require("librimela/standalone/booklist_model")
    local HMf = require("librimela/standalone/history_model")
    local saved = BMf.finishedList
    BMf.finishedList = function() return { { title = "X" }, { title = "Y" }, { title = "Z" } } end
    local n3, t3 = Data.countFinished({}, 2026)
    BMf.finishedList = saved
    check("B10: the Statistics count is the «Finiti» list's (one filter)", n3 == 3 and t3[3] == "Z", tostring(n3))
    check("B10: one table of month names", Data.MONTHS == BMf.MONTHS and HMf.MONTHS == BMf.MONTHS
        and BMf.MONTHS[12] == "dicembre")
end
check("goal labels", Data.goalLabel("daily", 30) == "30 minuti al giorno"
    and Data.goalLabel("yearly", 12) == "12 libri all'anno" and Data.goalLabel("yearly", 0):find("Nessun") == 1)
do
    local heat = { weeks = 2, cells = { { { day = "a", secs = 1 }, false, false, false, false, false, false },
        { { day = "b", secs = 2 }, { day = "c", secs = 0 }, false, false, false, false, false } } }
    check("heat cell: first cell", (Data.heatCellAt(heat, 5, 5, 20, 4) or {}).day == "a")
    check("heat cell: second column, second row", (Data.heatCellAt(heat, 30, 30, 20, 4) or {}).day == "c")
    check("heat cell: in a gap", Data.heatCellAt(heat, 21, 5, 20, 4) == nil)
    check("heat cell: future day (false) and outside", Data.heatCellAt(heat, 5, 30, 20, 4) == nil
        and Data.heatCellAt(heat, 80, 5, 20, 4) == nil and Data.heatCellAt(heat, -1, 5, 20, 4) == nil
        and Data.heatCellAt(heat, 5, 200, 20, 4) == nil)
end
do
    -- history with sidecars: one finished this year, one reading, one without sidecar
    local saved_rh, saved_ds = package.loaded["readhistory"], package.loaded["docsettings"]
    package.loaded["readhistory"] = { hist = { { file = "/b/one.epub" }, { file = "/b/two.epub" }, { file = "/b/three.epub" },
        { file = "librimela-ext://tascabile/x" } } }
    local sidecars = {
        ["/b/one.epub"] = { summary = { status = "complete", modified = "2026-02-03" }, doc_props = { title = "Uno" } },
        ["/b/two.epub"] = { summary = { status = "reading", modified = "2026-02-04" } },
    }
    package.loaded["docsettings"] = {
        hasSidecarFile = function(_, fp) return sidecars[fp] ~= nil end,
        open = function(_, fp) return { readSetting = function(_, k) return sidecars[fp][k] end } end,
    }
    local st = Data.historyStatuses()
    check("history statuses: only finished books, with title", #st == 1 and st[1].title == "Uno"
        and st[1].modified == "2026-02-03")
    check("history statuses -> 1 finished in 2026", Data.countFinished(st, 2026) == 1)
    package.loaded["readhistory"], package.loaded["docsettings"] = saved_rh, saved_ds
end
do
    local st = { a = "complete", b = "reading", c = "new", d = "reading", e = "complete" }
    local cont, rest = Data.continueSplit({ "a", "b", "c", "d", "e" }, 2, function(fp) return st[fp] end)
    -- 4.10.17 (D87): «new» (marked «Da leggere») is left out too
    check("Continua a leggere skips finished books and books marked «Da leggere»",
        #cont == 2 and cont[1] == "b" and cont[2] == "d")
    check("finished and older books stay for Recenti, in order; «Da leggere» is not a Recenti book",
        #rest == 2 and rest[1] == "a" and rest[2] == "e")
    local c2 = Data.continueSplit({ "a", "e" }, 2, function(fp) return st[fp] end)
    check("all finished: nothing to continue", #c2 == 0)
end
check("goal settings have defaults", Settings.read("home_yearly_goal_books") == 0)

print("== Reader drawer (D4.1): book data")
local RT = require("librimela/reader_tab")
local function fakeUi(o)
    o = o or {}
    local ui = {
        document = { file = o.file or "/b/dune.epub", provider = o.provider or "crengine",
            getPageCount = function() return o.pages or 200 end },
        doc_props = o.props or { display_title = "Dune", authors = "Frank Herbert\nAltro" },
        getCurrentPage = function() return o.page or 50 end,
        toc = o.toc,
        statistics = o.stats,
        doc_settings = { readSetting = function(_, k) if k == "summary" then return o.summary end end },
    }
    return ui
end
local toc = { getTocTitleByPage = function(_, pn) return pn == 50 and "  Capitolo 3 " or "" end,
    getChapterPagesLeft = function() return 7 end }
local stats = { isEnabled = function() return true end, book_read_time = 3900, book_read_pages = 39, avg_time = 100 }
local d = RT.bookData(fakeUi{ toc = toc, stats = stats, summary = { status = "reading" } })
check("title from doc_props", d.title == "Dune", d.title)
check("authors on one line", d.authors == "Frank Herbert, Altro", d.authors)
check("page / pages / percent", d.page == 50 and d.pages == 200 and math.abs(d.percent - 0.25) < 1e-9)
check("chapter trimmed", d.chapter == "Capitolo 3", d.chapter)
check("pages left in chapter", d.chapter_left == 7)
check("time read from statistics", d.read_secs == 3900)
check("time left = pages left x avg", d.left_secs == 150 * 100, d.left_secs)
check("status label", d.status_label == "In lettura")
check("kind book", d.kind == "book")
local p = RT.progressLines(d)
check("main line", p.main == "Pagina 50 di 200 · 25%", p.main)
check("times on one line", p.times == "Letto 1 h 05 min · restano circa 4 h 10 min", p.times)
check("chapter with pages left", p.chapter == "Capitolo 3 · 7 pagine alla fine", p.chapter)
check("no data: nothing", next(RT.progressLines({})) == nil)

d = RT.bookData(fakeUi{ file = "/c/one.cbz", provider = "mupdf", props = { title = "" },
    stats = { isEnabled = function() return true end, book_read_time = 0, book_read_pages = 0, avg_time = 45 } })
check("comic kind from extension", d.kind == "comic")
check("empty title hidden", d.title == nil)
check("no TOC: no chapter", d.chapter == nil and d.chapter_left == nil)
check("no pages read yet: no time estimate", d.left_secs == nil and d.read_secs == nil)
check("no status: hidden", d.status_label == nil)
d = RT.bookData(fakeUi{ file = "/p/a.pdf", provider = "mupdf",
    stats = { isEnabled = function() return false end, book_read_time = 99, book_read_pages = 3, avg_time = 9 } })
check("pdf kind", d.kind == "pdf")
check("statistics off: nothing shown", d.read_secs == nil and d.left_secs == nil)
check("statistics off: no times line", RT.progressLines(d).times == nil)
check("no document: nil", RT.bookData({}) == nil)
check("unknown status hidden", RT.bookData(fakeUi{ summary = { status = "weird" } }).status_label == nil)

d = RT.bookData(fakeUi{ toc = toc, page = 5, pages = 20 }, function(path)
    return path == "/b/dune.epub" and { series = "One Piece", chapter = "Cap. 1100", source = "MangaDex" } or nil end)
check("provider: series", d.series == "One Piece")
check("provider: the series is the title (not the download name)", d.title == "One Piece")
check("provider: chapter replaces TOC", d.chapter == "Cap. 1100")
check("provider: no chapter-pages line", d.chapter_left == nil)
p = RT.progressLines(d)
check("provider: progress is the chapter's", p.main == "Capitolo · pagina 5 di 20 · 25%", p.main)
check("provider: page and percent apart", p.page == "Capitolo · pagina 5 di 20" and p.percent == "25%")

print("== Reader drawer (D4.10): progress, time left, settings")
p = RT.progressLines(RT.bookData(fakeUi{ toc = toc, stats = stats }))
check("page and percent are separate texts", p.page == "Pagina 50 di 200" and p.percent == "25%", p.page)
do
    local ui = fakeUi{ stats = stats }
    ui.document.getTotalPagesLeft = function(_, pn) return pn == 50 and 120 or 0 end
    check("time left uses KOReader's pages left (hidden flows)", RT.bookData(ui).left_secs == 120 * 100)
end
print("== Reader drawer 4.12.0: big numbers")
check("4.12.0 shortDuration: minutes and hours", RT.shortDuration(25 * 60) == "25 min"
    and RT.shortDuration(130 * 60) == "2 h 10" and RT.shortDuration(5) == "1 min")
do
    local cells = RT.statCells({ page = 50, pages = 200, percent = 0.25, chapter_left = 7, avg = 60 })
    check("4.12.0 statCells: read, chapter and book in time",
        #cells == 3 and cells[1].value == "25%" and cells[1].label == "Letto"
        and cells[2].value == "7 min" and cells[2].label == "Al capitolo"
        and cells[3].value == "2 h 30" and cells[3].label == "Al libro")
    cells = RT.statCells({ page = 50, pages = 200, percent = 0.25 })
    check("4.12.0 statCells: without statistics, the book in pages (no chapter)",
        #cells == 2 and cells[2].value == "150 pag." and cells[2].label == "Al libro")
    -- E-3 of 4.13.0 (Dune, 7168 pages, hundreds of TOC entries): the chapter marks merged
    -- into a dark block over the bar. Too many for the width: none; never two too close
    check("4.13 Libro tab: chapter marks spaced, none when too many", type(RT.tickXs) == "function"
        and #RT.tickXs({ 1, 50, 100, 150 }, 200, 1000, 20) == 3
        and RT.tickXs({ 1, 50, 100, 150 }, 200, 1000, 20)[1] == math.floor(1000 * 49 / 200)
        and #RT.tickXs({ 1, 50, 51, 150 }, 200, 1000, 20) == 2
        and #RT.tickXs(nil, 200, 1000, 20) == 0)
    -- review of 4.13.0: with more than ~46 TOC entries no mark at all; now a regular subset
    -- (never two closer than min_gap), and the bar takes the first-level chapters
    do
        local many = {}
        for i = 1, 400 do many[i] = i * 17 end
        local xs = RT.tickXs(many, 7168, 1000, 20)
        local spaced = #xs > 20
        for i = 2, #xs do if xs[i] - xs[i - 1] < 20 then spaced = false end end
        check("4.13.1 Libro tab: many entries give a regular subset of marks", spaced and #xs <= 50, #xs)
        local toc = { getTocTicks = function(_, level) return level == 1 and { 1, 100, 200 } or nil end,
            getTocTicksFlattened = function() return { 1, 50, 100, 150, 200 } end }
        local flat = { getTocTicks = function(_, level) return level == 1 and { 1 } or nil end,
            getTocTicksFlattened = function() return { 1, 50, 100 } end }
        check("4.13.1 Libro tab: the bar marks the first-level chapters", type(RT.barTicks) == "function"
            and #RT.barTicks(toc) == 3 and #RT.barTicks(flat) == 3 and RT.barTicks(nil) == nil
            and #RT.barTicks({ getTocTicksFlattened = function() return { 1, 9 } end }) == 2)
    end
    -- review of 4.12.0: in landscape the «Libro» tab was taller than the screen (the
    -- menu's last row cut off): smaller cover and tighter gaps there
    check("4.13 Libro tab: compact layout in landscape", type(RT.layout) == "function"
        and RT.layout(1696, 1272).cover_h < RT.layout(1272, 1696).cover_h
        and RT.layout(1696, 1272).gap < RT.layout(1272, 1696).gap
        and RT.layout(1272, 1696).cover_h == 132 and RT.layout(nil, nil).cover_h == 132)
    cells = RT.statCells({ page = 5, pages = 20, percent = 0.25, provider = true, chapter_left = 3 })
    check("4.12.0 statCells: a provider's file is one chapter", #cells == 2 and cells[2].label == "Al capitolo"
        and cells[2].value == "15 pag.")
    check("4.12.0 statCells: no page, nothing", #RT.statCells({}) == 0)
end
check("withAction: off keeps the order", table.concat(RT.withAction({ "home", "toc", "aa" }, "toc", false), ",") == "home,aa")
check("withAction: on goes to its place", table.concat(RT.withAction({ "toc", "aa" }, "search", true), ",") == "toc,search,aa")
check("withAction: on at the start", table.concat(RT.withAction({ "aa", "home" }, "toc", true), ",") == "toc,aa,home")
check("withAction: unknown id ignored", table.concat(RT.withAction({ "toc" }, "nope", true), ",") == "toc")
check("withAction: no duplicates", table.concat(RT.withAction({ "toc" }, "toc", true), ",") == "toc")
do
    local Glue = require("librimela/standalone/glue")
    require("librimela/standalone/router").setMode("standalone")
    local items = RT.menuItems(Glue.toggle)
    local by = {}
    for _, it in ipairs(items) do by[it.text] = it end
    local first, sep = by["Apri il menu in alto sulla tendina"], by["Menu in alto e in basso separati"]
    check("settings: the three switches", by["Tendina del libro nel menu in alto"] and first and sep)
    Settings.save("reader_tab_open_first", nil); Settings.save("reader_tab_separate_menus", nil)
    check("settings: on by default", first.checked_func() and sep.checked_func() and RT.openFirst() and RT.separateMenus())
    first.callback(); sep.callback()
    check("settings: off is saved", Settings.read("reader_tab_open_first") == false and not RT.openFirst()
        and Settings.read("reader_tab_separate_menus") == false and not RT.separateMenus())
    first.callback(); sep.callback()
    check("settings: on again", RT.openFirst() and RT.separateMenus())
    local acts = by["Azioni rapide"].sub_item_table
    local search, reset
    for _, it in ipairs(acts) do
        if it.text == "Cerca" then search = it end
        if it.text == "Ripristina le azioni predefinite" then reset = it end
    end
    Settings.save("reader_tab_actions", nil)
    check("actions: one item per action + reset", #acts == #RT.ACTION_ORDER + 1 and search and reset)
    check("actions: defaults checked, reset disabled", search.checked_func() and not reset.enabled_func())
    search.callback()
    check("actions: unchecked -> saved list without it", not search.checked_func()
        and table.concat(Settings.read("reader_tab_actions"), ",") == "toc,bookmarks,goto,aa,home")
    search.callback()
    check("actions: checked again in its place", table.concat(RT.actions(), ",") == "toc,bookmarks,search,goto,aa,home")
    reset.callback()
    check("actions: reset = defaults", Settings.read("reader_tab_actions") == nil)
    Settings.save("reader_tab_open_first", nil); Settings.save("reader_tab_separate_menus", nil)
end

print("== Reader drawer: tab insertion")
local function menuWith(n, last)
    local t = {}
    for i = 1, n do t[i] = { icon = "native" .. i } end
    return { tab_item_table = t, last_tab_index = last }
end
local m = menuWith(5, 3)
RT.prepare(m, true, ".")
check("tab inserted first", m.tab_item_table[1]._lm_reader_tab and #m.tab_item_table == 6)
check("tab not remembered", m.tab_item_table[1].remember == false)
check("last tab still the same native tab", m.last_tab_index == 4)
RT.prepare(m, true, ".")
check("prepare idempotent", #m.tab_item_table == 6 and m.last_tab_index == 4)
m.tab_item_table = menuWith(5).tab_item_table -- KOReader rebuilt the menu (onRebuildMenu)
RT.prepare(m, true, ".")
check("rebuilt table: tab again, index not shifted twice", #m.tab_item_table == 6 and m.last_tab_index == 4)
RT.prepare(m, false, ".")
check("disabled: tab removed", #m.tab_item_table == 5 and not m.tab_item_table[1]._lm_reader_tab)
check("disabled: index back to KOReader's", m.last_tab_index == 3)
local ms = menuWith(5, 2); table.insert(ms.tab_item_table, 1, { _sui_qs_panel = true })
RT.prepare(ms, true, ".")
check("4.10.26: a SimpleUI tab present: ours added as always", RT.tabIndex(ms) == 1 and #ms.tab_item_table == 7)
check("icon fallback when the plugin folder is unknown", RT.tabIcon(nil) == "book.opened")

m = menuWith(5, 3); RT.prepare(m, true, ".")
check("resolve: nothing asked -> drawer", RT.resolve(m, nil, true) == 1)
check("resolve: explicit tab kept", RT.resolve(m, 6, true) == 6)
check("resolve: not default -> KOReader's choice", RT.resolve(m, nil, false) == nil)
check("centre third", RT.isCentre({ pos = { x = 600 } }, 1272) and not RT.isCentre({ pos = { x = 1100 } }, 1272)
    and not RT.isCentre({ pos = { x = 100 } }, 1272) and RT.isCentre(nil, 1272))

Settings.save("reader_tab_actions", { "home", "bogus", "toc", "home" })
check("actions: unknown and repeated dropped", table.concat(RT.actions(), ",") == "home,toc")
Settings.save("reader_tab_actions", nil)
check("actions: defaults", #RT.actions() == #RT.DEFAULT_ACTIONS)
do
    local saved_mode, saved_ret = Router.mode(), Router.state.return_to
    Router.setMode("standalone")
    Router.state.return_to = "library"
    local icon, label = RT.actionLook("home")
    -- 4.10.16 (group 4, item 7, user's decision): «Home» everywhere, it goes to the Home
    check("home action: «Home» also when the book came from the Libreria", icon == "home" and label == "Home")
    Router.state.return_to = "home"
    icon, label = RT.actionLook("home")
    check("home action: Home otherwise", icon == "home" and label == "Home")
    icon, label = RT.actionLook("toc")
    check("other actions unchanged", icon == "toc" and label == "Indice")
    Router.state.return_to = saved_ret
    Router.setMode(saved_mode)
end

print("== Reader drawer: hooks")
Router.setMode("standalone")
Settings.save("enabled", true)
local saved_index
local RM = {
    setUpdateItemTable = function(self) self.tab_item_table = menuWith(4).tab_item_table end,
    onShowMenu = function(self, tab_index)
        self.opened = tab_index
        self.menu_container = { { last_index = tab_index or self.last_tab_index } }
        return true
    end,
    _getTabIndexFromLocation = function(self, ges)
        if ges and ges.pos.x > 848 then return #self.tab_item_table end
        if ges and ges.pos.x < 424 then return 1 end
        return self.last_tab_index
    end,
    onReadSettings = function(self, config) self.last_tab_index = config.index or 1 end,
    onSaveSettings = function(self) saved_index = self.last_tab_index end,
    onTapShowMenu = function(self)
        self.ui.config:onShowConfigMenu() -- as KOReader: bottom menu first (show_bottom_menu)
        self:onShowMenu(nil)
        return true
    end,
}
local orig_set, orig_show = RM.setUpdateItemTable, RM.onShowMenu
local tm_native = 0
local TM = { updateItems = function() tm_native = tm_native + 1 end }
local orig_upd = TM.updateItems
package.loaded["device"] = package.loaded["device"] or { screen = { getWidth = function() return 1272 end } }
local dev_screen = package.loaded["device"].screen
if not dev_screen then package.loaded["device"].screen = { getWidth = function() return 1272 end } end
check("install", RT.install({ path = "." }, RM, TM))
check("install twice: same hooks", RT.install({ path = "." }, RM, TM) and RT._orig[RM].setUpdateItemTable == orig_set)
local menu = setmetatable({}, { __index = RM })
menu:onReadSettings({ index = 3 })
check("read: KOReader's index kept until the tab exists", menu.last_tab_index == 3)
menu:onShowMenu(nil)
check("menu built with the drawer first", RT.tabIndex(menu) == 1 and #menu.tab_item_table == 5)
check("opens on the drawer", menu.opened == 1)
check("remembered tab shifted", menu.last_tab_index == 4)
menu:onShowMenu(menu:_getTabIndexFromLocation({ pos = { x = 600 } }))
check("centre of the top edge: drawer", menu.opened == 1)
menu:onShowMenu(menu:_getTabIndexFromLocation({ pos = { x = 1200 } }))
check("right third: last tab (KOReader)", menu.opened == 5)
menu:onShowMenu(menu:_getTabIndexFromLocation({ pos = { x = 100 } }))
check("left third: first tab = drawer", menu.opened == 1)
Settings.save("reader_tab_open_first", false)
menu:onShowMenu(menu:_getTabIndexFromLocation({ pos = { x = 600 } }))
check("drawer not default: centre opens the last tab", menu.opened == 4)
Settings.save("reader_tab_open_first", nil)
menu:onSaveSettings()
check("saved in KOReader's numbering", saved_index == 3 and menu.last_tab_index == 4)
local fresh = setmetatable({}, { __index = RM })
fresh:setUpdateItemTable()
fresh:onReadSettings({ index = 2 })
check("read after the table exists: shifted", fresh.last_tab_index == 3)
do -- L11: opened on the drawer and closed: KOReader's remembered tab stays (D28)
    local function openClose(m, tapped)
        m:onShowMenu(nil)
        m.menu_container = m.menu_container or { { last_index = m.opened } }
        if tapped then m.menu_container[1].last_index = tapped end
        m.last_tab_index = m.menu_container[1].last_index -- ReaderMenu:onCloseReaderMenu
        m:onSaveSettings()
        m.menu_container = nil
        return saved_index
    end
    fresh:onReadSettings({ index = 2 })
    check("L11: drawer opened and closed: the remembered tab does not change", openClose(fresh) == 2)
    check("guard: L11: ...at the second time too", openClose(fresh) == 2)
    check("guard: L11: a tab tapped is remembered", openClose(fresh, 5) == 4)
end
Router.setMode("native")
menu:onShowMenu(nil)
check("native mode: no drawer", not RT.tabIndex(menu) and menu.last_tab_index == 3)
Router.setMode("standalone")

local bottom_opened = 0
local Cfg = { onShowConfigMenu = function() bottom_opened = bottom_opened + 1 end }
local cfg_inst = setmetatable({}, { __index = Cfg })
menu.ui = { config = cfg_inst }
menu:onTapShowMenu()
check("top gesture: top menu only (bottom menu not opened)", bottom_opened == 0 and menu.opened == 1)
check("ReaderConfig instance restored", rawget(cfg_inst, "onShowConfigMenu") == nil)
cfg_inst:onShowConfigMenu()
check("bottom gesture still opens the bottom menu", bottom_opened == 1)
Settings.save("reader_tab_separate_menus", false)
menu:onTapShowMenu()
check("separate menus off: KOReader's behaviour (both)", bottom_opened == 2)
Settings.save("reader_tab_separate_menus", nil)
Router.setMode("native")
menu:onTapShowMenu()
check("native mode: KOReader's behaviour (both)", bottom_opened == 3)
Router.setMode("standalone")

local tmenu = { item_table = { {} }, tab_item_table = {} }
TM.updateItems(tmenu)
check("native tab: original updateItems", tm_native == 1)
local switched
local tab_d, tab_n = RT.newTab("."), { {} }
local tm2 = { item_table = tab_d, tab_item_table = { tab_d, tab_n }, bar = { switchToTab = function(_, i) switched = i end } }
RT.plugin = { ui = {} } -- no document: the panel can't be built
TM.updateItems(tm2)
check("panel failure: falls back to the next native tab", switched == 2)
RT.uninstall()
check("uninstall restores ReaderMenu", RM.setUpdateItemTable == orig_set and RM.onShowMenu == orig_show)
-- bottom menu: the action row goes above KOReader's panel, only for this book's dialog
local CD = { update = function(self) self.dialog_frame = { { "panel", "menubar" } } end }
local orig_cd = CD.update
local row_built
local saved_row = RT.actionRow
RT.actionRow = function(_, w) row_built = w; return "ROW" end
package.loaded["ffi/blitbuffer"] = package.loaded["ffi/blitbuffer"] or { colorFromString = function() return 0 end }
package.loaded["ui/geometry"] = package.loaded["ui/geometry"] or { new = function(_, o) return o end }
package.loaded["ui/widget/linewidget"] = package.loaded["ui/widget/linewidget"] or { new = function(_, o) o.kind = "line"; return o end }
package.loaded["ui/widget/verticalspan"] = package.loaded["ui/widget/verticalspan"] or { new = function(_, o) o.kind = "span"; return o end }
local stub_ui = package.loaded["librimela/ui"]
stub_ui.px = stub_ui.px or function(v) return v end
stub_ui.COLOR = stub_ui.COLOR or { rule = "#E2E2E2" }
local the_ui = {}
RT.install({ path = ".", ui = the_ui }, RM, TM, CD)
local dlg = { ui = the_ui }
local function fakeVg(vg) vg.getSize = function() return { w = 1200 } end; return vg end
CD.update = (function(wrapped) return function(self)
    local r = orig_cd(self); fakeVg(self.dialog_frame[1]); return r end end)(orig_cd)
RT.uninstall(); RT.install({ path = ".", ui = the_ui }, RM, TM, CD)
CD.update(dlg)
local vg = dlg.dialog_frame[1]
check("bottom menu: row first, native panel kept below", vg[2] == "ROW" and vg[5] == "panel" and vg[6] == "menubar", tostring(vg[2]))
check("bottom menu: row as wide as the panel", row_built == 1200)
local other = { ui = {} }
CD.update(other)
check("another reader's dialog: untouched", #other.dialog_frame[1] == 2)
Router.setMode("native")
local dn = { ui = the_ui }
CD.update(dn)
check("native mode: bottom menu untouched", #dn.dialog_frame[1] == 2)
Router.setMode("standalone")
do -- D4.4: LibriMela's panel replaces KOReader's; on error KOReader's stays
    local real_cp = package.loaded["librimela/config_panel"]
    package.loaded["librimela/config_panel"] = { enabled = function() return true end,
        restyle = function(d, _, row) d.dialog_frame = "CARD"; d.got_row = row ~= nil end }
    local d1 = { ui = the_ui }
    CD.update(d1)
    check("restyle on: LibriMela panel in place of KOReader's", d1.dialog_frame == "CARD" and d1.got_row)
    package.loaded["librimela/config_panel"] = { enabled = function() return true end,
        restyle = function(d) d.dialog_frame = "HALF"; d.layout = "X"; error("boom") end }
    local d2 = { ui = the_ui }
    CD.update(d2)
    check("restyle error: KOReader's panel restored, with the action row",
        type(d2.dialog_frame) == "table" and d2.dialog_frame[1][2] == "ROW" and d2.layout == nil)
    package.loaded["librimela/config_panel"] = { enabled = function() return false end,
        restyle = function() error("must not run") end }
    local d3 = { ui = the_ui }
    CD.update(d3)
    check("restyle off: KOReader's panel with the action row", d3.dialog_frame[1][2] == "ROW")
    local d4 = { ui = {} }
    package.loaded["librimela/config_panel"] = { enabled = function() return true end,
        restyle = function(d) d.dialog_frame = "CARD" end }
    CD.update(d4)
    check("restyle: another reader's dialog untouched", d4.dialog_frame ~= "CARD")
    package.loaded["librimela/config_panel"] = real_cp
end
check("decorate twice: one row", RT.decorateConfig(dlg, { ui = the_ui }) == false)
RT.uninstall()
check("uninstall restores ConfigDialog", CD.update ~= nil and not RT.installed())
RT.actionRow = saved_row
check("uninstall restores TouchMenu", TM.updateItems == orig_upd and not RT.installed())
RT.install({ path = "." }, RM, TM)
local foreign = function() end
RM.onShowMenu = foreign -- another patch wrapped on top of ours
RT.uninstall()
check("uninstall leaves a foreign wrapper alone", RM.onShowMenu == foreign and RM.setUpdateItemTable == orig_set)
-- 4.10.6: a foreign wrapper that calls ours, after our uninstall and after a reinstall
do
    local base_calls = 0
    local Klass = { onShowMenu = function() base_calls = base_calls + 1; return "base" end,
        setUpdateItemTable = function() end, _getTabIndexFromLocation = function() return 1 end,
        onReadSettings = function() end, onSaveSettings = function() end }
    local TK = { updateItems = function() end }
    RT.install({ path = "." }, Klass, TK)
    local ours = Klass.onShowMenu
    Klass.onShowMenu = function(...) return ours(...) end -- another patch, on top of ours
    RT.uninstall()
    local me = setmetatable({ tab_item_table = { {} } }, { __index = Klass })
    local ok1, r1 = pcall(Klass.onShowMenu, me, 1, true)
    check("foreign wrapper after our uninstall: reaches KOReader's method", ok1 and base_calls == 1, tostring(r1))
    RT.install({ path = "." }, Klass, TK)
    local ok2, r2 = pcall(Klass.onShowMenu, me, 1, true)
    check("reinstall over a foreign wrapper: no recursion", ok2 and base_calls == 2, tostring(r2) .. " calls=" .. base_calls)
    RT.uninstall()
end

print("== Library drawer: first tab of the file manager's top menu (4.1.1)")
do
    local savedG = G_reader_settings
    local gs = { data = {} }
    function gs:readSetting(k) return self.data[k] end
    function gs:saveSetting(k, v) self.data[k] = v end
    function gs:isTrue(k) return self.data[k] == true end
    G_reader_settings = gs
    local FMM = {
        setUpdateItemTable = function(self) self.tab_item_table = menuWith(5).tab_item_table end,
        onShowMenu = function(self, tab_index, do_not_show)
            self.opened = tab_index
            self.menu_container = { { last_index = tab_index or G_reader_settings:readSetting("filemanagermenu_tab_index") or 1 } }
            return true end,
        _getTabIndexFromLocation = function(self, ges)
            if ges and ges.pos.x > 848 then return #self.tab_item_table end
            if ges and ges.pos.x < 424 then return 1 end
            return G_reader_settings:readSetting("filemanagermenu_tab_index") or 1
        end,
        onCloseFileManagerMenu = function(self)
            G_reader_settings:saveSetting("filemanagermenu_tab_index", self.menu_container[1].last_index)
            self.menu_container = nil; return true
        end,
    }
    local orig_fm_show = FMM.onShowMenu
    local RM2, TM2 = { setUpdateItemTable = function() end, onShowMenu = function() end }, { updateItems = function() end }
    local fmplug = { path = ".", ui = { menu = nil } }
    check("library drawer: installed", RT.installFM(fmplug, FMM, RM2, TM2) and RT._fm_installed and RT.fm_plugin == fmplug)
    check("library drawer: install twice is a no-op", RT.installFM(fmplug, FMM, RM2, TM2) and RT._orig[FMM].onShowMenu == orig_fm_show)
    local fmenu = setmetatable({}, { __index = FMM })
    fmenu:onShowMenu()
    check("library menu: drawer first and open on it", RT.tabIndex(fmenu) == 1 and #fmenu.tab_item_table == 6
        and fmenu.opened == 1 and fmenu.tab_item_table[1]._lm_fm_tab == true)
    -- the user moves to a native tab (3 with the drawer = KOReader's 2) and closes
    fmenu.menu_container[1].last_index = 3
    fmenu:onCloseFileManagerMenu()
    check("library menu: saved in KOReader's numbering", gs.data.filemanagermenu_tab_index == 2)
    fmenu:onShowMenu(fmenu:_getTabIndexFromLocation({ pos = { x = 600 } }))
    check("library menu: centre of the top edge -> drawer", fmenu.opened == 1)
    fmenu:onCloseFileManagerMenu()
    check("L11: library menu opened on the drawer and closed: the remembered tab does not change",
        gs.data.filemanagermenu_tab_index == 2, gs.data.filemanagermenu_tab_index)
    gs.data.filemanagermenu_tab_index = 2
    fmenu:onShowMenu(fmenu:_getTabIndexFromLocation({ pos = { x = 1200 } }))
    check("library menu: right third -> last tab", fmenu.opened == 6)
    Settings.save("reader_tab_open_first", false)
    fmenu:onShowMenu(fmenu:_getTabIndexFromLocation({ pos = { x = 600 } }))
    check("library menu: drawer not default -> last native tab (shifted)", fmenu.opened == 3)
    Settings.save("reader_tab_open_first", nil)
    fmenu:onShowMenu(nil, true) -- KOReader's onRebuildMenu: the tab the user was on
    check("library menu: rebuild keeps the native tab", fmenu.opened == 3)
    Router.setMode("native")
    local nm = setmetatable({}, { __index = FMM })
    nm:onShowMenu()
    check("library menu: native mode -> no drawer, KOReader's index", not RT.tabIndex(nm) and nm.opened == nil)
    Router.setMode("standalone")
    -- TouchMenu: the library tab is drawn with the file manager's instance (no document)
    local drawn
    local saved_bp = RT.buildPanel
    RT.buildPanel = function(_, p) drawn = p; error("stop here") end
    local stubs = { "ui/widget/focusmanager", "ui/bidi", "datetime" }
    local saved_st = {}
    for _, n in ipairs(stubs) do saved_st[n] = package.loaded[n]; package.loaded[n] = package.loaded[n] or {} end
    local tab_fm = RT.newTab(".", true)
    TM2.updateItems({ item_table = tab_fm, tab_item_table = { tab_fm, { {} } }, bar = { switchToTab = function() end } })
    for _, n in ipairs(stubs) do package.loaded[n] = saved_st[n] end
    check("library tab: panel built for the file manager's instance", drawn == fmplug)
    RT.buildPanel = saved_bp
    -- LibriMela screens: the top swipe opens this menu, the quick panel as fallback
    local shown_menu, quick_from_top = 0, nil
    local saved_q = package.loaded["librimela/standalone/quick"]
    package.loaded["librimela/standalone/quick"] = { show = function(_, o) quick_from_top = o and o.from_top end }
    local p_ok = { ui = { menu = { onShowMenu = function() shown_menu = shown_menu + 1 end } } }
    check("top swipe on a screen: KOReader's top menu with the drawer", Glue.openTopMenu(p_ok) == "menu" and shown_menu == 1)
    Settings.save("reader_tab", false)
    check("drawer switched off: quick panel from the top", Glue.openTopMenu(p_ok) == "quick" and quick_from_top == true)
    Settings.save("reader_tab", nil)
    package.loaded["librimela/standalone/quick"] = saved_q
    RT.uninstall()
    check("uninstall restores FileManagerMenu", FMM.onShowMenu == orig_fm_show and not RT._fm_installed)
    G_reader_settings = savedG
end

print("== Content API: describe")
R._reset()
R.register({ id = "tasc", items = function() return {} end, open = function() end,
    owns = function(p) return p:match("^/tasc/") ~= nil end,
    describe = function(p) if p:match("bad") then error("boom") end
        local c = p:match("cover=(.*)$") or "/tmp/ko/tasc/covers/op.jpg"
        return { series = "One Piece", chapter = "Cap. 3", source = 42, cover_file = c } end })
local dd = R.describe("/tasc/op/3.cbz")
check("describe: owned file", dd and dd.series == "One Piece" and dd.chapter == "Cap. 3")
check("describe: non-string fields dropped", dd and dd.source == nil)
check("describe: cover file passed on (inside <settings>/<id>)", dd and dd.cover_file == "/tmp/ko/tasc/covers/op.jpg")
-- 4.10.30 (review of 4.10.29, N8): only files in the provider's cover folder
for _, bad in ipairs({ "/c/op.jpg", "/tmp/ko/tascabile/x.jpg", "/tmp/ko/tasc/../librimela.lua",
    "/tmp/ko/tasc/./x.jpg", "covers/op.jpg", "/tmp/ko/tasc" }) do
    local d2 = R.describe("/tasc/op/3.cbz?cover=" .. bad)
    check("N8: cover_file outside the provider's folder dropped: " .. bad, d2 and d2.series == "One Piece" and d2.cover_file == nil)
end
check("N8: coverDir: declared cover_dir wins, trailing / removed",
    R.coverDir({ id = "x", cover_dir = "/mnt/us/c/" }) == "/mnt/us/c" and R.coverDir({ id = "x" }) == "/tmp/ko/x")
check("N8: a cover_dir that is not a string is refused", R.register({ id = "x", items = function() return {} end,
    open = function() end, cover_dir = 3 }) == nil)
-- 4.10.31 (review of 4.10.30, R4): links are followed before the check
do
    local saved_u = package.loaded["ffi/util"]
    local real = { ["/tmp/ko/tasc/covers/ok.jpg"] = "/tmp/ko/tasc/covers/ok.jpg",
        ["/tmp/ko/tasc/covers/link.jpg"] = "/etc/hostname", ["/tmp/ko/tasc/root/etc/x"] = "/etc/x",
        ["/tmp/ko/tasc"] = "/tmp/ko/tasc" }
    package.loaded["ffi/util"] = { realpath = function(p) return real[p] end }
    local pt = { id = "tasc" }
    check("R4: a cover file inside the folder is accepted", R.coverOk(pt, "/tmp/ko/tasc/covers/ok.jpg"))
    check("R4: a link inside the folder to a file outside is refused", not R.coverOk(pt, "/tmp/ko/tasc/covers/link.jpg"))
    check("R4: a folder link to / is refused", not R.coverOk(pt, "/tmp/ko/tasc/root/etc/x"))
    check("R4: a cover not downloaded yet: refused while its folder is not there", not R.coverOk(pt, "/tmp/ko/tasc/covers/none.jpg"))
    real["/tmp/ko/tasc/covers"] = "/tmp/ko/tasc/covers"; real["/tmp/ko/tasc/out"] = "/etc"
    check("R4: a cover not downloaded yet, in the folder: accepted", R.coverOk(pt, "/tmp/ko/tasc/covers/none.jpg"))
    check("R4: a cover not downloaded yet, in a folder linked outside: refused", not R.coverOk(pt, "/tmp/ko/tasc/out/none.jpg"))
    -- 4.10.32 (review of 4.10.31, S6): a link whose target is not there (yet) is refused
    local saved_l = package.loaded["libs/libkoreader-lfs"]
    package.loaded["libs/libkoreader-lfs"] = { attributes = function() return nil end,
        symlinkattributes = function(p) if p == "/tmp/ko/tasc/covers/dangling.jpg" then return { mode = "link" } end end }
    check("S6: a dangling link in the cover folder is refused", not R.coverOk(pt, "/tmp/ko/tasc/covers/dangling.jpg"))
    check("S6: a cover not downloaded yet (no link) is still accepted", R.coverOk(pt, "/tmp/ko/tasc/covers/none.jpg"))
    package.loaded["libs/libkoreader-lfs"] = saved_l
    real["/link/c/a.jpg"] = "/data/real/a.jpg"; real["/link/c"] = "/data/real"
    check("R4: a cover folder that is itself a link works", R.coverOk({ id = "y", cover_dir = "/link/c" }, "/link/c/a.jpg"))
    package.loaded["ffi/util"] = saved_u
    local warned = 0
    local lg = package.loaded["logger"]
    local ow = lg.warn
    lg.warn = function(...) local m = table.concat({ ... }, " "); if m:find("cover_dir", 1, true) then warned = warned + 1 end end
    local okr = R.register({ id = "rootdir", items = function() return {} end, open = function() end, cover_dir = "/" })
    local okr2 = R.register({ id = "reldir", items = function() return {} end, open = function() end, cover_dir = "covers" })
    lg.warn = ow
    check("R4: cover_dir «/» or relative: the provider is kept, the log says its covers are not used",
        okr == true and okr2 == true and warned == 2, tostring(warned))
    check("R4: and its covers are dropped", not R.coverOk(R.get("rootdir"), "/etc/x") and not R.coverOk(R.get("reldir"), "covers/a.jpg"))
    R.unregister("rootdir"); R.unregister("reldir")
end
check("describe: not owned -> nil", R.describe("/books/x.epub") == nil)
check("describe: provider error -> nil", R.describe("/tasc/bad.cbz") == nil)
check("describe must be a function", R.register({ id = "x", items = function() end, open = function() end, describe = 1 }) == nil)
R.register({ id = "nodesc", items = function() return {} end, open = function() end, owns = function() return true end })
R.unregister("tasc")
check("provider without describe -> nil", R.describe("/any") == nil)
R._reset()

print("== Updater: prerelease order")
local U = require("librimela/updater")
check("4.0.0-alpha.1 parsed", U.parseVersion("4.0.0-alpha.1") and U.parseVersion("4.0.0-alpha.1").pre == "alpha.1")
check("stable 4.0.0 newer than 4.0.0-alpha.1", U.newer("4.0.0", "4.0.0-alpha.1"))
check("3.4.3 not newer than 4.0.0-alpha.1", not U.newer("3.4.3", "4.0.0-alpha.1"))
check("alpha.2 newer than alpha.1", U.newer("4.0.0-alpha.2", "4.0.0-alpha.1"))
check("4.0.0-alpha.1 not newer than 4.0.0", not U.newer("4.0.0-alpha.1", "4.0.0"))
check("plain versions unchanged", U.newer("3.4.2", "3.4.1") and not U.newer("3.4.1", "3.4.2"))
check("prerelease numbers compared as numbers: alpha.12 after alpha.9, alpha.13 after alpha.12",
    U.newer("4.0.0-alpha.12", "4.0.0-alpha.9") and not U.newer("4.0.0-alpha.9", "4.0.0-alpha.12")
    and U.newer("4.0.0-alpha.13", "4.0.0-alpha.12") and not U.newer("4.0.0-alpha.12", "4.0.0-alpha.12"))
check("prerelease order: beta after alpha, rc after beta, more parts after fewer, number before word",
    U.newer("4.0.0-beta.1", "4.0.0-alpha.13") and U.newer("4.0.0-rc.1", "4.0.0-beta.2")
    and U.newer("4.0.0-alpha.1.1", "4.0.0-alpha.1") and U.newer("4.0.0-alpha.x", "4.0.0-alpha.2"))
check("meta version with suffix", U.metaVersion('version = "4.0.0-alpha.1",') == "4.0.0-alpha.1")

print("== Library (D4.3): saved preferences and summary")
do
    local names = { "ffi/blitbuffer", "device", "ui/geometry", "ui/gesturerange",
        "ui/widget/container/inputcontainer", "librimela/standalone/widgets", "librimela/ui" }
    local saved = {}
    for _, n in ipairs(names) do saved[n] = package.loaded[n] end
    package.loaded["ffi/blitbuffer"] = saved["ffi/blitbuffer"] or {}
    package.loaded["device"] = saved["device"] or { screen = {} }
    package.loaded["ui/geometry"] = saved["ui/geometry"] or {}
    package.loaded["ui/gesturerange"] = saved["ui/gesturerange"] or {}
    package.loaded["ui/widget/container/inputcontainer"] = { extend = function(_, t) return t end }
    package.loaded["librimela/standalone/widgets"] = {}
    package.loaded["librimela/ui"] = saved["librimela/ui"] or {}
    local Lib = assert(loadfile(PLUGIN .. "/librimela/standalone/library.lua"))()
    for _, n in ipairs(names) do package.loaded[n] = saved[n] end
    local v = Lib.validPrefs({ filter = "pdf", sort = "title", view = "grid", cols = 5 })
    check("old 'pdf' filter becomes the PDF format", v.filter == nil and v.format == "pdf" and v.sort == "title"
        and v.view == "grid" and v.cols == 5)
    v = Lib.validPrefs({ filter = "manga", sort = "x", view = "tiles", cols = 7, status = "reading",
        format = "doc", collection = "", offline = "yes" })
    check("unknown values dropped", v.filter == "manga" and v.sort == nil and v.view == nil and v.cols == nil
        and v.status == "reading" and v.format == nil and v.collection == nil and v.offline == nil)
    check("not a table: empty", next(Lib.validPrefs("x")) == nil and next(Lib.validPrefs(nil)) == nil)
    v = Lib.validPrefs({ collection = "Da rileggere", offline = true, format = "epub" })
    check("collection, offline and format kept", v.collection == "Da rileggere" and v.offline == true and v.format == "epub")
    local text, n = Lib.summary({ status = "any", format = "any" })
    check("summary: nothing active", text == nil and n == 0)
    text, n = Lib.summary({ status = "reading", format = "pdf", collection = "favorites", offline = true }, "Preferiti")
    check("summary: all active, in order", text == "In lettura · PDF · Preferiti · Solo offline" and n == 4, text)
    for _, k in ipairs({ "filter", "sort", "view", "cols", "status", "format", "collection", "offline" }) do
        local found = false
        for _, kk in ipairs(Lib.PREF_KEYS) do if kk == k then found = true end end
        check("pref key saved: " .. k, found)
    end
end

print("== Bottom menu (D4.4): option tables")
do
    local CP = require("librimela/config_panel")
    local fs = { name = "font_size", values = { 12, 16, 20 } }
    check("current: exact value", CP.currentItem(fs, { font_size = 16 }) == 2)
    check("current: nearest value", CP.currentItem(fs, { font_size = 17 }) == 2)
    check("current: tie -> later value (as KOReader)", CP.currentItem(fs, { font_size = 18 }) == 3)
    check("current: strings", CP.currentItem({ name = "m", values = { "a", "b" } }, { m = "b" }) == 2)
    check("current: table values by first element",
        CP.currentItem({ name = "t", values = { { 1, 2 }, { 3, 4 } } }, { t = { 3, 9 } }) == 2)
    check("current: current_func wins", CP.currentItem({ name = "font_size", values = { 12, 16, 20 },
        current_func = function() return 20 end }, { font_size = 12 }) == 3)
    do -- L12: fine-tuned value on a scale with other steps
        local between = rawget(CP, "between") or function() end
        check("L12: between two steps", between(fs, { font_size = 17 }) == true and between(fs, { font_size = 16 }) == false)
        local t2 = { name = "t", values = { { 1, 2 }, { 3, 4 } } }
        check("L12: between two steps, pairs of values", between(t2, { t = { 3, 9 } }) == true and between(t2, { t = { 3, 4 } }) == false
            and between({ name = "a", args = { "x" } }, { a = "z" }) == false)
    end
    check("current: args", CP.currentItem({ name = "a", args = { "x", "y" } }, { a = "y" }) == 2)
    check("current: args, no match -> nil", CP.currentItem({ name = "a", args = { "x" } }, { a = "z" }) == nil)
    check("current: no name / empty values -> nil", CP.currentItem({ values = { 1 } }, {}) == nil
        and CP.currentItem({ name = "e", values = {} }, {}) == nil)
    local asked
    local read = function(k) asked = k; return k == "copt_font_size" and 20 or nil end
    check("default: saved value, KOReader key", CP.defaultItem(fs, "copt", read) == 3 and asked == "copt_font_size")
    check("default: nothing saved -> default_pos", CP.defaultItem({ name = "x", values = { 1, 2 }, default_pos = 2 }, "copt", read) == 2)
    check("default: no reader -> default_pos", CP.defaultItem({ name = "x", values = { 1 }, default_pos = 1 }) == 1)
    check("kind: progress", CP.kind({ buttonprogress = true, toggle = { "a" } }) == "progress")
    check("kind: toggle", CP.kind({ toggle = { "a" }, item_text = { "a" } }) == "toggle")
    check("kind: icons", CP.kind({ item_icons = { "i" } }) == "icons" and CP.kind({}, { "i" }) == "icons")
    check("kind: text", CP.kind({ item_text = { "a" } }) == "text")
    check("kind: unknown -> nil (native panel kept)", CP.kind({}) == nil)
    check("visible: default", CP.visible({}) == true)
    check("4.12.0 title: text and page", CP.title({ info = { has_pages = false } }) == "Testo e pagina"
        and CP.title({ info = { has_pages = true } }) == "Pagina e zoom" and CP.title(nil) == "Testo e pagina")
    check("visible: show = false", CP.visible({ show = false }) == false)
    check("visible: show_func wins", CP.visible({ show = false, show_func = function(c) return c.ok end }, { ok = true }) == true
        and CP.visible({ show_func = function() return false end }, {}) == false)
    check("name: name_text_func", CP.nameText({ name_text = "A", name_text_func = function() return "B" end }) == "B"
        and CP.nameText({ name_text = "A" }) == "A")
    check("fraction: ends and middle", CP.fraction(1, 5) == 0 and CP.fraction(5, 5) == 1 and CP.fraction(3, 5) == 0.5)
    check("fraction: clamped, degenerate -> 0.5", CP.fraction(9, 5) == 1 and CP.fraction(nil, 5) == 0.5
        and CP.fraction(1, 1) == 0.5)
    local t = CP.tab("appbar.textsize")
    check("tab: LibriMela icon and label", t.icon == "text" and t.label == "Testo")
    t = CP.tab("appbar.future")
    check("tab: unknown -> KOReader's icon", t.native == "appbar.future" and t.icon == nil)
    for _, ic in ipairs({ "appbar.rotation", "appbar.crop", "appbar.pagefit", "appbar.pageview",
        "appbar.textsize", "appbar.contrast", "appbar.settings" }) do
        check("tab mapped: " .. ic, CP.TABS[ic] ~= nil)
    end
    -- D7 (mockup): name above, value on the right, font sizes as a slider
    check("label: LibriMela's Italian name first", CP.label({ name = "word_expansion" }, "Espansione") == "Espansione delle parole")
    check("label: KOReader's name, then alt_name_text", CP.label({ name = "zz" }, "Nome") == "Nome"
        and CP.label({ name = "zz", alt_name_text = "Alt" }) == "Alt" and CP.label({}) == nil)
    check("label: font size (only alt_name_text in KOReader)", CP.label({ name = "font_size", alt_name_text = "Font Size" })
        == "Dimensione del carattere")
    check("cap: first letter upper case", CP.cap("piccola") == "Piccola" and CP.cap("un po'") == "Un po'"
        and CP.cap("-1") == "-1" and CP.cap(22) == "22" and CP.cap(nil) == "")
    local sizes = { name = "font_size", values = { 12, 16, 20, 22, 24, 26, 28 }, item_text = { "12" } }
    check("asSlider: long list of numbers", CP.asSlider(sizes, "text") == true)
    check("asSlider: short list, words, other kinds -> no", CP.asSlider({ values = { 1, 2, 3 } }, "text") == false
        and CP.asSlider({ values = { "a", "b", "c", "d", "e", "f" } }, "text") == false
        and CP.asSlider(sizes, "toggle") == false and CP.asSlider({}, "text") == false)
    check("valueText: number", CP.valueText(sizes, { font_size = 22 }, "text") == "22"
        and CP.valueText(sizes, { font_size = 22.5 }, "text") == "22.5")
    check("valueText: show_true_value_func", CP.valueText({ name = "line_spacing", show_true_value_func = function(v)
        return v .. " %" end }, { line_spacing = 100 }, "progress") == "100 %")
    check("valueText: labels by position", CP.valueText({ name = "font_gamma", values = { 10, 15, 25 },
        labels = { 0.8, 1.0, 1.45 } }, { font_gamma = 25 }, "progress") == "1.45")
    check("valueText: none for toggles, tables, missing values", CP.valueText(sizes, { font_size = 22 }, "toggle") == nil
        and CP.valueText({ name = "m" }, { m = { 1, 2 } }, "progress") == nil
        and CP.valueText({ name = "m" }, {}, "progress") == nil)
    check("valueText: a failing show_true_value_func -> nil", CP.valueText({ name = "m",
        show_true_value_func = function() error("x") end }, { m = 1 }, "progress") == nil)
    Router.setMode("standalone")
    Settings.save("enabled", true)
    check("enabled: standalone", CP.enabled() == true)
    Settings.save("config_restyle", false)
    check("enabled: setting off", CP.enabled() == false)
    Settings.save("config_restyle", nil)
    Router.setMode("native")
    check("enabled: native mode -> off", CP.enabled() == false)
    Router.setMode("standalone")
end

print("== Cronologia (D7, mockup)")
do
    local HM = require("librimela/standalone/history_model")
    local now = os.time{ year = 2026, month = 12, day = 7, hour = 15, min = 32 }
    local at = function(d, h, mi) return os.time{ year = 2026, month = 12, day = d, hour = h, min = mi or 0 } end
    check("day: today / yesterday", HM.dayLabel(at(7, 9), now) == "Oggi" and HM.dayLabel(at(6, 23, 59), now) == "Ieri")
    check("day: weekday and month in Italian", HM.dayLabel(at(1, 10), now) == "Martedì 1 dicembre")
    check("day: another year has the year", HM.dayLabel(os.time{ year = 2025, month = 3, day = 4, hour = 12 }, now)
        == "Martedì 4 marzo 2025")
    check("day: no time -> Senza data", HM.dayLabel(0, now) == "Senza data" and HM.dayLabel(nil, now) == "Senza data")
    check("time: hh:mm", HM.time(at(7, 9, 5)) == "09:05" and HM.time(0) == nil)
    local hist = {
        { file = "/b/a.epub", time = at(7, 15) }, { file = "/b/gone.epub", time = at(7, 14), dim = true },
        { file = "/b/m.cbz", time = at(7, 10) }, { file = "/b/b.epub", time = at(6, 22) },
        { file = "/b/c.pdf", time = at(1, 8) }, "x", { time = 3 },
    }
    local cat = function(fp) return fp:match("%.cbz$") and "manga" or "books" end
    local all = HM.entries(hist, "all", cat)
    check("entries: order kept, gone and broken entries left out", #all == 4 and all[1].file == "/b/a.epub"
        and all[4].file == "/b/c.pdf")
    check("entries: filter by category", #HM.entries(hist, "manga", cat) == 1 and #HM.entries(hist, "books", cat) == 3)
    check("entries: exists() says a file is gone", #HM.entries(hist, "all", cat, function(fp) return fp ~= "/b/b.epub" end) == 3)
    check("entries: no history -> none", #HM.entries(nil, "all") == 0)
    local blocks = HM.blocks(all, now)
    check("blocks: a title per day with its count", #blocks == 7 and blocks[1].header == "Oggi" and blocks[1].count == 2
        and blocks[4].header == "Ieri" and blocks[4].count == 1 and blocks[6].header == "Martedì 1 dicembre")
    local pages = HM.pages(blocks, 300, 70, 50)
    check("pages: all fits -> one page", #HM.pages(blocks, 2000, 70, 50) == 1)
    local first_ok = true
    for _, pg in ipairs(pages) do
        if not pg[1].header then first_ok = false end
        if pg[#pg].header then first_ok = false end
    end
    check("pages: every page starts with a day title, none ends with one", #pages >= 2 and first_ok)
    local cont = false
    for p = 2, #pages do if pages[p][1].cont then cont = true end end
    local many = {}
    for i = 1, 9 do many[i] = { file = "/b/" .. i, time = at(7, 15) - i } end
    local mp = HM.pages(HM.blocks(many, now), 300, 70, 50)
    check("pages: a day going on repeats its title (cont)", #mp >= 3 and mp[2][1].cont == true and mp[2][1].header == "Oggi"
        and mp[2][1].count == 9)
    local total = 0
    for _, pg in ipairs(mp) do for _, b in ipairs(pg) do if b.entry then total = total + 1 end end end
    check("pages: every entry on exactly one page", total == 9 and (cont or true))
    check("pages: tiny page never loops", #HM.pages(HM.blocks(many, now), 10, 70, 50) == 9)
    local Glue = require("librimela/standalone/glue")
    check("Cronologia: a LibriMela screen (back from a book comes here)", Glue.SCREENS.history == "librimela/standalone/history")
    -- Router.state.history is the tab history for «back»: the screen keeps its own state
    local fh = io.open(PLUGIN_DIR .. "/librimela/standalone/history.lua", "r")
    local src = fh and fh:read("*a") or ""
    if fh then fh:close() end
    check("Cronologia: its state is not Router.state.history (the tab history)", src ~= ""
        and not src:find("Router.state.history =", 1, true) and src:find("Router.state.cronologia", 1, true) ~= nil)
end

print("== Indice e annotazioni (D7 M-2, mockup)")
do
    local AM = require("librimela/annotations_model")
    local bm = { page = 10, datetime = "2026-12-01 10:00:00", chapter = "Uno" }
    local hl = { page = 20, drawer = "lighten", text = "Il colore è equilibrio.", datetime = "2026-12-03 09:00:00", color = "yellow" }
    local nt = { page = 30, drawer = "lighten", text = "Fotografa", note = "Nota di prova", datetime = "2026-12-02 09:00:00",
        datetime_updated = "2026-12-05 08:00:00", pageno = 31, pageref = "xi" }
    local anns = { bm, hl, nt }
    check("kind: as KOReader (bookmark / highlight / note)", AM.kind(bm) == "bookmark" and AM.kind(hl) == "highlight" and AM.kind(nt) == "note")
    local b, n, h = AM.filter(anns, "bookmarks"), AM.filter(anns, "notes"), AM.filter(anns, "highlights")
    check("filter: bookmarks only page bookmarks", #b == 1 and b[1].item == bm and b[1].index == 1)
    check("filter: notes only highlights with a note", #n == 1 and n[1].item == nt and n[1].index == 3)
    check("filter: highlights include the ones with a note", #h == 2 and h[1].item == hl and h[2].item == nt)
    check("filter: toc and bad input give nothing", #AM.filter(anns, "toc") == 0 and #AM.filter(nil, "notes") == 0
        and #AM.filter({ "x", false }, "highlights") == 0)
    local c = AM.counts(anns)
    check("counts of the three tabs", c.bookmarks == 1 and c.notes == 1 and c.highlights == 2)
    local byDate = AM.sort(h, "date")
    check("sort: by page keeps the book's order", AM.sort(h, "page")[1].item == hl and #AM.sort(h, "page") == 2)
    check("sort: by date, last edited first (datetime_updated)", byDate[1].item == nt and byDate[2].item == hl and h[1].item == hl)
    check("count labels in Italian", AM.countLabel(2, "notes") == "2 note" and AM.countLabel(1, "notes") == "1 nota"
        and AM.countLabel(1, "bookmarks") == "1 segnalibro" and AM.countLabel(3, "highlights") == "3 evidenziazioni"
        and AM.countLabel(12, "toc") == "12 capitoli" and AM.countLabel(0, "notes") == "Nessuna nota"
        and AM.countLabel(0, "bookmarks") == "Nessun segnalibro")
    check("clip: whitespace collapsed and trimmed", AM.clip("  a \n\n b  ", 50) == "a b" and AM.clip("  ", 5) == nil and AM.clip(nil) == nil)
    check("clip: at most max characters with …, UTF-8 safe", AM.clip("àèìòù àèìòù", 6) == "àèìòù…" and AM.clip("abc", 3) == "abc")
    check("page label: page reference, number, PDF page", AM.pageLabel(nt) == "Pag. xi" and AM.pageLabel({ pageno = 7 }) == "Pag. 7"
        and AM.pageLabel(bm) == "Pag. 10" and AM.pageLabel({ page = "/body/x" }) == nil)
    local rows = AM.tocRows({ { title = " Uno ", page = 1, depth = 1 }, { title = "Due", page = 5, depth = 2, xpointer = "/x" }, "bad" }, 2)
    check("toc rows: title, depth, current chapter", #rows == 2 and rows[1].title == "Uno" and rows[2].depth == 2
        and rows[2].current and not rows[1].current and rows[2].xpointer == "/x")
    check("toc rows: row of a chapter", AM.rowOf(rows, 2) == 2 and AM.rowOf(rows, 99) == 1)
    local pages = AM.pages({ 100, 100, 100, 250, 30 }, 220, 10)
    check("pages: as many as fit, gap counted", #pages == 4 and pages[1][1] == 1 and pages[1][2] == 2
        and pages[2][1] == 3 and pages[2][2] == 3 and pages[3][1] == 4 and pages[4][1] == 5)
    check("pages: small items share a page", #AM.pages({ 50, 50, 50 }, 170, 10) == 1)
    check("pages: a too tall item still gets a page", #AM.pages({ 500 }, 100) == 1 and #AM.pages({}, 100) == 0)
    check("page of an item", AM.pageOf(pages, 5) == 4 and AM.pageOf(pages, 1) == 1)
    check("pale colour: mixed with white", AM.pale("#FF0000", 0.5) == "#FF8080" and AM.pale("#000000", 0) == "#FFFFFF" and AM.pale("x") == nil)
    check("highlight colour: KOReader's palette, yellow fallback", AM.highlightHex("green", { green = "#00AA66" }) == "#00AA66"
        and AM.highlightHex("gray", { yellow = "#FFE36E" }) == "#FFE36E" and AM.highlightHex(nil, nil) == AM.DEFAULT_HL
        and AM.highlightHex("#123456") == "#123456")
    check("tabs: valid ones only", AM.validTab("notes") == "notes" and AM.validTab("x") == nil)
    -- the screen itself needs KOReader's widgets: its wiring is checked in the sources
    local function read(p) local f = io.open(PLUGIN_DIR .. "/" .. p, "r"); local s = f and f:read("*a") or ""; if f then f:close() end; return s end
    local main, an = read("main.lua"), read("librimela/annotations.lua")
    check("annotations: installed at start, after touch_menu (native lists keep their look)",
        main:find('{ "touch_menu", "annotations", "dialogs", "goto_sheet", "selection", "dictionary", "book_search" }', 1, true) ~= nil)
    check("annotations: hooks KOReader's two lists and falls back to them", an:find("\"onShowToc\", \"toc\"", 1, true) ~= nil
        and an:find("\"onShowBookmark\", \"bookmarks\"", 1, true) ~= nil and an:find("return orig(self, ...)", 1, true) ~= nil)
    check("annotations: switch on by default", Settings.DEFAULTS.annotations_screen == true)
end


print("== Action sheet and UI Integration API (D4.5)")
do
    local Actions = require("librimela/actions")
    local f = function() end
    local rows = Actions.rows({ { text = "Apri", callback = f }, { text = "" }, { callback = f }, "x",
        { text = "Spento", callback = f, enabled = false }, { text = "Rotto", callback = 3 } })
    check("actions: rows without text dropped", #rows == 3 and rows[1].text == "Apri" and rows[1].enabled)
    check("actions: enabled = false kept greyed", rows[2].text == "Spento" and rows[2].enabled == false)
    check("actions: a callback that is not a function -> disabled", rows[3].enabled == false and rows[3].callback == nil)
    check("actions: not a table -> no rows", #Actions.rows(nil) == 0)
    local short, long = Actions.splitTitle("Dune")
    check("actions: short title in the title row", short == "Dune" and long == nil)
    short, long = Actions.splitTitle("Stile dell'interfaccia (cambia anche tema e vista della libreria)")
    check("actions: long title wrapped in the card", short == "" and long ~= nil)
    short = Actions.splitTitle(("è"):rep(34))
    check("actions: title length counted in characters (UTF-8)", short ~= "")
    local id = function(v) return v end
    check("actions: few rows keep 52 px", Actions.rowHeight(3, 1696, id) == 52)
    -- S-11 (14/12/2026): at least 44, the smallest comfortable target (was 34)
    check("actions: many rows shrink to fit", Actions.rowHeight(26, 1696, id) < 52 and Actions.rowHeight(26, 1696, id) >= 44)
    check("actions: never under 44 px", Actions.rowHeight(80, 1696, id) == 44)

    local more = Nav.moreItems(p0, nil)
    local texts = {}
    for _, it in ipairs(more) do table.insert(texts, it.text) end
    check("Altro: nine actions, KOReader settings first, native interface last", #more == 9
        and texts[1] == "Impostazioni di KOReader" and texts[9] == "Torna all'interfaccia nativa"
        and texts[8] == "Aggiornamenti")
    local all_icons, groups_ok = true, true
    for _, it in ipairs(more) do
        if type(it.icon) ~= "string" then all_icons = false end
        if it.group ~= "reading" and it.group ~= "device" and it.group ~= "koreader" then groups_ok = false end
    end
    check("Altro (D5): every item has an icon and a group", all_icons and groups_ok)
    local g = Nav.moreGroups(more)
    check("Altro (D5): three groups, Lettura first with Statistiche, Cronologia, Raccolte",
        #g == 3 and g[1].label == "Lettura" and #g[1].items == 3 and g[1].items[1].text == "Statistiche"
        and g[2].label == "Dispositivo" and g[3].label == "KOReader" and #g[3].items == 4)
    local g2 = Nav.moreGroups({ { text = "x" }, { text = "y", group = "reading" } })
    check("Altro groups: unknown group goes last, empty groups dropped",
        #g2 == 2 and g2[1].label == "Lettura" and g2[2].label == "KOReader" and g2[2].items[1].text == "x")
    check("version line: both, only LibriMela, none",
        Nav.versionLine("4.0.0", "v2026.07.2-359-gb32d91a_2026-11-26") == "LibriMela 4.0.0 · KOReader v2026.07.2"
        and Nav.versionLine("4.0.0", nil) == "LibriMela 4.0.0" and Nav.versionLine(nil, nil) == "")
    -- Statistiche keeps the tab it came from highlighted
    Nav._parent = {}
    local p0 = Nav.parentTab("insights", "home")
    Nav.setParent("insights", "more")
    local p1 = Nav.parentTab("insights", "home")
    Nav.setParent("insights", "home")
    check("Statistiche: bar shows the tab it was opened from", p0 == "home" and p1 == "more"
        and Nav.parentTab("insights", "x") == "home")
    -- S-03 (14/12/2026): «Torna all'interfaccia nativa» deletes nothing: at once, with
    -- a notice saying how to come back (it asked first from the D5 audit to 4.10.35)
    local asked, set_to, said = nil, nil, nil
    local GlueN, BAN = require("librimela/standalone/glue"), require("librimela/standalone/book_actions")
    local s_set, s_notify = GlueN.setMode, BAN.notify
    GlueN.setMode = function(_, m) set_to = m end
    BAN.notify = function(t) said = t end
    Nav.confirm_hook = function(text, ok_text) asked = { text = text, ok = ok_text } end
    more[9].callback()
    GlueN.setMode, BAN.notify, Nav.confirm_hook = s_set, s_notify, nil
    check("S-03: native interface at once, no confirmation", asked == nil and set_to == "native")
    check("S-03: the notice says how to come back", type(said) == "string"
        and said:find("Home e interfaccia", 1, true) ~= nil, said)
    -- action sheet rows keep an optional icon
    local ar = Actions.rows({ { text = "A", icon = "gear" }, { text = "B", icon = "" }, { text = "C" } })
    check("actions: icon kept, empty icon dropped", ar[1].icon == "gear" and ar[2].icon == nil and ar[3].icon == nil)
    -- Cerca (D5): recent searches and summary
    local r = Nav.pushRecent({ "Dune", "one piece", "Berserk" }, "  One Piece ")
    check("recent searches: newest first, trimmed, no case duplicates",
        #r == 3 and r[1] == "One Piece" and r[2] == "Dune" and r[3] == "Berserk")
    local long = Nav.pushRecent({ "a", "b", "c", "d", "e", "f", "g" }, "h")
    check("recent searches: at most six", #long == 6 and long[1] == "h" and long[6] == "e")
    check("recent searches: empty query changes nothing", #Nav.pushRecent({ "a" }, "  ") == 1)
    check("search summary", Nav.searchSummary(0, "x") == "Nessun risultato per «x»"
        and Nav.searchSummary(1, "x") == "1 risultato per «x»" and Nav.searchSummary(3, "x") == "3 risultati per «x»")
    -- 4.10.6: Cerca in landscape, recent searches limited to the room left
    check("fitRows: all fit", Nav.fitRows(4, 1000, 105) == 4)
    check("fitRows: landscape keeps two of four", Nav.fitRows(4, 250, 105) == 2)
    check("fitRows: no room, no rows", Nav.fitRows(4, -30, 105) == 0 and Nav.fitRows(4, 100, 0) == 0)
    check("fitRows: bad input", Nav.fitRows(nil, nil, nil) == 0)
    local left = 0
    local over = Nav.moreItems(p0, nil, function() left = left + 1 end)
    over[6].callback() -- File manager di KOReader
    check("Altro over a plugin window: the file manager closes it first", left == 1)
    over[4].callback() -- Cronologia: a LibriMela screen since 4.6, the plugin window is left first
    check("Altro over a plugin window: Cronologia leaves it (screen of its own)", left == 2)

    -- Raccolte (D4.6): KOReader's collections as a sheet, each opens the filtered Libreria
    local saved_rc = package.loaded["readcollection"]
    package.loaded["readcollection"] = { coll = { favorites = {}, ["Zeta"] = {}, ["Manga da finire"] = {} } }
    local colls = Nav.collectionItems(p0, nil, function() left = left + 1 end)
    local ct = {}
    for _, it in ipairs(colls) do table.insert(ct, it.text) end
    check("Raccolte: Preferiti first, then by name, then KOReader's screen",
        table.concat(ct, "|") == "Preferiti|Manga da finire|Zeta|Gestisci le raccolte (KOReader)")
    Router.state.library.filter, Router.state.library.page = "manga", 3
    pcall(colls[2].callback)
    check("Raccolte: a collection closes the plugin window first", left == 3)
    check("Raccolte: Libreria on all books, filtered on the collection, page 1",
        Router.state.library.collection == "Manga da finire" and Router.state.library.filter == "all"
        and Router.state.library.page == 1)
    Router.state.library.collection = nil
    package.loaded["readcollection"] = { coll = {} }
    check("Raccolte: no collection -> only KOReader's screen", #Nav.collectionItems(p0, nil) == 1)
    package.loaded["readcollection"] = saved_rc

    local API = require("librimela/integration/ui")
    check("UI API: version 1", API.API_VERSION == 1 and type(API.MINOR) == "number")
    check("UI API: separate from the Content API", API ~= require("librimela/content/registry")
        and require("librimela/content/registry").API_VERSION == 1)
    local saved_plugin = API._plugin
    Router.setMode("standalone")
    Settings.save("enabled", true)
    API._setPlugin(nil)
    check("UI API: no FileManager -> not active", API.active() == false)
    -- KOReader's FileManager class: `instance` is the live one, nil once a book closed it
    local saved_fm = package.loaded["apps/filemanager/filemanager"]
    local FMclass = { instance = nil }
    package.loaded["apps/filemanager/filemanager"] = FMclass
    local fm_ui = {}
    FMclass.instance = fm_ui
    API._setPlugin({ ui = fm_ui })
    check("UI API: standalone with a FileManager -> active", API.active() == true)
    -- 4.10.14 (LM-core A4): a book open, the FileManager closed -> not active, even
    -- though the plugin instance of the closed FileManager is still remembered
    FMclass.instance = nil
    check("UI API: FileManager closed (book open) -> not active", API.active() == false)
    FMclass.instance = {}
    check("UI API: an older FileManager instance -> not active", API.active() == false)
    FMclass.instance = fm_ui
    local sui_ui = { simpleui = {} }
    FMclass.instance = sui_ui
    API._setPlugin({ ui = sui_ui })
    check("4.10.26: UI API: SimpleUI loaded -> active as always", API.active() == true)
    FMclass.instance = fm_ui
    API._setPlugin({ ui = fm_ui })
    Router.setMode("native")
    check("UI API: native mode -> not active", API.active() == false)
    check("UI API: attach refused when not active", API.attach({}, { root = {}, close = f }) == nil)
    Router.setMode("standalone")
    check("UI API: attach needs root and close", API.attach({}, { root = {} }) == nil
        and API.attach({}, { close = f }) == nil and API.attach(nil, { root = {}, close = f }) == nil)
    check("UI API: update/setTab on a window never attached", API.update({}) == false and API.setTab({}, "home") == false)
    -- 4.10.14 (group 1, §1.2): a guest taller than area().h (Tascabile's Esplora with
    -- five sources) painted its last row under the bar, and a tap on «Home» opened it.
    -- LibriMela's bars get the events first.
    do
        local order = {}
        local function w(name, eats) return { handleEvent = function() order[#order + 1] = name return eats end } end
        local status, guest, navw = w("status", false), w("guest", true), w("nav", true)
        local grp = { status, guest, navw }
        local ok = type(API._barsFirst) == "function" and pcall(API._barsFirst, grp, { navw })
        check("bars first: a tap on the bar reaches the bar, not the guest's row under it",
            ok and grp:propagateEvent({}) == true and table.concat(order, ",") == "nav")
        order = {}
        navw.handleEvent = function() order[#order + 1] = "nav" return false end
        check("bars first: elsewhere the guest still gets it, the bar asked once",
            ok and grp:propagateEvent({}) == true and table.concat(order, ",") == "nav,status,guest")
    end
    -- review B3: the window built by attach/update really asks the bottom bar first
    do
        local paths = { "ffi/blitbuffer", "ui/widget/container/framecontainer", "ui/geometry",
            "ui/widget/container/topcontainer", "ui/widget/verticalgroup", "ui/widget/verticalspan",
            "librimela/standalone/widgets", "librimela/standalone/nav" }
        local saved = {}
        for _, k in ipairs(paths) do saved[k] = package.loaded[k] end
        local plain = { new = function(_, o) return o end }
        package.loaded["ffi/blitbuffer"] = { COLOR_WHITE = "white" }
        package.loaded["ui/widget/container/framecontainer"] = { new = function(_, o)
            o.handleEvent = function(self, ev) return self[1] ~= nil and self[1].handleEvent ~= nil and self[1]:handleEvent(ev) end
            return o end }
        package.loaded["ui/geometry"] = plain
        package.loaded["ui/widget/container/topcontainer"] = { new = function(_, o)
            o.handleEvent = function(self, ev) return self[1]:handleEvent(ev) end
            return o end }
        package.loaded["ui/widget/verticalgroup"] = plain
        package.loaded["ui/widget/verticalspan"] = plain
        local order = {}
        package.loaded["librimela/standalone/widgets"] = { px = function(v) return v end,
            screenStatusBar = function() return { handleEvent = function() order[#order + 1] = "status" return false end } end,
            navBar = function() return { handleEvent = function() order[#order + 1] = "nav" return true end } end }
        package.loaded["librimela/standalone/nav"] = { tabs = function() return {} end }
        local scr = require("device").screen
        local s_w, s_h, s_s = scr.getWidth, scr.getHeight, scr.scaleBySize
        scr.getWidth = function() return 1272 end
        scr.getHeight = function() return 1696 end
        scr.scaleBySize = function(_, v) return v end
        local win = { _lm_ui = { tab = "explore", close = f,
            root = { handleEvent = function() order[#order + 1] = "guest" return true end } } }
        local built = API.update(win)
        local group = built and win[1] and win[1][1] or nil
        check("window built by update: a tap reaches the bottom bar before the guest",
            group ~= nil and group.propagateEvent ~= nil and group:propagateEvent({}) == true
            and table.concat(order, ",") == "nav", table.concat(order, ","))
        scr.getWidth, scr.getHeight, scr.scaleBySize = s_w, s_h, s_s
        for _, k in ipairs(paths) do package.loaded[k] = saved[k] end
    end
    -- review B2: in a book (FileManager closed) the Home is not on screen, but the
    -- building blocks (menu, tokens, icons) are still LibriMela's: available() (MINOR 6)
    check("UI API: MINOR 9 (D98: screenHead, sectionLabel, tabs)", API.MINOR >= 9
        and type(API.screenHead) == "function" and type(API.sectionLabel) == "function" and type(API.tabs) == "function")
    check("UI API 9: bad arguments -> nil, no error", API.screenHead(nil, 100) == nil and API.sectionLabel("x", 0) == nil
        and API.tabs({ items = {} }) == nil and API.screenHead("x", 100, "no") == nil)
    -- 4.10.28: «Correzione colori» for Tascabile (MINOR 7)
    do
        local CF = require("librimela/colorfix")
        local cfi = API.colorFix()
        local want = CF.info()
        check("UI API 7: colorFix() = LibriMela's level", type(cfi) == "table" and cfi.level == want.level
            and cfi.saturation == want.saturation and cfi.screen_refresh == want.screen_refresh, tostring(cfi and cfi.level))
        check("UI API 7: refreshMode() follows the level", API.refreshMode("flashui", true) == "flashui"
            and API.refreshMode("ui", true) == CF.refreshMode("ui", true))
        check("UI API 7: saturate(nil) and a bb without type do not fail",
            API.saturate(nil) == nil and type(API.saturate({})) == "table")
    end
    check("UI API: available() with the FileManager open", type(API.available) == "function" and API.available() == true)
    FMclass.instance = nil
    check("UI API: in a book: not active, blocks still available",
        API.active() == false and type(API.available) == "function" and API.available() == true)
    Router.setMode("native")
    check("UI API: native mode -> blocks not available", type(API.available) == "function" and API.available() == false)
    Router.setMode("standalone")
    Settings.save("enabled", false)
    check("UI API: LibriMela off -> blocks not available", type(API.available) == "function" and API.available() == false)
    Settings.save("enabled", true)
    local sui2 = { simpleui = {} }
    API._setPlugin({ ui = sui2 })
    check("4.10.26: UI API: SimpleUI loaded -> blocks available as always", type(API.available) == "function" and API.available() == true)
    FMclass.instance = fm_ui
    API._setPlugin({ ui = fm_ui })
    local o = { tab = "explore" }
    check("UI API tab: handled by the guest", API.tabAction(o, "home", true) == "guest")
    check("D6.1 P-004: Altro from a guest = the Altro screen (leave), never a sheet over the bar",
        API.tabAction(o, "more", false) == "leave" and API.tabAction({ tab = "more" }, "more", false) == "leave")
    check("UI API tab: lit tab -> reselect", API.tabAction(o, "explore", false) == "reselect")
    check("UI API tab: Cerca always leaves", API.tabAction({ tab = "search" }, "search", false) == "leave")
    check("UI API tab: another tab -> leave", API.tabAction(o, "library", false) == "leave")
    -- D6.1 P-002 / I-01: global top drawer
    check("MINOR 4", API.MINOR >= 4 and type(API.enableTopDrawer) == "function"
        and type(API.openTopDrawer) == "function" and type(API.currentTab) == "function")
    local H = 1696
    check("drawer gesture: swipe down from the top band",
        API.isTopDrawerGesture({ ges = "swipe", direction = "south", pos = { x = 600, y = 40 } }, H))
    check("drawer gesture: a swipe down from the middle (lists, sliders) is not taken",
        not API.isTopDrawerGesture({ ges = "swipe", direction = "south", pos = { x = 600, y = 800 } }, H))
    check("drawer gesture: horizontal swipes, taps, holds never taken",
        not API.isTopDrawerGesture({ ges = "swipe", direction = "west", pos = { x = 600, y = 40 } }, H)
        and not API.isTopDrawerGesture({ ges = "tap", pos = { x = 600, y = 40 } }, H)
        and not API.isTopDrawerGesture({ ges = "hold", pos = { x = 600, y = 40 } }, H)
        and not API.isTopDrawerGesture(nil, H) and not API.isTopDrawerGesture({ ges = "swipe", direction = "south" }, H))
    do
        local Glue2 = require("librimela/standalone/glue")
        local saved_open = Glue2.openTopMenu
        local opened = 0
        Glue2.openTopMenu = function() opened = opened + 1 return "menu" end
        local seen = {}
        local Win = { handleEvent = function(self, ev) seen[#seen + 1] = ev.handler return "child" end }
        Win.__index = Win
        local win = setmetatable({}, Win)
        local scr = require("device").screen
        local saved_gh = scr.getHeight
        scr.getHeight = scr.getHeight or function() return 1696 end
        local drawer_ui = {}
        FMclass.instance = drawer_ui
        API._setPlugin({ ui = drawer_ui })
        Router.setMode("standalone")
        check("enableTopDrawer installs on the instance", API.enableTopDrawer(win) and rawget(win, "handleEvent") ~= nil
            and rawget(Win, "_lm_top_drawer") == nil)
        local before = rawget(win, "handleEvent")
        check("enableTopDrawer idempotent", API.enableTopDrawer(win) and rawget(win, "handleEvent") == before)
        local r = win:handleEvent({ handler = "onGesture", args = { { ges = "swipe", direction = "south", pos = { x = 10, y = 20 } } } })
        check("top swipe opens LibriMela's drawer before the window's children", r == true and opened == 1 and #seen == 0)
        r = win:handleEvent({ handler = "onGesture", args = { { ges = "swipe", direction = "west", pos = { x = 10, y = 20 } } } })
        check("other gestures reach the window unchanged (pages, holds)", r == "child" and opened == 1 and seen[1] == "onGesture")
        Router.setMode("native")
        r = win:handleEvent({ handler = "onGesture", args = { { ges = "swipe", direction = "south", pos = { x = 10, y = 20 } } } })
        check("LibriMela not active: the window keeps the swipe", r == "child" and opened == 1)
        Router.setMode("standalone")
        Glue2.openTopMenu = saved_open
        scr.getHeight = saved_gh
        -- a tap outside the drawer closes it and does not reach the guest below
        local inner = 0
        local box = { handleEvent = function() inner = inner + 1 return nil end }
        check("swallowTaps installs once", Glue2.swallowTaps(box) and not Glue2.swallowTaps(box))
        check("tap while the drawer is up: consumed after the menu saw it",
            box:handleEvent({ handler = "onGesture", args = { { ges = "tap" } } }) == true and inner == 1)
        check("other events keep the menu's answer",
            box:handleEvent({ handler = "onGesture", args = { { ges = "swipe" } } }) == nil and inner == 2)
        Router.go("search")
        check("currentTab", API.currentTab() == "search")
        Router.go("home")
    end
    check("UI API: icon names checked", API.iconFile("../x") == nil and API.iconFile(nil) == nil)
    check("UI API: menu needs a table", API.menu(nil) == nil)
    for _, k in ipairs({ "bg", "text", "text2", "card", "rule", "accent", "on_accent", "track" }) do
        check("UI API colour token: " .. k, type(API.COLORS[k]) == "string" and API.COLORS[k]:match("^#%x%x%x%x%x%x$") ~= nil)
    end
    check("UI API: lengths and font sizes", API.LENGTHS.status_h > 0 and API.LENGTHS.nav_h == 76 and API.FONT_SIZES.body > 0)

    -- D4.6: a guest back from the reader before LibriMela's screen stays on top;
    -- the screen comes back when the guest closes
    local UIM = package.loaded["ui/uimanager"]
    local top
    UIM.getTopmostVisibleWidget = function() return top end
    API._setPlugin({ path = "." })
    local guest = { onCloseWidget = function(self) self.class_close = (self.class_close or 0) + 1 end }
    API._watch(guest)
    top = guest
    check("return: guest on top", API.guestOnTop())
    Router._reset()
    Router.state.started = true
    Router.markReturn("library")
    Glue._current = nil
    lib_opens = 0
    Glue.onFileManager({ ui = setmetatable({}, FMClass) })
    check("return under a guest: the screen waits", lib_opens == 0 and Router.state.pending_screen == "library")
    top = nil
    guest:onCloseWidget()
    check("guest closed: the screen comes back, the guest's own close still runs",
        lib_opens == 1 and Router.state.pending_screen == nil and guest.class_close == 1)
    check("guest closed: no longer on top", not API.guestOnTop())
    API._watch(guest) -- shown again (one wrapper only)
    Router.state.pending_screen = "home"
    Glue._current = nil
    package.loaded["apps/reader/readerui"] = { instance = {} }
    home_opens = 0
    guest:onCloseWidget()
    check("guest closed to open a book: the screen comes after the book",
        home_opens == 0 and Router.consumeReturn() == "home" and guest.class_close == 2)
    package.loaded["apps/reader/readerui"] = nil
    Router.markReturn("library")
    Glue._current = nil
    lib_opens = 0
    Glue.onFileManager({ ui = setmetatable({}, FMClass) })
    check("return without a guest on top: the screen opens at once", lib_opens == 1 and Router.state.pending_screen == nil)
    -- MINOR 1: on_refresh after a change of the host (night mode from the quick panel)
    check("UI API: MINOR 1 (on_refresh)", API.MINOR >= 1)
    local refreshed = 0
    local g2 = { _lm_ui = { on_refresh = function() refreshed = refreshed + 1 end } }
    API._watch(g2)
    check("on_refresh: called for the open guest", API._hostChanged() == true and refreshed == 1)
    g2._lm_ui.on_refresh = function() error("boom") end
    check("on_refresh: an error is contained", API._hostChanged() == false)
    g2:onCloseWidget()
    check("on_refresh: nothing when no guest is open", API._hostChanged() == false and refreshed == 1)
    -- MINOR 12 (L-5): the other settings from a guest
    do
        local sRUI, sFM = package.loaded["apps/reader/readerui"], package.loaded["apps/filemanager/filemanager"]
        package.loaded["apps/reader/readerui"], package.loaded["apps/filemanager/filemanager"] = nil, nil
        check("L-5 openSettings: bad argument or no KOReader window -> false",
            API.openSettings("tascabile") == false and API.openSettings(nil) == false and API.openSettings("koreader") == false)
        local shown_tab
        local lm_item = { librimela_settings = true }
        local fm_menu = { tab_item_table = { { icon = "appbar.settings", lm_item } },
            onShowMenu = function(self, i) shown_tab = i; self.menu_container = { { onMenuSelect = function() end } } end }
        package.loaded["apps/filemanager/filemanager"] = { instance = { menu = fm_menu } }
        check("L-5 openSettings: KOReader's and LibriMela's in the file browser",
            API.openSettings("koreader") == true and shown_tab == 1 and API.openSettings("librimela") == true)
        local reader_tab
        package.loaded["apps/reader/readerui"] = { instance = { menu = { tab_item_table = { { icon = "appbar.settings" } },
            onShowMenu = function(_, i) reader_tab = i end } } }
        check("L-5 openSettings: in the book open first; LibriMela's item missing there -> false",
            API.openSettings("koreader") == true and reader_tab == 1 and API.openSettings("librimela") == false)
        package.loaded["apps/reader/readerui"] = { instance = { menu = { tab_item_table = {}, onShowMenu = function() error("boom") end,
            } } }
        package.loaded["apps/reader/readerui"].instance.menu.tab_item_table = { { icon = "appbar.settings" } }
        check("L-5 openSettings: an error inside -> false", API.openSettings("koreader") == false)
        package.loaded["apps/reader/readerui"], package.loaded["apps/filemanager/filemanager"] = sRUI, sFM
    end
    -- MINOR 2: building blocks of LibriMela's screens for the guest
    check("UI API: MINOR 2 (building blocks)", API.MINOR >= 2 and type(API.largeTitle) == "function"
        and type(API.groupCaption) == "function" and type(API.searchField) == "function" and type(API.group) == "function")
    local savedW, savedUI = package.loaded["librimela/standalone/widgets"], package.loaded["librimela/ui"]
    local got = {}
    package.loaded["librimela/standalone/widgets"] = {
        largeTitle = function(t, w) got.title = { t, w } return "TITLE" end,
        groupCaption = function(t, w) got.caption = { t, w } return "CAPTION" end,
        searchField = function(o) got.field = o return "FIELD" end,
    }
    package.loaded["librimela/ui"] = {
        row = function(o) got.rows = got.rows or {}; table.insert(got.rows, o) return o end,
        group = function(o) got.group = o return "GROUP" end,
    }
    local tap = function() end
    check("largeTitle / groupCaption: forwarded; bad arguments give nil",
        API.largeTitle("Esplora", 600) == "TITLE" and got.title[1] == "Esplora" and got.title[2] == 600
        and API.groupCaption("Fonti", 600) == "CAPTION"
        and API.largeTitle(nil, 600) == nil and API.largeTitle("x", 0) == nil and API.groupCaption("x") == nil)
    check("searchField: needs width and on_tap; guest names for the taps",
        API.searchField{ width = 600, text = "one", on_tap = tap, on_clear = tap } == "FIELD"
        and got.field.name == "guest:search" and got.field.on_clear == tap and got.field.text == "one"
        and API.searchField{ width = 600 } == nil and API.searchField("x") == nil)
    check("group: rows without a label skipped, chevron only with a callback and no value",
        API.group{ width = 600, rows = { { label = "Fonti", icon = "explore", callback = tap }, { icon = "x" },
            { label = "Lingua", value = "Italiano", callback = tap }, { label = "Info" } } } == "GROUP"
        and #got.rows == 3 and got.rows[1].chevron == true and got.rows[1].icon == "explore"
        and got.rows[2].chevron == false and got.rows[2].value == "Italiano" and got.rows[3].chevron == false)
    got.rows = nil
    check("group: nothing to show -> nil", API.group{ width = 600, rows = { { icon = "x" } } } == nil and got.rows == nil
        and API.group{ width = 600 } == nil)
    package.loaded["librimela/ui"].segmented = function(o) got.seg = o return "SEG" end
    package.loaded["librimela/ui"].round = function(o) got.round = o return "ROUND" end
    local picked
    check("segmented: items with id and label, selected marked, tap -> on_select(id)",
        API.segmented{ width = 600, selected = "news", on_select = function(id) picked = id end,
            items = { { id = "library", label = "Libreria" }, { id = "news", label = "Novità" }, { label = "x" } } } == "SEG"
        and #got.seg.items == 2 and got.seg.items[2].selected == true and got.seg.items[1].selected == false
        and (got.seg.items[1].callback() or picked == "library"))
    check("segmented: needs on_select and items", API.segmented{ width = 600, items = {} } == nil
        and API.segmented{ width = 600, items = {}, on_select = tap } == nil)
    check("roundButton: icon and on_tap; 46 px by default",
        API.roundButton{ icon = "search", on_tap = tap } == "ROUND" and got.round.size == 46
        and got.round.callback == tap and API.roundButton{ icon = "search" } == nil)

    -- MINOR 3 (API 1.3)
    check("UI API: MINOR 3 (1.3)", API.MINOR >= 3 and type(API.switch) == "function" and type(API.progressBar) == "function"
        and type(API.emptyState) == "function" and type(API.errorState) == "function" and type(API.backButton) == "function"
        and type(API.confirm) == "function" and type(API.alert) == "function" and type(API.toast) == "function"
        and type(API.input) == "function")
    local U = package.loaded["librimela/ui"]
    U.badgeText = function(n) return n and tostring(n) or nil end
    U.progress = function(o) got.progress = o return "PROGRESS" end
    U.emptyState = function(o) got.empty = o return "EMPTY" end
    U.backButton = function(o) got.back = o return "BACK" end
    U.switch = function(on) return { switch = on } end
    U.Tap = { new = function(_, o) got.tap = o return "TAP" end }
    check("roundButton: count -> badge (MINOR 3)", API.roundButton{ icon = "bell", on_tap = tap, count = 3 } == "ROUND"
        and got.round.badge == "3")
    API.roundButton{ icon = "bell", on_tap = tap }
    check("roundButton: no count -> no badge (1.2 behaviour)", got.round.badge == nil)
    got.rows = nil
    local toggled
    API.group{ width = 600, rows = {
        { label = "Sincronizza", subtitle = "Ogni ora", switch = true, on_toggle = function(v) toggled = v end },
        { label = "Fonte", subtitle = "", value = "MangaDex", callback = tap } } }
    check("group: subtitle and switch rows (MINOR 3)", got.rows[1].subtitle == "Ogni ora" and got.rows[1].switch == true
        and got.rows[1].chevron == false and got.rows[1].value == nil and got.rows[2].subtitle == nil
        and got.rows[2].switch == nil and got.rows[2].value == "MangaDex")
    got.rows[1].callback()
    check("group: tapping a switch row -> on_toggle(new state)", toggled == false)
    local changed
    check("switch: tappable, on_change(not on)", API.switch{ on = false, on_change = function(v) changed = v end } == "TAP"
        and got.tap[1].switch == false and (got.tap.callback() or changed == true) and got.tap.name == "guest:switch"
        and API.switch{ on = true } == nil)
    check("progressBar: forwarded, needs width and value", API.progressBar{ width = 400, value = 0.42, show_percent = true } == "PROGRESS"
        and got.progress.value == 0.42 and got.progress.show_percent == true and got.progress.height == 6
        and API.progressBar{ width = 400 } == nil and API.progressBar{ value = 1 } == nil)
    check("emptyState: no default icon/title; action only with on_action",
        API.emptyState{ width = 600, title = "Nessun manga", text = "Aggiungi una fonte" } == "EMPTY"
        and got.empty.icon == nil and got.empty.title == "Nessun manga" and got.empty.on_action == nil
        and got.empty.action_label == nil and API.emptyState{} == nil)
    check("errorState: warning icon, default title and Riprova",
        API.errorState{ width = 600, text = "Rete assente", on_action = tap } == "EMPTY"
        and got.empty.icon == "warning" and got.empty.title == "Si è verificato un errore"
        and got.empty.action_label == "Riprova" and got.empty.on_action == tap and got.empty.name == "guest:error:action")
    check("backButton: chevron with optional label", API.backButton{ on_tap = tap, label = "Libreria" } == "BACK"
        and got.back.callback == tap and got.back.label == "Libreria" and API.backButton{} == nil
        and (API.backButton{ on_tap = tap, label = "" } and got.back.label == nil))
    local savedCB, savedID = package.loaded["ui/widget/confirmbox"], package.loaded["ui/widget/inputdialog"]
    package.loaded["ui/widget/confirmbox"] = { new = function(_, o) o.kind = "confirm" return o end }
    package.loaded["ui/widget/inputdialog"] = { new = function(_, o)
        o.kind = "input"; o.getInputText = function() return "nuovo" end
        o.onShowKeyboard = function(self) self.keyboard = true end
        return o end }
    shown = {}
    local okd
    local box = API.confirm{ title = "Eliminare la fonte?", text = "I capitoli scaricati restano.", ok_label = "Elimina",
        on_ok = function() okd = true end }
    check("confirm: ConfirmBox with title\\n\\ntext (LibriMela alert look), labels",
        box and box.kind == "confirm" and box.text == "Eliminare la fonte?\n\nI capitoli scaricati restano."
        and box.ok_text == "Elimina" and box.cancel_text == "Annulla" and shown[1] == box
        and (box.ok_callback() or okd) and type(box.cancel_callback) == "function")
    check("confirm: text only; nothing -> nil", API.confirm{ text = "Sicuro?" }.text == "Sicuro?" and API.confirm{} == nil)
    local a = API.alert("Fatto")
    local t = API.toast{ text = "Salvato" }
    check("alert / toast: InfoMessage, toast closes after 2 s", a.kind == "info" and a.text == "Fatto" and a.timeout == nil
        and t.timeout == 2 and API.alert{} == nil and API.toast(nil) == nil)
    local done_text
    shown, closed = {}, {}
    local dlg = API.input{ title = "Rinomina", text = "Vecchio", hint = "Nome", on_done = function(s) done_text = s end }
    check("input: InputDialog with keyboard, Annulla / OK", dlg.kind == "input" and dlg.keyboard and dlg.title == "Rinomina"
        and dlg.input == "Vecchio" and dlg.input_hint == "Nome" and dlg.buttons[1][1].text == "Annulla"
        and dlg.buttons[1][2].text == "OK" and dlg.buttons[1][2].is_enter_default)
    dlg.buttons[1][2].callback()
    check("input: OK closes and passes the text", done_text == "nuovo" and closed[1] == dlg and API.input{ title = "x" } == nil)
    package.loaded["ui/widget/confirmbox"] = { new = function() error("boom") end }
    check("confirm: an error is contained", API.confirm{ text = "x" } == nil)
    package.loaded["ui/widget/confirmbox"], package.loaded["ui/widget/inputdialog"] = savedCB, savedID

    package.loaded["librimela/standalone/widgets"] = { largeTitle = function() error("boom") end }
    check("building blocks: an error is contained", API.largeTitle("x", 10) == nil)
    package.loaded["librimela/standalone/widgets"], package.loaded["librimela/ui"] = savedW, savedUI
    UIM.getTopmostVisibleWidget = nil
    Glue._current = nil
    Router._reset()
    Router.setMode("standalone")
    API._setPlugin(saved_plugin)
    package.loaded["apps/filemanager/filemanager"] = saved_fm
end

print("== Top menu restyle (D4.7)")
do
    local TMR = require("librimela/touch_menu")
    local fm_ = { menu_frame = {} }
    TMR.restyleFrame(fm_)
    local c1 = fm_.menu_frame.color
    fm_.menu_frame.color = "x"; TMR.restyleFrame(fm_)
    check("menu frame (D5): border set once, also for the drawer tab", c1 ~= nil and fm_._lm_frame == true
        and fm_.menu_frame.color == "x")
    do -- 4.14.4: the menu ends on a heavy black rule drawn inside the frame, at the bottom
        local painted = {}
        local fr = { paintTo = function() painted.frame = true end, getSize = function() return { w = 1272, h = 600 } end }
        TMR.heavyBottom(fr, 7, "ink")
        local bb = { paintRect = function(_, x, y, w, h, c) painted.rect = { x, y, w, h, c } end }
        fr:paintTo(bb, 0, 0)
        local r = painted.rect
        check("4.14.4 top menu: KOReader's frame, then the heavy black rule across its bottom",
            painted.frame and r and r[1] == 0 and r[2] == 593 and r[3] == 1272 and r[4] == 7 and r[5] == "ink")
        -- 4.14.8 (review of the 4.14.6 code, 6): an error in our rule leaves KOReader's
        -- frame / line, with no error out, then never ours again
        local n = 0
        local fr2 = { paintTo = function() n = n + 1 end, getSize = function() return { w = 10, h = 600 } end }
        TMR.heavyBottom(fr2, 7, "ink")
        local bad = { paintRect = function() error("broken") end }
        local ok1 = pcall(fr2.paintTo, fr2, bad, 0, 0)
        local ok2 = pcall(fr2.paintTo, fr2, bad, 0, 0)
        check("4.14.8 top menu rule: an error -> KOReader's frame, no error out", ok1 and ok2 and n == 3)
        local DLx = require("librimela/dialogs")
        local m = 0
        local line = { dimen = { w = 100, h = 2 }, paintTo = function() m = m + 1 end }
        DLx.heavyLine(line, 7, "ink")
        local okL = pcall(line.paintTo, line, bad, 0, 0)
        check("4.14.8 title rule: an error -> KOReader's line, no error out", okL and m == 1)
    end
    check("menu frame: no frame, no error", pcall(TMR.restyleFrame, {}) and pcall(TMR.restyleFrame, nil))
    local k = TMR.kind({ checked_func = function() end }, { enabled = true, checkable = true, checked = true })
    check("kind: on/off option -> switch on the right", k.right == "switch" and k.left == nil and k.checked)
    k = TMR.kind({ radio = true }, { checkable = true, checked = false })
    check("kind: radio -> tick on the left (shown when chosen)", k.left == "tick" and k.right == nil and not k.checked)
    k = TMR.kind({ sub_item_table = {} }, { checkable = false })
    check("kind: sub-menu -> chevron", k.right == "chevron" and k.left == nil and k.sub)
    k = TMR.kind({ sub_item_table_func = function() end, checked_func = function() end }, { checkable = true, checked = true })
    check("kind: on/off + sub-menu -> box on the left (tap_on_checkmark) and chevron",
        k.left == "box" and k.right == "chevron")
    k = TMR.kind({ checkmark_callback = function() end, checked_func = function() end }, { checkable = true })
    check("kind: checkmark_callback -> box on the left, no switch", k.left == "box" and k.right == nil)
    k = TMR.kind({ checked = true }, { checkable = false, checked = true })
    check("kind: fixed checked -> tick", k.left == "tick" and k.right == nil)
    k = TMR.kind({}, { enabled = false })
    check("kind: plain action, disabled", k.left == nil and k.right == nil and k.enabled == false)
    check("kind: no state -> enabled", TMR.kind({}).enabled == true)
    check("strip: ' ▸'", TMR.stripArrow("Impostazioni ▸") == "Impostazioni")
    check("strip: LRI/PDI-wrapped arrow", TMR.stripArrow("Rete \226\129\166▸\226\129\169") == "Rete")
    check("strip: nothing to strip", TMR.stripArrow("Lingua") == "Lingua" and TMR.stripArrow(nil) == nil)
    check("strip: an arrow inside the text stays", TMR.stripArrow("A ▸ B") == "A ▸ B")
    for _, ic in ipairs({ "appbar.navigation", "appbar.typeset", "appbar.settings", "appbar.tools",
        "appbar.search", "appbar.filebrowser", "appbar.menu" }) do
        check("tab icon mapped: " .. ic, TMR.icon(ic) ~= nil)
    end
    check("tab icon: unknown -> KOReader's", TMR.icon("appbar.future") == nil)
    check("4.12.0 tab names", TMR.label({ icon = "appbar.typeset" }) == "Testo"
        and TMR.label({ icon = "appbar.settings" }) == "Impostazioni" and TMR.label({ _lm_reader_tab = true }) == "Libro"
        and TMR.label({ icon = "appbar.filebrowser" }, true) == "Home" and TMR.label({ icon = "appbar.filebrowser" }) == "File"
        and TMR.label({ icon = "appbar.future" }) == nil and TMR.label(nil) == nil)
    local n1, v1 = TMR.splitValue("Carattere: Noto Serif")
    local n2, v2 = TMR.splitValue("Ritocchi di stile (3)")
    check("4.12.0 splitValue: «name: value» and «name (N)»", n1 == "Carattere" and v1 == "Noto Serif"
        and n2 == "Ritocchi di stile" and v2 == "3")
    check("4.12.0 splitValue: plain text and «a:b» stay whole", TMR.splitValue("Indice") == nil
        and TMR.splitValue("Ore 10:30") == nil and TMR.splitValue(nil) == nil)
    check("tab icon: reader with drawer -> file browser tab is the house",
        TMR.icon("appbar.filebrowser", true) == "home" and TMR.icon("appbar.filebrowser") == "library")
    Router.setMode("standalone")
    Settings.save("enabled", true)
    check("enabled: standalone", TMR.enabled() == true)
    Settings.save("menu_restyle", false)
    check("enabled: switch off", TMR.enabled() == false)
    Settings.save("menu_restyle", nil)
    Router.setMode("native")
    check("enabled: native mode -> off", TMR.enabled() == false)
    Router.setMode("standalone")

    -- the hook: after KOReader's updateItems, contained, reversible
    local native_calls = 0
    local TM = {}
    function TM.updateItems(self, page) native_calls = native_calls + 1; return "native" .. tostring(page) end
    local native_fn = TM.updateItems
    local real_restyle, real_bar = TMR.restyle, TMR.restyleBar
    local restyled, bars = 0, 0
    TMR.restyle = function() restyled = restyled + 1 end
    TMR.restyleBar = function() bars = bars + 1 end
    check("install: ok", TMR.install(TM) == true and TMR.installed())
    local mine = TM.updateItems
    check("install: idempotent", TMR.install(TM) == true and TM.updateItems == mine)
    local menu = { item_table = { { text = "a" } } }
    check("hook: KOReader's result returned", TM.updateItems(menu, 2) == "native2" and native_calls == 1)
    check("hook: rows restyled after KOReader's", restyled == 1)
    menu.item_table = {}
    TM.updateItems(menu)
    check("hook: empty page -> nothing restyled", restyled == 1 and native_calls == 2)
    menu.item_table = { _lm_reader_tab = true }
    TM.updateItems(menu)
    check("hook: reader drawer -> only the tab bar", restyled == 1 and bars == 1)
    menu.item_table = { { text = "a" } }
    Settings.save("menu_restyle", false)
    TM.updateItems(menu)
    check("hook: switch off -> KOReader's rows only", restyled == 1 and native_calls == 4)
    Settings.save("menu_restyle", nil)
    Router.setMode("native")
    TM.updateItems(menu)
    check("hook: native mode -> KOReader's rows only", restyled == 1)
    Router.setMode("standalone")
    TMR.restyle = function() error("boom") end
    local ok = pcall(TM.updateItems, menu)
    check("hook: a restyle error is contained", ok and native_calls == 6)
    TMR.uninstall()
    check("uninstall: KOReader's method back", TM.updateItems == native_fn and not TMR.installed())
    TMR.install(TM)
    local other = TM.updateItems
    TM.updateItems = function(...) return other(...) end -- someone wrapped on top
    local theirs = TM.updateItems
    TMR.uninstall()
    check("uninstall: a wrapper on top of ours is left alone", TM.updateItems == theirs)
    TMR.restyle, TMR.restyleBar = real_restyle, real_bar

    -- Indice and Segnalibri: KOReader's Menu, flagged while the list is created
    check("list line: toc (none in KOReader) -> hairline", TMR.listLine("toc", "white") == "hair")
    check("list line: bookmarks with separator -> hairline", TMR.listLine("bookmarks", "dark") == "hair")
    check("list line: bookmarks without separator -> unchanged (user's choice)",
        TMR.listLine("bookmarks", "white") == nil)
    check("list line: other colours unchanged", TMR.listLine("toc", nil) == nil)
    local inits, seen = 0, {}
    local Menu = {}
    function Menu.init(self) inits = inits + 1; seen[#seen + 1] = TMR._list end
    local menu_init = Menu.init
    local Toc, Bookmark = {}, {}
    function Toc.onShowToc(self) Menu.init({}); return "toc shown" end
    function Bookmark.onShowBookmark(self) Menu.init({}); error("bm boom") end
    local TM2 = { updateItems = function() end }
    local real_prep, real_fin = TMR.prepareList, TMR.finishList
    local prepared, finished = {}, 0
    TMR.prepareList = function(m, kind) prepared[#prepared + 1] = kind; m._lm_list = kind end
    TMR.finishList = function() finished = finished + 1 end
    check("install with Menu/Toc/Bookmark classes", TMR.install(TM2, { Menu = Menu, Toc = Toc, Bookmark = Bookmark }))
    Menu.init({})
    check("Menu outside the lists: untouched", inits == 1 and #prepared == 0 and finished == 0)
    check("Indice: KOReader's result, list flagged during the call",
        Toc.onShowToc({}) == "toc shown" and prepared[1] == "toc" and finished == 1 and TMR._list == nil)
    local okb = pcall(Bookmark.onShowBookmark, {})
    check("Segnalibri: flagged, and an error in KOReader's code still clears the flag",
        not okb and prepared[2] == "bookmarks" and TMR._list == nil)
    Settings.save("menu_restyle", false)
    Toc.onShowToc({})
    check("lists: switch off -> KOReader's look", #prepared == 2 and finished == 2)
    Settings.save("menu_restyle", nil)
    TMR.prepareList = function() error("prep boom") end
    check("lists: an error before init is contained", pcall(Toc.onShowToc, {}) and inits == 5)
    TMR.uninstall()
    check("uninstall: Menu, Toc and Bookmark restored", Menu.init == menu_init
        and Toc.onShowToc ~= nil and rawget(Toc, "onShowToc") ~= nil and TMR._list == nil)
    TMR.prepareList, TMR.finishList = real_prep, real_fin

    -- the switch, in Avanzate › «Se qualcosa non va» since S-10 (Glue.spareItems)
    local Glue = require("librimela/standalone/glue")
    local found
    for _, it in ipairs(Glue.spareItems()) do
        if it.text == "Menu e finestre di KOReader ridisegnati" then found = it end
    end
    check("switch: listed", found ~= nil and found.checked_func() == true)
    found.callback()
    check("switch: off saves false", Settings.read("menu_restyle") == false and found.checked_func() == false)
    found.callback()
    check("switch: on again", Settings.read("menu_restyle") ~= false)
    Settings.save("menu_restyle", nil)
end

print("== KOReader windows and icons (D4.8)")
do
    local DL = require("librimela/dialogs")
    check("icon: expand/collapse triangles -> chevrons",
        DL.icon("control.expand") == "chevron-right" and DL.icon("control.collapse") == "chevron-down")
    check("icon: list page arrows, close, menu",
        DL.icon("chevron.left") == "chevron-left" and DL.icon("chevron.last") == "chevron-last"
        and DL.icon("chevron.up") == "chevron-up" and DL.icon("close") == "close" and DL.icon("appbar.menu") == "menu")
    check("icon: unknown or not a name -> KOReader's", DL.icon("star.full") == nil and DL.icon(nil) == nil)
    for _, name in pairs(DL.ICONS) do
        local f = io.open("src/koreader/plugins/librimela.koplugin/icons/lm-" .. name .. ".svg", "r")
        check("icon file exists: lm-" .. name, f ~= nil)
        if f then f:close() end
    end

    -- the frame of a window: first rounded, bordered FrameContainer (breadth first)
    local function paint() end
    local GRAY, BLACK = { "gray" }, { "black" }
    local sep = { style = "solid", background = GRAY, dimen = { w = 300, h = 1 } }
    local title_line = { style = "solid", background = BLACK, dimen = { w = 300, h = 2 } }
    local bar = { style = "solid", background = BLACK, dimen = { w = 300, h = 40 } }
    local text = { background = GRAY, dimen = { w = 10, h = 1 } } -- not a LineWidget
    local inner = { radius = 3, bordersize = 1, paintTo = paint } -- an input box, deeper
    local buttontable = { container = { { sep }, sep } }
    local frame = { radius = 8, bordersize = 2, paintTo = paint,
        { { title_line }, inner, buttontable, bar, text } }
    local win = { movable = { frame } }
    check("findFrame: the window frame (not the input box inside)", DL.findFrame(win.movable) == frame)
    check("findFrame: radius 0 (full screen) -> none",
        DL.findFrame({ { radius = 0, bordersize = 1, paintTo = paint } }) == nil)
    check("findFrame: no border -> none", DL.findFrame({ { radius = 5, bordersize = 0, paintTo = paint } }) == nil)
    check("findFrame: depth limit", DL.findFrame({ { { { frame } } } }, 2) == nil and DL.findFrame({ { { { frame } } } }, 4) == frame)
    local loop = {}; loop[1] = loop
    check("findFrame: cycles are safe", DL.findFrame(loop) == nil)
    local n = DL.recolorLines(frame, { GRAY, BLACK }, "new", 4)
    check("recolorLines: separators and the title line, the same separator once",
        n == 2 and sep.background == "new" and title_line.background == "new")
    check("recolorLines: thick bars and non-lines untouched", bar.background == BLACK and text.background == GRAY)

    -- restyleWindow with KOReader's modules stubbed
    local saved_bb, saved_dev = package.loaded["ffi/blitbuffer"], package.loaded["device"]
    package.loaded["ffi/blitbuffer"] = { COLOR_GRAY = GRAY, COLOR_BLACK = BLACK, COLOR_WHITE = "white",
        colorFromString = function(c) return "hex" .. c end }
    package.loaded["device"] = { screen = { scaleBySize = function(_, v) return v * 2 end } }
    sep.background, title_line.background = GRAY, BLACK
    check("restyleWindow: restyled", DL.restyleWindow(win) == true)
    check("restyleWindow (4.14.0): the selection card's frame, black border 2 units", frame.radius == 44
        and frame.color == "hex#000000" and frame.bordersize == 4)
    local painted = {}
    frame.dimen = { w = 300, h = 120 }
    local now_h = 120
    frame.getSize = function() return { w = 300, h = now_h } end
    local fbb = { paintBorder = function(_, ...) painted[#painted + 1] = { ... } end }
    frame:paintTo(fbb, 10, 20)
    check("restyleWindow: the border painted again over the buttons (rounded corners)",
        #painted == 1 and painted[1][1] == 10 and painted[1][3] == 300 and painted[1][5] == 4 and painted[1][7] == 44)
    -- 4.14.1: a window that grows keeps dimen of its first paint; the border follows its size of now
    now_h = 180
    frame:paintTo(fbb, 10, 20)
    check("borderOnTop: the size of now, not the first paint's", #painted == 2 and painted[2][4] == 180, painted[2] and painted[2][4])
    check("borderOnTop: once per frame", DL.borderOnTop(frame) == false)
    local dframe = { radius = 4, bordersize = 1, paintTo = function() end }
    check("restyleWindow: the dictionary sheet keeps KOReader's border width",
        DL.restyleWindow({ movable = { dframe } }, "dict") and dframe.bordersize == 1)
    check("restyleWindow: light lines", sep.background == "hex#999999" and title_line.background == "hex#999999")
    check("restyleWindow: no frame -> false", DL.restyleWindow({ movable = { {} } }) == false
        and DL.restyleWindow(nil) == false)
    -- 4.1.0: Wi-Fi network list (square black frame in `popup`)
    local popup = { bordersize = 3, padding = 0, paintTo = function() end }
    local nwin = { popup = popup }
    check("restyleNetworkList (4.1.0, 4.14.0): rounded black frame, inner margin for the corners",
        DL.restyleNetworkList(nwin) == true and popup.radius == 44 and popup.color == "hex#000000"
        and popup.padding == 22 and popup.bordersize == 4)
    check("restyleNetworkList: once; no popup -> false", DL.restyleNetworkList(nwin) == false
        and DL.restyleNetworkList({}) == false and DL.restyleNetworkList(nil) == false)
    -- 4.14.7: inside, white rows with a light rule, a serif title instead of the grey bar
    do
    local saved_tb = package.loaded["ui/widget/titlebar"]
    package.loaded["ui/widget/titlebar"] = { new = function(_, o) o.kind = "titlebar" return o end }
    local function netwin(pages)
        local rows = {}
        for k = 1, 3 do
            rows[k] = { background = k % 2 == 0 and "grey" or "white", { background = k % 2 == 0 and "grey" or "white" },
                dimen = { w = 300, h = 40 }, paintTo = function() end }
        end
        local list = { items = rows, width = 300, pages = pages }
        local pag = { kind = "pagination" }
        local w = { pagination = pag, popup = { bordersize = 3, padding = 0, paintTo = function() end, { pag, list } } }
        return w, rows, list, pag
    end
    local w1, rows1, list1 = netwin(1)
    DL.restyleNetworkList(w1)
    local g1 = w1.popup[1]
    local rects = {}
    rows1[2]:paintTo({ paintRect = function(_, x, y, w, h, c) rects[#rects + 1] = { x, y, w, h, c } end }, 5, 100)
    check("4.14.7 Wi-Fi list: white rows (no grey stripes), KOReader rebuilds them white too",
        rows1[2].background == "white" and rows1[2][1].background == "white")
    check("4.14.7 Wi-Fi list: a light rule under each row", #rects == 1 and rects[1][2] == 100 + 40 - 2
        and rects[1][3] == 300 and rects[1][5] == "hex" .. DL.COLOR.line, rects[1] and rects[1][2])
    check("4.14.7 Wi-Fi list: title «Reti Wi-Fi», one page: no grey bar",
        #g1 == 2 and g1[1].kind == "titlebar" and g1[1].title == "Reti Wi-Fi" and g1[1].with_bottom_line and g1[2] == list1)
    local w2, _, list2, pag2 = netwin(3)
    DL.restyleNetworkList(w2)
    local g2 = w2.popup[1]
    check("4.14.7 Wi-Fi list: more pages, the bar stays under the title",
        #g2 == 3 and g2[1].kind == "titlebar" and g2[2] == pag2 and g2[3] == list2)
    package.loaded["ui/widget/titlebar"] = saved_tb
    end
    local has_net = false
    for _, w in ipairs(DL.WINDOWS) do if w[1] == "ui/widget/networksetting" and w[3] == "network" then has_net = true end end
    check("windows: the Wi-Fi list is hooked after init", has_net)
    local hooked = {}
    for _, w in ipairs(DL.WINDOWS) do hooked[w[1]] = w[2] end
    check("windows (4.10.5): TextViewer and «Vai a» (SkimToWidget) hooked after init",
        hooked["ui/widget/textviewer"] == "init" and hooked["ui/widget/skimtowidget"] == "init")
    -- TextViewer: frame inside the movable, ButtonTable separators
    local tv_line = { style = "solid", background = "GRAY", dimen = { w = 400, h = 1 } }
    local tv_frame = { radius = 4, bordersize = 2, paintTo = function() end, { { tv_line } } }
    local tv = { movable = { tv_frame } }
    check("restyleWindow on a TextViewer-like window: card radius, black border, light lines",
        DL.restyleWindow(tv) == true and tv_frame.radius == 44 and tv_frame.color == "hex#000000")
    -- 4.10.5: «Stato di lettura del libro» (BookStatusWidget)
    local function cell() return { radius = 2, color = "DG", background = "W", { { fgcolor = "B" } } } end
    local updated = 0
    local sw = { toggle_frame = { radius = 2, color = "DG", background = "W" },
        toggle_content = { { cell(), cell(), cell() } }, position = 3 }
    function sw:update()
        updated = updated + 1
        for j, c in ipairs(self.toggle_content[1]) do
            c.background = (j == self.position) and self.fgcolor or self.bgcolor
        end
    end
    check("restyleToggle: grey track, chosen item black, the others on the track, rounded",
        DL.restyleToggle(sw) == true and updated == 1 and sw.toggle_frame.background == "hex#EEEEEE"
        and sw.toggle_frame.color == "hex#EEEEEE" and sw.toggle_frame.radius == 24
        and sw.toggle_content[1][3].background == "hex#000000" and sw.toggle_content[1][1].background == "hex#EEEEEE"
        and sw.toggle_content[1][2].radius == 24)
    check("restyleToggle: not a toggle -> false", DL.restyleToggle({}) == false and DL.restyleToggle(nil) == false)
    local bar = { percentage = 0.08, fillcolor = "B", bgcolor = "W", height = 20, paintTo = function() end }
    local sw2 = { toggle_frame = {}, toggle_content = { { cell() } }, update = function() end }
    local note = { bordersize = 1, paintTo = function() end }
    local bsw = { note_frame = note, { { { bar } }, { { sw2 } }, { note } } }
    check("findToggles: the status switch inside the screen", #DL.findToggles(bsw[1]) == 1)
    check("restyleBookStatus: bar rounded black on grey, review box rounded grey, status segmented",
        DL.restyleBookStatus(bsw) == true and bar.fillcolor == "hex#000000" and bar.bgcolor == "hex#EEEEEE"
        and bar.radius == 10 and note.radius == 24 and note.color == "hex#888888" and sw2.bgcolor == "hex#EEEEEE")
    check("restyleBookStatus: nothing built -> false", DL.restyleBookStatus({}) == false and DL.restyleBookStatus(nil) == false)
    local hs = io.open(PLUGIN_DIR .. "/librimela/dialogs.lua", "r"); local dsrc = hs:read("*a"); hs:close()
    check("BookStatusWidget hooked after init", dsrc:find('BookStatusWidget = "ui/widget/bookstatuswidget"', 1, true)
        and dsrc:find('after(classes.BookStatusWidget, "init", DL.restyleBookStatus', 1, true) and true or false)
    -- 4.1.0: virtual keyboard frame grey
    local kframe = { bordersize = 2, paintTo = function() end }
    check("restyleKeyboard (4.1.0): outer frame grey, border width kept",
        DL.restyleKeyboard({ { kframe } }) == true and kframe.color == "hex#888888" and kframe.bordersize == 2)
    check("restyleKeyboard: nothing built -> false", DL.restyleKeyboard({}) == false and DL.restyleKeyboard(nil) == false
        and DL.restyleKeyboard({ { {} } }) == false)

    -- alerts (ConfirmBox / MultiConfirmBox / InfoMessage) as on iOS
    check("alertAlignment: short sentence centred", DL.alertAlignment("Sei sicuro di voler spegnere il dispositivo?") == "center")
    check("alertAlignment: lists and long texts left", DL.alertAlignment("Novità:\n- uno") == "left"
        and DL.alertAlignment(string.rep("a", 161)) == "left" and DL.alertAlignment(nil) == nil)
    local stub_paths = { "ui/widget/textboxwidget", "ui/widget/container/centercontainer", "ui/geometry",
        "ui/widget/verticalgroup", "ui/widget/verticalspan" }
    local saved_stubs = {}
    for _, k in ipairs(stub_paths) do saved_stubs[k] = package.loaded[k] end
    local function stubClass(kind)
        return { new = function(_, o) o.built = kind; o.getSize = function() return { w = o.width or 0, h = 30 } end; return o end }
    end
    package.loaded["ui/widget/textboxwidget"] = stubClass("text")
    package.loaded["ui/widget/container/centercontainer"] = stubClass("center")
    package.loaded["ui/geometry"] = { new = function(_, o) return o end }
    package.loaded["ui/widget/verticalgroup"] = stubClass("vgroup")
    package.loaded["ui/widget/verticalspan"] = stubClass("vspan")
    local function sized(t, w) t.getSize = function() return { w = w, h = 40 } end; t.resetLayout = function(s) s.reset = true end; return t end
    local face = { size = 20 }
    local freed = false
    local function confirmWin(text)
        local tw = { text = text, face = face, width = 400, free = function() freed = true end }
        local group = sized({ align = "left", tw }, 400)
        local row = sized({ { icon = "notice-question" }, { width = 10 }, group }, 470)
        local buttons = { { text = "Annulla" }, { text = "Spegni" } }
        local f = { radius = 8, bordersize = 2, paintTo = paint, padding = 5, padding_bottom = 0,
            { row, { width = 10 }, buttons } }
        return { movable = { f } }, f, row, group
    end
    local cw, cf, crow, cgroup = confirmWin("Sei sicuro di voler spegnere il dispositivo?")
    check("findAlertRow: ConfirmBox row, its text and group", select(3, DL.findAlertRow(cf[1])) == cgroup)
    check("restyleAlert: ConfirmBox restyled", DL.restyleAlert(cw) == true)
    local ctext = cgroup[1][1]
    check("restyleAlert: no icon, the text group alone, centred in the whole width with side margins",
        crow[1] == cgroup and crow[2] == nil and crow[3] == nil and crow.reset
        and cgroup[1].built == "center" and cgroup[1].dimen.w == 470 and ctext.built == "text"
        and ctext.width == 430 and ctext.alignment == "center" and cgroup.align == "center")
    check("restyleAlert: old text freed, same text and face", freed and ctext.text == "Sei sicuro di voler spegnere il dispositivo?"
        and ctext.face == face)
    check("restyleAlert: more room above, none added under the buttons", cf.padding_top == 28 and cf.padding_bottom == 0)
    check("restyleAlert: as much room between text and buttons", cf[1][2].width == 28)
    local iw2 = { text = "Novità:\n- uno\n- due", face = face, width = 400 }
    local irow = sized({ {}, { width = 0 }, iw2 }, 400)
    local iframe = { radius = 8, bordersize = 2, paintTo = paint, padding = 5, irow }
    local info = { movable = { iframe } }
    check("restyleAlert: InfoMessage (text directly in the row), a list stays left-aligned", DL.restyleAlert(info) == true
        and irow[1].built == "center" and irow[1][1].alignment == "left" and irow[2] == nil and iframe.padding_bottom == 28)
    check("alertParts: question + explanation", select(2, DL.alertParts("Tornare?\n\nLa Home si spegne.")) == "La Home si spegne.")
    check("alertParts: lists, long or single texts -> nil", DL.alertParts("Novità\n\n- uno\n- due") == nil
        and DL.alertParts("Solo una riga") == nil and DL.alertParts("T\n\n" .. string.rep("a", 321)) == nil)
    local tw3, tw3g
    do
        local t = { text = "Tornare all'interfaccia nativa?\n\nLa Home si spegne.", face = face, width = 400 }
        tw3g = sized({ align = "left", t }, 400)
        local r3 = sized({ { icon = "q" }, { width = 10 }, tw3g }, 470)
        tw3 = { movable = { { radius = 8, bordersize = 2, paintTo = paint, padding = 5, padding_bottom = 0, { r3, { width = 10 }, {} } } } }
    end
    DL.restyleAlert(tw3)
    local vg = tw3g[1][1]
    check("restyleAlert: title bold and message, both centred", vg.built == "vgroup" and vg[1].text == "Tornare all'interfaccia nativa?"
        and vg[1].bold == true and vg[1].alignment == "center" and vg[3].text == "La Home si spegne." and vg[3].alignment == "center")
    check("restyleAlert: a window with a picture is left alone", DL.restyleAlert({ image = {}, movable = { iframe } }) == false)
    local scroll = { text = "x", face = face, dialog = {} }
    local srow = sized({ {}, { width = 0 }, scroll }, 400)
    check("restyleAlert: scrolling text (ScrollTextWidget) left alone",
        DL.restyleAlert({ movable = { { radius = 8, bordersize = 2, paintTo = paint, srow } } }) == false and srow[3] == scroll)
    for _, k in ipairs(stub_paths) do package.loaded[k] = saved_stubs[k] end

    -- hooks (fake classes)
    local IconWidget = { init = function(self) self.resolved = self.file or ("ko:" .. tostring(self.icon)) end }
    local inits = 0
    local Dialog = { init = function(self) inits = inits + 1; self.movable = { { radius = 8, bordersize = 2, paintTo = paint } } end }
    local Spin = { update = function(self) self.movable = { { radius = 8, bordersize = 2, paintTo = paint } } end }
    local icon_init, dialog_init = IconWidget.init, Dialog.init
    DL.uninstall()
    Router.setMode("standalone")
    Settings.save("enabled", true)
    Settings.save("menu_restyle", nil)
    check("install", DL.install({ IconWidget = IconWidget, windows = { { Dialog, "init" }, { Spin, "update" } } }))
    check("install: idempotent", DL.install({ IconWidget = IconWidget, windows = { { Dialog, "init" } } })
        and #DL._hooks == 3)
    local iw = { icon = "control.expand" }
    IconWidget.init(iw)
    check("icon hook: LibriMela svg", iw.resolved == "./icons/lm-chevron-right.svg" and iw.alpha == true)
    iw = { icon = "star.full" }
    IconWidget.init(iw)
    check("icon hook: unmapped icon -> KOReader's", iw.resolved == "ko:star.full")
    iw = { icon = "close", file = "mine.svg" }
    IconWidget.init(iw)
    check("icon hook: an explicit file is kept", iw.resolved == "mine.svg")
    local d = {}
    Dialog.init(d)
    check("window hook: frame restyled after init", inits == 1 and d.movable[1].radius == 44)
    local sp = {}
    Spin.update(sp)
    check("window hook: picker restyled after update", sp.movable[1].color == "hex#000000")
    Settings.save("menu_restyle", false)
    d = {}; Dialog.init(d)
    iw = { icon = "control.expand" }; IconWidget.init(iw)
    check("switch off: KOReader's window and icon", d.movable[1].radius == 8 and iw.resolved == "ko:control.expand")
    Settings.save("menu_restyle", nil)
    Router.setMode("classic")
    d = {}; Dialog.init(d)
    check("classic interface: KOReader's window", d.movable[1].radius == 8)
    Router.setMode("standalone")
    local real = DL.restyleWindow
    DL.restyleWindow = function() error("boom") end
    d = {}
    check("window hook: an error keeps KOReader's look", pcall(Dialog.init, d) and d.movable[1].radius == 8)
    DL.restyleWindow = real
    DL.uninstall()
    check("uninstall: classes restored", IconWidget.init == icon_init and Dialog.init == dialog_init
        and not DL.installed())
    package.loaded["ffi/blitbuffer"], package.loaded["device"] = saved_bb, saved_dev

    -- Obiettivi sheet: short texts of the segmented choices
    local saved_ins = package.loaded["librimela/standalone/insights"]
    package.loaded["librimela/standalone/insights"] = nil
    -- any KOReader module not loaded yet: a permissive stub, only for this require
    local searchers = package.searchers or package.loaders
    local before = {}
    for k in pairs(package.loaded) do before[k] = true end
    local function permissive()
        local t = { extend = function(_, o) return o or {} end, new = function(_, o) return o or {} end }
        return setmetatable(t, { __index = function() return function() end end })
    end
    table.insert(searchers, function(name)
        if name:match("^ui/") or name:match("^ffi/") or name == "logger" or name == "device" then
            return function() return permissive() end
        end
        return "no stub for " .. name
    end)
    local okI, Ins = pcall(require, "librimela/standalone/insights")
    table.remove(searchers)
    for k in pairs(package.loaded) do
        if not before[k] and k ~= "librimela/standalone/insights" then package.loaded[k] = nil end
    end
    package.loaded["librimela/standalone/insights"] = saved_ins
    check("goals: insights loads", okI and type(Ins) == "table", not okI and tostring(Ins) or nil)
    if okI and type(Ins) == "table" then
        check("goals: none", Ins.goalChoice("daily", 0) == "Nessuno" and Ins.goalChoice("yearly", nil) == "Nessuno")
        check("goals: minutes / books", Ins.goalChoice("daily", 30) == "30 min" and Ins.goalChoice("yearly", 12) == "12")
        check("goals: chooseGoal opens the goals sheet", Ins.chooseGoal ~= nil and Ins.showGoals ~= nil)
    end
end

print("== Inside KOReader's windows (D4.9)")
do
    local DL = require("librimela/dialogs")
    local saved = {}
    for _, k in ipairs({ "ffi/blitbuffer", "device", "librimela/standalone/widgets" }) do saved[k] = package.loaded[k] end
    local GRAY, BLACK = { "gray" }, { "black" }
    package.loaded["ffi/blitbuffer"] = { COLOR_GRAY = GRAY, COLOR_BLACK = BLACK,
        colorFromString = function(c) return "hex" .. c end }
    package.loaded["device"] = { screen = { scaleBySize = function(_, v) return v * 2 end } }
    package.loaded["librimela/standalone/widgets"] = { serifFace = function(sz, b) return "serif" .. sz .. tostring(b) end }
    local function paint() end
    -- fake KOReader button: label_widget, frame as its only child, init/setIcon rebuild
    local function button(o)
        o = o or {}
        o.bordersize = o.bordersize or 2
        o.label_widget = { getSize = function() return { h = 17 } end, free = function() o.freed = true end }
        o.frame = { paintTo = paint }
        o[1] = o.frame
        o.init = function(self) self.inits = (self.inits or 0) + 1; self.frame = { paintTo = paint, bg = self.background }; self[1] = self.frame end
        o.setIcon = function(self, icon, width) self.icon = icon; self.width_set = width; self:init() end
        return o
    end
    local up, minus, flat = button({ text = "▲", width = 80 }), button({ text = "−" }), button({ text = "OK", bordersize = 0 })
    local row = { num_buttons = 4, buttonprogress_frame = {}, update = function(self) self.updated = true end,
        { button({ text = "1" }) } }
    local bar = { percentage = 0.5, fillcolor = 1, bgcolor = 2, height = 40, paintTo = paint }
    local tree = { { up, { minus } }, { flat, row }, bar }
    check("controlKind: button, row of buttons, bar, other",
        DL.controlKind(up) == "button" and DL.controlKind(row) == "buttonrow" and DL.controlKind(bar) == "bar"
        and DL.controlKind({}) == nil and DL.controlKind(nil) == nil)
    local c = DL.findControls(tree)
    check("findControls: buttons found, not inside a row of buttons", #c.button == 3 and #c.buttonrow == 1 and #c.bar == 1)
    check("wantsPill: bordered only", DL.wantsPill(up) and DL.wantsPill(minus) and not DL.wantsPill(flat)
        and not DL.wantsPill(button({ background = 1 })))
    DL.restyleControls(tree)
    check("pill: ▲ -> chevron of the same height, grey fill, rounded",
        up.icon == "chevron.up" and up.text == nil and up.icon_height == 17 and up.icon_width == 17
        and up.width_set == 80 and up.background == "hex#EEEEEE" and up.radius == 24 and up.bordersize == 2)
    check("pill: other text kept, rebuilt once", minus.text == "−" and minus.inits == 1 and minus.freed
        and minus.background == "hex#EEEEEE")
    check("pill: borderless button untouched", flat.inits == nil and flat.background == nil)
    check("row of buttons: KOReader's thin grey style", row.thin_grey_style == true and row.updated == true
        and row[1][1].inits == nil)
    check("bar: black on grey, rounded", bar.fillcolor == "hex#000000" and bar.bgcolor == "hex#EEEEEE"
        and bar.bordercolor == "hex#888888" and bar.radius == 20)
    DL.restyleControls(tree)
    check("restyleControls: idempotent (no second rebuild)", minus.inits == 1 and up.inits == 1)
    -- window with controls
    local frame = { radius = 8, bordersize = 2, paintTo = paint, { button({ text = "▼" }) } }
    DL.restyleWindow({ movable = { frame } })
    check("restyleWindow: controls inside too", frame[1][1].icon == "chevron.down")
    -- fields, notifications, titles
    local field = { focused = false, _frame_textwidget = { color = BLACK } }
    DL.restyleField(field)
    check("field: rounded, grey border when not typing", field._frame_textwidget.radius == 24
        and field._frame_textwidget.color == "hex#888888")
    field.focused = true; field._frame_textwidget.color = BLACK
    DL.restyleField(field)
    check("field: typing keeps KOReader's black border", field._frame_textwidget.color == BLACK)
    check("field: no frame -> false", DL.restyleField({}) == false)
    local n = { frame = { radius = 0, color = BLACK } }
    check("notification: rounded card, black border", DL.restyleNotification(n) and n.frame.radius == 24
        and n.frame.color == "hex#000000")
    local tb = { fullscreen = true }
    DL.prepareTitle(tb)
    -- D98: black line under titles, the windows' titles in the serif too
    check("title: full screen -> serif, black line", tb.title_face == "serif28true" and tb.bottom_line_color == "hex#000000")
    tb = { fullscreen = true, with_bottom_line = true, bottom_line_color = "darkgrey" }
    DL.prepareTitle(tb)
    check("4.14.4 title: a full-screen title ends on black even when KOReader asks for grey (book information)",
        tb.bottom_line_color == "hex#000000")
    do
        local drawn
        local line = { style = "solid", background = BLACK, dimen = { w = 1200, h = 1 }, paintTo = function() drawn = "thin" end }
        DL.keepTitleLine({ fullscreen = true, with_bottom_line = true, { line } })
        local bb = { paintRect = function(_, x, y, w, h, c) drawn = { x, y, w, h, c } end }
        line:paintTo(bb, 10, 100)
        check("4.14.4 title: full-screen line painted as the heavy rule, upward from its bottom edge",
            type(drawn) == "table" and drawn[1] == 10 and drawn[2] + drawn[4] == 101 and drawn[4] > 1 and drawn[3] == 1200)
        drawn = nil
        local wline = { style = "solid", background = BLACK, dimen = { w = 500, h = 3 }, paintTo = function() drawn = "thin" end }
        DL.keepTitleLine({ fullscreen = false, with_bottom_line = true, { wline } })
        wline:paintTo(bb, 0, 0)
        check("4.14.4 title: a window's line stays KOReader's", drawn == "thin")
    end
    do -- 4.14.4: a title as wide as the screen (SortWidget) is a screen's title
        local scr = require("device").screen
        local saved_w = scr.getWidth
        scr.getWidth = function() return 1272 end
        local wide = { width = 1272, with_bottom_line = true, bottom_line_color = "grey" }
        DL.prepareTitle(wide)
        check("4.14.4 title: as wide as the screen -> the screen title (serif 28, black line)",
            wide.title_face == "serif28true" and wide.bottom_line_color == "hex#000000"
            and DL.fullTitle({ width = 1232 }) == false and DL.fullTitle({}) == false)
        scr.getWidth = saved_w
    end
    tb = { fullscreen = false, bottom_line_color = 5 }
    DL.prepareTitle(tb)
    check("title: window title in the smaller serif; a chosen line colour stays", tb.title_face == "serif20true" and tb.bottom_line_color == 5)
    tb = { fullscreen = true, title_face = "mine" }
    DL.prepareTitle(tb)
    check("title: a chosen face stays", tb.title_face == "mine")
    -- D98: the title's line stays black when the window's lines turn grey
    local tline = { style = "solid", background = BLACK, dimen = { w = 300, h = 2 } }
    local sep = { style = "solid", background = BLACK, dimen = { w = 300, h = 1 } }
    check("title: its line is marked", DL.keepTitleLine({ { tline } }) == 1 and tline._lm_keep == true)
    DL.recolorLines({ tline, sep }, { BLACK }, "grey", 4)
    check("title: the marked line keeps black, the others turn grey", tline.background == BLACK and sep.background == "grey")
    -- D98: the native parts reopened by the user (EX-01, EX-05, EX-07)
    check("EX-07: the selection buttons in words", DL.buttonText("◁▒▒") == "‹ Inizio" and DL.buttonText("▒▒▷") == "Fine ›"
        and DL.buttonText("OK") == nil and DL.buttonText(nil) == nil)
    local kframe = { bordersize = 1, radius = 0 }
    local key = { keyboard = {}, key = "a", kframe }
    local other = { { bordersize = 1, radius = 0 } }
    check("EX-01: the keys get a radius, nothing else", DL.roundKeys({ { key, other } }, 6) == 1
        and kframe.radius == 6 and other[1].radius == 0)
    check("EX-05: a check box that is not checkable stays KOReader's", DL.restyleCheckMark({ checkable = false }) == false)
    -- review 4.11.3 + 0.43.4: the ✓ was scaled twice (UI.icon scales its size again), about
    -- 1.7 times the box: its size is in pixels already and must fit inside the border
    check("EX-05: the ✓ fits inside the box", type(DL.checkBoxSizes) == "function" and (function()
        for _, wh in ipairs({ { 40, 40 }, { 60, 52 }, { 120, 80 }, { 24, 30 } }) do
            local side, bs, icon = DL.checkBoxSizes(wh[1], wh[2])
            if not (side <= math.min(wh[1], wh[2]) and icon > 0 and icon <= side - 2 * bs) then return false end
        end
        return true
    end)())
    do
        local f = io.open(PLUGIN_DIR .. "/librimela/dialogs.lua", "r")
        local src = f and f:read("*a") or ""
        if f then f:close() end
        check("EX-05: the ✓ is not given to UI.icon (which scales again)", src ~= ""
            and not src:find('UI.icon("check", math.floor(side', 1, true) and src:find("UI.iconPx", 1, true) ~= nil)
    end
    check("EX-03: a dictionary window without the word stays KOReader's", DL.restyleDictWord({}) == false)
    local keyw, valw = { text = "Titolo:", face = 1 }, { text = "Dune", face = 1 }
    local page = { main_content = { { key = "Titolo:", { { keyw, valw } } }, { line = true } } }
    check("book information: key grey, value black", DL.restyleKeyValuePage(page) == 1
        and keyw.fgcolor == "hex#444444" and valw.fgcolor == nil)
    check("book information: page without rows", DL.restyleKeyValuePage({}) == 0)
    do -- 4.14.4: KOReader's file manager title ends on the heavy black rule, inside the bar
        local painted, rect = 0, nil
        local fmt = { fullscreen = "true", left_icon = "home", right_icon = "plus",
            getSize = function() return { w = 1272, h = 173 } end,
            paintTo = function() painted = painted + 1 end }
        check("4.14.4 file manager: its title bar is recognised, the others not", DL.isFileManagerTitle(fmt)
            and not DL.isFileManagerTitle({ fullscreen = true, left_icon = "appbar.menu", right_icon = "close" })
            and not DL.isFileManagerTitle({ fullscreen = true, with_bottom_line = true, left_icon = "home", right_icon = "plus" }))
        check("4.14.4 file manager: the rule is added once", DL.fileManagerRule(fmt) and not DL.fileManagerRule(fmt))
        fmt:paintTo({ paintRect = function(_, x, y, w, h, c) rect = { x, y, w, h, c } end }, 0, 0)
        check("4.14.4 file manager: KOReader's bar, then the black rule across its bottom, inside it",
            painted == 1 and rect and rect[2] + rect[4] == 173 and rect[4] > 1 and rect[3] == 1272 and rect[5] == "hex#000000")
    end
    -- 4.14.4: KOReader's widgets the headings use (stand-ins, put back after)
    local heading_mods = { "ui/widget/horizontalgroup", "ui/widget/horizontalspan",
        "ui/widget/container/centercontainer", "ui/geometry", "librimela/standalone/widgets" }
    local function withHeadingMods(fn)
        local saved = {}
        local plain = { new = function(_, o) return o or {} end }
        for _, m in ipairs(heading_mods) do saved[m] = package.loaded[m]; package.loaded[m] = plain end
        package.loaded["librimela/standalone/widgets"] = { SECTION_LABEL_H = 30,
            sectionLabel = function(label, w) return { label = label, w = w } end }
        local r = { pcall(fn) }
        for _, m in ipairs(heading_mods) do package.loaded[m] = saved[m] end
        return (table.unpack or unpack)(r)
    end
    do -- 4.14.4: the grey headings between two lines become section labels, same height
        local function heading()
            return { { getSize = function() return { w = 0, h = 20 } end },
                { "line", "title", "line", getSize = function() return { w = 1272, h = 64 } end },
                { getSize = function() return { w = 0, h = 10 } end } }
        end
        local vg = heading()
        local _, ok, done = true, withHeadingMods(function() return DL.sectionHeading(vg, { "Statistiche" }, 1272, 20) end)
        check("4.14.4 book status: the heading row becomes LibriMela's section label, same height",
            ok and done and vg[2].dimen and vg[2].dimen.h == 64 and vg[2].dimen.w == 1272)
        vg = heading()
        ok, done = withHeadingMods(function() return DL.sectionHeading(vg, { "Sessione", "Oggi" }, 1272, 20) end)
        check("4.14.4 reading progress: two headings side by side", ok and done and vg[2].dimen.h == 64)
        check("4.14.4 headings: nothing to change -> false", DL.sectionHeading({}, { "x" }, 100, 0) == false
            and DL.sectionHeading(nil, { "x" }, 100, 0) == false)
    end

    -- hooks
    local TitleBar = { init = function(self) self.built_face = self.title_face end }
    local InputText = { initTextBox = function(self) self._frame_textwidget = { color = BLACK } end,
        unfocus = function(self) self.focused = false; self._frame_textwidget.color = GRAY end }
    local Notification = { init = function(self) self.frame = { radius = 0 } end }
    local Picker = { init = function(self) self[1] = { button({ text = "▲", width = 10 }) } end }
    local Btn = { _undoFeedbackHighlight = function(self) self[1].radius = nil end }
    local tb_init, it_unfocus = TitleBar.init, InputText.unfocus
    DL.uninstall()
    Router.setMode("standalone"); Settings.save("enabled", true); Settings.save("menu_restyle", nil)
    DL.install({ TitleBar = TitleBar, InputText = InputText, Notification = Notification, NumberPicker = Picker, Button = Btn, windows = {} })
    local t = { fullscreen = true }; TitleBar.init(t)
    check("hook: TitleBar gets the serif before KOReader builds it", t.built_face == "serif28true")
    local it = { focused = false }; InputText.initTextBox(it)
    check("hook: text field after initTextBox", it._frame_textwidget.radius == 24)
    InputText.unfocus(it)
    check("hook: text field after unfocus", it._frame_textwidget.color == "hex#888888")
    local no = {}; Notification.init(no)
    check("hook: notification", no.frame.radius == 24)
    do -- 4.14.4: the statistics plugin's reading progress, hooked when it is loaded
        local made = {}
        local RP = {
            genSingleHeader = function(_, title) local v = { { "l", title, "l", getSize = function() return { w = 9, h = 40 } end } }; made[#made + 1] = v; return v end,
            genDoubleHeader = function(_, a) local v = { { "l", a, "l", getSize = function() return { w = 9, h = 40 } end } }; return v end,
        }
        check("4.14.4 reading progress: hooked once", DL.hookProgress(RP) and not DL.hookProgress(RP))
        local _, v = withHeadingMods(function() return RP.genSingleHeader({ screen_width = 1272, padding = 20 }, "Settimana scorsa") end)
        check("4.14.4 reading progress: «Settimana scorsa» as a section label", v[1].dimen and v[1].dimen.w == 1272)
        DL.uninstall()
        check("4.14.4 reading progress: uninstall gives KOReader's headings back", RP._lm_headings == nil
            and RP.genSingleHeader({}, "x")[1].dimen == nil)
        DL.install({ TitleBar = TitleBar, InputText = InputText, Notification = Notification, NumberPicker = Picker, Button = Btn, windows = {} })
    end
    local pk = {}; Picker.init(pk)
    check("hook: number picker arrows", pk[1][1].icon == "chevron.up")
    local pill = { _lm_pill = 24, { radius = 24 } }
    Btn._undoFeedbackHighlight(pill)
    check("hook: a pill keeps its corners after the tap feedback", pill[1].radius == 24)
    local plain = { { radius = 5 } }
    Btn._undoFeedbackHighlight(plain)
    check("hook: other buttons as KOReader leaves them", plain[1].radius == nil)
    Settings.save("menu_restyle", false)
    t = { fullscreen = true }; TitleBar.init(t)
    no = {}; Notification.init(no)
    check("switch off: KOReader's title and notification", t.built_face == nil and no.frame.radius == 0)
    do -- 4.14.8 (review of the 4.14.6 code, LM-d): switched off, no rule under the file manager's title
        local rect
        local fmt = { fullscreen = "true", left_icon = "home", right_icon = "plus",
            getSize = function() return { w = 1272, h = 173 } end, paintTo = function() end }
        DL.fileManagerRule(fmt)
        local bb = { paintRect = function(_, x, y, w, h) rect = { x, y, w, h } end }
        fmt:paintTo(bb, 0, 0)
        check("4.14.8 switch off: the file manager's title as KOReader paints it, no black rule", rect == nil)
        Settings.save("menu_restyle", nil)
        fmt:paintTo(bb, 0, 0)
        check("4.14.8 switch on again: the rule is back", rect ~= nil and rect[2] + rect[4] == 173)
        Settings.save("menu_restyle", false)
    end
    do -- 4.14.8 (LM-e): switched off, the book status headings stay KOReader's
        DL.uninstall()
        local BSW = { genHeader = function(_, title)
            return { { getSize = function() return { w = 0, h = 20 } end },
                { "line", title, "line", getSize = function() return { w = 1272, h = 64 } end } }
        end }
        local dev = package.loaded["device"]
        package.loaded["device"] = { screen = { getWidth = function() return 1272 end } }
        DL.install({ TitleBar = TitleBar, InputText = InputText, Notification = Notification, NumberPicker = Picker,
            Button = Btn, BookStatusWidget = BSW, windows = {} })
        local _, off = withHeadingMods(function() return BSW.genHeader({ padding = 20 }, "Statistiche") end)
        check("4.14.8 switch off: KOReader's book status heading", off and off[2] and off[2].dimen == nil and off[2][2] == "Statistiche")
        Settings.save("menu_restyle", nil)
        local _, on = withHeadingMods(function() return BSW.genHeader({ padding = 20 }, "Statistiche") end)
        check("4.14.8 switch on: LibriMela's section label", on and on[2] and on[2].dimen ~= nil)
        Settings.save("menu_restyle", false)
        package.loaded["device"] = dev
    end
    do -- 4.14.8 (review, 5): a heading lower than the label keeps KOReader's height
        local vg = { { getSize = function() return { w = 0, h = 10 } end },
            { "line", "Oggi", "line", getSize = function() return { w = 2000, h = 51 } end } }
        local _, ok, done = true, withHeadingMods(function() return DL.sectionHeading(vg, { "Oggi" }, 2000, 20) end)
        check("4.14.8 reading progress in landscape: the heading stays 51 px high (label centred)",
            ok and done and vg[2].dimen and vg[2].dimen.h == 51)
    end
    Settings.save("menu_restyle", nil)
    DL.uninstall()
    check("uninstall: TitleBar and InputText restored", TitleBar.init == tb_init and InputText.unfocus == it_unfocus)
    for k, v in pairs(saved) do package.loaded[k] = v end

    -- collections use the list look (touch_menu)
    local TMR = require("librimela/touch_menu")
    TMR.uninstall()
    local seen_kind
    local Menu = { init = function(self) end }
    local Coll = {
        onShowColl = function() Menu.init({}); return true end,
        onShowCollList = function() Menu.init({}); return true end,
    }
    local real_prep = TMR.prepareList
    TMR.prepareList = function(m, kind) seen_kind = kind end
    TMR.install({ updateItems = function() end }, { Menu = Menu, Collection = Coll })
    Coll.onShowColl({})
    local k1 = seen_kind
    Coll.onShowCollList({})
    check("collections: one collection and the list get the list look", k1 == "collection" and seen_kind == "collections", tostring(k1) .. "/" .. tostring(seen_kind) .. "/" .. tostring(TMR.enabled())
        and TMR._list == nil)
    TMR.uninstall()
    TMR.prepareList = real_prep
end

print("== Statistics (D4.10)")
do
    local D = require("librimela/standalone/data")
    -- midnight from the date fields
    local t = os.time{ year = 2026, month = 3, day = 29, hour = 15, min = 7 }
    local m = os.date("*t", D.dayStart(t))
    check("dayStart: 00:00:00 of the same day", m.year == 2026 and m.month == 3 and m.day == 29
        and m.hour == 0 and m.min == 0 and m.sec == 0)
    local w = os.date("*t", D.dayStart(t, 6))
    check("dayStart: 6 days back, at midnight", w.day == 23 and w.hour == 0)
    local jan = os.date("*t", D.dayStart(os.time{ year = 2026, month = 1, day = 3, hour = 9 }, 6))
    check("dayStart: across the year", jan.year == 2025 and jan.month == 12 and jan.day == 28 and jan.hour == 0)
    -- chapters of a provider merged by series and source
    local aliases = {
        a1 = { key = "tascabile\nBerserk\nMangaDex", title = "Berserk", source = "MangaDex" },
        a2 = { key = "tascabile\nBerserk\nMangaDex", title = "Berserk", source = "MangaDex" },
        b1 = { key = "tascabile\nBerserk\nAltro", title = "Berserk", source = "Altro" },
    }
    local rows = {
        { id = 1, md5 = "a1", title = "0beee4e85d5bb78e", secs = 240, pages = 10 },
        { id = 2, md5 = "a2", title = "4a6ca67210e48e24", secs = 180, pages = 8 },
        { id = 3, md5 = "b1", title = "9f00aa", secs = 60, pages = 2 },
        { id = 4, md5 = "dd", title = "Dune", authors = "Frank Herbert", secs = 9000, pages = 40 },
        { id = 5, md5 = "ee", title = "Dune", authors = "Frank Herbert", secs = 10, pages = 1 },
    }
    local merged = D.mergeBooks(rows, aliases)
    check("mergeBooks: chapters of one series and source -> one entry with the series name",
        #merged == 4 and merged[2].title == "Berserk" and merged[2].secs == 420 and merged[2].pages == 18
        and merged[2].authors == "MangaDex")
    check("mergeBooks: same series from another source stays apart", merged[3].title == "Berserk"
        and merged[3].authors == "Altro" and merged[3].secs == 60)
    check("mergeBooks: books are never merged by title (two editions of Dune)",
        merged[1].title == "Dune" and merged[1].secs == 9000 and merged[4].title == "Dune")
    check("mergeBooks: no aliases -> one entry per book", #D.mergeBooks(rows) == 5)
    -- D5 audit: a chapter without alias showed its file code as title in «Più letti»
    local plain = D.mergeBooks(rows)
    local codes = 0
    for _, e in ipairs(plain) do if e.title == "0beee4e85d5bb78e" or e.title == "4a6ca67210e48e24" then codes = codes + 1 end end
    check("mergeBooks: file codes are not shown as titles (empty = «Senza titolo»)", codes == 0)
    check("isCodeTitle: hex codes yes, real titles no",
        D.isCodeTitle("4a6ca67210e48e24") and D.isCodeTitle("0beee4e85d5bb78e.cbz")
        and not D.isCodeTitle("Dune") and not D.isCodeTitle("9f00aa") and not D.isCodeTitle("deadbeefcafe")
        and not D.isCodeTitle(nil))
    -- finished log
    local log = {}
    check("noteStatus: complete -> logged with KOReader's date",
        D.noteStatus(log, "/b/a.epub", { status = "complete", modified = "2026-11-30" }, "A", "2026-12-06")
        and log["/b/a.epub"].date == "2026-11-30" and log["/b/a.epub"].title == "A")
    check("noteStatus: already logged -> unchanged",
        D.noteStatus(log, "/b/a.epub", { status = "complete", modified = "2026-12-01" }, "A", "2026-12-06") == false
        and log["/b/a.epub"].date == "2026-11-30")
    check("noteStatus: no date -> today", D.noteStatus(log, "/b/b.epub", { status = "complete" }, "B", "2026-12-06")
        and log["/b/b.epub"].date == "2026-12-06")
    check("noteStatus: reading again -> out of the log",
        D.noteStatus(log, "/b/b.epub", { status = "reading" }, "B", "2026-12-06") and log["/b/b.epub"] == nil)
    check("noteStatus: not finished, not logged -> nothing", D.noteStatus(log, "/b/c.epub", nil, "C", "x") == false)
    local entries = D.mergeFinished(log, {
        { file = "/b/a.epub", status = "complete", modified = "2026-11-30", title = "A" },
        { file = "/b/h.epub", status = "complete", modified = "2026-02-01", title = "H" },
    })
    check("mergeFinished: log + history, a book once", #entries == 2)
    check("countFinished on merged entries", (D.countFinished(entries, 2026)) == 2)
    local only_log = D.mergeFinished({ ["/gone.epub"] = { date = "2026-05-05", title = "G" } }, {})
    check("mergeFinished: a book out of the history still counts", (D.countFinished(only_log, 2026)) == 1)
    -- Continua a leggere without set-aside books
    local st = { a = "reading", b = "abandoned", c = "complete", d = "new" }
    local cont, rest = D.continueSplit({ "a", "b", "c", "d" }, 3, function(f) return st[f] end)
    check("continueSplit: abandoned, finished and «Da leggere» books stay out", #cont == 1 and cont[1] == "a"
        and #rest == 2 and rest[1] == "b" and rest[2] == "c")
end

print("== Altro › Aggiornamenti: the old list of Nav is gone (4.10.27, review of 4.10.24-25)")
do
    -- the screen is update_center.lua since 4.10.x; Nav.updateItems/showUpdates had no caller
    -- left and kept the «Tascabile: apri Altro › Aggiornamenti» row for Tascabile 0.13
    check("4.10.27: no Nav.updateItems / Nav.showUpdates", Nav.updateItems == nil and Nav.showUpdates == nil)
    local function sandboxed(fn) return setmetatable({}, { __call = function(_, ...) return fn(...) end }) end
    check("guard: callable: function, __call table, plain table, nil", Nav.callable(print) and Nav.callable(sandboxed(print))
        and not Nav.callable({}) and not Nav.callable(nil))
end

print("== Reading charts in colour (4.1.1)")
do
    -- the real widgets module, KOReader classes stubbed for this load (as the Library test)
    local searchers = package.searchers or package.loaders
    local before = {}
    for k in pairs(package.loaded) do before[k] = true end
    table.insert(searchers, function(name)
        if name:match("^ui/") or name:match("^ffi/") then
            return function()
                return setmetatable({ extend = function(_, o) return o or {} end, new = function(_, o) return o or {} end },
                    { __index = function() return function() end end })
            end
        end
        return "no stub for " .. name
    end)
    local W = assert(loadfile(PLUGIN .. "/librimela/standalone/widgets.lua"))()
    table.remove(searchers)
    for k in pairs(package.loaded) do if not before[k] then package.loaded[k] = nil end end
    local scr = require("device").screen
    local saved = scr.isColorEnabled
    scr.isColorEnabled = nil
    check("no colour API: greys", W.colorOn() == false and W.heatColors() == W.HEAT and W.chartColors().today == "#000000")
    scr.isColorEnabled = function() return false end
    check("colour rendering off: greys", W.heatColors() == W.HEAT and W.chartColors() == W.CHART_GREY)
    scr.isColorEnabled = function() return true end
    check("colour rendering on: orange scale", W.colorOn() and W.heatColors() == W.HEAT_COLOR
        and W.chartColors().today == "#C2410C")
    check("colour scale: 5 levels, level 0 stays grey", #W.HEAT_COLOR == #W.HEAT and W.HEAT_COLOR[1] == W.HEAT[1])
    local used = {}
    local bb = { paintRect = function() used[#used + 1] = "grey" end, paintRectRGB32 = function() used[#used + 1] = "rgb" end }
    W.fill(bb, 0, 0, 1, 1, "c")
    scr.isColorEnabled = function() return false end
    W.fill(bb, 0, 0, 1, 1, "c")
    W.fill({ paintRect = function() used[#used + 1] = "old" end }, 0, 0, 1, 1, "c")
    check("fill: RGB32 painter in colour mode, plain one otherwise", used[1] == "rgb" and used[2] == "grey" and used[3] == "old")
    scr.isColorEnabled = saved
    -- review LM-ui M4 (4.10.21): the clock follows KOReader's 12-hour setting, through
    -- datetime.secondsToHour as KOReader's own clocks
    do
        local savedDT, savedG = package.loaded["datetime"], rawget(_G, "G_reader_settings")
        local asked
        package.loaded["datetime"] = { secondsToHour = function(t, twelve) asked = twelve; return twelve and "3:07 PM" or "15:07" end }
        local twelve = true
        rawset(_G, "G_reader_settings", { isTrue = function(_, k) return k == "twelve_hour_clock" and twelve end })
        local c12 = W.statusText()
        twelve = false
        local c24 = W.statusText()
        package.loaded["datetime"] = nil
        local plain = W.statusText()
        package.loaded["datetime"] = savedDT
        rawset(_G, "G_reader_settings", savedG)
        check("M4: 12-hour clock on -> «3:07 PM»", c12 == "3:07 PM", c12)
        check("M4: 12-hour clock off -> «15:07»", c24 == "15:07" and asked == false, c24)
        check("guard: M4: no datetime module -> HH:MM all the same", type(plain) == "string" and plain:match("^%d%d:%d%d$") ~= nil, plain)
    end
end

print("== Top menu footer (D4.10)")
do
    local TMR = require("librimela/touch_menu")
    local W = require("librimela/standalone/widgets")
    local real = W.statusText
    W.statusText = function() return "22:35", "Wi-Fi  ·  80%" end
    local got, reset = nil, 0
    local menu = { time_info = { setText = function(_, t) got = t end },
        device_info = { resetLayout = function() reset = reset + 1 end },
        footer = { resetLayout = function() reset = reset + 1 end } }
    check("footer: same text as the status bar", TMR.statusFooter(menu) and got == "22:35  ·  Wi-Fi  ·  80%", got)
    check("footer: groups measured again", reset == 2)
    W.statusText = function() return "22:35", "" end
    TMR.statusFooter(menu)
    check("footer: only the time when nothing else", got == "22:35", got)
    check("footer: no time_info -> untouched", TMR.statusFooter({}) == false)
    -- 4.1.0: the text must fit the third of the footer KOReader gives it
    W.statusText = function() return "22:35", "Wi-Fi  ·  80%" end
    local narrow = { width = 600, padding = 0, page_num = 2, time_info = {
        setText = function(self, t) got = t; self.w = #t * 10 end,
        getSize = function(self) return { w = self.w } end } }
    TMR.statusFooter(narrow)   -- slot 198 px: full text 240+, short 130+
    check("footer (4.1.0): too wide -> without Wi-Fi", got == "22:35  ·  80%", got)
    narrow.width = 300          -- slot 99 px
    TMR.statusFooter(narrow)
    check("footer (4.1.0): still too wide -> time alone", got == "22:35", got)
    narrow.width = 1400
    TMR.statusFooter(narrow)
    check("footer (4.1.0): room enough -> full text", got == "22:35  ·  Wi-Fi  ·  80%", got)
    narrow.width, narrow.page_num = 600, 1
    TMR.statusFooter(narrow)    -- one page: the empty centre is free too (slot 396 px)
    check("footer (4.1.0): one page -> full text in 600 px", got == "22:35  ·  Wi-Fi  ·  80%", got)
    local sp = ((package.loaded["ui/size"] or {}).span or { horizontal_default = 0 }).horizontal_default
    check("footerSlot: a third minus the span with pages, two thirds with one; nil without width",
        TMR.footerSlot({ width = 1000, padding = 50, page_num = 3 }) == 297 - sp
        and TMR.footerSlot({ width = 1000, padding = 50 }) == 594 - sp and TMR.footerSlot({}) == nil)
    W.statusText = real
end

print("== Library (D4.10): sources, groups, pages, categories, collections")
do
    local Data = require("librimela/standalone/data")
    -- the real widgets module (pure helpers only), KOReader classes stubbed for this load
    local searchers = package.searchers or package.loaders
    local before = {}
    for k in pairs(package.loaded) do before[k] = true end
    table.insert(searchers, function(name)
        if name:match("^ui/") or name:match("^ffi/") then
            return function()
                return setmetatable({ extend = function(_, o) return o or {} end, new = function(_, o) return o or {} end },
                    { __index = function() return function() end end })
            end
        end
        return "no stub for " .. name
    end)
    local W = assert(loadfile(PLUGIN .. "/librimela/standalone/widgets.lua"))()
    table.remove(searchers)
    for k in pairs(package.loaded) do if not before[k] then package.loaded[k] = nil end end
    local names = { "ffi/blitbuffer", "device", "ui/geometry", "ui/gesturerange", "ui/widget/container/inputcontainer",
        "librimela/standalone/widgets" }
    local saved = {}
    for _, n in ipairs(names) do saved[n] = package.loaded[n] end
    package.loaded["ffi/blitbuffer"] = saved["ffi/blitbuffer"] or {}
    package.loaded["device"] = saved["device"] or { screen = {} }
    package.loaded["ui/geometry"] = saved["ui/geometry"] or {}
    package.loaded["ui/gesturerange"] = saved["ui/gesturerange"] or {}
    package.loaded["ui/widget/container/inputcontainer"] = { extend = function(_, t) return t end }
    package.loaded["librimela/standalone/widgets"] = W
    local Lib = assert(loadfile(PLUGIN .. "/librimela/standalone/library.lua"))()
    for _, n in ipairs(names) do package.loaded[n] = saved[n] end

    local function ext(key, title, o)
        o = o or {}
        return { file = "librimela-ext://tascabile/" .. key, ext = { provider = { id = "tascabile", label = "Tascabile" },
            item = { key = key, title = title, source = o.source, new_count = o.new_count, offline = o.offline,
                authors = o.authors } } }
    end
    local items = {
        { file = "/b/dune.epub" }, { file = "/b/messiah.epub" }, { file = "/b/anon.pdf" },
        ext("b1", "Berserk", { source = "MangaDex", new_count = 2 }),
        ext("b2", "berserk", { source = "MangaWorld", offline = false }),
        ext("op", "One Piece", { source = "MangaWorld", authors = "Oda Eiichiro" }),
        ext("x", "Senza fonte"),
    }
    check("sourceOf: the item's source", Data.sourceOf(items[4]) == "MangaDex")
    check("sourceOf: provider label when the item has none", Data.sourceOf(items[7]) == "Tascabile")
    check("sourceOf: files on the device have none", Data.sourceOf(items[1]) == nil)
    check("sources: distinct, sorted", table.concat(Data.sources(items), ",") == "MangaDex,MangaWorld,Tascabile")
    local r = Data.refine(items, { source = "local" })
    check("refine: source local = files only", #r == 3)
    r = Data.refine(items, { source = "MangaWorld" })
    check("refine: one source", #r == 2 and r[1].ext.item.key == "b2" and r[2].ext.item.key == "op")
    r = Data.refine(items, { new_only = true })
    check("refine: only items with new chapters", #r == 1 and r[1].ext.item.key == "b1")
    local hom = Data.homonyms(items)
    check("homonyms: same title from two sources, never merged",
        hom[items[4].file] and hom[items[5].file] and not hom[items[6].file] and not hom[items[1].file])

    local infos = { ["/b/dune.epub"] = { authors = "Frank Herbert, Brian Herbert", series = "Dune" },
        ["/b/messiah.epub"] = { authors = "Frank Herbert", series = " Dune " }, ["/b/anon.pdf"] = {} }
    local function info_of(f) return infos[f] end
    local g = Data.group(items, "author", info_of)
    local labels = {}
    for _, x in ipairs(g) do table.insert(labels, x.label .. "=" .. #x.items) end
    check("group by author: first author, sorted, unknown last",
        table.concat(labels, "|") == "Frank Herbert=2|Oda Eiichiro=1|Autore sconosciuto=4", table.concat(labels, "|"))
    g = Data.group(items, "series", info_of)
    labels = {}
    for _, x in ipairs(g) do table.insert(labels, x.label .. "=" .. #x.items) end
    check("group by series: homonymous series of two sources stay apart",
        table.concat(labels, "|") == "Berserk · MangaDex=1|berserk · MangaWorld=1|Dune=2|One Piece · MangaWorld=1|Senza fonte=1|Senza serie=1",
        table.concat(labels, "|"))
    check("group keeps the order inside a group", g[3].items[1].file == "/b/dune.epub" and g[3].items[2].file == "/b/messiah.epub")
    g = Data.group({ ext("s1", "Berserk"), ext("s2", "Berserk") }, "series")
    check("group by series: two items without a source are never grouped together", #g == 2 and #g[1].items == 1
        and g[1].label == "Berserk" and g[2].label == "Berserk")

    local pages = Data.paginate({ 10, 10, 10, 10 }, 25, { 0, 2, 2, 2 })
    check("paginate: rows with gaps", #pages == 2 and pages[1].last == 2 and pages[2].first == 3 and pages[2].last == 4)
    pages = Data.paginate({ 10, 5, 10, 5, 10 }, 20, {}, { false, true, false, true, false })
    check("paginate: a group title never ends a page", pages[1].last == 1 and pages[2].first == 2 and pages[2].last == 3
        and pages[3].first == 4, pages[1].last .. "/" .. #pages)
    pages = Data.paginate({ 50 }, 20)
    check("paginate: a block taller than the page still gets one", #pages == 1 and pages[1].last == 1)
    check("paginate: nothing -> one empty page", #Data.paginate({}, 20) == 1)

    Settings.save("library_category", nil)
    check("category: automatic for an epub", Data.category("/b/dune.epub") == "books")
    check("category: comic file in a manga folder", Data.category("/Manga/x.cbz", function() return nil end) == "manga")
    check("setCategory: saved", Data.setCategory("/b/dune.epub", "manga") and Data.categoryOverride("/b/dune.epub") == "manga")
    check("category: the user's choice wins", Data.category("/b/dune.epub") == "manga" and Data.kindLabel("/b/dune.epub") == "Manga")
    check("arrange: the choice moves the book to Manga",
        #Data.arrange({ { file = "/b/dune.epub", mtime = 0 } }, "manga", "title", {}) == 1)
    check("setCategory: nil = automatic again", Data.setCategory("/b/dune.epub", nil)
        and Data.categoryOverride("/b/dune.epub") == nil and Settings.read("library_category") == nil)
    check("setCategory: unknown value = automatic", Data.setCategory("/b/x.cbz", "poems") and Data.categoryOverride("/b/x.cbz") == nil)
    check("setCategory: provider items refused", Data.setCategory(items[4].file, "books") == false)
    check("kindLabel: comic file = Fumetto, pdf = PDF",
        Data.kindLabel("/c/x.cbz", function() return false end) == "Fumetto" and Data.kindLabel("/b/a.pdf") == "PDF")
    local ch = Lib.categoryChoices("/b/dune.epub")
    check("category sheet: automatic ticked first", #ch == 4 and ch[1].text:find("✓", 1, true) and ch[3].text == "Manga")
    ch[3].callback()
    check("category sheet: a choice is saved", Data.categoryOverride("/b/dune.epub") == "manga"
        and Lib.categoryChoices("/b/dune.epub")[3].text:find("✓", 1, true))
    Settings.save("library_category", nil)

    local saved_rc = package.loaded["readcollection"]
    local RC = { coll = { favorites = {}, Manga = {} }, writes = 0 }
    function RC:isFileInCollection(f, n) return self.coll[n] and self.coll[n][f] ~= nil end
    function RC:addItemsMultiple(files, colls)
        for f in pairs(files) do for c in pairs(colls) do self.coll[c][f] = { file = f } end end
    end
    function RC:removeItem(f, n) self.coll[n][f] = nil; self.writes = self.writes + 1; return true end
    function RC:write() self.writes = self.writes + 1 end
    package.loaded["readcollection"] = RC
    check("toggleCollection: added and written", Data.toggleCollection("/b/dune.epub", "Manga") == true
        and RC.coll.Manga["/b/dune.epub"] and RC.writes == 1)
    check("toggleCollection: removed", Data.toggleCollection("/b/dune.epub", "Manga") == false and RC.coll.Manga["/b/dune.epub"] == nil)
    check("toggleCollection: unknown collection / provider item -> nothing",
        Data.toggleCollection("/b/dune.epub", "Nope") == nil and Data.toggleCollection(items[4].file, "Manga") == nil)
    check("toggleFavorite uses the same path", Data.toggleFavorite("/b/dune.epub") == true and RC.coll.favorites["/b/dune.epub"])
    local cc = Lib.collectionChoices("/b/dune.epub")
    check("collections sheet: ticked, then KOReader's screen",
        cc[1].text == "✓  Preferiti" and cc[2].text == "Manga" and cc[3].text == "Gestisci le raccolte (KOReader)")
    cc[2].callback()
    check("collections sheet: a tap adds the book", RC.coll.Manga["/b/dune.epub"] ~= nil)
    package.loaded["readcollection"] = saved_rc

    check("list facts: book", W.listMeta({ kind = "Libro", status_label = "In lettura" }) == "Libro · In lettura")
    check("list facts: provider item", W.listMeta({ ext = true, source = "MangaWorld", caption = "1 nuovo · Cap. 3",
        offline = false, kind = "Manga" }) == "MangaWorld · 1 nuovo · Cap. 3 · Solo online")
    check("list facts: downloaded", W.listMeta({ ext = true, caption = "Cap. 3", offline = true }) == "Cap. 3 · Scaricato")
    check("tile caption: source only for homonyms", Lib.tileCaption({ ext = true, source = "MangaDex", caption = "Cap. 9" }, true)
        == "MangaDex · Cap. 9" and Lib.tileCaption({ ext = true, source = "MangaDex", caption = "Cap. 9" }, false) == "Cap. 9")
    local v = Lib.validPrefs({ source = "MangaWorld", group = "series", new_only = true })
    check("prefs: source, grouping and new kept", v.source == "MangaWorld" and v.group == "series" and v.new_only == true)
    v = Lib.validPrefs({ source = "", group = "colour", new_only = "yes" })
    check("prefs: bad values dropped", v.source == nil and v.group == nil and v.new_only == nil)
    local text = Lib.summary({ source = "local", new_only = true })
    check("summary: source and new (S-07: «Libri tuoi», was «Sul dispositivo»)", text == "Libri tuoi · Con capitoli nuovi", text)
    check("prefs: Scaricati kept, summary (4.10.6)", Lib.validPrefs({ device = true }).device == true
        and Lib.validPrefs({ device = "yes" }).device == nil and Lib.summary({ device = true }) == "Capitoli scaricati")
    check("X-5: status filter: «Abbandonati»", Data.STATUS_LABELS.abandoned == "Abbandonati")
end

print("== Home (D4.10): shelves, collections")
do
    local Data = require("librimela/standalone/data")
    local Glue = require("librimela/standalone/glue")
    local names = { "ffi/blitbuffer", "device", "ui/geometry", "ui/gesturerange", "ui/widget/container/inputcontainer",
        "ui/uimanager" }
    local saved = {}
    for _, n in ipairs(names) do saved[n] = package.loaded[n] end
    package.loaded["ffi/blitbuffer"] = saved["ffi/blitbuffer"] or {}
    package.loaded["device"] = saved["device"] or { screen = {} }
    package.loaded["ui/geometry"] = saved["ui/geometry"] or {}
    package.loaded["ui/gesturerange"] = saved["ui/gesturerange"] or {}
    package.loaded["ui/uimanager"] = saved["ui/uimanager"] or {}
    package.loaded["ui/widget/container/inputcontainer"] = { extend = function(_, t) return t end }
    local okH, Home = pcall(function() return assert(loadfile(PLUGIN .. "/librimela/standalone/home.lua"))() end)
    for _, n in ipairs(names) do package.loaded[n] = saved[n] end
    check("home module loads", okH and type(Home) == "table" and Home.pickShelf ~= nil, not okH and tostring(Home) or nil)
    if okH and Home.pickShelf then
        check("pickShelf: the chosen view when it has books", Home.pickShelf("added", { recent = true, added = true }) == "added")
        check("pickShelf: no history -> first view with books", Home.pickShelf("recent", { unread = true, added = true }) == "unread")
        check("pickShelf: nothing -> no shelf", Home.pickShelf("recent", {}) == nil)
    end
    local saved_rc = package.loaded["readcollection"]
    package.loaded["readcollection"] = { coll = { favorites = { a = {}, b = {} }, Manga = {}, Zeta = { c = {} } } }
    check("collectionCount", Data.collectionCount("favorites") == 2 and Data.collectionCount("Manga") == 0
        and Data.collectionCount("nope") == 0)
    package.loaded["readcollection"] = saved_rc
end


print("== ToC and bookmarks (D4.10): colours")
do
    local TMR = require("librimela/touch_menu")
    local Blitbuffer = require("ffi/blitbuffer")
    -- a MenuItem as KOReader's MenuItem:init builds it (menu.lua)
    local function row(opts)
        local number = { text = opts.number or "12" }
        local right = number
        local dots
        if opts.dots then
            dots = { text = "......" }
            right = { dots, { width = 4 }, number }
        end
        local item = { bold = opts.bold, entry = opts.entry or {},
            _underline_container = { { { { "state" }, { "text" }, { right } } } } }
        return item, number, dots
    end
    local it, num, dots = row({ dots = true })
    local p = TMR.itemParts(it)
    check("parts: dots and page number found", p and p.dots == dots and p.number == num)
    local it2, num2 = row({})
    local p2 = TMR.itemParts(it2)
    check("parts: no dots (setting off) -> number only", p2 and p2.dots == nil and p2.number == num2)
    check("parts: unknown tree -> nil (row left as KOReader built it)",
        TMR.itemParts({}) == nil and TMR.itemParts({ _underline_container = { {} } }) == nil
        and TMR.itemParts(nil) == nil)

    check("toc: colours applied", TMR.listItemColors("toc", it))
    check("toc: dot leaders light grey", dots.fgcolor == Blitbuffer.colorFromString(TMR.COLOR.group))
    check("toc: other chapters' page in dark grey", num.fgcolor == Blitbuffer.colorFromString(TMR.COLOR.number))
    local cur, cnum = row({ dots = true, bold = true })
    TMR.listItemColors("toc", cur)
    check("toc: current chapter (bold) keeps black page number", cnum.fgcolor == nil)
    local bm, bnum = row({})
    bnum.fgcolor = "kodim"
    TMR.listItemColors("bookmarks", bm)
    check("bookmarks: KOReader's grey for later pages kept", bnum.fgcolor == "kodim")
    local empty, enum = row({ number = "" })
    TMR.listItemColors("toc", empty)
    check("toc: no number -> nothing to colour", enum.fgcolor == nil)

    -- whole page of rows, only in LibriMela's lists
    local a, an = row({ dots = true })
    local b, bn = row({ dots = true })
    check("restyle: toc page of rows", TMR.restyleListItems({ _lm_list = "toc", item_group = { a, b } }) == 2
        and an.fgcolor ~= nil and bn.fgcolor ~= nil)
    local c, cn = row({})
    check("restyle: other lists untouched",
        TMR.restyleListItems({ _lm_list = "collection", item_group = { c } }) == 0
        and TMR.restyleListItems({ item_group = { c } }) == 0 and cn.fgcolor == nil)

    -- the Menu.updateItems hook
    local Menu = {}
    local calls = 0
    function Menu.init(self) end
    function Menu.updateItems(self) calls = calls + 1; return "updated" end
    local upd = Menu.updateItems
    TMR.install({ updateItems = function() end }, { Menu = Menu })
    local d, dn = row({ dots = true })
    local m = { _lm_list = "toc", item_group = { d } }
    check("updateItems: KOReader's result, then colours", Menu.updateItems(m) == "updated"
        and calls == 1 and dn.fgcolor ~= nil)
    local e, en = row({ dots = true })
    Menu.updateItems({ item_group = { e } })
    check("updateItems: other menus (file browser...) untouched", en.fgcolor == nil)
    Settings.save("menu_restyle", false)
    local f, fn = row({ dots = true })
    Menu.updateItems({ _lm_list = "toc", item_group = { f } })
    check("updateItems: switch off -> KOReader's colours", fn.fgcolor == nil)
    Settings.save("menu_restyle", nil)
    local real = TMR.restyleListItems
    TMR.restyleListItems = function() error("colour boom") end
    check("updateItems: an error is contained", Menu.updateItems({ _lm_list = "toc", item_group = {} }) == "updated")
    TMR.restyleListItems = real
    TMR.uninstall()
    check("uninstall: Menu.updateItems restored", Menu.updateItems == upd)
end

print("== Hook installs: all or nothing (D4.11)")
do
    -- a class whose method can be read but not replaced (another patch, a frozen table)
    local function frozen(name)
        return setmetatable({}, {
            __index = function(_, k) if k == name then return function() return "native" end end end,
            __newindex = function() error("frozen class") end })
    end

    local TMR = require("librimela/touch_menu")
    TMR.uninstall()
    local TM = { updateItems = function() return "tm" end }
    local tm_upd = TM.updateItems
    local Menu = { init = function() end, updateItems = function() end }
    local m_init, m_upd = Menu.init, Menu.updateItems
    local ok = TMR.install(TM, { Menu = Menu, Toc = frozen("onShowToc") })
    check("menus: an error half-way -> not installed", ok == false and not TMR.installed())
    check("menus: methods already hooked put back", TM.updateItems == tm_upd
        and Menu.init == m_init and Menu.updateItems == m_upd)
    check("menus: a later install works", TMR.install(TM, { Menu = Menu }) == true and TM.updateItems ~= tm_upd)
    TMR.uninstall()

    local DL = require("librimela/dialogs")
    DL.uninstall()
    local IW = { init = function() end }
    local iw_init = IW.init
    local okD = DL.install({ IconWidget = IW, windows = { { frozen("init"), "init" } } })
    check("windows: an error half-way -> not installed", okD == false and not DL.installed())
    check("windows: IconWidget.init put back", IW.init == iw_init)
    DL.uninstall()

    local RT = require("librimela/reader_tab")
    RT.uninstall()
    local RM = { setUpdateItemTable = function() end, onShowMenu = function() end,
                 onReadSettings = function() end, onSaveSettings = function() end }
    local saved = {}
    for k, v in pairs(RM) do saved[k] = v end
    local okR = RT.install({}, RM, frozen("updateItems"))
    local same = true
    for k, v in pairs(saved) do if RM[k] ~= v then same = false end end
    check("drawer: an error half-way -> not installed", okR == false and not RT.installed())
    check("drawer: reader menu methods put back", same)

    -- drawer panel failing with no other tab: KOReader draws the menu
    local drawn = false
    local TM3 = { updateItems = function() drawn = true end }
    check("drawer: installs with plain classes", RT.install({}, RM, TM3) == true)
    TM3.updateItems({ item_table = { _lm_reader_tab = true }, tab_item_table = {} })
    check("drawer: panel error and no next tab -> KOReader's drawing", drawn)
    RT.uninstall()
    check("drawer: uninstall restores", TM3.updateItems ~= nil and RM.onShowMenu == saved.onShowMenu)
end

print("== D6.1: settings tab, search field, Aggiornamenti")
do
    check("LM-044: settings tab found after LibriMela's drawer tab",
        Nav.settingsTabIndex({ { _lm_reader_tab = true }, { icon = "appbar.filebrowser" }, { icon = "appbar.settings" } }) == 3)
    check("settings tab: missing / bad input", Nav.settingsTabIndex({ { icon = "x" } }) == nil and Nav.settingsTabIndex(nil) == nil)
    local shown
    local menu = { tab_item_table = { { _lm_reader_tab = true }, { icon = "appbar.settings" } },
        onShowMenu = function(self, idx) shown = idx end }
    check("openKOReaderSettings opens on the gear tab", Nav.openKOReaderSettings({ menu = menu }) and shown == 2)
    check("openKOReaderSettings without a menu", Nav.openKOReaderSettings({}) == false)

    -- L-5 (4.16.0): LibriMela's settings opened from elsewhere, and the rows towards the others
    local lm_item = { text = "LibriMela", librimela_settings = true }
    local tabs = { { icon = "appbar.filebrowser", { text = "x" } }, { icon = "appbar.settings", lm_item, { text = "Rete" } } }
    local pi, pit = Nav.librimelaSettingsPlace(tabs)
    check("L-5: LibriMela's item found in its tab", pi == 2 and pit == lm_item)
    check("L-5: no item / bad input -> nil", Nav.librimelaSettingsPlace({ { { text = "x" } } }) == nil
        and Nav.librimelaSettingsPlace(nil) == nil and Nav.librimelaSettingsPlace({ "x", 3 }) == nil)
    local opened, selected
    local tm = { onMenuSelect = function(_, it) selected = it end }
    local lmenu = { tab_item_table = tabs, onShowMenu = function(self, idx) opened = idx; self.menu_container = { tm } end }
    check("L-5: openLibriMelaSettings: the menu on its tab, then into «LibriMela»",
        Nav.openLibriMelaSettings({ menu = lmenu }) == true and opened == 2 and selected == lm_item)
    opened, selected = nil, nil
    check("L-5: openLibriMelaSettings without the item or a menu: false, nothing opened",
        Nav.openLibriMelaSettings({ menu = { tab_item_table = { { icon = "x" } }, onShowMenu = function() opened = true end } }) == false
        and Nav.openLibriMelaSettings({}) == false and Nav.openLibriMelaSettings(nil) == false and opened == nil)
    local tasc_opened = 0
    local ui = { menu = menu, tascabile = { onTascabileOpenSettings = function() tasc_opened = tasc_opened + 1 end } }
    local rows = Nav.otherSettingsItems(ui)
    check("L-5: rows at the bottom of LibriMela's settings: Tascabile, KOReader",
        #rows == 2 and rows[1].text == "Impostazioni di Tascabile ›" and rows[2].text == "Impostazioni di KOReader ›")
    shown = nil
    rows[1].callback(); rows[2].callback()
    check("L-5: they open Tascabile's settings and KOReader's gear tab", tasc_opened == 1 and shown == 2)
    local only = Nav.otherSettingsItems({ menu = menu })
    check("L-5: without Tascabile only KOReader", #only == 1 and only[1].text == "Impostazioni di KOReader ›"
        and #Nav.otherSettingsItems({ menu = menu, tascabile = {} }) == 1)

    check("P-001: tap on the ✕ end of the field clears", Nav.searchFieldHit(10, 600, 10 + 600 - 20, 112) == "clear")
    check("P-001: tap on the text opens the keyboard", Nav.searchFieldHit(10, 600, 100, 112) == "field"
        and Nav.searchFieldHit(10, 600, nil, 112) == "field")

    local U = require("librimela/standalone/update_center")
    local now = os.time{ year = 2026, month = 12, day = 7, hour = 15, min = 0 }
    check("when: today", U.when(os.time{ year = 2026, month = 12, day = 7, hour = 12, min = 5 }, now) == "oggi 12:05")
    check("when: yesterday", U.when(os.time{ year = 2026, month = 12, day = 6, hour = 21, min = 10 }, now) == "ieri 21:10")
    check("when: older / never", U.when(os.time{ year = 2026, month = 12, day = 3, hour = 9 }, now) == "3 dic 2026"
        and U.when(nil, now) == nil and U.when(0, now) == nil)
    local sub = U.subtitle({ installed = "4.2.0", latest = "4.3.0", state = "available",
        checked = os.time{ year = 2026, month = 12, day = 7, hour = 12, min = 5 } }, now)
    check("subtitle: installed, latest, state, last check", sub == "Installata 4.2.0 · ultima 4.3.0 · Aggiornamento disponibile · controllo oggi 12:05", sub)
    check("subtitle: error shown", U.subtitle({ installed = "4.2.0", state = "error", error = "rete assente" }, now)
        == "Installata 4.2.0 · Controllo non riuscito · rete assente")
    check("subtitle: same latest not repeated", U.subtitle({ installed = "1", latest = "1", state = "current" }, now)
        == "Installata 1 · Aggiornato")
    check("lines: versions, then state and check", #U.lines({ installed = "1", latest = "2", state = "available", checked = now }, now) == 2)
    check("lines: checked before 4.2 (no outcome): no «Mai controllato»",
        U.subtitle({ installed = "1", state = "unknown", checked = now }, now) == "Installata 1 · controllo oggi 15:00")
    check("lines: never checked", U.subtitle({ installed = "1", state = "unknown" }, now) == "Installata 1 · Mai controllato")

    local checked = 0
    local lm = { updateStatus = function() return { installed = "4.2.0", state = "current" } end,
        checkUpdatesNow = function(self, done) checked = checked + 1 if done then done() end end }
    local Sandboxed = setmetatable({}, { __call = function(_, self) return true end }) -- KOReader's HandlerSandbox
    local old_tasc = { onTascabileOpen = Sandboxed }
    package.loaded["tascabile/core/context"] = { VERSION = "0.13.0" }
    local rows = U.components(lm, { tascabile = old_tasc }, { hasOTAUpdates = function() return false end })
    check("rows: LibriMela, Tascabile, KOReader", #rows == 3 and rows[1].id == "librimela" and rows[2].id == "tascabile"
        and rows[3].id == "koreader")
    local done_called = false
    rows[1].action(function() done_called = true end)
    check("LibriMela row: its own updater, then the screen redraws", checked == 1 and done_called)
    check("4.10.25: a Tascabile without the public check (0.13 and older): version shown, no «Apri Tascabile»",
        rows[2].action == nil and rows[2].action_label == nil and rows[2].status.installed == "0.13.0")
    check("KOReader without OTA: no action, a note", rows[3].action == nil and rows[3].status.note ~= nil)
    local tasc_checks = 0
    local new_tasc = { onTascabileOpen = Sandboxed,
        onTascabileCheckUpdates = setmetatable({}, { __call = function() tasc_checks = tasc_checks + 1 return true end }),
        librimelaUpdateStatus = setmetatable({}, { __call = function()
            return { installed = "0.14.0", latest = "0.14.1", state = "available", checked = now } end }) }
    rows = U.components(lm, { tascabile = new_tasc }, { hasOTAUpdates = function() return true end })
    check("Tascabile with the UPDATE contract: its status, its own check", rows[2].status.latest == "0.14.1"
        and rows[2].action_label == "Aggiorna")
    rows[2].action()
    check("... the action is Tascabile's updater (sandboxed method)", tasc_checks == 1)
    -- 4.14.7: installed, KOReader not restarted: «Riavvia», never «Aggiorna» again
    local restarted = 0
    local UIMr = require("ui/uimanager")
    local o_restart = UIMr.restartKOReader
    UIMr.restartKOReader = function() restarted = restarted + 1 end
    local pending_tasc = { onTascabileOpen = Sandboxed, onTascabileCheckUpdates = new_tasc.onTascabileCheckUpdates,
        librimelaUpdateStatus = setmetatable({}, { __call = function()
            return { installed = "0.44.3", latest = "0.44.4", state = "restart", checked = now } end }) }
    local lm_pending = { updateStatus = function() return { installed = "4.14.6", latest = "4.14.7", state = "restart" } end,
        checkUpdatesNow = function() checked = checked + 100 end }
    local prow = U.components(lm_pending, { tascabile = pending_tasc }, nil)
    check("4.14.7: LibriMela installed, not restarted: «Riavvia», the line says so",
        prow[1].action_label == "Riavvia" and U.subtitle(prow[1].status, now):find("Da riavviare", 1, true) ~= nil)
    check("4.14.7: Tascabile installed, not restarted: «Riavvia»", prow[2].action_label == "Riavvia")
    local c0, t0 = checked, tasc_checks
    prow[1].action(); prow[2].action()
    check("4.14.7: «Riavvia» restarts KOReader, nothing installed again",
        restarted == 2 and checked == c0 and tasc_checks == t0, restarted)
    local old_note = { onTascabileOpen = Sandboxed, onTascabileCheckUpdates = new_tasc.onTascabileCheckUpdates,
        librimelaUpdateStatus = setmetatable({}, { __call = function()
            return { installed = "0.44.2", latest = "0.44.3", state = "available",
                note = "Installata la 0.44.3: riavvia KOReader" } end }) }
    prow = U.components(nil, { tascabile = old_note }, nil)
    check("4.14.7: Tascabile 0.44.3 and older (its note): «Riavvia» too", prow[1].action_label == "Riavvia")
    -- 4.15.0 (code review of 4.14.8): a device that can restart goes through KOReader's
    -- «Restart» event (an open book is closed and saved first), with the bare restart only
    -- as a late fallback
    do
        local UC = require("librimela/standalone/update_center")
        local Dev = require("device")
        local o_can, o_bc, o_si = Dev.canRestart, UIMr.broadcastEvent, UIMr.scheduleIn
        local events, scheduled = {}, {}
        Dev.canRestart = function() return true end
        UIMr.broadcastEvent = function(_, ev) events[#events + 1] = ev and (ev.name or ev.handler) or "?" end
        UIMr.scheduleIn = function(_, secs, fn) scheduled[#scheduled + 1] = { secs, fn } end
        local r0 = restarted
        UC.restart()
        check("4.15.0: «Riavvia» sends KOReader's Restart event, not the bare restart",
            #events == 1 and events[1] == "Restart" and restarted == r0, events[1])
        check("4.15.0: ... the bare restart only as a fallback a few seconds later",
            #scheduled == 1 and scheduled[1][1] == UC.RESTART_FALLBACK)
        scheduled[1][2]()
        check("4.15.0: ... the fallback restarts if nobody handled the event", restarted == r0 + 1)
        Dev.canRestart = function() return false end
        UC.restart()
        check("4.15.0: a device that cannot restart keeps the old path", #events == 1 and restarted == r0 + 2)
        Dev.canRestart, UIMr.broadcastEvent, UIMr.scheduleIn = o_can, o_bc, o_si
    end
    UIMr.restartKOReader = o_restart
    check("KOReader with OTA: action through KOReader's manager", rows[3].action ~= nil)
    local bad = { onTascabileCheckUpdates = Sandboxed,
        librimelaUpdateStatus = setmetatable({}, { __call = function() error("boom") end }) }
    rows = U.components(nil, { tascabile = bad }, nil)
    check("Tascabile status failing: error state, LibriMela keeps going", #rows == 2 and rows[1].status.state == "error")
    check("no Tascabile: no row", #U.components(lm, {}, nil) == 2)
    package.loaded["tascabile/core/context"] = nil
end
print("== Content Provider API 1.1: actions, status, storage")
do
    local R = require("librimela/content/registry")
    local Data = require("librimela/standalone/data")
    local Nav = require("librimela/standalone/nav")
    R._reset()
    check("MINOR 2 (4.10.10: updated_time)", R.MINOR >= 2 and R.API_VERSION == 1)
    check("refused: run not a function", R.register({ id = "x", items = function() return {} end,
        open = function() end, run = 1 }) == nil)
    -- 4.10.25 (D89): a 1.0 provider still registers, its { text, callback } rows are not shown
    local old = { id = "old", items = function() return { { key = "a", title = "A", unread = true, offline = false } } end,
        open = function() end,
        actions = function() return { { text = "Fai", callback = function() end } } end }
    check("guard: 1.0 provider still registers", R.register(old) == true)
    local acts = R.itemActions(old, "a", "library")
    check("4.10.25: 1.0 rows are not shown, only «Apri»", #acts == 1 and acts[1].id == "open")
    local res
    check("1.0 unread/offline map to status and storage", R.itemStatus({ unread = true }) == "unread"
        and R.storage({ offline = false }) == "online" and R.storage({ offline = true }) == "downloaded"
        and R.storage({}) == nil and R.isOffline({}) == nil)
    local bare = { id = "bare", items = function() return {} end, open = function() end }
    R.register(bare)
    local b = R.itemActions(bare, "k", "home")
    check("no actions at all: Apri", #b == 1 and b[1].id == "open" and b[1].text == "Apri")
    local opened
    bare.open = function(key, ctx) opened = key .. "@" .. ctx.origin end
    R.run(bare, "k", b[1], "home", function(r) res = r end)
    check("Apri without run(): provider open()", opened == "k@home" and res.ok == true)
    check("capabilities: open always; 4.10.25: actions() no longer gives a menu", R.capabilities(bare).open
        and not R.capabilities(bare).menu and not R.capabilities(old).menu)
    -- 1.1 provider
    local runs, later = {}, nil
    local items = {
        { key = "s1", title = "Serie", kind = "manga", status = "finished", progress = 0.5, storage = "cache", favorite = true },
        { key = "s2", title = "Altra", status = "bogus", unread = true, progress = 7, storage = "nowhere", offline = true },
    }
    local new = { id = "new", label = "Nuovo", items = function() return items end, open = function() end,
        capabilities = { "favorite", "download", library_remove = true },
        item_actions = function(key)
            return {
                { id = "library_remove" }, { id = "favorite" }, { id = "resume", text = "Riprendi · Cap. 3" },
                { id = "x_custom" }, { id = "x_report", text = "Segnala" }, { id = "download", enabled = false },
                { id = "favorite" }, "junk",
            }
        end,
        run = function(key, id, ctx, done)
            table.insert(runs, key .. ":" .. id .. "@" .. tostring(ctx.origin))
            if id == "favorite" then return { ok = true, changed = true, message = "Aggiunto ai preferiti" } end
            if id == "x_report" then error("rete assente") end
            if id == "resume" then later = done; return nil end
            if id == "library_remove" then done({ ok = false, error = "occupato" }); done({ ok = true }) end
        end }
    check("1.1 provider registers", R.register(new) == true)
    local caps = R.capabilities(new)
    check("capabilities: list and set forms", caps.favorite and caps.download and caps.library_remove and caps.open)
    new.capabilities = function() error("x") end
    check("capabilities: failing function, still open", R.capabilities(new).open and not R.capabilities(new).favorite)
    acts = R.itemActions(new, "s1", "library")
    local ids = {}
    for _, a in ipairs(acts) do table.insert(ids, a.id) end
    check("declared actions: LibriMela's order, custom after, destructive last, no dupes/disabled/junk/textless",
        table.concat(ids, ",") == "resume,favorite,x_report,library_remove", table.concat(ids, ","))
    check("standard text and icon, provider text wins", acts[2].text == "Aggiungi ai preferiti" and acts[2].icon == "bookmark"
        and acts[1].text == "Riprendi · Cap. 3")
    check("destructive action asks for confirmation", acts[4].destructive and type(acts[4].confirm) == "table"
        and not acts[2].confirm)
    -- 12/12/2026 (skill koreader-data-integrity §8): «Togli dalla Libreria» keeps progress
    -- and chapters; declared destructive = false it asks nothing (only deleting files asks)
    do
        local ia = new.item_actions
        new.item_actions = function() return { { id = "library_remove", destructive = false } } end
        local la = R.itemActions(new, "s1", "library")
        new.item_actions = ia
        check("library_remove declared destructive = false: no confirmation from LibriMela",
            la[1] and la[1].id == "library_remove" and la[1].destructive == false and la[1].confirm == nil)
    end
    local heard = 0
    local off = R.onChange(function(id) if id == "new" then heard = heard + 1 end end)
    R.run(new, "s1", acts[2], "library", function(r) res = r end)
    check("sync result table, changed -> cache dropped and screens told", res.ok and res.message == "Aggiunto ai preferiti"
        and heard == 1)
    R.run(new, "s1", acts[3], "search", function(r) res = r end)
    check("provider error -> ok=false with the reason, no crash", res.ok == false and tostring(res.error):find("rete assente"))
    check("error text without file:line", R.errorText("plugins/x.koplugin/main.lua:53: rete assente") == "rete assente"
        and R.errorText("occupato") == "occupato" and R.errorText(nil) == "")
    res = nil
    R.run(new, "s1", acts[1], "home", function(r) res = r end)
    check("async: nothing until the provider calls back", res == nil and later ~= nil)
    later({ changed = false })
    check("async: callback result, ok inferred", res and res.ok == true)
    local n = 0
    R.run(new, "s1", acts[4], "library", function(r) n = n + 1; res = r end)
    check("done is called once (first result wins)", n == 1 and res.ok == false and res.error == "occupato")
    check("ctx.origin passed to run", runs[1] == "s1:favorite@library" and runs[3] == "s1:resume@home")
    -- 4.10.14 (T-04 «Segna tutto come letto»): after an action with changed = true the
    -- Libreria reads the provider's new caption and status, not the cached ones
    local fp1 = Data.extPath("new", "s1")
    R.items("new")
    local was = items[1]
    items[1] = { key = "s1", title = "Serie", kind = "manga", status = "finished", progress = 1, storage = "cache",
        favorite = true, caption = "Cap. 12 · letto" }
    check("provider caption cached until changed", Data.bookInfo(fp1).caption == was.caption)
    R.run(new, "s1", acts[2], "library", function(r) res = r end)
    local bi = Data.bookInfo(fp1)
    check("after the action: the provider's new caption and status", bi.caption == "Cap. 12 · letto"
        and bi.percent == 1, tostring(bi.caption))
    items[1] = was
    R.changed("new")
    off()
    -- status / storage / progress
    check("status: provider word, else unread", R.itemStatus(items[1]) == "finished" and R.itemStatus(items[2]) == "unread")
    check("progress: 0..1 only", R.progress(items[1]) == 0.5 and R.progress(items[2]) == nil)
    check("storage: valid word, else offline flag", R.storage(items[1]) == "cache" and R.storage(items[2]) == "downloaded"
        and R.isOffline(items[1]) == true and R.isOffline({ storage = "online" }) == false)
    check("uid: provider:key", R.uid(new, "s1") == "new:s1" and R.uid("x", 3) == "x:3")
    local p1 = Data.extPath("new", "s1")
    local info = Data.bookInfo(p1)
    check("Data: finished -> Terminati, progress shown, storage label", Data.status(p1) == "complete"
        and info.percent == 0.5 and info.storage == "cache" and info.storage_label == "In cache" and info.favorite == true)
    local row_ok = true
    for k in pairs(Data.STATUS_LABELS) do if k ~= "any" and not Data.STATUS_ROW[k] then row_ok = false end end
    check("row status labels: one per status, singular (X-5: «Completato»)", row_ok and Data.STATUS_ROW.complete == "Completato")
    check("Data: abandoned -> abandoned", Data.extStatus({ status = "abandoned" }) == "abandoned"
        and Data.extStatus({}) == "reading" and Data.extStatus({ unread = true }) == "new")
    local lib = { { file = p1, ext = { provider = new, item = items[1] } },
        { file = Data.extPath("new", "s3"), ext = { provider = new, item = { key = "s3", title = "On", storage = "online" } } } }
    check("Solo offline: storage decides (cache counts, online not)", #Data.refine(lib, { offline_only = true }) == 1)
    -- 4.10.6 (LM-055/LM-014): "saved" = in the provider's library without files
    check("saved is not offline", R.isOffline({ storage = "saved" }) == false
        and R.isOffline({ storage = "imported" }) == true and R.isOffline({ storage = "cache" }) == true)
    check("onDevice: downloaded and imported only", R.onDevice({ storage = "downloaded" }) == true
        and R.onDevice({ storage = "imported" }) == true and R.onDevice({ storage = "cache" }) == false
        and R.onDevice({ storage = "saved" }) == false and R.onDevice({ offline = true }) == true and R.onDevice({}) == nil)
    local lib2 = {
        { file = "/b/dune.epub" },
        { file = Data.extPath("new", "d"), ext = { provider = new, item = { key = "d", title = "D", storage = "downloaded" } } },
        { file = Data.extPath("new", "i"), ext = { provider = new, item = { key = "i", title = "I", storage = "imported", favorite = true } } },
        { file = Data.extPath("new", "c"), ext = { provider = new, item = { key = "c", title = "C", storage = "cache" } } },
        { file = Data.extPath("new", "s"), ext = { provider = new, item = { key = "s", title = "S", storage = "saved", favorite = true } } },
        { file = Data.extPath("new", "o"), ext = { provider = new, item = { key = "o", title = "O", storage = "online" } } } }
    local function keys(t) local o = {} for _, e in ipairs(t) do table.insert(o, e.ext and e.ext.item.key or "book") end return table.concat(o, ",") end
    check("Scaricati: books on the device + downloaded/imported series", keys(Data.refine(lib2, { device_only = true })) == "book,d,i",
        keys(Data.refine(lib2, { device_only = true })))
    check("Solo offline: saved and online hidden, cache kept", keys(Data.refine(lib2, { offline_only = true })) == "book,d,i,c")
    local in_fav = function(f, c) return f == "/b/dune.epub" and c == "favorites" end
    check("Preferiti: KOReader favourites + provider favourites", keys(Data.refine(lib2, { collection = "favorites",
        in_collection = in_fav })) == "book,i,s")
    check("other collection: provider series hidden", keys(Data.refine(lib2, { collection = "x", in_collection = in_fav })) == "")
    -- feedback
    check("feedback: error with reason", Nav.actionFeedback({ text = "Scarica…" }, { ok = false, error = "rete" })
        == "Scarica non riuscita: rete")
    check("feedback: success silent unless the provider speaks", Nav.actionFeedback({ text = "A" }, { ok = true }) == nil
        and Nav.actionFeedback({ text = "A" }, { ok = true, message = "Fatto" }) == "Fatto")
    for _, scr in ipairs({ "home", "library" }) do -- both screens must hear the registry (Library did not before 4.3.0)
        local f = io.open(PLUGIN_DIR .. "/librimela/standalone/" .. scr .. ".lua", "r")
        local src = f and f:read("*a") or ""
        if f then f:close() end
        local open_body = src:match("\nfunction %a+%.open%(.-\nend\n") or ""
        check(scr .. ": open() listens to provider changes", open_body:find(":listen%(%)") ~= nil)
    end
    check("confirm text: default question with the title", Nav.confirmText({ text = "Togli dalla libreria", confirm = {} },
        { title = "Serie" }) == "Togli dalla libreria?\n\nSerie")
    check("confirm text: provider title and text", Nav.confirmText({ text = "X", confirm = { title = "T", text = "Sicuro?" } },
        { title = "S" }) == "T\n\nSicuro?")
    R._reset()
end
print("== Libreria vuota senza percorso grezzo (LM-026)")
do
    check("folder name: last part, trailing slash ignored", Data.folderName("/mnt/us/documents/") == "documents"
        and Data.folderName("/home/utente/Books") == "Books" and Data.folderName("") == nil and Data.folderName(nil) == nil)
    local e = Data.emptyLibraryText(false, nil, "/mnt/us/documents")
    check("empty library: title and the folder's name, never the path", e.title == "La Libreria è vuota"
        and e.text:find("«documents»", 1, true) ~= nil and not e.text:find("/mnt", 1, true))
    check("no home folder: says where to choose it", Data.emptyLibraryText(false, nil, nil).title == "Cartella dei libri non impostata")
    check("search and filters: their own words", Data.emptyLibraryText(true, "dune", "/x").text:find("«dune»", 1, true) ~= nil
        and Data.emptyLibraryText(true, nil, "/x").title == "Nessun libro con questi filtri")
end
print("== Più letti e Finiti (LM-114/115/116)")
do
    local BM = require("librimela/standalone/booklist_model")
    local now = os.time{ year = 2026, month = 12, day = 7, hour = 15, min = 30 }
    local wk = os.date("*t", BM.periodStart("week", now))
    check("period week: 7 days with today, from midnight", wk.day == 1 and wk.month == 12 and wk.hour == 0 and wk.min == 0)
    local mo = os.date("*t", BM.periodStart("month", now))
    check("period month: the 1st of this month (as the Lettura total)", mo.day == 1 and mo.month == 12 and mo.hour == 0)
    local yr = os.date("*t", BM.periodStart("year", now))
    check("period year: 1 January", yr.year == 2026 and yr.month == 1 and yr.day == 1 and yr.hour == 0)
    check("period all: 0", BM.periodStart("all", now) == 0)
    check("valid mode / period: unknown -> defaults", BM.validMode("x") == "top" and BM.validMode("finished") == "finished"
        and BM.validPeriod("x") == "month" and BM.validPeriod("week") == "week")
    local fmt = function(s) return math.floor(s / 60) .. " min" end
    check("top line: time and pages", BM.topLine({ secs = 600, pages = 12 }, fmt) == "10 min · 12 pagine"
        and BM.topLine({ secs = 60, pages = 1 }, fmt) == "1 min · 1 pagina" and BM.topLine({ secs = 0 }, fmt) == "0 min"
        and BM.topLine({ secs = 12, pages = 2 }, fmt) == "meno di 1 min · 2 pagine")
    check("finished label: day and month", BM.finishedLabel("2026-12-05") == "Completato il 5 dicembre"
        and BM.finishedLabel("2026-01-31T10:00") == "Completato il 31 gennaio" and BM.finishedLabel("ieri") == nil
        and BM.finishedLabel(nil) == nil and BM.finishedLabel("2026-13-01") == nil)
    local entries = {
        { file = "/b/a.epub", status = "complete", modified = "2026-03-02", title = "A" },
        { file = "/b/b.epub", status = "complete", modified = "2026-11-30", title = "B" },
        { file = "/b/c.epub", status = "complete", modified = "2025-06-01", title = "C" },
        { file = "/b/d.epub", status = "reading", modified = "2026-12-01", title = "D" },
        { file = "/b/e.epub", status = "complete", modified = "2026-11-30", title = "Alfa" },
        { file = "/b/f.epub", status = "complete", modified = "2022-01-01", title = "F" },
        { file = "/b/g.epub", status = "complete", title = "G" },
    }
    local l = BM.finishedList(entries, 2026)
    check("finished list: only that year and complete, the last finished first, same day by title",
        #l == 3 and l[1].title == "Alfa" and l[2].title == "B" and l[3].title == "A")
    check("finished list: other year", #BM.finishedList(entries, 2025) == 1 and #BM.finishedList(nil, 2026) == 0)
    local ys = BM.finishedYears(entries, 2026, 4)
    check("finished years: newest first, with the current one", #ys == 3 and ys[1] == 2026 and ys[2] == 2025 and ys[3] == 2022)
    check("finished years: current year even without books", BM.finishedYears({}, 2027)[1] == 2027)
    check("finished years: at most max", #BM.finishedYears(entries, 2027, 2) == 2)
    check("pages: per page and count", BM.perPage(700, 70) == 10 and BM.perPage(50, 70) == 1 and BM.perPage(100, 0) == 1
        and BM.pageCount(0, 10) == 1 and BM.pageCount(10, 10) == 1 and BM.pageCount(11, 10) == 2)
    local list = {}
    for i = 1, 23 do list[i] = { n = i } end
    local s3 = BM.slice(list, 10, 3)
    check("slice: last page with the ranks", #s3 == 3 and s3[1].rank == 21 and s3[1].item.n == 21 and s3[3].rank == 23)
    check("titles and counts", BM.title("top") == "Più letti" and BM.title("finished", 2026) == "Completati nel 2026"
        and BM.countLabel(0) == "Nessun libro" and BM.countLabel(1) == "1 libro" and BM.countLabel(4) == "4 libri")
    -- the file of a statistics entry (LM-114: tap opens the book)
    local merged = Data.mergeBooks({
        { id = 1, md5 = "c1", title = "x1", secs = 100 }, { id = 2, md5 = "c2", title = "x2", secs = 50 },
        { id = 3, md5 = "dd", title = "Dune", secs = 10 } }, {
        c1 = { key = "t\nBerserk\nM", title = "Berserk", source = "M" },
        c2 = { key = "t\nBerserk\nM", title = "Berserk", source = "M" } })
    check("mergeBooks: md5 of every merged row", #merged == 2 and #merged[1].md5s == 2 and merged[2].md5s[1] == "dd")
    local files = { c1 = { file = "/t/c1.cbz", rank = 5 }, c2 = { file = "/t/c2.cbz", rank = 2 }, dd = { file = "/b/dune.epub", rank = 9 } }
    check("entry file: a series opens its most recent chapter", Data.entryFile(merged[1], files) == "/t/c2.cbz")
    check("entry file: a book its file; unknown -> nil", Data.entryFile(merged[2], files) == "/b/dune.epub"
        and Data.entryFile(merged[2], {}) == nil and Data.entryFile(nil, files) == nil)
    -- LM-116: aliases kept after the chapters leave the history
    local stored = { old = { key = "t\nBerserk\nM", title = "Berserk", source = "M" } }
    local m1, ch1 = Data.mergeAliases(stored, {})
    check("aliases: stored ones stay, nothing new -> unchanged", m1.old ~= nil and ch1 == false)
    local m2, ch2 = Data.mergeAliases(stored, { new = { key = "t\nOne Piece\nM", title = "One Piece", source = "M" } })
    check("aliases: a new chapter is added", ch2 == true and m2.old ~= nil and m2.new.title == "One Piece")
    local _, ch3 = Data.mergeAliases(m2, { new = { key = "t\nOne Piece\nM", title = "One Piece", source = "M" } })
    check("aliases: the same again -> unchanged (no write)", ch3 == false)
    local m4 = Data.mergeAliases({ bad = "x", ok = { key = "k", title = "T" } }, nil)
    check("aliases: malformed stored entries dropped", m4.bad == nil and m4.ok ~= nil)
    -- review LM-core M9 (4.10.18): an alias whose book left the statistics goes away
    do
        local st = { gone = { key = "t\nX\nM", title = "X" }, kept = { key = "t\nY\nM", title = "Y" },
            hist = { key = "t\nZ\nM", title = "Z" } }
        local loaded_t = { loaded = { t = true }, history = {} }
        local m, ch = Data.mergeAliases(st, { hist = { key = "t\nZ\nM", title = "Z" } }, { kept = true }, loaded_t)
        check("M9: an md5 no longer in the statistics is dropped (and the file rewritten)",
            ch == true and m.gone == nil and m.kept ~= nil and m.hist ~= nil)
        local m2, ch2 = Data.mergeAliases(st, {}, nil, loaded_t)
        check("guard: M9: statistics not readable -> nothing dropped", ch2 == false and m2.gone ~= nil)
        local _, ch3 = Data.mergeAliases({ kept = st.kept }, {}, { kept = true }, loaded_t)
        check("guard: M9: nothing to drop -> unchanged (no write)", ch3 == false)
        -- review of block A, problem 3 (4.10.20): with Tascabile off nothing is found in
        -- the history, so no alias may go; and never one whose chapter is still in the history
        local st2 = { gone = { key = "t\nX\nM", title = "X", file = "/ch/x.cbz" },
            inhist = { key = "t\nW\nM", title = "W", file = "/ch/w.cbz" } }
        local m5, ch5 = Data.mergeAliases(st2, {}, {}, { loaded = {}, history = {} })
        check("M9 (4.10.20): the provider is not loaded -> nothing dropped", ch5 == false and m5.gone ~= nil and m5.inhist ~= nil)
        local m6, ch6 = Data.mergeAliases(st2, {}, {}, nil)
        check("M9 (4.10.20): no keep information -> nothing dropped", ch6 == false and m6.gone ~= nil)
        local m7, ch7 = Data.mergeAliases(st2, {}, {}, { loaded = { t = true }, history = { ["/ch/w.cbz"] = true } })
        check("M9 (4.10.20): provider loaded, out of the statistics, still in the history -> kept; the other dropped",
            ch7 == true and m7.inhist ~= nil and m7.gone == nil)
        -- statsMd5s on the shapes of lua-ljsqlite3's conn:exec: columns of rows, nil when
        -- the table is empty, an error when the query fails
        local q
        local k1 = Data._statsMd5s({ exec = function(_, sql) q = sql; return { { "aa", "bb" }, md5 = { "aa", "bb" } } end })
        check("guard: statsMd5s: one SELECT md5 FROM book, the md5s as a set", q == "SELECT md5 FROM book;"
            and k1 and k1.aa and k1.bb and k1.cc == nil)
        local k2 = Data._statsMd5s({ exec = function() return nil end })
        check("guard: statsMd5s: empty book table -> empty set (the statistics were reset)", type(k2) == "table" and next(k2) == nil)
        check("guard: statsMd5s: query fails (busy, no table) -> nil, nothing dropped",
            Data._statsMd5s({ exec = function() error("database is locked") end }) == nil and Data._statsMd5s(nil) == nil)
        local src = io.open(PLUGIN_DIR .. "/librimela/standalone/data.lua"):read("*a")
        local n = 0
        for a in src:gmatch("Data%.statsAliases%((%w+), conn%)") do
            if a == "nil" or a == "true" then n = n + 1 end -- calls, not the definition
        end
        check("M9: the three statistics readers pass their connection", n == 3, n)
    end
    -- sources: Lettura opens the lists, the screen is routed and comes back after a book
    local function read(p) local f = io.open(PLUGIN_DIR .. "/" .. p, "r"); local s = f and f:read("*a") or ""; if f then f:close() end; return s end
    local ins = read("librimela/standalone/insights.lua")
    check("Lettura: month, year, finished and the 7-day list open the lists",
        ins:find('openList("top", "month")', 1, true) and ins:find('openList("top", "year")', 1, true)
        and ins:find('openList("finished")', 1, true) and ins:find('openList("top", "week")', 1, true))
    check("glue: booklist is a screen", read("librimela/standalone/glue.lua"):find('booklist = "librimela/standalone/booklist"', 1, true) ~= nil)
    local bl = read("librimela/standalone/booklist.lua")
    check("booklist: back to it after a book, back key to Lettura",
        bl:find('Router.markReturn("booklist")', 1, true) and bl:find('openBook(fp, self, "booklist")', 1, true)
        and bl:find('openScreen(self.plugin, "insights")', 1, true))
    -- found in the emulator: a method BookList:open(fp) was overwritten by the screen's
    -- BookList.open(plugin), so a tap on a row opened the list again instead of the book
    for _, scr in ipairs({ "booklist", "history", "insights", "library", "home" }) do
        local src = read("librimela/standalone/" .. scr .. ".lua")
        check(scr .. ": no method named open next to the screen's open()",
            not src:find("\nfunction %a+:open%(") or not src:find("\nfunction %a+%.open%("))
    end
    check("statistics stay read only (no write to statistics.sqlite3)",
        not read("librimela/standalone/data.lua"):find("INSERT", 1, true) and not read("librimela/standalone/data.lua"):find("UPDATE ", 1, true))
end
print("== Colore spento: schermata ridisegnata subito (LM-111)")
do
    local saved = Glue._current
    local fake = { _shown = true, n = 0 }
    function fake:refresh() self.n = self.n + 1 end
    Glue._current = fake
    check("colour change: the screen shown is rebuilt", Glue.refreshCurrent() == true and fake.n == 1)
    fake._shown = false
    check("colour change: a closed screen is left alone", Glue.refreshCurrent() == false and fake.n == 1)
    Glue._current = { _shown = true, refresh = function() error("boom") end }
    check("colour change: an error in refresh is contained", Glue.refreshCurrent() == false)
    Glue._current = nil
    check("colour change: no screen -> nothing", Glue.refreshCurrent() == false)
    Glue._current = saved
    local f = io.open(PLUGIN_DIR .. "/main.lua", "r"); local src = f and f:read("*a") or ""; if f then f:close() end
    local body = src:match("function LibriMela:onColorRenderingUpdate%(%).-\nend\n") or ""
    check("main: ColorRenderingUpdate (KOReader's colour switch) rebuilds the screen",
        body:find("refreshCurrent", 1, true) ~= nil and body:find("nextTick", 1, true) ~= nil)
    -- covers in greys with colour rendering off (ImageWidget paints RGB as it is)
    local FakeBB = { TYPE_BB8 = "bb8", TYPE_BBRGB32 = "rgb32", TYPE_BBRGB24 = "rgb24" }
    local function bbOf(t, w, h)
        local b = { t = t, w = w or 4, h = h or 6 }
        function b:getType() return self.t end
        function b:getWidth() return self.w end
        function b:getHeight() return self.h end
        function b:free() self.freed = true end
        function b:blitFrom(src, x, y, sx, sy, w, h)
            if src.fail then error("blit") end
            self.from = { src = src, x = x, y = y, w = w, h = h }
        end
        return b
    end
    FakeBB.new = function(w, h, t) return bbOf(t, w, h) end
    local rgb = bbOf("rgb32", 10, 15)
    local g = Data.grayCover(rgb, false, FakeBB)
    check("grey cover: colour off -> 8-bit grey copy, colour one freed",
        g ~= rgb and g.t == "bb8" and g.w == 10 and g.h == 15 and g.from.src == rgb and g.from.w == 10 and rgb.freed)
    local rgb2 = bbOf("rgb24")
    check("grey cover: colour on -> unchanged", Data.grayCover(rgb2, true, FakeBB) == rgb2 and not rgb2.freed)
    local gray = bbOf("bb8")
    check("grey cover: already grey -> unchanged", Data.grayCover(gray, false, FakeBB) == gray and not gray.freed)
    check("grey cover: no cover -> nil", Data.grayCover(nil, false, FakeBB) == nil)
    local bad = bbOf("rgb32"); bad.fail = true
    check("grey cover: a failed copy keeps the colour cover", Data.grayCover(bad, false, FakeBB) == bad and not bad.freed)
    local f2 = io.open(PLUGIN_DIR .. "/librimela/reader_tab.lua", "r"); local rts = f2 and f2:read("*a") or ""; if f2 then f2:close() end
    check("drawer cover: cached per colour state, provider cover greyed too",
        rts:find("cache.color == color", 1, true) ~= nil and rts:find("Data.grayCover(Data.imageFile(", 1, true) ~= nil)
end
print("== Titoli lunghi delle liste di KOReader su due righe (LM-129)")
do
    local TMR = require("librimela/touch_menu")
    local m = { title = "Premi a lungo sul nome della cartella per sceglierla" }
    check("long title: wraps (TitleBar's title_multilines)", TMR.prepareTitle(m) == true and m.title_multilines == true)
    local chosen = { title = "T", title_multilines = false }
    check("caller's choice kept (multilines false)", TMR.prepareTitle(chosen) == false and chosen.title_multilines == false)
    check("shrink to fit / own title bar / no title: unchanged",
        TMR.prepareTitle({ title = "T", title_shrink_font_to_fit = true }) == false
        and TMR.prepareTitle({ title = "T", custom_title_bar = {} }) == false
        and TMR.prepareTitle({}) == false and TMR.prepareTitle({ title = "" }) == false and TMR.prepareTitle(nil) == false)
    local inherited = setmetatable({ title = "T" }, { __index = { title_multilines = false } })
    check("class default (not the caller's) -> wraps", TMR.prepareTitle(inherited) == true and rawget(inherited, "title_multilines") == true)
    local f = io.open(PLUGIN_DIR .. "/librimela/touch_menu.lua", "r"); local src = f and f:read("*a") or ""; if f then f:close() end
    check("Menu.init hook: titles prepared only with the restyle on, errors contained",
        src:find("if TMR.enabled() then pcall(TMR.prepareTitle, self) end", 1, true) ~= nil)
end
print("== Librerie grandi (Fase E, 4.9)")
do
    local items, n = {}, 400
    local seed = 7
    local function rnd(m) seed = (seed * 1103515245 + 12345) % 2147483648; return seed % m end
    for i = 1, n do
        items[i] = { file = ("/b/%s/Libro %06d %s.epub"):format(rnd(2) == 0 and "A" or "b", i * 97 + rnd(90), string.char(65 + rnd(26))),
            mtime = rnd(20) }
    end
    local tk = Data.titleKeys(items)
    local ok_keys = true
    for _, it in ipairs(items) do ok_keys = ok_keys and tk[it] == Data.fileTitle(it.file):lower() end
    check("title keys: one lower-case title per item", ok_keys and Data.titleKeys(nil) ~= nil)
    local function same(a, b)
        if #a ~= #b then return false end
        for k = 1, #a do if a[k] ~= b[k] then return false end end
        return true
    end
    local function old(cmp) local c = {}; for k, it in ipairs(items) do c[k] = it end; table.sort(c, cmp); return c end
    local function t(x) return Data.fileTitle(x.file):lower() end
    local function byAdded(a, b) if a.mtime ~= b.mtime then return a.mtime > b.mtime end; return t(a) < t(b) end
    check("title order unchanged (keys computed once)", same(Data.arrange(items, "all", "title"), old(function(a, b) return t(a) < t(b) end)))
    check("added order unchanged (date, then title)", same(Data.arrange(items, "all", "added"), old(byAdded)))
    local shelf = Data.shelf(items, { n = 400, status_of = function() return "new" end })
    local exp_files = {}
    for k, it in ipairs(old(byAdded)) do exp_files[k] = it.file end
    check("Home shelf order unchanged", same(shelf, exp_files))
    check("scan limit: 10000 files", Data.SCAN_MAX_FILES == 10000)
    check("log times: no clock -> nil, no error", Data.sinceMs(nil) == nil and pcall(Data.now))
    local f = io.open(PLUGIN_DIR .. "/librimela/standalone/library.lua", "r"); local src = f and f:read("*a") or ""; if f then f:close() end
    check("Libreria: a page change keeps the sorted list, the rest sorts again",
        src:find("st.page = p\n    self._same_list = true\n", 1, true) ~= nil
        and src:find("local keep = self._same_list and self.items\n    self._same_list = nil", 1, true) ~= nil)
    check("Libreria: new covers keep the list, except the orders by author and by title (new metadata)",
        src:find('self._same_list = sort ~= "author" and sort ~= "title"\n', 1, true) ~= nil
        and src:find('if not self._same_list then self._authors = {} end\n    end)', 1, true) ~= nil
        and src:find("W.indexMissing(self, function()", 1, true) ~= nil) -- 4.10.19: W.indexMissing refreshes after it
end
print("== Stringhe di KOReader senza traduzione italiana (LM-056-T2, LM-094, LM-106)")
do
    local L = require("librimela/l10n")
    local G = { current_lang = "it_IT", translation = { ["Whole words"] = "Parole intere (KOReader)" } }
    local n = L.install(G)
    local count = 0
    for _ in pairs(L.IT) do count = count + 1 end
    check("Italian: gaps filled, KOReader's own translation kept",
        n == count - 1 and G.translation["Ignore leading articles"] == "Ignora gli articoli iniziali"
        and G.translation["Entries per page: %1"] == "Voci per pagina: %1"
        and G.translation["Whole words"] == "Parole intere (KOReader)")
    check("install twice on the same table: nothing more", L.install(G) == 0)
    check("placeholders kept (%1, %2, %3)", (function()
        for k, v in pairs(L.IT) do
            for _, ph in ipairs({ "%1", "%2", "%3" }) do
                if (k:find(ph, 1, true) ~= nil) ~= (v:find(ph, 1, true) ~= nil) then return false end
            end
        end
        return true
    end)())
    check("4.10.5: menus, messages and network errors", L.IT["Export highlights and notes"] == "Esporta evidenziazioni e note"
        and L.IT["Snooze time: %1"] == "Tempo di rinvio: %1"
        and L.IT["Connection timed out: no response."] == "Connessione scaduta: nessuna risposta."
        and L.IT["Need to fetch %1 out of %2 files (%3), proceed?"] == "Bisogna scaricare %1 file su %2 (%3). Procedere?"
        and count >= 80)
    G.translation["Entry font size"] = "cambiata da altri"
    local back = L.uninstall()
    check("uninstall: only our entries, still ours, taken back",
        back == count - 2 and G.translation["Ignore leading articles"] == nil
        and G.translation["Entry font size"] == "cambiata da altri"
        and G.translation["Whole words"] == "Parole intere (KOReader)")
    local E = { current_lang = "en", translation = {} }
    check("other languages: nothing added", L.install(E) == 0 and next(E.translation) == nil)
    check("no gettext / no table: no error", L.install({ current_lang = "it" }) == 0 and L.lang(nil) == nil
        and L.lang({ current_lang = "it_IT.UTF-8" }) == "it")
    L.uninstall()
    local f = io.open(PLUGIN_DIR .. "/main.lua", "r"); local src = f and f:read("*a") or ""; if f then f:close() end
    check("main.lua: added at start-up, errors contained, each on its own (4.14.8)",
        src:find('pcall(function() require("librimela/l10n").fixLanguage() end)', 1, true) ~= nil
        and src:find('pcall(function() require("librimela/l10n").install() end)', 1, true) ~= nil)
    do -- 4.14.4: "it" (no catalogue) becomes "it_IT", saved and loaded
        local saved, loaded = {}, nil
        local st = { v = { language = "it" } }
        function st:readSetting(k) return self.v[k] end
        function st:saveSetting(k, v) saved[k] = v; self.v[k] = v end
        local GT = { dirname = "l10n", textdomain = "koreader", changeLang = function(l) loaded = l; return true end }
        local files = { ["l10n/it_IT/koreader.mo"] = true, ["l10n/pt_BR/koreader.mo"] = true,
            ["l10n/pt_PT/koreader.mo"] = true, ["l10n/de/koreader.mo"] = true }
        local fs = { file = function(p) return files[p] == true end,
            list = function() return { "it_IT", "pt_BR", "pt_PT", "de", "README.md" } end }
        check("4.14.4 language: «it» without a catalogue becomes «it_IT», saved and loaded",
            L.fixLanguage(GT, st, fs) == "it_IT" and saved.language == "it_IT" and loaded == "it_IT")
        st.v.language = "it_IT"; saved = {}
        check("4.14.4 language: «it_IT» is left alone", L.fixLanguage(GT, st, fs) == nil and saved.language == nil)
        st.v.language = "de"
        check("4.14.4 language: a code with its own catalogue is left alone", L.fixLanguage(GT, st, fs) == nil)
        st.v.language = "pt"
        check("4.14.4 language: two regional catalogues, no choice made", L.fixLanguage(GT, st, fs) == nil and saved.language == nil)
        st.v.language = "en_US"
        check("4.14.4 language: English stays English", L.fixLanguage(GT, st, fs) == nil)
        -- 4.14.8 (review of the 4.14.6 code, 2): «en» with only en_GB is not made British
        files["l10n/en_GB/koreader.mo"] = true
        local list = fs.list
        fs.list = function() local l = list(); l[#l + 1] = "en_GB"; return l end
        st.v.language = "en"; saved = {}
        check("4.14.8 language: «en» stays «en» (no en_GB for good)", L.fixLanguage(GT, st, fs) == nil and saved.language == nil)
        fs.list = list
    end
end
print("== Ordine per autore con molti libri (Fase E, 4.9.2)")
do
    local reads = 0
    local info = { ["/a.epub"] = { authors = "Zeta" }, ["/b.epub"] = { authors = "Alfa" }, ["/c.epub"] = {} }
    local function info_fn(f) reads = reads + 1; return info[f] end
    local memo = {}
    local au = Data.authorsMemo(memo, info_fn)
    local items = { { file = "/a.epub", mtime = 1 }, { file = "/b.epub", mtime = 2 }, { file = "/c.epub", mtime = 3 } }
    local out = Data.arrange(items, "all", "author", {}, au)
    check("author order: by author, books without one last", out[1].file == "/b.epub" and out[2].file == "/a.epub" and out[3].file == "/c.epub")
    local first = reads
    Data.arrange(items, "all", "author", {}, au)
    check("authors read once per book, also when missing", first == 3 and reads == 3 and memo["/c.epub"] == false)
    check("not a string -> no author", Data.authorsMemo({}, function() return { authors = 5 } end)("/x") == nil)
    local f = io.open(PLUGIN_DIR .. "/librimela/standalone/library.lua", "r"); local src = f and f:read("*a") or ""; if f then f:close() end
    check("Libreria: memo per opening, reset with new metadata",
        src:find("self.last_read = Data.lastReadMap()\n    self._authors = {}", 1, true) ~= nil
        and src:find("Data.authorsMemo(self._authors)", 1, true) ~= nil
        and src:find("if not self._same_list then self._authors = {} end", 1, true) ~= nil)
end
print("== Richieste 7-12 di Tascabile (UI API 1.5)")
do
    local API = require("librimela/integration/ui")
    local UC = require("librimela/standalone/update_center")
    -- review of 4.13.0: a stale «latest» older than the installed version (Tascabile
    -- 0.43.4 with 0.36.2 from an old check) showed «ultima 0.36.2»: only when newer
    check("4.13.1 Aggiornamenti: «ultima» only when newer", UC.subtitle({ installed = "0.43.4", latest = "0.36.2" }) == "Installata 0.43.4"
        and UC.subtitle({ installed = "4.12.0", latest = "4.13.0" }) == "Installata 4.12.0 · ultima 4.13.0"
        and UC.subtitle({ installed = "4.13.0", latest = "4.13.0" }) == "Installata 4.13.0"
        and UC.subtitle({ installed = "2026.07.2-363", latest = "2026.08" }) == "Installata 2026.07.2-363 · ultima 2026.08",
        UC.subtitle({ installed = "0.43.4", latest = "0.36.2" }))
    -- review of 4.13.0 (low): Cerca counted its lists as rows only; a list is also its
    -- black rule on top and a grey rule after every row
    -- (UI.groupHeight itself: tools/test_librimela.lua, with the real ui module)
    local fhs = io.open(PLUGIN .. "/librimela/standalone/search.lua", "r"); local ssrc = fhs:read("*a"); fhs:close()
    local _, uses = ssrc:gsub("UI%.groupHeight%(", "")
    check("4.13.2 Cerca: the lists measured with UI.groupHeight, not rows only", uses >= 3
        and not ssrc:find("#rows * (W.px(52) + 1)", 1, true), uses)
    local Nav = require("librimela/standalone/nav")
    local Actions = require("librimela/actions")
    check("MINOR 5", API.MINOR >= 5 and type(API.highlightOn) == "function")
    -- 7: Tascabile row: `done` passed, the screen watches the state
    local got
    local tasc = { onTascabileCheckUpdates = function(_, done) got = done end,
        librimelaUpdateStatus = function() return { installed = "0.19.0", state = "current" } end }
    local rows = UC.components(nil, { tascabile = tasc }, nil)
    local trow
    for _, r in ipairs(rows) do if r.id == "tascabile" then trow = r end end
    local cb = function() end
    trow.action(cb)
    check("7: «Controlla» passes done and asks the screen to watch", got == cb and trow.watch == true)
    local sig1 = UC.signature(rows)
    tasc.librimelaUpdateStatus = function() return { installed = "0.19.0", state = "available", latest = "0.20.0" } end
    check("7: a new state changes the signature", UC.signature(UC.components(nil, { tascabile = tasc }, nil)) ~= sig1
        and UC.signature(rows) == sig1)
    local f = io.open(PLUGIN_DIR .. "/librimela/standalone/updates.lua", "r"); local src = f and f:read("*a") or ""; if f then f:close() end
    check("7: watch started after the action, stopped when the screen closes",
        src:find("if c.watch then self:watchStatus() end", 1, true) ~= nil
        and src:find("if self._watch then UIManager:unschedule(self._watch); self._watch = nil end", 1, true) ~= nil)
    check("4.14.5 / L-1: Aggiornamenti: one head «‹ Aggiornamenti», a caption between its rule and the list's",
        src:find('W.screenHead("Aggiornamenti", w, { back = function() self:onClose() end, back_name = "updates:back" })', 1, true) ~= nil
        and not src:find("UI.backButton", 1, true)
        and src:find('W.groupCaption("Componenti", w)', 1, true) ~= nil
        and src:find('W.groupCaption("Componenti", w)', 1, true) < src:find("UI.group{ width = w, rows = rows }", 1, true))
    -- 8: Altro › Tascabile E-Ink
    check("8: no Tascabile -> no row", Nav.tascabileItem(nil) == false and Nav.tascabileItem({}) == false)
    local opened
    local f8 = { tascabile = { onTascabileOpen = function() opened = "open" end } }
    local it = Nav.tascabileItem(f8)
    it.callback()
    check("8: row opens Tascabile", it.text == "Tascabile E-Ink" and it.group == "reading" and it.icon == "explore" and opened == "open")
    f8.tascabile.onTascabileOpenSettings = function() opened = "settings" end
    Nav.tascabileItem(f8).callback()
    check("8: its settings method wins when offered", opened == "settings")
    -- 9: how «min oggi» is counted
    local note = Data.todayNote(5, 120)
    check("9: note with KOReader's limits", note:find("meno di 5 secondi", 1, true) ~= nil
        and note:find("oltre 2 minuti conta 2 minuti", 1, true) ~= nil and Data.todayNote(3, 90):find("90 secondi", 1, true) ~= nil)
    local a, b = Data.statsLimits()
    check("9: limits default to 5 and 120", type(a) == "number" and type(b) == "number")
    -- 10 and 11 with the real ui.lua: test_librimela.lua «UI API 1.5»
    -- 12: checked items
    local r12 = Actions.rows({ { text = "Titolo", checked = true }, { text = "Autore" }, { text = "Data", checked = true, icon = "clock" } })
    check("12: checked -> LibriMela's check, own icon kept", r12[1].icon == "check" and r12[1].checked
        and r12[2].icon == nil and not r12[2].checked and r12[3].icon == "clock")
    local g = io.open(PLUGIN_DIR .. "/librimela/integration/ui.lua", "r"); local usrc = g and g:read("*a") or ""; if g then g:close() end
    check("10/11: tokens carry highlight and highlight_on, roundButton passes badge_outside",
        usrc:find("colors.highlight = ", 1, true) ~= nil and usrc:find("highlight_on = API.highlightOn()", 1, true) ~= nil
        and usrc:find("badge_outside = o.badge_outside == true", 1, true) ~= nil)
end
print("== Icona download per Tascabile (4.10.1)")
do
    local R = require("librimela/content/registry")
    local function exists(name)
        local f = io.open("src/koreader/plugins/librimela.koplugin/icons/lm-" .. name .. ".svg", "r")
        if not f then return nil end
        local t = f:read("*a"); f:close(); return t
    end
    for id, a in pairs(R.ACTION_INFO) do
        check("action icon file exists: " .. id .. " -> lm-" .. tostring(a.icon), a.icon and exists(a.icon) ~= nil)
    end
    check("download and offline use the download icon",
        R.ACTION_INFO.download.icon == "download" and R.ACTION_INFO.offline.icon == "download")
    local svg = exists("download") or ""
    check("lm-download.svg: 24x24, stroke 2, no fill, like the other icons",
        svg:find('viewBox="0 0 24 24"', 1, true) and svg:find('stroke-width="2"', 1, true)
        and svg:find('fill="none"', 1, true) and svg:find('stroke="#000000"', 1, true) and true or false)
end

print("== Altro non va sotto la barra (4.10.2)")
do
    local saved = package.loaded["librimela/standalone/more"]
    package.loaded["librimela/standalone/more"] = nil
    local stubbed = {}
    local function stub(name, v)
        if package.loaded[name] == nil and not pcall(require, name) then
            package.loaded[name] = v; stubbed[#stubbed + 1] = name
        end
    end
    stub("ffi/blitbuffer", { COLOR_WHITE = 0 })
    stub("ui/geometry", { new = function(_, o) return o end })
    stub("ui/widget/container/inputcontainer", { extend = function(_, o) return o end })
    stub("ui/uimanager", {})
    stub("librimela/standalone/widgets", {})
    local okm, More = pcall(dofile, "src/koreader/plugins/librimela.koplugin/librimela/standalone/more.lua")
    for _, name in ipairs(stubbed) do package.loaded[name] = nil end
    check("more.lua loads", okm and type(More) == "table"); if not okm then print("   ", More) end
    if okm and type(More) == "table" then
        local L = More.LAYOUTS
        check("layouts: roomiest first, then shorter rows", L[1][3] == nil and L[#L][3] and L[#L][3] < 52
            and L[#L - 1][3] > L[#L][3])
        -- 4.10.16 (group 4, item 12): with Tascabile's row the version line was dropped
        -- in portrait; it stays in every layout (the last one scrolls)
        local all_lines = true
        for _, l in ipairs(L) do if l[2] == nil then all_lines = false end end
        check("G4-12: every layout keeps the version line", all_lines)
        check("fits: taller than the space does not fit",
            More.fits({ getSize = function() return { h = 101 } end }, 100) == false
            and More.fits({ getSize = function() return { h = 100 } end }, 100) == true)
        local made
        package.loaded["ui/widget/container/scrollablecontainer"] = {
            getScrollbarWidth = function() return 18 end,
            new = function(_, o) made = o; return o end,
        }
        local content, parent = { "content" }, { "screen" }
        local sc = More.scrolling(content, 1000, 1400, parent)
        check("fallback: content scrolls inside the space above the tab bar",
            sc == made and sc[1] == content and sc.dimen.h == 1400 and sc.dimen.w == 1018 and sc.show_parent == parent)
        local wide = { getSize = function() return { w = 1004, h = 3000 } end }
        check("fallback (4.10.6): a content wider than asked gets its own width, no horizontal bar",
            More.scrolling(wide, 1000, 1400, parent).dimen.w == 1004 + 18)
        local narrow = { getSize = function() return { w = 900, h = 3000 } end }
        check("fallback: a narrower content keeps the screen width", More.scrolling(narrow, 1000, 1400, parent).dimen.w == 1018)
        package.loaded["ui/widget/container/scrollablecontainer"] = nil
        local real_require = require
        require = function(m) if m == "ui/widget/container/scrollablecontainer" then error("missing") end return real_require(m) end
        check("fallback without ScrollableContainer: content as it is", More.scrolling(content, 1000, 1400, parent) == content)
        require = real_require
        local src = io.open("src/koreader/plugins/librimela.koplugin/librimela/standalone/more.lua"):read("*a")
        check("build: no unmeasured fallback, the scrolling one is the screen's cropping_widget",
            not src:find("content or compose(", 1, true) and src:find("self.cropping_widget = content", 1, true) ~= nil)
    end
    package.loaded["librimela/standalone/more"] = saved
end

print("== Cronologia: capitoli dei provider con il loro nome (4.10.2)")
do
    local Data = require("librimela/standalone/data")
    local R = require("librimela/content/registry")
    -- aliases keep the file and the chapter; an old alias without them gets them
    local m, ch = Data.mergeAliases({ a = { key = "t\nBerserk\nM", title = "Berserk", source = "M" } },
        { a = { key = "t\nBerserk\nM", title = "Berserk", source = "M", file = "/t/x9f3.cbz", chapter = "Capitolo 12" } })
    check("aliases: file and chapter stored (old alias updated)", ch == true and m.a.file == "/t/x9f3.cbz" and m.a.chapter == "Capitolo 12")
    local m2, ch2 = Data.mergeAliases(m, { a = { key = "t\nBerserk\nM", title = "Berserk", source = "M" } })
    check("aliases: a scan without file/chapter keeps the stored ones, no write", ch2 == false and m2.a.file == "/t/x9f3.cbz")
    local by = Data.aliasesByFile({ a = m.a, b = { key = "k", title = "T" }, c = "bad" })
    check("aliasesByFile: only aliases with a file", by["/t/x9f3.cbz"] == m.a and next(by, next(by)) == nil)
    -- provider loaded: it names the chapter
    R.register({ id = "tasc4102", items = function() return {} end, open = function() end,
        owns = function(f) return f:find("^/t/") ~= nil end,
        describe = function(f) if f == "/t/live.cbz" then return { series = "One Piece", chapter = "Capitolo 1100", source = "MangaWorld" } end end })
    local n1 = Data.providerName("/t/live.cbz", by)
    check("providerName: from the provider", n1 and n1.series == "One Piece" and n1.chapter == "Capitolo 1100" and n1.source == "MangaWorld")
    local n2 = Data.providerName("/t/x9f3.cbz", by)
    check("providerName: provider silent -> stored alias of the path", n2 and n2.series == "Berserk" and n2.chapter == "Capitolo 12")
    R.unregister("tasc4102")
    local n3 = Data.providerName("/t/x9f3.cbz", by)
    check("providerName: provider not loaded -> stored alias", n3 and n3.series == "Berserk")
    check("providerName: a plain book -> nil (nothing guessed)", Data.providerName("/b/dune.epub", by) == nil
        and Data.providerName("/t/unknown.cbz", by) == nil and Data.providerName("/t/x9f3.cbz", nil) == nil)
    local function read(f) local h = io.open(PLUGIN_DIR .. "/" .. f, "r"); local t = h and h:read("*a") or ""; if h then h:close() end; return t end
    local hist = read("librimela/standalone/history.lua")
    check("Cronologia: rows use the provider name, aliases read once per screen",
        hist:find("local info = self:info(fp)", 1, true) and hist:find("Data.providerName(fp, self:aliasFiles())", 1, true)
        and hist:find("if not self._alias_files then", 1, true) and true or false)
    local data = read("librimela/standalone/data.lua")
    check("scanHistory stores the file and the chapter", data:find("file = fp, chapter = d.chapter", 1, true) ~= nil)
end

print("== Copertine e alias dal fornitore (4.10.29)")
do
    local Data = require("librimela/standalone/data")
    local R = require("librimela/content/registry")
    local saved_if, saved_bim = Data.imageFile, package.loaded["bookinfomanager"]
    local thumb = { thumb = true, getWidth = function() return 0 end, getHeight = function() return 0 end }
    local asked = {}
    Data.imageFile = function(p) table.insert(asked, p); if p == "/cache/op.jpg" then return { cover = p } end end
    package.loaded["bookinfomanager"] = { getBookInfo = function() return { cover_bb = thumb } end }
    Data._renewed = {}
    R.register({ id = "tasc41029", items = function() return {} end, open = function() end, cover_dir = "/cache",
        owns = function(f) return f:find("^/t/") ~= nil end,
        describe = function(f)
            if f == "/t/op1.cbz" or f == "/t/gone.cbz" then return { series = "One Piece", source = "M", cover_file = "/cache/op.jpg" } end
            if f == "/t/fma.cbz" then return { series = "Fullmetal", source = "M", cover_file = "/cache/missing.jpg" } end
            if f == "/t/plain.cbz" then return { series = "Berserk", source = "M" } end
            if f == "/t/aot.cbz" then return { series = "L'attacco dei giganti", source = "M" } end
            if f == "/t/opc.cbz" then return { series = "One Piece - Digital Colored Comics", source = "M" } end
        end })
    -- Cronologia (and every cover of a provider's chapter): the series cover first
    local c1 = Data.colorCover("/t/op1.cbz", 100, 150)
    check("chapter of a provider: the series cover (cover_file) instead of the first page", c1 and c1.cover == "/cache/op.jpg")
    local c2 = Data.colorCover("/t/fma.cbz", 100, 150)
    check("cover_file missing or unreadable: the thumbnail of today", c2 == thumb and asked[#asked] == "/cache/missing.jpg")
    local n = #asked
    local c3 = Data.colorCover("/t/plain.cbz", 100, 150)
    local c4 = Data.colorCover("/b/dune.epub", 100, 150)
    check("no cover_file, or a plain book: the thumbnail, no image file asked", c3 == thumb and c4 == thumb and #asked == n)
    -- Più letti: the series cover also when the chapter file is gone
    local files = { m1 = { file = "/t/gone.cbz", rank = 1 } }
    local aliases = { m2 = { key = "tasc41029\nOne Piece\nM", title = "One Piece", file = "/t/gone.cbz" },
        m3 = { key = "tasc41029\nBerserk\nM", title = "Berserk", file = "/t/plain.cbz" } }
    check("Più letti: cover_file from the file of the history", Data.entryCoverFile({ series = true, md5s = { "m1" } }, files, aliases) == "/cache/op.jpg")
    check("Più letti: cover_file from the stored alias when the history no longer has it",
        Data.entryCoverFile({ series = true, md5s = { "zz", "m2" } }, {}, aliases) == "/cache/op.jpg")
    check("Più letti: no cover_file -> nil (placeholder or thumbnail as before)",
        Data.entryCoverFile({ series = true, md5s = { "m3" } }, {}, aliases) == nil
        and Data.entryCoverFile({ series = false, md5s = { "m1" } }, files, aliases) == nil
        and Data.entryCoverFile(nil, files, aliases) == nil)
    -- an alias saved with an old title follows the provider's current one
    local stored = {
        old = { key = "tasc41029\nShingeki no Kyojin\nM", title = "Shingeki no Kyojin",
                source = "M", file = "/t/aot.cbz", chapter = "Capitolo 1" },
        -- review of 4.10.29, N9: two different series with similar names stay apart
        opc = { key = "tasc41029\nOne Piece - Digital Colored Comics\nM", title = "One Piece - Digital Colored Comics",
                source = "M", file = "/t/opc.cbz" },
        same = { key = "tasc41029\nOne Piece\nM", title = "One Piece", source = "M", file = "/t/op1.cbz" },
        off = { key = "other\nZ\n", title = "Z", file = "/z/z.cbz" },
        nofile = { key = "tasc41029\nQ\nM", title = "Q" },
    }
    local found = Data.renewAliases(stored, {})
    check("old alias (series renamed by its source): the provider's current title wins",
        found.old and found.old.title == "L'attacco dei giganti" and found.old.key == "tasc41029\nL'attacco dei giganti\nM"
        and found.old.file == "/t/aot.cbz" and found.old.chapter == "Capitolo 1")
    check("old alias: same title, other provider or no file -> left alone",
        found.same == nil and found.off == nil and found.nofile == nil)
    check("N9: «One Piece - Digital Colored Comics» is not renamed to «One Piece»", found.opc == nil)
    local merged, changed = Data.mergeAliases(stored, found)
    check("old alias updated in the aliases file (merge), others kept", changed == true
        and merged.old.title == "L'attacco dei giganti" and merged.same.title == "One Piece" and merged.off.title == "Z")
    local top = Data.mergeBooks({ { id = 1, md5 = "same", title = "x", secs = 10, pages = 1 },
        { id = 2, md5 = "opc", title = "y", secs = 5, pages = 1 } }, merged)
    check("N9: the two One Piece series stay two entries of Più letti", #top == 2, tostring(#top))
    local _, again = Data.mergeAliases(merged, Data.renewAliases(merged, {}))
    check("guard: renewed once, then nothing to write", again == false)
    local f2 = Data.renewAliases(stored, { old = { key = "k", title = "Dal registro" } })
    check("guard: an alias found in the history now is not looked at again", f2.old.title == "Dal registro")
    R.unregister("tasc41029")
    check("provider not loaded: old alias kept as it is", next(Data.renewAliases(stored, {})) == nil)
    local src = io.open(PLUGIN_DIR .. "/librimela/standalone/data.lua"):read("*a")
    check("statsAliases renews the stored aliases before merging",
        src:find("Data.renewAliases(stored, found)", 1, true) ~= nil)
    check("Più letti passes the series cover to its rows (asked when the row is drawn)",
        src:find("e._cover_src = src", 1, true) ~= nil
        and io.open(PLUGIN_DIR .. "/librimela/standalone/booklist.lua"):read("*a"):find("Data.coverFile(cover_file", 1, true) ~= nil
        and io.open(PLUGIN_DIR .. "/librimela/standalone/booklist.lua"):read("*a"):find("Data.entryCover(e)", 1, true) ~= nil)
    Data.imageFile, package.loaded["bookinfomanager"] = saved_if, saved_bim
end

print("== Copertine dei fornitori: costo e percorsi (4.10.30)")
do
    local Data = require("librimela/standalone/data")
    local R = require("librimela/content/registry")
    local saved = { ri = package.loaded["ui/renderimage"], lfs = package.loaded["libs/libkoreader-lfs"] }
    local decoded, freed, sizes, copies = 0, 0, {}, 0
    local function fakeBB(w, h)
        local bb = { w = w, h = h }
        function bb.getWidth() return bb.w end
        function bb.getHeight() return bb.h end
        function bb.copy() copies = copies + 1; return fakeBB(bb.w, bb.h) end
        function bb.free() freed = freed + 1 end
        return bb
    end
    package.loaded["ui/renderimage"] = {
        renderImageFile = function(_, path) decoded = decoded + 1; if path:find("bad") then return nil end; return fakeBB(1500, 2100) end,
        scaleBlitBuffer = function(_, bb, w, h) return fakeBB(w, h) end,
    }
    local mtimes = {}
    package.loaded["libs/libkoreader-lfs"] = { attributes = function(path, what)
        local a = { mode = "file", size = sizes[path] or 300000, modification = mtimes[path] or 7 }
        if what then return a[what] end
        return a
    end }
    Data._images = {}
    -- N2: one decode per cover and size, each row gets its own copy
    local a1 = Data.imageFile("/s/tasc/covers/op.jpg", 100, 150)
    local a2 = Data.imageFile("/s/tasc/covers/op.jpg", 100, 150)
    check("N2: the rows of one series decode its cover once", decoded == 1 and a1 and a2 and a1 ~= a2, tostring(decoded))
    check("N2: each row gets a copy of the scaled cover (rows free their own)", a2.w == 100 and #Data._images == 1
        and Data._images[1].bb ~= a1 and Data._images[1].bb ~= a2)
    Data.imageFile("/s/tasc/covers/op.jpg", 200, 300)
    check("N2: another size is decoded again", decoded == 2)
    sizes["/s/tasc/covers/op.jpg"] = 300001
    Data.imageFile("/s/tasc/covers/op.jpg", 100, 150)
    check("N2: a cover changed on disk is decoded again", decoded == 3)
    -- 4.10.31 (review of 4.10.30, R6): rewritten with the same size, a new date
    mtimes["/s/tasc/covers/op.jpg"] = 8
    Data.imageFile("/s/tasc/covers/op.jpg", 100, 150)
    check("R6: a cover rewritten with the same size (new date) is decoded again", decoded == 4, tostring(decoded))
    Data.imageFile("/s/tasc/covers/bad.jpg", 100, 150); Data.imageFile("/s/tasc/covers/bad.jpg", 100, 150)
    check("N2: an unreadable file is not decoded at every row", decoded == 5)
    local cmax = Data.IMAGE_CACHE_MAX
    Data.IMAGE_CACHE_MAX = 3
    for i = 1, 6 do Data.imageFile("/s/tasc/covers/" .. i .. ".jpg", 100, 150) end
    check("N2: at most IMAGE_CACHE_MAX covers kept, the old ones freed", #Data._images == 3 and freed >= 3, #Data._images .. " " .. freed)
    Data.IMAGE_CACHE_MAX = cmax
    check("N2: default: 24 covers", Data.IMAGE_CACHE_MAX == 24)
    -- 4.10.31 (R5): a ceiling in bytes too, and the covers are freed when a book opens
    Data._images = {}
    local cbytes = Data.IMAGE_CACHE_BYTES
    Data.IMAGE_CACHE_BYTES = 100 * 150 * 4 * 2 + 10 -- two covers of 100x150 (fake: 4 bytes a pixel)
    local f0 = freed
    for i = 1, 4 do Data.imageFile("/s/tasc/covers/b" .. i .. ".jpg", 100, 150) end
    check("R5: the kept covers stay under IMAGE_CACHE_BYTES, the old ones freed", #Data._images == 2 and freed - f0 == 2,
        #Data._images .. " " .. (freed - f0))
    local d0 = decoded
    -- 4.10.32 (review of 4.10.31, S4): a ceiling per cover, and a total that holds a screen
    local ibytes = Data.IMAGE_ITEM_BYTES
    Data.IMAGE_ITEM_BYTES = 100 * 150 * 4 + 10
    local c0 = copies
    local big = Data.imageFile("/s/tasc/covers/huge2.jpg", 300, 450)
    check("S4: a cover over IMAGE_ITEM_BYTES is given, not kept", big and big.w == 300 and #Data._images == 2
        and decoded == d0 + 1)
    -- 4.10.34 (review of 4.10.33, T6/M5): the decoded cover itself, not a copy (a copy would
    -- leave the original to the garbage collector)
    check("guard: S4: a cover over IMAGE_ITEM_BYTES is the decoded one, no copy made", copies == c0, (copies - c0) .. " copies")
    Data.IMAGE_CACHE_BYTES, Data.IMAGE_ITEM_BYTES = cbytes, ibytes
    check("S4: defaults: 16 MB in all, 3 MB a cover", Data.IMAGE_CACHE_BYTES == 16 * 1024 * 1024
        and Data.IMAGE_ITEM_BYTES == 3 * 1024 * 1024)
    f0 = freed
    Data.freeImages()
    check("R5: freeImages frees every kept cover", #Data._images == 0 and freed - f0 == 2)
    -- S4: six WebP covers of the 3-column grid (RGB32 384x537, about 825 KB each) stay
    local d1, f1 = decoded, freed
    for _ = 1, 2 do for i = 1, 6 do Data.imageFile("/s/tasc/covers/w" .. i .. ".webp", 384, 537) end end
    check("S4: six covers of 825 KB are kept: drawn again without decoding", decoded == d1 + 6 and freed == f1 and #Data._images == 6,
        (decoded - d1) .. " " .. (freed - f1))
    Data.freeImages()
    -- N8: a file too big is not decoded
    local before = decoded
    sizes["/s/tasc/covers/huge.jpg"] = Data.IMAGE_MAX_BYTES + 1
    check("N8: a cover over IMAGE_MAX_BYTES is not decoded", Data.imageFile("/s/tasc/covers/huge.jpg", 100, 150) == nil
        and decoded == before and Data.IMAGE_MAX_BYTES == 4 * 1024 * 1024)
    Data._images = {}
    package.loaded["ui/renderimage"], package.loaded["libs/libkoreader-lfs"] = saved.ri, saved.lfs

    -- N3: describe once per file and screen
    local asked = {}
    R.register({ id = "tasc41030", items = function() return { { key = "a", title = "A", cover_file = "/elsewhere/a.jpg" },
            { key = "b", title = "B", cover_file = "/cv/b.jpg" } } end,
        open = function() end, cover_dir = "/cv",
        owns = function(f) return f:find("^/u/") ~= nil end,
        describe = function(f) asked[f] = (asked[f] or 0) + 1; return { series = "S" .. f, source = "M", cover_file = "/cv/s.jpg" } end })
    local items = R.items("tasc41030")
    check("N8: an item's cover_file outside the provider's folder is dropped", items[1].cover_file == nil and items[2].cover_file == "/cv/b.jpg")
    Data.newScreen()
    Data.describe("/u/1.cbz"); Data.describe("/u/1.cbz"); Data.providerName("/u/1.cbz")
    check("N3: the provider is asked once per file in a screen", asked["/u/1.cbz"] == 1, tostring(asked["/u/1.cbz"]))
    Data.newScreen(); Data.describe("/u/1.cbz")
    check("N3: a new screen asks again", asked["/u/1.cbz"] == 2)
    R.changed("tasc41030"); Data.describe("/u/1.cbz")
    check("N3: a change of the provider's items asks again", asked["/u/1.cbz"] == 3)
    check("N3: nobody describes it: remembered too", (function()
        Data.describe("/b/plain.epub"); return Data._desc["/b/plain.epub"] == false end)())
    -- N3: each stored alias is renewed once per session
    Data._renewed = {}
    local stored = { m1 = { key = "tasc41030\nOld\nM", title = "Old", file = "/u/9.cbz" } }
    Data.newScreen(); Data.renewAliases(stored, {})
    Data.newScreen(); Data.renewAliases(stored, {})
    check("N3: a stored alias is looked at once per session, not at every calculation", asked["/u/9.cbz"] == 1, tostring(asked["/u/9.cbz"]))
    -- 4.10.31 (review of 4.10.30): a provider that does not describe the file yet (its
    -- library not ready) is asked again at the next calculation
    Data._renewed = {}
    local stored2 = { m2 = { key = "tasc41030\nOld\nM", title = "Old", file = "/u/late.cbz" } }
    local ready = false
    local prov = R.get("tasc41030")
    local d0 = prov.describe
    prov.describe = function(f) if f == "/u/late.cbz" and not ready then return nil end; return d0(f) end
    Data.newScreen(); local f2 = Data.renewAliases(stored2, {})
    ready = true
    Data.newScreen(); local f3 = Data.renewAliases(stored2, {})
    prov.describe = d0
    check("renewAliases: not ready at first, renewed when the provider answers",
        f2.m2 == nil and f3.m2 and f3.m2.title == "S/u/late.cbz")
    -- N3: Più letti: the series cover only for rows drawn, at most two files asked
    asked = {}
    Data.newScreen()
    local files = { a = { file = "/u/10.cbz", rank = 2 }, b = { file = "/u/11.cbz", rank = 1 } }
    local aliases = { a = { file = "/u/12.cbz" }, b = { file = "/u/13.cbz" }, c = { file = "/u/14.cbz" } }
    local e = { series = "S", md5s = { "a", "b", "c" }, _cover_src = { files = files, aliases = aliases } }
    check("N3: nothing asked before the row is drawn", next(asked) == nil)
    check("N3: the cover of the most recent chapter", Data.entryCover(e) == "/cv/s.jpg" and asked["/u/11.cbz"] == 1)
    local n = 0; for _ in pairs(asked) do n = n + 1 end
    check("N3: one file asked when it has a cover", n == 1)
    Data.entryCover(e)
    check("N3: asked once per entry", asked["/u/11.cbz"] == 1)
    R.unregister("tasc41030")
end

print("== Indice e annotazioni: ricerca (4.10.3)")
do
    local AM = require("librimela/annotations_model")
    check("fold: case and accents", AM.fold("  Perché  È  Città ") == "perche e citta" and AM.fold(nil) == "")
    check("fold: KOReader's lower when given", AM.fold("ÀB", function(x) return "custom" end) == "custom")
    check("matches: every word, in any field", AM.matches({ "Il drago rosso", "nota" }, "drago NOTA")
        and not AM.matches({ "Il drago rosso" }, "drago blu") and AM.matches({ "x" }, "  "))
    check("matches: accents ignored both ways", AM.matches({ "La città" }, "citta") and AM.matches({ "La citta" }, "città"))
    local rows = { { title = "Capitolo uno", current = true }, { title = "Il ritorno" }, { title = "Epilogo" } }
    local r = AM.searchToc(rows, "capitolo")
    check("searchToc: by title, current stays current", #r == 1 and r[1].current == true)
    check("searchToc: no query -> all rows", AM.searchToc(rows, nil) == rows and AM.searchToc(rows, " ") == rows)
    local list = { { index = 1, item = { text = "Il colore è una questione", chapter = "Uno" } },
        { index = 2, item = { note = "Esempio di nota", chapter = "Due" } },
        { index = 3, item = { chapter = "Tre: il drago" } } }
    check("searchItems: text, note, chapter", #AM.searchItems(list, "colore") == 1 and AM.searchItems(list, "nota")[1].index == 2
        and AM.searchItems(list, "drago")[1].index == 3 and #AM.searchItems(list, "niente") == 0)
    check("resultsLabel", AM.resultsLabel(1, "drago") == "1 risultato per «drago»"
        and AM.resultsLabel(3, "x") == "3 risultati per «x»" and AM.resultsLabel(0, "x") == "Nessun risultato per «x»")
    local function read(f) local h = io.open(PLUGIN_DIR .. "/" .. f, "r"); local t = h and h:read("*a") or ""; if h then h:close() end; return t end
    local src = read("librimela/annotations.lua")
    check("screen: lens next to ⋯, filters the tab, «Mostra tutto», per book",
        src:find('name = "annot:search"', 1, true) and src:find("AM.searchToc(rows, query, lower)", 1, true)
        and src:find("AM.searchItems(AM.sort(", 1, true) and src:find('"Mostra tutto ›"', 1, true)
        and src:find("if st.query_file ~= file then", 1, true) and true or false)
    check("screen: «Nel libro» opens KOReader's full-text search with the words",
        src:find("search.onShowFulltextSearchInput, search, q", 1, true) ~= nil)
end

print("== Libreria: stato del libro come nel file manager (4.10.3)")
do
    local Data = require("librimela/standalone/data")
    local names = { "docsettings", "apps/filemanager/filemanagerutil", "ui/widget/booklist" }
    local saved = {}
    for _, n in ipairs(names) do saved[n] = package.loaded[n] end
    local store, cache, flushed = { summary = { status = "reading", note = "mia nota", rating = 4 } }, {}, 0
    package.loaded["docsettings"] = { open = function(_, fp)
        return { file = fp, readSetting = function(_, k) return store[k] end,
            saveSetting = function(_, k, v) store[k] = v end, flush = function() flushed = flushed + 1 end }
    end }
    package.loaded["apps/filemanager/filemanagerutil"] = { saveSummary = function(ds, summary)
        summary.modified = "2026-12-07"; ds:saveSetting("summary", summary); ds:flush(); return ds end }
    package.loaded["ui/widget/booklist"] = { setBookInfoCacheProperty = function(fp, k, v) cache[fp] = { k, v } end }
    check("setBookStatus: complete saved, note and rating kept, cache updated",
        Data.setBookStatus("/b/dune.epub", "complete") == true and store.summary.status == "complete"
        and store.summary.note == "mia nota" and store.summary.rating == 4 and flushed == 1
        and cache["/b/dune.epub"][1] == "status" and cache["/b/dune.epub"][2] == "complete")
    check("setBookStatus: only KOReader's statuses (not «new»)", Data.setBookStatus("/b/dune.epub", "new") == false
        and Data.setBookStatus("/b/dune.epub", "bogus") == false and store.summary.status == "complete")
    check("setBookStatus: provider items untouched", Data.setBookStatus(Data.extPath("tasc", "s1"), "reading") == false
        and store.summary.status == "complete")
    store.summary = nil
    check("setBookStatus: a book without summary gets one", Data.setBookStatus("/b/new.epub", "abandoned") == true
        and store.summary.status == "abandoned")
    package.loaded["apps/filemanager/filemanagerutil"] = {}
    check("setBookStatus: without KOReader's helper -> false", Data.setBookStatus("/b/x.epub", "reading") == false)
    for _, n in ipairs(names) do package.loaded[n] = saved[n] end
    check("SET_STATUSES have labels", Data.STATUS_ROW[Data.SET_STATUSES[1]] == "In lettura"
        and Data.STATUS_ROW[Data.SET_STATUSES[2]] == "Abbandonato" and Data.STATUS_ROW[Data.SET_STATUSES[3]] == "Completato")
    local h = io.open(PLUGIN_DIR .. "/librimela/standalone/book_actions.lua", "r"); local src = h:read("*a"); h:close()
    check("Libreria: «Stato…» in the book menu, current status checked",
        src:find('text = "Stato…"', 1, true) and src:find("checked = cur == s", 1, true) and true or false)
end

print("== Terminati dopo rinomina o spostamento (4.10.4)")
do
    local D = require("librimela/standalone/data")
    local log = {}
    check("noteStatus: md5 stored with the entry",
        D.noteStatus(log, "/b/dune.epub", { status = "complete", modified = "2026-11-02" }, "Dune", "2026-12-07", "m1")
        and log["/b/dune.epub"].md5 == "m1")
    check("noteStatus: renamed (same md5) -> entry moves, date kept, not doubled",
        D.noteStatus(log, "/b/Dune - Herbert.epub", { status = "complete", modified = "2026-12-07" }, "Dune", "2026-12-07", "m1")
        and log["/b/dune.epub"] == nil and log["/b/Dune - Herbert.epub"].date == "2026-11-02")
    check("noteStatus: moved again and read again -> out of the log",
        D.noteStatus(log, "/libri/Dune.epub", { status = "reading" }, "Dune", "2026-12-07", "m1") and next(log) == nil)
    local old = { ["/b/a.epub"] = { date = "2026-11-30", title = "A" } }
    check("noteStatus: old entry without md5 gets it", D.noteStatus(old, "/b/a.epub", { status = "complete" }, "A", "x", "ma")
        and old["/b/a.epub"].md5 == "ma")
    check("finishedKey: by path, by md5, else nil", D.finishedKey(old, "/b/a.epub") == "/b/a.epub"
        and D.finishedKey(old, "/other.epub", "ma") == "/b/a.epub" and D.finishedKey(old, "/other.epub", "zz") == nil
        and D.finishedKey(old, "/other.epub", nil) == nil)
    -- merge: the history has the book under its new path
    local exists = function(f) return f ~= "/gone/old.epub" end
    local m1 = D.mergeFinished({ ["/b/dune.epub"] = { date = "2026-11-02", title = "Dune", md5 = "m1" } },
        { { file = "/libri/Dune.epub", status = "complete", modified = "2026-11-02", title = "Dune", md5 = "m1" } }, exists)
    check("mergeFinished: same md5 at a new path -> once", #m1 == 1)
    local m2 = D.mergeFinished({ ["/gone/old.epub"] = { date = "2026-10-10", title = "Emma" } },
        { { file = "/libri/Emma.epub", status = "complete", modified = "2026-10-10", title = "Emma" } }, exists)
    check("mergeFinished: pre-4.10.4 entry, file gone, same title and day -> once", #m2 == 1)
    local m3 = D.mergeFinished({ ["/b/emma.epub"] = { date = "2026-10-10", title = "Emma" } },
        { { file = "/libri/Emma (2).epub", status = "complete", modified = "2026-10-10", title = "Emma" } }, exists)
    check("mergeFinished: logged file still there -> a second copy counts", #m3 == 2)
    local m4 = D.mergeFinished({ ["/gone/old.epub"] = { date = "2026-10-10", title = "Emma" } },
        { { file = "/libri/Emma.epub", status = "complete", modified = "2026-10-11", title = "Emma" } }, exists)
    check("mergeFinished: different day -> not the same book", #m4 == 2)
    check("mergeFinished: without exists() nothing is matched by title", #D.mergeFinished(
        { ["/gone/old.epub"] = { date = "2026-10-10", title = "Emma" } },
        { { file = "/libri/Emma.epub", status = "complete", modified = "2026-10-10", title = "Emma" } }) == 2)
    local function read(f) local h = io.open(PLUGIN_DIR .. "/" .. f, "r"); local t = h and h:read("*a") or ""; if h then h:close() end; return t end
    check("reader passes the md5; history reads it; merge gets exists()",
        read("main.lua"):find('ds:readSetting("partial_md5_checksum"))', 1, true)
        and read("librimela/standalone/data.lua"):find("Data.mergeFinished(log, Data.historyStatuses(), Data._fileExists)", 1, true)
        and true or false)
end


print("== Stato dalla Libreria e registro dei terminati (4.10.5)")
do
    local Data = require("librimela/standalone/data")
    local names = { "docsettings", "apps/filemanager/filemanagerutil", "ui/widget/booklist" }
    local saved = {}
    for _, n in ipairs(names) do saved[n] = package.loaded[n] end
    local store = { summary = { status = "reading" }, doc_props = { title = "Dune" }, partial_md5_checksum = "m9" }
    package.loaded["docsettings"] = { open = function(_, fp)
        return { file = fp, readSetting = function(_, k) return store[k] end,
            saveSetting = function(_, k, v) store[k] = v end, flush = function() end }
    end }
    package.loaded["apps/filemanager/filemanagerutil"] = { saveSummary = function(ds, summary)
        ds:saveSetting("summary", summary); ds:flush(); return ds end }
    package.loaded["ui/widget/booklist"] = {}
    local real, calls = Data.recordClosedBook, {}
    Data.recordClosedBook = function(fp, summary, title, md5)
        calls[#calls + 1] = { fp = fp, status = summary and summary.status, title = title, md5 = md5 }
        return true
    end
    check("setBookStatus complete -> finished log updated with title and md5",
        Data.setBookStatus("/b/dune.epub", "complete") == true and #calls == 1 and calls[1].fp == "/b/dune.epub"
        and calls[1].status == "complete" and calls[1].title == "Dune" and calls[1].md5 == "m9")
    check("setBookStatus reading -> log told too (the entry goes)",
        Data.setBookStatus("/b/dune.epub", "reading") == true and #calls == 2 and calls[2].status == "reading")
    Data.recordClosedBook = function() error("log non scrivibile") end
    check("setBookStatus: a failing log does not undo the status",
        Data.setBookStatus("/b/dune.epub", "complete") == true and store.summary.status == "complete")
    store.doc_props = { title = "" }
    Data.recordClosedBook = function(_, _, title) calls[#calls + 1] = { title = title } end
    Data.setBookStatus("/b/dune.epub", "complete")
    check("setBookStatus: empty title passed as nil", calls[#calls].title == nil)
    Data.recordClosedBook = real
    for _, n in ipairs(names) do package.loaded[n] = saved[n] end
end

do -- 4.10.7: Glue.installHooks calls the plugin's installer, errors contained
    local G = require("librimela/standalone/glue")
    local n = 0
    G.installHooks({ installStandaloneHooks = function() n = n + 1 end })
    G.installHooks({ installStandaloneHooks = function() error("boom") end })
    G.installHooks({})
    G.installHooks(nil)
    check("glue: installHooks calls the plugin, contains errors, tolerates old plugins", n == 1)
end

print("== Interruttori del ridisegno condivisi (A-06)")
do
    local Settings = require("librimela/settings")
    local Router = require("librimela/standalone/router")
    local RT = require("librimela/reader_tab")
    local TMR = require("librimela/touch_menu")
    local CP = require("librimela/config_panel")
    local function all() return RT.enabled(), TMR.enabled(), CP.enabled() end
    Router.setMode("standalone")
    Settings.save("enabled", true)
    local a, b, c = all()
    check("switch: standalone and enabled -> the three hooks act", a and b and c)
    Settings.save("menu_restyle", false)
    a, b, c = all()
    check("switch: one key off turns off only its hook", a and not b and c)
    Settings.save("menu_restyle", nil)
    Settings.save("enabled", false)
    a, b, c = all()
    check("switch: plugin disabled -> none acts", not a and not b and not c)
    Settings.save("enabled", true)
    Settings.save("ui_mode", "simpleui") -- left by 4.10.22: read as the native interface
    a, b, c = all()
    check("guard: switch: the old SimpleUI mode -> none acts", not a and not b and not c)
    Router.setMode("native")
    check("switch: native mode -> none acts", not RT.enabled() and not TMR.enabled() and not CP.enabled())
    check("switch: native mode -> a missing key is off too", Settings.standaloneSwitch("no_such_switch") == false)
    Router.setMode("standalone")
    check("switch: a missing key counts as on", Settings.standaloneSwitch("no_such_switch") == true)
end

print("== Riconciliazione finale (4.10.10): griglia in orizzontale, scheda scorrevole, «Aggiornati»")
do
    -- load a UI module with every KOReader widget stubbed (only its pure functions are used)
    local function stub()
        local t = {}
        t.extend = function(_, o) return setmetatable(o or {}, { __index = t }) end
        t.new = t.extend
        return setmetatable(t, { __index = function() return function() return {} end end })
    end
    local function loadUi(path)
        local real_require = require
        require = function(m)
            if m:find("^librimela/") and m ~= "librimela/ui" then return real_require(m) end
            local ok, mod = pcall(real_require, m)
            if ok and type(mod) == "table" then return mod end
            return stub()
        end
        local ok, mod = pcall(function() return assert(loadfile(PLUGIN .. path))() end)
        require = real_require
        return ok and mod or nil, mod
    end
    -- 4.14.2: the top strip of the reading controls stops where the text starts (it was
    -- 60 tall whatever the book and covered half of the first line with a small margin)
    do
        local Ctl, cerr = loadUi("/librimela/controls.lua")
        check("4.14.2 controls.lua loads for topRoom", Ctl and type(Ctl.topRoom) == "function", cerr)
        if Ctl and Ctl.topRoom then
            local function doc(top, header, provider, mode)
                return { document = { provider = provider or "crengine",
                    getPageMargins = function() return { left = 10, top = top, right = 10, bottom = 20 } end,
                    getHeaderHeight = function() return header end },
                    view = { view_mode = mode or "page" } }
            end
            check("4.14.2 topRoom: KOReader's header plus the top margin",
                Ctl.topRoom(doc(40, 66)) == 106 and Ctl.topRoom(doc(40, 0)) == 40)
            check("4.14.2 topRoom: nothing for scroll mode and PDF",
                Ctl.topRoom(doc(40, 66, "crengine", "scroll")) == nil and Ctl.topRoom(doc(40, 66, "mupdf")) == nil)
            check("4.14.2 topBandHeight: lower with less room, never under the minimum",
                Ctl.topBandHeight(135, 106, 60) == 106 and Ctl.topBandHeight(135, 300, 60) == 135
                and Ctl.topBandHeight(135, 20, 60) == 60 and Ctl.topBandHeight(135, nil, 60) == 135)
            local fc = io.open(PLUGIN .. "/librimela/controls.lua", "r")
            local src = fc and fc:read("*a") or ""
            if fc then fc:close() end
            check("4.14.2 the top strip uses topRoom", src:find("height_px = top_h", 1, true) ~= nil
                and src:find("Controls.topBandHeight(UI.px(UI.SIZE.band_h), Controls.topRoom(ui)", 1, true) ~= nil)
        end
    end
    local Lib, err = loadUi("/librimela/standalone/library.lua")
    check("library.lua loads for gridFit", Lib and type(Lib.gridFit) == "function", err)
    if Lib and Lib.gridFit then
        local px = function(v) return v end
        local tileHeight = function(width) return math.floor(width * 3 / 2) + px(6) + px(40) end
        -- Colorsoft landscape (1696 wide), 4 columns: Segnalazione 14
        -- natural tile (391 px wide) is 632 px high: more than the 600 px left in landscape
        local w, gap, avail = 1696 - 2 * 30, 24, 600
        local tw, th = Lib.gridFit(w, 4, avail, gap, tileHeight)
        check("Segn. 14: landscape, 4 columns -> the tile row fits above «Pagina 1 di N»", th <= avail, th .. " > " .. avail)
        check("Segn. 14: landscape tiles are shrunk, not cut", tw > 0 and tw < math.floor((w - 3 * gap) / 4))
        local _, _, cg = Lib.gridFit(w, 4, avail, gap, tileHeight)
        check("Segn. 14: the narrower tiles spread over the full width", 4 * tw + 3 * cg <= w and cg >= gap)
        -- portrait: unchanged (the tile keeps its natural width, two rows or more)
        local pw, pavail = 1272 - 60, 1696 - 120 - 54 - 260
        local ptw, pth, pcg = Lib.gridFit(pw, 4, pavail, gap, tileHeight)
        check("portrait, 4 columns: natural width and gap", ptw == math.floor((pw - 3 * gap) / 4) and pcg == gap
            and pth == tileHeight(ptw))
        for _, cols in ipairs({ 3, 5 }) do
            local _, lth = Lib.gridFit(w, cols, avail, gap, tileHeight)
            check("landscape, " .. cols .. " columns: no row taller than the space", lth <= avail)
        end
    end
    -- 4.10.16 (group 4, item 4): Home in landscape kept only «Continua a leggere»: the
    -- shelf needs a tile row in the space left, which a 4-column tile never had
    local Home, herr = loadUi("/librimela/standalone/home.lua")
    check("home.lua loads for shelfGrid", Home and type(rawget(Home, "shelfGrid")) == "function", herr)
    -- 4.16.0 (L-1): the lower head's room spread on the Home
    check("L-1: home.lua has gainedRoom and spread", Home and type(rawget(Home, "spread")) == "function"
        and type(rawget(Home, "gainedRoom")) == "function")
    if Home and rawget(Home, "spread") then
        check("L-1 Home: the old head was 61 (row 50 + 8 + rule 3)", Home.OLD_HEAD_H == 50 + 8 + 3)
        check("L-1 Home: gained room never negative", Home.gainedRoom(61, 45) == 16 and Home.gainedRoom(61, 70) == 0
            and Home.gainedRoom(nil, 10) == 0)
        local a, b, c = { width = 8 }, { width = 4 }, { width = 8 }
        Home.spread({ a, b, c }, 17)
        check("L-1 Home: the gained room spread over the gaps, the rest to the first",
            a.width == 8 + 5 + 2 and b.width == 4 + 5 and c.width == 8 + 5, a.width .. "," .. b.width .. "," .. c.width)
        local d = { width = 8 }
        Home.spread({ d }, 0); Home.spread({}, 20)
        check("L-1 Home: nothing gained or no gaps: unchanged", d.width == 8)
    end
    if Home and rawget(Home, "shelfGrid") then
        local px = function(v) return v end
        local tileHeight = function(width) return math.floor(width * 3 / 2) + px(6) + px(40) end
        local cols, tw, th, rows = Home.shelfGrid(1696 - 60, 420, true, 18, 66, tileHeight)
        check("G4-4: landscape Home -> the shelf is shown (at least one row)", rows >= 1, "rows " .. tostring(rows))
        check("G4-4: landscape Home -> more, narrower columns than in portrait", cols > 4 and tw < (1696 - 60) / 4)
        local pc, ptw, pth, prows = Home.shelfGrid(1272 - 60, 1100, false, 18, 66, tileHeight)
        check("G4-4: portrait Home unchanged: 4 columns, rows that fit", pc == 4 and prows >= 1
            and 66 + prows * pth + (prows - 1) * 18 <= 1100)
        local _, _, _, none = Home.shelfGrid(1272 - 60, 100, false, 18, 66, tileHeight)
        check("G4-4: portrait with no room: no shelf (as before)", none == 0)
        check("G4-4: th is the tile height of tw", th == tileHeight(tw))
    end
    -- group 4, item 6 (D87, 4.10.17): «Da leggere» is a STATUS: only summary.status
    -- changes, progress, bookmarks, highlights and notes stay (4.10.16 called KOReader's
    -- Reset, which deleted them). «Elimina» is KOReader's delete dialog.
    do
        local names = { "docsettings", "apps/filemanager/filemanagerutil", "ui/widget/booklist" }
        local saved = {}
        for _, n in ipairs(names) do saved[n] = package.loaded[n] end
        local sidecar = { last_xpointer = "/body/DocFragment[3]/body/p[7]/text().0", percent_finished = 0.42,
            annotations = { { text = "una evidenziazione", note = "una nota" }, { page = 12 } },
            summary = { status = "reading", rating = 4, note = "mia" } }
        local resets, cache = 0, {}
        package.loaded["docsettings"] = { open = function(_, fp)
            return { file = fp, readSetting = function(_, k) return sidecar[k] end,
                saveSetting = function(_, k, v) sidecar[k] = v end, flush = function() end }
        end }
        package.loaded["apps/filemanager/filemanagerutil"] = {
            saveSummary = function(ds, summary) summary.modified = "2026-12-12"; ds:saveSetting("summary", summary); ds:flush(); return ds end,
            genResetSettingsButton = function() resets = resets + 1; return { callback = function() end } end,
        }
        package.loaded["ui/widget/booklist"] = { setBookInfoCacheProperty = function(fp, k, v) cache[fp] = { k, v } end }
        check("G4-6: Data.markUnread exists", type(Data.markUnread) == "function")
        if type(Data.markUnread) == "function" then
            check("G4-6: «Da leggere» on a book being read -> summary.status «new», cache updated",
                Data.markUnread("/b/x.epub", "reading") == true and sidecar.summary.status == "new"
                and cache["/b/x.epub"] and cache["/b/x.epub"][1] == "status" and cache["/b/x.epub"][2] == "new")
            check("G4-6: progress, highlights, notes and the rest of the summary are kept",
                sidecar.last_xpointer == "/body/DocFragment[3]/body/p[7]/text().0" and sidecar.percent_finished == 0.42
                and #sidecar.annotations == 2 and sidecar.annotations[1].note == "una nota"
                and sidecar.summary.rating == 4 and sidecar.summary.note == "mia")
            check("G4-6: KOReader's Reset is never called", resets == 0)
            check("G4-6: already «Da leggere» -> nothing to do",
                Data.markUnread("/b/y.epub", "new") == false)
            check("G4-6: provider items -> not offered", Data.markUnread(Data.EXT .. "tascabile/x", "reading") == false)
        end
        for _, n in ipairs(names) do package.loaded[n] = saved[n] end
        -- reopening a book marked «Da leggere»: ReaderUI keeps «new» (a known status),
        -- LibriMela turns it into «reading», only that value
        check("G4-6: Data.reopenedStatus exists", type(Data.reopenedStatus) == "function")
        if type(Data.reopenedStatus) == "function" then
            local s1, s2, s3 = { status = "new" }, { status = "complete" }, { status = "abandoned" }
            check("G4-6: reopened «new» -> «reading»; other statuses untouched",
                Data.reopenedStatus(s1, "2026-12-12") == true and s1.status == "reading" and s1.modified == "2026-12-12"
                and Data.reopenedStatus(s2) == false and s2.status == "complete"
                and Data.reopenedStatus(s3) == false and s3.status == "abandoned" and Data.reopenedStatus(nil) == false)
        end
        local main = io.open(PLUGIN .. "/main.lua"):read("*a")
        local rr = main:find("function LibriMela:onReaderReady()", 1, true)
        local en = rr and main:find('Settings.isOn("enabled")', rr, true)
        local call = rr and main:find("reopenedStatus(", rr, true)
        check("G4-6: onReaderReady turns «new» into «reading», even with LibriMela switched off",
            call ~= nil and en ~= nil and call < en)
        -- the Home: «new» goes to the «Da leggere» shelf and out of «Continua a leggere»,
        -- the entry stays in KOReader's history
        local st = { ["/b/a.epub"] = "reading", ["/b/b.epub"] = "new" }
        local function status_of(f) return st[f] end
        local cont, rest = Data.continueSplit({ "/b/b.epub", "/b/a.epub" }, 3, status_of)
        check("G4-6: «Continua a leggere» and Recenti leave out a book marked «Da leggere»",
            #cont == 1 and cont[1] == "/b/a.epub" and #rest == 0)
        local shelf = Data.shelf({ { file = "/b/a.epub", mtime = 2 }, { file = "/b/b.epub", mtime = 1 } },
            { n = 4, unread_only = true, last_read = { ["/b/a.epub"] = 10, ["/b/b.epub"] = 9 }, status_of = status_of })
        check("G4-6: the «Da leggere» shelf shows a book marked «Da leggere» even if it is in the history",
            #shelf == 1 and shelf[1] == "/b/b.epub")
        local data_src = io.open(PLUGIN .. "/librimela/standalone/data.lua"):read("*a")
        local lib_src = io.open(PLUGIN .. "/librimela/standalone/library.lua"):read("*a")
        check("G4-6: no call to KOReader's Reset anywhere in the Libreria",
            data_src:find("genResetSettingsButton", 1, true) == nil and lib_src:find("genResetSettingsButton", 1, true) == nil)
        local Nav = require("librimela/standalone/nav")
        check("G4-6: Nav.deleteBook exists", type(Nav.deleteBook) == "function")
        if type(Nav.deleteBook) == "function" then
            local saved_fm = Nav.fm
            local asked, after
            Nav.fm = function() return { showDeleteFileDialog = function(_, f, post) asked, after = f, post end } end
            local refreshed = 0
            check("G4-6: «Elimina» -> KOReader's own delete dialog (it asks the confirmation)",
                Nav.deleteBook("/b/x.epub", function() refreshed = refreshed + 1 end) == true and asked == "/b/x.epub")
            if after then after() end
            check("G4-6: after the deletion the screen refreshes", refreshed == 1)
            Nav.fm = function() return nil end
            check("G4-6: no file manager -> not offered", Nav.deleteBook("/b/x.epub") == false)
            Nav.fm = saved_fm
        end
        -- S-04: the sheet is in book_actions.lua, shared by every screen
        local src = io.open(PLUGIN .. "/librimela/standalone/book_actions.lua"):read("*a")
        check("G4-6: the book's actions offer «Elimina…» and the status sheet «Da leggere»",
            src:find('"Elimina…"', 1, true) ~= nil and src:find("Data.markUnread(", 1, true) ~= nil)
        -- seen in the emulator: the deleted book stayed in the list (refresh reuses the scan)
        local del = src:find("Nav.deleteBook(fp, function()", 1, true)
        local lsrc = io.open(PLUGIN .. "/librimela/standalone/library.lua"):read("*a")
        local ad = lsrc:find("after_delete = function()", 1, true)
        check("G4-6: after «Elimina» the Libreria scans again", del ~= nil
            and src:find("o.after_delete()", del, true) ~= nil and ad ~= nil
            and lsrc:find("self:load(); self:refresh()", ad, true) ~= nil
            and lsrc:find("self:load(); self:refresh()", ad, true) < ad + 100)
    end
    -- group 4, item 5: «Ordina e filtra» with Tascabile
    do
        local lib = io.open(PLUGIN .. "/librimela/standalone/library.lua"):read("*a")
        local a = lib:find('sheet = Sheet:new{ title = "Ordina e filtra"', 1, true)
        local reset_at = a and lib:find('name = "filters:reset"', a, true)
        local order_at = a and lib:find('sec("Ordina per", items)', a, true)
        check("G4-5: «Azzera i filtri» comes first in the sheet (it was below the fold)",
            reset_at ~= nil and order_at ~= nil and reset_at < order_at)
        check("G4-5: «Disponibilità» on one row (the second row had no label)",
            lib:find('}, 4)', lib:find('sec("Disponibilità"', 1, true) or 1, true) ~= nil
            and lib:find('}, 4)', lib:find('sec("Disponibilità"', 1, true) or 1, true) < (lib:find('sec("Fonte"', 1, true) or 0))
        local sh = io.open(PLUGIN .. "/librimela/sheet.lua"):read("*a")
        check("G4-5: a bottom sheet covers the tab bar beside and below the card",
            sh:find("self.backdrop", 1, true) ~= nil)
    end
    -- group 4, item 11: «Continua a leggere» cards
    do
        local Wd = loadUi("/librimela/standalone/widgets.lua") or {}
        check("G4-11: W.fitSize exists", type(rawget(Wd, "fitSize")) == "function")
        if type(rawget(Wd, "fitSize")) == "function" then
            local fw, fh = Wd.fitSize(318, 227, 196, 294)
            check("G4-11: a landscape cover keeps its shape in a portrait box", fw == 196 and fh == 140)
            fw, fh = Wd.fitSize(200, 300, 196, 294)
            check("G4-11: a portrait cover fills the box", fw == 196 and fh == 294)
        end
        local src = io.open(PLUGIN .. "/librimela/standalone/widgets.lua"):read("*a")
        check("G4-11: W.cover frames the fitted image, not the whole box", src:find("W.fitSize(bw, bh, maxw, maxh)", 1, true) ~= nil)
        -- D98: the big card keeps author and kind under a two-line title and grows instead
        check("G4-11: the kind line stays with a two-line title (D98: the card grows)",
            src:find("if W.hasText(o.kind) then table.insert(by, o.kind) end", 1, true) ~= nil
            and src:find("local inner_h = math.max(ch, info:getSize().h)", 1, true) ~= nil)
    end
    -- group 4, item 8: «min oggi» was 0 in the Home and 1 in Lettura (floor vs round)
    do
        check("G4-8: Data.minutes exists", type(Data.minutes) == "function")
        if type(Data.minutes) == "function" then
            check("G4-8: same minutes in the Home and in Lettura", Data.minutes(59) == 1 and Data.formatDuration(59) == "1 min"
                and Data.minutes(29) == 0 and Data.formatDuration(29) == "0 min" and Data.minutes(150) == 3)
        end
        local src = io.open(PLUGIN .. "/librimela/standalone/home.lua"):read("*a")
        check("G4-8: the Home counts with Data.minutes", src:find("Data.minutes(stats.today_secs", 1, true) ~= nil)
    end
    -- group 4, item 9 (D86): history actions stay without confirmation, with a short notice
    do
        local HM = require("librimela/standalone/history_model")
        check("G4-9: notice texts exist", type(HM.removedText) == "function" and type(HM.clearMissingText) == "function")
        if type(HM.clearMissingText) == "function" then
            check("G4-9: «Togli dalla cronologia» -> «Tolto dalla cronologia»", HM.removedText() == "Tolto dalla cronologia")
            check("G4-9: nothing missing -> says so", HM.clearMissingText(0) == "Nessun libro da togliere")
            check("G4-9: one / more", HM.clearMissingText(1) == "Tolto 1 libro che non c'è più"
                and HM.clearMissingText(3) == "Tolti 3 libri che non ci sono più")
        end
        local src = io.open(PLUGIN .. "/librimela/standalone/history.lua"):read("*a")
        check("G4-9: history.lua shows the notices, no ConfirmBox", src:find("HM.removedText()", 1, true) ~= nil
            and src:find("HM.clearMissingText(", 1, true) ~= nil and not src:find("ConfirmBox", 1, true))
    end
    -- group 4, item 3 (LM-ui A3): «Mostra tutti nella Libreria» and a collection kept the
    -- saved secondary filters (Cerca counted 9 books, the Libreria showed 1)
    do
        local Router = require("librimela/standalone/router")
        local Nav = require("librimela/standalone/nav")
        local saved_go, saved_lib = Nav.go, Router.state.library
        Nav.go = function() end
        local function filtered()
            return { _restored = true, page = 3, filter = "books", sort = "title", view = "list", status = "reading",
                format = "pdf", collection = "favorites", offline = true, source = "x", new_only = true, device = true }
        end
        Router.state.library = filtered()
        Nav.openCollection(nil, nil, "c1")
        local st = Router.state.library
        check("G4-3: a collection opens on every book of it (status, format, offline, source… cleared)",
            st.collection == "c1" and st.filter == "all" and st.status == "any" and st.format == "any"
            and not st.offline and not st.source and not st.new_only and not st.device and st.page == 1)
        check("G4-3: order and view stay", st.sort == "title" and st.view == "list")
        check("G4-3: Router.clearLibraryFilters exists (one helper for Cerca and the collections)",
            type(Router.clearLibraryFilters) == "function")
        if type(Router.clearLibraryFilters) == "function" then
            st = filtered()
            Router.clearLibraryFilters(st)
            check("G4-3: clearLibraryFilters clears query and collection too", st.query == nil and st.collection == nil
                and st.status == "any" and st.sort == "title")
        end
        local src = io.open(PLUGIN .. "/librimela/standalone/search.lua"):read("*a")
        check("G4-3: «Mostra tutti nella Libreria» clears the saved filters first",
            src:find("Router.clearLibraryFilters(st)", 1, true) ~= nil)
        Nav.go, Router.state.library = saved_go, saved_lib
    end
    -- group 4, item 2 (LM-ui A4): «‹ Lettura» and Back go back to the tab Lettura was
    -- opened from (Altro), not always to the Home
    local Ins, ierr = loadUi("/librimela/standalone/insights.lua")
    check("insights.lua loads for backTab", Ins and type(rawget(Ins, "backTab")) == "function", ierr)
    if Ins and rawget(Ins, "backTab") then
        local Nav = require("librimela/standalone/nav")
        Nav.setParent("insights", "more")
        check("G4-2: Lettura opened from Altro -> back to Altro", Ins.backTab() == "more")
        Nav.setParent("insights", "home")
        check("G4-2: Lettura opened from the Home -> back to the Home", Ins.backTab() == "home")
        Nav.setParent("insights", nil)
        check("G4-2: no origin known -> the Home", Ins.backTab() == "home")
    end
    -- review LM-ui M2 (4.10.19): one dithering rule, UI.dither, asked by every screen
    -- through UI.refresh; has_images starts again from false at every build
    do
        local UIm = loadUi("/librimela/ui.lua") or {}
        check("M2: UI.dither and UI.refresh exist",
            type(rawget(UIm, "dither")) == "function" and type(rawget(UIm, "refresh")) == "function")
        if type(rawget(UIm, "dither")) == "function" then
            local saved_c = UIm.colorOn
            UIm.colorOn = function() return false end
            check("M2: grey screen, no images -> no dithering", UIm.dither({}) == false and UIm.dither(nil) == false)
            check("M2: images -> dithering", UIm.dither({ has_images = true }) == true)
            UIm.colorOn = function() return true end
            check("M2: colour rendering -> dithering (the accent is coloured)", UIm.dither({}) == true)
            UIm.colorOn = saved_c
        end
        local function read(f)
            local fh = io.open(PLUGIN .. "/librimela/" .. f)
            local s = fh and fh:read("*a") or ""; if fh then fh:close() end
            return s
        end
        for _, f in ipairs({ "search", "more", "library", "history", "booklist", "home", "insights", "updates" }) do
            local s = read("standalone/" .. f .. ".lua")
            check("M2: " .. f .. ".lua refreshes through UI.refresh",
                s:find('UI.refresh(self, "ui"', 1, true) ~= nil and s:find('UI.refresh(self, "flashui")', 1, true) ~= nil
                and not s:find('setDirty(self, "ui"', 1, true) and not s:find('setDirty(self, "flashui"', 1, true)
                and not s:find('return "ui", self.dimen', 1, true) and not s:find('return "flashui", self.dimen', 1, true))
        end
        for _, f in ipairs({ "search", "library", "history", "booklist", "home" }) do
            local s = read("standalone/" .. f .. ".lua")
            check("M2: " .. f .. ".lua notes its covers and forgets them at every build",
                s:find("self.has_images = true", 1, true) ~= nil and s:find("self.has_images = false", 1, true) ~= nil)
        end
        check("M2: the drawer asks UI.dither for its refresh (it shows the cover)",
            read("reader_tab.lua"):find('require("librimela/ui").dither({ has_images', 1, true) ~= nil)
    end
    -- review LM-ui B5 (4.10.19): UI.face has no dead argument; one indexMissing
    -- (W.indexMissing) for the four screens with covers
    do
        local fh = io.open(PLUGIN .. "/librimela/ui.lua"); local us = fh:read("*a"); fh:close()
        check("B5: UI.face has no dead «bold» argument", not us:find('bold and "cfont" or "cfont"', 1, true)
            and us:find("function UI.face(size)", 1, true) ~= nil)
        local Wd = loadUi("/librimela/standalone/widgets.lua") or {}
        check("B5: W.indexMissing exists", type(rawget(Wd, "indexMissing")) == "function")
        for _, f in ipairs({ "home", "library", "history", "booklist" }) do
            local h = io.open(PLUGIN .. "/librimela/standalone/" .. f .. ".lua"); local s = h:read("*a"); h:close()
            check("B5: " .. f .. ".lua uses W.indexMissing, no copy of the poll",
                s:find("W.indexMissing(self", 1, true) ~= nil and not s:find("Data.isIndexing()", 1, true))
        end
        if type(rawget(Wd, "indexMissing")) == "function" then
            local UIM = package.loaded["ui/uimanager"]
            local D = require("librimela/standalone/data")
            local saved = { UIM.scheduleIn, D.indexInBackground, D.isIndexing, Wd.px }
            Wd.px = function(v) return v end
            local queue, asked, busy = {}, 0, true
            UIM.scheduleIn = function(_, _, f) queue[#queue + 1] = f end
            D.indexInBackground = function(files) asked = asked + #files; return true end
            D.isIndexing = function() return busy end
            local refreshed, done = 0, 0
            local scr = { missing = { "/a", "/b" }, _shown = true, refresh = function() refreshed = refreshed + 1 end }
            Wd.indexMissing(scr, function() done = done + 1 end)
            Wd.indexMissing(scr) -- already indexing: nothing new
            check("B5: two missing covers asked once, one poll scheduled", asked == 2 and #queue == 1 and scr._indexing)
            table.remove(queue, 1)()
            check("B5: still indexing -> polls again, no refresh", #queue == 1 and refreshed == 0)
            busy = false
            table.remove(queue, 1)()
            check("B5: job done -> the screen's own step, then refresh", done == 1 and refreshed == 1 and not scr._indexing)
            local closed = { missing = { "/c" }, _shown = true, refresh = function() refreshed = refreshed + 1 end }
            Wd.indexMissing(closed)
            closed._shown = false
            table.remove(queue, 1)()
            check("B5: screen closed meanwhile -> no refresh", refreshed == 1 and #queue == 0)
            Wd.indexMissing({ missing = {}, _shown = true })
            check("B5: nothing missing -> nothing asked", asked == 3 and #queue == 0)
            UIM.scheduleIn, D.indexInBackground, D.isIndexing, Wd.px = saved[1], saved[2], saved[3], saved[4]
        end
    end
    -- review of group 4, problems 3-4 (4.10.17): a ScrollableContainer about to be
    -- replaced frees its canvas (its free() does not), and the Home keeps its place
    do
        local UIm = loadUi("/librimela/ui.lua") or {}
        check("R3: UI.releaseScroller and UI.restoreScroll exist",
            type(rawget(UIm, "releaseScroller")) == "function" and type(rawget(UIm, "restoreScroll")) == "function")
        if type(rawget(UIm, "releaseScroller")) == "function" and type(rawget(UIm, "restoreScroll")) == "function" then
            local freed = 0
            local function fakeSc(content_h, box_h, y)
                return { _bb = { free = function() freed = freed + 1 end }, dimen = { h = box_h },
                    _scroll_offset_x = 0, _scroll_offset_y = y or 0,
                    { getSize = function() return { w = 10, h = content_h } end },
                    onCloseWidget = function(self) if self._bb then self._bb.free(); self._bb = nil end end,
                    getScrolledOffset = function(self) return { x = self._scroll_offset_x, y = self._scroll_offset_y } end,
                    setScrolledOffset = function(self, p) self._scroll_offset_x, self._scroll_offset_y = p.x, p.y end }
            end
            local old = fakeSc(2000, 800, 600)
            local off = UIm.releaseScroller(old)
            check("R3: the old scroller's canvas is freed, its offset returned",
                freed == 1 and old._bb == nil and off ~= nil and off.y == 600)
            check("R3: nothing to free -> no error", UIm.releaseScroller(nil) == nil)
            local new = fakeSc(2000, 800)
            UIm.restoreScroll(new, off)
            check("R4: the new scroller starts where the old one was", new._scroll_offset_y == 600)
            local short = fakeSc(1000, 800)
            UIm.restoreScroll(short, off)
            check("R4: never past the end of a shorter content", short._scroll_offset_y == 200)
        end
        -- 4.10.19 (review LM-ui A1): the sheets and Altro too
        for _, f in ipairs({ "standalone/home.lua", "standalone/insights.lua", "standalone/updates.lua", "config_panel.lua",
            "sheet.lua", "standalone/more.lua" }) do
            local src = io.open(PLUGIN .. "/librimela/" .. f):read("*a")
            check("R3: " .. f .. " frees the scroller it replaces", src:find("UI.releaseScroller(", 1, true) ~= nil)
        end
        -- review of 4.10.19-21 (open point): Sheet:rebuild and More:refresh themselves, run on a
        -- fake screen: the old scroller's canvas is freed and its place goes to the new one
        if type(rawget(UIm, "releaseScroller")) == "function" then
            local uiFake = setmetatable({ releaseScroller = UIm.releaseScroller, restoreScroll = UIm.restoreScroll,
                refresh = function() end }, { __index = function() return function() return {} end end })
            local real_require = require
            require = function(m)
                if m == "librimela/ui" then return uiFake end
                if m:find("^librimela/") then return real_require(m) end
                local ok, mod = pcall(real_require, m)
                if ok and type(mod) == "table" then return mod end
                return stub()
            end
            local okS, SheetM = pcall(function() return assert(loadfile(PLUGIN .. "/librimela/sheet.lua"))() end)
            local okM, MoreM = pcall(function() return assert(loadfile(PLUGIN .. "/librimela/standalone/more.lua"))() end)
            require = real_require
            local freed = 0
            local function sc(y)
                return { _bb = {}, dimen = { h = 800 }, _y = y or 0,
                    { getSize = function() return { w = 10, h = 2000 } end },
                    onCloseWidget = function(self) if self._bb then freed = freed + 1; self._bb = nil end end,
                    getScrolledOffset = function(self) return { x = 0, y = self._y } end,
                    setScrolledOffset = function(self, p) self._y = p.y end }
            end
            if okS and type(SheetM) == "table" and type(SheetM.rebuild) == "function" then
                local old = sc(450)
                local fake = { scroller = old, free = function() end, init = function() end, area = function() return nil end }
                local UIMt = package.loaded["ui/uimanager"]
                local had = type(UIMt) == "table" and rawget(UIMt, "setDirty")
                if type(UIMt) == "table" and not had then UIMt.setDirty = function() end end
                SheetM.rebuild(fake)
                if type(UIMt) == "table" and not had then UIMt.setDirty = nil end
                check("A1: Sheet:rebuild frees the old scroller's canvas and keeps its place for the new one",
                    freed == 1 and old._bb == nil and fake.scroller == nil and fake._scroll_offset
                    and fake._scroll_offset.y == 450)
            else
                check("A1: sheet.lua loads for the rebuild test", false, tostring(SheetM))
            end
            if okM and type(MoreM) == "table" and type(MoreM.refresh) == "function" then
                freed = 0
                local old, new = sc(300), sc(0)
                local fake = { cropping_widget = old, free = function() end }
                fake.build = function(self) self.cropping_widget = new end
                MoreM.refresh(fake)
                check("A1: More:refresh frees the old scroller's canvas, the new one starts at its place",
                    freed == 1 and old._bb == nil and fake.cropping_widget == new and new._y == 300)
            else
                check("A1: more.lua loads for the refresh test", false, tostring(MoreM))
            end
        end
        local home = io.open(PLUGIN .. "/librimela/standalone/home.lua"):read("*a")
        check("R4: the Home keeps its scroll position on refresh", home:find("UI.restoreScroll(", 1, true) ~= nil)
    end
    -- review LM-ui B4 (4.10.18): Cerca, Cronologia and Altro say so when they fail to open
    for _, s in ipairs({ { "search", "Cerca" }, { "history", "Cronologia" }, { "more", "Altro" },
        { "updates", "Aggiornamenti" } }) do -- 4.10.20: Aggiornamenti too (review of block A, problem 4)
        local M, lerr = loadUi("/librimela/standalone/" .. s[1] .. ".lua")
        if M then
            M.new = function() error("boom") end
            shown = {}
            local r = M.open({})
            local msg = shown[#shown]
            check("B4: " .. s[2] .. " that fails to open says so", r == nil and msg ~= nil and msg.kind == "info"
                and type(msg.text) == "string" and msg.text:find(s[2], 1, true) ~= nil, msg and msg.text)
        else
            check("B4: " .. s[1] .. ".lua loads", false, lerr)
        end
    end
    -- group 4, item 1: «Lettura» and the Home scroll above the tab bar when taller
    for _, f in ipairs({ "insights", "home", "updates" }) do
        local src = io.open(PLUGIN .. "/librimela/standalone/" .. f .. ".lua"):read("*a")
        check("G4-1: " .. f .. ".lua: content taller than the space scrolls above the tab bar",
            src:find("W.scrollIfTaller(", 1, true) ~= nil and src:find("self.cropping_widget", 1, true) ~= nil)
    end
    do
        local UIb = loadUi("/librimela/ui.lua")
        check("4.13 band: the centred text leaves room for the wider button on both sides",
            UIb and UIb.bandTextWidth and UIb.bandTextWidth(1000, 120, 200, 20, 8) == 1000 - 2 * 228
            and UIb.bandTextWidth(1000, 300, 0, 20, 8) == 1000 - 2 * 328 and UIb.bandTextWidth(300, 200, 200, 20, 8) == 0)
    end
    -- 4.13 «Mela × giornale» for Altro and «Spegni, riavvia»: the lists are rules, not
    -- rounded cards (a black rule on top, grey rules between and under the rows)
    do
        local f = io.open(PLUGIN_DIR .. "/librimela/ui.lua", "r")
        local usrc = f and f:read("*a") or ""
        if f then f:close() end
        local function body(name)
            local i = usrc:find("function " .. name .. "(o)", 1, true)
            local j = i and usrc:find("\nend\n", i, true)
            return i and j and usrc:sub(i, j) or ""
        end
        local g, ac = body("UI.group"), body("UI.actionCard")
        check("4.13 lists: UI.group and UI.actionCard have no rounded frame, a black rule on top",
            g ~= "" and ac ~= "" and not g:find("radius", 1, true) and not ac:find("radius", 1, true)
            and g:find("UI.listRule", 1, true) ~= nil and ac:find("UI.listRule", 1, true) ~= nil)
        local fc = io.open(PLUGIN_DIR .. "/librimela/controls.lua", "r")
        local csrc = fc and fc:read("*a") or ""
        if fc then fc:close() end
        check("4.13 «Spegni, riavvia» is a sheet with its title, no «Annulla» pill",
            csrc:find('"librimela/sheet"):extend{', 1, true) ~= nil and csrc:find('self.title = Controls.powerTitle(actions)', 1, true) ~= nil
            and csrc:find('label = "Annulla"', 1, true) == nil)
    end
    -- review of the 4.12.0 code: UI.iconPx takes pixels and does not scale them again
    -- (a mutation that scaled them survived; the ✓ of 4.12.0 was scaled twice)
    do
        local scr = require("device").screen
        local s_s, s_iw = scr.scaleBySize, package.loaded["ui/widget/iconwidget"]
        scr.scaleBySize = function(_, v) return math.floor(v * 2.4 + 0.5) end
        package.loaded["ui/widget/iconwidget"] = { new = function(_, o) return o end }
        local UIx = loadUi("/librimela/ui.lua")
        local a1 = UIx and UIx.iconPx and UIx.iconPx("check", 30)
        local a2 = UIx and UIx.icon and UIx.icon("check", 30)
        package.loaded["ui/widget/iconwidget"], scr.scaleBySize = s_iw, s_s
        check("4.13 UI.iconPx: pixels as given; UI.icon: scaled once",
            a1 and a1.width == 30 and a2 and a2.width == 72, tostring(a1 and a1.width) .. " " .. tostring(a2 and a2.width))
    end
    -- review of the 4.12.0 code: an error in our painting (tab faces of the top menu,
    -- the dictionary's frame) must not stop KOReader: KOReader's look is drawn instead
    local Hk = loadUi("/librimela/hooks.lua")
    check("4.13 guardPaint exists", Hk and type(Hk.guardPaint) == "function")
    if Hk and Hk.guardPaint then
        local log = {}
        local obj = {}
        local paint = Hk.guardPaint(function(self, bb, x) table.insert(log, "mine" .. x); if x > 1 then error("boom") end end,
            function(self, bb, x) table.insert(log, "native" .. x) end, "test")
        local ok1 = pcall(paint, obj, nil, 1)
        local ok2 = pcall(paint, obj, nil, 2)
        local ok3 = pcall(paint, obj, nil, 3)
        check("4.13 guardPaint: ours while it works; after an error KOReader's, never ours again, no error out",
            ok1 and ok2 and ok3 and table.concat(log, ",") == "mine1,mine2,native2,native3", table.concat(log, ","))
    end
    local Goto, gerr = loadUi("/librimela/goto_sheet.lua")
    do
        local f = io.open(PLUGIN_DIR .. "/librimela/sheet.lua", "r")
        local src = f and f:read("*a") or ""
        if f then f:close() end
        check("4.13 drawer: its black rule is inside the area repainted (no rule left on the page)",
            src:find("self.backdrop = nil", 1, true) == nil
            and src:find("VerticalGroup:new{ align = \"left\", self.frame, edge } }\n        self[1] = self.backdrop", 1, true) ~= nil)
    end
    check("4.12.0 goto_sheet.lua loads", Goto and type(Goto.target) == "function", gerr)
    if Goto and Goto.target then
        check("4.12.0 Vai a: keypad digits, no leading 0, at most the page's digits, ⌫",
            Goto.type("", "0", 3) == "" and Goto.type("1", "2", 3) == "12" and Goto.type("123", "4", 3) == "123"
            and Goto.type("12", "back", 3) == "1" and Goto.type("", "back", 3) == "")
        local d = { page = 50, pages = 200, ticks = { 1, 11, 39, 97 } }
        check("4.12.0 Vai a: page, percentage and chapter to a page",
            Goto.target("page", "128", d) == 128 and Goto.target("page", "999", d) == 200
            and Goto.target("percent", "50", d) == 100 and Goto.target("percent", "0", d) == 1
            and Goto.target("chapter", "3", d) == 39 and Goto.target("chapter", "9", d) == nil
            and Goto.target("page", "", d) == nil)
        check("4.12.0 Vai a: what is shown before typing", Goto.shown("page", d) == "50"
            and Goto.shown("percent", d) == "25" and Goto.shown("chapter", d) == "3"
            and Goto.unit("page", d) == "di 200" and Goto.unit("chapter", d) == "di 4" and Goto.unit("percent", d) == "%")
        check("4.12.0 Vai a: digits per mode", Goto.maxLen("page", 312) == 3 and Goto.maxLen("percent", 312) == 3
            and Goto.maxLen("chapter", 312, 12) == 2)
        check("4.12.0 Vai a: chapter of a page", Goto.chapterOf(d.ticks, 1) == 1 and Goto.chapterOf(d.ticks, 120) == 4
            and Goto.chapterOf(nil, 3) == nil)
        -- review of the 4.12.0 code: «Vai» with nothing typed moved the page (the
        -- percent rounded, the chapter's start): it only closes now
        check("4.13 Vai a: «Vai» with nothing typed goes nowhere", type(Goto.goTarget) == "function"
            and Goto.goTarget("percent", "", d) == nil and Goto.goTarget("chapter", "", d) == nil
            and Goto.goTarget("page", "", d) == nil and Goto.goTarget("page", "12", d) == 12
            and Goto.goTarget("chapter", "2", d) == 11)
        -- publisher's page numbers and hidden flows: KOReader's own window knows them
        local function fakeUi(labels, flows)
            return { pagemap = { wantsPageLabels = function() return labels end },
                document = { hasHiddenFlows = function() return flows end } }
        end
        check("4.13 Vai a: KOReader's window for publisher pages and hidden flows", type(Goto.useNative) == "function"
            and Goto.useNative(fakeUi(true, false)) and Goto.useNative(fakeUi(false, true))
            and not Goto.useNative(fakeUi(false, false)) and not Goto.useNative({ document = {} }))
        -- «Torna a p. N»: the place left goes on KOReader's stack once, before the first jump
        local calls = {}
        local ui = { link = { addCurrentLocationToStack = function() table.insert(calls, "stack") end } }
        local jump = type(Goto.jumper) == "function"
            and Goto.jumper(ui, {}, function(p) table.insert(calls, "goto" .. p) end) or function() end
        jump(5); jump(9)
        check("4.13 Vai a: the place left is saved once, before the first jump (Torna a p. N)",
            table.concat(calls, ",") == "stack,goto5,goto9", table.concat(calls, ","))
        -- «Fissa pagina» and «Vai alla pagina fissata» of KOReader's window
        local pinned = { doc_settings = { has = function(_, k) return k == "pinned_page" end } }
        check("4.13 Vai a: a pinned page is known", type(Goto.hasPinned) == "function" and Goto.hasPinned(pinned)
            and not Goto.hasPinned({ doc_settings = { has = function() return false end } }) and not Goto.hasPinned({}))
    end
    local Sheet, serr = loadUi("/librimela/sheet.lua")
    check("sheet.lua loads for maxContentHeight", Sheet and type(Sheet.maxContentHeight) == "function", serr)
    if Sheet and Sheet.maxContentHeight then
        local px = function(v) return v end
        check("sheet 4.12.0: content space = screen minus the page left visible, heavy rule, title row and paddings",
            Sheet.maxContentHeight(1272, 46, px) == 1272 - Sheet.TOP_ROOM - 3 - 6 - 46 - 6 - 16)
        local Tk = dofile(PLUGIN .. "/librimela/tokens.lua")
        -- 4.16.0 (L-1): the lower head (row 32 + 6); widgets.lua takes its row from the tokens
        check("4.14.4 / L-1 sheet: a tall sheet stops on the rule under the screen title, not across the title",
            Sheet.TOP_ROOM == 6 + 30 + Tk.LENGTH.head_row + Tk.LENGTH.head_gap and Sheet.TOP_ROOM == 74
            and io.open(PLUGIN .. "/librimela/standalone/widgets.lua"):read("*a"):find("W.LARGE_HEAD_H = T.LENGTH.head_row\nW.HEAD_GAP = T.LENGTH.head_gap", 1, true) ~= nil,
            Sheet.TOP_ROOM)
        local ssrc = io.open(PLUGIN .. "/librimela/sheet.lua"):read("*a")
        check("sheet 4.12.0: no grab handle nor rounded card, a straight heavy rule as wide as the screen",
            not ssrc:find("radius", 1, true) and not ssrc:find("handle", 1, true)
            and ssrc:find("UI.Block:new{ width = sw, height = UI.px(Tok.LENGTH.rule_heavy)", 1, true) ~= nil)
    end
    local src = io.open(PLUGIN .. "/librimela/sheet.lua"):read("*a")
    check("sheet: content taller than the space scrolls inside the card (ScrollableContainer)",
        src:find("size.h > max_h", 1, true) ~= nil and src:find("ScrollableContainer:new{", 1, true) ~= nil
        and src:find("build(inner - sbw)", 1, true) ~= nil)
    check("sheet: a rebuild keeps the scrolled place (4.10.19: through UI.releaseScroller/restoreScroll)",
        src:find("self._scroll_offset = UI.releaseScroller(self.scroller)", 1, true) ~= nil
        and src:find("UI.restoreScroll(content, self._scroll_offset)", 1, true) ~= nil)

    -- «Aggiornati» (Content API MINOR 2: updated_time)
    local Data = require("librimela/standalone/data")
    local R = require("librimela/content/registry")
    check("Content API MINOR 2 (updated_time)", R.MINOR >= 2)
    local has
    for _, s in ipairs(Data.SORTS) do if s == "updated" then has = true end end
    check("sort «Aggiornati» offered", has and Data.SORT_LABELS.updated == "Aggiornati")
    local ltr = function() return nil end
    local items = {
        { file = "/b/a.cbz", title = "A", mtime = 100, updated = 500 },
        { file = "/b/b.cbz", title = "B", mtime = 900 },               -- no updated_time: added date
        { file = "/b/c.cbz", title = "C", mtime = 50, updated = 1000 },
        { file = "/b/d.cbz", title = "D", mtime = 500 },               -- tie with A: by title
    }
    local out = Data.arrange(items, nil, "updated", nil, nil, ltr)
    local order = {}
    for i, it in ipairs(out) do order[i] = it.title end
    check("«Aggiornati»: newest content first, added date when missing, title on ties",
        table.concat(order) == "CBAD", table.concat(order))
    -- INV-060: one «Esplora» only, even with Tascabile seen twice
    local Nav = require("librimela/standalone/nav")
    local saved_has = Nav.hasTascabile
    Nav.hasTascabile = function() return true end
    local n = 0
    for _, t in ipairs(Nav.tabs()) do if t.id == "explore" or t.label == "Esplora" or t.text == "Esplora" then n = n + 1 end end
    Nav.hasTascabile = saved_has
    check("INV-060: the tab bar has exactly one «Esplora»", n == 1, n)
end

print("== Copertine: miniatura troppo piccola estratta di nuovo (4.10.12)")
do
    local Data = require("librimela/standalone/data")
    local saved = package.loaded["bookinfomanager"]
    local function bb(w, h)
        return { getWidth = function() return w end, getHeight = function() return h end, getType = function() return "bb8" end }
    end
    local cache = {
        ["/b/small.epub"] = { has_cover = true, cover_w = 120, cover_h = 180, orig_w = 1000 },
        ["/b/big.epub"] = { has_cover = true, cover_w = 400, cover_h = 600, orig_w = 1000 },
        ["/b/tiny.epub"] = { has_cover = true, cover_w = 100, cover_h = 150, orig_w = 100 },
    }
    local jobs = {}
    local BIM = {}
    function BIM:getBookInfo(fp)
        local c = cache[fp]
        if not c then return nil end
        return { has_cover = c.has_cover, cover_w = c.cover_w, cover_h = c.cover_h, orig_w = c.orig_w, cover_bb = bb(c.cover_w, c.cover_h) }
    end
    function BIM.isCachedCoverInvalid(bi, specs) -- as Cover Browser: bigger thumbnail possible and needed
        return bi.orig_w > bi.cover_w and bi.cover_w < specs.max_cover_w
    end
    function BIM:extractInBackground(list) table.insert(jobs, list); return true end
    package.loaded["bookinfomanager"] = BIM
    Data._cover_want, Data._cover_tried = {}, {}
    local _, stale = Data.cover("/b/small.epub", 300, 450)
    check("thumbnail smaller than the cell -> to index again", stale == true)
    local _, stale2 = Data.cover("/b/big.epub", 300, 450)
    check("thumbnail big enough -> not again", not stale2)
    local _, stale3 = Data.cover("/b/tiny.epub", 300, 450)
    check("original image already small -> not again", not stale3)
    check("index: the job asks at least the size of the cell",
        Data.indexInBackground({ "/b/small.epub" }, 200, 300) and jobs[1][1].cover_specs.max_cover_w == 300
            and jobs[1][1].cover_specs.max_cover_h == 450, jobs[1] and jobs[1][1].cover_specs.max_cover_w)
    local _, again = Data.cover("/b/small.epub", 300, 450)
    check("same size asked once per session (no loop if the new one is not bigger)", not again)
    local _, wider = Data.cover("/b/small.epub", 360, 540)
    check("a wider cell asks again", wider == true)
    Data.indexInBackground({ "/b/other.epub" }, 200, 300)
    check("index: other books keep the given size", jobs[2][1].cover_specs.max_cover_w == 200)
    function BIM:extractInBackground() return false end -- e.g. another job running
    Data._cover_want, Data._cover_tried = {}, {}
    Data.cover("/b/small.epub", 300, 450)
    Data.indexInBackground({ "/b/small.epub" }, 200, 300)
    local _, retry = Data.cover("/b/small.epub", 300, 450)
    check("no job started -> asked again later", retry == true and Data._cover_want["/b/small.epub"] ~= nil)
    package.loaded["bookinfomanager"] = saved
    Data._cover_want, Data._cover_tried = {}, {}
    for _, f in ipairs({ "library", "home", "history", "booklist" }) do
        local fh = io.open(PLUGIN_DIR .. "/librimela/standalone/" .. f .. ".lua", "r")
        local src = fh and fh:read("*a") or ""; if fh then fh:close() end
        check(f .. ": a stale thumbnail goes to the books to index", src:find("indexed) or stale", 1, true) ~= nil)
    end
end

-- review LM-core M7 and M8 (4.10.19): measures with 500 fake entries
print("== Velocità: 500 serie di un fornitore, 500 fumetti (4.10.19)")
do
    local R = require("librimela/content/registry")
    local Data = require("librimela/standalone/data")
    R._reset()
    -- M7: every read of an item's key is counted (a scan of the provider's items reads them all)
    local key_reads = 0
    local function proxy(t)
        return setmetatable({}, {
            __index = function(_, k) if k == "key" then key_reads = key_reads + 1 end return t[k] end,
            __newindex = function(_, k, v) t[k] = v end })
    end
    local list = {}
    for i = 1, 500 do list[i] = proxy({ key = "serie " .. i, title = "Serie " .. i, kind = i % 2 == 0 and "manga" or "comic" }) end
    R.register({ id = "fake", items = function() return list end, open = function() end })
    local entries = Data.externalEntries()
    key_reads = 0
    local t0 = os.clock()
    for _ = 1, 3 do Data.arrange(entries, "manga", "title") end
    local ms = (os.clock() - t0) * 1000
    print(("   M7: 3 x arrange(manga, title), 500 serie: %d letture di chiavi, %.1f ms"):format(key_reads, ms))
    check("M7: 500 series, 3 arrangements -> each key read at most once (an index, not a scan per entry)",
        key_reads <= 500, "key reads " .. key_reads)
    local p, it = Data.extLookup(Data.extPath("fake", "serie 7"))
    check("guard: M7: lookup still finds the item", p and it and it.title == "Serie 7")
    check("guard: M7: unknown key -> nil", Data.extLookup(Data.extPath("fake", "nessuna")) == nil)
    list[501] = proxy({ key = "serie nuova", title = "Serie nuova" })
    R.changed("fake")
    local _, it2 = Data.extLookup(Data.extPath("fake", "serie nuova"))
    check("guard: M7: R.changed -> the index is rebuilt (new item found)", it2 and it2.title == "Serie nuova")
    R._reset()

    -- M8: every open of a sidecar is counted
    local saved = { ds = package.loaded["docsettings"], lfs = package.loaded["libs/libkoreader-lfs"] }
    local opens, rtl, sidecar_mtime = 0, {}, {}
    package.loaded["docsettings"] = {
        hasSidecarFile = function(_, fp) return rtl[fp] ~= nil end,
        findSidecarFile = function(_, fp) if rtl[fp] ~= nil then return fp .. ".sdr/metadata.cbz.lua", "doc" end end,
        open = function(_, fp)
            opens = opens + 1
            return { readSetting = function(_, k) if k == "inverse_reading_order" then return rtl[fp] end end }
        end,
    }
    package.loaded["libs/libkoreader-lfs"] = { attributes = function(path, what)
        local fp = path:match("^(.*)%.sdr/metadata%.cbz%.lua$")
        local a = fp and { mode = "file", modification = sidecar_mtime[fp] or 1, size = 100 }
        if not a then return nil end
        if what then return a[what] end
        return a
    end }
    local comics = {}
    for i = 1, 500 do
        local fp = "/fumetti/volume " .. i .. ".cbz"
        rtl[fp] = i % 3 == 0
        comics[i] = { file = fp, mtime = i }
    end
    Data._rtl_memo = {}
    local t1 = os.clock()
    local got
    for _ = 1, 3 do got = Data.arrange(comics, "manga", "title") end
    local ms2 = (os.clock() - t1) * 1000
    print(("   M8: 3 x arrange(manga), 500 fumetti: %d aperture di sidecar, %.1f ms"):format(opens, ms2))
    check("M8: 500 comics, 3 arrangements -> each sidecar opened once (was 1500)", opens == 500, "opens " .. opens)
    check("guard: M8: the right-to-left ones are still manga", #got == 166)
    rtl["/fumetti/volume 1.cbz"] = true
    sidecar_mtime["/fumetti/volume 1.cbz"] = 2
    check("M8: sidecar saved again (new mtime) -> read again", Data.rtlSetting("/fumetti/volume 1.cbz") == true and opens == 501)
    check("M8: unchanged sidecar -> memo", Data.rtlSetting("/fumetti/volume 1.cbz") == true and opens == 501)
    package.loaded["docsettings"], package.loaded["libs/libkoreader-lfs"] = saved.ds, saved.lfs
end

print("== UI API: the module header and the contract name the same unprotected functions (review LM-core B9, 4.10.21)")
do
    local function read(p) local h = io.open(p, "r"); local t = h and h:read("*a") or ""; if h then h:close() end; return t end
    local src = read(PLUGIN_DIR .. "/librimela/integration/ui.lua")
    local doc = read(PLUGIN_DIR .. "/../../../../docs/development/UI_API.md")
    local header = src:match("^%-%-%[%[%-%-(.-)%]%]") or ""
    local function names(text)
        local set, list = {}, {}
        for n in text:gmatch("`([%a]+)`") do
            if not set[n] then set[n] = true; list[#list + 1] = n end
        end
        table.sort(list)
        return table.concat(list, ",")
    end
    local in_doc = names(doc:match("Non hanno un `pcall` interno(.-)chiama dentro") or "")
    local in_header = names(header:match("No internal pcall in(.-)%.") or "")
    check("guard: B9: the contract lists the unprotected functions", in_doc ~= "", in_doc)
    check("B9: the header names the same ones (no promise of protection everywhere)", in_header == in_doc
        and not header:find("Every entry point", 1, true), in_header)
end

print("== Sources: every librimela module required exists; no SimpleUI code (4.10.26-28, D89)")
-- 4.10.28 (review of 4.10.26): single quotes, dots, hyphens, `require "x"` without
-- brackets and concatenated names ("librimela/" .. m) are seen too
local function strip(src) return (src:gsub("%-%-%[%[.-%]%]", ""):gsub("%-%-[^\n]*", "")) end
local function scanRequires(src)
    local found, dynamic = {}, 0
    local code = strip(src)
    local heads = { "require%s*%(?%s*", "lazy%s*%(%s*", "pcall%s*%(%s*require%s*,%s*" }
    for _, h in ipairs(heads) do
        for q, name in code:gmatch(h .. "([\"'])librimela[/.]([%w_%-%./]*)%1") do
            local _ = q
            if name == "" then dynamic = dynamic + 1
            else found[#found + 1] = "librimela/" .. name:gsub("%.", "/") end
        end
    end
    return found, dynamic
end
do
    local function one(src) local f, d = scanRequires(src); return f[1], d end
    check("P5 scanner: double quotes", one('local X = require("librimela/a_b")') == "librimela/a_b")
    check("P5 scanner: single quotes", one("local X = require('librimela/a')") == "librimela/a")
    check("P5 scanner: dot form", one('local X = require("librimela.content.registry")') == "librimela/content/registry")
    check("P5 scanner: hyphen", one('local X = require("librimela/a-b")') == "librimela/a-b")
    check("P5 scanner: no brackets", one('local X = require "librimela/a"') == "librimela/a")
    check("P5 scanner: pcall(require, …)", one('local ok, X = pcall(require, "librimela/a")') == "librimela/a")
    check("P5 scanner: lazy", one('local X = lazy("librimela/a")') == "librimela/a")
    local _, d = one('pcall(require, "librimela/" .. name); require("librimela/" .. m)')
    check("P5 scanner: concatenated names counted as dynamic", d == 2)
    check("P5 scanner: comments ignored", one('-- require("librimela/gone")\nlocal y = 1') == nil)
end
if type(PLUGIN_FILES) == "table" then
    local have, missing, sui, dynamic_sites = {}, {}, {}, {}
    local OPTIONAL = { ["librimela/defaults_override"] = true } -- loaded in pcall only when a build ships it
    for _, f in ipairs(PLUGIN_FILES) do have[f] = true end
    local function exists(m) return have[m .. ".lua"] or have[m .. "/init.lua"] or OPTIONAL[m] end
    local main_src
    for _, f in ipairs(PLUGIN_FILES) do
        local h = io.open(PLUGIN .. "/" .. f, "r")
        local src = h and h:read("*a") or ""
        if h then h:close() end
        if f == "main.lua" then main_src = src end
        local found, dyn = scanRequires(src)
        for _, m in ipairs(found) do
            if not exists(m) then table.insert(missing, f .. ": " .. m) end
        end
        if dyn > 0 then dynamic_sites[#dynamic_sites + 1] = f .. "×" .. dyn end
        local low = strip(src):lower()
        if low:find("simpleui", 1, true) or low:find("_sui_", 1, true) or low:find("sui_warned", 1, true) then
            table.insert(sui, f)
        end
    end
    -- the dynamic ones: the hook lists of main.lua (installClassHooks, hookStatusLines)
    local lists = {}
    if main_src then
        local code = strip(main_src)
        lists[#lists + 1] = code:match("HOOK_MODULES%s*=%s*(%b{})")
        lists[#lists + 1] = code:match("ipairs%((%b{})%)%s*do%s*local ok, err = pcall%(function%(%) require%(\"librimela/\" %.%. m%)")
    end
    local listed = 0
    for _, l in ipairs(lists) do
        for name in l:gmatch("\"([%w_]+)\"") do
            listed = listed + 1
            local m = "librimela/" .. (name == "config_panel" and "reader_tab" or name)
            if not exists(m) then table.insert(missing, "main.lua (list): " .. m) end
        end
    end
    check("P5: every require/lazy of a librimela module has its file", #missing == 0, table.concat(missing, ", "))
    check("P5: both hook lists of main.lua read (dynamic requires)", #lists == 2 and listed >= 8, #lists .. "/" .. listed)
    -- main.lua: the two hook lists above, plus the preload before an update, whose names
    -- come from the plugin's own folder (LibriMela.moduleNames) and so always exist
    check("P5: the only concatenated requires are the three in main.lua (a new one needs this test)",
        #dynamic_sites == 1 and dynamic_sites[1] == "main.lua×3", table.concat(dynamic_sites, ", "))
    check("4.10.26: no code looks for SimpleUI (comments aside)", #sui == 0, table.concat(sui, ", "))
else
    check("PLUGIN_FILES given by run_tests.py", false)
end

print("== S-13: the house in a book always goes to the Home (UX analysis 14/12/2026)")
print("== UI API MINOR 10: autoUpdateCheck (S-05, review 4.10.37 + 0.43.2, 15/12/2026)")
do
    local API = require("librimela/integration/ui")
    local Settings = require("librimela/settings")
    check("UI API MINOR 10: autoUpdateCheck", (tonumber(API.MINOR) or 0) >= 10 and type(API.autoUpdateCheck) == "function")
    local was = Settings.isOn("auto_update_check")
    Settings.save("auto_update_check", false)
    check("autoUpdateCheck: LibriMela's switch off -> false (the guest's automatic check does not start)",
        API.autoUpdateCheck() == false)
    Settings.save("auto_update_check", true)
    check("autoUpdateCheck: switch on -> true", API.autoUpdateCheck() == true)
    Settings.save("auto_update_check", was)
end

do
    local API = require("librimela/integration/ui")
    local mode0 = Router.isStandalone()
    Router.setMode("standalone")
    Router._reset(); Router.state.started = true
    -- KOReader's "file browser" tab of the reader, shown as the house with the drawer
    local left = 0
    local m = { tab_item_table = { { icon = "appbar.navigation" },
        { icon = "appbar.filebrowser", callback = function() left = left + 1 end } }, last_tab_index = 1 }
    RT.prepare(m, true, ".")
    Router.markReturn("library") -- the book was opened from the Library
    check("S-13: the API says nothing before the house", not API.homeAfterReader())
    m.tab_item_table[3].callback()
    check("S-13: the house still closes the book (KOReader's callback)", left == 1)
    check("S-13: the house asks for the Home, not the Library", Router.state.return_to == "home")
    check("S-13: a guest can ask whether the Home was asked (MINOR 8)",
        (tonumber(API.MINOR) or 0) >= 8 and API.homeAfterReader() == true)
    local show, reason, screen = Router.decideOnFileManager()
    check("S-13: the new FileManager shows the Home", show and reason == "return" and screen == "home")
    check("S-13: the request is used once", not API.homeAfterReader())
    RT.prepare(m, true, ".")
    m.tab_item_table[3].callback()
    check("S-13: the callback is wrapped once (prepare again)", left == 2 and API.homeAfterReader())
    Router._reset(); Router.state.started = true
    -- without the drawer the tab shows KOReader's library icon: it keeps its old way
    local m2 = { tab_item_table = { { icon = "appbar.filebrowser", callback = function() left = left + 1 end } } }
    RT.prepare(m2, false, ".")
    Router.markReturn("library")
    m2.tab_item_table[1].callback()
    check("S-13: no drawer, no house: back where the book was opened", Router.state.return_to == "library"
        and not API.homeAfterReader())
    -- the file manager's own menu is not the reader's
    local m3 = { tab_item_table = { { icon = "appbar.filebrowser", callback = function() left = left + 1 end } } }
    RT.prepare(m3, true, ".", true)
    Router._reset(); Router.state.started = true
    m3.tab_item_table[2].callback()
    check("S-13: the file manager's menu is left alone", not API.homeAfterReader())
    -- the Home action of the book's menu and the gesture ask for it too
    Router._reset(); Router.state.started = true
    Router.markGoHome()
    check("S-13: markGoHome = return home + the API flag", Router.state.return_to == "home" and API.homeAfterReader())
    Router._reset()
    if not mode0 then Router.setMode("native") end
end

print("== S-04: one sheet for a long press on a book, everywhere (14/12/2026)")
do
    local Data = require("librimela/standalone/data")
    local Nav = require("librimela/standalone/nav")
    local Actions = require("librimela/actions")
    local okBA, BA = pcall(require, "librimela/standalone/book_actions")
    check("S-04: the shared sheet exists", okBA and type(BA) == "table" and type(BA.show) == "function", tostring(BA))
    -- widgets that return what they are given, KOReader's stubbed (as loadUi above)
    local cap = {} -- luacheck: ignore 331 (filled by the fake widgets)
    local fakeW = setmetatable({
        coverTile = function(o) cap.tile = o; return o end,
        listRow = function(o) cap.row = o; return o end,
        readingCard = function(o) cap.card = o; return o end, -- D98
        readingRow = function(o) cap.row = o; return o end,
        px = function(v) return v end, hasText = function(v) return type(v) == "string" and v ~= "" end,
    }, { __index = function() return function() return {} end end })
    local function stub()
        local t = {}
        t.extend = function(_, o) return setmetatable(o or {}, { __index = t }) end
        t.new = t.extend
        return setmetatable(t, { __index = function() return function() return {} end end })
    end
    local function load(path)
        local real_require = require
        local W0 = package.loaded["librimela/standalone/widgets"]
        package.loaded["librimela/standalone/widgets"] = fakeW
        require = function(m)
            if m:find("^librimela/") and m ~= "librimela/ui" then return real_require(m) end
            local ok, mod = pcall(real_require, m)
            if ok and type(mod) == "table" then return mod end
            return stub()
        end
        local ok, mod = pcall(function() return assert(loadfile(PLUGIN .. path))() end)
        require = real_require
        package.loaded["librimela/standalone/widgets"] = W0
        return ok and mod or nil, mod
    end
    local saved = { show = Actions.show, fm = Nav.fm, info = Data.bookInfo, ext = Data.isExt, folder = Nav.showInFolder,
        cols = Data.collections, incol = Data.inCollection }
    local shown, folder = {}, {}
    Actions.show = function(o) table.insert(shown, o) end
    Nav.fm = function() return { bookinfo = { show = function() end }, showDeleteFileDialog = function() end } end
    Data.bookInfo = function(fp) return { title = "Dune", kind = "Libro", ext = fp:find("^tascabile:") and true or nil } end
    Data.isExt = function(fp) return fp:find("^tascabile:") ~= nil end
    Data.collections = function() return {} end
    Data.inCollection = function() return false end
    Nav.showInFolder = function(_, _, from) table.insert(folder, from) end
    local function texts()
        local o = shown[#shown]
        if not o then return "" end
        local t = {}
        for _, it in ipairs(o.items or {}) do table.insert(t, it.text) end
        return table.concat(t, "|")
    end
    local SHEET = "Apri|Informazioni sul libro|Aggiungi ai Preferiti|Stato…|Categoria…|Mostra nella cartella|Elimina…"
    local fp = "/b/dune.epub"
    if okBA then
        BA.show(fp, Data.bookInfo(fp), { from = "home" })
        check("S-04: the sheet: open, info, favourites, status, category, folder, delete", texts() == SHEET, texts())
        BA.show("tascabile:op", Data.bookInfo("tascabile:op"), { from = "home" })
        check("S-04: a provider's item: the provider's own actions", folder[#folder] == "home")
    end
    local function screen(path, name)
        local M, err = load(path)
        check("S-04: " .. name .. " loads", M ~= nil, tostring(err))
        return M and setmetatable({ _shown = false }, { __index = M }) or nil
    end
    local Lib = screen("/librimela/standalone/library.lua", "library.lua")
    if Lib then
        cap = {}; shown = {}
        Lib:row({ file = fp }, 500)
        cap.row.hold_callback()
        check("S-04: Libreria, list: long press = the sheet", texts() == SHEET, texts())
        shown = {}; cap.row.more_callback()
        check("S-04: Libreria, list: ⋯ = the sheet", texts() == SHEET)
        Lib.homonyms = {}
        Lib:tile({ file = fp }, 200)
        shown = {}; cap.tile.hold_callback()
        check("S-04: Libreria, grid: long press = the sheet", texts() == SHEET)
        check("S-04: Libreria, grid: ⋯ on the tile too", type(cap.tile.more_callback) == "function")
        if cap.tile.more_callback then shown = {}; cap.tile.more_callback(); check("S-04: grid ⋯ = the sheet", texts() == SHEET) end
    end
    local Home = screen("/librimela/standalone/home.lua", "home.lua")
    if Home then
        local nfolder = #folder
        cap = {}; shown = {}
        Home:card(fp, 300)
        cap.card.hold_callback()
        check("S-04: Home, «Continua a leggere»: long press = the sheet, not KOReader's file manager",
            texts() == SHEET and #folder == nfolder, texts())
        shown = {}
        Home:tile(fp, 200)
        cap.tile.hold_callback()
        check("S-04: Home, shelf: long press = the sheet", texts() == SHEET and #folder == nfolder)
    end
    local Hist = screen("/librimela/standalone/history.lua", "history.lua")
    if Hist then
        cap = {}; shown = {}
        Hist.info = function() return Data.bookInfo(fp) end
        Hist:row({ file = fp }, 500)
        cap.row.hold_callback()
        check("S-04: Cronologia: the same sheet, with «Togli dalla cronologia» before «Elimina…»",
            texts() == SHEET:gsub("|Elimina…", "|Togli dalla cronologia|Elimina…"), texts())
    end
    local Search = screen("/librimela/standalone/search.lua", "search.lua")
    if Search then
        cap = {}; shown = {}
        local own = rawget(getmetatable(Search).__index, "bookRow") -- KOReader's classes are stubs here
        check("S-04: Cerca builds its book rows in bookRow", type(own) == "function")
        if type(own) == "function" then
            Search:bookRow(fp, 1, 500)
            check("S-04: Cerca: long press = the sheet (before: nothing)", cap.row and cap.row.hold_callback ~= nil)
            if cap.row and cap.row.hold_callback then cap.row.hold_callback(); check("S-04: Cerca sheet", texts() == SHEET, texts()) end
        end
    end
    -- T-1 / X-4 (4.17.0): the cover opens the series, the rest the chapter; ⋯ = the long press
    do
        local R = require("librimela/content/registry")
        local s_look, s_open, s_acts, s_run = Data.extLookup, R.open, R.itemActions, R.run
        local log = {}
        local prov = { id = "tascabile" }
        Data.extLookup = function(f) return prov, { key = f:sub(11), title = "One Piece" } end
        R.open = function(_, key, from) log[#log + 1] = "open:" .. key .. ":" .. tostring(from) return true end
        R.itemActions = function() return { { id = "continue", text = "Continua" }, { id = "info", text = "Apri la scheda della serie" } } end
        R.run = function(_, key, a, from) log[#log + 1] = a.id .. ":" .. key .. ":" .. tostring(from) end
        local ext = "tascabile:op"
        for name, build in pairs({
            home_card = Home and function(f) Home:card(f, 300) return cap.card, "home" end,
            home_row = Home and function(f) Home:row(f, 300) return cap.row, "home" end,
            home_tile = Home and function(f) Home:tile(f, 200) return cap.tile, "home" end,
            library_row = Lib and function(f) Lib:row({ file = f }, 500) return cap.row, "library" end,
            library_tile = Lib and function(f) Lib.homonyms = {} Lib:tile({ file = f }, 200) return cap.tile, "library" end,
            search_row = Search and rawget(getmetatable(Search).__index, "bookRow")
                and function(f) Search:bookRow(f, 1, 500) return cap.row, "search" end,
        }) do
            cap, log = {}, {}
            local o, from = build(ext)
            check("T-1: " .. name .. ": the cover of a series has its own tap", type(o.cover_callback) == "function")
            if o.cover_callback then o.cover_callback() end
            o.callback()
            check("T-1: " .. name .. ": cover = series page, the rest = chapter",
                table.concat(log, " ") == "info:op:" .. from .. " open:op:" .. from, table.concat(log, " "))
            o = build(fp)
            check("T-1: " .. name .. ": a book has one action only", o.cover_callback == nil)
            shown = {}
            check("X-4: " .. name .. ": ⋯ is there", type(o.more_callback) == "function")
            if o.more_callback then o.more_callback() end
            check("X-4: " .. name .. ": ⋯ = the long press", texts() == SHEET, texts())
        end
        -- a provider without «info»: the item opens as before
        R.itemActions = function() return { { id = "open", text = "Apri" } } end
        log = {}
        Nav.openSeries(ext, nil, "home")
        check("T-1: without the action «info» the cover opens the item", log[1] == "open:op:home", tostring(log[1]))
        Data.extLookup, R.open, R.itemActions, R.run = s_look, s_open, s_acts, s_run
    end
    Actions.show, Nav.fm, Data.bookInfo, Data.isExt, Nav.showInFolder = saved.show, saved.fm, saved.info, saved.ext, saved.folder
    Data.collections, Data.inCollection = saved.cols, saved.incol
end

print("== S-06 / S-11 (LibriMela): search, back from Tascabile, touch areas (14/12/2026)")
do
    local Nav = require("librimela/standalone/nav")
    local GlueS = require("librimela/standalone/glue")
    local function src(name)
        local f = io.open(PLUGIN_DIR .. "/librimela/standalone/" .. name, "r")
        local s = f and f:read("*a") or ""
        if f then f:close() end
        return s
    end
    -- S-06: Cerca from the bar opens the keyboard at once, for a new search
    local s_open = GlueS.openScreen
    GlueS.openScreen = function() end
    Router._reset()
    Nav.go(nil, "search", nil, "home")
    GlueS.openScreen = s_open
    check("S-06: Cerca from the bar: keyboard asked", Router.state.search_ask == true)
    check("S-06: asked once", Nav.takeSearchAsk and Nav.takeSearchAsk() == true and Nav.takeSearchAsk() == false)
    local ss = src("search.lua")
    check("S-06: Cerca opens the keyboard when it is shown, the field empty",
        ss:find("takeSearchAsk()", 1, true) ~= nil and ss:find("self:ask(nil, true)", 1, true) ~= nil
        and ss:find("not fresh and self.query", 1, true) ~= nil)
    -- S-11: Tascabile's settings from Altro: the tab stays «Altro», so «indietro» returns there
    Router._reset()
    Router.go("more")
    local tab_seen
    local tasc = { onTascabileOpenSettings = function() tab_seen = Router.state.tab end }
    local it = Nav.tascabileItem({ tascabile = tasc })
    it.callback()
    check("S-11: Tascabile settings from Altro: the tab stays Altro", tab_seen == "more" and Router.state.tab == "more")
    Router._reset()
    -- S-11: touch areas of at least 44
    -- (the tap growth itself is tested in test_librimela: UI.Tap grow_y / grow_bottom)
    check("S-11: the status bar answers on 44 (draws 30)",
        src("widgets.lua"):find("grow_bottom = below and px(14)", 1, true) ~= nil)
    for _, name in ipairs({ "library.lua", "history.lua", "booklist.lua" }) do
        check("S-11: page arrows of 44 in " .. name, src(name):find("local ab = 44", 1, true) ~= nil)
    end
    check("S-11: «Azzera» 44 high", src("library.lua"):find("local lh = W.px(44)", 1, true) ~= nil)
end

print("== S-07 / S-12: one word for one thing, two named percentages (14/12/2026)")
do
    local Data = require("librimela/standalone/data")
    local Nav = require("librimela/standalone/nav")
    local function src(name)
        local f = io.open(PLUGIN_DIR .. "/librimela/" .. name, "r")
        local s = f and f:read("*a") or ""
        if f then f:close() end
        return s
    end
    -- «Issue» of a provider's chapter is shown as «Numero»
    check("S-07: Issue 2 -> Numero 2", Data.chapterLabel and Data.chapterLabel("Issue 2") == "Numero 2")
    check("S-07: Issue #12 and issue 3: Numero", Data.chapterLabel and Data.chapterLabel("Issue #12") == "Numero 12"
        and Data.chapterLabel("issue 3 · Il ritorno") == "Numero 3 · Il ritorno")
    check("S-07: other names untouched", Data.chapterLabel and Data.chapterLabel("Capitolo 4") == "Capitolo 4"
        and Data.chapterLabel("Tissue 2") == "Tissue 2" and Data.chapterLabel(nil) == nil)
    local saved_d = Data.providerName
    check("S-07: the Cronologia and the drawer use it", src("standalone/data.lua"):find("chapter = Data.chapterLabel(", 1, true) ~= nil
        and src("reader_tab.lua"):find("Data.chapterLabel(", 1, true) ~= nil)
    Data.providerName = saved_d
    -- «Statistiche» everywhere
    local stat
    for _, it in ipairs(Nav.moreItems(nil, nil, nil)) do if it.text == "Statistiche" then stat = it end end
    check("S-07: Altro › «Statistiche»", stat ~= nil)
    -- L-1 (4.16.0): «Più letti» has its own head «‹ Più letti», back to the Statistiche
    check("S-07: the screen is called «Statistiche»", src("standalone/insights.lua"):find('W.screenHead("Statistiche"', 1, true) ~= nil
        and src("standalone/booklist.lua"):find('back_name = "booklist:back"', 1, true) ~= nil)
    -- «Ridisegna»: «Aggiorna» means only a new version
    check("S-07: «Ridisegna» in the drawer and the quick panel",
        src("reader_tab.lua"):find('label = "Ridisegna"', 1, true) ~= nil
        and src("standalone/quick.lua"):find('label = "Ridisegna"', 1, true) ~= nil
        and src("reader_tab.lua"):find('label = "Aggiorna"', 1, true) == nil
        and src("standalone/quick.lua"):find('label = "Aggiorna"', 1, true) == nil)
    check("S-07 / X-5: «Completati» filter", Data.STATUS_LABELS == nil or Data.STATUS_LABELS.complete == "Completati")
    if Data.statusText then
        check("X-5: a book «Completato», a series «Completata» / «Abbandonata»",
            Data.statusText({ status = "complete" }) == "Completato" and Data.statusText({ status = "abandoned" }) == "Abbandonato"
            and Data.statusText({ status = "complete", ext = true }) == "Completata"
            and Data.statusText({ status = "abandoned", ext = true }) == "Abbandonata" and Data.statusText({}) == nil)
        check("X-5: the provider's own word («In pausa») wins", Data.statusText({ status = "abandoned", ext = true, own_status = "In pausa" }) == "In pausa")
    end
    -- S-12: a provider's comic in «Continua a leggere»: the bar's percent is named
    local saved = { lookup = Data.extLookup, isExt = Data.isExt }
    Data.isExt = function() return true end
    Data.extLookup = function() return { id = "t" }, { key = "k", title = "Serie", kind = "comic", progress = 0.17,
        caption = "Numero 2 · 12%" } end
    local info = Data.bookInfo("ext:t:k")
    check("S-12: a comic of a provider: the bar is the series", info.percent_label == "serie", tostring(info.percent_label))
    Data.extLookup = function() return { id = "t" }, { key = "k", title = "Serie", kind = "comic", progress = 0.17,
        progress_label = "stagione" } end
    check("S-12: the provider can name it (progress_label)", Data.bookInfo("ext:t:k").percent_label == "stagione")
    Data.extLookup = function() return { id = "t" }, { key = "k", title = "Libro", kind = "book", progress = 0.5 } end
    check("S-12: a book: no name", Data.bookInfo("ext:t:k").percent_label == nil)
    Data.extLookup, Data.isExt = saved.lookup, saved.isExt
    -- D98: the big card names each number under it («12%» over «NUMERO 2», «17%» over «SERIE»)
    check("S-12: the card names each percent", src("standalone/widgets.lua"):find("info.percent_label or", 1, true) ~= nil
        and src("standalone/home.lua"):find("percent_label = info.percent_label", 1, true) ~= nil)
    check("S-12: Content API MINOR 3", require("librimela/content/registry").MINOR >= 3)
end

-- D98 (15/12/2026): one table of colours and lengths; greys on the 16-level scale
do
    package.loaded["librimela/tokens"] = nil
    local T = require("librimela/tokens")
    local bad = {}
    for k, v in pairs(T.COLOR) do
        local r, g, b = v:match("^#(%x%x)(%x%x)(%x%x)$")
        if not r then table.insert(bad, k)
        elseif r == g and g == b and tonumber(r, 16) % 0x11 ~= 0 then table.insert(bad, k .. " off scale") end
    end
    check("D98: tokens are #RRGGBB, greys on the 16-level scale", #bad == 0, table.concat(bad, ", "))
    local API = require("librimela/integration/ui")
    check("D98: the UI API takes its colours from the tokens", API.COLORS.rule == T.COLOR.rule
        and API.COLORS.card == T.COLOR.fill and API.COLORS.border == T.COLOR.border and API.COLORS.track == T.COLOR.track)
    check("D98: the UI API keeps the accent ink (orange in colors.highlight)", API.COLORS.accent == T.COLOR.ink)
    -- no hex colour written outside the tokens, the page themes, the highlight palettes and the charts
    local function src(p)
        local fh = io.open(PLUGIN_DIR .. "/librimela/" .. p, "rb"); if not fh then return "" end
        local t = fh:read("*a"); fh:close(); return t
    end
    local files = { "ui.lua", "standalone/widgets.lua", "touch_menu.lua", "dialogs.lua", "integration/ui.lua", "sheet.lua",
        "actions.lua", "annotations.lua", "config_panel.lua", "panel.lua", "personalize.lua", "reader_tab.lua",
        "standalone/quick.lua", "standalone/home.lua", "standalone/library.lua", "standalone/search.lua",
        "standalone/more.lua", "standalone/insights.lua", "standalone/history.lua", "standalone/booklist.lua",
        "standalone/updates.lua", "controls.lua" }
    local found = {}
    for _, p in ipairs(files) do
        for line in src(p):gmatch("[^\n]+") do
            if line:find('"#%x%x%x%x%x%x"') and not line:find("HEAT", 1, true) and not line:find("CHART", 1, true) then
                table.insert(found, p)
            end
        end
    end
    check("D98: no hex colour written in the UI files", #src("ui.lua") > 1000 and #found == 0, table.concat(found, ", "))
end

-- D98: the Home «Mela × giornale» (pure parts)
do
    local function stub()
        local t = {}
        t.extend = function(_, o) return setmetatable(o or {}, { __index = t }) end
        t.new = t.extend
        return setmetatable(t, { __index = function() return function() return {} end end })
    end
    local function loadUi(path)
        local real_require = require
        require = function(m) -- luacheck: ignore 121
            if m:find("^librimela/") and m ~= "librimela/ui" then return real_require(m) end
            local ok, mod = pcall(real_require, m)
            if ok and type(mod) == "table" then return mod end
            return stub()
        end
        local ok, mod = pcall(function() return assert(loadfile(PLUGIN .. path))() end)
        require = real_require -- luacheck: ignore 121
        return ok and mod or nil, mod
    end
    local Wd, werr = loadUi("/librimela/standalone/widgets.lua")
    check("D98: widgets.lua loads", type(Wd) == "table" and type(rawget(Wd, "cardStats")) == "function", werr)
    if type(Wd) == "table" and rawget(Wd, "cardStats") then
        local st = Wd.cardStats({ caption = "Numero 2 · 12%", percent = 0.17, percent_label = "serie" })
        check("D98: a provider comic: the chapter's percent first, then the series'", #st == 2
            and st[1].pct == 12 and st[1].label == "Numero 2" and st[1].fill == "accent"
            and st[2].pct == 17 and st[2].label == "serie" and st[2].fill == "ink")
        st = Wd.cardStats({ percent = 0.14 })
        check("D98: a book: one number, «letto», in the accent", #st == 1 and st[1].pct == 14 and st[1].label == "letto"
            and st[1].fill == "accent")
        check("D98: no percent, no caption: no numbers", #Wd.cardStats({}) == 0)
        check("D98: a caption without a percent is not a number", #Wd.cardStats({ caption = "1 nuovo" }) == 0)
        check("D98: «Riprendi · Numero 2» from the caption", Wd.resumeLabel({ caption = "Numero 2 · 12%" }) == "Riprendi · Numero 2  →")
        check("D98: a book: «Riprendi»", Wd.resumeLabel({}) == "Riprendi  →")
        do
            -- 4.11.3: a row's 26-unit thumbnail without a cover has no room for the title
            -- (TextBoxWidget crashed in makeLine and the Home did not open on the Kindle)
            local scr = require("device").screen
            local s_s = scr.scaleBySize
            scr.scaleBySize = function(_, v) return math.floor(v * 2.4 + 0.5) end -- Colorsoft
            check("placeholder 4.11.3: no title in a 26-unit thumbnail, title in a 120-unit cover",
                Wd.placeholderTextWidth(Wd.px(26)) == nil and (Wd.placeholderTextWidth(Wd.px(120)) or 0) > 0)
            -- the real TextBoxWidget crashes when its width is under «…»: no text box at all here
            local made, s_tb = 0, package.loaded["ui/widget/textboxwidget"]
            package.loaded["ui/widget/textboxwidget"] = { new = function() made = made + 1 return {} end }
            local ok_ph, err_ph = pcall(Wd.placeholder, "Un titolo molto lungo", "Autore", Wd.px(26), Wd.px(36))
            package.loaded["ui/widget/textboxwidget"] = s_tb
            check("placeholder 4.11.3: the thumbnail builds without a text box", ok_ph and made == 0, err_ph)
            scr.scaleBySize = s_s
        end
        -- review 4.10.37 + 0.43.2 (15/12/2026): Tascabile puts «N nuovi» last; the chapter's
        -- percent is the first «· NN%» part, wherever the caption goes on
        st = Wd.cardStats({ caption = "Cap. 182 · 5% · 1 nuovo", percent = 0.3, percent_label = "serie" })
        check("S-12: «Cap. 182 · 5% · 1 nuovo»: the chapter's percent is found before the badge",
            #st == 2 and st[1].pct == 5 and st[1].label == "Cap. 182" and st[2].pct == 30)
        check("S-12: «Riprendi · Cap. 182» with the badge at the end",
            Wd.resumeLabel({ caption = "Cap. 182 · 5% · 1 nuovo" }) == "Riprendi · Cap. 182  →")
        check("S-12: a percent alone is not a chapter", #Wd.cardStats({ caption = "5%" }) == 0)
        -- review 4.11.3 + 0.43.4 (15/12/2026): in a series' card «Riprendi» covered the second
        -- number, SERIE was missing and CAP. cut: numbers and labels share what is left
        -- of the button, and what does not fit gives up whole
        local g = { between = 16, label_gap = 6 }
        local two = { { num = 60, label = 80 }, { num = 60, label = 60 } }
        local function labels(f) local t = {} for i, x in ipairs(f) do t[i] = x.label end return table.concat(t, ",") end
        check("4.12.0 card numbers: room for all, labels whole", type(Wd.statsFit) == "function"
            and #Wd.statsFit(400, two, g) == 2 and labels(Wd.statsFit(400, two, g)) == "80,60")
        if type(Wd.statsFit) == "function" then
            check("4.12.0 card numbers: no room for both with names, the first with its whole name (never «CAP.…»)",
                labels(Wd.statsFit(287, two, g)) == "80" and labels(Wd.statsFit(288, two, g)) == "80,60"
                and labels(Wd.statsFit(200, two, g)) == "80")
            check("4.12.0 card numbers: no room for the first name, its number alone",
                #Wd.statsFit(140, two, g) == 1 and labels(Wd.statsFit(140, two, g)) == "0"
                and labels(Wd.statsFit(60, two, g)) == "0")
            check("4.12.0 card numbers: not even one number, nothing (never under the button)", #Wd.statsFit(59, two, g) == 0
                and #Wd.statsFit(-20, two, g) == 0)
            check("4.12.0 card numbers: a stat without label takes no label room",
                labels(Wd.statsFit(222, { { num = 60, label = 0 }, { num = 60, label = 80 } }, g)) == "0,80"
                and labels(Wd.statsFit(221, { { num = 60, label = 0 }, { num = 60, label = 80 } }, g)) == "0")
            local over
            for lw = -10, 420, 3 do
                for _, items in ipairs({ two, { { num = 60, label = 30 }, { num = 60, label = 200 } }, { { num = 70, label = 90 } } }) do
                    local f, used = Wd.statsFit(lw, items, g), 0
                    if #f == 2 and (f[1].label ~= items[1].label or f[2].label ~= items[2].label) then over = lw end
                    for i, x in ipairs(f) do
                        used = used + items[i].num + (i > 1 and g.between or 0)
                        if x.label > 0 then
                            used = used + g.label_gap + x.label
                            if x.label ~= items[i].label then over = lw end
                        end
                    end
                    if used > math.max(0, lw) then over = lw end
                end
            end
            check("4.12.0 card numbers: at every width they fit, labels only whole, two numbers only with their names",
                over == nil, over)
            local scr = require("device").screen
            local s_s = scr.scaleBySize
            scr.scaleBySize = function(_, v) return math.floor(v * 2.4 + 0.5) end -- Colorsoft
            local p = Wd.px
            check("4.12.0 card: the text column has a minimum width (makeLine crashed under ~180 units)",
                type(Wd.readingTextWidth) == "function" and Wd.readingTextWidth(p(180)) >= p(Wd.READING_MIN_TEXT_W)
                and Wd.readingTextWidth(-50) == p(Wd.READING_MIN_TEXT_W)
                and Wd.readingTextWidth(p(1000)) == p(1000) - 2 * p(Wd.READING_PAD) - p(Wd.READING_COVER_W) - p(20))
            -- review of the 4.12.0 code: the card itself must use it (a mutation back to the
            -- old subtraction survived): a narrow card gives its title box the minimum
            local widths, s_tb = {}, package.loaded["ui/widget/textboxwidget"]
            package.loaded["ui/widget/textboxwidget"] = { new = function(_, o)
                table.insert(widths, o.width)
                return setmetatable(o, { __index = function() return function() return { w = o.width, h = 10 } end end })
            end }
            local okc, errc = pcall(Wd.readingCard, { width = p(100), title = "Un titolo", cover = function() return {} end })
            package.loaded["ui/widget/textboxwidget"] = s_tb
            check("4.13 card: a narrow card's title box is never under the minimum (built with readingTextWidth)",
                #widths > 0 and widths[1] >= p(Wd.READING_MIN_TEXT_W), tostring(widths[1]) .. " " .. tostring(okc and "" or errc))
            scr.scaleBySize = s_s
        end
        check("new chapters: «1 nuovo», «3 nuovi», nothing for 0 or none", Wd.newText(1) == "1 nuovo"
            and Wd.newText(3) == "3 nuovi" and Wd.newText(0) == nil and Wd.newText(nil) == nil)
        check("new chapters go last, so a short line drops them before the percent",
            Wd.withNew("Cap. 182 · 5%", 2) == "Cap. 182 · 5% · 2 nuovi" and Wd.withNew("Cap. 182 · 5%", 0) == "Cap. 182 · 5%"
            and Wd.withNew(nil, 1) == "1 nuovo" and Wd.withNew("Manga", nil) == "Manga")
        check("list row: the new chapters right after the caption",
            Wd.listMeta({ ext = true, caption = "Cap. 182 · 5%", new_count = 1, offline = true }) == "Cap. 182 · 5% · 1 nuovo · Scaricato")
        check("D98: capitals", Wd.caps("oggi") == "OGGI" and Wd.caps(nil) == nil)
        local okT, dT = pcall(function() return Wd.tileHeight(100) - Wd.tileHeight(100, true) end)
        check("D98: the Home's tiles: title only, less text under the cover", not okT or dT > 0, tostring(dT))
    end
    local Ho, herr = loadUi("/librimela/standalone/home.lua")
    check("D98: home.lua loads", type(Ho) == "table" and type(rawget(Ho, "minutesText")) == "function", herr)
    if type(Ho) == "table" and rawget(Ho, "minutesText") then
        check("D98: minutes with a goal: «12/30 min»", Ho.minutesText(12, 30) == "12/30 min")
        check("D98: minutes without a goal: «12 min»", Ho.minutesText(12, 0) == "12 min" and Ho.minutesText(0, nil) == "0 min")
        check("D98: the shelf: Da leggere and Aggiunti, no Recenti", table.concat(Ho.SHELVES, ",") == "unread,added")
        check("D98: three books in reading (card and two rows)", Ho.CONTINUE_N == 3)
        -- mutations of the review 4.10.37 + 0.43.2 (15/12/2026): the Home hands the card the
        -- name of the bar's percent (S-12) and the new chapters
        local Wm, Dm = require("librimela/standalone/widgets"), require("librimela/standalone/data")
        local rc, bi, got = Wm.readingCard, Dm.bookInfo, nil
        Wm.readingCard = function(o) got = o; return o end
        Dm.bookInfo = function() return { title = "T", kind = "Fumetto", percent = 0.17, percent_label = "serie",
            caption = "Numero 2 · 12%", new_count = 2 } end
        local okC, errC = pcall(Ho.card, setmetatable({ plugin = {}, missing = {} }, { __index = Ho }), "/x.cbz", 600)
        Wm.readingCard, Dm.bookInfo = rc, bi
        check("guard: Home card: percent_label, caption and new chapters reach the card", okC and got ~= nil
            and got.percent_label == "serie" and got.percent == 0.17 and got.caption == "Numero 2 · 12%" and got.new_count == 2,
            tostring(errC))
        local src = io.open(PLUGIN .. "/librimela/standalone/home.lua"):read("*a")
        check("D98: no collection capsules, no goal ring on the Home", src:find("collectionChips", 1, true) == nil
            and src:find("W.ring(", 1, true) == nil)
    end
end

print("== 4.15.0 A-4: the collections of a content provider (Content API MINOR 5)")
do
    local Data = require("librimela/standalone/data")
    local Nav = require("librimela/standalone/nav")
    local R = require("librimela/content/registry")
    check("A-4: Content API MINOR 5 or later", R.MINOR >= 5 and type(R.itemCollections) == "function")
    local saved_rc = package.loaded["readcollection"]
    local RC = { coll = { favorites = { ["/b/dune.epub"] = {} }, Manga = { ["/b/berserk.cbz"] = {} } } }
    function RC:isFileInCollection(f, n) return self.coll[n] ~= nil and self.coll[n][f] ~= nil end
    package.loaded["readcollection"] = RC
    local books = { { file = "/b/dune.epub" }, { file = "/b/berserk.cbz" } }
    local function names(list) local t = {} for _, it in ipairs(list) do t[#t + 1] = it.file end return table.concat(t, ",") end
    local function labels(list) local t = {} for _, c in ipairs(list) do t[#t + 1] = c.label end return table.concat(t, "|") end
    local function filter(coll)
        local items = {}
        for _, b in ipairs(books) do items[#items + 1] = b end
        for _, e in ipairs(Data.externalEntries()) do items[#items + 1] = e end
        local out = Data.refine(items, { collection = coll, in_collection = Data.inCollection })
        local t = {}
        for _, it in ipairs(out) do t[#t + 1] = it.ext and it.ext.item.key or it.file end
        return table.concat(t, ",")
    end
    -- (1) a provider without `collections` (Tascabile 0.45.1): as before
    R.register({ id = "tasc_a4", items = function()
        return { { key = "op", title = "One Piece", favorite = true }, { key = "fma", title = "Fullmetal" } } end,
        open = function() end })
    local ok1, l1 = pcall(Data.collections, { providers = true })
    check("A-4 (1) without `collections`: KOReader's collections only, no error",
        ok1 and labels(l1) == "Preferiti|Manga", ok1 and labels(l1) or tostring(l1))
    check("A-4 (1) «Preferiti»: KOReader's favourites and the provider's", filter("favorites") == "/b/dune.epub,op", filter("favorites"))
    check("A-4 (1) a KOReader collection: its books only", filter("Manga") == "/b/berserk.cbz", filter("Manga"))
    R.unregister("tasc_a4")
    -- (2) a provider with `collections`
    R.register({ id = "tasc_a4b", items = function()
        return { { key = "op", title = "One Piece", collections = { "Da finire", "Manga" } },
            { key = "fma", title = "Fullmetal", collections = { "Da finire" } },
            { key = "hxh", title = "Hunter x Hunter" } } end,
        open = function() end })
    local l2 = Data.collections({ providers = true })
    check("A-4 (2) the provider's names in the list, a name in both once",
        labels(l2) == "Preferiti|Da finire|Manga", labels(l2))
    local df
    for _, c in ipairs(l2) do if c.id == "Da finire" then df = c end end
    check("A-4 (2) a name only from the provider is marked", df and df.provider == true)
    check("A-4 (2) without the option (adding a book to a collection): KOReader's only",
        labels(Data.collections()) == "Preferiti|Manga")
    check("A-4 (2) the filter on a provider's collection: its series", filter("Da finire") == "op,fma", filter("Da finire"))
    check("A-4 (2) a name in both: KOReader's books and the provider's series", filter("Manga") == "/b/berserk.cbz,op", filter("Manga"))
    local ct = {}
    for _, it in ipairs(Nav.collectionItems(nil, nil)) do ct[#ct + 1] = it.text end
    check("A-4 (2) Altro › Raccolte and Libreria › Raccolte list it too",
        table.concat(ct, "|") == "Preferiti|Da finire|Manga|Gestisci le raccolte (KOReader)", table.concat(ct, "|"))
    R.unregister("tasc_a4b")
    -- (3) wrong values: ignored, no error
    check("A-4 (3) itemCollections: not a table -> none", #R.itemCollections({ collections = "Manga" }) == 0
        and #R.itemCollections({ collections = 3 }) == 0 and #R.itemCollections(nil) == 0)
    local odd = R.itemCollections({ collections = { 1, true, "", "X", "X", {}, "Y" } })
    check("A-4 (3) itemCollections: only non-empty strings, once each", table.concat(odd, ",") == "X,Y", table.concat(odd, ","))
    R.register({ id = "tasc_a4c", items = function()
        return { { key = "a", title = "A", collections = "Manga" }, { key = "b", title = "B", collections = { 7, false } },
            { key = "c", title = "C", collections = { "favorites", "Z" } } } end,
        open = function() end })
    local ok3, l3 = pcall(Data.collections, { providers = true })
    check("A-4 (3) wrong values in the items: ignored, no error, «favorites» not a name of its own",
        ok3 and labels(l3) == "Preferiti|Manga|Z", ok3 and labels(l3) or tostring(l3))
    local ok4, f4 = pcall(filter, "Manga")
    check("A-4 (3) the filter with wrong values: no error, no series", ok4 and f4 == "/b/berserk.cbz", tostring(f4))
    R.unregister("tasc_a4c")
    package.loaded["readcollection"] = saved_rc
    local function read(f) local h = io.open(PLUGIN .. "/" .. f, "r"); local t = h and h:read("*a") or ""; if h then h:close() end; return t end
    check("A-4: the Libreria's filter lists the providers' collections",
        read("librimela/standalone/library.lua"):find("Data.collections({ providers = true })", 1, true) ~= nil)
end

print("== 4.15.0 A-5: a chapter of a content provider in the Cronologia has its series' sheet")
do
    local Data = require("librimela/standalone/data")
    local Nav = require("librimela/standalone/nav")
    local R = require("librimela/content/registry")
    local Actions = require("librimela/actions")
    R.register({ id = "tasc_a5", items = function()
        return { { key = "mw:op", title = "One Piece", source = "MangaWorld" },
            { key = "wc:op", title = "One Piece", source = "WeebCentral" },
            { key = "mw:b", title = "Berserk", source = "MangaWorld" },
            { key = "x1", title = "Doppio", source = "M" }, { key = "x2", title = "Doppio", source = "M" } } end,
        open = function() end,
        owns = function(f) return f:find("^/t/") ~= nil end,
        describe = function(f)
            if f == "/t/c181.cbz" then return { series = "One Piece", source = "MangaWorld", chapter = "Capitolo 181" } end
            if f == "/t/d.cbz" then return { series = "Doppio", source = "M" } end
            if f == "/t/gone.cbz" then return { series = "Non c'è più", source = "M" } end
        end,
        item_actions = function() return { { id = "info", text = "Apri la scheda della serie" }, { id = "mark_read" } } end,
        run = function() end })
    Data.newScreen()
    check("A-5: the chapter's series (title and source)", Data.extForFile("/t/c181.cbz") == Data.extPath("tasc_a5", "mw:op"),
        tostring(Data.extForFile("/t/c181.cbz")))
    check("A-5: nothing guessed: two series of that name and source, a series gone, a plain book",
        Data.extForFile("/t/d.cbz") == nil and Data.extForFile("/t/gone.cbz") == nil
        and Data.extForFile("/b/dune.epub") == nil and Data.extForFile(Data.extPath("tasc_a5", "mw:op")) == nil
        and Data.extForFile(nil) == nil)
    -- the screen: loaded with KOReader's widgets stubbed
    local function stub()
        local t = {}
        t.extend = function(_, o) return setmetatable(o or {}, { __index = t }) end
        t.new = t.extend
        return setmetatable(t, { __index = function() return function() return {} end end })
    end
    local real_require = require
    require = function(m) -- luacheck: ignore 121
        if m:find("^librimela/") and m ~= "librimela/ui" then return real_require(m) end
        local ok, mod = pcall(real_require, m)
        if ok and type(mod) == "table" then return mod end
        return stub()
    end
    local okH, Hist = pcall(function() return assert(loadfile(PLUGIN .. "/librimela/standalone/history.lua"))() end)
    require = real_require -- luacheck: ignore 121
    check("A-5: history.lua loads", okH and type(Hist) == "table", tostring(Hist))
    if okH and type(Hist) == "table" then
        local saved_show = Actions.show
        local shown_o
        Actions.show = function(o) shown_o = o end
        local h = setmetatable({ _shown = false }, { __index = Hist })
        h:showBookActions("/t/c181.cbz", { title = "One Piece" })
        local t = {}
        for _, it in ipairs(shown_o and shown_o.items or {}) do t[#t + 1] = it.text end
        local joined = table.concat(t, "|")
        check("A-5: the series' actions (as in the Home), then «Togli dalla cronologia»",
            #t == 3 and joined:find("Apri la scheda della serie", 1, true) ~= nil and joined:find("Segna come letto", 1, true) ~= nil
            and t[3] == "Togli dalla cronologia" and joined:find("Mostra nella cartella", 1, true) == nil, joined)
        check("A-5: the sheet's title is the series", shown_o and shown_o.title:find("^One Piece") ~= nil)
        shown_o = nil
        local saved_fm = Nav.fm
        Nav.fm = function() return nil end
        h:showBookActions("/t/d.cbz", { title = "Doppio" })
        Nav.fm = saved_fm
        local t2 = {}
        for _, it in ipairs(shown_o and shown_o.items or {}) do t2[#t2 + 1] = it.text end
        check("A-5: series not found: the book's sheet of before, with «Togli dalla cronologia»",
            table.concat(t2, "|"):find("Togli dalla cronologia", 1, true) ~= nil
            and table.concat(t2, "|"):find("Apri la scheda della serie", 1, true) == nil, table.concat(t2, "|"))
        Actions.show = saved_show
    end
    R.unregister("tasc_a5")
    Data.newScreen()
end

print("== 4.15.0 G-6: Cerca shows one field at a time")
do
    local fake_dialog
    local saved_id = package.loaded["ui/widget/inputdialog"]
    package.loaded["ui/widget/inputdialog"] = { new = function(_, o)
        fake_dialog = setmetatable(o, { __index = {
            onCloseWidget = function(d) d.closed_by_ko = true end,
            onShowKeyboard = function() end,
            getInputText = function() return "dune" end } })
        return fake_dialog
    end }
    local function stub()
        local t = {}
        t.extend = function(_, o) return setmetatable(o or {}, { __index = t }) end
        t.new = t.extend
        return setmetatable(t, { __index = function() return function() return {} end end })
    end
    local real_require = require
    require = function(m) -- luacheck: ignore 121
        if m:find("^librimela/") and m ~= "librimela/ui" then return real_require(m) end
        local ok, mod = pcall(real_require, m)
        if ok and type(mod) == "table" then return mod end
        return stub()
    end
    local okS, S = pcall(function() return assert(loadfile(PLUGIN .. "/librimela/standalone/search.lua"))() end)
    require = real_require -- luacheck: ignore 121
    check("G-6: search.lua loads", okS and type(S) == "table", tostring(S))
    local own = okS and rawget(getmetatable(S) and getmetatable(S).__index or {}, "ask")
    if type(own) ~= "function" and okS then own = rawget(S, "ask") end
    if type(own) == "function" then
        -- KOReader's classes are stubs here (a missing field would read as a function):
        -- the test pages see only what search.lua defines
        local plain = { __index = function(_, k) return rawget(S, k) end }
        local redraws, query = 0, nil
        local s = setmetatable({ _shown = true, _asking = false, refresh = function() redraws = redraws + 1 end,
            setQuery = function(_, q) query = q end }, plain)
        own(s)
        check("G-6: while the dialog asks, the page has no field of its own (redrawn once)",
            rawget(s, "_asking") == true and redraws == 1, tostring(redraws))
        fake_dialog:onCloseWidget() -- Annulla / Indietro: KOReader closes the dialog
        check("G-6: the dialog closed: KOReader's close runs, the field comes back",
            fake_dialog.closed_by_ko == true and rawget(s, "_asking") == nil and redraws == 2, tostring(redraws))
        redraws = 0
        s._asking = false
        own(s)
        local cerca = fake_dialog.buttons[1][2]
        redraws = 0
        cerca.callback()
        fake_dialog:onCloseWidget()
        check("G-6: «Cerca»: the query searched, no extra redraw when the dialog closes", query == "dune"
            and rawget(s, "_asking") == nil and redraws == 0, tostring(redraws))
        -- S-06: opened from the bar, the first drawing is already without the field
        redraws = 0
        local s2 = setmetatable({ _shown = true, _asking = true, refresh = function() redraws = redraws + 1 end }, plain)
        own(s2, nil, true)
        check("G-6: keyboard at once (S-06): no extra redraw before the dialog", redraws == 0 and s2._asking == true)
    else
        check("G-6: Search:ask found", false)
    end
    package.loaded["ui/widget/inputdialog"] = saved_id
    local f = io.open(PLUGIN .. "/librimela/standalone/search.lua", "r")
    local src = f and f:read("*a") or ""
    if f then f:close() end
    check("G-6: the field is not drawn while the dialog asks; at once from the bar (S-06)",
        src:find("if self._asking then", 1, true) ~= nil and src:find("if Router.state.search_ask == true then self._asking = true end", 1, true) ~= nil)
end

print("== 4.16.0 L-1 / L-2 / L-5: lower head; one row in the Libreria; the other settings")
do
    local Tok = dofile(PLUGIN .. "/librimela/tokens.lua")
    check("L-1 tokens: title 26 (was 42), row 32, head 49 (was 72), buttons 30",
        Tok.FONT_SIZE.title_large == 26 and Tok.LENGTH.head_row == 32 and Tok.LENGTH.head_gap == 6
        and Tok.LENGTH.head_h == 49 and Tok.LENGTH.head_button == 30
        and Tok.LENGTH.head_row + Tok.LENGTH.head_gap + Tok.LENGTH.rule_heavy < Tok.LENGTH.head_h)
    check("L-1: the numbers at the right of a head smaller than the Statistiche's",
        Tok.FONT_SIZE.head_stat < Tok.FONT_SIZE.stat and Tok.FONT_SIZE.head_label < Tok.FONT_SIZE.label_small)
    local function read(rel)
        local f = io.open(PLUGIN .. "/" .. rel, "r")
        local s = f and f:read("*a") or ""
        if f then f:close() end
        return s
    end
    local home = read("librimela/standalone/home.lua")
    check("L-1 Home: the layout keeps the old head's room (no extra row nor shelf), spread at the end",
        home:find("avail = avail - gained", 1, true) ~= nil and home:find("Home.spread(flex, gained)", 1, true) ~= nil
        and home:find("W.statInline(Home.minutesText(today_min, goal_min), \"oggi\")", 1, true) ~= nil)
    local hist = read("librimela/standalone/history.lua")
    check("L-1 Cronologia: one head «‹ Cronologia» (no row «‹ Altro» above it), ⋯ at its right",
        hist:find('back_name = "history:back"', 1, true) ~= nil and not hist:find('UI.backButton{ label = "Altro"', 1, true)
        and hist:find("size = W.T.LENGTH.head_button", 1, true) ~= nil)
    -- L-2: the Libreria has one row of commands: tabs, «Ordina e filtra», the search
    local lib = read("librimela/standalone/library.lua")
    local row = lib:match("add%(HorizontalGroup:new{ align = \"center\",\n        UI%.segmented{ width = seg_w.-}, bw%)") or ""
    check("L-2 Libreria: one row: tabs, «Ordina e filtra» (with the count of filters), search",
        row:find('name = "filters", callback = function() self:showFilters() end', 1, true) ~= nil
        and row:find('name = "search"', 1, true) ~= nil
        and lib:find('local filt_text = n_sec > 0 and ("Ordina e filtra · " .. n_sec) or "Ordina e filtra"', 1, true) ~= nil)
    check("L-2 Libreria: no second row of capsules (Recenti, Filtri, Raccolte), no full-width tabs",
        not lib:find('name = "sort"', 1, true) and not lib:find("UI.segmented{ width = w,", 1, true)
        and not lib:find("function Library:showSort", 1, true) and select(2, lib:gsub("UI%.capsuleButton{", "")) == 1)
    check("L-2 «Ordina e filtra»: the collections open from the sheet (it closes first)",
        lib:find('label = "Raccolte", icon = "collections", chevron = true,\n            name = "collections", callback = function()\n                sheet:close()\n                require("librimela/standalone/nav").showCollections(self.plugin, self)', 1, true) ~= nil)
    local main = read("main.lua")
    check("L-5: LibriMela's menu item is marked; its settings end with the rows towards the others",
        main:find("librimela_settings = true,", 1, true) ~= nil
        and main:find('menu[#menu].separator = true\n    for _, it in ipairs(require("librimela/standalone/nav").otherSettingsItems(self.ui)) do add(it) end\n    return menu', 1, true) ~= nil)
    local bl = read("librimela/standalone/booklist.lua")
    check("L-1 Più letti / Finiti: one head «‹ Più letti» (no row «‹ Statistiche» above it)",
        bl:find('back = function() self:onClose() end, back_name = "booklist:back" })', 1, true) ~= nil
        and not bl:find("UI.backButton", 1, true))
    check("L-1 Statistiche: «Obiettivi ›» as tall as the lower row",
        read("librimela/standalone/insights.lua"):find("h = W.px(W.LARGE_HEAD_H) - W.px(2) }, goals_label", 1, true) ~= nil)
    local ui = read("librimela/integration/ui.lua")
    check("L-1 UI API MINOR 12: head lengths from the tokens",
        ui:find("MINOR = 12,", 1, true) ~= nil and ui:find("large_title_h = Tok.LENGTH.head_h", 1, true) ~= nil
        and ui:find("head_row = Tok.LENGTH.head_row, head_button = Tok.LENGTH.head_button", 1, true) ~= nil)
end

print("== Schermate più pronte (4.18.0)")
do
    local Data = require("librimela/standalone/data")
    -- the mock of a screen's modules: every field is a function that gives the mock back
    local mock
    mock = setmetatable({}, { __index = function() return mock end, __call = function() return mock end,
        __concat = function() return "" end, __unm = function() return mock end })
    local timers = {}
    local fake_ui = { scheduleIn = function(_, _, f) timers[#timers + 1] = f end, nextTick = function(_, f) timers[#timers + 1] = f end,
        unschedule = function(_, f) for i = #timers, 1, -1 do if timers[i] == f then table.remove(timers, i) end end end,
        show = function() end, close = function() end }
    local function loadScreen(name)
        local real_require = require
        require = function(m) -- luacheck: ignore 121
            if m == "ui/uimanager" then return fake_ui end
            if m == "ui/widget/container/inputcontainer" then return { extend = function(_, t) return t end } end
            if m:find("^librimela/") and m ~= "librimela/ui" and m ~= "librimela/standalone/widgets" then return real_require(m) end
            local ok, mod = pcall(real_require, m)
            if ok and type(mod) == "table" then return mod end
            return mock
        end
        local ok, mod = pcall(function() return assert(loadfile(PLUGIN_DIR .. "/librimela/standalone/" .. name .. ".lua"))() end)
        require = real_require -- luacheck: ignore 121
        return ok and mod or nil, mod
    end

    -- the scan does not ask the disk about the sidecar folders
    local asked = {}
    local tree = { ["/k"] = { "a.epub", "a.sdr", "Sub" }, ["/k/Sub"] = { "b.epub", "b.sdr" } }
    local when = { ["/k/a.epub"] = 10, ["/k/Sub/b.epub"] = 20 }
    local env = {
        dir = function(p) local l, i = tree[p] or {}, 0; return function() i = i + 1; return l[i] end end,
        attr = function(p)
            asked[#asked + 1] = p
            if tree[p] or p:find("%.sdr$") then return { mode = "directory" } end
            return { mode = "file", modification = when[p] or 0 }
        end,
        has_provider = function(p) return p:find("%.epub$") ~= nil end,
    }
    local saved_scan = Data._scan
    local first = Data.scanCached("/k", 0, env)
    check("scan: sidecar folders left out by their name", #first == 2 and not table.concat(asked, " "):find("%.sdr"),
        table.concat(asked, " "))
    -- how old the scan is; the same files in another order are the same scan
    check("scanIsOld: just done, and another folder: no", Data.scanIsOld("/k") == false and Data.scanIsOld("/x") == false)
    Data._scan.at = os.time() - Data.SCAN_TTL - 5
    check("scanIsOld: after SCAN_TTL yes", Data.scanIsOld("/k") == true)
    Data._scan.at = os.time() + 1000
    check("scanIsOld: the clock went back: yes", Data.scanIsOld("/k") == true)
    local a, b = { file = "/a", mtime = 1 }, { file = "/b", mtime = 2 }
    check("sameScan: order does not count; a new book, a lost one, a new date do",
        Data.sameScan({ a, b }, { b, a }) and not Data.sameScan({ a }, { a, b }) and not Data.sameScan({ a, b }, { a })
        and not Data.sameScan({ a, b }, { a, { file = "/b", mtime = 3 } }))
    -- shelves: the order made once, files gone since the scan left out
    local order = Data.shelfOrder({ a, b })
    check("shelfOrder: newest first", order[1] == b and order[2] == a)
    local sh = Data.shelf(nil, { sorted = order, n = 8, exists = function(f) return f ~= "/b" end })
    check("shelf: a file gone since the scan is not shown", #sh == 1 and sh[1] == "/a")
    local st_asked = 0
    Data.shelf(nil, { sorted = order, n = 1, unread_only = true, status_of = function() st_asked = st_asked + 1; return "new" end })
    check("shelf: stops at the first book when only one is wanted", st_asked == 1)

    -- the Home: on screen at once, the folder looked at after
    local Home, herr = loadScreen("home")
    check("home.lua loads", Home and type(Home.rescanSoon) == "function", herr)
    if Home then
        local saved_home, saved_cached = Data.homeDir, Data.scanCached
        Data.homeDir = function() return "/k" end
        Data.scanCached = function(root, age) return saved_cached(root, age, env) end
        Data._scan.at = os.time()
        local drawn = 0
        local scr = setmetatable({ _shown = true, refresh = function() drawn = drawn + 1 end }, { __index = Home })
        scr:rescanSoon()
        check("Home: a recent scan is not done again", #timers == 0)
        Data._scan.at = os.time() - Data.SCAN_TTL - 5
        asked = {}
        scr:rescanSoon(); scr:rescanSoon()
        check("Home: an old scan is done again later, once", #timers == 1 and #asked == 0)
        table.remove(timers)()
        check("Home: same books: not drawn again", #asked > 0 and drawn == 0 and not Data.scanIsOld("/k"))
        Data._scan.at = os.time() - Data.SCAN_TTL - 5
        tree["/k"][4] = "c.epub"
        scr:rescanSoon(); table.remove(timers)()
        check("Home: a new book: drawn again, once", drawn == 1 and #Data._scan.items == 3)
        Data._scan.at = os.time() - Data.SCAN_TTL - 5
        asked = {}
        scr:rescanSoon(); scr._shown = false; table.remove(timers)()
        check("Home closed meanwhile: the folder is not read", #asked == 0 and drawn == 1)
        Data.homeDir, Data.scanCached = saved_home, saved_cached
        timers = {}
    end
    Data._scan = saved_scan

    -- fold: one pass, the same letters
    check("fold: accents, capitals and other letters", Data.fold("Perché È ñandú — Straße Øre") == "perche e nandu — straße øre",
        Data.fold("Perché È ñandú — Straße Øre"))
    check("L18: fold: every accented letter of À-ý, capital and small",
        Data.fold("ÀÁÂÃÄÅ ÇÈÉÊË ÌÍÎÏ ÑÒÓÔÕÖ ÙÚÛÜÝ") == "aaaaaa ceeee iiii nooooo uuuuy"
        and Data.fold("àáâãäå çèéêë ìíîï ñòóôõö ùúûüýÿ") == "aaaaaa ceeee iiii nooooo uuuuyy"
        and Data.fold("ÆÐØÞ") == Data.fold("æðøþ") and Data.fold("×") == "×", Data.fold("ÀÁÂÃÄÅ ÇÈÉÊË ÌÍÎÏ ÑÒÓÔÕÖ ÙÚÛÜÝ"))

    -- L17, L19: the orders by title and by author
    do
        local function order(list)
            local t = {}
            for _, it in ipairs(list) do t[#t + 1] = it.file:match("([^/]+)%.") end
            return table.concat(t, " ")
        end
        local saved_bim = package.loaded["bookinfomanager"]
        package.loaded["bookinfomanager"] = nil
        local by_name = { { file = "/k/zeta.epub", mtime = 1 }, { file = "/k/Élan.epub", mtime = 1 }, { file = "/k/fiume.epub", mtime = 1 } }
        check("L17: by title: «Élan» among the E, not after the Z", order(Data.arrange(by_name, "all", "title")) == "Élan fiume zeta",
            order(Data.arrange(by_name, "all", "title")))
        local queries = 0
        package.loaded["bookinfomanager"] = { openDbConnection = function(self)
            self.db_conn = { exec = function()
                queries = queries + 1
                return { { "/k/", "/k/" }, { "b01.epub", "b02.epub" }, { "Zanna Bianca", "Il barone rampante" } }, 2
            end }
        end }
        local coded = { { file = "/k/b01.epub", mtime = 1 }, { file = "/k/b02.epub", mtime = 1 }, { file = "/k/moby.epub", mtime = 1 } }
        local got = order(Data.arrange(coded, "all", "title"))
        check("L17: by title: the title shown, the file name for a book not looked at yet", got == "b02 moby b01", got)
        check("L17: one query for the whole list", queries == 1, queries)
        local q = queries
        Data.arrange(coded, "all", "recent", {})
        check("guard: L17: no query for the other orders", queries == q)
        package.loaded["bookinfomanager"] = { openDbConnection = function() error("busy") end }
        check("guard: L17: titles not readable: the file names", order(Data.arrange(coded, "all", "title")) == "b01 b02 moby")
        package.loaded["bookinfomanager"] = saved_bim
        local au = { ["/k/a.epub"] = nil, ["/k/b.epub"] = "Толстой", ["/k/c.epub"] = "Øystein", ["/k/d.epub"] = "Eco" }
        local mixed = { { file = "/k/a.epub", mtime = 1 }, { file = "/k/b.epub", mtime = 1 }, { file = "/k/c.epub", mtime = 1 },
            { file = "/k/d.epub", mtime = 1 } }
        check("L19: by author: books without one last, after every alphabet",
            order(Data.arrange(mixed, "all", "author", {}, function(f) return au[f] end)) == "d c b a",
            order(Data.arrange(mixed, "all", "author", {}, function(f) return au[f] end)))
    end

    -- L20: the first author as written in the book
    do
        local saved_bim = package.loaded["bookinfomanager"]
        local authors = { ["/k/it.epub"] = "King, Stephen", ["/k/caretakers.epub"] = "King, Tabitha",
            ["/k/talisman.epub"] = "King, Stephen\nStraub, Peter" }
        package.loaded["bookinfomanager"] = { getBookInfo = function(_, f) return { title = f, authors = authors[f] } end }
        local g = Data.group({ { file = "/k/it.epub" }, { file = "/k/caretakers.epub" }, { file = "/k/talisman.epub" } }, "author")
        local t = {}
        for _, x in ipairs(g) do t[#t + 1] = x.label .. "=" .. #x.items end
        check("L20: «King, Stephen» and «King, Tabitha» are two groups", table.concat(t, "|") == "King, Stephen=2|King, Tabitha=1",
            table.concat(t, "|"))
        check("guard: L20: the authors shown as before", Data.bookInfo("/k/talisman.epub").authors == "King, Stephen, Straub, Peter")
        package.loaded["bookinfomanager"] = saved_bim
    end
    check("fold: numbers and nil", Data.fold(12) == "12" and Data.fold(nil) == "")

    -- Cerca: the text of the books is read once, the same question is not looked for again
    local Search, serr = loadScreen("search")
    check("search.lua loads", Search and type(Search.results) == "function", serr)
    if Search then
        local saved_info, saved_items, saved_dir = Data.bookInfo, Data.libraryItems, Data.homeDir
        local read = 0
        Data.homeDir = function() return "/k" end
        Data.bookInfo = function(f) read = read + 1; return { title = f == "/k/a.epub" and "Perché" or "Altro" } end
        Data.libraryItems = function() return { { file = "/k/a.epub" }, { file = "/k/b.epub" } } end
        local real_save = Settings.save
        Settings.save = function() end
        local s = setmetatable({ query = "perche", _shown = true, refresh = function() end }, { __index = Search })
        local r1, r2 = s:results(), s:results()
        check("Cerca: same question, same answer, nothing read again", #r1 == 1 and r1 == r2 and read == 2, tostring(read))
        -- review: an author that arrives meanwhile (covers prepared, data changed by hand) is found
        Data.bookInfo = function(f) read = read + 1; return { title = "Altro", authors = f == "/k/b.epub" and "Calvino" or nil } end
        s:setQuery("calvino")
        local r3 = s:results()
        check("Cerca: a new question reads the books again", #r3 == 1 and r3[1].file == "/k/b.epub" and read == 4, tostring(read))
        s:onResume()
        s:results()
        check("Cerca: after a wake-up the books are read again", read == 6, tostring(read))
        -- L15: a book deleted, a series changed by its provider
        do
            local R = require("librimela/content/registry")
            local o_tick, o_change = fake_ui.nextTick, R.onChange
            local ticks, heard, ages = {}, nil, {}
            fake_ui.nextTick = function(_, f) ticks[#ticks + 1] = f end
            R.onChange = function(fn) heard = fn; return function() heard = nil end end
            local function run() local t = ticks; ticks = {}; for _, f in ipairs(t) do f() end end
            local list = { { file = "/k/a.epub" }, { file = "librimela-ext://t/op", ext = { item = {} } } }
            local state = { status = "reading", new_count = 3 }
            Data.libraryItems = function(_, age) ages[#ages + 1] = age; return { unpack(list) } end
            Data.bookInfo = function(f)
                if f == "/k/a.epub" then return { title = "Mare" } end
                return { title = "Mare", ext = true, status = state.status, new_count = state.new_count, has_cover = state.cover }
            end
            local drawn = 0
            local p = setmetatable({ query = "mare", _shown = true, free = function() end,
                refresh = function(me) drawn = drawn + 1; me:results() end }, { __index = Search })
            check("guard: L15: two results", #p:results() == 2)
            local has = type(Search.listen) == "function" and type(Search.reload) == "function"
            check("L15: Cerca listens to the providers and can reload", has)
            if has then
                p:listen()
                heard("t"); heard("t"); run()
                check("L15: news that change no row: nothing drawn", drawn == 0)
                state.cover = true; heard("t"); run()
                check("L15: a cover arrived: nothing drawn, the folder not scanned", drawn == 0 and ages[#ages] == Data.SCAN_TTL)
                state.status, state.new_count = "complete", nil; heard("t"); heard("t"); run()
                check("L15: «Segna tutto come letto»: drawn once", drawn == 1, drawn)
                table.remove(list); heard("t"); run()
                check("L15: «Togli dalla Libreria»: the series is gone", drawn == 2 and #p:results() == 1)
                p._asking = true; table.remove(list); heard("t"); run()
                check("L15: while the dialog asks: drawn when it closes", drawn == 2 and #p:results() == 0)
                p._asking = nil
                p:reload()
                check("L15: after «Elimina…»: the folder scanned again", drawn == 3 and ages[#ages] == 0, tostring(ages[#ages]))
                p:onCloseWidget()
                check("L15: closed: no more listening", heard == nil and p._shown == false)
            end
            fake_ui.nextTick, R.onChange = o_tick, o_change
        end
        Settings.save = real_save
        Router.state.search_query = nil
        Data.bookInfo, Data.libraryItems, Data.homeDir = saved_info, saved_items, saved_dir
    end

    -- Libreria: the groups are made once for the pages of the same list
    local Lib, lerr = loadScreen("library")
    check("library.lua loads", Lib and type(Lib.grouped) == "function", lerr)
    if Lib then
        local saved_group, made = Data.group, 0
        Data.group = function(items, by) made = made + 1; return { { label = by, items = items } } end
        local l = setmetatable({ items = { a, b } }, { __index = Lib })
        check("Libreria: no grouping: one block without a title", l:grouped(nil)[1].items == l.items and l:grouped("none")[1].label == nil
            and made == 0)
        l:grouped("author"); l:grouped("author")
        check("Libreria: groups made once for all the pages", made == 1)
        l:grouped("series")
        check("Libreria: another grouping: made again", made == 2)
        l._same_list = true
        l:arrangeItems({})
        l:grouped("series")
        check("Libreria: page change: the same groups", made == 2)
        Data.group = saved_group
    end

    -- Finiti and Statistiche: only the sidecars of the finished books are opened
    do
        local names = { "readhistory", "docsettings", "ui/widget/booklist" }
        local saved = {}
        for _, n in ipairs(names) do saved[n] = package.loaded[n] end
        package.loaded["readhistory"] = { hist = { { file = "/b/one.epub" }, { file = "/b/two.epub" }, { file = "/b/three.epub" } } }
        local opened = {}
        package.loaded["docsettings"] = { hasSidecarFile = function(_, f) return f ~= "/b/three.epub" end,
            open = function(_, f) opened[#opened + 1] = f
                return { readSetting = function(_, k) return k == "summary" and { status = "complete", modified = "2026-02-03" } or nil end } end }
        package.loaded["ui/widget/booklist"] = { getBookStatus = function(f)
            return f == "/b/one.epub" and "complete" or f == "/b/two.epub" and "reading" or "new" end }
        local list = Data.historyStatuses()
        check("history statuses: only the finished books are opened", #list == 1 and #opened == 1 and opened[1] == "/b/one.epub",
            table.concat(opened, " "))
        package.loaded["ui/widget/booklist"] = { getBookStatus = function() error("x") end }
        check("history statuses: KOReader's memory not readable: every sidecar, as before", #Data.historyStatuses() == 2)
        local R = require("librimela/content/registry")
        local owns = R.owns
        R.owns = function(f) return f == "/b/two.epub" end
        check("L16: a finished chapter of a provider is not a finished book", #Data.historyStatuses() == 1)
        R.owns = owns
        -- L21: the md5 of the history: a sidecar is opened again only when it changed
        local saved_lfs = package.loaded["libs/libkoreader-lfs"]
        local mtime = { ["/b/one.sdr"] = 10, ["/b/two.sdr"] = 10 }
        package.loaded["libs/libkoreader-lfs"] = { attributes = function(p) return mtime[p] and { modification = mtime[p], size = 1 } end }
        opened = {}
        local DSm = package.loaded["docsettings"]
        DSm.findSidecarFile = function(_, f) return f ~= "/b/three.epub" and f:gsub("epub$", "sdr") or nil end
        DSm.open = function(_, f) opened[#opened + 1] = f
            return { readSetting = function(_, k) return k == "partial_md5_checksum" and "md5" .. f or nil end } end
        local _, f1 = Data.scanHistory(true)
        local _, f2 = Data.scanHistory(true)
        check("L21: the history asked twice: each sidecar opened once", #opened == 2 and f2["md5/b/one.epub"] ~= nil
            and f1["md5/b/two.epub"].rank == f2["md5/b/two.epub"].rank and f2["md5/b/two.epub"].rank == 2, #opened)
        mtime["/b/two.sdr"] = 20
        Data.scanHistory(true)
        check("L21: a sidecar written since: opened again, only that one", #opened == 3 and opened[3] == "/b/two.epub", #opened)
        package.loaded["libs/libkoreader-lfs"] = saved_lfs
        for _, n in ipairs(names) do package.loaded[n] = saved[n] end
    end

    -- the statistics of the Home: read again only when the database changed
    do
        local names = { "datastorage", "libs/libkoreader-lfs", "lua-ljsqlite3/init" }
        local saved = {}
        for _, n in ipairs(names) do saved[n] = package.loaded[n] end
        local db = { size = 100, modification = os.time() - 100 }
        local wal
        package.loaded["datastorage"] = { getSettingsDir = function() return "/s" end }
        package.loaded["libs/libkoreader-lfs"] = { attributes = function(p, what)
            local at = p == "/s/statistics.sqlite3" and { mode = "file", size = db.size, modification = db.modification }
                or p == "/s/statistics.sqlite3-wal" and wal or nil
            if what then return at and at[what] end
            return at
        end }
        local opens = 0
        package.loaded["lua-ljsqlite3/init"] = { open = function() opens = opens + 1
            return { close = function() end, rowexec = function() return 60 end, exec = function() return {} end } end }
        Data._stats = nil
        local r1, r2 = Data.readingStats(), Data.readingStats()
        check("stats: nothing changed: the database is opened once", r1 and r1.today_secs == 60 and r2 == r1 and opens == 1, tostring(opens))
        db.size = 200
        Data.readingStats()
        check("stats: another size: read again", opens == 2)
        wal = { size = 5, modification = os.time() - 50 }
        Data.readingStats()
        check("stats: a -wal file appeared: read again", opens == 3)
        wal = { size = 5, modification = os.time() }
        Data.readingStats(); Data.readingStats()
        check("stats: written just now: not kept", opens == 5, tostring(opens))
        wal = nil
        db.modification = os.time() - 40
        Data.readingStats()
        local real_date = os.date
        os.date = function(f, t) if f == "%Y-%m-%d" and not t then return "2099-01-01" end; return real_date(f, t) end -- luacheck: ignore 122
        Data.readingStats()
        os.date = real_date -- luacheck: ignore 122
        check("stats: another day: read again", opens == 7, tostring(opens))
        Data._stats = nil
        for _, n in ipairs(names) do package.loaded[n] = saved[n] end
    end

    -- covers of the books: kept for the next redraw
    do
        local names = { "bookinfomanager", "ui/renderimage" }
        local saved = {}
        for _, n in ipairs(names) do saved[n] = package.loaded[n] end
        local saved_images, saved_on = Data._images, Data.colorOn
        Data._images, Data._cover_want, Data._cover_tried = {}, {}, {}
        Data.colorOn = function() return false end
        local alive, read = 0, 0
        local function bb(w, h)
            alive = alive + 1
            return { getWidth = function() return w end, getHeight = function() return h end, getType = function() return "bb8" end,
                copy = function() return bb(w, h) end, free = function() alive = alive - 1 end }
        end
        package.loaded["ui/renderimage"] = { scaleBlitBuffer = function(_, old, w, h) old:free(); return bb(w, h) end }
        local row = { has_cover = "Y", cover_w = 400, cover_h = 600, cover_sizetag = "800x1200", filesize = 1, filemtime = 1 }
        package.loaded["bookinfomanager"] = { getBookInfo = function(_, f, pic)
            if f ~= "/b/x.epub" then return nil end
            local t = {}
            for k, v in pairs(row) do t[k] = v end
            if pic then read = read + 1; t.cover_bb = bb(400, 600) end
            return t
        end, isCachedCoverInvalid = function() return false end }
        local c1 = Data.cover("/b/x.epub", 200, 300)
        local c2 = Data.cover("/b/x.epub", 200, 300)
        check("cover of a book: read and scaled once, a copy to each drawing", read == 1 and c1 ~= c2 and #Data._images == 1
            and Data._images[1].bb ~= c1 and Data._images[1].bb ~= c2, tostring(read))
        c1:free(); c2:free()
        check("cover of a book: only the kept one stays in memory", alive == 1, tostring(alive))
        Data.cover("/b/x.epub", 100, 150):free()
        check("cover of a book: another cell: read", read == 2)
        row.cover_sizetag = "900x1200"
        Data.cover("/b/x.epub", 200, 300):free()
        check("cover of a book: another thumbnail: read", read == 3)
        Data.colorOn = function() return true end
        Data.cover("/b/x.epub", 200, 300):free()
        check("cover of a book: colours switched on: read", read == 4)
        table.insert(Data._images, { key = "/covers/op.jpg\n1", bb = bb(1, 1), bytes = 4 })
        Data.forgetBookCovers()
        check("forgetBookCovers: the books' only, freed", #Data._images == 1 and Data._images[1].key == "/covers/op.jpg\n1" and alive == 1,
            #Data._images .. " " .. alive)
        check("cover of a book never indexed: nothing, asked at the size of its cell", Data.cover("/b/new.epub", 353, 530) == nil
            and Data._cover_want["/b/new.epub"] and Data._cover_want["/b/new.epub"].w == 353)
        Data._images, Data._cover_want, Data._cover_tried, Data.colorOn = saved_images, {}, {}, saved_on
        for _, n in ipairs(names) do package.loaded[n] = saved[n] end
    end

    -- a long preparation of the covers: shown as it goes, never started again
    local W, werr = loadScreen("widgets")
    check("widgets.lua loads", W and type(rawget(W, "indexMissing")) == "function", werr)
    if W then
        local saved_index, saved_is, saved_px = Data.indexInBackground, Data.isIndexing, W.px
        local saved_uim = package.loaded["ui/uimanager"]
        package.loaded["ui/uimanager"] = fake_ui
        W.px = function(v) return v end
        local started, busy, drawn = 0, true, 0
        Data.indexInBackground = function() started = started + 1; return true end
        Data.isIndexing = function() return busy end
        timers = {}
        local scr
        scr = { missing = { "/a" }, _shown = true, refresh = function() drawn = drawn + 1; W.indexMissing(scr) end }
        W.indexMissing(scr)
        for _ = 1, 65 do table.remove(timers, 1)() end
        check("covers: a job of a minute: shown twice meanwhile, started once", started == 1 and drawn == 2 and #timers == 1,
            started .. " " .. drawn .. " " .. #timers)
        busy = false
        scr.missing = {}
        table.remove(timers, 1)()
        check("covers: job done: shown, no timer left", drawn == 3 and #timers == 0 and not scr._indexing)
        Data.indexInBackground, Data.isIndexing, W.px = saved_index, saved_is, saved_px
        package.loaded["ui/uimanager"] = saved_uim
    end
end

print(("\n%d passati, %d falliti"):format(passed, failed))
if failed > 0 then error("test falliti: " .. failed) end
