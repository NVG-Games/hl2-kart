class_name BattleAI
extends RefCounted
## A computer driver in a battle arena (Battle): there is no racing line, so it finds its way over
## the arena's drive grid. It always has one thing in mind: a supply crate when it holds nothing,
## the nearest racer when it holds something to hit with, the air strike's button when that works
## and it fancies it, the shelter when the sirens go, or just somewhere else. It drives at a point
## a little way down its route (nearer when a wall hides the further one), slows for the turns in
## it, backs off what it has run into, and uses each item where that item can do something.

const THINK := 1.1  # seconds between changes of mind
const PLAN := 0.7  # seconds between new routes to what it has in mind
const HUNT_PLAN := 0.4  # ... while that is another kart, which moves
const LOOK_MIN := 4.0
const LOOK_MAX := 13.0
const STUCK_V := 1.3
const STUCK_T := 0.8
const BACK_T := 1.1
const GIVE_UP := 3  # backings-off in a row before it calls the rescuer
const HUNT_RANGE := 110.0
## how far ahead and how far off its nose each straight shot may be (metres, radians)
const LANE := 1.4  # metres to the right of its route it keeps where there is room (two can pass)
const HALF := 1.1  # half a kart's width: both its sides must see the point it steers at
const SHOTS := {"rollermine": [34.0, 0.2], "cball": [45.0, 0.17], "saw": [40.0, 0.14]}
const DROPS := ["barrel", "melon", "melon3", "hopper"]
const BOOSTS := ["battery", "battery3"]

var skill := 0.9
var goal := "roam"  # "crate", "hunt", "button", "shelter", "roam"
var target: Kart
var _dest := Vector3.ZERO
var _path := PackedVector3Array()
var _room := PackedFloat32Array()  # metres to the nearest edge at each point of the route
var _at := 0  # the point of the route it is nearest to
var _last_crate := Vector3.INF  # the crate it took last (not straight back to that one)
var _crate_t := 0.0
var _think := 0.0
var _plan := 0.0
var _stuck := 0.0
var _back := 0.0
var _back_steer := 0.0
var _tries := 0
var _held := 0.0  # seconds it has had its item
var _fire := 0.0  # seconds until it may use an item again
var _look_ok := true
var _look_t := 0.0
var _button_roll := -1  # the strike it has rolled for (BattleStrike.used), and what came of it
var _wants_button := false
var _shelter_roll := -1
var _wants_shelter := false
var _rng := RandomNumberGenerator.new()


func _init(sk: float, seed_v: int) -> void:
	skill = sk
	_rng.seed = seed_v
	_think = _rng.randf_range(0.0, THINK)


