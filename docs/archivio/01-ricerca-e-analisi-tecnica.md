# 01 · Ricerca e analisi tecnica (Fase 1)

Legenda usata in tutta la documentazione:

- **[V-codice]** verificato leggendo il codice sorgente (con file e riga di riferimento).
- **[V-test]** verificato con i test automatici su LuaJIT 2.1 (moduli KOReader simulati, `tools/test_abx.lua`).
- **[D]** richiede la prova sul Kindle Colorsoft reale (vedi `09-checklist-test.md`).
- **[A]** approssimazione o scelta di design, non un dato ufficiale.

## 1. Fonti analizzate

| Fonte | Versione analizzata | Note |
|---|---|---|
| koreader/koreader | `master`, commit `b32d91a` (26-11-2026). Ultima stabile: **v2026.07.1** (01-08-2026) | Sorgente frontend completo |
| koreader-base | `ffi/blitbuffer.lua`, `cre.cpp` (master) | Per colori e sfondo crengine |
| Euphoriyy/appearance.koplugin | v1.10.0, commit `41899b7` | Colori UI/libro, temi |
| Euphoriyy/KOReader.patches | commit `e96f4c7` | Copertine arrotondate, badge % |
| joshuacant/ProjectTitle | commit `0af5d6f` | File browser alternativo |
| AndyHazz/bookshelf.koplugin | v6.6.1, commit `b7be1dd` | Home/libreria, theme pack |
| Guida Apple iPhone (it-it), Libri | pagine "Leggere libri", "Annotare i libri", "Impostare obiettivi di lettura" | Vedi limiti in `02-confronto-apple-books.md` |

## 2. Il dispositivo nel codice di KOReader [V-codice]

`frontend/device/kindle/device.lua` (righe 1210-1223) definisce il modello **KindleColorSoft** con:
`hasColorScreen`, `hasKaleidoWfm` (waveform Kaleido), `hasNaturalLight` + `hasNaturalLightMixer` (calore della luce), `hasLightSensor`, `canHWDither`, `canDoSwipeAnimation`, `display_dpi = 300`, piattaforma MediaTek (`isMTK`). All'avvio (`KindleColorSoft:init`, riga 2045 e seguenti) KOReader attiva la modalità "fast" MTK per evitare che il driver promuova silenziosamente i refresh a REAGL.
Le serie di codici seriali comprendono anche il "ColorSoft 2" (riga 2174): la tua edizione 32 GB 2025 ricade in uno dei due insiemi, entrambi mappati su `KindleColorSoft`. **[D]** Conferma in *Menu > Aiuto > Informazioni sul dispositivo*.

Conseguenze pratiche:

- Il pannello Kaleido 3 ha risoluzione piena (300 ppi) in bianco e nero e **ridotta per il colore** (filtro colore a matrice, circa 150 ppi), con saturazione bassa e luminanza dei colori inferiore al bianco puro. Per questo la palette prevede una variante **Seppia E-Ink** e colori di evidenziazione più saturi. **[D]**
- La temperatura della luce frontale è un controllo hardware separato (`warmth_intensity_files`): il plugin **non la tocca mai** con i temi; il pannello "Aa" apre solo il dialogo nativo luce/calore.
- Il colore nei libri richiede *Impostazioni > Schermo > Rendering a colori* attivo (`screen_color_menu_table.lua`). Con il rendering a colori la cache pagina usa 4 byte/pixel invece di 1 (`doccache.lua` riga 53): più RAM, ma il Colorsoft la gestisce. **[D]**

## 3. Percorsi effettivi sul Kindle [V-codice]

| Elemento | Percorso | Prova nel codice |
|---|---|---|
| Cartella dati | `/mnt/us/koreader/` (radice USB: `koreader/`) | `datastorage.lua` riga 42: `data_dir = "."` (cartella di KOReader) |
| Impostazioni globali | `koreader/settings.reader.lua` | `reader.lua` riga 39 |
| Impostazioni plugin | `koreader/settings/` | `DataStorage:getSettingsDir()` |
| Plugin | `koreader/plugins/` | `pluginloader.lua` |
| User patch | `koreader/patches/` | `userpatch.lua` riga 4 |
| Style tweak utente | `koreader/styletweaks/` (anche sottocartelle) | `readerstyletweak.lua` riga 646 |
| Font | `koreader/fonts/` (ricorsivo) e `/mnt/us/fonts` | `fontlist.lua` riga 11, `platform/kindle/koreader.sh` riga 201 |

**Aggiornamenti OTA**: `koreader.sh` (riga 163) cancella solo i file che appartenevano al *vecchio* pacchetto e non al nuovo (`package.index`). File aggiunti dall'utente (questo plugin, i font in `fonts/applebooks/`, gli stili) **sopravvivono agli aggiornamenti**.

## 4. Cosa fa già KOReader da solo (preferenza n. 1) [V-codice]

