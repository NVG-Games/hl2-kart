class_name FinishReplay
extends Node
## The finish again, right after the player's kart has crossed the line in an ordinary offline
## race: the last BEFORE seconds before the line and AFTER seconds past it, as two trackside
## cameras saw them, slowed down over the line itself. While it plays the race stands still (the
## tree is paused, as under the pause menu): only the karts move, put where the tape (Tape) has
## them, with their wheels, sparks, flames and engines, and the spectators go on cheering. When
## it ends, or a press skips it, every kart is back where it really is and the race goes on to
## its results (Race._replay_over).

signal over

const BEFORE := 4.2
const AFTER := 0.9
## over the line it plays at SLOW of the real pace, from SLOW_FROM seconds before the line to
## SLOW_TO seconds after it; the pace changes over EASE seconds
const SLOW := 0.35
const SLOW_FROM := 0.55
const SLOW_TO := 0.2
const EASE := 0.18
const CUT := 2.0  # seconds before the line the second camera, past the line, takes over
const FLASH := 0.22  # seconds a cut's white flash lasts
const BARS := 0.085  # each black bar, as a share of the screen's height
const WIDE := 62.0  # the cameras' widest angle (upright, degrees); zoomed in they keep FRAME metres in sight
const NARROW := 13.0
const FRAME := 5.5

var race: Node
var tape: Tape
var target: Kart
var line_t := 0.0  # the tape's time at which the target crossed the line
var t := 0.0  # the tape's time shown now
var playing := false
var cam: Camera3D
var shots: Array[Vector3] = []  # where the two cameras stand
var shot := -1
var _held: Array = []  # what every kart really is doing (Tape.hold), to give back
var _layer: CanvasLayer
var _flash: ColorRect
var _tag: Control
var _dot: ColorRect
var _bars: Array[ColorRect] = []
var _look := Vector3.ZERO
var _real := 0.0  # real seconds it has played
var _hud_was := true
var _restore_modes: Array = []  # [node, its process mode]


