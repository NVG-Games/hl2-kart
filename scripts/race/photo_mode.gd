class_name PhotoMode
extends Node
## PHOTO MODE, from the pause menu of an offline race: the race stands still (it stays paused)
## and a free camera flies round it. The keyboard and mouse or a pad move it, turn it, tilt it and
## zoom; a filter, a soft background (the focus on the racer in the middle of the picture) and a
## jump to a three-quarter view of each racer in turn help with the picture; a press saves what
## the camera sees, without any of the game's panels, as a PNG in the Pictures folder
## (folder()). Back, Esc or the pause key return to the pause menu with everything as it was.
## In a split-screen race the picture fills the window, over the players' views.

signal closed

const SPEED := 9.0  # metres a second
const FAST := 3.5  # times that with Shift held (a pad: the left stick pressed in)
const LOOK := 0.0022  # radians a pixel of mouse travel at the widest angle
const STICK_LOOK := 2.2  # radians a second with the right stick full over
const DEADZONE := 0.2
const FOV_MIN := 14.0
const FOV_MAX := 100.0
const ZOOM_STEP := 1.1  # one notch of the wheel
const ZOOM_RATE := 0.9  # e-folds a second with the D-pad held
const ROLL_MAX := 1.2
const ROLL_RATE := 0.9
const REACH := 180.0  # metres from where it started, at most
const TOAST := 4.0
const FILTERS: Array[String] = ["NONE", "VIVID", "NOIR", "SEPIA", "COLD", "WARM"]
const FOCUS: Array[String] = ["OFF", "SOFT", "STRONG"]
const SHUTTER := "res://assets/sound/npc/scanner/scanner_photo1.wav"

var race: Node
var hud: Hud
var cam: Camera3D
var yaw := 0.0
var pitch := 0.0
var roll := 0.0
var filter := 0
var focus := 0
var racer := -1  # the kart the last NEXT RACER went to (-1: none yet)
var hidden := false  # the hints are out of the picture (H)
var saved: Array[String] = []  # the pictures taken, as paths
var last_error := ""
var _home := Vector3.ZERO
var _was_cam: Camera3D
var _mouse_was := Input.MOUSE_MODE_VISIBLE
var _ui: CanvasLayer
var _hints: VBoxContainer
var _status: Label
var _toast: Label
var _toast_t := 0.0
var _flash: ColorRect
var _busy := false
var _open := false
var _env: Environment
var _attr: CameraAttributesPractical
var _views_were: Array = []
var _style := ""


func _init() -> void:
	name = "PhotoMode"
	process_mode = Node.PROCESS_MODE_ALWAYS


## Where the pictures go: "HL2 Kart" in the user's Pictures folder; the game's own folder when
## there is no such folder to write to. Test scenes (res://tests/...) keep theirs apart.
static func folder() -> String:
	for a in OS.get_cmdline_args():
		if a.begins_with("res://tests/"):
			return ProjectSettings.globalize_path("user://photos_test")
	var pics := OS.get_system_dir(OS.SYSTEM_DIR_PICTURES)
	if pics != "" and DirAccess.dir_exists_absolute(pics):
		return pics.path_join("HL2 Kart")
	return ProjectSettings.globalize_path("user://photos")


## A file name for a picture taken now: hl2kart_2026-12-14_18-03-59.png, with _2, _3... after it
## when that second already has one.
static func file_name(dir: String) -> String:
	var d := Time.get_datetime_dict_from_system()
	var stem := "hl2kart_%04d-%02d-%02d_%02d-%02d-%02d" % [d["year"], d["month"], d["day"], d["hour"], d["minute"], d["second"]]
	var name_ := stem + ".png"
	var n := 2
	while FileAccess.file_exists(dir.path_join(name_)):
		name_ = "%s_%d.png" % [stem, n]
		n += 1
	return name_


