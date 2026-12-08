# Stato delle release

## Corrente: v4.10.10 (07/12/2026)

Riconciliazione finale con Tascabile: Libreria in orizzontale (Segnalazione 14), «Ordina e filtra» scorrevole, ordinamento «Aggiornati» (Content API MINOR 2). Workflow run `47934085199`: success.
Tag `v4.10.10` sul commit `3ad6aff` di `main`, release normale (non bozza, non prerelease), **Latest**.
URL: https://github.com/DarkDragonkz/LibriMela/releases/tag/v4.10.10

| Asset | Byte | SHA-256 |
|---|---|---|
| `LibriMela-v4.10.10.zip` | 5 800 119 | `7d643ed8a8dc2abe76f7b8a8f4c5ef85e37f53bb22782e431b6be9a1a0908bdf` |
| `librimela-update-v4.10.10.zip` | 298 968 | `40790a79cb74957781af90a5b4d2de7e0ad45f2910737a1e1db054733217dc8a` (uguale al `.sha256`, scaricato e verificato) |
| `LibriMela-v4.10.10.zip.sha256` | 89 | — |
| `librimela-update-v4.10.10.zip.sha256` | 96 | — |

Updater 4.10.9 → 4.10.10: **provato nell'emulatore** (profilo isolato): offerta con le note, SHA-256
verificato, riavvio, «Installata 4.10.10 · Aggiornato» (`ui-audit/d7/emu-D7-aggiorna-41010-1…3`).
Nei due ordini con Tascabile: (A) LibriMela 4.10.9 → 4.10.10, poi Tascabile 0.26.0 → 0.28.0 dal suo
updater; (B) prima Tascabile 0.26.0 → 0.28.0, poi LibriMela 4.10.9 → 4.10.10 (`emu-D7-aggiorna-41010-b1`, `-b2`).
Dopo entrambi: `statistics.sqlite3` identico, cambiate solo le impostazioni dei due plugin.
Kindle: non provato.

## Precedente: v4.10.9 (07/12/2026)

