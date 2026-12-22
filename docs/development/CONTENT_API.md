# Content Provider API di LibriMela (versione 1, MINOR 6)

Permette a un altro plugin (oggi Tascabile) di mostrare i suoi contenuti nella Home,
nella Libreria e in Cerca di LibriMela, **una voce per contenuto** (per esempio una
serie con centinaia di capitoli), senza documenti finti sul disco e senza che LibriMela
sappia nulla di quel plugin.

Il contratto è nato uguale a quello dell'estensione dei contenuti esterni della Library di
SimpleUI (API 1, `features/library/sui_external_content`). Oggi conta solo per la storia:
LibriMela non convive più con SimpleUI (D89, 4.10.23-4.10.28) e Tascabile dalla 0.37.0 si
registra solo presso LibriMela. Il formato non è cambiato, ma con SimpleUI non si prova più.

L'aspetto della finestra del fornitore dentro LibriMela (barre, stile, menu) è un'altra API:
`UI_API.md` (UI Integration API, D4.5).

Codice: `librimela/content/registry.lua`. Test: `tools/test_standalone.lua`
(sezioni «Content Provider API»).

## Come trovarla

LibriMela carica il registro quando viene caricato il suo plugin, quindi prima
dell'`init` di Tascabile (i plugin partono in ordine di percorso). Il fornitore lo cerca
solo tra i moduli già caricati: nessun `require`, nessuna dipendenza.

```lua
local reg = package.loaded["librimela/content/registry"]
if type(reg) == "table" and reg.API_VERSION == 1 then
    reg.register(provider)   -- true | nil, errore
end
```

Senza LibriMela (o con una versione senza registro) non succede niente.

## Fornitore

