# Matrice di finalizzazione — LibriMela

Aggiornata: 07/12/2026, dopo la release **4.10.6**. È la matrice unica della missione di
finalizzazione (G1–G6): riunisce `REQUIREMENTS_MATRIX.md`, `NEXT_TASKS.md`, la roadmap, le
eccezioni, la revisione di sicurezza e l'inventario architetturale. Le voci storiche chiuse con
foto e test restano descritte in `REQUIREMENTS_MATRIX.md` e `TEST_RESULTS.md`; qui compaiono con
un rimando.

## Legenda

| Campo | Significato |
|---|---|
| Stato | **Chiuso** = fatto e verificato come indicato in «Test»; **Parziale**; **Aperto**; **Eccezione** (motivata); **Tascabile** = lavoro del repository di Tascabile, non modificabile da qui; **Kindle** = manca solo la prova sul dispositivo |
| Test | **T** = test automatici (`test_librimela.lua` 3.x, `test_standalone.lua` 4.0); **E** = emulatore KOReader (profilo isolato `lm-audit`, display :79); **K** = Kindle Colorsoft. Nessuna voce è stata provata sul Kindle in questa missione |
| Prio | P1 = blocca o rischia dati / sicurezza; P2 = funzione visibile; P3 = rifinitura o documento |
| Evidenza | foto in `docs/development/ui-audit/<cartella>/`, sezioni di `TEST_RESULTS.md` (TR) |

Ambiente delle prove E di questa missione: KOReader 2026.07.2-363 nell'emulatore Linux (WSL),
Tascabile E-Ink **0.22.1** (non la 0.13.0), gateway di prova di Tascabile avviato in un'istanza
separata sulla porta 8543 con serie finte («Alfa … Zeta di prova»).

## G1 — completamento funzionale

