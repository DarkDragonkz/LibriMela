# Prossimi task (in ordine)

1. **Prova sul Kindle** delle prerelease LibriMela v4.0.0-alpha.11 + Tascabile v0.12.0-alpha.3 (utente), in particolare la tendina in alto e il menu inferiore, con il Tascabile del ramo: criteri 1–10, con `crash.log` se
   qualcosa non va.
2. ~~B1 — Libreria LibriMela~~ fatto (alpha.2).
3. ~~B2 — Filtri per stato e ricerca locale~~ fatto (alpha.3); ~~B2-bis — elenco e
   ordine per autore~~ fatto (alpha.6).
4. ~~B3 — Home: Da leggere / Aggiunti~~ fatto (alpha.4, scaffale a tre viste, D12–D14).
5. ~~C1 — Content Provider API~~ fatto (alpha.5, `CONTENT_API.md`).
6. ~~C2 — Adattatore Tascabile~~ fatto: prerelease Tascabile v0.12.0-alpha.1.
7. **C3 — Ritorno dai capitoli**: capitolo letto da «Riprendi» (voce in Home/Libreria)
   → alla chiusura scheda della serie sopra la stessa schermata; provare con la rete.
8. ~~C4 — Offline~~ fatto con D4.3: «Solo offline» nel foglio dei filtri (`item.offline`).

9. ~~D1 — Reading Insights~~ fatto (alpha.7): schermata «Lettura» da Home e Altro.
10. ~~D2 — Pannello rapido~~ fatto (alpha.8): tocco sulla barra di stato o Altro.
11. ~~D3 — Obiettivi e storico~~ fatto (alpha.9): minuti al giorno e libri all'anno (al posto
    dell'obiettivo settimanale, come Apple Books), finiti nell'anno, dettaglio del giorno.
12. **D4 — Full UI Overhaul** (piano in `ROADMAP_4.0.md`, priorità dell'utente: D4.1 poi D4.3):
    - ~~D4.1 — Tendina del lettore~~ fatto (alpha.10): prima scheda del menu superiore.
    - ~~D4.3 — Libreria~~ fatto (alpha.11): Tutti · Libri · Manga · Comics,
      foglio «Ordina e filtra», ⋯ con Preferiti, griglia 3/4/5, raccolte, persistenza.
    - ~~D4.2 — Design system + pannello rapido~~ fatto (alpha.11): foglio
      «Controlli», interruttori neri, livelli nativi del calore, servizi condivisi; vedi
      `docs/03-design-system.md` §7.
    - ~~D4.4 — Menu nativi~~ fatto (alpha.11): menu inferiore ridisegnato
      da `config_panel.lua` con ripiego nativo; matrice in `NATIVE_MENUS.md` (le altre
      finestre native restano da adattare: ⋯ della Libreria, Altro, Obiettivi, conferme).
    - ~~D4.5 — UI Integration API~~ fatto (alpha.11): `UI_API.md`,
      `integration/ui.lua`, foglio d'azioni; Tascabile `ui/librimela.lua` sul suo ramo.
    - ~~D4.6 — Revisione visiva~~ fatto (alpha.11): 15 schermate
      nell'emulatore, prima e dopo, in `VISUAL_REVIEW_D4.md`; sette correzioni (copertine,
      autore vuoto, Raccolte, pulsante «Libreria», interruttori, ritorno da Tascabile, notte
      con Tascabile).
    - ~~D4.7 — Menu in alto, Indice, Segnalibri~~ fatto (non pubblicato): `touch_menu.lua`,
      tutte le schede del menu in alto (lettore e libreria, impostazioni di KOReader
      comprese); Indice e Segnalibri con titolo, linee e icone di LibriMela; interruttore
      «Menu di KOReader ridisegnati». Screenshot 183–202.
    - ~~D4.8 — Finestre di KOReader e Obiettivi~~ fatto (non pubblicato): `dialogs.lua`,
      scelte, conferme, messaggi, testo e numeri con angoli, bordo e linee di LibriMela;
      triangoli dell'Indice e frecce di pagina come chevron LibriMela; Obiettivi come foglio;
      interruttore «Menu e finestre di KOReader ridisegnati». Screenshot 203–217.
    - ~~D4.9 — Schermate native rimaste~~ fatto (non pubblicato): controlli interni
      delle finestre (pillole, chevron, barre, campi, notifiche), luce, dizionario,
      informazioni sul libro, raccolte, titoli di «Mappa del libro» e «Navigatore di
      pagina». Emulatore in italiano. Screenshot 218–238.
    - **D4.10 — Home, Libreria, tendina, statistiche** (approvato dall'utente il
      06/12/2026, prossimo):
      - tendina: valori numerici di luce e calore, barra di stato come Home e Libreria,
        gerarchia del libro, barra di avanzamento, pagina / percentuale / stato distinti,
        verifica della stima del tempo rimasto, trascinamento degli slider senza
        ricostruzioni; voci di menu per `reader_tab_actions`, `reader_tab_open_first`,
        `reader_tab_separate_menus`;
      - Indice, Segnalibri, note: gerarchia dei capitoli, capitolo corrente, numeri di
        pagina leggibili, sottocapitoli, note ed evidenziazioni, ricerca (niente indicatori
        di completamento senza dati);
      - Libreria: `W.listRow` nuova (copertine più grandi, gerarchia, barra di avanzamento,
        offline, nuovi capitoli, fonte per serie omonime, stato), raccolte dirette,
        raggruppamento per autore e serie, filtro per fonte e per abbandonati, aggiunta e
        rimozione dalle raccolte native, categoria manga/comics correggibile a mano; mai
        fondere edizioni di fonti diverse;
      - Home: raccolte preferite, spazio verticale, scaffali anche senza cronologia,
        didascalie dei manga, avanzamento coerente, abbandonati fuori da «Continua a leggere»;
      - statistiche (`standalone/data.lua`): capitoli di Tascabile con il nome della serie
        (identificativi stabili del provider), capitoli della stessa serie non contati come
        libri diversi, mezzanotte con `os.time` sulla data (ora legale), libri finiti da un
        registro locale minimo alimentato da eventi reali, `continueSplit` senza abbandonati.
    - **D4.11 — Revisione tecnica e grafica conclusiva**: code review degli hook
      (`reader_tab`, `touch_menu`, `dialogs`, `config_panel`, `integration/ui`: ordine,
      conflitti, idempotenza, ripristino, errori a metà, ripiego, aperture ripetute, risorse,
      senza SimpleUI / Tascabile, cambio modalità, notte); causa di `history.lua` vuoto
      allo stop e verifica della chiusura normale; QA nell'emulatore in italiano (EPUB, PDF,
      CBZ, Tascabile, notte, orientamento, Colorsoft e Paperwhite, libreria vuota e grande,
      numeri, pressione lunga, trascinamento reale degli slider, conferme e annulla,
      persistenza, aperture ripetute). Dopo D4.11 niente altre milestone D4 salvo regressioni
      bloccanti.
13. **E — Stabilizzazione**: prove sul Kindle, prestazioni con librerie grandi, Paperwhite.

Comandi utili: vedi `CLAUDE.md` (test, emulatore, build).
