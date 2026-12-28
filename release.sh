#!/usr/bin/env bash
# Rilascia una nuova versione di VixSrc Stream (JellyVixStream) su questa repo.
#
# Uso:  ./release.sh <versione> "<changelog>" [--no-push]
#   es: ./release.sh 0.3.1.0 "Fix proxy HLS e ticket di riproduzione"
#
# Cosa fa:
#   1. Aumenta la versione in JellyVixStream.csproj e meta.json (sorgenti del plugin)
#   2. Compila (dotnet build -c Release)
#   3. Crea lo zip appiattito (meta.json + JellyVixStream.dll alla radice, come gli zip ufficiali)
#   4. Aggiorna manifest.json (nuova versione in cima, checksum MD5, timestamp, URL)
#   5. git commit (e push se il remote 'origin' esiste e non passi --no-push)
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PLUGIN_DIR="$REPO_DIR/../JellyVixStream"   # cartella sorgenti del plugin
REPO_BASE_URL="https://articgamer04.github.io/jellyfin-vixsrc-repo"
ZIP_NAME="JellyVixStream"

NEW_VERSION="${1:?Uso: ./release.sh <versione> <changelog> [--no-push]}"
CHANGELOG="${2:?Manca il changelog (mettilo tra apici)}"
PUSH=1
[[ "${3:-}" == "--no-push" ]] && PUSH=0

# Trova un Python disponibile
PYTHON=""
for c in python3 python py; do
  if command -v "$c" >/dev/null 2>&1; then PYTHON="$c"; break; fi
done
[[ -n "$PYTHON" ]] || { echo "Python non trovato nel PATH"; exit 1; }

# 1. Bump versione nei sorgenti del plugin
"$PYTHON" - "$PLUGIN_DIR" "$NEW_VERSION" "$CHANGELOG" <<'PY'
import json, re, sys, datetime
plugin_dir, new_ver, changelog = sys.argv[1], sys.argv[2], sys.argv[3]
csproj = f"{plugin_dir}/JellyVixStream.csproj"
s = open(csproj, encoding="utf-8").read()
s2 = re.sub(r"<Version>[^<]+</Version>", f"<Version>{new_ver}</Version>", s, count=1)
assert s2 != s, "Tag <Version> non trovato nel csproj"
open(csproj, "w", encoding="utf-8").write(s2)
meta_path = f"{plugin_dir}/meta.json"
meta = json.load(open(meta_path, encoding="utf-8"))
meta["version"] = new_ver
meta["changelog"] = changelog
meta["timestamp"] = datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
json.dump(meta, open(meta_path, "w", encoding="utf-8"), ensure_ascii=False, indent=2)
print(f"Versione bumpata a {new_ver}")
PY

# 2. Build
dotnet build "$PLUGIN_DIR/JellyVixStream.csproj" -c Release --nologo

# 3. Zip appiattito (meta.json e DLL alla radice)
STAGE="$(mktemp -d)"
cp "$PLUGIN_DIR/bin/Release/net10.0/JellyVixStream.dll" "$STAGE/"
cp "$PLUGIN_DIR/meta.json" "$STAGE/"
mkdir -p "$REPO_DIR/zips"
ZIP_PATH="$REPO_DIR/zips/${ZIP_NAME}_${NEW_VERSION}.zip"
rm -f "$ZIP_PATH"
"$PYTHON" - "$STAGE" "$ZIP_PATH" <<'PY'
import sys, zipfile, os
stage, out = sys.argv[1], sys.argv[2]
with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as z:
    for f in sorted(os.listdir(stage)):
        z.write(os.path.join(stage, f), f)
PY
rm -rf "$STAGE"
echo "Zip creato: $ZIP_PATH"

# 4. manifest.json: nuova versione in cima + URL corretti per tutte le versioni
CHECKSUM="$(md5sum "$ZIP_PATH" | cut -d' ' -f1)"
"$PYTHON" - "$REPO_DIR/manifest.json" "$REPO_BASE_URL" "$ZIP_NAME" "$NEW_VERSION" "$CHANGELOG" "$CHECKSUM" "$PLUGIN_DIR/meta.json" <<'PY'
import json, sys, datetime
manifest_path, base, zip_name, ver, changelog, checksum, meta_path = sys.argv[1:8]
meta = json.load(open(meta_path, encoding="utf-8"))
m = json.load(open(manifest_path, encoding="utf-8"))
entry = m[0]
entry["versions"] = [v for v in entry["versions"] if v.get("version") != ver]
entry["versions"].insert(0, {
    "version": ver,
    "changelog": changelog,
    "targetAbi": meta.get("targetAbi", "12.0.0.0"),
    "sourceUrl": f"{base}/zips/{zip_name}_{ver}.zip",
    "checksum": checksum,
    "timestamp": datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
})
for v in entry["versions"]:
    v["sourceUrl"] = f"{base}/zips/{zip_name}_{v['version']}.zip"
json.dump(m, open(manifest_path, "w", encoding="utf-8"), ensure_ascii=False, indent=2)
print("manifest.json aggiornato")
PY

# 5. Git: commit (e push se configurato)
cd "$REPO_DIR"
git add -A
git commit -m "Release v$NEW_VERSION" || echo "Nessuna modifica da committare"
if [[ $PUSH == 1 ]]; then
  if git remote get-url origin >/dev/null 2>&1; then
    git push || echo "Push fallito: configura il remote (git remote add origin <URL>) e riprova"
  else
    echo "Remote 'origin' non configurato: push saltato."
  fi
fi

echo
echo "==> Fatto: v$NEW_VERSION pronta sulla repo."
echo "==> Su Jellyfin: Dashboard -> Plugins -> Aggiornamenti -> Aggiorna (poi riavvia se richiesto)."