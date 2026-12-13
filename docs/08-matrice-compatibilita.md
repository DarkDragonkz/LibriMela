# Matrice di compatibilità (LibriMela 4.10)

Aggiornata all'08/12/2026. Ogni riga dice **dove** è stata fatta la prova:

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
| Modalità notte | supportata | E | Home, Libreria, Controlli (`ui-audit/after/emu-A09x`) |
| Kindle Paperwhite 5 (1236×1648) | supportata come risoluzione | E | Home, Libreria, Altro, Cerca; schermo in bianco e nero **non** provato |
| Altri dispositivi KOReader (Kobo, PocketBook, Android) | non provati | — | nessun codice specifico del Kindle tranne l'aggiornamento di KOReader in *Altro › Aggiornamenti* |
| Sospensione e ripresa, rete assente, batteria scarica | non provati | — | l'emulatore non le riproduce (`KNOWN_LIMITATIONS.md`) |

## Plugin

| Plugin | Versione | Stato | Dove | Note |
|---|---|---|---|---|
| Statistiche (KOReader) | di KOReader | necessario per la schermata Lettura | T, E | il database si legge soltanto |
| Cover Browser (KOReader) | di KOReader | consigliato | T, E | copertine; la griglia «Apple Books» si ripristina dal menu |
| Tascabile E-Ink | 0.28.0 | supportato | T, E | Libreria con «Aggiornati», azioni «Segna tutto come letto / non letto» ed «Elimina capitoli», Esplora; aggiornamenti dall'app nei due ordini con LibriMela 4.10.10 (`ui-audit/d7/emu-D7-aggiorna-41010-*`) |
| Tascabile E-Ink | 0.22.1 | supportato | T, E | Libreria, filtri «Scaricati» e «Solo offline», statistiche, Esplora, aggiornamenti (G1, `ui-audit/g1/`) |
| Tascabile E-Ink | 0.13.0 | supportato (funzioni ridotte) | T, E | le novità delle API successive restano spente |
| SimpleUI | — | non più integrato dalla 4.10.23 (D89) | T | se è caricato, la Home di LibriMela non parte e un avviso dice di spegnerlo; un `ui_mode = "simpleui"` lasciato dalla 4.10.22 vale come interfaccia nativa |
| Bookshelf | 6.6.1 | tema facoltativo (`opzionali/`) | E (3.x) | non va usato insieme alla Home di LibriMela |
| ProjectTitle | — | non supportato insieme a Cover Browser | — | |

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
