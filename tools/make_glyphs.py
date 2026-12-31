#!/usr/bin/env python3
"""The Twelve Fragments: the phrase, the glyph images and the arc's data (tools/fragments/README.md).

Each fragment's glyph is two Cistercian numerals inside a broken ring (the gate's ring):
  the short staff, left:  its place in the phrase, 1-12
  the tall staff, right:  its word, a place 0-2047 in the BIP-39 word list
A Cistercian numeral is one upright staff; a digit 1-9 is a small stroke shape at a corner: units top right, tens top
left (mirrored), hundreds bottom right (flipped), thousands bottom left (both). An empty corner is zero.
The ring differs per fragment (how many gaps, how far it is turned): that shape is what its socket in the hub fits.
A short tick with a hollow tip stands out of the ring at the top: the fragment lies with that tip toward the hub.

Ordered by place, the twelve words are the makers' message (tools/fragments/phrase.txt: "twelve voice one song, open
gate, enter, truth wait beyond, welcome family"; the user, 2026-12-30, in place of twelve random words) and a valid
BIP-39 seed phrase: the tool refuses one whose last word fails the checksum and lists the last words that fit. A
puzzle only: never funded.

    python3 tools/make_glyphs.py            # write the images and ee/ragtag/missions/fragments/data.lua
    python3 tools/make_glyphs.py --check    # exit 1 if they are not what the inputs make (check.py runs this)

Stdlib only: the images are drawn by a small anti-aliased rasteriser here and written as PNG with zlib.
"""
import argparse
import hashlib
import math
import struct
import sys
import zlib
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "tools" / "fragments"
IMG_DIR = ROOT / "ee" / "ragtag" / "img" / "fragments"
LUA_OUT = ROOT / "ee" / "ragtag" / "missions" / "fragments" / "data.lua"
IMG_LUA = "ragtag/img/fragments/"     # the path the game loads them by
WORDLIST_SHA256 = "2f5eed53a4727b4bf8880d8f3f199efc90e58503646d9ff8eff3a2ed3b24dbda"

SIZE = 512             # the image, pixels
VIEW = 170.0           # the drawing's own units (the planning page's sample)
BG = (13, 22, 34)
INK = (159, 231, 245)


# ── The phrase ──────────────────────────────────────────────────────────────

def words():
    raw = (SRC / "bip39_english.txt").read_bytes()
    if hashlib.sha256(raw).hexdigest() != WORDLIST_SHA256:
        sys.exit("bip39_english.txt is not the BIP-39 English list (SHA-256 differs)")
    out = raw.decode().split()
    assert len(out) == 2048
    return out


def phrase_words():
    """The makers' message: the twelve words in tools/fragments/phrase.txt (# lines ignored)."""
    lines = (SRC / "phrase.txt").read_text().splitlines()
    return " ".join(l for l in lines if not l.lstrip().startswith("#")).split()


def _checksum_ok(nums):
    """A BIP-39 phrase's last 4 bits are the first 4 of the SHA-256 of the 128 bits before them."""
    bits = 0
    for n in nums:
        bits = (bits << 11) | n
    entropy = (bits >> 4).to_bytes(16, "big")
    return hashlib.sha256(entropy).digest()[0] >> 4 == bits & 0xF


def phrase(ws):
    """The twelve word numbers, by place. Exits unless phrase.txt is a valid BIP-39 phrase (saying which last words
    would make it one)."""
    text = phrase_words()
    if len(text) != 12:
        sys.exit(f"tools/fragments/phrase.txt: {len(text)} words, not 12")
    missing = [w for w in text if w not in ws]
    if missing:
        sys.exit("tools/fragments/phrase.txt: not in the BIP-39 list: " + ", ".join(missing))
    nums = [ws.index(w) for w in text]
    if not _checksum_ok(nums):
        fits = [ws[n] for n in range(2048) if _checksum_ok(nums[:11] + [n])]
        sys.exit(f"tools/fragments/phrase.txt: \"{text[11]}\" fails the BIP-39 checksum after the first eleven words;"
                 f" these last words fit:\n" + " ".join(fits))
    return nums


