# Matrice di compatibilità (LibriMela 4.10)

Aggiornata al 13/12/2026. Ogni riga dice **dove** è stata fatta la prova:

- **T**: test automatici (LuaJIT 2.1 con `lupa`, KOReader simulato), a ogni commit e nella CI;
- **E**: emulatore di KOReader su PC (WSL, profilo di prova isolato);
- **H**: controllo dei metodi di KOReader agganciati dagli hook (`tools/koreader-hooks.txt`) sul
  sorgente di ogni versione: job `koreader-hooks` della CI (`tools/check_koreader_hooks.py`);
- **K**: Kindle reale, prove dell'utente;
- **—**: non provato.

Nessuna riga «E» vale come prova sul Kindle.

## KOReader

| Versione | Stato | Dove | Note |
|---|---|---|---|
| v2026.07.2 (emulatore 2026.07.2-363) | supportata | T, E, H | tutte le release 4.x sono provate nell'emulatore con questa versione |
| v2026.03, v2026.07, v2026.07.1 | supportate: stabili degli ultimi 12 mesi (D83), minimo v2026.03 | H | elenco in `tools/koreader-versions.txt`; non provate nell'emulatore |
| Versione installata sul Colorsoft dell'utente | in uso | K | versioni di LibriMela provate: `docs/development/CHECKPOINT.md`, «Prove sul Kindle» |
| v2025.08, v2025.10 | non più dichiarate (più di 12 mesi) | H, una volta l'08/12/2026 | i metodi agganciati c'erano ancora; non controllate dalla CI |
| Nightly successive | non provate | — | le parti che modificano menu e finestre sono in `pcall` e, se un'API manca, resta il widget di KOReader |

LuaSec di KOReader fino a 2026.07 non controlla il nome host del certificato: vedi
[SECURITY.md](../SECURITY.md).

## Dispositivi e schermo

| Caso | Stato | Dove | Note |
|---|---|---|---|
| Kindle Colorsoft, 1272×1696, 300 dpi, verticale | riferimento | T, E, K | |
| Orientamento orizzontale | supportato | E | Home, Libreria, Altro, Cerca, Esplora (foto `ui-audit/g1/`) |
| Colore spento («Resa dei colori» off) | supportato | E | schermate e copertine in grigi (4.8.1) |
| «Correzione colori» (4.10.28, D90) | da provare | T, E | Media di partenza (scelta dell'utente); dalla 4.10.29 decisa pagina per pagina (solo le pagine a colori hanno waveform a colori e lampo); dalla 4.10.30 giudicata sui pixel originali, la carta ingiallita o seppia non conta come colore e la saturazione va solo alle pagine a colori; dalla 4.10.31 nessun rendering in più per pagina, i fondi pastello restano a colori e le frange dello scanner non contano; dalla 4.10.32 le carte azzurrine, rosate o seppia scura uniformi non contano come colore, il verdetto non cambia con la saturazione e con i riquadri si ridisegna solo la prima pagina a colori dopo una grigia; dalla 4.10.34 riconoscimento prudente (nel dubbio bianco e nero: le carte tinte, anche con le bande dello zoom «Pagina intera» o i bordi dello scanner, non contano; i colori tenui possono restare grigi) e «Questo libro: automatico / a colori / bianco e nero»; misure nell'emulatore con la copia del Kindle e con la simulazione Colorsoft in CHECKPOINT; la resa vera si vede solo sul Colorsoft |
| «Correzione colori» su KOReader v2026.03 | limitata, senza errori | H | la saturazione delle pagine e delle copertine (`adjustSaturation`) arriva in KOReader dopo la v2026.03 (base 4d5e13ee, 23/05/2026): lì Leggera non cambia niente e Media dà solo il waveform a colori sulle pagine a colori |
| Modalità notte | supportata | E | Home, Libreria, Controlli (`ui-audit/after/emu-A09x`) |
| Pannello Aa di un fumetto più alto dello schermo (4.10.36, D96) | supportato | E | giorno e notte con la simulazione Colorsoft: titolo e ✕ restano, il resto scorre; dalla 4.11.1 (D99) una scelta lascia le righe dove sono (provato di notte); sul Kindle da provare |
| «‹» subito sotto la barra di stato (4.11.1, D99) | supportato | E | il tocco sul bordo alto di «‹» in Statistiche torna ad Altro; in Altro lo spazio sotto la barra apre ancora i Controlli; sul Kindle da provare |
| Ritorno alla Home dalla casetta di un libro (4.10.36, D92, K-1) | supportato | E | un solo refresh `full` GCC16 al posto di GC16 più GCC16; sul Kindle da provare |
| Kindle Paperwhite 5 (1236×1648) | supportata come risoluzione | E | Home, Libreria, Altro, Cerca; schermo in bianco e nero **non** provato |
| Altri dispositivi KOReader (Kobo, PocketBook, Android) | non provati | — | nessun codice specifico del Kindle tranne l'aggiornamento di KOReader in *Altro › Aggiornamenti* |
| Sospensione e ripresa, rete assente, batteria scarica | non provati | — | l'emulatore non le riproduce (`KNOWN_LIMITATIONS.md`) |

## Plugin

| Plugin | Versione | Stato | Dove | Note |
|---|---|---|---|---|
| Statistiche (KOReader) | di KOReader | necessario per la schermata Lettura | T, E | il database si legge soltanto |
| Cover Browser (KOReader) | di KOReader | consigliato | T, E | copertine della Home e della Libreria. La griglia «LibriMela» non si applica più dalla 4.10.27 (D89); chi l'aveva applicata la toglie con «Ripristina griglia precedente» o «Ripristina tutto» |
| Tascabile E-Ink | 0.36.x e successive | supportato | T, K | dalla 4.10.25 (D89) LibriMela non ha più ripieghi per le versioni prima della 0.36: cartella dei download, righe 1.0 della Content API, «Apri Tascabile» in Aggiornamenti. Provata sul Colorsoft dell'utente con LibriMela 4.10.22 e Tascabile 0.36.1 il 13/12/2026 |
| SimpleUI | — | non più integrato dalla 4.10.23 (D89) | T | dalla 4.10.26 LibriMela non lo considera: se è caricato, Home, tendina e UI API si comportano come se non ci fosse, senza avvisi; non provato con SimpleUI vero. Un `ui_mode = "simpleui"` lasciato dalla 4.10.22 vale come interfaccia nativa |
| Bookshelf | — | non più integrato dalla 4.10.27 (D89): via il tema facoltativo | — | |
| ProjectTitle | — | non considerato | — | dalla 4.10.27 LibriMela non lo rileva più |

## Lingue

| Lingua di KOReader | Stato |
|---|---|
| Italiano | supportata: tutte le schermate di LibriMela sono in italiano; LibriMela completa 77 voci che mancano al catalogo italiano di KOReader |
| Altre | non provate: le schermate di LibriMela restano in italiano |

## Formati

| Formato | Stato | Dove |
|---|---|---|
| EPUB | supportato | T, E |
| PDF | supportato (menu inferiore ridisegnato) | T, E (`ui-audit/after/emu-A07x`) |
| CBZ e capitoli di Tascabile | supportati (fumetti e manga) | T, E (`emu-A08x`) |
| FB2, HTML, TXT, DjVu, CBR | aperti da KOReader come sempre; aspetto di LibriMela non verificato | — |
