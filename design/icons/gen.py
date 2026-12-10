"""Generates BestBlock icon concepts as static SVG (viewBox 0 0 200 200).

`python3 gen.py` writes preview.html (for a local look) and one artboard per concept
under canvas/project/ for the design canvas.
"""
import math
import pathlib

OUT = pathlib.Path(__file__).parent


def f(x):
    return f"{x:.1f}".rstrip("0").rstrip(".")


def polar(r, a, cx=100, cy=104):
    return (cx + r * math.cos(a), cy + r * math.sin(a))


def pt(p):
    return f"{f(p[0])},{f(p[1])}"


# ---------- shared defs ----------

def tile_defs(top, bottom):
    return f"""<linearGradient id="tg" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{top}"/><stop offset="1" stop-color="{bottom}"/></linearGradient>
<radialGradient id="tglow" cx=".5" cy=".38" r=".62"><stop offset="0" stop-color="#fff" stop-opacity=".22"/><stop offset="1" stop-color="#fff" stop-opacity="0"/></radialGradient>
<linearGradient id="tsheen" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff" stop-opacity=".35"/><stop offset=".08" stop-color="#fff" stop-opacity=".06"/><stop offset=".5" stop-color="#fff" stop-opacity="0"/></linearGradient>"""


TILE = """<rect width="200" height="200" rx="45" fill="url(#tg)"/>
<rect width="200" height="200" rx="45" fill="url(#tglow)"/>
<rect x=".75" y=".75" width="198.5" height="198.5" rx="44.3" fill="none" stroke="url(#tsheen)" stroke-width="1.5"/>"""


def soft(id):
    return f'<filter id="{id}" x="-30%" y="-30%" width="160%" height="160%"><feGaussianBlur stdDeviation="2.4"/></filter>'


def bevel(id="bev", blur=2.2, scale=4.5, spec=0.9, exp=20, diffuse=1.18, elev=52):
    """Lights a shape as if it were sculpted: a soft bevel lit from the top left."""
    return f"""<filter id="{id}" x="-15%" y="-15%" width="130%" height="130%" color-interpolation-filters="sRGB">
<feGaussianBlur in="SourceAlpha" stdDeviation="{blur}" result="b"/>
<feDiffuseLighting in="b" surfaceScale="{scale}" diffuseConstant="{diffuse}" lighting-color="#fff" result="d"><feDistantLight azimuth="225" elevation="{elev}"/></feDiffuseLighting>
<feSpecularLighting in="b" surfaceScale="{scale}" specularConstant="{spec}" specularExponent="{exp}" lighting-color="#fff" result="s"><feDistantLight azimuth="225" elevation="{elev - 8}"/></feSpecularLighting>
<feComposite in="d" in2="SourceAlpha" operator="in" result="d2"/>
<feComposite in="s" in2="SourceAlpha" operator="in" result="s2"/>
<feBlend in="SourceGraphic" in2="d2" mode="multiply" result="m"/>
<feComposite in="m" in2="s2" operator="arithmetic" k2="1" k3="1"/>
</filter>"""


def shadow(id="ds", dy=2.5, blur=2.5, op=0.38, color="#000"):
    return f"""<filter id="{id}" x="-20%" y="-20%" width="140%" height="150%"><feDropShadow dx="0" dy="{dy}" stdDeviation="{blur}" flood-color="{color}" flood-opacity="{op}"/></filter>"""


# ---------- lion ----------

def lock(r1, r2, a, w, twist):
    """One flame-shaped lock of mane, curling clockwise."""
    p0 = polar(r1, a - w)
    p2 = polar(r1, a + w)
    tip = polar(r2, a + twist)
    c1 = polar(r1 + (r2 - r1) * 0.78, a - w * 1.05)
    c2 = polar(r1 + (r2 - r1) * 0.42, a + w * 0.95 + twist * 0.6)
    return f"M{pt(p0)} Q{pt(c1)} {pt(tip)} Q{pt(c2)} {pt(p2)} Z"


def mane_layer(n, r1, r2, offset, twist, which, longer_bottom=6):
    paths = []
    for i in range(n):
        if i % 2 != which:
            continue
        a = (i + offset) / n * 2 * math.pi - math.pi / 2
        w = math.pi / n * 1.32
        R = r2 + longer_bottom * max(0, math.sin(a)) - 3 * max(0, -math.sin(a))
        paths.append(lock(r1, R, a, w, twist))
    return " ".join(paths)


