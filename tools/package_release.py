"""Builds a release download: HL2Kart-v<version>-windows.zip, or with --platform linux
HL2Kart-v<version>-linux.tar.gz (Linux and the Steam Deck).

It holds the game's code (this repository), Godot 4.7 (MIT license) and a Python of its own
with numpy and Pillow, so players need nothing but their own Half-Life 2 and Half-Life. No
Valve content goes into it: on the first start the game builds that from the player's games
(scenes/boot.tscn).

The Linux download is built on Linux: its Python has links and its programs have run
permissions, which only an archive made there keeps.

usage: python tools/package_release.py [--platform windows|linux] [--out dist] [--cache .cache/release]
"""
import argparse
import io
import json
import os
import shutil
import subprocess
import sys
import tarfile
import urllib.request
import zipfile

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, ".."))

GODOT = "4.7.2-stable"
PYTHON = "3.12.10"
GODOT_ZIP = "https://github.com/godotengine/godot/releases/download/{v}/Godot_v{v}_win64.exe.zip"
GODOT_RAW = "https://raw.githubusercontent.com/godotengine/godot/{v}/{f}"
PYTHON_ZIP = "https://www.python.org/ftp/python/{v}/python-{v}-embed-amd64.zip"
# Linux: Godot's own build, and a Python that runs from any folder (python-build-standalone)
GODOT_ZIP_LINUX = "https://github.com/godotengine/godot/releases/download/{v}/Godot_v{v}_linux.x86_64.zip"
PYTHON_LINUX_BUILD = "20250517"
PYTHON_TGZ_LINUX = ("https://github.com/astral-sh/python-build-standalone/releases/download/{b}/"
                    "cpython-{v}+{b}-x86_64-unknown-linux-gnu-install_only_stripped.tar.gz")
PY_PACKAGES = ["numpy", "pillow"]
# repository paths that stay out of the download
SKIP = ("docs/", ".github/", ".gitattributes", ".gitignore")
# the other system's launcher stays out too
LAUNCHER = {"windows": "Play HL2 Kart.bat", "linux": "Play HL2 Kart.sh"}


def log(*a):
    print("[package]", *a, flush=True)


def fetch(url, cache):
    os.makedirs(cache, exist_ok=True)
    path = os.path.join(cache, url.rsplit("/", 1)[-1])
    if not os.path.exists(path):
        log("download", url)
        req = urllib.request.Request(url, headers={"User-Agent": "hl2kart-package"})
        with urllib.request.urlopen(req) as r, open(path + ".part", "wb") as f:
            shutil.copyfileobj(r, f)
        os.replace(path + ".part", path)
    return path


def copy_sources(stage, platform):
    files = subprocess.run(["git", "ls-files"], cwd=ROOT, capture_output=True, text=True, check=True).stdout.split("\n")
    others = [v for k, v in LAUNCHER.items() if k != platform]
    n = 0
    for rel in files:
        if not rel or rel.startswith(SKIP) or rel.startswith("assets/") or rel.strip('"') in others:
            continue
        dst = os.path.join(stage, rel)
        os.makedirs(os.path.dirname(dst), exist_ok=True)
        shutil.copy2(os.path.join(ROOT, rel), dst)
        n += 1
    log("sources:", n, "files")


def add_godot(stage, cache):
    gdir = os.path.join(stage, "runtime", "godot")
    os.makedirs(gdir, exist_ok=True)
    with zipfile.ZipFile(fetch(GODOT_ZIP.format(v=GODOT), cache)) as z:
        for name in z.namelist():
            base = os.path.basename(name)
            if base.endswith("_console.exe"):
                target = "godot_console.exe"
            elif base.endswith(".exe"):
                target = "godot.exe"
            else:
                continue
            with z.open(name) as src, open(os.path.join(gdir, target), "wb") as dst:
                shutil.copyfileobj(src, dst)
    lic = os.path.join(stage, "runtime", "licenses", "godot")
    os.makedirs(lic, exist_ok=True)
    for f in ("LICENSE.txt", "COPYRIGHT.txt"):
        shutil.copy(fetch(GODOT_RAW.format(v=GODOT, f=f), os.path.join(cache, "godot-" + GODOT)), os.path.join(lic, f))
    return os.path.join(gdir, "godot_console.exe")


def add_godot_linux(stage, cache):
    gdir = os.path.join(stage, "runtime", "godot")
    os.makedirs(gdir, exist_ok=True)
    out = os.path.join(gdir, "godot")
    with zipfile.ZipFile(fetch(GODOT_ZIP_LINUX.format(v=GODOT), cache)) as z:
        name = next(n for n in z.namelist() if n.endswith(".x86_64"))
        with z.open(name) as src, open(out, "wb") as dst:
            shutil.copyfileobj(src, dst)
    os.chmod(out, 0o755)
    lic = os.path.join(stage, "runtime", "licenses", "godot")
    os.makedirs(lic, exist_ok=True)
    for f in ("LICENSE.txt", "COPYRIGHT.txt"):
        shutil.copy(fetch(GODOT_RAW.format(v=GODOT, f=f), os.path.join(cache, "godot-" + GODOT)), os.path.join(lic, f))
    return out


