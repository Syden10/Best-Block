<div align="center">

<img src="docs/images/icon.png" width="128" alt="Best Block icon">

# Best Block

**One key to block ads, trackers and malware in Safari.**

A free, open-source ad blocker for iPhone, iPad and Mac.

<a href="https://apps.apple.com/app/best-block/id6848186042"><img src="docs/images/app-store-badge.svg" height="48" alt="Download on the App Store"></a>

iPhone and iPad (iOS 18+) · Mac (macOS 15+) coming soon · GPL-3.0

<br>

<img src="docs/images/hero.png" alt="Best Block on Mac and iPhone">

</div>

## What it blocks

- **Ads**, pop-ups and banners
- **Annoyances** like cookie notices and sign-up prompts
- **Trackers** and analytics that follow you from site to site
- **Malware** and phishing sites
- **YouTube ads**, on youtube.com and in videos embedded on other sites

Want to support a site? Allow it, or switch off only the category it needs, from the app or from
the Best Block button in Safari's toolbar.

## Ad block test scores

**100 / 100** on [adblock-tester.com](https://adblock-tester.com/)

<img src="docs/images/score-adblock-tester.png" width="500" alt="adblock-tester.com: 100 points out of 100">

**100%** on the [Obfusgated ad block test](https://obfusgated.com/tools/ad-block-test)

<img src="docs/images/score-obfusgated.png" width="220" alt="Obfusgated ad block test: 100%">

## Private by design

- Safari applies the rules itself: the three content blockers never see the pages you visit.
- The YouTube extension can only see youtube.com.
- No accounts, no analytics, no tracking. The app only goes online to update filter lists.

More than 350,000 rules from open filter lists, updated daily. Details in
[docs/how-it-works.md](docs/how-it-works.md).

## Turn it on

- **iPhone and iPad:** Settings → Apps → Safari → Extensions → turn on every Best Block item.
- **Mac:** Safari → Settings → Extensions → tick every Best Block item.

For the Best Block extension, allow youtube.com and set other websites to Ask.

## Build from source

```bash
brew install xcodegen
xcodegen generate
open BestBlock.xcodeproj   # BestBlock-iOS or BestBlock-macOS
```

Xcode asks you to trust the SafariConverterLib build plugin on the first build. Tests:
`cd Packages/BestBlockKit && swift test`. Contributor notes are in [AGENTS.md](AGENTS.md).

## Credits

Filter lists from [AdGuard](https://github.com/AdguardTeam/AdguardFilters),
[EasyList and EasyPrivacy](https://easylist.to), [Peter Lowe](https://pgl.yoyo.org/adservers/),
[URLhaus and Phishing Filter](https://gitlab.com/malware-filter), [uBlock Origin](https://github.com/uBlockOrigin/uAssets)
and [Dandelion Sprout](https://github.com/DandelionSprout/adfilt). Rule conversion by AdGuard's
[SafariConverterLib](https://github.com/AdguardTeam/SafariConverterLib).

## Contact

Questions, bugs or a site that breaks? Email me, or see the [support page](https://www.nicovazquez.com/Best-Block/).

<a href="mailto:heynicov@gmail.com?subject=Best%20Block"><img src="docs/images/contact-button.svg" height="40" alt="Contact"></a>

## License

[GPL-3.0](LICENSE)
