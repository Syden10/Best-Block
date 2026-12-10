"""Flat, single-color lion marks in profile (viewBox 0 0 200 200).

`python3 flat.py` writes flat-preview.html and flat/<Key>.svg.
"""
import pathlib

OUT = pathlib.Path(__file__).parent
BLUE = "#1f5cff"


def walking(c, bg):
    """A lion walking to the right: rounded torso, stroke legs, flowing mane."""
    return f"""
<g fill="{c}" stroke="{c}" stroke-linecap="round" stroke-linejoin="round">
  <path stroke="none" d="M56,106 C56,92 70,86 90,88 L126,86 C140,86 148,96 148,108 C148,122 138,130 124,130 L80,131 C64,131 56,120 56,106 Z"/>
  <path fill="none" stroke-width="13" d="M70,118 L62,154 H72 M86,122 L92,154 H102 M126,120 L120,154 H130 M138,116 L150,152 H160"/>
  <path fill="none" stroke-width="6" d="M58,100 C40,98 32,84 38,68"/>
  <path stroke="none" d="M38,68 C30,62 32,50 40,48 C46,54 46,64 38,68 Z"/>
  <path stroke="none" d="M140,50 C158,48 170,58 170,70 L180,80 C182,88 178,94 170,96 L160,98 C154,108 144,112 132,110
                         C122,118 108,116 104,106 C96,104 92,94 98,86 C94,78 100,68 108,68 C110,58 122,50 132,54 C134,52 137,50 140,50 Z"/>
</g>
<path d="M158,70 C161,67 165,67 167,70 C164,72 161,72 158,70 Z" fill="{bg}"/>
<path d="M172,88 C168,90 164,90 162,88" fill="none" stroke="{bg}" stroke-width="2.4" stroke-linecap="round"/>
<path d="M120,62 C128,66 132,76 130,88 M110,78 C118,82 120,92 116,100" fill="none" stroke="{bg}" stroke-width="3" stroke-linecap="round"/>
"""


def leaping(c, bg):
    """A lion bounding to the right: body angled up, front legs reaching, back legs pushing."""
    return f"""
<g fill="{c}" stroke="{c}" stroke-linecap="round" stroke-linejoin="round">
  <path stroke="none" d="M60,128 C54,116 60,104 74,100 L120,84 C134,80 146,88 148,100 C150,112 142,120 130,122 L88,136 C76,140 64,138 60,128 Z"/>
  <path fill="none" stroke-width="13" d="M134,108 L160,118 L168,112 M128,116 L148,138 L158,136 M72,128 L52,150 L44,148 M84,132 L74,160 H84"/>
  <path fill="none" stroke-width="6" d="M62,122 C44,124 30,114 30,96"/>
  <path stroke="none" d="M30,96 C22,90 24,78 32,76 C38,82 38,92 30,96 Z"/>
  <path stroke="none" d="M142,40 C160,38 172,48 172,60 L182,70 C184,78 180,84 172,86 L162,88 C156,98 146,102 134,100
                         C124,108 110,106 106,96 C98,94 94,84 100,76 C96,68 102,58 110,58 C112,48 124,40 134,44 C136,42 139,40 142,40 Z"/>
</g>
<path d="M160,60 C163,57 167,57 169,60 C166,62 163,62 160,60 Z" fill="{bg}"/>
<path d="M174,78 C170,80 166,80 164,78" fill="none" stroke="{bg}" stroke-width="2.4" stroke-linecap="round"/>
<path d="M122,52 C130,56 134,66 132,78 M112,68 C120,72 122,82 118,90" fill="none" stroke="{bg}" stroke-width="3" stroke-linecap="round"/>
"""


HEAD = """
  <path d="M148,42 C132,36 114,44 108,58 L94,58 L106,68 L90,76 L106,82 L94,94 L112,92 C118,104 132,110 146,106 Z"/>
  <path d="M146,46 C158,42 170,48 174,58 L186,64 C191,67 191,76 185,79 L178,81 C178,90 170,97 160,95 C151,101 140,97 138,88 C134,74 136,54 146,46 Z"/>
"""


