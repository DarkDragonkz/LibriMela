# Prossimi task (in ordine)

## Missione «revisione UI/UX definitiva» (dal 07/12/2026)

Stato per requisito in [`REQUIREMENTS_MATRIX.md`](REQUIREMENTS_MATRIX.md).

1. ~~D6.1 — correzioni funzionali prioritarie~~ fatto (4.2.0).
2. ~~D6.2 — Content API e Libreria unificata~~ fatto (4.3.0): Content API 1.1. Resta lato Tascabile
   l'adozione (azioni, `storage`, serie scaricate fuori dalla libreria per LM-055/LM-014).
   Testo originale: **D6.2 — Content API e Libreria unificata**: azioni dichiarate dal fornitore (apri, riprendi, stato, preferiti, raccolte, scarica, offline, info, menu), capacità e versione, risultati asincroni, notifiche, distinzione salvato/scaricato/cache/importato/online; conteggi coerenti con il Download Manager (LM-055, LM-014); `CONTENT_API.md` e consegna a Tascabile.
3. **D7 — restyle secondo il mockup** (D7a fatto in 4.4.0: Libreria M-1, accento, notte LM-008/027/118; M-4 tendina inferiore fatta in 4.5.0; M-3 Cronologia fatta in 4.6.0; M-2 Indice e annotazioni fatta in 4.7.0; LM-064b in 4.7.1; statistiche LM-114/115/116 in 4.8.0; LM-111 in 4.8.1; LM-129 in 4.8.2; LM-020 è di Tascabile): Libreria (M-1), Indice e annotazioni (M-2), Cronologia (M-3), tendina inferiore con etichette intere e cursore arancio (M-4, LM-073…077, LM-064b), notte con l'arancio (LM-008/027/118), statistiche (LM-114/115/116/113).
4. ~~E — misure e librerie grandi~~ fatto in parte (4.9.0): misure su PC ed emulatore, ordinamento senza ricalcoli, limite a 10000 file. Indice persistente rinviato (D73): decidere coi tempi del Kindle (`crash.log`, righe «LibriMela: Libreria»). Ordine per autore: autori ricordati finché la Libreria resta aperta (4.9.2; 10000 libri nell'emulatore: 569 ms il primo ordinamento, 114 ms i successivi).
5. ~~LM-056-T2, LM-094, LM-106 stringhe inglesi~~ fatto (4.9.1).
6. ~~Richieste 7–12 di Tascabile~~ fatte (4.10.0, UI API 1.5).
7. **Prova sul Kindle** dall'updater integrato (utente): tendina su Tascabile, Altro › Aggiornamenti, ritorno dopo un libro aperto dal file manager.

## Storico

1. **Prova sul Kindle** della release LibriMela v4.0.0-alpha.13 (aggiornamento in-app dalla alpha.12) + Tascabile v0.12.0-alpha.4 (utente), in particolare la tendina in alto e il menu inferiore, con il Tascabile del ramo: criteri 1–10, con `crash.log` se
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
    - ~~D4.10 — Home, Libreria, tendina, statistiche~~ fatto (non pubblicato, D4.10a–e):
      statistiche con ID stabili e registro dei libri finiti; tendina con valori, avanzamento
      separato e sottomenu «Tendina del libro»; Libreria con righe nuove, gruppi per autore e
      serie, filtri per fonte e capitoli nuovi, «Raccolte…» e «Categoria…»; Home con raccolte
      e scaffali anche senza cronologia; Indice con puntini chiari e numeri grigi.
      Screenshot 239–248. Rimasti a KOReader: righe di Segnalibri, note ed evidenziazioni
      (testo e simboli), ricerca nei segnalibri.
    - ~~D4.11 — Revisione tecnica e grafica conclusiva~~ fatto (prerelease alpha.12):
      hook installati tutto o niente, causa di `history.lua` vuoto, QA in italiano anche
      Paperwhite, libreria vuota e grande. Testo del piano originale: code review degli hook
      (`reader_tab`, `touch_menu`, `dialogs`, `config_panel`, `integration/ui`: ordine,
      conflitti, idempotenza, ripristino, errori a metà, ripiego, aperture ripetute, risorse,
      senza SimpleUI / Tascabile, cambio modalità, notte); causa di `history.lua` vuoto
      allo stop e verifica della chiusura normale; QA nell'emulatore in italiano (EPUB, PDF,
      CBZ, Tascabile, notte, orientamento, Colorsoft e Paperwhite, libreria vuota e grande,
      numeri, pressione lunga, trascinamento reale degli slider, conferme e annulla,
      persistenza, aperture ripetute). Dopo D4.11 niente altre milestone D4 salvo regressioni
      bloccanti.
13. ~~D5 — Audit UI/UX e ridisegno~~ fatto (alpha.13, 07/12/2026): `UI_AUDIT.md`
    (28 schermate), Cerca e Altro come schermate, icone nei fogli, tendina, menu ☰,
    statistiche, UI API MINOR 2, consegna a Tascabile. Restano, in ordine:
    - **Tascabile, Esplora con i mattoni MINOR 2** (lavoro dell'altra chat, nel suo
      repository): titolo grande, segmenti, campo a capsula, fonti in gruppo
      (`TASCABILE_INTEGRATION_HANDOFF.md`).
    - Non verificato nell'audit: lettore di Tascabile in rete, interfaccia in inglese,
      tastiera, dizionario, evidenziazioni, mappa del libro, gestione plugin, Kindle reale.
    - Eccezioni da rivalutare solo se l'utente lo chiede: Cronologia nativa, caselle di
      spunta di «Cerca nel libro», icone di zoom dei PDF.
14. **E — Stabilizzazione** (prossima, approvata il 06/12/2026 senza ampliare lo scope):
    prove dell'utente sul Kindle Colorsoft con la alpha.12 e correzione di quanto emerge,
    prestazioni con librerie grandi sul dispositivo, Paperwhite reale, migrazione
    facoltativa da SimpleUI con backup.

Comandi utili: vedi `CLAUDE.md` (test, emulatore, build).
