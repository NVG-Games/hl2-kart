"""Lists the text the game shows, for translating (locale/ru.po) and for checking what a translation
still lacks.

The interface is built in code, so the text is string literals in scripts/. A literal counts as
shown text when it has a word in it and is not plainly something else: a path, a node or setting
name, a key, a signal, a format alone, a log or error message for developers. Each is listed once,
with the first place it is used.

usage: python tools/l10n_extract.py [--missing <po file>] [--paths] [--area game|editor]
  no arguments: every string, one a line (JSON-quoted), sorted by file
  --missing <po>: only those the .po file has no entry for
  --paths: with the file and line each comes from
  --area: only the game's own screens (everything but the track editor), or only the editor's
"""
import json
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, ".."))

STRING = re.compile(r'(?<![A-Za-z0-9_&^])"((?:[^"\\\n]|\\.)*)"')
WORD = re.compile(r"[A-Za-z]{2}")
# what a literal can not be when it is shown text
NOT_TEXT = re.compile(
    r"^(?:res|user|uid|https?|file)://"         # addresses
    r"|\.(?:png|jpg|wav|mp3|ogg|json|tscn|gd|gdshader|gltf|bin|ttf|cfg|txt|py|tres|res|bsp|zip|log)$"
    r"|^[a-z0-9_]+(?:[./:\-][a-z0-9_]+)*$"      # identifiers, keys, paths in lower case
    r"|^[A-Za-z]+_[A-Za-z0-9_]+$"               # snake or SCREAMING_SNAKE names
    r"|^%[-+0-9.]*[sdfxc]$"                     # a format alone
    r"|^[A-Z][a-z]+[A-Z][A-Za-z0-9]*$"          # CamelCase class and node names
    r"|^\*"                                     # patterns
)
# lines whose strings are for developers, or are names of things in code
SKIP_LINE = re.compile(
    r"\b(?:print|printerr|print_rich|push_error|push_warning|assert|print_debug|prints)\s*\("
    r"|\b(?:get_node|has_node|find_child|find_children|get_node_or_null|add_to_group|is_in_group|has_method|call|call_deferred|"
    r"has_signal|connect|emit_signal|has_meta|get_meta|set_meta|set_shader_parameter|get_shader_parameter|"
    r"is_action_pressed|is_action_just_pressed|is_action_just_released|get_action_strength|action_press|action_release|"
    r"add_theme_\w+_override|get_theme_\w+|has_theme_\w+|begins_with|ends_with|trim_prefix|trim_suffix|"
    r"RegEx\.create_from_string|get_setting|has_setting|set_setting|get_environment|has_feature|get_cmdline_\w+)\s*\("
    r"|^\s*(?:##|#)"
    r"|\bclass_name\b|\bextends\b|\bsignal\b|@export|@onready|\bpreload\s*\(|\bload\s*\("
)
# files and folders that hold no shown text at all (bone and node names, shader code, server logs)
SKIP_FILES = ("scripts/net/dedicated.gd", "scripts/net/dedicated_config.gd", "scripts/core/source_materials.gd",
              "scripts/core/updater.gd", "scripts/core/lang.gd", "scripts/kart/", "scripts/crowd/", "scripts/hazards/",
              "scripts/fx/", "scripts/props/")
EDITOR_AREA = ("scripts/editor/", "scripts/level/", "scripts/ui/editor_home.gd", "scripts/ui/track_list.gd",
               "scripts/ui/track_browser.gd")


def unescape(s):
    return (s.replace('\\"', '"').replace("\\n", "\n").replace("\\t", "\t").replace("\\\\", "\\"))


def is_text(s):
    if len(s) < 2 or not WORD.search(s) or NOT_TEXT.search(s):
        return False
    letters = sum(c.isalpha() for c in s)
    if letters < 2:
        return False
    # a lone lower-case word is a key ("race", "battle"); a lone capitalised or upper-case one is a label
    if " " not in s and s.islower():
        return False
    return True


def strings(area=None):
    out = {}
    for dp, dn, fn in os.walk(os.path.join(ROOT, "scripts")):
        dn.sort()
        for f in sorted(fn):
            if not f.endswith(".gd"):
                continue
            p = os.path.join(dp, f)
            rel = os.path.relpath(p, ROOT).replace("\\", "/")
            if rel.startswith(SKIP_FILES):
                continue
            in_editor = rel.startswith(EDITOR_AREA)
            if area == "game" and in_editor or area == "editor" and not in_editor:
                continue
            for n, line in enumerate(open(p, encoding="utf-8", errors="replace"), 1):
                if SKIP_LINE.search(line):
                    continue
                code = line.split(" # ")[0] if ' # ' in line and line.count('"') % 2 == 0 else line
                for m in STRING.finditer(code):
                    s = unescape(m.group(1))
                    if is_text(s) and s not in out:
                        out[s] = "%s:%d" % (rel, n)
    return out


def po_ids(path):
    """msgid strings of a .po file (the subset of the format locale/*.po uses)."""
    ids = set()
    cur = None
    for line in open(path, encoding="utf-8"):
        line = line.rstrip("\n")
        if line.startswith("msgid "):
            cur = json.loads(line[6:])
        elif line.startswith('"') and cur is not None:
            cur += json.loads(line)
        else:
            if cur is not None:
                ids.add(cur)
            cur = None
    if cur is not None:
        ids.add(cur)
    return ids


def main():
    args = sys.argv[1:]
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")
    area = args[args.index("--area") + 1] if "--area" in args else None
    found = strings(area)
    if "--missing" in args:
        have = po_ids(args[args.index("--missing") + 1])
        found = {s: w for s, w in found.items() if s not in have}
    for s, where in found.items():
        print(("%s\t" % where if "--paths" in args else "") + json.dumps(s, ensure_ascii=False))
    print("%d strings, %d characters" % (len(found), sum(len(s) for s in found)), file=sys.stderr)


if __name__ == "__main__":
    main()
