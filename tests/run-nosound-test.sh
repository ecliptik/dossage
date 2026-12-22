#!/usr/bin/env bash
#
# tests/run-nosound-test.sh [GAME-DIR] -- DOSSAGE must start, play and quit on
# a machine with no Sound Blaster and no BLASTER variable. 1.0.0 stopped at
# "Couldn't initialize SDL" there.
#
# Runs DOSBox-X headless (needs xvfb-run and xdotool), about 30 seconds.
# GAME-DIR holds DOSSAGE.EXE, CWSDPMI.EXE, graphics, music and settings
# (default build/stage).
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
GAME="${1:-$ROOT/build/stage}"
[[ -f "$GAME/DOSSAGE.EXE" ]] || { echo "nosound-test: no DOSSAGE.EXE in $GAME (make stage first)"; exit 2; }
OUT="$(mktemp -d)"
trap 'rm -rf "$OUT"' EXIT

mkdir "$OUT/C"
cp -r "$GAME" "$OUT/C/DOSSAGE"
sed -e 's/^sbtype.*/sbtype = none/; /^SET /d' "$ROOT/tools/dosbox-x.conf" > "$OUT/dosbox.conf"
printf '%s\r\n' '@ECHO OFF' 'SET BLASTER=' 'CD \DOSSAGE' 'DOSSAGE.EXE > C:\OUT.TXT' \
  'ECHO back > C:\BACK.TXT' > "$OUT/C/RUN.BAT"

cat > "$OUT/drive.sh" <<'D'
O=$1
dosbox-x -conf "$O/dosbox.conf" -c "MOUNT C \"$O/C\"" -c "C:" -c "CALL RUN.BAT" > "$O/dosbox.log" 2>&1 &
D=$!
sleep 14
xdotool windowfocus "$(xdotool search --name DOSBox | tail -1)"
if [[ ! -e "$O/C/BACK.TXT" ]]; then
  touch "$O/running"
  xdotool key space; sleep 3
  xdotool keydown Right; sleep 1; xdotool keyup Right
  xdotool keydown Escape; sleep 0.4; xdotool keyup Escape
  for _ in $(seq 20); do [[ -e "$O/C/BACK.TXT" ]] && break; sleep 0.5; done
fi
sleep 0.5
kill "$D"; wait "$D" 2>/dev/null
D
timeout 60 xvfb-run -a bash "$OUT/drive.sh" "$OUT"

bad=0
check() { if "${@:2}"; then echo "ok:   $1"; else echo "FAIL: $1"; bad=1; fi; }
said() { tr -d '\r' < "$OUT/C/OUT.TXT" 2>/dev/null | grep -q "$1"; }
check "still running after the start"  test -e "$OUT/running"
check "says that there is no sound"    said '^No sound:'
check "played some frames"             said '^Game time = '
check "quit back to DOS"               test -e "$OUT/C/BACK.TXT"
if [[ $bad -ne 0 ]]; then
  tr -d '\r' < "$OUT/C/OUT.TXT" 2>/dev/null | head -5
  echo "nosound-test: FAIL"
  exit 1
fi
echo "nosound-test: PASS"
