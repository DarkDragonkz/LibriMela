--[[
LibriMela - Home in the style of Apple Books, inside SimpleUI (phase 4).

Decision (05/12/2026): the SimpleUI Home stays, with Apple Books' look. No
SimpleUI file is modified; everything goes through its public interfaces
(SimpleUI 3.1.1, source read on 05/12/2026):
  * external modules: require("modules/moduleregistry").register(module)
    (the documented "external module contract" of sui_moduleregistry.lua);
    LibriMela adds two:
      librimela_header    "Home" in a large serif, daily goal ring, streak
      librimela_continue  "Continua a leggere": cards with cover, title,
                          author, "Libro · 40 %", progress line
  * settings: require("infra/sui_store") (SimpleUI's own store, the file
    settings/simpleui/sui_settings.lua): simpleui_layout, the module enabled
    flags (simpleui_hs_<enabled_key>), simpleui_hs_module_order, the bar
    tabs simpleui_bar_tabs (Home · Libreria · ... · Cerca · ⏻ "power",
    SimpleUI's own power tab);
  * data from the screen engine ctx: current_fp, recent_fps, prefetched,
    stats.today_secs / stats.streak, open_fn, hold_fn, on_goal_tap; books
    through modules/module_books_shared (getBookData, getBookCover);
    the ring through infra/sui_aa_paint ringMask (as SimpleUI's goals);
  * refresh: require("screens/sui_homescreen").refreshNow().
Before applying, the keys it changes are saved in LibriMela's settings
("backup_simpleui") and unticking "Home in stile Apple Books (SimpleUI)" puts them back.
--]]
local Blitbuffer = require("ffi/blitbuffer")
local Device = require("device")
local Font = require("ui/font")
local Geom = require("ui/geometry")
local Settings = require("librimela/settings")
local logger = require("logger")
local util = require("util")
local Screen = Device.screen

local SUI = {}

SUI.HEADER = "librimela_header"
SUI.CONTINUE = "librimela_continue"
SUI.PFX = "simpleui_hs_"
-- the Home page of the preset: our two modules, then SimpleUI's "Da leggere"
SUI.LAYOUT = { pages = { { id = 1, modules = { SUI.HEADER, SUI.CONTINUE, "tbr" } } } }
SUI.TABS_FIRST = { "homescreen", "home" }       -- Home · Libreria
SUI.TABS_LAST = { "search_library", "power" }   -- Cerca · ⏻
SUI.MAX_TABS = 6                                -- SimpleUI's limit

local function req(name)
    local ok, m = pcall(require, name)
    if ok and type(m) == "table" then return m end
    return nil
end

-- SimpleUI's shared book helpers (title, progress, covers). Released SimpleUI
-- (3.1.1 on the Kindle) names the file modules/sui_module_books_shared; some
-- development builds call it modules/module_books_shared. Without it the
-- "Continua a leggere" cards showed the file name, no cover and 0 %.
function SUI.booksShared()
    return req("modules/sui_module_books_shared") or req("modules/module_books_shared")
end

function SUI.registry() return req("modules/moduleregistry") end
function SUI.store() return req("infra/sui_store") end

--- SimpleUI is installed and exposes what we need (4.10.7: also the store's writes,
--- so a SimpleUI that renamed them is reported instead of failing half-way).
function SUI.available()
    local r, s = SUI.registry(), SUI.store()
    return r ~= nil and type(r.register) == "function" and s ~= nil and type(s.get) == "function"
        and type(s.setNoFlush) == "function" and type(s.delNoFlush) == "function" and type(s.flush) == "function"
end

local function hex(c) return Blitbuffer.colorFromString(c) end

local function serifFace(size, bold)
    local Typo = req("librimela/typography")
    local file = Typo and (Typo.fontFile("Source Serif 4", bold and "bold") or Typo.fontFile("Literata", bold and "bold"))
    return Font:getFace(file or "cfont", size)
end

local function kind(fp)
    local ext = (tostring(fp):match("%.([^%./]+)$") or ""):lower()
    if ext == "cbz" or ext == "cbr" or ext == "cb7" or ext == "cbt" then return "Fumetto" end
    if ext == "pdf" or ext == "djvu" then return "PDF" end
    return "Libro"
end

--------------------------------------------------------------------------
-- Module 1: "Home" + daily goal ring + streak
--------------------------------------------------------------------------
local function ringWidget(d, frac)
    local Widget = require("ui/widget/widget")
    local AA = req("infra/sui_aa_paint")
    local w = Widget:extend{ dimen = Geom:new{ w = d, h = d } }
    function w:getSize() return self.dimen end
    function w:paintTo(bb, x, y)
        self.dimen.x, self.dimen.y = x, y
        local t = math.max(2, math.floor(d * 0.11))
        if AA and AA.ringMask and bb.colorblitFromRGB32 then
            bb:colorblitFromRGB32(AA.ringMask(d, t, 0, 1), x, y, 0, 0, d, d, hex("#D6D6D6"))
            if frac > 0 then
                bb:colorblitFromRGB32(AA.ringMask(d, t, frac, 0), x, y, 0, 0, d, d, hex("#1C1C1C"))
            end
        else -- no SimpleUI painter: a plain circle outline
            bb:paintCircle(x + d / 2, y + d / 2, d / 2, hex("#1C1C1C"), t)
        end
    end
    return w:new{}
end

function SUI.goalInfo(ctx)
    local store = SUI.store()
    local goal = store and tonumber(store:get("simpleui_daily_reading_goal_secs")) or 0
    local stats = type(ctx) == "table" and type(ctx.stats) == "table" and ctx.stats or {}
    local today = tonumber(stats.today_secs) or 0
    local streak = tonumber(stats.streak) or 0
    local frac = goal > 0 and math.min(1, today / goal) or 0
    return { today_min = math.floor(today / 60), goal_min = math.floor(goal / 60), frac = frac, streak = streak }
end

local Header = {
    id = SUI.HEADER,
    name = "LibriMela: Home e obiettivo del giorno",
    category = "stats",
    enabled_key = SUI.HEADER .. "_enabled",
    default_on = false,
    needs = { stats = true },
}

function Header.getHeight() return Screen:scaleBySize(86) end

-- ring + streak, on the right of "Home"
local function headerRight(w, h, ctx)
    local CenterContainer = require("ui/widget/container/centercontainer")
    local HorizontalGroup = require("ui/widget/horizontalgroup")
    local HorizontalSpan = require("ui/widget/horizontalspan")
    local OverlapGroup = require("ui/widget/overlapgroup")
    local RightContainer = require("ui/widget/container/rightcontainer")
    local TextWidget = require("ui/widget/textwidget")
    local VerticalGroup = require("ui/widget/verticalgroup")
    local UI = require("librimela/ui")
    local g = SUI.goalInfo(ctx)
    local d = Screen:scaleBySize(60)
    local ring = OverlapGroup:new{
        dimen = Geom:new{ w = d, h = d },
        ringWidget(d, g.frac),
        CenterContainer:new{ dimen = Geom:new{ w = d, h = d },
            VerticalGroup:new{ align = "center",
                TextWidget:new{ text = tostring(g.today_min), face = UI.face(16), bold = true, padding = 0 },
                TextWidget:new{ text = g.goal_min > 0 and ("/" .. g.goal_min .. " min") or "min", face = UI.face(9),
                    fgcolor = hex("#555555"), padding = 0 } } },
    }
    local right = HorizontalGroup:new{
        align = "center",
        UI.Tap:new{ name = "goal", callback = function() if ctx and ctx.on_goal_tap then ctx.on_goal_tap() end end, ring },
        HorizontalSpan:new{ width = Screen:scaleBySize(10) },
        VerticalGroup:new{ align = "left",
            TextWidget:new{ text = tostring(g.streak), face = UI.face(20), bold = true, padding = 0 },
            TextWidget:new{ text = g.streak == 1 and "giorno di fila" or "giorni di fila", face = UI.face(12),
                fgcolor = hex("#555555"), padding = 0 } },
    }
    return RightContainer:new{ dimen = Geom:new{ w = w, h = h }, right }
end

function Header.build(w, ctx)
    local LeftContainer = require("ui/widget/container/leftcontainer")
    local OverlapGroup = require("ui/widget/overlapgroup")
    local TextWidget = require("ui/widget/textwidget")
    local h = Header.getHeight()
    return OverlapGroup:new{
        dimen = Geom:new{ w = w, h = h },
        _lm_header = { w = w, h = h },
        LeftContainer:new{ dimen = Geom:new{ w = w, h = h },
            TextWidget:new{ text = "Home", face = serifFace(40, true), bold = true, padding = 0 } },
        headerRight(w, h, ctx),
    }
end

--- SimpleUI paints the Home first with the last saved stats, then fetches the
-- live ones and calls updateStats on the modules that have it: without it the
-- ring and the streak stayed at the old values (0 min / 0 giorni) until a rebuild.
function Header.updateStats(content, ctx)
    local widget = type(content) == "table" and content._lm_header and content or nil
    if not widget and type(content) == "table" then
        for _, child in ipairs(content) do
            if type(child) == "table" and child._lm_header then widget = child; break end
        end
    end
    if not widget then return false end
    local size = widget._lm_header
    local old = widget[2]
    widget[2] = headerRight(size.w, size.h, ctx)
    if old and old.free then pcall(old.free, old) end
    return true
end

--------------------------------------------------------------------------
-- Module 2: "Continua a leggere" cards
--------------------------------------------------------------------------
local Continue = {
    id = SUI.CONTINUE,
    name = "LibriMela: Continua a leggere",
    category = "books",
    enabled_key = SUI.CONTINUE .. "_enabled",
    default_on = false,
    has_covers = true,
    is_book_mod = true,
    needs = { recent = 3 },
}

function Continue.books(ctx)
    local list, seen = {}, {}
    local function add(fp)
        if fp and not seen[fp] and #list < 2 then
            seen[fp] = true
            table.insert(list, fp)
        end
    end
    if type(ctx) == "table" then
        add(ctx.current_fp)
        for _, fp in ipairs(type(ctx.recent_fps) == "table" and ctx.recent_fps or {}) do add(fp) end
    end
    return list
end

function Continue.getHeight()
    return Screen:scaleBySize(46) + Screen:scaleBySize(150)
end

function Continue.card(fp, cw, chh, ctx)
    local FrameContainer = require("ui/widget/container/framecontainer")
    local HorizontalGroup = require("ui/widget/horizontalgroup")
    local HorizontalSpan = require("ui/widget/horizontalspan")
    local LeftContainer = require("ui/widget/container/leftcontainer")
    local LineWidget = require("ui/widget/linewidget")
    local TextWidget = require("ui/widget/textwidget")
    local VerticalGroup = require("ui/widget/verticalgroup")
    local VerticalSpan = require("ui/widget/verticalspan")
    local UI = require("librimela/ui")
    local SH = SUI.booksShared()
    local pad = Screen:scaleBySize(12)
    local cover_h = chh - 2 * pad
    local cover_w = math.floor(cover_h * 2 / 3)
    local bd = {}
    if SH and SH.getBookData then
        local ok, data = pcall(SH.getBookData, fp, ctx and ctx.prefetched and ctx.prefetched[fp])
        if ok and type(data) == "table" then bd = data end
    end
    local title = bd.title or (fp:match("([^/]+)%.[^%.]+$") or fp)
    local pct = math.floor((tonumber(bd.percent) or 0) * 100 + 0.5)
    local cover
    if SH and SH.getBookCover then
        local ok, c = pcall(SH.getBookCover, fp, cover_w, cover_h)
        if ok then cover = c end
    end
    if not cover and SH and SH.coverPlaceholder then
        -- SimpleUI's own placeholder (title on a plain cover)
        local ok, c = pcall(SH.coverPlaceholder, title, bd.authors, cover_w, cover_h)
        if ok then cover = c end
    end
    if not cover then
        -- exact size: a FrameContainer grows with its child, width/height are not limits
        local CenterContainer = require("ui/widget/container/centercontainer")
        local b = Screen:scaleBySize(1)
        cover = FrameContainer:new{ padding = 0, margin = 0, bordersize = b,
            color = hex("#A8A8A8"), background = hex("#E0E0E0"),
            CenterContainer:new{ dimen = Geom:new{ w = cover_w - 2 * b, h = cover_h - 2 * b }, VerticalSpan:new{ width = 0 } } }
    end
    local text_w = cw - cover_w - 3 * pad - 2
    local bar_w = math.max(1, math.floor(text_w * pct / 100))
    local info = VerticalGroup:new{
        align = "left",
        TextWidget:new{ text = title, face = UI.face(17), bold = true, max_width = text_w, padding = 0 },
        VerticalSpan:new{ width = Screen:scaleBySize(3) },
        TextWidget:new{ text = bd.authors ~= "" and bd.authors or " ", face = UI.face(15), max_width = text_w,
            fgcolor = hex("#3C3C3C"), padding = 0 },
        VerticalSpan:new{ width = Screen:scaleBySize(3) },
        TextWidget:new{ text = kind(fp) .. " · " .. pct .. "%", face = UI.face(14), fgcolor = hex("#555555"), padding = 0 },
        VerticalSpan:new{ width = Screen:scaleBySize(8) },
        LeftContainer:new{ dimen = Geom:new{ w = text_w, h = Screen:scaleBySize(4) },
            LineWidget:new{ background = hex("#1C1C1C"), dimen = Geom:new{ w = bar_w, h = Screen:scaleBySize(4) } } },
    }
    local frame = FrameContainer:new{
        width = cw, height = chh, padding = pad, margin = 0,
        radius = Screen:scaleBySize(20), bordersize = Screen:scaleBySize(1),
        color = hex("#CFCFCF"), background = hex("#F2F2F2"),
        HorizontalGroup:new{ align = "center", cover, HorizontalSpan:new{ width = pad }, info },
    }
    return UI.Tap:new{
        name = "book:" .. fp,
        callback = function() if ctx and ctx.open_fn then ctx.open_fn(fp) end end,
        hold_callback = function() if ctx and ctx.hold_fn then ctx.hold_fn(fp, SUI.CONTINUE) end end,
        frame,
    }
end

function Continue.build(w, ctx)
    local HorizontalGroup = require("ui/widget/horizontalgroup")
    local HorizontalSpan = require("ui/widget/horizontalspan")
    local LeftContainer = require("ui/widget/container/leftcontainer")
    local TextWidget = require("ui/widget/textwidget")
    local VerticalGroup = require("ui/widget/verticalgroup")
    local books = Continue.books(ctx)
    if #books == 0 then return nil end
    local gap = Screen:scaleBySize(14)
    local chh = Screen:scaleBySize(150)
    local cw = math.floor((w - gap) / 2)
    local row = HorizontalGroup:new{ align = "top" }
    for i, fp in ipairs(books) do
        table.insert(row, Continue.card(fp, cw, chh, ctx))
        if i < #books then table.insert(row, HorizontalSpan:new{ width = gap }) end
    end
    return VerticalGroup:new{
        align = "left",
        LeftContainer:new{ dimen = Geom:new{ w = w, h = Screen:scaleBySize(46) },
            TextWidget:new{ text = "Continua a leggere", face = serifFace(26, true), bold = true, padding = 0 } },
        row,
    }
end

SUI.Header, SUI.Continue = Header, Continue

--------------------------------------------------------------------------
-- Registration (every start: the registry lives in memory)
--------------------------------------------------------------------------
function SUI.register()
    local r = SUI.registry()
    if not (r and type(r.register) == "function") then return false end
    local ok, err = pcall(function()
        r.register(Header)
        r.register(Continue)
    end)
    if not ok then logger.warn("LibriMela: SimpleUI module registration failed", err) end
    return ok
end

--------------------------------------------------------------------------
-- Apply / restore the LibriMela Home
--------------------------------------------------------------------------
local function same(a, b)
    if type(a) ~= type(b) then return false end
    if type(a) ~= "table" then return a == b end
    for k, v in pairs(a) do if not same(v, b[k]) then return false end end
    for k in pairs(b) do if a[k] == nil then return false end end
    return true
end
SUI._same = same

--- Bar tabs: Home · Libreria · (the user's own tabs, kept) · Cerca · ⏻, at most 6.
function SUI.tabs(current)
    local fixed = {}
    for _, t in ipairs(SUI.TABS_FIRST) do fixed[t] = true end
    for _, t in ipairs(SUI.TABS_LAST) do fixed[t] = true end
    local middle = {}
    for _, t in ipairs(type(current) == "table" and current or {}) do
        if not fixed[t] and t ~= "sui_settings" and t ~= "history" then table.insert(middle, t) end
    end
    local room = SUI.MAX_TABS - #SUI.TABS_FIRST - #SUI.TABS_LAST
    local out = {}
    for _, t in ipairs(SUI.TABS_FIRST) do table.insert(out, t) end
    for i = 1, math.min(room, #middle) do table.insert(out, middle[i]) end
    for _, t in ipairs(SUI.TABS_LAST) do table.insert(out, t) end
    return out
end

function SUI.isApplied()
    return Settings.read("backup_simpleui") ~= nil
end

--- Keys apply() writes, in SimpleUI's store.
local function touchedKeys(registry)
    local keys = { "simpleui_layout", "simpleui_bar_tabs", SUI.PFX .. "module_order" }
    for _, mod in ipairs(type(registry.list) == "function" and registry.list() or {}) do
        if mod.enabled_key then keys[#keys + 1] = SUI.PFX .. mod.enabled_key end
    end
    return keys
end

--- 4.10.9: the Home keys as they are now (SimpleUI's "simpleui_hs_*", the layout and the
--- bar), deep-copied. A module's setEnabled may write keys of its own (the clock module
--- turns off clock, date and battery): comparing two of these tells which ones changed.
local function homeKeys(store, registry)
    local out = {}
    if type(store.iterateKeys) == "function" then
        for k, v in store:iterateKeys() do
            if type(k) == "string" and (k:sub(1, #SUI.PFX) == SUI.PFX or k == "simpleui_layout" or k == "simpleui_bar_tabs") then
                out[k] = util.tableDeepCopy(v)
            end
        end
    end
    for _, k in ipairs(touchedKeys(registry)) do
        if out[k] == nil then out[k] = util.tableDeepCopy(store:get(k)) end
    end
    return out
end

--- Returns true, or nil, message.
--- 4.10.7 (S-10): the snapshot holds only the keys LibriMela writes, each with its value
--- before (or "absent") and the value LibriMela put; it is saved only once SimpleUI has
--- stored the new Home. 4.10.18 (review LM-core M4): a failure half way puts every Home
--- key back as it was and writes it, so no half-applied Home is left without a snapshot.
function SUI.apply()
    if not SUI.available() then return nil, "SimpleUI non è installato o non è aggiornato." end
    local store, registry = SUI.store(), SUI.registry()
    local was, prev
    local ok, err = pcall(function()
        SUI.register()
        if type(registry.invalidate) == "function" then registry.invalidate() end
        prev = Settings.read("backup_simpleui")
        was = homeKeys(store, registry)
        store:setNoFlush("simpleui_layout", util.tableDeepCopy(SUI.LAYOUT))
        local active, order = {}, {}
        for _, id in ipairs(SUI.LAYOUT.pages[1].modules) do active[id] = true; table.insert(order, id) end
        for _, mod in ipairs(type(registry.list) == "function" and registry.list() or {}) do
            if not active[mod.id] then table.insert(order, mod.id) end
            local on = active[mod.id] == true
            if type(mod.setEnabled) == "function" then
                mod.setEnabled(SUI.PFX, on)
            elseif mod.enabled_key then
                store:setNoFlush(SUI.PFX .. mod.enabled_key, on)
            end
        end
        store:setNoFlush(SUI.PFX .. "module_order", order)
        store:setNoFlush("simpleui_bar_tabs", SUI.tabs(store:get("simpleui_bar_tabs")))
        store:flush()
        -- the snapshot: every key LibriMela writes itself, plus every other Home key that
        -- changed (4.10.9: those a module's setEnabled writes)
        local now = homeKeys(store, registry)
        local list, listed = {}, {}
        local function add(k) if not listed[k] then listed[k] = true; list[#list + 1] = k end end
        for _, k in ipairs(touchedKeys(registry)) do add(k) end
        for k, v in pairs(now) do if not same(was[k], v) then add(k) end end
        for k in pairs(was) do if now[k] == nil then add(k) end end
        -- a second apply keeps the first "before": it is the user's own Home
        local v2 = type(prev) == "table" and prev.v == 2 and type(prev.keys) == "table"
        local v1 = type(prev) == "table" and not v2 and prev.v == nil
        if v2 then for k in pairs(prev.keys) do add(k) end end
        if v1 then for k in pairs(prev) do if type(k) == "string" then add(k) end end end
        local snap = { v = 2, keys = {} }
        for _, k in ipairs(list) do
            local entry
            if v2 and prev.keys[k] then
                entry = util.tableDeepCopy(prev.keys[k])
            elseif v1 then
                -- a Home applied by 4.10.6 or earlier: its snapshot holds every Home key
                local old = prev[k]
                local gone = old == nil or (old == false and (k == "simpleui_layout" or k == "simpleui_bar_tabs"))
                entry = gone and { absent = true } or { value = util.tableDeepCopy(old) }
            else
                entry = was[k] == nil and { absent = true } or { value = util.tableDeepCopy(was[k]) }
            end
            entry.applied = util.tableDeepCopy(store:get(k))
            snap.keys[k] = entry
        end
        Settings.save("backup_simpleui", snap)
        Settings.flush()
    end)
    if not ok then
        logger.warn("LibriMela: SimpleUI Home not applied:", err)
        if was then
            local okr, errr = pcall(function()
                for k in pairs(homeKeys(store, registry)) do
                    if was[k] == nil then store:delNoFlush(k) end
                end
                for k, v in pairs(was) do store:setNoFlush(k, util.tableDeepCopy(v)) end
            end)
            -- 4.10.20: the keys back in memory are enough: SimpleUI writes them at its own
            -- flush, so a flush that fails here is only logged
            if okr then
                local okf, errf = pcall(store.flush, store)
                if not okf then logger.warn("LibriMela: SimpleUI Home put back, not written yet:", errf) end
            end
            if not okr then
                logger.warn("LibriMela: SimpleUI Home not put back:", errr)
                -- 4.10.20 (review of block A): the user's Home is kept in a snapshot (unless
                -- an earlier apply already holds it), so switching the option off brings it back
                local oks = type(prev) == "table"
                if not oks then
                    oks = pcall(function()
                        local snap, keys = { v = 2, keys = {} }, {}
                        for k in pairs(was) do keys[k] = true end
                        for _, k in ipairs(touchedKeys(registry)) do keys[k] = true end
                        local okh, now = pcall(homeKeys, store, registry)
                        if okh then for k in pairs(now) do keys[k] = true end end
                        for k in pairs(keys) do
                            local e = was[k] == nil and { absent = true } or { value = util.tableDeepCopy(was[k]) }
                            e.applied = util.tableDeepCopy(store:get(k))
                            snap.keys[k] = e
                        end
                        Settings.save("backup_simpleui", snap)
                        Settings.flush()
                    end)
                end
                if oks then
                    return nil, "SimpleUI ha rifiutato la modifica e la Home non è tornata da sola: "
                        .. "spegni «Home in stile Apple Books (SimpleUI)» per rimetterla."
                end
                logger.warn("LibriMela: SimpleUI Home snapshot not saved either")
                return nil, "SimpleUI ha rifiutato la modifica e la Home di SimpleUI non è tornata com'era."
            end
        end
        return nil, "SimpleUI ha rifiutato la modifica."
    end
    SUI.refresh()
    return true
end

--- Put back what apply() changed. Returns true, kept (keys the user changed later and
--- that stay as they are), or nil, message.
--- 4.10.7 (S-10): a key goes back to its value before only if it still holds the value
--- LibriMela put; nothing else in SimpleUI is touched. A snapshot of an older version
--- (all Home keys) puts all of them back, deleting only keys LibriMela writes.
function SUI.restore()
    local snap = Settings.read("backup_simpleui")
    if type(snap) ~= "table" then return nil, "Nessuna Home precedente salvata." end
    local store, registry = SUI.store(), SUI.registry()
    if not store or not SUI.available() then return nil, "SimpleUI non è disponibile." end
    local kept = 0
    local ok, err = pcall(function()
        if snap.v == 2 and type(snap.keys) == "table" then
            for k, e in pairs(snap.keys) do
                if same(store:get(k), e.applied) then
                    if e.absent then store:delNoFlush(k) else store:setNoFlush(k, util.tableDeepCopy(e.value)) end
                else
                    kept = kept + 1
                end
            end
        else
            -- 4.10.9: a snapshot of 4.10.6 or earlier holds every Home key: all of them go
            -- back (module flags such as the clock's included); a key LibriMela writes and
            -- the snapshot lacks is removed; other keys are never deleted
            for k, v in pairs(snap) do
                if type(k) == "string" then
                    if v == false and (k == "simpleui_layout" or k == "simpleui_bar_tabs") then
                        store:delNoFlush(k)
                    else
                        store:setNoFlush(k, util.tableDeepCopy(v))
                    end
                end
            end
            for _, k in ipairs(touchedKeys(registry)) do
                if snap[k] == nil then store:delNoFlush(k) end
            end
        end
        store:flush()
    end)
    if not ok then
        logger.warn("LibriMela: SimpleUI Home not restored:", err)
        return nil, "SimpleUI ha rifiutato il ripristino."
    end
    if type(registry.invalidate) == "function" then pcall(registry.invalidate) end
    Settings.save("backup_simpleui", nil)
    Settings.flush()
    SUI.refresh()
    return true, kept
end

-- The SimpleUI plugin instance: FileManager:registerModule stores every plugin
-- as fm[name] (filemanager.lua), the reader does the same.
local function suiPlugin()
    for _, mod in ipairs({ "apps/filemanager/filemanager", "apps/reader/readerui" }) do
        local cls = req(mod)
        local inst = cls and rawget(cls, "instance")
        if inst and type(inst.simpleui) == "table" then return inst.simpleui end
    end
end

function SUI.refresh()
    -- SimpleUI caches the bar tabs (infra/sui_config loadTabConfig): without
    -- this the new bar appeared only after a restart (seen in the emulator)
    local cfg = req("infra/sui_config")
    if cfg and type(cfg.invalidateTabsCache) == "function" then pcall(cfg.invalidateTabsCache) end
    local plugin = suiPlugin()
    if plugin and type(plugin._rebuildAllNavbars) == "function" then
        pcall(plugin._rebuildAllNavbars, plugin)
    end
    local hs = req("screens/sui_homescreen")
    if hs and type(hs.refreshNow) == "function" then pcall(hs.refreshNow) end
end

return SUI
