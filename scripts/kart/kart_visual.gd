class_name KartVisual
extends Node3D
## The chosen HL2 vehicle with animated wheels / steering (bone rigs, separate
## prop wheels or the legs of Dog), the seated driver, and per-kart effects
## (drift sparks, turbo flame, dust).

const MAX_STEER := 0.55
const RIGS := {
	"buggy": [
		{"bones": ["Rig_Buggy.Wheel_FL_Turn_parent", "Rig_Buggy.Wheel_FL_Turn", "Rig_Buggy.Wheel_FL_Rotate"], "kinds": ["susp", "turn", "spin"], "wheel": 0},
		{"bones": ["Rig_Buggy.Wheel_FR_Turn_parent", "Rig_Buggy.Wheel_FR_Turn", "Rig_Buggy.Wheel_FR_Rotate"], "kinds": ["susp", "turn", "spin"], "wheel": 1},
		{"bones": ["Rig_Buggy.Axel_RL", "Rig_Buggy.Wheel_RL"], "kinds": ["susp", "spin"], "wheel": 2},
		{"bones": ["Rig_Buggy.Axel_RR", "Rig_Buggy.Wheel_RR"], "kinds": ["susp", "spin"], "wheel": 3},
	],
	"apc": [
		{"bones": ["APC.Wheel_FL_Shock", "APC.Wheel_FL_Turn", "APC.Wheel_FL_Rotate"], "kinds": ["susp", "turn", "spin"], "wheel": 0},
		{"bones": ["APC.Wheel_FR_Shock", "APC.Wheel_FR_Turn", "APC.Wheel_FR_Rotate"], "kinds": ["susp", "turn", "spin"], "wheel": 1},
		{"bones": ["APC.Wheel_RL_Shock", "APC.Wheel_RL_Rotate"], "kinds": ["susp", "spin"], "wheel": 2},
		{"bones": ["APC.Wheel_RR_Shock", "APC.Wheel_RR_Rotate"], "kinds": ["susp", "spin"], "wheel": 3},
	],
}

var kart: Kart
var spec: VehicleSpec
var buggy: Node3D  # the vehicle model root
var skel: Skeleton3D
var driver: Node3D
var driver_skel: Skeleton3D
var _materials: Array[ShaderMaterial] = []
var _wheel_chains := []  # [{bones: [idx...], kinds: [...], wheel: i}]
var _prop_wheels := []  # [{steer: Node3D, spin: Node3D, wheel: i (-1 = extra), base_y}]
var _steer_bone := -1
var _steer_axis := Vector3.FORWARD
var _spin := 0.0
var _spin_anim := 0.0
var _yaw_offset := 0.0
var _lean := 0.0
var _sparks: Array[CPUParticles3D] = []
var _dust: Array[CPUParticles3D] = []
var _flame: CPUParticles3D
var _wind: CPUParticles3D  # the air streaming past in another kart's wake (Kart.draft)
var _wind_mat: StandardMaterial3D
static var _streak_tex: GradientTexture2D
var _trick_kind := 0  # the trick it shows (Kart.Trick): it comes round even when the kart lands in the middle of it
var _trick_a := 0.0  # how far round it is, 0..1
var _trick_off := Vector3.ZERO  # how far the trick has moved it (it turns about its middle, not its wheels)
## the finish replay shows a moment at which this kart was not drawn (in its rescuer's flash)
var replay_hide := false
var _thrusters := false  # its own jets show the boost (Thrusters)
var _flame_light: OmniLight3D
var _star_glow: OmniLight3D
var _wet := 0.0  # 1 = just fished out of a liquid, dries off over a few seconds
var _wet_col := Color.WHITE
var _wet_glow := 0.0
var _head_bone := -1
# Dog: HL2's own run, walk and idle (assets/models/dog.anims.json, tools/mdl_anim.py), or swinging
# legs where the content was built before it
const DOG_ANIMS := "res://assets/models/dog.anims.json"
const DOG_RUN_HZ := 3.0  # strides a second at most: faster than that the feet slide, the legs never blur
var _gait := 0.0
var _dog := {}
var _dog_anims := {}  # "run" / "walk" / "idle" -> {"frames": int, "move": m per cycle, "tracks": {bone: [rots, poss]}}
var _dog_bones: Array = []  # every bone any of them moves
var _cycle := 0.0  # through the run / walk, 0..1
var _rider_pelvis := Vector3.ZERO


