#!/usr/bin/env python3
"""Erzeugt das Dateisymbol von peek (assets/peek-file.svg und assets/peek-file.ico).

Blatt im Windows-11-Stil mit quadratischem Bild: Himmel und Berge in den Verlaeufen des Logos, gelbe Sonne,
das peek-"P" als Ausschnitt im Himmel. Kleine Groessen sind eigens gezeichnet (kraeftigere Kontur):
16/20 px ohne "P", 24-40 px mit groesserem "P", ab 48 px die volle Fassung.
Braucht rsvg-convert und Pillow (nur zum Erzeugen, nicht zum Bauen von peek).
"""
import os
import subprocess
import tempfile

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
P_PATHS = [
    'M76 132.281 C76 129.607 77.337 127.109 79.562 125.625 L196 48 L196 379.719 C196 382.393 194.663 384.891 192.438 386.375 '
    'L88.438 455.708 C83.121 459.253 76 455.441 76 449.052 Z',
    'M196 48 L336.686 48 C338.808 48 340.843 48.843 342.343 50.343 L433.657 141.657 C435.157 143.157 436 145.192 436 147.314 '
    'L436 160 L196 160 Z',
    'M436 160 L436 256 C436 291.346 407.346 320 372 320 L196 320 Z',
]


def page(small):
    if small:
        L, T, R, B, r, f, sw, st = 28, 8, 228, 248, 14, 72, 12, '#8a8a8a'
    else:
        L, T, R, B, r, f, sw, st = 44, 16, 212, 240, 10, 56, 2, '#c8c8c8'
    fx = '' if small else ' filter="url(#sh)"'
    return (f'<defs><filter id="sh" x="-20%" y="-20%" width="140%" height="140%"><feDropShadow dx="0" dy="2" stdDeviation="3" '
            f'flood-color="#000" flood-opacity="0.18"/></filter></defs>'
            f'<path d="M{L+r} {T} H{R-f} L{R} {T+f} V{B-r} Q{R} {B} {R-r} {B} H{L+r} Q{L} {B} {L} {B-r} V{T+r} Q{L} {T} {L+r} {T} Z" '
            f'fill="#fff" stroke="{st}" stroke-width="{sw}"{fx}/>'
            f'<path d="M{R-f} {T} V{T+f-8} Q{R-f} {T+f} {R-f+8} {T+f} H{R} Z" fill="#e3e3e3" stroke="{st}" stroke-width="{sw}" '
            f'stroke-linejoin="round"/>')


def mountain(cx, base_y, half, peak_y, rnd):
    k = (base_y - peak_y) / half
    return (f'M{cx-half} {base_y} L{cx-rnd} {peak_y+rnd*k} Q{cx} {peak_y-rnd*0.15} {cx+rnd} {peak_y+rnd*k} '
            f'L{cx+half} {base_y} Z')


def picture(x, y, w, logo=True, rad=None, logo_k=0.34):
    h = w
    r = rad if rad is not None else w * 0.09
    ls = w * logo_k / 360
    lx, ly = x + w * 0.09 - 76 * ls, y + w * 0.09 - 48 * ls
    logo_mask = ''.join(f'<path d="{p}" fill="#000"/>' for p in P_PATHS) if logo else ''
    shape = (f'M{x+r} {y} H{x+w-r} Q{x+w} {y} {x+w} {y+r} V{y+h-r} Q{x+w} {y+h} {x+w-r} {y+h} '
             f'H{x+r} Q{x} {y+h} {x} {y+h-r} V{y+r} Q{x} {y} {x+r} {y} Z')
    base = y + h + 2
    big = mountain(x + w * 0.69, base, w * 0.40, y + h * 0.50, w * 0.06)
    small = mountain(x + w * 0.26, base, w * 0.36, y + h * 0.60, w * 0.06)
    return f'''<defs>
<linearGradient id="sky" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#6cb6f2"/><stop offset="1" stop-color="#c4e3fc"/></linearGradient>
<linearGradient id="m1" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#0063b1"/><stop offset="1" stop-color="#5aaaf0"/></linearGradient>
<linearGradient id="m2" x1="0" y1="0" x2="1" y2="0.6"><stop offset="0" stop-color="#2b88d8"/><stop offset="1" stop-color="#cce9ff"/></linearGradient>
<linearGradient id="sun" x1="0.15" y1="0.15" x2="0.85" y2="0.85"><stop offset="0" stop-color="#ffb000"/><stop offset="1" stop-color="#ffd23c"/></linearGradient>
<clipPath id="cl"><path d="{shape}"/></clipPath>
<mask id="mk" maskUnits="userSpaceOnUse" x="0" y="0" width="256" height="256"><rect width="256" height="256" fill="#fff"/>
<g transform="translate({lx},{ly}) scale({ls})">{logo_mask}</g></mask>
</defs>
<g clip-path="url(#cl)">
<rect x="{x}" y="{y}" width="{w}" height="{h}" fill="url(#sky)" mask="url(#mk)"/>
<circle cx="{x+w*0.76}" cy="{y+h*0.27}" r="{w*0.095}" fill="url(#sun)"/>
<path d="{big}" fill="url(#m1)"/>
<path d="{small}" fill="url(#m2)"/>
</g>'''


def svg(body):
    return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 256 256" width="256" height="256">{body}</svg>\n'


VARIANTS = {
    'large': svg(page(False) + picture(68, 84, 120)),                                # ab 48 px
    'medium': svg(page(True) + picture(48, 64, 160, rad=16, logo_k=0.42)),           # 24-40 px
    'small': svg(page(True) + picture(56, 72, 144, logo=False, rad=14)),             # 16/20 px
}
SIZES = [(16, 'small'), (20, 'small'), (24, 'medium'), (32, 'medium'), (40, 'medium'),
         (48, 'large'), (64, 'large'), (96, 'large'), (128, 'large'), (256, 'large')]


def main():
    with open(os.path.join(ROOT, 'assets', 'peek-file.svg'), 'w') as f:
        f.write(VARIANTS['large'])
    images = {}
    with tempfile.TemporaryDirectory() as tmp:
        for name, body in VARIANTS.items():
            with open(os.path.join(tmp, name + '.svg'), 'w') as f:
                f.write(body)
        for sz, name in SIZES:
            out = os.path.join(tmp, f'{sz}.png')
            subprocess.run(['rsvg-convert', '-w', str(sz), '-h', str(sz), os.path.join(tmp, name + '.svg'), '-o', out], check=True)
            images[sz] = Image.open(out).convert('RGBA')
            images[sz].load()
    big = images[256]
    others = [images[s] for s, _ in SIZES if s != 256]
    big.save(os.path.join(ROOT, 'assets', 'peek-file.ico'), sizes=[(s, s) for s, _ in SIZES], append_images=others)


if __name__ == '__main__':
    main()
