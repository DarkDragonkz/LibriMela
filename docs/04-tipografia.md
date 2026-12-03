# 04 · Tipografia

## Font di Apple Books e alternative
Apple Books offre (a seconda della versione) Original (font dell'editore), Athelas, Charter, Georgia, Iowan Old Style, New York, Palatino, San Francisco, Seravek, Times New Roman. **Sono tutti proprietari** (Apple, Monotype, Bitstream/Apple, Linotype): **non vengono distribuiti**. Ogni font incluso nel pacchetto è sotto **SIL Open Font License 1.1**, scaricato dalla fonte ufficiale, con la licenza accanto ai file (`koreader/fonts/applebooks/<famiglia>/`).

Valutazioni: proprietà di disegno documentate dai progettisti + esperienza tipografica generale **[A]**; la resa sul Colorsoft va verificata con il libro di calibrazione **[D]**. "Somiglianza" = quanto ricorda il font Apple corrispondente.

| Font | Classe | Altezza x | Tratti / contrasto | Densità | Lettura lunga | Somiglianza Apple | Resa E-Ink attesa | Licenza / incluso |
|---|---|---|---|---|---|---|---|---|
| **Literata** | serif per schermi (Google Play Libri) | alta | robusti, contrasto moderato | media | ottima | New York / Iowan | **ottima** (nato per e-reader) | OFL · **sì** |
| **Charis SIL** | serif, derivato da Bitstream Charter | alta | robusti, contrasto basso | compatta | ottima | **Charter** (quasi identico) | ottima | OFL · **sì** |
| **Source Serif 4** | serif transizionale | media-alta | moderati | media | molto buona | New York | molto buona | OFL · **sì** |
| **Gelasio** | serif, metrico compatibile Georgia | alta | robusti | media | molto buona | **Georgia** | molto buona | OFL · **sì** |
| **EB Garamond** | Garamond rinascimentale | **bassa** | sottili, contrasto alto | ariosa | buona a corpo grande | Athelas/Garamond | discreta: aumentare peso (+0,5) | OFL · **sì** |
| **Libre Baskerville** | Baskerville ottimizzato schermo | alta | contrasto medio-alto | **larga** | buona | **Baskerville** | buona | OFL · **sì**, senza il file corsivo (vedi sotto) |
| **Inter** | sans grotesk | molto alta | uniformi | media | buona | **San Francisco** | ottima | OFL · **sì** |
| New York | serif Apple | alta | moderati | media | ottima | — | — | proprietario · no |
| Iowan Old Style | serif veneziano | media | robusti | media | ottima | — | — | proprietario · no |
| Georgia | serif per schermi | alta | robusti | media | ottima | — | — | proprietario · no |
| Palatino | serif umanista | media | moderati | ariosa | molto buona | — | — | proprietario · no (alternativa libera: TeX Gyre Pagella, non inclusa) |
| Bookerly | serif Amazon | alta | robusti | media | ottima | — | è già sul Kindle ma **non** riutilizzabile legalmente al di fuori del sistema Amazon | proprietario · no |
| San Francisco | sans Apple | alta | uniformi | media | buona | — | — | proprietario · no |

Nomi di famiglia verificati leggendo la tabella `name` dei file (KOReader seleziona per nome): `Literata`, `Charis SIL`, `Source Serif 4`, `Gelasio`, `EB Garamond`, `Libre Baskerville`, `Inter` **[V-codice]**. **Libre Baskerville, verificato sul dispositivo (v1.5.0):** il testo normale appariva in corsivo. Causa, letta nel file: `LibreBaskerville-Italic.ttf` (upstream attuale) ha famiglia "Libre Baskerville Italic", sottofamiglia "Regular", flag OS/2 *regular* acceso e *italic* spento, quindi viene registrato come un secondo Regular. Il file è stato tolto (nessuna modifica ai font, licenza OFL rispettata): KOReader ricava il corsivo da quello regolare. Se hai già installato una versione precedente, **cancella `koreader/fonts/applebooks/libre-baskerville/LibreBaskerville-Italic.ttf`** dal Kindle: la copia dello ZIP non elimina i file vecchi.

## Configurazione predefinita (profilo "Classico")
Literata 22 · interlinea 120 % · margini laterali 40, superiore 45 (ospita l'intestazione), inferiore 20 · spaziatura parole 95/75 (predefinita KOReader) · giustificato · sillabazione automatica (italiano come lingua di riserva) · rientro 1,2 em senza spazio tra paragrafi · titoli centrati.

| Profilo | Font | Corpo | Interlinea | Margini L/R | Quando |
|---|---|---|---|---|---|
| Classico | Literata | 22 | 120 % | 40 | uso quotidiano, stile Apple Books |
| Compatto | Charis SIL | 20 | 105 % | 20 | romanzi lunghi, più testo per pagina |
| Arioso | Source Serif 4 | 22 | 125 % | 55 | saggistica, lettura rilassata |
| Accessibile | Literata | 28 | 120 % | 25 | vista stanca, luce scarsa |

Il profilo si applica al libro aperto; **tenendolo premuto** diventa il predefinito per i libri nuovi (i valori precedenti vengono salvati).

## Suggerimenti E-Ink
- Se il testo appare sottile: *Peso font* +0,5 (oppure tema "Grassetto"), non aumentare il contrasto gamma oltre il secondo livello (introduce aliasing).
- Hinting font: lasciare il predefinito di KOReader (2).
- Con EB Garamond usare corpo ≥ 24.
