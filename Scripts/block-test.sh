#!/bin/sh
# Live check of when Safari starts and stops blocking. The page in Scripts/block-test tries
# Google's ad script once a second and logs each change, so you can compare it with the app's
# countdown. Ctrl-C stops the server.
#
# usage: Scripts/block-test.sh [--wifi] [port]
#   default  serves on this Mac only and opens the page in Safari here
#   --wifi   also serves it on the local network, for an iPhone or iPad on the same Wi-Fi.
#            Anyone on that network can open the page while this runs; it holds nothing private.
set -e
bind=127.0.0.1
if [ "$1" = "--wifi" ]; then bind=0.0.0.0; shift; fi
port="${1:-8765}"
dir="$(cd "$(dirname "$0")/block-test" && pwd)"

if [ "$bind" = 0.0.0.0 ]; then
    ip="$(ipconfig getifaddr en0 2>/dev/null || ipconfig getifaddr en1 2>/dev/null || true)"
    if [ -z "$ip" ]; then
        echo "No Wi-Fi address found: is this Mac on Wi-Fi?" >&2
        exit 1
    fi
    echo "On the iPhone or iPad (not this Mac), open Safari at: http://$ip:$port/"
    echo "(macOS may ask whether python3 may accept incoming connections: allow it.)"
else
    ( sleep 1; open -a Safari "http://127.0.0.1:$port/" ) &
fi
if [ "$bind" = 0.0.0.0 ]; then
    # Python's own "Serving HTTP on 0.0.0.0" line is a link Safari refuses to open: hide it.
    exec python3 -m http.server "$port" --bind "$bind" --directory "$dir" > /dev/null
fi
exec python3 -m http.server "$port" --bind "$bind" --directory "$dir"