def ring_of(place):
    """Fragment `place`'s ring: gaps (2-4) and how far it is turned (degrees). Twelve different shapes."""
    i = place - 1
    return 2 + i % 3, (i // 3) * 15


def image_name(place):
    """A neutral file name (a folder listing gives no order away)."""
    text = " ".join(phrase_words())
    return hashlib.sha256(f"fragment-glyph-{place}-{text}".encode()).hexdigest()[:10] + ".png"


# ── Shapes (in VIEW units) ─────────────────────────────────────────────────

def digit_strokes(d):
    """Digit d (1-9) in the units corner, in a unit box: x out from the staff (0..1), y down from the end (0..1)."""
    one, two = [(0, 0, 1, 0)], [(0, 1, 1, 1)]
    three, four = [(0, 0, 1, 1)], [(0, 1, 1, 0)]
    six = [(1, 0, 1, 1)]
    return {1: one, 2: two, 3: three, 4: four, 5: one + four, 6: six, 7: one + six, 8: two + six,
            9: one + two + six}[d]


def staff(n, cx, top, h, w, width):
    """Segments drawing n (0-9999) as a Cistercian numeral."""
    segs = [("seg", cx, top, cx, top + h, width)]
    digits = [n % 10, n // 10 % 10, n // 100 % 10, n // 1000 % 10]   # units, tens, hundreds, thousands
    for place, d in enumerate(digits):
        if d == 0:
            continue
        sx = 1 if place in (0, 2) else -1
        bottom = place >= 2
        for x0, y0, x1, y1 in digit_strokes(d):
            def pt(x, y):
                return cx + sx * x * w, (top + h - y * w) if bottom else (top + y * w)
            ax, ay = pt(x0, y0)
            bx, by = pt(x1, y1)
            segs.append(("seg", ax, ay, bx, by, width))
    return segs


def glyph_shapes(place, word):
    c, r = VIEW / 2, 66.0
    gaps, turn = ring_of(place)
    shapes = []
    span, gap = 360 / gaps, 34
    for g in range(gaps):
        a0 = turn + g * span + gap / 2
        a1 = turn + (g + 1) * span - gap / 2
        shapes.append(("arc", c, c, r, a0, a1, 4.5))
    # The marker: a tick out of the ring at the top, with a hollow tip.
    shapes.append(("seg", c, c - r + 4, c, c - r - 6, 4.0))
    shapes.append(("ring", c, c - r - 11, 5.0, 2.6))
    # (Spread apart on the user's playtest, 2026-12-16: the place's strokes nearly touched the word's.)
    shapes += staff(place, 47, 62, 52, 14, 4.2)      # the place
    shapes += staff(word, 104, 38, 96, 22, 5.0)      # the word (any further right touches the ring)
    return shapes


# ── Rasterising ─────────────────────────────────────────────────────────────

def _seg_dist(px, py, x0, y0, x1, y1):
    dx, dy = x1 - x0, y1 - y0
    l2 = dx * dx + dy * dy
    t = 0.0 if l2 == 0 else max(0.0, min(1.0, ((px - x0) * dx + (py - y0) * dy) / l2))
    qx, qy = x0 + t * dx - px, y0 + t * dy - py
    return math.sqrt(qx * qx + qy * qy)


def _arc_dist(px, py, cx, cy, r, a0, a1):
    """Distance to an arc from compass angle a0 to a1 (degrees, 0 = up, clockwise)."""
    dx, dy = px - cx, py - cy
    ang = (math.degrees(math.atan2(dx, -dy)) - a0) % 360
    if ang <= (a1 - a0) % 360 or (a1 - a0) >= 360:
        return abs(math.sqrt(dx * dx + dy * dy) - r)
    best = 1e9
    for a in (a0, a1):
        ex, ey = cx + r * math.sin(math.radians(a)), cy - r * math.cos(math.radians(a))
        best = min(best, math.hypot(px - ex, py - ey))
    return best


def _dist(shape, x, y):
    kind = shape[0]
    if kind == "seg":
        return _seg_dist(x, y, *shape[1:5])
    if kind == "arc":
        return _arc_dist(x, y, *shape[1:6])
    if kind == "ring":
        return abs(math.hypot(x - shape[1], y - shape[2]) - shape[3])
    raise ValueError(kind)


def _bbox(shape, pad):
    kind = shape[0]
    if kind == "seg":
        _, x0, y0, x1, y1, _w = shape
        return min(x0, x1) - pad, min(y0, y1) - pad, max(x0, x1) + pad, max(y0, y1) + pad
    _, cx, cy, r = shape[:4]
    return cx - r - pad, cy - r - pad, cx + r + pad, cy + r + pad


def render(shapes):
    k = SIZE / VIEW
    core = [[0.0] * SIZE for _ in range(SIZE)]
    glow = [[0.0] * SIZE for _ in range(SIZE)]
    for s in shapes:
        half = s[-1] / 2
        glow_r = half + 7
        x0, y0, x1, y1 = _bbox(s, glow_r + 1)
        for py in range(max(0, int(y0 * k)), min(SIZE, int(y1 * k) + 2)):
            y = (py + 0.5) / k
            row_c, row_g = core[py], glow[py]
            for px in range(max(0, int(x0 * k)), min(SIZE, int(x1 * k) + 2)):
                d = _dist(s, (px + 0.5) / k, y)
                a = max(0.0, min(1.0, (half - d) * k + 0.5))
                if a > row_c[px]:
                    row_c[px] = a
                g = max(0.0, 1.0 - d / glow_r) ** 2 * 0.22 if d < glow_r else 0.0
                if g > row_g[px]:
                    row_g[px] = g
    rows = []
    for py in range(SIZE):
        row = bytearray([0])
        for px in range(SIZE):
            a = max(core[py][px], glow[py][px])
            row += bytes(int(BG[i] + (INK[i] - BG[i]) * a + 0.5) for i in range(3))
        rows.append(bytes(row))
    return png(b"".join(rows))


def png(raw):
    def chunk(tag, data):
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)
    return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", SIZE, SIZE, 8, 2, 0, 0, 0))
            + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))


