--[[
Apple Books Experience - sleep screen with the cover of the book being read.

Pure KOReader settings (frontend/ui/screensaver.lua, read again by
Screensaver:setup() at every suspend, so no restart is needed):
  screensaver_type           "cover"  = cover of the last opened book
  screensaver_show_message   false    = no "Sleeping"/"A riposo" box
  screensaver_img_background "black"  = fill around the cover
  screensaver_stretch_images false    = keep the cover proportions
The previous values are saved first (abx/backup group "screensaver").
Per-book exclusion stays native: book menu > "Exclude from sleep screen".
--]]
local Backup = require("abx/backup")
local Notification = require("ui/widget/notification")
local UIManager = require("ui/uimanager")

local Sleep = {}

function Sleep.isCover()
    return G_reader_settings:readSetting("screensaver_type") == "cover"
        and not G_reader_settings:isTrue("screensaver_show_message")
end

function Sleep.applyCover(background)
    Backup.snapshotGlobal("screensaver")
    G_reader_settings:saveSetting("screensaver_type", "cover")
    G_reader_settings:makeFalse("screensaver_show_message")
    G_reader_settings:saveSetting("screensaver_img_background", background or "black")
    G_reader_settings:makeFalse("screensaver_stretch_images")
    G_reader_settings:flush()
    UIManager:show(Notification:new{ text = "Salvaschermo: copertina del libro, senza scritta." })
end

function Sleep.restore()
    if Backup.restoreGlobal("screensaver") then
        UIManager:show(Notification:new{ text = "Salvaschermo precedente ripristinato." })
    else
        UIManager:show(Notification:new{ text = "Nessun backup del salvaschermo." })
    end
end

return Sleep
