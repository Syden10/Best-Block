---
name: ui-snapshots
description: Render every BestBlock screen (light and dark) to PNG files with the app's DEBUG snapshot mode, to review UI changes without screen recording. Use after changing SwiftUI views, the theme, or when the user asks for screenshots of the Mac app.
---

# UI snapshots (macOS)

`App/Shared/Debug/Snapshot.swift` (DEBUG + macOS only) starts the app with demo data in a temporary
container (real settings are never touched), renders each screen and sheet in dark and light,
prints them as `SNAPSHOT <name> <base64>` lines and quits.

1. Build Debug for macOS (default DerivedData, never `-derivedDataPath`):
   ```bash
   xcodebuild -project BestBlock.xcodeproj -scheme BestBlock-macOS -configuration Debug -destination 'platform=macOS' -skipPackagePluginValidation build 2>&1 | tail -3
   ```
2. Run it and decode the images into the scratchpad (not the repo):
   ```bash
   APP="$(ls -d ~/Library/Developer/Xcode/DerivedData/BestBlock-*/Build/Products/Debug/BestBlock.app | head -1)"
   BESTBLOCK_SNAPSHOT=1 "$APP/Contents/MacOS/BestBlock" | python3 Scripts/decode-snapshots.py "<scratchpad>/snapshots"
   ```
3. Read the PNGs and compare against the intent of the change. Screens: `protection`, `sites`,
   `settings`, `site-detail`, `protection-setup`, `protection-paused`, `setup`, `add-site`
   (each `-dark` / `-light`, sheets add `-sheet`).

To cover a new screen or state, add a `capture` call in `Snapshot.run`.
