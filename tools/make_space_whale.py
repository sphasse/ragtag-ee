"""Generate the space whale: flap-cycle OBJ poses, textures and a radar icon.

    python tools/make_space_whale.py                 # everything (needs Pillow for the pictures)
    python tools/make_space_whale.py --meshes        # only the OBJ poses (stdlib; what check.py --fix runs)
    python tools/make_space_whale.py --check         # exit 1 if the poses on disk don't match this script
    python tools/make_space_whale.py --preview preview.png
    python tools/make_space_whale.py --portrait      # the Science database's picture (needs numpy and Pillow)

Writes ee/ragtag/models/whale/ (whale_00.obj .. whale_23.obj, whale.jpg, whale_illumination.png) and
ee/ragtag/img/radar/whale.png; --portrait writes ee/ragtag/img/fauna/leviathan.png (the Fauna entry's picture,
512 x 512 like the People portraits). Mesh axes as EmptyEpsilon reads OBJ: nose at -X, up +Y, fins along Z.

By Kuri148 (PR #2, 2026-12-20). Lightened when it was brought in (2026-12-21): the body grid went from 40x32 to
24x18 and the fins' from 14x10 to 8x6 (5,920 triangles to 2,016: renders of a whole stroke differed by under 1% of
the outline), 48 poses to 24, and each OBJ writes every distinct position, UV and normal once, to 2-3 decimals;
the skin is a JPEG. The folder went from 25 MB to about 3 MB. The renders and numbers behind it: the review of PR #2.
"""
from __future__ import annotations

import argparse
import math
import random
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "ee" / "ragtag" / "models" / "whale"
RADAR = ROOT / "ee" / "ragtag" / "img" / "radar" / "whale.png"
PORTRAIT = ROOT / "ee" / "ragtag" / "img" / "fauna" / "leviathan.png"
FRAMES = 24          # one full flap; keep in step with FLIPBOOK.define("whale", ...) in ee/ragtag/world/whales.lua
RINGS, SEGS = 24, 18  # the body: rings nose to tail, segments round
FIN_SPAN, FIN_CHORD = 8, 6   # each fin: steps root to tip, leading to trailing edge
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
        self.g = []          # each vertex's surface (one per grid): normals are smoothed within a surface only

    def grid(self, rows, uvs, flip=False):
        base = len(self.v)
        n = len(rows[0])
        surface = max(self.g, default=-1) + 1
        for row, uvrow in zip(rows, uvs):
            self.v += row
            self.t += uvrow
            self.g += [surface] * len(row)
        for i in range(len(rows) - 1):
            for j in range(n - 1):
                a, b = base + i * n + j, base + i * n + j + 1
                c, d = a + n, b + n
                for tri in ((a, b, d), (a, d, c)):
                    self.f.append(tri[::-1] if flip else tri)

    def normals(self):
        # Accumulate by position within each surface, so the body's wrap seam shades smoothly. Not across surfaces:
        # at a fin's thin edges its top and bottom meet with opposite normals that all but cancel, and what was left
        # pointed wherever the last digits of the maths sent it (Linux and macOS disagreed: CI, 2026-12-21).
        key = [(g,) + tuple(round(c, 3) for c in p) for g, p in zip(self.g, self.v)]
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
    rows, uvs = [], []
    for i in range(RINGS + 1):
        s = i / RINGS
        x = -50 + 88 * s
        row, uvrow = [], []
        for j in range(SEGS + 1):
            a = 2 * math.pi * j / SEGS          # 0 = belly, pi = back
            up = -math.cos(a)
            y = up * interp(TOP if up > 0 else BOTTOM, s) + bend(x, phase)
            z = math.sin(a) * interp(HALF_W, s)
            row.append((x, y, z))
            uvrow.append(uv(s * TEX, j / SEGS * TEX / 2))
        rows.append(row)
        uvs.append(uvrow)
    mesh.grid(rows, uvs, flip=True)


def fin(mesh, side, phase, *, root_x, root_y, root_z, span, chord, sweep, flap, fluke=False, tex_x=0):
    """A thin lens-shaped blade. side = +1 / -1 (z direction)."""
    ns, nc = FIN_SPAN, FIN_CHORD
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


def _num(x, places):
    s = ("%." + str(places) + "f") % x
    s = s.rstrip("0").rstrip(".") if "." in s else s
    return "0" if s in ("-0", "") else s


