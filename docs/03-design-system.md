# 03 · Design system (Fase 3)

Principi (dalle Human Interface Guidelines, adattati all'E-Ink): **il contenuto prima di tutto** (il testo occupa la pagina, i controlli compaiono solo su richiesta), **chiarezza** (gerarchia data da peso e dimensione, non da effetti), **coerenza** (stesse spaziature, stessi raggi, stessi nomi ovunque), **colore con parsimonia** (solo dove porta informazione: evidenziazioni, avanzamento).

Regole E-Ink vincolanti: niente animazioni continue, trasparenze, sfocature, ombre; un refresh `ui` all'apertura di un pannello, **un solo flash `full`** dopo un cambio tema (evita il ghosting); nessun ridisegno periodico.

## 1. Temi di lettura (v2.0.0 — sicuri per il refresh del Colorsoft)

### Il vincolo, misurato sul dispositivo
Test sul Kindle Colorsoft dell'utente (KOReader v2026.07.1 e nightly, `10-revisione-qa.md`): con la pagina **bianca** il refresh completo arriva ogni ~6 pagine; con **qualsiasi** sfondo colorato, anche la seppia più pallida, lo schermo **lampeggia a ogni cambio pagina**, qualunque modalità di aggiornamento KOReader chieda (GLR16, GLRC16; GL16 non confermato). Quindi:

1. la pagina del libro usa **solo grigi neutri** (r = g = b): bianco, grigi, nero;
2. la **Seppia** è **pagina bianca + luce frontale calda**, come sui Kindle Amazon;
3. niente pixel colorati nella pagina: link nel colore del testo, segnalibro a nastro grigio scuro.

| ID | Nome | Pagina | Testo | Note |
|---|---|---|---|---|
| original | Originale | #FFFFFF | #1C1C1C | |
| **sepia** | **Seppia (luce calda)** | **#FFFFFF** | **#1C1C1C** | **predefinito**; il calore viene dalla luce frontale (livelli sotto) |
| quiet | Quiete | #EBEBEB | #2E2E2E | grigio neutro; meno abbagliante del bianco |
| gray | Grigio | #D6D6D6 | #222222 | grigio neutro più scuro |
| focus | Focus | #FFFFFF | #000000 | massimo contrasto |
| bold | Grassetto | #FFFFFF | #000000 | + peso font 0,5 |
| night | Notte | #1C1C1C | #E6E6E6 | modalità notte HW (pagina inviata #E3E3E3/#191919) |
| black | Nero | #000000 | #FFFFFF | modalità notte HW |

Temi della 1.x che coloravano la pagina (Seppia E-Ink, Carta, Calmo, Calmo notte) vengono convertiti automaticamente: → Seppia (luce calda) / Notte.

### Seppia a luce calda
Calore della luce frontale (scala KOReader 0-100, `powerd:setWarmth`) per livello: **1** = 35 · **2** = 50 · **3 = 65 (predefinito)** · **4** = 80 · **5** = 95. «Calore −/+» nel pannello «Aa» cambia solo la luce (nessun nuovo impaginamento). Scegliendo la Seppia il calore che avevi viene salvato e **rimesso** quando passi a un altro tema; per gli altri temi colore della pagina e calore restano indipendenti. Disattivabile: Tema di lettura > Calore della Seppia > «La Seppia regola la luce calda».

### Intestazione e piè di pagina
In alto, centrato: **titolo del libro · capitolo** (Inter 14, #333), nascosto sulla prima pagina del capitolo. In basso: "N pagine alla fine del capitolo · X di Y" (Inter 14, #333), sfondo uguale alla pagina.

## 2. Evidenziazioni

| Nome | Slot KOReader | Apple (fedele, tenue) | E-Ink Colorsoft (predefinito) |
|---|---|---|---|
| Giallo | yellow | #FFE36E | #FFCC00 (v1.5.0: #FFE135 era quasi invisibile) |
| Verde | green | #A8E6A1 | #6FD86A |
| Blu | blue | #A8D1FF | #5AAEFF |
| Rosa | red | #FFB3CF | #FF77AA |
| Viola | purple | #D6BBFB | #B784FF |

Arancione, oliva, ciano e grigio restano quelli di KOReader. La sottolineatura Apple corrisponde allo stile nativo "Sottolineato".

## 3. Colori dell'interfaccia (accenti)
Accento Apple Books: arancio **#FF9500** (notte #FF9F0A), usato *solo* per l'avanzamento e la scheda attiva della barra in basso.

**Punto aperto (08/12/2026):** il codice della 4.x usa un altro arancio, `UI.ACCENT = "#E8590C"` (`librimela/ui.lua`), che è anche `tokens().colors.highlight` della UI API e il colore dei grafici (`W.CHART_COLOR`). Quale valore adottare non è deciso: si sceglie con la palette unica (vedi `docs/development/DECISIONS.md`, decisioni dell'08/12/2026: accento solo sul Colorsoft). Testo primario #1C1C1C, secondario #8E8E93 (in E-Ink: grigio scuro KOReader), separatori #D1D1D6/#E5E5EA, superfici #F2F2F7.

## 4. Tipografia di sistema
- Testo libro: Literata 22 (profilo Classico), interlinea 115 %, rientro 1,2 em, paragrafi senza spazio, giustificato e sillabato.
- Titoli capitolo: centrati, peso 600, h1 1,6 em, h2 1,3 em, 2,2 em sopra, 1,4 em sotto.
- Intestazione: Inter 14, #333, nel margine superiore ("Titolo · Capitolo"); se il margine superiore del libro è sotto 35 viene portato a 35 una sola volta per libro; se poi l'utente lo abbassa resta il suo valore (sotto lo spazio necessario l'intestazione non si disegna).
- Barra di stato: Inter 14, #333, centrata, sfondo uguale alla pagina, contenitore alto 30 con margine inferiore 10.
- Didascalie: 0,85 em corsivo centrato.

## 5. Spaziature e forme
Griglia base 4 px non scalati (KOReader moltiplica per ≈ 1,875 a 300 dpi): 4 · 9 · 19 (`Size.padding` small/default/large). Raggio pannello 2× `Size.radius.window`; raggio campioni tema 10; raggio copertine 6. Bordi: filo sottile (non selezionato), doppio spesso (selezionato). Margini pagina (unità KOReader): laterali Compatto 20, **Classico 40**, Arioso 55; sopra 35-50 (spazio per l'intestazione), sotto 15-25.

## 6. Componenti
| Componente | Implementazione | Note E-Ink |
|---|---|---|
| Pannello "Aa" (scheda inferiore) | `librimela/panel.lua`: `BottomContainer` + `FrameContainer` arrotondato | refresh `ui` all'apertura |
| Campione tema | rettangolo arrotondato con "Aa" nei colori del tema, nome sotto, bordo spesso se attivo | colori pre-invertiti in modalità notte |
| Righe di pulsanti | `ButtonTable` nativa | stile coerente con KOReader |
| Barra di stato | testo unico centrato, nessuna barra di progresso, nessuna icona | aggiornata solo al cambio pagina |
| Copertine | filo grigio chiaro, nessuna ombra; a colori con «Correzione colori» (4.10.28) | la patch delle copertine arrotondate è stata tolta nella 4.10.27 (D89) |
| Segnalibro | nastro grigio scuro #3A3A3A con coda a V (disegno originale `icons/ribbon.svg`) | neutro: nessun lampo sul Colorsoft |
| Icone | quelle di KOReader o disegnate per LibriMela, tratto 2 px; nessun asset Apple | |

Le foto di riferimento si fanno nell'emulatore, mai dai mockup HTML.

Mockup: `docs/archivio/mockup/mockup.html` (3.x) e `docs/development/mockup/LibriMela_mockup_Colorsoft.png` (4.x).

## 7. LibriMela 4 — componenti condivisi (D4.2)

Tutte le schermate 4.0, la tendina del lettore e il pannello rapido usano gli stessi pezzi
(`librimela/ui.lua` e `librimela/sheet.lua`), così forme, grigi e misure coincidono.

| Pezzo | Dove | Note |
|---|---|---|
| `UI.COLOR` | ovunque | inchiostro `#000000`, testo secondario `#555555`, vetro `#EFEFEF`, bordo `#BDBDBD`, righe `#E2E2E2` |
| `UI.round` | pulsanti tondi | `selected` = bianco (scelto fra opzioni); `active` = nero con icona bianca (interruttore acceso) |
| `UI.labelledButton` / `UI.buttonRow` | tendina, menu inferiore, pannello rapido | pulsante tondo con etichetta grigia sotto; righe a celle uguali |
| `UI.slider` | luce e calore | tocco sulla barra, − e +, trascinamento (si applica dove il dito si alza) |
| `UI.segmented` | Libreria, fogli | capsula grigia, scelta in bianco |
| `UI.switch`, `UI.row`, `UI.group` | impostazioni | come iOS |
| `Sheet` | filtri della Libreria, pannello rapido | foglio dal basso: maniglia, titolo, «Fine», tocco fuori o Indietro per chiudere; si ricostruisce dopo ogni scelta |

**Notte.** Non c'è una seconda tavolozza: la modalità notte di KOReader inverte tutto lo
schermo e le icone di LibriMela (`original_in_nightmode = false`) si invertono con il resto,
quindi i grigi neutri restano leggibili in entrambi i modi (verificato nell'emulatore,
screenshot 121). Le icone degli interruttori attivi hanno una variante bianca
(`icons/lm-wifi-on.svg`, `lm-sun-on.svg`, `lm-moon-on.svg`): invertire un'icona con
`ImageWidget.invert` invertirebbe anche il suo riquadro (provato: quadrato bianco).

**Luce e calore.** Servizi unici in `standalone/quick.lua` (`lightRange`/`setLight`,
`warmthRange`/`setWarmth`) per pannello rapido e tendina: la luce sulla scala del dispositivo,
il calore sui **livelli nativi** (`fl_warmth_max`, sul Colorsoft 0–24) convertiti con
`toNativeWarmth`/`fromNativeWarmth` come fa KOReader.
