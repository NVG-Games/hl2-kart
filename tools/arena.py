"""Battle arenas from Half-Life's own deathmatch maps.

Like the circuits' scenery, an arena is built on the player's machine from their copy of Half-Life:
nothing of the maps is in the repository. For each arena in ARENAS this
  1. converts the map to a Godot world (goldsrc_world: assets/maps/<id>/), its doors as nodes the
     game moves and its lifts standing at their floors;
  2. lays a drive grid over what a kart can reach from the yard: one node a square metre of floor
     with headroom, joined where the floor carries on (a slope may climb, a step may not) and no
     wall stands between, each with its distance to the nearest edge;
  3. writes assets/track/<id>.json (a "bsp" track: Track loads it like a converted circuit) with
     the start places, the respawn points, the supply crates (where the map has its weapons), the
     air strike's button, doors, sirens and blast boxes, and a small loop in the yard for the
     parts of the game that ask for a road;
     assets/track/<id>_nav.bin: the grid's nodes (x, y, z, metres to the edge as float32) and its
     links (pairs of uint32); assets/track/<id>_map.png: the floor plan for the minimap.

usage: python tools/arena.py [<arena id> ...] [--plot <png>]    (default: every arena)
"""
import json
import math
import os
import sys
from collections import defaultdict, deque

import numpy as np
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import goldsrc_bsp as gb  # noqa: E402
import goldsrc_world as gw  # noqa: E402
from bsp_common import to_godot  # noqa: E402

ASSETS = os.path.normpath(os.path.join(HERE, "..", "assets"))
CELL = 1.0  # metres a grid cell
STACK = 0.6  # floors closer than this in one cell are one
CLEAR = 2.7  # headroom a kart needs (the tallest vehicle and a little)
STEP_FLAT = 0.38  # a step between two flat cells a kart's suspension still takes
STEP_SLOPE = 1.15  # ... and the rise from one cell to the next up a ramp (45 degrees and a bit)
SLOPED = 0.985  # a floor's normal.y below this is a ramp
BODY_LOW = 0.55  # heights over the floor at which a wall between two cells is looked for
BODY_HIGH = 1.5
HALF_WIDTH = 1.5  # metres from a wall a kart's middle can be (the widest vehicle is 3 m): the grid's nodes keep to it

# quake x, y of the yard's loop: the stand-in road (Track wants one; the camera, the start arch
# and the spectators' code read it), heights from the grid
ARENAS = {
    "dm_crossfire": {
        # (3 times the map's own size: its corridors, built for a man on foot, take a vehicle 3 m wide)
        "name": "Crossfire", "map": "crossfire", "scale": 3.0,
        "seed": (-64.0, -900.0, -1690.0),
        "loop": [(-760, -620), (0, -560), (620, -620), (680, -1000), (620, -1300), (0, -1360), (-760, -1300), (-820, -1000)],
        # level plates over what a kart would drop its wheels into (a door's slot in the floor):
        # quake x0, y0, x1, y1 and the height; invisible road, as the stair ramps of the old map tracks
        "plates": [(-176, -1672, 176, -1592, -1760)],
        # func_door target names the game moves itself, and what each is for
        "doors": {"bunker_maindoor": "shelter", "strike_ready_door": "cover"},
        "strike": {"trigger": "strike_mm", "pain": "strike_pain", "siren": "strike_siren",
                   # seconds from the button: the shelter's doors start to close, the blast, the doors open
                   # again; then how long until the button works again, and from the start of a battle
                   "close": 9.0, "blast": 14.0, "open": 19.0, "again": 45.0, "first": 25.0},
        "music": ["hl1_song10", "hl1_song15", "hl1_song17", "hl1_song24", "hl1_song25_remix3"],
        "ambient": [0.62, 0.6, 0.56], "kart_light": 1.0, "fog_begin": 220.0, "fog_end": 1600.0,
        "boxes": 22, "open_boxes": 10, "spawns": 14,
    },
}