Correzioni della revisione indipendente (estrazione dell'aggiornamento, indirizzi, pulizia, Home SimpleUI, avvisi della Libreria, copia di sicurezza). Workflow run `47925860085`: success.
Tag `v4.10.9` sul commit `6cfdcf4` di `main`, release normale (non bozza, non prerelease), **Latest**.
URL: https://github.com/DarkDragonkz/LibriMela/releases/tag/v4.10.9

| Asset | Byte | SHA-256 |
|---|---|---|
| `LibriMela-v4.10.9.zip` | 5 798 659 | `a055af08d7efb7801ebbd17d0aa0ee4ceb714d12f836366794c212881fd7e623` |
| `librimela-update-v4.10.9.zip` | 297 896 | `09a4961c14903bdf4954dddc0b3fedd41bfd8f91136f66b2fd41390225586e42` (uguale al `.sha256`, scaricato e verificato) |
| `LibriMela-v4.10.9.zip.sha256` | 88 | — |
| `librimela-update-v4.10.9.zip.sha256` | 95 | — |

Updater 4.10.8 → 4.10.9: **provato nell'emulatore** (profilo isolato): offerta con le note, SHA-256
verificato, riavvio, «Installata 4.10.9 · Aggiornato» (`ui-audit/d7/emu-D7-aggiorna-4109-1…3`).
Kindle: non provato.

## Prima: v4.10.8 (07/12/2026)

limite della Libreria dichiarato, menu senza «alpha», font ricordati, documentazione della 4.x Workflow run `47919944519`: success.
Tag `v4.10.8` sul commit `8a765a6` di `main`, release normale (non bozza, non prerelease), **Latest**.
URL: https://github.com/DarkDragonkz/LibriMela/releases/tag/v4.10.8

| Asset | Byte | SHA-256 |
|---|---|---|
| `LibriMela-v4.10.8.zip` | 5 796 503 | `f8942286c386672e671284fab433383fd39b18f2e3b3226efb50d80ada76cfcd` |
| `librimela-update-v4.10.8.zip` | 295 739 | `45c6230a27413022436ac48e5ef93d13b781c77c6728fbfb1b4d285e5d076a97` (uguale al `.sha256`, scaricato e verificato) |
| `librimela-update-v4.10.8.zip.sha256` | 95 | — |
| `LibriMela-v4.10.8.zip.sha256` | 88 | — (uguale allo ZIP completo, scaricato e verificato) |

Build riproducibile: i due ZIP costruiti in locale (Windows) dallo stesso commit hanno gli stessi SHA-256 di quelli della CI (Linux).

Updater 4.10.7 → 4.10.8: **provato nell'emulatore** (profilo isolato): offerta con le note, SHA-256
verificato, riavvio, «Installata 4.10.8 · Aggiornato» (`ui-audit/d7/emu-D7-aggiorna-4108-1…3`).
Kindle: non provato.

## Prima: v4.10.7 (07/12/2026)

Interfaccia nativa senza hook, impostazioni e aggiornamenti più protetti. Release in due job (build senza permessi di scrittura, poi pubblicazione); anche lo ZIP completo ha il suo `.sha256`, verificato. Workflow run `47913885670`: success.
Tag `v4.10.7` sul commit `2fe6a93` di `main`, release normale (non bozza, non prerelease), **Latest**.
URL: https://github.com/DarkDragonkz/LibriMela/releases/tag/v4.10.7

| Asset | Byte | SHA-256 |
|---|---|---|
| `LibriMela-v4.10.7.zip` | 5 474 915 | `26c9fb18691c54cc87b75249e63b0047357348c1fe0c46e9c443f879234ba2d7` |
| `librimela-update-v4.10.7.zip` | 294 902 | `66cfa02328d99357e7c47d134945b3e0808b55ddfb578f3567d515935d6b4644` (uguale al `.sha256`, scaricato e verificato) |
| `librimela-update-v4.10.7.zip.sha256` | 95 | — |
| `LibriMela-v4.10.7.zip.sha256` | 88 | — (uguale allo ZIP completo, scaricato e verificato) |

Updater 4.10.6 → 4.10.7: **provato nell'emulatore** (profilo isolato): offerta con le note, SHA-256
verificato, riavvio, «Installata 4.10.7 · Aggiornato» (`ui-audit/d7/emu-D7-aggiorna-4107-1…3`).
Kindle: non provato.

## Prima: v4.10.6 (07/12/2026)

Orizzontale, filtro «Scaricati», updater più sicuro. Workflow run `47908622988`: success.
Tag `v4.10.6` sul commit `db630a3` di `main`, release normale (non bozza, non prerelease), **Latest**.
URL: https://github.com/DarkDragonkz/LibriMela/releases/tag/v4.10.6

| Asset | Byte | SHA-256 |
|---|---|---|
| `LibriMela-v4.10.6.zip` | 5 471 517 | `cc2912d3bbd6339679a9fa20a65b198773515f37c18807804fcd4c748ea2f02d` |
| `librimela-update-v4.10.6.zip` | 291 586 | `7dfaebcb2b70174531b7382d48ce6943cfb7b229dbc50ffa9d9f5e9d4d4284a6` (uguale al `.sha256`, scaricato e verificato) |
| `librimela-update-v4.10.6.zip.sha256` | 95 | — |

Updater 4.10.5 → 4.10.6: **provato nell'emulatore** (profilo isolato): offerta con le note, SHA-256
verificato, riavvio, «Installata 4.10.6 · Aggiornato» (`ui-audit/d7/emu-D7-aggiorna-4106-1…3`).
Kindle: non provato.

## Prima: v4.10.5 (07/12/2026)

Finestre native residue, menu in italiano, Terminati aggiornati subito. Workflow run `47895621040`: success.
Tag `v4.10.5` sul commit `b95015c` di `main`, release normale (non bozza, non prerelease), **Latest**.
URL: https://github.com/DarkDragonkz/LibriMela/releases/tag/v4.10.5

| Asset | Byte | SHA-256 |
|---|---|---|
| `LibriMela-v4.10.5.zip` | 5 469 089 | `8c9cd21753ef78f950addc648685964db4e64a20346a32372f109a5d1218af16` |
| `librimela-update-v4.10.5.zip` | 289 162 | `b7a856108d7d1291fc9d97ef6d7c5cfacc3b52bbd6accb4df28147408c9c1e83` (uguale al `.sha256`, scaricato e verificato) |
| `librimela-update-v4.10.5.zip.sha256` | 95 | — |

Updater 4.10.4 → 4.10.5: **provato nell'emulatore** (profilo isolato): offerta con le note, SHA-256
verificato, riavvio, «Installata 4.10.5 · Aggiornato» (`ui-audit/d7/emu-D7-aggiorna-4105-1…3`).
Kindle: non provato.

## Prima: v4.10.4 (07/12/2026)

Terminati riconosciuti dopo rinomina o spostamento. Workflow run `47889916716`: success.
Tag `v4.10.4` sul commit `2ab8e68` di `main`, release normale (non bozza, non prerelease), **Latest**.
URL: https://github.com/DarkDragonkz/LibriMela/releases/tag/v4.10.4

| Asset | Byte | SHA-256 |
|---|---|---|
| `LibriMela-v4.10.4.zip` | 5 466 117 | `3c85590a757b6ed105b7c460e4224f35b0d8e690b7fc0545400cc70b042621cd` |
| `librimela-update-v4.10.4.zip` | 286 188 | `53f099d1d84e800d24f00d9433e5d4b6c186b17f33e60ac661c13517acc2ed6f` (uguale al `.sha256`, scaricato e verificato) |
| `librimela-update-v4.10.4.zip.sha256` | 95 | — |

Updater 4.10.3 → 4.10.4: **provato nell'emulatore** (profilo isolato): offerta con le note, SHA-256
verificato, riavvio, «Installata 4.10.4 · Aggiornato» (`ui-audit/d7/emu-D7-aggiorna-4104-1…3`).
Kindle: non provato.

## Prima: v4.10.3 (07/12/2026)

Ricerca in Indice e annotazioni e stato del libro dalla Libreria (punti 4–5 della verifica indipendente), tabella di parità della Libreria. Workflow run `47888854618`: success.
Tag `v4.10.3` sul commit `3bd7c23` di `main`, release normale (non bozza, non prerelease), **Latest**.
URL: https://github.com/DarkDragonkz/LibriMela/releases/tag/v4.10.3

| Asset | Byte | SHA-256 |
|---|---|---|
| `LibriMela-v4.10.3.zip` | 5 465 548 | `512d944752d7afd155d10dc24cb8bc9119046e051696044978bed663f4fc8e0e` |
| `librimela-update-v4.10.3.zip` | 285 617 | `226c9e792f92aded175b715d309ec2c8adb42ae5aec806b27d330b2211bb76c6` (uguale al `.sha256`, scaricato e verificato) |
| `librimela-update-v4.10.3.zip.sha256` | 95 | — |

Updater 4.10.2 → 4.10.3: **provato nell'emulatore** (profilo isolato): offerta con le note, SHA-256
verificato, riavvio, «Installata 4.10.3 · Aggiornato» (`ui-audit/d7/emu-D7-aggiorna-4103-1…3`).
Kindle: non provato.

## Prima: v4.10.2 (07/12/2026)

Altro sempre sopra la barra, capitoli dei provider con il loro nome nella Cronologia, titoli e autori più leggibili nella Home (punti 1–3 della verifica indipendente). Workflow run `47886610700`: success.
Tag `v4.10.2` sul commit `745f7bc` di `main`, release normale (non bozza, non prerelease), **Latest**.
URL: https://github.com/DarkDragonkz/LibriMela/releases/tag/v4.10.2

| Asset | Byte | SHA-256 |
|---|---|---|
| `LibriMela-v4.10.2.zip` | 5 463 340 | `ea8d58ce254bf9ced15c589194bb3300b19fa8bfd87fcee423856631ea0e8742` |
| `librimela-update-v4.10.2.zip` | 283 409 | `3655605d2d61ab2ed6adac1df35e84d67f56e22bac9b8a410d983f61296a0338` (uguale al `.sha256`, scaricato e verificato) |
| `librimela-update-v4.10.2.zip.sha256` | 95 | — |

Updater 4.10.1 → 4.10.2: **provato nell'emulatore** (profilo isolato): offerta con le note, SHA-256
verificato, riavvio, «Installata 4.10.2 · Aggiornato» (`ui-audit/d7/emu-D7-aggiorna-4102-1…3`).
Kindle: non provato.

## Prima: v4.10.1 (07/12/2026)

Icona download (`lm-download.svg`) per Tascabile e per le azioni `download`/`offline`. Workflow run `47875679002`: success.
Tag `v4.10.1` sul commit `6514845` di `main` (dal 07/12/2026 si lavora solo su `main`), release normale (non bozza, non prerelease), **Latest**.
URL: https://github.com/DarkDragonkz/LibriMela/releases/tag/v4.10.1

| Asset | Byte | SHA-256 |
|---|---|---|
| `LibriMela-v4.10.1.zip` | 5 461 186 | `f2674e14627e42a44fa72144e15f62314d3adaa110cd7ff8836569dad8d615b1` |
| `librimela-update-v4.10.1.zip` | 281 254 | `42978cf04834ef9f455e4978d3224f821d14a5163899248a8f4058f713e2bd3e` (uguale al `.sha256`, scaricato e verificato) |
| `librimela-update-v4.10.1.zip.sha256` | 95 | — |

Updater 4.10.0 → 4.10.1: **provato nell'emulatore** (profilo isolato): offerta con le note, SHA-256
verificato, riavvio, «Installata 4.10.1 · Aggiornato», `icons/lm-download.svg` presente
nell'installazione (`ui-audit/d7/emu-D7-aggiorna-4101-1…3`). Kindle: non provato. Nessuna PR:
il tag è già su `main`.

## Prima: v4.10.0 (07/12/2026)

Richieste 7–12 di Tascabile E-Ink, UI API 1.5. Workflow run `47871970279`: success.
Tag `v4.10.0` sul commit `8e4c1b8`, release normale (non bozza, non prerelease), **Latest**.
URL: https://github.com/DarkDragonkz/LibriMela/releases/tag/v4.10.0

| Asset | Byte | SHA-256 |
|---|---|---|
| `LibriMela-v4.10.0.zip` | 5 460 729 | `6f8778e2ec55140bc470b7b4d1b3b35712d3e934f64f9081b9e12753d8e61aea` |
| `librimela-update-v4.10.0.zip` | 280 877 | `3d210b857e83161d24888713aae59d9d029d68e48f1aac21df4db78d26b30373` (uguale al `.sha256`, scaricato e verificato) |
| `librimela-update-v4.10.0.zip.sha256` | 95 | — |

Updater 4.9.2 → 4.10.0: **provato nell'emulatore** (profilo isolato): «4.10.0 è disponibile (hai la
4.9.2)» con le note, SHA-256 verificato, riavvio, «Installata 4.10.0 · Aggiornato»
(`ui-audit/d7/emu-D7-aggiorna-4100-1…3`). Kindle: non provato. `main` alla 4.10.0: PR #19 unita il
07/12/2026 (merge `7e889d0`).

