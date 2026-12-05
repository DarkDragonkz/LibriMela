# LibriMela 3.0 — piano di rifacimento

LibriMela è il nuovo nome di Apple Books Experience. Obiettivo: riprodurre **l'interfaccia di Apple Books di iOS 26** (posizione, gerarchia, stile minimale) dentro KOReader sul Kindle Colorsoft, invece di aggiungere voci ai menu di KOReader. Il plugin attuale funziona ma è «goffo»: menu lunghi, pannello affollato, nessuna interfaccia di lettura propria.

Stato: **approvato il 05/12/2026**, con queste decisioni:
- tocco al centro per i controlli;
- la Home **di SimpleUI** prende l'estetica di Apple Books;
- temi come in §3;
- aggiornamenti automatici con conferma.

Mockup della fase 0: canvas «LibriMela — mockup Kindle» su claude.ai, approvato. Fasi 1–4 rilasciate e provate sul Kindle (3.0.0–3.3.0); fase 5 nella 3.4.0.

## 1. Fonti

| Fonte | Cosa conferma |
|---|---|
| Manuale di iPhone, iOS 26 — *Leggere libri* (support.apple.com/it-it/guide/iphone/iphc1af7c57/26/ios/26) | Menu di lettura in basso; voci Indice, Segnalibri ed evidenziazioni, Cerca nel libro, Temi e impostazioni, Blocco rotazione, Condividi; segnalibro a nastro; Personalizza (font, testo in grassetto, interlinea, spaziatura caratteri e parole, margini, giustifica, Ripristina tema); frecce «torna alla posizione precedente / attuale»; cambio pagina Arrotola / Dissolvi / Scorri in verticale |
| *Annotare i libri* (iph17bf340c1/26/ios/26) | Menu di selezione: Evidenzia, Aggiungi nota, Traduci, poi Cerca, Copia, Condividi; elenco evidenziazioni con selezione multipla |
| *Impostare obiettivi di lettura* (iph6013e96f4/26/ios/26) | Minuti al giorno (predefinito 5) e libri all'anno (predefinito 3), «Segna come letto», serie di giorni |
| *Organizzare i libri* (iphab219b91/26/ios/26) | Raccolte Da leggere / Letti / personalizzate; griglia o elenco; ordina per Recenti, Titolo, Autore, Manualmente |
| I tuoi 8 screenshot (iPhone, iOS 26, aspetto scuro) | Aspetto esatto: tutto quello che il manuale non descrive (layout, temi Originale · Scuro · Stampato · Nitido · Rilassante · Focalizzato, valori dei cursori) |
| Kindle collegato | KOReader nightly v2026.07.2-359 (26/11/2026), home di SimpleUI all'avvio, menu in Inter, 12 EPUB in `Books/` |

Non usati come fatti: i valori predefiniti dei temi e i font di ogni tema (vanno letti dai tuoi screenshot, vedi §8).

## 2. Cosa riprodurre, schermo per schermo

### A. Pagina di lettura (controlli nascosti)
- In alto, centrato e piccolo, in grigio: **titolo del libro**.
- In basso, centrato: **solo il numero di pagina** («227»).
- Nient'altro: niente barra di stato piena, niente ora o batteria.

### B. Pagina di lettura (tocco al centro → controlli visibili)
- In alto: **«13 pagine rimanenti nel capitolo»** e a destra un **pulsante rotondo ✕** (chiude il libro e torna alla Home).
- In basso: **«227 di 569»** e a destra un **pulsante rotondo ☰** che apre il menu.
- Un tocco fuori dai pulsanti nasconde i controlli. I menu di KOReader restano raggiungibili con lo scorrimento dal bordo superiore e da quello inferiore.

### C. Menu di lettura (dal pulsante ☰)
Pillole impilate sopra il pulsante, allineate a destra, come su iPhone:
1. **Indice · 39 %**, con la pillola riempita in grigio fino alla percentuale letta
2. **Segnalibri ed evidenziazioni**, con il numero
3. **Cerca nel libro**
4. **Temi e impostazioni  AA**

