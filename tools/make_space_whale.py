"""Generate the space whale: flap-cycle OBJ frames, textures and a radar icon.

    python tools/make_space_whale.py            # writes ee/ragtag/CustomObjects/whale/
    python tools/make_space_whale.py --preview preview.png

Needs Pillow. Mesh axes as EmptyEpsilon reads OBJ: nose at -X, up +Y, fins along Z.
"""
from __future__ import annotations

import argparse
import math
import random
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

OUT = Path(__file__).resolve().parent.parent / "ee" / "ragtag" / "CustomObjects" / "whale"
FRAMES = 48          # one full flap; keep in step with whale.lua
TEX = 1024


def interp(table, s):
    for (a, va), (b, vb) in zip(table, table[1:]):
        if s <= b:
            t = (s - a) / (b - a)
            t = t * t * (3 - 2 * t)
            return va + (vb - va) * t
    return table[-1][1]


# s runs 0 (nose) .. 1 (tail root); x = -50 + 88 s
HALF_W = [(0, 0.6), (0.06, 7), (0.18, 11.5), (0.38, 12.5), (0.6, 9), (0.8, 4.2), (1, 1.6)]
TOP = [(0, 0.5), (0.06, 4.5), (0.2, 9), (0.4, 11), (0.6, 8), (0.8, 3.8), (1, 1.4)]
BOTTOM = [(0, 0.5), (0.06, 5.5), (0.2, 11), (0.4, 11.5), (0.6, 7.5), (0.8, 3.2), (1, 1.2)]


def bend(x, phase):
    """Vertical tail wave: nothing at the head, growing toward the flukes."""
    s = max(0.0, (x + 10) / 68)
    return 9.0 * s * s * math.sin(phase - 2.2 * s)


class Mesh:
    def __init__(self):
        self.v, self.t, self.f = [], [], []

    def grid(self, rows, uvs, flip=False):
        base = len(self.v)
        n = len(rows[0])
        for row, uvrow in zip(rows, uvs):
            self.v += row
            self.t += uvrow
        for i in range(len(rows) - 1):
            for j in range(n - 1):
                a, b = base + i * n + j, base + i * n + j + 1
                c, d = a + n, b + n
                for tri in ((a, b, d), (a, d, c)):
                    self.f.append(tri[::-1] if flip else tri)

    def normals(self):
        # Accumulate by position so seams (body wrap, fin edges) shade smoothly.
        key = [tuple(round(c, 3) for c in p) for p in self.v]
        acc = {}
        for tri in self.f:
            p, q, r = (self.v[i] for i in tri)
            u = [q[i] - p[i] for i in range(3)]
            w = [r[i] - p[i] for i in range(3)]
            n = (u[1] * w[2] - u[2] * w[1], u[2] * w[0] - u[0] * w[2], u[0] * w[1] - u[1] * w[0])
            for i in tri:
                s = acc.setdefault(key[i], [0.0, 0.0, 0.0])
                for c in range(3):
                    s[c] += n[c]
        out = []
        for k in key:
            n = acc.get(k, [0, 1, 0])
            length = math.sqrt(sum(c * c for c in n)) or 1.0
            out.append([c / length for c in n])
        return out


# Texture layout (image coords, v down): body in the top half, fins in the bottom half.
def uv(px, py):
    return (px / TEX, 1 - py / TEX)


def body(mesh, phase):
    rings, segs = 40, 32
    rows, uvs = [], []
    for i in range(rings + 1):
        s = i / rings
        x = -50 + 88 * s
        row, uvrow = [], []
        for j in range(segs + 1):
            a = 2 * math.pi * j / segs          # 0 = belly, pi = back
            up = -math.cos(a)
            y = up * interp(TOP if up > 0 else BOTTOM, s) + bend(x, phase)
            z = math.sin(a) * interp(HALF_W, s)
            row.append((x, y, z))
            uvrow.append(uv(s * TEX, j / segs * TEX / 2))
        rows.append(row)
        uvs.append(uvrow)
    mesh.grid(rows, uvs, flip=True)


