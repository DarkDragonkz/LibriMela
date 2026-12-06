# 09 · Checklist dei test (Fasi 6 e 8)

## A. Già eseguiti sul PC (Fase 6) — risultati reali

| Test | Strumento | Esito |
|---|---|---|
| Sintassi di tutti i file Lua con LuaJIT 2.1 (la VM di KOReader) | `tools/luacheck_syntax.py` | ✅ 16 file, 0 errori (v2.2.0) |
| Integrazione con moduli KOReader simulati: temi, colori notte pre-invertiti, hook CSS, niente doppia iniezione, barra di stato (pagine alla fine del capitolo), riordino menu selezione (idempotente, plugin terzi intatti), cambio tema e modalità notte, Grassetto, ciclo temi, Seppia con luce calda, pannello giorno/notte e suoi controlli, albero dei menu (lettore e file browser), profili e predefiniti, preset barra, palette (percorso master e percorso v2026.07.1, migrazione ai colori nativi), gesto, ripristino completo che conserva i colori originali dell'utente, margini salvati col libro, disattivazione immediata dei temi, rilevamento librerie e conflitto. **v2.2**: caricamento pigro, fumetti di notte senza cambio di modalità notte (anche passando da un capitolo all'altro di Tascabile), scelta dell'utente rispettata, PDF opzionale, ripresa della vecchia pausa notte, refresh a colori dei fumetti, pannello «Aa» per fumetti (direzione, zoom, scorrimento, contrasto, colori, notte, Indietro, capitoli Tascabile), barra di Tascabile non toccata, SimpleUI (`open`, icona), menu a gruppi | `tools/test_abx.lua` | ✅ 156/156 |
| Esistenza di ogni API usata in master (`b32d91a`) e in v2026.07.1 (`9192014`) | lettura sorgente | ✅ (eccezione gestita: colori evidenziazioni personalizzati solo in master) |
| JSON del theme pack Bookshelf | parser JSON | ✅ |
| Nomi famiglia dei font | tabella `name` dei TTF | ✅ |
| Revisione incrociata indipendente del codice | revisore separato | ✅ 10 rilievi, tutti corretti: `10-revisione-qa.md` |

**Non verificabile sul PC**: resa grafica reale, refresh E-Ink, colori Kaleido, tempi di re-render, consumo. → sezione D.

## B. Test funzionali sul Kindle (spunta ☐ → ☑)

Installazione
- ☐ Menu "Apple Books" presente nella scheda Tipografia (lettore) e Impostazioni (file browser)
- ☐ Messaggio di benvenuto al primo avvio; cartella `settings/applebooks_backup/<data>/` creata con `settings.reader.lua`
- ☐ I 7 font compaiono in *Tipografia > Font*

Temi (v2.0.0)
- ☐ Con ognuno degli 8 temi il lampo arriva solo ogni N pagine (profilo schermo), **mai a ogni pagina**
- ☐ Seppia: pagina bianca e luce calda; «Calore −/+» cambia la luce; passando a Originale torna il calore di prima
- ☐ Ognuno degli 8 temi cambia sfondo **inclusi i margini** e testo
- ☐ Notte e Nero: anche menu e dialoghi diventano scuri; il testo appare #E5E5EA su #1C1C1E (non invertito "al contrario")
- ☐ Toggle modalità notte da gesto → passa al tema notte e ritorno al tema giorno
- ☐ Seppia: livelli di calore 1-5 dal pannello
- ☐ Un solo flash dopo ogni cambio tema, nessun residuo
- ☐ Immagini a colori in un EPUB non vengono alterate
- ☐ CBZ con tema Notte: menu scuri, fumetto a colori reali, nessun lampo e nessuna notifica (opzione nativa «Inverti documento»)
- ☐ Tascabile con tema Notte: passando al capitolo successivo nessun lampo di inversione
- ☐ PDF: nessuna ricolorazione

Pannello "Aa"
- ☐ Angolo in basso a destra apre il pannello; tocco fuori lo chiude; tasto indietro lo chiude
- ☐ A−/A+, font, interlinea, margini agiscono e il segno ✓ si aggiorna
- ☐ "Luminosità e calore" apre il dialogo nativo; il calore **non** cambia scegliendo un tema
- ☐ Campioni corretti anche in modalità notte
- ☐ «↶ Indietro»: disattivato all'apertura; dopo aver seguito un link o usato l'indice riporta alla pagina di prima

