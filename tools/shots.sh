#!/usr/bin/env bash
# Render every screen to PNGs:  tools/shots.sh [out_dir]   (default /tmp/sol-shots)
#   SHOT_LAND=1 tools/shots.sh dir   renders them with the phone held sideways
# Every device size at once (the list in game/tests/devices.json), with one
# contact sheet of the key screens per device in <dir>/sheets/:
#   tools/shots.sh --devices [dir] [--only phone,tablet] [--jobs N] [--dp-scale 1]
#   (default dir /tmp/sol-devices; --only takes groups or device names)
# Look at the ones you changed before committing a screen change.
set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
G="${G:-}"
for c in "$G" "$HOME/.cache/sol-godot/Godot_v4.4.1-stable_linux.x86_64" /tmp/claude-*/*/*/scratchpad/godot/Godot_v4.4.1-stable_linux.x86_64; do
	[ -n "$c" ] && [ -x "$c" ] && { G="$c"; break; }
done
[ -x "$G" ] || { echo "Run tools/check_all.sh once first (it fetches Godot)."; exit 2; }
if [ "${1:-}" = "--devices" ]; then
	shift
	OUT="/tmp/sol-devices"
	case "${1:-}" in ""|--*) ;; *) OUT="$1"; shift ;; esac
	exec python3 "$ROOT/tools/device_shots.py" "$G" "$OUT" "$@"
fi
OUT="${1:-/tmp/sol-shots}"
RES=390x844
[ "${SHOT_LAND:-}" = 1 ] && RES=844x390
rm -rf "$OUT"; mkdir -p "$OUT"
cd "$ROOT/game" && "$G" --headless --path . --import >/dev/null 2>&1; timeout 900 xvfb-run -a "$G" --path . --resolution "$RES" -s res://tests/screenshot.gd -- "$OUT" >"$OUT/run.log" 2>&1
echo "$(ls "$OUT"/*.png 2>/dev/null | wc -l) screens in $OUT"
