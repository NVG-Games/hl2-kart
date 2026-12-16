"""Builds everything in assets/ from your own Half-Life 2 and Half-Life installs.

The repository ships code only: models, textures, sounds, music, maps and fonts
belong to Valve and are extracted here, on the player's machine.

usage: python tools/setup_assets.py [--godot <path to Godot 4.7>] [--from <step>] [--only <step>]
                                    [--hl2 <folder>] [--hl1 <folder>] [--status <file>] [--log <file>]
                                    [--jobs <n>]
steps: extract, music, skies, tracks, import, ui

The game's first-start screen (scenes/boot.tscn) runs this with --status (a JSON
progress file it polls) and --log (all output, for when something goes wrong).

What takes the time, and how it is kept short:
- the tools that do not depend on each other run at once, a process each (--jobs, by default as
  many as the processor has threads, eight at most): the skies, the seven circuits and the arena
  are nine jobs, and extract_all.py spreads its own work the same way;
- while they are built, Godot already imports what extract_all.py made (most of the files); a
  second, short import then takes the tracks and the skies;
- Godot's output always comes here through a pipe and is written to the log from here. Godot
  writing straight into a file takes about 40 ms a line (it flushes each one), and its import
  prints fifteen thousand: that alone made the first start ten minutes longer.
"""
import argparse
import json
import os
import re
import shutil
import subprocess
import sys
import threading
import time

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, ".."))
ASSETS = os.path.join(ROOT, "assets")
sys.path.insert(0, HERE)

# circuits built by track_gen.py (tools/circuits/<name>.py); Highway 17 (city17_circuit) is one of them
# since phase D (tools/build_track.py, its old builder, is legacy)
CIRCUITS = ["city17_circuit", "ct17", "black_mesa", "xen", "surface_tension", "nova_prospekt", "white_forest"]
# battle arenas built by arena.py from Half-Life's own deathmatch maps
ARENAS = ["dm_crossfire"]
# seconds each takes to build next to the others (for the order they start in and the progress bar)
CIRCUIT_COST = {"ct17": 39, "white_forest": 36, "city17_circuit": 30, "nova_prospekt": 29, "dm_crossfire": 25,
                "surface_tension": 22, "xen": 14, "black_mesa": 5, "skies": 15}
# what tests/render_ui_assets.gd prints as it finishes a set of pictures, and how many sets there are
UI_MARKS = ("track card ", "arena card ", "background ", "icons ")
UI_PICTURES = len(CIRCUITS) + len(ARENAS) + 4 + 1
HL1_SKIES = ["desert", "alien1", "xen8", "neb7"]
STEPS = ["extract", "music", "skies", "tracks", "import", "ui"]
# share of the total time each step takes (for the progress bar): seconds on a PC with a fast
# processor and a hard disk, December 2026 (the skies and the tracks are built at once, and the
# first import runs next to them: about a minute for the three)
WEIGHTS = {"extract": 45, "music": 1, "skies": 5, "tracks": 30, "import": 30, "ui": 45}
LABELS = {"extract": "Extracting models, textures, sounds and music", "music": "Indexing the soundtrack",
          "skies": "Building the skies",
          "tracks": "Building Highway 17, CT17, Black Mesa, Xen, Surface Tension, Nova Prospekt, White Forest and the Crossfire arena",
          "import": "Importing everything into Godot",
          "ui": "Rendering portraits, icons and menu pictures"}

LOG = None  # open file when --log is given: all output goes there
STATUS = None  # path of the JSON progress file when --status is given
JOBS = 1  # tools run at once (--jobs)
_log_lock = threading.Lock()
_status_lock = threading.Lock()


def log(*a):
    line = "[setup] " + " ".join(str(x) for x in a)
    with _log_lock:
        print(line, flush=True)
        if LOG:
            LOG.write(line + "\n")
            LOG.flush()


