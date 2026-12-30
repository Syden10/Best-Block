# Best Block: guide for coding agents

Native Safari ad blocker for iOS 18+ and macOS 15+, in Swift 6 / SwiftUI. Read `README.md` for
what the product does; this file is about working on the code. For anything visual, `DESIGN.md`
is the design language.

## Layout

| Path | What's there |
|---|---|
| `project.yml` | **Source of truth for the Xcode project** (XcodeGen). `BestBlock.xcodeproj` is generated. |
| `App/Shared/App` | `BestBlockApp`, `RootView` (launch work), `Screen`, `ScreenTabs` (Mac), `BackgroundRefresh` (iOS) |
| `App/Shared/Model` | `AppModel` (the only UI state; `@Observable @MainActor`), its backlight maths, `SafariSettings` (extension state, opening Safari's settings) |
| `App/Shared/Views` | One file per screen or sheet: Home (Protection), Sites, SiteDetail, AddSite, RemoveSites, Settings, Setup |
| `App/Shared/Design` | `Theme` (colours, appearance), `Keycaps` (key views), `Components` (shared rows) |
| `App/Shared/Debug` | `Snapshot`: DEBUG-only screenshot tool |
| `App/iOS`, `App/macOS` | Per-platform Info.plist and asset catalogs |
| `Extensions/ContentBlocker` | One handler shared by the 3 content-blocker targets (Ads, Privacy, Security) |
| `Extensions/WebExtension` | `Native/` Swift handler + `Resources/` manifest, JS, CSS, popup |
| `Packages/BestBlockKit/Sources/BestBlockCore` | Light module linked by **every** target: settings, domains, rule assembly |
| `Packages/BestBlockKit/Sources/BestBlockKit` | Heavy module, **app only**: downloads, optimizer, conversion (SafariConverterLib) |
| `Resources/FilterLists` | `sources.tsv` + bundled lists (`*.txt.lzfse` third-party, `bestblock-extra-*.txt` our own) |
| `Config/` | Entitlements and privacy manifests (`Privacy/App`, `Privacy/Extension`) |
| `Scripts/` | List refresh, icon generation, test-site scoring, snapshot decoding, live Safari block test |
| `design/` | Icon design sources. Not shipped. |

## Commands

```bash
xcodegen generate                               # after ANY change to project.yml or adding/moving files
cd Packages/BestBlockKit && swift test          # ~40 s; converts the real lists and compiles them with WebKit
cd Packages/BestBlockKit && swift test --skip realLists   # fast unit tests only
xcodebuild -project BestBlock.xcodeproj -scheme BestBlock-macOS -destination 'generic/platform=macOS' \
  -skipPackagePluginValidation CODE_SIGNING_ALLOWED=NO build
xcodebuild -project BestBlock.xcodeproj -scheme BestBlock-iOS -destination 'generic/platform=iOS' \
  -skipPackagePluginValidation CODE_SIGNING_ALLOWED=NO build
Scripts/fetch-filter-lists.sh                   # refresh bundled lists (network)
Scripts/block-test.sh [--wifi]                  # watch in Safari when blocking starts and stops (--wifi: iPhone)
```

Build into Xcode's default DerivedData. Don't create a `build/` folder or pass `-derivedDataPath`:
a second copy of the Mac app shows up as duplicate extensions in Safari.

## Rules that must hold

- **Never edit generated files**: `BestBlock.xcodeproj/**`, `Extensions/*/Generated/*.plist`,
  `App/*/Info.plist`. Change `project.yml` and run `xcodegen generate`.
- **`BestBlockCore` stays light.** It is linked into every extension, which have tight memory
  limits. Never import `ContentBlockerConverter` or anything heavy there. Conversion runs only in
  the host app (`RuleCompiler`).
- **Domains are validated before they reach rule JSON.** `RuleAssembler` splices domains into JSON
  as text. Anything from the user, the popup or disk goes through `Domain.normalize`; output only
  contains `a-z 0-9 . -`. `exceptionRule` re-checks with `Domain.isNormalized`. Keep both checks.
- **Safari's limit is 150,000 rules per content blocker.** `realListsFitAndCompile` enforces it.
  If a list update breaks it, move a section to another blocker (`RuleSection.blocker`) rather
  than dropping rules.
- **Section order matters.** A per-site exception is an `ignore-previous-rules` rule placed after
  the last section of its category, so it only cancels earlier rules of the same blocker.
- **`cookies` stays the first section of its blocker.** Its last rule stops hiding things on sites
  that lock scrolling (`CookieRules`); any section before it would be cancelled there too.
- **Settings changes go through `StateStore.update`** (cross-process file lock). There is no
  `save`: the app and the toolbar popup run in different processes and would lose each other's changes.
- **`RuleAssembler.apply` and filter updates run one at a time.** `apply` takes a `SerialGate`
  and a cross-process `FileLock`, then reads the latest settings itself: never pass it a snapshot.
  Compiles and downloads go through `FilterUpdater` (`prepare`, `updateNow`, `updateIfStale`),
  which share one gate; don't call `RuleCompiler.compile` from the app directly.
- **Never hold a `FileLock` across an `await`.** iOS kills an app that is suspended while it holds a
  lock in the shared container (`0xdead10cc`), and Safari's reloads outlast the background time.
- **Sections recompile from what's on disk.** `RuleCompiler.staleSections` compares each section's
  list files (`FilterListStore.fingerprint`) with what its last compile recorded in `CompileStats`,
  so an interrupted compile or new bundled lists are picked up on the next launch or update.
- **All `SFContentBlockerManager` calls go through `ContentBlocker+Safari.swift`** (one serial
  queue). Concurrent calls crash SafariServices.
- **`SFSafariExtensionManager.stateOfSafariExtension` must use the async variant.** Its callback
  is marked main-actor but arrives on an XPC thread and traps.
- **Web extension permissions stay minimal**: host access to youtube.com / youtube-nocookie.com
  only. Content blockers never get website access. Don't add permissions without a strong reason.
- **No network traffic except filter-list downloads**: HTTPS only, ephemeral session, no
  identifiers. No analytics, favicons or remote assets.
- **Filter lists**: third-party lists are stored LZFSE-compressed (`ListFile` in
  `ListFile.swift`), both bundled and downloaded. Our own `bestblock-extra-*.txt` stay plain.
  Add or refresh third-party lists only with `Scripts/fetch-filter-lists.sh`.
- **Downloaded lists are untrusted input.** `ListValidator` rejects a download that has a rule
  applying to every site, or whose rule count halves, more than doubles, or whose exceptions
  flood in; the copy in use stays. Don't bypass it. If a real list trips it, narrow the check
  (with a test in `ListValidatorTests`) rather than loosening it wholesale.
- **Privacy manifests**: if you start using another required-reason API (UserDefaults, file
  timestamps, disk space, system boot time, active keyboards), declare it in `Config/Privacy/*`.

## Style

- Swift 6 language mode, strict concurrency. Prefer `async`/`await` and task groups over GCD,
  except the Safari queue above.
- Small files with one responsibility; types named after what they are, files after their type.
- Comments explain *why* (a Safari quirk, a limit, a trade-off), not what the next line does.
  Keep the existing plain, short prose style in comments and UI text.
- User-facing strings: sentence case, no jargon ("Trackers", not "Privacy list").
- UI follows `DESIGN.md`: colours only from `KeyTheme`/`Keycap` tokens (no hex in views), motion
  from `KeyMotion`, dark and light both checked. Every new screen or sheet gets a `capture` in
  `Snapshot.run`.
- Tests use Swift Testing (`@Suite`, `@Test`, `#expect`). Add a test with every behaviour change in
  the package. UI has no unit tests; check it with the snapshot tool (see `App/Shared/Debug`).
- JavaScript in the web extension: plain ES modules, no build step, no dependencies. `youtube.js`
  runs in the page's MAIN world: leave no globals, keep it cheap on every call it wraps.

## Before you finish

1. `swift test` passes (all of it if you touched rules, lists or `RuleAssembler`).
2. Both schemes build. Regenerate the project first if files moved.
3. `node --check` passes for any edited `.js`.
4. UI changes: snapshots rendered and looked at in dark and light (`ui-snapshots` skill).
5. Update `README.md` (and `docs/how-it-works.md` for internals and rule counts) if behaviour or setup steps changed.

Commit only when the user asks. Work on a branch, not `main`, for anything non-trivial.
