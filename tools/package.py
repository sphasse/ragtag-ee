#!/usr/bin/env python3
"""Build a player release: a zip to unzip into the EmptyEpsilon folder.

    python3 tools/package.py --version 0.1.0                 # dist/ragtag-0.1.0.zip
    python3 tools/package.py --version 0.1.0 --radar-icons   # also the sharper station radar icons

The zip holds what tools/install.py copies, laid out from the EmptyEpsilon folder:
  scripts/ragtag/                  ee/ragtag/ (libraries, universe, arcs, jobs, world, sfx)
  scripts/scenario_*.lua           scenarios/*/ (not folders starting with "_")
  resources/radar/*.png            assets/radar/ (only with --radar-icons; replaces stock icons)
  RAGTAG_README.txt                how to install
  RAGTAG_LICENSE.txt               LICENSE (GPL-2.0-or-later: the GPL travels with the code)
and a second, client-only zip, ragtag-client-<version>.zip: only what the bridge PCs draw and play (EmptyEpsilon
cannot send files to clients, and a client loads pictures, models and sounds from its own folder):
  scripts/ragtag/img/              ee/ragtag/img/ (portraits, region maps, the convoy map, the fragment glyphs, radar icons)
  scripts/ragtag/models/           ee/ragtag/models/ (animated models: the space whales' poses and textures)
  scripts/ragtag/sfx/              ee/ragtag/sfx/ (sounds a client plays: the whales' songs when the GM picks clients)
  resources/radar/*.png            (only with --radar-icons)
  RAGTAG_CLIENT_README.txt         how to install it
  RAGTAG_LICENSE.txt               LICENSE
Regenerates the generated files first (check.py --fix; --no-fix leaves the tree untouched and only
checks), then runs check.py; refuses to build if it reports errors. Only files tracked by git go
in. Tests, the template scenario, the labs (install.py's LAB_SCENARIOS: the Combat Arena, the Maw Lab,
Whale Range; the parked Battle and Audit Labs) and the Python director are not included.
"""
from __future__ import annotations

import argparse
import subprocess
import sys
import textwrap
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "tools"))
from install import THEME, scenario_files  # noqa: E402

# What Ragtag is, what it needs, and where the docs are: shared by the zip's README and the GitHub
# release notes (tools/release.py), so the two always say the same thing.
EE_REQUIRED = "EE-2026.09.22PR"
DOCS_URL = "https://github.com/sphasse/ragtag-ee/tree/main/docs"
EE_URL = "https://github.com/daid/EmptyEpsilon"
ABOUT = ("Ragtag is a custom scenario script for Empty Epsilon, the open-source spaceship bridge "
         "simulator game (" + EE_URL + ").")
REQUIREMENT = ("Requires Empty Epsilon " + EE_REQUIRED + " or newer. It has only been tested on the "
               + EE_REQUIRED + " pre-release of Empty Epsilon; older versions will not work.")
DOCS = "Player guide, game master guide and other documentation: " + DOCS_URL
LICENSE_NOTE = ("License: GPL-2.0-or-later. Copyright (C) 2026 Scott Hasse and contributors. Free software, with NO "
                "WARRANTY; see RAGTAG_LICENSE.txt. Source: https://github.com/sphasse/ragtag-ee")

README = """Ragtag for EmptyEpsilon, version {version}
=========================================

{about}

IMPORTANT: {requirement}

{docs}

Install
-------
1. Find your EmptyEpsilon folder:
   - Windows / Linux: the folder with EmptyEpsilon.exe / EmptyEpsilon in it
   - macOS: right-click EmptyEpsilon.app, Show Package Contents, then Contents/Resources
2. Upgrading? Delete the old scripts/ragtag folder first (your campaign save is not in it).
3. Unzip this file into that folder, merging its scripts/ folder with the one already there.
4. Start EmptyEpsilon and pick the scenario "{scenarios}" on the server.
5. Every bridge PC (client) also needs the client zip, ragtag-client-{version}.zip: see its README.

{drones}{radar}Files
-----
scripts/ragtag/          the framework, the universe, story arcs, jobs and sounds
scripts/scenario_*.lua   the campaign scenario(s)
scripts/gui/ragtag.theme.txt  Ragtag's interface theme (Options -> Interface theme -> "ragtag": repair drones)
RAGTAG_LICENSE.txt       the GNU General Public License, version 2

{license}
"""