# ------------------------------------------------------------------ the drive grid
def rasterize(tris, lo, nx, nz):
    """-> {cell: [(height, normal.y)]} of floors, {cell: [height]} of ceilings, sampled at the cells' middles."""
    floors = defaultdict(list)
    ceils = defaultdict(list)
    n = np.cross(tris[:, 1] - tris[:, 0], tris[:, 2] - tris[:, 0])
    ln = np.linalg.norm(n, axis=1) + 1e-12
    ny = n[:, 1] / ln
    for t, y in zip(tris, ny):
        if abs(y) < 0.3:
            continue
        xs = t[:, 0]
        zs = t[:, 2]
        i0 = max(0, int(math.floor((xs.min() - lo[0]) / CELL)))
        i1 = min(nx - 1, int(math.floor((xs.max() - lo[0]) / CELL)))
        k0 = max(0, int(math.floor((zs.min() - lo[1]) / CELL)))
        k1 = min(nz - 1, int(math.floor((zs.max() - lo[1]) / CELL)))
        if i1 < i0 or k1 < k0:
            continue
        ii, kk = np.meshgrid(np.arange(i0, i1 + 1), np.arange(k0, k1 + 1), indexing="ij")
        px = lo[0] + (ii.ravel() + 0.5) * CELL
        pz = lo[1] + (kk.ravel() + 0.5) * CELL
        a, b, c = t
        v0 = np.array([c[0] - a[0], c[2] - a[2]])
        v1 = np.array([b[0] - a[0], b[2] - a[2]])
        d00 = v0 @ v0
        d01 = v0 @ v1
        d11 = v1 @ v1
        den = d00 * d11 - d01 * d01
        if abs(den) < 1e-12:
            continue
        v2x = px - a[0]
        v2z = pz - a[2]
        d20 = v2x * v0[0] + v2z * v0[1]
        d21 = v2x * v1[0] + v2z * v1[1]
        u = (d11 * d20 - d01 * d21) / den
        v = (d00 * d21 - d01 * d20) / den
        inside = (u >= -1e-4) & (v >= -1e-4) & (u + v <= 1 + 1e-4)
        if not inside.any():
            continue
        h = a[1] + u * (c[1] - a[1]) + v * (b[1] - a[1])
        for i, k, hh in zip(ii.ravel()[inside], kk.ravel()[inside], h[inside]):
            if y > 0:
                floors[(int(i), int(k))].append((float(hh), float(y)))
            else:
                ceils[(int(i), int(k))].append(float(hh))
    return floors, ceils


