# Revisione visiva D4.6

Data: 06/12/2026.

Dove: emulatore KOReader in WSL, profilo `kindle_us_lm4a`, schermo Kindle 1272×1696 a
300 dpi, a colori. Nessuna prova sul Kindle reale né sul Paperwhite.

Le immagini sono screenshot veri dell'emulatore, ridotti al 50 %, in
`docs/development/screenshots/`. Nessun mockup HTML.

«Prima» indica lo stato prima di D4 (alpha.9 e precedenti) o, per le schermate che
LibriMela non disegna, la schermata nativa di KOReader. I numeri sono quelli dei file.

La lingua dell'interfaccia di KOReader nel profilo di prova è l'inglese, quindi i testi
nativi sono in inglese. Sul Kindle dell'utente sono in italiano.

## Le 15 schermate

| # | Schermata | Prima | Dopo | Chi la disegna | Esito |
|---|---|---|---|---|---|
| 1 | Home | 94 | 160 | LibriMela | ✅ dopo le correzioni 1–2 |
| 2 | Libreria, elenco | 61 | 161 | LibriMela | ✅ dopo la correzione 2 |
| 3 | Libreria, griglia | 20 | 162 | LibriMela | ✅ |
| 4 | Filtri («Ordina e filtra») | 60 | 163 | LibriMela | ✅ |
| 5 | Raccolte | 165 (nativa) | 166, 167 | LibriMela, gestione nativa | ✅ dopo la correzione 3 |
| 6 | Tendina EPUB | 100 (D4.1) | 168 | LibriMela | ✅ |
| 7 | Tendina manga (capitolo di Tascabile) | 101, 102 (D4.1) | 174 | LibriMela | ✅ |
| 8 | Altre schede del menu superiore | 169, 182 | 169, 182 | KOReader | ⏳ native, non adattate |
| 9 | Menu inferiore | 135 (nativo) | 170 (EPUB), 176 (manga) | LibriMela | ✅ dopo la correzione 4 |
| 10 | Impostazioni | 08 | 180, 181 | KOReader (menu di LibriMela al suo interno) | ⏳ nativa; ✅ correzione 5 |
| 11 | Indice | 171 | 171 | KOReader | ⏳ nativa, non adattata |
| 12 | Segnalibri | 172 | 172 | KOReader | ⏳ nativa, non adattata |
| 13 | Pannello rapido | 80 (D2) | 177 | LibriMela | ✅ |
| 14 | Scheda serie di Tascabile | 142 | 173, 175 | Tascabile con le barre di LibriMela | ✅ dopo la correzione 6 |
| 15 | Modalità notte | 16, 82 | 178, 179 | inversione di KOReader | ✅ dopo la correzione 7 |

## Cosa ho guardato

Per ogni schermata:
- allineamento ai margini;
- spaziatura;
- leggibilità;
- testi troncati;
- proporzioni di copertine e card;
- navigazione (scheda accesa, ritorno);
- coerenza con le altre schermate.

| Schermata | Osservazioni |
|---|---|
| Home | Margini di 28 px uguali per titolo, card e scaffale. Titoli lunghi delle card troncati con «…» («1 nuovo · Cap. 180 ·…»). Le copertine non escono mai dal riquadro, nemmeno una pagina PDF (Prova-2col). |
| Libreria | Elenco: righe di 80 px, ⋯ allineati a destra, niente riga vuota senza autore. Griglia: 4 colonne regolari, «Calibrazione Ap…» troncato. La paginazione resta in fondo. |
| Filtri | Segmenti alla stessa larghezza, scelta attuale bianca. Il foglio entra nello schermo senza scorrere. |
| Raccolte | Prima la schermata nativa (mosaico, titolo inglese, tasti a lato). Ora un foglio d'azioni con le raccolte: ognuna apre la Libreria filtrata, con «Preferiti» e «Azzera» nella riga di riepilogo. |
| Tendina | EPUB: copertina, capitolo, pagine alla fine, barra, tempo. Manga: serie, capitolo, fonte. Pulsanti e slider allineati sulle stesse colonne. |
| Menu inferiore | Riga di azioni, segmenti e schede alla stessa larghezza. Il pulsante «Home» portava alla Libreria quando il libro era stato aperto da lì: ora si chiama «Libreria». |
| Pannello rapido | Ora e Wi-Fi nel foglio. Pulsanti tondi, slider con le icone ai lati, valori a destra del titolo. |
| Scheda di Tascabile | Stesse barre, caratteri e foglio d'azioni di LibriMela. Dopo un capitolo, la scheda della serie torna in cima, con accesa la scheda da cui si era partiti. |
| Notte | Home e Tascabile leggibili, copertine non invertite. Le icone di Tascabile prima avevano un quadrato chiaro attorno. |