## What every kart did over the last KEEP seconds, HZ times a second: enough to draw it again
## (place, the way it faced, speed, steering, wheels, drift, boost, spin, trick).
class Tape:
	extends RefCounted

	const HZ := 60.0
	const KEEP := 8.0
	const STRIDE := 24
	const F_GROUND := 1
	const F_OFFROAD := 2
	const F_DRIFT := 4
	const F_BOOST := 8
	const F_STAR := 16
	const F_SHOWN := 32

	var karts: Array[Kart] = []
	var size := int(KEEP * HZ)
	var count := 0  # samples taken so far: the newest is count - 1, the oldest kept count - size
	var times := PackedFloat64Array()
	var data := PackedFloat32Array()
	var _cur := 0

	func _init(list: Array) -> void:
		for k in list:
			karts.append(k as Kart)
		times.resize(size)
		data.resize(size * karts.size() * STRIDE)

	## Takes a sample at race time `now` (no sooner than 1 / HZ after the last one).
	func capture(now: float) -> void:
		if count > 0 and now - times[(count - 1) % size] < 1.0 / HZ - 0.0005:
			return
		var slot := count % size
		times[slot] = now
		var o := slot * karts.size() * STRIDE
		for k in karts:
			if is_instance_valid(k):
				var p := k.global_position
				var q := k.global_basis.orthonormalized().get_rotation_quaternion()
				var flags := 0
				if k.grounded:
					flags |= F_GROUND
				if k.offroad:
					flags |= F_OFFROAD
				if k.drifting:
					flags |= F_DRIFT
				if k.boost_time > 0.0:
					flags |= F_BOOST
				if k.star_time > 0.0:
					flags |= F_STAR
				if k.visual == null or k.visual.visible:
					flags |= F_SHOWN
				data[o] = p.x
				data[o + 1] = p.y
				data[o + 2] = p.z
				data[o + 3] = q.x
				data[o + 4] = q.y
				data[o + 5] = q.z
				data[o + 6] = q.w
				data[o + 7] = k.fwd_speed
				data[o + 8] = k.speed
				data[o + 9] = k.in_steer
				data[o + 10] = k.in_throttle
				data[o + 11] = k.air_time
				data[o + 12] = k.wheel_compress[0]
				data[o + 13] = k.wheel_compress[1]
				data[o + 14] = k.wheel_compress[2]
				data[o + 15] = k.wheel_compress[3]
				data[o + 16] = k.visual._spin_anim if k.visual else 0.0
				data[o + 17] = flags
				data[o + 18] = k.drift_dir
				data[o + 19] = k.drift_level
				data[o + 20] = k.state
				data[o + 21] = k.trick
				data[o + 22] = k.trick_t
				data[o + 23] = k.draft
			o += STRIDE
		count += 1

	## The oldest and the newest race time it still has.
	func first_time() -> float:
		return times[maxi(count - size, 0) % size] if count > 0 else 0.0

	func last_time() -> float:
		return times[(count - 1) % size] if count > 0 else 0.0

	## The sample at or before race time `at` (its number, counted from the first ever taken).
	func _seek(at: float) -> int:
		var lo := maxi(count - size, 0)
		var hi := count - 1
		if _cur < lo or _cur > hi or times[_cur % size] > at:
			_cur = lo
		while _cur < hi and times[(_cur + 1) % size] <= at:
			_cur += 1
		return _cur

	## Where kart number `i` was at race time `at`.
	func place_of(i: int, at: float) -> Vector3:
		var a := _seek(at)
		var b := mini(a + 1, count - 1)
		var w := _weight(a, b, at)
		var oa := ((a % size) * karts.size() + i) * STRIDE
		var ob := ((b % size) * karts.size() + i) * STRIDE
		return _between(Vector3(data[oa], data[oa + 1], data[oa + 2]), Vector3(data[ob], data[ob + 1], data[ob + 2]), w)

	func _weight(a: int, b: int, at: float) -> float:
		var ta := times[a % size]
		var tb := times[b % size]
		return clampf((at - ta) / (tb - ta), 0.0, 1.0) if tb > ta else 0.0

	## Between two samples' places; a kart its rescuer moved between them (metres in a sixtieth of a
	## second) is at one or the other, never swept across the map.
	static func _between(a: Vector3, b: Vector3, w: float) -> Vector3:
		if a.distance_squared_to(b) > 25.0:
			return a if w < 0.5 else b
		return a.lerp(b, w)

	## Puts every kart as it was at race time `at`, playing at `rate` of the real pace (its wheels
	## turn and its engine sounds as fast as it is shown to go).
	func show(at: float, rate: float) -> void:
		var a := _seek(at)
		var b := mini(a + 1, count - 1)
		var w := _weight(a, b, at)
		var n := karts.size()
		for i in n:
			var k := karts[i]
			if not is_instance_valid(k):
				continue
			var oa := ((a % size) * n + i) * STRIDE
			var ob := ((b % size) * n + i) * STRIDE
			var pa := Vector3(data[oa], data[oa + 1], data[oa + 2])
			var pb := Vector3(data[ob], data[ob + 1], data[ob + 2])
			var jump := pa.distance_squared_to(pb) > 25.0
			var qa := Quaternion(data[oa + 3], data[oa + 4], data[oa + 5], data[oa + 6]).normalized()
			var qb := Quaternion(data[ob + 3], data[ob + 4], data[ob + 5], data[ob + 6]).normalized()
			var near := oa if w < 0.5 else ob  # (what is not blended: flags, states)
			var q := (qa if w < 0.5 else qb) if jump else qa.slerp(qb, w)
			k.global_transform = Transform3D(Basis(q), _between(pa, pb, w))
			k.fwd_speed = lerpf(data[oa + 7], data[ob + 7], w) * rate
			k.speed = lerpf(data[oa + 8], data[ob + 8], w) * rate
			k.in_steer = lerpf(data[oa + 9], data[ob + 9], w)
			k.in_throttle = data[near + 10]
			k.air_time = data[near + 11]
			for j in 4:
				k.wheel_compress[j] = lerpf(data[oa + 12 + j], data[ob + 12 + j], w)
			var flags := int(data[near + 17])
			k.grounded = flags & F_GROUND != 0
			k.offroad = flags & F_OFFROAD != 0
			k.drifting = flags & F_DRIFT != 0
			k.boost_time = 0.3 if flags & F_BOOST else 0.0
			k.star_time = 0.3 if flags & F_STAR else 0.0
			k.drift_dir = int(data[near + 18])
			k.drift_level = int(data[near + 19])
			# (a kart with its rescuer is shown where it was, or not at all: the rescue itself is not played again)
			var st := int(data[near + 20])
			k.state = Kart.State.NORMAL if st == Kart.State.RESPAWN else (st as Kart.State)
			k.trick = int(data[near + 21]) as Kart.Trick
			k.trick_t = data[near + 22]
			k.draft = data[near + 23]
			if k.visual:
				k.visual._spin_anim = data[near + 16]
				k.visual.replay_hide = flags & F_SHOWN == 0

	## What every kart really is and does now, to put back after the show (release).
	func hold() -> Array:
		var out := []
		for k in karts:
			if not is_instance_valid(k):
				out.append({})
				continue
			out.append({"xf": k.global_transform, "lv": k.linear_velocity, "av": k.angular_velocity, "fwd_speed": k.fwd_speed,
				"speed": k.speed, "in_steer": k.in_steer, "in_throttle": k.in_throttle, "air_time": k.air_time,
				"wheel_compress": k.wheel_compress.duplicate(), "grounded": k.grounded, "offroad": k.offroad, "drifting": k.drifting,
				"boost_time": k.boost_time, "star_time": k.star_time, "drift_dir": k.drift_dir, "drift_level": k.drift_level,
				"state": k.state, "trick": k.trick, "trick_t": k.trick_t, "draft": k.draft,
				"spin": k.visual._spin_anim if k.visual else 0.0})
		return out

	func release(held: Array) -> void:
		for i in mini(held.size(), karts.size()):
			var k := karts[i]
			var h: Dictionary = held[i]
			if not is_instance_valid(k) or h.is_empty():
				continue
			k.global_transform = h["xf"]
			k.linear_velocity = h["lv"]
			k.angular_velocity = h["av"]
			for key in ["fwd_speed", "speed", "in_steer", "in_throttle", "air_time", "grounded", "offroad", "drifting", "boost_time",
					"star_time", "drift_dir", "drift_level", "state", "trick", "trick_t", "draft"]:
				k.set(key, h[key])
			for j in 4:
				k.wheel_compress[j] = h["wheel_compress"][j]
			if k.visual:
				k.visual._spin_anim = h["spin"]
				k.visual.replay_hide = false


