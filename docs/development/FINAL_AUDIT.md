# Audit finale (missione «Final production readiness»)

07/12/2026, aggiornato l'08/12/2026 con la riconciliazione finale. Versione finale: **LibriMela 4.10.10**
(tag `v4.10.10`, release normale, Latest); fine della missione: 4.10.9. Base di partenza: 4.10.5.

## In breve

LibriMela 4.10.10 è pronta per l'installazione dall'updater integrato. Tutte le voci della
matrice di finalizzazione che si potevano chiudere senza il Kindle sono chiuse e verificate.
Restano aperte solo voci che richiedono il dispositivo reale. La riconciliazione finale con
Tascabile E-Ink 0.28.0 (08/12/2026) ha chiuso tutte le voci che i due progetti si attribuivano a
vicenda: nessuna resta senza responsabile.
Due revisioni indipendenti, sicurezza e correttezza, hanno trovato dieci problemi, tutti corretti
nella 4.10.9.

**Il collaudo sul Kindle non è stato eseguito in questa missione.** Ogni prova qui citata è di
uno di questi tre livelli: test automatici (T), LuaJIT e librerie vere di KOReader (R), emulatore
(E). Nessuna è sul dispositivo (K).

## Stato della matrice

Fonte: [`FINALIZATION_MATRIX.md`](FINALIZATION_MATRIX.md).