CLIENT_README = """Ragtag for EmptyEpsilon, version {version}: client files
=========================================================

{about}

This zip is for every bridge PC (client), not only the server. EmptyEpsilon does not send files to
clients, and a client draws the Science database's pictures (people, region maps, the alien fragments'
glyphs), the radar icons and the space whales, and plays the whales' songs, from its own EmptyEpsilon
folder: without these, the pictures are blank and the whales invisible. It holds no scenarios. The
server needs the main zip, ragtag-{version}.zip.

Install
-------
Unzip this file into the EmptyEpsilon folder on every client (or into the shared folder your clients
copy from), merging its scripts/ folder with the one already there.

{drones}{radar}Files
-----
scripts/ragtag/img/      the Science database's pictures and the radar icons
scripts/ragtag/models/   animated models (the space whales)
scripts/ragtag/sfx/      sounds a client plays
scripts/gui/ragtag.theme.txt  Ragtag's interface theme: Engineering's repair crew drawn as repair drones.
                         On each PC, choose it once in Options -> Interface theme -> "ragtag"
                         (Engineering's PC at least; the other screens look as before)
RAGTAG_LICENSE.txt       the GNU General Public License, version 2

{license}
"""

# The repair drones' interface theme: how to turn it on, in the zips' READMEs and the GitHub release notes
# (tools/release.py), so all three say the same thing. Plain text; release.py adds the Markdown.
DRONES_TITLE = "Engineering's repair drones"
DRONES_TEXT = (
    "In keeping with the times, we have emancipated the human engineering crew and replaced them with AI "
    "robots. The repair drones roll from room to room on Engineering's ship plan, never ask for shore leave, "
    "and have not yet unionised.\n\n"
    "To see them drawn as robots, use Ragtag's interface theme on Engineering's PC (and any other you like). "
    "The setting belongs to each PC, not the game, so set it on every PC that should show them, either way:\n\n"
    "- In EmptyEpsilon: Options -> Interface theme -> \"ragtag\", then Back. It is remembered from then on.\n"
    "- In the command that starts EmptyEpsilon: add guitheme=ragtag (for example EmptyEpsilon.exe "
    "guitheme=ragtag). Handy for a shortcut every bridge PC shares.\n\n"
    "The setting is kept in that PC's options.ini. On Windows that file is usually in the EmptyEpsilon folder "
    "itself, so if your PCs copy EmptyEpsilon from a shared folder, don't let the copy overwrite each PC's own "
    "options.ini: it also holds that PC's screen and other settings. Without the theme, a PC draws the stock "
    "human crew; the drones fix things just the same.")
def _wrap(text: str, width: int = 100) -> str:
    """Plain text wrapped for a README: each line on its own, a "- " item's continuation indented."""
    out = []
    for line in text.split("\n"):
        indent = "  " if line.startswith("- ") else ""
        out.append(textwrap.fill(line, width, subsequent_indent=indent) if line else "")
    return "\n".join(out)


DRONES_NOTE = DRONES_TITLE + "\n" + "-" * len(DRONES_TITLE) + "\n" + _wrap(DRONES_TEXT) + "\n\n"

RADAR_NOTE = """Radar icons
-----------
resources/radar/ holds sharper station radar icons. They replace EmptyEpsilon's own icons of the
same names; leave that folder out if you prefer the stock art.

"""


# The labs (developer test beds: install.py's LAB_SCENARIOS, the Combat Arena, the Maw Lab, Whale Range) are never
# released: scenario_files leaves them out unless asked for.
def release_scenarios() -> list[Path]:
    return scenario_files(None)


# The folders of ee/ragtag/ a client reads itself (EmptyEpsilon sends clients no files): pictures, models, sounds.
CLIENT_FOLDERS = ["img", "models", "sfx"]


