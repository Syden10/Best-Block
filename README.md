# Best Block

A native Safari ad blocker for iOS 18+ and macOS 15+. It blocks ads, trackers, malware/phishing
sites, annoyances and YouTube ads (on youtube.com and in YouTube players embedded on other sites).
One shield turns everything on or off, there's a switch per category, and you can make exceptions
per site from the app or from Safari's toolbar.

## How it works

| Piece | What it does | Website access |
|---|---|---|
| 3 content blockers: Best Block Ads, Privacy, Security | Declarative Safari rules (max 150k per blocker) | **None.** Safari applies the rules; the extensions never see the pages you visit. |
| `WebExtension` (listed as "Best Block" in Safari) | Strips ads from YouTube's player data, hides ad UI, skips anything that slips through. Toolbar popup for per-site control. | youtube.com / youtube-nocookie.com only |
| `Packages/BestBlockKit` | Settings, per-site rules, filter downloads, conversion (AdGuard SafariConverterLib) | n/a |

**Sections.** Filter lists are grouped into sections (`RuleSection`), each converted on its own.
A blocker serves its enabled sections in order:

| Blocker | Sections | Rules (Dec 2026) |
|---|---|---|
| Ads | ads (AdGuard Base + Mobile, EasyList, Peter Lowe; AdGuard Spanish/Portuguese for those languages), annoyances (AdGuard Annoyances, anti-adblock warnings) | ~103k |
| Privacy | trackers (AdGuard Tracking Protection) | ~120k |
| Security | trackersExtra (EasyPrivacy, minus what AdGuard Tracking already blocks), malware (URLhaus, Phishing, uBO Badware, Dandelion Sprout) | ~117k |

**Per-site exceptions** are `ignore-previous-rules` rules placed right after the last section of
their category, so "trackers off on this site" never switches off malware protection. Turning a
category or a site on or off only reassembles bytes, with no conversion, so it takes milliseconds
and works from the toolbar popup too.

**Before conversion** `RuleOptimizer` drops duplicates and rules already covered by a
domain-wide block (on the same or a parent domain), and rewrites malware `$all` rules into the
form that converts to one Safari rule instead of two. That cut 435k rules to ~340k with the same
coverage.

**Privacy.** Filter lists are the only network traffic: HTTPS only, ephemeral session (no cookies,
cache or credentials), ETags so unchanged lists aren't downloaded again. A download is checked
before it's used (`ListValidator`): it's rejected, and the current copy kept, if it isn't a
filter list, has a rule that blocks, hides or allows everything on every site (including a whole
common TLD like `||com^`, any allowed TLD, or hiding a basic element like `##div`), or its rule or
exception count changed sharply. A device that was offline retries at the next chance instead of
waiting a day, and a compile that was interrupted (iOS ending a background task) is redone on the
next launch or update. Lists ship in the app, so
the first launch works offline. Sources: `Resources/FilterLists/sources.tsv`. Third-party lists are
stored LZFSE-compressed (`*.txt.lzfse`, about 30% of their size), in the app and once downloaded;
refresh them with `Scripts/fetch-filter-lists.sh`.

## Build

```bash
brew install xcodegen
xcodegen generate
open BestBlock.xcodeproj   # choose BestBlock-iOS or BestBlock-macOS
```

On first build Xcode asks you to trust the SafariConverterLib build plugin ("Trust & Enable").
From the command line add `-skipPackagePluginValidation`.

Signing uses team `AUNL75J8NG`. To use another team, change `DEVELOPMENT_TEAM` in `project.yml`,
`BestBlock.teamID` in `Packages/BestBlockKit/Sources/BestBlockCore/BestBlock.swift`, and the App Group
in `Config/*.entitlements`.

## Turn it on

- **iOS:** Settings → Apps → Safari → Extensions → turn on every Best Block item. For Best Block, allow youtube.com and set other websites to Ask.
- **macOS:** Safari → Settings → Extensions → tick every Best Block item; for Best Block, allow youtube.com and set other websites to Ask. Unsigned dev builds need Develop → Allow Unsigned Extensions.

Safari has its own per-site switch (aA → Website Settings → Content Blockers), but it turns off
all blockers at once and doesn't affect web extensions. Best Block's per-site rules work per category
(Ads & Annoyances, Trackers, Malware & Phishing, YouTube Ads).

## Tests

```bash
cd Packages/BestBlockKit && swift test
```

The tests convert the real lists, compile all three blockers with WebKit's own compiler, and check
the 150k limit, section ordering, per-site exceptions, the optimizer and settings migration
(`swift test --skip realLists` runs only the fast ones). Test-site scores are in [docs/test-scores.md](docs/test-scores.md).

## Working on the code

Conventions, invariants and commands for contributors and coding agents are in
[AGENTS.md](AGENTS.md).

## Contact

Questions, bug reports or a site that breaks: heynicov@gmail.com

The support and privacy pages (the App Store's support and privacy policy URLs) are in `site/`
and published to GitHub Pages by `.github/workflows/pages.yml`: https://www.nicovazquez.com/Best-Block/

## License

GPL-3.0, because it uses AdGuard's SafariConverterLib and GPL filter lists. See `LICENSE`.