func setup(k: Kart) -> void:
	kart = k
	spec = k.spec if k.spec else VehicleSpec.get_spec("buggy")
	name = "Visual"
	var variant := "kart%d" % k.racer_index
	buggy = Game.spawn_model(spec.def["model"], variant)
	buggy.rotation.y = PI + spec.yaw
	buggy.scale = Vector3.ONE * spec.scale
	buggy.position = spec.to_kart(Vector3.ZERO)
	add_child(buggy)
	skel = _find_skeleton(buggy)
	var tint_name: String = spec.def.get("tint", "")
	for mi in buggy.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		for i in m.mesh.get_surface_count():
			var mat := m.get_surface_override_material(i)
			if mat is ShaderMaterial:
				_materials.append(mat)
				if tint_name != "" and m.mesh.surface_get_material(i).resource_name == tint_name:
					mat.set_shader_parameter("tint", k.char_data.get("color", Color.WHITE))
					mat.set_shader_parameter("tint_amount", 0.45)
	match spec.def.get("rig", ""):
		"buggy", "apc":
			if skel:
				_setup_wheel_bones(RIGS[spec.def["rig"]])
		"props":
			_setup_prop_wheels()
		"dog":
			_setup_dog()
	_setup_driver()
	_setup_effects()
	if spec.def.has("thrusters"):
		var th := Thrusters.new()
		add_child(th)
		th.setup(k, spec.def["thrusters"])
		_thrusters = true


func _find_skeleton(n: Node) -> Skeleton3D:
	var s := n.find_children("*", "Skeleton3D", true, false)
	return s[0] if s.size() > 0 else null


func _bone(sk: Skeleton3D, bname: String) -> int:
	var i := sk.find_bone(bname)
	if i < 0:
		i = sk.find_bone(bname.replace(".", "_"))
	return i


func _setup_wheel_bones(defs: Array) -> void:
	for d in defs:
		var ids := []
		for b in d["bones"]:
			ids.append(_bone(skel, b))
		if -1 in ids:
			continue
		_wheel_chains.append({"bones": ids, "kinds": d["kinds"], "wheel": d["wheel"]})
	_steer_bone = _bone(skel, "Rig_Buggy.Steer_Wheel")
	if _steer_bone >= 0:
		var rest := skel.get_bone_global_rest(_steer_bone)
		var want := Vector3(0, 0.45, 0.9).normalized()
		var best := 0.0
		for ax in [rest.basis.x, rest.basis.y, rest.basis.z]:
			var a: Vector3 = ax.normalized()
			if absf(a.dot(want)) > best:
				best = absf(a.dot(want))
				_steer_axis = a * signf(a.dot(want))


## Separate wheel models (army APC tyres, little car wheels under the bathtub).
func _setup_prop_wheels() -> void:
	var key: String = spec.def.get("wheel_model", "")
	if key == "":
		return
	var box := Game.model_aabb(key)
	var ext := box.size
	var ws: float = float(spec.def.get("wheel_scale", 1.0))
	var centres := []
	for i in spec.wheels.size():
		centres.append([(spec.wheels[i]["pos"] as Vector3), i])
	for c in spec.extra_wheels:
		centres.append([c, -1])
	for c in centres:
		var pos: Vector3 = c[0]
		var steer := Node3D.new()
		steer.position = pos
		add_child(steer)
		var spin := Node3D.new()
		steer.add_child(spin)
		var w := Game.spawn_model(key)
		# turn the tyre so its thinnest extent (the axle) lies along X
		if ext.z < ext.x and ext.z <= ext.y:
			w.rotation.y = PI * 0.5
		elif ext.y < ext.x and ext.y < ext.z:
			w.rotation.z = PI * 0.5
		if pos.x > 0.0:
			w.rotation.y += PI
		w.scale = Vector3.ONE * ws
		w.position = -(w.basis * (box.get_center() * ws))
		spin.add_child(w)
		_prop_wheels.append({"steer": steer, "spin": spin, "wheel": c[1], "base_y": pos.y})