## Correzioni fatte in D4.6

1. **Home, copertina più grande del riquadro.** Se la scalatura nella cache fallisce,
   `W.cover` adatta l'immagine al riquadro (`ImageWidget` con `scale_factor = 0`). Prima
   restituiva il blitbuffer intero, che poteva coprire il testo della card.

   Nell'emulatore la sovrapposizione annotata in D4.5 non si è ripresentata (screenshot
   160: Prova-2col prima card). La protezione resta per il caso di errore.
2. **Riga dell'autore vuota.** Card «Continua a leggere» ed elenco della Libreria: senza
   autore, la riga non c'è più. Prima restava una riga vuota (Prova-2col), con il testo
   spostato in alto.
3. **Raccolte.** «Altro › Raccolte» apre un foglio con le raccolte di KOReader. Una
   raccolta apre la Libreria su tutti i libri, filtrata (filtro già esistente da D4.3).
   «Gestisci le raccolte (KOReader)» apre la schermata nativa per creare o rinominare.
   Senza raccolte si apre subito la schermata nativa.
4. **Pulsante «Home» del menu inferiore.** Prende il nome della destinazione:
   «Libreria», con la sua icona, se il libro è stato aperto dalla Libreria; altrimenti
   «Home».
5. **Interruttori.** In «LibriMela › Home e interfaccia» ci sono «Tendina del libro nel
   menu in alto» (`reader_tab`) e «Menu inferiore del lettore ridisegnato»
   (`config_restyle`). Sono accesi per impostazione predefinita; spenti tornano i menu
   nativi.
6. **Ritorno da un capitolo di Tascabile.**
   - Tascabile passa `host_origin` attraverso il lettore (`Bridge.state.origin`).
   - Quando Tascabile si riapre per primo, LibriMela non mette più la sua schermata
     sopra: la tiene in `Router.state.pending_screen` e la mostra quando la finestra di
     Tascabile si chiude (`integration/ui.lua`).
   - Prima la Libreria di LibriMela copriva la scheda della serie.
7. **Notte con Tascabile.**
   - Le icone di Tascabile seguono l'inversione dello schermo (`theme.screen_inverted`).
     Prima avevano un quadrato chiaro attorno.
   - Con «Notte» dal pannello rapido, Tascabile aperto si ridisegna subito:
     `on_refresh` nella UI Integration API, che passa a MINOR 1.

## Schermate native ancora da adattare

Non sono adattate. La sostituzione di SimpleUI e la parità grafica **non** sono complete.

- Altre schede del menu superiore (`TouchMenu`): impostazioni di lettura, strumenti,
  ricerca, menu principale.
- Impostazioni di KOReader nel file manager, compreso il menu di LibriMela.
- Indice (`ReaderToc`) e Segnalibri (`ReaderBookmark`).
- Gestione delle raccolte (`FileManagerCollection`).
- Obiettivi, conferme e messaggi, «Altre regolazioni della luce», informazioni sul libro,
  dizionario: vedi `NATIVE_MENUS.md`.

Nell'emulatore, l'indice nativo mostra a sinistra le lettere della tastiera (Q W E…).
Le aggiunge KOReader per i Kindle con tastiera; sul Colorsoft non ci sono.

## Non provato

- Kindle reale e Paperwhite (bianco e nero).
- «Notte» dalla tendina del lettore con Tascabile aperto sotto. Non succede: il lettore
  copre Tascabile.
- Ricerca e download di Tascabile (serve la rete).