Fumetti e manga (v2.2)
- ☐ In un CBZ il pannello «Aa» mostra direzione, zoom, una pagina/scorrimento, contrasto, colori normali/pieni e (di notte) colori reali/invertito
- ☐ «Destra → sinistra (manga)»: il tocco a sinistra va avanti; la scelta resta riaprendo il file
- ☐ Capitolo di Tascabile: compaiono «◀ Capitolo precedente / Capitolo successivo ▶» e funzionano
- ☐ «Colori pieni» con profilo Bilanciato: un breve lampo a colori a ogni pagina nuova, colori più puliti; «Colori normali»: nessun lampo
- ☐ Manga in bianco e nero con «Colori normali»: nessun lampo a ogni pagina
- ☐ Manga con «Senza barra (pagina intera)»: la tavola occupa tutta l'altezza, anche se nei libri la barra è visibile; «Con barra di stato» la rimette subito e il manga si rimpicciolisce di quanto serve

SimpleUI (se installato)
- ☐ Azione rapida «Plugin» → Apple Books: dalla libreria riapre l'ultimo libro; l'icona «applebooks» è tra quelle personali

Tipografia e barra
- ☐ Rientro 1,2 em, paragrafi senza spazio, primo paragrafo dopo un titolo senza rientro
- ☐ Sillabazione italiana su un EPUB senza `lang` (dopo profilo come predefinito)
- ☐ Titoli capitolo centrati
- ☐ Intestazione in alto: "Titolo · Capitolo" ben leggibile, non sovrapposta al testo
- ☐ Sospensione: appare la copertina del libro aperto, senza la scritta "A riposo"
- ☐ Nessuna fascia bianca sotto il testo: la barra di stato ha il colore della pagina (anche cambiando tema e in modalità notte)
- ☐ Titoli capitolo che sono link: colorati, NON sottolineati
- ☐ Barra: "N pagine alla fine del capitolo · X di Y" grigia, interamente visibile (non tagliata dal bordo), centrata, senza barra di progresso; con statistiche appena attivate mostra le pagine
- ☐ Status bar > preset: "Prima di Apple Books" ricarica la barra originale

Accortezze (1.4.0)
- ☐ Indice: dal pannello «Aa» e dall'angolo in alto a sinistra si apre l'indice; toccando un capitolo ci si va
- ☐ Pagine di un EPUB con immagini (es. intestazioni illustrate): nessun lampo azzurro/rosa
- ☐ Fumetto CBZ: colori pieni come prima
- ☐ Profilo Bilanciato: lampo nero ogni 8 pagine e solo sulla prima pagina del capitolo; Minimo lampeggio: ogni 12, nessun lampo ai capitoli
- ☐ Profilo E-Ink (Pulito): dopo 4 pagine un refresh completo; flash al cambio capitolo; nessuna animazione di scorrimento
- ☐ Ultima pagina: compare la scheda di stato del libro
- ☐ Prima pagina di un capitolo: nessuna intestazione in alto; dalla seconda pagina ricompare
- ☐ Segnalibro (tocco in alto a destra): nastro rosso al posto del triangolo, anche in modalità notte
- ☐ Calore automatico con posizione impostata: al cambio notte/giorno il tema si adegua da solo
- ☐ Esporta evidenziazioni: file .md in `koreader/clipboard/`
- ☐ Dizionario «reader.dict Italian» scaricato e usato tenendo premuta una parola
- ☐ Dopo il riavvio i menu sono in Inter; con "Ripristina le accortezze" + riavvio tornano in Noto Sans

Evidenziazioni e selezione
- ☐ Menu selezione in ordine Copia · Dizionario · Traduci · Evidenzia · Nota · Cerca · Condividi · Seleziona
- ☐ 5 colori visibili e distinguibili; le evidenziazioni esistenti mantengono il colore (nuova tonalità)

Libreria
- ☐ Bookshelf: tema "Apple Books" elencato e applicato
- ☐ Cover Browser: griglia 3×3 con avanzamento; con la patch, angoli arrotondati senza bordo nero
- ☐ Con Bookshelf + ProjectTitle installati, "Stato dei plugin libreria" mostra l'avviso