# ---------------------------------------------------------------- Dog
func _setup_dog() -> void:
	if skel == null:
		return
	for n in ["Pelvis", "Spine1", "Spine3", "Neck1", "Leg1_L", "Leg2_L", "Leg1_R", "Leg2_R", "Arm1_L", "Arm2_L", "Arm1_R", "Arm2_R"]:
		var i := _bone(skel, "Dog_Model." + n)
		if i >= 0:
			var rest := skel.get_bone_global_rest(i)
			_dog[n] = {"i": i, "axis": (rest.basis.inverse() * Vector3.RIGHT).normalized(),
				"rot": skel.get_bone_rest(i).basis.get_rotation_quaternion(), "pos": skel.get_bone_rest(i).origin}
	if not FileAccess.file_exists(DOG_ANIMS):
		return
	var data = Game.load_json(DOG_ANIMS)
	if not data is Dictionary:
		return
	var seen := {}
	for an in data:
		var a: Dictionary = data[an]
		var tracks := {}
		for bn in a["bones"]:
			var i := _bone(skel, bn)
			if i < 0:
				continue
			var rots: Array[Quaternion] = []
			var poss: Array[Vector3] = []
			for r in a["bones"][bn]["r"]:
				rots.append(Quaternion(r[0], r[1], r[2], r[3]))
			for v in a["bones"][bn]["p"]:
				poss.append(Vector3(v[0], v[1], v[2]))
			tracks[i] = [rots, poss]
			seen[i] = true
		_dog_anims[an] = {"frames": int(a["frames"]), "move": float(a["move"]), "tracks": tracks}
	_dog_bones = seen.keys()


func _dog_rot(n: String, angle: float) -> void:
	if not _dog.has(n):
		return
	var d: Dictionary = _dog[n]
	skel.set_bone_pose_rotation(d["i"], (d["rot"] as Quaternion) * Quaternion(d["axis"], angle))


func _animate_dog(delta: float) -> void:
	if _dog_anims.has("run"):
		_dog_cycle(delta)
	else:
		_dog_swing(delta)
	# keep the rider on the shoulders as the body bobs
	if driver and _dog.has("Spine3"):
		var sh := buggy.transform * skel.get_bone_global_pose(_dog["Spine3"]["i"]).origin
		driver.position = sh + Vector3(0, 0.05, 0.05) - driver.basis * (_rider_pelvis * driver.scale.x)


## HL2's run, walk and idle, blended by speed (idle to a standstill, walk up to ~3 m/s, run from
## ~7 m/s). The walk keeps its feet on the ground; the run strides with the road up to DOG_RUN_HZ
## strides a second, then its feet slide. In the air the legs slow to a reach; backwards it runs
## backwards. A footfall at each half stride.
func _dog_cycle(delta: float) -> void:
	var sp := absf(kart.fwd_speed)
	var run: Dictionary = _dog_anims["run"]
	var walk: Dictionary = _dog_anims.get("walk", run)
	var w_run := smoothstep(3.0, 7.0, sp)
	var w_idle := 1.0 - smoothstep(0.2, 1.2, sp) if _dog_anims.has("idle") else 0.0
	var stride_run := maxf(float(run["move"]) * spec.scale, 0.5)
	var stride_walk := maxf(float(walk["move"]) * spec.scale, 0.3)
	var hz := lerpf(sp / stride_walk, minf(sp / stride_run, DOG_RUN_HZ), w_run)
	if not kart.grounded and kart.air_time > 0.15:
		hz *= 0.35
	var prev := _cycle
	_cycle = fposmod(_cycle + hz * delta * (-1.0 if kart.fwd_speed < -0.05 else 1.0), 1.0)
	for bi in _dog_bones:
		var r := skel.get_bone_rest(bi)
		var q: Quaternion = _dog_sample(walk, bi, r, true)
		var p: Vector3 = _dog_sample(walk, bi, r, false)
		if w_run > 0.0:
			q = q.slerp(_dog_sample(run, bi, r, true), w_run)
			p = p.lerp(_dog_sample(run, bi, r, false), w_run)
		if w_idle > 0.0:
			q = q.slerp(_dog_sample(_dog_anims["idle"], bi, r, true), w_idle)
			p = p.lerp(_dog_sample(_dog_anims["idle"], bi, r, false), w_idle)
		skel.set_bone_pose_rotation(bi, q)
		skel.set_bone_pose_position(bi, p)
	if sp > 1.0 and kart.grounded and kart.audio and floor(prev * 2.0) != floor(_cycle * 2.0):
		kart.audio.footstep()


