-- Test provider for the Content API 1.1 (4.3.0): NOT part of the LibriMela package. Copy this folder
-- into the isolated test profile only (~/koreader-dev/lm-inst/koreader/plugins); it adds three fake
-- series «Prova …» to the Libreria with declared actions (preferiti, scarica asincrono, segna letto,
-- togli dalla libreria con conferma, un'azione che fallisce). Remove it afterwards.
local UIManager = require("ui/uimanager")
local WidgetContainer = require("ui/widget/container/widgetcontainer")
local P = WidgetContainer:extend{ name = "lmcontent", is_doc_only = false }

local now = os.time()
local items = {
    { key = "p1", title = "Prova Uno", kind = "manga", authors = "Autore Prova", caption = "Cap. 12 di 40",
      status = "reading", progress = 0.3, storage = "downloaded", source = "Sorgente A", recent_time = now - 60 },
    { key = "p2", title = "Prova Due", kind = "comic", caption = "Finito", status = "finished", progress = 1,
      storage = "cache", source = "Sorgente B", recent_time = now - 3600 },
    { key = "p3", title = "Prova Tre", kind = "manga", caption = "Mai aperto", status = "unread",
      storage = "online", source = "Sorgente A", added_time = now - 120 },
}
local function find(key) for i, it in ipairs(items) do if it.key == key then return it, i end end end

local provider
provider = {
    id = "lmprova", label = "Prova",
    capabilities = { "resume", "mark_read", "mark_unread", "favorite", "unfavorite", "download", "library_remove" },
    items = function() local out = {} for _, it in ipairs(items) do out[#out + 1] = it end return out end,
    open = function(key) UIManager:show(require("ui/widget/infomessage"):new{ text = "Apro " .. key, timeout = 2 }) end,
    item_actions = function(key)
        local it = find(key)
        if not it then return {} end
        return {
            { id = "resume", text = "Riprendi · " .. (it.caption or "") },
            { id = it.status == "finished" and "mark_unread" or "mark_read" },
            { id = it.favorite and "unfavorite" or "favorite" },
            { id = "download", enabled = it.storage == "online" },
            { id = "x_fail", text = "Azione che fallisce" },
            { id = "library_remove", confirm = { text = "Togliere «" .. it.title .. "» dalla libreria di prova?" } },
        }
    end,
    run = function(key, id, ctx, done)
        local it, i = find(key)
        if not it then return { ok = false, error = "voce sparita" } end
        if id == "resume" then provider.open(key) return { ok = true } end
        if id == "mark_read" then it.status = "finished" it.progress = 1 return { ok = true, changed = true } end
        if id == "mark_unread" then it.status = "unread" it.progress = nil return { ok = true, changed = true } end
        if id == "favorite" then it.favorite = true return { ok = true, changed = true, message = "Aggiunto ai preferiti" } end
        if id == "unfavorite" then it.favorite = nil return { ok = true, changed = true, message = "Tolto dai preferiti" } end
        if id == "download" then
            UIManager:scheduleIn(1.5, function()
                it.storage = "downloaded"
                done({ ok = true, changed = true, message = "Scaricato: " .. it.title })
            end)
            return nil
        end
        if id == "x_fail" then error("errore di prova") end
        if id == "library_remove" then table.remove(items, i) return { ok = true, changed = true } end
    end,
}

function P:init()
    local reg = package.loaded["librimela/content/registry"]
    if type(reg) == "table" and reg.API_VERSION == 1 then reg.register(provider) end
end

return P