## Can this race show a replay at all? An ordinary offline race with the player in it, and the
## switch in OPTIONS > GAME on.
static func wanted(r: Node) -> bool:
	if r.online or r.split or r.demo or r.is_test_drive() or Net.active or Net.dedicated or r.get("battle") != null:
		return false
	return bool(Game.settings.get("finish_replay", true)) and r.player != null and r.player.is_player


func _init() -> void:
	name = "FinishReplay"
	process_mode = Node.PROCESS_MODE_ALWAYS


## Starts the show (from Race._physics_process, so the cameras can be placed by rays): the kart
## `k` crossed the line at the tape's time `crossed`.
func start(r: Node, tp: Tape, k: Kart, crossed: float) -> void:
	race = r
	tape = tp
	target = k
	line_t = crossed
	t = maxf(crossed - BEFORE, tape.first_time())
	var ti := tape.karts.find(k)
	var end := minf(crossed + AFTER, tape.last_time())
	var cut := crossed - CUT
	# the first camera stands where the kart was half-way to the cut, the second a little past the line
	var space := race.get_world_3d().direct_space_state as PhysicsDirectSpaceState3D
	var a0 := tape.place_of(ti, t)
	var a1 := tape.place_of(ti, cut)
	var b1 := tape.place_of(ti, end)
	var at_line := tape.place_of(ti, crossed)
	shots = [_stand(space, a0, a1, tape.place_of(ti, lerpf(t, cut, 0.6))),
		_stand(space, a1, b1, at_line.lerp(b1, 0.75))]
	cam = Camera3D.new()
	cam.near = 0.1
	cam.far = 9000.0
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.fov = WIDE
	add_child(cam)
	_build_overlay()
	# what the race really is, kept; then only what the show needs goes on while the tree is paused
	_held = tape.hold()
	for kk in tape.karts:
		if not is_instance_valid(kk):
			continue
		for n: Node in [kk.visual, kk.audio]:
			if n:
				_restore_modes.append([n, n.process_mode])
				n.process_mode = Node.PROCESS_MODE_ALWAYS
	var crowd: Node = race.track.crowd
	if crowd and is_instance_valid(crowd):
		_restore_modes.append([crowd, crowd.process_mode])
		crowd.process_mode = Node.PROCESS_MODE_ALWAYS
		_forget(crowd)
	if race.hud:
		_hud_was = race.hud.root.visible
		race.hud.root.visible = false
	playing = true
	get_tree().paused = true
	_cut_to(0)
	tape.show(t, 1.0)
	_look = target.global_position + Vector3.UP * 0.9
	_aim(1.0)
	cam.make_current()


