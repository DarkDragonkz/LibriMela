# LibriMela per KOReader

Un'interfaccia di lettura ispirata ad Apple Books per **KOReader**, pensata per il **Kindle
Colorsoft** e utilizzabile su ogni dispositivo con KOReader v2026.03 o successivo. Aggiunge una
Home, una Libreria, statistiche di lettura e un aspetto curato per i menu, senza togliere nessuna
funzione di KOReader.

Progetto indipendente, non affiliato ad Apple Inc. Non contiene font, icone o altri materiali di
Apple: i caratteri sono liberi (SIL Open Font License) e le icone sono disegnate per LibriMela.

| Home | Libreria | Nel libro | Altro |
|---|---|---|---|
| ![Home con «Continua a leggere», scaffali e obiettivo del giorno](docs/immagini/home.png) | ![Libreria in elenco con filtri e raccolte](docs/immagini/libreria.png) | ![Tendina in alto nel libro con luce, calore e avanzamento](docs/immagini/tendina.png) | ![Schermata Altro con statistiche, cronologia e impostazioni](docs/immagini/altro.png) |

*Schermate dall'emulatore di KOReader, con libri di prova e il libro di calibrazione di LibriMela.*

## Cosa fa

- **Home**: «Continua a leggere», scaffali Recenti · Da leggere · Aggiunti, raccolte, obiettivo
  del giorno e giorni di fila.
- **Libreria**: tutti i libri della cartella, a griglia o in elenco; schede Libri · Manga · Comics;
  filtri per stato, formato, disponibilità e raccolta; ordine per titolo, autore, data e lettura
  recente; menu ⋯ su ogni libro.
- **Lettura e statistiche**: minuti di oggi, ultimi 7 giorni, calendario, libri più letti, libri
  finiti nell'anno, obiettivi. I numeri vengono dal database delle statistiche di KOReader.
- **Nel libro**: tendina dall'alto con luce, calore, Wi-Fi e notte; menu in basso ridisegnato;
  sei temi giorno e notte; barra di stato «7 pagine alla fine del capitolo · 45 di 312»; ricerca
  nell'indice e nelle annotazioni; fumetti a colori reali anche di notte.
- **Altro**: statistiche, cronologia, raccolte, Wi-Fi e luce, spegnimento, impostazioni e file
  manager di KOReader, aggiornamenti.
- **Con [Tascabile E-Ink](https://github.com/DarkDragonkz/Tascabile-E-Ink)** (facoltativo): serie e
  capitoli nella Libreria e nelle statistiche, scheda Esplora nella barra in basso.

## Tre modi di usarlo

Si sceglie in *menu in alto › Impostazioni (ingranaggio) › LibriMela › Home e interfaccia*:

| Modo | Cosa cambia |
|---|---|
| Home LibriMela (autonoma) | Home, Libreria, Cerca e Altro con la barra in basso; menu e finestre di KOReader con l'aspetto di LibriMela (ogni parte si può spegnere). |
| Home di SimpleUI con i moduli LibriMela | Come la 3.x: serve il plugin SimpleUI installato. |
| Interfaccia nativa di KOReader | Nessuna Home; LibriMela non tocca menu, finestre ed elenchi di KOReader e lascia attive solo le funzioni di lettura (temi, barra di stato, segnalibro) e le traduzioni. |

Dopo l'installazione resta l'interfaccia nativa finché non ne scegli un'altra.

## Installazione

1. Scarica `LibriMela-vX.Y.Z.zip` dall'[ultima release](https://github.com/DarkDragonkz/LibriMela/releases/latest).
2. Collega il Kindle al computer e copia la cartella `koreader` dello ZIP nella radice del Kindle,
   unendola a quella che c'è già.
3. Avvia KOReader e scegli l'aspetto in *LibriMela › Home e interfaccia*.

Istruzioni complete, controllo dell'hash e soluzione dei problemi:
[docs/06-installazione.md](docs/06-installazione.md).

## Aggiornamenti

Dopo la prima installazione non serve più copiare file: *Altro › Aggiornamenti* (o *LibriMela ›
Avanzate › Aggiornamenti › Controlla ora*).

- Il controllo automatico avviene al massimo una volta al giorno e solo con il Wi-Fi già acceso.
- L'installazione chiede sempre conferma e mostra le novità.
- Il pacchetto arriva da GitHub su HTTPS con il certificato verificato, e il suo SHA-256 deve
  coincidere con quello pubblicato.
- Si installano solo archivi ZIP con file e cartelle ordinari, entro limiti di numero e dimensione.
- La versione precedente resta in `librimela.koplugin.old`. Se l'installazione non riesce, viene
  rimessa al suo posto.

Limiti noti di questo sistema: [SECURITY.md](SECURITY.md).

## I tuoi dati

LibriMela non modifica libri, avanzamento, note, evidenziazioni, segnalibri né il database delle
statistiche (`statistics.sqlite3`), che legge soltanto. Le sue impostazioni stanno in
`koreader/settings/librimela.lua`. Al primo avvio salva una copia delle impostazioni di KOReader
che cambia, in `koreader/settings/librimela_backup/`.

## Disinstallazione

*LibriMela › Avanzate › Backup e ripristino › Ripristina tutto e disattiva il plugin…*, poi
cancella le cartelle elencate in
[docs/07-disinstallazione-e-ripristino.md](docs/07-disinstallazione-e-ripristino.md).

## Compatibilità e stato delle prove

Dispositivo di riferimento: Kindle Colorsoft (1272×1696, 300 dpi). Ogni versione è provata con i
test automatici e nell'emulatore di KOReader; le prove sul Kindle sono dell'utente e sono indicate
versione per versione. Dettagli: [docs/08-matrice-compatibilita.md](docs/08-matrice-compatibilita.md).

## Documentazione

| Per chi usa LibriMela | Per chi lo sviluppa |
|---|---|
| [Installazione](docs/06-installazione.md) | [Architettura](docs/development/ARCHITECTURE.md) |
| [Disinstallazione e ripristino](docs/07-disinstallazione-e-ripristino.md) | [Stato del lavoro](docs/development/CHECKPOINT.md) |
| [Compatibilità](docs/08-matrice-compatibilita.md) | [Limiti noti](docs/development/KNOWN_LIMITATIONS.md) |
| [Design e palette E-Ink](docs/03-design-system.md) | [API per altri plugin](docs/development/UI_API.md), [contenuti](docs/development/CONTENT_API.md) |
| [Tipografia](docs/04-tipografia.md) | [Prossimi passi](docs/development/NEXT_TASKS.md), [decisioni](docs/development/DECISIONS.md) |
| [Novità di ogni versione](CHANGELOG.md) | [Come contribuire](CONTRIBUTING.md) |

I documenti della 3.x (piano iniziale, analisi, guida a Bookshelf) e i report della 4.x fino alla
4.10.10 (test, revisioni, release) sono in [docs/archivio/](docs/archivio/).

## Licenza

LibriMela è software libero: GPL-3.0-or-later ([LICENSE](LICENSE)). Font e altre parti di terzi:
[THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md). Segnalazioni di sicurezza: [SECURITY.md](SECURITY.md).
