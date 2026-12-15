#!/bin/bash
# PreToolUse (Bash): keep builds in Xcode's default DerivedData. A second copy of the Mac app
# (from -derivedDataPath or a build/ folder) shows up as duplicate extensions in Safari.
cmd="$(jq -r '.tool_input.command // empty')"
# Matches the flag only on an xcodebuild command line, so text that mentions it passes.
if grep -qE -- 'xcodebuild[^;&|]*-derivedDataPath|(^|[;&| ])mkdir( -p)? +(\./)?build(/|$| )' <<<"$cmd"; then
  echo "Blocked: build into Xcode's default DerivedData. No -derivedDataPath, no build/ folder (Safari would list duplicate extensions)." >&2
  exit 2
fi
exit 0