## Bone `bi`'s rotation (or position) in animation `a` at the current cycle, between its two
## nearest frames; its rest `r` where the animation leaves it alone. A looping animation's last
## frame is its first again.
func _dog_sample(a: Dictionary, bi: int, r: Transform3D, rot: bool) -> Variant:
	var tr = a["tracks"].get(bi)
	if tr == null:
		return r.basis.get_rotation_quaternion() if rot else r.origin
	var n: int = a["frames"]
	if n <= 1:
		return tr[0][0] if rot else tr[1][0]
	var f := _cycle * float(n - 1)
	var i := mini(int(f), n - 2)
	var t := f - float(i)
	if rot:
		return (tr[0][i] as Quaternion).slerp(tr[0][i + 1], t)
	return (tr[1][i] as Vector3).lerp(tr[1][i + 1], t)


## Swinging legs, for content built before Dog's animations were extracted.
func _dog_swing(delta: float) -> void:
	var sp := absf(kart.fwd_speed)
	var a := clampf(sp / 14.0, 0.0, 1.0)
	var prev := _gait
	_gait += clampf(kart.fwd_speed / 3.2, -DOG_RUN_HZ, DOG_RUN_HZ) * delta * TAU
	var s := sin(_gait)
	var c := cos(_gait)
	_dog_rot("Leg1_L", -s * 0.7 * a)
	_dog_rot("Leg1_R", s * 0.7 * a)
	_dog_rot("Leg2_L", maxf(0.0, c) * 1.0 * a)
	_dog_rot("Leg2_R", maxf(0.0, -c) * 1.0 * a)
	_dog_rot("Arm1_L", s * 0.55 * a)
	_dog_rot("Arm1_R", -s * 0.55 * a)
	_dog_rot("Arm2_L", -0.5 - 0.3 * a)
	_dog_rot("Arm2_R", -0.5 - 0.3 * a)
	_dog_rot("Spine1", 0.32 * a)
	if _dog.has("Pelvis"):
		var d: Dictionary = _dog["Pelvis"]
		skel.set_bone_pose_position(d["i"], (d["pos"] as Vector3) + Vector3(0, -absf(s) * 0.12 * a, 0) / maxf(spec.scale, 0.01))
	# footfalls
	if a > 0.1 and floor(prev / PI) != floor(_gait / PI) and kart.grounded and kart.audio:
		kart.audio.footstep()


