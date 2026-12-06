--[[--
LibriMela 4 - KOReader's windows with LibriMela's look (D4.8).

1. Windows. KOReader's dialogs - ButtonDialog (lists of choices), ConfirmBox
   and MultiConfirmBox (confirmations), InfoMessage (messages), InputDialog
   (text), SpinWidget / DoubleSpinWidget / DateTimeWidget (numbers, times),
   RadioButtonWidget - are
   all a FrameContainer with KOReader's window radius and a black border,
   inside a MovableContainer. After KOReader builds one (init, or update for
   the pickers, which rebuild their frame there), this module only changes how
   that frame is painted: LibriMela's card radius, a grey border, light grey
   lines between buttons. Sizes, buttons, texts, callbacks, keyboard and
   moving the window stay KOReader's (nothing is added or rebuilt). The black
   line under a window title (TitleBar) becomes grey as well.
2. Icons. KOReader's generic icons shared by many windows (expand / collapse
   triangles of trees such as the table of contents, page arrows of lists,
   "close", the menu icon of title bars) are drawn with LibriMela's icons:
   IconWidget is given LibriMela's svg file instead of looking the name up.

Both only in the standalone interface with "Menu e finestre di KOReader
ridisegnati" on (setting menu_restyle, shared with touch_menu.lua). Any error
leaves KOReader's look (pcall). Hooks are class-level, installed once,
reversible (uninstall restores what is still ours).
]]

local logger = require("logger")

local DL = {}

-- KOReader icon name -> LibriMela icon (icons/lm-<name>.svg)
DL.ICONS = {
    ["control.expand"] = "chevron-right",
    ["control.collapse"] = "chevron-down",
    ["chevron.left"] = "chevron-left",
    ["chevron.right"] = "chevron-right",
    ["chevron.first"] = "chevron-first",
    ["chevron.last"] = "chevron-last",
    ["chevron.up"] = "chevron-up",
    ["close"] = "close",
    ["appbar.menu"] = "menu",
}

-- KOReader windows and the method after which their frame exists
DL.WINDOWS = {
    { "ui/widget/buttondialog", "init" },
    { "ui/widget/confirmbox", "init" },
    { "ui/widget/multiconfirmbox", "init" },
    { "ui/widget/infomessage", "init" },
    { "ui/widget/inputdialog", "init" },
    { "ui/widget/spinwidget", "update" },
    { "ui/widget/doublespinwidget", "update" },
    { "ui/widget/radiobuttonwidget", "update" },
    { "ui/widget/datetimewidget", "createLayout" },
}

DL.COLOR = { border = "#BDBDBD", line = "#D6D6D6" }
DL.RADIUS = 22 -- logical px, as UI.SIZE.radius_card

--------------------------------------------------------------------------
-- Pure helpers (tested)
--------------------------------------------------------------------------

function DL.enabled()
    local ok, TMR = pcall(require, "librimela/touch_menu")
    return ok and TMR.enabled() or false
end

--- LibriMela icon for a KOReader icon name, or nil.
function DL.icon(name) return type(name) == "string" and DL.ICONS[name] or nil end

--- Is this widget a window frame? (a FrameContainer with rounded corners and
-- a border: KOReader's windows use Size.radius.window; full-screen ones have
-- radius 0 and are left alone)
function DL.isFrame(w)
    return type(w) == "table" and type(w.radius) == "number" and w.radius > 0
        and type(w.bordersize) == "number" and w.bordersize > 0
        and type(w.paintTo) == "function"
end

