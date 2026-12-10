"""An original leaping lion, built from tapered limbs and soft masses (viewBox 0 0 200 200)."""
import math, pathlib, sys
sys.path.insert(0, str(pathlib.Path(__file__).parent))
OUT = pathlib.Path(__file__).parent
BLUE = "#1f5cff"


def f(x): return f"{x:.1f}"


def limb(points, widths):
    """A tapered limb through `points`, `widths` at each point, with rounded joints."""
    out = []
    for (x1, y1), (x2, y2), w1, w2 in zip(points, points[1:], widths, widths[1:]):
        a = math.atan2(y2 - y1, x2 - x1) + math.pi / 2
        dx, dy = math.cos(a), math.sin(a)
        pts = [(x1 + dx * w1 / 2, y1 + dy * w1 / 2), (x2 + dx * w2 / 2, y2 + dy * w2 / 2),
               (x2 - dx * w2 / 2, y2 - dy * w2 / 2), (x1 - dx * w1 / 2, y1 - dy * w1 / 2)]
        out.append('<polygon points="' + " ".join(f"{f(x)},{f(y)}" for x, y in pts) + '"/>')
    for (x, y), w in zip(points, widths):
        out.append(f'<circle cx="{f(x)}" cy="{f(y)}" r="{f(w / 2)}"/>')
    return "".join(out)


def paw(x, y, rx=7, ry=4.5, rot=0):
    return f'<ellipse cx="{f(x)}" cy="{f(y)}" rx="{rx}" ry="{ry}" transform="rotate({rot} {f(x)} {f(y)})"/>'


def leaping(c, bg):
    body = [
        # Haunch, torso, chest.
        '<ellipse cx="70" cy="120" rx="25" ry="21" transform="rotate(-25 70 120)"/>',
        '<path d="M58,106 C80,92 104,80 122,74 C140,70 152,84 148,100 C145,112 132,114 118,114 C102,116 90,124 80,136 C70,140 56,126 58,106 Z"/>',
        '<ellipse cx="134" cy="92" rx="17" ry="22" transform="rotate(-35 134 92)"/>',
        # Hind legs: one pushing back, one tucked under.
        limb([(64, 132), (46, 146), (30, 150)], [20, 10, 8]), paw(28, 151, rot=10),
        limb([(84, 130), (80, 150), (94, 160)], [16, 9, 8]), paw(98, 161, rot=15),
        # Front legs: one reaching forward, one bent down.
        limb([(142, 98), (160, 98), (176, 90)], [15, 10, 8]), paw(179, 89, rot=-25),
        limb([(132, 108), (146, 124), (156, 138)], [14, 9, 8]), paw(160, 140, rot=30),
        # Mane: a big mass around head and neck, locks sweeping back and down to the chest.
        '<ellipse cx="140" cy="68" rx="25" ry="30" transform="rotate(-25 140 68)"/>',
        '<path d="M130,42 C120,38 110,40 100,44 C108,48 114,52 120,58 Z"/>',
        '<path d="M122,56 C112,56 102,60 94,66 C103,68 110,71 116,76 Z"/>',
        '<path d="M120,72 C110,76 102,82 96,90 C105,89 113,90 120,93 Z"/>',
        '<path d="M128,86 C122,94 118,102 116,111 C124,107 131,105 138,104 Z"/>',
        '<path d="M146,86 C146,96 144,104 140,112 C148,108 154,102 158,94 Z"/>',
        '<path d="M142,42 C136,33 127,29 116,29 C122,35 126,41 128,49 Z"/>',
        # Head: a broad skull and a blunt, square muzzle.
        '<ellipse cx="157" cy="58" rx="17" ry="16"/>',
        '<path d="M154,46 C164,44 174,46 180,52 C183,56 184,62 182,66 C181,69 178,70 175,70 L162,73 C156,73 152,68 152,62 Z"/>',
        # Ear.
        '<path d="M147,45 C147,38 152,35 157,37 C156,42 153,45 149,47 Z"/>',
    ]
    tail = f'<path d="M58,110 C42,110 30,98 28,82 C27,74 30,66 35,62" fill="none" stroke="{c}" stroke-width="5" stroke-linecap="round"/>'
    tuft = '<path d="M35,62 C31,55 34,46 42,44 C43,52 41,58 35,62 Z"/>'
    details = (f'<path d="M150,44 C143,52 142,64 147,72" fill="none" stroke="{bg}" stroke-width="2.4" stroke-linecap="round"/>'
               f'<path d="M162,53 C165,50.5 169,50.5 171,53 C168,55 165,55 162,53 Z" fill="{bg}"/>'
               f'<path d="M181,66 C178,68.5 173,69 169,68" fill="none" stroke="{bg}" stroke-width="2" stroke-linecap="round"/>')
    return f'<g fill="{c}">{"".join(body)}{tuft}</g>{tail}{details}'


def tile(bg, inner, scale=1.0, dx=0, dy=0):
    return (f'<rect width="200" height="200" rx="45" fill="{bg}"/>'
            f'<g transform="translate({100 + dx},{100 + dy}) scale({scale}) translate(-100,-100)">{inner}</g>')


def svg(body, size):
    return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 200 200" width="{size}" height="{size}">{body}</svg>'


CONCEPTS = [
    ("LeapBlue", "White on blue", lambda: tile(BLUE, leaping("#fff", BLUE), 1.0, -4, 0)),
    ("LeapWhite", "Blue on white", lambda: tile("#fff", leaping(BLUE, "#fff"), 1.0, -4, 0)),
]

if __name__ == "__main__":
    (OUT / "flat").mkdir(exist_ok=True)
    cards = []
    for key, name, fn in CONCEPTS:
        body = fn()
        (OUT / "flat" / f"{key}.svg").write_text(svg(body, 1024))
        cards.append(f'<figure>{svg(body, 300)}<div class="sm">{svg(body, 64)}{svg(body, 32)}{svg(body, 16)}</div><figcaption>{name}</figcaption></figure>')
    (OUT / "lion2-preview.html").write_text(
        '<!doctype html><meta charset="utf-8"><style>body{margin:0;padding:30px;background:#ececf0;font:14px -apple-system}'
        '.g{display:grid;grid-template-columns:repeat(2,320px);gap:30px}figure{margin:0}.sm{display:flex;gap:12px;align-items:end;margin-top:8px}'
        'figcaption{font-weight:600;margin-top:6px}</style><div class="g">' + "".join(cards) + "</div>")
