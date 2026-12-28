# JellyVixStream — repository plugin per Jellyfin

Questa repo ospita i pacchetti di distribuzione del plugin **VixSrc Stream** per Jellyfin 12.
Jellyfin la usa come *repository plugin*: si aggiunge l'URL del `manifest.json` e da lì il
plugin si installa e si aggiorna direttamente dall'interfaccia di Jellyfin.

Struttura:

```
manifest.json                  <- il manifest del repository (lo aggiungi a Jellyfin)
zips/JellyVixStream_<ver>.zip  <- pacchetti (meta.json + DLL alla radice, come gli zip ufficiali)
release.sh                     <- script di rilascio (bump + build + zip + manifest + push)
```

## URL del manifest

```
https://articgamer04.github.io/jellyfin-vixsrc-repo/manifest.json
```

`REPO_BASE_URL` in `release.sh` e i `sourceUrl` nel manifest sono già impostati su
quest'URL; a ogni release lo script riscrive comunque gli URL di tutte le versioni.

## Prima installazione (una sola volta)

1. **Elimina la vecchia installazione manuale** `/config/data/plugins/JellyVixStream`
   dal volume di Jellyfin: era la causa del crash all'avvio
   (`UnauthorizedAccessException` su `meta.json`, permessi non scrivibili).
2. Dashboard → **Plugins** → **Repositories** → aggiungi l'URL del `manifest.json`.
3. Dashboard → Plugins → **Catalogo** → "VixSrc Stream" → **Installa** → riavvia Jellyfin.
4. Configura il plugin (Dashboard → Plugins → VixSrc Stream): URL VixSrc e chiave TMDB.

## Rilasciare una nuova versione

```bash
./release.sh 0.3.1.0 "Descrizione delle modifiche"
```

Lo script:

1. aumenta la versione in `JellyVixStream.csproj` e `meta.json` (sorgenti);
2. compila con `dotnet build -c Release`;
3. crea `zips/JellyVixStream_<versione>.zip` appiattito (meta.json + DLL alla radice);
4. aggiorna `manifest.json`: nuova versione in cima con changelog, checksum MD5,
   timestamp e URL corretti;
5. fa commit (e push se il remote `origin` è configurato; usa `--no-push` per saltarlo).

Poi su Jellyfin: Dashboard → Plugins → **Aggiornamenti** → **Aggiorna** (riavvio se richiesto).

## Note

- La versione deve **sempre aumentare**: Jellyfin propone l'aggiornamento solo se la
  versione nella repo è più alta di quella installata.
- `targetAbi` attuale: `12.0.0.0` (Jellyfin 12.x). Se cambi majors di Jellyfin,
  ricompila i pacchetti Jellyfin.* correspondenti e aggiorna `targetAbi`.
- Gli zip **devono** avere `meta.json` e la DLL alla radice (non in sottocartelle):
  è la struttura degli zip ufficiali Jellyfin e lo script la garantisce.
- Il campo `checksum` nel manifest è l'MD5 dello zip: Jellyfin lo usa per verificare
  il download; lo script lo calcola in automatico.