def add_python_linux(stage, cache):
    """runtime/python/bin/python3 with numpy and Pillow, installed by that Python itself."""
    rdir = os.path.join(stage, "runtime")
    with tarfile.open(fetch(PYTHON_TGZ_LINUX.format(v=PYTHON, b=PYTHON_LINUX_BUILD), cache)) as t:
        t.extractall(rdir)  # (the archive holds one folder, "python")
    py = os.path.join(rdir, "python", "bin", "python3")
    subprocess.run([py, "-m", "pip", "install", "--quiet", "--disable-pip-version-check", "--no-warn-script-location",
                    "--only-binary=:all:"] + PY_PACKAGES, check=True)
    subprocess.run([py, "-c", "import numpy, PIL; print('numpy', numpy.__version__, 'Pillow', PIL.__version__)"], check=True)
    lib = os.path.join(rdir, "python", "lib")
    for d, subdirs, _ in os.walk(lib):
        for s in list(subdirs):
            if s in ("__pycache__", "tests", "test", "idlelib", "tkinter", "turtledemo", "ensurepip"):
                shutil.rmtree(os.path.join(d, s), ignore_errors=True)
                subdirs.remove(s)
    lic = os.path.join(stage, "runtime", "licenses", "python")
    os.makedirs(lic, exist_ok=True)
    for d, _, files in os.walk(lib):
        if d.endswith(".dist-info") or os.path.basename(d) == "licenses":
            pkg = os.path.basename(d if d.endswith(".dist-info") else os.path.dirname(d)).split("-")[0]
            for f in files:
                if f.upper().startswith(("LICENSE", "COPYING")):
                    shutil.copy(os.path.join(d, f), os.path.join(lic, pkg + "-" + f))
    for f in ("LICENSE.txt", "LICENSE"):
        src = os.path.join(lib, "python" + PYTHON.rsplit(".", 1)[0], f)
        if os.path.exists(src):
            shutil.copy(src, os.path.join(lic, "LICENSE.txt"))
            break
    return py


def add_python(stage, cache):
    pdir = os.path.join(stage, "runtime", "python")
    with zipfile.ZipFile(fetch(PYTHON_ZIP.format(v=PYTHON), cache)) as z:
        z.extractall(pdir)
    site = os.path.join(pdir, "Lib", "site-packages")
    tag = "".join(PYTHON.split(".")[:2])
    subprocess.run([sys.executable, "-m", "pip", "install", "--quiet", "--disable-pip-version-check",
                    "--target", site, "--only-binary=:all:", "--platform", "win_amd64",
                    "--python-version", PYTHON.rsplit(".", 1)[0], "--implementation", "cp"] + PY_PACKAGES, check=True)
    # the embedded Python ignores PYTHONPATH: its ._pth file lists every import path
    pth = os.path.join(pdir, "python%s._pth" % tag)
    lines = [l.strip() for l in open(pth) if l.strip() and not l.startswith("#")]
    lines += ["Lib\\site-packages", "..\\..\\tools", "import site"]
    with open(pth, "w") as f:
        f.write("\n".join(lines) + "\n")
    for d, subdirs, _ in os.walk(site):
        for s in list(subdirs):
            if s == "__pycache__" or s == "tests":
                shutil.rmtree(os.path.join(d, s), ignore_errors=True)
    lic = os.path.join(stage, "runtime", "licenses", "python")
    os.makedirs(lic, exist_ok=True)
    shutil.copy(os.path.join(pdir, "LICENSE.txt"), os.path.join(lic, "LICENSE.txt"))
    for d in os.listdir(site):
        if not d.endswith(".dist-info"):
            continue
        pkg = d.split("-")[0]
        for sub, _, files in os.walk(os.path.join(site, d)):
            for f in files:
                if f.upper().startswith(("LICENSE", "COPYING")) or os.path.basename(sub) == "licenses":
                    shutil.copy(os.path.join(sub, f), os.path.join(lic, pkg + "-" + f))


