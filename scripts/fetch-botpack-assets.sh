#!/usr/bin/env bash
set -euo pipefail

# Fetches the 9 stock UT99 GOTY asset packages that OldUnreal's Botpack.u imports
# during `ucc make`, using HTTP byte-range requests against OldUnreal's official
# UT_GOTY_CD1.ISO mirrors (~5.9 MB total instead of downloading the full 620 MB ISO).
# Every file is verified against its expected SHA-256 checksum.

DEST_DIR="${1:-.ut-cache/botpack-assets}"

MIRRORS=(
  "https://files.oldunreal.net/UT_GOTY_CD1.ISO"
  "https://files2.oldunreal.net/UT_GOTY_CD1.ISO"
  "https://archive.org/download/ut-goty/UT_GOTY_CD1.iso"
)

# Format: relative_path|start_byte|end_byte|sha256
# Offsets correspond to OldUnreal's official UT_GOTY_CD1.ISO
# (ISO SHA-256: e184984ca88f001c5ddd52035d76cd64e266e26c74975161b5ed72366c74704f).
ASSETS=(
  "Sounds/Announcer.uax|131893248|133310174|62f66e0a594362e1037ebabdf3969aefbf094bd99d8a50bd77ea2cae4599dc58"
  "Sounds/BossVoice.uax|136364032|137223701|f89f692a6124fdd84aab3938b4e2dd363c40318ae5a9a0d6612bb8e3977e89f5"
  "Sounds/Female1Voice.uax|150716416|151534846|4940ebe2fedef45f5cd09bfec2daad2a3a875ab17787ed566116e582b84acbb1"
  "Sounds/Female2Voice.uax|153899008|154673939|05a9f328efa49b69328f4cd1c92e0f5a80e67010513f83363c054bc35e2d5d90"
  "Sounds/LadderSounds.uax|155258880|155506220|3b8ec7fc7f6572665470b6a8331e2bf5c867068365251cd86ed942544126b84f"
  "Sounds/Male1Voice.uax|157810688|158573542|11b79e4b376ee10f2f4dc01234f2cd8d1134fe7f0678614da7285631f044647b"
  "Sounds/Male2Voice.uax|161120256|161821386|969a85ff0d653983353e190ea7a8cd16abfb5425f45f281bea6cc27e888ac1f6"
  "Textures/LadrArrow.utx|510298112|510344544|3f225d7205d6003cf05658f13f33c26527b408b5b81d9fe4d4dd81d0703ff522"
  "Textures/LadrStatic.utx|510345216|510609240|e5cea3096461ab7c811f1b4322032f902967d259c290a8ba8547ed9c13b09432"
)

verify_sha256() {
  local file="$1"
  local expected="$2"
  local actual
  actual="$(sha256sum "$file" | awk '{print $1}')"
  [[ "$actual" == "$expected" ]]
}

mkdir -p "$DEST_DIR/Sounds" "$DEST_DIR/Textures"

for entry in "${ASSETS[@]}"; do
  IFS='|' read -r rel_path start_byte end_byte expected_sha <<< "$entry"
  target="${DEST_DIR}/${rel_path}"

  if [[ -f "$target" ]] && verify_sha256 "$target" "$expected_sha"; then
    echo "Cached: $rel_path"
    continue
  fi

  tmp="$(mktemp "${target}.XXXXXX")"
  fetched=0

  for mirror in "${MIRRORS[@]}"; do
    http_code="$(curl -sSL --retry 3 --retry-delay 2 \
      --range "${start_byte}-${end_byte}" \
      -w "%{http_code}" \
      -o "$tmp" \
      "$mirror" || true)"

    if [[ "$http_code" == "206" ]] && verify_sha256 "$tmp" "$expected_sha"; then
      mv "$tmp" "$target"
      echo "Fetched: $rel_path (from $mirror)"
      fetched=1
      break
    fi

    echo "Warning: $rel_path failed from $mirror (HTTP ${http_code:-err}), trying next mirror..." >&2
    rm -f "$tmp"
    tmp="$(mktemp "${target}.XXXXXX")"
  done

  rm -f "$tmp"
  if [[ "$fetched" -ne 1 ]]; then
    echo "Error: failed to fetch and verify $rel_path from all mirrors" >&2
    exit 1
  fi
done

echo "All 9 Botpack dependency assets are ready in $DEST_DIR."
