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

Written in parts (librimela/standalone/data/): base, covers, books, shelves, stats,
history. Each one adds its functions to the same table; the rest of LibriMela only
requires this file.
--]]
local Data = require("librimela/standalone/data/base")
-- in this order: a part uses the ones before
require("librimela/standalone/data/covers")
require("librimela/standalone/data/books")
require("librimela/standalone/data/shelves")
require("librimela/standalone/data/stats")
require("librimela/standalone/data/history")

return Data