| ID | Origine | Prio | Stato | File | Causa | Implementazione | Test | Evidenza | Commit | Release | Limitazioni |
|---|---|---|---|---|---|---|---|---|---|---|---|
| LM-055 / LM-014 | RM, NT §3 | P1 | **Chiuso** | `content/registry.lua`, `standalone/data.lua`, `standalone/library.lua` | «Solo offline» contava le serie salvate senza file; mancava un filtro con il criterio del Download Manager | `R.isOffline` esclude `saved`; `R.onDevice` (downloaded/imported); filtro «Scaricati» in Disponibilità | T (refine, prefs) + E con Tascabile 0.22.1 | `g1/emu-G1-lm055-*`, `emu-G1-filtr*-scaricat*` | `f10a870`, `e7ea07a` | 4.10.6 | il conteggio dipende da `storage` dichiarato da Tascabile |
| Preferiti | spec G1, parità Libreria | P2 | **Chiuso** | `standalone/data.lua` | il filtro Preferiti guardava solo le raccolte di KOReader | `coll == "favorites"` accetta `ext.item.favorite` dei fornitori | T | TR 4.10.6 | `f10a870` | 4.10.6 | — |
| LM-032 | RM, NT §3 | P2 | **Chiuso** | `standalone/search.lua`, Tascabile `LM.tab_for` | — (contratto pronto, mancava la prova congiunta) | prova congiunta | T + E | `g1/emu-G1-lm032-*` | `41e3fd2` | 4.10.6 (doc) | — |
| LM-032a/b | RM | P2 | **Chiuso** | `standalone/search.lua` | la riga delle fonti online non riportava la ricerca | `R.onlineSearches(q)` nell'etichetta | T + E | `g1/emu-G1-lm032-cerca` | `41e3fd2` | 4.10.6 | rete vera non provata (gateway di prova) |
| LM-038b | RM, NT §3 | P2 | **Chiuso** | `update_center.lua` | — | prova congiunta: «Controlla» invoca `onTascabileCheckUpdates` | T + E | `g1/emu-G1-lm038b-*` | `41e3fd2` | 4.10.6 (doc) | — |
| C3 / NT-5 | NT §5, ROADMAP C | P1 | **Chiuso (E)** | `standalone/glue.lua`, `router.lua` | mai riprovato dalla 4.x | prova da Libreria (Alfa › Riprendi) e da Home (Beta › Riprendi) | E | `g1/emu-G1-c3-*` | `41e3fd2` | 4.10.6 (doc) | **Kindle** |
| C3 doc Tascabile | inventario Tascabile | P3 | **Tascabile** | Tascabile `TEST_RESULTS.md:56`, `COMPLETION_MATRIX.md:96` | p46 è identica a p42 (Beta #5): la prova di Tascabile non dimostra il ritorno da Alfa | segnalato nel rapporto finale | — | inventario Tascabile §2 | — | — | non si modifica Tascabile |
| LM-020 | RM, NT §3 | P2 | **Tascabile** | Tascabile, menu copertine | titoli troncati nel menu copertine di Tascabile | nessun intervento possibile da LibriMela | — | — | — | — | da fare nel repo di Tascabile |
| Altro orizzontale (X-14) | G1, audit | P2 | **Chiuso** | `standalone/more.lua` | larghezza non misurata, barra nera in basso | `More.scrolling` con la larghezza misurata | T + E | `g1/emu-G1-altro-orizzontale-*` | `2f076ed` | 4.10.6 | — |
| Cerca orizzontale | G1, audit | P2 | **Chiuso** | `standalone/nav.lua`, `standalone/search.lua` | le ricerche recenti finivano sotto la barra delle schede | `Nav.fitRows` | T + E | `g1/emu-G1-cerca-orizzontale-*` | `84b2a0e` | 4.10.6 | — |
| Esplora con Tascabile attuale | G1 | P2 | **Chiuso (E)** | — | prove precedenti solo con 0.13 | prova in verticale e orizzontale | E | `g1/emu-G1-esplora-*-0221` | `41e3fd2` | — | — |
| Libreria orizzontale | G1 | P3 | **Chiuso (verificato)** | `standalone/library.lua` | — | 3 righe per pagina: la quarta non entra | E | foto G1 | — | — | — |
| R-5 parità Libreria | RM, LIBRARY_PARITY | P2 | **Parziale** | `docs/development/LIBRARY_PARITY.md` | tabella verificata con Tascabile 0.13 | rifare la tabella con 0.22.1 | E (in parte) | `g1/` | — | — | azioni distruttive escluse (EX-15) |
| LM-113 | RM, NT §1 | P2 | **Aperto (non riproducibile)** | `standalone/home.lua` | segnalato sul Kindle | nessun difetto riprodotto | — | — | — | — | **Kindle** |
| LM-026 / LM-007a | RM | P3 | **Chiuso (T)** | `standalone/library.lua`, `home.lua` | — | — | T | TR 4.7.1 | — | 4.7.1 | profilo nuovo non provato in E |
| X-15 Home dopo riavvio | UI_AUDIT U01 | P1 | **Kindle** | `standalone/home_boot` | causa sul Kindle non confermata | corretto nell'emulatore | T + E | A185 | — | 4.1.x | **Kindle** |
| X-17 Wi-Fi, luce, calore | CHECKPOINT | P1 | **Kindle** | `reader_tab.lua`, `controls.lua` | hardware non emulabile | — | T | — | — | — | **Kindle** |
| X-18 Menu inferiore ⋮, −/+ | CHECKPOINT D4.4 | P3 | **Aperto** | `config_panel.lua` | mai provati a mano | da provare in E | — | — | — | — | — |
| X-06 tendina in altre finestre ospiti | spec §7 | P3 | **Parziale** | `reader_tab.lua` | foto solo per Esplora, Download, Serie | — | E | `d61/` | — | — | — |
| X-07 Aggiornamenti in errore/offline | spec §11 | P2 | **Parziale** | `update_center.lua`, `updater.lua` | offline non riproducibile in E | errori ora come messaggi (4.10.6) | T | TR 4.10.6 | `a997c98` | 4.10.6 | offline: **Kindle** |
| Voci storiche D6.1–D7, R-1…R-8 | RM | — | **Chiuso** | vedi RM | — | — | T + E | RM, TR | — | 4.2.0–4.10.5 | come in RM |

## G2 — architettura e qualità del codice

| ID | Origine | Prio | Stato | File | Causa | Implementazione | Test | Evidenza | Commit | Release | Limitazioni |
|---|---|---|---|---|---|---|---|---|---|---|---|
| A-01 originali degli hook | inv. arch. §11 n.1 | P1 | **Chiuso** | `reader_tab.lua` | `orig(Class,name)` recuperato dinamicamente: un wrapper estraneo installato dopo veniva perso o duplicato | originali catturati nella chiusura di ogni installazione (`W`/`O`) | T (wrapper estraneo dopo disinstallazione e reinstallazione) | TR 4.10.6 | `a997c98` | 4.10.6 | — |
| A-02 globali in CI | §11 n.2 | P2 | **Chiuso** | `tools/luacheck_syntax.py` | il controllo prometteva le globali ma faceva solo la sintassi | scansione GSET del bytecode LuaJIT | CI | 48 file, 0 errori | `c5dab1e` | 4.10.6 | — |
| A-03 moduli da ricaricare | §11 n.3, S-09 | P2 | **Chiuso** | `main.lua` | `MODULES` non comprendeva i moduli caricati in modo pigro | `LibriMela.moduleNames` legge il disco | T | TR 4.10.6 | `a997c98` | 4.10.6 | — |
| A-04 SQLite statistiche | §11 n.4, S-13 | P1 | **Chiuso** | `standalone/data.lua` | connessione non chiusa dopo un errore | `Data.withStats` | T | TR 4.10.6 | `c5dab1e` | 4.10.6 | apertura ancora in `rw` (WAL) |
| A-05 helper duplicati (`hex`, `px`, `req`) | §6, §11 n.5 | P3 | **Aperto** | dialogs, touch_menu, config_panel, … | duplicazioni storiche | `librimela/util.lua` | — | — | — | — | — |
| A-06 predicato `restyleOn` | §11 n.6 | P3 | **Aperto** | 5 file | 5 copie quasi uguali | — | — | — | — | — | — |
| A-07 hook attivi in modalità nativa | inv. arch. §9.4 | P2 | **Aperto** | `main.lua`, `ARCHITECTURE.md:101` | il documento dice che in nativa non si aggancia nulla | allineare codice o documento | — | — | — | — | — |
| A-08 require inutilizzati | §5 | P3 | **Aperto** | `header.lua:13`, `home.lua:22` | residui | rimuovere | — | — | — | — | — |
| A-09 migrazione segnata come fatta anche se fallisce | §7 | P2 | **Aperto** | `main.lua:143-145` | flag scritto prima dell'esito | — | — | — | — | — | — |
| A-10 I/O nei percorsi di UI | §8 | P2 | **Aperto** | `widgets.lua`, `typography.lua`, `data.lua` | font e statistiche riletti a ogni build | memo e cache (§11 n.8–9) | — | — | — | — | misure solo su PC |
| A-11 `.luacheckrc`, convenzioni | §12 | P3 | **Aperto** | radice | luacheck non installato in CI | file di configurazione + documento | — | — | — | — | — |
| A-12 refactoring grandi (data.lua, main.lua, screen mixin) | §11 n.10–15 | P3 | **Rinviato** | — | rischio alto senza test di caratterizzazione completi | non in questa missione salvo necessità | — | — | — | — | — |

## G3 — indice persistente e prestazioni

| ID | Origine | Prio | Stato | File | Causa | Implementazione | Test | Evidenza | Commit | Release | Limitazioni |
|---|---|---|---|---|---|---|---|---|---|---|---|
| E-1 indice persistente | RM, NT §4 | P2 | **Aperto (decisione con misure)** | `standalone/data.lua` | `SCAN_MAX_FILES = 10000`: i file oltre il limite spariscono senza avviso | misure 100–10 000 freddo/caldo, poi decidere; avviso se si supera il limite | — | — | — | — | tempi del Kindle non stimabili dal PC |
| E-2 misure | RM | P2 | **Parziale** | — | misure 4.9.0 su PC/E | ripetere con la 4.10.6 | — | TR 4.9.0 | — | — | **Kindle** |

## G4 — persistenza, updater e sicurezza

| ID | Origine | Prio | Stato | File | Causa | Implementazione | Test | Evidenza | Commit | Release | Limitazioni |
|---|---|---|---|---|---|---|---|---|---|---|---|
| S-01 TLS | inv. sic. | P1 | **Chiuso** | `updater.lua` | LuaSec di KOReader ≤ 2026.07 usa `verify="none"` | `verify="peer"` + `Updater.caFile` (sistema o `data/ca-bundle.crt`); senza CA non si scarica | T + prova LuaJIT di KOReader (CA giusta 200, CA sbagliata errore) + E | TR 4.10.6 | `a997c98` | 4.10.6 | il nome host non è controllato dalle LuaSec vecchie |
| S-02 firma | inv. sic. | P1 | **Aperto** | `updater.lua`, CI | SHA-256 dallo stesso server | firma (minisign/ed25519) con chiave pubblica nel plugin | — | — | — | — | richiede una chiave privata fuori dal repo |
| S-03 supply chain CI | inv. sic. | P2 | **Aperto** | `.github/workflows/*` | action e lupa non fissati, token con scrittura | fissare per SHA, permessi minimi | — | — | — | — | — |
| S-04 file fuori dal plugin | inv. sic. | P1 | **Chiuso** | `updater.lua` | lo ZIP poteva scrivere ogni `koreader/*` | solo `koreader/styletweaks/` (`isExtraFile`) | T | TR 4.10.6 | `a997c98` | 4.10.6 | — |
| S-05 symlink | inv. sic. | P1 | **Chiuso** | `updater.lua` | `purgeDir` seguiva i link | i link si rimuovono senza seguirli | T | TR 4.10.6 | `a997c98` | 4.10.6 | — |
| S-06 backup e rollback | inv. sic. | P1 | **Chiuso** | `updater.lua`, `main.lua` | nessuna copia della versione precedente, `install` senza pcall | `.old` conservato, ripristino controllato e messaggio onesto, pcall | T + E (4.10.5 → 4.10.6, `.old` presente) | `d7/emu-D7-aggiorna-4106-*` | `a997c98`, `58182dc` | 4.10.6 | — |
| S-07 timeout e dimensione | inv. sic. | P2 | **Aperto** | `updater.lua` | nessun limite totale | limite di dimensione e timeout totale | — | — | — | — | — |
| S-08 ZIP | inv. sic. | P2 | **Aperto** | `updater.lua` | formati e dimensione decompressa | controllo dimensione dichiarata ed elenco voci | — | — | — | — | — |
| S-09 versioni mescolate | inv. sic. | P2 | **Chiuso** | `main.lua` | vedi A-03 | `moduleNames` | T | — | `a997c98` | 4.10.6 | — |
| S-10 SimpleUI restore | inv. sic. | P2 | **Aperto** | `simpleui.lua` | `restore()` cancella modifiche successive | ripristinare solo le chiavi ancora uguali al valore impostato | — | — | — | — | — |
| S-11 backup file e doc | inv. sic. | P3 | **Aperto** | `settings.lua`, docs | errori di copia ignorati; cartella `applebooks_backup` vs `librimela_backup` | controllo errori, documento corretto | — | — | — | — | — |
| S-12 istantanee originali | inv. sic. | P3 | **Aperto** | `settings.lua` | file corrotto azzerato | copia `.bak` prima di riscrivere | — | — | — | — | — |
| S-13 SQLite | inv. sic. | P2 | **Chiuso** | vedi A-04 | | | T | | `c5dab1e` | 4.10.6 | `rw` mantenuto |
| S-14 Cover Browser `false` | inv. sic. | P3 | **Aperto** | `settings.lua` | `false` confuso con assente | sentinella per "assente" | — | — | — | — | — |
| S-15 percorsi personali, build | inv. sic. | P2 | **Aperto** | `CHECKPOINT.md:21`, `tools/test_standalone.lua`, `tools/build.py` | percorsi del PC nei file; la build copia file non tracciati | pulizia; build solo da `git ls-files` | — | — | — | — | — |
| Checksum ZIP completo | spec §29 | P3 | **Aperto** | `.github/workflows/release.yml` | solo l'aggiornamento ha il `.sha256` | aggiungere `LibriMela-vX.zip.sha256` | — | release v4.10.6 | — | — | — |
| E-3 dati intatti | RM, CLAUDE.md | P1 | **Parziale** | — | «dati intatti» scritto solo fino alla 4.3.0 | prova esplicita: statistiche, note, segnalibri prima/dopo l'aggiornamento | — | — | — | — | — |

## G5 — documentazione e repository

| ID | Origine | Prio | Stato | Note |
|---|---|---|---|---|
| X-02 README/LEGGIMI 4.x | inv. req. | P2 | **Aperto** | il README descrive la 3.x ed entra nello ZIP |
| CONTRIBUTING, SECURITY, THIRD_PARTY_NOTICES, template issue/PR | spec G5 | P3 | **Aperto** | — |
| CHECKPOINT obsoleto | inv. req. §4 | P2 | **Aperto** | versioni ferme alla 4.1/4.3, «max 3000», Tascabile alpha |
| NT / RM con LM-032, LM-038b, LM-055 aperte | inv. req. §4 | P2 | **Aperto** | chiuse nella 4.10.6 |
| ROADMAP B e C non spuntate | inv. req. | P3 | **Aperto** | B consegnata, C3 provata in E |
| Eccezioni in 4 liste diverse | inv. req. §3 | P3 | **Aperto** | lista unica in `KNOWN_LIMITATIONS.md`; EX-18 obsoleta |
| Archivio documenti vecchi | spec G5 | P3 | **Aperto** | `docs/archive/` |

## G6 — test e compatibilità

| ID | Origine | Prio | Stato | Note |
|---|---|---|---|---|
| X-27 test sul testo del sorgente | inv. req. §2.3 | P2 | **Aperto** | 28 check leggono il sorgente invece del comportamento |
| X-04 matrice di compatibilità 4.x | ROADMAP E | P3 | **Aperto** | `08-matrice-compatibilita.md` è della 2.x |
| X-12 collaudo completo | spec §28 | P1 | **Kindle** | inglese, Paperwhite, sospensione, offline, B/N non provati |
| Revisione indipendente | spec G6 | P1 | **Aperto** | a fine missione, agente distinto |
| NT-1 / NT-2 prova sul Kindle | NT | P1 | **Kindle** | installazione dall'updater integrato (l'utente) |

## Eccezioni (dettaglio in `REQUIREMENTS_MATRIX.md` §Eccezioni)

EX-01…EX-17 restano valide con le motivazioni già scritte (tastiera virtuale, Mappa del libro,
dizionario, Cover Browser, caselle di «Cerca nel libro», icone PDF, selezione, Footnote/Sort,
errori di rete e OTA non emulabili, azioni distruttive escluse dalla Libreria, storico non
ricostruibile). **EX-18 (Cronologia nativa) è obsoleta** dalla 4.6.0.
