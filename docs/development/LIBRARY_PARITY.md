# Parità funzionale della Libreria unificata

Verifica del 07/12/2026 (LibriMela 4.10.3, Tascabile 0.13.0 nel profilo isolato dell'emulatore).
Riferimenti: i requisiti «Libreria unificata» della specifica 4.0, il file manager di KOReader
(menu di un libro) e la Libreria di SimpleUI (`SIMPLEUI_PARITY.md`).

Legenda delle prove: **T** test automatico, **E** emulatore (foto in `ui-audit/d7/`), **K** Kindle.

## Contenuti nello stesso elenco

| Requisito | Stato | Prova |
|---|---|---|
| Libri locali (EPUB, PDF…) | sì: Tutti · Libri | E `emu-D7-libreria-parita` |
| Manga e comics locali (CBZ, CBR) | sì: Manga · Comics, «Categoria…» per correggere | E `emu-D7-libreria-manga` |
| Serie di Tascabile salvate nella libreria | sì, voci del provider (Content API) | E `emu-D7-libreria-manga` |
| Scaricate e solo online distinte | sì: «Scaricato» / «Solo online», filtro «Solo offline» | E, T |
| Ogni serie una sola volta | sì: i capitoli di un provider non sono libri (`owns` del provider, non il nome del file) | E (One Piece una volta, i suoi CBZ no), T |
| Stessa serie da due fonti | due voci, una per fonte (identità `provider:source:id` di Tascabile) | E (Berserk MangaWorld e WeebCentral) |
| Nessun documento finto, nessun CBZ spostato o rinominato | sì: voci `Data.EXT` in memoria; nessuna scrittura sui file | T |
| Percentuale di una serie = capitolo corrente | sì: «Cap. 180 · 25%» dal provider (`R.progress`) | E, T |

## Azioni su un libro (confronto con il file manager di KOReader)

| Azione di KOReader | Libreria di LibriMela | Prova |
|---|---|---|
| Apri | «Apri» e tocco sulla riga | E |
| Informazioni sul libro | «Informazioni sul libro» (finestra di KOReader) | E |
| Stato: In lettura · In pausa · Terminato | **aggiunto in 4.10.3**: «Stato…», con la spunta sullo stato attuale; scrive solo `summary.status` come KOReader | T, E `emu-D7-libreria-stato-1…4` |
| Raccolte e Preferiti | «Aggiungi/Togli dai Preferiti», «Raccolte…» (file delle raccolte di KOReader) | E |
| Mostra nella cartella | «Mostra nella cartella» (file manager di KOReader) | E |
| Elimina, rinomina, sposta, azzera le impostazioni del libro | **non in LibriMela, per scelta**: azioni che possono perdere dati; si fanno da «Mostra nella cartella» nel file manager di KOReader | — |
| Serie del provider | il menu del provider (Riprendi dal capitolo, scheda della serie, novità…) | E `emu-D7-libreria-serie-azioni` |

## Elenco

| Funzione | Stato | Prova |
|---|---|---|
| Ordine (recenti, titolo, autore, aggiunti…) | sì, foglio «Ordina» | E, T |
| Filtri (stato, formato, raccolta, fonte, offline, capitoli nuovi) | sì, foglio «Filtri» | E, T |
| Ricerca per titolo, autore, serie | sì, lente; «Nei file (KOReader)» per la ricerca di KOReader | E, T |
| Griglia 3/4/5 ed elenco | sì | E |
| Pagine e gesti (scorrimento, tasti pagina) | sì | E |
| Librerie grandi | fino a 10000 file (Fase E) | E (10000 titoli), T |

## Non verificato

- Kindle reale (tutte le righe).
- Tascabile 0.20 o successiva nella Libreria: le sue azioni nuove (Content API 1.1) sono provate
  dalla sessione di Tascabile, non qui.
