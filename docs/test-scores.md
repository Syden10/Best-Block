# Adblock test-site scores

Measured on 2026-12-07 with `Scripts/score-test-sites.swift`. The script loads each site in a
WKWebView (Safari's engine) with Best Block's three content blockers applied (no web extensions,
so no website access needed), waits for the test to finish and reads the result from the page.

| Site | Score | Notes |
|---|---|---|
| adblock-tester.com | **100 / 100** | |
| obfusgated.com/tools/ad-block-test | **100 %** | Measured 2026-12-16 in Safari with Best Block on (the script's auto-click opens the wrong page there). |
| adblock.turtlecute.org | **98 %** (128 / 130) | Re-measured 2026-12-16 with the page's own test, in a visible window (it doesn't start off-screen). The two misses are its first-party "Ad script loading" baits, `/js/widget/ads.js` and `/js/pagead.js`: the lists allow first-party `ads.js` on purpose (`@@/js/ads.js|$script,~third-party` in AdGuard Base), because sites use such files to detect ad blockers. See below. |
| superadblocktest.com | **97 %** weighted (99 % raw, 477 / 482) | All modules at 100 % except Video Ads, plus one Ads host. See below. |
| canyoublockit.com/extreme-test | All ad slots removed | No numeric score. All four AdSense slots and their iframes, the pop-under/push networks (12ezo5v60, fvcwqkkqmuv, ybs2ffs7v…) and the VAST video tag are blocked. A plain "Advertisement" text label remains. |

## Hosts left unblocked on purpose

Blocking these breaks normal video playback on many sites, so Best Block (like EasyList and AdGuard) lets them through:

- `redirector.googlevideo.com`: YouTube/Google video delivery
- `ssl.p.jwpcdn.com`: the JW Player library itself (used by thousands of news/video sites)
- `dai.google.com`: Google Dynamic Ad Insertion. Content and ads arrive in one stream, so blocking it kills the video.
- `*.v.fwmrm.net` (FreeWheel): EasyList/AdGuard keep an exception so TV-network players (NBC, CBS, Channel 4…) still play.

The same goes for first-party ad-blocker bait files (`/js/ads.js`, `pagead.js` on the site's own
domain): blocking them everywhere triggers "ad blocker detected" walls, and blocking them only on a
test site would just game the test.

To get the video hosts too, add a site rule or put the hosts in `Resources/FilterLists/bestblock-extra-ads.txt`
(and, for FreeWheel, in a *different* blocker than the lists' exception, because exceptions only apply
inside their own content blocker).

## Re-running

```bash
# Build the three blockers' rules from the bundled lists
mkdir -p /tmp/bb-rules
(cd Packages/BestBlockKit && BESTBLOCK_DUMP_DIR=/tmp/bb-rules swift test --filter realLists)
swift Scripts/score-test-sites.swift /tmp/bb-rules <out-dir>
```

Snapshots and page text are written to `<out-dir>`.
