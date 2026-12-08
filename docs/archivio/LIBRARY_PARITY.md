# Parità funzionale della Libreria unificata

Verifica del 07/12/2026: LibriMela 4.10.3 con Tascabile 0.13.0, poi LibriMela 4.10.6 con **Tascabile
0.22.1** (missione di finalizzazione, G1), sempre nel profilo isolato dell'emulatore e con un
gateway di prova (mai quello personale dell'utente).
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
| Serie di Tascabile 0.22.1 | azioni dichiarate dal provider (Content API 1.1): Riprendi #N · %, Aggiungi ai preferiti, Scarica capitoli…, Apri la scheda della serie, Stato di lettura…, Togli dalla Libreria (con conferma, sempre in fondo) | E `ui-audit/g1/emu-G1-c3-libreria-menu`, `emu-G1-c3-home-menu` |

## Elenco

| Funzione | Stato | Prova |
|---|---|---|
| Ordine (recenti, titolo, autore, aggiunti, aggiornati) | sì, foglio «Ordina»; «Aggiornati» con `updated_time` di Tascabile 0.28.0 (4.10.10) | E, T |
| Filtri (stato, formato, raccolta, fonte, offline, capitoli nuovi) | sì, foglio «Filtri» | E, T |
| Ricerca per titolo, autore, serie | sì, lente; «Nei file (KOReader)» per la ricerca di KOReader | E, T |
| Griglia 3/4/5 ed elenco | sì | E |
| Pagine e gesti (scorrimento, tasti pagina) | sì | E |
| Librerie grandi | fino a 10000 file; oltre, una riga lo dice (G3) | E (10000 e 12000 file), T |
| Filtro «Scaricati» (Tascabile 0.22.1) | libri sul dispositivo e serie con capitoli scaricati o importati, come il Download Manager di Tascabile | E `ui-audit/g1/emu-G1-lm055-*`, `emu-G1-filtri-scaricati`, T |
| Preferiti di Tascabile | il filtro «Preferiti» comprende le serie preferite in Tascabile | E, T |

## Non verificato

- Kindle reale (tutte le righe).
- Azioni di Tascabile 0.28.0 «Segna tutto come letto / non letto» ed «Elimina capitoli scaricati (N)…»:
  menu e conferma visti nell'emulatore, azione non eseguita; l'esecuzione è coperta dai test di
  Tascabile (`KNOWN_LIMITATIONS.md` T-04).
- Azioni distruttive sui file locali: escluse per scelta (EX-15).

## Riconciliazione con Tascabile 0.28.0 (4.10.10)

Le due Librerie restano indipendenti: Tascabile mantiene la sua, LibriMela mostra le serie che
Tascabile esporta. Con la 0.28.0 il fornitore esporta anche `updated_time`, il nome «File locali»
e le azioni «Segna tutto come letto / non letto» ed «Elimina capitoli scaricati (N)…». Gli ordini
di Tascabile (`last_read`, `title`, `updated`, `added`, `unread`, `source`) hanno un equivalente in
LibriMela, tranne «non letti» e «fonte», coperti dai filtri «Stato» e «Fonte». Il dettaglio per
voce è in `KNOWN_LIMITATIONS.md` §5.
