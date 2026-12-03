# 10 · Revisione incrociata QA (Fase 6)

Un revisore indipendente ha controllato il plugin e la patch **contro il sorgente reale** di KOReader (master), Appearance, Bookshelf, ProjectTitle e KOReader.patches, cercando ciò che i test con moduli simulati non possono vedere. Tutti i rilievi sono stati verificati nel sorgente e corretti; per ognuno è stato aggiunto un test.

| # | Gravità | Problema | Correzione | Test |
|---|---|---|---|---|
| 1 | **Critico** | "Ripristina tutto" cancellava i colori di evidenziazione personalizzati che l'utente aveva *prima* del plugin (lo snapshot veniva consumato prima del ripristino della palette) | Ordine invertito: prima la palette, poi gli snapshot | "user's custom colour survives" |
| 2 | Maggiore | Dal secondo libro la barra "Apple Books" restava nascosta: `removeAdditionalFooterContent` alla chiusura azzera `additional_content` nelle impostazioni salvate (`readerfooter.lua`), e all'apertura successiva il footer parte spento | Il contenuto non viene più rimosso alla chiusura (il footer muore con il lettore); il preset di backup non eredita la nostra voce | "footer content kept" |
| 3 | Maggiore | Dopo un fumetto la modalità notte poteva perdersi (evento rinviato al tick successivo, perso con "apri file successivo"/ricarica) | Ripristino **sincrono** durante `CloseDocument`, flag azzerato solo a ripristino avvenuto | "night mode restored synchronously" |
| 4 | Maggiore | Margini di profili e pannello non salvati col libro e ✓ del pannello fermo: gli handler di `ReaderTypeset` non aggiornano `configurable`; con "Sincronizza margini" alto/basso si sovrascrivevano | `Typo.setMargins()` aggiorna `configurable` e usa `SetPageTopAndBottomMargin` | "margins stored in configurable" |
| 5 | Minore | Con Appearance installato, doppio re-render e doppio flash a ogni cambio notte | Se Appearance è presente il plugin non ripete il refresh (Appearance lo fa già, e il nostro CSS è incluso) | — |
| 6 | Minore | `AB-05 Link discreti` prevale sul colore link di Appearance | Documentato (spegnere AB-05 se si vuole il colore di Appearance) | — |
| 7 | Minore | Dal pannello/gesto si poteva attivare un tema notte su un fumetto | Su documenti protetti il tema viene memorizzato e applicato alla chiusura | "picking a night theme does not invert it" |
| 8 | Minore | Spegnendo "Temi di lettura" la pagina restava colorata fino alla riapertura | `Themes.disableNow()`: pagina bianca e CSS ricostruito subito | "themes off: white page" |
| 9 | Minore | "Grassetto" è globale ma il peso era applicato solo al libro in cui lo si sceglieva | Sincronizzazione del peso a ogni apertura (`ReaderReady`) | — |
| 10 | Minore | Patch copertine: `getPixel` non controlla i bordi (lettura fuori schermo); gli angoli tagliavano stella collezione, stato e barra di avanzamento | Coordinate limitate; l'arrotondamento ora avvolge il `paintTo` della cornice della copertina, quindi gli indicatori vengono disegnati sopra | sintassi |

## Confermato corretto dal revisore
Tempistica (plugin creati dopo i moduli core e prima di `ReadSettings`: primo render già con tema), override di `getCssText` sull'istanza usato da tutti i chiamanti, `require` pigro dei moduli, pannello (dispatch dei tocchi, `dimen`, `ButtonTable`, `BottomContainer`, tasti, font, pre-inversione notte), nomi ed argomenti di tutti gli eventi, campi Dispatcher e menu, struttura dei preset barra, nessuna dipendenza esterna dalle chiavi del menu di selezione, sintassi CSS conforme a `css_tweaks.lua`, nessuna sovrapposizione con Bookshelf/ProjectTitle.

## Verifica aggiuntiva sulla versione stabile
Controllo file per file di **v2026.07.1**: tutte le API presenti tranne `highlight_custom_colors` (solo master). Aggiunto un percorso alternativo: colori applicati in memoria a `Blitbuffer.HIGHLIGHT_COLORS`, che la stabile legge al momento del disegno.

## Prova sul dispositivo (1.0.0 → 1.1.0)
Dalle foto del Kindle Colorsoft e da uno screenshot di Apple Books:

