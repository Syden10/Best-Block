# Adblock test-site scores

Measured on 2026-12-07 with `Scripts/score-test-sites.swift`. The script loads each site in a
WKWebView (Safari's engine) with Best Block's three content blockers applied (no web extensions,
so no website access needed), waits for the test to finish and reads the result from the page.

| Site | Score | Notes |
|---|---|---|
| adblock-tester.com | **100 / 100** | |
| adblock.turtlecute.org | **126 / 126 probes blocked** | The page's own test doesn't start in an off-screen WebView, so its exact probes (`https://<host>/fakepage.html`, no-cors fetch from the page) were run instead. With no blocker: 3 / 126. |
| superadblocktest.com | **97 %** weighted (99 % raw, 477 / 482) | All modules at 100 % except Video Ads, plus one Ads host. See below. |
| canyoublockit.com/extreme-test | All ad slots removed | No numeric score. All four AdSense slots and their iframes, the pop-under/push networks (12ezo5v60, fvcwqkkqmuv, ybs2ffs7v…) and the VAST video tag are blocked. A plain "Advertisement" text label remains. |

## Hosts left unblocked on purpose

Blocking these breaks normal video playback on many sites, so Best Block (like EasyList and AdGuard) lets them through:

- `redirector.googlevideo.com`: YouTube/Google video delivery
- `ssl.p.jwpcdn.com`: the JW Player library itself (used by thousands of news/video sites)
- `dai.google.com`: Google Dynamic Ad Insertion. Content and ads arrive in one stream, so blocking it kills the video.
- `*.v.fwmrm.net` (FreeWheel): EasyList/AdGuard keep an exception so TV-network players (NBC, CBS, Channel 4…) still play.

To get these too, add a site rule or put the hosts in `Resources/FilterLists/bestblock-extra-ads.txt`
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