FACE = "M100,62 C116,62 130,68 136,80 C142,92 140,108 134,120 C128,134 116,148 100,152 C84,148 72,134 66,120 C60,108 58,92 64,80 C70,68 84,62 100,62 Z"
BRIDGE = "M93,66 C96,84 92,100 89,111 H111 C108,100 104,84 107,66 C103,64 97,64 93,66 Z"
MUZZLE = "M100,121 C92,116 79,118 77,129 C76,140 89,145 100,139 C111,145 124,140 123,129 C121,118 108,116 100,121 Z"
NOSE = "M88,111 C88,106 112,106 112,111 C112,118 105,123 100,124 C95,123 88,118 88,111 Z"
EYE_L = "M72,92 C80,90 88,92 93,98 C85,99 78,97 72,92 Z"
EYE_R = "M128,92 C120,90 112,92 107,98 C115,99 122,97 128,92 Z"
MOUTH = "M100,124 V131 M89,135 C95,139 100,136 100,131 C100,136 105,139 111,135"
BROW = "M68,88 C78,80 90,82 96,92 M132,88 C122,80 110,82 104,92"


def lion(c, scale=1.0, tx=0, ty=0, ids=("bev", "bevs", "ds")):
    """A lion head: two rings of curling mane locks, ears, a sculpted face."""
    bev, bevs, ds = ids
    out = [f'<g transform="translate({f(100 + tx)},{f(104 + ty)}) scale({scale}) translate(-100,-104)">']
    # Outer mane: alternate locks on two sublayers so each one gets its own bevel.
    out.append(f'<g filter="url(#{ds})"><path d="{mane_layer(16, 30, 84, 0, 0.2, 0)}" fill="{c["mane0"]}" filter="url(#{bev})"/></g>')
    out.append(f'<g filter="url(#{ds})"><path d="{mane_layer(16, 30, 84, 0, 0.2, 1)}" fill="{c["mane1"]}" filter="url(#{bev})"/></g>')
    out.append(f'<g filter="url(#{ds})"><path d="{mane_layer(14, 26, 64, 0.5, 0.22, 0, 4)}" fill="{c["mane2"]}" filter="url(#{bev})"/></g>')
    out.append(f'<g filter="url(#{ds})"><path d="{mane_layer(14, 26, 64, 0.5, 0.22, 1, 4)}" fill="{c["mane3"]}" filter="url(#{bev})"/></g>')
    # Ears.
    out.append(f'<g filter="url(#{ds})"><g filter="url(#{bev})"><circle cx="70" cy="70" r="11" fill="{c["face"]}"/><circle cx="130" cy="70" r="11" fill="{c["face"]}"/></g></g>')
    out.append(f'<circle cx="70.5" cy="70.5" r="5.5" fill="{c["inner"]}"/><circle cx="129.5" cy="70.5" r="5.5" fill="{c["inner"]}"/>')
    # Face.
    out.append(f'<g filter="url(#{ds})"><path d="{FACE}" fill="{c["face"]}" filter="url(#{bev})"/></g>')
    out.append(f'<path d="{BRIDGE}" fill="{c["bridge"]}" opacity=".55" filter="url(#{ids[0]}-soft)"/>')
    out.append(f'<path d="{MUZZLE}" fill="{c["muzzle"]}" filter="url(#{bevs})"/>')
    out.append(f'<path d="{BROW}" fill="none" stroke="{c["brow"]}" stroke-width="2" stroke-linecap="round" opacity=".35"/>')
    out.append(f'<path d="{EYE_L}" fill="{c["dark"]}"/><path d="{EYE_R}" fill="{c["dark"]}"/>')
    out.append(f'<circle cx="85" cy="94.6" r="1.3" fill="{c["eye"]}"/><circle cx="115" cy="94.6" r="1.3" fill="{c["eye"]}"/>')
    out.append(f'<path d="{NOSE}" fill="{c["dark"]}" filter="url(#{bevs})"/>')
    out.append(f'<path d="{MOUTH}" fill="none" stroke="{c["dark"]}" stroke-width="2.4" stroke-linecap="round"/>')
    out.append("</g>")
    return "\n".join(out)


GOLD = dict(mane0="#b8681a", mane1="#a65a14", mane2="#d98d26", mane3="#c97d1f", face="#f0bb4e", inner="#9a5514",
            bridge="#f7cf70", muzzle="#fbe3a8", brow="#a8641a", dark="#3b1d06", eye="#ffd56a")