def memory_gb():
    """This computer's memory in GB (8 when it can not be told)."""
    try:
        if sys.platform == "win32":
            import ctypes

            class Status(ctypes.Structure):
                _fields_ = [("length", ctypes.c_ulong), ("load", ctypes.c_ulong)] + [
                    (n, ctypes.c_ulonglong) for n in ("total", "free", "page_total", "page_free", "virtual_total",
                                                      "virtual_free", "extended")]

            st = Status()
            st.length = ctypes.sizeof(Status)
            if ctypes.windll.kernel32.GlobalMemoryStatusEx(ctypes.byref(st)):
                return st.total / 2.0 ** 30
        else:
            return os.sysconf("SC_PHYS_PAGES") * os.sysconf("SC_PAGE_SIZE") / 2.0 ** 30
    except (OSError, ValueError, AttributeError):
        pass
    return 8.0


def default_jobs():
    """Tools to run at once: a processor thread each, eight at most, two at least, and no more than
    the memory holds: a circuit's build takes up to 460 MB and Godot imports next to them, so one
    for every 0.75 GB above the first 2."""
    by_memory = int((memory_gb() - 2.0) / 0.75)
    return max(2, min(8, os.cpu_count() or 2, by_memory))


def status(**kw):
    """The progress file the first-start screen reads. More than one thread writes it (a job's end,
    the import's progress) and the game reads it twice a second: one writer at a time, and a
    replace that meets the game's read is tried again (Windows refuses to replace a file that is
    open). It never raises. (In 0.4.0's first build two threads wrote it at once, the import's
    output reader died of the PermissionError, and Godot's import hung on its full pipe.)"""
    if not STATUS:
        return
    with _status_lock:
        tmp = STATUS + ".tmp"
        try:
            with open(tmp, "w", encoding="utf-8") as f:
                json.dump(kw, f)
        except OSError:
            return
        for i in range(250):
            try:
                os.replace(tmp, STATUS)
                return
            except PermissionError:
                time.sleep(0.02)
            except OSError:
                return


_ANSI = re.compile(r"\x1b\[[0-9;]*m")


def start(args, cwd=HERE, tag="", on_line=None):
    """Starts a tool; its output comes through a pipe and goes line by line to the console or the
    log (and to on_line). Never straight into the log file: see the top of this file.
    Returns (process, the thread that reads its output)."""
    log(" ".join(str(x) for x in args))
    kw = {}
    if LOG and sys.platform == "win32":
        kw["creationflags"] = subprocess.CREATE_NO_WINDOW
    p = subprocess.Popen([str(x) for x in args], cwd=cwd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                         stdin=subprocess.DEVNULL, **kw)

    def pump():
        # (this thread must read to the end whatever happens: a tool whose output nobody reads
        # stops once the pipe is full, and the setup waits for it for ever)
        for raw in p.stdout:
            line = _ANSI.sub("", raw.decode("utf-8", "replace")).rstrip()
            if not line:
                continue
            if on_line:
                try:
                    on_line(line)
                except Exception as e:
                    log("(reading %s: %r)" % (tag.strip() or os.path.basename(str(args[0])), e))
            with _log_lock:
                if LOG:
                    LOG.write(tag + line + "\n")
                else:
                    try:
                        print(tag + line, flush=True)
                    except UnicodeEncodeError:
                        print((tag + line).encode("ascii", "replace").decode(), flush=True)
        if LOG:
            with _log_lock:
                LOG.flush()

    t = threading.Thread(target=pump, daemon=True)
    t.start()
    return p, t


def exit_code(rc):
    """An exit code as people know it: Windows' crash codes are read in hex (0xC0000005)."""
    return "0x%08X" % (rc & 0xFFFFFFFF) if rc < 0 or rc > 0xFFFF else str(rc)


def run(args, cwd=HERE, on_line=None):
    p, t = start(args, cwd, on_line=on_line)
    rc = p.wait()
    t.join()
    if rc != 0:
        raise SystemExit("step failed (exit code %s): %s" % (exit_code(rc), " ".join(str(x) for x in args)))


