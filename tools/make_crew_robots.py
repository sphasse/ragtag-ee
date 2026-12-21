"""Draw the repair drones: Engineering's crew as small tracked robots instead of people.

    python tools/make_crew_robots.py                 # writes ee/ragtag/img/crew/robot0.png .. robot5.png
    python tools/make_crew_robots.py --preview p.png # also an enlarged strip of the six frames

Needs Pillow. EmptyEpsilon draws the repair crew on Engineering's ship plan from a GUI theme's [ship_crew] image: a
name followed by 0.png .. 5.png, a six-frame walk cycle, 57 x 57 pixels, facing right (+x) and turned by the engine
as a crew member moves. Ragtag's theme (ee/ragtag/gui/ragtag.theme.txt, installed to scripts/gui/, chosen per PC in
Options -> Interface theme) points it at these. Each frame: a chassis on two treads whose cleats roll on, a sensor
head with a glowing eye at the front, two manipulator arms reaching forward in turn (as the stock crew swing their
arms), a status light on the back that blinks.
"""
from __future__ import annotations

import argparse
import math
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "ee" / "ragtag" / "img" / "crew"
SIZE = 57          # the stock frames' size
FRAMES = 6
K = 8              # drawn this many times larger, then scaled down (smooth edges)

STEEL = (132, 146, 164, 255)
STEEL_LIGHT = (176, 188, 204, 255)
DARK = (34, 39, 48, 255)
TREAD = (52, 56, 64, 255)
CLEAT = (104, 110, 122, 255)
EYE = (255, 176, 64, 255)
LED_ON = (90, 255, 140, 255)
LED_OFF = (40, 90, 60, 255)


def frame(i: int) -> Image.Image:
    s = SIZE * K
    c = s / 2
    img = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    u = K * 1.4   # one unit of the drawing: 1.4 pixels of the final frame (as wide as the stock crew's shoulders)
    w1 = round(u)  # line widths must be whole pixels

    # Treads, either side (the drone faces +x, so they run along x above and below the chassis).
    for side in (-1, 1):
        y0 = c + side * 8.5 * u - 3 * u
        box = (c - 11 * u, y0, c + 9 * u, y0 + 6 * u)
        d.rounded_rectangle(box, radius=3 * u, fill=TREAD, outline=DARK, width=w1)
        # Cleats roll back as it drives forward: shifted a sixth of their spacing each frame.
        step = 3.3 * u
        off = (i / FRAMES) * step
        x = box[0] + 1.5 * u - off
        while x < box[2] - 1.5 * u:
            if x > box[0] + 1.2 * u:
                d.line([(x, y0 + 1.2 * u), (x, y0 + 4.8 * u)], fill=CLEAT, width=w1)
            x += step

    # Arms: from the front corners, reaching forward in turn.
    for side, phase in ((-1, 0.0), (1, math.pi)):
        reach = 3.0 + 2.2 * math.sin(2 * math.pi * i / FRAMES + phase)
        sy = c + side * 5 * u
        ex, ey = c + (8 + reach) * u, sy + side * 0.5 * u
        d.line([(c + 5 * u, sy), (ex, ey)], fill=DARK, width=int(2.6 * u))
        d.line([(c + 5 * u, sy), (ex, ey)], fill=STEEL_LIGHT, width=int(1.4 * u))
        for jaw in (-1, 1):   # a two-finger gripper
            d.line([(ex, ey), (ex + 1.8 * u, ey + jaw * 1.2 * u)], fill=DARK, width=int(1.2 * u))

    # Chassis.
    body = (c - 9 * u, c - 6 * u, c + 6 * u, c + 6 * u)
    d.rounded_rectangle(body, radius=3 * u, fill=STEEL, outline=DARK, width=w1)
    d.line([(c - 3 * u, c - 5 * u), (c - 3 * u, c + 5 * u)], fill=DARK, width=max(1, w1 // 2))   # a panel seam
    d.rectangle((c - 7.5 * u, c - 1.5 * u, c - 5 * u, c + 1.5 * u), fill=DARK)                   # a vent

    # Sensor head at the front, with its eye.
    d.ellipse((c + 1 * u, c - 4.5 * u, c + 9 * u, c + 4.5 * u), fill=DARK)
    d.ellipse((c + 1.8 * u, c - 3.7 * u, c + 8.2 * u, c + 3.7 * u), fill=(70, 78, 92, 255))
    eye = (c + 5.5 * u, c - 2.6 * u, c + 7.6 * u, c + 2.6 * u)
    glow = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    ImageDraw.Draw(glow).ellipse((eye[0] - 2 * u, eye[1] - 2 * u, eye[2] + 2 * u, eye[3] + 2 * u), fill=EYE[:3] + (120,))
    img.alpha_composite(glow.filter(ImageFilter.GaussianBlur(2 * u)))
    d = ImageDraw.Draw(img)
    d.ellipse(eye, fill=EYE)

    # Status light on the back: blinks.
    led = LED_ON if i < FRAMES // 2 else LED_OFF
    d.ellipse((c - 8.2 * u, c - 4.8 * u, c - 6.2 * u, c - 2.8 * u), fill=led)

    return img.resize((SIZE, SIZE), Image.LANCZOS)


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--preview", help="also write an enlarged strip of the frames here")
    args = ap.parse_args()
    OUT.mkdir(parents=True, exist_ok=True)
    frames = [frame(i) for i in range(FRAMES)]
    for i, im in enumerate(frames):
        im.save(OUT / f"robot{i}.png", optimize=True)
    if args.preview:
        strip = Image.new("RGBA", (SIZE * 5 * FRAMES, SIZE * 5), (40, 40, 50, 255))
        for i, im in enumerate(frames):
            strip.alpha_composite(im.resize((SIZE * 5, SIZE * 5), Image.NEAREST), (i * SIZE * 5, 0))
        strip.save(args.preview)
    print(f"{FRAMES} frames -> {OUT.relative_to(ROOT)}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
