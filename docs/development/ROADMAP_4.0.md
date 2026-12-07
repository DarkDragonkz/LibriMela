# Roadmap LibriMela 4.0

Ordine vincolante: non si passa alla milestone successiva con regressioni bloccanti.

- [x] **A — Standalone Core** (4.0.0-alpha.1): router, ciclo di vita, Home, barra,
  apertura/chiusura lettore, ritorno, fallback nativo, guardia d'avvio.
- [x] **B — Local Library** (alpha.2–4.9.2): schermata Libreria (griglia/elenco, paginata),
  filtri tipo, ordinamento, ricerca locale, «Da leggere», «Aggiunti di recente».
- [x] **C — Unified Content** (alpha.3–4.10.6; ritorno dai capitoli C3 provato nell'emulatore con Tascabile 0.22.1): Content Provider API versionata in LibriMela,
  adattatore in Tascabile (ramo separato di Tascabile), una voce per serie,
  deduplicazione CBZ per `library.paths`, «Continua» unificato, ritorno alla scheda serie.
- [x] **D — Reading Insights** (alpha.7–alpha.9): obiettivi, statistiche, calendario,
  dettaglio del giorno, pannello rapido (Wi-Fi, luce, calore, notte, refresh), ⏻.
- [x] **D4 — Full UI Overhaul** (chiusa con D4.11 e la revisione 4.10.5; parti native rimaste in `KNOWN_LIMITATIONS.md` §1) (richiesta del 06/12/2026; non si dichiara completa la
  sostituzione di SimpleUI né la parità grafica finché restano schermate native non adattate):
  - [x] D4.1 — Tendina di SimpleUI nel lettore: prima scheda del TouchMenu di KOReader
    (non un ButtonDialog), apribile per prima, dati reali o nascosti (alpha.10).
  - [x] D4.2 — Design system condiviso (palette giorno/notte, tipografia, pulsanti, slider,
    switch, fogli) e pannello rapido globale al posto del ButtonDialog di `quick.lua`,
    con slider trascinabili e tutti i livelli di calore; servizi condivisi con la tendina.
  - [x] D4.3 — Libreria: Tutti · Libri · Manga · Comics, filtri secondari in un foglio,
    righe con ⋯, griglia 3/4/5 colonne, raccolte native, persistenza.
  - [x] D4.4 — Menu nativi (menu inferiore fatto; matrice in `NATIVE_MENUS.md`): matrice per schermata (componente, integrazione, stile,
    modifiche, rischi, test), adapter con fallback. **Obbligatorio: menu inferiore
    (ConfigDialog/ConfigOption/ReaderConfig)** — angoli superiori arrotondati, maniglia,
    icone LibriMela, schede, tipografia uniforme, slider trascinabili, selettori a
    segmenti, anteprime (margini, interlinea, impaginazione), selezione evidenziata,
    notte, applicazione immediata; **tutte** le opzioni native generate dinamicamente
    (callback, eventi, default, pressione lunga, salvataggio per documento); layout per
    EPUB, PDF, fumetti e capitoli di Tascabile; Aa resta il pannello semplificato;
    hook reversibili con ripiego al ConfigDialog originale; prove EPUB/PDF/CBZ prima/dopo.
  - [x] D4.5 — UI Integration API pubblica e versionata per Tascabile (separata dalla
    Content API).
  - [x] D4.6 — Revisione visiva: 15 schermate nell'emulatore, prima e dopo
    (`VISUAL_REVIEW_D4.md`).
  - [x] D4.7 — Menu in alto (tutte le schede, impostazioni di KOReader comprese), Indice e
    Segnalibri (ridisegno leggero), interruttore «Menu di KOReader ridisegnati».
  - [x] D4.8 — Finestre di KOReader (scelte, conferme, messaggi, testo, numeri) con angoli,
    bordo e linee di LibriMela; chevron LibriMela al posto dei triangoli e delle frecce;
    Obiettivi come foglio; interruttore «Menu e finestre di KOReader ridisegnati».
  - [x] D4.9 — Schermate native rimaste: controlli interni delle finestre (pulsanti, numeri,
    barre, campi, notifiche), luce, dizionario, informazioni sul libro, raccolte, titoli di
    «Mappa del libro» e «Navigatore di pagina».
  - [x] D4.10 — Home, Libreria (righe, gruppi, filtri, raccolte, categoria), tendina
    (valori, avanzamento, voci di menu), Indice (puntini e numeri), statistiche (`data.lua`).
  - [x] D4.11 — Revisione tecnica degli hook e QA completa nell'emulatore in italiano;
    chiusura della Milestone D4 (prerelease alpha.12).
- [x] **E — Stabilizzazione** (4.9.0–4.10.7 e missione di finalizzazione): migrazione facoltativa
  da SimpleUI con backup, ripristino completo, ottimizzazioni (`PERFORMANCE_REPORT.md`),
  compatibilità (`docs/08-matrice-compatibilita.md`), documentazione. Resta la prova sul Kindle (utente).

Future possibilità (non prioritarie): Tiny Critter, citazioni, wallpaper, pacchetti di
icone, animazioni copertine, editor Home a griglia libera, schermate multiple.
