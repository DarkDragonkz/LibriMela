# 05 · Architettura e documentazione tecnica (Fasi 4-5)

## Scelte, nell'ordine di preferenza richiesto

| Livello | Cosa usiamo |
|---|---|
| 1. Impostazioni native | sfondo crengine, eventi font/margini/interlinea, preset barra di stato, colori evidenziazioni, modalità notte, raccolte, statistiche |
| 2. Plugin esistenti | Bookshelf (Home/libreria, obiettivi), Cover Browser nativo, Appearance opzionale per la UI |
| 3. Configurazioni/profili | 4 profili tipografici, preset barra "Apple Books", theme pack Bookshelf |
| 4. CSS Style Tweaks | 6 file `AB-0x_*.css` (anche in `koreader/styletweaks/AppleBooks/` per uso nativo) |
| 5. User patch | `2-applebooks-covers.lua` (opzionale) |
| 6. Plugin dedicato | `applebooks-experience.koplugin`: un menu unico, ogni funzione separata |
| 7. Modifiche al core | **nessuna** |

Il plugin centrale conviene perché: un solo menu "Apple Books"; temi giorno/notte coerenti con la modalità notte; pannello "Aa" che oggi non esiste in KOReader; backup e ripristino centralizzati.

## Struttura

```
applebooks-experience.koplugin/
├── _meta.lua            metadati (name = id cartella, per le versioni stabili)
├── main.lua             ciclo di vita, eventi, Dispatcher, menu (moduli caricati al primo uso)
├── abx/settings.lua     unico file: koreader/settings/applebooks_experience.lua
├── abx/themes.lua       8 temi neutri, Seppia con luce calda, colori pre-invertiti, CSS colori
├── abx/typography.lua   blocchi CSS, font OFL, profili
├── abx/panel.lua        pannello "Aa" (Swatch + Panel), libri e fumetti
├── abx/comics.lua       fumetti/manga/PDF: opzioni native per documento, colori reali di notte, refresh a colori, Tascabile
├── icons/applebooks.svg icona per la scheda di SimpleUI (disegno originale)
├── abx/footer.lua       testo barra + preset nativo
├── abx/header.lua       intestazione "Titolo · Capitolo" (view module di ReaderView)
├── abx/sleepscreen.lua  salvaschermo con copertina
├── abx/extras.lua       accortezze: profilo E-Ink, fine libro, notte automatica, esportazione, dizionario, font Inter
├── abx/ribbon.lua       segnalibro a nastro (sostituisce l'icona del dog-ear sull'istanza)
├── icons/ribbon.svg     disegno originale del nastro
├── abx/highlights.lua   palette + riordino menu selezione
├── abx/library.lua      rilevamento Cover Browser / Bookshelf / ProjectTitle, griglia
├── abx/backup.lua       copie file + snapshot chiavi, ripristino
└── css/AB-0x_*.css
```

## Flusso all'apertura di un EPUB (ordine reale di `readerui.lua`)
1. Moduli core registrati (styletweak, typeset, font, …) — `readerui.lua` 350-460.
2. **Plugin istanziati** (464): `AppleBooks:init()` → `installCssHook()` sostituisce `getCssText` *sull'istanza*; `setBackgroundColor()` con il colore del tema; intestazione, "immagini calme", barra e nastro agganciati **solo se la funzione è attiva e solo dove serve** (intestazione e immagini calme solo nei libri).
3. `ReadSettings` (484): `ReaderStyleTweak:onReadSettings` costruisce le tweak, poi `ReaderTypeset:onReadSettings` chiama `getCssText()` → **il nostro CSS è già incluso nel primo render** (nessun render doppio).
4. `ReaderReady` (517): riordino del menu di selezione (dopo che tutti i plugin hanno aggiunto i loro pulsanti).