## Prima: v4.9.2 (07/12/2026)

Fase E: autori ricordati per l'ordine per autore della Libreria. Workflow run `47866507600`: success.
Tag `v4.9.2` sul commit `255012c`, release normale (non bozza, non prerelease), **Latest**.
URL: https://github.com/DarkDragonkz/LibriMela/releases/tag/v4.9.2

| Asset | Byte | SHA-256 |
|---|---|---|
| `LibriMela-v4.9.2.zip` | 5 458 508 | `69ca6286c60e2be23a7ef9d442c1892f35ad44a03ed0f10fd3db293d9d3da955` |
| `librimela-update-v4.9.2.zip` | 279 067 | `51bbdb6f03977422431eabe0ac7eb24467f96683ec078c2b68aab230a779fdc4` (uguale al `.sha256`, scaricato e verificato) |
| `librimela-update-v4.9.2.zip.sha256` | 94 | — |

Updater 4.9.1 → 4.9.2: **provato nell'emulatore** (profilo isolato): offerta con le note,
SHA-256 verificato, riavvio, «Installata 4.9.2 · Aggiornato» (`ui-audit/d7/emu-D7-aggiorna-492-1…3`).
Kindle: non provato. `main` alla 4.9.2: PR #18 unita il 07/12/2026 (merge `e03a709`).

## Prima: v4.9.1 (07/12/2026)

