"""Checks of the tools that need no game content: finding Steam libraries, and paths inside a
game's folder whatever the case of the names on disk (tools/steam_paths.py). On Linux the second
is a real test (its file system tells "Sound" from "sound"); on Windows it only has to hold.

usage: python tools/check_paths.py     (exit code 1 on a failure)
"""
import os
import shutil
import sys
import tempfile

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import steam_paths as sp  # noqa: E402

failures = 0
checks = 0


def check(ok, what):
    global failures, checks
    checks += 1
    if not ok:
        failures += 1
        print("  FAIL", what)


def main():
    # ---- the library list Steam keeps
    win = '"libraryfolders"\n{\n\t"0"\n\t{\n\t\t"path"\t\t"C:\\\\Program Files (x86)\\\\Steam"\n\t}\n\t"1"\n\t{\n\t\t"path"\t\t"E:\\\\SteamLibrary"\n\t}\n}\n'
    check(sp.library_paths(win) == ["C:\\Program Files (x86)\\Steam", "E:\\SteamLibrary"], "a Windows library list: %s" % sp.library_paths(win))
    deck = '"libraryfolders"\n{\n\t"0"\n\t{\n\t\t"path"\t\t"/home/deck/.local/share/Steam"\n\t}\n\t"1"\n\t{\n\t\t"path"\t\t"/run/media/mmcblk0p1"\n\t}\n}\n'
    check(sp.library_paths(deck) == ["/home/deck/.local/share/Steam", "/run/media/mmcblk0p1"], "a Steam Deck's list with its SD card: %s" % sp.library_paths(deck))

    # ---- a game's folder as Linux has it: not every name in lower case
    root = tempfile.mkdtemp(prefix="hl2kart_paths_")
    try:
        os.makedirs(os.path.join(root, "valve", "sound", "Hgrunt"))
        os.makedirs(os.path.join(root, "valve", "models"))
        os.makedirs(os.path.join(root, "valve_hd", "gfx", "env"))
        for rel in ("valve/sound/Hgrunt/GO!.wav", "valve/models/W_9mmAR.mdl", "valve/halflife.wad", "valve_hd/gfx/env/DesertRT.tga"):
            with open(os.path.join(root, *rel.split("/")), "wb") as f:
                f.write(b"x")
        sp._listings.clear()
        for asked in (("valve", "sound", "hgrunt/go!.wav"), ("valve", "models", "w_9mmar.mdl"), ("VALVE", "HalfLife.WAD"),
                      ("valve_hd", "gfx", "env", "desertrt.tga"), ("valve\\sound\\hgrunt\\go!.wav",)):
            got = sp.game_path(root, *asked)
            check(os.path.isfile(got), "%s is found whatever its case (%s)" % ("/".join(asked), got))
        got = sp.game_path(root, "valve", "sound", "hgrunt", "go!.wav")
        if os.path.exists(os.path.join(root, "valve", "sound", "hgrunt")) is False:
            # a file system that tells the case apart: the answer has to be the disk's own spelling
            check(got.endswith(os.path.join("Hgrunt", "GO!.wav")), "the path comes back as the disk spells it (%s)" % got)
        missing = sp.game_path(root, "valve", "sound", "nothing", "here.wav")
        check(not os.path.exists(missing) and missing.endswith(os.path.join("nothing", "here.wav")),
              "a file that is not there comes back as asked (%s)" % missing)
        check(sp.game_path(root) == root, "no names: the folder itself")

        # ---- a game by its environment variable
        os.environ["HL2KART_CHECK_ROOT"] = root
        check(sp.find_game("Half-Life", "HL2KART_CHECK_ROOT") == root, "the environment variable names the folder")
        del os.environ["HL2KART_CHECK_ROOT"]
    finally:
        shutil.rmtree(root, ignore_errors=True)
    where = sp.find_game("No Such Game 12345", "HL2KART_NO_SUCH_VARIABLE")
    check(where.endswith(os.path.join("common", "No Such Game 12345")), "a game that is not installed: where it would be (%s)" % where)
    print("check_paths: %d checks, failures: %d" % (checks, failures))
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
