---
name: release
description: Prepare a Best Block release for the App Store and Mac App Store. Use when the user asks to ship, release, archive, bump the version or prepare a build for review.
---

# Release checklist

Work on a branch; commit and tag only when the user asks. Report each step's result.

1. **Filter lists**: offer to refresh them first with the `filter-lists` skill. A release ships
   the bundled lists as the offline baseline.
2. **Verify**: run the `verify` skill in full (all tests, both builds, JS).
3. **Version**: bump `MARKETING_VERSION` (user-facing) and `CURRENT_PROJECT_VERSION` (every
   upload) in `project.yml`; `xcodegen generate` runs from the hook. Bump `"version"` in
   `Extensions/WebExtension/Resources/manifest.json` to match `MARKETING_VERSION`.
4. **Release build size**: build the macOS Release configuration and check the `.app` is around
   15 MB (`verify` step 5). A big jump means an uncompressed list or a stray asset.
5. **Privacy**: `Config/Privacy/*/PrivacyInfo.xcprivacy` declares every required-reason API in use
   (UserDefaults, file timestamps). Grep for new ones: `systemUptime`, `volumeAvailableCapacity`,
   `activeInputModes`, `creationDate`. The App Store privacy label is "Data Not Collected".
6. **Permissions**: `manifest.json` still has only `nativeMessaging`, `activeTab` and YouTube host
   access; entitlements unchanged since the last release (`git diff <last-tag> -- Config Extensions/WebExtension/Resources/manifest.json`).
7. **Credits and licences**: every list in `Resources/FilterLists/sources.tsv` is credited in
   `SettingsView` About and `README.md`, with a GPL-3.0-compatible licence.
8. **UI**: render all screens with `ui-snapshots` (dark and light) and look at them.
9. **README**: setup steps match this build; rule counts in `docs/how-it-works.md` too.
10. **Archive**: the user archives and uploads from Xcode (Product → Archive), signed with team
    `AUNL75J8NG`. Don't upload or submit for them.
11. **Review notes** to suggest: the web extension asks for youtube.com access only, to remove
    video ads; the content blockers have no website access; the only network traffic is
    filter-list downloads.