| Stato | Voci | Cosa sono |
|---|---|---|
| Chiuso | 64 | fatto e verificato al livello indicato in ogni riga (52 della missione, 12 della riconciliazione con Tascabile) |
| Kindle | 6 | richiedono il dispositivo: collaudo X-12, NT-1/NT-2, X-15, X-17, INV-061 (ritorno dalla serie, già provato nell'emulatore) e le misure E-2 da raccogliere dal log (`KNOWN_LIMITATIONS.md` §4) |
| Tascabile | 0 | LM-020 e la documentazione di C3 chiuse con Tascabile 0.27.0 e 0.28.0 |
| Eccezione motivata | 2 | S-02 (nessuna firma del pacchetto) e X-27 (test sul testo del sorgente) |
| Parziale | 1 | X-07: aggiornamento senza rete, non riproducibile nell'emulatore |
| Aperto | 1 | LM-113: anello dell'obiettivo, segnalato sul Kindle, mai riprodotto |

## Cosa ha prodotto la missione

| Fase | Risultato | Dove |
|---|---|---|
| Inventario | matrice unica di requisiti, compiti e verifiche | `FINALIZATION_MATRIX.md` |
| G1 funzioni | parità della Libreria con Tascabile 0.22.1, LM-014, LM-032, LM-038b, LM-055, C3, statistiche, menu nativi | `LIBRARY_PARITY.md`, `TEST_RESULTS.md` |
| G2 architettura | mappa delle dipendenze, test di caratterizzazione, luacheck a 0 avvisi in CI, hook idempotenti, un solo interruttore per i tre hook | `ARCHITECTURE.md` |
| G3 indice | misure da 100 a 12 000 file: **nessun indice persistente**, perché i tempi misurati non lo giustificano. I limiti (10 000 file, 8 livelli) sono dichiarati nella Libreria, quindi nessun libro sparisce in silenzio | `PERFORMANCE_REPORT.md` |
| G4 sicurezza | TLS verificato, host consentiti, limiti di download e di estrazione, rollback `.old`, impostazioni protette, build riproducibile | `SECURITY_REVIEW.md` |
| G5 documentazione | README con schermate, CONTRIBUTING, SECURITY, THIRD_PARTY_NOTICES, modelli di issue e PR, archivio dei documenti 3.x | radice del repository, `docs/` |
| G6 test | strategia per livelli, matrice di compatibilità, due revisioni indipendenti | `FINAL_TEST_REPORT.md`, `docs/08-matrice-compatibilita.md` |
| Release | 4.10.6, 4.10.7, 4.10.8, 4.10.9, 4.10.10 (riconciliazione). Per ognuna: CI verde, ZIP della CI uguali alla build locale, aggiornamento in-app provato nell'emulatore | `RELEASE_STATUS.md` |

## Revisione indipendente

Due agenti separati, a cui non sono state date le conclusioni di chi aveva scritto il codice,
hanno letto `git diff v4.10.5..v4.10.8` su `src`, `tools/build.py` e `.github`. Le correzioni sono
nei commit `d8c97ef` e `7a5b20c` e nella release 4.10.9.

### Sicurezza

| ID | Gravità | Problema | Correzione | Verifica |
|---|---|---|---|---|
| SEC-001 | Bassa | un tar che inizia con `PK\3\4` passava il controllo ZIP; libarchive avrebbe potuto seguire un hard link scrivendo su disco | estrazione in memoria e scrittura fatta da LibriMela; nomi con caratteri di controllo e cartelle non sicure rifiutati | T, R. Il tar «poliglotta» ora è rifiutato. Il file bersaglio è rimasto intatto anche con la 4.10.8: l'attacco non è stato riprodotto, ma la strada è chiusa comunque |
| SEC-002 | Bassa | `https://github.com:443@evil.example/` letto come GitHub | `Updater.allowedUrl`, con controllo incrociato su `socket.url` | T, R, E («Controlla» con l'updater nuovo) |
| SEC-003 | Bassa | la pulizia seguiva i link simbolici annidati | `Updater.purgeTree` | T, R |
| SEC-004 | Informativa | percorso personale in uno script di misura | parametro o variabile d'ambiente | ricerca nel repository |
| SEC-005 | Informativa | SHA delle action da verificare | verificati contro i tag upstream | `gh api` |

### Correttezza

| N. | Gravità | Problema | Correzione | Verifica |
|---|---|---|---|---|
| 1 | Importante | «Ripristina la Home di prima» in SimpleUI non rimetteva orologio, data e batteria, né le altre chiavi che `setEnabled` dei moduli scrive. Le istantanee della 4.10.6 tornavano solo in parte | l'istantanea comprende ogni chiave `simpleui_hs_*` cambiata. Le istantanee vecchie tornano per intero, e una Home riapplicata sopra di esse conserva quella originale | T (6 test nuovi) |
| 2 | Minore | una copia di sicurezza fallita lasciava una cartella parziale a ogni avvio | la cartella incompleta viene tolta | T |
| 3 | Minore | falso avviso «più di 10 000 file» quando dopo l'ultimo libro c'era una cartella vuota | si avvisa solo se si trova davvero un libro in più | T, E (Libreria dopo l'aggiornamento) |
| 4 | Minore | un CSS non tracciato poteva finire nei pacchetti | anche i CSS passano dal filtro `git ls-files` | build 4.10.9 = CI |
| 5 | Minore | avviso «oltre 8 livelli» anche per cartelle profonde senza libri | si avvisa solo se lì sotto c'è un libro. La ricerca ha un limite di voci; superato il limite, si avvisa comunque | T |

Aree controllate senza difetti, secondo il revisore di correttezza:
- archivi delle impostazioni e migrazioni;
- copie verificate;
- istantanee di Cover Browser;
- chiusura del database delle statistiche;
- hook all'avvio e al cambio di modo;
- interruttore unico e memo dei font;
- limiti dell'updater e rollback;
- CI e build riproducibile.

## Dati dell'utente

- **Nessuna modifica** a `statistics.sqlite3`, ai sidecar `.sdr`, ai libri o alla libreria di
  Tascabile. Il controllo E-3 è stato fatto due volte, per gli aggiornamenti 4.10.7 → 4.10.8 e
  4.10.8 → 4.10.9, ogni volta su 218 file e sulle statistiche: tutto identico, a parte
  `librimela.lua`, che cambia per lo stato dell'aggiornamento.
- **Ritorno indietro:** dopo ogni aggiornamento la versione precedente resta in
  `librimela.koplugin.old`.
- **Nessuna credenziale né dato personale** nel repository e nei pacchetti. La ricerca ha trovato
  solo l'indirizzo pubblico dell'autore del font, che la licenza OFL richiede.

## Riconciliazione finale con Tascabile

Controllo del codice e delle prove di entrambi i progetti (LibriMela 4.10.9 → 4.10.10, Tascabile
0.27.0 → 0.28.0). Dettaglio per voce in `KNOWN_LIMITATIONS.md` §5 e nella sezione dedicata di
`FINALIZATION_MATRIX.md`.

- **Corretto in LibriMela (4.10.10):**
  - Segnalazione 14: in orizzontale la paginazione non copre più i titoli della Libreria.
  - La scheda «Ordina e filtra», più alta dello schermo in orizzontale, ora scorre.
  - Nuovo ordine «Aggiornati» su `updated_time` (T-05, Content API MINOR 2).
- **Corretto in Tascabile (0.28.0, dal suo repository):**
  - T-01: titolo intero.
  - T-02: `describe` con `device`.
  - T-04: azioni con conferma.
  - T-05: esporta `updated_time`.
  - T-06: «File locali».
  - Verificato qui sul suo codice e, per T-04 e T-05, nell'emulatore.
- **Già risolto, solo documentazione:** T-01 lato LibriMela (dalla alpha.11), T-07 (FIN-001), I-03.
- **Per scelta:**
  - T-03, caso limite: una serie già iniziata e segnata «Da leggere» risulta «In lettura»;
    responsabile Tascabile.
  - INV-059.
- **Non riproducibile:** INV-060. Il codice di LibriMela inserisce «Esplora» una volta sola.
- **Aggiornamenti e dati:**
  - Aggiornamento dall'app nei due ordini, da LibriMela 4.10.9 + Tascabile 0.26.0 a 4.10.10 + 0.28.0.
  - `statistics.sqlite3` identico; cambiate solo le impostazioni dei due plugin.

## Cosa resta da fare

1. **Collaudo sul Kindle (utente):** installare la 4.10.10 da *Altro › Aggiornamenti*, poi
   provare luce, Wi-Fi, sospensione, rete assente e i tempi della Libreria. L'elenco è in
   `KNOWN_LIMITATIONS.md` §4 (K-01…K-12).
2. **Tascabile:** nessuna voce aperta; le voci condivise e i loro contratti sono in
   `KNOWN_LIMITATIONS.md` §5 e `TASCABILE_INTEGRATION_HANDOFF.md`.
3. **Si riapre se:** una prova sul Kindle trova un difetto, oppure KOReader offre una verifica di
   firma (S-02).

## Pacchetto di revisione

`dist/LibriMela_Final_Review.zip` contiene, alla 4.10.10 (dopo la riconciliazione con Tascabile), il sorgente (`src/`), test e strumenti
(`tools/`), la CI, i documenti finali e per gli utenti, le foto dell'emulatore e l'elenco dei commit
della missione. È fatto da `git ls-files`, quindi niente build, cache o file locali, e
controllato con una ricerca di dati personali e credenziali prima della consegna.