# ---------------------------------------------------------------- driver
func _setup_driver() -> void:
	var key: String = kart.char_data.get("model", "alyx")
	driver = Game.spawn_model(key, "drv%d" % kart.racer_index)
	add_child(driver)
	driver_skel = _find_skeleton(driver)
	if driver_skel == null:
		return
	driver.rotation.y = PI
	driver.scale = Vector3.ONE * 1.08
	if spec.def.get("rig", "") == "dog":
		BipedPose.straddle(driver_skel)
		var pb := BipedPose.bone(driver_skel, "ValveBiped.Bip01_Pelvis")
		if pb < 0:
			pb = BipedPose.bone(driver_skel, "ValveBiped.hips")
		_rider_pelvis = driver_skel.get_bone_global_pose(pb).origin if pb >= 0 else Vector3(0, 0.95, 0)
		if skel and _dog.has("Spine3"):
			var sh := buggy.transform * skel.get_bone_global_pose(_dog["Spine3"]["i"]).origin
			driver.position = sh + Vector3(0, 0.05, 0.05) - driver.basis * (_rider_pelvis * driver.scale.x)
		return
	BipedPose.seated(driver_skel)
	var meta: Dictionary = Game.load_json("res://assets/models/%s.json" % key)
	var eyes_rest := Vector3(0, 1.6, 0.08)
	if meta.has("attachments") and meta["attachments"].has("eyes"):
		var o: Array = meta["attachments"]["eyes"]["origin"]
		eyes_rest = Vector3(o[0], o[1], o[2])
	_head_bone = BipedPose.bone(driver_skel, "ValveBiped.Bip01_Head1")
	if _head_bone < 0:
		_head_bone = BipedPose.bone(driver_skel, "ValveBiped.head")
	var eyes_posed := eyes_rest
	if _head_bone >= 0:
		var hr := driver_skel.get_bone_global_rest(_head_bone)
		var hp := driver_skel.get_bone_global_pose(_head_bone)
		eyes_posed = hp * (hr.affine_inverse() * eyes_rest)
	driver.position = spec.eye - driver.basis * (eyes_posed * 1.08)
	# tall drivers: lift them until both feet rest on the floor (about 0.97 m below the eyes)
	var floor_y := spec.eye.y - 0.97
	var lowest := INF
	for f in ["ValveBiped.Bip01_L_Foot", "ValveBiped.Bip01_R_Foot", "ValveBiped.Bip01_L_Toe0", "ValveBiped.Bip01_R_Toe0"]:
		var fi := BipedPose.bone(driver_skel, f)
		if fi >= 0:
			lowest = minf(lowest, (driver.transform * driver_skel.get_bone_global_pose(fi).origin).y)
	if lowest < floor_y:
		driver.position.y += minf(floor_y - lowest, 0.3)