--- The window frame: breadth-first from the window (or its movable), at most
-- `depth` levels down; nil if there is none.
function DL.findFrame(root, depth)
    depth = depth or 5
    local level, seen = { root }, {}
    for _ = 0, depth do
        local nextl = {}
        for _, w in ipairs(level) do
            if type(w) == "table" and not seen[w] then
                seen[w] = true
                if DL.isFrame(w) then return w end
                for _, c in ipairs(w) do nextl[#nextl + 1] = c end
            end
        end
        if #nextl == 0 then return nil end
        level = nextl
    end
    return nil
end

--- Thin lines (LineWidget: tables with a `style`) under `root` whose colour
-- is one of `colors`: given colour `new` (returns how many). Only lines at
-- most `max_thick` high or wide (separators, not bars).
function DL.recolorLines(root, colors, new, max_thick, depth)
    local n, seen = 0, {}
    local function match(c)
        for _, k in ipairs(colors) do if c == k then return true end end
        return false
    end
    local function walk(w, d)
        if type(w) ~= "table" or seen[w] or d > (depth or 20) then return end
        seen[w] = true
        if w.style ~= nil and match(w.background) and type(w.dimen) == "table"
                and ((w.dimen.h or 99) <= max_thick or (w.dimen.w or 99) <= max_thick) then
            w.background = new
            n = n + 1
        end
        for _, c in ipairs(w) do walk(c, d + 1) end
        -- ButtonTable keeps its rows in .container
        if type(w.container) == "table" then walk(w.container, d + 1) end
    end
    walk(root, 0)
    return n
end

--------------------------------------------------------------------------
-- Restyle (KOReader widgets, required when drawing)
--------------------------------------------------------------------------
local function req(name) return require(name) end
local function hex(c) return req("ffi/blitbuffer").colorFromString(c) end
local function px(v) return req("device").screen:scaleBySize(v) end

--- One window, after KOReader built it. Returns true if restyled.
function DL.restyleWindow(win)
    if type(win) ~= "table" then return false end
    local frame = DL.findFrame(win.movable or win, 5)
    if not frame then return false end
    local Blitbuffer = req("ffi/blitbuffer")
    frame.radius = px(DL.RADIUS)
    frame.color = hex(DL.COLOR.border)
    DL.recolorLines(frame, { Blitbuffer.COLOR_GRAY, Blitbuffer.COLOR_BLACK },
        hex(DL.COLOR.line), px(4))
    return true
end

--------------------------------------------------------------------------
-- Hooks
--------------------------------------------------------------------------
DL._hooks = nil

local function hook(Class, name, make)
    if not (type(Class) == "table" and type(Class[name]) == "function") then return false end
    local original = Class[name]
    local mine = make(original)
    Class[name] = mine
    table.insert(DL._hooks, { Class, name, original, mine })
    return true
end

--- Install once. `classes` (tests): { IconWidget = C, windows = { { C, method }, ... } }.
function DL.install(classes)
    if DL._hooks then return true end
    DL._hooks = {}
    if classes == nil then
        classes = { windows = {} }
        local ok, IW = pcall(require, "ui/widget/iconwidget")
        if ok and type(IW) == "table" then classes.IconWidget = IW end
        for _, w in ipairs(DL.WINDOWS) do
            local okW, C = pcall(require, w[1])
            if okW and type(C) == "table" then table.insert(classes.windows, { C, w[2] }) end
        end
    end
    hook(classes.IconWidget, "init", function(orig) return function(self, ...)
        if not (self.image or self.file) then
            local name = DL.icon(self.icon)
            if name and DL.enabled() then
                local ok, UI = pcall(require, "librimela/ui")
                if ok and UI.path then
                    self.file = UI.path .. "/icons/lm-" .. name .. ".svg"
                    self.alpha = true
                end
            end
        end
        return orig(self, ...)
    end end)
    for _, w in ipairs(classes.windows or {}) do
        hook(w[1], w[2], function(orig) return function(self, ...)
            local r = orig(self, ...)
            if DL.enabled() then
                local ok, err = pcall(DL.restyleWindow, self)
                if not ok then logger.warn("LibriMela windows: KOReader's look kept:", err) end
            end
            return r
        end end)
    end
    return true
end

function DL.uninstall()
    if not DL._hooks then return end
    for i = #DL._hooks, 1, -1 do
        local h = DL._hooks[i]
        if h[1][h[2]] == h[4] then h[1][h[2]] = h[3] end
    end
    DL._hooks = nil
end

function DL.installed() return DL._hooks ~= nil end

return DL
