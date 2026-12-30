# How Best Block works

## Pieces

| Piece | What it does | Website access |
|---|---|---|
| 3 content blockers: Best Block Ads, Privacy, Security | Declarative Safari rules (max 150k per blocker) | **None.** Safari applies the rules; the extensions never see the pages you visit. |
| `WebExtension` (listed as "Best Block" in Safari) | Strips ads from YouTube's player data, hides ad UI, skips anything that slips through. Toolbar popup for per-site control. | youtube.com / youtube-nocookie.com only |
| `Packages/BestBlockKit` | Settings, per-site rules, filter downloads, conversion (AdGuard SafariConverterLib) | n/a |

## Sections

Filter lists are grouped into sections (`RuleSection`), each converted on its own. A blocker
serves its enabled sections in order:

| Blocker | Sections | Rules (Dec 2026) |
|---|---|---|
| Ads | cookies (AdGuard Cookie Notices), ads (AdGuard Base + Mobile, EasyList, Peter Lowe; AdGuard Spanish/Portuguese for those languages), annoyances (the other AdGuard Annoyances lists, anti-adblock warnings) | ~110k |
| Privacy | trackers (AdGuard Tracking Protection) | ~120k |
| Security | trackersExtra (EasyPrivacy, minus what AdGuard Tracking already blocks), malware (URLhaus, Phishing, uBO Badware, Dandelion Sprout) | ~117k |

Sources are in `Resources/FilterLists/sources.tsv`.

## Per-site exceptions

An exception is an `ignore-previous-rules` rule placed right after the last section of its
category, so "trackers off on this site" never switches off malware protection. Turning a
category or a site on or off only reassembles bytes, with no conversion, so it takes milliseconds
and works from the toolbar popup too.

Safari has its own per-site switch (aA → Website Settings → Content Blockers), but it turns off
all blockers at once and doesn't affect web extensions.

## Before conversion

`RuleOptimizer` drops duplicates and rules already covered by a domain-wide block (on the same or
a parent domain), and rewrites malware `$all` rules into the form that converts to one Safari rule
instead of two. That cut 435k rules to ~340k with the same coverage.

### Cookie notices that lock scrolling

Many sites stop the page from scrolling while their cookie notice is open. AdGuard's list hides the
notice and then undoes the lock with a style or a script. Safari's content blockers can only block
and hide, so those rules are lost in conversion and the page would stay frozen. `CookieRules`
changes the cookie list first:

- Where the list blocks a consent service (Didomi, Sourcepoint, …) everywhere but allows it on a
  site that needs such a style or script, it stays blocked there: no notice, no lock. A site may
  hold back things that wait for consent, such as embedded videos.
- Every other site with an unlock rule keeps its notice, to be answered once. This is a single
  exception at the end of the `cookies` section, which comes first in its blocker so that the
  exception doesn't bring back the site's ads. A second exception lets the site's own background
  requests past the cookie rules, which would otherwise block some that save the answer.

Teamtailor career sites use companies' own domains, so `bestblock-extra-cookies.txt` leaves their
notice visible everywhere. Sites that lock but have no unlock rule in the list can still freeze.

## Updates and privacy

Filter lists are the only network traffic: HTTPS only, ephemeral session (no cookies, cache or
credentials), ETags so unchanged lists aren't downloaded again. A download stops at 32 MB (the
largest list is about 4 MB) and after 3 minutes, so a misbehaving server can neither fill the
app's memory nor hold up later updates.

A download is checked before it's used (`ListValidator`): it's rejected, and the current copy
kept, if it isn't a filter list, has a rule that blocks, hides or allows everything on every site
(including a whole common TLD like `||com^`, any allowed TLD, or hiding a basic element like
`##div`), or its rule or exception count changed sharply.

A device that was offline retries at the next chance instead of waiting a day, and a compile that
was interrupted (iOS ending a background task, or the app being quit) is redone on the next launch
or update; until then Safari keeps the rules it had. On iPhone, launch, updates and settings changes
ask for background time (about 30 s), so most finish after switching apps. On the Mac they carry on
with the window closed, and the app checks for new lists every 6 hours for as long as it runs.
Safari's reloads can outlast that time (10 to 14 s on an iPhone 14 Pro, after the conversion), so no
file lock is held during them: iOS kills an app suspended with a lock in the shared container. A
reload whose connection dropped is asked for again, up to twice, before the app says Safari refused it.
Protection says when lists are being checked or converted, and asks to keep the app open while
quitting would stop the work: most clearly on first launch, when Safari has no rules yet. Lists ship
in the app, so the first launch works offline. Third-party lists are stored LZFSE-compressed
(`*.txt.lzfse`, about 30% of their size), in the app and once downloaded; refresh them with
`Scripts/fetch-filter-lists.sh`.

## Signing

Signing uses team `AUNL75J8NG`. To use another team, change `DEVELOPMENT_TEAM` in `project.yml`,
`BestBlock.teamID` in `Packages/BestBlockKit/Sources/BestBlockCore/BestBlock.swift`, and the App
Group in `Config/*.entitlements`. Unsigned Mac builds need Safari's Develop → Allow Unsigned
Extensions.

## Tests

```bash
cd Packages/BestBlockKit && swift test
```

The tests convert the real lists, compile all three blockers with WebKit's own compiler, and check
the 150k limit, section ordering, per-site exceptions, the optimizer and settings migration
(`swift test --skip realLists` runs only the fast ones). Test-site scores are in
[test-scores.md](test-scores.md).

### Checking blocking in Safari

```bash
Scripts/block-test.sh
```

Opens a local page in Safari that tries Google's ad script once a second and logs when it becomes
blocked or allowed. Only the Ads blocker blocks it, so it shows the moment Safari has compiled the
rules, without depending on whether a real site happens to show an ad. Turn off other ad blockers
first.

For an iPhone or iPad, `Scripts/block-test.sh --wifi` serves the page on the local network and
prints the address to open there. The device has to be on the same Wi-Fi as the Mac.
That page is plain HTTP, so if Safari there refuses it, turn off its HTTPS-only setting while you test.

Safari answers `reloadContentBlocker` once it has the JSON, then compiles it: a few seconds for
the large lists. The app counts that down from the largest blocker's size
(`RulesProgress.compileSeconds`), tuned with this page on an M-series Mac. iPhones may compile
more slowly.

If nothing ever gets blocked on a Mac, check Safari's compiler log:

```bash
/usr/bin/log show --last 10m --predicate 'process BEGINSWITH "com.apple.Safari.ContentBlocker"' | grep "Can't find extension"
```

That error means macOS lists another copy of Best Block, often a deleted archive build. Find them
with `lsregister -dump | grep "Best Block.app"`, remove each with `lsregister -u <path>`
(`lsregister` is in `/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/`),
then quit and reopen Safari.

## Site

The support and privacy pages (the App Store's support and privacy policy URLs) are in `site/` and
published to GitHub Pages by `.github/workflows/pages.yml`: https://www.nicovazquez.com/Best-Block/