| Campo | Tipo | Obbligatorio | Uso in LibriMela |
|---|---|---|---|
| `id` | parola (lettere, cifre, `_`, `-`) | sì | chiave del fornitore; una seconda registrazione con lo stesso id sostituisce la prima |
| `label` | stringa | no | titolo del menu delle azioni («One Piece · Tascabile») |
| `items(opts)` | `→ { voce, … }` | sì | elenco delle voci; **solo memoria o file locali, mai rete**; tenuto in cache finché il fornitore chiama `changed(id)`. Dalla MINOR 4 (LibriMela 4.11.1) `opts = { new_badge = true }`: LibriMela mostra da sé `new_count` («1 nuovo», «3 nuovi»), quindi la `caption` non deve ripeterlo. Un fornitore che non legge `opts` funziona come prima |
| `open(key, ctx)` | funzione | sì | tocco su una voce; `ctx = { origin = "home" \| "library" }`; la finestra del fornitore si apre **sopra** la schermata di LibriMela, che resta sotto per il ritorno |
| `actions(key, ctx)` | `→ { { text, callback }, … }` | no | **ignorato dalla 4.10.25** (D89): le azioni si dichiarano con `item_actions` e `run` (MINOR 1) |
| `owns(path)` | `→ bool` | no | un file locale che appartiene a una voce (capitolo scaricato, file temporaneo): escluso da Libreria, Continua a leggere, Recenti, Da leggere, Aggiunti |
| `menu()` | `→ { { text, callback }, … }` | no | non usato da LibriMela 4.0.0-alpha.5 (riservato) |
| `search_online(query)` | funzione | no | riga «Cerca nelle fonti di …» nel dialogo Cerca; chiamata solo su richiesta, mai mentre si scrive |
| `search_label` | stringa con `%1` | no | testo di quella riga; prima della digitazione `«%1»` viene tolto |
| `cover_dir` | percorso | no | (4.10.30) cartella dei file di copertina del fornitore; senza, `<cartella delle impostazioni di KOReader>/<id>` (dove li tiene Tascabile). Un `cover_file` fuori da questa cartella, relativo o con parti `.` o `..` viene ignorato; un file oltre 4 MB non viene decodificato |
| `describe(path)` | `→ { series, chapter, source, cover_file }` | no | (alpha.10) cosa è un file del fornitore, per la tendina del lettore: titolo = serie, poi capitolo e fonte; campi non stringa scartati; **mai una percentuale** (LibriMela mostra solo l'avanzamento del file = capitolo). Solo dati locali. Dalla 4.15.0 lo usano anche la barra dei comandi nel lettore («Capitolo 181 · One Piece») e la Cronologia: il tocco lungo su un file del fornitore apre il foglio della voce con `title` uguale a `series` e `source` uguale a `source` (nessuna o più di una: il foglio di un libro, come prima) |

## Voce

| Campo | Tipo | Uso |
|---|---|---|
| `key` | stringa | identità stabile dentro il fornitore (obbligatoria; voci senza `key` o `title` sono scartate) |
| `title` | stringa | titolo (obbligatorio), ordinamento per titolo, ricerca |
| `kind` | `"book"` \| `"manga"` \| `"comic"` | filtro: manga e comic sono «Fumetti» |
| `caption` | stringa | riga sotto il titolo («Cap. 181 · 10%»). **LibriMela non calcola mai una percentuale per una voce**: la decide il fornitore |
| `authors` | stringa | scheda di Continua a leggere, ricerca |
| `cover_file` | percorso | copertina (solo file locale già presente, dentro `cover_dir`); senza, copertina disegnata dal titolo |
| `recent_time` | secondi | Continua a leggere, Recenti, ordine «Recenti» |
| `added_time` | secondi | scaffale «Aggiunti», ordine «Aggiunti» |
| `updated_time` | secondi | ordine «Aggiornati» (MINOR 2, LibriMela 4.10.10): ultimi contenuti nuovi; senza, vale la data di aggiunta |
| `unread` | bool | stato: `true` = «Da leggere», altrimenti «In lettura» (il contratto non ha «Terminato») |
| `search_text` | stringa | parole in più per la ricerca (titoli alternativi, fonte) |
| `offline` | bool | filtro «Solo offline» della Libreria; indicatore nella riga dell'elenco |
| `source` | stringa | (D4.10, facoltativo) nome della fonte: filtro «Fonte», gruppo per serie e didascalia quando due voci hanno lo stesso titolo; senza, la voce non ha fonte |
| `new_count` | numero | (D4.10, facoltativo) capitoli nuovi: «N nuovi» nella riga e nella card, filtro «Con capitoli nuovi»; 0 o assente = nessuna indicazione |

Nota storica: `describe` (D30, alpha.10), `source` e `new_count` (D66, D4.10) sono entrati quando
`MINOR` non esisteva ancora, senza alzare la versione. Un fornitore non può quindi riconoscerli da
`MINOR`: sono facoltativi, e un LibriMela che non li conosce li ignora. La versione resta quella
indicata qui.

`cover_dir` (4.10.30) è entrato apposta senza alzare la `MINOR`. La `MINOR` serve a un fornitore
per sapere se può contare su qualcosa del registro: una funzione nuova, o un campo che cambia cosa
mostra LibriMela e che il fornitore deve sapere se viene letto (come `updated_time` per
l'ordinamento, MINOR 2). `cover_dir` è il contrario: lo dichiara il fornitore e serve solo a
LibriMela, per scartare i `cover_file` fuori da quella cartella. Un LibriMela che non lo conosce
lo ignora e un fornitore non ha niente da fare in modo diverso: senza `cover_dir` vale
`<cartella delle impostazioni>/<id>`, che è dove Tascabile tiene già le copertine. Alzare la
`MINOR` non darebbe al fornitore nessuna informazione utile. La regola, dalla 4.10.30: la
`MINOR` sale per funzioni nuove del registro e per campi delle voci che il fornitore deve poter
riconoscere; non sale per campi facoltativi del fornitore che servono solo ai controlli di
LibriMela.

## Versione 1.1 (LibriMela 4.3.0)

Solo aggiunte, con un'eccezione: dalla 4.10.25 le righe 1.0 di `actions()` non si mostrano più
(D89); un fornitore 1.0 si registra e apre le sue voci, il menu offre solo «Apri». Un fornitore 1.1 funziona anche con
LibriMela 4.2, che ignora i campi nuovi. Per sapere se ci sono:
`(reg.MINOR or 0) >= 1`.

### Campi nuovi del fornitore (tutti facoltativi)

| Campo | Firma | Uso |
|---|---|---|
| `capabilities` | lista `{ "favorite", … }`, insieme `{ favorite = true }` o funzione che restituisce uno dei due | cosa sa fare il fornitore; `reg.capabilities(p)` aggiunge sempre `open` e, con `actions()`, `menu` |
| `item_actions(key, ctx)` | `→ { azione, … }` | azioni di **una** voce, per il menu ⋯ e la pressione lunga; vale solo insieme a `run` |
| `run(key, id, ctx, done)` | vedi sotto | esegue un'azione dichiarata |

Azione dichiarata: `{ id, text?, icon?, enabled?, destructive?, confirm? }`.
- `id` è una delle azioni standard o un id proprio. Un id proprio richiede `text`.
- `enabled = false` nasconde l'azione.
- `confirm` può essere `true` oppure `{ title?, text?, ok_label? }`: prima di eseguire LibriMela chiede conferma.
- Le azioni distruttive chiedono sempre conferma.
- I doppioni e le voci non valide vengono scartati.

| id standard | Testo di LibriMela | Icona | Note |
|---|---|---|---|
| `resume` | Riprendi | page | |
| `open` | Apri | page | senza `run` usa `open(key, ctx)` |
| `mark_read` / `mark_unread` | Segna come letto / da leggere | check / page | |
| `abandon` | Metti in pausa | sleep | |
| `favorite` / `unfavorite` | Aggiungi ai / Togli dai preferiti | bookmark / bookmark-on | |
| `collections` | Raccolte… | collections | |
| `library_add` | Aggiungi alla libreria | library | |
| `library_remove` | Togli dalla libreria | library | distruttiva per difetto: chiede conferma, sempre in fondo. Se tiene progressi e capitoli e non cancella file, il fornitore la dichiara `destructive = false` e LibriMela non chiede nulla (chiede conferma solo chi cancella file) |
| `download` / `offline` | Scarica… / Rendi disponibile offline | download | |
| `metadata` / `info` | Modifica i dati… / Informazioni | text / more | |

Ordine nel menu: quello della tabella; gli id propri vengono dopo, le azioni distruttive in
fondo.

**`run(key, id, ctx, done)`**, con `ctx = { origin = "home" | "library" | "search" }`:
- **sincrono:** restituisce `{ ok, error?, message?, changed? }`;
- **asincrono:** restituisce `nil` e più tardi chiama `done(risultato)`, con lo stesso
  risultato. LibriMela non aspetta: la schermata resta usabile;
- `done` vale una volta sola: vince il primo risultato;
- `ok` assente vale `true`, a meno che ci sia `error`;
- `changed = true` equivale a chiamare `reg.changed(id)`: Home e Libreria si ridisegnano una volta;
- dopo l'azione LibriMela mostra un messaggio breve con `error` (in caso di errore) o con
  `message` (se il fornitore lo dà). Un `error()` dentro `run` diventa `ok = false`, senza
  il prefisso `file.lua:N:`.

### Campi nuovi della voce (tutti facoltativi)

| Campo | Valori | Uso |
|---|---|---|
| `status` | `"unread"`, `"reading"`, `"finished"`, `"abandoned"` | stato di lettura: Da leggere, In lettura, Completata, Abbandonata (righe e filtro «Stato»). Vince su `unread` |
| `progress` | numero 0..1 | barra e percentuale nelle righe e nella scheda di Continua a leggere. **Lo decide il fornitore**: LibriMela non calcola mai una percentuale per una voce |
| `progress_label` | stringa breve | (MINOR 3, LibriMela 4.10.37, facoltativo) che cosa misura `progress`: LibriMela lo scrive prima della percentuale nella scheda di Continua a leggere («serie 17%»). Senza, un fumetto o un manga (`kind` `comic` o `manga`) scrive «serie», un libro nessun nome. Serve quando anche `caption` ha una percentuale (quella del capitolo, «Numero 2 · 12%»): così le due hanno un nome |
| `storage` | `"saved"`, `"downloaded"`, `"cache"`, `"imported"`, `"online"` | provenienza: In libreria, Scaricato, In cache, Importato, Solo online. Vince su `offline`. Dalla 4.10.6: «Solo offline» conta `downloaded`, `imported` e `cache` (non `saved`, che è una serie in libreria **senza** file, né `online`); il filtro «Scaricati» conta solo `downloaded` e `imported`, cioè le serie del Download Manager del fornitore |
| `favorite` | bool | in `bookInfo` (`favorite`); dalla 4.10.6 la voce compare nel filtro «Preferiti» della Libreria insieme ai Preferiti di KOReader |
| `collections` | lista di stringhe | (MINOR 5, LibriMela 4.15.0, facoltativo) i nomi delle raccolte **del fornitore** in cui sta la voce (in Tascabile: «⋯ › Raccolte…»). Il filtro «Raccolta» della Libreria, Libreria › Raccolte e Altro › Raccolte elencano anche questi nomi accanto alle raccolte di KOReader; scelto un nome, passano le voci che lo hanno nella lista (e i libri della raccolta di KOReader con lo stesso nome, se c'è). Valori sbagliati (non una tabella, nomi non stringa o vuoti) si ignorano senza errori; il nome `favorites` è riservato ai Preferiti (per quelli resta `favorite`). Aggiungere o togliere una voce da una raccolta resta un'azione del fornitore (`collections` di `item_actions`): LibriMela legge soltanto |
| `status_label` | stringa | (MINOR 6, LibriMela 4.17.0, facoltativo) la parola del fornitore per lo stato di lettura, mostrata al posto di quella di LibriMela: `"In pausa"` di Tascabile e AniList, che in `status` è `"abandoned"` come «Abbandonata» |

ID stabile tra fornitori: `reg.uid(p, key)` → `"<id>:<key>"`. Il `key` resta l'identità
dentro il fornitore e non deve cambiare tra un avvio e l'altro. La stessa serie da due fonti
sono due voci (in Tascabile il `key` è `provider:source:id`): LibriMela non le fonde (D68).

Compatibilità: `unread = true` vale `status = "unread"`; `offline = true/false` vale
`storage = "downloaded"/"online"`.

### Funzioni nuove del registro

| Funzione | Descrizione |
|---|---|
| `MINOR` | `6` (2 dalla 4.10.10: `updated_time`; 3 dalla 4.10.37: `progress_label`; 4 dalla 4.11.1: `items(opts)` con `new_badge`; 5 dalla 4.15.0: `collections` delle voci; 6 dalla 4.17.0: `status_label`) |
| `ACTION_INFO`, `ACTION_ORDER`, `STATUSES`, `STORAGE`, `STORAGE_LABEL` | tabelle delle azioni standard, degli stati e delle provenienze |
| `capabilities(p)` | insieme delle capacità |
| `itemActions(p, key, origin)` | azioni normalizzate di una voce (mai vuoto: «Apri») |
| `run(p, key, azione, origin, done)` | esegue un'azione, protetta |
| `itemStatus(it)`, `storage(it)`, `isOffline(it)`, `onDevice(it)`, `progress(it)`, `uid(p, key)`, `errorText(err)` | normalizzazione dei campi (`onDevice`: capitoli scaricati o importati, non solo in cache) |
| `itemCollections(it)`, `inItemCollection(it, nome)` | (MINOR 5) i nomi di `collections` di una voce, solo stringhe non vuote e una volta sola; se un nome è tra quelli |

Prova: plugin `tools/audit/lmcontent.koplugin`, da copiare solo nel profilo di prova
dell'emulatore. Aggiunge tre serie «Prova …» con tutte le azioni, compresa una che fallisce
e uno scaricamento asincrono.

## API del registro

| Funzione | Descrizione |
|---|---|
| `API_VERSION` | `1` |
| `register(p)` | `true`, oppure `nil, errore` (id, `items`, `open` mancanti o campi non funzione) |
| `unregister(id)` | toglie il fornitore |
| `changed(id?)` | le voci sono cambiate (download, lettura, libreria): svuota la cache; le schermate aperte si ridisegnano una volta |
| `hasProviders()`, `providers()`, `get(id)`, `items(id)`, `allItems()`, `owner(path)`, `owns(path)`, `describe(path)`, `onChange(fn)`, `onlineSearches(q)` | uso interno di LibriMela e test |

`keepLibrary(widget)` è stata tolta nella 4.10.28 (D89): serviva solo con SimpleUI e Tascabile
non l'ha mai chiamata.

Ogni chiamata al fornitore è protetta: un errore in `items`, `open`, `owns`, `describe`,
`item_actions` o `run` finisce nel registro di KOReader e la voce o l'azione semplicemente non
compare. `actions()` della 1.0 non si chiama più dalla 4.10.25 (D89).

## Percorsi interni

Nelle liste una voce ha il percorso `librimela-ext://<id>/<key codificata>`. Non esiste
sul disco e non viene mai scritto: serve solo a mescolare voci e file negli stessi
elenchi (ordinamenti, filtri, ricerca, ritorno dalla lettura).

## Senza fornitore

Decide solo `owns` del fornitore `tascabile`. Fino alla 4.10.24 un Tascabile che non si
registrava (versioni fino alla 0.11.1) faceva escludere dagli scaffali i file della sua
cartella di download (D14); dalla 4.10.25 quel ripiego non c'è più (D89). Se un Tascabile
0.36 o successivo non riesce a registrarsi, i suoi file compaiono negli scaffali come
file normali.

## Tascabile

Ramo `main` di Tascabile, `tascabile/ui/librimela_library.lua` (fino alla 0.36 `simpleui_library.lua`): dalla 0.37.0 si registra solo
presso LibriMela (prima anche presso SimpleUI, con lo stesso fornitore). `owns` riconosce anche i file
temporanei della lettura online (`cache/online`). Dalla 0.28.0 esporta `updated_time`
(`entry.updated_at`), le azioni `mark_read`, `mark_unread` e `x_delete` (dal commit 69c9d5b di Tascabile solo
`x_delete` chiede conferma), `source`
(«File locali» per i file importati) e `describe(path)` con gli stessi file di
`owns(path, { device = true })`.

Compatibilità: LibriMela 4.10.10 funziona con un Tascabile che non esporta `updated_time`
(ordina per data di aggiunta) o che non dichiara le azioni 1.1 (resta «Apri»). Un Tascabile
recente funziona con LibriMela più vecchie: i campi in più vengono ignorati.
