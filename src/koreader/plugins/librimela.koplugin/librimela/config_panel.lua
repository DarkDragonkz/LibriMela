--[[--
LibriMela 4 - the reader's bottom menu (KOReader's ConfigDialog) redrawn (D4.4).

KOReader builds the bottom menu from declarative tables (frontend/ui/data/
creoptions.lua for EPUB/FB2/..., koptoptions.lua for PDF/DjVu/CBZ): every tab
has an icon and a list of options; every option is one of four kinds:
  * item_text   letters (font sizes)            -> segmented capsule
  * item_icons  pictures (columns, alignment)    -> segmented capsule of icons
  * toggle      words (+ "⋮" for more options)   -> segmented capsule
  * buttonprogress  N steps (+ −/+ fine tune, ⋮) -> slider with − / + and ⋮
This module draws the same options from the same tables, at every update,
and acts through ConfigDialog's OWN methods, exactly as KOReader's widgets do:
  tap           -> dialog:onConfigChoose(values, name, event, args, pos, hide_on_apply)
  − / +         -> dialog:onConfigFineTuneChoose(...)
  ⋮             -> dialog:onConfigMoreChoose(...)
  long press    -> dialog:onMakeDefault(...) / onMakeFineTuneDefault(...)
  name, long press -> option.name_text_hold_callback (the value help)
So events, per-document saving (ReaderConfig), defaults and enabled/visible
rules stay KOReader's. New or unknown options are drawn by kind; anything this
module cannot draw makes the whole restyle give up and KOReader's own panel
stays (the caller wraps restyle() in pcall and keeps the native frame).

Looks (D7, mockup Colorsoft; 4.12.0 reader mockups): a panel as wide as the
screen under a straight heavy black rule, «Testo e pagina» in the serif with
«FINE» in capitals, the reader's icon row, the tabs as a
segmented control of names, then every option with its name above (value on the
right) and the control at full width: segmented choices with the choice in
black, sliders with the filled part in the accent (orange with colours on), font
sizes as a slider with A− / A+, small previews for margins and line spacing.
Night mode is KOReader's inversion (decision D36).
]]
local Tok = require("librimela/tokens")

local CP = {}

CP.TABS = {
    ["appbar.rotation"] = { icon = "rotate",   label = "Schermo" },
    ["appbar.crop"]     = { icon = "crop",     label = "Margini" },
    ["appbar.pagefit"]  = { icon = "fit",      label = "Adatta" },
    ["appbar.pageview"] = { icon = "page",     label = "Pagina" },
    ["appbar.textsize"] = { icon = "text",     label = "Testo" },
    ["appbar.contrast"] = { icon = "contrast", label = "Contrasto" },
    ["appbar.settings"] = { icon = "gear",     label = "Altro" },
}

-- options with a small drawn preview (fraction of the range -> picture)
CP.PREVIEWS = {
    line_spacing = "lines", h_page_margins = "hmargin", t_page_margin = "tmargin",
    b_page_margin = "bmargin", page_margin = "hmargin", word_spacing = "words",
}

--------------------------------------------------------------------------
-- Pure helpers (tested): the same rules as ConfigOption:init
--------------------------------------------------------------------------
local function value_diff(val1, val2)
    if type(val1) == "number" and type(val2) == "number" then
        return math.abs(val1 - val2)
    elseif type(val1) == "string" then
        return val1 == val2 and 0 or 1
    end
    return 1
end

local function nearest(val, values)
    local current, min_diff
    if type(val) == "table" then
        min_diff = value_diff(val[1], type(values[1]) == "table" and values[1][1] or values[1])
    else
        min_diff = value_diff(val, values[1])
    end
    for index, val_ in ipairs(values) do
        local diff
        if type(val) == "table" then
            diff = value_diff(val[1], type(val_) == "table" and val_[1] or val_)
        else
            diff = value_diff(val, val_)
        end
        if val == val_ then return index end
        if diff <= min_diff then
            min_diff = diff
            current = index
        end
    end
    return current
end

--- Index of the current choice (nil = none), as KOReader computes it.
function CP.currentItem(opt, configurable)
    if not opt.name then return nil end
    configurable = configurable or {}
    if opt.values then
        if #opt.values == 0 then return nil end
        local val = opt.current_func and opt.current_func() or configurable[opt.name]
        return nearest(val, opt.values)
    elseif opt.args then
        local arg = opt.current_func and opt.current_func() or configurable[opt.name]
        for idx, arg_ in ipairs(opt.args) do
            if arg_ == arg then return idx end
        end
    end
    return nil
end

