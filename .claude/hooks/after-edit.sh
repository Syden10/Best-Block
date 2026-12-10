#!/bin/bash
# PostToolUse (Edit|Write|MultiEdit): keep generated files in sync and catch broken JS early.
file="$(jq -r '.tool_input.file_path // empty')"
root="${CLAUDE_PROJECT_DIR:-$(cd "$(dirname "$0")/../.." && pwd)}"
case "$file" in
  */project.yml)
    command -v xcodegen >/dev/null || { echo "xcodegen not installed: run 'brew install xcodegen'" >&2; exit 2; }
    out="$(cd "$root" && xcodegen generate 2>&1)" || { echo "xcodegen generate failed:" >&2; echo "$out" >&2; exit 2; } ;;
  */Extensions/WebExtension/Resources/*.js)
    command -v node >/dev/null || exit 0
    out="$(node --check "$file" 2>&1)" || { echo "Syntax error in $file:" >&2; echo "$out" >&2; exit 2; } ;;
esac
exit 0
