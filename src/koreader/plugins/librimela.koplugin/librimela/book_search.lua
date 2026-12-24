--[[--
LibriMela 4.14.0 - «Cerca nel libro» (mockup «Cerca», approved 15/12/2026).

KOReader's full-text search opened an input dialog and then a plain list of
results. With the reader restyle on, both are this page: «‹ book» back link,
serif title over the heavy rule, the search field, the options as capsules
(«Maiuscole uguali», and on KOReader v2026.07+ «Parole intere» and «Ignora
accenti»), «N risultati in M capitoli · Dal più vicino», the results grouped by
chapter (the chapter you are in first, with the orange square), each a snippet
in the serif with the found word in bold and its page; «Altri N risultati».

The search itself, the options and the jump to a result are KOReader's
(ReaderSearch fields, document:findAllText in a subprocess, gotoResultsItem with
its «1 / N» bar, whose counter comes back here). Any error: KOReader's dialog.
]]

local logger = require("logger")

local BS = {}

BS.MARGIN = 28
BS.ROW_GAP = 14
BS.MORE_H = 52
--- 4.14.7: the line under the results (review of 4.14.3, 6: nothing said what the long press does).
BS.HINT = "Tieni premuto un risultato per l'elenco di KOReader"
BS.HINT_H = 24

function BS.enabled()
    local ok, TMR = pcall(require, "librimela/touch_menu")
    return ok and TMR.enabled() or false
end

--- Pure: which top-level chapter a page is in. `toc` = KOReader's entries
-- ({ title, page, depth }); returns its number among the top-level ones and its
-- title, or nil (no table of contents, a page before the first chapter).
function BS.chapterOf(toc, page)
    if type(toc) ~= "table" or type(page) ~= "number" then return nil end
    local n, found, title = 0, nil, nil
    local top
    for _, e in ipairs(toc) do
        if type(e) == "table" and type(e.depth) == "number" then
            top = (top == nil or e.depth < top) and e.depth or top
        end
    end
    for _, e in ipairs(toc) do
        if type(e) == "table" and e.depth == top and type(e.page) == "number" then
            n = n + 1
            if e.page <= page then found, title = n, e.title else break end
        end
    end
    return found, title
end