--- Is the real value another one than the step shown as current (103 on a scale with
-- 100 and 105, after a fine adjustment)? Tapping that step must then set it.
function CP.between(opt, configurable)
    if not (opt.name and type(opt.values) == "table") then return false end
    local cur = CP.currentItem(opt, configurable)
    if not cur then return #opt.values > 0 end
    local val
    if opt.current_func then val = opt.current_func() else val = (configurable or {})[opt.name] end
    local shown = opt.values[cur]
    if type(val) ~= "table" or type(shown) ~= "table" then return val ~= shown end
    for i = 1, math.max(#val, #shown) do
        if val[i] ~= shown[i] then return true end
    end
    return false
end

--- Index of the saved default (G_reader_settings "<prefix>_<name>"), or default_pos.
function CP.defaultItem(opt, prefix, read)
    local item = opt.default_pos
    if not (opt.name and opt.values and #opt.values > 0 and read) then return item end
    local val = read((prefix or "") .. "_" .. opt.name)
    if val == nil then return item end
    return nearest(val, opt.values) or item
end

--- "text" | "icons" | "toggle" | "progress" | nil (nothing we can draw).
function CP.kind(opt, icons)
    if opt.buttonprogress then return "progress" end
    if opt.toggle then return "toggle" end
    if icons or opt.item_icons then return "icons" end
    if opt.item_text then return "text" end
    return nil
end

--- Shown? (show / show_func / advanced, as ConfigOption:init).
function CP.visible(opt, configurable, document)
    local show = opt.show
    if opt.show_func then show = opt.show_func(configurable, document) end
    return show ~= false
end

function CP.nameText(opt, configurable, document)
    if opt.name_text_func then return opt.name_text_func(configurable, document) end
    return opt.name_text
end

--- Fraction 0..1 of a choice, for the previews.
function CP.fraction(pos, n)
    if not pos or not n or n <= 1 then return 0.5 end
    return (math.max(1, math.min(n, pos)) - 1) / (n - 1)
end

--- Tab description: { icon = LibriMela icon or nil, native = KOReader icon, label }.
function CP.tab(icon)
    local t = CP.TABS[icon]
    if t then return { icon = t.icon, label = t.label } end
    return { native = icon, label = "" }
end

-- D7 (mockup): the name sits above the control at full width, in clear Italian
-- (KOReader's short names were cut at 30 % of the row: LM-073…077, LM-084d).
-- Only the text shown changes; KOReader's own name_text stays in its dialogs.
CP.LABELS = {
    rotation_mode = "Rotazione", visible_pages = "Due colonne",
    h_page_margins = "Margini laterali", sync_t_b_page_margins = "Margini superiore e inferiore uguali",
    t_page_margin = "Margine superiore", b_page_margin = "Margine inferiore",
    view_mode = "Visualizzazione", block_rendering_mode = "Modalità di impaginazione",
    render_dpi = "Zoom (dpi)", line_spacing = "Interlinea",
    font_size = "Dimensione del carattere", font_fine_tune = "Regolazione fine del carattere",
    word_spacing = "Spaziatura delle parole", word_expansion = "Espansione delle parole",
    cjk_width_scaling = "Larghezza dei caratteri CJK",
    font_gamma = "Contrasto", font_base_weight = "Spessore del carattere",
}

--- Name shown above an option (nil = none).
function CP.label(opt, name_text)
    return CP.LABELS[opt.name or ""] or name_text or opt.alt_name_text
end

--- First letter in upper case (KOReader's choices are lower case: "piccola" -> "Piccola").
function CP.cap(s)
    return (tostring(s == nil and "" or s):gsub("^%l", string.upper))
end

--- A long list of numbers (font sizes) is drawn as a slider with A− / A+.
function CP.asSlider(opt, kind)
    if kind ~= "text" or type(opt.values) ~= "table" or #opt.values < 6 then return false end
    for _, v in ipairs(opt.values) do
        if type(v) ~= "number" then return false end
    end
    return true
end

--- Value at the right of the name («Dimensione del carattere 22»), for sliders
-- and number lists only (a segmented control already shows its choice); nil = none.
function CP.valueText(opt, configurable, kind)
    if (kind ~= "progress" and kind ~= "text") or not opt.name then return nil end
    configurable = configurable or {}
    local raw
    if opt.current_func then raw = opt.current_func() else raw = configurable[opt.name] end
    if raw == nil or type(raw) == "table" then return nil end
    if opt.show_true_value_func then
        local ok, s = pcall(opt.show_true_value_func, raw)
        return (ok and s ~= nil) and tostring(s) or nil
    end
    if type(opt.labels) == "table" then
        local cur = CP.currentItem(opt, configurable)
        local l = cur and opt.labels[cur]
        if l ~= nil and type(l) ~= "table" then return tostring(l) end
    end
    if type(raw) == "number" then return string.format("%g", raw) end
    return nil
end

--- Is the restyle on? (standalone interface, setting not turned off)
function CP.enabled()
    local okS, Settings = pcall(require, "librimela/settings")
    return okS and Settings.standaloneSwitch("config_restyle") or false
end

--------------------------------------------------------------------------
-- Widgets
--------------------------------------------------------------------------
local function req(name) return require(name) end

--- Segmented capsule with arbitrary content per item, hold callbacks, rows.
-- items = { { widget, selected, callback, hold_callback, name }, ... }
local function segmented(o)
    local UI = req("librimela/ui")
    local Blitbuffer = req("ffi/blitbuffer")
    local CenterContainer = req("ui/widget/container/centercontainer")
    local FrameContainer = req("ui/widget/container/framecontainer")
    local Geom = req("ui/geometry")
    local HorizontalGroup = req("ui/widget/horizontalgroup")
    local HorizontalSpan = req("ui/widget/horizontalspan")
    local VerticalGroup = req("ui/widget/verticalgroup")
    local VerticalSpan = req("ui/widget/verticalspan")
    local n = #o.items
    local rows = math.max(1, o.rows or 1)
    local per_row = math.ceil(n / rows)
    local pad = UI.px(4)
    local ih = UI.px(o.item_height or 40)
    local w = o.width
    if o.tabs then
        -- D98: the tab bar as the tabs of the screens: names over a thin rule, the
        -- open one with the orange line (ink in black and white); same height as before
        local LineWidget = req("ui/widget/linewidget")
        local total = ih + 2 * pad
        local rule_h = UI.px(Tok.LENGTH.rule)
        local bar_h = UI.px(UI.len("accent_bar"))
        local cw = math.floor(w / math.max(1, n))
        local hg = HorizontalGroup:new{ align = "top" }
        local taps = {}
        for i, it in ipairs(o.items) do
            local wi = i < n and cw or (w - cw * (n - 1))
            local lw = math.min(wi - UI.px(6), it.widget:getSize().w + UI.px(10))
            local cell = VerticalGroup:new{ align = "center",
                CenterContainer:new{ dimen = Geom:new{ w = wi, h = total - rule_h - bar_h }, it.widget },
                it.selected and UI.Block:new{ width = lw, height = bar_h, color = "accent" }
                    or VerticalSpan:new{ width = bar_h } }
            local tap = UI.Tap:new{ name = it.name, callback = it.callback, hold_callback = it.hold_callback,
                CenterContainer:new{ dimen = Geom:new{ w = wi, h = total - rule_h }, cell } }
            table.insert(taps, tap)
            table.insert(hg, tap)
        end
        return VerticalGroup:new{ align = "left", hg,
            LineWidget:new{ background = Blitbuffer.colorFromString(Tok.COLOR.rule), dimen = Geom:new{ w = w, h = rule_h } } },
            taps
    end
    local iw = math.floor((w - 2 * pad - (per_row - 1) * pad) / per_row)
    local vg = VerticalGroup:new{ align = "left" }
    local taps = {}
    for r = 1, rows do
        local hg = HorizontalGroup:new{ align = "center" }
        for i = (r - 1) * per_row + 1, math.min(n, r * per_row) do
            local it = o.items[i]
            local cell = FrameContainer:new{
                width = iw, height = ih, padding = 0, margin = 0, bordersize = 0,
                radius = math.floor(math.min(ih, iw) / 2),
                -- dark = the choice in black, white text (mockup: Piccola / Media / Grande)
                background = it.selected and (o.dark and Blitbuffer.COLOR_BLACK or Blitbuffer.COLOR_WHITE) or nil,
                CenterContainer:new{ dimen = Geom:new{ w = iw, h = ih }, it.widget },
            }
            local tap = UI.Tap:new{ name = it.name, callback = it.callback, hold_callback = it.hold_callback, cell }
            table.insert(taps, tap)
            table.insert(hg, tap)
            if i < math.min(n, r * per_row) then table.insert(hg, HorizontalSpan:new{ width = pad }) end
        end
        table.insert(vg, hg)
        if r < rows then table.insert(vg, VerticalSpan:new{ width = pad }) end
    end
    local h = rows * ih + (rows - 1) * pad + 2 * pad
    local frame = FrameContainer:new{
        width = w, height = h, padding = pad, margin = 0, bordersize = 0,
        radius = math.floor(math.min(h, UI.px(48)) / 2),
        background = Blitbuffer.colorFromString(Tok.COLOR.fill),
        vg,
    }
    return frame, taps
end

--- Small drawn preview: a page with lines (line spacing / margins / word spacing).
local function preview(kind, frac)
    local UI = req("librimela/ui")
    local Blitbuffer = req("ffi/blitbuffer")
    local FrameContainer = req("ui/widget/container/framecontainer")
    local Geom = req("ui/geometry")
    local LineWidget = req("ui/widget/linewidget")
    local OverlapGroup = req("ui/widget/overlapgroup")
    local w, h = UI.px(30), UI.px(38)
    local bs = UI.px(1)
    local inner_w, inner_h = w - 2 * bs, h - 2 * bs
    local group = OverlapGroup:new{ dimen = Geom:new{ w = inner_w, h = inner_h } }
    local ink = Blitbuffer.COLOR_BLACK
    local lh = math.max(1, UI.px(2))
    local side = UI.px(3)
    local top = UI.px(4)
    local gap = UI.px(5)
    local bottom = UI.px(4)
    if kind == "lines" then
        gap = UI.px(3) + math.floor(frac * UI.px(6))
    elseif kind == "hmargin" then
        side = UI.px(2) + math.floor(frac * UI.px(9))
    elseif kind == "tmargin" then
        top = UI.px(2) + math.floor(frac * UI.px(14))
    elseif kind == "bmargin" then
        bottom = UI.px(2) + math.floor(frac * UI.px(14))
    end
    local y = top
    local i = 0
    while y + lh <= inner_h - bottom do
        i = i + 1
        local lw = inner_w - 2 * side
        if kind == "words" then
            -- two "words" per line, the space between them grows
            local space = UI.px(2) + math.floor(frac * UI.px(8))
            local a = math.floor((lw - space) / 2)
            local l1 = LineWidget:new{ background = ink, dimen = Geom:new{ w = a, h = lh } }
            local l2 = LineWidget:new{ background = ink, dimen = Geom:new{ w = lw - a - space, h = lh } }
            l1.overlap_offset = { side, y }
            l2.overlap_offset = { side + a + space, y }
            table.insert(group, l1)
            table.insert(group, l2)
        else
            if i % 3 == 0 then lw = math.floor(lw * 0.6) end
            local line = LineWidget:new{ background = ink, dimen = Geom:new{ w = lw, h = lh } }
            line.overlap_offset = { side, y }
            table.insert(group, line)
        end
        y = y + lh + gap
    end
    return FrameContainer:new{
        width = w, height = h, padding = 0, margin = 0, bordersize = bs,
        color = Blitbuffer.colorFromString(Tok.COLOR.border), background = Blitbuffer.COLOR_WHITE,
        radius = UI.px(3), group,
    }
end

--- One option row: name above (value on the right, long press = help) and the control;
-- `compact` = name on the left (tabs too tall for the screen). Returns widget, taps.
function CP.optionRow(dialog, opt, width, compact)
    local UI = req("librimela/ui")
    local Blitbuffer = req("ffi/blitbuffer")
    local CenterContainer = req("ui/widget/container/centercontainer")
    local Font = req("ui/font")
    local Geom = req("ui/geometry")
    local HorizontalGroup = req("ui/widget/horizontalgroup")
    local IconWidget = req("ui/widget/iconwidget")
    local LeftContainer = req("ui/widget/container/leftcontainer")
    local RightContainer = req("ui/widget/container/rightcontainer")
    local TextWidget = req("ui/widget/textwidget")
    local VerticalGroup = req("ui/widget/verticalgroup")
    local VerticalSpan = req("ui/widget/verticalspan")
    local cfg, doc = dialog.configurable, dialog.document
    local name_text = CP.nameText(opt, cfg, doc)
    local enabled = true
    if opt.enabled_func then enabled = opt.enabled_func(cfg, doc) and true or false end
    local item_icons = opt.item_icons_func and opt.item_icons_func(cfg, doc) or opt.item_icons
    local kind = CP.kind(opt, item_icons)
    if not kind then error("unknown option kind: " .. tostring(opt.name)) end
    local cur = CP.currentItem(opt, cfg)
    local prefix = dialog.config_options and dialog.config_options.prefix
    local label_text = name_text or opt.alt_name_text
    local ink = enabled and Blitbuffer.COLOR_BLACK or Blitbuffer.COLOR_DARK_GRAY
    local taps = {}

    -- D7 (mockup): name above the control, value on the right, control at full width
    local shown_name = CP.label(opt, name_text)
    local has_name = shown_name ~= nil and shown_name ~= ""
    local as_slider = CP.asSlider(opt, kind)
    local value_text = CP.valueText(opt, cfg, kind)
    local preview_kind = CP.PREVIEWS[opt.name]
    local prev_w = preview_kind and UI.px(42) or 0
    -- compact (a tab too tall for the screen, PDF menus have up to 8 options):
    -- the name on the left as before D7, the control on the rest of the row
    local name_w = (compact and has_name) and math.floor(width * 0.34) or 0
    local name_gap = name_w > 0 and UI.px(12) or 0
    local ctrl_w = width - prev_w - name_w - name_gap

    local control
    local function choose(pos)
        return function()
            dialog:onConfigChoose(opt.values, opt.name, opt.event, opt.args, pos, opt.hide_on_apply)
        end
    end
    local function moreOptions(arg)
        if opt.show_true_value_func and opt.more_options_param and not opt.more_options_param.show_true_value_func then
            opt.more_options_param.show_true_value_func = opt.show_true_value_func
        end
        local default_value_original
        if opt.more_options_param and opt.more_options_param.names then
            local o1 = dialog:findOptionByName(opt.more_options_param.names[1])
            local o2 = dialog:findOptionByName(opt.more_options_param.names[2])
            default_value_original = { o1 and o1.default_value, o2 and o2.default_value }
        else
            default_value_original = opt.default_value
        end
        dialog:onConfigMoreChoose(opt.values, default_value_original, opt.name, opt.event, arg, name_text,
            opt.more_options_param)
    end

    if as_slider then
        -- font sizes: slider with A− / A+ (one preset per step), long press = default
        local slider = UI.slider{
            width = ctrl_w, name = "cfg_" .. tostring(opt.name), min = 1, max = #opt.values, step = 1,
            value = cur or opt.default_pos or 1, enabled = enabled, between = CP.between(opt, cfg),
            left_text = "A−", left_size = 15, right_text = "A+", right_size = 21,
            on_change = function(v) choose(v)() end,
            hold_callback = enabled and function(v)
                dialog:onMakeDefault(opt.name, label_text, opt.values or opt.args, opt.values or opt.item_text, v)
            end or nil,
        }
        control = HorizontalGroup:new{ align = "center", slider }
        table.insert(taps, slider)
    elseif kind == "text" or kind == "icons" or kind == "toggle" then
        local labels = kind == "toggle" and opt.toggle or opt.item_text
        local list = {}
        local count = kind == "icons" and #item_icons or #labels
        local selectable = not (opt.values and #opt.values == 0) -- "decrease / increase" toggles
        for d = 1, count do
            local widget
            if kind == "icons" then
                local s = UI.px(32)
                widget = IconWidget:new{ icon = item_icons[d], width = s, height = s, dim = not enabled, alpha = true }
            else
                local size = 16
                if type(opt.item_font_size) == "table" then
                    size = math.max(12, math.min(26, math.floor((opt.item_font_size[d] or 16) * 0.6)))
                end
                local on = selectable and d == cur
                widget = TextWidget:new{ text = CP.cap(labels[d]), face = Font:getFace("cfont", size),
                    bold = d == cur, fgcolor = on and Blitbuffer.COLOR_WHITE or ink, padding = 0,
                    max_width = math.floor(ctrl_w / count) - UI.px(8) }
            end
            local hold
            if opt.name and (opt.values or opt.args) and selectable then
                if kind == "toggle" and opt.name == "font_fine_tune" then
                    hold = nil
                elseif kind == "icons" then
                    hold = function() dialog:onMakeDefault(opt.name, name_text, opt.values, opt.labels or opt.values, d) end
                elseif kind == "toggle" then
                    hold = function() dialog:onMakeDefault(opt.name, name_text, opt.values or opt.args, opt.toggle, d) end
                else
                    hold = function() dialog:onMakeDefault(opt.name, label_text, opt.values or opt.args,
                        opt.values or opt.item_text, d) end
                end
            end
            table.insert(list, {
                widget = widget,
                selected = selectable and d == cur,
                name = "cfg_" .. tostring(opt.name) .. "_" .. d,
                callback = enabled and choose(d) or nil,
                hold_callback = enabled and hold or nil,
            })
        end
        if kind == "toggle" and opt.more_options then
            local pos = #list + 1
            table.insert(list, { widget = TextWidget:new{ text = "⋮", face = Font:getFace("cfont", 20), bold = true,
                fgcolor = ink, padding = 0 }, name = "cfg_" .. tostring(opt.name) .. "_more",
                callback = enabled and function() moreOptions(pos) end or nil })
        end
        local rows = kind == "toggle" and opt.row_count or 1
        control, taps = segmented{ width = ctrl_w, items = list, rows = rows, dark = kind ~= "icons",
            item_height = kind == "icons" and 44 or 40 }
    else -- progress
        local n = #opt.values
        local pos = cur or opt.default_pos or 1
        local more_w = opt.more_options and UI.px(52) or 0
        local slider = UI.slider{
            width = ctrl_w - more_w, name = "cfg_" .. tostring(opt.name), min = 1, max = math.max(2, n), step = 1,
            value = pos, enabled = enabled, between = CP.between(opt, cfg),
            on_change = function(v) choose(v)() end,
            hold_callback = enabled and function(v)
                dialog:onMakeDefault(opt.name, name_text, opt.values, opt.labels or opt.args, v)
            end or nil,
            on_less = opt.fine_tune and function()
                dialog:onConfigFineTuneChoose(opt.values, opt.name, opt.event, opt.args, "-", opt.hide_on_apply,
                    opt.fine_tune_param)
            end or nil,
            on_more = opt.fine_tune and function()
                dialog:onConfigFineTuneChoose(opt.values, opt.name, opt.event, opt.args, "+", opt.hide_on_apply,
                    opt.fine_tune_param)
            end or nil,
            hold_less = opt.fine_tune and enabled and function()
                dialog:onMakeFineTuneDefault(opt.name, name_text, opt.values, opt.labels or opt.args, "-")
            end or nil,
            hold_more = opt.fine_tune and enabled and function()
                dialog:onMakeFineTuneDefault(opt.name, name_text, opt.values, opt.labels or opt.args, "+")
            end or nil,
        }
        control = HorizontalGroup:new{ align = "center", slider }
        if opt.more_options then
            local more = UI.Tap:new{ name = "cfg_" .. tostring(opt.name) .. "_more",
                callback = enabled and function() moreOptions("⋮") end or nil,
                CenterContainer:new{ dimen = Geom:new{ w = more_w, h = UI.px(44) },
                    TextWidget:new{ text = "⋮", face = Font:getFace("cfont", 22), bold = true, fgcolor = ink, padding = 0 } } }
            table.insert(control, more)
            table.insert(taps, more)
        end
        table.insert(taps, 1, slider)
    end

    local h = math.max(control:getSize().h, UI.px(44))
    local function previewCell()
        local n = opt.values and #opt.values or 0
        return LeftContainer:new{ dimen = Geom:new{ w = prev_w, h = h },
            preview(preview_kind, CP.fraction(cur or opt.default_pos, n)) }
    end
    local function nameTap(w, hh, widget)
        return UI.Tap:new{ name = "cfg_name_" .. tostring(opt.name),
            hold_callback = opt.name_text_hold_callback and function()
                opt.name_text_hold_callback(cfg, opt, prefix, doc)
            end or nil,
            LeftContainer:new{ dimen = Geom:new{ w = w, h = hh }, widget } }
    end
    if compact then
        local row = HorizontalGroup:new{ align = "center" }
        if name_w > 0 then
            table.insert(row, nameTap(name_w, h, CP.nameLabel(shown_name, name_w, enabled)))
            table.insert(row, req("ui/widget/horizontalspan"):new{ width = name_gap })
        end
        if preview_kind then table.insert(row, previewCell()) end
        table.insert(row, control)
        return row, taps
    end
    local box = VerticalGroup:new{ align = "left" }
    if has_name or value_text then
        local lh = UI.px(24)
        local value_widget = value_text and TextWidget:new{ text = value_text, face = Font:getFace("cfont", 15),
            bold = true, fgcolor = ink, padding = 0 }
        local value_w = value_widget and (value_widget:getSize().w + UI.px(4)) or 0
        local line_name_w = width - value_w
        local line = HorizontalGroup:new{ align = "center",
            nameTap(line_name_w, lh, CP.nameLabel(shown_name, line_name_w, enabled)) }
        if value_widget then
            table.insert(line, RightContainer:new{ dimen = Geom:new{ w = value_w, h = lh }, value_widget })
        end
        table.insert(box, line)
        table.insert(box, VerticalSpan:new{ width = UI.px(6) })
    end
    local row = HorizontalGroup:new{ align = "center" }
    if preview_kind then table.insert(row, previewCell()) end
    table.insert(row, control)
    table.insert(box, row)
    return box, taps
end

--- Tab bar (D7, mockup; D98: underlined tabs): the tab names, the open one in
-- ink with the orange line; a tab LibriMela does not know keeps KOReader's icon.
function CP.tabBar(dialog, width)
    local UI = req("librimela/ui")
    local Blitbuffer = req("ffi/blitbuffer")
    local Event = req("ui/event")
    local Font = req("ui/font")
    local IconWidget = req("ui/widget/iconwidget")
    local TextWidget = req("ui/widget/textwidget")
    local list = {}
    local n = #dialog.config_options
    for c, tab in ipairs(dialog.config_options) do
        local t = CP.tab(tab.icon)
        local on = c == dialog.panel_index
        local content
        if t.label ~= "" then
            content = TextWidget:new{ text = t.label, face = Font:getFace("cfont", 14), bold = on, padding = 0,
                max_width = math.floor(width / math.max(1, n)) - UI.px(6),
                fgcolor = on and Blitbuffer.COLOR_BLACK or Blitbuffer.colorFromString(UI.COLOR.text2) }
        else
            content = IconWidget:new{ icon = t.native, width = UI.px(24), height = UI.px(24), alpha = true }
        end
        table.insert(list, {
            widget = content, selected = on, name = "cfg_tab_" .. c,
            callback = function() dialog:handleEvent(Event:new("ShowConfigPanel", c)) end,
        })
    end
    return segmented{ width = width, items = list, item_height = 40, tabs = true } -- D98: underlined tabs
end

--- Pure: the panel's title, by kind of document (4.12.0 reader mockups).
function CP.title(document)
    local info = type(document) == "table" and document.info
    if type(info) == "table" and info.has_pages then return "Pagina e zoom" end
    return "Testo e pagina"
end

--- Option name (4.12.0 reader mockups): orange square + capital label, as the
-- section labels of the screens; grey when the option is disabled.
function CP.nameLabel(text, width, enabled)
    local UI = req("librimela/ui")
    local HorizontalGroup = req("ui/widget/horizontalgroup")
    local HorizontalSpan = req("ui/widget/horizontalspan")
    local TextWidget = req("ui/widget/textwidget")
    local okW, W = pcall(req, "librimela/standalone/widgets")
    local caps = okW and type(W) == "table" and W.caps or string.upper
    local m = UI.px(UI.len("mark"))
    local gap = UI.px(8)
    return HorizontalGroup:new{ align = "center",
        UI.Block:new{ width = m, height = m, color = enabled and "accent" or Tok.COLOR.disabled },
        HorizontalSpan:new{ width = gap },
        TextWidget:new{ text = caps(text or ""), face = UI.face(Tok.FONT_SIZE.label), bold = true, padding = 0,
            max_width = math.max(UI.px(20), width - m - gap),
            fgcolor = req("ffi/blitbuffer").colorFromString(enabled and Tok.COLOR.ink or Tok.COLOR.text3) } }
end

--- Header (D7, mockup; 4.12.0): the title in the serif, «FINE» in capitals that closes.
function CP.header(dialog, width)
    local UI = req("librimela/ui")
    local Font = req("ui/font")
    local Geom = req("ui/geometry")
    local HorizontalGroup = req("ui/widget/horizontalgroup")
    local LeftContainer = req("ui/widget/container/leftcontainer")
    local TextWidget = req("ui/widget/textwidget")
    local face
    local okW, W = pcall(req, "librimela/standalone/widgets")
    if okW and type(W) == "table" and W.serifFace then face = W.serifFace(24, true) end
    face = face or Font:getFace("cfont", 22)
    local h = UI.px(48)
    local done = okW and type(W) == "table" and W.capsText and W.capsText("Fine", Tok.FONT_SIZE.label + 1)
        or UI.text("FINE", 15, { bold = true })
    local RightContainer = req("ui/widget/container/rightcontainer")
    local cw = UI.px(88)
    local close = UI.Tap:new{ name = "cfg_close", callback = function() dialog:closeDialog() end,
        RightContainer:new{ dimen = Geom:new{ w = cw, h = h }, done } }
    return HorizontalGroup:new{ align = "center",
        LeftContainer:new{ dimen = Geom:new{ w = width - cw, h = h },
            TextWidget:new{ text = CP.title(dialog.document), face = face, bold = true, padding = 0,
                max_width = width - cw - UI.px(8) } },
        close,
    }, close
end

--- Rebuild dialog.dialog_frame after KOReader's update(). Raises on failure
-- (the caller keeps KOReader's frame).
function CP.restyle(dialog, plugin, action_row)
    local UI = req("librimela/ui")
    local Blitbuffer = req("ffi/blitbuffer")
    local BottomContainer = req("ui/widget/container/bottomcontainer")
    local CenterContainer = req("ui/widget/container/centercontainer")
    local Device = req("device")
    local FrameContainer = req("ui/widget/container/framecontainer")
    local Geom = req("ui/geometry")
    local LineWidget = req("ui/widget/linewidget")
    local VerticalGroup = req("ui/widget/verticalgroup")
    local VerticalSpan = req("ui/widget/verticalspan")
    local Screen = Device.screen
    if plugin and plugin.path then UI.path = plugin.path end

    local tabs = dialog.config_options
    local tab = tabs and tabs[dialog.panel_index or 1]
    if not (tab and type(tab.options) == "table") then error("no options") end
    local sw = Screen:getWidth()
    local pad = UI.px(22)
    local inner = sw - 2 * pad

    local vg = VerticalGroup:new{ align = "left" }
    local layout = {}
    -- height so far, counted here: measuring vg itself before it is complete would
    -- freeze its offsets (VerticalGroup caches them) and the rows added later
    -- would have none (crash at paint time, outside restyle's pcall)
    local used = 0
    local function add(w, gap)
        table.insert(vg, w)
        used = used + w:getSize().h + (gap or 0)
        if gap then table.insert(vg, VerticalSpan:new{ width = gap }) end
    end
    -- D7 (mockup): header, icon row, tabs, then the options with the name above
    local head, close = CP.header(dialog, inner)
    add(head, UI.px(8))
    table.insert(layout, { close })
    if action_row then
        local row = action_row(inner)
        if row then
            add(row, UI.px(4))
            add(LineWidget:new{ background = Blitbuffer.colorFromString(UI.COLOR.rule),
                dimen = Geom:new{ w = inner, h = UI.px(1) } }, UI.px(10))
        end
    end
    local bar, tab_taps = CP.tabBar(dialog, inner)
    add(bar, UI.px(14))
    table.insert(layout, tab_taps)
    local function optionRows(compact, width)
        local rows, total = {}, 0
        local gap = compact and UI.px(10) or UI.px(14)
        for _, opt in ipairs(tab.options) do
            if CP.visible(opt, dialog.configurable, dialog.document) then
                local row, taps = CP.optionRow(dialog, opt, width or inner, compact)
                table.insert(rows, { row = row, taps = taps, gap = gap })
                total = total + row:getSize().h + gap
            end
        end
        return rows, total
    end
    local rows, total = optionRows(false)
    -- the card must leave the top of the page visible (its title / status line)
    local room = Screen:getHeight() - UI.px(110) - used - UI.px(16)
    if total > room then rows, total = optionRows(true) end
    local shown = #rows
    -- 4.10.16 (group 4, item 10, LM-ui A2): still taller (Contrasto with a PDF in
    -- landscape): the options scroll in `room`, the card no longer covers the page
    local SC = total > room and room >= UI.px(80) and req("ui/widget/container/scrollablecontainer")
    -- a choice redraws the menu: the same tab keeps the place it was scrolled to
    -- 4.10.17: the scroller being replaced frees its canvas (UI.releaseScroller)
    local prev_sc = dialog._lm_scroller
    local same_tab = dialog._lm_scroller_tab == (dialog.panel_index or 1)
    local offset = UI.releaseScroller(prev_sc)
    if not same_tab then offset = nil end
    dialog.cropping_widget, dialog._lm_scroller = nil, nil
    if SC then
        local sbw = SC:getScrollbarWidth()
        rows = optionRows(true, inner - sbw)
        local list = VerticalGroup:new{ align = "left" }
        for _, it in ipairs(rows) do
            table.insert(list, it.row)
            table.insert(list, VerticalSpan:new{ width = it.gap })
            if #it.taps > 0 then table.insert(layout, it.taps) end
        end
        local scroller = SC:new{ dimen = Geom:new{ w = inner, h = room }, show_parent = dialog, list }
        dialog.cropping_widget = scroller -- tap feedback stays inside the scrolled area
        dialog._lm_scroller, dialog._lm_scroller_tab = scroller, dialog.panel_index or 1
        UI.restoreScroll(scroller, offset)
        add(scroller)
    else
        for _, it in ipairs(rows) do
            add(it.row, it.gap)
            if #it.taps > 0 then table.insert(layout, it.taps) end
        end
    end
    if shown == 0 then
        add(CenterContainer:new{ dimen = Geom:new{ w = inner, h = UI.px(44) },
            UI.text("Nessuna opzione per questo documento.", 15, { color = UI.COLOR.text2 }) }, UI.px(10))
    end

    -- 4.12.0 (reader mockups): as wide as the screen, a straight heavy black rule
    -- towards the page (no rounded corners, no grab bar)
    local card = FrameContainer:new{
        background = Blitbuffer.COLOR_WHITE, bordersize = 0,
        padding = pad, padding_top = UI.px(4), padding_bottom = UI.px(12), margin = 0,
        width = sw, vg,
    }
    local frame = FrameContainer:new{ padding = 0, margin = 0, bordersize = 0,
        VerticalGroup:new{ align = "left",
            UI.Block:new{ width = sw, height = UI.px(Tok.LENGTH.rule_heavy), color = "ink" },
            card } }
    local size = frame:getSize()
    frame._lm_config = true
    -- painting happens later, outside the caller's pcall: an error there would
    -- close KOReader with the book open; log it and leave the menu as drawn
    local paint = frame.paintTo
    function frame:paintTo(bb, x, y)
        local ok, err = pcall(paint, self, bb, x, y)
        if not ok then req("logger").warn("LibriMela bottom menu: paint failed:", err) end
    end

    -- KOReader repaints what is behind the menu only when it gets shorter in rows
    -- (ConfigDialog:onShowConfigPanel); our rows differ in height, so when the
    -- new frame is lower than the one on screen, repaint that area ourselves
    local prev = dialog._lm_prev_frame
    local old = prev and prev.dimen and prev.dimen.h and prev.dimen:copy()
    if old and size.h < old.h then
        req("ui/uimanager"):setDirty("all", function() return "ui", old end)
    end
    dialog._lm_prev_frame = frame

    dialog.dialog_frame = frame
    dialog.layout = layout
    dialog[1] = BottomContainer:new{ dimen = Screen:getSize(), frame }
    return true
end

return CP
