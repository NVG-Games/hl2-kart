class_name Battle
extends Node
## A battle in an arena (Game.mode "battle": Race makes one in place of laps), by Half-Life
## deathmatch rules. Every hit on another racer is a frag for whoever caused it; a hit a racer
## does itself takes one of its own away. A racer that has just been hit (or has just appeared)
## can not be hit again for a moment. The battle ends when someone has `frag_limit` frags or the
## time is up: the order is by frags, then by the fewer times hit, then by who got there first.
## It also holds what the arena has in place of a road: the drive grid (tools/arena.py) the
## computer drivers and the homing items find their way on, the places to appear at, and the
## arena's own gadget (Crossfire's air strike: BattleStrike).

signal fragged(by: Kart, victim: Kart, item: String)
signal ended

const GUARD := 2.0  # seconds after a hit a kart can not be hit again
const SPAWN_GUARD := 3.0  # ... and after it appears
const HURRY := 30.0  # seconds from the end the music picks up its pace
const FEED_MAX := 5
const CRATE_BACK := 7.0  # seconds until a smashed supply crate is back (a race's: ItemBox.RESPAWN)
const FEED_TIME := 5.0  # seconds a line of the feed stays

var race
var track: Track
var karts: Array[Kart] = []
var frags := {}
var deaths := {}
var last_frag := {}  # kart -> race time of its latest frag
var time_limit := 180.0
var frag_limit := 15
var time_left := 180.0
var started := false
var over := false
var spawns: Array[Transform3D] = []
## the drive grid: nodes (numbered from 0), their places and their distance to the nearest edge
var nav := AStar3D.new()
var nav_pos := PackedVector3Array()
var nav_free := PackedFloat32Array()
var shelter := PackedInt32Array()  # the nodes the strike's blast does not reach (with room to stand)
var strike: BattleStrike
## who scored on whom, newest last: [{by, victim, item, at (ticks msec)}]
var feed: Array = []
var _hurry := false
var _rng := RandomNumberGenerator.new()


func setup(r, trk: Track) -> void:
	race = r
	track = trk
	name = "Battle"
	_rng.randomize()
	time_limit = float(Game.settings.get("battle_time", 180))
	frag_limit = int(Game.settings.get("battle_frags", 15))
	time_left = time_limit
	for s in trk.data.get("spawns", trk.data.get("grid", [])):
		var f := Vector3(s["fwd"][0], s["fwd"][1], s["fwd"][2]).normalized()
		spawns.append(Transform3D(Basis.looking_at(f, Vector3.UP), Vector3(s["pos"][0], s["pos"][1], s["pos"][2])))
	_load_nav(trk.data.get("nav", {}))
	for box in trk.item_boxes:
		box.respawn = CRATE_BACK
	var st = (trk.data.get("battle", {}) as Dictionary).get("strike")
	if st is Dictionary:
		strike = BattleStrike.new()
		add_child(strike)
		strike.setup(self, st, (trk.data["battle"] as Dictionary).get("doors", []))
		for i in nav_pos.size():
			if nav_free[i] >= 2.0 and strike.safe(nav_pos[i] + Vector3.UP):
				shelter.append(i)


## The racers of this battle, once the race has spawned them.
func add_karts(list: Array[Kart]) -> void:
	karts = list.duplicate()
	for k in karts:
		frags[k] = 0
		deaths[k] = 0
		last_frag[k] = 0.0
		k.battle = self


func _load_nav(d: Dictionary) -> void:
	var n := int(d.get("nodes", 0))
	var links := int(d.get("links", 0))
	var f := FileAccess.open("res://assets/track/%s" % str(d.get("file", "")), FileAccess.READ) if n > 0 else null
	if f == null:
		push_warning("the arena has no drive grid: its computer drivers will only wander")
		return
	var pts := f.get_buffer(n * 16).to_float32_array()
	var pairs := f.get_buffer(links * 8).to_int32_array()
	nav.reserve_space(n)
	nav_pos.resize(n)
	nav_free.resize(n)
	for i in n:
		var p := Vector3(pts[i * 4], pts[i * 4 + 1], pts[i * 4 + 2])
		nav_pos[i] = p
		nav_free[i] = pts[i * 4 + 3]
		# (close to a wall costs more: the routes keep to the middle of what they drive through)
		nav.add_point(i, p, 1.0 + 1.6 / (pts[i * 4 + 3] + 0.4))
	for i in links:
		nav.connect_points(pairs[i * 2], pairs[i * 2 + 1])


## GO: the clock starts.
func start() -> void:
	started = true
	time_left = time_limit
	if strike:
		strike.start()


