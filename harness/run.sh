#!/bin/sh
# Run KOReader's desktop build headlessly with arenareadings.koplugin in a sandbox.
# Usage: run.sh <KOReader.app | unpacked Linux folder> <sandbox-dir> <plan.lua> <out-dir>
# The sandbox is a folder holding home/ (KOReader's KO_HOME) and a file named
# .arena-sandbox. Device: ARENA_DEVICE=<name from devices.tsv> (default libra-colour).
set -eu
APP="$1"; SANDBOX="$2"; PLAN="$3"; OUT="$4"
HERE="$(cd "$(dirname "$0")" && pwd)"
PLUGIN="$HERE/../arenareadings.koplugin"
DEVICE="${ARENA_DEVICE:-libra-colour}"
ROW="$(awk -v d="$DEVICE" '$1 == d { print $2, $3, $4, $5 }' "$HERE/devices.tsv")"
[ -n "$ROW" ] || { echo "unknown device: $DEVICE" >&2; exit 1; }
set -- $ROW
W="$1"; H="$2"; DPI="$3"; COLOR="$4"
mkdir -p "$OUT"
abs() { (cd "$(dirname "$1")" && printf '%s/%s' "$(pwd)" "$(basename "$1")"); }
APP="$(abs "$APP")"; SANDBOX="$(abs "$SANDBOX")"; PLAN="$(abs "$PLAN")"; OUT="$(abs "$OUT")"
[ -f "$SANDBOX/.arena-sandbox" ] || { echo "not a sandbox (no .arena-sandbox): $SANDBOX" >&2; exit 1; }
rsync -a --delete --exclude '._*' "$PLUGIN/" "$SANDBOX/home/plugins/arenareadings.koplugin/"
mkdir -p "$SANDBOX/home/patches"
cp "$HERE/2-arena-harness.lua" "$SANDBOX/home/patches/"
if [ -d "$APP/Contents/koreader" ]; then
    cd "$APP/Contents/koreader"; BIN="$APP/Contents/MacOS/koreader"
else
    cd "$APP/lib/koreader"; BIN="./reader.lua"
fi
KO_HOME="$SANDBOX/home" SDL_VIDEO_DRIVER=offscreen LC_ALL="${LC_ALL:-en_US.UTF-8}" \
EMULATE_READER_W="$W" EMULATE_READER_H="$H" EMULATE_READER_DPI="$DPI" \
WOODLAND_COLOR="$COLOR" WOODLAND_PLAN="$PLAN" WOODLAND_OUT="$OUT" \
"$BIN" > "$OUT/koreader.log" 2>&1 || true
grep -E "arenareadings|woodland-|ERROR|WARN|traceback|stack" "$OUT/koreader.log" | grep -v -E "crengine font|deprecated|hotkeys" | tail -80
