--[[
LibriMela - class hooks on KOReader's widgets: one helper for dialogs, touch_menu and
annotations (reader_tab keeps its own table by class, with the same rules).

Rules (skill koreader-development, «Hook su metodi di KOReader»): a missing class or method
installs nothing; every hook is recorded with its original; uninstalling puts the
original back only where the slot still holds our wrapper, so a plugin that wrapped on
top of us is not broken.
--]]
local H = {}

--- Wrap Class[name] with make(original) and record { Class, name, original, ours } in
-- `list`. false (nothing changed) when the class or the method is missing.
function H.hook(list, Class, name, make)
    if not (type(Class) == "table" and type(Class[name]) == "function") then return false end
    local original = Class[name]
    local mine = make(original)
    Class[name] = mine
    table.insert(list, { Class, name, original, mine })
    return true
end

--- Undo the hooks of `list`, newest first, each only if nobody wrapped on top of ours.
function H.unhook(list)
    if not list then return end
    for i = #list, 1, -1 do
        local h = list[i]
        if h[1][h[2]] == h[4] then h[1][h[2]] = h[3] end
    end
end

return H
