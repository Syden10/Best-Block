@AGENTS.md

## Claude Code specifics

Project skills (`.claude/skills/`), use them instead of improvising:

- `verify`: regenerate, build both platforms, run tests and JS checks. Run before saying a change is done.
- `filter-lists`: refresh bundled lists, or add/remove/move a list between sections and blockers.
- `youtube-ads`: fix YouTube ad blocking when YouTube changes its player data or UI.
- `ui-snapshots`: render every screen to PNG (light and dark) to review UI changes.

Hooks (`.claude/settings.json`, scripts in `.claude/hooks/`):

- Edits to generated files (`*.xcodeproj`, `Generated/` plists, `App/*/Info.plist`) are blocked.
- Editing `project.yml` runs `xcodegen generate` automatically.
- Editing a web-extension `.js` file runs `node --check` on it.
