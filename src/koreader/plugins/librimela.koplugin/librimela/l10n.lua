--[[
LibriMela — Italian for a closed list of KOReader strings that its catalogue
(l10n/it_IT/koreader.po) leaves in English (LM-056-T2, LM-094, LM-106).

Only fills gaps: an entry is added to KOReader's gettext table when the language is
Italian and KOReader has no translation of its own, so a newer KOReader with its own
translation wins. Nothing is written to disk; KOReader's files are not touched.
uninstall() takes back only the entries added here. KOReader builds its menus when
they are first shown, after the plugins are loaded, so they pick these up.
]]

local L = {}

-- msgid (as in KOReader's source) -> Italian, in the words of KOReader's own catalogue
-- («Elementi per pagina», «Dimensione carattere», «Puntini guida»…)
L.IT = {
    ["Ignore leading articles"] = "Ignora gli articoli iniziali",       -- filemanagermenu
    ["Info lists items per page: %1"] = "Elementi lista di info per pagina: %1",
    ["Entries per page"] = "Voci per pagina",                            -- readertoc
    ["Entries per page: %1"] = "Voci per pagina: %1",
    ["Entry font size"] = "Dimensione carattere delle voci",
    ["Entry font size: %1"] = "Dimensione carattere delle voci: %1",
    ["Show dot leaders"] = "Mostra i puntini guida",
    ["Show full ToC"] = "Mostra l'indice completo",
    ["Whole words"] = "Parole intere",                                   -- readersearch
}

L._added = nil -- { tr = translation table, keys = { msgid, ... } }

--- "it" for "it_IT", "it", "it_IT.UTF-8"; nil otherwise.
function L.lang(GetText)
    local cur = type(GetText) == "table" and GetText.current_lang
    return type(cur) == "string" and cur:match("^(%a%a)") or nil
end

--- Adds the missing Italian entries. Returns how many were added (0 when the
-- language is not Italian, or when already installed for this table).
function L.install(GetText)
    if GetText == nil then
        local ok, G = pcall(require, "gettext")
        GetText = ok and G or nil
    end
    if L.lang(GetText) ~= "it" then return 0 end
    local tr = GetText.translation
    if type(tr) ~= "table" then return 0 end
    if L._added and L._added.tr == tr then return 0 end
    local keys = {}
    for msgid, text in pairs(L.IT) do
        if tr[msgid] == nil then
            tr[msgid] = text
            table.insert(keys, msgid)
        end
    end
    L._added = { tr = tr, keys = keys }
    return #keys
end

--- Takes back the entries added by install (only if still ours).
function L.uninstall()
    local a = L._added
    if not a then return 0 end
    local n = 0
    for _, msgid in ipairs(a.keys) do
        if a.tr[msgid] == L.IT[msgid] then a.tr[msgid] = nil; n = n + 1 end
    end
    L._added = nil
    return n
end

return L