PORCELAIN = dict(mane0="#c3d1ec", mane1="#b2c3e6", mane2="#dbe4f5", mane3="#cfdaf1", face="#f6f8fd", inner="#8ea3cf",
                 bridge="#ffffff", muzzle="#ffffff", brow="#7d90bb", dark="#14213f", eye="#9cc8ff")
OBSIDIAN = dict(mane0="#2a2d36", mane1="#22252d", mane2="#3a3e49", mane3="#323641", face="#4a4f5c", inner="#15171c",
                bridge="#5a606f", muzzle="#666c7c", brow="#15171c", dark="#0a0b0e", eye="#f3c14b")


# ---------- shield ----------

SHIELD = "M100,26 C120,36 140,40 160,40 C162,96 150,142 100,176 C50,142 38,96 40,40 C60,40 80,36 100,26 Z"


def scaled(path_d, s, cx=100, cy=100):
    return f'<path d="{path_d}" transform="translate({cx},{cy}) scale({s}) translate(-100,-100)"'


# ---------- concepts ----------

def c_gold_lion():
    defs = tile_defs("#1c2c55", "#060a16") + bevel() + bevel("bevs", blur=1.4, scale=2.5, spec=.6) + shadow()
    defs += '<radialGradient id="halo" cx=".5" cy=".5" r=".5"><stop offset="0" stop-color="#ffc566" stop-opacity=".38"/><stop offset="1" stop-color="#ffc566" stop-opacity="0"/></radialGradient>'
    body = TILE + '<circle cx="100" cy="104" r="96" fill="url(#halo)"/>' + lion(GOLD, 0.98)
    return defs, body


def c_porcelain_lion():
    defs = tile_defs("#4a8dff", "#1336b0") + bevel(spec=1.1, exp=30) + bevel("bevs", blur=1.4, scale=2.5, spec=.7) + shadow(op=.32, color="#061a5c")
    body = TILE + lion(PORCELAIN, 0.98)
    return defs, body


def c_obsidian_lion():
    defs = tile_defs("#2b2d33", "#08090b") + bevel(spec=1.4, exp=34, diffuse=1.35) + bevel("bevs", blur=1.4, scale=2.5, spec=.9) + shadow(op=.6)
    defs += '<radialGradient id="rim" cx=".3" cy=".2" r=".9"><stop offset="0" stop-color="#f3c14b" stop-opacity=".25"/><stop offset=".6" stop-color="#f3c14b" stop-opacity="0"/></radialGradient>'
    body = TILE + '<rect width="200" height="200" rx="45" fill="url(#rim)"/>' + lion(OBSIDIAN, 0.98)
    return defs, body


def c_lion_crest():
    defs = tile_defs("#0f2a6b", "#050d26") + bevel() + bevel("bevs", blur=1.2, scale=2, spec=.6) + shadow(op=.45)
    defs += bevel("bevrim", blur=3, scale=6, spec=1.2, exp=26, diffuse=1.25)
    defs += '<linearGradient id="enamel" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#1d4fd1"/><stop offset="1" stop-color="#0a2272"/></linearGradient>'
    body = TILE
    body += f'<g filter="url(#ds)"><path d="{SHIELD}" fill="#e3a93a" filter="url(#bevrim)"/></g>'
    body += scaled(SHIELD, 0.86, 100, 101) + ' fill="url(#enamel)"/>'
    body += scaled(SHIELD, 0.86, 100, 101) + ' fill="none" stroke="#000" stroke-opacity=".35" stroke-width="2.5"/>'
    body += lion(GOLD, 0.56, 0, -6)
    return defs, body


def c_block_lion():
    """A lion whose mane is made of rounded blocks."""
    defs = tile_defs("#ff9f5a", "#e04a2f") + bevel(spec=1, exp=24) + bevel("bevs", blur=1.4, scale=2.5, spec=.6) + shadow(op=.3, color="#5a1404")
    body = TILE
    blocks = []
    for ring, (n, r, s, col) in enumerate([(10, 62, 34, "#fff3e6")]):
        layer = []
        for i in range(n):
            a = (i + ring * 0.5) / n * 2 * math.pi - math.pi / 2
            x, y = polar(r, a)
            layer.append(f'<rect x="{f(x - s / 2)}" y="{f(y - s / 2)}" width="{s}" height="{s}" rx="{s * .3:.1f}" transform="rotate({f(math.degrees(a))} {f(x)} {f(y)})"/>')
        blocks.append(f'<g filter="url(#ds)"><g fill="{col}" filter="url(#bev)">{"".join(layer)}</g></g>')
    face = dict(GOLD, face="#ffffff", bridge="#fff6ec", muzzle="#fff0e0", inner="#f3d2bd", brow="#e07a50", dark="#5a1d0a", eye="#ffcf7a")
    lion_svg = lion(face, 1.0)
    # Drop the curling mane from the face-only lion: keep ears and face.
    lines = lion_svg.split("\n")
    face_only = "\n".join([lines[0]] + lines[5:])
    body += "".join(blocks) + face_only
    return defs, body


