#!/usr/bin/env python3
"""Decodes `SNAPSHOT <name> <base64>` lines from the app's debug snapshot mode into PNG files.

    BESTBLOCK_SNAPSHOT=1 "Best Block.app/Contents/MacOS/Best Block" | python3 Scripts/decode-snapshots.py out/
"""
import base64, os, re, sys

out = sys.argv[1] if len(sys.argv) > 1 else "snapshots"
os.makedirs(out, exist_ok=True)
for line in sys.stdin:
    parts = line.split(" ", 2)
    if len(parts) == 3 and parts[0] == "SNAPSHOT" and re.fullmatch(r"[\w-]+", parts[1]):
        with open(os.path.join(out, parts[1] + ".png"), "wb") as f:
            f.write(base64.b64decode(parts[2]))
        print("wrote", parts[1])
