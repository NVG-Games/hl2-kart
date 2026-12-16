"""Prints the GitHub release notes for a version: its CHANGELOG.md section plus
how to install. usage: python tools/release_notes.py 0.1.0"""
import os
import re
import sys

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))


def section(version):
    text = open(os.path.join(ROOT, "CHANGELOG.md"), encoding="utf-8").read()
    m = re.search(r"^## \[%s\][^\n]*\n(.*?)(?=^## \[|\Z)" % re.escape(version), text, re.M | re.S)
    return m.group(1).strip() if m else "See CHANGELOG.md."


def main():
    # (the notes hold Russian since 0.4.0: a Windows console or a redirected stdout is not UTF-8 by
    # itself, and the release workflow runs this on a Windows runner)
    sys.stdout.reconfigure(encoding="utf-8")
    v = sys.argv[1]
    print(section(v))
    print(r"""
## Install

You need **Half-Life 2** and **Half-Life** on Steam.

**Windows 10 or 11:** download **`HL2Kart-v%s-windows.zip`** below, unzip it anywhere and
run **Play HL2 Kart.bat**. If Windows SmartScreen warns about an unknown app: *More info* ->
*Run anyway*.

**Linux and the Steam Deck:** download **`HL2Kart-v%s-linux.tar.gz`** below, unpack it in
your home folder and run **Play HL2 Kart.sh**. On a Steam Deck do that in Desktop Mode, then
in Steam choose *Games* -> *Add a Non-Steam Game to My Library* and pick `Play HL2 Kart.sh`, and
it starts from Gaming Mode. The Linux download is built and started by an automated check, but
nobody has played it on a real Linux PC or a Deck yet: reports are welcome.

The first start builds the game from your two games (2-5 minutes, about 2 GB); after that it
starts straight into the menu.

The download holds the game's code, Godot 4.7 and a small Python to build the content.
**Nothing from Valve is included**: models, textures, sounds and music are made on your
computer from your own copies. Free, non-commercial fan project, not affiliated with
Valve; see LEGAL.md.
""" % (v, v))


if __name__ == "__main__":
    main()