def c_extruded_shield():
    defs = tile_defs("#5aa0ff", "#1a3fc4") + shadow(dy=6, blur=6, op=.4, color="#04145a")
    defs += bevel("bev", blur=3, scale=5, spec=1.1, exp=28, diffuse=1.15)
    defs += '<linearGradient id="face" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#ffffff"/><stop offset="1" stop-color="#d6e4ff"/></linearGradient>'
    body = TILE
    depth = "".join(f'<path d="{SHIELD}" transform="translate(0,{f(i * 1.1)})" fill="{c}"/>' for i, c in
                    [(10, "#0c2b8f"), (9, "#0f3399"), (8, "#123aa3"), (7, "#1541ad"), (6, "#1847b5"), (5, "#1b4dbd"), (4, "#1f54c4"), (3, "#235bcb"), (2, "#2762d1"), (1, "#2c69d8")])
    body += f'<g filter="url(#ds)">{depth}<path d="{SHIELD}" fill="url(#face)" filter="url(#bev)"/></g>'
    # Lion face mark pressed into the shield.
    body += f'<g opacity=".95">{lion_mark("#1d4fd1", 0.5, 0, -2)}</g>'
    return defs, body


def lion_mark(color, scale, tx, ty, face="#fff"):
    """A one-color lion: mane outline, face cut-outs. Used as an engraved mark."""
    s = [f'<g transform="translate({f(100 + tx)},{f(104 + ty)}) scale({scale}) translate(-100,-104)" fill="{color}">']
    s.append(f'<path d="{mane_layer(16, 30, 84, 0, 0.2, 0)} {mane_layer(16, 30, 84, 0, 0.2, 1)}"/>')
    s.append(f'<circle cx="70" cy="70" r="11" stroke="{face}" stroke-width="3"/><circle cx="130" cy="70" r="11" stroke="{face}" stroke-width="3"/>')
    s.append(f'<path d="{FACE}" fill="{face}"/>')
    s.append(f'<path d="{EYE_L}"/><path d="{EYE_R}"/><path d="{NOSE}"/>')
    s.append(f'<path d="{MOUTH}" fill="none" stroke="{color}" stroke-width="3" stroke-linecap="round"/>')
    s.append("</g>")
    return "\n".join(s)


def c_glass_stack():
    defs = tile_defs("#0b1330", "#04060f") + shadow(dy=4, blur=5, op=.5)
    defs += '<linearGradient id="g1" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#7cc4ff" stop-opacity=".9"/><stop offset="1" stop-color="#2b6dff" stop-opacity=".55"/></linearGradient>'
    defs += '<linearGradient id="g2" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#b59cff" stop-opacity=".85"/><stop offset="1" stop-color="#6a3dff" stop-opacity=".5"/></linearGradient>'
    defs += '<linearGradient id="g3" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#ffffff" stop-opacity=".55"/><stop offset="1" stop-color="#ffffff" stop-opacity=".12"/></linearGradient>'
    defs += '<linearGradient id="edge" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#fff"/><stop offset=".5" stop-color="#fff" stop-opacity=".15"/><stop offset="1" stop-color="#fff" stop-opacity=".6"/></linearGradient>'
    body = TILE
    body += scaled(SHIELD, .8, 82, 92) + ' fill="url(#g2)"/>'
    body += scaled(SHIELD, .8, 118, 100) + ' fill="url(#g1)"/>'
    body += f'<g filter="url(#ds)">' + scaled(SHIELD, .86, 100, 108) + ' fill="url(#g3)" stroke="url(#edge)" stroke-width="2"/></g>'
    body += f'<g filter="url(#ds)">{lion_mark("#ffffff", .42, 0, 6, face="#1b2a66")}</g>'
    return defs, body


CONCEPTS = [
    ("GoldLion", "Gold lion", c_gold_lion),
    ("PorcelainLion", "Porcelain lion", c_porcelain_lion),
    ("ObsidianLion", "Obsidian lion", c_obsidian_lion),
    ("LionCrest", "Lion crest", c_lion_crest),
    ("BlockLion", "Block lion", c_block_lion),
    ("ShieldMark", "Sculpted shield", c_extruded_shield),
    ("GlassStack", "Glass stack", c_glass_stack),
]


