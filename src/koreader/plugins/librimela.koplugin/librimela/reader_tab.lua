--[[--
LibriMela 4 (D4.1) - the reader drawer: the first tab of KOReader's top menu.

What SimpleUI's quick-settings tab does, rebuilt for LibriMela without depending
on it: KOReader's own TouchMenu (same tab bar, same footer, same closing and
paging) gets one more tab, first in the bar, whose page is a panel instead of a
list of items:

  * the book: real cover, title, author, current chapter (Tascabile: series and
    chapter, via the provider's optional describe(path));
  * progress: page / total, %, bar, time read, time left, pages left in the
    chapter, reading status - only data KOReader really has; missing = hidden;
  * quick actions (configurable): Indice, Segnalibri, Cerca, Vai a, Aa, Home -
    in KOReader's bottom menu (ConfigDialog), the one that slides up with it;
  * system: Wi-Fi, night mode, screen refresh, power sheet; light and warmth
    sliders (native warmth steps, Colorsoft 0-24).

Every native tab, item, callback, long press and gesture stays as it is: the
tab is only inserted in ReaderMenu's tab_item_table. The centre tap stays
LibriMela's reading controls; the top gesture opens this menu.

Hooks (reversible, idempotent, class level, originals kept in RT._orig):
  ReaderMenu.setUpdateItemTable  -> insert/remove the tab after the original
  ReaderMenu.onShowMenu          -> open on the drawer when it is the default tab
  ReaderMenu._getTabIndexFromLocation -> centre of the top edge = drawer
  ReaderMenu.onReadSettings / onSaveSettings -> the per-book "last tab" index is
      kept in KOReader's numbering (without the drawer), so turning the drawer
      off or uninstalling LibriMela never shifts the remembered tab
  TouchMenu.updateItems          -> render the panel when the drawer tab is shown;
      on any error it falls back to the next (native) tab
  ConfigDialog.update            -> the quick-action row above the native panel
      (only this book's dialog, only in standalone mode; error = native dialog)
RT.uninstall() restores every original that is still ours.
]]

local logger = require("logger")
local Tok = require("librimela/tokens")

local RT = {}

RT.TAB_ID = "librimela_reader_tab"

-- Quick actions: id -> { icon (icons/lm-*.svg), label, event (sent to the reader) }
RT.ACTIONS = {
    toc       = { icon = "toc",      label = "Indice",     event = "ShowToc" },
    bookmarks = { icon = "bookmark", label = "Segnalibri", event = "ShowBookmark" },
    search    = { icon = "search",   label = "Cerca",      event = "ShowFulltextSearchInput", cre_only = true },
    ["goto"]  = { icon = "goto",     label = "Vai a",      event = "ShowGotoDialog" },
    aa        = { icon = "themes",   label = "Aa",         panel = true },
    home      = { icon = "home",     label = "Home",       event = "Home" },
}
RT.ACTION_ORDER = { "toc", "bookmarks", "search", "goto", "aa", "home" }
RT.DEFAULT_ACTIONS = { "toc", "bookmarks", "search", "goto", "aa", "home" }

RT.STATUS_LABEL = { reading = "In lettura", abandoned = "Abbandonato", complete = "Completato" }

--------------------------------------------------------------------------
-- Settings
--------------------------------------------------------------------------
local function Settings() return require("librimela/settings") end

--- The drawer is part of the standalone interface.
function RT.enabled()
    return Settings().standaloneSwitch("reader_tab")
end

--- Top and bottom menus open separately (KOReader opens both on the top gesture).
function RT.separateMenus()
    return Settings().read("reader_tab_separate_menus") ~= false
end

function RT.openFirst()
    return Settings().read("reader_tab_open_first") ~= false
end

--- Configured actions (unknown ids dropped; nil/invalid setting = defaults).
function RT.actions()
    local list = Settings().read("reader_tab_actions")
    if type(list) ~= "table" then list = RT.DEFAULT_ACTIONS end
    local out, seen = {}, {}
    for _, id in ipairs(list) do
        if RT.ACTIONS[id] and not seen[id] then
            seen[id] = true
            table.insert(out, id)
        end
    end
    return out
end

--- Actions after turning one on or off (pure). The current order is kept; an
-- action turned on goes after the last one that precedes it in ACTION_ORDER.
function RT.withAction(list, id, on)
    local out = {}
    for _, a in ipairs(list or {}) do if a ~= id then table.insert(out, a) end end
    if not (on and RT.ACTIONS[id]) then return out end
    local rank = {}
    for i, a in ipairs(RT.ACTION_ORDER) do rank[a] = i end
    local pos = 1
    for i, a in ipairs(out) do
        if (rank[a] or 0) < rank[id] then pos = i + 1 end
    end
    table.insert(out, pos, id)
    return out
end

--- "Tendina del libro" settings submenu (LibriMela > Home e interfaccia).
-- toggle(label, key, help, separator) = Glue.toggle (on unless set to false).
--- «Azioni rapide»: the buttons of the row at the top of the reader's bottom menu (D32).
-- S-10: in Home e interfaccia by itself; the drawer's switches are fallbacks (menuItems).
function RT.actionsItem()
    local S = Settings()
    local actions = {}
    for _, id in ipairs(RT.ACTION_ORDER) do
        local a = RT.ACTIONS[id]
        local help = a.cre_only and "Solo nei libri EPUB, FB2, MOBI e simili: nei PDF e nei fumetti non compare." or nil
        table.insert(actions, {
            text = id == "aa" and "Aa (aspetto del testo)" or a.label, help_text = help,
            checked_func = function()
                for _, x in ipairs(RT.actions()) do if x == id then return true end end
                return false
            end,
            callback = function()
                local cur = RT.actions()
                local on = false
                for _, x in ipairs(cur) do if x == id then on = true end end
                S.save("reader_tab_actions", RT.withAction(cur, id, not on))
                S.flush()
            end,
        })
    end
    actions[#actions].separator = true
    table.insert(actions, {
        text = "Ripristina le azioni predefinite",
        enabled_func = function() return S.read("reader_tab_actions") ~= nil end,
        callback = function() S.save("reader_tab_actions", nil); S.flush() end,
    })
    local item = { text = "Azioni rapide", help_text = "Pulsanti della riga in cima al menu in basso del lettore. Le modifiche valgono dalla prossima apertura del menu in basso.",
          sub_item_table = actions }
    item.enabled_func = function()
        local ok, Router = pcall(require, "librimela/standalone/router")
        return not ok or Router.isStandalone()
    end
    return item
end

function RT.menuItems(toggle)
    return {
        toggle("Tendina del libro nel menu in alto", "reader_tab",
            "Prima scheda del menu in alto: copertina, avanzamento, luce e azioni rapide. Spenta: il menu in alto di KOReader com'è."),
        toggle("Apri il menu in alto sulla tendina", "reader_tab_open_first",
            "Il gesto al centro del bordo in alto apre sempre la tendina. Spento: si apre sull'ultima scheda usata in questo libro, come in KOReader."),
        toggle("Menu in alto e in basso separati", "reader_tab_separate_menus",
            "Il gesto in alto apre solo il menu in alto; il menu in basso si apre dal bordo in basso. Spento: come KOReader, che li apre insieme.",
            true),
        RT.actionsItem(),
    }
end

--------------------------------------------------------------------------
-- Book data (pure: everything read from the ui passed in; testable)
--------------------------------------------------------------------------
local function call(obj, name, ...)
    if type(obj) ~= "table" or type(obj[name]) ~= "function" then return nil end
    local ok, res = pcall(obj[name], obj, ...)
    if ok then return res end
    return nil
end

local function nonEmpty(s)
    if type(s) ~= "string" then return nil end
    s = s:gsub("^%s+", ""):gsub("%s+$", "")
    return s ~= "" and s or nil
end

local COMIC_EXT = { cbz = true, cbr = true, cb7 = true, cbt = true }

--- Everything the drawer shows, from KOReader's own modules; nil = hidden.
-- { title, authors, chapter, series, source, kind ("book"|"pdf"|"comic"),
--   page, pages, percent (0..1), chapter_left, read_secs, left_secs, status,
--   status_label, provider (true for a provider's file: % is the chapter's) }
function RT.bookData(ui, describe)
    local doc = ui and ui.document
    if not doc then return nil end
    local file = doc.file
    local d = {}
    local ext = (tostring(file or ""):match("%.([^%./]+)$") or ""):lower()
    if COMIC_EXT[ext] then d.kind = "comic"
    elseif doc.provider == "crengine" or ui.rolling then d.kind = "book"
    else d.kind = "pdf" end

    local props = ui.doc_props or {}
    d.title = nonEmpty(props.display_title) or nonEmpty(props.title)
    local authors = nonEmpty(props.authors)
    d.authors = authors and authors:gsub("\n", ", ") or nil

    d.page = tonumber(call(ui, "getCurrentPage"))
    d.pages = tonumber(call(doc, "getPageCount"))
    if d.page and d.pages and d.pages > 0 then
        d.percent = math.max(0, math.min(1, d.page / d.pages))
    else
        d.page, d.pages = nil, nil
    end

    -- chapter (TOC): books and PDFs that have one; comics only if they have one too
    if d.page and ui.toc then
        d.chapter = nonEmpty(call(ui.toc, "getTocTitleByPage", d.page))
        if d.chapter then
            local left = tonumber(call(ui.toc, "getChapterPagesLeft", d.page))
            if left and left >= 0 then d.chapter_left = left end
        end
    end

    -- provider (Tascabile): the file is one chapter of a series
    local info = describe and describe(file)
    if type(info) == "table" then
        d.provider = true
        d.series = nonEmpty(info.series)
        d.source = nonEmpty(info.source)
        d.cover_file = nonEmpty(info.cover_file)
        local Data = require("librimela/standalone/data")
        d.chapter = Data.chapterLabel(nonEmpty(info.chapter)) or d.chapter -- S-07: «Issue» -> «Numero»
        -- the file's own title is a download name: the series is the title
        if d.series then d.title = d.series end
        d.chapter_left = nil -- the whole file is the chapter: "pages left" = pages - page
    end

    -- statistics plugin: only real numbers (no estimate before a page was read)
    local st = ui.statistics
    if st and call(st, "isEnabled") then
        local secs = tonumber(st.book_read_time)
        local read_pages = tonumber(st.book_read_pages)
        if secs and secs > 0 then d.read_secs = secs end
        local avg = tonumber(st.avg_time)
        if avg and avg > 0 and read_pages and read_pages > 0 and d.page and d.pages then
            -- same formula as KOReader's footer ("time to read the book"):
            -- pages left as the document counts them (hidden flows excluded) x avg
            local left = tonumber(call(doc, "getTotalPagesLeft", d.page)) or (d.pages - d.page)
            d.left_secs = math.max(0, left) * avg
            d.avg = avg
        end
    end
    -- 4.12.0: where the chapters start (marks on the progress bar)
    if d.page and not d.provider and ui.toc then
        local ticks = call(ui.toc, "getTocTicksFlattened")
        if type(ticks) == "table" and #ticks > 0 then
            d.ticks = ticks
            d.bar_ticks = RT.barTicks(ui.toc) or ticks -- 4.13.1: first-level chapters
        end
    end

    local ds = ui.doc_settings
    local summary = ds and call(ds, "readSetting", "summary")
    local status = type(summary) == "table" and summary.status or nil
    if RT.STATUS_LABEL[status] then
        d.status = status
        d.status_label = RT.STATUS_LABEL[status]
    end
    return d
end

local function duration(secs)
    return require("librimela/standalone/data").formatDuration(secs)
end

--- Text of the book block (pure), all inside the column beside the cover.
-- returns { page = "Pagina 12 di 300", percent = "4%", main = page .. " · " .. percent,
--           times = "Letto 1 h 05 min · restano circa 3 h 10 min",
--           chapter = "Capitolo 3 · 7 pagine alla fine" }  (each nil when unknown)
function RT.progressLines(d)
    local out = {}
    if d.page then
        local pct = math.floor(d.percent * 100 + 0.5)
        -- a provider's file is one chapter: never the series' progress
        out.page = string.format(d.provider and "Capitolo · pagina %d di %d" or "Pagina %d di %d", d.page, d.pages)
        out.percent = pct .. "%"
        out.main = out.page .. " · " .. out.percent
    end
    local t = {}
    if d.read_secs then table.insert(t, "Letto " .. duration(d.read_secs)) end
    if d.left_secs and d.left_secs >= 60 then
        table.insert(t, (#t > 0 and "restano circa " or "Restano circa ") .. duration(d.left_secs))
    end
    if #t > 0 then out.times = table.concat(t, " · ") end
    if d.chapter then
        out.chapter = d.chapter
        if d.chapter_left and d.chapter_left > 0 then
            out.chapter = out.chapter .. " · " .. (d.chapter_left == 1 and "1 pagina alla fine"
                or (d.chapter_left .. " pagine alla fine"))
        end
    end
    return out
end

--- Pure (4.12.0 reader mockups): 25 min -> "25 min", 130 min -> "2 h 10".
function RT.shortDuration(secs)
    local m = math.max(1, math.floor((tonumber(secs) or 0) / 60 + 0.5))
    if m < 60 then return m .. " min" end
    return string.format("%d h %02d", math.floor(m / 60), m % 60)
end

--- Pure (4.12.0 reader mockups): the big numbers under the book, { { value, label }, ... }:
-- the percentage read, then what is left of the chapter and of the book, in time when
-- the statistics know the reading speed, in pages otherwise. Unknown facts are left out.
function RT.statCells(d)
    local out = {}
    if not (type(d) == "table" and d.page and d.pages) then return out end
    table.insert(out, { value = math.floor(d.percent * 100 + 0.5) .. "%", label = "Letto" })
    local function left(pages)
        if d.avg then return RT.shortDuration(pages * d.avg) end
        return pages == 1 and "1 pag." or (pages .. " pag.")
    end
    local book_left = math.max(0, d.pages - d.page)
    if d.provider then
        -- a provider's file is one chapter: never the series' numbers
        table.insert(out, { value = left(book_left), label = "Al capitolo" })
        return out
    end
    if d.chapter_left then table.insert(out, { value = left(d.chapter_left), label = "Al capitolo" }) end
    table.insert(out, { value = left(book_left), label = "Al libro" })
    return out
end

--------------------------------------------------------------------------
-- Tab descriptor
--------------------------------------------------------------------------

--- Icon of the tab: LibriMela's own svg (path relative to KOReader's icon dir),
-- KOReader's book icon when the plugin folder can't be reached that way.
function RT.tabIcon(plugin_path)
    local ok, lfs = pcall(require, "libs/libkoreader-lfs")
    if ok and type(plugin_path) == "string" then
        local rel = plugin_path:gsub("^%./", "")
        if rel:sub(1, 1) == "/" then
            local cwd = lfs.currentdir()
            if cwd and rel:sub(1, #cwd + 1) == cwd .. "/" then rel = rel:sub(#cwd + 2) else rel = nil end
        end
        if rel and lfs.attributes(rel .. "/icons/lm-library.svg", "mode") == "file" then
            -- IconWidget looks in "resources/icons/mdlight/<name>.svg"
            return "../../../" .. rel .. "/icons/lm-library"
        end
    end
    return "book.opened"
end

function RT.newTab(plugin_path, fm)
    return { id = RT.TAB_ID, icon = RT.tabIcon(plugin_path), remember = false, _lm_reader_tab = true,
             _lm_fm_tab = fm and true or nil }
end

local function tabIndex(menu)
    local t = menu and menu.tab_item_table
    if type(t) ~= "table" then return nil end
    for i, tab in ipairs(t) do
        if type(tab) == "table" and tab._lm_reader_tab then return i end
    end
end
RT.tabIndex = tabIndex

--- S-13 (14/12/2026): with the drawer KOReader's "file browser" tab of the reader shows
-- the house (touch_menu.lua): it now always leaves the book for the Home, not for the
-- screen the book was opened from. Wrapped once; KOReader's callback still closes the book.
local function wrapHouse(menu, fm)
    if fm then return end
    for _, tab in ipairs(menu.tab_item_table) do
        if type(tab) == "table" and tab.icon == "appbar.filebrowser" and type(tab.callback) == "function"
                and not tab._lm_house then
            local orig = tab.callback
            tab._lm_house = true
            tab.callback = function(...)
                if tabIndex(menu) then
                    local ok, Router = pcall(require, "librimela/standalone/router")
                    if ok and Router.isStandalone() then Router.markGoHome() end
                end
                return orig(...)
            end
        end
    end
end

--- Insert (enabled) or remove (disabled) the drawer tab; idempotent.
-- Keeps last_tab_index pointing at the same native tab.
function RT.prepare(menu, enabled, plugin_path, fm)
    local t = menu and menu.tab_item_table
    if type(t) ~= "table" then return end
    local idx = tabIndex(menu)
    local want = enabled and true or false
    if want and not idx then
        table.insert(t, 1, RT.newTab(plugin_path, fm))
        if not menu._lm_rt_shifted then
            menu._lm_rt_shifted = true
            if tonumber(menu.last_tab_index) then menu.last_tab_index = menu.last_tab_index + 1 end
        end
    elseif not want and idx then
        table.remove(t, idx)
    end
    wrapHouse(menu, fm)
    if not want and menu._lm_rt_shifted then
        menu._lm_rt_shifted = nil
        if tonumber(menu.last_tab_index) then menu.last_tab_index = math.max(1, menu.last_tab_index - 1) end
    end
end

--- The tab to open: the drawer when it is the default and no tab was asked for
-- (tab_index nil: menu key, Dispatcher, centre of the top edge).
function RT.resolve(menu, tab_index, open_first)
    local idx = tabIndex(menu)
    if idx and open_first and tab_index == nil then return idx end
    return tab_index
end

--- A menu just opened on the drawer: TouchMenu starts from it and KOReader saves, at the
-- close, the tab TouchMenu remembers. `last` (drawer counted) goes there instead, so
-- opening the drawer does not lose the tab KOReader remembers; a tab tapped still wins.
function RT.keepTab(menu, last)
    local idx = tabIndex(menu)
    local tm = menu.menu_container and menu.menu_container[1]
    if idx and type(tm) == "table" and tm.last_index == idx and tonumber(last) then
        tm.last_index = math.min(last, #menu.tab_item_table)
    end
end

--- A top-edge gesture in the middle third (KOReader opens the last tab there).
function RT.isCentre(ges, screen_w)
    if not (ges and ges.pos and screen_w) then return true end
    return ges.pos.x >= screen_w / 3 and ges.pos.x <= screen_w * 2 / 3
end

--------------------------------------------------------------------------
-- Panel
--------------------------------------------------------------------------
local function closeMenu(ui)
    if ui and ui.menu and ui.menu.onTapCloseMenu then
        ui.menu:onTapCloseMenu() -- top menu and bottom config, as KOReader does
    elseif ui and ui.menu and ui.menu.onCloseFileManagerMenu then
        ui.menu:onCloseFileManagerMenu() -- the file manager's top menu (4.1.1)
    end
end

local function runAction(plugin, id)
    local a = RT.ACTIONS[id]
    local ui = plugin and plugin.ui
    if not (a and ui) then return end
    closeMenu(ui)
    if id == "home" then
        -- the Home after the book, not the screen it was opened from
        local ok, Router = pcall(require, "librimela/standalone/router")
        if ok and Router.isStandalone() then Router.markGoHome() end
    end
    local UIManager = require("ui/uimanager")
    UIManager:nextTick(function()
        if a.panel then
            plugin:onABXShowPanel()
        else
            local Event = require("ui/event")
            ui:handleEvent(Event:new(a.event))
        end
    end)
end

--- Round icon button with a label below; buttons spread over a row (design
-- system, librimela/ui: shared with the quick panel).
function RT.labelledButton(o) return require("librimela/ui").labelledButton(o) end
function RT.buttonRow(list, width, size) return require("librimela/ui").buttonRow(list, width, size) end

--- Icon and label of an action. 4.10.16 (group 4, item 7): «Home» is always the
-- Home, with the house icon, whatever the book was opened from (it said «Libreria»
-- for a book opened from the Libreria, with the house icon, in the EPUB only).
function RT.actionLook(id)
    local a = RT.ACTIONS[id]
    return a.icon, a.label
end

--- The quick actions (Indice, Segnalibri, Cerca, Vai a, Aa, Home) as one row: it
-- lives in KOReader's bottom menu (ConfigDialog), above its own panel - the menu
-- that slides up together with the top menu (user's choice, 06/12/2026).
function RT.actionRow(plugin, width)
    local ui = plugin and plugin.ui
    if not (ui and ui.document) then return nil end
    local UI = require("librimela/ui")
    if plugin.path then UI.path = plugin.path end
    local is_cre = ui.document.provider == "crengine"
    local list = {}
    for _, id in ipairs(RT.actions()) do
        local a = RT.ACTIONS[id]
        -- 4.12.0: the row is drawn inside the Aa panel: «Aa» (it opens this same panel) is left out
        if not (a.cre_only and not is_cre) and not a.panel then
            local icon, label = RT.actionLook(id)
            table.insert(list, RT.labelledButton{ icon = icon, label = label, name = "rt_" .. id, size = 48,
                callback = function() runAction(plugin, id) end })
        end
    end
    return RT.buttonRow(list, width, 48)
end

--- 4.10.19 (review LM-ui M1): the cover of the drawer, read once per menu. A cover
-- replaced (other colour or size) is freed at once; the one still held is freed
-- when the menu closes (ReaderMenu builds a new TouchMenu at every opening).
-- load() reads the image; returns the cache { file, w, color, bb }.
function RT.coverCache(menu, file, w, color, load)
    local cache = menu._lm_rt_cover
    if cache and cache.file == file and cache.w == w and cache.color == color then return cache end
    if cache and cache.bb and cache.bb.free then cache.bb:free() end
    cache = { file = file, w = w, color = color, bb = load() }
    menu._lm_rt_cover = cache
    if not menu._lm_rt_cover_hook then
        menu._lm_rt_cover_hook = true
        local orig = menu.onCloseWidget
        menu.onCloseWidget = function(m, ...)
            local c = m._lm_rt_cover
            m._lm_rt_cover = nil
            if c and c.bb and c.bb.free then c.bb:free() end
            if orig then return orig(m, ...) end
        end
    end
    return cache
end

--- Sizes of the «Libro» tab (logical px). Review of 4.12.0: in landscape the tab
-- was taller than the screen and the menu's last row was cut off: there a smaller
-- cover and tighter gaps.
function RT.layout(sw, sh)
    if tonumber(sw) and tonumber(sh) and sw > sh then
        return { cover_h = 84, gap = 8, top = 8 }
    end
    return { cover_h = 132, gap = 16, top = 14 }
end

--- x of the chapter marks on a bar `width` px wide (pure). E-3 of 4.13.0: a book with
-- hundreds of TOC entries (Dune) had its bar covered by marks: a mark closer than
-- `min_gap` to the last is skipped, so many entries give a regular subset (4.13.1: no
-- more «none when too many», which hid them from ~46 entries on).
-- `edge`: no mark that close to either end (default 2).
function RT.tickXs(ticks, pages, width, min_gap, edge)
    local out = {}
    pages, edge = tonumber(pages), edge or 2
    if type(ticks) ~= "table" or not pages or pages < 1 then return out end
    local last = -math.huge
    for _, pg in ipairs(ticks) do
        local x = math.floor(width * ((tonumber(pg) or 1) - 1) / pages)
        if x > edge and x < width - edge and x - last >= min_gap then
            out[#out + 1] = x
            last = x
        end
    end
    return out
end

--- Pages where the bar's marks go (4.13.1): the first-level chapters when there are at
-- least two, else every TOC entry. nil without a TOC.
function RT.barTicks(toc)
    if type(toc) ~= "table" then return nil end
    local ok, top = pcall(function() return toc:getTocTicks(1) end)
    if ok and type(top) == "table" and #top >= 2 then return top end
    local okf, flat = pcall(function() return toc:getTocTicksFlattened() end)
    return okf and type(flat) == "table" and flat or nil
end

function RT.buildPanel(menu, plugin)
    local Blitbuffer = require("ffi/blitbuffer")
    local Device = require("device")
    local Event = require("ui/event")
    local FrameContainer = require("ui/widget/container/framecontainer")
    local LeftContainer = require("ui/widget/container/leftcontainer")
    local RightContainer = require("ui/widget/container/rightcontainer")
    local OverlapGroup = require("ui/widget/overlapgroup")
    local Geom = require("ui/geometry")
    local HorizontalGroup = require("ui/widget/horizontalgroup")
    local HorizontalSpan = require("ui/widget/horizontalspan")
    local LineWidget = require("ui/widget/linewidget")
    local UIManager = require("ui/uimanager")
    local VerticalGroup = require("ui/widget/verticalgroup")
    local VerticalSpan = require("ui/widget/verticalspan")
    local UI = require("librimela/ui")
    local W = require("librimela/standalone/widgets")
    local Data = require("librimela/standalone/data")
    local Quick = require("librimela/standalone/quick")
    local Registry = package.loaded["librimela/content/registry"]
    local px = UI.px
    local function hex(c) return Blitbuffer.colorFromString(c) end

    if plugin and plugin.path then UI.path = plugin.path end
    local ui = plugin.ui
    local width = menu.item_width or (menu.width - 2 * (menu.padding or 0))
    local pad = px(24)
    local inner = width - 2 * pad
    local rows = VerticalGroup:new{ align = "left" }
    local function add(w, space)
        table.insert(rows, w)
        if space then table.insert(rows, VerticalSpan:new{ width = space }) end
    end
    local function rule()
        add(LineWidget:new{ background = hex(UI.COLOR.rule), dimen = Geom:new{ w = inner, h = px(1) } }, px(14))
    end
    local function rebuild()
        if menu.item_table and menu.item_table._lm_reader_tab then menu:updateItems() end
    end

    local Screen = Device.screen
    local L = RT.layout(Screen and Screen:getWidth(), Screen and Screen:getHeight())
    add(VerticalSpan:new{ width = px(L.top) })

    -- outside a book (the file manager's top menu, 4.1.1): only the system part
    if ui.document then
    -- 1. the book: cover, and beside it title, author, chapter and the progress
    --    (thin bar inside the text column: no separate block)
    local d = RT.bookData(ui, Registry and Registry.describe) or {}
    local p = RT.progressLines(d)
    local cover_h = px(L.cover_h)
    local cover_w = math.floor(cover_h * 2 / 3)
    local file = ui.document and ui.document.file
    -- the cover is read once per menu: a light or Wi-Fi change rebuilds the panel
    -- with a copy (the ImageWidget frees its own image when the panel goes)
    local color = UI.colorOn()
    local cache = RT.coverCache(menu, file, cover_w, color, function()
        if d.cover_file then -- 4.10.28: «Correzione colori» as for the other covers
            local cb = Data.grayCover(Data.imageFile(d.cover_file, cover_w, cover_h), color)
            return color and require("librimela/colorfix").saturate(cb) or cb
        end
        return file and Data.cover(file, cover_w, cover_h)
    end)
    local bb = cache.bb and cache.bb:copy() or nil
    local cover = W.cover(bb, d.title, d.authors, cover_w, cover_h)
    local text_w = inner - cover_w - px(18)
    local info = VerticalGroup:new{ align = "left" }
    local function line(t, size, opts)
        if not t then return end
        if #info > 0 then table.insert(info, VerticalSpan:new{ width = px(opts and opts.gap or 3) }) end
        local widget
        if opts and opts.caps and W.capsText then
            widget = W.capsText(t, size, { color = opts.color, max_width = text_w })
        else
            widget = UI.text(t, size, { bold = opts and opts.bold, color = opts and opts.color, max_width = text_w,
                face = opts and opts.face })
        end
        table.insert(info, widget)
    end
    -- D98: the title in the serif of the screens
    line(d.title or "", 20, { bold = true, face = W.serifFace and W.serifFace(20, true) or nil })
    if d.provider then
        line(p.chapter, 14, { color = Tok.COLOR.text2 })
        line(d.source, 12, { color = UI.COLOR.text2 })
    else
        line(d.authors, 14, { color = Tok.COLOR.text2 })
        line(p.chapter, 13, { color = UI.COLOR.text2 })
    end
    line(d.status_label, Tok.FONT_SIZE.label_small, { caps = true, color = UI.COLOR.text2, gap = 8 })
    local info_h = math.max(cover_h, info:getSize().h)
    add(HorizontalGroup:new{ align = "center", cover, HorizontalSpan:new{ width = px(18) },
        LeftContainer:new{ dimen = Geom:new{ w = text_w, h = info_h }, info } }, px(L.gap))
    -- 4.12.0 (reader mockups): big numbers (read, left in the chapter, left in the book)
    local cells = RT.statCells(d)
    if #cells > 0 then
        local cell_w = math.floor(inner / #cells)
        local stats = HorizontalGroup:new{ align = "top" }
        for _, c in ipairs(cells) do
            table.insert(stats, LeftContainer:new{ dimen = Geom:new{ w = cell_w, h = px(56) },
                W.statNumber(c.value, c.label) })
        end
        add(stats, px(12))
    end
    if p.page then
        -- the page, then the bar as wide as the panel with a mark where each chapter starts
        add(UI.text(p.page, 13, { bold = true, max_width = inner }), px(6))
        local bar_h, tick_h = px(UI.len("track_h")), px(13)
        local bar = OverlapGroup:new{ dimen = Geom:new{ w = inner, h = tick_h } }
        local track = UI.Track:new{ width = inner, height = bar_h, value = d.percent }
        track.overlap_offset = { 0, math.floor((tick_h - bar_h) / 2) }
        table.insert(bar, track)
        for _, x in ipairs(RT.tickXs(d.bar_ticks or d.ticks, d.pages, inner, px(12), px(2))) do
            local tick = LineWidget:new{ background = hex(Tok.COLOR.text2), dimen = Geom:new{ w = px(2), h = tick_h } }
            tick.overlap_offset = { x, 0 }
            table.insert(bar, tick)
        end
        add(bar, px(L.gap))
    end
    rule()
    end

    local SYS = 44 -- compact: the bottom menu slides up under this one
    local function labelled(o) o.size = SYS; return RT.labelledButton(o) end
    local function buttonRow(list)
        local row = RT.buttonRow(list, inner, SYS)
        if row then add(row, px(10)) end
    end

    -- 4. system
    add(W.sectionLabel("Dispositivo", inner), px(8))
    local st = Quick.state()
    local sys = {}
    if st.wifi ~= nil then
        table.insert(sys, labelled{ icon = "wifi", label = st.wifi and "Wi-Fi sì" or "Wi-Fi no",
            selected = st.wifi, name = "rt_wifi",
            callback = function() Quick.toggleWifi(function() UIManager:nextTick(rebuild) end) end })
    end
    table.insert(sys, labelled{ icon = "moon", label = "Notte", selected = st.night, name = "rt_night",
        callback = function()
            ui:handleEvent(Event:new("ToggleNightMode"))
            UIManager:nextTick(rebuild)
        end })
    -- S-07: «Aggiorna» is a new version; this redraws the screen
    table.insert(sys, labelled{ icon = "restart", label = "Ridisegna", name = "rt_refresh",
        callback = function()
            closeMenu(ui)
            UIManager:nextTick(function() ui:handleEvent(Event:new("FullRefresh")) end)
        end })
    table.insert(sys, labelled{ icon = "power", label = "Spegni", name = "rt_power",
        callback = function()
            closeMenu(ui)
            UIManager:show(require("librimela/controls").PowerSheet:new{})
        end })
    buttonRow(sys)

    -- light and warmth side by side (same native steps as the Aa panel and the
    -- quick panel: services in standalone/quick)
    local light = Quick.lightRange(Device)
    if light then
        local warmth = Quick.warmthRange(Device)
        local gap = px(24)
        local sw = warmth and math.floor((inner - gap) / 2) or inner
        -- the value in numbers above each slider, as in the quick panel
        local values = Quick.valueLabels(light, warmth)
        local lh = px(W.SECTION_LABEL_H)
        local function titled(label, value)
            return OverlapGroup:new{ dimen = Geom:new{ w = sw, h = lh },
                LeftContainer:new{ dimen = Geom:new{ w = sw, h = lh }, W.sectionLabel(label, sw) },
                RightContainer:new{ dimen = Geom:new{ w = sw, h = lh }, UI.text(value, 13, { bold = true }) } }
        end
        local heads = HorizontalGroup:new{ align = "center", titled("Luce", values.light) }
        if warmth then
            table.insert(heads, HorizontalSpan:new{ width = gap })
            table.insert(heads, titled("Calore", values.warmth))
        end
        add(heads)
        local sliders = HorizontalGroup:new{ align = "center", UI.slider{
            width = sw, name = "rt_brightness", min = light.min, max = light.max, step = 1,
            value = light.value, left_icon = "sun-low", right_icon = "sun",
            on_change = function(v) Quick.setLight(v, Device); rebuild() end,
        } }
        if warmth then
            table.insert(sliders, HorizontalSpan:new{ width = gap })
            table.insert(sliders, UI.slider{
                width = sw, name = "rt_warmth", min = 0, max = warmth.max, step = warmth.step,
                value = warmth.value, left_icon = "cool", right_icon = "warm", fill = Tok.COLOR.text3,
                on_change = function(v) Quick.setWarmth(v, Device); rebuild() end,
            })
        end
        add(sliders, px(4))
    end
    add(VerticalSpan:new{ width = px(8) })

    return FrameContainer:new{ padding = 0, padding_left = pad, padding_right = pad, margin = 0,
        bordersize = 0, width = width, rows }
end

--------------------------------------------------------------------------
-- Bottom menu (ConfigDialog): the quick-action row above KOReader's own panel
--------------------------------------------------------------------------
--- Insert the action row at the top of the dialog frame built by ConfigDialog:update().
-- Every native tab, option and callback below it is untouched.
function RT.decorateConfig(dialog, plugin)
    local frame = dialog.dialog_frame
    local vg = frame and frame[1]
    if type(vg) ~= "table" or vg._lm_rt_row then return false end
    local Blitbuffer = require("ffi/blitbuffer")
    local Geom = require("ui/geometry")
    local LineWidget = require("ui/widget/linewidget")
    local VerticalSpan = require("ui/widget/verticalspan")
    local UI = require("librimela/ui")
    if vg.resetLayout then vg:resetLayout() end
    local w = vg:getSize().w
    local row = RT.actionRow(plugin, w)
    if not row then return false end
    table.insert(vg, 1, VerticalSpan:new{ width = UI.px(10) })
    table.insert(vg, 2, row)
    table.insert(vg, 3, VerticalSpan:new{ width = UI.px(6) })
    table.insert(vg, 4, LineWidget:new{ background = Blitbuffer.colorFromString(UI.COLOR.rule),
        dimen = Geom:new{ w = w, h = UI.px(1) } })
    vg._lm_rt_row = true
    if vg.resetLayout then vg:resetLayout() end
    return true
end

--------------------------------------------------------------------------
-- TouchMenu: render the panel in place of the item list
--------------------------------------------------------------------------
local function renderPanel(self, plugin)
    local Device = require("device")
    local FocusManager = require("ui/widget/focusmanager")
    local UIManager = require("ui/uimanager")
    local BD = require("ui/bidi")
    local datetime = require("datetime")

    local panel = RT.buildPanel(self, plugin) -- may raise: nothing changed yet

    self.item_group:clear()
    self.layout = {}
    table.insert(self.item_group, self.bar)
    table.insert(self.layout, self.bar.icon_widgets)
    self.page = 1
    self.page_num = 1
    table.insert(self.item_group, panel)
    table.insert(self.item_group, self.footer_top_margin)
    table.insert(self.item_group, self.footer)
    self.page_info_text:setText("")
    -- D4.7: the same tab bar as the other tabs (when the top menu is redrawn)
    local okT, TMR = pcall(require, "librimela/touch_menu")
    if okT and TMR.enabled() then
        local okB, errB = pcall(TMR.restyleBar, self)
        if not okB then logger.warn("LibriMela top menu: tab bar kept:", errB) end
        pcall(TMR.restyleFrame, self)
    end
    self.page_info_left_chev:showHide(false)
    self.page_info_right_chev:showHide(false)

    -- clock, Wi-Fi and battery with the same text as the Home and Library status
    -- bar; KOReader's own format if that fails
    local okS, left, right = pcall(function() return require("librimela/standalone/widgets").statusText() end)
    local txt
    if okS and left then
        txt = (right and right ~= "") and (left .. "  ·  " .. right) or left
    else
        txt = datetime.secondsToHour(os.time(), G_reader_settings:isTrue("twelve_hour_clock"))
        if Device:hasBattery() then
            local powerd = Device:getPowerDevice()
            local lvl = powerd:getCapacity()
            local sym = powerd:getBatterySymbol(powerd:isCharged(), powerd:isCharging(), lvl)
            txt = BD.wrap(txt) .. " " .. BD.wrap("⌁") .. BD.wrap(sym) .. BD.wrap(lvl .. "%")
        end
    end
    self.time_info:setText(txt)

    local old_dimen = self.dimen:copy()
    self.dimen.w = self.width
    self.dimen.h = self.item_group:getSize().h + self.bordersize * 2 + self.padding
    self:moveFocusTo(self.cur_tab, 1, FocusManager.NOT_FOCUS)
    local keep_bg = old_dimen and self.dimen.h >= old_dimen.h
    UIManager:setDirty((self.is_fresh or keep_bg) and self.show_parent or "all", function()
        local refresh_dimen = old_dimen and old_dimen:combine(self.dimen) or self.dimen
        local refresh_type = "ui"
        if self.is_fresh then
            refresh_type = "flashui"
            self.is_fresh = false
        end
        -- 4.10.19 (review LM-ui M2): the panel shows the book's cover
        local c = self._lm_rt_cover
        return refresh_type, refresh_dimen, require("librimela/ui").dither({ has_images = c ~= nil and c.bb ~= nil })
    end)
end

--------------------------------------------------------------------------
-- Install / uninstall
--------------------------------------------------------------------------
RT._orig = nil   -- { [Class] = { name = original } } while installed
RT.plugin = nil  -- the LibriMela instance of the open book

local function wrap(Class, name, fn)
    RT._orig[Class] = RT._orig[Class] or {}
    RT._orig[Class][name] = Class[name]
    RT._mine = RT._mine or {}
    RT._mine[Class] = RT._mine[Class] or {}
    RT._mine[Class][name] = fn
    Class[name] = fn
end


local function pluginPath() return RT.plugin and RT.plugin.path end

local installAll

--- Install once (later calls only change the plugin instance). D4.11: all or
-- nothing; an error half-way puts back every method already wrapped.
function RT.install(plugin, RM, TM, CD)
    RT.plugin = plugin
    if RT._orig then return true end -- already installed: only the instance changes
    local ok, err = pcall(installAll, plugin, RM, TM, CD)
    if ok then return true end
    RT.uninstall()
    logger.warn("LibriMela reader tab: not installed, KOReader's menus kept:", err)
    return false
end

installAll = function(_plugin, RM, TM, CD)
    if not RM then -- real classes (tests pass their own, and a ConfigDialog only if they want it)
        RM = require("apps/reader/modules/readermenu")
        TM = require("ui/widget/touchmenu")
        local okCD, ConfigDialog = pcall(require, "ui/widget/configdialog")
        CD = okCD and type(ConfigDialog) == "table" and ConfigDialog or nil
    end
    RT._orig = {}
    RT._cd = CD

    -- 4.10.6: this installation's originals, kept in the closure (never cleared by an
    -- uninstall): a wrapper still called through another patch's chain after the
    -- uninstall, or after a new install, reaches its own original, never nil or itself
    local seen = {}
    local function W(Class, name, fn)
        seen[Class] = seen[Class] or {}
        seen[Class][name] = Class[name]
        wrap(Class, name, fn)
    end
    local function O(Class, name) return seen[Class] and seen[Class][name] end

    if CD and type(CD.update) == "function" then
        W(CD, "update", function(self, ...)
            local r = O(CD, "update")(self, ...)
            local p = RT.plugin
            if not (p and p.ui and self.ui == p.ui) then return r end
            -- D4.4: LibriMela's bottom menu, drawn from the same native options;
            -- on any error KOReader's own frame (built above) stays
            local okCP, CP = pcall(require, "librimela/config_panel")
            if okCP and CP.enabled() then
                local native = { frame = self.dialog_frame, layout = self.layout, top = self[1] }
                local row = RT.enabled() and function(w) return RT.actionRow(p, w) end or nil
                local ok, err = pcall(CP.restyle, self, p, row)
                if ok then return r end
                logger.warn("LibriMela bottom menu: native panel kept:", err)
                self.dialog_frame, self.layout, self[1] = native.frame, native.layout, native.top
            end
            if RT.enabled() then
                local ok, err = pcall(RT.decorateConfig, self, p)
                if not ok then logger.warn("LibriMela reader tab: bottom row failed:", err) end
            end
            return r
        end)
    end

    W(RM, "setUpdateItemTable", function(self, ...)
        local r = O(RM, "setUpdateItemTable")(self, ...)
        local ok, err = pcall(RT.prepare, self, RT.enabled(), pluginPath())
        if not ok then logger.warn("LibriMela reader tab: prepare failed:", err) end
        return r
    end)

    W(RM, "onShowMenu", function(self, tab_index, do_not_show)
        if self.tab_item_table == nil then self:setUpdateItemTable() end
        local ok, err = pcall(RT.prepare, self, RT.enabled(), pluginPath())
        if not ok then logger.warn("LibriMela reader tab: prepare failed:", err) end
        if not do_not_show then
            local ok2, idx = pcall(RT.resolve, self, tab_index, RT.openFirst())
            if ok2 then tab_index = idx end
        end
        local r = O(RM, "onShowMenu")(self, tab_index, do_not_show)
        pcall(RT.keepTab, self, self.last_tab_index)
        return r
    end)

    if RM._getTabIndexFromLocation then
        W(RM, "_getTabIndexFromLocation", function(self, ges)
            local idx = O(RM, "_getTabIndexFromLocation")(self, ges)
            -- the right and left thirds keep KOReader's meaning (last / first tab);
            -- the centre ("last tab") becomes the drawer when it is the default
            local Screen = require("device").screen
            if RT.isCentre(ges, Screen:getWidth()) then
                local ok, r = pcall(RT.resolve, self, nil, RT.openFirst())
                if ok and r then return r end
            end
            return idx
        end)
    end

    -- KOReader opens the bottom menu together with the top one (global setting
    -- "show_bottom_menu"). With the drawer they stay separate (user's choice,
    -- 06/12/2026): the top gesture opens only the top menu, the bottom gesture only
    -- the bottom one. The setting itself is never changed: during the top-menu call
    -- the reader's ReaderConfig ignores ShowConfigMenu (instance field, restored).
    for _, name in ipairs({ "onTapShowMenu", "onSwipeShowMenu", "onPressMenu" }) do
        if type(RM[name]) == "function" then
            W(RM, name, function(self, ...)
                local cfg = self.ui and self.ui.config
                if not (cfg and RT.enabled() and RT.separateMenus()) then
                    return O(RM, name)(self, ...)
                end
                local had, saved = rawget(cfg, "onShowConfigMenu") ~= nil, rawget(cfg, "onShowConfigMenu")
                cfg.onShowConfigMenu = function() end
                local ok, r = pcall(O(RM, name), self, ...)
                if had then cfg.onShowConfigMenu = saved else cfg.onShowConfigMenu = nil end
                if not ok then error(r, 0) end
                return r
            end)
        end
    end

    W(RM, "onReadSettings", function(self, config, ...)
        local r = O(RM, "onReadSettings")(self, config, ...)
        self._lm_rt_shifted = nil -- the stored index is KOReader's numbering
        if tabIndex(self) then
            self._lm_rt_shifted = true
            if tonumber(self.last_tab_index) then self.last_tab_index = self.last_tab_index + 1 end
        end
        return r
    end)

    W(RM, "onSaveSettings", function(self, ...)
        if not self._lm_rt_shifted then return O(RM, "onSaveSettings")(self, ...) end
        local li = self.last_tab_index
        self.last_tab_index = math.max(1, (tonumber(li) or 2) - 1)
        local ok, r = pcall(O(RM, "onSaveSettings"), self, ...)
        self.last_tab_index = li
        if not ok then error(r) end
        return r
    end)

    W(TM, "updateItems", function(self, target_page, target_item_id)
        if not (self.item_table and self.item_table._lm_reader_tab) then
            return O(TM, "updateItems")(self, target_page, target_item_id)
        end
        local fm_tab = self.item_table._lm_fm_tab
        local plugin_now = fm_tab and RT.fm_plugin or RT.plugin
        local ok, err = false, "no reader"
        if plugin_now and plugin_now.ui and (fm_tab or plugin_now.ui.document) then
            ok, err = pcall(renderPanel, self, plugin_now)
        end
        if not ok then
            logger.warn("LibriMela reader tab: panel failed, native tab shown:", err)
            -- fallback: the next tab (KOReader's first native one)
            local idx = 1
            for i, tab in ipairs(self.tab_item_table or {}) do
                if tab == self.item_table then idx = i; break end
            end
            local next_tab = self.tab_item_table and self.tab_item_table[idx + 1]
            if next_tab and not self._lm_rt_fallback then
                self._lm_rt_fallback = true
                local okS, errS = pcall(self.bar.switchToTab, self.bar, idx + 1)
                self._lm_rt_fallback = nil
                if not okS then error(errS, 0) end
            else
                -- D4.11: no other tab (or already falling back): KOReader's own drawing
                return O(TM, "updateItems")(self, target_page, target_item_id)
            end
        end
    end)
    return true
end

--- Restore every original that is still ours (another patch wrapping on top of
-- ours keeps working: we leave that slot alone).
function RT.uninstall()
    if not RT._orig then return end
    for Class, names in pairs(RT._orig) do
        for name, fn in pairs(names) do
            if Class[name] == RT._mine[Class][name] then Class[name] = fn end
        end
    end
    RT._orig, RT._mine, RT.plugin, RT._cd = nil, nil, nil, nil
    RT._fm_installed, RT.fm_plugin = nil, nil
end

--------------------------------------------------------------------------
-- 4.1.1: the same drawer outside a book, first tab of the file manager's top menu
-- (FileManagerMenu), so the top gesture on the library and on LibriMela's screens
-- opens light, warmth, Wi-Fi, night, power AND every KOReader settings tab beside it.
--   FileManagerMenu.setUpdateItemTable  -> insert/remove the tab after the original
--   FileManagerMenu.onShowMenu          -> open on the drawer when it is the default
--   FileManagerMenu._getTabIndexFromLocation -> centre of the top edge = drawer
--   FileManagerMenu.onCloseFileManagerMenu -> "filemanagermenu_tab_index" stays in
--       KOReader's numbering (without the drawer), as the reader's per-book index
--------------------------------------------------------------------------
RT.fm_plugin = nil -- the LibriMela instance of the file manager

local function fmStored()
    return tonumber(G_reader_settings and G_reader_settings:readSetting("filemanagermenu_tab_index")) or 1
end

--- Tab to open in the file manager's menu, drawer-included numbering.
-- asked: index from KOReader (nil = menu key / no gesture), centre: gesture in the middle
function RT.fmResolve(menu, asked, centre, open_first, stored)
    local idx = tabIndex(menu)
    if not idx then return asked end
    if asked == nil or centre then
        if open_first then return idx end
        return math.min((stored or 1) + 1, #menu.tab_item_table)
    end
    return asked
end

function RT.installFM(plugin, FMM, RM, TM, CD)
    RT.fm_plugin = plugin
    if not RT._orig then
        local keep = RT.plugin
        if not RT.install(plugin, RM, TM, CD) then return false end
        RT.plugin = keep
    end
    if RT._fm_installed then return true end
    local ok, err = pcall(function()

    -- 4.10.6: this installation's originals, kept in the closure (never cleared by an
    -- uninstall): a wrapper still called through another patch's chain after the
    -- uninstall, or after a new install, reaches its own original, never nil or itself
    local seen = {}
    local function W(Class, name, fn)
        seen[Class] = seen[Class] or {}
        seen[Class][name] = Class[name]
        wrap(Class, name, fn)
    end
    local function O(Class, name) return seen[Class] and seen[Class][name] end
        FMM = FMM or require("apps/filemanager/filemanagermenu")
        W(FMM, "setUpdateItemTable", function(self, ...)
            local r = O(FMM, "setUpdateItemTable")(self, ...)
            local okP, errP = pcall(RT.prepare, self, RT.enabled(), pluginPath() or (RT.fm_plugin and RT.fm_plugin.path), true)
            if not okP then logger.warn("LibriMela drawer (library): prepare failed:", errP) end
            return r
        end)
        W(FMM, "onShowMenu", function(self, tab_index, do_not_show)
            if self.tab_item_table == nil then self:setUpdateItemTable() end
            pcall(RT.prepare, self, RT.enabled(), RT.fm_plugin and RT.fm_plugin.path, true)
            local okR, idx = pcall(RT.fmResolve, self, tab_index, false,
                RT.openFirst() and not do_not_show, fmStored())
            if okR then tab_index = idx end
            local r = O(FMM, "onShowMenu")(self, tab_index, do_not_show)
            pcall(RT.keepTab, self, fmStored() + 1)
            return r
        end)
        if FMM._getTabIndexFromLocation then
            W(FMM, "_getTabIndexFromLocation", function(self, ges)
                local idx = O(FMM, "_getTabIndexFromLocation")(self, ges)
                local Screen = require("device").screen
                local centre = RT.isCentre(ges, Screen:getWidth())
                local okR, r = pcall(RT.fmResolve, self, idx, centre, RT.openFirst(), fmStored())
                if okR and r then return r end
                return idx
            end)
        end
        W(FMM, "onCloseFileManagerMenu", function(self, ...)
            local had = self.menu_container ~= nil and tabIndex(self) ~= nil
            local r = O(FMM, "onCloseFileManagerMenu")(self, ...)
            if had and G_reader_settings then
                -- saved with the drawer counted: back to KOReader's numbering
                G_reader_settings:saveSetting("filemanagermenu_tab_index", math.max(1, fmStored() - 1))
            end
            return r
        end)
    end)
    if ok then RT._fm_installed = true; return true end
    logger.warn("LibriMela drawer (library): not installed, KOReader's menu kept:", err)
    -- put back only the file manager methods already wrapped
    if FMM and RT._orig and RT._orig[FMM] then
        for name, fn in pairs(RT._orig[FMM]) do
            if FMM[name] == RT._mine[FMM][name] then FMM[name] = fn end
        end
        RT._orig[FMM], RT._mine[FMM] = nil, nil
    end
    return false
end

function RT.installed() return RT._orig ~= nil end

--- The bottom menu of the reader (config_panel) drawn by LibriMela: its hook on
-- ConfigDialog.update is installed together with the drawer.
function RT.configInstalled()
    return RT._orig ~= nil and RT._cd ~= nil and RT._orig[RT._cd] ~= nil and RT._orig[RT._cd].update ~= nil
end

return RT
