# Stato delle release

## Corrente: v4.0.0-alpha.13 (07/12/2026)

https://github.com/DarkDragonkz/LibriMela/releases/tag/v4.0.0-alpha.13

| Voce | Valore |
|---|---|
| Contenuto | D5, audit UI/UX (`UI_AUDIT.md`); note dal `CHANGELOG.md` |
| Tag | `v4.0.0-alpha.13`, annotato, sul commit `2ddabf3` del ramo `feature/librimela-4-standalone` |
| Tipo | release normale: `draft = false`, `prerelease = false`, **Latest** (verificato con `GET /repos/DarkDragonkz/LibriMela/releases/latest`) |
| Come | il workflow `release.yml` la crea come prerelease (il tag ha un «-»); poi `gh release edit --prerelease=false --latest`, come per la alpha.12 |
| Autorizzazione | brief dell'audit: «Autorizzo push, tag e pubblicazione delle Release pertinenti al repository LibriMela, purché siano stati superati i test necessari» |
| CI prima del tag | run `47723608478` (ci, commit `2ddabf3`): success |
| Workflow di release | run `47723664234`: success (sintassi, test 3.x e 4.0, versione = tag, build, note) |

### Asset

Scaricati dalla release in una cartella vuota e verificati con `sha256sum`:

| File | Byte | SHA-256 |
|---|---|---|
| `LibriMela-v4.0.0-alpha.13.zip` | 5 404 168 | `f9663a781abd1c2e89bdf9fdf5c3896cf934cbce8e3134ec1f7a77b78f9160c6` |
| `librimela-update-v4.0.0-alpha.13.zip` | 222 347 | `08ccfca2b5d9263f10f39110f451292e4422935866209530a81578cc8cc9d59a` |
| `librimela-update-v4.0.0-alpha.13.zip.sha256` | 103 | contiene lo SHA-256 dello ZIP di aggiornamento: **uguale** |

Contenuto controllato sulla build locale (stessa sorgente): nessuna cartella `.git`,
nessun file di impostazioni o cronologia, nessun indirizzo personale. L'unico indirizzo
email nel pacchetto completo è quello dell'autore del font Libre Baskerville nella sua
licenza (`OFL.txt`), obbligatoria.

### Prova dell'aggiornamento in-app (emulatore, profilo separato)

Istanza `SEP=1` (schermo :79, `~/koreader-dev/lm-inst`), avviata con `NOSYNC=1` per non
sovrascrivere il plugin installato. Il Kindle reale non è stato toccato.

| Passo | Esito | Foto |
|---|---|---|
| 1. Installata la alpha.12 dalla sua release (ZIP SHA-256 `9309b224…`, uguale a quello registrato) | `_meta.lua`: `4.0.0-alpha.12` | — |
| 2. Istantanea di 220 file di dati: `settings/`, `history.lua`, `data/`, cartelle `.sdr` dei libri | — | — |
| 3. Avvio con il controllo automatico dovuto (`last_update_check = 0`) | offerta «LibriMela 4.0.0-alpha.13 è disponibile (hai la 4.0.0-alpha.12)» con le note | `ui-audit/after/emu-A110-updater-offerta.png` |
| 4. «Aggiorna» | «aggiornato alla versione 4.0.0-alpha.13 (SHA-256 verificato)»; `_meta.lua`: `4.0.0-alpha.13`; nessuna cartella `.old` rimasta | `emu-A111-updater-installato.png` |
| 5. «Riavvia» | KOReader riparte con la alpha.13: Altro nuovo, «LibriMela 4.0.0-alpha.13» in fondo | `emu-A112-updater-dopo-riavvio.png` |
| 6. Dati dopo l'aggiornamento | 219 file su 220 identici; cambia solo `settings/librimela.lua` (data dell'ultimo controllo) | — |
| 7. Nuovo avvio con il controllo dovuto | il controllo parte (la data cambia) e **non** propone nulla; unica riga diversa in `librimela.lua`: `last_update_check` | `emu-A113-updater-nessuna-offerta.png` |

### Chi riceve l'aggiornamento

- Dalla 4.0.0-alpha.1 alla alpha.12: sì, dall'aggiornamento in-app.
- 3.4.2 e precedenti: no. Il loro updater accetta solo `vX.Y.Z` senza «-»: il controllo
  automatico tace, quello manuale dice «versione non valida». Va installata a mano (ZIP
  completo).
- Le alpha fino alla 12 confrontano le pre-release come stringhe: `alpha.13` dopo
  `alpha.12` funziona. Dalla alpha.13 il confronto è numerico (`alpha.12` dopo
  `alpha.9`), quindi va bene anche per le prossime.

## Precedenti

| Release | Data | Tipo |
|---|---|---|
| v4.0.0-alpha.12 | 06/12/2026 | normale, era «latest» |
| v4.0.0-alpha.11 | 06/12/2026 | prerelease |
| v4.0.0-alpha.10 | 06/12/2026 | prerelease |
| v3.4.2 | — | ultima stabile 3.x |

Nessuna release esistente è stata sovrascritta o cancellata.