LM-056-T2, LM-094, LM-106: voci di KOReader senza traduzione italiana completate. Workflow run `47865349782`: success.
Tag `v4.9.1` sul commit `d612571`, release normale (non bozza, non prerelease), **Latest**.
URL: https://github.com/DarkDragonkz/LibriMela/releases/tag/v4.9.1

| Asset | Byte | SHA-256 |
|---|---|---|
| `LibriMela-v4.9.1.zip` | 5 458 289 | `85171f384d13c1c35a6b40f89b529e4c1b3b34d6d30aafa7c1be55298f150e36` |
| `librimela-update-v4.9.1.zip` | 278 843 | `8bc22d6b40d0c96dc9f96973097acf23a2f3b92c036a702e5d0c5aef862d2044` (uguale al `.sha256`, scaricato e verificato) |
| `librimela-update-v4.9.1.zip.sha256` | 94 | — |

Updater 4.9.0 → 4.9.1: **provato nell'emulatore** (profilo isolato): offerta con le note,
SHA-256 verificato, riavvio, «Installata 4.9.1 · Aggiornato» (`ui-audit/d7/emu-D7-aggiorna-491-1…3`).
Kindle: non provato. `main` alla 4.9.1: PR #17 unita il 07/12/2026 (merge `ea60c82`).

## Prima: v4.9.0 (07/12/2026)

Fase E: librerie fino a 10000 libri, ordinamento senza ricalcoli, tempi nel log. Workflow run `47863232578`: success.
Tag `v4.9.0` sul commit `740ad74`, release normale (non bozza, non prerelease), **Latest**.
URL: https://github.com/DarkDragonkz/LibriMela/releases/tag/v4.9.0

| Asset | Byte | SHA-256 |
|---|---|---|
| `LibriMela-v4.9.0.zip` | 5 456 771 | `31a1169d72a6efe983acf6aaf432245f2aa3e8017a8da469ed84afee08ed9fa2` |
| `librimela-update-v4.9.0.zip` | 277 399 | `84623b05676086ba8906fabe712512e0e94ea95496f9bc922797be76f0c9d266` (uguale al `.sha256`, scaricato e verificato) |
| `librimela-update-v4.9.0.zip.sha256` | 94 | — |

Updater 4.8.2 → 4.9.0: **provato nell'emulatore** (profilo isolato): offerta con le note,
SHA-256 verificato, riavvio, «Installata 4.9.0 · Aggiornato» (`ui-audit/d7/emu-D7-aggiorna-490-1…3`).
Kindle: non provato. `main` alla 4.9.0: PR #16 unita il 07/12/2026 (merge `cafef33`).

## Prima: v4.8.2 (07/12/2026)

LM-129: titoli lunghi delle liste di KOReader su due righe. Workflow run `47859805994`: success.
Tag `v4.8.2` sul commit `ec70abd`, release normale (non bozza, non prerelease), **Latest**.
URL: https://github.com/DarkDragonkz/LibriMela/releases/tag/v4.8.2

| Asset | Byte | SHA-256 |
|---|---|---|
| `LibriMela-v4.8.2.zip` | 5 456 035 | `4adc1ea0dc17b2ee3cd4c63f6eca46137e41eebae9e9a8ce5ef1635f9ba601de` |
| `librimela-update-v4.8.2.zip` | 276 666 | `ee0ee7bd905a53f446320ff19299c1ffd4c97dbb213f3ffac8dda493d9725a36` (uguale al `.sha256`, scaricato e verificato) |
| `librimela-update-v4.8.2.zip.sha256` | 94 | — |

Updater 4.8.1 → 4.8.2: **provato nell'emulatore** (profilo isolato): offerta con le note,
SHA-256 verificato, riavvio, «Installata 4.8.2 · Aggiornato» (`ui-audit/d7/emu-D7-aggiorna-482-1…3`).
Kindle: non provato. `main` alla 4.8.2: PR #15 unita il 07/12/2026 (merge `1fc5ac3`).

## Prima: v4.8.1 (07/12/2026)

LM-111: colore spento o riacceso, ridisegno immediato e copertine in grigio. Workflow run `47858500134`: success.
Tag `v4.8.1` sul commit `b146084`, release normale (non bozza, non prerelease), **Latest**.
URL: https://github.com/DarkDragonkz/LibriMela/releases/tag/v4.8.1

| Asset | Byte | SHA-256 |
|---|---|---|
| `LibriMela-v4.8.1.zip` | 5 455 765 | `5a4fb4f9f7e774ea1bea412e4cf232cb43dd441b7b4a704c118dfec89b17547d` |
| `librimela-update-v4.8.1.zip` | 276 394 | `21b3da90721ab7cdf578f1fc6c8770ff7f83c0d5eb0f857c82e44799f58d7174` (uguale al `.sha256`, scaricato e verificato) |
| `librimela-update-v4.8.1.zip.sha256` | 94 | — |

Updater 4.8.0 → 4.8.1: **provato nell'emulatore** (profilo isolato): offerta con le note,
SHA-256 verificato, riavvio, «Installata 4.8.1 · Aggiornato» (`ui-audit/d7/emu-D7-aggiorna-481-1…3`).
Kindle: non provato. `main` alla 4.8.1: PR #14 unita il 07/12/2026 (merge `e43fb73`).

## Prima: v4.8.0 (07/12/2026)

Statistiche: schermate «Più letti» e «Finiti nel 2026» (LM-114/115), alias delle serie salvati (LM-116).
Workflow run `47856366871`: success.
Tag `v4.8.0` sul commit `348b16a`, release normale (non bozza, non prerelease), **Latest**.
URL: https://github.com/DarkDragonkz/LibriMela/releases/tag/v4.8.0

