#!/bin/sh
# Live check of when Safari starts and stops blocking. The page in Scripts/block-test tries
# Google's ad script once a second and logs each change, so you can compare it with the app's
# countdown.
#
# usage: Scripts/block-test.sh                 opens the page in Safari on this Mac
#        Scripts/block-test.sh --wifi [port]   serves it on the local network, for an iPhone or
#            iPad on the same Wi-Fi. Anyone on that network can open the page while this runs; it
#            holds nothing private. Ctrl-C stops the server.
set -e
dir="$(cd "$(dirname "$0")/block-test" && pwd)"

if [ $# -eq 0 ]; then
    # Opened as a file, not from a local server: Safari's HTTPS-only setting refuses http://127.0.0.1.
    exec open -a Safari "$dir/index.html"
fi
if [ "$1" != "--wifi" ]; then
    echo "usage: $0 [--wifi [port]]" >&2
    exit 2
fi

port="${2:-8765}"
ip="$(ipconfig getifaddr en0 2>/dev/null || ipconfig getifaddr en1 2>/dev/null || true)"
if [ -z "$ip" ]; then
    echo "No Wi-Fi address found: is this Mac on Wi-Fi?" >&2
    exit 1
fi
echo "On the iPhone or iPad (not this Mac), open Safari at: http://$ip:$port/"
echo "(If Safari there refuses the page, turn off its HTTPS-only setting while you test.)"
echo "(macOS may ask whether python3 may accept incoming connections: allow it.)"
# Python's own "Serving HTTP on 0.0.0.0" line is a link Safari refuses to open: hide it.
exec python3 -m http.server "$port" --bind 0.0.0.0 --directory "$dir" > /dev/null
