"""Build the BestBlock app icon (concept T3, "Pressed") for iOS and macOS.

`python3 build.py` writes the SVG sources to svg/, renders them with Quick Look (WebKit),
and installs the PNGs into both asset catalogs.

iOS ships three appearances (iOS 18+), so the icon follows the system theme like the app does:
  - Any (light): the app's light chassis, pale aluminium deck
  - Dark:        the app's original graphite chassis
  - Tinted:      greyscale; the system applies the user's tint
macOS gets an Icon Composer document (App/macOS/AppIcon.icon) with the light and dark chassis, so the
Dock icon follows the system theme on macOS 26+. The system draws the shape and shadow; glass is off so it
keeps the drawn look. For macOS 15, which can't switch app icons by theme, Xcode flattens the light version.
The Safari web extension gets the light tile for its icons, matching the app icon under macOS's Default icon style
(app icons follow the icon style setting, not Light/Dark mode, so a dark variant would mismatch), the dark tile
for the popup's logo in Dark mode, and the lit key in its ring for its toolbar button, in light and dark.
"""
import math
import pathlib
import shutil
import subprocess
import tempfile

HERE = pathlib.Path(__file__).parent
ROOT = HERE.parents[2]
IOS = ROOT / "App/iOS/Assets.xcassets/AppIcon.appiconset"
MAC_ICON = ROOT / "App/macOS/AppIcon.icon"
EXT = ROOT / "Extensions/WebExtension/Resources/images"
# The app shows the toolbar button in Safari Setup, where it explains what the button's states mean.
APP_CATALOGS = [ROOT / "App/iOS/Assets.xcassets", ROOT / "App/macOS/Assets.xcassets"]

PALETTES = {
    "dark": dict(g=("#3A3D45", "#1E2026"), hot="#E6007A", hot_top="#FF3D9A", hot_side="#7A0041",
                 tray="#16181C", glow=.6, legend="#FFFFFF"),
    "light": dict(g=("#F4F5F7", "#D9DCE1"), hot="#E6007A", hot_top="#FF4FA5", hot_side="#9C0052",
                  tray="#C9CDD4", glow=.22, legend="#FFFFFF"),
    "tinted": dict(g=("#1A1A1A", "#0A0A0A"), hot="#FFFFFF", hot_top="#FFFFFF", hot_side="#7A7A7A",
                   tray="#050505", glow=.25, legend="#111111"),
}

# Shield matching the app's master-key legend: domed top, straight flanks, soft point.
SHIELD = ("M50,15 C60,19.5 70,21.5 79,21.5 V48 C79,66 67,77.5 50,86 "
          "C33,77.5 21,66 21,48 V21.5 C30,21.5 40,19.5 50,15 Z")


def squircle(n=5, step=1):
    pts = []
    for i in range(0, 360, step):
        t = math.radians(i)
        c, s = math.cos(t), math.sin(t)
        x = 50 + 50 * math.copysign(abs(c) ** (2 / n), c)
        y = 50 + 50 * math.copysign(abs(s) ** (2 / n), s)
        pts.append(f"{x:.3f},{y:.3f}")
    return "M" + "L".join(pts) + "Z"


