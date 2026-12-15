---
name: ui-snapshots
description: Render every Best Block screen (light and dark) to PNG files with the app's DEBUG snapshot mode, to review UI changes without screen recording. Use after changing SwiftUI views, the theme, or when the user asks for screenshots of the Mac app.
---

# UI snapshots (macOS)

`App/Shared/Debug/Snapshot.swift` (DEBUG + macOS only) starts the app with demo data in a temporary
container (real settings are never touched), renders each screen and sheet in dark and light,
prints them as `SNAPSHOT <name> <base64>` lines and quits.

1. Build Debug for macOS (default DerivedData, never `-derivedDataPath`):
   ```bash
   xcodebuild -project BestBlock.xcodeproj -scheme BestBlock-macOS -configuration Debug -destination 'platform=macOS' -skipPackagePluginValidation build 2>&1 | tail -3
   ```
   It must say `BUILD SUCCEEDED`, or the next step runs an older binary. If signing fails with
   `__preview.dylib … code object is not signed at all`, an unsigned build (`CODE_SIGNING_ALLOWED=NO`,
   as `verify` runs) left those files in the Debug products: delete
   `Build/Products/Debug/*/Contents/MacOS/__preview.dylib` under DerivedData and build again.
2. Run it and decode the images into the scratchpad (not the repo):
   ```bash
   APP="$(ls -d ~/Library/Developer/Xcode/DerivedData/BestBlock-*/Build/Products/Debug/Best\ Block.app | head -1)"
   BESTBLOCK_SNAPSHOT=1 "$APP/Contents/MacOS/Best Block" | python3 Scripts/decode-snapshots.py "<scratchpad>/snapshots"
   ```
3. Read the PNGs and compare against the intent of the change. Screens: `protection`, `sites`,
   `settings`, `site-detail`, `protection-setup`, `protection-paused`, `setup`, `add-site`
   (each `-dark` / `-light`, sheets add `-sheet`).

To cover a new screen or state, add a `capture` call in `Snapshot.run`.

# iPhone screenshots (Simulator)

The snapshot mode is Mac-only. For iPhone layouts, run the real app in the Simulator. If this
session has an iOS Simulator tool, use it (attach, build, launch, screenshot). Otherwise:

```bash
xcodebuild -project BestBlock.xcodeproj -scheme BestBlock-iOS -destination 'platform=iOS Simulator,name=iPhone 17' -skipPackagePluginValidation build 2>&1 | tail -3
APP="$(ls -d ~/Library/Developer/Xcode/DerivedData/BestBlock-*/Build/Products/Debug-iphonesimulator/Best\ Block.app | head -1)"
xcrun simctl boot "iPhone 17" 2>/dev/null; xcrun simctl install booted "$APP"
xcrun simctl spawn booted defaults write com.nicovazquez.BestBlock appearance light   # or dark
xcrun simctl launch --terminate-running-process booted com.nicovazquez.BestBlock
xcrun simctl io booted screenshot "<scratchpad>/iphone-protection-light.png"
```
Pick a simulator that exists (`xcrun simctl list devices available`). Navigate to other screens
with the Simulator tool or by tapping in the Simulator window. Check the smallest iPhone too.