## Opens it over race `r`, whose Hud `h` (the one with the pause menu) hides until it closes.
func start(r: Node, h: Hud) -> void:
	race = r
	hud = h
	_open = true
	var from: Camera3D = race.camera
	_was_cam = get_viewport().get_camera_3d()
	cam = Camera3D.new()
	cam.near = 0.08
	cam.far = 9000.0
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	# (never a split-screen view's own layer: what only one player sees stays out of the picture)
	cam.cull_mask = RaceCamera.ALL_LAYERS & ~RaceCamera.PRIVATE_MASK
	add_child(cam)
	if from and is_instance_valid(from):
		cam.global_transform = from.global_transform
		cam.fov = clampf(from.fov / maxf(from.fov_scale, 0.01), FOV_MIN, FOV_MAX)
	else:
		cam.fov = RaceCamera.FOV
	var e := cam.global_basis.get_euler()
	pitch = e.x
	yaw = e.y
	roll = 0.0
	_home = cam.global_position
	# a split-screen race: its views stop drawing and the picture takes the whole window
	if race.split:
		for v: SplitView in race.views:
			_views_were.append([v, v.sub.render_target_update_mode])
			v.sub.render_target_update_mode = SubViewport.UPDATE_DISABLED
		race._split_layer.visible = false
	hud.root.visible = false
	cam.make_current()
	_mouse_was = Input.mouse_mode
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_build_ui()
	_apply_look()
	InputPrompts.prompts_changed.connect(_fill_hints)
	InputPrompts.style_changed.connect(_on_style)


func _on_style(_s: String) -> void:
	_fill_hints()


func _build_ui() -> void:
	_ui = CanvasLayer.new()
	_ui.layer = 7
	add_child(_ui)
	var root := Control.new()
	root.theme = UiKit.theme()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(root)
	var head := VBoxContainer.new()
	head.position = Vector2(34, 26)
	head.add_theme_constant_override("separation", 2)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(head)
	var title := UiKit.label("PHOTO MODE", 30, Color.WHITE, true)
	_outline(title)
	head.add_child(title)
	_status = UiKit.label("", 16, Hl2Style.BRIGHT, true)
	_outline(_status)
	head.add_child(_status)
	# the keys, in two rows along the foot of the screen
	_hints = VBoxContainer.new()
	_hints.anchor_left = 0.0
	_hints.anchor_right = 1.0
	_hints.anchor_top = 1.0
	_hints.anchor_bottom = 1.0
	_hints.offset_top = -92
	_hints.offset_bottom = -18
	_hints.alignment = BoxContainer.ALIGNMENT_END
	_hints.add_theme_constant_override("separation", 8)
	_hints.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_hints)
	_toast = UiKit.label("", 18, Color.WHITE, true)
	_outline(_toast)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.anchor_left = 0.0
	_toast.anchor_right = 1.0
	_toast.anchor_top = 1.0
	_toast.anchor_bottom = 1.0
	_toast.offset_top = -138
	_toast.offset_bottom = -106
	_toast.visible = false
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_toast)
	_flash = ColorRect.new()
	_flash.color = Color(1, 1, 1, 0)
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_flash)
	_fill_hints()
	_set_status()


static func _outline(l: Label) -> void:
	l.add_theme_constant_override("outline_size", 6)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))


