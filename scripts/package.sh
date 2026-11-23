#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
version=$(sed -n 's/.*"version": "\([^"]*\)".*/\1/p' kao/info.json)
mkdir -p dist
out="dist/kao-chatterino-${version}.zip"
rm -f "$out"
zip -qr -X "$out" kao -x 'kao/data/*'
shasum -a 256 "$out" | sed 's#dist/##' > "$out.sha256"
cat "$out.sha256"