def obj_text(mesh):
    """The OBJ for one pose: positions and normals to 2 decimals (the whale is ~110 units long), UVs to 3 (one
    texel of 1024), each distinct one written once (the fins' faces and sides share UVs; edges share positions)."""
    def table(items, places):
        index, out, ids = {}, [], []
        for it in items:
            key = tuple(_num(c, places) for c in it)
            if key not in index:
                index[key] = len(out) + 1
                out.append(key)
            ids.append(index[key])
        return out, ids
    vs, vi = table(mesh.v, 2)
    ts, ti = table(mesh.t, 3)
    ns, ni = table(mesh.normals(), 2)
    lines = ["# generated by tools/make_space_whale.py: do not edit"]
    lines += ["v " + " ".join(k) for k in vs] + ["vt " + " ".join(k) for k in ts] + ["vn " + " ".join(k) for k in ns]
    lines += ["f " + " ".join("%d/%d/%d" % (vi[i], ti[i], ni[i]) for i in tri) for tri in mesh.f]
    return "\n".join(lines) + "\n"


def pose_path(i):
    return OUT / f"whale_{i:02d}.obj"


def write_meshes():
    OUT.mkdir(parents=True, exist_ok=True)
    for old in OUT.glob("whale_*.obj"):
        old.unlink()
    for i in range(FRAMES):
        with open(pose_path(i), "w", newline="\n") as f:   # (write_text's newline= needs Python 3.10)
            f.write(obj_text(build(i)))


def _corners(text):
    """An OBJ as its triangles' corners, each (x, y, z, u, v, nx, ny, nz): the geometry itself, not how the file
    numbers it. Another machine's maths library can round a last digit the other way, and then the 'each value
    once' tables merge or split an entry and every index after it moves (CI on Linux, 2026-12-21): the corners
    stay the same, within a rounding step."""
    tables = {"v": [], "vt": [], "vn": []}
    corners = []
    for line in text.splitlines():
        if not line or line.startswith("#"):
            continue
        kind, *rest = line.split()
        if kind in tables:
            tables[kind].append([float(x) for x in rest])
        elif kind == "f":
            for ref in rest:
                vi, ti, ni = (int(i) - 1 for i in ref.split("/"))
                corners.append(tables["v"][vi] + tables["vt"][ti] + tables["vn"][ni])
    return corners


def check_meshes():
    """The problems with the poses on disk, or [] when they match what this script makes."""
    problems = []
    on_disk = sorted(OUT.glob("whale_*.obj"))
    if len(on_disk) != FRAMES:
        problems.append(f"{len(on_disk)} whale_*.obj poses in {OUT.relative_to(ROOT)}, expected {FRAMES}")
    for i in range(FRAMES):
        p = pose_path(i)
        if not p.exists():
            problems.append(f"{p.relative_to(ROOT)} missing")
            continue
        try:
            want, got = _corners(obj_text(build(i))), _corners(p.read_text())
        except (ValueError, IndexError):
            problems.append(f"{p.relative_to(ROOT)} is not a valid pose")
            continue
        if len(want) != len(got):
            problems.append(f"{p.relative_to(ROOT)} has {len(got) // 3} triangles, expected {len(want) // 3}")
            continue
        # 0.011: one rounding step of the 2-decimal positions and normals (UVs have 3 decimals).
        if any(abs(a - b) > 0.011 for w, g in zip(want, got) for a, b in zip(w, g)):
            problems.append(f"{p.relative_to(ROOT)} differs")
    return problems


def textures():
    from PIL import Image, ImageDraw, ImageFilter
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
    # The skin as a JPEG (as stock EmptyEpsilon's station textures are: a quarter the size, no visible change);
    # the glow stays a PNG at full size: as a JPEG or at 512 its star freckles soften.
    skin.save(OUT / "whale.jpg", quality=88)
    glow.save(OUT / "whale_illumination.png", optimize=True)


def radar_icon():
    """White top-down silhouette, nose pointing right, like the stock radar icons."""
    from PIL import Image, ImageDraw
    big = Image.new("RGBA", (512, 512), (0, 0, 0, 0))
    m = build(0)
    d = ImageDraw.Draw(big)
    for tri in m.f:
        d.polygon([(256 - m.v[i][0] * 4.8, 256 + m.v[i][2] * 5) for i in tri], fill=(255, 255, 255, 255))
    RADAR.parent.mkdir(parents=True, exist_ok=True)
    big.resize((64, 64), Image.LANCZOS).save(RADAR)


def preview(path):
    """Tiny software render: 4 flap poses (columns) x 3 views (rows), flat-shaded per triangle (the game shades
    smoothly, so the facets here look stronger than on screen)."""
    from PIL import Image, ImageDraw
    tex = Image.open(OUT / "whale.jpg").load()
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