| Asset | Byte | SHA-256 |
|---|---|---|
| `LibriMela-v4.8.0.zip` | 5 454 982 | `e3c0d18e38f650530d007816d6e77900d502cc43a7cc1f5a5c48df2b9f13953a` |
| `librimela-update-v4.8.0.zip` | 275 612 | `6dddf99535c5aea5d09104a437fe41f24a469436abe699c282d8fda44b3ebb29` (uguale al `.sha256`, scaricato e verificato) |
| `librimela-update-v4.8.0.zip.sha256` | 94 | — |

Updater 4.7.1 → 4.8.0: **provato nell'emulatore** (profilo isolato): offerta con le note,
SHA-256 verificato, riavvio, «Installata 4.8.0 · Aggiornato» (`ui-audit/d7/emu-D7-aggiorna-480-1…3`).
Kindle: non provato. `main` alla 4.8.0: PR #13 unita il 07/12/2026 (merge `97815b1`).

## Prima: v4.7.1 (07/12/2026)

Correzioni dell'audit LM-064b, LM-026, LM-007a. Workflow run `47852747016`: success.
Tag `v4.7.1` sul commit `eb1de06`, release normale (non bozza, non prerelease), **Latest**.
URL: https://github.com/DarkDragonkz/LibriMela/releases/tag/v4.7.1

| Asset | Byte | SHA-256 |
|---|---|---|
| `LibriMela-v4.7.1.zip` | 5 447 148 | `8dc57f007c6eb2c8f3a19249615775fa27b1eebc781eb781c55c3e539fcc643c` |
| `librimela-update-v4.7.1.zip` | 267 939 | `81140214de7a9787a4dff18b1cc7273d78f08fc9c366ec9fbd8a550be16e2d22` (uguale al `.sha256`, scaricato e verificato) |
| `librimela-update-v4.7.1.zip.sha256` | 94 | — |

Updater 4.7.0 → 4.7.1: **provato nell'emulatore** (profilo isolato): offerta con le note,
SHA-256 verificato, riavvio, «Installata 4.7.1 · Aggiornato» (`ui-audit/d7/emu-D7-aggiorna-471-1…3`).
Kindle: non provato. `main` alla 4.7.1: PR #12 unita il 07/12/2026 (merge `2992a5b`).

## Prima: v4.7.0 (07/12/2026)

D7 M-2 — Indice e annotazioni secondo il mockup. Workflow run `47850420743`: success.
Tag `v4.7.0` sul commit `6796521`, release normale (non bozza, non prerelease), **Latest**.
URL: https://github.com/DarkDragonkz/LibriMela/releases/tag/v4.7.0

| Asset | Byte | SHA-256 |
|---|---|---|
| `LibriMela-v4.7.0.zip` | 5 446 133 | `08c0cb3db3419b0a99dd6473374b15426a8fcd25cdbd36e8388f208a4ed4193b` |
| `librimela-update-v4.7.0.zip` | 266 933 | `f6068e5eb2afcb55e85614468db8a5af85d34a24b61745ceb329707e541960f4` (uguale al `.sha256`, scaricato e verificato) |
| `librimela-update-v4.7.0.zip.sha256` | 94 | — |

Updater 4.6.0 → 4.7.0: **provato nell'emulatore** (profilo isolato): offerta con le note,
SHA-256 verificato, riavvio, «Installata 4.7.0 · Aggiornato», nessun errore nel log
(`ui-audit/d7/emu-D7-aggiorna-470-1…3`). Kindle: non provato. `main` alla 4.7.0: PR #11 unita il
07/12/2026 (merge `3326cf1`).

## Prima: v4.6.0 (07/12/2026)

D7 M-3 — Cronologia secondo il mockup. Workflow run `47845890001`: success.
Tag `v4.6.0` sul commit `0bbce15`, release normale (non bozza, non prerelease), **Latest**.
URL: https://github.com/DarkDragonkz/LibriMela/releases/tag/v4.6.0

| Asset | Byte | SHA-256 |
|---|---|---|
| `LibriMela-v4.6.0.zip` | 5 434 934 | `9b607ef1ff14cb192e51969b02fb9dabe736eba325ea7935d4329e91e2349cc4` |
| `librimela-update-v4.6.0.zip` | 255 890 | `7c6e6040092c08ac1570196cef6b73b1f85a30f940c75f728d6d451ed8609bba` (uguale al `.sha256`, scaricato e verificato) |
| `librimela-update-v4.6.0.zip.sha256` | 94 | — |

Updater 4.5.0 → 4.6.0: **provato nell'emulatore** (profilo isolato): offerta con le note,
SHA-256 verificato, riavvio, «Installata 4.6.0 · Aggiornato», nessun errore nel log
(`ui-audit/d7/emu-D7-aggiorna-460-1…3`). Kindle: non provato. `main` alla 4.6.0: PR #10 unita il
07/12/2026 (merge `3f817df`).

## Prima: v4.5.0 (07/12/2026)

D7 M-4 — tendina inferiore di lettura secondo il mockup. Workflow run `47842828077`: success.
Tag `v4.5.0` sul commit `b05c489`, release normale (non bozza, non prerelease), **Latest**.
URL: https://github.com/DarkDragonkz/LibriMela/releases/tag/v4.5.0