func drive(k: Kart, delta: float) -> void:
	var b: Battle = k.battle
	var on: bool = b != null and b.started and not b.over and k.race != null and k.race.racing
	if not on or k.state == Kart.State.FINISHED:
		k.in_throttle = 0.0
		k.in_brake = 0.4 if k.state == Kart.State.FINISHED else 0.0
		k.in_steer = 0.0
		k.in_drift = false
		k.in_item = false
		k.in_look_back = false
		return
	_think -= delta
	_plan -= delta
	_fire -= delta
	_crate_t -= delta
	if goal == "crate" and k.item != "":
		_last_crate = _dest
		_crate_t = 14.0
	_held = _held + delta if k.item != "" and k.roulette <= 0.0 else 0.0
	if _think <= 0.0 or _done(k):
		_think = THINK * _rng.randf_range(0.8, 1.3)
		_decide(k, b)
	if goal == "hunt" and target != null and is_instance_valid(target):
		_dest = target.global_position
	if _plan <= 0.0 or _path.is_empty():
		_plan = HUNT_PLAN if goal == "hunt" else PLAN
		_route(k, b)
	var steer := 0.0
	var throttle := 1.0
	var brake := 0.0
	var pos := k.global_position
	var fwd := -k.global_basis.z
	var right := k.global_basis.x
	var sp := maxf(k.fwd_speed, 0.0)
	var aim := _aim(k, sp)
	var to := aim - pos
	to.y = 0.0
	var ang := atan2(to.dot(right), to.dot(fwd)) if to.length() > 0.3 else 0.0
	steer = clampf(ang * 2.1, -1.0, 1.0)
	# slower the sharper the route turns ahead, and near where it ends
	var turn := absf(ang) + _bend(sp)
	var vt := lerpf(k.max_speed, 8.5, clampf(turn / 1.15, 0.0, 1.0))
	# (a narrow way: no faster than it can still steer clear of the walls)
	vt = minf(vt, 7.0 + _room_ahead() * 4.5)
	if _left() < 9.0 and goal != "hunt":
		vt = minf(vt, 7.0 if goal != "crate" else 16.0)
	if absf(ang) > 2.0 and sp < 6.0:
		# what it wants is behind it: back round rather than a wide circle into a wall
		throttle = 0.0
		brake = 1.0
		steer = -signf(ang)
	elif sp > vt + 2.5:
		throttle = 0.0
		brake = clampf((sp - vt) / 6.0, 0.0, 1.0)
	elif sp > vt:
		throttle = 0.25
	# another kart in its way within a second or so: one coming at it is passed on the right (both
	# do, so they miss), one it is catching on the side with more room (unless it is the one it is
	# after, charged up)
	var vel := k.linear_velocity
	for o in b.karts:
		if o == k or not is_instance_valid(o) or (o == target and k.star_time > 0.0) or o.state == Kart.State.RESPAWN:
			continue
		var d := o.global_position - pos
		var dist := d.length()
		if dist > 30.0 or dist < 0.5 or absf(d.y) > 2.5 or d.dot(fwd) < 0.0:
			continue
		var closing := (vel - o.velocity()).dot(d / dist)
		if closing < 3.0 or dist / closing > 1.3:
			continue
		var side := d.dot(right)
		if absf(side) > 3.0:
			continue
		var oncoming := (-o.global_basis.z).dot(fwd) < -0.3
		steer = clampf(steer + (0.75 if oncoming else (0.6 if side < 0.0 else -0.6)), -1.0, 1.0)
		if not oncoming and dist < 6.0:
			throttle = minf(throttle, 0.4)
	# run into something: back off it with the wheel the other way, then a new route
	if _back > 0.0:
		_back -= delta
		throttle = 0.0
		brake = 1.0
		steer = _back_steer
		if _back <= 0.0:
			_plan = 0.0
	elif k.speed < STUCK_V and throttle > 0.0 and k.state == Kart.State.NORMAL:
		_stuck += delta
		if _stuck > STUCK_T:
			_stuck = 0.0
			_tries += 1
			_back = BACK_T
			_back_steer = -signf(steer) if absf(steer) > 0.2 else (1.0 if _rng.randf() < 0.5 else -1.0)
			if _tries > GIVE_UP:
				_tries = 0
				k.start_respawn()
	elif k.speed > 6.0:
		_stuck = 0.0
		_tries = 0
	# a headcrab on the face: half blind
	if k.blind_time > 0.0:
		steer = clampf(steer + sin(Time.get_ticks_msec() * 0.004) * 0.7, -1.0, 1.0)
		throttle *= 0.8
	k.in_throttle = throttle
	k.in_brake = brake
	k.in_steer = steer
	k.in_drift = false
	k.in_look_back = false
	k.in_item = _use_item(k, b)


## It has got where it was going (or what it was after is gone).
func _done(k: Kart) -> bool:
	match goal:
		"hunt":
			return target == null or not is_instance_valid(target) or k.item == ""
		"crate":
			return k.item != "" or k.global_position.distance_to(_dest) < 2.5
		"shelter":
			return false
	return k.global_position.distance_to(_dest) < 5.0


func _decide(k: Kart, b: Battle) -> void:
	var st := b.strike
	var pos := k.global_position
	if st != null:
		var inside := st.safe(pos + Vector3.UP * 0.8)
		if st.state == BattleStrike.State.CALLED and not st.blasted:
			if _shelter_roll != st.used:
				_shelter_roll = st.used
				# (whoever pressed it knows best what is coming)
				_wants_shelter = st.by == k or _rng.randf() < 0.35 + 0.6 * skill
			if inside:
				# sheltered: stay in, deeper than the door
				if goal != "shelter" or pos.distance_to(_dest) < 4.0:
					_go("shelter", b.shelter_place(pos))
				return
			if _wants_shelter and not st.sealed():
				if goal != "shelter":
					_go("shelter", b.shelter_place(st.pad))
				return
		elif st.sealed() and inside:
			_go("shelter", b.shelter_place(pos))
			return
		if st.state == BattleStrike.State.READY:
			if _button_roll != st.used * 100 + int(st.ready_for / 8.0):
				_button_roll = st.used * 100 + int(st.ready_for / 8.0)
				var near := pos.distance_to(st.pad) < 70.0
				_wants_button = _rng.randf() < (0.4 if near else 0.14)
			if _wants_button:
				_go("button", st.pad)
				return
		else:
			_wants_button = false
	if k.item != "" and k.roulette <= 0.0 and not (k.item in BOOSTS) and not (k.item in DROPS):
		var t := _nearest(k, b)
		if t != null:
			target = t
			_go("hunt", t.global_position)
			return
	if k.item == "":
		var c := _crate(k, b)
		if c != Vector3.INF:
			_go("crate", c)
			return
	if goal != "roam" or pos.distance_to(_dest) < 6.0:
		# (out in the open more often than not: that is where the others are)
		_go("roam", b.random_place(6.0 if _rng.randf() < 0.7 else 3.0))


