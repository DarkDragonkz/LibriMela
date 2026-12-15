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

--- A paintTo that draws ours and, at the first error, KOReader's from then on (review of
-- the 4.12.0 code: an error while painting would stop KOReader each time the widget is
-- shown). mine / native = function(self, bb, x, y); `what` names it in the warning.
function H.guardPaint(mine, native, what)
    return function(self, ...)
        if not rawget(self, "_lm_paint_broken") then
            local ok, err = pcall(mine, self, ...)
            if ok then return end
            rawset(self, "_lm_paint_broken", true)
            local okl, logger = pcall(require, "logger")
            if okl and type(logger) == "table" and logger.warn then
                logger.warn("LibriMela " .. tostring(what) .. ": KOReader's look kept:", err)
            end
        end
        return native(self, ...)
    end
end

return H
