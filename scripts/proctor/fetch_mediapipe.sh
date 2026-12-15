#!/usr/bin/env bash
# The exam hall's face detector files (PROCTOR_PLAN C1): MediaPipe Face Landmarker, pinned and checked by sha256,
# written into web/proctor/mp/<version>/ (gitignored) so `flutter build web` copies them to build/web/proctor/mp/.
# Run before every web build; it does nothing when the files already match.
#   scripts/proctor/fetch_mediapipe.sh
# Only what web/proctor/nb_face.js loads: the IIFE bundle (loaded with a <script> tag, so the .mjs MIME type never
# matters), the non-module wasm loader + binary, the float16 model, and the package's Apache-2.0 licence text.
set -euo pipefail
VER=1.4.0
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
OUT="$ROOT/web/proctor/mp/$VER"
MODEL_URL=https://storage.googleapis.com/mediapipe-models/face_landmarker/face_landmarker/float16/1/face_landmarker.task

SUMS="245ac2d460ffe5aacc2d84fcb86a615bda69f98fb30eda9e69c14b108dc04da6  vision_bundle.js
6923fb81cd329cc178bf6431810b075a5318ed82d4727ed0c14b99b4657159bb  wasm/vision_wasm_internal.js
f576c8eb51efd419e700b13c5802cfb9df1d150e1ada442a73eb1194bb2683e3  wasm/vision_wasm_internal.wasm
64184e229b263107bc2b804c6625db1341ff2bb731874b0bcc2fe6544e0bc9ff  face_landmarker.task
8707eef0533987efc5b155d64761eeb6e20793f50b9bd1a68dad1cf4719d0ed8  LICENSE"

sha() {
  if command -v sha256sum > /dev/null 2>&1; then sha256sum "$1" | cut -d' ' -f1; else shasum -a 256 "$1" | cut -d' ' -f1; fi
}

all_match() {
  local sum file
  while read -r sum file; do
    [ -f "$1/$file" ] || return 1
    [ "$(sha "$1/$file")" = "$sum" ] || return 1
  done <<< "$SUMS"
}

if all_match "$OUT"; then
  echo "mediapipe $VER: up to date in web/proctor/mp/$VER"
  exit 0
fi

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
curl -sSfL --retry 3 -o "$TMP/tv.tgz" "https://registry.npmjs.org/@mediapipe/tasks-vision/-/tasks-vision-$VER.tgz"
tar xzf "$TMP/tv.tgz" -C "$TMP"
mkdir -p "$TMP/out/wasm"
cp "$TMP/package/vision_bundle.js" "$TMP/package/LICENSE" "$TMP/out/"
cp "$TMP/package/wasm/vision_wasm_internal.js" "$TMP/package/wasm/vision_wasm_internal.wasm" "$TMP/out/wasm/"
curl -sSfL --retry 3 -o "$TMP/out/face_landmarker.task" "$MODEL_URL"
all_match "$TMP/out" || { echo "!! mediapipe $VER: a downloaded file does not match its pinned sha256" >&2; exit 1; }

rm -rf "$OUT"
mkdir -p "$(dirname "$OUT")"
cp -R "$TMP/out" "$OUT"
echo "mediapipe $VER: fetched into web/proctor/mp/$VER"
