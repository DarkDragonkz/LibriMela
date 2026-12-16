--[[
LibriMela — Italian for a closed list of KOReader strings that its catalogue
(l10n/it_IT/koreader.po) leaves in English (LM-056-T2, LM-094, LM-106; from
4.10.5 also the menus, messages and network errors found missing in the catalogue).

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
    -- 4.10.5: exporter.koplugin (Strumenti › Esporta evidenziazioni)
    ["Export highlights and notes"] = "Esporta evidenziazioni e note",
    ["Export from current book"] = "Esporta dal libro corrente",
    ["Export from all books in history"] = "Esporta da tutti i libri della cronologia",
    ["Share from current book"] = "Condividi dal libro corrente",
    ["Show messages"] = "Mostra i messaggi",
    ["Export to %1"] = "Esporta in %1",
    ["Delete local export file after uploading"] = "Elimina il file esportato dopo il caricamento",
    ["Could not upload export file"] = "Impossibile caricare il file esportato",
    ["Successfully uploaded export file"] = "File esportato caricato",
    ["Overwrite export file"] = "Sovrascrivi il file esportato",
    ["Use Kindle export file name"] = "Usa il nome del file di esportazione del Kindle",
    -- 4.10.5: readtimer.koplugin (Timer di lettura)
    ["Snooze time"] = "Tempo di rinvio",
    ["Snooze time: %1"] = "Tempo di rinvio: %1",
    ["Extra minutes added when tapping the snooze button on the timer expiry dialog."] = "Minuti aggiunti quando si tocca il pulsante di rinvio alla fine del timer.",
    -- 4.10.5: movetoarchive, qrclipboard, statistics, vocabbuilder
    ["copied to:"] = "copiato in:",
    ["moved to:"] = "spostato in:",
    ["Generate QR code from clipboard"] = "Genera un codice QR dagli appunti",
    ["Clipboard is empty"] = "Gli appunti sono vuoti",
    ["Statistics database is busy"] = "Il database delle statistiche è occupato",
    ["Vocabulary builder database is busy"] = "Il database del vocabolario è occupato",
    ["Accept new words"] = "Accetta nuove parole",
    -- 4.10.5: lettore: evidenziazioni, segnalibri, indice, ricerca, numeri di pagina
    ["Merge highlights"] = "Unisci evidenziazioni",
    ["Invert highlight color in night mode"] = "Inverti il colore dell'evidenziazione in modalità notte",
    ["Incorrect color code"] = "Codice colore non valido",
    ["Prompt to add note to page bookmark"] = "Chiedi di aggiungere una nota al segnalibro di pagina",
    ["Save full chapter titles in annotations"] = "Salva i titoli completi dei capitoli nelle annotazioni",
    ["Include all chapters in regular flow"] = "Includi tutti i capitoli nel flusso normale",
    ["Include chapter in hidden flow"] = "Includi il capitolo nel flusso nascosto",
    ["Include chapter in regular flow"] = "Includi il capitolo nel flusso normale",
    ["As typed"] = "Come scritto",
    ["Legacy search"] = "Ricerca classica",
    ["Stable pages"] = "Pagine stabili",
    ["Stable pages: %1"] = "Pagine stabili: %1",
    ["Custom page numbers"] = "Numeri di pagina personalizzati",
    ["Clear custom page numbers"] = "Cancella i numeri di pagina personalizzati",
    ["Add multiple chapter start page numbers"] = "Aggiungi i numeri di pagina di inizio di più capitoli",
    ["About custom page numbers"] = "Informazioni sui numeri di pagina personalizzati",
    ["Dynamic filler 1"] = "Riempimento dinamico 1",
    ["Dynamic filler 2"] = "Riempimento dinamico 2",
    -- 4.10.5: file manager e cronologia
    ["Copy here"] = "Copia qui",
    ["Move here"] = "Sposta qui",
    ["Cannot open previous document"] = "Impossibile aprire il documento precedente",
    ["File does not exist"] = "Il file non esiste",
    ["Show filename in Open previous menu items"] = "Mostra il nome del file nelle voci «Apri precedente»",
    ["most recent document"] = "documento più recente",
    ["Open and search all results"] = "Apri e cerca tutti i risultati",
    ["Open and search forward"] = "Apri e cerca in avanti",
    ["Open at first search result"] = "Apri al primo risultato della ricerca",
    ["Use patterns"] = "Usa i modelli",
    ["Incorrect pattern"] = "Modello non valido",
    ["Choose download directory"] = "Scegli la cartella dei download",
    ["Crop cover to fit screen"] = "Ritaglia la copertina per riempire lo schermo",
    ["Workarounds"] = "Soluzioni alternative",
    ["Action name"] = "Nome dell'azione",
    ["%1 (unavailable)"] = "%1 (non disponibile)",
    ["all selected conditions"] = "tutte le condizioni selezionate",
    -- 4.10.5: rete (Tascabile, aggiornamenti, Wallabag), sistema
    ["Connection closed by the server."] = "Connessione chiusa dal server.",
    ["Connection timed out: no response within %1 seconds."] = "Connessione scaduta: nessuna risposta entro %1 secondi.",
    ["Connection timed out: no response."] = "Connessione scaduta: nessuna risposta.",
    ["Secure connection timed out: could not send data within %1 seconds."] = "Connessione sicura scaduta: impossibile inviare i dati entro %1 secondi.",
    ["Secure connection timed out: could not send data."] = "Connessione sicura scaduta: impossibile inviare i dati.",
    ["Secure connection timed out: no data received within %1 seconds."] = "Connessione sicura scaduta: nessun dato ricevuto entro %1 secondi.",
    ["Secure connection timed out: no data received."] = "Connessione sicura scaduta: nessun dato ricevuto.",
    ["Transfer aborted: took longer than %1 seconds."] = "Trasferimento interrotto: ha richiesto più di %1 secondi.",
    ["Transfer aborted: took too long."] = "Trasferimento interrotto: ha richiesto troppo tempo.",
    ["Server URL:"] = "URL del server:",
    ["Username and password"] = "Nome utente e password",
    ["Client ID and secret"] = "ID client e chiave segreta",
    ["The server URL should start with http:// or https://."] = "L'URL del server deve iniziare con http:// o https://.",
    ["Abort?"] = "Interrompere?",
    ["Analyzing local install…"] = "Analisi dell'installazione locale…",
    ["Development (nightly build)"] = "Sviluppo (versione notturna)",
    ["Downloading update…"] = "Download dell'aggiornamento…",
    ["Need to fetch %1 out of %2 files (%3), proceed?"] = "Bisogna scaricare %1 file su %2 (%3). Procedere?",
    ["The device could not suspend. Reboot to restore sleep."] = "Il dispositivo non è riuscito a sospendersi. Riavvia per ripristinare la sospensione.",
    ["Screenshot failed:"] = "Screenshot non riuscito:",
    ["Failed to render this content."] = "Impossibile mostrare questo contenuto.",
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

--- 4.14.4 (screen tour on the Kindle copy, 16/12/2026): the Kindle had the language
-- "it", which KOReader has no catalogue for (only l10n/it_IT): `changeLang("it")` at
-- start emptied the Italian loaded from LANG, so all of KOReader's menus, settings, file
-- manager and lists were in English. A bare code ("it") with no catalogue of its own and
-- exactly one regional one ("it_IT") becomes that one: saved for the next start and loaded
-- now. `exists(path)` and `settings` can be given by tests. Returns the new code or nil.
function L.fixLanguage(GetText, settings, exists)
    if GetText == nil then
        local ok, G = pcall(require, "gettext")
        GetText = ok and G or nil
    end
    settings = settings or rawget(_G, "G_reader_settings")
    if type(GetText) ~= "table" or not settings then return nil end
    local lang = settings:readSetting("language")
    if type(lang) ~= "string" or not lang:match("^%a%a%a?$") then return nil end
    -- 4.14.8 (review of the 4.14.6 code, 2): English needs no catalogue; «en» is not
    -- turned into British English (en_GB) for good
    if lang == "en" then return nil end
    local dir = GetText.dirname or "l10n"
    local domain = GetText.textdomain or "koreader"
    if not exists then
        local okl, lfs = pcall(require, "libs/libkoreader-lfs")
        if not okl then return nil end
        exists = function(p) return lfs.attributes(p, "mode") ~= nil end
        exists = { file = exists, list = function(d)
            local out = {}
            pcall(function() for e in lfs.dir(d) do out[#out + 1] = e end end)
            return out
        end }
    end
    if exists.file(dir .. "/" .. lang .. "/" .. domain .. ".mo") then return nil end
    local found
    for _, e in ipairs(exists.list(dir)) do
        if e:sub(1, #lang + 1) == lang .. "_" and exists.file(dir .. "/" .. e .. "/" .. domain .. ".mo") then
            if found then return nil end -- "pt": pt_BR or pt_PT, not ours to choose
            found = e
        end
    end
    if not found then return nil end
    settings:saveSetting("language", found)
    if type(settings.flush) == "function" then pcall(settings.flush, settings) end
    pcall(function() require("logger").info("LibriMela: KOReader language", lang, "->", found) end)
    if type(GetText.changeLang) == "function" then pcall(GetText.changeLang, found) end
    return found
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