class Grid:
    """What a kart can drive on: nodes (i, k, level) -> height, links, metres to the edge."""

    def __init__(self, tris):
        allp = tris.reshape(-1, 3)
        self.lo = np.array([allp[:, 0].min() - 2, allp[:, 2].min() - 2])
        hi = np.array([allp[:, 0].max() + 2, allp[:, 2].max() + 2])
        self.nx = int((hi[0] - self.lo[0]) / CELL) + 1
        self.nz = int((hi[1] - self.lo[1]) / CELL) + 1
        floors, ceils = rasterize(tris, self.lo, self.nx, self.nz)
        self.h = {}
        self.sloped = {}
        self.levels = defaultdict(list)
        for cell, samples in floors.items():
            samples.sort()
            groups = []
            for hh, y in samples:
                if groups and hh - groups[-1][-1][0] < STACK:
                    groups[-1].append((hh, y))
                else:
                    groups.append([(hh, y)])
            cs = sorted(ceils.get(cell, []))
            for gi, g in enumerate(groups):
                top = max(x[0] for x in g)
                above = [c for c in cs if c > top + 0.15]
                nxt = groups[gi + 1][0][0] if gi + 1 < len(groups) else 1e9
                if min(above[0] if above else 1e9, nxt) - top < CLEAR:
                    continue
                lvl = len(self.levels[cell])
                self.levels[cell].append(top)
                self.h[(cell[0], cell[1], lvl)] = top
                self.sloped[(cell[0], cell[1], lvl)] = min(x[1] for x in g) < SLOPED
        self._walls(tris)
        self.adj = {}
        for n, hh in self.h.items():
            nb = []
            for di in (-1, 0, 1):
                for dk in (-1, 0, 1):
                    if di == 0 and dk == 0:
                        continue
                    c2 = (n[0] + di, n[1] + dk)
                    for l2, h2 in enumerate(self.levels.get(c2, [])):
                        m = (c2[0], c2[1], l2)
                        lim = STEP_SLOPE if (self.sloped[n] or self.sloped[m]) else STEP_FLAT
                        if abs(h2 - hh) <= lim * (1.42 if di and dk else 1.0) and not self._blocked(n, m):
                            nb.append(m)
            self.adj[n] = nb
        # a link is a road both ways
        for n, nb in self.adj.items():
            self.adj[n] = [m for m in nb if n in self.adj.get(m, [])]
        # metres to the edge of what can be driven (from every node short of a neighbour)
        self.free = {}
        q = deque()
        for n, nb in self.adj.items():
            if len(nb) < 8:
                self.free[n] = 0.0
                q.append(n)
        while q:
            n = q.popleft()
            for m in self.adj[n]:
                if m not in self.free:
                    self.free[m] = self.free[n] + CELL
                    q.append(m)

    def _walls(self, tris):
        """Upright faces by the cells their outline crosses, for _blocked."""
        n = np.cross(tris[:, 1] - tris[:, 0], tris[:, 2] - tris[:, 0])
        ln = np.linalg.norm(n, axis=1) + 1e-12
        ny = n[:, 1] / ln
        self.wall_tris = tris[np.abs(ny) < 0.7]
        self.wall_cells = defaultdict(list)
        for ti, t in enumerate(self.wall_tris):
            i0 = int(math.floor((t[:, 0].min() - self.lo[0]) / CELL))
            i1 = int(math.floor((t[:, 0].max() - self.lo[0]) / CELL))
            k0 = int(math.floor((t[:, 2].min() - self.lo[1]) / CELL))
            k1 = int(math.floor((t[:, 2].max() - self.lo[1]) / CELL))
            if (i1 - i0 + 1) * (k1 - k0 + 1) > 4000:
                continue  # (a sky box's side: nothing drives near it)
            for i in range(i0, i1 + 1):
                for k in range(k0, k1 + 1):
                    self.wall_cells[(i, k)].append(ti)

    def _blocked(self, a, b):
        """Does a wall stand between the middles of nodes a and b, at the height of a kart's body?"""
        cand = set(self.wall_cells.get((a[0], a[1]), [])) | set(self.wall_cells.get((b[0], b[1]), []))
        if not cand:
            return False
        tris = self.wall_tris[list(cand)]
        pa = self.pos(a)
        pb = self.pos(b)
        for lift in (BODY_LOW, BODY_HIGH):
            if segment_hits(pa + (0, lift, 0), pb + (0, lift, 0), tris):
                return True
        return False

    def pos(self, n):
        return np.array([self.lo[0] + (n[0] + 0.5) * CELL, self.h[n], self.lo[1] + (n[1] + 0.5) * CELL])

    def node_at(self, p, drop=6.0, rise=1.0):
        """The node under point p (the floor no more than `drop` below it or `rise` above), or None."""
        c = (int((p[0] - self.lo[0]) / CELL), int((p[2] - self.lo[1]) / CELL))
        best = None
        for lvl, hh in enumerate(self.levels.get(c, [])):
            if p[1] - drop <= hh <= p[1] + rise and (best is None or hh > self.h[best]):
                best = (c[0], c[1], lvl)
        return best

    def nearest(self, p, within, ok):
        """The node nearest to p among those `ok` accepts, no further than `within` metres, or None."""
        ci = int((p[0] - self.lo[0]) / CELL)
        ck = int((p[2] - self.lo[1]) / CELL)
        r = int(within / CELL) + 1
        best = None
        bd = within * within
        for i in range(ci - r, ci + r + 1):
            for k in range(ck - r, ck + r + 1):
                for lvl in range(len(self.levels.get((i, k), []))):
                    n = (i, k, lvl)
                    if not ok(n):
                        continue
                    d = float(((self.pos(n) - p) ** 2).sum())
                    if d < bd:
                        bd = d
                        best = n
        return best

    def reach(self, seed, min_free):
        """Every node a kart gets to from `seed` keeping `min_free` metres from the edges."""
        seen = {seed}
        q = deque([seed])
        while q:
            n = q.popleft()
            for m in self.adj[n]:
                if m not in seen and self.free.get(m, 0.0) >= min_free:
                    seen.add(m)
                    q.append(m)
        return seen


