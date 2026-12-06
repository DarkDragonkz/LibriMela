# LibriMela per KOReader

*Fino alla 2.2 si chiamava Apple Books Experience.*

Esperienza di lettura ispirata ad Apple Books per **KOReader su Kindle Colorsoft**, senza perdere nessuna funzione avanzata di KOReader. Progetto non affiliato ad Apple Inc.; nessun font o asset proprietario incluso.

## Cosa contiene
| Componente | Dove | Funzione |
|---|---|---|
| `librimela.koplugin` | `koreader/plugins/` | tocco al centro con i controlli di Apple Books, i **6 temi di iOS 26** giorno/notte, «Temi e impostazioni» e «Personalizza tema», barra di stato "7 pagine alla fine del capitolo · 45 di 312" (o solo il numero), Home di SimpleUI in stile Apple Books, menu di selezione in ordine iOS 26, fumetti a colori reali di notte, aggiornamenti da GitHub, backup e ripristino |
| Style tweak `AB-01…06` | `koreader/styletweaks/AppleBooks/` | Gli stessi CSS, usabili anche senza plugin |
| 7 famiglie di font OFL | `koreader/fonts/applebooks/` | Literata, Charis SIL, Source Serif 4, Gelasio, EB Garamond, Libre Baskerville, Inter |
| Patch copertine | `opzionali/patches/` | Angoli arrotondati discreti per Cover Browser |
| Theme pack Bookshelf | `opzionali/bookshelf-theme/` | Home/libreria "Apple Books" per Bookshelf |
| Libro di calibrazione | `opzionali/` | Fase 8: foto e taratura colori sul pannello |