# ---------------------------------------------------------------- effects
func _sprite_mat(path: String, color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = SourceMaterials.tex(path)
	m.albedo_color = color
	m.no_depth_test = false
	m.disable_receive_shadows = true
	return m


func _setup_effects() -> void:
	for side in [-1.0, 1.0]:
		var p := CPUParticles3D.new()
		p.amount = 40
		p.lifetime = 0.35
		p.emitting = false
		p.local_coords = false
		var q := QuadMesh.new()
		q.size = Vector2(0.18, 0.18)
		q.material = _sprite_mat("materials/effects/blueflare1.png", Color(0.5, 0.7, 1.0))
		p.mesh = q
		p.direction = Vector3(0, 1, 1)
		p.spread = 35.0
		p.initial_velocity_min = 3.0
		p.initial_velocity_max = 7.0
		p.gravity = Vector3(0, -15, 0)
		p.scale_amount_min = 0.6
		p.scale_amount_max = 1.4
		var rear: Vector3 = spec.wheels[2 if side < 0 else 3]["pos"]
		p.position = Vector3(rear.x, 0.08, rear.z)
		add_child(p)
		_sparks.append(p)
		var d := CPUParticles3D.new()
		d.amount = 24
		d.lifetime = 1.1
		d.emitting = false
		d.local_coords = false
		var dq := QuadMesh.new()
		dq.size = Vector2(1.4, 1.4)
		var dm := StandardMaterial3D.new()
		dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		dm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		dm.vertex_color_use_as_albedo = true
		dm.albedo_texture = SourceMaterials.tex("materials/particle/particle_smokegrenade.png")
		dm.albedo_color = Color(0.55, 0.47, 0.36, 0.5)
		dq.material = dm
		d.mesh = dq
		d.direction = Vector3(0, 1, 0.5)
		d.spread = 40.0
		d.initial_velocity_min = 0.5
		d.initial_velocity_max = 2.0
		d.gravity = Vector3(0, 0.5, 0)
		d.scale_amount_min = 0.7
		d.scale_amount_max = 1.8
		var grad := Gradient.new()
		grad.set_color(0, Color(1, 1, 1, 0.6))
		grad.set_color(1, Color(1, 1, 1, 0.0))
		d.color_ramp = grad
		d.position = Vector3(rear.x, 0.2, rear.z + 0.2)
		add_child(d)
		_dust.append(d)
	_flame = CPUParticles3D.new()
	_flame.amount = 30
	_flame.lifetime = 0.22
	_flame.emitting = false
	var fq := QuadMesh.new()
	fq.size = Vector2(0.7, 0.7)
	fq.material = _sprite_mat("materials/effects/fire_cloud1.png", Color(1.0, 0.75, 0.45))
	_flame.mesh = fq
	_flame.direction = Vector3(0, 0.15, 1)
	_flame.spread = 8.0
	_flame.initial_velocity_min = 5.0
	_flame.initial_velocity_max = 8.0
	_flame.gravity = Vector3.ZERO
	_flame.scale_amount_min = 0.6
	_flame.scale_amount_max = 1.3
	var fg := Gradient.new()
	fg.set_color(0, Color(1, 1, 1, 1))
	fg.set_color(1, Color(1, 0.4, 0.1, 0))
	_flame.color_ramp = fg
	_flame.position = Vector3(0, clampf(spec.height * 0.35, 0.6, 1.4), spec.rear_end_z())
	add_child(_flame)
	_flame_light = OmniLight3D.new()
	_flame_light.light_color = Color(1.0, 0.6, 0.25)
	_flame_light.omni_range = 6.0
	_flame_light.light_energy = 0.0
	_flame_light.position = Vector3(0, 1.0, spec.rear_end_z() + 0.3)
	add_child(_flame_light)
	# streaks of air past the kart while it charges its slipstream: soft lines of light along its
	# length, born in front of it and gone behind it a quarter of a second later
	_wind = CPUParticles3D.new()
	_wind.amount = 22
	_wind.lifetime = 0.26
	_wind.emitting = false
	_wind.local_coords = true
	_wind.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_wind_mat = StandardMaterial3D.new()
	_wind_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_wind_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_wind_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_wind_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_wind_mat.vertex_color_use_as_albedo = true
	_wind_mat.albedo_texture = _streak_texture()
	_wind_mat.albedo_color = Color(0.85, 0.95, 1.0, 0.5)
	_wind_mat.disable_receive_shadows = true
	_wind.mesh = _streak_mesh(0.11, 3.0, _wind_mat)
	_wind.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_wind.emission_box_extents = Vector3(spec.box_size.x * 0.5 + 0.9, 0.85, 0.6)
	_wind.position = Vector3(0, 1.25, -spec.box_size.z * 0.5 - 2.5)
	_wind.direction = Vector3(0, 0, 1)
	_wind.spread = 0.0
	_wind.initial_velocity_min = 30.0
	_wind.initial_velocity_max = 42.0
	_wind.gravity = Vector3.ZERO
	var wg := Gradient.new()
	wg.set_color(0, Color(1, 1, 1, 0))
	wg.set_color(1, Color(1, 1, 1, 0))
	wg.add_point(0.3, Color(1, 1, 1, 1))
	_wind.color_ramp = wg
	add_child(_wind)
	_star_glow = OmniLight3D.new()
	_star_glow.light_color = Color(1.0, 0.85, 0.3)
	_star_glow.omni_range = 7.0
	_star_glow.light_energy = 0.0
	_star_glow.position = Vector3(0, 1.4, 0)
	add_child(_star_glow)


## A streak's light: bright along its middle, fading out to its ends and its edges.
static func _streak_texture() -> GradientTexture2D:
	if _streak_tex == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		_streak_tex = GradientTexture2D.new()
		_streak_tex.gradient = g
		_streak_tex.fill = GradientTexture2D.FILL_RADIAL
		_streak_tex.fill_from = Vector2(0.5, 0.5)
		_streak_tex.fill_to = Vector2(1.0, 0.5)
		_streak_tex.width = 64
		_streak_tex.height = 16
	return _streak_tex


## A streak `length` metres long along Z and `width` across: two crossed strips (one lying flat,
## one on edge), so it shows from above, from the side and from anywhere between.
static func _streak_mesh(width: float, length: float, mat: Material) -> ArrayMesh:
	var w := width * 0.5
	var l := length * 0.5
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	for across: Vector3 in [Vector3.RIGHT, Vector3.UP]:
		var base := verts.size()
		for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
			verts.append(across * lerpf(-w, w, c.y) + Vector3.BACK * lerpf(-l, l, c.x))
			uvs.append(c)
		idx.append_array(PackedInt32Array([base, base + 1, base + 2, base, base + 2, base + 3]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	m.surface_set_material(0, mat)
	return m


func spin() -> void:
	_spin_anim = TAU * 2.0


## How a trick of `kind` (Kart.Trick) has turned the vehicle `a` of the way round (0..1): a flip
## goes nose up and over, a roll and a spin to their side.
static func trick_basis(kind: int, a: float) -> Basis:
	var t := clampf(a, 0.0, 1.0)
	var angle := TAU * t * t * (3.0 - 2.0 * t)
	match kind:
		Kart.Trick.FLIP:
			return Basis(Vector3.RIGHT, angle)
		Kart.Trick.ROLL_LEFT:
			return Basis(Vector3.BACK, angle)
		Kart.Trick.ROLL_RIGHT:
			return Basis(Vector3.BACK, -angle)
		Kart.Trick.SPIN_LEFT:
			return Basis(Vector3.UP, angle)
		Kart.Trick.SPIN_RIGHT:
			return Basis(Vector3.UP, -angle)
	return Basis.IDENTITY


## Fished out of a liquid: darker, glossy, slime glows a little; dries off over 6 s.
func wet(kind: int) -> void:
	_wet = 1.0
	_wet_col = Color(0.5, 1.0, 0.3) if kind == Effects.SLIME else Color(0.62, 0.72, 0.78)
	_wet_glow = 0.35 if kind == Effects.SLIME else 0.0


func _process(delta: float) -> void:
	if kart == null:
		return
	# ---- body motion: drift slide angle, spin-out, lean
	var target_yaw := 0.0
	if kart.drifting:
		target_yaw = -kart.drift_dir * 0.38
	_yaw_offset = lerpf(_yaw_offset, target_yaw, minf(1.0, delta * 8.0))
	if _spin_anim > 0.0:
		var d := delta * 11.0
		_spin_anim = maxf(0.0, _spin_anim - d)
	var lean_target := -kart.in_steer * clampf(absf(kart.fwd_speed) / 25.0, 0.0, 1.0) * 0.07
	if kart.drifting:
		lean_target = kart.drift_dir * 0.08
	_lean = lerpf(_lean, lean_target, minf(1.0, delta * 6.0))
	var body := Basis.from_euler(Vector3(-0.03 if kart.boost_time > 0.0 else 0.0, _yaw_offset + _spin_anim, _lean))
	# a trick (Kart.Trick): once round about the middle of the vehicle, easing in and out; where
	# the kart landed in the middle of one it comes the rest of the way round at once
	if kart.trick != Kart.Trick.NONE:
		_trick_kind = kart.trick
		_trick_a = clampf(kart.trick_t / Kart.TRICK_TIME, 0.0, 1.0)
	elif _trick_a > 0.0:
		_trick_a += delta * 5.0
		if _trick_a >= 1.0:
			_trick_a = 0.0
			_trick_kind = 0
	var off := Vector3.ZERO
	if _trick_a > 0.0:
		var turn := trick_basis(_trick_kind, _trick_a)
		var pivot := Vector3(0, clampf(spec.height * 0.45, 0.5, 1.1), 0)
		body = turn * body
		off = pivot - turn * pivot
	# (its place is not this script's alone: a rescuer's crane or the vortigaunts lift it by it)
	basis = body
	position += off - _trick_off
	_trick_off = off

	# ---- wheels
	_spin += kart.fwd_speed * delta / 0.5
	var steer := kart.in_steer if kart.state == Kart.State.NORMAL else 0.0
	if kart.drifting:
		steer = kart.drift_dir * 0.3 - steer * 0.4
	kart.steer_visual = lerpf(kart.steer_visual, steer, minf(1.0, delta * 10.0))
	if skel:
		for ch in _wheel_chains:
			var w: int = ch["wheel"]
			# wheel centre sits on the ray hit: offset from the modelled rest height
			var susp: float = clampf(float(kart.wheel_compress[w]) - Kart.TRAVEL * 0.5, -0.3, 0.25) / spec.scale
			var delta_t := Transform3D(Basis(), Vector3(0, susp, 0))
			var bones: Array = ch["bones"]
			var kinds: Array = ch["kinds"]
			for j in bones.size():
				var bi: int = bones[j]
				var rest := skel.get_bone_global_rest(bi)
				var p := rest.origin
				var rb := Basis()
				match kinds[j]:
					"turn":
						rb = Basis(Vector3.UP, -kart.steer_visual * MAX_STEER)
					"spin":
						rb = Basis(Vector3.RIGHT, _spin)
				delta_t = delta_t * Transform3D(rb, p - rb * p)
				skel.set_bone_global_pose(bi, delta_t * rest)
		if _steer_bone >= 0:
			var rest2 := skel.get_bone_global_rest(_steer_bone)
			var rb2 := Basis(_steer_axis, kart.steer_visual * 2.2)
			skel.set_bone_global_pose(_steer_bone, Transform3D(rb2, rest2.origin - rb2 * rest2.origin) * rest2)
	for pw in _prop_wheels:
		var wi: int = pw["wheel"]
		var susp2 := 0.0
		if wi >= 0:
			susp2 = clampf(float(kart.wheel_compress[wi]) - Kart.TRAVEL * 0.5, -0.3, 0.25)
		(pw["steer"] as Node3D).position.y = float(pw["base_y"]) + susp2
		if wi == 0 or wi == 1:
			(pw["steer"] as Node3D).rotation.y = -kart.steer_visual * MAX_STEER
		(pw["spin"] as Node3D).rotation.x = -_spin
	if spec.def.get("rig", "") == "dog":
		_animate_dog(delta)

	# ---- effects
	var lvl := kart.drift_level if kart.drifting else -1
	for p in _sparks:
		p.emitting = kart.drifting and kart.grounded and lvl >= 0
		if p.emitting:
			var col := Color(1, 1, 1) if lvl == 0 else (Color(0.4, 0.65, 1.0) if lvl == 1 else Color(1.0, 0.55, 0.15))
			(p.mesh as QuadMesh).material.albedo_color = col
			p.amount = 12 if lvl == 0 else 40
	for d in _dust:
		d.emitting = kart.offroad and kart.grounded and absf(kart.fwd_speed) > 6.0
	var draft := kart.draft
	_wind.emitting = draft > 0.1 and kart.state == Kart.State.NORMAL
	if _wind.emitting:
		_wind_mat.albedo_color.a = 0.3 + 0.7 * draft
	var boosting := kart.boost_time > 0.0
	_flame.emitting = boosting and not _thrusters
	_flame_light.light_energy = lerpf(_flame_light.light_energy, 2.5 if boosting and not _thrusters else 0.0, minf(1.0, delta * 10.0))
	var star := kart.star_time > 0.0
	_star_glow.light_energy = (1.5 + sin(Time.get_ticks_msec() * 0.03) * 0.8) if star else 0.0
	var flash := 0.0
	if star:
		flash = 0.25 + 0.25 * sin(Time.get_ticks_msec() * 0.025)
	elif kart.state == Kart.State.SPIN or kart.state == Kart.State.TUMBLE:
		flash = 0.3 if int(Time.get_ticks_msec() / 80) % 2 == 0 else 0.0
	elif kart.guard_time > 0.0:
		# a battle's guard after a hit or on appearing: a slower shimmer while nothing can hit it
		flash = 0.16 if int(Time.get_ticks_msec() / 140) % 2 == 0 else 0.0
	var soak := _wet > 0.0
	if soak:
		_wet = maxf(0.0, _wet - delta / 6.0)
	for m in _materials:
		m.set_shader_parameter("flash", flash)
		if soak:
			m.set_shader_parameter("wet", Color(_wet_col.r, _wet_col.g, _wet_col.b, _wet * 0.7))
			m.set_shader_parameter("wet_glow", _wet_glow * _wet)
	visible = _shown() and not replay_hide


## Gone for a moment in the flash of the scanner's photo (Kart.photo_time) as it is taken back
## to the road (that also hides a proxy until its new place arrives from its owner).
func _shown() -> bool:
	if kart.state != Kart.State.RESPAWN:
		return true
	var t := kart.state_time - kart.photo_time()
	return t < 0.0 or t > 0.25