--- Pure: results grouped by chapter, the chapter of `current` first, then the
-- others by how close their nearest result is; inside a chapter by page.
-- `items` = { { page = n, ... } }; `chapter(page)` -> number, title (or nil).
function BS.group(items, chapter, current)
    local groups, by = {}, {}
    for _, it in ipairs(items or {}) do
        local n, title = chapter(it.page)
        local key = n or 0
        local g = by[key]
        if not g then
            g = { n = n, title = title, items = {}, near = math.huge }
            by[key] = g
            groups[#groups + 1] = g
        end
        g.items[#g.items + 1] = it
        local d = math.abs((it.page or 0) - (current or 0))
        if d < g.near then g.near = d end
    end
    local here = chapter(current or 0)
    for _, g in ipairs(groups) do
        g.here = here ~= nil and g.n == here
        table.sort(g.items, function(a, b)
            if a.page ~= b.page then return (a.page or 0) < (b.page or 0) end
            return (a.idx or 0) < (b.idx or 0)
        end)
    end
    table.sort(groups, function(a, b)
        if a.here ~= b.here then return a.here end
        if a.near ~= b.near then return a.near < b.near end
        return (a.n or 0) < (b.n or 0)
    end)
    return groups
end

--- Pure: «14 risultati in 4 capitoli», «1 risultato», «Nessun risultato».
-- `capped`: KOReader stopped at its limit (findall_max_hits), these are the first ones.
function BS.summary(n, chapters, capped)
    if not n or n == 0 then return "Nessun risultato" end
    local s = capped and ("Primi " .. n .. " risultati") or (n == 1 and "1 risultato" or (n .. " risultati"))
    if chapters and chapters > 1 then s = s .. " in " .. chapters .. " capitoli" end
    return s
end

--- Pure: are chapter labels worth showing? Not for a document without chapters
-- (one group, no number: a PDF without a table of contents).
function BS.showLabels(groups)
    return not (#groups == 1 and groups[1].n == nil)
end

--- Pure: the chapter label («3 · Il sentiero · dove sei»).
function BS.groupLabel(g)
    local parts = {}
    if g.n then parts[#parts + 1] = tostring(g.n) end
    if g.title and g.title ~= "" then parts[#parts + 1] = g.title end
    if #parts == 0 then parts[1] = "Prima dei capitoli" end
    if g.here then parts[#parts + 1] = "dove sei" end
    return table.concat(parts, " · ")
end

--- KOReader's snippet of a result in Poor Text Formatting (the word in bold), as
-- its own list builds it; on one flow (paragraph breaks become spaces).
function BS.snippet(item, PTF)
    local function flat(s) return type(s) == "string" and s:gsub("%s*\n%s*", " ") or nil end
    local prev, nxt = flat(item.prev_text), flat(item.next_text)
    local t = { PTF.header }
    if prev and prev ~= "" then
        t[#t + 1] = prev
        if not prev:find("%s$") then t[#t + 1] = " " end
    end
    t[#t + 1] = PTF.bold_start
    t[#t + 1] = item.matched_word_prefix or ""
    t[#t + 1] = item.matched_text or ""
    t[#t + 1] = item.matched_word_suffix or ""
    t[#t + 1] = PTF.bold_end
    if nxt and nxt ~= "" then
        if not nxt:find("^[%s%p]") then t[#t + 1] = " " end
        t[#t + 1] = nxt
    end
    return table.concat(t)
end

--- The options KOReader's ReaderSearch has (v2026.03 has only the case).
function BS.options(rs)
    local o = { case = true }
    if type(rs.search_types) == "table" and rs.whole_words ~= nil then
        o.whole = true
        o.accents = type(rs.search_types[1]) == "table" and rs.search_types[1].flags ~= nil
    end
    return o
end

--------------------------------------------------------------------------
-- The page
--------------------------------------------------------------------------
local Page

--- The page class, made on first use (KOReader's InputContainer).
function BS.pageClass()
    if Page then return Page end
    local InputContainer = require("ui/widget/container/inputcontainer")
    Page = InputContainer:extend{
        name = "librimela_book_search",
        covers_fullscreen = true,
        ui = nil,
        rs = nil,
        query = nil,
        offset = 1,
    }

    function Page:init()
        local Device = require("device")
        local Geom = require("ui/geometry")
        local sw, sh = Device.screen:getWidth(), Device.screen:getHeight()
        self.dimen = Geom:new{ x = 0, y = 0, w = sw, h = sh }
        if Device:hasKeys() then
            self.key_events = { Close = { { Device.input.group.Back } } }
        end
        self.ignore_accents = self.rs.current_search_type ~= nil and self.rs.search_types ~= nil
            and self.rs.current_search_type == self.rs.search_types[1]
        self:build()
    end

    function Page:bookTitle()
        local ui = self.ui
        local t = type(ui.doc_props) == "table" and ui.doc_props.display_title or nil
        if not t and ui.document and type(ui.document.file) == "string" then
            t = ui.document.file:match("([^/]+)$"):gsub("%.[^.]+$", "")
        end
        return t or "Libro"
    end

    --- The results with their page and snippet (also what KOReader's own list shows).
    function Page:prepared()
        local rs, ui = self.rs, self.ui
        -- 4.14.1: the same results again (the counter «7 / N»): their pages are known.
        -- 4.14.3 (review of 4.14.1, 7): not after a change of font or size (other pages)
        local okP, pages = pcall(ui.document.getPageCount, ui.document)
        pages = okP and pages or nil
        local memo = rawget(rs, "_lm_prepared")
        if memo and memo.src == rs.findall_results and memo.pages == pages then return memo.out end
        local TextBoxWidget = require("ui/widget/textboxwidget")
        local PTF = { header = TextBoxWidget.PTF_HEADER or "", bold_start = TextBoxWidget.PTF_BOLD_START or "",
            bold_end = TextBoxWidget.PTF_BOLD_END or "" }
        local out = {}
        for i, item in ipairs(rs.findall_results or {}) do
            local page = item.start
            if ui.rolling then
                local ok, p = pcall(ui.document.getPageFromXPointer, ui.document, item.start)
                page = ok and p or nil
            end
            if type(page) == "number" then
                item.text = BS.snippet(item, PTF)
                local okR, ref = pcall(function() return ui.annotation:getPageRef(item.start, page) end)
                item.mandatory = okR and ref or page
                -- 4.14.7 (review of 4.14.3, 6): in KOReader's own list the pages after the
                -- one being read are grey, as when KOReader prepares the results itself
                local p = page
                item.mandatory_dim_func = function()
                    local okC, cur = pcall(ui.getCurrentPage, ui)
                    return okC and type(cur) == "number" and p > cur or false
                end
                out[#out + 1] = { idx = i, page = page, item = item }
            end
        end
        rawset(rs, "_lm_prepared", { src = rs.findall_results, out = out, pages = pages })
        return out
    end

    function Page:chapter()
        local ui = self.ui
        local toc = ui.toc and ui.toc.toc
        if ui.toc and type(ui.toc.fillToc) == "function" then pcall(ui.toc.fillToc, ui.toc); toc = ui.toc.toc end
        return function(page) return BS.chapterOf(toc, page) end
    end

    function Page:build()
        local Blitbuffer = require("ffi/blitbuffer")
        local FrameContainer = require("ui/widget/container/framecontainer")
        local Geom = require("ui/geometry")
        local HorizontalGroup = require("ui/widget/horizontalgroup")
        local HorizontalSpan = require("ui/widget/horizontalspan")
        local LeftContainer = require("ui/widget/container/leftcontainer")
        local OverlapGroup = require("ui/widget/overlapgroup")
        local RightContainer = require("ui/widget/container/rightcontainer")
        local CenterContainer = require("ui/widget/container/centercontainer")
        local TextBoxWidget = require("ui/widget/textboxwidget")
        local TopContainer = require("ui/widget/container/topcontainer")
        local VerticalGroup = require("ui/widget/verticalgroup")
        local VerticalSpan = require("ui/widget/verticalspan")
        local Tok = require("librimela/tokens")
        local UI = require("librimela/ui")
        local W = require("librimela/standalone/widgets")
        local px = UI.px

        local sw, sh = self.dimen.w, self.dimen.h
        local m = px(BS.MARGIN)
        local w = sw - 2 * m
        local content = VerticalGroup:new{ align = "left" }
        local used = 0
        local function add(widget, h)
            content[#content + 1] = widget
            used = used + (h or widget:getSize().h)
        end

        add(VerticalSpan:new{ width = px(14) }, px(14))
        -- «‹ Il bosco silenzioso»: back to the book
        local back = HorizontalGroup:new{ align = "center", UI.icon("chevron-left", 18), HorizontalSpan:new{ width = px(6) },
            W.text(self:bookTitle(), 15, { max_width = w - px(40) }) }
        add(UI.Tap:new{ name = "booksearch:back", callback = function() self:onClose() end,
            LeftContainer:new{ dimen = Geom:new{ w = w, h = px(36) }, back } }, px(36))
        add(W.largeTitle("Cerca nel libro", w), px(W.LARGE_TITLE_H))

        add(W.searchField{ width = w, text = self.query, placeholder = "Parole da cercare", name = "booksearch:field",
            clear_name = "booksearch:clear", outline = true,
            on_tap = function() self:ask() end,
            on_clear = function() self:setQuery(nil) end }, px(W.SEARCH_FIELD_H))

        -- the options as capsules (black when on)
        local opts = BS.options(self.rs)
        local chips = HorizontalGroup:new{ align = "center" }
        local function chip(text, on, name, toggle, on_tap)
            local TextWidget = require("ui/widget/textwidget")
            local tw = TextWidget:new{ text = text, face = UI.face(14), bold = true }
            local cw = tw:getSize().w + px(28)
            tw:free()
            if #chips > 0 then chips[#chips + 1] = HorizontalSpan:new{ width = px(8) } end
            chips[#chips + 1] = UI.capsuleButton{ text = text, width = cw, height = 36, size = 14, active = on, outline = true, name = name,
                callback = on_tap or function() toggle(); self:search(toggle) end }
        end
        local rs = self.rs
        chip("Maiuscole uguali", rs.case_insensitive == false, "booksearch:case",
            function() rs.case_insensitive = rs.case_insensitive == false end)
        if opts.whole then
            chip("Parole intere", rs.whole_words == true, "booksearch:whole", function() rs.whole_words = not rs.whole_words end)
        end
        if opts.accents and self.ui.rolling then
            chip("Ignora accenti", self.ignore_accents, "booksearch:accents", function() self.ignore_accents = not self.ignore_accents end)
        end
        -- «Altro…»: KOReader's own dialog (◁ ▷ page by page, regular expressions)
        if BS._orig_input then
            chip("Altro…", false, "booksearch:native", nil, function() self:native() end)
        end
        add(VerticalSpan:new{ width = px(12) }, px(12))
        add(chips, px(36))

        if self.query and self.results then
            local list = self.results
            local groups = self.groups
            add(VerticalSpan:new{ width = px(18) }, px(18))
            local head = OverlapGroup:new{ dimen = Geom:new{ w = w, h = px(26) },
                LeftContainer:new{ dimen = Geom:new{ w = w, h = px(26) },
                    W.capsText(BS.summary(#list, #groups, self.capped), Tok.FONT_SIZE.label, { max_width = math.floor(w * 0.65) }) } }
            if #list > 0 then
                head[#head + 1] = RightContainer:new{ dimen = Geom:new{ w = w, h = px(26) },
                    W.text("Dal più vicino", Tok.FONT_SIZE.caption, { color = W.C.text2 }) }
            end
            add(head, px(26))
            add(VerticalSpan:new{ width = px(6) }, px(6))
            add(UI.Block:new{ width = w, height = math.max(1, require("device").screen:scaleBySize(1.5)), color = "ink" })
            -- the rows that fit, from self.offset on (in the order shown)
            local avail = sh - px(16)
            local flat = {}
            for _, g in ipairs(groups) do
                for _, it in ipairs(g.items) do flat[#flat + 1] = { g = g, it = it } end
            end
            -- back from KOReader's «7 / 216»: the page starts at that result
            if self.focus_idx then
                for k, e in ipairs(flat) do
                    if e.it.idx == self.focus_idx then self.offset = k; break end
                end
                self.focus_idx = nil
            end
            local snippet_face = W.serifFace(16)
            local page_w = px(64)
            local text_w = w - page_w - px(BS.ROW_GAP)
            local shown_group
            -- 4.14.7 (review of 4.14.3, 6): one grey line under the list says what the long
            -- press does; its room is kept on every page, so the rows do not move
            local hint_h = #flat > 0 and px(BS.HINT_H) or 0
            local i = self.offset
            local last
            while i <= #flat do
                local e = flat[i]
                local block = VerticalGroup:new{ align = "left" }
                if e.g ~= shown_group and BS.showLabels(groups) then
                    local label = BS.groupLabel(e.g)
                    local lab
                    if e.g.here then
                        lab = W.sectionLabel(label, w)
                    else
                        lab = LeftContainer:new{ dimen = Geom:new{ w = w, h = px(W.SECTION_LABEL_H) },
                            W.capsText(label, Tok.FONT_SIZE.label, { color = W.C.text2, max_width = w }) }
                    end
                    block[#block + 1] = VerticalSpan:new{ width = px(6) }
                    block[#block + 1] = lab
                end
                local tb = TextBoxWidget:new{ text = e.it.item.text, face = snippet_face, width = text_w, alignment = "left" }
                local lh = tb.line_height_px or math.floor(tb:getSize().h)
                if tb:getSize().h > 2 * lh + 1 then
                    tb:free()
                    tb = TextBoxWidget:new{ text = e.it.item.text, face = snippet_face, width = text_w, alignment = "left",
                        height = 2 * lh, height_overflow_show_ellipsis = true }
                end
                local th = tb:getSize().h
                local row = FrameContainer:new{ padding = 0, padding_top = px(8), padding_bottom = px(10), margin = 0,
                    bordersize = 0,
                    HorizontalGroup:new{ align = "top", tb, HorizontalSpan:new{ width = px(BS.ROW_GAP) },
                        RightContainer:new{ dimen = Geom:new{ w = page_w, h = math.min(th, lh) },
                            W.text(tostring(e.it.item.mandatory or e.it.page), 14, { bold = true }) } } }
                local idx = e.it.idx
                -- 4.14.3 (review of 4.14.1, 6): a long press opens KOReader's own list at this
                -- result (its long press, its ☰ menu: «capitolo attuale», «torna alla pagina…»)
                block[#block + 1] = UI.Tap:new{ name = "booksearch:result:" .. i, callback = function() self:go(idx) end,
                    hold_callback = function() self:nativeList(idx) end, row }
                block[#block + 1] = W.rule(w)
                local bh = block:getSize().h
                local more_room = (i < #flat or self.offset > 1) and px(BS.MORE_H) or 0
                if used + bh + more_room + hint_h > avail and i > self.offset then break end
                add(block, bh)
                shown_group = e.g
                last = i
                i = i + 1
            end
            -- paging: «‹ Precedenti» (or «‹ Primi risultati») and «Altri N risultati ›»
            local nav = OverlapGroup:new{ dimen = Geom:new{ w = w, h = px(BS.MORE_H) } }
            local more = last and last < #flat
            if more then
                local rest = #flat - last
                local link = UI.Tap:new{ name = "booksearch:more", callback = function()
                        self.back = self.back or {}
                        self.back[#self.back + 1] = self.offset
                        self.offset = last + 1
                        self:refresh()
                    end,
                    CenterContainer:new{ dimen = Geom:new{ w = math.floor(w / 2), h = px(BS.MORE_H) },
                        HorizontalGroup:new{ align = "center",
                            W.text(rest == 1 and "Altro risultato" or ("Altri " .. rest .. " risultati"), 14, { bold = true }),
                            HorizontalSpan:new{ width = px(6) }, UI.icon("chevron-right", 16) } } }
                nav[#nav + 1] = self.offset > 1
                    and RightContainer:new{ dimen = Geom:new{ w = w, h = px(BS.MORE_H) }, link }
                    or CenterContainer:new{ dimen = Geom:new{ w = w, h = px(BS.MORE_H) }, link }
            end
            if self.offset > 1 then
                local stack = self.back or {}
                nav[#nav + 1] = LeftContainer:new{ dimen = Geom:new{ w = w, h = px(BS.MORE_H) },
                    UI.Tap:new{ name = "booksearch:prev", callback = function()
                            self.offset = table.remove(stack) or 1
                            self:refresh()
                        end,
                        CenterContainer:new{ dimen = Geom:new{ w = math.floor(w / 2), h = px(BS.MORE_H) },
                            HorizontalGroup:new{ align = "center", UI.icon("chevron-left", 16), HorizontalSpan:new{ width = px(6) },
                                W.text(#stack > 0 and "Precedenti" or "Primi risultati", 14, { bold = true }) } } } }
            end
            if #nav > 0 then add(nav, px(BS.MORE_H)) end
            if hint_h > 0 and used + hint_h <= sh then
                add(CenterContainer:new{ dimen = Geom:new{ w = w, h = hint_h },
                    W.text(BS.HINT, Tok.FONT_SIZE.caption, { color = W.C.text2, max_width = w }) }, hint_h)
            end
        end

        self[1] = FrameContainer:new{ padding = 0, margin = 0, bordersize = 0, background = Blitbuffer.COLOR_WHITE,
            FrameContainer:new{ padding = 0, padding_left = m, padding_right = m, margin = 0, bordersize = 0,
                TopContainer:new{ dimen = Geom:new{ w = w, h = sh }, content } } }
    end

    --- Drawn again; at an error, the page closes and KOReader's dialog opens (4.14.1).
    function Page:refresh()
        self:free()
        local ok, err = pcall(self.build, self)
        if not ok then return self:fallback(err) end
        require("librimela/ui").refresh(self, "ui")
    end

    function Page:fallback(err)
        logger.warn("LibriMela book search: KOReader's dialog instead:", err)
        self._lm_broken = true
        require("ui/uimanager"):close(self, "ui")
        -- 4.14.3 (review of 4.14.1, 5): results already shown -> KOReader's list of them
        if self.results and #self.results > 0 and BS._orig_list then
            if pcall(BS.nativeList, self.rs) then return end
        end
        if BS._orig_input then pcall(BS._orig_input, self.rs, self.query) end
    end

    --- KOReader's own list of these results, at result `idx`.
    function Page:nativeList(idx)
        -- 4.14.6 (review of 4.14.3, 6): without KOReader's list the page stays open
        if not BS._orig_list then return end
        require("ui/uimanager"):close(self, "ui")
        local ok, err = pcall(BS.nativeList, self.rs, idx)
        if not ok then logger.warn("LibriMela book search: KOReader's list failed:", err) end
    end

    --- KOReader's own search dialog, with the word of this page. The whole screen refreshed:
    -- KOReader's dialog refreshes only its own rectangle, the page stayed around it.
    function Page:native()
        require("ui/uimanager"):close(self, "ui")
        if BS._orig_input then BS._orig_input(self.rs, self.query) end
    end

    --- An error while painting would stop KOReader at each repaint: KOReader's dialog instead.
    function Page:paintTo(bb, x, y)
        if self._lm_broken then return end
        local ok, err = pcall(InputContainer.paintTo, self, bb, x, y)
        if not ok then
            self._lm_broken = true
            require("ui/uimanager"):nextTick(function() self:fallback(err) end)
        end
    end

    --- KOReader's input dialog (LibriMela's look) and keyboard.
    function Page:ask()
        -- 4.14.3 (review of 4.14.1, 4): closed after an error, KOReader's dialog is open
        if self._lm_broken then return end
        local UIManager = require("ui/uimanager")
        local InputDialog = require("ui/widget/inputdialog")
        local dialog
        dialog = InputDialog:new{
            title = "Cerca nel libro",
            input = self.query or "",
            input_hint = "Parole da cercare",
            buttons = { {
                { text = "Annulla", id = "close", callback = function() UIManager:close(dialog) end },
                { text = "Cerca", is_enter_default = true, callback = function()
                    local q = dialog:getInputText()
                    UIManager:close(dialog)
                    self:setQuery(q)
                end },
            } },
        }
        UIManager:show(dialog)
        dialog:onShowKeyboard()
    end

    function Page:setQuery(q)
        q = type(q) == "string" and q:gsub("^%s+", ""):gsub("%s+$", "") or ""
        local before, had = self.query, self.results ~= nil
        self.query = q ~= "" and q or nil
        if self.query then return self:search(function() if had then self.query = before end end) end
        self.results, self.groups, self.offset, self.back = nil, nil, 1, nil
        self:refresh()
    end

    --- KOReader's search with this page's options, results kept where KOReader keeps them.
    -- undo(): puts back what was changed for this search, called when the user cancels it
    -- (the page still shows the option, the word and the results of the search before).
    function Page:search(undo)
        if not self.query then return self:refresh() end
        local UIManager = require("ui/uimanager")
        local rs, ui = self.rs, self.ui
        local text = self.query
        local okN, Utf8Proc = pcall(require, "ffi/utf8proc")
        if okN and Utf8Proc and Utf8Proc.normalize_NFC then
            local okS, n = pcall(Utf8Proc.normalize_NFC, text)
            if okS and n then text = n end
        end
        if rs.case_insensitive == nil then rs.case_insensitive = true end
        local old = { rs.current_search_type, rs.start_page, self.start_page, rs.last_search_text }
        local flags
        if BS.options(rs).whole then
            rs.current_search_type = (self.ignore_accents and ui.rolling) and rs.search_types[1] or rs.default_search_type
            flags = rs.current_search_type and rs.current_search_type.flags or nil
            if rs.whole_words then
                if ui.rolling then flags = (flags or 0) + (rs.whole_words_flags or 0x1000)
                else text = " " .. text .. " " end
            end
        end
        rs.use_regex = false
        -- ↺ of KOReader's bar goes back here. 4.14.6 (review of 4.14.3, 1): every search
        -- starts where the reader is, whatever the word or the options, as KOReader's
        -- searchCallback does (readersearch.lua:255). The same word again from «Ultimi
        -- risultati», or an option touched there, kept the start of the old search: ↺ went
        -- back to it and dropped the page being read from the location stack. Only a
        -- reopening without a search (the counter «7 / N») keeps the old start.
        rs.start_page = self.here or BS.position(rs)
        self.start_page = rs.start_page
        rs.last_search_text = self.query
        if ui.doc_settings then pcall(ui.doc_settings.saveSetting, ui.doc_settings, "fulltext_search_last_search_text", self.query) end
        local Trapper = require("ui/trapper")
        Trapper:wrap(function()
            local InfoMessage = require("ui/widget/infomessage")
            local info = InfoMessage:new{ text = "Ricerca… (tocca per annullare)" }
            UIManager:show(info)
            UIManager:forceRePaint()
            local completed, res = Trapper:dismissableRunInSubprocess(function()
                return ui.document:findAllText(text, rs.case_insensitive, rs.findall_nb_context_words,
                    rs.findall_max_hits, false, flags)
            end, info)
            if not completed then
                if undo then undo() end
                if self.results and old[4] then
                    rs.current_search_type, rs.start_page, self.start_page, rs.last_search_text = old[1], old[2], old[3], old[4]
                    if ui.doc_settings then
                        pcall(ui.doc_settings.saveSetting, ui.doc_settings, "fulltext_search_last_search_text", old[4])
                    end
                end
                return
            end
            UIManager:close(info)
            rs.findall_results = res
            -- KOReader's own list would search again: its cache key differs between versions
            rs.last_search_hash = nil
            rs.findall_results_item_index = nil
            self:showResults()
        end)
    end

    function Page:showResults()
        -- 4.14.3 (review of 4.14.1, 3): the limit said for every list, also for the results
        -- of «Altro…» and reopened ones (KOReader says it at each opening of its list)
        local res, max = self.rs.findall_results, self.rs.findall_max_hits
        self.capped = type(res) == "table" and type(max) == "number" and #res >= max
        if self.capped then
            local Notification = require("ui/widget/notification")
            require("ui/uimanager"):show(Notification:new{ text = "Troppi risultati: ecco i primi " .. #res, timeout = 4 })
        end
        local ok, err = pcall(function()
            self.results = self.rs.findall_results and self:prepared() or {}
            self.groups = BS.group(self.results, self:chapter(), self.ui:getCurrentPage())
        end)
        if not ok then return self:fallback(err) end
        self.offset, self.back = 1, nil
        self:refresh()
    end

    --- Jump to a result with KOReader's own navigation («1 / N» bar, ‹ ›, back here).
    function Page:go(idx)
        local UIManager = require("ui/uimanager")
        local rs = self.rs
        rs.result_menu = { item_table = rs.findall_results }
        UIManager:close(self)
        local ok, err = pcall(rs.gotoResultsItem, rs, idx, true)
        if not ok then logger.warn("LibriMela book search: jump failed:", err) end
    end

    function Page:onClose()
        require("ui/uimanager"):close(self)
        return true
    end

    function Page:onCloseWidget()
        self:free()
    end
    return Page
end

--- Open the page (`query` given: search at once; none: the keyboard at once).
-- 4.14.1: the start page is where the page was opened from (a reopening from the counter
-- keeps the one of the first search); opened from the menu, the last search is written in
-- the field, as KOReader does.
function BS.show(rs, query, cached)
    local UIManager = require("ui/uimanager")
    local last = BS.lastSearch(rs)
    local here = BS.position(rs)
    local page = BS.pageClass():new{ ui = rs.ui, rs = rs, query = query or last, here = here,
        start_page = (cached and rs.start_page) or here }
    UIManager:show(page)
    local ok, err = pcall(function()
        if cached and rs.findall_results then
            page.focus_idx = rs.findall_results_item_index
            page:showResults()
        elseif query and query ~= "" then
            page:search()
        else
            page:refresh()
            UIManager:nextTick(function() page:ask() end)
        end
    end)
    if not ok then
        UIManager:close(page)
        error(err, 0)
    end
    return page
end

--- The last word searched in this book. 4.14.3 (review of 4.14.1, 2): after the book is
-- opened again too, from its settings, as KOReader's dialog does (readersearch.lua:300).
function BS.lastSearch(rs)
    local last = rs.last_search_text
    if (last == nil or last == "") and rs.ui and rs.ui.doc_settings then
        local ok, v = pcall(rs.ui.doc_settings.readSetting, rs.ui.doc_settings, "fulltext_search_last_search_text")
        if ok and type(v) == "string" then last = v end
    end
    return last ~= "" and last or nil
end

--- KOReader's own list of the results this page has prepared (their text and page are set),
-- at result `idx`. Its cache key, cleared by the page, is set so that it does not search
-- again; any other search of KOReader changes it and searches anew.
function BS.nativeList(rs, idx)
    if not BS._orig_list then return false end
    rs.last_search_hash = rs.last_search_hash or "librimela"
    if idx then rs.findall_results_item_index = idx end
    BS._orig_list(rs)
    return true
end

--- Where the reader is now, as KOReader's searchCallback keeps it (page or xpointer).
function BS.position(rs)
    local ui = rs.ui
    if ui.paging then
        local view = rs.view or ui.view
        return view and view.state and view.state.page or nil
    end
    local ok, xp = pcall(ui.document.getXPointer, ui.document)
    return ok and xp or nil
end

--------------------------------------------------------------------------
-- Hooks
--------------------------------------------------------------------------
BS._hooks = nil

function BS.install(ReaderSearch)
    if BS._hooks then return true end
    if ReaderSearch == nil then
        local ok, C = pcall(require, "apps/reader/modules/readersearch")
        ReaderSearch = ok and C or nil
    end
    if type(ReaderSearch) ~= "table" then return false end
    local H = require("librimela/hooks")
    BS._hooks = {}
    H.hook(BS._hooks, ReaderSearch, "onShowFulltextSearchInput", function(orig)
        BS._orig_input = orig
        return function(self, search_string, ...)
        if BS.enabled() and self.ui and self.ui.document then
            local ok, err = pcall(BS.show, self, search_string)
            if ok then return true end
            logger.warn("LibriMela book search: KOReader's dialog kept:", err)
        end
        return orig(self, search_string, ...)
    end
    end)
    -- «Ultimi risultati» and the counter of KOReader's result bar: this page
    H.hook(BS._hooks, ReaderSearch, "onShowFindAllResults", function(orig)
        BS._orig_list = orig
        return function(self, ...)
        if BS.enabled() and self.findall_results and self.last_search_text then
            local ok, err = pcall(BS.show, self, self.last_search_text, true)
            if ok then return true end
            logger.warn("LibriMela book search: KOReader's list kept:", err)
        end
        return orig(self, ...)
    end end)
    return true
end

function BS.installed() return BS._hooks ~= nil end

function BS.uninstall()
    if not BS._hooks then return end
    require("librimela/hooks").unhook(BS._hooks)
    BS._hooks = nil
    BS._orig_input = nil
    BS._orig_list = nil
end

return BS
