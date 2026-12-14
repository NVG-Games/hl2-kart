class_name BattleStrike
extends Node3D
## Crossfire's air strike, as the map itself has it: a button deep in the bunker calls it, the
## sirens go off, the bunker's doors come down, and then everything outside the bunker is blasted.
## Here a kart presses the button by driving onto the pad in front of it; every racer the blast
## catches is a frag for whoever pressed (and one off its own score if it stayed outside itself).
## The button works `first` seconds into a battle and `again` seconds after each strike; its cover
## (the little door over it) is open while it does, a light on the pad and the map show its state.
## Times, the pad, the blast's boxes, the sirens and the doors come from the arena's data
## (tools/arena.py reads them from the map's own entities).

signal changed

enum State { CHARGING, READY, CALLED }

const PAD_RADIUS := 3.4
const DOOR_TIME := 1.8  # seconds a door takes to shut or open
const GREEN := Color(0.3, 1.0, 0.4)
const RED := Color(1.0, 0.25, 0.15)
const AMBER := Color(1.0, 0.7, 0.15)
const SIREN := "hl1src/ambience/siren.wav"
const JET := "hl1src/ambience/jetflyby1.wav"
const HIT := "hl1src/weapons/mortarhit.wav"
const PRESS := "hl1src/buttons/button3.wav"
const DOOR_MOVE := "hl1src/doors/doormove6.wav"
const DOOR_STOP := "hl1src/doors/doorstop6.wav"

var battle: Battle
var state := State.CHARGING
var t := 0.0  # seconds in this state
var used := 0  # strikes called so far
var by: Kart  # who pressed the button of the strike on its way
var pad := Vector3.ZERO
var button := Vector3.ZERO
var pain: Array[AABB] = []
var close_at := 9.0
var blast_at := 14.0
var open_at := 19.0
var again := 45.0
var first := 25.0
## the doors: {body, open (the way it moves to open), a (0 shut .. 1 open), want, role, box (its place when shut)}
var doors: Array = []
var blasted := false  # this strike's blast has gone off
var ready_for := 0.0  # seconds since the button last became ready
var _jet := false
var _sirens: Array[AudioStreamPlayer3D] = []
var _ring: MeshInstance3D
var _ring_mat: StandardMaterial3D
var _beam: MeshInstance3D
var _beam_mat: StandardMaterial3D
var _light: OmniLight3D
var _label: Label3D
var _area: Area3D
var _shove_t := 0.0


func setup(b: Battle, d: Dictionary, door_list: Array) -> void:
	battle = b
	name = "Strike"
	pad = _v(d["pad"])
	button = _v(d["button"])
	for bx in d.get("pain", []):
		pain.append(AABB(Vector3(bx[0], bx[1], bx[2]), Vector3(bx[3] - bx[0], bx[4] - bx[1], bx[5] - bx[2])))
	close_at = float(d.get("close", close_at))
	blast_at = float(d.get("blast", blast_at))
	open_at = float(d.get("open", open_at))
	again = float(d.get("again", again))
	first = float(d.get("first", first))
	_build_pad()
	_build_doors(door_list)
	for s in d.get("sirens", []):
		var p := AudioStreamPlayer3D.new()
		p.stream = Game.stream(SIREN)
		p.unit_size = 40.0
		p.max_distance = 400.0
		p.bus = "SFX"
		p.volume_db = -4.0
		add_child(p)
		p.global_position = _v(s)
		# (the sample is no loop of its own: it starts over while the strike is on its way)
		p.finished.connect(func():
			if state == State.CALLED and not blasted:
				p.play())
		_sirens.append(p)
	_show_state()


static func _v(a) -> Vector3:
	return Vector3(a[0], a[1], a[2])


