#!/bin/bash
# Refreshes the filter lists bundled with the app (used offline on first launch).
# The app downloads fresh copies itself at runtime; this only updates the baseline.
# Sources: Resources/FilterLists/sources.tsv
#
# Lists are stored LZFSE-compressed (<file>.lzfse, ~30% of the size); the app and the tests
# read them through ListFile. Best Block's own lists ("bundled") stay plain text.
#
# Like the app (ListValidator), a list whose rule count halves or more than doubles is not
# taken: run with FORCE=1 to accept it after checking the change upstream. Then run
# `swift test` in Packages/BestBlockKit, which also rejects rules that apply to every site.
set -euo pipefail

# Rule lines in a list (comments and blank lines don't count).
rules() { grep -cvE '^[[:space:]]*($|!|\[|# )' || true; }
OUT="$(cd "$(dirname "$0")/.." && pwd)/Resources/FilterLists"
failed=0
while IFS=$'\t' read -r section file url _languages; do
  [[ -z "${section// }" || "$section" == \#* || "$url" == "bundled" ]] && continue
  echo "→ $section/$file"
  tmp="$(mktemp)"
  if curl -fsSL --proto '=https' --tlsv1.2 --retry 3 --max-filesize 33554432 "$url" -o "$tmp" \
     && [ "$(wc -c < "$tmp")" -gt 64 ] && ! head -c 2048 "$tmp" | grep -qi '<html'; then
    new=$(rules < "$tmp")
    old=0
    [ -f "$OUT/$file.lzfse" ] && old=$(compression_tool -decode -i "$OUT/$file.lzfse" | rules)
    if [ "$old" -gt 0 ] && [ "${FORCE:-0}" != 1 ] && { [ "$new" -lt $((old / 2)) ] || [ "$new" -gt $((old * 2 + 1000)) ]; }; then
      echo "   ✗ rule count changed from $old to $new; kept the previous copy (FORCE=1 to accept)" >&2
      failed=1
    else
      compression_tool -encode -a lzfse -i "$tmp" -o "$OUT/$file.lzfse"
      rm -f "$OUT/$file"   # plain copy from before lists were compressed
      echo "   $old → $new rules"
    fi
  else
    echo "   ✗ failed, kept the previous copy" >&2
    failed=1
  fi
  rm -f "$tmp"
done < "$OUT/sources.tsv"
echo "Done."
exit $failed