static func _key(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	return e


static func _button(index: JoyButton) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.button_index = index
	return e


static func _axis(axis: JoyAxis, value: float) -> InputEventJoypadMotion:
	var e := InputEventJoypadMotion.new()
	e.axis = axis
	e.axis_value = value
	return e


static func _mouse(index: MouseButton) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = index
	return e


## The hints for the device in use: what each key or button does, in two rows.
func _fill_hints() -> void:
	if _hints == null:
		return
	for c in _hints.get_children():
		c.free()
	var pad := InputPrompts.using_pad()
	_style = InputPrompts.pad_style() if pad else InputPrompts.KEYBOARD
	var rows: Array
	if pad:
		rows = [
			[[["stick:l"], "MOVE"], [["stick:r"], "LOOK"], [[_axis(JOY_AXIS_TRIGGER_LEFT, 1.0), _axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)], "DOWN / UP"],
				[[_button(JOY_BUTTON_LEFT_SHOULDER), _button(JOY_BUTTON_RIGHT_SHOULDER)], "TILT"],
				[[_button(JOY_BUTTON_DPAD_UP), _button(JOY_BUTTON_DPAD_DOWN)], "ZOOM"]],
			[[[_button(JOY_BUTTON_X)], "FILTER"], [[_button(JOY_BUTTON_Y)], "FOCUS"], [[_button(JOY_BUTTON_DPAD_RIGHT)], "NEXT RACER"],
				[[_button(JOY_BUTTON_BACK)], "HIDE THIS"], [[_button(JOY_BUTTON_A)], "TAKE PHOTO"], [[_button(JOY_BUTTON_B)], "BACK"]],
		]
	else:
		rows = [
			[[[_key(KEY_W), _key(KEY_A), _key(KEY_S), _key(KEY_D)], "MOVE"], [["MOUSE"], "LOOK"], [[_key(KEY_Q), _key(KEY_E)], "DOWN / UP"],
				[[_key(KEY_Z), _key(KEY_C)], "TILT"], [[_mouse(MOUSE_BUTTON_MIDDLE)], "ZOOM"], [[_key(KEY_SHIFT)], "FASTER"]],
			[[[_key(KEY_F)], "FILTER"], [[_key(KEY_G)], "FOCUS"], [[_key(KEY_T)], "NEXT RACER"], [[_key(KEY_R)], "RESET"],
				[[_key(KEY_H)], "HIDE THIS"], [[_key(KEY_ENTER)], "TAKE PHOTO"], [[_key(KEY_O)], "OPEN FOLDER"], [[_key(KEY_ESCAPE)], "BACK"]],
		]
	for row in rows:
		var h := HBoxContainer.new()
		h.alignment = BoxContainer.ALIGNMENT_CENTER
		h.add_theme_constant_override("separation", 22)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for entry in row:
			var g := HBoxContainer.new()
			g.add_theme_constant_override("separation", 5)
			g.mouse_filter = Control.MOUSE_FILTER_IGNORE
			for what in entry[0]:
				g.add_child(_glyph(what))
			var l := UiKit.label(str(entry[1]), 15, Color(1, 1, 1, 0.9), true)
			_outline(l)
			g.add_child(l)
			h.add_child(g)
		_hints.add_child(h)
	_hints.visible = not hidden


## A key's or a button's picture; "stick:l" / "stick:r" a stick's; any other text a keycap with it.
func _glyph(what) -> Control:
	const PX := 26.0
	if what is InputEvent:
		return PlayerKeys.glyph(what, PX, _style)
	var tex: Texture2D = null
	if str(what).begins_with("stick:"):
		var left := str(what) == "stick:l"
		tex = InputPrompts.icon(InputPrompts.pair_stem("a0-" if left else "a2-", "a0+" if left else "a2+", _style), PX)
	if tex == null:
		tex = KeycapTexture.of("LS" if str(what) == "stick:l" else ("RS" if str(what) == "stick:r" else str(what)), PX)
	var r := TextureRect.new()
	r.texture = tex
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = Vector2(maxf(PX, PX * tex.get_width() / maxf(tex.get_height(), 1.0)), PX)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


func _set_status() -> void:
	if _status:
		_status.text = "FILTER  %s      FOCUS  %s      LENS  %d°" % [FILTERS[filter], FOCUS[focus], roundi(cam.fov)]


func _say(text: String) -> void:
	_toast.text = text
	_toast.visible = true
	_toast.modulate.a = 1.0
	_toast_t = TOAST


func _apply_look() -> void:
	cam.rotation = Vector3(pitch, yaw, roll)