def run_all(jobs, on_done=None):
    """Runs [(name, [args, ...])] with up to JOBS of them at once; a job's own commands run one after
    another. Each one's lines are marked with its name in the log. The first that fails stops the
    rest and ends the setup."""
    todo = list(jobs)
    running = []
    failed = None

    def begin(name, cmds, since):
        p, t = start(cmds[0], tag="[%s] " % name if len(jobs) > 1 else "")
        running.append((name, cmds, p, t, since))

    while (todo or running) and failed is None:
        while todo and len(running) < JOBS:
            name, cmds = todo.pop(0)
            begin(name, list(cmds), time.time())
        time.sleep(0.05)
        for r in list(running):
            rc = r[2].poll()
            if rc is None:
                continue
            running.remove(r)
            r[3].join()
            if rc != 0:
                failed = (r[1][0], rc)
                break
            if len(r[1]) > 1:
                begin(r[0], r[1][1:], r[4])
                continue
            log("%s: done in %.0f s" % (r[0], time.time() - r[4]))
            if on_done:
                on_done(r[0])
    if failed:
        for r in running:
            r[2].kill()
        for r in running:
            r[2].wait()
            r[3].join()
        raise SystemExit("step failed (exit code %s): %s" % (exit_code(failed[1]), " ".join(str(x) for x in failed[0])))


_PERCENT = re.compile(r"^\[\s*(\d+)% \] (\w+) \|")


def run_import(godot, on_progress=None):
    """Godot's import of thousands of new files now and then dies part way; a second
    pass picks up where it stopped. on_progress(0..1) follows the import itself (the scan that
    comes before it is a few seconds)."""
    last = [-1]

    def line(s):
        m = _PERCENT.match(s)
        if m and on_progress and m.group(2) == "reimport" and int(m.group(1)) != last[0]:
            last[0] = int(m.group(1))
            on_progress(last[0] / 100.0)

    try:
        run([godot, "--headless", "--path", ROOT, "--import"], cwd=ROOT, on_line=line)
    except SystemExit as e:
        log("import stopped early (%s), running it again" % str(e.code).split(":")[0])
        run([godot, "--headless", "--path", ROOT, "--import"], cwd=ROOT, on_line=line)


