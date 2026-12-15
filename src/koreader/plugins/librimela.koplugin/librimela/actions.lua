--[[--
LibriMela design system (D4.5) - action sheet: the context menu of LibriMela.

The ⋯ menu of the Libreria, the actions of a Tascabile item, «Altro» and the
menus of plugins that use the UI Integration API (librimela/integration/ui)
are the same sheet: a white card rising from the bottom (librimela/sheet) with
one row per action, long texts wrapped, disabled actions in grey.

    Actions.show{ title = "Dune", items = { { text, callback, enabled, icon }, ... },
                  on_close = fn }

`icon` (optional, D5): name of a LibriMela svg (icons/lm-<name>.svg), drawn on
the left like the rows of «Spegni, riavvia» and of the «Altro» screen.
`checked = true` (UI API 1.5): the current choice, with LibriMela's check on the left.
]]
local Tok = require("librimela/tokens")

local Actions = {}

Actions.ROW_H = 52      -- logical px, as UI.row
Actions.TITLE_MAX = 34  -- longer titles go in the card, wrapped

--- Valid rows only: a non-empty `text`; `enabled = false` keeps the row greyed.
function Actions.rows(items)
    local out = {}
    for _, it in ipairs(type(items) == "table" and items or {}) do
        if type(it) == "table" and type(it.text) == "string" and it.text ~= "" then
            table.insert(out, {
                text = it.text,
                enabled = it.enabled ~= false and (it.callback == nil or type(it.callback) == "function"),
                callback = type(it.callback) == "function" and it.callback or nil,
                icon = type(it.icon) == "string" and it.icon ~= "" and it.icon
                    or (it.checked == true and "check" or nil),
                checked = it.checked == true,
            })
        end
    end
    return out
end

--- Short title in the sheet's title row; a long one goes wrapped in the card.
function Actions.splitTitle(title)
    if type(title) ~= "string" or title == "" then return "", nil end
    local n = 0
    for _ in title:gmatch("[%z\1-\127\194-\244][\128-\191]*") do n = n + 1 end
    if n <= Actions.TITLE_MAX then return title, nil end
    return "", title
end

--- Row height: 52 logical px, less when many rows must fit in ~80% of the
-- screen (never under 44, the smallest comfortable tap target; 34 until S-11).
function Actions.rowHeight(n, screen_h, px)
    local full = px(Actions.ROW_H)
    if not n or n < 1 then return full end
    local fit = math.floor((screen_h * 0.8 - px(120)) / n)
    return math.max(px(44), math.min(full, fit))
end

function Actions.show(o)
    local Blitbuffer = require("ffi/blitbuffer")
    local FrameContainer = require("ui/widget/container/framecontainer")
    local Geom = require("ui/geometry")
    local LeftContainer = require("ui/widget/container/leftcontainer")
    local TextBoxWidget = require("ui/widget/textboxwidget")
    local UIManager = require("ui/uimanager")
    local VerticalGroup = require("ui/widget/verticalgroup")
    local VerticalSpan = require("ui/widget/verticalspan")
    local Sheet = require("librimela/sheet")
    local UI = require("librimela/ui")

    local rows = Actions.rows(o.items)
    local short, long = Actions.splitTitle(o.title)
    local sheet
    sheet = Sheet:new{
        title = short,
        on_close = o.on_close,
        build = function(s, w)
            local pad = UI.px(16)
            local vg = VerticalGroup:new{ align = "left" }
            if long then
                table.insert(vg, TextBoxWidget:new{ text = long, face = UI.face(17), bold = true, width = w })
                table.insert(vg, VerticalSpan:new{ width = UI.px(10) })
            end
            local list = {}
            local row_h = Actions.rowHeight(#rows, require("device").screen:getHeight(), UI.px)
            local any_icon = false
            for _, r in ipairs(rows) do if r.icon then any_icon = true end end
            local icon_w = any_icon and UI.px(44) or 0
            for i, r in ipairs(rows) do
                local label = TextBoxWidget:new{
                    text = r.text, face = UI.face(17), width = math.max(UI.px(40), w - 2 * pad - icon_w),
                    fgcolor = not r.enabled and Blitbuffer.colorFromString(Tok.COLOR.disabled) or nil,
                }
                local h = math.max(row_h, label:getSize().h + UI.px(8))
                local content = label
                if any_icon then
                    local CenterContainer = require("ui/widget/container/centercontainer")
                    local HorizontalGroup = require("ui/widget/horizontalgroup")
                    content = HorizontalGroup:new{ align = "center",
                        CenterContainer:new{ dimen = Geom:new{ w = icon_w - UI.px(14), h = h },
                            r.icon and UI.icon(r.icon, 24) or require("ui/widget/verticalspan"):new{ width = 0 } },
                        require("ui/widget/horizontalspan"):new{ width = UI.px(14) },
                        label }
                end
                local cell = FrameContainer:new{ padding = 0, padding_left = pad, padding_right = pad, margin = 0, bordersize = 0,
                    LeftContainer:new{ dimen = Geom:new{ w = w - 2 * pad, h = h }, content } }
                if r.enabled then
                    cell = UI.Tap:new{ name = "action:" .. i, callback = function()
                        UIManager:close(s)
                        if o.on_close then o.on_close() end
                        if r.callback then r.callback() end
                    end, cell }
                end
                table.insert(list, cell)
            end
            if #list > 0 then table.insert(vg, UI.group{ width = w, rows = list, no_top = not long }) end
            return vg
        end,
    }
    UIManager:show(sheet)
    return sheet
end

return Actions