Sotto, una fila di 4 pulsanti rotondi. Su Kindle «Condividi» e «Blocco rotazione» non servono, quindi diventano:
**Vai a pagina** · **Ruota schermo** · **Pagine / Scorrimento** · **Segnalibro** (pieno se la pagina ha già un segnalibro).

### D. Temi e impostazioni (scheda dal basso)
- Intestazione: pulsante **✕** e titolo «Temi e impostazioni».
- Riga 1: pulsante doppio **A | A** (testo più piccolo / più grande) e pulsante doppio **Giorno | Notte** (la luna).
- Riga 2: **cursore della luminosità** (☼ … ☀). Sul Colorsoft si aggiunge un secondo cursore, il **calore della luce**.
- Griglia 3 × 2 di **6 temi**: riquadri arrotondati con «Aa» nel font e nei colori del tema e il nome sotto. Il tema attivo ha il bordo spesso; un **asterisco** indica un tema personalizzato.
- In fondo, pulsante largo **⚙ Personalizza**.

### E. Personalizza tema (pagina intera)
- In alto: **anteprima** con «Aa» e qualche riga del libro aperto nel font e con le spaziature scelte, più i pulsanti **✕** e **✓**.
- Sezione **Testo**: **Font ›** (elenco dei font installati, ognuno mostrato nel suo stile) e l'interruttore **Testo grassetto**.
- Sezione **Opzioni di accessibilità e layout**, con l'interruttore **Personalizza** e sotto i cursori:
  - **Spaziatura righe** (1,00–2,00);
  - **Spaziatura caratteri** (−5 % … +20 %);
  - **Spaziatura parole** (−50 % … +100 %);
  - **Margini** (−50 % … +100 % rispetto al tema);
  - **Colonne** (automatico / 1 / 2, solo in orizzontale);
  - interruttore **Giustifica il testo**.
- In fondo, **Ripristina tema** in rosso: qui il colore va bene perché è interfaccia, non la pagina del libro.

Le modifiche valgono **per tema**, come su iPhone: la Personalizza di «Rilassante» non tocca «Stampato».

### F. Home e Libreria
- **Home**, con il titolo grande in serif:
  - anello dell'**obiettivo di lettura** (minuti di oggi su obiettivo) e serie di giorni;
  - **Continua a leggere**: schede orizzontali con copertina, titolo, autore e «Libro · 40 %».
- **Libreria**: griglia a 2 colonne di copertine con «40 %» e «⋯» sotto ognuna; ordinamento per Recenti, Titolo o Autore; raccolte **Da leggere** e **Letti**.
- **Obiettivi**: minuti al giorno e libri all'anno, letti dal database delle Statistiche di KOReader (`statistics.sqlite3`, già sul tuo Kindle).
- **Decisione:** resta la Home di SimpleUI, ma con l'aspetto di Apple Books. SimpleUI (GPL-3, aggiornato al 05/12/2026) costruisce la Home con dei **moduli** e salva layout completi come **preset**, importabili da `settings/simpleui/sui_presets/sui_presets_import/`; permette anche di sostituire le icone con file propri e di cambiare il font dell'interfaccia. LibriMela quindi installa:
  1. un **preset «LibriMela»** con questi moduli:
     - In lettura, impostato come «Continua a leggere»;
     - Obiettivi di lettura (anello) e Statistiche;
     - Da leggere e Libreria;
     - barra in basso con Home · Libreria · Fumetti (Tascabile) · Statistiche · Cerca;
  2. **icone originali** in stile iOS: contorno sottile e angoli arrotondati;
  3. il font Inter e i titoli in serif.
- Quello che i moduli non riescono a riprodurre (titolo grande «Home», schede orizzontali) va verificato modulo per modulo: prima con le opzioni di SimpleUI, poi eventualmente con un piccolo modulo LibriMela registrato in SimpleUI. Mai modificando il codice di SimpleUI.
- `koreader-color-themes` (GPL-3), segnalato da te, è usato solo come riferimento:
  - **idea presa**: l'interfaccia segue il tema in versione giorno e notte;
  - **scartato**: colora la pagina del libro, che sul Colorsoft lampeggia a ogni pagina;
  - **scartato**: ridipinge tutti i riquadri di KOReader, compresi SimpleUI e i nostri.

