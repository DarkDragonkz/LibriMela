# 02 · Confronto con Apple Books (Fase 2 — Reverse Design)

## Fonti e limiti
Pagine ufficiali lette (Guida di iPhone, italiano): *Leggere libri nell'app Libri*, *Annotare i libri*, *Impostare obiettivi di lettura*. Il testo letterale delle pagine è stato recuperato solo in parte (la navigazione laterale occupava il limite di lettura); il resto proviene da una sintesi. Non sono stati consultati screenshot: le osservazioni visive (proporzioni, spaziature) sono **[A]**, cioè ricostruzioni da verificare. Apple **non pubblica** i valori esadecimali dei temi.

Elementi riportati dalla guida (tramite sintesi): pulsante **Menu** che compare toccando la pagina; pannello con **A grande / A piccola**, **Font** (es. *Original*, *Palatino*), **Testo in grassetto**, **Personalizza** con interlinea, spaziatura caratteri e parole, margini, **Giustifica il testo**, **Ripristina tema**; luminosità; **Cambio di pagina**; scorrimento verticale per i libri a layout fisso; segnalibro a nastro; **Evidenzia** con scelta colore o sottolineatura, **Aggiungi nota**, **Traduci**, **Cerca**, **Copia**, **Condividi**; **Cerca nel libro**; **Annulla salto pagina**; Home con libri in lettura e "Da leggere"; Libreria con raccolte ("Da leggere", "Letti", personalizzate); **obiettivi di lettura** (5 minuti al giorno predefiniti, 3 libri all'anno). I nomi dei temi variano tra le versioni di iOS: la guida consultata cita "Scuro" e "Nitido"; le versioni da iOS 17 usavano Original, Quiet, Paper, Bold, Calm, Focus, le precedenti Bianco, Seppia, Grigio, Notte. Il progetto copre entrambe le generazioni.

## Corrispondenza funzione per funzione

| Apple Books | Apple Books Experience su KOReader | Stato |
|---|---|---|
| Tocco sulla pagina → controlli | Tocco in alto = menu KOReader, in basso = impostazioni; **angolo in basso a destra = pannello "Aa"** (gesto opzionale) | [V-test] |
| Pannello "Temi e impostazioni" | Pannello **"Aa"** a scheda inferiore: A−/A+, font, 8 temi, intensità Seppia, luce/calore, interlinea, margini, giustifica, pagine/scorrimento | [V-test] / [D] resa |
| Temi Original, Paper, Quiet, Focus, Bold, Calm | Originale, Carta, Quiete, Focus, **Grassetto** (+peso font), **Calmo** | [A] colori |
| Temi Bianco, Seppia, Grigio, Notte (storici) | Originale, Seppia, **Seppia E-Ink**, Grigio, Notte, Nero | [A] |
| Tema notte automatico | I temi giorno/notte seguono la modalità notte di KOReader (anche da gesto) | [V-test] |
| Font Original/editore | "Originale (font dell'editore)" = font incorporati attivi | [V-codice] |
| Font Apple | Alternative OFL: Literata, Charis SIL, Source Serif 4, Gelasio, EB Garamond, Libre Baskerville, Inter | [D] resa |
| Testo in grassetto | Tema Grassetto (peso +0,5) o "Peso font" nativo | [V-test] |
| Interlinea, margini, giustifica | Pannello "Aa" + profili tipografici | [V-test] |
| Spaziatura caratteri | Non presente in crengine come controllo; spaziatura parole sì | limite |
| Cambio pagina (scorrimento, sfumatura) | Pagine o scorrimento; animazione nativa sconsigliata su E-Ink | [V-codice] |
| "N pagine rimaste nel capitolo" | "**7 pagine alla fine del capitolo · 45 di 312**" | [V-test] |
| Segnalibro a nastro | Tocco angolo in alto a destra (nativo) | [V-codice] |
| Evidenzia con colori/sottolineatura | Giallo, Verde, Blu, Rosa, Viola (palette E-Ink o fedele) + stili nativi (sottolineato, ecc.) | [V-test] / [D] colori |
| Menu selezione: Copia, Cerca, Traduci, Evidenzia, Nota, Condividi | Stesso ordine: Copia · Dizionario · Traduci · Evidenzia · Nota · Cerca · Condividi · Seleziona | [V-test] |
| Cerca nel libro, Indice | Nativi | [V-codice] |
| Annulla salto pagina | "Torna alla posizione precedente" nativo (gesto ovest→est) | [V-codice] |
| Home, Continua a leggere | Bookshelf (Home, ultimi libri) | da Bookshelf |
| Libreria, Raccolte, Da leggere, Letti | Raccolte native + stati libro (in lettura/completato/sospeso) + scaffali Bookshelf | nativo / Bookshelf |
| Obiettivi di lettura | Micro-moduli Bookshelf `reading_goal`, `reading_streak` | da Bookshelf |
| Statistiche | Plugin Statistiche nativo | nativo |
| Liquid Glass, sfocature, ombre | **Esclusi** (E-Ink) | scelta |

## Differenze volute
0. **(v2.0.0) Seppia con luce calda invece di pagina colorata**: sul Kindle Colorsoft una pagina colorata lampeggia a ogni cambio pagina (test sul dispositivo). La Seppia tiene la pagina bianca e usa la luce frontale calda; Carta, Calmo e il tema scuro caldo non sono riproducibili senza lampi.
1. **Seppia E-Ink (solo v1.x, superata)**: il pannello Kaleido abbassa luminosità e saturazione dei colori; la seppia Apple (#F4ECD8, L* 93,5) risulta grigiastra e più scura. La variante sale a L* ≈ 95 e croma 12 mantenendo la tinta gialla (≈ 88°), lontana dall'arancione. [A] → [D]
2. **Notte via modalità notte hardware**: così anche menu e dialoghi diventano scuri; i colori della pagina sono pre-invertiti per apparire esattamente come il tema.
3. **Fumetti a colori reali di notte** (v2.2): con un tema notte i menu restano scuri e il fumetto mostra i suoi colori, tramite l'opzione nativa di KOReader «Inverti documento» (prima la modalità notte veniva sospesa, con due lampi a ogni capitolo).
4. **Controlli**: KOReader conserva tutte le sue funzioni avanzate; il plugin aggiunge, non toglie.