def head_details(bg, w=3):
    return f"""
<path d="M147,48 C137,60 137,80 146,96" fill="none" stroke="{bg}" stroke-width="{w}" stroke-linecap="round"/>
<path d="M163,60 C166,57 171,57 173,60 C170,62.5 166,62.5 163,60 Z" fill="{bg}"/>
<path d="M186,79 C182,83 176,84 171,82" fill="none" stroke="{bg}" stroke-width="{w * .8}" stroke-linecap="round"/>
"""


def bound(c, bg):
    """A lion bounding to the right: long tapered limbs, chest forward, mane trailing in locks."""
    return f"""
<g fill="{c}">
  <path d="M52,114 C58,100 86,94 110,84 C124,78 140,82 142,96 C144,108 136,114 126,114 C110,116 92,124 76,132 C62,138 50,128 52,114 Z"/>
  <path d="M118,98 C130,103 146,104 158,100 L170,97 C177,96 178,105 171,107 L157,111 C142,115 127,114 114,110 Z"/>
  <path d="M124,108 C134,117 142,127 149,134 L161,136 C167,137 166,145 160,145 L145,144 C135,137 125,127 115,117 Z"/>
  <path d="M64,118 C57,131 49,143 40,151 L31,152 C25,153 25,161 32,161 L46,159 C58,149 68,137 77,126 Z"/>
  <path d="M78,124 C81,138 81,149 80,159 L90,161 C95,162 95,169 89,169 L74,169 C72,155 70,141 66,129 Z"/>
  <path d="M30,66 C26,58 30,49 39,48 C40,57 37,63 30,66 Z"/>
  {HEAD}
</g>
<path d="M54,116 C38,112 28,100 27,84 C26,76 28,70 31,66" fill="none" stroke="{c}" stroke-width="5" stroke-linecap="round"/>
{head_details(bg)}
"""


def head_only(c, bg):
    return f'<g transform="translate(-180,-92) scale(2.05)"><g fill="{c}">{HEAD}</g>{head_details(bg, 2.2)}</g>'


def tile(bg, inner, scale=1.0, dx=0, dy=0):
    return (f'<rect width="200" height="200" rx="45" fill="{bg}"/>'
            f'<g transform="translate({100 + dx},{100 + dy}) scale({scale}) translate(-100,-100)">{inner}</g>')


CONCEPTS = [
    ("BoundBlue", "Bounding, white on blue", lambda: tile(BLUE, bound("#fff", BLUE), 1.0, -8, 6)),
    ("HeadBlue", "Head, white on blue", lambda: tile(BLUE, head_only("#fff", BLUE))),
    ("BoundWhite", "Bounding, blue on white", lambda: tile("#ffffff", bound(BLUE, "#fff"), 1.0, -8, 6)),
    ("HeadNavy", "Head, white on navy", lambda: tile("#0b1b4d", head_only("#fff", "#0b1b4d"))),
]


def svg(body, size):
    return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 200 200" width="{size}" height="{size}">{body}</svg>'


if __name__ == "__main__":
    cards = []
    (OUT / "flat").mkdir(exist_ok=True)
    for key, name, fn in CONCEPTS:
        body = fn()
        (OUT / "flat" / f"{key}.svg").write_text(svg(body, 1024))
        cards.append(f'<figure>{svg(body, 300)}<div class="sm">{svg(body, 64)}{svg(body, 32)}{svg(body, 16)}</div><figcaption>{name}</figcaption></figure>')
    (OUT / "flat-preview.html").write_text(
        '<!doctype html><meta charset="utf-8"><style>body{margin:0;padding:30px;background:#ececf0;font:14px -apple-system}'
        '.g{display:grid;grid-template-columns:repeat(2,320px);gap:30px}figure{margin:0}.sm{display:flex;gap:12px;align-items:end;margin-top:8px}'
        'figcaption{font-weight:600;margin-top:6px}</style><div class="g">' + "".join(cards) + "</div>")