# ---------------------------------------------------------------- the camera
func _process(delta: float) -> void:
	if not _open:
		return
	var move := Vector3.ZERO  # x: to the right, y: up, z: forwards
	var turn := Vector2.ZERO
	var tilt := 0.0
	var zoom := 0.0
	var fast := Input.is_physical_key_pressed(KEY_SHIFT)
	if Input.is_physical_key_pressed(KEY_W):
		move.z += 1.0
	if Input.is_physical_key_pressed(KEY_S):
		move.z -= 1.0
	if Input.is_physical_key_pressed(KEY_D):
		move.x += 1.0
	if Input.is_physical_key_pressed(KEY_A):
		move.x -= 1.0
	if Input.is_physical_key_pressed(KEY_E):
		move.y += 1.0
	if Input.is_physical_key_pressed(KEY_Q):
		move.y -= 1.0
	if Input.is_physical_key_pressed(KEY_Z):
		tilt += 1.0
	if Input.is_physical_key_pressed(KEY_C):
		tilt -= 1.0
	var dev := InputPrompts.active_pad()
	if dev >= 0 and InputPrompts.using_pad():
		move.x += _stick(dev, JOY_AXIS_LEFT_X)
		move.z -= _stick(dev, JOY_AXIS_LEFT_Y)
		move.y += maxf(Input.get_joy_axis(dev, JOY_AXIS_TRIGGER_RIGHT), 0.0) - maxf(Input.get_joy_axis(dev, JOY_AXIS_TRIGGER_LEFT), 0.0)
		turn = Vector2(_stick(dev, JOY_AXIS_RIGHT_X), _stick(dev, JOY_AXIS_RIGHT_Y))
		if Input.is_joy_button_pressed(dev, JOY_BUTTON_LEFT_SHOULDER):
			tilt += 1.0
		if Input.is_joy_button_pressed(dev, JOY_BUTTON_RIGHT_SHOULDER):
			tilt -= 1.0
		if Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_UP):
			zoom += 1.0
		if Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_DOWN):
			zoom -= 1.0
		fast = fast or Input.is_joy_button_pressed(dev, JOY_BUTTON_LEFT_STICK)
	if turn != Vector2.ZERO:
		look(turn * STICK_LOOK * delta * cam.fov / RaceCamera.FOV)
	if tilt != 0.0:
		roll = clampf(roll + tilt * ROLL_RATE * delta, -ROLL_MAX, ROLL_MAX)
		_apply_look()
	if zoom != 0.0:
		set_fov(cam.fov * exp(-zoom * ZOOM_RATE * delta))
	if move != Vector3.ZERO:
		fly(move.limit_length(1.0) * SPEED * (FAST if fast else 1.0) * delta)
	_focus()
	if _toast_t > 0.0:
		_toast_t -= delta
		_toast.modulate.a = clampf(_toast_t, 0.0, 1.0)
		_toast.visible = _toast_t > 0.0
	_flash.color.a = maxf(_flash.color.a - delta * 4.0, 0.0)


static func _stick(dev: int, axis: JoyAxis) -> float:
	var v := Input.get_joy_axis(dev, axis)
	return 0.0 if absf(v) < DEADZONE else (v - signf(v) * DEADZONE) / (1.0 - DEADZONE)


## Turns the camera by `by` radians (x: to the right, y: down).
func look(by: Vector2) -> void:
	yaw = wrapf(yaw - by.x, -PI, PI)
	pitch = clampf(pitch - by.y, -1.5, 1.5)
	_apply_look()


## Moves the camera `by` metres in its own frame (x: to its right, y: straight up, z: the way it
## looks), never further than REACH from where it started.
func fly(by: Vector3) -> void:
	var b := cam.global_basis
	var p := cam.global_position + b.x * by.x + Vector3.UP * by.y - b.z * by.z
	var off := p - _home
	cam.global_position = _home + off.limit_length(REACH)


func set_fov(deg: float) -> void:
	cam.fov = clampf(deg, FOV_MIN, FOV_MAX)
	_set_status()


## The next filter over the picture (FILTERS): the race's own lighting with its colours pushed,
## drained or tinted.
func next_filter() -> void:
	filter = (filter + 1) % FILTERS.size()
	if filter == 0 or race.track == null or race.track.env == null:
		cam.environment = null
		_env = null
	else:
		_env = (race.track.env as Environment).duplicate() as Environment
		_env.adjustment_enabled = true
		_env.adjustment_brightness = 1.0
		_env.adjustment_contrast = 1.0
		_env.adjustment_saturation = 1.0
		_env.adjustment_color_correction = null
		match FILTERS[filter]:
			"VIVID":
				_env.adjustment_saturation = 1.4
				_env.adjustment_contrast = 1.12
			"NOIR":
				_env.adjustment_saturation = 0.0
				_env.adjustment_contrast = 1.25
			"SEPIA":
				_env.adjustment_saturation = 0.0
				_env.adjustment_contrast = 1.1
				_env.adjustment_color_correction = _ramp(Color(0.1, 0.05, 0.02), Color(1.0, 0.9, 0.72))
			"COLD":
				_env.adjustment_saturation = 0.9
				_env.adjustment_color_correction = _ramp(Color(0.0, 0.02, 0.06), Color(0.86, 0.96, 1.0))
			"WARM":
				_env.adjustment_saturation = 1.1
				_env.adjustment_color_correction = _ramp(Color(0.05, 0.01, 0.0), Color(1.0, 0.93, 0.78))
		cam.environment = _env
	_set_status()


