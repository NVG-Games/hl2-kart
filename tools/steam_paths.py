"""Find the player's own Half-Life installs: HL2_ROOT / HL1_ROOT environment
variables first, then every Steam library listed in libraryfolders.vdf.

Windows, Linux (Steam from the distribution, Flatpak or Snap) and the Steam Deck (the internal
drive and SD cards: their libraries are in libraryfolders.vdf like any other)."""
import os
import re
import sys


def _steam_dirs():
    out = []
    if sys.platform == "win32":
        try:
            import winreg
            for hive, key in ((winreg.HKEY_CURRENT_USER, r"Software\Valve\Steam"),
                              (winreg.HKEY_LOCAL_MACHINE, r"SOFTWARE\WOW6432Node\Valve\Steam")):
                try:
                    with winreg.OpenKey(hive, key) as k:
                        for name in ("SteamPath", "InstallPath"):
                            try:
                                out.append(winreg.QueryValueEx(k, name)[0])
                            except OSError:
                                pass
                except OSError:
                    pass
        except ImportError:
            pass
        out += [r"C:\Program Files (x86)\Steam", r"C:\Program Files\Steam"]
    else:
        home = os.path.expanduser("~")
        out += [os.path.join(home, ".steam", "steam"), os.path.join(home, ".steam", "root"),
                os.path.join(home, ".local", "share", "Steam"),
                # Flatpak and Snap keep Steam's own home inside theirs
                os.path.join(home, ".var", "app", "com.valvesoftware.Steam", ".local", "share", "Steam"),
                os.path.join(home, ".var", "app", "com.valvesoftware.Steam", "data", "Steam"),
                os.path.join(home, "snap", "steam", "common", ".local", "share", "Steam"),
                os.path.join(home, "Library", "Application Support", "Steam")]
    return [d for d in out if d and os.path.isdir(d)]


def library_paths(vdf_text):
    """The library folders a libraryfolders.vdf lists (Windows ones have their backslashes doubled)."""
    return [p.replace("\\\\", "\\") for p in re.findall(r'"path"\s+"([^"]+)"', vdf_text)]


def steam_libraries():
    libs = []
    for steam in _steam_dirs():
        libs.append(steam)
        for sub in ("steamapps", "SteamApps"):
            vdf = os.path.join(steam, sub, "libraryfolders.vdf")
            if os.path.exists(vdf):
                libs += library_paths(open(vdf, encoding="utf-8", errors="replace").read())
    seen = []
    for lib in libs:
        # (~/.steam/steam is a link to ~/.local/share/Steam: one library, not two)
        real = os.path.realpath(lib)
        if real not in [os.path.realpath(s) for s in seen] and os.path.isdir(lib):
            seen.append(lib)
    return seen


def find_game(folder, env):
    if os.environ.get(env):
        return os.environ[env]
    libs = steam_libraries()
    for lib in libs:
        for sub in ("steamapps", "SteamApps"):
            p = os.path.join(lib, sub, "common", folder)
            if os.path.isdir(p):
                return p
    # not installed: where it would be (the first-start screen shows this as "not found")
    if libs:
        return os.path.join(libs[0], "steamapps", "common", folder)
    if sys.platform == "win32":
        return os.path.join("C:\\Program Files (x86)\\Steam\\steamapps\\common", folder)
    return os.path.join(os.path.expanduser("~"), ".local", "share", "Steam", "steamapps", "common", folder)


_listings = {}


def _names(folder):
    """{name in lower case: name on disk} of a folder (kept: the tools ask thousands of times)."""
    got = _listings.get(folder)
    if got is None:
        try:
            got = {n.lower(): n for n in os.listdir(folder)}
        except OSError:
            got = {}
        _listings[folder] = got
    return got


def game_path(root, *parts):
    """A path inside a game's folder, whatever the case of the names on disk. The games were made on
    Windows, where "Sound/Hgrunt/GO!.wav" and "sound/hgrunt/go!.wav" are one file; on Linux they are
    two, and a game's files are not all in lower case. Returns the path as the disk has it, or as it
    was asked for from the first name that is not there."""
    path = root
    names = [n for part in parts for n in part.replace("\\", "/").split("/") if n]
    for i, name in enumerate(names):
        direct = os.path.join(path, name)
        if os.path.exists(direct):
            path = direct
            continue
        real = _names(path).get(name.lower())
        if real is None:
            return os.path.join(path, *names[i:])
        path = os.path.join(path, real)
    return path


HL2_ROOT = find_game("Half-Life 2", "HL2_ROOT")
HL1_ROOT = find_game("Half-Life", "HL1_ROOT")

if __name__ == "__main__":
    if "--json" in sys.argv:
        import json
        print(json.dumps({"hl2": HL2_ROOT, "hl2_ok": os.path.isdir(game_path(HL2_ROOT, "hl2")),
                          "hl1": HL1_ROOT, "hl1_ok": os.path.isdir(game_path(HL1_ROOT, "valve"))}))
    else:
        print("Half-Life 2:", HL2_ROOT, "(found)" if os.path.isdir(HL2_ROOT) else "(MISSING)")
        print("Half-Life:  ", HL1_ROOT, "(found)" if os.path.isdir(HL1_ROOT) else "(MISSING)")
