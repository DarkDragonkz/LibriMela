--[[
LibriMela - the one table of colours, lengths and type sizes (D98, 15/12/2026).

The style is Mela with the «giornale» details the user chose on the mockups:
serif titles over a heavy black rule, small capital labels with an orange
square, big numbers, darker greys for lines and borders (the light ones vanished
on the Colorsoft, photo of 08/12/2026). Every other table of the plugin
(UI.COLOR, W.C, TMR.COLOR, DL.COLOR, API.COLORS…) is built from this one:
change a value here, not there.

Greys are on KOReader's 16-level scale (multiples of 0x11). The orange accent is
painted only with colour rendering on (UI.accent()); in grey mode it is ink.
Lengths are logical px (Screen:scaleBySize); font sizes are the sizes
Font:getFace takes.
--]]
local T = {}

T.COLOR = {
    ink = "#000000",          -- text, heavy rules, the black capsule button
    text2 = "#444444",        -- secondary text, captions, labels
    text3 = "#666666",        -- tertiary text, chevrons, disabled labels
    surface = "#FFFFFF",      -- page and white cards (grouped lists, sheets)
    fill = "#EEEEEE",         -- grey cards, round buttons, pills, fields
    border = "#888888",       -- frames of cards, dialogs, capsules, covers
    rule = "#999999",         -- thin separators between rows
    track = "#CCCCCC",        -- empty part of progress bars
    placeholder = "#DDDDDD",  -- cover without image
    disabled = "#999999",
    -- 4.17.0 (X-3, UX interview): towards brick (was #E8590C, pale on the Colorsoft)
    accent = "#C2410C",       -- orange (colour rendering only)
    danger = "#B3261E",       -- destructive action label («Ripristina tema»)
    on_accent = "#FFFFFF",
}

T.LENGTH = {
    margin = 28,          -- side margin of the screens
    status_h = 36,        -- status bar (time, Wi-Fi, battery) with its top space
    nav_h = 76,           -- bottom tab bar
    nav_rule = 2,         -- black line on top of the tab bar
    rule = 1,             -- thin separator
    rule_row = 2,         -- line under a list row in the «giornale» lists
    rule_heavy = 3,       -- black line under a large title
    -- 4.16.0 (L-1, UX interview 18/12/2026): a lower head on every screen with a large
    -- title (was a row of 50, 8 above the rule, 72 in all, title 42)
    head_row = 32,        -- row of the serif title (taller only when its right part is)
    head_gap = 6,         -- between the title row and the heavy rule
    head_h = 49,          -- the whole head, the room under the rule included
    head_button = 30,     -- round buttons in a head (they fit the row)
    accent_bar = 3,       -- orange line (progress of a row, active tab)
    mark = 9,             -- orange square before a section label
    radius_card = 18,
    radius_sheet = 22,
    radius_button = 22,   -- capsule buttons (44 high)
    radius_control = 12,  -- fields, notifications, small buttons
    radius_cover = 0,     -- covers are square-cornered, as printed books
    gap = 10,
    row_h = 52,
    button_h = 44,
    track_h = 5,          -- progress bar of a card
}

--- 4.17.0 (X-3): the orange marks are thicker where they are orange (the Kaleido filter
-- washes out thin ones); in black and white the lengths above stay. Read by UI.len.
T.COLOR_LENGTH = { accent_bar = 5, mark = 12, track_h = 7 }

T.FONT_SIZE = {
    title_large = 26,  -- «Home», «Libreria», … (serif; 42 until 4.15, L-1)
    title = 28,        -- book title in the big card (serif)
    tab = 22,          -- shelf / segment tabs (serif)
    heading = 20,
    number = 30,       -- big numbers (percent of a card)
    stat = 22,         -- big numbers (Statistiche)
    head_stat = 17,    -- numbers at the right of a head (Home: minutes, streak; L-1)
    head_label = 10,   -- capital labels beside them («OGGI»)
    body = 16,
    caption = 14,
    small = 13,
    label = 12,        -- capital labels («CONTINUA A LEGGERE»)
    label_small = 11,  -- capital labels under a number («OGGI»)
    nav = 13,
}

--- Pure: a copy of T.COLOR (callers may add their own keys to it).
function T.colors()
    local out = {}
    for k, v in pairs(T.COLOR) do out[k] = v end
    return out
end

return T