LibriMela 3.4 (rifiniture)
- ☐ Selezionando del testo il menu è nell'ordine Evidenzia, Nota, Traduci, Dizionario, Copia, Cerca, Condividi, Seleziona
- ☐ Stile predefinito (iOS, «solo il numero di pagina»): in basso c'è solo il numero; con il tocco al centro compaiono pagine al capitolo e «X di Y», senza ripetizioni
- ☐ Con «Stile: pagine alla fine del capitolo · X di Y» la barra mostra «7 pagine alla fine del capitolo · 45 di 312»; senza il tocco al centro questa è la riga predefinita

Sicurezza
- ☐ "Ripristina tutto" → dopo il riavvio KOReader identico a prima (font predefinito, barra, colori)
- ☐ Avanzamento, note, segnalibri, statistiche invariati dopo installazione, uso e disinstallazione
- ☐ KUAL e firmware Kindle funzionano normalmente uscendo da KOReader

## C. Prestazioni (annota i valori)
| Misura | Metodo | Valore |
|---|---|---|
| Apertura EPUB 1 MB, prima/dopo il plugin | cronometro | ___ / ___ s |
| Cambio tema su romanzo lungo | cronometro | ___ s |
| Cambio pagina | percezione, 20 pagine | ___ |
| RAM | voce "memoria" del footer nativo (temporanea) | ___ MiB |
| Batteria | % dopo 1 h di lettura, luce fissa | ___ % |

## D. Calibrazione con foto (Fase 8)
Libro: `opzionali/Calibrazione Apple Books.epub`. Condizioni: luce frontale fissa (annota il valore, es. 12/24), calore fisso, stanza con luce diffusa, telefono a 30 cm, senza flash, stessa esposizione.

1. **Seppia**: capitolo "Seppia E-Ink". Fotografa i 5 livelli a calore 0 e a calore 50 %. Criterio: carta "leggermente ingiallita", nessun riquadro arancione o marrone, testo nero-bruno netto. Scegli il livello e impostalo dal pannello.
2. **Temi**: capitolo "Temi". Confronta Seppia (riferimento) con Seppia E-Ink: la seconda deve apparire più chiara e comunque calda.
3. **Font**: capitolo "Font". Valuta nitidezza dei corsivi e uniformità del grigio del testo a 22 pt. Se un font appare sottile, prova peso +0,5.
4. **Evidenziazioni**: capitolo "Evidenziazioni". I 5 colori E-Ink devono distinguersi tra loro e dal grigio; il testo sotto deve restare leggibile.
5. **Grigi e ghosting**: 10 tonalità distinguibili; dopo 10 cambi pagina nessuna immagine residua.

**Esito della prima calibrazione (v1.5.0):** livelli Seppia indistinguibili e grigiastri → scala ricalcolata con croma doppia; Calmo notte grigio → croma alzata; giallo quasi invisibile → #FFCC00; ghosting della scala di grigi dopo un cambio pagina → refresh 4/3; Libre Baskerville in corsivo → file corsivo rimosso; altri font, scala di grigi, intestazione e verde/blu/rosa/viola corretti.

Se i colori vanno corretti, inviami le foto con i valori di luce/calore: i codici sono in `librimela/themes.lua` (`LIST`) e `librimela/highlights.lua` (`PALETTE`).

## Prova sull'emulatore di KOReader (v3.4.1)

`tools/emulatore.sh` (dentro WSL, ambiente `~/koreader-dev`) avvia KOReader per PC con lo schermo del Colorsoft (1272×1696, la risoluzione che KOReader legge sul Kindle; 300 dpi, colori) e un profilo di prova separato. Comandi: `sync`, `start [libro]`, `tap`, `hold`, `swipe`, `type`, `shot`, `errors` (istruzioni in testa al file).

Esito del 06/12/2026, provato a schermo: benvenuto, controlli al centro, menu a pillole, Indice e freccia ↶, segnalibro, ricerca, vai a pagina, rotazione, ⏻, Temi e impostazioni (6 temi, Scuro giorno/notte), Personalizza (font, grassetto, cursori, colonne, giustifica, scorrimento), barra di stato iOS, menu di selezione, fumetto (direzione, zoom, vista, contrasto, notte a colori reali e invertita, barra), Home SimpleUI (Continua a leggere, Da leggere, anello, Power, ripristino della Home di prima), aggiornamenti. 12 difetti trovati e corretti (CHANGELOG 3.4.1); nessun errore Lua nel registro.

Restano da vedere sul Kindle: colori reali e lampi del Colorsoft, calore della luce frontale, sospensione e spegnimento.
