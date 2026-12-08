# Matrice di finalizzazione — LibriMela

Aggiornata: 07/12/2026, dopo la release **4.10.7**. È la matrice unica della missione di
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
Tascabile E-Ink **0.22.1** (non la 0.13.0; riconciliazione finale con la **0.28.0**), gateway di prova di Tascabile avviato in un'istanza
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
| C3 doc Tascabile | inventario Tascabile | P3 | **Chiuso** | Tascabile `FINALIZATION_MATRIX.md` (FIN-001) | p46 era identica a p42 (Beta #5) | Tascabile ha rifatto la prova (FIN-001) | E (Tascabile) | Tascabile FIN-001 | — | Tascabile 0.27.0 | T-07 in `KNOWN_LIMITATIONS.md` §5 |
| LM-020 | RM, NT §3 | P2 | **Chiuso** | LibriMela `actions.lua` (`splitTitle`); Tascabile `ui/sheet.lua` | Tascabile tagliava i titoli a 42 caratteri | LibriMela manda a capo dalla 4.0.0-alpha.11; Tascabile 0.28.0 passa il titolo intero | T (entrambi) | — | — | Tascabile 0.28.0 | T-01 |
| Altro orizzontale (X-14) | G1, audit | P2 | **Chiuso** | `standalone/more.lua` | larghezza non misurata, barra nera in basso | `More.scrolling` con la larghezza misurata | T + E | `g1/emu-G1-altro-orizzontale-*` | `2f076ed` | 4.10.6 | — |
| Cerca orizzontale | G1, audit | P2 | **Chiuso** | `standalone/nav.lua`, `standalone/search.lua` | le ricerche recenti finivano sotto la barra delle schede | `Nav.fitRows` | T + E | `g1/emu-G1-cerca-orizzontale-*` | `84b2a0e` | 4.10.6 | — |
| Esplora con Tascabile attuale | G1 | P2 | **Chiuso (E)** | — | prove precedenti solo con 0.13 | prova in verticale e orizzontale | E | `g1/emu-G1-esplora-*-0221` | `41e3fd2` | — | — |
| Libreria orizzontale | G1 | P3 | **Chiuso (verificato)** | `standalone/library.lua` | — | 3 righe per pagina: la quarta non entra | E | foto G1 | — | — | — |
| R-5 parità Libreria | RM, LIBRARY_PARITY | P2 | **Chiuso (E)** | `docs/development/LIBRARY_PARITY.md` | tabella verificata con Tascabile 0.13 | tabella aggiornata con 0.22.1: azioni dichiarate, «Scaricati», Preferiti, limite G3 | E | `g1/emu-G1-c3-*-menu`, `emu-G1-lm055-*` | — | 4.10.6 | azioni distruttive escluse (EX-15); T-04 |
| LM-113 | RM, NT §1 | P2 | **Aperto (non riproducibile)** | `standalone/home.lua` | segnalato sul Kindle | nessun difetto riprodotto | — | — | — | — | **Kindle** |
| LM-026 / LM-007a | RM | P3 | **Chiuso (T)** | `standalone/library.lua`, `home.lua` | — | — | T | TR 4.7.1 | — | 4.7.1 | profilo nuovo non provato in E |
| X-15 Home dopo riavvio | UI_AUDIT U01 | P1 | **Kindle** | `standalone/home_boot` | causa sul Kindle non confermata | corretto nell'emulatore | T + E | A185 | — | 4.1.x | **Kindle** |
| X-17 Wi-Fi, luce, calore | CHECKPOINT | P1 | **Kindle** | `reader_tab.lua`, `controls.lua` | hardware non emulabile | — | T | — | — | — | **Kindle** |
| X-18 Menu inferiore ⋮, −/+ | CHECKPOINT D4.4 | P3 | **Chiuso (E)** | `config_panel.lua` | mai provati a mano | provati in E: «Aumenta», «Diminuisci», ⋮ | E | `ui-audit/g6/emu-G6-menu-inferiore-*` | — | 4.10.8 | Kindle |
| X-06 tendina in altre finestre ospiti | spec §7 | P3 | **Chiuso (E)** | `reader_tab.lua` | foto solo per Esplora, Download, Serie | provate anche Libreria, Novità e Cronologia di Tascabile 0.22.1: apertura e chiusura senza tocchi passati sotto | E | `d61/`, `g6/emu-G6-tendina-novita-tascabile`, TR 4.10.8 | — | 4.10.8 | Kindle |
| X-07 Aggiornamenti in errore/offline | spec §11 | P2 | **Parziale** | `update_center.lua`, `updater.lua` | offline non riproducibile in E | errori ora come messaggi (4.10.6) | T | TR 4.10.6 | `a997c98` | 4.10.6 | offline: **Kindle** |
| Voci storiche D6.1–D7, R-1…R-8 | RM | — | **Chiuso** | vedi RM | — | — | T + E | RM, TR | — | 4.2.0–4.10.5 | come in RM |

## G2 — architettura e qualità del codice

| ID | Origine | Prio | Stato | File | Causa | Implementazione | Test | Evidenza | Commit | Release | Limitazioni |
|---|---|---|---|---|---|---|---|---|---|---|---|
| A-01 originali degli hook | inv. arch. §11 n.1 | P1 | **Chiuso** | `reader_tab.lua` | `orig(Class,name)` recuperato dinamicamente: un wrapper estraneo installato dopo veniva perso o duplicato | originali catturati nella chiusura di ogni installazione (`W`/`O`) | T (wrapper estraneo dopo disinstallazione e reinstallazione) | TR 4.10.6 | `a997c98` | 4.10.6 | — |
| A-02 globali in CI | §11 n.2 | P2 | **Chiuso** | `tools/luacheck_syntax.py` | il controllo prometteva le globali ma faceva solo la sintassi | scansione GSET del bytecode LuaJIT | CI | 48 file, 0 errori | `c5dab1e` | 4.10.6 | — |
| A-03 moduli da ricaricare | §11 n.3, S-09 | P2 | **Chiuso** | `main.lua` | `MODULES` non comprendeva i moduli caricati in modo pigro | `LibriMela.moduleNames` legge il disco | T | TR 4.10.6 | `a997c98` | 4.10.6 | — |
| A-04 SQLite statistiche | §11 n.4, S-13 | P1 | **Chiuso** | `standalone/data.lua` | connessione non chiusa dopo un errore | `Data.withStats` | T | TR 4.10.6 | `c5dab1e` | 4.10.6 | apertura ancora in `rw` (WAL) |
| A-05 helper duplicati (`hex`, `px`, `req`) | §6, §11 n.5 | P3 | **Chiuso: non cambiato (decisione)** | dialogs, touch_menu, config_panel, … | duplicazioni storiche | funzioni di una riga; alcune caricano i moduli di KOReader solo quando servono (`req`), altre li catturano all'avvio: unificarle cambierebbe l'ordine di caricamento senza guadagno | — | — | — | — | — |
| A-06 predicato `restyleOn` | §11 n.6 | P3 | **Chiuso** | `settings.lua`, `reader_tab.lua`, `touch_menu.lua`, `config_panel.lua` | 3 copie quasi uguali (le altre 2 delegano già) | `Settings.standaloneSwitch(key)` | 7 test (tutti i modi, interruttore spento, plugin spento) | — | (questo commit) | 4.10.8 | — |
| A-07 hook attivi in modalità nativa | inv. arch. §9.4 | P2 | **Chiuso** | `main.lua`, `standalone/glue.lua`, `ARCHITECTURE.md` | in nativa gli hook erano installati e spenti solo a runtime | `installStandaloneHooks` solo con l'autonoma; alla scelta dell'autonoma si installano senza riavvio | T + E | `g2/emu-G2-*` | `2a8bd18` | 4.10.7 | tornando alla nativa restano installati (spenti) fino al riavvio |
| A-08 require inutilizzati | §5 | P3 | **Chiuso** | `header.lua`, `standalone/home.lua` | residui | rimossi | T, controllo globali | — | `f90d1b5` | 4.10.7 | — |
| A-09 backup segnato come fatto anche se fallisce | §7 | P2 | **Chiuso** | `backup.lua`, `main.lua` | `file_backup_done` scritto senza controllare le copie | `Backup.copyChecked` (stessa dimensione); backup incompleto non segnato; angoli dei gesti non assegnati senza copia | T | TR 4.10.7 | `f90d1b5` | 4.10.7 | `migrated_v3` resta segnato: la rinomina dei preset è facoltativa e protetta da pcall |
| A-10 I/O nei percorsi di UI | §8 | P2 | **Chiuso** | `typography.lua` | ogni titolo scorreva tutto l'elenco dei font | memo di `Typo.fontFile`, azzerato quando KOReader sostituisce l'elenco; le statistiche restano lette a ogni apertura per scelta (dati sempre aggiornati, LM-113) | 4 test | — | (questo commit) | 4.10.8 | misure solo su PC |
| A-11 `.luacheckrc`, convenzioni | §12 | P3 | **Chiuso** | `.luacheckrc`, CI, release | luacheck non installato in CI | `.luacheckrc`, passo luacheck in `ci.yml` e `release.yml`; convenzioni in `CONTRIBUTING.md` | luacheck 0 avvisi | CI | `02e32fd` | — | — |
| A-12 refactoring grandi (data.lua, main.lua, screen mixin) | §11 n.10–15 | P3 | **Rinviato** | — | rischio alto senza test di caratterizzazione completi | non in questa missione salvo necessità | — | — | — | — | — |

## G3 — indice persistente e prestazioni

| ID | Origine | Prio | Stato | File | Causa | Implementazione | Test | Evidenza | Commit | Release | Limitazioni |
|---|---|---|---|---|---|---|---|---|---|---|---|
| E-1 indice persistente | RM, NT §4 | P2 | **Chiuso: non introdotto (decisione motivata)** | `standalone/data.lua`, `standalone/library.lua` | i file oltre il limite sparivano senza avviso | la Libreria dice quando il limite di 10 000 file o di 8 livelli lascia fuori dei libri; indice non introdotto (`PERFORMANCE_REPORT.md`) | `scanBooks` info, `limitNotice` | 4 test scansione | 12 000 file: avviso (`ui-audit/g3/emu-G3-libreria-12000.png`) | `b77f69c` | tempi del Kindle non stimabili dal PC |
| E-2 misure | RM | P2 | **Fatto su PC; Kindle da raccogliere** | `tools/bench_library.lua` | misure 4.9.0 su PC/E | 100, 1 000, 3 000, 10 000, 12 000 file, prima scansione e successive, ordinamenti, memoria; procedura per leggere i tempi dal log del Kindle | — | `PERFORMANCE_REPORT.md` | Libreria 12 000 | `b77f69c` | **Kindle**; nessun vero freddo (manca root) |

## G4 — persistenza, updater e sicurezza

| ID | Origine | Prio | Stato | File | Causa | Implementazione | Test | Evidenza | Commit | Release | Limitazioni |
|---|---|---|---|---|---|---|---|---|---|---|---|
| S-01 TLS | inv. sic. | P1 | **Chiuso** | `updater.lua` | LuaSec di KOReader ≤ 2026.07 usa `verify="none"` | `verify="peer"` + `Updater.caFile` (sistema o `data/ca-bundle.crt`); senza CA non si scarica | T + prova LuaJIT di KOReader (CA giusta 200, CA sbagliata errore) + E | TR 4.10.6 | `a997c98` | 4.10.6 | il nome host non è controllato dalle LuaSec vecchie |
| S-02 firma | inv. sic. | P1 | **Eccezione (motivata)** | `updater.lua`, CI | SHA-256 dallo stesso server | non introdotta: serve una chiave privata del proprietario come segreto della CI e una verifica Ed25519 in Lua non disponibile nelle API di KOReader; mitigazioni: HTTPS verificato, host consentiti, SHA-256, controllo dello ZIP | — | `SECURITY_REVIEW.md`, `KNOWN_LIMITATIONS.md` S-02 | — | — | rischio residuo: account GitHub compromesso |
| S-03 supply chain CI | inv. sic. | P2 | **Chiuso** | `.github/workflows/*` | action e lupa non fissati, token con scrittura su tutto il job | action fissate per commit, `lupa==2.8`, `persist-credentials: false`, release in due job (solo `publish` scrive) | CI | run CI verde | `84d1dfd` | 4.10.7 | hash dei pacchetti pip non fissati |
| S-04 file fuori dal plugin | inv. sic. | P1 | **Chiuso** | `updater.lua` | lo ZIP poteva scrivere ogni `koreader/*` | solo `koreader/styletweaks/` (`isExtraFile`) | T | TR 4.10.6 | `a997c98` | 4.10.6 | — |
| S-05 symlink | inv. sic. | P1 | **Chiuso** | `updater.lua` | `purgeDir` seguiva i link | i link si rimuovono senza seguirli | T | TR 4.10.6 | `a997c98` | 4.10.6 | — |
| S-06 backup e rollback | inv. sic. | P1 | **Chiuso** | `updater.lua`, `main.lua` | nessuna copia della versione precedente, `install` senza pcall | `.old` conservato, ripristino controllato e messaggio onesto, pcall | T + E (4.10.5 → 4.10.6, `.old` presente) | `d7/emu-D7-aggiorna-4106-*` | `a997c98`, `58182dc` | 4.10.6 | — |
| S-07 timeout e dimensione | inv. sic. | P2 | **Chiuso** | `updater.lua` | nessun limite durante il trasferimento | `limitSink` (MAX_ZIP), `socketutil.table_sink` con timeout totale 120 s | T + LuaJIT vero (limite) | TR 4.10.7 | `8591e64` | 4.10.7 | timeout totale provato solo nei test |
| S-08 ZIP | inv. sic. | P2 | **Chiuso** | `updater.lua` | libarchive apre ogni formato; link, duplicati, zip bomb | `isZip`, `checkEntries` (solo file e cartelle, percorsi, duplicati, 2000 voci, 64 MB), dimensione controllata dopo l'estrazione | T + LuaJIT vero (link e tar rifiutati) | TR 4.10.7 | `8591e64` | 4.10.7 | — |
| S-09 versioni mescolate | inv. sic. | P2 | **Chiuso** | `main.lua` | vedi A-03 | `moduleNames` | T | — | `a997c98` | 4.10.6 | — |
| S-10 SimpleUI restore | inv. sic. | P2 | **Chiuso** | `simpleui.lua`, `main.lua` | `restore()` cancellava le modifiche successive | istantanea v2 delle sole chiavi scritte con valore applicato; ripristino solo se invariate; `apply`/`restore` protetti; istantanea salvata dopo il `flush` | T | TR 4.10.7 | `8f033ad` | 4.10.7 | non provato con SimpleUI vero in questa missione |
| S-11 backup file e doc | inv. sic. | P3 | **Chiuso** | `backup.lua`, `docs/05`–`09` | errori di copia ignorati; cartella sbagliata nei documenti | vedi A-09; `librimela_backup` nei documenti, nota su `applebooks_backup` | T | — | `f90d1b5` | 4.10.7 | — |
| S-12 istantanee originali | inv. sic. | P3 | **Chiuso** | `settings.lua`, `standalone/data.lua` | file illeggibile azzerato e reimportato dalla 2.x | `Settings.openSafe`: copia `.corrupt-<data>` una volta per sessione, migrazione 2.x solo se il file non esiste; anche terminati e alias | T (anche su file veri) | TR 4.10.7 | `8f033ad`, `24e2cf5` | 4.10.7 | — |
| S-13 SQLite | inv. sic. | P2 | **Chiuso** | vedi A-04 | | | T | | `c5dab1e` | 4.10.6 | `rw` mantenuto |
| S-14 Cover Browser `false` | inv. sic. | P3 | **Chiuso** | `library.lua` | `false` confuso con assente | istantanea v2 con `values`/`absent`; istantanee vecchie ancora lette | T | TR 4.10.7 | `8f033ad` | 4.10.7 | — |
| S-15 percorsi personali, build | inv. sic. | P2 | **Chiuso** | `CHECKPOINT.md`, `tools/test_standalone.lua`, `tools/build.py` | percorsi del PC nei file; la build copiava file non tracciati | percorsi tolti; build solo da `git ls-files` (avviso senza git) | build | TR 4.10.7 | `84d1dfd` | 4.10.7 | — |
| Checksum ZIP completo e build riproducibile | spec §29, G5 | P3 | **Chiuso** | `tools/build.py`, `tools/make_calibration_epub.py`, `release.yml` | solo l'aggiornamento aveva il `.sha256`; ZIP con orari e UUID variabili | `.sha256` anche per lo ZIP completo; orario fisso (SOURCE_DATE_EPOCH o commit), UUID stabile dell'EPUB | build doppia | TR 4.10.7 | `84d1dfd` | 4.10.7 | — |
| E-3 dati intatti | RM, CLAUDE.md | P1 | **Chiuso (E)** | — | «dati intatti» scritto solo fino alla 4.3.0 | impronte MD5 di 218 file (impostazioni, cronologia, sidecar `.sdr`) e contenuto di `statistics.sqlite3` prima e dopo l'aggiornamento in-app 4.10.7 → 4.10.8 | E | TR 4.10.8 | — | 4.10.8 | Kindle |

## G5 — documentazione e repository

| ID | Origine | Prio | Stato | Note |
|---|---|---|---|---|
| X-02 README/LEGGIMI 4.x | inv. req. | P2 | **Chiuso** | README con schermate di prova (`docs/immagini/`), modi, installazione, aggiornamenti, dati, licenza; LEGGIMI-PRIMA, `docs/06`–`08` riscritti per la 4.x |
| CONTRIBUTING, SECURITY, THIRD_PARTY_NOTICES, template issue/PR | spec G5 | P3 | **Chiuso** | file nella radice; moduli `.github/ISSUE_TEMPLATE/` e `pull_request_template.md`; THIRD_PARTY_NOTICES entra nello ZIP |
| CHECKPOINT obsoleto | inv. req. §4 | P2 | **Chiuso** | riscritto in forma breve; la versione lunga resta nella storia di git |
| NT / RM con LM-032, LM-038b, LM-055 aperte | inv. req. §4 | P2 | **Chiuso** | `NEXT_TASKS.md` aggiornato; eccezioni spostate in `KNOWN_LIMITATIONS.md` |
| ROADMAP B e C non spuntate | inv. req. | P3 | **Chiuso** | A–E spuntate, con le versioni |
| Eccezioni in 4 liste diverse | inv. req. §3 | P3 | **Chiuso** | lista unica `KNOWN_LIMITATIONS.md` (EX, L, S, K, T, A); gli altri documenti rimandano lì |
| Archivio documenti vecchi | spec G5 | P3 | **Chiuso** | 3.x e alpha in `docs/archivio/` (con `git mv`), escluso dallo ZIP; commenti del codice aggiornati; etichetta «(autonoma, alpha)» corretta |

## G6 — test e compatibilità

| ID | Origine | Prio | Stato | Note |
|---|---|---|---|---|
| X-27 test sul testo del sorgente | inv. req. §2.3 | P2 | **Eccezione (motivata)** | 41 controlli di `test_standalone.lua` cercano righe nel sorgente dove il comportamento richiede KOReader vero; restano come guardia; i comportamenti nuovi della missione hanno test veri (`KNOWN_LIMITATIONS.md` X-27) |
| X-04 matrice di compatibilità 4.x | ROADMAP E | P3 | **Chiuso** | `docs/08-matrice-compatibilita.md` riscritta: KOReader, dispositivi, plugin, lingue, formati, con T/E/K per riga |
| X-12 collaudo completo | spec §28 | P1 | **Kindle** | inglese, Paperwhite, sospensione, offline, B/N non provati |
| Revisione indipendente | spec G6 | P1 | **Chiuso** | due agenti distinti (sicurezza, correttezza) sul diff 4.10.5..4.10.8; 5 + 5 scoperte, tutte corrette nella 4.10.9 con test (`SECURITY_REVIEW.md`, `FINAL_AUDIT.md`) |
| NT-1 / NT-2 prova sul Kindle | NT | P1 | **Kindle** | installazione dall'updater integrato (l'utente) |

