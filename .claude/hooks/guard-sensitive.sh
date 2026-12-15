#!/bin/bash
# PreToolUse (Edit|Write|MultiEdit): ask the user before touching what grants access or declares
# data use. Permissions stay minimal (AGENTS.md); these files change what Safari and App Review see.
file="$(jq -r '.tool_input.file_path // empty')"
case "$file" in
  */Extensions/WebExtension/Resources/manifest.json) why="the web extension's permissions and host access (youtube.com only)" ;;
  */Config/*.entitlements) why="entitlements (sandbox, network, App Group)" ;;
  */Config/Privacy/*) why="a privacy manifest" ;;
  *) exit 0 ;;
esac
jq -n --arg why "This edits $why. Check AGENTS.md (permissions stay minimal) before allowing." \
  '{hookSpecificOutput: {hookEventName: "PreToolUse", permissionDecision: "ask", permissionDecisionReason: $why}}'
exit 0
