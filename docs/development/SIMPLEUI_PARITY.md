# Parità con SimpleUI (uso quotidiano)

| Funzione SimpleUI | LibriMela 4 | Stato |
|---|---|---|
| Home all'avvio | Home autonoma, opzione «Avvia KOReader nella Home» | ✅ A |
| Ritorno alla Home dopo la lettura | Router + `ShowingReader`; dopo un capitolo di Tascabile torna la sua scheda, poi la schermata di LibriMela | ✅ A + D4.6 |
| Barra inferiore | Home · Libreria · Esplora · Cerca · Altro | ✅ A |
| Barra superiore (ora, batteria, Wi-Fi) | barra di stato testuale | ✅ A (aggiornata a ogni ridisegno) |
| Continua a leggere | 2 schede con copertina e % | ✅ A |
| Libri recenti | tessere «Recenti» | ✅ A |
| Obiettivo giornaliero / giorni di fila | anello + streak da statistics.sqlite3 | ✅ A |
| Da leggere (TBR) | scaffale «Da leggere» (mai aperti) + «Aggiunti» | ✅ B3 |
| Library a copertine, filtri, ordinamento | Libreria LibriMela (griglia, tipo, ordine, pagine) | ✅ B2 + D4.3 (Tutti/Libri/Manga/Comics, foglio filtri, griglia 3/4/5, ⋯, Preferiti e raccolte, persistenza; manca il raggruppamento per serie) |
| Ricerca | Cerca locale (titolo/autore) + FileSearcher nativo | ✅ B2 |
| Contenuti esterni (Tascabile) | Content Provider API 1: serie come voci in Home, Libreria, Cerca | ✅ C1/C2 (con il Tascabile del ramo) |
| Tascabile dentro le barre (BarInjection di SimpleUI) | UI Integration API 1: barre, stile, menu e pannello rapido di LibriMela | ✅ D4.5 (con il Tascabile del ramo) |
| Statistiche estese, heatmap | schermata «Lettura» (barre, calendario, più letti, obiettivi, giorno) | ✅ D1/D3 |
| Pannello rapido (Wi-Fi, luce, notte) | foglio dalla barra di stato | ✅ D2 + D4.2 (foglio LibriMela con slider e tutti i livelli di calore) |
| **Tendina nel lettore** (scheda Quick Settings nel menu superiore) | prima scheda del TouchMenu: libro, avanzamento, azioni, sistema, luce/calore (`reader_tab.lua`) | ✅ D4.1 (alpha.10) |
| Aspetto uniforme dei menu nativi (incl. menu inferiore) | menu inferiore ridisegnato (`config_panel.lua`), menu in alto ridisegnato (`touch_menu.lua`), fogli d'azioni per ⋯, Altro e Raccolte | ⏳ D4.4–D4.8: menu inferiore, ⋯, Altro, Raccolte, tutte le schede del menu superiore (impostazioni comprese), finestre di KOReader (scelte, conferme, messaggi, numeri), Obiettivi e frecce fatti; Indice e Segnalibri con ridisegno leggero; regolazioni della luce, informazioni sul libro, gestione delle raccolte, dizionario, «Book map» e «Page browser» ancora nativi (`VISUAL_REVIEW_D4.md`): **parità grafica non raggiunta** |
| ⏻ spegni/riavvia/sospendi | PowerSheet di LibriMela | ✅ A |
| Editor della Home, wallpaper, icone | — | ✖ non prioritario |