| Asset | Byte | SHA-256 |
|---|---|---|
| `LibriMela-v4.5.0.zip` | 5 428 519 | `66331e1448ad6aefd7c3f538cfd9d28e28982b62df7d2e7e90abc044357c3f75` |
| `librimela-update-v4.5.0.zip` | 249 644 | `8dd4c6ca30d45d216ecc97aa6a434badff66b1e58202aed82cfeb43f18fd9aac` (uguale al `.sha256`, scaricato e verificato) |
| `librimela-update-v4.5.0.zip.sha256` | 94 | — |

Updater 4.4.0 → 4.5.0: **provato nell'emulatore** (profilo isolato): offerta con le note,
SHA-256 verificato, riavvio, «Installata 4.5.0 · Aggiornato», nessun errore nel log
(`ui-audit/d7/emu-D7-aggiorna-450-3…5`). Kindle: non provato. `main` alla 4.5.0: PR #9 unita il
07/12/2026 (merge `acbae97`).

## Prima: v4.4.0 (07/12/2026)

D7a — Libreria e accento arancio secondo il mockup, notte con l'arancio. Workflow run
`47837619535`: success. Tag `v4.4.0` sul commit `ef65973`, release normale (non bozza, non
prerelease), **Latest**. URL: https://github.com/DarkDragonkz/LibriMela/releases/tag/v4.4.0

| Asset | Byte | SHA-256 |
|---|---|---|
| `LibriMela-v4.4.0.zip` | 5 425 971 | `8f879884492116edd9d0a8164cc03341ceefa780d8c5ba93da2d306a621c279f` |
| `librimela-update-v4.4.0.zip` | 247 090 | `d5b7dd94723c6f52abb24879fe0f3df13dc8fe6740a552db404fdd2a52e5c5de` (uguale al `.sha256`, scaricato e verificato; dentro `VERSION = "4.4.0"`) |
| `librimela-update-v4.4.0.zip.sha256` | 94 | — |

Updater 4.3.0 → 4.4.0: **provato nell'emulatore** (profilo isolato): offerta con le note,
SHA-256 verificato, riavvio, «Installata 4.4.0 · Aggiornato» (`ui-audit/d7/emu-D7-aggiorna-1…3`).
Kindle: non provato. `main` alla 4.4.0: PR #8 unita il 07/12/2026 (merge `e8afe08`).

## Precedente: v4.3.0 (07/12/2026)

D6.2 — Content API 1.1 (azioni dichiarate, stato, avanzamento e provenienza dal fornitore),
Libreria che si ridisegna dopo `changed()`, stati al singolare. Workflow run `47835049573`:
success. Tag annotato `v4.3.0` sul commit `1794039`, release normale (non bozza, non
prerelease), **Latest**. URL: https://github.com/DarkDragonkz/LibriMela/releases/tag/v4.3.0

| Asset | Byte | SHA-256 |
|---|---|---|
| `LibriMela-v4.3.0.zip` | 5 423 672 | `41108ad15e585cad4215a331123d9aaf98778ab13b7927489a49ee63754c5e3b` |
| `librimela-update-v4.3.0.zip` | 244 785 | `c0caaa3f8243c6947310a733f426333dfc10e18a9ca4b422d1140a5edd8419a0` (uguale al `.sha256`, scaricato e verificato) |
| `librimela-update-v4.3.0.zip.sha256` | 94 | — |

Updater 4.2.0 → 4.3.0: **provato nell'emulatore** (profilo isolato): offerta, SHA-256
verificato, riavvio, «Aggiornato», dati intatti (`ui-audit/d62/emu-D62-offerta-430`,
`-aggiornato-430`). Kindle: non provato. `main` alla 4.3.0: PR #7 unita il 07/12/2026 (merge `aeef6ea`).

## Precedente: v4.2.0 (07/12/2026)

D6.1 — correzioni funzionali prioritarie dall'audit visivo (tendina globale anche su
Tascabile, Altro uniforme, centro aggiornamenti, Cerca, ritorno dopo un libro aperto dal file
manager, Impostazioni di KOReader, foglio alimentazione); UI API MINOR 4. Workflow run
`47831898271`: success. Tag annotato `v4.2.0` sul commit `b654cb4`, release normale (non bozza, non
prerelease), **Latest**. URL: https://github.com/DarkDragonkz/LibriMela/releases/tag/v4.2.0

| Asset | Byte | SHA-256 |
|---|---|---|
| `LibriMela-v4.2.0.zip` | 5 419 866 | `1daca3c95815f6f7319de98c344edcadff4bab2193e33811a7ef174bdeef2e75` |
| `librimela-update-v4.2.0.zip` | 241 063 | `e26797f7c659c0366dcc6251d1e638326b6b1cf436a6b1764e197f33c7443c33` (uguale al `.sha256`, scaricato e verificato) |
| `librimela-update-v4.2.0.zip.sha256` | 94 | — |

Updater 4.1.2 → 4.2.0: **provato nell'emulatore** (profilo isolato): offerta con le note,
download, SHA-256 verificato, riavvio, «Installata 4.2.0 · Aggiornato»; Home, Libreria (19
titoli, filtro salvato), avanzamento e giorni di fila intatti (`ui-audit/d61/emu-D61-offerta-420`,
`emu-D61-aggiornato-420`). Kindle: non provato. `main` alla 4.2.0: PR #6 unita il 07/12/2026 (merge `e1086fa`).

## Precedente: v4.1.2 (07/12/2026)

Riga Tascabile in Altro › Aggiornamenti: KOReader avvolge i gestori dei plugin in una
`HandlerSandbox` (`Nav.callable`). Workflow run `47792307043`: success. Tag annotato `v4.1.2` sul
commit `ce761c0`, release normale, **Latest**.