# ── The arc's data ──────────────────────────────────────────────────────────

def lua_data(ws, ph):
    out = ["-- ee/ragtag/missions/fragments/data.lua",
           "-- GENERATED by tools/make_glyphs.py from tools/fragments/ (README there). Do not edit by hand.",
           "-- The BIP-39 English word list: Marek Palatinus, Pavol Rusnak, Aaron Voisine, Sean Bowe; 2-clause BSD licence",
           "-- (https://github.com/bitcoin/bips/blob/master/bip-0039/english.txt).",
           "-- FRAGDATA.phrase: the twelve word numbers (0-2047) by place: a valid BIP-39 phrase, a puzzle only, never funded.",
           "",
           "FRAGDATA = {}",
           "FRAGDATA.phrase = {" + ", ".join(str(w) for w in ph) + "}",
           "FRAGDATA.glyph = {"]
    for p in range(1, 13):
        out.append(f'    "{IMG_LUA}{image_name(p)}",')
    out.append("}")
    out.append("-- Each fragment's ring: {gaps, turned by (degrees)}: the shape its socket fits.")
    out.append("FRAGDATA.ring = {" + ", ".join("{%d, %d}" % ring_of(p) for p in range(1, 13)) + "}")
    out.append("FRAGDATA.words = {")
    for i in range(0, 2048, 8):
        out.append("    " + " ".join(f'"{w}",' for w in ws[i:i + 8]))
    out.append("}")
    return "\n".join(out) + "\n"


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--check", action="store_true", help="exit 1 if the outputs are stale")
    args = ap.parse_args()
    ws = words()
    ph = phrase(ws)
    want_lua = lua_data(ws, ph)
    want_imgs = {image_name(p): (p, ph[p - 1]) for p in range(1, 13)}
    if args.check:
        stale = []
        if not LUA_OUT.exists() or LUA_OUT.read_text() != want_lua:
            stale.append(str(LUA_OUT.relative_to(ROOT)))
        for name in want_imgs:
            if not (IMG_DIR / name).exists():
                stale.append(f"ee/ragtag/img/fragments/{name}")
        extra = [p.name for p in IMG_DIR.glob("*.png") if p.name not in want_imgs] if IMG_DIR.exists() else []
        stale += [f"ee/ragtag/img/fragments/{n} (not a glyph)" for n in extra]
        if stale:
            print("stale (run python3 tools/make_glyphs.py): " + ", ".join(stale))
            return 1
        return 0
    LUA_OUT.parent.mkdir(parents=True, exist_ok=True)
    LUA_OUT.write_text(want_lua)
    IMG_DIR.mkdir(parents=True, exist_ok=True)
    for old in IMG_DIR.glob("*.png"):
        if old.name not in want_imgs:
            old.unlink()
    for name, (place, word) in sorted(want_imgs.items(), key=lambda kv: kv[1][0]):
        (IMG_DIR / name).write_bytes(render(glyph_shapes(place, word)))
        print(f"place {place:2d}  word {word:4d} {ws[word]:<10s} ring {ring_of(place)}  {name}")
    print("wrote", LUA_OUT.relative_to(ROOT))
    return 0


if __name__ == "__main__":
    sys.exit(main())