func _go(what: String, where: Vector3) -> void:
	if what != goal or where.distance_to(_dest) > 3.0:
		_plan = 0.0
	goal = what
	_dest = where
	if what != "hunt":
		target = null


## The nearest racer it could go after: not itself, not one out of the game for the moment.
func _nearest(k: Kart, b: Battle) -> Kart:
	var best: Kart = null
	var bd := HUNT_RANGE
	for o in b.karts:
		if o == k or not is_instance_valid(o) or o.state == Kart.State.RESPAWN or o.guard_time > 0.5:
			continue
		var d := o.global_position.distance_to(k.global_position)
		# (the leader is worth a longer drive)
		if b.score(o) > b.score(k):
			d *= 0.8
		if d < bd:
			bd = d
			best = o
	return best


## The nearest supply crate that is there to be taken (Vector3.INF when none is).
func _crate(k: Kart, b: Battle) -> Vector3:
	var best := Vector3.INF
	var bd := INF
	for box in b.track.item_boxes:
		if not box.model.visible:
			continue
		if _crate_t > 0.0 and box.global_position.distance_to(_last_crate) < 3.0:
			continue
		var d := box.global_position.distance_squared_to(k.global_position)
		# (not every bot for the very nearest: each has its own taste, steady for a while)
		d *= 1.0 + 0.5 * absf(sin(float(box.index) * 12.9898 + _rng.seed * 0.001))
		if d < bd:
			bd = d
			best = box.global_position
	return best


func _route(k: Kart, b: Battle) -> void:
	var ids := b.route_nodes(k.global_position, _dest)
	_path = PackedVector3Array()
	_room = PackedFloat32Array()
	_at = 0
	if ids.size() < 2:
		# no grid, or nothing between the two: straight at it
		_path = PackedVector3Array([k.global_position, _dest])
		_room = PackedFloat32Array([0.0, 0.0])
		return
	_path.resize(ids.size())
	_room.resize(ids.size())
	for i in ids.size():
		_path[i] = b.nav_pos[ids[i]]
		_room[i] = b.nav_free[ids[i]]


## The point it steers at: `look` metres down its route from where it is on it, nearer when a wall
## stands between the kart and that point.
func _aim(k: Kart, sp: float) -> Vector3:
	var pos := k.global_position
	var n := _path.size()
	# along the route to the point nearest to the kart (never back)
	var best := _at
	var bd := INF
	for i in range(_at, mini(_at + 14, n)):
		var d := _path[i].distance_squared_to(pos)
		if d < bd:
			bd = d
			best = i
	_at = best
	var look := clampf(LOOK_MIN + sp * 0.33, LOOK_MIN, LOOK_MAX)
	_look_t -= 1.0
	if _look_t <= 0.0:
		# (every few steps: the lookahead shortens while a corner hides the far point from either
		# side of the kart)
		_look_t = 4.0
		var far := _ahead(look) + Vector3.UP * 0.9
		var from := pos + Vector3.UP * 0.9
		var side := k.global_basis.x * HALF
		var space := k.get_world_3d().direct_space_state
		_look_ok = true
		for off: Vector3 in [side, -side]:
			if not space.intersect_ray(PhysicsRayQueryParameters3D.create(from + off, far + off, Game.LAYER_WORLD)).is_empty():
				_look_ok = false
				break
	return _ahead(look if _look_ok else maxf(look * 0.4, 2.5))


