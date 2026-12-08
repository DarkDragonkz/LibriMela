# Rapporto finale dei test (G6)

07/12/2026, LibriMela 4.10.9; aggiornato l'08/12/2026 alla 4.10.10. Nessuna prova di questo rapporto è stata fatta
sul Kindle: il collaudo sul dispositivo **non è eseguito** e resta all'utente.

## Strategia: quattro livelli

| Livello | Cosa prova | Come | Quando |
|---|---|---|---|
| **T** — test automatici | logica, dati, hook, updater, persistenza | Lua 5.4 tramite `lupa`, KOReader simulato con moduli finti (`tools/test_librimela.lua`, `tools/test_standalone.lua`); sintassi e globali (`tools/luacheck_syntax.py`); analisi statica `luacheck` (`.luacheckrc`) | a ogni commit, in locale e nella CI (`ci.yml`), e prima di ogni release (`release.yml`) |
| **R** — LuaJIT e librerie vere di KOReader | parti che dipendono da librerie native: TLS, download, estrazione ZIP | script eseguiti con il `luajit` di KOReader 2026.07.2 nell'istanza isolata (`upd_real.sh`, `upd_real2.sh`) | sulle modifiche all'updater (4.10.6, 4.10.7, 4.10.9) |
| **E** — emulatore di KOReader | schermate, tocchi, flussi completi, aggiornamento in-app dalla release pubblicata | KOReader 2026.07.2-363 in WSL, profilo isolato con libri di prova, schermo 1272×1696 a 300 dpi; foto in `ui-audit/` | a ogni incremento visibile e a ogni release |
| **K** — Kindle Colorsoft | tutto ciò che dipende dall'hardware | l'utente, installando dall'updater integrato | dopo le release; **non eseguito in questa missione** |

Regole seguite: nessuna prova dichiarata senza esecuzione; ogni riga di `TEST_RESULTS.md` dice il
livello; le foto usano contenuti di prova o il libro di calibrazione, mai pagine di libri protetti;
il gateway personale di Tascabile non è mai stato usato.

## Risultati finali

| Suite | Risultato |
|---|---|
| 3.x (`test_librimela.lua`) | 394/394 |
| 4.x (`test_standalone.lua`) | 1070/1070 |
| Sintassi e globali | 49 file, 0 errori |
| luacheck 1.1.2 su `src` e `tools` | 0 avvisi |
| CI su `main` e workflow di release 4.10.10 | verdi |
| Build riproducibile | ZIP locali (Windows) = ZIP della CI (Linux), stessi SHA-256 (4.10.8, 4.10.9, 4.10.10) |

Aumento durante la missione: dalla 4.10.5 (3.x 322, 4.x 1020) a 394 e 1070 (1055 alla 4.10.9; 15 controlli in più con la riconciliazione finale).

## Copertura per area

| Area | T | R | E | K | Note |
|---|---|---|---|---|---|
| Home, Libreria, Cerca, Altro, Lettura | sì | — | sì (verticale e orizzontale, notte, colore spento) | no | |
| Libreria con 100–12 000 file | sì (limite, avviso) | misure LuaJIT su PC | sì (10 000 e 12 000) | no | `PERFORMANCE_REPORT.md` |
| Integrazione con Tascabile 0.22.1 e 0.13.0 | sì | — | sì (gateway di prova) | no | `LIBRARY_PARITY.md` |
| Ritorno dai capitoli (C3) | — | — | sì (Libreria e Home) | no | |
| Menu e finestre di KOReader ridisegnati | sì | — | sì | no | parti native rimaste: `KNOWN_LIMITATIONS.md` §1 |
| Menu inferiore, ⋮ e −/+ (X-18) | sì | — | sì (4.10.8) | no | |
| Modo nativo senza hook, cambio di modo senza riavvio | sì | — | sì (4.10.7) | no | |
| Impostazioni: file illeggibile, migrazione, copie | sì (anche su file veri) | — | — | no | |
| SimpleUI: applica e ripristina | sì (anche chiavi scritte dai moduli, istantanee 4.10.6) | — | 3.x | no | SimpleUI vero non riprovato nella 4.10 |
| Updater: TLS, host, limiti, ZIP, rollback | sì | sì (anche tar «poliglotta», userinfo, link annidati) | sì (4.10.5 → … → 4.10.8 → 4.10.9) | no | timeout totale solo in T |
| Dati intatti dopo l'aggiornamento (E-3) | — | — | sì: 218 file e statistiche identici (4.10.8 e 4.10.9) | no | |
| Traduzioni italiane di KOReader | sì | — | sì | no | |
| Luce, calore, Wi-Fi veri, sospensione, rete assente | parziale (funzioni pure) | — | no | no | hardware non emulabile |

## Compatibilità

Matrice completa, con il livello di prova per riga: `docs/08-matrice-compatibilita.md`.

Riconciliazione finale (4.10.10): LibriMela 4.10.10 con Tascabile 0.27.0 e 0.28.0 nello stesso
profilo (E); aggiornamento dall'app nei due ordini, da 4.10.9 + 0.26.0 a 4.10.10 + 0.28.0, con
`statistics.sqlite3` identico (E, `TEST_RESULTS.md` 4.10.10).

## Limiti delle prove

Elenco con motivazioni in `KNOWN_LIMITATIONS.md` §4 (K-01…K-12). I principali:

- **Kindle reale**: nessuna versione stabile 4.x provata sul dispositivo in questa missione.
- **Hardware e rete**: luce, calore, Wi-Fi, sospensione, rete assente o lenta, OTA di KOReader.
- **Freddo vero** della scansione: senza root non si svuota la cache del sistema.
- **Test sul testo del sorgente** (X-27): 41 controlli di `test_standalone.lua` cercano righe nel
  codice invece di eseguire il comportamento, perché richiederebbero KOReader vero; restano come
  guardia contro regressioni note.

## Collaudo da fare sul Kindle (proposta per l'utente)

1. Aggiornare dall'updater integrato e controllare «Installata 4.10.x · Aggiornato» in *Altro ›
   Aggiornamenti*.
2. Home, Libreria con la libreria reale; annotare dal `crash.log` le righe «LibriMela: Libreria,
   scansione di N titoli in X ms».
3. Tendina dall'alto: luce, calore, Wi-Fi, notte.
4. Un libro e un capitolo di Tascabile: apertura, chiusura, ritorno alla schermata giusta.
5. Sospensione e ripresa con la Home aperta.
6. Statistiche: minuti di oggi dopo una lettura, anello dell'obiettivo (LM-113).

## Revisione indipendente

Due agenti distinti, senza le conclusioni di chi aveva scritto il codice, hanno letto il diff
4.10.5..4.10.8: uno per la sicurezza, uno per la correttezza. Dieci scoperte (una importante:
ripristino incompleto della Home di SimpleUI), tutte corrette nella 4.10.9 con test nuovi.
Elenco e verifiche: `FINAL_AUDIT.md` e `SECURITY_REVIEW.md`.