static func _ramp(dark: Color, light: Color) -> GradientTexture1D:
	var g := Gradient.new()
	g.set_color(0, dark)
	g.set_color(1, light)
	var t := GradientTexture1D.new()
	t.gradient = g
	t.width = 64
	return t


## The next focus (FOCUS): off, or the background (and, STRONG, what is close to the lens too)
## out of focus behind the racer nearest the middle of the picture.
func next_focus() -> void:
	focus = (focus + 1) % FOCUS.size()
	if focus == 0:
		cam.attributes = null
		_attr = null
	else:
		_attr = CameraAttributesPractical.new()
		_attr.dof_blur_far_enabled = true
		_attr.dof_blur_near_enabled = focus == 2
		_attr.dof_blur_amount = 0.07 if focus == 1 else 0.13
		cam.attributes = _attr
		_focus()
	_set_status()


## Keeps the focus on the racer nearest the middle of the picture (12 m off when there is none).
func _focus() -> void:
	if _attr == null:
		return
	var fwd := -cam.global_basis.z
	var dist := 12.0
	var best := 0.9  # (within about 25 degrees of the middle)
	for k: Kart in race.karts:
		if not is_instance_valid(k):
			continue
		var to := k.global_position + Vector3.UP * 0.8 - cam.global_position
		var d := to.length()
		if d < 0.5:
			continue
		var c := to.dot(fwd) / d
		if c > best:
			best = c
			dist = d
	_attr.dof_blur_far_distance = dist * 1.5 + 2.0
	_attr.dof_blur_far_transition = maxf(dist * 2.0, 6.0)
	_attr.dof_blur_near_distance = maxf(dist * 0.45, 0.4)
	_attr.dof_blur_near_transition = maxf(dist * 0.3, 0.3)


## To a three-quarter view of the next racer (`step` -1: the one before): in front of it and to
## its side, a little above, looking at it. The first press goes to the player's own kart.
func next_racer(step := 1) -> void:
	var karts: Array = race.karts
	if karts.is_empty():
		return
	if racer < 0:
		racer = maxi(karts.find(race.player), 0)
	else:
		racer = posmod(racer + step, karts.size())
	var k: Kart = karts[racer]
	var b := k.global_basis
	var at := k.global_position + b.y * 0.9
	cam.global_position = k.global_position - b.z * 5.4 + b.x * 3.0 + b.y * 1.9
	_home = cam.global_position
	cam.look_at(at, Vector3.UP)
	var e := cam.global_basis.get_euler()
	pitch = e.x
	yaw = e.y
	roll = 0.0
	_apply_look()
	set_fov(48.0)
	var who := str(k.char_data.get("name", k.character_id))
	_say(who.to_upper())


func reset() -> void:
	roll = 0.0
	_apply_look()
	set_fov(RaceCamera.FOV)


func toggle_hints() -> void:
	hidden = not hidden
	_hints.visible = not hidden
	_status.get_parent().visible = not hidden