### G. Cose che restano e si sistemano
- Pannello per fumetti e manga, notte a colori reali, Tascabile, barra separata nei fumetti: tutto quello che oggi funziona.
- Menu di selezione nell'ordine di iOS 26: **Evidenzia · Aggiungi nota · Traduci · Cerca · Copia · Condividi** (Condividi diventa «Esporta»).
- A fine libro: scheda con **Segna come letto**.

## 3. Temi sull'E-Ink

Vincolo misurato sul tuo Colorsoft: **la pagina dei libri resta neutra** (bianco, grigi, nero), altrimenti lampeggia a ogni pagina. Il carattere dei temi viene quindi da **font, peso, contrasto e calore della luce**, e ogni tema ha la versione **giorno** e **notte** (pulsante luna).

| Tema iOS 26 | Giorno sul Kindle | Notte |
|---|---|---|
| Originale | bianco, font dell'editore | grigio scuro #1C1C1C |
| Scuro | sempre scuro, anche di giorno | nero |
| Stampato | carta grigio chiarissimo, serif classico | grigio scuro, serif |
| Nitido | bianco, nero pieno, testo in grassetto | nero, bianco pieno |
| Rilassante | bianco con **luce calda** (la Seppia di oggi), serif morbido | grigio scuro caldo con luce calda |
| Focalizzato | bianco, alto contrasto, interlinea ampia | nero, alto contrasto |

Dagli screenshot in aspetto chiaro:
- **colori dei riquadri su iPhone**:
  - Originale: bianco, sans;
  - Scuro: grigio scuro, serif grigio;
  - Stampato: grigio chiaro, serif;
  - Nitido: bianco, sans grassetto;
  - Rilassante: beige, serif;
  - Focalizzato: avorio, sans.
- **Sul Kindle**:
  - i **riquadri** del pannello (interfaccia) possono riprendere questi toni;
  - la **pagina** resta sempre neutra.

I font esatti di ogni tema li ricavo dai tuoi screenshot (§8). I font Apple (New York, SF, Palatino, Iowan) restano esclusi: al loro posto ci sono le alternative libere già incluse, cioè Literata, Source Serif 4, Charis SIL, EB Garamond, Gelasio e Inter.

## 4. Linguaggio grafico (design system)