## The pad a kart drives onto: a ring on the floor, a column of light, a lamp and the words over it.
func _build_pad() -> void:
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_ring = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = PAD_RADIUS - 0.35
	tm.outer_radius = PAD_RADIUS
	tm.rings = 48
	tm.ring_segments = 6
	_ring.mesh = tm
	_ring.material_override = _ring_mat
	_ring.scale = Vector3(1.0, 0.12, 1.0)
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ring)
	_ring.global_position = pad + Vector3.UP * 0.12
	_beam_mat = _ring_mat.duplicate() as StandardMaterial3D
	_beam = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = PAD_RADIUS * 0.55
	cm.bottom_radius = PAD_RADIUS * 0.9
	cm.height = 5.0
	cm.cap_top = false
	cm.cap_bottom = false
	_beam.mesh = cm
	_beam.material_override = _beam_mat
	_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_beam)
	_beam.global_position = pad + Vector3.UP * 2.6
	_light = OmniLight3D.new()
	_light.omni_range = 12.0
	_light.shadow_enabled = false
	add_child(_light)
	_light.global_position = pad + Vector3.UP * 2.2
	_label = Label3D.new()
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.pixel_size = 0.012
	_label.font = Hl2Style.text_font(true)
	_label.font_size = 64
	_label.outline_size = 14
	_label.no_depth_test = false
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_label)
	_label.global_position = pad + Vector3.UP * 4.4
	_area = Area3D.new()
	_area.collision_layer = Game.LAYER_TRIGGER
	_area.collision_mask = Game.LAYER_KART
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = PAD_RADIUS
	sh.height = 4.0
	cs.shape = sh
	_area.add_child(cs)
	add_child(_area)
	_area.global_position = pad + Vector3.UP * 1.6
	_area.body_entered.connect(func(body: Node):
		if body is Kart:
			press(body as Kart))


## The map's doors that move (the converted world has them as nodes of their own: BspWorld): each
## becomes a body the karts run into, shut where the map has it and open a travel along its way.
func _build_doors(list: Array) -> void:
	var world: Node = battle.track.bsp
	if world == null:
		return
	for d in list:
		var prefix := str(d.get("node", ""))
		var meshes: Array[MeshInstance3D] = []
		for n in world.find_children(prefix + "*", "MeshInstance3D", true, false):
			meshes.append(n as MeshInstance3D)
		if meshes.is_empty():
			continue
		var body := AnimatableBody3D.new()
		body.name = "Door_%s_%d" % [str(d.get("tag", "")), int(d.get("model", 0))]
		body.collision_layer = Game.LAYER_WORLD
		body.collision_mask = 0
		body.set_meta("surface", "wall")
		add_child(body)
		body.global_transform = Transform3D.IDENTITY
		var box := AABB()
		var any := false
		for mi in meshes:
			var xf := mi.global_transform
			mi.get_parent().remove_child(mi)
			body.add_child(mi)
			mi.global_transform = xf
			var cs := CollisionShape3D.new()
			var shape := mi.mesh.create_trimesh_shape()
			shape.backface_collision = true
			cs.shape = shape
			body.add_child(cs)
			cs.global_transform = xf
			var bb := xf * mi.mesh.get_aabb()
			box = bb if not any else box.merge(bb)
			any = true
		var role := str(d.get("role", ""))
		var open_now := 1.0 if role == "shelter" else 0.0
		var e := {"body": body, "open": _v(d["open"]), "a": open_now, "want": open_now, "role": role, "box": box,
			"moving": false}
		body.position = (e["open"] as Vector3) * open_now
		doors.append(e)


## GO: the first wait for the button begins.
func start() -> void:
	state = State.CHARGING
	t = 0.0
	used = 0
	_show_state()


## Does the blast spare a place? (Inside none of its boxes.)
func safe(p: Vector3) -> bool:
	for b in pain:
		if b.has_point(p):
			return false
	return true


## Seconds until the blast of the strike on its way (INF when none is).
func seconds_to_blast() -> float:
	return maxf(blast_at - t, 0.0) if state == State.CALLED and not blasted else INF


## Seconds until the button works again (0 when it does, or a strike is on its way).
func seconds_to_ready() -> float:
	if state != State.CHARGING:
		return 0.0
	return maxf((first if used == 0 else again) - t, 0.0)