def write_notes(stage, version, platform="windows"):
    open(os.path.join(stage, "runtime", ".gdignore"), "w").close()
    linux = platform == "linux"
    with open(os.path.join(stage, "THIRD_PARTY.md"), "w", encoding="utf-8") as f:
        f.write("""# Third-party software in this download

- Godot Engine %s, MIT license: runtime/godot/%s. License and the
  copyright notices of the libraries it contains: runtime/licenses/godot/.
- Python %s (%s), PSF license: runtime/python/.
- NumPy and Pillow, BSD / MIT-CMU style licenses: runtime/python/%s.
- Input Prompts by Kenney (www.kenney.nl), CC0 1.0: the button and key icons in
  art/input_prompts/ (License.txt there).

Licenses: runtime/licenses/.

Half-Life 2 and Half-Life content is NOT included. It belongs to Valve Corporation;
the game builds it on your computer from your own copies (see LEGAL.md).
""" % (GODOT.split("-")[0], "godot" if linux else "godot.exe", PYTHON,
       "python-build-standalone" if linux else "embeddable package",
       "lib/python%s/site-packages/" % PYTHON.rsplit(".", 1)[0] if linux else "Lib/site-packages/"))
    if linux:
        with open(os.path.join(stage, "READ ME FIRST.txt"), "w", encoding="utf-8") as f:
            f.write("""Half-Life 2: Kart v%s  (free fan project, not affiliated with Valve)

1. Have Half-Life 2 and Half-Life installed on Steam.
2. Run "Play HL2 Kart.sh" (in a terminal: sh "Play HL2 Kart.sh").
   Steam Deck: in Desktop Mode unpack this folder to your home folder, then in Steam choose
   Games > Add a Non-Steam Game to My Library > Browse and pick "Play HL2 Kart.sh". After that
   the game starts from Gaming Mode like any other.
3. The first start builds the game from your two games (2-5 minutes, about 2 GB).
   Then the menu opens. Later starts go straight to the menu.

Problems, ideas, help: https://github.com/NVG-Games/hl2-kart

Nothing from Valve is in this download, and please do not share the "assets"
folder the game builds: that content belongs to Valve (see LEGAL.md).
""" % version)
        return
    with open(os.path.join(stage, "READ ME FIRST.txt"), "w", encoding="utf-8") as f:
        f.write("""Half-Life 2: Kart v%s  (free fan project, not affiliated with Valve)

1. Have Half-Life 2 and Half-Life installed on Steam.
2. Double-click "Play HL2 Kart.bat".
3. The first start builds the game from your two games (2-5 minutes, about 2 GB).
   Then the menu opens. Later starts go straight to the menu.

If Windows SmartScreen warns about an unknown app: More info -> Run anyway.
Problems, ideas, help: https://github.com/NVG-Games/hl2-kart

Nothing from Valve is in this download, and please do not share the "assets"
folder the game builds: that content belongs to Valve (see LEGAL.md).
""" % version)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--platform", choices=["windows", "linux"], default="windows")
    ap.add_argument("--out", default=os.path.join(ROOT, "dist"))
    ap.add_argument("--cache", default=os.path.join(ROOT, ".cache", "release"))
    a = ap.parse_args()
    linux = a.platform == "linux"
    if linux and os.name != "posix":
        raise SystemExit("the Linux download is built on Linux (links and run permissions): run this there, "
                         "or let the release workflow do it")
    version = json.load(open(os.path.join(ROOT, "version.json")))["version"]
    name = "HL2Kart-v%s-%s" % (version, a.platform)
    stage = os.path.join(a.out, "HL2Kart-linux" if linux else "HL2Kart")
    if os.path.exists(stage):
        shutil.rmtree(stage)
    os.makedirs(stage)
    copy_sources(stage, a.platform)
    if linux:
        godot = add_godot_linux(stage, a.cache)
        add_python_linux(stage, a.cache)
        os.chmod(os.path.join(stage, LAUNCHER["linux"]), 0o755)
    else:
        godot = add_godot(stage, a.cache)
        add_python(stage, a.cache)
    write_notes(stage, version, a.platform)
    # Godot's class cache, so the first-start screen runs before any content exists
    log("godot --import")
    subprocess.run([godot, "--headless", "--path", stage, "--import"], check=False,
                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    if not os.path.exists(os.path.join(stage, ".godot", "global_script_class_cache.cfg")):
        raise SystemExit("Godot import did not produce the class cache")
    if linux:
        out_tar = os.path.join(a.out, name + ".tar.gz")
        log("tar", out_tar)
        with tarfile.open(out_tar, "w:gz", compresslevel=9) as t:
            t.add(stage, arcname="HL2Kart")  # (keeps the links and the run permissions)
        log("done: %s (%.0f MB)" % (out_tar, os.path.getsize(out_tar) / 1e6))
        print(out_tar)
        return
    out_zip = os.path.join(a.out, name + ".zip")
    log("zip", out_zip)
    with zipfile.ZipFile(out_zip, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as z:
        for d, _, files in os.walk(stage):
            for f in files:
                p = os.path.join(d, f)
                z.write(p, os.path.join("HL2Kart", os.path.relpath(p, stage)))
    log("done: %s (%.0f MB)" % (out_zip, os.path.getsize(out_zip) / 1e6))
    print(out_zip)


if __name__ == "__main__":
    main()
