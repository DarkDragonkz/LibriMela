# CHECKPOINT — LibriMela 4

Aggiornato: 15/12/2026. Ultima release: **4.11.3** (tag `v4.11.3` su `main`): correzione urgente della 4.11.2 trovata sul Kindle dall'utente: la miniatura di una riga di «Continua a leggere» senza copertina (26 unità) dava al titolo 8 unità, meno di «…», e TextBoxWidget si fermava (`makeLine`, larghezza <= 0): la Home non si apriva. `W.placeholderTextWidth` toglie il testo sotto 30 unità; test con la scala del Colorsoft. Riprodotto e verificato sull'emulatore. La 4.11.2 era: spazio usato meglio (D98) nella scheda «Continua a leggere» (barra a tutta larghezza, percentuale e «Riprendi» sulla stessa riga, «Aperto oggi alle…»), titoli della Libreria a tutta larghezza, calendario delle Statistiche di sei mesi senza «Più letti», icona «i»; dopo due «Riavvia» di seguito l'avvio torna alla Home (`Router.bootDone` salva su disco). Da provare sul Kindle. La 4.11.1 era: correzioni della revisione di 4.10.37 con Tascabile 0.43.2 (D99): il pannello Aa resta dove l'avevi fatto scorrere, la percentuale del capitolo resta nella scheda di una serie (Content API MINOR 4 con `new_badge`), «‹» sotto la barra di stato vince, il controllo automatico di Tascabile segue quello di LibriMela (UI API MINOR 10 con `autoUpdateCheck`), test per due mutazioni sopravvissute. Da provare sul Kindle. La 4.11.0 era: nuovo aspetto «Mela × giornale» (D98) in tutto KOReader standalone, Home come il mockup scelto, parti native riaperte (EX-01, 03, 05, 06, 07, 08), UI API MINOR 9 per Tascabile. Da provare sul Kindle; EX-02 ed EX-04 restano da decidere con l'utente. La 4.10.37 era: S-07 e S-12 (D97, Content API MINOR 3 con `progress_label`). Così tutte le scelte dell'analisi dell'interfaccia per LibriMela sono fatte; S-01 non chiedeva niente a LibriMela. Prima, 4.10.36: le scelte dell'analisi dell'interfaccia S-02, S-03, S-04, S-06, S-09, S-10, S-11 e S-13 (parte di LibriMela; D91-D96, UI API MINOR 8 con `homeAfterReader()`), il ritorno alla Home con un lampo solo (K-1), il pannello Aa che scorre quando è più alto dello schermo. La 4.10.35 è descritta più sotto. Prima, 4.10.28: «Correzione colori»
(D90), un'impostazione sola per fumetti, PDF, copertine e schermate, di partenza a «Media» per scelta
dell'utente; UI API MINOR 7 per Tascabile; «Ripristina griglia precedente» voce per voce (revisione
della 4.10.27); via `R.keepLibrary`. La 4.10.27 aveva tolto la griglia
«LibriMela» di Cover Browser con «Stato dei plugin libreria», le copertine arrotondate e il tema
Bookshelf (decisione dell'utente del 13/12, D89); resta «Ripristina griglia precedente». Con questa
la pulizia D89 è finita (nella 4.10.28 anche `R.keepLibrary`). La 4.10.26 aveva tolto
la convivenza con SimpleUI (decisione dell'utente del 13/12, D89): se SimpleUI è caricato, LibriMela
si comporta come se non ci fosse. Corretti anche i testi segnalati dalla revisione della 4.10.23.
La 4.10.25 aveva tolto i ripieghi per Tascabile prima della 0.36, la 4.10.24 aveva tolto la migrazione dalla 2.x, la 4.10.23 la Home di SimpleUI (un
`ui_mode = "simpleui"` vale come interfaccia nativa). La 4.10.22 erano i ritocchi della
revisione delle 4.10.19-4.10.21 («Ripristina tutto» con griglia o gesti spenti, store in memoria
condiviso per i file illeggibili, hash esteso dell'intestazione, elenco parziale dei moduli,
prefissi «guard:»). Chiude il gruppo 5. La 4.10.21 era il blocco C della
revisione (orologio a 12 ore, barra di stato «del libro», intestazione dopo una reimpaginazione,
`AN.installed`, via `MODULES`, testata della UI API, un solo filtro dei finiti). Con questa tutti i
39 problemi di LibriMela del controllo qualità risultano chiusi. La 4.10.20 erano i ritocchi della
revisione del blocco A (file illeggibile mai riscritto se non messo da parte, «Ripristina tutto» che
nomina ciò che non torna, alias dei capitoli in Cronologia mai tolti, Aggiornamenti che non si apre
lo dice, test resi veri). La 4.10.19 era il gruppo 5 blocco B
(memoria, dithering e velocità): fogli, Altro e tendina liberano le loro immagini, una sola regola
di dithering (`UI.dither`/`UI.refresh`) e un solo controllo del colore (`UI.colorOn`), il profilo
tipografico impagina una volta sola, Libreria e Home non scorrono più le serie di Tascabile per ogni
voce e non rileggono i sidecar dei fumetti. La 4.10.18 era il blocco A (dati, salvataggi ed errori).
Il 13/12/2026 l'utente ha provato la 4.10.22 sul Kindle: nessun problema (tabella qui sotto).
Elenco delle release:
`gh release list`; novità: `CHANGELOG.md`.

## Prove sul Kindle

Una riga per ogni prova che l'utente comunica in chat («provata la X, ok» oppure il problema).

| Versione | Data | Esito |
|---|---|---|
| 4.0.0-alpha.13 | 07/12/2026 | installata via MTP; le correzioni 4.0.1 e 4.1.1 vengono dalle prove dell'utente su questa |
| release 4.x successive (versioni esatte non registrate) | fino all'08/12/2026 | ok: l'utente riferisce di averle provate senza problemi da segnalare |
| non indicata | 08/12/2026 | foto della Libreria: «tutto un po' sfocato con una patina». Nell'emulatore le miniature in cache erano 90×135 px, ingrandite fino a 353 px: corretto nella 4.10.12. Il resto (grigi chiari) è lo stile Mela: punto 6 di `NEXT_TASKS.md` |
| non indicata | 08/12/2026 | problema: Altro › «Spegni, riavvia, sospendi» › «Esci da KOReader» non fa nulla. Riprodotto nell'emulatore; corretto nella 4.10.11 (`Controls.finishExit`), non ancora riprovato sul Kindle |
| 4.10.22 (con Tascabile 0.36.1) | 13/12/2026 | nessun problema rilevato dall'utente. Dispositivo: Kindle Colorsoft (l'utente non ha un Paperwhite). Punti provati: quelli «Da provare sul Kindle» delle release dalla 4.10.14 alla 4.10.22 (`CHANGELOG.md`), compreso quello solo per il Colorsoft (lampi con «Colori pieni», 4.10.14). Non provato sul dispositivo: il profilo tipografico su un Paperwhite più vecchio (4.10.19), limite noto K-13. L'utente: «Punto da provare su Kindle è tutto ok non ho rilevato particolari problemi» |

**SimpleUI.** Dal 13/12/2026 l'utente non usa più SimpleUI. Il codice d'integrazione resta com'è;
le prove «con SimpleUI vero» (K-11) non sono più un punto aperto. La 4.10.23 ha tolto il modo SimpleUI (D89).

## Test

| Suite | Risultato alla 4.10.35 |
|---|---|
| 3.x (`tools/test_librimela.lua`) | 765/765 (4.10.35: «Questo libro» con i colori scelti a mano, lista che segue il livello, test più forti della revisione); 4.10.34: 751/751 ( riconoscimento prudente dei colori, carte con bande e bordi, «Questo libro»); 4.10.33: 667/667; 4.10.28: 545/545 |
| 4.x (`tools/test_standalone.lua`) | 1312/1312 (4.10.34: copertina oltre il tetto senza copia, M5); 4.10.33: 1311/1311; 4.10.28: 1248/1248 |
| Simulazione Colorsoft (`tools/test_colorsoft_sim.lua`, solo sviluppo) | 44/44: decisione del waveform come `framebuffer_mxcfb.lua` del Kindle (GLRC16/GCC16 solo con dither e REAGL o full, flashui grande dal 25%), modello del pannello, nessuna traccia in build.py |
| Emulatore, simulazione Colorsoft dal vivo (`COLORSOFT_SIM=1`) | 4.10.34: 72 prove sui libri sintetici (zoom di partenza, «Pagina intera», «Larghezza»; Media e Forte), carte con bande o bordi GCC16 0, fumetti a colori a colori, 0 ERROR; misure in `correzioni/simula-colorsoft/misure-41034.md` delle note. Prima prova il 13/12 (fumetto a Media = GCC16 all'apertura e GLRC16 a ogni pagina, a Spenta GC16 e GLR16) |
| Sintassi e globali (`tools/luacheck_syntax.py`) | 49 file, 0 errori |
| luacheck (`src`, `tools`) | 0 avvisi |
| Emulatore con copia del Kindle, aggiornamento in-app 4.10.22 → 4.10.34 | ok il 13/12 (Tascabile 0.37.5): SHA-256 verificato, exit code 85, 0 ERROR, Cronologia e Più letti ok, statistiche 626 → 626, integrità ok; copia cancellata. Dalla 4.10.29 alla 4.10.33 la stessa prova a ogni release, nelle sezioni di ciascuna |
| Emulatore, aggiornamento in-app 4.10.22 → 4.11.0 (E-3), con Tascabile 0.36.2 della copia | ok il 15/12: note della 4.11.0 nel dialogo, SHA-256 verificato, exit code 85, 0 ERROR prima e dopo il riavvio; Home, Libreria, Esplora e tendina aperte, uscita dal menu. Statistiche (righe e durate), `history.lua` e sidecar invariati; `librimela.lua` cambia solo nelle date dei controlli e in `latest`. Tascabile riscrive i suoi file come a ogni avvio (`_backup_day`). |
| Emulatore, aggiornamento in-app 4.10.22 → 4.11.3 e Tascabile 0.36.2 → 0.43.4 (E-3, due «Riavvia» di seguito) | ok il 15/12: asset di GitHub uguali alla build pulita, note della 4.11.3 nel dialogo, SHA-256 verificato per entrambi; dopo il primo e dopo il secondo «Riavvia» si apre la Home (`home_boot_pending` assente su disco), «1 nuovo» una volta sola nella riga di One Piece, 0 ERROR. Statistiche (626 righe, durata 24788), cronologia e sidecar invariati; cambiano solo `librimela.lua` (`latest`), le impostazioni di Tascabile e le sue copertine. Prima, la 4.11.2 con una miniatura senza copertina dava sull'emulatore lo stesso errore `makeLine` visto dall'utente sul Kindle; con la 4.11.3 la Home si apre. |
| Emulatore, aggiornamento in-app 4.10.22 → 4.11.1 (E-3), con Tascabile 0.43.3 | ok il 15/12: asset di GitHub uguali alla build pulita, note della 4.11.1 nel dialogo, SHA-256 verificato, exit code 85, 0 ERROR prima e dopo il riavvio. Statistiche e sidecar invariati, `librimela.lua` riscritto con le impostazioni conservate; KOReader crea da solo `hotkeys.lua` e `vocabulary_builder.sqlite3`. Sull'emulatore (simulazione Colorsoft): pannello Aa che resta scorso dopo una scelta (notte), «‹» di Statistiche toccato sotto la barra torna ad Altro, in Altro lo spazio sotto la barra apre i Controlli; 0 ERROR. La scheda di una serie con un capitolo nuovo non è stata vista con una voce vera. |
| Emulatore, aggiornamento in-app 4.10.22 → 4.10.37 (E-3), con Tascabile 0.41.0 | ok il 15/12: asset di GitHub uguali alla build pulita, note della 4.10.37 nel dialogo, SHA-256 verificato, exit code 85, 0 ERROR prima e dopo il riavvio. Statistiche e sidecar invariati, `librimela.lua` riscritto con le impostazioni conservate; KOReader crea da solo `hotkeys.lua` e `vocabulary_builder.sqlite3`. |
| Emulatore, aggiornamento in-app 4.10.22 → 4.10.36 (E-3), con Tascabile 0.41.0 | ok il 14/12: SHA-256 verificato, exit code 85, 0 ERROR; statistiche e sidecar invariati, impostazioni conservate. |
| Emulatore, aggiornamento in-app 4.10.22 → 4.10.34 (E-3), con Tascabile 0.37.5 | ok il 13/12: SHA-256 verificato, exit code 85, 0 ERROR, `color_fix` non salvato, Media spuntata; in un PDF «Questo libro: a colori» salvato nel sidecar e ritrovato riaprendo; statistiche 2 → 4, integrità ok |
| Pacchetto riproducibile 4.10.34 | ok: build pulita in WSL da `git archive`, SHA-256 uguali agli asset della release (`c1a0d9e6…`, `2c735649…`) |
| Emulatore con copia del Kindle, aggiornamento in-app 4.10.22 → 4.10.28 | ok il 13/12, su una copia nuova (percorsi riscritti, schermo :79): trovata la 4.10.28 con le note, SHA-256 verificato, exit code 85, 0 ERROR. Home, Libreria (109 titoli), Cronologia, Statistiche e Dune come prima; «Correzione colori: Media» di partenza, nessun valore salvato. Uscita dal menu: statistiche 626 → 629, integrità ok su statistiche e bookinfo. Restano i nomi a hash e «Senza titolo» (correzione in Tascabile 0.37.1). Copia e istanza cancellate |
| Emulatore con copia del Kindle, «Correzione colori» prima della release (main 9334c47) | ok il 13/12: fumetto sintetico a colori riconosciuto e saturato (Spenta ~51 ms per pagina nuova, Leggera ~61-66 ms), Libreria a Forte con `flashui` e dither al cambio pagina, 2.5-3.9 ms per schermata di copertine; fumetto in bianco e nero a Media invariato. Misure in `correzioni/colori-studio.md` delle note |
| Emulatore con copia del Kindle, aggiornamento in-app 4.10.22 → 4.10.27, con «Ripristina griglia precedente» | ok il 13/12, su una copia nuova del profilo vero (percorsi riscritti, schermo :79). Trovata la 4.10.27, SHA-256 verificato, exit code 85, nessun ERROR. Il `backup_coverbrowser` vero (formato prima di `v = 2`) è tornato: da Altro › Impostazioni di KOReader › LibriMela › Salvaschermo e libreria (lì non ci sono più griglia, stato dei plugin e copertine arrotondate), messaggio «Impostazioni originali di Cover Browser ripristinate». In `bookinfo_cache.sqlite3` `nb_rows_portrait` passa da 3 a 2, `unified_display_mode`, `show_progress_in_mosaic`, `hide_file_info` e le colonne e righe orizzontali tornano vuote, `files_per_page` e i modi `mosaic_image` restano; la copia sparisce da `librimela.lua`. Dopo il riavvio Home e Libreria come prima, il file manager di KOReader in 3×2. Un libro aperto e uscita da Exit: statistiche da 626 a 631, `integrity_check` ok su statistiche e cache delle copertine. Questa non è una prova sul Kindle |
| Emulatore, aggiornamento in-app 4.10.22 → 4.10.28 (E-3), dal modo SimpleUI, con Tascabile 0.37.1 | ok il 13/12: note della 4.10.28 nel dialogo, SHA-256 verificato, exit code 85, 0 ERROR; dopo il riavvio Schermo e refresh mostra «Correzione colori: Media» con «Media (consigliato)» selezionato e `color_fix` non salvato; un libro aperto, statistiche 2 → 4 righe, integrità ok |
| Emulatore, aggiornamento in-app 4.10.22 → 4.10.27 (E-3), dal modo SimpleUI, con Tascabile 0.36.1 | ok il 13/12: SHA-256 verificato, exit code 85, dopo il riavvio cambia solo `librimela.lua`. LibriMela › Salvaschermo e libreria: le voci del salvaschermo e «Ripristina griglia precedente», che senza copia dice «Nessun backup della griglia da ripristinare.». Aperto un libro: statistiche da 2 a 5, `integrity_check` ok, nessun ERROR |
| Emulatore con copia del Kindle, aggiornamento in-app 4.10.22 → 4.10.26 | ok il 13/12, sul profilo vero copiato dal Kindle (in una copia mia, con i percorsi riscritti; AniList in sola lettura e sincronizzazioni spente come nella copia di riferimento). Altro › Aggiornamenti: «Installata 4.10.22», Tascabile 0.36.2. Trovata la 4.10.26 con le note, SHA-256 verificato, riavvio (exit code 85). La 4.10.26 apre la Home vera senza errori: Continua a leggere, Recenti, Libreria (108 titoli, copertine), Cronologia, Statistiche. Aperto un libro dalla Home: pagine girate, tendina del lettore. Uscita da KOReader con Exit: statistiche da 626 a 631 righe, `integrity_check` ok, sidecar del libro salvato, nessun ERROR. Questa non è una prova sul Kindle. |
| Emulatore, aggiornamento in-app 4.10.22 → 4.10.26 (E-3), dal modo SimpleUI, con Tascabile 0.36.1 | ok il 13/12: trovata la 4.10.26, SHA-256 verificato, exit code 85; dopo il riavvio cambia solo `librimela.lua`. La 4.10.26 parte sulla libreria nativa senza errori; scelta la Home LibriMela, aperto un libro, tendina del lettore come prima. Statistiche da 2 a 7 righe, `integrity_check` ok, nessun ERROR. SimpleUI vero non provato |
| Emulatore, aggiornamento in-app 4.10.22 → 4.10.25 (E-3), dal modo SimpleUI, con Tascabile 0.36.1 | ok il 13/12: la 4.10.22 con `ui_mode = "simpleui"` e Tascabile 0.36.1 acceso. Trovata la 4.10.25 con le note, SHA-256 verificato, riavvio (exit code 85); dopo il riavvio cambia solo `librimela.lua`. La 4.10.25 parte sulla libreria nativa senza errori. Scelta la Home LibriMela: c'è «Esplora»; Altro › Aggiornamenti mostra «Tascabile E-Ink, installata 0.36.1» e «Controlla» apre il controllo di Tascabile (trovata la 0.36.3, annullato). Aperto un libro dalla Home: statistiche da 2 a 6 righe, `integrity_check` ok, nessun ERROR. Nessuna serie di Tascabile nel profilo di prova: azioni e capitoli nascosti provati solo nei test. Installazione temporanea, cancellata dopo |
| Emulatore, aggiornamento in-app 4.10.22 → 4.10.24 (E-3), dal modo SimpleUI e con residui della 2.x | ok il 13/12: la 4.10.22 con `ui_mode = "simpleui"`, `day_theme = "quiet"` senza `theme`, `night_suspended` e un `applebooks_experience.lua`. Trovata la 4.10.24 con le note (senza asterischi), SHA-256 verificato, riavvio (exit code 85). La 4.10.24 parte sulla libreria nativa senza errori; `applebooks_experience.lua` intatto, `day_theme` resta e si legge con `Themes.LEGACY` (nessun «unknown theme» nel log). `night_suspended` l'aveva già consumato la 4.10.22 all'avvio. Aperto un libro: statistiche da 2 a 6 righe, `integrity_check` ok, nessun ERROR. Installazione temporanea, cancellata dopo |
| Emulatore, aggiornamento in-app 4.10.22 → 4.10.23 (E-3), dal modo SimpleUI | ok il 13/12: la 4.10.22 con `ui_mode = "simpleui"`, `backup_simpleui` e `simpleui_home_offered` partiva sulla libreria nativa con «Home di SimpleUI con i moduli LibriMela» segnato. Da LibriMela › Avanzate › Aggiornamenti: trovata la 4.10.23 con le note, SHA-256 verificato, riavvio (exit code 85). La 4.10.23 parte sulla libreria nativa, senza domande né errori; «Home e interfaccia» mostra due scelte con «Interfaccia nativa» segnata, in «Salvaschermo e libreria» non c'è più la voce SimpleUI. Il file conserva `ui_mode` e `backup_simpleui` (non letti); `last_start.mode` diventa «native». Aperto un libro: statistiche da 2 a 6 righe, `integrity_check` ok, nessun ERROR. Installazione temporanea, cancellata dopo |
| Emulatore, aggiornamento in-app 4.10.21 → 4.10.22 (E-3) | ok il 13/12: trovata la 4.10.22 con le note, SHA-256 verificato, riavvio (exit code 85); l'installazione l'ha fatta la 4.10.21, quindi con l'elenco dei moduli letto dal disco. Dopo il riavvio cambia solo `librimela.lua`; aperto un libro, statistiche da 2 a 4 righe, `integrity_check` ok, nessun ERROR. Installazione temporanea, cancellata dopo |
| Emulatore, aggiornamento in-app 4.10.20 → 4.10.21 (E-3) | ok il 12/12: trovata la 4.10.21 con le note, SHA-256 verificato, riavvio (exit code 85). Dopo il riavvio cambia solo `librimela.lua`; aperto un libro, statistiche da 2 a 4 righe, `integrity_check` ok, nessun ERROR. Con `twelve_hour_clock` acceso l'orologio della Home mostra «11:48 PM». Installazione temporanea, cancellata dopo |
| Emulatore, aggiornamento in-app 4.10.19 → 4.10.20 (E-3) | ok il 12/12: trovata la 4.10.20 con le note. Il primo tentativo è fallito per la rete dell'emulatore («File .sha256 non scaricato: Connessione non riuscita (wantread)», nessuna installazione); il secondo ha verificato lo SHA-256 e riavviato (exit code 85). Dopo il riavvio cambia solo `librimela.lua`; aperto un libro, statistiche da 2 a 4 righe, `integrity_check` ok, nessun ERROR. Installazione temporanea, cancellata dopo |
| Emulatore, aggiornamento in-app 4.10.18 → 4.10.19 (E-3) | ok il 12/12: trovata la 4.10.19 con le note della release, SHA-256 verificato, riavvio (il log dice «exit code: 85»). Dopo il riavvio statistiche (righe e somma delle durate), `history.lua` e file `.sdr` identici; cambia solo `librimela.lua`. Aperto un libro, il plugin delle statistiche scrive le sue righe (da 2 a 5, durata da 62 a 138 s, `integrity_check` ok), nessun ERROR nel log. Installazione temporanea, non `~/koreader`, cancellata dopo |
| Emulatore, profilo tipografico (4.10.19) | ok il 12/12 nel libro di calibrazione: «Arioso» applicato dal menu, il log di crengine riporta un solo «rendering hash changed» (una sola impaginazione), pagine da 13 a 18 |
| Misure del blocco B (4.10.19), nei test | profilo «Classico»: impaginazioni da 6 a 1 (modello di `ReaderRolling`: un'impaginazione per evento di layout fuori da `BatchedUpdate`). 500 serie finte, 3 × `arrange("manga","title")`: letture di chiavi da 564000 a 500, tempo da 316 a 2 ms (lupa sul PC). 500 fumetti finti, 3 × `arrange("manga")`: aperture di sidecar da 1500 a 500. Tempi sul Kindle da provare |
| Emulatore, «Da leggere» (4.10.17) | ok il 12/12 su una copia di prova con un'evidenziazione: nel sidecar cambia solo `status` («reading» → «new»), il libro passa nello scaffale «Da leggere» della Home, riaperto ha pagina ed evidenziazione e torna «reading» |
| Pacchetto riproducibile 4.10.28 | ok: lo ZIP costruito da un clone LF in WSL ha gli stessi SHA-256 degli asset della release (`d66f4d12…`, `f7d151b2…`) |
| Pacchetto riproducibile 4.10.27 | ok: lo ZIP costruito da un clone LF in WSL ha gli stessi SHA-256 degli asset della release (`3563ef40…`, `be9feae8…`) |
| Emulatore, schermate del gruppo 4 | prima (4.10.15) e dopo su Colorsoft e Paperwhite, verticale e orizzontale; «Da leggere» ed «Elimina…» provati su copie di libri di prova. Non provato sul Kindle fisico |

A ogni push la CI (`ci.yml`) esegue luacheck, sintassi, i due test, il pacchetto e il controllo
dei metodi di KOReader agganciati; `release.yml` gira solo sui tag `v*.*.*`. Livelli di prova (test, emulatore,
Kindle) e dove sono stati fatti finora: `docs/08-matrice-compatibilita.md`; diari delle prove
fino alla 4.10.10 in `docs/archivio/` (`TEST_RESULTS.md`, `FINAL_TEST_REPORT.md`).

## Dove riprendere

`NEXT_TASKS.md`. Ambiente dell'emulatore ricreato il 09/12/2026 (punto 3).

## Su main dopo la 4.10.35 (14/12/2026), per la prossima release

La prova finale della sessione di analisi (4.10.35 con Tascabile 0.40.4, copia del Kindle) è passata: base stabile. Tre osservazioni basse, corrette su `main` senza release; da mettere nel CHANGELOG della prossima.
- O3: `_meta.lua` senza `name`. KOReader dalla 2026.07 prende il nome dalla cartella e dava un WARN a ogni avvio; le versioni prima lo prendono da `main.lua` (`name = "librimela"`). Test su `_meta.lua` e su `main.lua`.
- O1, solo simulazione: in `tools/colorsoft_sim/panel.lua` i 16 livelli si fanno sull'ingresso, prima di portare la luminosità fra inchiostro e carta. Prima restavano circa 9 livelli: i grigi quasi bianchi (#EF, #E2) sparivano nella carta e col Bayer alcuni punti erano più chiari della carta. Test 47/47.
- O2: tornando da un libro la schermata di LibriMela si apre con l'evento Show del FileManager, nello stesso disegno del «full» di KOReader: un lampo solo. Simulazione con un fumetto chiuso verso la Home: prima `full` GC16 e poi `flashui` GCC16, ora un solo `full` GCC16; 0 ERROR. All'avvio di KOReader restano due refresh come prima (il primo è di KOReader, prima del FileManager). Con un capitolo di Tascabile restano due lampi: Tascabile riapre la sua pagina al tick dopo (T-08 in `KNOWN_LIMITATIONS.md`, lato Tascabile).
- Test 773/773, 1312/1312, simulazione 47/47, luacheck 0. Non provato sul Kindle fisico.

## 4.10.35 (14/12/2026)

Ritocchi della revisione della 4.10.34 (che la giudica la base stabile della Correzione colori).
- D2: con i colori cambiati a mano in KOReader «Questo libro» dice «colori scelti a mano», nessuna voce è spuntata, e scegliendone una il libro torna a LibriMela (`CF.giveBack`: `librimela_color_choice = false` fino alla prossima scelta a mano, anche per le scelte di prima della 4.10.28).
- D3: cambiando livello a menu aperto «Questo libro» compare o sparisce subito (la lista aperta si riempie di nuovo).
- D6: il test di M5 guarda la saturazione con cui la pagina è disegnata; nuovi test per bordi in alto e in basso (M4), seconda tinta su tre settori (M2), voci con i colori scelti a mano (M1). Mutazioni: 9 su 9 prese (le 4 della revisione e 5 sulle correzioni).
- D7 non corretto: tenere la saturazione fissa in vista continua darebbe la saturazione a colori alle carte tinte. Scritto in L-05 con D1, D5, T4, i fumetti con colori di una sola famiglia e il poco colore vicino al limite. D90: due tinte lontane da 60° a 120° (D4).
- Test 765/765 e 1312/1312, simulazione 44/44, luacheck 0, CI verde su 42788f0; tag v4.10.35, 4 asset, SHA-256 uguali alla build pulita in WSL (zip 2cdde7a9…, update 53b7e75e…).
- E-3 nell'emulatore: 4.10.22 → 4.10.35 con Tascabile 0.37.5, SHA verificato, uscita 85, 0 ERROR, impostazioni conservate, `color_fix` non salvato, Media spuntata. Nel PDF di prova: Spenta e poi Media a menu aperto, «Questo libro» sparisce e torna subito; dopo un tocco sulla Saturazione di KOReader la voce dice «colori scelti a mano» con nessuna scelta spuntata; «Automatico» la spunta e il sidecar ha `librimela_color_choice = false`. Statistiche 2 → 3 righe, integrità ok (la riga di chiusura di KOReader non è nel registro della seconda sessione: statistiche e sidecar però salvati); istanza cancellata.
- Prova sulla copia del Kindle non fatta per questa release: la prova finale con Tascabile 0.40.4 la fa la sessione di analisi.
- Non provato sul Kindle fisico.

## 4.10.34 (13/12/2026)

Revisione della 4.10.33 (T1 alta, T2 e T3 medie); l'utente ha scelto «Semplificare».
- Correzione colori prudente: nel dubbio una pagina è in bianco e nero. È a colori solo con un colore vivo lontano da ogni carta possibile, o con due tinte di tonalità lontane almeno 75°, su almeno il 3 % dei punti; una tinta sola è una carta. Si giudica solo la pagina sullo schermo (senza le bande dello zoom) e senza il 4 % di ogni bordo; niente dipende dai punti più chiari. Tolte stima della carta, carta uniforme, regola dell'1 % e canali tagliati presi per 255 o 0 (T1-T3).
- Nuovo «Questo libro: automatico / a colori / bianco e nero» nel menu della Correzione colori (impostazione del libro `librimela_color_book`), con un fumetto o PDF aperto e un livello diverso da Spenta. L-05 riscritto: i colori tenui possono restare grigi.
- Test 751/751 e 1312/1312 (nuovo: la copertina oltre il tetto non si copia, M5 della revisione), simulazione 44/44, luacheck 0. Mutazioni: 12 su 12 prese, più M5.
- Simulazione (72 prove: zoom di partenza, «Pagina intera» e «Larghezza», Media e Forte; libri nuovi con le bande e con i bordi dello scanner): carte con bande o bordi GCC16 0 a ogni zoom e livello; fumetti a colori tutte le pagine a colori, anche con le bande; manga-pastello GCC16 da 23 a 11 (restano a colori copertina, pagina azzurra e quattro riquadri); rendering come a Spenta salvo le 3 pagine a colori dopo una grigia del libro alternato; 0 ERROR. Misure in `correzioni/simula-colorsoft/misure-41034.md` delle note.
- CI verde su a94f42b; tag v4.10.34, 4 asset, SHA-256 uguali alla build pulita in WSL (zip c1a0d9e6…, update 2c735649…).
- E-3 nell'emulatore: 4.10.22 → 4.10.34 con Tascabile 0.37.5, SHA verificato, uscita 85, 0 ERROR, impostazioni conservate, color_fix non salvato, Media spuntata. Nel PDF di prova il menu mostra «Questo libro: automatico»; «A colori» si salva nel sidecar e riaprendo il libro il menu dice «Questo libro: a colori». Uscita pulita, statistiche 2→4 righe, integrità ok; istanza cancellata.
- Emulatore con copia del Kindle (aggiornamento 4.10.22 → 4.10.34, Tascabile 0.37.5): SHA verificato, uscita 85, 0 ERROR; Cronologia e Più letti ok; uscita pulita, statistiche 626 → 626, integrità ok; copia cancellata.
- Non provato sul Kindle fisico.

## 4.10.33 (13/12/2026)

Correzione della 4.10.32, trovata con la simulazione dopo il rilascio.
- Correzione colori: una tinta uniforme non è carta se almeno l'1 % dei punti è chiaro, lontano dalla tinta e meno colorato di lei. Le pagine menta e lavanda di manga-pastello (carta solo nei margini sottili e fra le vignette, 9 punti chiari su 490) tornano a colori. Trovato con una patch di misura nell'emulatore che salva le regioni giudicate grigie; la prova senza emulatore sui PNG interi non lo vedeva, perché KOReader taglia i margini.
- Simulazione (dopo lo spostamento di WSL su E:), 8 pagine avanti e indietro, Media: manga-pastello GCC16 23, 9 rendering (4.10.31: 23, 10; 4.10.32: 15); manga-carte GC16 7, GCC16 0; rosa pallido 9 rendering; libro alternato 11; fumetto a colori 8; seppia 4 GCC16, misto 8; seppia forte a Forte GC16 7 come a Spenta; 0 ERROR.
- Test 667/667 e 1311/1311, simulazione 44/44, luacheck 0, CI verde su 9b706d6; tag v4.10.33, 4 asset, SHA-256 uguali alla build pulita in WSL (zip 758618ca…, update 83fc4734…).
- E-3 nell'emulatore: 4.10.22 → 4.10.33 con Tascabile 0.37.5, SHA verificato, uscita 85, 0 ERROR, impostazioni conservate, color_fix non salvato, Media spuntata nel menu, libro aperto e pagine girate, uscita pulita, statistiche 2→3 righe, integrità ok; istanza cancellata.
- Emulatore con copia del Kindle (aggiornamento 4.10.22 → 4.10.33, Tascabile 0.37.5): SHA verificato, uscita 85, 0 ERROR; Cronologia e Più letti con le copertine delle serie ok; uscita pulita, statistiche 626 → 626, integrità ok; copia cancellata.
- Non provato sul Kindle fisico.

## 4.10.32 (13/12/2026)

Revisione della 4.10.31 (S1 e S2 medie, S3-S6 basse).
- Correzione colori: verdetto uguale a ogni saturazione, un canale tagliato a 255 o 0 si prende per quel valore (S1); carta anche una tinta fredda o rosata se copre in modo uniforme l'85 % dei punti chiari (calda fino a 0.5, altre fino a 0.2) (S2); nella vista a pagina il secondo riquadro e una pagina grigia rivista tengono la saturazione con cui la pagina è stata disegnata (S3); vicino a 1 px, le linee di 2 px contano (S5).
- Copertine dei fornitori: 3 MB l'una e 16 MB in tutto (S4); link pendente rifiutato (S6); test vero di onReaderReady che libera le copertine.
- Simulazione Colorsoft dopo lo spostamento di WSL su E: (`correzioni/simula-colorsoft/misure-41032.md` delle note), libri da 8 pagine, avanti e indietro: carte colorate a Media GC16 7, GCC16 0, 8 rendering, come a Spenta (4.10.31: GCC16 16); rosa pallido 9 rendering (4.10.31: 14); libro alternato con riquadri 11 rendering, Spenta 8 (4.10.31: 15); fumetto a colori 8 come a Spenta; vista continua alternata 13 come la 4.10.31; seppia e misto come la 4.10.31; 0 ERROR. Correzione dopo il rilascio: manga-pastello dava GCC16 15 contro 23 della 4.10.31 rimisurata: le pagine menta e lavanda erano grigie (difetto della 4.10.32, corretto nella 4.10.33). Prova senza emulatore sui PNG: carte grigie, rosa pallido stabile, pastello a colori, a 1.0, 1.35 e 1.5.
- Test 656/656 e 1311/1311, simulazione 44/44, luacheck 0, CI verde su 7a8d3be; tag v4.10.32, 4 asset, SHA-256 uguali alla build pulita in WSL (da `git archive` lanciato su Windows; zip dc45356f…, update 78b70d8c…).
- E-3 nell'emulatore: 4.10.22 → 4.10.32 con Tascabile 0.37.5, SHA verificato, uscita 85, 0 ERROR, impostazioni conservate, color_fix non salvato dopo l'aggiornamento, Media spuntata nel menu (un mio tocco ha poi scelto Spenta: salvata, come deve), libro aperto e pagine girate, uscita pulita, statistiche 2→4 righe, integrità ok; istanza cancellata.
- Emulatore con copia del Kindle (aggiornamento 4.10.22 → 4.10.32, Tascabile 0.37.5): SHA verificato, uscita 85, 0 ERROR; Cronologia e Più letti con le copertine delle serie ok; uscita pulita, statistiche 626 → 626, integrità ok; copia cancellata.
- Non provato sul Kindle fisico.

## 4.10.31 (13/12/2026)

Revisione della 4.10.30 (R1 e R2 medie, R3-R7 basse).
- Correzione colori: una pagina nuova si disegna con la saturazione con cui KOReader l'ha preparata (hint) e si giudica dividendo il colore per quella saturazione: nessun rendering in più (R1). Carta = terzo meno colorato dei punti chiari ai bordi, solo se tinta calda e debole; un punto è colore se dista almeno 24 dal segmento grigio-carta: fondi pastello a colori (R2). Frange sottili dello scanner ignorate (R3).
- Copertine dei fornitori: link seguiti con realpath, `cover_dir` relativo o «/» nel log (R4); memoria delle copertine fino a 4 MB, liberata all'apertura di un libro (R5); test della data del file (R6); D90, commenti, aiuto e CHANGELOG (R7); alias rinnovati solo quando il fornitore risponde.
- Simulazione Colorsoft con rendering contati (`correzioni/simula-colorsoft/misure-41031.md` delle note): fumetto a colori a Media 8 rendering per 8 pagine come a Spenta (4.10.30: 16), anche in vista continua; manga-pastello 23 GCC16 (4.10.30: 7), pesca e limone grigi nei riquadri (L-05); carta gialla 4 GCC16 (copertina), misto 8, seppia forte a Forte come Spenta; 0 ERROR.
- Test 626/626 e 1309/1309, simulazione 44/44, luacheck 0, CI verde su 3fffa50; tag v4.10.31, 4 asset, SHA-256 uguali alla build pulita in WSL (zip af96384c…, update 3b4f8eb7…).
- E-3 nell'emulatore: 4.10.22 → 4.10.31 con Tascabile 0.37.5, SHA verificato, uscita 85, 0 ERROR, impostazioni conservate, color_fix non salvato, Media spuntata nel menu, libro aperto e pagine girate, uscita pulita, statistiche 4 righe alla fine, integrità ok; istanza cancellata.
- Emulatore con copia del Kindle (aggiornamento 4.10.22 → 4.10.31, Tascabile 0.37.5): SHA verificato, uscita 85, 0 ERROR; Home, Cronologia (One Piece con la copertina della serie) e Più letti (copertine delle serie) ok; uscita pulita, statistiche 626 → 626, integrità ok; copia cancellata.
- Non provato sul Kindle fisico.

## 4.10.30 (13/12/2026)

Revisione della 4.10.29 (N1 alta, N2-N10, B5) e nota di Tascabile 0.38.0 su `on_refresh`.
- Correzione colori: pagina giudicata sui pixel con la saturazione del libro; un punto fra grigio neutro e tinta della carta non è colore; saturazione del livello solo sulle pagine a colori, ridisegnate nello stesso disegno (N1, N4); chiave della vista continua dalle pagine sullo schermo (N5); lampo a ogni arrivo su una pagina a colori, documentato (N6); al massimo 2000 verdetti (N7).
- Copertine dei fornitori: 24 copertine scalate in memoria (N2), `describe` una volta per file e schermata, alias rinnovati una volta per sessione, Più letti solo per le righe disegnate (N3), `cover_file` solo nella cartella del fornitore (`cover_dir`) e fino a 4 MB (N8); test di rinomina vero (N9); «Ripristina tutto» con backup della griglia rovinato (B5).
- Simulazione Colorsoft (manga sintetici di `tools/colorsoft_sim/manga_sintetici.py`, vista a pagina, 15 tocchi avanti e indietro): carta gialla + copertina a colori a Media 4.10.29 GCC16 31, 4.10.30 GCC16 4 (solo la copertina, come con le pagine grigie); pagina 5 a colori vista; seppia forte a Forte come Spenta. Note: `correzioni/simula-colorsoft/misure-41030.md`.
- Test 596/596 e 1293/1293, simulazione 44/44, luacheck 0, CI verde su 3e71afa; tag v4.10.30, 4 asset, SHA-256 uguali alla build pulita in WSL (zip 391adbfc…, update 23e61d82…).
- E-3 nell'emulatore: 4.10.22 → 4.10.30 con Tascabile 0.37.5, SHA verificato, uscita 85, 0 ERROR, impostazioni conservate, color_fix non salvato, Media spuntata nel menu, statistiche 2→7 righe, integrità ok.
- Emulatore con copia del Kindle (aggiornamento 4.10.22 → 4.10.30, Tascabile 0.37.5): uscita 85, 0 ERROR; Home, Cronologia (One Piece con la copertina della serie), Lettura e Più letti (copertine delle serie) ok; uscita pulita, statistiche 626 → 626, integrità ok; copia cancellata.
- Non provato sul Kindle fisico.

## 4.10.29 (13/12/2026)

- Test 573/573 e 1265/1265, simulazione 44/44, luacheck 0, CI verde su 43fb710; tag v4.10.29, 4 asset, SHA-256 uguali alla build pulita in WSL (zip 5ea5da35…, update c8d6d5f2…).
- Simulazione Colorsoft (manga sintetico con copertina a colori, vista a pagina): pagine in bianco e nero con gli stessi lampi di Spenta, GCC16 solo sulla copertina; EPUB: a Spenta 0 GCC16 (prima 3). Misure nelle note, `correzioni/simula-colorsoft/misure-41029.md`.
- E-3 nell'emulatore: 4.10.22 → 4.10.29 con Tascabile 0.37.5, SHA verificato, uscita 85, 0 ERROR, impostazioni conservate, color_fix non salvato, statistiche 2→4 righe, integrità ok.
- Emulatore con copia del Kindle (main prima del rilascio e aggiornamento 4.10.22 → 4.10.29, Tascabile 0.37.5): uscita 85, 0 ERROR; Home, Libreria, Cronologia, Lettura, Più letti e Dune ok; copertine della serie in Cronologia e Più letti; uscita dal menu (0); statistiche integre, libri 25 = 25. Copia cancellata.
- Non provato sul Kindle fisico.

