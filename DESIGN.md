# Best Block design language

The app is drawn as a small keyboard. One big round key turns all protection on or off; one
square key per category; the keys sit in a recessed tray on a keyboard case. A key that is on
sits pressed down and lit. This file is the reference for anyone, person or agent, changing the UI.
Code lives in `App/Shared/Design`: `Theme.swift` (colours, appearance), `Keycaps.swift` (keys,
motion), `Components.swift` (rows, badges, sheet chrome).

## Colour

**Never write a raw colour in a view.** Use a token, or add one to `KeyTheme` with both a dark and
a light value. Raw hex lives only in `Theme.swift`.

| Token | Use |
|---|---|
| `KeyTheme.of(scheme)` | Every surface: `chassis` (case, behind screens and sheets), `tray`, key tops and sides, `legend` (text on keys), `chip`, `dashed`, the Mac's screen tabs (`tab…`), sheet bars (`bar`, `barBottom`) |
| `Keycap.magenta` | Brand pink for **fills**: lit keys, switches, the selected segment, prominent buttons with white text |
| `Keycap.glow` | The backlight and the lit-key shadow |
| `Keycap.accent` | **Text and tint**: button titles, links, selected tab. Brand magenta fails 4.5:1 as text on both themes, so `accent` shifts per appearance |
| `FilterCategory.tint`, system colours | Icon badges and status pills only |

Contrast: all text meets WCAG AA (4.5:1, or 3:1 for 18 pt+). Check both themes when picking a
colour. Known traps: magenta text on the dark case, red on red (system destructive dialogs, so
`RemoveSitesSheet` is our own sheet), system green or red text on its own tint (`StatusPill`
mixes it towards the label colour).

## Light and dark

- Dark is the original design and the default. Light, Dark and Match System are all supported.
- Every change is checked in both: the `ui-snapshots` skill renders every screen in each.
- The appearance is applied to the whole window (`appAppearance`), never with
  `preferredColorScheme`: see the comments there for the Mac and iPhone bugs that avoids.
- Colours that must follow the app's own theme setting use `Color(light:dark:)`, not asset catalogs.

## Keys

- **Main key** (`MasterKey`): round, 176 pt. Its backlight follows `AppModel.backlight`: only fully
  bright with every category on. Pressed down 7 pt when on.
- **Category key** (`CategoryKey`): rounded square (18 pt corners, continuous), at least 108 pt
  tall. Symbol top-left, title, one-line detail. Pressed down 4 pt and lit magenta when on.
- **Dashed key** (`DashedKey`): an action, not a switch ("Allow a site").
- A key has a top and a *skirt* (its side, darker towards the bottom). The skirt stays fixed to
  the case; the top and its legend move down together. Shadows shrink as the key goes down.
- **Readout** (`RuleReadout`): a recessed capsule on the tray colour under the main key, like a
  keyboard's small display. The active rule count in `accent` (with "of N" when some categories
  are off), then an `IndicatorLight` for YouTube. An indicator is magenta with a little glow when
  on and `ledOff` (an unlit key) when off; it never moves or disappears. Messages (off,
  preparing) take the readout's place in the same fixed-height slot.
- **Loading status** (`RulesLoadingStatus`): two small fixed lines under the backlight meter. The
  first says what an update is doing; the second asks to keep the app open, only while quitting
  would stop it ("Don't quit Best Block yet." on the Mac, where closing the window is fine).
- **Status rows** (`SafariExtensionsRow`): the whole row is tappable and goes straight to where the fix is (Safari's extension settings); a walkthrough, if any, is a small link in the footer.
  When nothing needs doing it says so quietly ("✓ Ready" in `accent`, with a chevron); when
  something does, the subtitle names it in `Keycap.attention` and a magenta "Turn On…" capsule
  asks. Never a dead-end status.
- Key titles are short enough for one line (`keyTitle`: "Malware", not "Malware & Phishing").
- Keys are buttons with `.isToggle`, a label, and an On/Off value for VoiceOver.

## Motion

Use `KeyMotion`, never a new animation in a view:

- `press`: 80 ms ease-out, a key bottoming out.
- `release`: 220 ms, quick start and soft landing.
- `light`: 400 ms, colour and backlight fade rather than blink.
- **No springs on keys**: nothing overshoots. (The Mac's screen tabs and theme picker slide their
  selection, which is the one place a spring is allowed.)
- `KeyPressStyle` holds a key down until its action lands, so it settles once with no bounce.
- Haptics: `KeyMotion.feedback` on every key toggle.
- Layout never jumps when state changes: text that toggles keeps a fixed line count
  (`lineLimit(_, reservesSpace: true)`), and both words of a toggled legend are always laid out.

## Screens and rows

- Three screens: Protection, Sites, Settings (`Screen`). Tabs at the top on the Mac
  (`ScreenTabs`, Liquid Glass on macOS 26), a tab bar on iPhone.
- Forms are `.formStyle(.grouped)` on `.keycapBackground()`.
- Rows: `RowLabel` (icon, title, optional subtitle) with `IconBadge` or `SiteBadge`, sized by
  `Metrics` (26 pt badges on the Mac, 30 pt on iPhone).
- Sheets use `.sheetTitle` and `.sheetActions`, so the Mac draws them on the sheet's own background
  instead of the system bar. Mac sheets have a fixed size.
- Buttons are capsules on the Mac (`buttonShape`).
- `SiteBadge` draws a site's initial locally. **Never load favicons** or any remote image: the
  app makes no network requests except filter lists.

## Words

- Sentence case everywhere except button titles and screen titles, which follow platform
  convention ("Add Site…", "Remove All…").
- Plain words, no jargon: "Trackers", not "Privacy list"; "Allow a site", not "Whitelist".
- Short. Explain what happens, not how it works ("Safari applies the rules itself, so Best Block
  never sees the pages you visit.").
- "Tap" on iPhone, "click" on the Mac.

## Platforms

- iPhone: two category keys per row (adaptive grid, 120 pt minimum); Mac: 140 pt minimum.
- The main key and the keys sit side by side when there is room (`ViewThatFits`), stacked otherwise.
- Check iPhone layouts as well as the Mac's (see the `ui-snapshots` skill).
