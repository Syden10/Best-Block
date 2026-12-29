---
name: filter-lists
description: Refresh Best Block's bundled filter lists, or add, remove or move a filter list between sections and content blockers. Use when the user asks to update lists, add a regional or new list, or when a blocker goes over Safari's 150k rule limit.
---

# Filter lists

Lists are declared in `Resources/FilterLists/sources.tsv` (tab-separated):
`section  file  url|bundled  [languages]`.

- **section** (`RuleSection`): `cookies`, `ads`, `annoyances`, `trackers`, `trackersExtra`, `malware`.
  It decides the content blocker (`RuleSection.blocker`) and the per-site switch.
- **file**: logical name ending in `.txt`. Third-party lists are stored as `<file>.lzfse`.
- **url**: must be HTTPS. `bundled` = Best Block's own list, kept as plain `<file>` and never downloaded.
- **languages**: optional, comma-separated (`es,pt`). Regional lists load only for those users.

## Refresh the bundled baseline

```bash
Scripts/fetch-filter-lists.sh
```
It downloads every remote list, rejects HTML error pages and lists whose rule count halved or
more than doubled, and writes `<file>.lzfse`. It exits non-zero if any list failed (the previous
copy is kept). If a size change is genuine (check the list's changelog or repo), rerun with
`FORCE=1`. Then run the full tests (`everyBundledListPasses` rejects rules that apply to every
site, the same check the app runs on downloads):
```bash
cd Packages/BestBlockKit && swift test
```
`realListsFitAndCompile` must pass: every blocker under 150,000 rules and accepted by WebKit.
Update the rule counts table in `docs/how-it-works.md` (`BESTBLOCK_DUMP_DIR` + `CompileStats` give the numbers,
or count rules in the dumped JSON).

## Add a list

1. Pick the section by what the list blocks. Exceptions in a list only affect rules in the
   same blocker, so keep a list's exceptions with what they cancel.
2. Add the line to `sources.tsv`, run `Scripts/fetch-filter-lists.sh`.
3. Run the full tests. If a blocker is over the limit, prefer moving a whole section to a
   blocker with room (as `trackersExtra` lives in Security) over dropping rules.
4. Credit the maintainer: the About text in `App/Shared/Views/SettingsView.swift` and `README.md`.
   Check the list's license is compatible with GPL-3.0.

## Remove a list

Delete its line and its `.lzfse`. Installed apps clean up their downloaded copy on next launch
(`FilterListStore.removeObsoleteLists`).

## Our own rules

`bestblock-extra-{cookies,ads,annoyances,privacy}.txt` are plain text in AdGuard syntax. Edit them
directly; they're bundled only (never downloaded), so changes ship with the next app version.

Page frozen because a hidden cookie notice locked scrolling? Leave the notice visible there: add
`site.com#$#body { overflow: auto !important; }` to `bestblock-extra-cookies.txt` (`CookieRules`
turns it into an exception), or `#@#selector` to stop hiding a notice on every site.