| Asset | Byte | SHA-256 |
|---|---|---|
| `LibriMela-v4.1.2.zip` | 5 411 441 | `491a1c65d4e2bb1874e63cfd3c0f25947764bfd5a75078c8bd150abee7d8d832` |
| `librimela-update-v4.1.2.zip` | 232 803 | `c0e09daee7d5edd8f8d8cb4595ae088d46375f74eb8ff405e1a18424cdb4ada8` |
| `librimela-update-v4.1.2.zip.sha256` | 94 | — |

Updater 4.1.1 → 4.1.2: non provato. `main` alla 4.1.2: PR #5 unita il 07/12/2026 (merge `07750ad`).

## Precedente: v4.1.1 (07/12/2026)

Correzioni dalle prove sul Kindle (Home salvata al riavvio, tendina dall'alto fuori dal
libro, statistiche a colori, Altro › Aggiornamenti). Workflow `release.yml` run
`47790498056`: success.

| Voce | Valore |
|---|---|
| Tag | `v4.1.1`, annotato, sul commit `374a222` del ramo `feature/librimela-4-standalone` |
| Tipo | release normale, **Latest** (`gh release list`: «Latest») |
| URL | https://github.com/DarkDragonkz/LibriMela/releases/tag/v4.1.1 |

| Asset | Byte | SHA-256 |
|---|---|---|
| `LibriMela-v4.1.1.zip` | 5 411 306 | `d05ee4f7ee2d43936cdfde045a8e72df95ade46b25cc0c948296d23f825cf154` |
| `librimela-update-v4.1.1.zip` | 232 675 | `c82454227b6523a10f89267e783b3dc9825021d81234bc857f57304c3acece23` |
| `librimela-update-v4.1.1.zip.sha256` | 94 | — |

Prova dell'updater 4.1.0 → 4.1.1: **non eseguita** (né nell'emulatore né sul Kindle).
`main` alla 4.1.1: PR #4 unita il 07/12/2026 (merge `7ac358d`).

## Precedente: v4.1.0 (07/12/2026)

UI Integration API 1.3 (MINOR 3, solo aggiunte: `switch`, `progressBar`, `emptyState`,
`errorState`, `backButton`, righe con `subtitle`/`switch`, `roundButton{ count }`, `confirm`,
`alert`, `toast`, `input`) e finestre di KOReader aperte una per una nell'emulatore
(`UI_AUDIT.md`, K01–K11), con tre correzioni: ora della tendina che copriva la freccia di
pagina, elenco reti Wi-Fi e cornice della tastiera nei grigi di LibriMela. Numerazione:
4.1.0 perché aggiunge funzioni (API) senza togliere nulla. Pubblicata dopo i test, senza
chiedere conferma (autorizzazione dell'utente del 07/12/2026).

| Voce | Valore |
|---|---|
| Tag | `v4.1.0`, annotato, sul commit `b686768` del ramo `feature/librimela-4-standalone` |
| Tipo | release normale: `draft = false`, `prerelease = false`, **Latest** (`releases/latest` risponde `v4.1.0`) |
| Test prima del tag | 3.x 288/288, 4.0 690/690, sintassi 0 errori; CI `47785057289`: success |
| Workflow di release | run `47785081073`: success |
| URL | https://github.com/DarkDragonkz/LibriMela/releases/tag/v4.1.0 |

| File | Byte | SHA-256 |
|---|---|---|
| `LibriMela-v4.1.0.zip` | 5 406 902 | `40a280df40d4841d7c5e630d33dc1084d0c8dea95841a80f75e9d43c6d999cd3` |
| `librimela-update-v4.1.0.zip` | 228 346 | `904a2d0d7313e576cf89e01b48e4e1f7868cd2538650614f76b71fc37000e0f6` (uguale al `.sha256`) |
| `librimela-update-v4.1.0.zip.sha256` | 94 | — |

Asset scaricati dalla release e ricalcolati in locale; nessuno dei due ZIP contiene il
plugin di prova `tools/audit/lmprobe.koplugin`.

### Prova dell'aggiornamento 4.0.1 → 4.1.0 (emulatore, profilo isolato `lm-inst`)

| Passo | Esito | Foto |
|---|---|---|
| 1. Installata la 4.0.1 dalla sua release (ZIP SHA-256 `23a201a1…`, uguale a quello pubblicato) | `_meta.lua`: `4.0.1` | — |
| 2. Istantanea di 221 file di dati (`settings/`, `history.lua`, `data/`, cartelle `.sdr`) e controllo automatico dovuto (`last_update_check = 0`) | — | — |
| 3. Avvio | offerta «LibriMela 4.1.0 è disponibile (hai la 4.0.1)» con le note del CHANGELOG | A170 |
| 4. «Aggiorna» | «aggiornato alla versione 4.1.0 (SHA-256 verificato)» | A171 |
| 5. «Riavvia» | nuovo processo KOReader (09:58:51); Altro mostra «LibriMela 4.1.0»; `_meta.lua` e `main.lua` 4.1.0; nessuna cartella `librimela.koplugin.old` | A172 |
| 6. Codice nuovo in uso | tendina su due pagine con la freccia › visibile e l'ora accorciata | A173 |
| 7. Dati | 220 file su 221 identici; cambia solo `settings/librimela.lua` (data del controllo) | — |

Kindle reale: non aggiornato in questa sessione; l'aggiornamento è dell'utente (Altro ›
Aggiornamenti, o il controllo automatico).

`main` è ancora alla 4.0.0 (merge `b0bd7d5`): per questo il `RELEASE_STATUS.md` di `main`
indica la 4.0.0. Le release 4.0.1 e 4.1.0 vengono dal ramo di lavoro; portarle su `main`
richiede una PR, da fare solo su richiesta dell'utente.

## Precedente: v4.0.1 (07/12/2026)

Correzioni dalle prove dell'utente sul Kindle: Sospendi/Riavvia/Esci/Spegni sopra la Home
(`controls.lua`), icone − / + dei cursori con area larga (`ui.lua`), avvisi e conferme come su
iOS (`dialogs.lua`). Pubblicata su indicazione dell'utente («Si pubblica non hai bisogno della
mia approvazione»).

