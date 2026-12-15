---
name: design-language
description: Best Block's keyboard design language (keys, colours, light and dark, motion, wording). Use before adding or changing any SwiftUI view, colour, animation or UI text in the app, and when reviewing UI changes.
---

# Design language

Read `DESIGN.md` at the repository root first: it is the reference. This skill is the checklist.

## Before writing UI code

1. Find the nearest existing piece and reuse it: `CategoryKey`, `DashedKey`, `RowLabel`,
   `IconBadge`, `SiteBadge`, `StatusPill`, `CategoryToggle`, `.sheetTitle`, `.sheetActions`,
   `.keycapBackground()`, `Metrics`. New shared pieces go in `App/Shared/Design`.
2. Colours come from `KeyTheme.of(scheme)` or `Keycap`. Need a new one? Add a token to
   `KeyTheme` with a dark **and** a light value. No hex or `Color.white.opacity` in views.
3. Text and tints use `Keycap.accent`; fills behind white text use `Keycap.magenta`.
4. Animations use `KeyMotion` (`press`, `release`, `light`). No springs on keys.

## Before saying it's done

- [ ] Rendered in dark **and** light with the `ui-snapshots` skill, and looked at every image the
      change affects (iPhone too, if the layout differs there).
- [ ] Text contrast ≥ 4.5:1 in both themes (3:1 for 18 pt+ or bold 14 pt+).
- [ ] Nothing shifts when a state toggles (fixed line counts, both labels laid out).
- [ ] VoiceOver: keys and custom controls have a label, a value and the right traits;
      decorative images are hidden.
- [ ] Words: sentence case, plain, short; "tap" on iPhone and "click" on the Mac.
- [ ] No remote images or favicons.
- [ ] A new screen or sheet has a `capture` in `Snapshot.run`.