# ---------------------------------------------------------------- the keys
func _input(event: InputEvent) -> void:
	if not _open:
		return
	if event is InputEventMouseMotion:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			look((event as InputEventMouseMotion).relative * LOOK * cam.fov / RaceCamera.FOV)
		get_viewport().set_input_as_handled()
		return
	# nothing here reaches the pause menu under it (its pause key would let the race go on)
	get_viewport().set_input_as_handled()
	if _busy or not event.is_pressed() or event.is_echo():
		return
	if event is InputEventMouseButton:
		match (event as InputEventMouseButton).button_index:
			MOUSE_BUTTON_LEFT:
				shoot()
			MOUSE_BUTTON_WHEEL_UP:
				set_fov(cam.fov / ZOOM_STEP)
			MOUSE_BUTTON_WHEEL_DOWN:
				set_fov(cam.fov * ZOOM_STEP)
		return
	if event is InputEventKey:
		match (event as InputEventKey).physical_keycode:
			KEY_ESCAPE, KEY_BACKSPACE, KEY_P:
				close()
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_F12:
				shoot()
			KEY_F:
				next_filter()
			KEY_G:
				next_focus()
			KEY_T:
				next_racer(-1 if (event as InputEventKey).shift_pressed else 1)
			KEY_R:
				reset()
			KEY_H:
				toggle_hints()
			KEY_O:
				open_folder()
		return
	if event is InputEventJoypadButton:
		match (event as InputEventJoypadButton).button_index:
			JOY_BUTTON_B, JOY_BUTTON_START:
				close()
			JOY_BUTTON_A:
				shoot()
			JOY_BUTTON_X:
				next_filter()
			JOY_BUTTON_Y:
				next_focus()
			JOY_BUTTON_DPAD_RIGHT:
				next_racer(1)
			JOY_BUTTON_DPAD_LEFT:
				next_racer(-1)
			JOY_BUTTON_BACK:
				toggle_hints()
			JOY_BUTTON_RIGHT_STICK:
				reset()


# ---------------------------------------------------------------- the picture
## Takes the picture: what the camera sees, with none of the game's panels or these hints, saved
## as a PNG in folder(). Returns its path ("" when it could not be taken or saved: last_error).
func shoot() -> String:
	if _busy or not _open:
		return ""
	_busy = true
	_ui.visible = false
	# (two frames on: the last one drawn has none of these hints in it)
	await get_tree().process_frame
	await get_tree().process_frame
	# (without a window nothing is drawn: there is no picture to take)
	var tex := get_viewport().get_texture() if DisplayServer.get_name() != "headless" else null
	var img: Image = tex.get_image() if tex else null
	_ui.visible = true
	_busy = false
	if not _open:
		return ""
	last_error = ""
	var path := ""
	if img == null or img.is_empty():
		last_error = "nothing was drawn to take a picture of"
	else:
		var dir := folder()
		DirAccess.make_dir_recursive_absolute(dir)
		path = dir.path_join(file_name(dir))
		var err := img.save_png(path)
		if err != OK:
			last_error = "could not write %s (error %d)" % [path, err]
			path = ""
	if path == "":
		_say("THE PHOTO WAS NOT SAVED:  " + last_error)
		Game.play_ui("res://assets/sound/buttons/button19.wav", -6.0)
		return ""
	saved.append(path)
	_flash.color.a = 0.85
	Game.play_ui(SHUTTER, -2.0)
	_say("SAVED  " + path.replace("/", "\\") if OS.get_name() == "Windows" else "SAVED  " + path)
	return path


## Shows the pictures' folder in the system's file manager.
func open_folder() -> void:
	var dir := folder()
	DirAccess.make_dir_recursive_absolute(dir)
	if DisplayServer.get_name() != "headless":
		OS.shell_show_in_file_manager(saved[-1] if not saved.is_empty() else dir)


## Back to the pause menu: the race's own camera, views and Hud as they were.
func close() -> void:
	if not _open:
		return
	_open = false
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = _mouse_was
	for e in _views_were:
		if is_instance_valid(e[0]):
			(e[0] as SplitView).sub.render_target_update_mode = e[1]
	_views_were.clear()
	if race and is_instance_valid(race):
		if race.split and race._split_layer:
			race._split_layer.visible = true
		if _was_cam and is_instance_valid(_was_cam):
			_was_cam.make_current()
	if hud and is_instance_valid(hud):
		hud.root.visible = true
	Game.play_ui("res://assets/sound/ui/buttonclickrelease.wav", -5.0)
	closed.emit()
	queue_free()


func _exit_tree() -> void:
	if _open and DisplayServer.get_name() != "headless":
		Input.mouse_mode = _mouse_was