## Flusso all'apertura di un fumetto, manga o PDF (v2.2)
1. `init()`: nessun hook sul CSS né sull'intestazione; solo barra di stato, nastro e, sul Colorsoft, l'aggancio del refresh a colori (`abx/comics.lua`).
2. `ReaderReady`, prima del primo disegno: se il documento è protetto (CBZ/CBR/immagini, PDF/DjVu con l'opzione) e l'utente non ha scelto altro per quel file o come predefinito, `configurable.nightmode_document = 1`. È l'opzione nativa **«Inverti documento»** (`koptoptions.lua`, presente anche in v2026.07.1): `KoptInterface:drawPage()` disegna la pagina invertita quando la modalità notte è attiva, quindi sullo schermo invertito il fumetto ha i suoi colori reali e i menu restano scuri. Nessun cambio di modalità notte, quindi nessun lampo; con Tascabile, che passa al capitolo successivo con `ReaderUI:switchDocument()`, non succede nulla tra un file e l'altro.
3. Refresh a colori: `ReaderView:paintTo()` chiede un refresh `full` (waveform Kaleido GCC16) alla prima pittura di una pagina con dithering hardware attivo solo se `refresh_on_pages_with_images` è attivo. I profili schermo dei libri lo spengono; per i fumetti con «Colori pieni» lo chiediamo noi (opzione «Colori pieni: refresh completo a ogni pagina»), senza duplicarlo quando KOReader lo fa già.
4. Pannello «Aa»: direzione (`ToggleReadingOrder`), zoom (`SetZoomMode`), una pagina/scorrimento (`ConfigChange page_scroll` + `SetScrollMode`), contrasto (`ConfigChange contrast` + `GammaUpdate`), colori pieni (`ConfigChange hw_dithering` + `HWDitheringUpdate`), colori di notte (`ConfigChange nightmode_document`): gli stessi eventi del menu in basso (`ConfigDialog`), salvati nel `.sdr` del file. Se il file è un capitolo di Tascabile (`ui.tascabile:tracking()`), i pulsanti capitolo precedente/successivo inviano i suoi eventi `TascabilePrevChapter`/`TascabileNextChapter`.

## Caricamento dei moduli
`main.lua` carica subito solo `abx/settings` e `abx/themes`; gli altri moduli sono proxy che fanno `require` al primo accesso. Nella libreria vengono caricati soltanto `settings`, `themes` e (al primo avvio) `backup`: test «Lazy loading».

## SimpleUI e «Continua a leggere»
SimpleUI elenca come «azione rapida Plugin» i plugin della libreria con un metodo `open` (`features/sui_quickactions.lua`). `AppleBooks:open()`: nella libreria riapre l'ultimo libro di `ReadHistory` (come «Continua a leggere» di Apple Books), dentro un libro apre il pannello «Aa». Stessa funzione nell'azione Dispatcher generale `abx_open` (gesti, anche dalla libreria). Se SimpleUI è installato, l'icona `icons/applebooks.svg` viene copiata una volta in `koreader/settings/simpleui/sui_icons/` (mai sovrascritta).

## Cambio tema
`Themes.select()` → salva lo slot giorno/notte → `SetNightMode` se serve (DeviceListener) → peso font (solo "Grassetto") → `setBackgroundColor` → `updateCssText(true)` → `ApplyStyleSheet` → un re-render → un refresh `full`. Il flag `_abx_switching` evita il secondo render dovuto al nostro stesso evento.
Se l'utente cambia modalità notte da gesto/menu, `onToggleNightMode`/`onSetNightMode` rieseguono il refresh al tick successivo (dopo che lo schermo è stato invertito).

## Colori in modalità notte
L'inversione è hardware sull'intero framebuffer. Per il tema Notte (#1C1C1E/#E5E5EA) alla pagina vengono inviati #E3E3E1/#1A1A15: dopo l'inversione si vede esattamente il tema. Stesso principio per i campioni del pannello.

## Convivenza con altri plugin
- **Appearance**: la funzione di classe è risolta *a ogni chiamata*, quindi la patch di Appearance resta attiva; il nostro CSS viene dopo il suo (a parità di specificità vince l'ultimo) e il nostro `setBackgroundColor` viene dopo il suo. Spegnere in Appearance "Apply to reader pages" per non alterare i fumetti.
- **Bookshelf**: nessuna sovrapposizione di codice; theme pack fornito.
- **ProjectTitle**: incompatibile con Bookshelf (non con questo plugin). La griglia Apple Books del plugin si disattiva se rileva ProjectTitle (che si spaccia per Cover Browser).
- Pulsanti aggiunti da altri plugin al menu di selezione: non toccati.

## API KOReader utilizzate (tutte verificate nel sorgente)

| API | File di KOReader |
|---|---|
| `CreDocument:setBackgroundColor(int)` | `frontend/document/credocument.lua` 1437; `base/cre.cpp` 1834 |
| `ReaderStyleTweak:getCssText/updateCssText/isTweakEnabled` | `readerstyletweak.lua` 279, 389, 394 |
| Eventi `SetFont`, `SetFontSize`, `ChangeSize`, `SetLineSpace`, `SetWordSpacing`, `SetFontBaseWeight` | `readerfont.lua` 216-304 |
| `SetPageHorizMargins/TopMargin/BottomMargin`, `ToggleEmbeddedFonts` | `readertypeset.lua` 130, 477-500 |
| `SetViewMode` | `readerview.lua` 1163 |
| `SetTypographyLanguage` | `readertypography.lua` 603 |
| `SetNightMode`, `ShowFlDialog` | `device/devicelistener.lua` 29, 194 |
| `addAdditionalFooterContent`, `buildPreset`, `loadPreset` | `readerfooter.lua` 2004-2077 |
| `_highlight_buttons`, `highlight_custom_colors` | `readerhighlight.lua` 40, 108, 1523-1550 |
| `Dispatcher:registerAction` | `dispatcher.lua` (come `readtimer.koplugin`) |
| `userpatch.registerPatchPluginFunc/getUpValue` | `userpatch.lua` 145, 171 |
| `BookInfoManager:get/saveSetting` | `plugins/coverbrowser.koplugin/bookinfomanager.lua` 278-285 |

## Dati scritti dal plugin
| Dove | Cosa | Quando |
|---|---|---|
| `settings/applebooks_experience.lua` | tutte le sue opzioni + snapshot | sempre |
| `settings/applebooks_backup/<data>/` | copie di `settings.reader.lua`, `gestures.lua`, `profiles.lua` | primo avvio e a richiesta |
| `settings.reader.lua` | `copt_*`, `cre_font`, `text_lang_fallback` | solo "profilo come predefinito" |
| `settings.reader.lua` | `highlight_custom_colors`, `highlight_color` | solo palette |
| `settings.reader.lua` | `footer`, `footer_presets` | solo preset barra |
| `settings.reader.lua` | `full_refresh_count`, `night_full_refresh_count`, `refresh_on_chapter_boundaries`, `no_refresh_on_second_chapter_page`, `refresh_on_pages_with_images`, `swipe_animations` | solo "Profilo schermo E-Ink" (Pulito / Bilanciato / Minimo) |
| `settings.reader.lua` | `end_document_action` | solo "Fine del libro" |
| `settings.reader.lua` | `exporter` (target markdown attivato) | solo "Esporta evidenziazioni" |
| `settings.reader.lua` | `wikipedia_languages` | solo "Wikipedia in italiano" |
| `settings.reader.lua` | `fontmap` (letto da `reader.lua` all'avvio) | solo "Menu in font Inter" |
| `settings.reader.lua` | `screensaver_type`, `screensaver_show_message`, `screensaver_img_background`, `screensaver_stretch_images` | solo "Salvaschermo" |
| `settings/gestures.lua` | `tap_right_bottom_corner` (pannello), `tap_top_left_corner` (Indice, azione nativa `toc`) | solo "Assegna gesto" / Configurazione consigliata |
| DB Cover Browser | modalità griglia, colonne | solo "Griglia Apple Books" |
| `<libro>.sdr` | `abx_weight_added` | solo tema Grassetto |

Mai toccati: libri, `.sdr` (avanzamento, note, evidenziazioni, segnalibri — a parte la chiave sopra), `statistics.sqlite3`, firmware, KUAL, jailbreak.

## Prestazioni
- Cambio tema/CSS: un re-render crengine (~1-3 s su libri lunghi **[D]**); nessun costo durante la lettura.
- Barra di stato: due letture di dati già calcolati per pagina (come il footer nativo).
- Patch copertine: ≈ 4 × r² pixel per copertina (r ≈ 11 px) → trascurabile.
- Nessun timer, nessun ridisegno periodico, nessuna rete.

## Test automatici
`python -I tools/luacheck_syntax.py <lupa> src` → compila ogni `.lua` con LuaJIT 2.1.
`python -I tools/run_tests.py <lupa> src/koreader/plugins/applebooks-experience.koplugin` → 111 controlli d'integrazione con moduli KOReader simulati. Servono il pacchetto Python `lupa` (LuaJIT incluso).