| Osservato | Causa (dal sorgente; da riconfermare sul dispositivo) | Correzione 1.1.0 |
|---|---|---|
| Barra di stato tagliata in basso | causa probabile: contenitore del footer alto 14 (`DMINIBAR_CONTAINER_HEIGHT`), insufficiente per l'altezza di riga di Inter: il testo usciva dal bordo | contenitore 26, margine inferiore 10, testo grigio 12 |
| Numero e titolo del capitolo sottolineati | sono link nell'EPUB; `AB-05` forzava la sottolineatura | link colorati dal tema, mai sottolineati (come Apple) |
| Manca il titolo in alto | KOReader non ha un'intestazione centrata | nuova intestazione "Titolo · Capitolo" (richiesta dell'utente) |
| Pagina che in foto appare grigia | da accertare: luce frontale alta e bilanciamento del bianco della fotocamera, oppure rendering a colori spento | menu "Diagnostica colori" che mostra se la pagina è davvero renderizzata a colori |
| Tema scuro caldo di Apple Books | — | tema "Calmo notte" con i colori misurati (#423B30 / #F9ECDB / #009DDC) |

### 1.2.0 (seconda foto dal dispositivo)
| Osservato | Causa (verificata nel sorgente) | Correzione |
|---|---|---|
| Fascia bianca sotto il testo | `ReaderFooter:updateFooterContainer` crea la barra su un `FrameContainer` con `background = COLOR_WHITE` fisso (master e v2026.07.1) | sfondo della barra = colore della pagina, riapplicato a ogni ricostruzione e cambio tema |
| Testo della barra poco leggibile | grigio #888 a 12 | #333 a 14 |
| Intestazione assente | margine superiore del libro troppo stretto: il plugin la nasconde per non coprire il testo | margine superiore portato a 35 una sola volta, con notifica |

### 1.4.0 (accortezze) — verifiche nel sorgente
- Il plugin "Calore automatico" cambia la modalità notte chiamando `DeviceListener:onSetNightMode()` direttamente, senza evento `SetNightMode`: senza intervento i colori del tema sarebbero rimasti quelli del giorno. Il plugin ora ascolta `AutoNightModeActivated` e ridisegna solo se lo stato notte è davvero cambiato (quell'evento arriva a ogni passo di calore).
- I colori personalizzati del font dei menu usano l'impostazione nativa `fontmap` (`reader.lua`, presente in stabile e master): nessuna patch.
- `highlight_custom_colors` resta disponibile solo nel master (vedi sopra).

### 1.5.0 — calibrazione con le foto del dispositivo
| Osservato (stessa foto, confronto tra campioni) | Correzione |
|---|---|
| Seppia E-Ink livelli 1-5 quasi identici e grigiastri | nuova scala L\* 96 → 91, C\* 12 → 35, tinta 85-89° |
| Carta e Calmo poco distinguibili dal bianco | croma alzata (#FDF2E2, #F7E6C8) |
| Calmo notte (#423B30) reso grigio neutro | #4D3D2C (croma 14) |
| Giallo evidenziazione quasi invisibile | #FFCC00 |
| Riquadri della scala di grigi visibili nella pagina successiva | refresh completo 4 (giorno) / 3 (notte) |
| Libre Baskerville: testo normale in corsivo | `LibreBaskerville-Italic.ttf` si dichiara Regular nei flag OS/2: rimosso |
| Corretti: altri 6 font, 10 toni di grigio, intestazione nascosta sulle aperture di capitolo, verde/blu/rosa/viola | — |

### 1.6.0
- Lampo nero al cambio pagina: è il refresh completo E-Ink. Cause verificate nel sorgente: promozione ogni `FULL_REFRESH_COUNT` pagine (`uimanager.lua` `_refresh`), confini di capitolo e seconda pagina del capitolo (`readertoc.lua` `onPageUpdate`), pagine con immagini ≥ 7,5 % (`readerview.lua` `paintTo`). Il profilo 4/3 della 1.5.0 era troppo frequente per l'utente: tre profili, predefinito Bilanciato 8/6 senza lampo sulla seconda pagina del capitolo.
- Indice: eventi nativi `ShowToc` / `ShowBookmark` e azione Dispatcher `toc` (presenti in stabile e master).

### 1.6.1 — lampo azzurro/rosa (video dal dispositivo)
- Fotogrammi del video: a ogni pagina con un'immagine lo schermo passa per azzurro e poi rosa. Causa nel sorgente: immagini ≥ 7,5 % → `dialog.dithered = true` (`readerview.lua`) → sul pannello Kaleido il driver promuove a GLRC16/GCC16 (`framebuffer_mxcfb.lua`), waveform a colori che lampeggiano con i colori complementari della pagina, più visibili con la Seppia calda della 1.5.0.
- Regressione mia: i profili della 1.4.0-1.6.0 rimettevano sempre `refresh_on_pages_with_images` a "acceso".
- Correzione: Bilanciato/Minimo spengono il lampo sulle immagini; nuova opzione (spenta) "Lampo a colori sulle pagine con immagini" che, solo per i libri crengine, toglie il suggerimento `dithered` dopo il disegno della pagina. Fumetti e PDF invariati.

### 1.7.0 / 1.7.1 — test passo passo sul dispositivo
| Test | Risultato |
|---|---|
| A: KOReader ripristinato, plugin spento | refresh normale ogni ~6 pagine |
| B: minimal, solo temi (Seppia) | lampo tornato |
| C: minimal, tema Originale (bianco) | refresh normale (dopo 3, poi dopo 5 pagine) |
| D: minimal, Seppia E-Ink livello 1 (la più pallida) | lampo **a ogni pagina** |

Conclusione: qualsiasi sfondo colorato fa lampeggiare ogni cambio pagina su questo Colorsoft. Ipotesi dal sorgente del driver: pagina RGB a colori aggiornata con GLR16 (waveform in grigi) invece di GLRC16. 1.7.1: opzione sperimentale "Pagine colorate senza lampo" che imposta il suggerimento `dithered` sulle pagine con tema colorato (→ GLRC16), solo con pannello Kaleido e rendering a colori attivo.

### Esito finale dei test sul dispositivo
| Test | Configurazione | Risultato |
|---|---|---|
| H | nightly + Seppia + modalità a colori GLRC16 | lampo a ogni pagina |
| I | nightly + Seppia, senza correzione | lampo a ogni pagina |
| J | nightly + Seppia + cambio pagina GL16 | non riportato; l'utente ha scelto di togliere i colori |

**Decisione (v2.0.0):** la pagina del libro resta neutra; la Seppia usa la luce frontale calda. Rimossi gli esperimenti GLRC16/GL16 e i temi di prova. Le evidenziazioni colorate restano (scelta esplicita dell'utente): sulle pagine che le contengono KOReader può comunque usare le modalità a colori del pannello.

Stato finale v2.0.0: sintassi 15/15 file, **114/114 test** superati. **Confermato dall'utente sul Kindle Colorsoft (KOReader nightly): nessun lampo a ogni pagina.** Restano da verificare sul dispositivo i punti della sezione B-D di `09-checklist-test.md`.