## The shelter is shut (or shutting): nobody gets in or out for now.
func sealed() -> bool:
	return state == State.CALLED and t >= close_at


## A kart is on the pad: when the button works, the strike is on its way.
func press(k: Kart) -> bool:
	if state != State.READY or battle.over or not battle.started or k == null or k.finished:
		return false
	state = State.CALLED
	t = 0.0
	by = k
	used += 1
	blasted = false
	_jet = false
	Game.play_3d(PRESS if Game.stream(PRESS) else "buttons/button9.wav", pad, 4.0, 1.0, 20.0)
	for s in _sirens:
		if s.stream:
			s.play()
	if _sirens.is_empty() or _sirens[0].stream == null:
		Game.play_ui("res://assets/sound/ambient/alarms/warningbell1.wav", -2.0)
	battle.race.say_all("AIR STRIKE!", 1.8)
	_show_state()
	changed.emit()
	return true


func _physics_process(delta: float) -> void:
	if battle == null or not battle.started:
		_move_doors(delta)
		return
	t += delta
	match state:
		State.CHARGING:
			if not battle.over and t >= (first if used == 0 else again):
				state = State.READY
				t = 0.0
				ready_for = 0.0
				Game.play_3d("buttons/blip1.wav", pad, 6.0, 1.0, 30.0)
				_show_state()
				changed.emit()
		State.READY:
			ready_for += delta
			# (a kart that was already standing on the pad when the button came alive)
			for b in _area.get_overlapping_bodies():
				if b is Kart and press(b as Kart):
					break
		State.CALLED:
			if not _jet and t >= blast_at - 5.0:
				_jet = true
				if Game.stream(JET):
					Game.play_ui("res://assets/sound/" + JET, 0.0)
			if not blasted and t >= blast_at:
				_blast()
			if t >= open_at:
				state = State.CHARGING
				t = 0.0
				by = null
				_show_state()
				changed.emit()
	for d in doors:
		var want := 1.0
		if d["role"] == "shelter":
			want = 0.0 if sealed() else 1.0
		else:
			# the button's cover: open while the button works, and until its strike has hit
			want = 1.0 if state == State.READY or (state == State.CALLED and not blasted) else 0.0
		d["want"] = want
	_move_doors(delta)
	_pulse()


func _move_doors(delta: float) -> void:
	_shove_t -= delta
	for d in doors:
		var a: float = d["a"]
		var want: float = d["want"]
		if is_equal_approx(a, want):
			if d["moving"]:
				d["moving"] = false
				Game.play_3d(DOOR_STOP if Game.stream(DOOR_STOP) else "doors/drawbridge_stop1.wav", (d["box"] as AABB).get_center(), 2.0, 1.0, 24.0)
			continue
		if not d["moving"]:
			d["moving"] = true
			Game.play_3d(DOOR_MOVE if Game.stream(DOOR_MOVE) else "doors/drawbridge_move1.wav", (d["box"] as AABB).get_center(), 2.0, 1.0, 24.0)
		a = move_toward(a, want, delta / DOOR_TIME)
		d["a"] = a
		(d["body"] as AnimatableBody3D).position = (d["open"] as Vector3) * a
		if want < a + 0.001 and d["role"] == "shelter" and _shove_t <= 0.0:
			_shove(d)
	if _shove_t <= 0.0:
		_shove_t = 0.25


## A door coming shut on a kart in its doorway pushes it out to the side it is nearer to.
func _shove(d: Dictionary) -> void:
	var box: AABB = d["box"]
	var grown := box.grow(1.6)
	var across := Vector3(1, 0, 0) if box.size.x < box.size.z else Vector3(0, 0, 1)
	for k in battle.karts:
		if not is_instance_valid(k) or k.state == Kart.State.RESPAWN:
			continue
		var p := k.global_position + Vector3.UP * 0.8
		if not grown.has_point(Vector3(p.x, clampf(p.y, grown.position.y, grown.end.y), p.z)):
			continue
		var side := signf((p - box.get_center()).dot(across))
		if side == 0.0:
			side = 1.0
		k.apply_central_impulse(across * side * k.mass * 7.0)


