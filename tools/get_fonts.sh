#!/usr/bin/env bash
# Gets the Switzer and Tanker fonts from Fontshare into game/assets/fonts/ext
# (one step for every CI job, and handy in a fresh worktree):
#   tools/get_fonts.sh
# Switzer and Tanker use the ITF Free Font License, which allows embedding
# in an app but not sharing the files in a public repo (R5), so they are
# never in git. Each font file must match its pinned SHA-256: a changed
# download stops the build instead of going into the app. If Fontshare ever
# ships new versions on purpose, check them and update the pins here.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
EXT="$ROOT/game/assets/fonts/ext"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
PINS="3162f61dbb3106de5d5f2513b663307f7621105437977b0557b346c109705895  Switzer-Regular.ttf
502e77e8d167648953747da89dd18c1d8ac499f8cb263a023dd7eea4384a49a3  Switzer-Semibold.ttf
81970432221cc71b20aff87d2836b7111bbc8663270b457f050a5eb1c24a88ab  Tanker-Regular.ttf"

if ! command -v curl >/dev/null || ! command -v unzip >/dev/null; then
	apt-get update -qq && apt-get install -y -qq curl unzip
fi
mkdir -p "$EXT"
for f in switzer tanker; do
	for i in 1 2 3 4; do
		curl -fSL --retry 2 -A "Mozilla/5.0" -o "$TMP/$f.zip" \
			"https://api.fontshare.com/v2/fonts/download/$f" && unzip -tq "$TMP/$f.zip" && break
		echo "Try $i for $f failed"; sleep $((i * 5))
	done
done
unzip -j -o -q "$TMP/switzer.zip" '*/WEB/fonts/Switzer-Regular.ttf' '*/WEB/fonts/Switzer-Semibold.ttf' -d "$TMP"
unzip -j -o -q "$TMP/tanker.zip" '*/WEB/fonts/Tanker-Regular.ttf' -d "$TMP"
if ! (cd "$TMP" && echo "$PINS" | sha256sum -c -); then
	echo "::error::A Fontshare font is not the pinned file (see tools/get_fonts.sh)"; exit 1
fi
while read -r _ n; do
	cp "$TMP/$n" "$EXT/$n"
	cp "$TMP/$n" "$EXT/${n%.ttf}.bin"   # raw copy, packed as-is
done <<< "$PINS"
ls -la "$EXT"