def art(p):
    """T3 on a 100×100 grid: a pressed, fully lit round key with an outline shield legend."""
    r, press, glow_boost, sw, sh = 33, .9, .6, 4.8, 28
    skirt = 6 * (1 - press) + 1
    cy = 50 - skirt / 2 + .5
    k = sh / 58
    glow = min(1, p["glow"] + glow_boost * .3)
    return f"""
  <defs>
    <linearGradient id="bg" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{p['g'][0]}"/><stop offset="1" stop-color="{p['g'][1]}"/></linearGradient>
    <linearGradient id="top" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{p['hot_top']}"/><stop offset="1" stop-color="{p['hot']}"/></linearGradient>
    <radialGradient id="dish" cx=".42" cy=".34" r=".7"><stop offset="0" stop-color="#fff" stop-opacity=".26"/><stop offset=".6" stop-color="#fff" stop-opacity="0"/></radialGradient>
    <linearGradient id="rim" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff" stop-opacity=".55"/><stop offset=".5" stop-color="#fff" stop-opacity="0"/></linearGradient>
    <filter id="glow" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="{5 + glow_boost * 3:.2f}"/></filter>
  </defs>
  <rect width="100" height="100" fill="url(#bg)"/>
  <circle cx="50" cy="{cy + skirt / 2 + 1:.2f}" r="{r + 6}" fill="{p['tray']}"/>
  <circle cx="50" cy="{cy + skirt:.2f}" r="{r + 2 + glow_boost * 3:.2f}" fill="{p['hot']}" opacity="{glow:.2f}" filter="url(#glow)"/>
  <circle cx="50" cy="{cy + skirt:.2f}" r="{r}" fill="{p['hot_side']}"/>
  <circle cx="50" cy="{cy:.2f}" r="{r}" fill="url(#top)"/>
  <circle cx="50" cy="{cy:.2f}" r="{r - 6}" fill="url(#dish)"/>
  <circle cx="50" cy="{cy:.2f}" r="{r - .8}" fill="none" stroke="url(#rim)" stroke-width="1.4"/>
  <g transform="translate(50 {cy:.2f}) scale({k:.5f}) translate(-50 -50.5)">
    <path d="{SHIELD}" fill="none" stroke="{p['legend']}" stroke-width="{sw / k:.4f}" stroke-linejoin="round"/>
  </g>"""


def ios_svg(p):
    # Full-bleed square: iOS applies its own mask.
    return (f'<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1024 1024">'
            f'<g transform="scale(10.24)">{art(p)}</g></svg>')


def ext_svg(p):
    # Safari extension icon (Settings → Extensions, the toolbar popup's logo): the app's tile,
    # squircle-clipped edge to edge with transparent corners.
    return (f'<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1024 1024">'
            f'<defs><clipPath id="tile"><path d="{squircle()}"/></clipPath></defs>'
            f'<g transform="scale(10.24)"><g clip-path="url(#tile)">{art(p)}</g></g></svg>')


def toolbar_svg(p):
    # Safari toolbar button: the app icon's key in its recessed ring, without the tile, in the
    # light or dark palette. Safari has no manifest key for theme icons, so the extension swaps
    # them itself (toolbar-icon.js).
    # Same proportions as art(): the ring is 6 units wider than the key, the shield is 28/66 of
    # the key's width and the stroke 4.8/66, so it reads as the same object at 16 px. Full colour,
    # so Safari shows it as is.
    r = 40                        # key radius; ring is r + 6, leaving room for the skirt
    cy = 48.5
    k = (28 / 66 * 2 * r) / 58    # shield height relative to the key, as in the app icon
    sw = 4.8 / 66 * 2 * r
    return f"""<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1024 1024">
  <defs>
    <linearGradient id="top" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{p['hot_top']}"/><stop offset="1" stop-color="{p['hot']}"/></linearGradient>
    <linearGradient id="rim" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff" stop-opacity=".5"/><stop offset=".5" stop-color="#fff" stop-opacity="0"/></linearGradient>
    <radialGradient id="dish" cx=".42" cy=".34" r=".7"><stop offset="0" stop-color="#fff" stop-opacity=".26"/><stop offset=".6" stop-color="#fff" stop-opacity="0"/></radialGradient>
    <clipPath id="tray"><circle cx="50" cy="50" r="{r + 6}"/></clipPath>
    <filter id="glow" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="3.5"/></filter>
  </defs>
  <g transform="scale(10.24)">
    <circle cx="50" cy="50" r="{r + 6}" fill="{p['tray']}"/>
    <circle cx="50" cy="50" r="{r + 5.6}" fill="none" stroke="#000" stroke-opacity=".12" stroke-width=".8"/>
    <circle cx="50" cy="{cy + 2:.2f}" r="{r + 2}" fill="{p['hot']}" opacity="{min(.7, p['glow'] + .3):.2f}" filter="url(#glow)" clip-path="url(#tray)"/>
    <circle cx="50" cy="{cy + 2:.2f}" r="{r}" fill="{p['hot_side']}"/>
    <circle cx="50" cy="{cy:.2f}" r="{r}" fill="url(#top)"/>
    <circle cx="50" cy="{cy:.2f}" r="{r - 6}" fill="url(#dish)"/>
    <circle cx="50" cy="{cy:.2f}" r="{r - .8}" fill="none" stroke="url(#rim)" stroke-width="1.4"/>
    <g transform="translate(50 {cy:.2f}) scale({k:.5f}) translate(-50 -50.5)">
      <path d="{SHIELD}" fill="none" stroke="#fff" stroke-width="{sw / k:.4f}" stroke-linejoin="round"/></g>
  </g>
</svg>"""


