-- luacheck configuration for LibriMela (KOReader plugin, LuaJIT 2.1).
-- Run: luacheck src tools   (CI: .github/workflows/ci.yml)
-- tools/luacheck_syntax.py stays as the first check: it compiles every file with LuaJIT
-- and rejects any assignment to a global, also where luacheck is not installed.
std = "luajit"
codes = true
-- long Italian menu and help texts: a line limit would only split sentences
max_line_length = false
max_cyclomatic_complexity = false

read_globals = {
    "G_reader_settings", -- KOReader's global settings (reader.lua)
    "G_defaults",        -- KOReader's defaults, read-only
}

ignore = {
    "212/self",          -- self not used in a method
    "432/self",          -- self of a method defined inside another method
    "212/_.*",           -- arguments named _ or _x on purpose
    "213/_.*",           -- loop variables named _
    "211/_.*",           -- locals discarded with _
    "542",               -- empty if branch (commented fallbacks)
}

files["src/koreader/plugins/librimela.koplugin/_meta.lua"] = { ignore = { "631" } }

files["tools/*.lua"] = {
    -- the tests install their own G_reader_settings and wrap require
    globals = { "PLUGIN_DIR", "PLUGIN_FILES", "G_reader_settings", "require" },
    -- the tests replace fields of package.loaded and of their stubs, and keep long tables
    ignore = { "122", "142", "143", "211", "212", "213", "231", "311", "411", "421", "431", "432", "631" },
}

exclude_files = { "dist/**", "tools/audit/**", "**/.old/**" }
