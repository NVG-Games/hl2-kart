"""Finds file names the game asks for in another case than the built content has them.

Windows opens "Sound/Buttons/Blip1.wav" when the file is "sound/buttons/blip1.wav"; Linux and
the Steam Deck do not. This reads every path the game can ask for without running it:
- in the scripts: "res://..." strings, and sound names ("buttons/blip1.wav": under assets/sound);
- in the built data (assets/**/*.json): every "res://..." string and every "materials/...png";
- in the built models and tracks (assets/**/*.gltf): the pictures and buffers they name.
A name with a format in it ("%s") is skipped. Needs the built content (assets/), so it is a check
for a developer's machine, not for the content-free CI.

usage: python tools/check_case.py [--missing]     (exit code 1 when a name differs only by case)
  --missing: also list the names that are not there in any case (most are optional content)
"""
import json
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, ".."))
ASSETS = os.path.join(ROOT, "assets")

STRING = re.compile(r'"((?:[^"\\\n]|\\.)*)"')
SOUND = re.compile(r"^[A-Za-z0-9_!\-./ ]+\.(?:wav|mp3|ogg)$")


def disk_names():
    """{path in lower case: path as on disk} for everything the project holds (res:// relative)."""
    out = {}
    for top in ("assets", "scenes", "scripts", "shaders", "art", "tracks", "tests"):
        base = os.path.join(ROOT, top)
        for dp, dn, fn in os.walk(base):
            rel_dir = os.path.relpath(dp, ROOT).replace("\\", "/")
            out[rel_dir.lower()] = rel_dir
            for f in fn:
                rel = rel_dir + "/" + f
                out[rel.lower()] = rel
    return out


def script_refs():
    """(where, res-relative path) for each static path in the scripts."""
    refs = []
    for top in ("scripts", "tests"):
        for dp, dn, fn in os.walk(os.path.join(ROOT, top)):
            for f in fn:
                if not f.endswith(".gd"):
                    continue
                p = os.path.join(dp, f)
                where = os.path.relpath(p, ROOT).replace("\\", "/")
                for n, line in enumerate(open(p, encoding="utf-8", errors="replace"), 1):
                    if line.lstrip().startswith("#"):
                        continue
                    for m in STRING.finditer(line):
                        s = m.group(1)
                        if "%" in s or "{" in s or "*" in s:
                            continue
                        if s.startswith("res://"):
                            if len(s) > 6 and not s.endswith("/"):
                                refs.append(("%s:%d" % (where, n), s[6:]))
                        elif SOUND.match(s) and "/" in s and not s.startswith(("user:", "http")):
                            refs.append(("%s:%d" % (where, n), "assets/sound/" + s))
    return refs


def _strings(x):
    if isinstance(x, str):
        yield x
    elif isinstance(x, dict):
        for k, v in x.items():
            yield from _strings(v)
    elif isinstance(x, list):
        for v in x:
            yield from _strings(v)


def data_refs():
    refs = []
    for dp, dn, fn in os.walk(ASSETS):
        for f in fn:
            p = os.path.join(dp, f)
            where = os.path.relpath(p, ROOT).replace("\\", "/")
            if f.endswith(".json"):
                try:
                    data = json.load(open(p, encoding="utf-8", errors="replace"))
                except ValueError:
                    continue
                for s in _strings(data):
                    if s.startswith("res://") and len(s) > 6 and "%" not in s:
                        refs.append((where, s[6:]))
                    elif s.startswith("materials/") and s.endswith(".png"):
                        refs.append((where, "assets/" + s))
            elif f.endswith(".gltf"):
                try:
                    g = json.load(open(p, encoding="utf-8", errors="replace"))
                except ValueError:
                    continue
                base = os.path.relpath(dp, ROOT).replace("\\", "/")
                for item in g.get("images", []) + g.get("buffers", []):
                    uri = item.get("uri", "")
                    if uri and not uri.startswith("data:"):
                        refs.append((where, os.path.normpath(os.path.join(base, uri)).replace("\\", "/")))
    return refs


def main():
    if not os.path.isdir(os.path.join(ASSETS, "data")):
        print("check_case: no built content here (assets/): nothing to check")
        return 0
    names = disk_names()
    refs = script_refs() + data_refs()
    wrong = {}
    missing = {}
    for where, rel in refs:
        rel = rel.rstrip("/")
        real = names.get(rel.lower())
        if real is None:
            missing.setdefault(rel, where)
        elif real != rel:
            wrong.setdefault(rel, (real, where))
    print("check_case: %d names asked for, %d files and folders on disk" % (len(set(r for _, r in refs)), len(names)))
    for rel, (real, where) in sorted(wrong.items()):
        print("  CASE  %s\n        the disk has %s   (%s)" % (rel, real, where))
    if "--missing" in sys.argv:
        for rel, where in sorted(missing.items()):
            print("  not there: %s   (%s)" % (rel, where))
    print("names that differ only by case: %d; not there in any case: %d" % (len(wrong), len(missing)))
    return 1 if wrong else 0


if __name__ == "__main__":
    sys.exit(main())