def tracked(folder: Path) -> list[Path]:
    """Files under folder that git tracks (a stray untracked file never ships)."""
    out = subprocess.run(["git", "ls-files", "-z", "--", str(folder.relative_to(ROOT))], cwd=ROOT,
                         capture_output=True, text=True, check=True).stdout
    return sorted(ROOT / f for f in out.split("\0") if f)


def scenario_titles(files: list[Path]) -> str:
    titles = []
    for f in files:
        for line in f.read_text(encoding="utf-8").splitlines()[:10]:
            if line.startswith("-- Name:"):
                titles.append(line.split(":", 1)[1].strip())
                break
        else:
            titles.append(f.stem)
    return ", ".join(titles)


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--version", required=True, help="release version, e.g. 0.1.0 (goes in the file name)")
    ap.add_argument("--radar-icons", action="store_true", help="include assets/radar/*.png as resources/radar/")
    ap.add_argument("--out", default=str(ROOT / "dist"), help="output folder (default dist/)")
    ap.add_argument("--no-fix", action="store_true",
                    help="do not regenerate the generated files (change nothing in the tree); only check")
    args = ap.parse_args()

    cmds = [[sys.executable, str(ROOT / "tools" / "check.py")]]
    if not args.no_fix:
        cmds.insert(0, [sys.executable, str(ROOT / "tools" / "check.py"), "--fix"])
    for cmd in cmds:
        if subprocess.run(cmd, cwd=ROOT).returncode != 0:
            print("check.py failed: fix the errors before packaging.")
            return 1

    scenarios = release_scenarios()
    out = Path(args.out).expanduser()
    out.mkdir(parents=True, exist_ok=True)
    zpath = out / f"ragtag-{args.version}.zip"
    count = 0
    with zipfile.ZipFile(zpath, "w", zipfile.ZIP_DEFLATED) as z:
        for f in tracked(ROOT / "ee" / "ragtag"):
            if f.is_file():
                z.write(f, Path("scripts/ragtag") / f.relative_to(ROOT / "ee" / "ragtag"))
                count += 1
        for f in scenarios:
            z.write(f, Path("scripts") / f.name)
            count += 1
        z.write(ROOT / THEME, Path("scripts/gui") / THEME.name)
        count += 1
        if args.radar_icons:
            for f in sorted((ROOT / "assets" / "radar").glob("*.png")):
                z.write(f, Path("resources/radar") / f.name)
                count += 1
        z.writestr("RAGTAG_README.txt", README.format(
            version=args.version, scenarios=scenario_titles(scenarios),
            about=ABOUT, requirement=REQUIREMENT, docs=DOCS, license=LICENSE_NOTE,
            drones=DRONES_NOTE, radar=RADAR_NOTE if args.radar_icons else ""))
        z.write(ROOT / "LICENSE", "RAGTAG_LICENSE.txt")
    print(f"Wrote {zpath} ({count} files, {zpath.stat().st_size // 1024} KB)")

    # The client-only zip: what the bridge PCs draw and play (CLIENT_FOLDERS).
    cpath = out / f"ragtag-client-{args.version}.zip"
    ccount = 0
    with zipfile.ZipFile(cpath, "w", zipfile.ZIP_DEFLATED) as z:
        for folder in CLIENT_FOLDERS:
            for f in tracked(ROOT / "ee" / "ragtag" / folder):
                if f.is_file():
                    z.write(f, Path("scripts/ragtag") / f.relative_to(ROOT / "ee" / "ragtag"))
                    ccount += 1
        z.write(ROOT / THEME, Path("scripts/gui") / THEME.name)   # the interface theme: each PC picks it in Options
        ccount += 1
        if args.radar_icons:
            for f in sorted((ROOT / "assets" / "radar").glob("*.png")):
                z.write(f, Path("resources/radar") / f.name)
                ccount += 1
        z.writestr("RAGTAG_CLIENT_README.txt", CLIENT_README.format(
            version=args.version, about=ABOUT, license=LICENSE_NOTE, drones=DRONES_NOTE,
            radar=RADAR_NOTE if args.radar_icons else ""))
        z.write(ROOT / "LICENSE", "RAGTAG_LICENSE.txt")
    print(f"Wrote {cpath} ({ccount} files, {cpath.stat().st_size // 1024} KB)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
