# App Store screenshots

Captioned screenshots at the sizes App Store Connect asks for: iPhone 6.9" (1320x2868),
iPad 13" landscape (2752x2064) and Mac (2880x1800). Captions and the shot list live in
`compose.swift`. `raw/` and `out/` are not committed.

## 1. Raw captures

Mac (demo data, every store screen in dark and light):

```bash
xcodebuild -project BestBlock.xcodeproj -scheme BestBlock-macOS -configuration Debug -destination 'platform=macOS' -skipPackagePluginValidation build
APP="$(ls -d ~/Library/Developer/Xcode/DerivedData/BestBlock-*/Build/Products/Debug/Best\ Block.app | head -1)"
BESTBLOCK_SNAPSHOT=store "$APP/Contents/MacOS/Best Block" -AppleLanguages "(en)" -AppleLocale en_US \
  | python3 Scripts/decode-snapshots.py /tmp/store-mac
for f in /tmp/store-mac/store-*.png; do cp "$f" "design/appstore/raw/mac/${f##*/store-}"; done
```

iPhone 17/18 Pro Max and iPad Pro 13" (landscape) simulators: install a Debug build, then launch
with demo data (Safari shown as set up, tidy sites, current rule counts) and a clean status bar:

```bash
xcrun simctl status_bar booted override --time 9:41 --batteryState discharging --batteryLevel 100
SIMCTL_CHILD_BESTBLOCK_STORE_DEMO=dark xcrun simctl launch --terminate-running-process booted \
  com.nicovazquez.BestBlock -AppleLanguages "(en)" -AppleLocale en_US
xcrun simctl io booted screenshot design/appstore/raw/iphone/protection-dark.png
```

Navigate by hand for the other screens. Names the composer expects: `protection-dark`,
`site-detail-dark` (localnewsdaily.com), `sites-light`, `settings-dark`, `setup-dark`,
`protection-light`; on the Mac also `setup-dark-sheet`.

## 2. Compose

```bash
swift design/appstore/compose.swift design/appstore/raw design/appstore/out
```
