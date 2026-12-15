---
name: youtube-ads
description: Fix or improve YouTube ad blocking in Best Block's Safari web extension when YouTube changes its player data, endpoints or ad UI. Use when ads show on youtube.com or in embedded YouTube players, or when YouTube playback breaks with the extension on.
---

# YouTube ad blocking

Files in `Extensions/WebExtension/Resources/`:

| File | World | Role |
|---|---|---|
| `youtube.js` | MAIN (page) | Strips ad fields from player data before the player reads it; skips ads that still play |
| `youtube-gate.js` | isolated | Asks the background page if YouTube blocking is on for the top site; flags `<html data-bestblock-yt="off">` |
| `youtube.css` | isolated | Hides leftover ad UI unless flagged off |
| `background.js` | extension | Relays the on/off check to the native app, cached 15 s |

## How `youtube.js` works (cheapest layer first)

1. `ytInitialPlayerResponse` / `ytInitialData` setters prune ad keys (`AD_KEYS`) and ad renderers (`AD_RENDERERS`).
2. `JSON.parse` is wrapped; only strings matching `AD_MARKER` are pruned.
3. `Response.prototype.json/text` are wrapped for `/youtubei/v1/(player|next|browse|search|reel)`.
4. Fallback: on `loadedmetadata`/`play`/`timeupdate`, if the player has `.ad-showing`, mute, seek to the end and click Skip.

## When YouTube changes

1. Find the new field or renderer name: in Safari's Web Inspector on youtube.com, look at the
   `/youtubei/v1/player` and `/next` responses for keys containing `ad`, `promoted`, `sponsor`.
2. Add new keys to `AD_KEYS` / `AD_RENDERERS`, and a marker to `AD_MARKER` if needed. Add new
   ad UI elements to `youtube.css`.
3. New endpoint? Add it to `AD_ENDPOINTS`.

## Constraints

- Leave no globals and don't change native functions' observable behaviour beyond pruning:
  YouTube looks for both to detect blockers.
- Keep wrappers cheap: they run on every `JSON.parse` on the page. Check the type and length
  before any scan; never stringify unless the URL matched.
- Respect `isOff()` everywhere, so per-site exceptions work for embedded players.
- No new permissions. Host access stays youtube.com / youtube-nocookie.com.
- `node --check` every edited file (the hook does it). Manual test: watch a few videos on
  youtube.com and an embedded video on another site, on macOS Safari, with the extension allowed.