## The blast: every kart outside the shelter is thrown (a frag each for whoever pressed), with
## explosions over the yard, a white flash and a shake for every view.
func _blast() -> void:
	blasted = true
	for s in _sirens:
		s.stop()
	var parent: Node = battle.race
	if Game.stream(HIT):
		Game.play_ui("res://assets/sound/" + HIT, 2.0)
	Game.play_ui("res://assets/sound/ambient/explosions/explode_4.wav", 0.0)
	for cam in RaceCamera.views:
		cam.photo_flash(Color.WHITE)
		cam.shake(1.0)
	var who: Kart = by if by != null and is_instance_valid(by) else null
	# (the feed names the strike, not the item its caller used last)
	var item_was := who.last_item if who else ""
	if who:
		who.last_item = "airstrike"
	for k in battle.karts:
		if not is_instance_valid(k) or k.state == Kart.State.RESPAWN:
			continue
		var p := k.global_position + Vector3.UP * 0.8
		if safe(p):
			continue
		k.guard_time = 0.0
		k.star_time = 0.0
		var side := Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0)).normalized()
		k.tumble(who, (Vector3.UP * 9.0 + side * 4.0) * k.mass)
		Effects.explosion(parent, k.global_position, 1.2, null, false)
	if who:
		who.last_item = item_was
	# and a few more over the open ground, for the look of it
	for i in 7:
		var q := battle.random_place(3.0)
		if not safe(q + Vector3.UP):
			Effects.explosion(parent, q, 1.4, null, false)
	changed.emit()


## What a racer's Hud says of the strike: [text, colour, urgent] ("" when nothing).
func notice_for(k: Kart) -> Array:
	if battle.over:
		return ["", Color.WHITE, false]
	if state == State.CALLED and not blasted:
		var left := ceili(seconds_to_blast())
		if k != null and safe(k.global_position + Vector3.UP * 0.8):
			return ["AIR STRIKE IN %d  ·  SHELTERED" % left, GREEN, false]
		return ["AIR STRIKE IN %d  ·  TO THE BUNKER!" % left, RED, true]
	if state == State.READY and (ready_for < 6.0 or (k != null and k.global_position.distance_to(pad) < 45.0)):
		return ["AIR STRIKE READY IN THE BUNKER", Hl2Style.BRIGHT, false]
	return ["", Color.WHITE, false]


func _show_state() -> void:
	if _label == null:
		return
	var col := GREEN if state == State.READY else (AMBER if state == State.CALLED else RED)
	_light.light_color = col
	_label.modulate = col
	_pulse()


## The pad's light and words, every frame: steady green when the button works, a dim red with the
## seconds left while it does not, flashing amber while a strike is on its way.
func _pulse() -> void:
	if _label == null:
		return
	var col := GREEN
	var glow := 1.0
	match state:
		State.READY:
			_label.text = "AIR STRIKE\nDRIVE IN"
			glow = 0.75 + 0.25 * sin(Time.get_ticks_msec() * 0.006)
		State.CALLED:
			col = AMBER
			_label.text = "AIR STRIKE\n%d" % ceili(seconds_to_blast()) if not blasted else "AIR STRIKE"
			glow = 1.0 if int(Time.get_ticks_msec() / 200.0) % 2 == 0 else 0.3
		_:
			col = RED
			var left := ceili(seconds_to_ready())
			_label.text = "AIR STRIKE\n%d:%02d" % [left / 60, left % 60]
			glow = 0.35
	_ring_mat.albedo_color = Color(col.r, col.g, col.b, 0.9 * glow)
	_beam_mat.albedo_color = Color(col.r, col.g, col.b, 0.16 * glow)
	_light.light_energy = 2.2 * glow