def segment_hits(p, q, tris):
    """Does the segment p-q cross any of the triangles (N, 3, 3)? (Moller-Trumbore, all at once)"""
    d = q - p
    e1 = tris[:, 1] - tris[:, 0]
    e2 = tris[:, 2] - tris[:, 0]
    h = np.cross(d, e2)
    a = (e1 * h).sum(1)
    ok = np.abs(a) > 1e-9
    f = np.where(ok, 1.0 / np.where(ok, a, 1.0), 0.0)
    s = p - tris[:, 0]
    u = f * (s * h).sum(1)
    qv = np.cross(s, e1)
    v = f * (qv @ d)
    t = f * (e2 * qv).sum(1)
    return bool((ok & (u >= -1e-6) & (v >= -1e-6) & (u + v <= 1 + 1e-6) & (t >= 0.0) & (t <= 1.0)).any())


# ------------------------------------------------------------------ helpers
def vec(s):
    return np.array([float(x) for x in s.split()])


def model_box(bsp, ent):
    m = bsp.models[int(ent["model"][1:])]
    return np.array(m["mins"], float), np.array(m["maxs"], float)


def move_dir(ent):
    """A func_door's way, in quake axes: angle -1 up, -2 down, else its yaw."""
    a = float(ent.get("angle", "0") or 0)
    if a == -1:
        return np.array([0.0, 0.0, 1.0])
    if a == -2:
        return np.array([0.0, 0.0, -1.0])
    if "angles" in ent:
        a = vec(ent["angles"])[1]
    return np.array([math.cos(math.radians(a)), math.sin(math.radians(a)), 0.0])


def spread(grid, pool, count, taken, min_gap):
    """`count` nodes of `pool` as far from each other (and from `taken`) as they come."""
    pts = [grid.pos(n) for n in taken]
    out = []
    pool = list(pool)
    pos = np.array([grid.pos(n) for n in pool])
    if len(pool) == 0:
        return out
    dist = np.full(len(pool), 1e9)
    for p in pts:
        dist = np.minimum(dist, np.linalg.norm(pos - p, axis=1))
    for _ in range(count):
        i = int(np.argmax(dist))
        if dist[i] < min_gap:
            break
        out.append(pool[i])
        dist = np.minimum(dist, np.linalg.norm(pos - pos[i], axis=1))
    return out


def loop_path(pts, step=6.0):
    """The stand-in road: a closed line through `pts` (Godot x, z), smoothed; heights come later."""
    p = np.array(pts, float)
    for _ in range(3):
        q = np.roll(p, -1, axis=0)
        a = p * 0.75 + q * 0.25
        b = p * 0.25 + q * 0.75
        p = np.empty((len(a) * 2, 2))
        p[0::2] = a
        p[1::2] = b
    seg = np.linalg.norm(np.roll(p, -1, axis=0) - p, axis=1)
    length = float(seg.sum())
    n = max(16, int(round(length / step)))
    cum = np.concatenate([[0], np.cumsum(seg)])
    center = []
    j = 0
    for i in range(n):
        s = length * i / n
        while cum[j + 1] < s:
            j += 1
        t = (s - cum[j]) / max(seg[j], 1e-9)
        xz = p[j] * (1 - t) + p[(j + 1) % len(p)] * t
        center.append([float(xz[0]), 0.0, float(xz[1])])
    return center, length