## Where a camera stands to watch the kart go from `from` to `to`: beside the road about `mid`,
## on the side and at the height from which it sees all three, as far out as the verge allows;
## over the road when nothing beside it sees enough.
func _stand(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, mid: Vector3) -> Vector3:
	var path: TrackPath = race.track.path
	var i := path.closest(mid)
	var on_main := path.on_road(mid, i) < 2.0
	var along := to - from
	along.y = 0.0
	var f := along.normalized() if along.length() > 1.0 else path.fwd[i]
	var r := f.cross(Vector3.UP).normalized()
	var c := path.center[i] if on_main else mid
	var half := path.width[i] * 0.5 if on_main else 5.0
	var eye := Vector3.UP * 1.0
	var best := c + Vector3.UP * 8.0 - f * 2.0
	var best_score := -1.0
	for out: float in [half + 2.5, half + 0.5, half - 1.5]:
		for h: float in [1.6, 2.8, 4.5]:
			for side: float in [1.0, -1.0]:
				var pos := c + r * side * out + Vector3.UP * h
				# (it must stand in the open: reached from the road, not behind a wall or inside one)
				if not _clear(space, c + Vector3.UP * 1.3, pos):
					continue
				var score := 0.0
				for p: Vector3 in [from, mid, to]:
					if _clear(space, pos, p + eye):
						score += 1.0
				# nearer the ground and further out reads better; the kart's own side of the road less
				score += 0.2 if h < 2.0 else 0.0
				score += 0.1 if out > half else 0.0
				if score > best_score:
					best_score = score
					best = pos
				if score >= 3.3:
					return pos
	return best


func _clear(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3) -> bool:
	if space == null or a.distance_squared_to(b) < 0.0001:
		return true
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, Game.LAYER_WORLD)).is_empty()


func _build_overlay() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 6
	add_child(_layer)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(root)
	# a cut's flash, over the picture and under the bars
	_flash = ColorRect.new()
	_flash.color = Color(1, 1, 1, 0)
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_flash)
	for top in [true, false]:
		var bar := ColorRect.new()
		bar.color = Color.BLACK
		bar.anchor_left = 0.0
		bar.anchor_right = 1.0
		bar.anchor_top = 0.0 if top else 1.0 - BARS
		bar.anchor_bottom = BARS if top else 1.0
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(bar)
		_bars.append(bar)
	# REPLAY and its blinking red dot, on the top bar
	var tag := HBoxContainer.new()
	tag.add_theme_constant_override("separation", 12)
	tag.anchor_bottom = BARS
	tag.offset_left = 34
	tag.offset_right = 400
	tag.alignment = BoxContainer.ALIGNMENT_BEGIN
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(tag)
	var dot_box := CenterContainer.new()
	_dot = ColorRect.new()
	_dot.color = Color8(230, 40, 30)
	_dot.custom_minimum_size = Vector2(16, 16)
	dot_box.add_child(_dot)
	tag.add_child(dot_box)
	var word := Hl2Style.label("REPLAY", 26, Color.WHITE)
	word.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	word.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tag.add_child(word)
	_tag = tag
	# how to skip it, on the bottom bar
	var skip := Hud._hud_prompt("{ui_accept} SKIP", 18, Color(1, 1, 1, 0.85))
	var strip := HBoxContainer.new()
	strip.anchor_left = 0.0
	strip.anchor_right = 1.0
	strip.anchor_top = 1.0 - BARS
	strip.anchor_bottom = 1.0
	strip.offset_right = -34
	strip.alignment = BoxContainer.ALIGNMENT_END
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	skip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	strip.add_child(skip)
	root.add_child(strip)


