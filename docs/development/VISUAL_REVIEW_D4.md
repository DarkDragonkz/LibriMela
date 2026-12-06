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

- ~~Altre schede del menu superiore e impostazioni di KOReader~~: ridisegnate in D4.7
  (sezione sotto).
- Indice e Segnalibri: ridisegno leggero in D4.7 (titolo, linee, icone); in D4.8 i
  triangoli espandi/comprimi diventano chevron; puntini e numeri restano di KOReader.
- ~~Finestre di scelta, conferme, messaggi, scelte numeriche, Obiettivi~~: D4.8 (sezione
  sotto). Restano di KOReader i pulsanti ▲▼ dei numeri e il bordo nero del campo di testo.
- ~~Luce, informazioni sul libro, raccolte, dizionario, pulsanti ▲▼, campi di testo~~:
  D4.9 (sezione sotto).
- Restano di KOReader: tastiera virtuale (eccezione), contenuto di «Mappa del libro» e
  «Navigatore di pagina», testo del dizionario, vista a copertine delle raccolte.

Nell'emulatore, l'indice nativo mostra a sinistra le lettere della tastiera (Q W E…).
Le aggiunge KOReader per i Kindle con tastiera; sul Colorsoft non ci sono.

## D4.7 — Menu in alto, Indice e Segnalibri (emulatore, 06/12/2026)

| Schermata | Prima | Dopo |
|---|---|---|
| Libreria, menu in alto: strumenti | 183 | 186 |
| Libreria, menu in alto: impostazioni | 184 | 187 (190 di notte) |
| Libreria, menu in alto: impostazioni della libreria | 185 | 188 |
| Sottomenu «LibriMela» | — | 189 |
| Lettore: tendina con la nuova barra | — | 191 |
| Lettore: scheda testo | 198 | 192 (194: elenco dei caratteri) |
| Lettore: scheda impostazioni | 199 | 193 |
| Lettore: scheda navigazione (voci spente in grigio) | — | 200 |
| «Home e interfaccia» con il nuovo interruttore | — | 196; spento: 197 |
| Indice | 195 | 201 |
| Segnalibri (uno di prova, poi tolto) | — | 202 |

Cosa cambia: barra delle schede senza riquadro attorno alla scheda accesa, icone LibriMela
(la scheda «file manager» del lettore diventa la casa, perché la tendina usa già l'icona
della libreria), sottolineatura nera sotto la scheda accesa; righe nel font dell'interfaccia
con interruttore, «›», ✓ o casella; linee sottili tra le righe, più scure tra i gruppi.
Indice e Segnalibri: titolo in serif come le schermate di LibriMela, linea chiara sotto il
titolo e tra le righe, icone LibriMela.

Due difetti trovati e corretti durante la prova: le linee sottili partivano a metà schermo
(KOReader misura la colonna delle righe prima del ridisegno: ora `resetLayout()`), e la
casella di una riga, più alta del contenuto nativo, faceva coprire la linea di separazione
dalla sottolineatura bianca della riga (ora la riga ha l'altezza del contenuto nativo).

## D4.8 — Finestre di KOReader, frecce e Obiettivi (emulatore, 06/12/2026)

| Schermata | Prima | Dopo |
|---|---|---|
| Obiettivi (schermata Lettura) | 203, 204 (due ButtonDialog) | 207 (foglio), 208 (scelta 15 min) |
| «Vai a pagina» (InputDialog) | 205 | 210 |
| Scelta di un tempo (DateTimeWidget, «Autoturn») | 206 | 211 |
| Indice: triangoli e frecce di pagina | 195 | 212, 213 (voce espansa) |
| Menu in alto: freccia ↑ in basso | 200 | 209 |
| Scelte dell'evidenziazione (ButtonDialog) | — | 215 |
| Dizionario (resta nativo, icone LibriMela) | — | 214 |
| Interruttore rinominato; spento: finestra di KOReader | — | 216, 217 |

Cosa cambia: la cornice delle finestre prende il raggio delle schede di LibriMela, un bordo
grigio al posto del nero e linee chiare tra i pulsanti e sotto il titolo; triangoli e frecce
diventano i chevron di LibriMela; «Obiettivi» apre un foglio con le scelte segmentate (la
scelta si salva subito e la schermata Lettura si aggiorna alla chiusura). Pulsanti, testi,
tasti e azioni restano quelli di KOReader.

Restano native: pulsanti ▲▼ dei numeri, campo di testo con bordo nero, dizionario, «Altre
regolazioni della luce», informazioni sul libro, gestione delle raccolte, «Book map»,
«Page browser». **La parità grafica con SimpleUI non è raggiunta.**

## D4.9 — Controlli interni e schermate native rimaste (emulatore in italiano, 06/12/2026)

Da D4.9 l'emulatore usa KOReader in italiano (`language = "it_IT"`, prima `"it"` non
valido e quindi inglese).

| Schermata | Prima | Dopo |
|---|---|---|
| Altre regolazioni della luce | 218 | 226; dopo + e −: 227, 237; notte: 238 |
| Informazioni sul libro | 219 | 228 |
| Raccolte di KOReader | 220 | 229 (elenco), 230 (Preferiti) |
| Mappa del libro | 221 | 231 |
| Navigatore di pagina | 222 | 232 |
| Dizionario | 223 | 233 |
| «Vai alla pagina» (campo di testo) | 224 | 234 |
| Tempo volta pagina (numeri) | 225 | 235; dopo ▲: 236 |

Cosa cambia: pulsanti con bordo → pillole grigie (▲▼ come chevron), barra della luce nera
su grigio, calore nello stile grigio sottile di KOReader, campi di testo arrotondati con
bordo grigio (nero mentre si scrive), titoli a schermo intero in serif con linea chiara,
chiavi delle informazioni sul libro in grigio, cornice e linee anche per luce e dizionario.

Due difetti trovati e corretti durante la prova: con i colori del Colorsoft (cdata RGB32)
un confronto `colore == nil` chiamava `__eq` di LuaJIT con nil (finestra della luce rimasta
nativa, errore contenuto nel log); dopo il tocco KOReader rimette a zero il raggio dei
pulsanti colorati (ora un hook lo ripristina solo sulle pillole di LibriMela).

## D4.10 — Home, Libreria, tendina, Indice (emulatore in italiano, 06/12/2026)

| Schermata | Dopo |
|---|---|
| Tendina del libro (valori, avanzamento, orologio) | 239 |
| «Tendina del libro» e «Azioni rapide» nel menu di LibriMela | 240, 241 |
| Libreria a elenco per autore | 242 |
| Manga per serie con le fonti | 243 |
| «Categoria…» | 244 |
| «Raccolte…» di un libro | 245 |
| Home con «Raccolte» | 246 |
| Indice (puntini, numeri, capitolo corrente) | 247 |
| Home dopo D4.10 | 248 |

Cosa cambia: valori numerici di luce e calore, pagina e percentuale sulla stessa riga con
lo stato sotto; righe dell'elenco con copertina più grande, barra e capitoli nuovi; gruppi
con intestazione grigia; Home senza sezioni vuote e con le raccolte; nell'Indice meno
inchiostro tra titolo e numero, il capitolo corrente resta l'unico numero nero.
Restano di KOReader le righe dei Segnalibri (testo, simboli di note ed evidenziazioni).

## Non provato

- Kindle reale e Paperwhite (bianco e nero).
- «Notte» dalla tendina del lettore con Tascabile aperto sotto. Non succede: il lettore
  copre Tascabile.
- Ricerca e download di Tascabile (serve la rete).