def stop_tree(p):
    """Stops a tool and whatever it started (Godot's console launcher starts the real Godot)."""
    if p.poll() is not None:
        return
    if sys.platform == "win32":
        subprocess.run(["taskkill", "/F", "/T", "/PID", str(p.pid)], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    else:
        p.kill()
    p.wait()


def import_while(godot, work, on_import=None):
    """Godot imports what is there now while work() builds more; a second import then takes what
    work() made. work() starts only when Godot has listed the files it will import (its scan is
    over), so it never sees a file that is half written: what appears later is left for the second
    import. on_import(0..1) follows both imports."""
    listed = threading.Event()
    last = [-1]

    def line(s):
        m = _PERCENT.match(s)
        if m and m.group(2) == "reimport":
            listed.set()
            if on_import and int(m.group(1)) != last[0]:
                last[0] = int(m.group(1))
                on_import(0.7 * last[0] / 100.0)

    p, t = start([godot, "--headless", "--path", ROOT, "--import"], cwd=ROOT, tag="[import] ", on_line=line)
    try:
        while not listed.is_set() and p.poll() is None:
            time.sleep(0.05)
        work()
    except BaseException:
        stop_tree(p)
        raise
    rc = p.wait()
    t.join()
    if rc != 0:
        log("the first import stopped early (exit code %s): the second one takes the rest" % exit_code(rc))
    run_import(godot, (lambda part: on_import(0.7 + 0.3 * part)) if on_import else None)


def py_job(script, *args):
    return [sys.executable, os.path.join(HERE, script)] + list(args)


def py(script, *args):
    run(py_job(script, *args))


def find_godot(given):
    from steam_paths import steam_libraries
    if given:
        return given
    if os.environ.get("GODOT"):
        return os.environ["GODOT"]
    for lib in steam_libraries():
        for exe in ("godot.windows.opt.tools.64.exe", "godot.linuxbsd.editor.x86_64",
                    "Godot.app/Contents/MacOS/Godot"):
            p = os.path.join(lib, "steamapps", "common", "Godot Engine", exe)
            if os.path.exists(p):
                return p
    for name in ("godot", "godot4", "Godot"):
        p = shutil.which(name)
        if p:
            return p
    return None


def music_index():
    """assets/data/music.json: the soundtrack in album order with readable titles (menu jukebox)."""
    d = os.path.join(ASSETS, "sound", "music")
    out = []
    for f in sorted(os.listdir(d)):
        if not f.endswith(".mp3"):
            continue
        i = f[:-4]
        m = re.match(r"(hl1|hl2|vlvx)_song(\d+)([a-z]?)(?:_(.*))?$", i)
        if m:
            album = {"hl1": "Half-Life", "hl2": "Half-Life 2", "vlvx": "Bonus"}[m.group(1)]
            title = "Song %s%s" % (m.group(2), m.group(3))
            if m.group(4):
                suf = re.sub(r"(\D)(\d)", r"\1 \2", m.group(4)).replace("_", " ").title()
                title += " (%s)" % suf
            key = (["hl1", "hl2", "vlvx"].index(m.group(1)), int(m.group(2)), m.group(3), m.group(4) or "")
        else:
            album = "Half-Life 2"
            title = {"hl2_intro": "Intro", "radio1": "Radio", "ravenholm_1": "Ravenholm"}.get(i, i)
            key = (1, -1, "", i)
        out.append((key, {"id": i, "album": album, "title": title}))
    out = [o for k, o in sorted(out, key=lambda x: x[0])]
    with open(os.path.join(ASSETS, "data", "music.json"), "w") as f:
        json.dump(out, f, indent=1)
    log("music.json:", len(out), "tracks")


def main():
    global LOG, STATUS, JOBS, HL1_ROOT, HL2_ROOT, steam_libraries
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--godot", help="Godot 4.7 executable (default: $GODOT, the Steam copy, or godot on PATH)")
    ap.add_argument("--from", dest="start", choices=STEPS, help="resume from this step")
    ap.add_argument("--only", choices=STEPS, help="run just this step")
    ap.add_argument("--hl2", help="Half-Life 2 folder (default: found through Steam)")
    ap.add_argument("--hl1", help="Half-Life folder (default: found through Steam)")
    ap.add_argument("--status", help="write progress as JSON to this file")
    ap.add_argument("--log", help="append all output to this file")
    ap.add_argument("--jobs", type=int, default=0, help="tools to run at once (default: by the processor, 2 to 8)")
    a = ap.parse_args()
    JOBS = a.jobs if a.jobs > 0 else default_jobs()
    if a.hl2:
        os.environ["HL2_ROOT"] = a.hl2
    if a.hl1:
        os.environ["HL1_ROOT"] = a.hl1
    STATUS = a.status
    if a.log:
        LOG = open(a.log, "a", encoding="utf-8", errors="replace")
    from steam_paths import HL1_ROOT, HL2_ROOT, steam_libraries  # noqa: E402  (after HL*_ROOT are set)
    steps = [a.only] if a.only else STEPS[STEPS.index(a.start):] if a.start else STEPS
    try:
        build(a, steps)
    except SystemExit as e:
        msg = str(e.code) if e.code not in (None, 0) else ""
        if msg:
            log("FAILED:", msg)
            status(state="error", error=msg, progress=0.0)
        raise
    except Exception as e:  # noqa
        log("FAILED:", repr(e))
        status(state="error", error=repr(e), progress=0.0)
        raise


def build(a, steps):
    from steam_paths import HL1_ROOT, HL2_ROOT  # noqa
    t0 = time.time()

    log("Half-Life 2:", HL2_ROOT, "" if os.path.isdir(HL2_ROOT) else "(NOT FOUND)")
    log("Half-Life:  ", HL1_ROOT, "" if os.path.isdir(HL1_ROOT) else "(NOT FOUND)")
    from steam_paths import game_path
    if not os.path.isdir(game_path(HL2_ROOT, "hl2")):
        raise SystemExit("Half-Life 2 is needed (Steam app 220). Install it, or set HL2_ROOT to its folder.")
    if not os.path.isdir(game_path(HL1_ROOT, "valve")):
        raise SystemExit("Half-Life is needed (Steam app 70) for Gordon, Shephard and the HL1 tracks. "
                         "Install it, or set HL1_ROOT to its folder.")
    if not os.path.isdir(game_path(HL2_ROOT, "ep2")):
        log("Episode Two content (ep2/) not found: update Half-Life 2 on Steam, the episodes ship with it "
            "and the muscle car comes from there.")
    godot = find_godot(a.godot)
    if ("import" in steps or "ui" in steps) and not godot:
        raise SystemExit("Godot 4.7 not found: pass --godot <path> or set GODOT.")

    total = float(sum(WEIGHTS[s] for s in steps))
    done = 0.0
    log("%d tools at once" % JOBS)
    k = 0
    while k < len(steps):
        step = steps[k]
        t_step = time.time()
        # the skies and the tracks do not depend on each other: one batch when both are to be built
        batch = [step]
        if step == "skies" and k + 1 < len(steps) and steps[k + 1] == "tracks":
            batch.append("tracks")
        weight = float(sum(WEIGHTS[s] for s in batch))
        log("==== %s" % " + ".join(batch))

        def say(part, step=batch[-1], index=k + len(batch), base=done, weight=weight):
            status(state="running", step=step, index=index, total=len(steps), message=LABELS[step],
                   progress=(base + weight * min(max(part, 0.0), 1.0)) / total)

        say(0.0)
        if step == "extract":
            py("extract_all.py", "--jobs", str(JOBS))
        elif step == "music":
            music_index()
        elif step in ("skies", "tracks"):
            # with the import right after them: Godot imports the extracted files meanwhile
            with_import = k + len(batch) < len(steps) and steps[k + len(batch)] == "import"
            jobs = []
            if "skies" in batch:
                # (Half-Life's skies are added to the list the first tool writes: one after the other)
                jobs += [("skies", [py_job("make_skies.py"), py_job("hl1_skies.py", *HL1_SKIES)])]
            if "tracks" in batch:
                # the longest first: the batch is as long as its longest job when all run at once
                jobs += [(c, [py_job("track_gen.py", c)]) for c in sorted(CIRCUITS, key=lambda c: -CIRCUIT_COST.get(c, 20))]
                jobs += [(a_, [py_job("arena.py", a_)]) for a_ in ARENAS]
            cost = {name: float(CIRCUIT_COST.get(name, 10)) for name, _ in jobs}
            gone = [0.0]

            if not with_import:
                def one_done(name, cost=cost, gone=gone, say=say):
                    gone[0] += cost[name]
                    say(gone[0] / sum(cost.values()))

                run_all(jobs, one_done)
            else:
                batch.append("import")
                w_jobs, w_imp = weight, float(WEIGHTS["import"])
                weight += w_imp
                at = {"jobs": 0.0, "imp": 0.0}

                def tell(base=done, at=at, w_jobs=w_jobs, w_imp=w_imp, index=k + len(batch)):
                    step_now = "tracks" if at["jobs"] < 1.0 else "import"
                    status(state="running", step=step_now, index=index - (1 if step_now == "tracks" else 0),
                           total=len(steps), message=LABELS[step_now],
                           progress=(base + w_jobs * at["jobs"] + w_imp * at["imp"]) / total)

                def one_done(name, cost=cost, gone=gone, at=at, tell=tell):
                    gone[0] += cost[name]
                    at["jobs"] = gone[0] / sum(cost.values())
                    tell()

                def imp(part, at=at, tell=tell):
                    at["imp"] = part
                    tell()

                import_while(godot, lambda jobs=jobs, one_done=one_done: run_all(jobs, one_done), imp)
        elif step == "import":
            run_import(godot, say)
        elif step == "ui":
            # portraits, vehicle / item icons, menu backgrounds and track cards (needs a window)
            drawn = [0]

            def ui_line(s, drawn=drawn, say=say):
                # (the renderer prints a line for each picture set it has finished)
                if s.startswith(UI_MARKS):
                    drawn[0] += 1
                    say(0.8 * drawn[0] / UI_PICTURES)

            run([godot, "--path", ROOT, "--resolution", "1920x1080", "res://tests/render_ui_assets.tscn", "--", "all"], cwd=ROOT,
                on_line=ui_line)
            run_import(godot, lambda part, say=say: say(0.8 + 0.2 * part))
        done += weight
        log("%s: %.0f s" % (" + ".join(batch), time.time() - t_step))
        k += len(batch)
    if steps[-1] == "ui":
        # the content is complete: the game checks this before showing its menu
        ver = json.load(open(os.path.join(ROOT, "version.json")))
        with open(os.path.join(ASSETS, "data", "build.json"), "w") as f:
            json.dump({"content": ver.get("content", 1), "game": ver.get("version", ""), "built": time.strftime("%Y-%m-%d %H:%M")}, f)
    status(state="done", progress=1.0, message="Done")
    took = time.time() - t0
    log("done in %d min %02d s" % (took // 60, took % 60))


if __name__ == "__main__":
    main()