func _cut_to(i: int) -> void:
	shot = i
	cam.global_position = shots[i]
	_flash.color.a = 0.85
	if target and is_instance_valid(target):
		_look = target.global_position + Vector3.UP * 0.9


## How fast the tape plays at its time `at`: SLOW over the line, the real pace elsewhere.
func rate_at(at: float) -> float:
	var d := at - line_t
	var into := smoothstep(-SLOW_FROM - EASE, -SLOW_FROM, d)
	var out := smoothstep(SLOW_TO, SLOW_TO + EASE, d)
	return lerpf(1.0, SLOW, into * (1.0 - out))


func _process(delta: float) -> void:
	if not playing:
		return
	_real += delta
	var rate := rate_at(t)
	t += delta * rate
	if shot == 0 and t >= line_t - CUT:
		_cut_to(1)
	tape.show(t, rate)
	_aim(minf(1.0, delta * 14.0))
	_flash.color.a = maxf(_flash.color.a - delta / FLASH, 0.0)
	_dot.modulate.a = 1.0 if fmod(_real, 1.0) < 0.6 else 0.15
	if t >= minf(line_t + AFTER, tape.last_time()):
		finish()


## The camera turns after the kart and zooms so that it fills about the same share of the picture
## near and far.
func _aim(w: float) -> void:
	if target == null or not is_instance_valid(target):
		return
	_look = _look.lerp(target.global_position + Vector3.UP * 0.9, w)
	var to := _look - cam.global_position
	if to.length() < 0.2:
		return
	cam.look_at(_look, Vector3.UP if absf(to.normalized().y) < 0.97 else Vector3.FORWARD)
	var want := clampf(rad_to_deg(2.0 * atan(FRAME / to.length())), NARROW, WIDE)
	cam.fov = lerpf(cam.fov, want, w)


func _input(event: InputEvent) -> void:
	if not playing:
		return
	# a press skips it; nothing else (the pause menu, least of all) reads the press
	for act in ["ui_accept", "ui_cancel", "pause", "use_item"]:
		if event.is_action_pressed(act):
			get_viewport().set_input_as_handled()
			finish()
			return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		get_viewport().set_input_as_handled()
		finish()


## The show is over (it ran out, or was skipped): every kart is put back as it really was, the
## race goes on and hears of it (`over`).
func finish() -> void:
	if not playing:
		return
	playing = false
	tape.release(_held)
	for e in _restore_modes:
		if is_instance_valid(e[0]):
			(e[0] as Node).process_mode = e[1]
	_restore_modes.clear()
	var crowd: Node = race.track.crowd if race and is_instance_valid(race) and race.track else null
	if crowd and is_instance_valid(crowd):
		_forget(crowd)
	if race.hud:
		race.hud.root.visible = _hud_was
	get_tree().paused = false
	over.emit()
	queue_free()


## The spectators measure the karts' speeds from where they were a moment ago: across the jump into
## the show and back out of it there is no such speed.
static func _forget(crowd: Node) -> void:
	for key in ["_prev", "_vel"]:
		var d = crowd.get(key)
		if d is Dictionary:
			(d as Dictionary).clear()


func _exit_tree() -> void:
	# (the race left in the middle of it: RESTART or the menu are not reachable then, but a scene
	# change from outside is)
	if playing:
		playing = false
		get_tree().paused = false