def ql(svg_text, tmp, name):
    """Render SVG text to a 1024 PNG with Quick Look (WebKit). Quick Look paints on white."""
    src = pathlib.Path(tmp) / f"{name}.svg"
    src.write_text(svg_text)
    subprocess.run(["qlmanage", "-t", "-s", "1024", "-o", tmp, str(src)], check=True, capture_output=True)
    return pathlib.Path(tmp) / f"{name}.svg.png"


def render(svg_path, png_path, opaque):
    """Opaque slots: render and flatten to RGB. Transparent slots: render once on black and once
    on white; alpha is 1 − (white − black), colour is the black render un-premultiplied by it."""
    svg = svg_path.read_text()
    with tempfile.TemporaryDirectory() as tmp:
        if opaque:
            out = ql(svg, tmp, "o")
            subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", str(out),
                            "-vf", "scale=1024:1024:flags=lanczos", "-pix_fmt", "rgb24", str(png_path)], check=True)
            return
        head, body = svg.split(">", 1)
        on = lambda c: f'{head}><rect width="1024" height="1024" fill="{c}"/>{body}'
        black, white = ql(on("#000"), tmp, "b"), ql(on("#fff"), tmp, "w")
        subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", str(white), "-i", str(black), "-filter_complex",
                        "[0]scale=1024:1024,format=gbrp[w];[1]scale=1024:1024,format=gbrp,split[b1][b2];"
                        "[w][b1]blend=all_expr='255-(A-B)',extractplanes=g[a];"
                        "[b2]format=rgb24[c];[c][a]alphamerge,format=rgba,unpremultiply=inplace=1",
                        "-frames:v", "1", "-pix_fmt", "rgba", str(png_path)], check=True)


def resize(src, dst, size, grey=False):
    desaturate = ",hue=s=0" if grey else ""
    subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", str(src),
                    "-vf", f"scale={size}:{size}:flags=lanczos{desaturate}", "-pix_fmt", "rgba", str(dst)], check=True)


# Two full-bleed layers, one shown per appearance. Icon Composer documents can't swap a layer's image
# by appearance, but they can hide one; a specialization with no appearance is the default.
MAC_ICON_JSON = """{
  "groups" : [
    {
      "layers" : [
        {
          "glass" : false,
          "hidden-specializations" : [ { "value" : true }, { "appearance" : "dark", "value" : false } ],
          "image-name" : "dark.png",
          "name" : "Dark"
        },
        {
          "glass" : false,
          "hidden-specializations" : [ { "value" : false }, { "appearance" : "dark", "value" : true } ],
          "image-name" : "light.png",
          "name" : "Light"
        }
      ],
      "shadow" : { "kind" : "none", "opacity" : 0 },
      "translucency" : { "enabled" : false, "value" : 0 }
    }
  ],
  "supported-platforms" : { "squares" : "shared" }
}
"""