| Esigenza Apple Books | Funzione nativa KOReader | Usata dal plugin |
|---|---|---|
| Colore di sfondo pagina | `CreDocument:setBackgroundColor(0xRRGGBB)` (`credocument.lua` 1437, `cre.cpp` 1834) | Sì |
| Colore testo | CSS delle style tweak (`readertypeset.lua` 353) | Sì (regola CSS aggiunta) |
| Font, dimensione, interlinea, margini | Eventi `SetFont`, `SetFontSize`, `SetLineSpace`, `SetPageHorizMargins`, `SetPageTopMargin`, `SetPageBottomMargin` | Sì, inviati come fa il pannello inferiore |
| Sillabazione italiana | `Italian.pattern` (`readertypography.lua` 75), lingua di riserva `text_lang_fallback` | Sì |
| Rientro, giustificazione, titoli | Style tweak native + cartella `styletweaks/` | Sì (file CSS forniti anche per uso nativo) |
| Tempo rimasto nel capitolo | Voce footer `chapter_time_to_read` (dal plugin Statistiche) | Testo italiano proprio, stessi dati |
| Barra di stato pulita | Preset nativi della barra (`footer_presets`) | Sì, preset "Apple Books" |
| Evidenziazioni colorate | 9 colori rinominabili (`highlight_custom_colors`) | Sì, palette Apple/E-Ink |
| Menu di selezione | `ReaderHighlight._highlight_buttons` ordinati per chiave | Riordinati, non sostituiti |
| Segnalibri (tap angolo in alto a destra) | Gesto predefinito `toggle_bookmark` | Invariato |
| Indice, ricerca, dizionario, traduzione | Nativi | Invariati |
| Statistiche, calendario | Plugin Statistiche nativo | Invariato |
| Ripresa dall'ultima pagina | Nativa (`.sdr`) | Invariata |
| Modalità notte | `DeviceListener:onSetNightMode` (inversione hardware) | Usata dai temi Notte/Nero |
| Animazione cambio pagina | `toggle_page_change_animation` (Colorsoft: `canDoSwipeAnimation`) | Consigliato **spento** |
| Obiettivi di lettura giornalieri | **Assente** nel core | Da Bookshelf (micro-modulo `reading_goal`) |

## 5. Progetti esistenti e decisioni (preferenza n. 2)

### appearance.koplugin (GPL-3.0) [V-codice]
Colora UI e libro. Per il libro applica `body { background-color; color } !important` patchando **a livello di classe** `ReaderStyleTweak.getCssText` e chiama **sempre** `setBackgroundColor` (anche con il bianco predefinito, `book/background_color.lua`, riga 215 e seguenti). Per PDF/CBZ moltiplica i pixel della pagina (`Document:drawPage`, riga 357 e seguenti): è proprio il "filtro cromatico globale" che il brief chiede di evitare sui fumetti (disattivabile con *Apply to reader pages*).
**Decisione**: non dipendiamo da Appearance per i libri. Il plugin sovrascrive `getCssText` **solo sull'istanza del lettore aperto**, richiama la funzione di classe al momento della chiamata (quindi Appearance continua a funzionare) e aggiunge il proprio CSS **per ultimo**, poi riafferma il proprio colore di sfondo. Appearance resta consigliato *solo* per colori/angoli dell'interfaccia, con "Apply to reader pages" **spento**.

### KOReader.patches (GPL-3.0) [V-codice]
`2-rounded-covers.lua` è pulita (nessun I/O, nessuna rete). Raggio 24 px e bordo nero sono lontani dallo stile Apple: la patch fornita `opzionali/patches/2-applebooks-covers.lua` ne deriva (con credito) con raggio sottile, filo grigio chiaro e interruttore nel nostro file impostazioni.

### Bookshelf (AGPL-3.0) e ProjectTitle (AGPL-3.0) — **incompatibili tra loro** [V-codice]
- ProjectTitle, `main.lua` righe 25-32: si disattiva (`return { disabled = true }`) **se Cover Browser è attivo**; inoltre "impersona" Cover Browser (`self.ui.coverbrowser = self`, riga 212).
- Bookshelf, README: "needs KOReader's **Cover browser** plugin". Richiede KOReader ≥ v2025.08 (meglio ≥ v2026.03).
- Quindi **non possono convivere**. Il plugin rileva la situazione (`abx/library.lua`) e avvisa.

**Decisione**: Bookshelf è la scelta consigliata per la Home stile Apple Books (Continua a leggere, scaffali per serie/autore/raccolta, griglia copertine, obiettivo e serie di lettura come micro-moduli `reading_goal`, `reading_streak`, `reading_stats`, `last_books`). Supporta i **theme pack** (`lib/bookshelf_theme_pack.lua`: `theme/theme.json` + `theme/colours.json` in `koreader/settings/bookshelf/ornaments/<pack>/`): forniamo il pack **"Apple Books"**. Bookshelf **non è incluso nello ZIP**: va scaricato dalla release ufficiale (ha un suo aggiornatore, ~250 moduli Lua: non lo redistribuiamo senza poterne rivedere ogni versione).
Alternativa leggera: Cover Browser nativo + "Griglia Apple Books" del plugin + patch copertine.

## 6. Dipendenze del plugin
Solo moduli del core KOReader. Nessuna libreria esterna, nessun accesso di rete, nessun `os.execute`/`io.popen`. Font inclusi: tutti SIL OFL 1.1 da fonti ufficiali (vedi `04-tipografia.md`).

## 7. Cosa non si può fare (limiti onesti)
- **Font Apple** (New York, San Francisco, Iowan, Athelas, Seravek, Charter di Apple): proprietari, non inclusi. Alternative OFL fornite.
- **Liquid Glass, sfocature, ombre dinamiche, curl realistico**: esclusi per scelta (E-Ink, batteria).
- **Tocco al centro per mostrare i controlli** come iOS: KOReader usa zone superiore/inferiore per menu; il plugin aggiunge il pannello "Aa" sull'angolo in basso a destra (gesto opzionale).
- **Ricolorare PDF/fumetti**: escluso per requisito.
- Colori Apple esatti: Apple non li pubblica. La palette è un riferimento visivo **[A]**.
