--[[
LibriMela - a part of the plugin class (main.lua): its menu in KOReader's menus.
  reader:  Indice · Temi e impostazioni (Aa) · Configurazione consigliata
           Tema · Tipografia · Barra di stato e intestazione · Evidenziazioni
           Fumetti e manga · Schermo · Salvaschermo e libreria · Accortezze · Avanzate
  library: Tema · Fumetti e manga · Schermo · Salvaschermo e libreria · Accortezze · Avanzate
--]]
local Device = require("device")
local Event = require("ui/event")
local InfoMessage = require("ui/widget/infomessage")
local UIManager = require("ui/uimanager")
local logger = require("logger")
local Settings = require("librimela/settings")
local Themes = require("librimela/themes")
local common = require("librimela/plugin/common")
local lazy = common.lazy
local Backup = lazy("librimela/backup")
local Comics = lazy("librimela/comics")
local Extras = lazy("librimela/extras")
local ColorFix = lazy("librimela/colorfix")
local Footer = lazy("librimela/footer")
local Header = lazy("librimela/header")
local HL = lazy("librimela/highlights")
local Library = lazy("librimela/library")
local Sleep = lazy("librimela/sleepscreen")
local Typo = lazy("librimela/typography")
local notify = common.notify
local nextBook = common.nextBook