def portrait(path=PORTRAIT, size=512, frame=4):
    """The Science database's picture of a leviathan: one pose, smooth-shaded per pixel (normals and UVs
    interpolated, the skin lit and the glow added, much as EmptyEpsilon's shader does), on a starfield. Needs numpy."""
    import numpy as np
    from PIL import Image
    tex = np.asarray(Image.open(OUT / "whale.jpg").convert("RGB"), dtype=np.float32) / 255
    lit = np.asarray(Image.open(OUT / "whale_illumination.png").convert("RGB"), dtype=np.float32) / 255
    th, tw = tex.shape[:2]
    m = build(frame)
    yaw, pitch, zoom = math.radians(32), math.radians(22), size / 98

    def rot(a):
        x, y, z = a[:, 0], a[:, 1], a[:, 2]
        x, z = x * math.cos(yaw) + z * math.sin(yaw), -x * math.sin(yaw) + z * math.cos(yaw)
        y, z = y * math.cos(pitch) - z * math.sin(pitch), y * math.sin(pitch) + z * math.cos(pitch)
        return np.stack([x, y, z], 1)

    pv, pn, uv = rot(np.array(m.v)), rot(np.array(m.normals())), np.array(m.t)
    sx, sy, depth = size / 2 + pv[:, 0] * zoom, size / 2 - pv[:, 1] * zoom, pv[:, 2]
    light = np.array([-0.3, 0.8, 0.5])
    light /= np.linalg.norm(light)
    # The background: deep space with a scatter of stars (seeded, so the picture is the same every run).
    rng = random.Random(3)
    img = np.tile(np.array([6, 7, 14], dtype=np.float32) / 255, (size, size, 1))
    for _ in range(size * size // 700):
        x, y, b = rng.randrange(size), rng.randrange(size), rng.uniform(0.25, 0.9)
        img[y, x] = [b * c for c in rng.choice(((1, 1, 1), (0.8, 0.9, 1), (1, 0.9, 0.8)))]
    zbuf = np.full((size, size), -1e9)
    for a, b, c in m.f:
        ax, ay, bx, by, cx, cy = sx[a], sy[a], sx[b], sy[b], sx[c], sy[c]
        area = (bx - ax) * (cy - ay) - (by - ay) * (cx - ax)
        if area >= 0:
            continue                                        # a back face: the game doesn't draw it
        x0, x1 = max(0, int(min(ax, bx, cx))), min(size - 1, int(max(ax, bx, cx)) + 1)
        y0, y1 = max(0, int(min(ay, by, cy))), min(size - 1, int(max(ay, by, cy)) + 1)
        if x0 > x1 or y0 > y1:
            continue
        X, Y = np.meshgrid(np.arange(x0, x1 + 1) + 0.5, np.arange(y0, y1 + 1) + 0.5)
        w0 = ((bx - X) * (cy - Y) - (by - Y) * (cx - X)) / area
        w1 = ((cx - X) * (ay - Y) - (cy - Y) * (ax - X)) / area
        w2 = 1 - w0 - w1
        inside = (w0 >= 0) & (w1 >= 0) & (w2 >= 0)
        z = w0 * depth[a] + w1 * depth[b] + w2 * depth[c]
        zb = zbuf[y0:y1 + 1, x0:x1 + 1]
        inside &= z > zb
        if not inside.any():
            continue
        w0, w1, w2 = w0[inside], w1[inside], w2[inside]
        t = w0[:, None] * uv[a] + w1[:, None] * uv[b] + w2[:, None] * uv[c]
        n = w0[:, None] * pn[a] + w1[:, None] * pn[b] + w2[:, None] * pn[c]
        n /= np.linalg.norm(n, axis=1, keepdims=True) + 1e-9
        tx = np.clip((t[:, 0] * tw).astype(int), 0, tw - 1)
        ty = np.clip(((1 - t[:, 1]) * th).astype(int), 0, th - 1)
        shade = 0.3 + 0.9 * np.clip(n @ light, 0, 1)
        img[y0:y1 + 1, x0:x1 + 1][inside] = np.clip(tex[ty, tx] * shade[:, None] + lit[ty, tx], 0, 1)
        zb[inside] = z[inside]
    Path(path).parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray((img * 255).astype(np.uint8)).save(path, optimize=True)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--meshes", action="store_true", help="write only the OBJ poses (no Pillow needed)")
    ap.add_argument("--check", action="store_true", help="exit 1 if the poses on disk are stale; write nothing")
    ap.add_argument("--preview", help="also render a contact sheet PNG here")
    ap.add_argument("--portrait", action="store_true",
                    help="only draw the Science database's picture, ee/ragtag/img/fauna/leviathan.png (numpy, Pillow)")
    args = ap.parse_args()
    if args.check:
        problems = check_meshes()
        if problems:
            print("whale poses are stale (run tools/check.py --fix): " + "; ".join(problems[:3]))
            return 1
        return 0
    if args.portrait:
        portrait()
        print(f"-> {PORTRAIT.relative_to(ROOT)}")
        return 0
    write_meshes()
    if not args.meshes:
        textures()
        radar_icon()
    if args.preview:
        preview(args.preview)
    m = build(0)
    print(f"{FRAMES} poses, {len(m.f)} triangles each -> {OUT.relative_to(ROOT)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