def fin(mesh, side, phase, *, root_x, root_y, root_z, span, chord, sweep, flap, fluke=False, tex_x=0):
    """A thin lens-shaped blade. side = +1 / -1 (z direction)."""
    ns, nc = 14, 10
    for surface in (1, -1):                     # top, bottom
        rows, uvs = [], []
        for i in range(ns + 1):
            t = i / ns                          # root -> tip
            c = chord * (1 - t ** 1.7) + 0.6
            lead = root_x + sweep * t ** 1.4
            row, uvrow = [], []
            for j in range(nc + 1):
                k = j / nc                      # leading -> trailing edge
                x = lead + c * k
                if fluke:
                    y = bend(x, phase) + 1.6 * t * math.sin(phase - 3.0)
                else:
                    # Tip lags the root, and the trailing edge lags the leading edge.
                    ang = flap * math.sin(phase - 1.1 * t - 0.5 * k)
                    y = root_y + bend(root_x, phase) + span * t * math.sin(ang * (0.35 + 0.65 * t))
                z = side * (root_z + span * t)
                thick = 1.1 * (1 - t) * math.sin(math.pi * k)
                row.append((x, y + surface * thick, z))
                uvrow.append(uv(tex_x + 4 + k * 300, TEX / 2 + 8 + t * 496))
            rows.append(row)
            uvs.append(uvrow)
        mesh.grid(rows, uvs, flip=(surface * side) > 0)


def build(frame):
    phase = 2 * math.pi * frame / FRAMES
    m = Mesh()
    body(m, phase)
    for side in (1, -1):
        fin(m, side, phase, root_x=-22, root_y=-4, root_z=9, span=34, chord=17, sweep=22, flap=0.55)
        fin(m, side, phase - 1.3, root_x=10, root_y=-2, root_z=5, span=12, chord=8, sweep=9, flap=0.45, tex_x=340)
        fin(m, side, phase, root_x=35, root_y=0, root_z=0, span=19, chord=11, sweep=12, flap=0, fluke=True, tex_x=680)
    return m


def write_obj(mesh, path):
    lines = ["# generated by tools/make_space_whale.py"]
    lines += ["v %.3f %.3f %.3f" % tuple(p) for p in mesh.v]
    lines += ["vt %.4f %.4f" % t for t in mesh.t]
    lines += ["vn %.3f %.3f %.3f" % tuple(n) for n in mesh.normals()]
    lines += ["f " + " ".join("%d/%d/%d" % (i + 1, i + 1, i + 1) for i in tri) for tri in mesh.f]
    path.write_text("\n".join(lines) + "\n", newline="\n")


def textures():
    rng = random.Random(7)
    half = TEX // 2
    skin = Image.new("RGB", (TEX, TEX))
    d = ImageDraw.Draw(skin)
    for y in range(half):                       # belly (v edges) pale, back (middle) deep indigo
        k = math.sin(math.pi * y / half) ** 0.8
        d.line([(0, y), (TEX, y)], fill=tuple(int(a + (b - a) * k) for a, b in zip((130, 128, 165), (30, 34, 78))))
    d.rectangle([0, half, TEX, TEX], fill=(44, 48, 100))
    for _ in range(2600):                       # mottling
        x, y, r = rng.randrange(TEX), rng.randrange(TEX), rng.randint(2, 11)
        base = skin.getpixel((x, y))
        j = rng.randint(-14, 16)
        d.ellipse([x - r, y - r, x + r, y + r], fill=tuple(max(0, min(255, c + j)) for c in base))
    skin = skin.filter(ImageFilter.GaussianBlur(1.6))

    glow = Image.new("RGB", (TEX, TEX))
    g = ImageDraw.Draw(glow)
    cyan, violet = (60, 235, 255), (190, 110, 255)

    def dot(x, y, r, col):
        g.ellipse([x - r, y - r, x + r, y + r], fill=col)

    for side in (0.30, 0.70):                   # two dotted lines along the flanks
        for i in range(34):
            x = 80 + i * 26
            y = half * side + 14 * math.sin(i * 0.45)
            dot(x, y, 6 - i * 0.12, cyan)
    for _ in range(230):                        # star freckles on the back
        dot(rng.gauss(460, 210), rng.gauss(half / 2, 42), rng.choice((1, 2, 2, 3)), rng.choice((cyan, violet)))
    for y in range(16, 130, 22):                # throat pleats (belly wraps at both v edges)
        for yy in (y, half - y):
            g.line([(40, yy), (330 - y, yy)], fill=(90, 70, 190), width=3)
    for ey in (half * 0.22, half * 0.78):       # eyes
        dot(150, ey, 9, (255, 214, 120))
    for tex_x in (0, 340, 680):                 # fin edge lights and veins
        for i in range(16):
            t = i / 15
            dot(tex_x + 18, half + 20 + t * 470, 5 - 2.5 * t, cyan)
        for k in (0.35, 0.6, 0.85):
            g.line([(tex_x + 40, half + 12), (tex_x + 4 + 300 * k, half + 480)], fill=(70, 45, 140), width=4)
    soft = glow.filter(ImageFilter.GaussianBlur(5))
    glow = Image.composite(glow, soft, glow.convert("L").point(lambda v: 255 if v > 0 else 0))
    skin.paste(Image.blend(skin, glow, 0.6), (0, 0), glow.convert("L").point(lambda v: min(255, v * 2)))
    skin.save(OUT / "whale.png")
    glow.save(OUT / "whale_illumination.png")


