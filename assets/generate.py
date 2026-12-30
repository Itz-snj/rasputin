"""Draws assets/demo.svg from the real output saved in assets/demo.txt."""
import pathlib
from html import escape

HERE = pathlib.Path(__file__).parent
BG, ICE, DIM, RED, GOLD = "#0c2530", "#e3efea", "#7fa3a6", "#ff7250", "#f0bd57"
MONO = "ui-monospace,SFMono-Regular,Menlo,Consolas,monospace"
CW, FS, LH, X0, T = 12, 20, 32, 44, 14

lines = (HERE / "demo.txt").read_text().rstrip("\n").split("\n")
marks_at = next(i for i, l in enumerate(lines) if l.strip() and set(l.strip()) <= set(".~xo"))
css, body = [], []
t = 0.4


def show(cls, at):
    p = at / T * 100
    css.append(f"@keyframes {cls}{{0%,{p - 0.01:.2f}%{{opacity:0}}{p:.2f}%,100%{{opacity:1}}}}.{cls}{{animation:{cls} {T}s linear infinite}}")


for i, line in enumerate(lines):
    y = 52 + i * LH
    if not line.strip():
        continue
    if i == marks_at:
        t += 0.4
        for j, m in enumerate(line.strip()):
            cls = f"m{j}"
            show(cls, t)
            x, cy = X0 + (2 + j) * CW * 1.62, y - 6
            if m == "x":
                shape = f'<path d="M{x - 6:.1f} {cy - 6}l12 12m0-12l-12 12" stroke="{RED}" stroke-width="3.4" stroke-linecap="round"/>'
            elif m == "o":
                shape = f'<circle cx="{x:.1f}" cy="{cy}" r="6" fill="none" stroke="{ICE}" stroke-width="2.6"/>'
            else:
                shape = f'<circle cx="{x:.1f}" cy="{cy}" r="2.6" fill="{GOLD if m == "~" else DIM}"/>'
            body.append(f'<g class="{cls}">{shape}</g>')
            t += 0.09
        t += 0.3
        continue
    color = RED if "BROKEN" in line else ICE if line.startswith("$") else DIM if ". untouched" in line else ICE
    weight = ' font-weight="700"' if "BROKEN" in line else ""
    body.append(
        f'<g class="l{i}"><text x="{X0}" y="{y}" textLength="{len(line) * CW}" xml:space="preserve" font-family="{MONO}" font-size="{FS}" fill="{color}"{weight}>{escape(line)}</text></g>'
    )
    show(f"l{i}", t)
    t += 0.9 if line.startswith("$") else 0.5
css.append("@media(prefers-reduced-motion:reduce){*{animation:none!important}}")
w = max(X0 * 2 + max(map(len, lines)) * CW, int(X0 * 2 + 43 * CW * 1.62))
h = 52 + len(lines) * LH
assert t < T - 2, t
label = "rasputin kills an unsafe save script 40 times and reports that settings.json was left cut short"
(HERE / "demo.svg").write_text(
    f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {w} {h}" width="{w}" height="{h}" role="img" aria-label="{label}"><style>{"".join(css)}</style>'
    f'<rect width="{w}" height="{h}" rx="14" fill="{BG}"/>{"".join(body)}</svg>\n'
)
