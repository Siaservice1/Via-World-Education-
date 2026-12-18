#!/usr/bin/env bash
# Découpe build/index.wasm s'il dépasse la limite Cloudflare (25 MiB par fichier).
set -euo pipefail
cd "$(dirname "$0")/../build"
LIMIT=$((24 * 1024 * 1024))
SIZE=$(stat -c %s index.wasm)
echo "index.wasm = $SIZE octets"
rm -f wasm-parts.json index.wasm.part*
if [ "$SIZE" -le "$LIMIT" ]; then
  echo "Taille OK, pas de découpage."
  exit 0
fi
split -b 20M -d -a 2 index.wasm index.wasm.part
rm index.wasm
PARTS=$(ls index.wasm.part* | sed 's/.*/"&"/' | paste -sd, -)
echo "{\"parts\":[${PARTS}]}" > wasm-parts.json
cat wasm-parts.json