| Voce | Valore |
|---|---|
| Tag | `v4.0.1`, annotato, sul commit `34c38f4` del ramo `feature/librimela-4-standalone` |
| Tipo | release normale: `draft = false`, `prerelease = false`, **Latest** (`releases/latest` risponde `v4.0.1`) |
| Test prima del tag | 3.x 285/285, 4.0 664/664, sintassi 0 errori; workflow di release: success |
| URL | https://github.com/DarkDragonkz/LibriMela/releases/tag/v4.0.1 |

| File | Byte | SHA-256 |
|---|---|---|
| `LibriMela-v4.0.1.zip` | 5 402 609 | `23a201a1b0db41d11641db9c4ed85c202c6a3e009a3db7395c6abf8973a183e3` |
| `librimela-update-v4.0.1.zip` | 224 131 | `86d94417b87ea19c5c1cfd7a57260deb5f6b0ef95eabbe4f942975520c3d5a63` (uguale al `.sha256`) |
| `librimela-update-v4.0.1.zip.sha256` | 94 | — |

Prova dell'aggiornamento 4.0.0 → 4.0.1 (emulatore, profilo separato): installata la 4.0.0 dalla
sua release (ZIP `618e47af…`), offerta con le note della 4.0.1 (A140), «Aggiorna» → SHA-256
verificato (A141), «Riavvia» → la 4.0.1 parte (`_meta.lua`), nessuna cartella `.old`; l'avviso
di Spegni ha il nuovo aspetto (A142). Dati: 219 file su 220 identici (cambia solo la data del
controllo in `librimela.lua`). Kindle reale: ha la alpha.13, l'aggiornamento è dell'utente.

## v4.0.0 (07/12/2026)

Prima versione stabile della 4.0, chiesta dall'utente («Voglio che diventi la release v.4.0.0»).
Stesso codice della alpha.13: cambiano solo il numero di versione e la sezione `## 4.0.0` del
`CHANGELOG.md`, scritta per chi arriva dalla 3.4.2.

| Voce | Valore |
|---|---|
| Tag | `v4.0.0`, annotato, sul commit `46e7e94` del ramo `feature/librimela-4-standalone` |
| Tipo | release normale creata dal workflow (tag senza «-»): `draft = false`, `prerelease = false`, **Latest** (`releases/latest` risponde `v4.0.0`) |
| CI prima del tag | run `47726066081` (ci, `46e7e94`): success. In locale: test 3.x 282/282, 4.0 650/650, sintassi 0 errori |
| Workflow di release | run `47726069964`: success |
| URL | https://github.com/DarkDragonkz/LibriMela/releases/tag/v4.0.0 |

### Asset (scaricati dalla release e verificati)

| File | Byte | SHA-256 |
|---|---|---|
| `LibriMela-v4.0.0.zip` | 5 400 811 | `618e47af88a4b43a7497a6bb906f83f36745af911083d465fdd499492d8d6a7b` |
| `librimela-update-v4.0.0.zip` | 222 331 | `1cea0ff27c0957a6bf5065979021604dbb9c4bf4e717d50a80da66e8f82dc789` (uguale al `.sha256`) |
| `librimela-update-v4.0.0.zip.sha256` | 94 | — |

### Prova dell'aggiornamento dalla 3.4.2 (emulatore, profilo separato)

L'updater della 3.4.2 accetta solo tag `vX.Y.Z`: la 4.0.0 è la prima 4.x che gli utenti della
3.4.2 ricevono.

| Passo | Esito | Foto |
|---|---|---|
| 1. Installata la 3.4.2 dalla sua release, istantanea di 220 file di dati, `last_update_check = 0` | — | — |
| 2. Avvio | offerta «LibriMela 4.0.0 è disponibile (hai la 3.4.2)» con le note della 4.0.0 | `ui-audit/after/emu-A120-updater-342-offerta-400.png` |
| 3. «Aggiorna» | «aggiornato alla versione 4.0.0 (SHA-256 verificato)» | `ui-audit/after/emu-A121-updater-342-installata-400.png` |
| 4. «Riavvia» | KOReader riparte con la 4.0.0 (`_meta.lua`), nessuna cartella `.old` rimasta; Home con minuti di oggi, giorni di fila, avanzamento e raccolte di prima; nessuna nuova offerta | `ui-audit/after/emu-A122-updater-400-dopo-riavvio.png` |
| 5. Dati | 218 file su 220 identici; cambiati solo `bookinfo_cache.sqlite3` (copertine) e `librimela.lua` (data del controllo) | — |

Il profilo di prova aveva già `ui_mode = "standalone"` (da prove precedenti): un utente vero della
3.4.2 resta sull'interfaccia di prima finché non sceglie in «Home e interfaccia».
Kindle reale: la alpha.13 è installata via MTP (stesso codice); la 4.0.0 non è ancora stata
installata né provata sul Kindle.

## Precedente: v4.0.0-alpha.13 (07/12/2026)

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
