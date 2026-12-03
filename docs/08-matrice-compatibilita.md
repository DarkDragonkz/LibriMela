# 08 · Matrice di compatibilità

Legenda: ✅ verificato nel codice/test · 🟡 previsto, da provare sul dispositivo · ⚠️ con limitazioni · ❌ incompatibile

## Versioni di KOReader
| Versione | Stato | Note |
|---|---|---|
| nightly / master dic. 2026 | ✅ codice | Tutte le API citate in `05-architettura-tecnica.md` presenti, inclusi `hasKaleidoWfm`, `canHWDither` (Colorsoft: sì) e `highlight_custom_colors` (colori evidenziazioni nativi). **Consigliata** |
| master nov. 2026 (`b32d91a`) | ✅ codice | Tutte le API citate in `05-architettura-tecnica.md` presenti |
| v2026.07.1 (stabile, `9192014`) | ✅ codice | Tutte le API presenti **tranne** `highlight_custom_colors`: la palette viene applicata in memoria (`Blitbuffer.HIGHLIGHT_COLORS`) a ogni avvio e i nomi restano quelli di KOReader (lo slot "red" si chiama Rosso) |
| v2025.08 | ✅ parziale | Verificati: `footer_presets`, `addAdditionalFooterContent`, `addToHighlightDialog`, chiavi `03_copy`…, `setBackgroundColor`. Il resto 🟡 |
| v2025.08 – v2026.06 | 🟡 | Non analizzate file per file |
| < v2025.08 | ❌ non supportato | Minimo richiesto anche da Bookshelf |

## Dispositivi
| Dispositivo | Stato |
|---|---|
| Kindle Colorsoft (KindleColorSoft, incl. "ColorSoft 2") | 🟡 obiettivo principale |
| Kindle Scribe Colorsoft | 🟡 stesse capacità colore |
| Kindle/Kobo in bianco e nero | ⚠️ funziona, temi colorati resi in grigio |
| Android / desktop | 🟡 funziona (niente luce frontale su desktop) |

## Formati
| Formato | Temi | CSS editoriale | Profili | Barra | Evidenziazioni | Protezione notte |
|---|---|---|---|---|---|---|
| EPUB, FB2, MOBI/AZW (senza DRM), TXT, HTML, RTF, DOCX | ✅ | ✅ | ✅ | ✅ | ✅ | — |
| PDF, DjVu, XPS | ❌ voluto (nessun filtro) | — | — | ✅ | ✅ | opzionale (colori reali di notte) |
| CBZ, CBR, CB7, CBT | ❌ voluto | — | — | ✅ | — | ✅ predefinita (colori reali di notte, «Inverti documento») |
| Immagini singole (JPG, PNG…) | ❌ voluto | — | — | ✅ | — | ⚠️ invertite di notte: il loro motore non usa «Inverti documento» |
| KFX / libri Amazon con DRM | non apribili da KOReader | | | | | |

## Plugin e patch
| Componente | Con questo plugin | Note |
|---|---|---|
| Cover Browser (core) | ✅ | Griglia Apple Books opzionale |
| Statistiche (core) | ✅ | Fonte del tempo rimanente |
| Gesti, Profili (core) | ✅ | Azioni Dispatcher `abx_open` (anche dalla libreria), `abx_panel`, `abx_set_theme`, `abx_cycle_theme` usabili in gesti e profili |
| Tascabile E-Ink 0.8 | ✅ codice | Apre i capitoli CBZ nel lettore di KOReader e passa al successivo con `switchDocument`: con la v2.2 nessun lampo di notte tra un capitolo e l'altro. Barra di stato nei fumetti: scelta separata dai libri (Fumetti e manga > «Nascondi la barra di stato», o pannello «Aa»), applicata come fa Tascabile (`applyFooterMode` senza salvare + `onUpdateFooter(true)`), quindi la tavola usa tutto lo schermo; se Tascabile l'ha già nascosta non facciamo nulla, se scegli «Con barra di stato» la tua scelta prevale. Pannello «Aa»: capitolo precedente/successivo con gli eventi di Tascabile |
| Bookshelf 6.6.1 | ✅ | Theme pack "Apple Books" incluso |
| ProjectTitle | ⚠️ | Compatibile con il plugin, **❌ con Bookshelf**; griglia/patch copertine non applicabili |
| Appearance 1.10.0 | ⚠️ | Funziona; i colori libro sono quelli di Apple Books Experience (CSS dopo). Spegnere "Apply to reader pages". AB-05 "Link discreti" prevale sul colore link di Appearance: spegnilo se vuoi quello di Appearance |
| 2-rounded-covers.lua (Euphoriyy) | ⚠️ | Non usarla insieme a `2-applebooks-covers.lua` (doppio arrotondamento) |
| Patch che modificano `_highlight_buttons` | ⚠️ | Le chiavi core vengono rinominate (01-09); i pulsanti di terzi non sono toccati |
| Patch che patchano `ReaderStyleTweak.getCssText` | ✅ | Funzione di classe risolta a ogni chiamata |
| SimpleUI 3.1.1 | ✅ codice | Non disattiva questo plugin. Azione rapida «Plugin» → Apple Books (`open`: nella libreria riapre l'ultimo libro, nel libro apre «Aa»); icona offerta in `settings/simpleui/sui_icons/applebooks.svg` |
| TachiKindle (commit a268fbd) | ✅ codice | Plugin manga: non modifica lettore, refresh, colori né modalità notte; i suoi refresh completi riguardano solo le sue schermate |

## Conflitti verificati
| Coppia | Esito | Prova |
|---|---|---|
| Bookshelf + ProjectTitle | ❌ | ProjectTitle `main.lua` 25-32 si disattiva con Cover Browser attivo; Bookshelf richiede Cover Browser |
| ProjectTitle + Cover Browser | ❌ | idem |
| Appearance (libro) + temi Apple Books | ⚠️ vince Apple Books | ordine CSS e `setBackgroundColor` |
| Appearance "Apply to reader pages" + fumetti | ⚠️ altera i colori | `Document:drawPage` moltiplica i pixel |