# ------------------------------------------------------------------ one arena
def build(arena_id, plot=None):
    a = ARENAS[arena_id]
    unit = 0.0254 * a["scale"]
    path = gb.game_path(gb.HL1_ROOT, "valve", "maps", a["map"] + ".bsp")
    if not os.path.exists(path):
        # (the game lists an arena that is not built as "not built on this computer yet")
        print("%s: %s is not in this Half-Life (%s): the arena is left out" % (arena_id, a["map"] + ".bsp", path))
        return None
    bsp = gb.BSP30(path)

    def g(q):
        return to_godot(np.asarray(q, float), unit)

    # the doors the game moves, the other doors and the lifts standing solid where the map has them
    dynamic = {}
    solid = set()
    doors = []
    for e in bsp.entities:
        m = e.get("model", "")
        if not m.startswith("*") or e.get("classname") != "func_door":
            continue
        mi = int(m[1:])
        role = a["doors"].get(e.get("targetname", ""))
        if role is None:
            solid.add((0, mi))
            continue
        tag = e["targetname"]
        dynamic[(0, mi)] = tag
        lo, hi = model_box(bsp, e)
        way = move_dir(e)
        travel = float(abs((hi - lo) @ way)) - float(e.get("lip", "0") or 0)
        flags = int(e.get("spawnflags", "0") or 0)
        # the map has the door where it is shut; one that "starts open" waits a travel along its way
        doors.append({"tag": tag, "model": mi, "role": role, "node": "dyn_%s_%d" % (tag, mi),
                      "open": [float(x) for x in g(way * travel)], "starts_open": bool(flags & 1),
                      "center": [float(x) for x in g((lo + hi) * 0.5)]})
    gw.convert(arena_id, a["scale"], [path], dynamic=dynamic, solid_models=solid)

    out_dir = os.path.join(ASSETS, "maps", arena_id)
    info = json.load(open(os.path.join(out_dir, "world.json")))
    parts = [np.fromfile(os.path.join(out_dir, fn), np.float32).reshape(-1, 3, 3) for fn in info["collision"].values()]
    tris = np.concatenate(parts).astype(np.float64)
    plates = []
    for x0, y0, x1, y1, z in a.get("plates", []):
        q = [g((x0, y0, z)), g((x1, y0, z)), g((x0, y1, z)), g((x1, y1, z))]
        plates.append([[float(v) for v in c] for c in q])
        # (wound to face up, like the map's own floors)
        tris = np.concatenate([tris, np.array([[q[0], q[3], q[2]], [q[0], q[1], q[3]]])])
    grid = Grid(tris)
    seed = grid.node_at(g(a["seed"]) + (0, 2.0, 0), drop=12.0)
    if seed is None:
        raise SystemExit("%s: no floor under the seed point" % arena_id)
    reach = grid.reach(seed, HALF_WIDTH)
    print("%s: %d floor nodes, %d a kart reaches" % (arena_id, len(grid.h), len(reach)))

    # ---- the grid as the game reads it: nodes in a fixed order, links between them
    order = sorted(reach)
    index = {n: i for i, n in enumerate(order)}
    nodes = np.array([list(grid.pos(n)) + [min(grid.free[n], 20.0)] for n in order], np.float32)
    links = []
    for n in order:
        for m in grid.adj[n]:
            if m in index and index[m] > index[n]:
                links.append((index[n], index[m]))
    links = np.array(links, np.uint32)
    track_dir = os.path.join(ASSETS, "track")
    os.makedirs(track_dir, exist_ok=True)
    with open(os.path.join(track_dir, arena_id + "_nav.bin"), "wb") as f:
        f.write(nodes.tobytes())
        f.write(links.tobytes())

    def on_grid(p, within=4.0, min_free=2.0):
        return grid.nearest(np.asarray(p, float), within, lambda n: n in index and grid.free[n] >= min_free)

    # ---- places to appear: the map's own deathmatch starts a kart can stand on, then more spread out
    spawn_nodes = []
    yaws = {}
    for e in bsp.entities:
        if e.get("classname") != "info_player_deathmatch":
            continue
        p = g(vec(e["origin"]))
        n = grid.node_at(p, drop=3.5)
        if n is None or n not in index or grid.free[n] < 1.8:
            continue
        if any(np.linalg.norm(grid.pos(n) - grid.pos(m)) < 12.0 for m in spawn_nodes):
            continue
        spawn_nodes.append(n)
        ang = float(e.get("angle", "0") or 0)
        if "angles" in e:
            ang = vec(e["angles"])[1]
        yaws[n] = ang
    roomy = [n for n in order if grid.free[n] >= 4.0]
    spawn_nodes += spread(grid, roomy, max(a["spawns"] - len(spawn_nodes), 0), spawn_nodes, 14.0)
    middle = nodes[:, :3].mean(0)
    spawns = []
    for n in spawn_nodes:
        p = grid.pos(n)
        if n in yaws:
            fwd = np.array([math.cos(math.radians(yaws[n])), 0.0, -math.sin(math.radians(yaws[n]))])
        else:
            fwd = middle - p
            fwd[1] = 0.0
            fwd = fwd / max(np.linalg.norm(fwd), 1e-6)
        # never nose-on to a wall: turned to the freest of eight ways when the way it faces is short
        fwd = free_way(grid, n, fwd)
        spawns.append({"pos": [float(p[0]), float(p[1]) + 0.6, float(p[2])], "fwd": [float(x) for x in fwd]})
    # the eight start places: the spawns furthest from each other
    start = spread(grid, spawn_nodes, 8, [], 0.0)
    grid_slots = [spawns[spawn_nodes.index(n)] for n in start]

    # ---- supply crates: where the map keeps its weapons, ammunition and batteries, as far from
    # each other as those places come (the map piles them up in its bunker), then the gaps filled
    item_nodes = []
    for e in bsp.entities:
        cl = e.get("classname", "")
        if not cl.startswith(("weapon_", "ammo_", "item_")) or "origin" not in e:
            continue
        n = grid.node_at(g(vec(e["origin"])), drop=3.0)
        # (with room to drive through and on: no crate in a nook a kart has to back out of)
        if n is not None and n in index and grid.free[n] >= 3.0 and n not in item_nodes:
            item_nodes.append(n)
    # the open ground first (that is where a battle is fought), then the map's own places, then the gaps
    box_nodes = spread(grid, [n for n in order if grid.free[n] >= 7.0], a.get("open_boxes", 0), [], 20.0)
    in_open = len(box_nodes)
    box_nodes += spread(grid, item_nodes, (a["boxes"] - in_open) * 2 // 3, box_nodes, 24.0)
    from_map = len(box_nodes) - in_open
    box_nodes += spread(grid, [n for n in order if grid.free[n] >= 4.0], a["boxes"] - len(box_nodes), box_nodes, 24.0)
    boxes = [[float(x) for x in grid.pos(n)] + [0.0, 1.0, 0.0] for n in box_nodes]

    # ---- the air strike: its button (the map's trigger), where its blast reaches, its sirens
    battle = {"doors": doors}
    st = a.get("strike")
    if st:
        trig = [e for e in bsp.entities if e.get("classname") == "trigger_multiple" and e.get("target") == st["trigger"]]
        pain = [e for e in bsp.entities if e.get("classname") == "trigger_hurt" and e.get("targetname") == st["pain"]]
        if trig and pain:
            lo, hi = model_box(bsp, trig[0])
            at = g((lo + hi) * 0.5)
            pad = grid.nearest(at, 14.0, lambda n: n in index and grid.free[n] >= 1.5)
            if pad is None:
                print("  no way for a kart to the strike's button: the arena has no strike")
            else:
                boxes_m = []
                for e in pain:
                    lo, hi = model_box(bsp, e)
                    c0 = g(lo)
                    c1 = g(hi)
                    boxes_m.append([float(x) for x in np.minimum(c0, c1)] + [float(x) for x in np.maximum(c0, c1)])
                sirens = [[float(x) for x in g(vec(e["origin"]))] for e in bsp.entities
                          if e.get("classname") == "ambient_generic" and e.get("targetname") == st["siren"]]
                battle["strike"] = {"button": [float(x) for x in at], "pad": [float(x) for x in grid.pos(pad)],
                                    "pain": boxes_m, "sirens": sirens,
                                    "close": st["close"], "blast": st["blast"], "open": st["open"],
                                    "again": st["again"], "first": st["first"]}
                # how many of the grid's nodes the blast spares (a shelter must have room)
                safe = sum(1 for n in order if not in_boxes(grid.pos(n) + (0, 1.0, 0), boxes_m))
                print("  strike: the button's pad %s, %d blast boxes, %d of %d nodes sheltered" % (
                    np.round(grid.pos(pad), 1), len(boxes_m), safe, len(order)))

    # ---- the stand-in road
    loop_xz = [g((x, y, 0.0))[[0, 2]] for x, y in a["loop"]]
    center, length = loop_path(loop_xz)
    for c in center:
        n = grid.nearest(np.array([c[0], grid.pos(seed)[1], c[2]]), 30.0, lambda m: m in index)
        c[1] = float(grid.pos(n)[1]) if n is not None else float(grid.pos(seed)[1])
    cn = len(center)
    fwds = []
    for i in range(cn):
        d = np.array(center[(i + 1) % cn]) - np.array(center[i - 1])
        d[1] = 0.0
        fwds.append(d / max(np.linalg.norm(d), 1e-6))
    rights = [np.cross(f, (0.0, 1.0, 0.0)) for f in fwds]
    road = {"closed": True, "step": length / cn, "length": length, "center": center, "line": center,
            "fwd": [[float(x) for x in f] for f in fwds], "right": [[float(x) for x in r] for r in rights],
            "up": [[0.0, 1.0, 0.0]] * cn, "width": [12.0] * cn, "speed": [26.0] * cn, "gap": [0] * cn,
            "pit": [0] * cn, "mag": [0.0] * cn, "liquid": [-1000.0] * cn, "liquid_side": [-1000.0] * cn,
            "liquid_kind": [0] * cn, "theme": ["open"] * cn}

    # ---- the floor plan: a pixel a cell, the upper floor light, what lies under another floor darker
    cells = defaultdict(list)
    for n in order:
        cells[(n[0], n[1])].append(grid.h[n])
    i0 = min(c[0] for c in cells) - 2
    k0 = min(c[1] for c in cells) - 2
    w = max(c[0] for c in cells) - i0 + 3
    h = max(c[1] for c in cells) - k0 + 3
    img = np.zeros((h, w, 4), np.uint8)
    ground = float(np.median(nodes[:, 1]))
    for (i, k), hs in cells.items():
        top = max(hs)
        shade = 255 if top > ground - 2.0 else 150
        img[k - k0, i - i0] = (shade, shade, shade, 255)
    Image.fromarray(img, "RGBA").save(os.path.join(track_dir, arena_id + "_map.png"))

    data = {"type": "bsp", "map": arena_id, "mode": "battle", "name": a["name"],
            "sky": info.get("sky", "desert"), "sun": info.get("sun"), "ambient": a["ambient"],
            "kart_light": a["kart_light"], "fog_begin": a["fog_begin"], "fog_end": a["fog_end"],
            "grid": grid_slots, "spawns": spawns, "item_boxes": boxes, "boost_pads": [], "path": road,
            "branches": [], "hazards": [], "music": a["music"], "offtrack": 100000.0, "sea_level": -100000.0,
            "kill_y": float(nodes[:, 1].min()) - 12.0, "gantry": "none", "ramps": plates, "rescue": a.get("rescue", "teleport"),
            "nav": {"file": arena_id + "_nav.bin", "nodes": int(len(nodes)), "links": int(len(links)), "cell": CELL},
            "plan": {"file": arena_id + "_map.png", "x0": float(grid.lo[0] + i0 * CELL), "z0": float(grid.lo[1] + k0 * CELL),
                     "cell": CELL, "w": int(w), "h": int(h)},
            "battle": battle}
    with open(os.path.join(track_dir, arena_id + ".json"), "w") as f:
        json.dump(data, f)
    print("  %d spawns (%d from the map), %d crates (%d where the map has its items), %d doors, road %.0f m, plan %dx%d" % (
        len(spawns), len(yaws), len(boxes), from_map, len(doors), length, w, h))
    if plot:
        draw_plot(grid, order, spawns, boxes, battle, center, plot)
    return data


def in_boxes(p, boxes):
    for b in boxes:
        if b[0] <= p[0] <= b[3] and b[1] <= p[1] <= b[4] and b[2] <= p[2] <= b[5]:
            return True
    return False


def free_way(grid, n, fwd):
    """`fwd` when the grid runs on at least 8 m that way from node n, else the freest of eight ways."""
    def run(d):
        p = grid.pos(n)
        cur = n
        far = 0.0
        for s in range(1, 30):
            q = p + d * s * CELL
            m = grid.nearest(np.array([q[0], grid.h[cur], q[2]]), 1.5, lambda x: x in grid.adj[cur] or x == cur)
            if m is None:
                break
            cur = m
            far = s * CELL
        return far
    if run(fwd) >= 8.0:
        return fwd
    best = fwd
    bd = -1.0
    for k in range(8):
        ang = k * math.pi / 4.0
        d = np.array([math.cos(ang), 0.0, math.sin(ang)])
        r = run(d)
        if r > bd:
            bd = r
            best = d
    return best


def draw_plot(grid, order, spawns, boxes, battle, center, out, ppm=4.0):
    """The grid as a picture: its nodes by height and room, the spawns, the crates, the strike."""
    pos = np.array([grid.pos(n) for n in order])
    lo = pos.min(0) - 6
    hi = pos.max(0) + 6
    img = Image.new("RGB", (int((hi[0] - lo[0]) * ppm), int((hi[2] - lo[2]) * ppm)), (16, 16, 22))
    dr = ImageDraw.Draw(img)

    def px(p):
        return ((p[0] - lo[0]) * ppm, (p[2] - lo[2]) * ppm)
    y0, y1 = pos[:, 1].min(), pos[:, 1].max()
    for n, p in sorted(zip(order, pos), key=lambda x: x[1][1]):
        f = (p[1] - y0) / max(y1 - y0, 1e-3)
        fr = min(grid.free[n] / 6.0, 1.0)
        col = (int(60 + 180 * f), int(70 + 130 * fr), int(220 - 170 * f))
        x, y = px(p)
        dr.rectangle([x - ppm / 2, y - ppm / 2, x + ppm / 2, y + ppm / 2], fill=col)
    strike = battle.get("strike")
    if strike:
        for b in strike["pain"]:
            dr.rectangle([px((b[0], 0, b[2])), px((b[3], 0, b[5]))], outline=(255, 60, 60))
        x, y = px(strike["pad"])
        dr.ellipse([x - 8, y - 8, x + 8, y + 8], outline=(255, 0, 0), width=3)
    for d in battle["doors"]:
        x, y = px(d["center"])
        dr.rectangle([x - 6, y - 6, x + 6, y + 6], outline=(255, 160, 0), width=2)
    for s in spawns:
        x, y = px(s["pos"])
        dr.ellipse([x - 5, y - 5, x + 5, y + 5], outline=(255, 0, 255), width=2)
        dr.line([(x, y), (x + s["fwd"][0] * 14, y + s["fwd"][2] * 14)], fill=(255, 0, 255), width=2)
    for b in boxes:
        x, y = px(b)
        dr.rectangle([x - 3, y - 3, x + 3, y + 3], fill=(0, 255, 0))
    pts = [px(c) for c in center]
    dr.line(pts + [pts[0]], fill=(255, 255, 255), width=1)
    for gx in range(int(lo[0] // 20) * 20, int(hi[0]) + 20, 20):
        dr.text((px((gx, 0, lo[2]))[0] + 2, 2), str(gx), fill=(255, 255, 0))
    for gz in range(int(lo[2] // 20) * 20, int(hi[2]) + 20, 20):
        dr.text((2, px((lo[0], 0, gz))[1] + 2), str(gz), fill=(255, 255, 0))
    img.save(out)


if __name__ == "__main__":
    args = sys.argv[1:]
    plot_to = None
    if "--plot" in args:
        i = args.index("--plot")
        plot_to = args[i + 1]
        del args[i:i + 2]
    for name in (args or list(ARENAS)):
        if name not in ARENAS:
            raise SystemExit("no such arena: %s (there are: %s)" % (name, ", ".join(ARENAS)))
        build(name, plot_to)