def radar_icon():
    """White top-down silhouette, nose pointing right, like the stock radar icons."""
    big = Image.new("RGBA", (512, 512), (0, 0, 0, 0))
    m = build(0)
    d = ImageDraw.Draw(big)
    for tri in m.f:
        d.polygon([(256 - m.v[i][0] * 4.8, 256 + m.v[i][2] * 5) for i in tri], fill=(255, 255, 255, 255))
    big.resize((64, 64), Image.LANCZOS).save(OUT / "whale_radar.png")


def preview(path):
    """Tiny software render: 4 flap poses (columns) x 3 views (rows)."""
    tex = Image.open(OUT / "whale.png").load()
    lit = Image.open(OUT / "whale_illumination.png").load()
    size = 420
    views = [(math.radians(35), math.radians(25)), (math.radians(90), 0.0), (0.0, math.radians(89))]
    sheet = Image.new("RGB", (size * 4, size * 3), (6, 7, 14))
    for col in range(4):
        m = build(col * FRAMES // 4)
        normals = m.normals()
        for row, (yaw, pitch) in enumerate(views):
            def project(p):
                x, y, z = p
                x, z = x * math.cos(yaw) + z * math.sin(yaw), -x * math.sin(yaw) + z * math.cos(yaw)
                y, z = y * math.cos(pitch) - z * math.sin(pitch), y * math.sin(pitch) + z * math.cos(pitch)
                return (size / 2 + x * 3.6, size / 2 - y * 3.6, z)
            pts = [project(p) for p in m.v]
            draw = ImageDraw.Draw(sheet)
            for tri in sorted(m.f, key=lambda t: sum(pts[i][2] for i in t)):
                (ax, ay, _), (bx, by, _), (cx, cy, _) = (pts[i] for i in tri)
                if (bx - ax) * (cy - ay) - (by - ay) * (cx - ax) >= 0:
                    continue                    # back face: the game doesn't draw it
                u = sum(m.t[i][0] for i in tri) / 3
                v = 1 - sum(m.t[i][1] for i in tri) / 3
                at = (min(TEX - 1, int(u * TEX)), min(TEX - 1, int(v * TEX)))
                n = [sum(normals[i][c] for i in tri) / 3 for c in range(3)]
                shade = 0.55 + 0.75 * max(0.0, 0.3 * -n[0] + 0.8 * n[1] + 0.5 * n[2])
                colour = tuple(min(255, int(tex[at][c] * shade + lit[at][c])) for c in range(3))
                draw.polygon([(pts[i][0] + col * size, pts[i][1] + row * size) for i in tri], fill=colour)
    sheet.save(path)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--preview", help="also render a contact sheet PNG here")
    args = ap.parse_args()
    OUT.mkdir(parents=True, exist_ok=True)
    for i in range(FRAMES):
        write_obj(build(i), OUT / f"whale_{i:02d}.obj")
    textures()
    radar_icon()
    if args.preview:
        preview(args.preview)
    m = build(0)
    print(f"{FRAMES} frames, {len(m.v)} vertices / {len(m.f)} triangles each -> {OUT}")


if __name__ == "__main__":
    main()