## The route's point `metres` on from where the kart is on it, moved to the right of the route's
## way where there is room for a lane (so two karts coming at each other pass).
func _ahead(metres: float) -> Vector3:
	var n := _path.size()
	if n == 0:
		return _dest
	var i := _at
	var left := metres
	while i < n - 1 and left > 0.0:
		left -= _path[i].distance_to(_path[i + 1])
		i += 1
	var p := _path[i]
	if i > 0 and i < n - 2 and i < _room.size():
		var lane := clampf(_room[i] - 1.6, 0.0, LANE)
		if lane > 0.05:
			var way := _path[mini(i + 1, n - 1)] - _path[i - 1]
			way.y = 0.0
			if way.length() > 0.2:
				p += way.normalized().cross(Vector3.UP) * lane
	return p


## The least room to the nearest edge over the next few metres of its route.
func _room_ahead() -> float:
	var n := mini(_path.size(), _room.size())
	if n == 0:
		return 20.0
	var least := 20.0
	for i in range(_at, mini(_at + 9, n)):
		least = minf(least, _room[i])
	return least


## Metres of route left.
func _left() -> float:
	var n := _path.size()
	if n == 0:
		return 0.0
	var sum := 0.0
	for i in range(_at, mini(n - 1, _at + 12)):
		sum += _path[i].distance_to(_path[i + 1])
	return sum if _at + 12 >= n - 1 else 99.0


## How much the route turns over the next stretch (radians).
func _bend(sp: float) -> float:
	var n := _path.size()
	if n < 3:
		return 0.0
	var a := _ahead(3.0)
	var b := _ahead(3.0 + clampf(sp * 0.45, 4.0, 14.0))
	var c := _ahead(3.0 + clampf(sp * 0.9, 8.0, 28.0))
	var d1 := Vector3(b.x - a.x, 0.0, b.z - a.z)
	var d2 := Vector3(c.x - b.x, 0.0, c.z - b.z)
	if d1.length() < 0.5 or d2.length() < 0.5:
		return 0.0
	return absf(d1.signed_angle_to(d2, Vector3.UP))


## Is now the moment to use what it holds?
func _use_item(k: Kart, b: Battle) -> bool:
	if k.item == "" or k.roulette > 0.0 or _fire > 0.0 or k.state != Kart.State.NORMAL:
		return false
	var id := k.item
	var use := false
	var pos := k.global_position
	var fwd := -k.global_basis.z
	if id in BOOSTS:
		use = _bend(k.fwd_speed) < 0.25 and k.fwd_speed > 8.0 and _held > 1.0
	elif id == "hev":
		var t := _nearest(k, b)
		use = t != null and t.global_position.distance_to(pos) < 30.0
	elif id in DROPS:
		# someone on its tail, or it has carried the thing long enough
		for o in b.karts:
			if o == k or not is_instance_valid(o):
				continue
			var d := o.global_position - pos
			if d.length() < 18.0 and d.normalized().dot(fwd) < -0.6:
				use = true
		use = use or _held > 7.0
	elif SHOTS.has(id):
		var spec: Array = SHOTS[id]
		for o in b.karts:
			if o == k or not is_instance_valid(o) or o.state == Kart.State.RESPAWN:
				continue
			var d := o.global_position - pos
			var flat := Vector3(d.x, 0.0, d.z)
			if flat.length() > float(spec[0]) or flat.length() < 3.0 or absf(d.y) > 3.0:
				continue
			if absf(Vector3(fwd.x, 0.0, fwd.z).signed_angle_to(flat, Vector3.UP)) < float(spec[1]) * (1.6 - 0.6 * skill) and _sees(k, o):
				use = true
	elif id == "gravgun":
		use = Items.pull_target(k) != null
	elif id == "supergrav":
		use = not Items.blast_targets(k).is_empty()
	elif id in ["manhack", "manhack3"]:
		use = ManhackProjectile.next_ahead(k) != null and _held > 0.5
	elif id == "headcrab":
		use = not Items.crab_targets(k).is_empty()
	elif id == "canister":
		var lead := CanisterStrike.leader_for(k)
		use = lead != null and _held > 0.8
	elif id == "xenport":
		# out of a tight spot: away from a strike it will not outrun, or after a while
		var st := b.strike
		use = _held > 6.0 or (st != null and st.state == BattleStrike.State.CALLED and st.sealed() and not st.safe(pos))
	else:
		use = _held > 3.0
	if use:
		_fire = _rng.randf_range(0.6, 1.2)
	return use


## Nothing solid between this kart and another.
func _sees(k: Kart, o: Kart) -> bool:
	var q := PhysicsRayQueryParameters3D.create(k.global_position + Vector3.UP, o.global_position + Vector3.UP, Game.LAYER_WORLD)
	return k.get_world_3d().direct_space_state.intersect_ray(q).is_empty()
