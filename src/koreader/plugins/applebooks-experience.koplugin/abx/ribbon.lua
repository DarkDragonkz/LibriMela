--[[
Apple Books Experience - ribbon bookmark.

KOReader marks bookmarked pages with a triangular "dog-ear" (ReaderDogear,
owned by ReaderView as view.dogear). Its setupDogear() builds an IconWidget
named "dogear.alpha" inside view.dogear.vgroup = { top_pad, icon }.
We wrap setupDogear() on THIS instance only and swap the icon for our own
SVG ribbon (icons/ribbon.svg in this plugin): no KOReader file is replaced,
and switching the option off brings the dog-ear back at the next book.
IconWidget with `file` set behaves as a plain ImageWidget (iconwidget.lua),
which renders SVG files (imagewidget.lua) and keeps the original colours in
night mode (ImageWidget.original_in_nightmode defaults to true).
--]]
local Settings = require("abx/settings")
local util = require("util")

local Ribbon = {}

function Ribbon.install(plugin)
    local dg = plugin.ui.view and plugin.ui.view.dogear
    if not (dg and dg.setupDogear) or rawget(dg, "_abx_ribbon") then return end
    local file = plugin.path .. "/icons/ribbon.svg"
    if not util.fileExists(file) then return end
    local IconWidget = require("ui/widget/iconwidget")

    local function swap(this)
        if not Settings.feature("ribbon") then return end
        if not (this.vgroup and this.icon and this.dogear_size) then return end
        if this.icon._abx_ribbon then return end
        local icon = IconWidget:new{
            file = file,
            width = this.dogear_size,
            height = this.dogear_size,
            alpha = true,
        }
        icon._abx_ribbon = true
        for i, w in ipairs(this.vgroup) do
            if w == this.icon then this.vgroup[i] = icon end
        end
        this.icon:free()
        this.icon = icon
        if this.vgroup.resetLayout then this.vgroup:resetLayout() end
    end

    local cls_setup = dg.setupDogear
    dg.setupDogear = function(this, ...)
        local r = cls_setup(this, ...)
        swap(this)
        return r
    end
    dg._abx_ribbon = true
    swap(dg)
end

return Ribbon
