#!/usr/bin/env python3
"""check-song-loop.py SONG.WAV: the song must be exactly one loop long.

One loop is 544 grid steps of int(0.25 * rate) samples. A longer file replays
the start of the song at its end, which is heard as a double note at the loop.
"""
import struct
import sys

b = open(sys.argv[1], "rb").read()
ch, rate = struct.unpack_from("<HI", b, 22)
bits = struct.unpack_from("<H", b, 34)[0]
frame = ch * bits // 8
frames = struct.unpack_from("<I", b, 40)[0] // frame
want = 544 * int(0.25 * rate)
ok = frames == want and len(b) == 44 + frames * frame
print("%s: %d Hz, %d ch, %d frames, one loop is %d: %s"
      % (sys.argv[1], rate, ch, frames, want, "PASS" if ok else "FAIL"))
sys.exit(0 if ok else 1)
