# Decisioni — LibriMela 4.0

| # | Data | Decisione | Motivo |
|---|---|---|---|
| D1 | 06/12/2026 | La Home è una finestra sopra il FileManager nativo, non un suo sostituto | FileManager sempre raggiungibile, niente patch del core, ritorno dal lettore con il flusso nativo (`ReaderUI:onHome`) |
| D2 | 06/12/2026 | Modalità predefinita `native` | aggiornando dalla 3.x non cambia nulla finché l'utente non sceglie la Home |
| D3 | 06/12/2026 | Unico hook: `onHome` sull'istanza del FileManager | reversibile, idempotente, muore con l'istanza; classi KOReader intatte |
| D4 | 06/12/2026 | Con SimpleUI caricato la Home autonoma non parte | nessun hook concorrente; avviso una volta |
| D5 | 06/12/2026 | Nessun database proprio: ReadHistory, BookInfoManager, DocSettings/BookList, statistics.sqlite3 in sola lettura | fonte autorevole = KOReader |
| D6 | 06/12/2026 | Copertine solo dalla cache del Cover Browser; mancanti → `extractInBackground` (sottoprocesso) | `extractBookInfo` nel processo principale altererebbe la cache di crengine |
| D7 | 06/12/2026 | Anello obiettivo disegnato da LibriMela (paintCircle + paintRect) | niente dipendenza da `infra/sui_aa_paint` di SimpleUI |
| D8 | 06/12/2026 | Obiettivo giornaliero predefinito 0 (solo minuti di oggi) | nessun valore inventato; l'utente lo sceglie |
| D9 | 06/12/2026 | Versione `4.0.0-alpha.1`; updater con ordine semver dei prerelease | l'alpha non viene «aggiornata» alla 3.4.x; la 4.0.0 stabile sarà proposta |
| D10 | 06/12/2026 | Nessun codice SimpleUI copiato | le API native bastano; attribuzioni non necessarie |
| D11 | 06/12/2026 | Skill esterne (Superpowers, Karpathy, Pocock, Caveman, UI/UX Pro Max) non installate | non presenti nell'ambiente; principi applicati a mano (TDD sui moduli puri, verifica prima della consegna, modifiche chirurgiche); installarle richiede la revisione degli script remoti |
| D12 | 06/12/2026 | Home: un solo scaffale con tre viste (Recenti · Da leggere · Aggiunti) invece di più scaffali impilati | a 1272×1696, sotto «Continua a leggere» c'è posto per una sola riga di copertine leggibili; niente scorrimento su E-Ink |
| D13 | 06/12/2026 | «Da leggere» = mai aperto (status `new` e assente dalla cronologia), i più recenti per data del file | dato reale di KOReader; nessuna lista TBR inventata |
| D14 | 06/12/2026 | Provvisorio: i capitoli di Tascabile sono riconosciuti dalla sua cartella di download (`fm.tascabile._shared.ctx:download_dir()`, in sola lettura, protetto da pcall) | evita che i CBZ dei capitoli riempiano gli scaffali; sarà sostituito da `owns` della Content Provider API (C1/C2) |
| D15 | 06/12/2026 | Content Provider API = stesso contratto dell'estensione SimpleUI (API 1), registro in `package.loaded["librimela/content/registry"]` | un fornitore per due ospiti; nessuna dipendenza in nessuna direzione; Tascabile lo trova senza `require` |
| D16 | 06/12/2026 | Voci dei fornitori come percorsi `librimela-ext://` nelle stesse liste dei file | ordinamenti, filtri, ricerca e ritorno funzionano senza casi speciali; niente documenti finti su disco |
| D17 | 06/12/2026 | Tascabile: `owns` riconosce anche `cache/online` (ramo `feature/librimela-content` di Tascabile) | i capitoli letti online entrano nella cronologia di KOReader con nomi a codice; sono file temporanei di Tascabile, mai documenti dell'utente |
| D18 | 06/12/2026 | Statistiche solo da statistics.sqlite3 di KOReader, in sola lettura; aggregazione per giorno locale in SQL, calcoli (settimana, giorni di fila, calendario) in una funzione pura testata | un'unica fonte già scritta dal plugin Statistiche; nessun dato duplicato o inventato; i calcoli si provano senza KOReader |
| D19 | 06/12/2026 | «Lettura» è una schermata a sé (non una scheda della barra), aperta dall'intestazione della Home e da Altro; nella barra resta attiva «Home» | la barra resta a 5 schede come Apple Books; le statistiche sono un approfondimento della Home |
| D20 | 06/12/2026 | Push automatico a fine sessione dei due rami di lavoro (decisione dell'utente) | mai `main`, tag, release o pull request senza autorizzazione esplicita |
| D21 | 06/12/2026 | Pannello rapido come ButtonDialog nativo con etichette aggiornate sul posto (`getButtonById` + `setText`), azioni con le stesse chiamate dei menu di KOReader | nessun widget nuovo da mantenere; comportamento identico a KOReader (salvataggio della luce alla ripresa, notte, Wi-Fi interattivo) |
| D22 | 06/12/2026 | Il pannello si apre dalla barra di stato (ora/batteria), non da uno swipe dall'alto | uno swipe in alto può già essere un gesto di KOReader; il tocco è scopribile e non entra in conflitto |
| D23 | 06/12/2026 | Obiettivi come Apple Books: minuti al giorno + libri all'anno (niente obiettivo settimanale) | due obiettivi chiari; la settimana è già nelle barre dei 7 giorni |
| D24 | 06/12/2026 | Libri finiti = libri della cronologia con `summary.status = "complete"` e `summary.modified` dell'anno (sidecar in sola lettura, max 2000) | è la data che KOReader scrive quando cambia lo stato; nessun dato nuovo da salvare |
| D25 | 06/12/2026 | «Continua a leggere» esclude i libri terminati (restano in Recenti) | un libro finito non va «continuato»; nessun libro sparisce dalla Home |
| D26 | 06/12/2026 | Le versioni con «-» (alpha) sono pubblicate come **prerelease** GitHub dal workflow di release (tag `vX.Y.Z-alpha.N` dal ramo di lavoro, senza merge su `main`) | scaricabili per la prova sul Kindle; non diventano «latest», quindi l'aggiornamento in-app delle 3.x non le propone |
