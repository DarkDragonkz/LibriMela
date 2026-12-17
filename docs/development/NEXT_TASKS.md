# Prossimi task

Aggiornato al 13/12/2026 (4.10.22). Priorità dell'utente: stabilità sul Kindle, estetica e
rifinitura, codice più snello; niente funzioni nuove. Meno release, che accumulano correzioni
(decisioni dell'08/12/2026 in `DECISIONS.md`). Limiti accettati: `KNOWN_LIMITATIONS.md`.

## Aperti, in ordine

1. **Prove sul Kindle.** L'utente le comunica in chat; registrarle nella tabella «Prove sul Kindle»
   di `CHECKPOINT.md`. Il 13/12/2026, con la 4.10.22, l'utente ha provato tutti i punti «Da provare
   sul Kindle» delle release dalla 4.10.14 alla 4.10.22 su un Kindle Colorsoft: nessun problema
   rilevato. Il punto solo per il Colorsoft (lampi con «Colori pieni», 4.10.14) è provato. Quello
   su un Paperwhite più vecchio (4.10.19) no: l'utente non ha un Paperwhite, il Paperwhite si prova
   solo nell'emulatore (limite noto K-13 in `KNOWN_LIMITATIONS.md`). Prova possibile sul Colorsoft
   per il bianco e nero (K-05, in parte): Impostazioni di KOReader › Schermo › «Resa dei colori»
   spenta, poi Home, Libreria, Altro e un fumetto: LibriMela disegna come su uno schermo in bianco
   e nero (niente arancione, `UI.colorOn` falso) e tutto resta leggibile. Restano da guardare,
   perché nell'emulatore non si provano:
   - Altro › Aggiornamenti, compresa la riga KOReader (K-04);
   - tempi della Libreria con la libreria reale (K-07): in parte coperto dal punto della 4.10.19
     (Libreria e Home con molti libri, ok);
   - anello dell'obiettivo e minuti di oggi dopo una lettura (K-09): in parte coperto dal punto
     della 4.10.16 («min oggi» uguale a «oggi» di Lettura, ok);
   - sospensione con la Home aperta, rete assente o lenta (K-03).
   Non più aperto: «Ripristina la Home di prima» con SimpleUI vero (K-11), perché dal 13/12/2026
   l'utente non usa più SimpleUI; la 4.10.23 ha tolto il modo SimpleUI (D89).
   Correzioni delle release 4.10.11–4.10.13, provate solo nei test e nell'emulatore:
   - «Esci da KOReader» in Altro › Spegni, riavvia, sospendi (4.10.11);
   - copertine nitide nella Libreria (4.10.12);
   - minuti di oggi nella Home con le statistiche aperte in sola lettura, anche con il WAL del
     Colorsoft (4.10.13);
   - riga «Hook di classe» in Altro › Diagnostica: tutti «sì» (4.10.13).
2. **Correzioni da quanto emerge sul Kindle.**
3. **Ambiente dell'emulatore: ricreato il 09/12/2026.** `~/koreader-dev/env.sh` (`KODEV`,
   `KOREADER=~/koreader`, `PLUGINS_DIR=~/koplugins`) e `link-plugins.sh`; `tools/emulatore.sh
   start` sul Colorsoft parte senza errori (profilo nuovo `ko_home_librimela`). Da ricreare quando
   servono: libri di prova (`books_librimela` è vuota), copia del Kindle (`emulatore.sh kindle
   DIR`), Tascabile in `~/koplugins` per le prove d'integrazione (SimpleUI non serve più dalla
   4.10.26). `stop` senza SEP usa `pkill -f` su «luajit…reader»: lanciarlo da solo, mai con un
   emulatore di Tascabile acceso; con SEP=1 ferma solo la propria istanza e, dal 13/12/2026,
   chiude KOReader prima dello schermo.
4. **Matrice dei dispositivi unica**, condivisa con Tascabile: PW3 e PW4 (1072×1448), PW5
   (1236×1648), PW 2024 e Colorsoft. Incoerenza da chiudere: Colorsoft 1272×1696 in LibriMela
   (`tools/emulatore.sh`, dal `crash.log` del Kindle, e `docs/08-matrice-compatibilita.md`) contro
   1264×1680 in Tascabile (`AGENTS.md`, `emulatore.sh`).
5. **Superato il 14/12/2026 (D91):** lo stile «Kindle» è scartato, resta solo Mela. ~~Modulo unico di colori e misure~~ (token di colori, spazi e raggi, da cui derivare
   `API.COLORS`): oggi le palette sono sparse in `UI.COLOR`, `W.C`, `TMR.COLOR` e `API.COLORS`.
   Arancio dell'accento dello stile Mela da scegliere (punto aperto in `docs/03-design-system.md`),
   solo sul Colorsoft; sul Paperwhite l'accento è inchiostro nero (D81, scelta dell'08/12/2026).
6. **Superato il 14/12/2026 (D91):** ~~Stile «Kindle»~~ (D80) in LibriMela e Tascabile, definito una volta nella UI API, con la
   palette B decisa in D85 e le copertine a colori sul Colorsoft. Da fare dopo il punto 5.
   L'08/12/2026 l'utente ha mandato una foto della Libreria sul Colorsoft («tutto un po' sfocato
   con una patina»): con lo stile Mela le righe a `#D6D6D6`/`#E2E2E2` sono quasi invisibili sul
   bianco (1,3–1,5:1) e le schede a `#F2F2F2` velano lo sfondo; la palette B alza questi valori.
7. **Risolto nella 4.15.0 (A-6):** ~~Controllo degli aggiornamenti sincrono~~. Il controllo
   automatico (`LibriMela:autoCheckUpdates`) parte `AUTO_CHECK_DELAY` (5 s) dopo la Home e chiede a
   GitHub in un sottoprocesso (`Updater.checkInBackground`, `ffi/util.runInSubProcess`): la Home
   risponde ai tocchi; oltre 120 + 15 s il sottoprocesso si ferma. Resta sincrono, con il messaggio
   «Controllo degli aggiornamenti…», il controllo a mano di Altro › Aggiornamenti. Da provare sul
   Kindle con una rete lenta (K-03).
8. **E-1, indice persistente su disco**: non introdotto (D73, L-02); si riapre se i tempi del
   Kindle (K-07) superano circa 1 s.

Tascabile, da correggere nel suo repository (nessuna modifica in LibriMela): dopo «Segna tutto come
letto» la didascalia di una serie resta «Da leggere» (`librimela_library.lua`, prima `simpleui_library.lua`, `M.caption` guarda
solo l'ultimo capitolo aperto). Diagnosi e proposta mandate a Tascabile il 08/12/2026; LibriMela
rilegge già le voci (test in `tools/test_standalone.lua`). Limiti accettati: `KNOWN_LIMITATIONS.md` §5.

## Idee non prioritarie

Tiny Critter, citazioni, wallpaper, pacchetti di icone, animazioni delle copertine, editor della
Home a griglia libera, schermate multiple.
