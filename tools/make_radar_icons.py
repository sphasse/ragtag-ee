#!/usr/bin/env python3
"""Draw the radar icons for a ship carrying its launches (core/shuttle.lua): a freighter pointing right with its
launches clamped on the outside of the hull at the stern, one on the upper flank (one launch aboard) and one on each
flank (two). 32x32 PNGs, white on transparent (the radar tints them), 4x supersampled, with the stock icons' corner
marks. Our own drawing, standard library only (drawn before the repo took GPL-2.0-or-later, when it said MIT).

    python3 tools/make_radar_icons.py            # writes ee/ragtag/img/radar/launch_docked_{1,2}.png
    python3 tools/make_radar_icons.py --print    # and shows them as text

The images are drawn by each client from its own files (EmptyEpsilon sends none): they ship in the client zip
(scripts/ragtag/img/). A client without them shows a small magenta square for the ship (the engine's stand-in).
"""
from __future__ import annotations

import argparse
import struct
import zlib
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "ee" / "ragtag" / "img" / "radar"
N = 32
SS = 4

# The freighter: a long body, a tapered bow (right), two engine blocks at the stern (left).
HULL = [(9, 12), (21, 12), (27.5, 15.5), (21, 19), (9, 19)]
ENGINES = [[(5.5, 12.5), (9, 12.5), (9, 14.5), (5.5, 14.5)], [(5.5, 16.5), (9, 16.5), (9, 18.5), (5.5, 18.5)]]
# The stock icons' corner marks: a short diagonal stroke in each corner.
CORNERS = [((0.5, 0.5), (5.5, 5.5)), ((31.5, 0.5), (26.5, 5.5)), ((0.5, 31.5), (5.5, 26.5)), ((31.5, 31.5), (26.5, 26.5))]


def _launch(top: bool):
    """A launch: a small dart pointing right, clamped to the hull's flank at the stern by a short strut."""
    if top:
        return [(8, 6.5), (13, 7.2), (16, 8.5), (13, 9.8), (8, 10.5)], (11.5, 10.5, 11.5, 12)
    return [(8, 20.5), (13, 21.2), (16, 22.5), (13, 23.8), (8, 24.5)], (11.5, 19, 11.5, 20.5)


def _inside(poly, x, y) -> bool:
    c, j = False, len(poly) - 1
    for i in range(len(poly)):
        xi, yi = poly[i]
        xj, yj = poly[j]
        if (yi > y) != (yj > y) and x < (xj - xi) * (y - yi) / (yj - yi) + xi:
            c = not c
        j = i
    return c


def _seg_dist(px, py, ax, ay, bx, by) -> float:
    dx, dy = bx - ax, by - ay
    t = max(0.0, min(1.0, ((px - ax) * dx + (py - ay) * dy) / (dx * dx + dy * dy)))
    return ((px - ax - t * dx) ** 2 + (py - ay - t * dy) ** 2) ** 0.5


def _hit(launches: int, x: float, y: float) -> bool:
    polys, struts = [HULL] + ENGINES, []
    for top in ([True] if launches >= 1 else []) + ([False] if launches >= 2 else []):
        p, s = _launch(top)
        polys.append(p)
        struts.append(s)
    if any(_inside(p, x, y) for p in polys):
        return True
    if any(_seg_dist(x, y, *s) <= 0.7 for s in struts):
        return True
    return any(_seg_dist(x, y, a[0], a[1], b[0], b[1]) <= 1.2 for a, b in CORNERS)


def render(launches: int) -> list[list[int]]:
    """The icon's alpha, row by row (0-255)."""
    rows = []
    for py in range(N):
        row = []
        for px in range(N):
            hits = sum(_hit(launches, px + (sx + 0.5) / SS, py + (sy + 0.5) / SS) for sy in range(SS) for sx in range(SS))
            row.append(round(255 * hits / (SS * SS)))
        rows.append(row)
    return rows


def png_bytes(rows) -> bytes:
    raw = b"".join(b"\x00" + bytes(v for a in r for v in (255, a)) for r in rows)   # gray + alpha, white

    def chunk(t, d):
        return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d) & 0xFFFFFFFF)

    return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", N, N, 8, 4, 0, 0, 0))
            + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--out", default=str(OUT))
    ap.add_argument("--print", action="store_true", help="also show the icons as text")
    args = ap.parse_args()
    out = Path(args.out)
    out.mkdir(parents=True, exist_ok=True)
    for n in (1, 2):
        rows = render(n)
        (out / f"launch_docked_{n}.png").write_bytes(png_bytes(rows))
        print(f"wrote {out / f'launch_docked_{n}.png'}")
        if args.print:
            print("\n".join("".join(" .:-=+*#%@"[min(9, a * 10 // 256)] for a in r) for r in rows))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
