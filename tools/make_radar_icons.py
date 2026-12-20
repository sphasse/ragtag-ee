#!/usr/bin/env python3
"""Draw the radar icons for a ship carrying its launches (core/shuttle.lua): the ship's own stock icon (EmptyEpsilon's
tug.png, the Flavia's, which the Light Freighter flies) with a small launch (EmptyEpsilon's fighter.png, shrunk)
clamped to the outside of the hull at the stern: one on the upper flank (one launch aboard), one on each flank (two).
32x32 PNGs, white on transparent (the radar tints them). Standard library only.

Both stock icons are EmptyEpsilon's (resources/radar/, GPL-2.0, like this repository: README "License"), embedded
below so the tool needs no EmptyEpsilon checkout. (The first version, 2026-12-19, was a drawing of our own with a
corner mark in every corner; the playtest wanted the normal ship icon plus a small launch.)

    python3 tools/make_radar_icons.py            # writes ee/ragtag/img/radar/launch_docked_{1,2}.png
    python3 tools/make_radar_icons.py --print    # and shows them as text

The images are drawn by each client from its own files (EmptyEpsilon sends none): they ship in the client zip
(scripts/ragtag/img/). A client without them shows a small magenta square for the ship (the engine's stand-in).
"""
from __future__ import annotations

import argparse
import base64
import struct
import zlib
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "ee" / "ragtag" / "img" / "radar"
N = 32

# EmptyEpsilon's resources/radar/tug.png and fighter.png (GPL-2.0): 32x32 intensities (gray x alpha), row by row,
# zlib-compressed and base64-encoded.
TUG = ("eNrbv7+cAR/Yvx+/gnL6KNDHr8ADrx8YdBkGGETNRAIqEDFbTpgss/Hq/0jABiyosX9TqgBEnv//f0z5OmCo7C5Xgsp/S0MACbC8/5L9IACV/4DF"
       "UfaT9u/fh0feagpC/2djBOABy7rNRTYf033tIPcVS+P0n+7+bVlCMKsqziABA4iYFy/dokcev3T6blu80kCP6uKV3t/AglM6iyJpBgLSDASkGQDm"
       "75zA")
FIGHTER = ("eNrbv7+cAR/Yvx+/gnL6KNAHs+wVcSjwgEh/e4JdgS6Y5Hn7/z8OBRDg9I0YBSqUKviweCYQJNty4lDw5j8IbN6/KVUAi4K8/xBwERgqu8uV"
           "MORt/v+/nQYEtUv2gwA2+cMQlv2k/fv34ZG3moJD/3ljIIibi938RKj7roLcVyyNLm3w7v9zsPzW/duyhDB0GwDj6MfFM0DQ4sXLgFX6rTHO"
           "0DUGSRuQLi0PSR9Ah73CJp2+2xZMh/zELg30KCSFeeOQ3t/AgtNRWRRJMxCQZiAgzQAAEKen9Q==")

# The launch: a small solid dart pointing the way the ship does (right), the fighter icon's shape in miniature (the
# fighter itself, shrunk to 10 pixels, turned to a blob). The tug's hull runs rows 11-20, its stern on the left
# (columns 5-19); a launch sits against the hull's outer edge there, clear of the corner marks (columns 0-7).
# The radars draw y downward with the bow to the right, so the lower flank is starboard: the Finch (core/shuttle.lua
# puts its model to starboard), and the Linnet on the upper (port) flank (playtest, 2026-12-20: the icon showed the
# Finch to port, the 3D view to starboard). Both sit as far aft as the corner marks allow (the model is 40 units aft
# of the centre, about 7 pixels).
DART = [(0.0, 0.0), (8.0, 3.5), (0.0, 7.0), (2.2, 3.5)]   # a notched arrowhead, 8 x 7
STARBOARD = (8.5, 21.4)      # top-left of the Finch: its back on the hull's bottom edge (row 20)
PORT = (8.5, 3.6)            # top-left of the Linnet: its belly on the hull's top edge (row 11)
SS = 4                       # supersampling


def _decode(blob: str) -> list[list[int]]:
    data = zlib.decompress(base64.b64decode(blob))
    return [list(data[y * N:(y + 1) * N]) for y in range(N)]


def _inside(poly, x, y) -> bool:
    c, j = False, len(poly) - 1
    for i in range(len(poly)):
        xi, yi = poly[i]
        xj, yj = poly[j]
        if (yi > y) != (yj > y) and x < (xj - xi) * (y - yi) / (yj - yi) + xi:
            c = not c
        j = i
    return c


def _launch_at(img: list[list[float]], left: float, top: float) -> None:
    """Draw a launch (the dart) with its top-left at (left, top)."""
    poly = [(left + x, top + y) for x, y in DART]
    for py in range(N):
        for px in range(N):
            hits = sum(_inside(poly, px + (sx + 0.5) / SS, py + (sy + 0.5) / SS) for sy in range(SS) for sx in range(SS))
            if hits:
                img[py][px] = max(img[py][px], 255 * hits / (SS * SS))


def render(launches: int) -> list[list[int]]:
    """The icon's alpha, row by row (0-255): the stock ship icon with `launches` (1 or 2) on its stern."""
    img = [[float(v) for v in row] for row in _decode(TUG)]
    _launch_at(img, *STARBOARD)
    if launches >= 2:
        _launch_at(img, *PORT)
    return [[min(255, round(v)) for v in row] for row in img]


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
