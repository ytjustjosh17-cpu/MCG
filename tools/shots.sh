#!/usr/bin/env bash
# Render every screen to PNGs:  tools/shots.sh [out_dir]   (default /tmp/sol-shots)
#   SHOT_LAND=1 tools/shots.sh dir   renders them with the phone held sideways
#   SHOT_SCALE=2 tools/shots.sh dir  the same phone at twice the pixels (README)
# Every device size at once (the list in game/tests/devices.json), with one
# contact sheet of the key screens per device in <dir>/sheets/:
#   tools/shots.sh --devices [dir] [--only phone,tablet] [--jobs N] [--dp-scale 1]
#   (default dir /tmp/sol-devices; --only takes groups or device names; the
#   desktop group only when asked: --only desktop renders it with --desktop)
# The Windows build's layout at 1440x900 and 1920x1080, with contact sheets:
#   tools/shots.sh --desktop [dir] [--jobs N]   (default dir /tmp/sol-desktop)
# Look at the ones you changed before committing a screen change.
set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
G="${G:-}"
for c in "$G" "$HOME/.cache/sol-godot/Godot_v4.4.1-stable_linux.x86_64" /tmp/claude-*/*/*/scratchpad/godot/Godot_v4.4.1-stable_linux.x86_64; do
	[ -n "$c" ] && [ -x "$c" ] && { G="$c"; break; }
done
[ -x "$G" ] || { echo "Run tools/check_all.sh once first (it fetches Godot)."; exit 2; }
if [ "${1:-}" = "--desktop" ]; then
	shift
	OUT="/tmp/sol-desktop"
	case "${1:-}" in ""|--*) ;; *) OUT="$1"; shift ;; esac
	exec python3 "$ROOT/tools/device_shots.py" "$G" "$OUT" --only desk-1440,desk-1920 "$@"
fi
if [ "${1:-}" = "--devices" ]; then
	shift
	OUT="/tmp/sol-devices"
	case "${1:-}" in ""|--*) ;; *) OUT="$1"; shift ;; esac
	exec python3 "$ROOT/tools/device_shots.py" "$G" "$OUT" "$@"
fi
OUT="${1:-/tmp/sol-shots}"
K="${SHOT_SCALE:-1}"
W=390; H=844
[ "${SHOT_LAND:-}" = 1 ] && { W=844; H=390; }
RES="$(python3 -c "print(f'{round($W*$K)}x{round($H*$K)}')")"
# One game unit is Kit.UNIT_DP (1.055) dp, so k pixels per unit is k/1.055 px per dp.
DPS="$(python3 -c "print($K/1.055)")"
rm -rf "$OUT"; mkdir -p "$OUT"
cd "$ROOT/game" && "$G" --headless --path . --import >/dev/null 2>&1; timeout 900 xvfb-run -a "$G" --path . --resolution "$RES" -s res://tests/screenshot.gd -- "$OUT" "--dp-scale=$DPS" >"$OUT/run.log" 2>&1
echo "$(ls "$OUT"/*.png 2>/dev/null | wc -l) screens in $OUT"