--- Adds the methods to the plugin class.
return function(LibriMela)
    local VERSION = LibriMela.version

    function LibriMela:addToMainMenu(menu_items)
        menu_items.librimela = {
            text = "LibriMela",
            librimela_settings = true, -- L-5: found by Nav.openLibriMelaSettings
            -- fallback placement if the menu order could not be extended
            sorting_hint = self.ui.document and "typeset" or "setting",
            sub_item_table_func = function() return self:buildMenu() end,
        }
    end

    local function featureToggle(label, key, after, help)
        return {
            text = label,
            help_text = help,
            checked_func = function() return Settings.isOn(key) end,
            callback = function()
                Settings.toggle(key)
                Settings.flush()
                if after then after() end
            end,
        }
    end

    function LibriMela:themeMenu()
        local items = {}
        for _, t in ipairs(Themes.LIST) do
            table.insert(items, {
                text_func = function() return t.name .. (Themes.isCustomized(t.id) and "  *" or "") end,
                radio = true,
                checked_func = function() return Themes.currentId() == t.id end,
                callback = function() Themes.select(self, t.id) end,
                separator = (t.id == "focalizzato"),
            })
        end
        local Screen = Device.screen
        table.insert(items, {
            text = "Aspetto: notte (☾)",
            checked_func = function() return Screen.night_mode and true or false end,
            callback = function() Themes.setAppearance(self, not Screen.night_mode) end,
            help_text = "Ogni tema ha un aspetto di giorno e uno di notte, come su iPhone. Di notte anche menu e finestre diventano scuri.",
        })
        table.insert(items, {
            text = "Personalizza tema…",
            enabled_func = function() return Themes.isCre(self.ui) end,
            callback = function()
                require("librimela/ui").path = self.path
                local Personalize = require("librimela/personalize")
                UIManager:show(Personalize:new{ plugin = self, theme_id = Themes.currentId() })
            end,
            separator = true,
        })
        local levels = {}
        for i = 1, 5 do
            table.insert(levels, {
                text = ({ "1 · appena calda", "2 · leggera", "3 · consigliata", "4 · calda", "5 · molto calda" })[i]
                    .. "  (calore " .. Themes.WARMTH_LEVELS[i] .. ")",
                radio = true,
                checked_func = function() return (tonumber(Settings.read("sepia_level")) or 3) == i end,
                callback = function() Themes.setSepiaLevel(self, i) end,
            })
        end
        table.insert(levels, {
            text = "Rilassante regola la luce calda",
            checked_func = function() return Settings.isOn("sepia_warm_light") end,
            callback = function() Themes.setWarmLight(not Settings.isOn("sepia_warm_light")) end,
            help_text = "Su Kindle Colorsoft una pagina colorata lampeggia a ogni cambio pagina: Rilassante tiene la pagina bianca e usa la luce frontale calda. Scegliendo un altro tema, o spegnendo questa opzione, torna il calore che avevi prima.",
            separator = true,
        })
        table.insert(items, { text = "Calore di Rilassante (luce frontale)", sub_item_table = levels })
        local function scope(label, value)
            return {
                text = label,
                radio = true,
                checked_func = function() return (Settings.read("text_color_scope") == "all") == (value == "all") end,
                callback = function() Settings.save("text_color_scope", value); Settings.flush(); Themes.refresh(self.ui) end,
            }
        end
        table.insert(items, {
            text = "Colore del testo",
            sub_item_table = {
                scope("Solo testo principale (rispetta i colori del libro)", "body"),
                scope("Ovunque (come Apple Books)", "all"),
            },
        })
        return items
    end

    function LibriMela:typographyMenu()
        local blocks = {}
        for _, b in ipairs(Typo.BLOCKS) do
            table.insert(blocks, featureToggle(b.name, b.key, function()
                if self.ui.styletweak then self.ui.styletweak:updateCssText(true) end
            end))
        end
        return {
            { text = "Profili tipografici…", callback = function() self:showProfiles() end },
            { text = "Blocchi CSS editoriali", sub_item_table = blocks },
            { text = "Sillabazione italiana per questo libro", callback = function() Typo.setItalianHyphenation(self) end },
        }
    end

    function LibriMela:barsMenu()
        return {
            { text = "Attiva barra di stato «LibriMela»", callback = function() Footer.applyPreset(self) end },
            {
                text = "Stile: pagine alla fine del capitolo · X di Y",
                radio = true,
                checked_func = function() return Footer.style() == "full" end,
                callback = function() Settings.save("footer_style", "full"); Settings.flush(); self:refreshFooter() end,
            },
            {
                text = "Stile iOS: solo il numero di pagina",
                radio = true,
                checked_func = function() return Footer.style() == "page" end,
                callback = function() Settings.save("footer_style", "page"); Settings.flush(); self:refreshFooter() end,
                help_text = "Come Apple Books a controlli nascosti: in basso solo il numero di pagina. Le pagine rimanenti nel capitolo e «X di Y» compaiono con un tocco al centro. È lo stile predefinito se il tocco al centro è attivo.",
                separator = true,
            },
            featureToggle("Mostra pagine alla fine del capitolo", "footer_show_time", function() self:refreshFooter() end),
            featureToggle("Mostra «pagina X di Y»", "footer_show_page", function() self:refreshFooter() end),
            { text = "Ripristina barra di stato precedente", callback = function() Footer.restorePreset(self) end, separator = true },
            featureToggle("Intestazione in alto (come Apple Books)", "feature_header", function()
                Header.ensureRoom(self, true)
                self:repaint()
            end),
            self:headerModeItem("Titolo del libro · Capitolo", "book_chapter"),
            self:headerModeItem("Solo titolo del libro", "book"),
            self:headerModeItem("Solo capitolo", "chapter"),
            featureToggle("Nascondi sulla prima pagina del capitolo", "header_hide_chapter_start", function() self:repaint() end),
        }
    end

    function LibriMela:highlightsMenu()
        return {
            { text = "Colori ottimizzati E-Ink (Colorsoft)", callback = function() HL.applyPalette("eink") end },
            { text = "Colori fedeli ad Apple Books (tenui)", callback = function() HL.applyPalette("apple") end },
            { text = "Ripristina colori originali KOReader", callback = function() HL.restorePalette() end, separator = true },
            featureToggle("Ordine del menu di selezione come Apple Books", "feature_selection_menu", nextBook),
        }
    end

    function LibriMela:comicsMenu()
        local in_comic = self.ui.document ~= nil and Comics.isPaging(self.ui)
        return {
            {
                text = "Opzioni di questo fumetto (Temi e impostazioni, Aa)",
                enabled_func = function() return in_comic end,
                callback = function() self:onABXShowPanel() end,
                separator = true,
            },
            featureToggle("Colori reali in modalità notte", "feature_comic_guard", nextBook,
                "Con un tema notte, fumetti, manga e immagini non vengono invertiti: restano a colori reali mentre i menu restano scuri. Usa l'opzione nativa di KOReader «Inverti documento», che puoi cambiare per ogni fumetto dal menu in basso (o dal pannello «Temi e impostazioni» (Aa))."),
            featureToggle("Colori reali anche per PDF e DjVu", "protect_pdf", nextBook),
            {
                text = "Nascondi la barra di stato (manga a tutto schermo)",
                help_text = "Solo per fumetti e manga (CBZ, CBR, immagini): la tavola usa tutta l'altezza dello schermo. Nei libri la barra di stato resta come l'hai impostata. Si cambia anche da «Temi e impostazioni» (Aa) del fumetto.",
                checked_func = function() return Comics.footerHidden() end,
                callback = function()
                    local hide = not Comics.footerHidden()
                    if in_comic and Comics.isComicFile(self.ui) then
                        Comics.setFooterHidden(self.ui, hide)
                    else
                        Settings.save("comic_footer", hide and "hide" or "show")
                        Settings.flush()
                    end
                end,
            },
            featureToggle("Dithering hardware: refresh completo a ogni pagina", "comic_color_refresh", nil,
                "Su Kindle Colorsoft: con il Dithering hardware di KOReader attivo nel fumetto (Tutte le impostazioni…) ogni pagina nuova (e ogni riquadro nuovo con lo zoom «Larghezza») viene ridisegnata con il waveform a colori Kaleido, con un breve lampo, con qualsiasi profilo schermo. Con «Correzione colori» da Media vale lo stesso, ma solo per le pagine che hanno colore. Spento: niente lampo (nemmeno quello di KOReader), il waveform a colori resta nei refresh normali. Manga in bianco e nero: lascia il Dithering spento e non lampeggia."),
        }
    end

    --- 4.10.28: «Correzione colori» (librimela/colorfix), only on a colour screen.
    LibriMela.COLOR_FIX_HELP = {
        off = "Nessuna correzione: colori come li disegna KOReader.",
        light = "Colori un po' più vivi (saturazione 1.2) nelle pagine a colori di fumetti e PDF e nelle copertine di LibriMela. Nessun lampo in più.",
        medium = "Saturazione 1.35 e waveform a colori Kaleido, solo sulle pagine che hanno colore: nei fumetti e nei PDF un breve lampo ogni volta che arrivi su una pagina (o un riquadro) a colori, nessuno sulle pagine in bianco e nero. Nel dubbio una pagina è in bianco e nero: la carta ingiallita, seppia, azzurrina o rosata delle scansioni, anche con i bordi bianchi, non fa lampi; una pagina con un solo colore chiaro (un fondo pastello) può restare grigia. Per un libro riconosciuto male: «Questo libro» (a colori / bianco e nero). Nei libri il refresh a colori vale solo per le immagini a colori.",
        strong = "Saturazione 1.5, e in più le schermate con copertine (Libreria, Cronologia, elenchi) si ridisegnano a colori quando ne cambi pagina (un lampo). Con troppa saturazione il contrasto cala.",
    }

    -- 4.10.34 (review of 4.10.33, the user's choice): «Questo libro», in a comic or PDF open
    -- and with a level on: automatico / a colori / bianco e nero, kept in the book's settings.
    LibriMela.COLOR_BOOK = {
        { id = "auto", name = "automatico", text = "Automatico" },
        { id = "color", name = "a colori", text = "A colori" },
        { id = "grey", name = "bianco e nero", text = "Bianco e nero" },
    }

    --- «Correzione colori»: a level for all books (the menu below and, S-02, the comic's Aa panel).
    function LibriMela:setColorFix(id)
        Settings.save(ColorFix.KEY, id)
        Settings.flush()
        -- 4.10.29 (review of 4.10.28, M3): an open book is drawn again with the new level
        if self.ui and self.ui.document and self.ui.dialog then UIManager:setDirty(self.ui.dialog, "partial") end
        -- an open guest (Tascabile) redraws with the new level, as for the tokens
        pcall(function() require("librimela/integration/ui")._hostChanged() end)
    end

    --- «Questo libro» (menu and Aa panel): colours set by hand are given back to LibriMela
    -- (4.10.35, D2), then the choice is saved for the book and the page drawn again.
    function LibriMela:setColorBook(id)
        local ui = self.ui
        if ColorFix.handChosen(ui) then ColorFix.giveBack(ui) end
        if ColorFix.setBookMode(ui, id) and ui.dialog then UIManager:setDirty(ui.dialog, "partial") end
    end

    function LibriMela:colorBookMenu()
        local ui = self.ui
        local sub = {}
        for _, b in ipairs(LibriMela.COLOR_BOOK) do
            table.insert(sub, {
                text = b.text,
                radio = true,
                -- 4.10.35 (review of 4.10.34, D2): with colours set by hand in KOReader none is
                -- ticked, and choosing one gives the book back to LibriMela
                checked_func = function() return not ColorFix.handChosen(ui) and ColorFix.bookMode(ui) == b.id end,
                callback = function() self:setColorBook(b.id) end,
            })
        end
        return {
            text_func = function()
                if ColorFix.handChosen(ui) then return "Questo libro: colori scelti a mano" end
                local mode = ColorFix.bookMode(ui)
                for _, b in ipairs(LibriMela.COLOR_BOOK) do
                    if b.id == mode then return "Questo libro: " .. b.name end
                end
                return "Questo libro"
            end,
            help_text = "Automatico: LibriMela riconosce le pagine a colori e, nel dubbio, le tratta come pagine in bianco e nero (una carta ingiallita, seppia, azzurrina o rosata, anche con i bordi bianchi, non fa lampi; i colori molto tenui possono restare grigi). A colori: la correzione vale per tutte le pagine di questo libro. Bianco e nero: per nessuna. La scelta resta salvata per questo libro. «Colori scelti a mano»: hai cambiato i colori di questo libro in KOReader (Saturazione o Dithering, in Tutte le impostazioni…) e LibriMela lo lascia com'è; scegliendo una delle tre voci lo ridai a LibriMela. Le stesse scelte sono nel pannello Aa del fumetto.",
            sub_item_table = sub,
        }
    end

    function LibriMela:colorFixMenu()
        local sub = {}
        local fill -- fills a list of the submenu (below)
        for _, l in ipairs(ColorFix.LEVELS) do
            table.insert(sub, {
                text = l.name .. (l.id == ColorFix.DEFAULT and "  (consigliato)" or ""),
                help_text = LibriMela.COLOR_FIX_HELP[l.id],
                radio = true,
                checked_func = function() return ColorFix.level() == l.id end,
                callback = function(touchmenu)
                    -- 4.10.35 (review of 4.10.34, D3): the open list shows or hides «Questo libro»
                    -- now (TouchMenu redraws its items after the callback of a radio item)
                    local list = type(touchmenu) == "table" and touchmenu.item_table
                    self:setColorFix(l.id)
                    if type(list) == "table" and list._lm_colorfix then fill(list) end
                end,
            })
        end
        sub[#sub].separator = true
        table.insert(sub, {
            text = "Consiglio: la luce frontale",
            keep_menu_open = true,
            callback = function()
                UIManager:show(InfoMessage:new{ text = "La luce frontale calda spegne blu e verdi. Per vedere i colori com'erano pensati, abbassa il calore della luce mentre leggi fumetti o guardi copertine.\n\nI libri a cui hai già cambiato colori a mano («Colori pieni», «Colori normali», Dithering o Saturazione di KOReader) restano come li hai impostati. Solo «Colori normali» scelto prima della 4.10.28 non si riconosce, perché è il valore di partenza di KOReader: sceglilo di nuovo nel libro." })
            end,
        })
        -- 4.10.34: «Questo libro» only in a comic or PDF open, with a level other than Spenta
        fill = function(t)
            for i = #t, 1, -1 do t[i] = nil end
            for i = 1, #ColorFix.LEVELS do t[i] = sub[i] end
            if ColorFix.level() ~= "off" and self.ui and self.ui.paging and self.ui.document then
                local book = self:colorBookMenu()
                book.separator = true
                t[#t + 1] = book
            end
            t[#t + 1] = sub[#sub]
            return t
        end
        return {
            text_func = function()
                local p = ColorFix.LEVELS
                local name = ColorFix.level()
                for _, l in ipairs(p) do if l.id == name then name = l.name end end
                return "Correzione colori: " .. name
            end,
            help_text = "Per gli schermi a colori (Kindle Colorsoft). Vale per fumetti, PDF, copertine e, da «Media», per le immagini dei libri. I libri a cui hai già cambiato colori a mano restano come sono.",
            enabled_func = function() return require("librimela/ui").colorOn() end,
            sub_item_table_func = function() return fill({ _lm_colorfix = true }) end,
        }
    end

    function LibriMela:screenMenu()
        local t = {}
        for _, p in ipairs(Extras.SCREEN_PROFILES) do
            table.insert(t, {
                text = p.name .. (p.id == Extras.DEFAULT_SCREEN_PROFILE and "  (consigliato)" or ""),
                radio = true,
                checked_func = function() return Extras.currentScreenProfile() == p.id end,
                callback = function() Extras.applyScreenProfile(p.id) end,
            })
        end
        t[#t].separator = true
        table.insert(t, self:colorFixMenu())
        -- S-10 (14/12/2026): one switch for the two old opposite ones, «Libri: lampo a colori…»
        -- (kaleido_image_flash) and «Niente lampo a colori sulle immagini» (feature_calm_images),
        -- read together by extras.lua: its state comes from both, so saved values stay true
        local flash = featureToggle("Libri: lampo a colori sulle pagine con immagini", "kaleido_image_flash", nil,
            "Vale con «Correzione colori» Spenta o Leggera: spento, nei libri le pagine con immagini si aggiornano come le altre, senza il lampo azzurro/rosa del pannello Kaleido; acceso, colori delle immagini più saturi, con lampo colorato. Con «Correzione colori» Media (di partenza) o Forte le immagini dei libri usano già il refresh a colori. Per fumetti e manga vedi «Fumetti e manga».")
        flash.checked_func = function()
            return not (Settings.feature("calm_images") and not Settings.isOn("kaleido_image_flash"))
        end
        flash.callback = function()
            if flash.checked_func() then
                Settings.save("kaleido_image_flash", false)
                Settings.save("feature_calm_images", true)
            else
                Settings.save("kaleido_image_flash", true)
            end
            Settings.flush()
        end
        table.insert(t, flash)
        t[#t].separator = true
        table.insert(t, {
            text = "Perché lo schermo diventa nero?",
            keep_menu_open = true,
            callback = function()
                UIManager:show(InfoMessage:new{ text = "È il refresh completo dell'E-Ink: lo schermo si inverte un istante per cancellare i residui della pagina precedente (ghosting). KOReader lo fa ogni N pagine, ai cambi di capitolo e sulle pagine con immagini grandi. Più lampi = pagine più pulite; meno lampi = più residui grigi.\n\nSul Colorsoft le pagine con immagini possono usare il waveform a colori, il cui lampo passa per azzurro e rosa: lo decide «Correzione colori» (da Media in su le immagini dei libri lo usano).\n\nResidui grigi? Scorri in diagonale sullo schermo per un refresh completo manuale." })
            end,
        })
        return t
    end

    function LibriMela:sleepLibraryMenu()
        local in_reader = self.ui.document ~= nil
        local function cover(label, bg)
            return {
                text = label,
                radio = true,
                checked_func = function()
                    return Sleep.isCover() and G_reader_settings:readSetting("screensaver_img_background") == bg
                end,
                callback = function() Sleep.applyCover(bg) end,
            }
        end
        local sleep_rows = {
            cover("Salvaschermo: copertina, sfondo nero", "black"),
            cover("Salvaschermo: copertina, sfondo bianco", "white"),
            { text = "Ripristina salvaschermo precedente", callback = function() Sleep.restore() end, separator = true },
        }
        local items = sleep_rows
        -- 4.10.27 (D89): the LibriMela grid is gone; the way back stays for whoever applied it
        table.insert(items, { text = "Ripristina griglia precedente", enabled_func = function() return not in_reader end,
            callback = function()
                -- 4.10.28 (review of 4.10.27, P2): a busy or damaged database must not crash
                -- the menu; the copy stays, a second try completes. 4.10.29 (review of 4.10.28,
                -- B6): the message names the likely cause without claiming it
                local ok, err = pcall(Library.restoreCoverGrid, self)
                if not ok then
                    logger.warn("LibriMela: cover grid not restored:", err)
                    UIManager:show(InfoMessage:new{ text = "Griglia non ripristinata: errore durante la scrittura (di solito il database di Cover Browser occupato; dettagli nel registro). Il backup resta: riprova tra poco." })
                end
            end })
        return items
    end

    function LibriMela:extrasMenu()
        local ui = self.ui
        return {
            {
                text = "Fine del libro: scheda di stato (letto, voto, nota)",
                checked_func = function() return Extras.isBookStatusAtEnd() end,
                callback = function() Extras.applyBookStatusAtEnd() end,
            },
            {
                text = "Tema notte automatico (tramonto/alba)",
                sub_item_table_func = function() return Extras.autoNightMenu(ui) end,
            },
            -- S-10: «Esporta evidenziazioni e note» is «Esporta annotazioni» in Indice e annotazioni
            {
                text = "Dizionario e Wikipedia in italiano",
                sub_item_table_func = function() return Extras.dictionaryMenu(ui) end,
            },
            {
                text = "Menu in font Inter (stile iOS)",
                checked_func = function() return Extras.isInterUi() end,
                callback = function()
                    if Extras.isInterUi() then Extras.restoreInterUi() else Extras.applyInterUi() end
                end,
                separator = true,
            },
            {
                text = "Ripristina le accortezze",
                callback = function()
                    local n = 0
                    for _, g in ipairs({ "eink", "endofbook", "exporter", "wikipedia", "ui_font" }) do
                        if Backup.restoreGlobal(g) then n = n + 1 end
                    end
                    if UIManager.setRefreshRate then
                        UIManager:setRefreshRate(G_reader_settings:readSetting("full_refresh_count") or 6,
                            G_reader_settings:readSetting("night_full_refresh_count") or G_reader_settings:readSetting("full_refresh_count") or 6)
                    end
                    UIManager:show(InfoMessage:new{ text = n .. " gruppi di impostazioni ripristinati. Il font dei menu torna originale al prossimo riavvio." })
                end,
            },
        }
    end

    --- S-10 (14/12/2026): Avanzate › «Se qualcosa non va»: the switches that only serve when
    -- something breaks (on by default), in one place. Before: in «Funzioni attive» and in
    -- Home e interfaccia.
    function LibriMela:spareMenu()
        local items = {
            featureToggle("LibriMela attivo", "enabled", function()
                if Settings.isOn("enabled") then Themes.enableNow(self.ui) else Themes.disableNow(self.ui) end
                notify("Riapri il libro per applicare tutto.")
            end),
            featureToggle("Temi di lettura", "feature_themes", function()
                if not Settings.feature("themes") then return Themes.disableNow(self.ui) end
                Themes.enableNow(self.ui)
                Themes.refresh(self.ui)
            end),
            featureToggle("CSS editoriale", "feature_typography_css", function()
                if self.ui.styletweak then self.ui.styletweak:updateCssText(true) end
            end),
        }
        items[#items].separator = true
        for _, it in ipairs(require("librimela/standalone/glue").spareItems()) do table.insert(items, it) end
        return items
    end

    --- S-10: the features one can want off. The duplicates of the other groups (header,
    -- selection menu, comics at night, image flash) are gone: each setting has one entry.
    function LibriMela:featuresMenu()
        return {
            featureToggle("Barra di stato LibriMela", "feature_footer", nextBook),
            featureToggle("Segnalibro a nastro", "feature_ribbon", nextBook),
            featureToggle("Tocco al centro: controlli di lettura (come iPhone)", "feature_center_controls", nil,
                "Un tocco al centro della pagina mostra le pagine rimanenti nel capitolo, ✕ per chiudere il libro e il menu ☰ (Indice, Segnalibri, Cerca, Temi, ⏻). Spento: il tocco al centro gira pagina come in KOReader."),
        }
    end

    function LibriMela:advancedMenu()
        local items = {}
        if self.ui.document then
            table.insert(items, { text = "Gesto: angolo in basso a destra = «Aa»", callback = function() self:assignGestures({ "panel" }) end })
            table.insert(items, { text = "Gesto: angolo in alto a sinistra = Indice", callback = function() self:assignGestures({ "toc" }) end, separator = true })
        end
        table.insert(items, {
            text = "Aggiornamenti",
            sub_item_table = {
                { text = "Controlla ora (installata: " .. VERSION .. ")", keep_menu_open = true, callback = function() self:checkUpdatesNow() end },
                featureToggle("Controlla da solo una volta al giorno (solo con Wi-Fi acceso)", "auto_update_check", nil,
                    "Le nuove versioni arrivano dalle release di GitHub (DarkDragonkz/LibriMela). Il controllo non accende mai il Wi-Fi e l'installazione chiede sempre conferma. Il pacchetto viene verificato (SHA-256) e, se qualcosa va storto, resta la versione di prima. Vale anche per il controllo automatico di Tascabile E-Ink."),
            },
        })
        table.insert(items, { text = "Funzioni attive", sub_item_table_func = function() return self:featuresMenu() end })
        table.insert(items, { text = "Se qualcosa non va",
            help_text = "Interruttori che servono solo se qualcosa non funziona: spegnendoli tornano i menu e le finestre di KOReader com'erano, o si spegne una parte di LibriMela. Di solito restano tutti accesi.",
            sub_item_table_func = function() return self:spareMenu() end })
        table.insert(items, {
            text = "Backup e ripristino",
            sub_item_table = {
                { text = "Crea ora una copia delle impostazioni", callback = function()
                    local ok, dest = Backup.fileBackup(true)
                    UIManager:show(InfoMessage:new{ text = ok and ("Copia salvata in:\n" .. tostring(dest)) or "Copia non riuscita." })
                end },
                { text = "Ripristina tutto e disattiva il plugin…", callback = function() self:restoreEverything() end },
            },
            separator = true,
        })
        table.insert(items, { text = "Diagnostica schermo e colori", keep_menu_open = true, callback = function() self:showDiagnostics() end })
        table.insert(items, {
            text = "Informazioni",
            keep_menu_open = true,
            callback = function()
                UIManager:show(InfoMessage:new{
                    text = "LibriMela " .. VERSION .. "\n"
                        .. "Ispirato ad Apple Books, non affiliato ad Apple Inc.\n"
                        .. "Nessun font o asset proprietario incluso.\n\n"
                        .. "Impostazioni: koreader/settings/librimela.lua\n"
                        .. "Backup: koreader/settings/librimela_backup/\n"
                        .. "Licenza: GPL-3.0-or-later",
                })
            end,
        })
        return items
    end

    function LibriMela:buildMenu()
        local in_reader = self.ui.document ~= nil
        local is_cre = Themes.isCre(self.ui)
        local enabled = function() return Settings.isOn("enabled") end
        local menu = {}
        local function add(item) table.insert(menu, item) end

        if in_reader then
            add({ text = "Indice", enabled_func = function() return self.ui.toc ~= nil end,
                  callback = function() self.ui:handleEvent(Event:new("ShowToc")) end })
            add({ text = "Pannello Temi e impostazioni (Aa)", enabled_func = enabled,
                  callback = function() self:onABXShowPanel() end, separator = not is_cre })
            if is_cre then
                add({ text = "Configurazione consigliata…", enabled_func = enabled,
                      callback = function() self:recommendedSetup() end, separator = true })
            end
        end
        add({ text = "Home e interfaccia", separator = true,
              sub_item_table_func = function() return require("librimela/standalone/glue").menu(self) end })
        add({ text = "Tema di lettura", enabled_func = enabled, sub_item_table_func = function() return self:themeMenu() end })
        if is_cre then
            add({ text = "Tipografia", sub_item_table_func = function() return self:typographyMenu() end })
            add({ text = "Barra di stato e intestazione", sub_item_table_func = function() return self:barsMenu() end })
        end
        if in_reader then
            add({ text = "Evidenziazioni e selezione", sub_item_table_func = function() return self:highlightsMenu() end })
        end
        add({ text = "Fumetti e manga", sub_item_table_func = function() return self:comicsMenu() end })
        add({ text = "Schermo e refresh", sub_item_table_func = function() return self:screenMenu() end })
        add({ text = "Salvaschermo e libreria", sub_item_table_func = function() return self:sleepLibraryMenu() end })
        add({ text = "Accortezze", sub_item_table_func = function() return self:extrasMenu() end, separator = true })
        add({ text = "Avanzate", sub_item_table_func = function() return self:advancedMenu() end })
        -- L-5 (4.16.0, UX interview 18/12/2026): at the bottom, the way to the other settings
        -- (the user did not know in which of the three a setting is)
        menu[#menu].separator = true
        for _, it in ipairs(require("librimela/standalone/nav").otherSettingsItems(self.ui)) do add(it) end
        return menu
    end

    function LibriMela:headerModeItem(label, mode)
        return {
            text = label,
            radio = true,
            checked_func = function() return Settings.read("header_mode") == mode end,
            callback = function()
                Settings.save("header_mode", mode)
                Settings.flush()
                self:repaint()
            end,
        }
    end
end