func _physics_process(delta: float) -> void:
	if not started or over:
		return
	time_left = maxf(time_left - delta, 0.0)
	if not _hurry and time_limit > HURRY * 2.0 and time_left <= HURRY:
		_hurry = true
		race.say_all("%d SECONDS" % int(HURRY), 1.6)
		Game.play_ui("res://assets/sound/ambient/alarms/warningbell1.wav", -4.0)
		Game.set_music_rate(race.FINAL_LAP_RATE, race.FINAL_LAP_RAMP)
	if time_left <= 0.0:
		finish()


## A hit: `victim` was spun, thrown or blasted, by `by` (null: by nobody, the arena itself).
func on_hit(victim: Kart, by: Kart) -> void:
	if over or not started or not frags.has(victim):
		return
	deaths[victim] += 1
	victim.guard_time = maxf(victim.guard_time, GUARD)
	var item := ""
	if by != null and is_instance_valid(by) and frags.has(by):
		if by == victim:
			frags[by] -= 1
		else:
			frags[by] += 1
			last_frag[by] = float(race.race_time)
			item = by.last_item
	else:
		by = null
	feed.append({"by": by, "victim": victim, "item": item, "at": Time.get_ticks_msec()})
	while feed.size() > FEED_MAX:
		feed.pop_front()
	fragged.emit(by, victim, item)
	if frag_limit > 0 and by != null and int(frags[by]) >= frag_limit:
		finish()


func score(k: Kart) -> int:
	return int(frags.get(k, 0))


## The racers from the first place to the last.
func order() -> Array[Kart]:
	var out: Array[Kart] = karts.duplicate()
	out.sort_custom(func(a: Kart, b: Kart) -> bool:
		if int(frags[a]) != int(frags[b]):
			return int(frags[a]) > int(frags[b])
		if int(deaths[a]) != int(deaths[b]):
			return int(deaths[a]) < int(deaths[b])
		if float(last_frag[a]) != float(last_frag[b]):
			return float(last_frag[a]) < float(last_frag[b])
		return karts.find(a) < karts.find(b))
	return out


## The battle is over (the time, or the frag limit): Race shows who won.
func finish() -> void:
	if over:
		return
	over = true
	ended.emit()


# ---------------------------------------------------------------- places and routes
## Where a kart appears again: the spawn furthest from every other kart. (Never chosen for its
## shelter: calling the rescuer is no way into the bunker while the sirens sound.)
func respawn_place(k: Kart) -> Transform3D:
	if spawns.is_empty():
		return k.last_valid
	var best := spawns[0]
	var bd := -1.0
	for s in spawns:
		var d := INF
		for o in karts:
			if o != k and is_instance_valid(o):
				d = minf(d, o.global_position.distance_to(s.origin))
		if d > bd:
			bd = d
			best = s
	return best


## The grid's node nearest to a place (-1 without a grid).
func node_near(pos: Vector3) -> int:
	return nav.get_closest_point(pos) if nav.get_point_count() > 0 else -1


## The way over the grid from one place to another, a point a metre or so: empty when there is none.
func route(from: Vector3, to: Vector3) -> PackedVector3Array:
	var a := node_near(from)
	var b := node_near(to)
	if a < 0 or b < 0:
		return PackedVector3Array()
	return nav.get_point_path(a, b)


## The same way as the grid's own nodes (their numbers: nav_pos, nav_free).
func route_nodes(from: Vector3, to: Vector3) -> PackedInt64Array:
	var a := node_near(from)
	var b := node_near(to)
	if a < 0 or b < 0:
		return PackedInt64Array()
	return nav.get_id_path(a, b)


## A place on the grid with at least `room` metres to the nearest edge, picked at random.
func random_place(room := 2.5) -> Vector3:
	var n := nav_pos.size()
	if n == 0:
		return spawns[_rng.randi() % spawns.size()].origin if not spawns.is_empty() else Vector3.ZERO
	for i in 24:
		var j := _rng.randi() % n
		if nav_free[j] >= room:
			return nav_pos[j]
	return nav_pos[_rng.randi() % n]


## A place the strike's blast does not reach, at random among the nearer ones to `from`.
func shelter_place(from: Vector3) -> Vector3:
	if shelter.is_empty():
		return from
	var best := nav_pos[shelter[0]]
	var bd := INF
	for i in 10:
		var p := nav_pos[shelter[_rng.randi() % shelter.size()]]
		var d := p.distance_squared_to(from)
		if d < bd:
			bd = d
			best = p
	return best


## XEN TELEPORT in an arena: out at the spawn furthest from everyone, at speed.
func teleport(k: Kart) -> void:
	var t := respawn_place(k)
	k.global_transform = t
	k.linear_velocity = -t.basis.z * maxf(k.linear_velocity.length(), 18.0)
	k.angular_velocity = Vector3.ZERO
	k.boost(1.0, 1.0)
	k.guard_time = maxf(k.guard_time, 1.0)
