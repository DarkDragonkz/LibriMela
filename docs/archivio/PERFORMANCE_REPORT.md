# Prestazioni della Libreria — rapporto G3

Aggiornato: 07/12/2026, codice dopo la 4.10.7 (`main`). Tutte le misure sono **su PC**. Il
Kindle Colorsoft non è stato misurato: i tempi del PC non si possono trasferire al Kindle,
e questo rapporto non lo fa.

## In breve

- Con 10 000 libri la scansione della cartella e l'ordinamento restano sotto 0,5 s sul PC,
  anche alla prima lettura.
- Oltre il limite di 10 000 file, o oltre 8 livelli di cartelle, la Libreria ora **lo dice**
  invece di tacere. Prima i file in più sparivano senza avviso.
- **Indice persistente: non introdotto.** Le misure non lo giustificano, e un indice su disco
  aggiungerebbe il rischio di elenchi non aggiornati. La decisione va rivista con le misure del
  Kindle (procedura sotto).

## Metodo

| Voce | Valore |
|---|---|
| Macchina | PC con AMD Ryzen 7 3800XT (16 thread), Windows 11, WSL Ubuntu 24.04, disco del file system di WSL |
| Interprete | LuaJIT di KOReader 2026.07.2-363 (`./luajit` dell'istanza isolata `lm-inst`) |
| Codice | `Data.scanBooks` e `Data.arrange` di LibriMela, caricati da `tools/bench_library.lua` con logger e impostazioni finti |
| Libreria finta | file `.epub` vuoti in cartelle Autore/Serie: `~/koreader-dev/lm-bench/lib100`, `lib1000`, `lib3000`, `lib10000`, `lib12000` |
| Una libreria per processo | «prima» = prima scansione in un processo LuaJIT nuovo; «successive» = mediana di 5 scansioni dopo la prima |
| Ordinamenti | mediana di 3 prove |

**Freddo e caldo.** Una vera misura «a freddo» richiede di svuotare la cache del file system
del sistema operativo (`drop_caches`), che vuole i permessi di root. In WSL non li ho, quindi
«prima» misura il processo nuovo con la cache del sistema nello stato in cui si trova: è un
limite superiore del caso caldo, non il caso freddo del Kindle.

## Risultati (ms)

Due serie dello stesso giorno, sulla stessa macchina. La seconda è con la segnalazione del
limite (`info.truncated`) già nel codice.

| File nella cartella | Trovati | Oltre il limite | Prima scansione | Successive | Ordine per titolo | Ordine «Recenti» | Memoria Lua (KiB) |
|---:|---:|:---:|---:|---:|---:|---:|---:|
| 100 | 100 | no | 10,7 / 11,3 | 1,0 / 1,0 | 0,9 / 0,9 | 0,9 / 1,0 | 376 / 381 |
| 1 000 | 1 000 | no | 55,0 / 25,2 | 13,4 / 13,6 | 14,4 / 11,1 | 14,8 / 12,4 | 1 151 / 1 143 |
| 3 000 | 3 000 | no | 139,9 / 60,7 | 43,6 / 46,8 | 33,1 / 37,9 | 39,8 / 43,7 | 2 951 / 2 770 |
| 10 000 | 10 000 | no | 447,6 / 223,6 | 185,2 / 155,2 | 137,0 / 154,2 | 153,1 / 144,7 | 13 591 / 12 201 |
| 12 000 | 10 000 | **sì** | 193,0 / 189,3 | 166,5 / 136,6 | 161,4 / 141,5 | 143,5 / 166,7 | 6 932 / 6 599 |

Nella prima serie a 12 000 file «Oltre il limite» non era ancora calcolato: la Libreria
mostrava 10 000 titoli senza dire nulla.

### Nell'emulatore

| Prova | Esito | Foto |
|---|---|---|
| Libreria con la libreria finta da 12 000 file collegata nel profilo di prova (collegamento poi tolto) | «9997 di 10003 titoli» con il filtro «Scaricati», riga «Mostrati i primi 10 000 file: la cartella dei libri ne contiene di più.» | `ui-audit/g3/emu-G3-libreria-12000.png` |
| 4.9.0, libreria da 10 000 file (TEST_RESULTS «Fase E») | scansione 89-113 ms, filtri e ordine 112-137 ms, ordine per autore 493-581 ms | `emu-E-libreria-10000-1` |

## Decisione sull'indice persistente

Non introdotto in questa missione.

1. **Le misure non lo richiedono sul PC.** 10 000 libri: scansione e ordinamento insieme
   sotto 0,5 s alla prima lettura, circa 0,3 s dopo. La Home riusa la scansione per 5 minuti
   (`Data.SCAN_TTL`), la Libreria la rifà a ogni apertura.
2. **Un indice su disco non eviterebbe la lettura delle cartelle.** I libri arrivano anche
   via USB o Calibre con KOReader chiuso. Per non mostrare un elenco vecchio bisognerebbe
   comunque controllare le cartelle all'apertura, che è la parte che costa.
3. **Rischio sui dati.** Un indice che si guasta, o resta indietro, nasconderebbe libri: è il
   contrario dell'obiettivo «nessun documento sparisce senza avviso».

Quando ripensarci: se sul Kindle la riga di log della Libreria supera circa 1 s con la
libreria reale dell'utente.

## Come misurare sul Kindle

LibriMela scrive già i tempi nel log di KOReader quando la Libreria ha almeno
`Data.LOG_MIN_ITEMS` titoli:

```
LibriMela: Libreria, scansione di N titoli in X ms
LibriMela: Libreria, filtri e ordine <ordine> di N titoli in Y ms
```

Sul Kindle il log è `koreader/crash.log`. Aprire la Libreria due volte (la prima dopo un
riavvio del Kindle, per avvicinarsi al freddo) e copiare le due righe.

## Limiti di questo rapporto

- Nessuna misura sul Kindle.
- Nessun vero freddo: manca il permesso di svuotare la cache del sistema.
- File vuoti: copertine e metadati non vengono letti in queste prove. L'ordine per autore,
  che legge i metadati, è misurato solo nell'emulatore (4.9.0).