## Riconciliazione finale con Tascabile E-Ink 0.28.0 (4.10.10)

Verifica di ogni voce che i due progetti si attribuivano a vicenda, sul codice di entrambi e
nell'emulatore. Dettaglio e responsabili in `KNOWN_LIMITATIONS.md` §5, contratti in
`TASCABILE_INTEGRATION_HANDOFF.md`.

| ID | Origine | Prio | Stato | Note |
|---|---|---|---|---|
| Segnalazione 14 | Tascabile `LIBRIMELA_API_REQUESTS.md` | P2 | **Chiuso** | difetto di LibriMela: in orizzontale una riga di copertine superava lo spazio sopra «Pagina 1 di N». `Library.gridFit` rimpicciolisce le copertine; test e foto `d7/emu-D7-land-griglia4` (4.10.10) |
| «Ordina e filtra» in orizzontale | trovato nella verifica | P2 | **Chiuso** | la scheda usciva dallo schermo (titolo e «Fine» invisibili); ora scorre, la posizione resta dopo una scelta. Test e foto `d7/emu-D7-land-filtri-1`, `-2` (4.10.10) |
| T-02, T-04, T-06 | `KNOWN_LIMITATIONS.md` §5 | P2 | **Chiuso** | fatti in Tascabile 0.28.0, verificati nel suo codice; T-04 anche nell'emulatore (menu e conferma) |
| T-03 | `KNOWN_LIMITATIONS.md` §5 | P3 | **Chiuso** | «Da leggere» esportato come `unread`; caso limite (serie già iniziata) per scelta di Tascabile |
| T-05 | `KNOWN_LIMITATIONS.md` §5 | P2 | **Chiuso** | LibriMela 4.10.10: `updated_time` (Content API MINOR 2) e ordine «Aggiornati»; Tascabile 0.28.0 lo esporta |
| INV-060 | inventario Tascabile | P3 | **Chiuso** | impossibile nel codice (`Nav.tabs`), test della 4.10.10; resta l'osservazione sul Kindle (K-12) |
| INV-061 / C3 | inventario Tascabile | P2 | **Kindle** | provata nell'emulatore in entrambi i repository; manca il dispositivo |
| INV-059, I-03 | inventario Tascabile | P3 | **Chiuso** | INV-059 per scelta (nessun mattone per testo lungo, cartella, QR); I-03 risolto (filtro «Fonte», griglia 3/4/5) |
| Compatibilità simultanea | riconciliazione | P1 | **Chiuso** | LibriMela 4.10.10 con Tascabile 0.27.0 e 0.28.0 nello stesso profilo: Libreria, Esplora, aggiornamenti, nessun errore nel registro |
| Aggiornamenti nei due ordini | riconciliazione | P1 | **Chiuso** | A: LibriMela poi Tascabile; B: Tascabile poi LibriMela, da 4.10.9 + 0.26.0 a 4.10.10 + 0.28.0 (`TEST_RESULTS.md` 4.10.10) |
| Dati dopo gli aggiornamenti | riconciliazione | P1 | **Chiuso** | `statistics.sqlite3` identico; cambiate solo le impostazioni dei due plugin |

## Eccezioni

Lista unica, con motivazioni e condizioni per riaprirle: [`KNOWN_LIMITATIONS.md`](../development/KNOWN_LIMITATIONS.md).
