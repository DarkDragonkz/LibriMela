--[[
LibriMela - what main.lua and the parts of its class (librimela/plugin/) share.
--]]
local Notification = require("ui/widget/notification")
local UIManager = require("ui/uimanager")

local M = {}

--- Module proxy: the real module is required on the first field access.
function M.lazy(name)
    return setmetatable({}, { __index = function(_, k) return require(name)[k] end })
end

function M.notify(text) UIManager:show(Notification:new{ text = text }) end
function M.nextBook() M.notify("Valido dal prossimo libro aperto.") end

return M