## Aggiornamenti
Dalla 3.0 LibriMela si aggiorna da solo dalle [release di GitHub](https://github.com/DarkDragonkz/LibriMela/releases): LibriMela > Avanzate > Aggiornamenti.
- Il controllo avviene una volta al giorno, solo con il Wi-Fi già acceso.
- L'installazione chiede sempre conferma.
- Il pacchetto viene verificato con SHA-256.
- Se qualcosa va storto, resta la versione di prima.

Le novità di ogni versione sono in [CHANGELOG.md](CHANGELOG.md); per pubblicarne una si crea il tag `vX.Y.Z` (vedi `.github/workflows/release.yml`).

## Documentazione (italiano)
1. [Ricerca e analisi tecnica](docs/01-ricerca-e-analisi-tecnica.md)
2. [Confronto con Apple Books](docs/02-confronto-apple-books.md)
3. [Design system e palette E-Ink](docs/03-design-system.md)
4. [Tipografia](docs/04-tipografia.md)
5. [Architettura e documentazione tecnica](docs/05-architettura-tecnica.md)
6. [Installazione](docs/06-installazione.md)
7. [Disinstallazione e ripristino](docs/07-disinstallazione-e-ripristino.md)
8. [Matrice di compatibilità](docs/08-matrice-compatibilita.md)
9. [Checklist dei test](docs/09-checklist-test.md)
10. [Revisione QA](docs/10-revisione-qa.md)
11. [Home e libreria con Bookshelf, passo passo](docs/11-bookshelf-passo-passo.md)
12. [Test passo passo con la versione minimal](docs/12-test-minimal.md)
13. [Passare a KOReader nightly (Colorsoft e Seppia)](docs/13-nightly-colorsoft.md)
- [Mockup delle schermate](docs/mockup/mockup.html)

## Novità 3.x
LibriMela 3 rifà l'interfaccia sul modello di Apple Books per iOS 26 (piano in [docs/LIBRIMELA-PIANO.md](docs/LIBRIMELA-PIANO.md)):
- 3.0: nuovo nome e aggiornamenti dalle release di GitHub;
- 3.1: tocco al centro, menu a pillole, ⏻ per spegnere o sospendere;
- 3.2: sei temi giorno/notte, «Temi e impostazioni», «Personalizza tema»;
- 3.3: Home di SimpleUI in stile Apple Books;
- 3.4: rifiniture (menu di selezione, barra con solo il numero di pagina).

I dettagli sono in [CHANGELOG.md](CHANGELOG.md).

## Novità 2.2.2
- **Manga a tutto schermo**: nei fumetti la barra di stato ha un'impostazione sua, separata dai libri (pannello «Aa»: «Senza barra (pagina intera)» / «Con barra di stato»; anche in Fumetti e manga). Nascosta, la tavola usa tutta l'altezza; nei libri la barra resta com'è.
- 2.2.1: il pannello «Aa» dei fumetti non è più tagliato ai lati (la didascalia va a capo).

## Novità 2.2.0 — più nativo, fumetti e Tascabile
- **Fumetti e manga di notte senza lampi**: invece di spegnere la modalità notte, il plugin usa l'opzione nativa di KOReader «Inverti documento»: menu scuri, fumetto a colori reali. Con Tascabile non ci sono più due lampi e la notifica a ogni capitolo.
- **Refresh a colori per i fumetti**: con «Colori pieni» ogni pagina nuova usa il waveform a colori Kaleido anche se i libri usano un profilo senza lampi sulle immagini (Fumetti e manga > «Colori pieni: refresh completo a ogni pagina»).
- **Pannello «Aa» per fumetti e manga**: direzione (destra → sinistra per i manga), pagina intera/larghezza/altezza, una pagina/scorrimento, contrasto, colori normali/pieni, colori di notte; nei capitoli di Tascabile, capitolo precedente/successivo.
- **«↶ Indietro»** nel pannello: torna dove eri dopo un link o l'indice (come «Annulla salto pagina»).
- **SimpleUI**: azione rapida «Plugin» → Apple Books (nella libreria riapre l'ultimo libro, nel libro apre «Aa»), icona inclusa; azione gesto `abx_open` anche dalla libreria.
- **Colori delle evidenziazioni nativi su nightly**: la palette passa da sola nelle impostazioni di KOReader, dove puoi rinominare e cambiare ogni colore.
- **Più leggero**: i moduli si caricano solo quando servono; intestazione e «immagini calme» si agganciano solo ai libri; il titolo dell'intestazione si calcola una volta per pagina.
- **Menu riorganizzato**: Tema · Tipografia · Barra di stato e intestazione · Evidenziazioni · Fumetti e manga · Schermo e refresh · Salvaschermo e libreria · Accortezze · Avanzate (gesti, funzioni attive, backup, diagnostica).
- Tolto il codice di conversione dei temi 1.x; diagnostica aggiornata (profilo schermo, refresh, dithering, stato del fumetto).
- Controlli automatici (sintassi + 156 test) in `.github/workflows/ci.yml`.

## Novità 2.1.0
- Barra di stato come su iPhone: a controlli chiusi **solo il numero di pagina**; con un tocco al centro compaiono le pagine alla fine del capitolo e «X di Y». In alternativa la riga completa "7 pagine alla fine del capitolo · 45 di 312".
- Pannello «Aa» ripulito: Indice e Segnalibri, A−/A+ e font (solo quelli installati), temi, Calore (con Seppia), luce, interlinea e margini con gli stessi valori dei profili (il ✓ ora segue il valore in uso), profili e impostazioni. Tolti «Giustifica» (KOReader giustifica già di serie) e «Pagine/Scorrimento»; su PDF e fumetti restano solo i comandi che valgono lì.

## Novità 2.0.0 — sicura per il refresh del Colorsoft
- I test sul dispositivo hanno mostrato che **qualsiasi colore di sfondo della pagina fa lampeggiare il Colorsoft a ogni cambio pagina**. Da ora la pagina usa solo bianco, grigi neutri e nero.
- **Seppia = pagina bianca + luce frontale calda** (5 livelli, «Calore −/+» nel pannello); il calore precedente torna quando cambi tema.
- Temi: Originale, Seppia (luce calda), Quiete, Grigio, Focus, Grassetto, Notte, Nero. I vecchi temi colorati vengono convertiti da soli.
- Link nel colore del testo, segnalibro a nastro grigio scuro.
- Tolti gli esperimenti sul waveform (GLRC16, GL16) e i temi di prova.
- Torna il plugin completo: tutte le funzioni attive come prima (la build minimal resta disponibile per i test).

## Novità 1.7.0
- Ogni funzione si aggancia a KOReader **solo se attiva** all'apertura del libro: una funzione spenta non tocca nulla.
- Tutte le funzioni (anche intestazione, nastro, lampo a colori) sono in «Funzioni attive».
- Build **minimal** (`python -I tools/build.py --minimal`): parte solo con temi e pannello «Aa», per i test passo passo (`docs/12-test-minimal.md`).

## Novità 1.6.1
- **Niente più lampo azzurro/rosa** sulle pagine dei libri con immagini (waveform a colori Kaleido): disattivato di default nei libri, attivabile; fumetti e PDF invariati.
- Corretto: i profili schermo riaccendevano sempre "Aggiorna pagine con immagini"; ora Bilanciato e Minimo lo spengono.

## Novità 1.6.0
- **Indice come Apple Books**: pulsanti «☰ Indice» e «Segnalibri e note» in cima al pannello «Aa», voce «Indice» nel menu Apple Books, gesto opzionale **angolo in alto a sinistra = Indice** (dove Apple Books ha il pulsante). Usa l'indice nativo di KOReader: capitoli e pagine, capitolo corrente evidenziato.
- **Tre profili schermo** contro il lampo nero del refresh: Pulito (4/3), **Bilanciato (8/6, predefinito)**, Minimo lampeggio (12/8, niente lampi ai capitoli).

## Novità 1.5.0 — calibrazione sul Kindle Colorsoft
- Scala Seppia E-Ink ricalibrata sulle foto del dispositivo (croma 12 → 35 invece di 6 → 18): i livelli ora si distinguono e la carta appare calda, non grigia.
- Carta, Calmo e Calmo notte più saturi; giallo delle evidenziazioni E-Ink #FFCC00.
- Refresh completo ogni 4 pagine (3 di notte) contro il ghosting osservato.
- Libre Baskerville: tolto il file corsivo difettoso che faceva apparire in corsivo il testo normale.

## Novità 1.4.0 — Accortezze
- **Profilo schermo E-Ink**: refresh completo periodico, flash ai capitoli e sulle immagini, niente animazioni (dalla 1.6.0 in tre profili).
- **Fine del libro** con scheda di stato (letto, voto, nota), come Apple Books.
- **Intestazione nascosta sulla prima pagina del capitolo**.
- **Segnalibro a nastro** rosso al posto dell'orecchia triangolare.
- **Tema notte automatico** con il plugin di sistema "Calore automatico e modalità notte" (menu incorporato; i temi lo seguono).
- **Esporta evidenziazioni e note** in Markdown.
- **Dizionario italiano** (reader.dict Italian, dal downloader di KOReader) e **Wikipedia in italiano**.
- **Menu in font Inter** (impostazione nativa `fontmap`, riavvio richiesto).
- Guida passo passo **Bookshelf** (`docs/11-bookshelf-passo-passo.md`).

## Novità 1.3.0
- Salvaschermo con la copertina del libro che stai leggendo, senza la scritta "A riposo" (Apple Books > Salvaschermo; incluso nella Configurazione consigliata). Usa le impostazioni native di KOReader, con backup.

## Novità 1.2.0
- La barra di stato prende il colore della pagina (niente più fascia bianca).
- Testo di barra e intestazione più grande (14) e più scuro (#333).
- L'intestazione "Titolo · Capitolo" non resta più nascosta: se il margine superiore è troppo stretto viene portato a 35 (una volta, salvato col libro).

## Novità 1.1.0
- Barra di stato non più tagliata, testo grigio.
- Intestazione in alto "Titolo del libro · Capitolo" (attivabile, 3 modalità).
- Link e titoli-link colorati come Apple Books, senza sottolineatura.
- Nuovo tema "Calmo notte" misurato su Apple Books; pannello «Aa» con 11 temi.
- Margini dei profili più vicini ad Apple Books; menu "Diagnostica colori".

## Per gli sviluppatori
```
python -I tools/luacheck_syntax.py <cartella-con-lupa> src
python -I tools/run_tests.py <cartella-con-lupa> src/koreader/plugins/librimela.koplugin
python -I tools/build.py
```
Licenza: GPL-3.0-or-later (la patch copertine deriva da un lavoro GPL-3.0 di Euphoriyy). Font: SIL OFL 1.1, licenze accanto ai file.