def icon_svg(fn, size, uid):
    defs, body = fn()
    defs += soft("bev-soft")
    # Unique ids per icon so several can share one page.
    import re
    ids = set(re.findall(r'id="([^"]+)"', defs))
    for i in sorted(ids, key=len, reverse=True):
        defs = defs.replace(f'id="{i}"', f'id="{uid}-{i}"')
        defs = defs.replace(f'url(#{i})', f'url(#{uid}-{i})')
        body = body.replace(f'url(#{i})', f'url(#{uid}-{i})')
    return f'<svg viewBox="0 0 200 200" width="{size}" height="{size}" aria-hidden="true"><defs>{defs}</defs>{body}</svg>'


def preview(concepts=None, name="preview.html"):
    cards = []
    for key, name_, fn in concepts or CONCEPTS:
        cards.append(f'<figure><div class="big">{icon_svg(fn, 300, key + "a")}</div><div class="sm">{icon_svg(fn, 64, key + "b")}{icon_svg(fn, 32, key + "c")}</div><figcaption>{name_}</figcaption></figure>')
    html = f"""<!doctype html><meta charset="utf-8"><style>body{{margin:0;padding:30px;background:#ececf0;font:14px -apple-system}}
.grid{{display:grid;grid-template-columns:repeat(3,320px);gap:30px}}figure{{margin:0}}.big svg{{filter:drop-shadow(0 12px 20px rgba(0,0,0,.25))}}
.sm{{display:flex;gap:12px;align-items:end;margin-top:8px}}figcaption{{font-weight:600;margin-top:6px}}</style><div class="grid">{''.join(cards)}</div>"""
    (OUT / name).write_text(html)



def export_svgs(concepts=None, folder="svg"):
    d = OUT / folder
    d.mkdir(exist_ok=True)
    for key, name, fn in concepts or CONCEPTS:
        svg = icon_svg(fn, 1024, key).replace('<svg ', '<svg xmlns="http://www.w3.org/2000/svg" ', 1).replace(' aria-hidden="true"', "")
        (d / f"{key}.svg").write_text(svg)


# ---------- round 2 ----------

GUARD_FACE = "M100,60 C112,66 124,68 136,68 C138,104 128,134 100,154 C72,134 62,104 64,68 C76,68 88,66 100,60 Z"


def c_gold_on_blue():
    defs = tile_defs("#3f86ff", "#1236b5") + bevel() + bevel("bevs", blur=1.4, scale=2.5, spec=.6) + shadow(op=.4, color="#061a5c")
    defs += '<radialGradient id="halo" cx=".5" cy=".5" r=".5"><stop offset="0" stop-color="#bfe0ff" stop-opacity=".45"/><stop offset="1" stop-color="#bfe0ff" stop-opacity="0"/></radialGradient>'
    return defs, TILE + '<circle cx="100" cy="104" r="92" fill="url(#halo)"/>' + lion(GOLD, 0.98)


def c_guardian():
    """The lion's face is the shield."""
    defs = tile_defs("#1a2a57", "#050913") + bevel() + bevel("bevs", blur=1.4, scale=2.5, spec=.6) + shadow(op=.5)
    g = lion(GOLD, 1.02).replace(FACE, GUARD_FACE)
    return defs, TILE + g


def c_blue_blocks():
    defs = tile_defs("#4d90ff", "#1438b8") + bevel(spec=1.1, exp=26) + bevel("bevs", blur=1.4, scale=2.5, spec=.6) + shadow(op=.35, color="#061a5c")
    blocks = []
    for i in range(10):
        a = i / 10 * 2 * math.pi - math.pi / 2
        x, y = polar(62, a)
        blocks.append(f'<rect x="{f(x - 17)}" y="{f(y - 17)}" width="34" height="34" rx="10" transform="rotate({f(math.degrees(a))} {f(x)} {f(y)})"/>')
    body = TILE + f'<g filter="url(#ds)"><g fill="#dfe8fb" filter="url(#bev)">{"".join(blocks)}</g></g>'
    lines = lion(PORCELAIN, 1.0).split("\n")
    return defs, body + "\n".join([lines[0]] + lines[5:])