def main():
    svg_dir, png_dir = HERE / "svg", HERE / "png"
    svg_dir.mkdir(exist_ok=True)
    png_dir.mkdir(exist_ok=True)

    sources = {f"ios-{m}": ios_svg(PALETTES[m]) for m in PALETTES}
    sources["extension-light"] = ext_svg(PALETTES["light"])
    sources["extension-dark"] = ext_svg(PALETTES["dark"])
    sources["toolbar"] = toolbar_svg(PALETTES["light"])
    sources["toolbar-dark"] = toolbar_svg(PALETTES["dark"])
    for name, svg in sources.items():
        path = svg_dir / f"{name}.svg"
        path.write_text(svg)
        render(path, png_dir / f"{name}.png", opaque=name.startswith("ios"))

    # iOS: one 1024 image per appearance.
    for old in IOS.glob("*.png"):
        old.unlink()
    for m in PALETTES:
        shutil.copy(png_dir / f"ios-{m}.png", IOS / f"icon-1024-{m}.png")
    (IOS / "Contents.json").write_text("""{
  "images" : [
    { "filename" : "icon-1024-light.png", "idiom" : "universal", "platform" : "ios", "size" : "1024x1024" },
    { "appearances" : [ { "appearance" : "luminosity", "value" : "dark" } ],
      "filename" : "icon-1024-dark.png", "idiom" : "universal", "platform" : "ios", "size" : "1024x1024" },
    { "appearances" : [ { "appearance" : "luminosity", "value" : "tinted" } ],
      "filename" : "icon-1024-tinted.png", "idiom" : "universal", "platform" : "ios", "size" : "1024x1024" }
  ],
  "info" : { "author" : "xcode", "version" : 1 }
}
""")

    # macOS 26+: the Icon Composer document, from the full-bleed iOS art.
    shutil.rmtree(MAC_ICON, ignore_errors=True)
    (MAC_ICON / "Assets").mkdir(parents=True)
    for m in ("light", "dark"):
        shutil.copy(png_dir / f"ios-{m}.png", MAC_ICON / "Assets" / f"{m}.png")
    (MAC_ICON / "icon.json").write_text(MAC_ICON_JSON)

    # Safari web extension: listing icons and toolbar glyphs, same filenames as manifest.json.
    for size in (48, 96, 128, 256, 512):
        resize(png_dir / "extension-light.png", EXT / f"icon-{size}.png", size)
    resize(png_dir / "extension-dark.png", EXT / "icon-dark-96.png", 96)
    for size in (16, 19, 32, 38, 48):
        resize(png_dir / "toolbar.png", EXT / f"toolbar-{size}.png", size)
        resize(png_dir / "toolbar-dark.png", EXT / f"toolbar-dark-{size}.png", size)

    safari_button_assets(png_dir)


def safari_button_assets(png_dir):
    """The toolbar button as app images, 24 pt, light and dark: `SafariButton`, and `SafariButtonGrey`
    for how Safari shows it on sites it can't access (baked in: SwiftUI colour filters don't reach
    every renderer)."""
    for asset, grey in (("SafariButton", False), ("SafariButtonGrey", True)):
        safari_button_asset(png_dir, asset, grey)


def safari_button_asset(png_dir, asset, grey):
    images = []
    for name, dark in (("toolbar", False), ("toolbar-dark", True)):
        for scale in (1, 2, 3):
            images.append((f"{name}@{scale}x.png", dark, scale))
    for catalog in APP_CATALOGS:
        folder = catalog / f"{asset}.imageset"
        shutil.rmtree(folder, ignore_errors=True)
        folder.mkdir(parents=True)
        entries = []
        for filename, dark, scale in images:
            resize(png_dir / f"{filename.split('@')[0]}.png", folder / filename, 24 * scale, grey)
            appearance = ('"appearances" : [ { "appearance" : "luminosity", "value" : "dark" } ], '
                          if dark else "")
            entries.append(f'    {{ {appearance}"filename" : "{filename}", "idiom" : "universal", "scale" : "{scale}x" }}')
        (folder / "Contents.json").write_text(
            '{\n  "images" : [\n' + ",\n".join(entries) + '\n  ],\n  "info" : { "author" : "xcode", "version" : 1 }\n}\n')


if __name__ == "__main__":
    main()