- **Font dell'interfaccia**: Inter (come SF Pro). Titoli grandi («Home», «Libreria», «Continua a leggere») in serif semibold, come New York.
- **Forme**: pillole e pulsanti rotondi, riquadri con raggio ampio, nessuna ombra né trasparenza (sull'E-Ink non funzionano).
- **Superfici**: grigi neutri al posto del «vetro» di iOS 26, cioè pillole grigio chiaro su pagina bianca e grigio scuro di notte, con un bordo sottile.
- **Refresh**: ogni pannello aggiorna solo la sua area (refresh «ui»), un solo refresh completo dopo un cambio tema, niente animazioni.
- **Componenti riusabili** in un unico modulo: Pillola, PulsanteRotondo, Scheda, Cursore (tocco sul punto più − / +, per non ridisegnare durante il trascinamento), Doppio pulsante, Interruttore, RiquadroTema, SchedaLibro, AnelloObiettivo.

## 5. Architettura

```
librimela.koplugin/
  _meta.lua, main.lua          ciclo di vita, eventi, Dispatcher
  librimela/core/              impostazioni, migrazione da Apple Books Experience, aggiornamenti
  librimela/ui/                design system (componenti sopra), icone originali SVG
  librimela/reader/            controlli di lettura (B, C), intestazione e piede (A),
                               Temi e impostazioni (D), Personalizza (E), temi, tipografia CSS
  librimela/comics/            fumetti, manga, Tascabile (dalla 2.2)
  librimela/library/           Home, Libreria, obiettivi (F)
```

- Uso solo API di KOReader verificate nel sorgente della tua nightly, ad esempio:
  - zone di tocco `registerTouchZones` con precedenza per il tocco al centro;
  - opzioni native `word_spacing`, `line_spacing`, `h_page_margins`, `visible_pages`;
  - CSS `letter-spacing`, supportato da crengine;
  - `ffi/archiver` per gli ZIP e `ffi/sha2` per lo SHA-256.
- I test automatici restano e crescono: ogni schermo ha i suoi test con KOReader simulato.

## 6. Aggiornamenti dalle release di GitHub

Dopo **un'ultima installazione via USB** (la faccio io), il Kindle si aggiorna da solo dalle release di `DarkDragonkz/LibriMela`.

1. **Su GitHub**: quando pubblico una versione (tag `v3.0.0`, …), GitHub Actions esegue i test e allega alla release:
   - `LibriMela-v3.0.0.zip`, pacchetto completo per l'installazione a mano;
   - `librimela-update-v3.0.0.zip`, con plugin, font e stili;
   - `librimela-update-v3.0.0.zip.sha256`, l'impronta di controllo.
2. **Sul Kindle**, voce Avanzate > **Aggiornamenti**:
   - al massimo una volta al giorno e **solo se il Wi-Fi è già acceso** (non lo accende mai da solo) controlla l'ultima release stabile; c'è anche il pulsante «Controlla ora»;
   - mostra le novità e chiede **conferma**;
   - scarica in `https`, verifica lo **SHA-256** e controlla che la versione dentro lo ZIP coincida con la release;
   - estrae in una cartella temporanea e poi scambia le cartelle: se qualcosa va storto, **torna alla versione di prima**;
   - chiede di riavviare KOReader.
3. Nessun dato tuo viene inviato: l'unica richiesta è quella pubblica alle release di GitHub.

**Migrazione dalla 2.2**: alla prima apertura LibriMela importa le impostazioni di `applebooks_experience.lua` (temi, barra, evidenziazioni, scelte dei fumetti) e i backup. La vecchia cartella `applebooks-experience.koplugin` la tolgo io via USB (salvata prima sul PC), così non restano due plugin attivi.

## 7. Fasi e consegne

Ogni fase è una release che arriva sul Kindle da sola, a partire dalla fase 1.

| Fase | Contenuto | Come la verifichi | Stato |
|---|---|---|---|
| 0 | Mockup HTML a grandezza Kindle degli schermi A–F, da approvare prima di scrivere codice | li guardi e chiedi modifiche | approvata |
| 1 | Rinomina in LibriMela, migrazione, **aggiornamenti da GitHub**, workflow di release | installazione via USB per l'ultima volta, poi «Controlla aggiornamenti» | 3.0.0, provata |
| 2 | Pagina di lettura A + controlli B + menu C | tocco al centro come su iPhone | 3.1.0, provata |
| 3 | Temi e impostazioni D + Personalizza E + 6 temi giorno/notte | foto Kindle accanto all'iPhone, stesso libro | 3.2.0, provata |
| 4 | Home, Libreria, obiettivi F, integrazione con SimpleUI | uso quotidiano | 3.3.0, provata |
| 5 | Rifiniture G: selezione, fine libro, ricerca, indice con posizione corrente | checklist completa | 3.4.0: menu di selezione e barra «solo numero»; fine libro, ricerca e indice restano quelli di KOReader |

## 8. Decisioni e materiale ancora da te

Decisioni prese il 05/12/2026:
1. **Tocco al centro** apre i controlli LibriMela: sì.
2. **Home**: la Home di SimpleUI con l'estetica di Apple Books (preset, icone e font installati da LibriMela).
3. **Temi**: la tabella di §3, sì.
4. **Aggiornamenti**: controllo giornaliero solo con Wi-Fi acceso, installazione sempre con conferma: sì.

Screenshot che mancano, sempre dall'iPhone (il pannello in aspetto chiaro è arrivato il 05/12):
- **Personalizza tema → Font** per ognuno dei 6 temi: serve il font di ciascuno.
- L'**Indice** aperto, **Segnalibri ed evidenziazioni** aperto e **Cerca nel libro** con dei risultati.
- Il **menu di selezione** su una parola e il **pannello colori** di un'evidenziazione.
- La schermata degli **obiettivi di lettura** (tocco sull'anello in Home).