def c_tonal():
    """The lion pressed into the tile, same blue: quiet and very Apple."""
    defs = tile_defs("#3d84ff", "#1a43c8") + bevel(blur=2.6, scale=5, spec=1.0, exp=26, diffuse=1.25) + shadow(dy=3, blur=3, op=.35, color="#0a2a8a")
    mark = lion_mark("#2f6ff2", .92, 0, 0, face="#3a7cff")
    return defs, TILE + f'<g filter="url(#ds)"><g filter="url(#bev)">{mark}</g></g>'


def c_crest2():
    defs = tile_defs("#132f75", "#040a1f") + bevel() + bevel("bevs", blur=1.2, scale=2, spec=.6) + shadow(op=.5)
    defs += bevel("bevrim", blur=3.4, scale=7, spec=1.3, exp=28, diffuse=1.3)
    defs += '<radialGradient id="enamel" cx=".5" cy=".35" r=".7"><stop offset="0" stop-color="#2a63f0"/><stop offset="1" stop-color="#0a1f68"/></radialGradient>'
    big = "M100,14 C124,26 148,30 172,30 C174,98 160,152 100,190 C40,152 26,98 28,30 C52,30 76,26 100,14 Z"
    body = TILE + f'<g filter="url(#ds)"><path d="{big}" fill="#e2a838" filter="url(#bevrim)"/></g>'
    body += f'<path d="{big}" transform="translate(100,101) scale(.87) translate(-100,-101)" fill="url(#enamel)"/>'
    body += lion(GOLD, 0.7, 0, -4)
    return defs, body


def c_glass_lion():
    defs = tile_defs("#6aa8ff", "#2a3fd0") + shadow(dy=5, blur=6, op=.35, color="#0a1a6a")
    defs += '<linearGradient id="glass" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff" stop-opacity=".62"/><stop offset="1" stop-color="#fff" stop-opacity=".18"/></linearGradient>'
    defs += '<linearGradient id="edge" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#fff"/><stop offset=".5" stop-color="#fff" stop-opacity=".2"/><stop offset="1" stop-color="#fff" stop-opacity=".7"/></linearGradient>'
    defs += '<radialGradient id="blob1" cx=".5" cy=".5" r=".5"><stop offset="0" stop-color="#ff9ad5" stop-opacity=".9"/><stop offset="1" stop-color="#ff9ad5" stop-opacity="0"/></radialGradient>'
    defs += '<radialGradient id="blob2" cx=".5" cy=".5" r=".5"><stop offset="0" stop-color="#5ff0ff" stop-opacity=".8"/><stop offset="1" stop-color="#5ff0ff" stop-opacity="0"/></radialGradient>'
    body = TILE + '<circle cx="58" cy="150" r="70" fill="url(#blob1)"/><circle cx="150" cy="56" r="70" fill="url(#blob2)"/>'
    shape = lion_mark("#fff", .95, 0, 0, face="#fff")
    # A frosted lion silhouette: mane + face as one glass piece, features cut in color.
    sil = f'<g filter="url(#ds)"><g fill="url(#glass)" stroke="url(#edge)" stroke-width="1.6"><path d="{mane_layer(16, 30, 84, 0, 0.2, 0)} {mane_layer(16, 30, 84, 0, 0.2, 1)}" transform="translate(100,104) scale(.95) translate(-100,-104)"/></g></g>'
    face = f'<g transform="translate(100,104) scale(.95) translate(-100,-104)"><circle cx="70" cy="70" r="11" fill="#fff" fill-opacity=".85"/><circle cx="130" cy="70" r="11" fill="#fff" fill-opacity=".85"/><path d="{FACE}" fill="#fff" fill-opacity=".92"/><path d="{EYE_L}" fill="#1d3aa8"/><path d="{EYE_R}" fill="#1d3aa8"/><path d="{NOSE}" fill="#1d3aa8"/><path d="{MOUTH}" fill="none" stroke="#1d3aa8" stroke-width="2.6" stroke-linecap="round"/></g>'
    return defs, body + sil + f'<g filter="url(#ds)">{face}</g>'


CONCEPTS2 = [
    ("GoldOnBlue", "Gold lion, app blue", c_gold_on_blue),
    ("Guardian", "Guardian", c_guardian),
    ("BlueBlocks", "Block lion, blue", c_blue_blocks),
    ("Tonal", "Tonal emboss", c_tonal),
    ("Crest2", "Lion crest II", c_crest2),
    ("GlassLion", "Glass lion", c_glass_lion),
]


if __name__ == "__main__":
    preview()
    export_svgs()
    preview(CONCEPTS2, "preview2.html")
    export_svgs(CONCEPTS2, "svg2")
