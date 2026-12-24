#!/usr/bin/env bash
#
# tests/run-memory-test.sh [GAME-DIR] -- DOSSAGE must keep its 15 frames a
# second whatever the program before left in memory. 1.0.1 ran at about 6
# when free memory was full of 0xAA bytes: with no TZ set, DJGPP's clock used
# a leftover word as the time zone (patches/passage/0052).
#
# Fills free memory with junk (tests/probes/fillmem.c), then plays about 15
# seconds; once for each of three fillings. Runs DOSBox-X headless (needs
# xvfb-run, xdotool and the DJGPP compiler), about two minutes. GAME-DIR as in
# run-nosound-test.sh. START=seconds to wait for the title on a busy machine.
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
GAME="${1:-$ROOT/build/stage}"
CC="${DJGPP_CC:-i586-pc-msdosdjgpp-gcc}"
[[ -f "$GAME/DOSSAGE.EXE" ]] || { echo "memory-test: no DOSSAGE.EXE in $GAME (make stage first)"; exit 2; }
command -v "$CC" > /dev/null || { echo "memory-test: no $CC in PATH"; exit 2; }
bad=0

for fill in 170 0 1; do
  OUT="$(mktemp -d)"
  mkdir "$OUT/C"
  cp -r "$GAME" "$OUT/C/DOSSAGE"
  rm -f "$OUT/C/DOSSAGE/RUNMANI.LOG"
  "$CC" -O2 -o "$OUT/C/DOSSAGE/FILLMEM.EXE" "$ROOT/tests/probes/fillmem.c" || exit 2
  sed -e '/^SET /d' "$ROOT/tools/dosbox-x.conf" > "$OUT/dosbox.conf"
  printf '%s\r\n' '@ECHO OFF' 'SET BLASTER=' 'CD \DOSSAGE' "FILLMEM.EXE $fill > C:\\FILL.TXT" \
    'DOSSAGE.EXE > C:\OUT.TXT' 'ECHO back > C:\BACK.TXT' > "$OUT/C/RUN.BAT"
  cat > "$OUT/drive.sh" <<'D'
O=$1
dosbox-x -conf "$O/dosbox.conf" -c "MOUNT C \"$O/C\"" -c "C:" -c "CALL RUN.BAT" > "$O/dosbox.log" 2>&1 &
D=$!
sleep "${START:-16}"
xdotool windowfocus "$(xdotool search --name DOSBox | tail -1)"
xdotool key space
xdotool keydown Right; sleep 15; xdotool keyup Right
for _ in $(seq 30); do
  [[ -e "$O/C/BACK.TXT" ]] && break
  xdotool keydown Escape; sleep 0.4; xdotool keyup Escape; sleep 1.5
done
sleep 0.5
kill "$D"; wait "$D" 2>/dev/null
D
  timeout 180 xvfb-run -a bash "$OUT/drive.sh" "$OUT"
  fps="$(tr -d '\r' < "$OUT/C/DOSSAGE/RUNMANI.LOG" 2>/dev/null | sed -n 's/^fps_p50=//p' | tail -1)"
  if grep -q 'KB filled' "$OUT/C/FILL.TXT" 2>/dev/null && [[ -e "$OUT/C/BACK.TXT" ]] \
     && awk -v f="${fps:-0}" 'BEGIN{exit !(f >= 14.5 && f <= 15.5)}'; then
    echo "ok:   memory filled with $fill: $fps frames a second"
  else
    echo "FAIL: memory filled with $fill: '${fps}' frames a second, 15 wanted"; bad=1
  fi
  rm -rf "$OUT"
done
if [[ $bad -ne 0 ]]; then echo "memory-test: FAIL"; exit 1; fi
echo "memory-test: PASS"
