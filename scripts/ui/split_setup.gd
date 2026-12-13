class_name SplitSetup
extends Control
## SPLIT SCREEN (opened from NEW RACE): who plays on this PC. Two to four players, a column each.
## A player joins by pressing its own device: Space for the keyboard's W A S D side, Enter for its
## arrow side, the bottom face button on a gamepad; or by a click on the device's line. Each then
## picks a racer (left / right) and a vehicle (up / down) with that device and presses again when
## ready; back takes the READY back, or leaves (so player 1 can come back on another device; back
## from a device that is not playing leaves the screen). Everything is a button for the mouse too. When
## everyone who joined is ready (two or more) the race starts; START RACE starts it at once.
## Game.locals gets the players ([{dev, character, vehicle}]) and settings.split_players keeps
## each device's last picks. Two players choose how the screen is split.
## The menus' focus is not used here: four people cannot share one. Every key and pad button of a
## device goes to that device's player.

signal back
signal start

const SLOTS := LocalPlayers.MAX
const GLYPH := 22.0
const STICK_REARM := 0.35  # a stick must come back under this before it counts again

var players: Array = []  # [{dev, racer, vehicle, ready}] in player order
var start_button: Button
var back_button: Button
var layout_row: HBoxContainer
var _cols: HBoxContainer
var _hint: Label
var _stick := {}  # "<device>/<axis>" -> the side it is held to (-1, 0, 1)
var _going := false
var _layout_buttons: Array[Button] = []


func _ready() -> void:
	theme = UiKit.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_to_group(InputPrompts.SCREEN_GROUP)
	# (NEW RACE under it hides its own panels and keeps its shade: this one only deepens it)
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.3)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	var root := MarginContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		root.add_theme_constant_override("margin_" + side, 56)
	root.add_theme_constant_override("margin_top", 32)
	root.add_theme_constant_override("margin_bottom", 30)
	add_child(root)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	root.add_child(col)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 22)
	col.add_child(head)
	head.add_child(UiKit.label("SPLIT SCREEN", 34, Color.WHITE, true))
	var where := UiKit.label(_race_line(), 16, UiKit.TEXT_DIM)
	where.size_flags_vertical = Control.SIZE_SHRINK_END
	head.add_child(where)
	_hint = UiKit.label("", 17, UiKit.TEXT)
	col.add_child(_hint)
	_cols = HBoxContainer.new()
	_cols.add_theme_constant_override("separation", 16)
	_cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(_cols)
	col.add_child(_buttons_row())
	InputPrompts.pad_connected.connect(_on_pad.bind(true))
	InputPrompts.pad_disconnected.connect(_on_pad.bind(false))
	# whoever opened this screen is player 1, on the device they were using
	var first := LocalPlayers.KB1
	if InputPrompts.using_pad() and InputPrompts.active_pad() in Input.get_connected_joypads():
		first = LocalPlayers.pad_dev(InputPrompts.active_pad())
	_join(first, false)
	get_viewport().gui_release_focus()


## "HIGHWAY 17 · 3 LAPS": the race NEW RACE set up.
func _race_line() -> String:
	var t: Dictionary = Game.track(str(Game.settings.get("track", "")))
	var laps := int(Game.race_setting("laps"))
	return "%s · %d %s" % [str(t.get("short", t.get("name", ""))).to_upper(), laps, "LAP" if laps == 1 else "LAPS"]


# ---------------------------------------------------------------- players

func slot_of(dev: String) -> int:
	for i in players.size():
		if players[i]["dev"] == dev:
			return i
	return -1


## The devices nobody has taken: the keyboard's halves, then the pads plugged in (one pad the
## system shows twice counts once).
func free_devices() -> Array[String]:
	var out: Array[String] = []
	for d in LocalPlayers.available():
		if slot_of(d) >= 0:
			continue
		if LocalPlayers.is_pad(d):
			var twin := InputPrompts.twin_of(LocalPlayers.pad_id(d))
			if twin >= 0 and slot_of(LocalPlayers.pad_dev(twin)) >= 0:
				continue
		out.append(d)
	return out


func _taken(racer: int, but := -1) -> bool:
	for i in players.size():
		if i != but and int(players[i]["racer"]) == racer:
			return true
	return false


## A device's player joins: the first with NEW RACE's racer and vehicle, the others with what
## their device had last time when that racer is free, else the first racer nobody has.
func _join(dev: String, sound := true) -> void:
	if players.size() >= SLOTS or slot_of(dev) >= 0 or dev == "":
		return
	var racer := -1
	var vehicle := 0
	if players.is_empty():
		# (the first player is whoever just picked on NEW RACE)
		racer = _index_of(Game.CHARACTERS, str(Game.settings.get("character", "")), 0)
		vehicle = _index_of(Game.VEHICLES, str(Game.settings.get("vehicle", "buggy")), 0)
	else:
		for e in Game.settings.get("split_players", []):
			if e is Dictionary and str(e.get("dev", "")) == dev:
				racer = _index_of(Game.CHARACTERS, str(e.get("character", "")), -1)
				vehicle = _index_of(Game.VEHICLES, str(e.get("vehicle", "")), 0)
	if racer < 0 or _taken(racer):
		racer = 0
		while _taken(racer) and racer < Game.CHARACTERS.size() - 1:
			racer += 1
	players.append({"dev": dev, "racer": racer, "vehicle": vehicle, "ready": false})
	if sound:
		Game.play_ui("res://assets/sound/buttons/button9.wav", -6.0)
	_rebuild()


func _leave(i: int) -> void:
	if i < 0 or i >= players.size():
		return
	players.remove_at(i)
	Game.play_ui("res://assets/sound/ui/buttonclickrelease.wav", -6.0)
	_rebuild()


static func _index_of(list: Array, id: String, def: int) -> int:
	for i in list.size():
		if list[i]["id"] == id:
			return i
	return def


func _step_racer(i: int, by: int) -> void:
	var p: Dictionary = players[i]
	if p["ready"]:
		return
	var n := Game.CHARACTERS.size()
	var r := int(p["racer"])
	for k in n:
		r = posmod(r + by, n)
		if not _taken(r, i):
			break
	p["racer"] = r
	Game.play_ui("res://assets/sound/ui/buttonrollover.wav", -8.0)
	_rebuild()


func _step_vehicle(i: int, by: int) -> void:
	var p: Dictionary = players[i]
	if p["ready"]:
		return
	p["vehicle"] = posmod(int(p["vehicle"]) + by, Game.VEHICLES.size())
	Game.play_ui("res://assets/sound/ui/buttonrollover.wav", -8.0)
	_rebuild()


func _set_ready(i: int, on: bool) -> void:
	players[i]["ready"] = on
	Game.play_ui("res://assets/sound/buttons/button14.wav" if on else "res://assets/sound/ui/buttonclickrelease.wav", -6.0)
	_rebuild()
	if on and can_start() and players.all(func(p: Dictionary) -> bool: return p["ready"]):
		go()


func can_start() -> bool:
	return players.size() >= 2


## The race starts with the players as they are (two or more).
func go() -> void:
	if _going or not can_start():
		return
	_going = true
	var list := []
	for p in players:
		list.append({"dev": p["dev"], "character": Game.CHARACTERS[int(p["racer"])]["id"],
			"vehicle": Game.VEHICLES[int(p["vehicle"])]["id"]})
	Game.locals = list
	# each device's picks for the next time (those of devices that are not playing now stay)
	var keep: Array = list.duplicate(true)
	for e in Game.settings.get("split_players", []):
		if e is Dictionary and not list.any(func(x: Dictionary) -> bool: return x["dev"] == e.get("dev")):
			keep.append(e)
	Game.settings["split_players"] = keep.slice(0, 12)
	start.emit()


## The race did not start (NEW RACE says why): everyone picks and readies again.
func unlock() -> void:
	_going = false
	for p in players:
		p["ready"] = false
	_rebuild()


# ---------------------------------------------------------------- input

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or _going or event is InputEventMouse:
		return
	# Esc leaves the screen, whoever presses it
	if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).physical_keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		back.emit()
		return
	var dev := LocalPlayers.device_of(event)
	if dev == "":
		return
	get_viewport().set_input_as_handled()
	var swap := false
	if LocalPlayers.is_pad(dev):
		var id := LocalPlayers.pad_id(dev)
		# one pad the system shows as two devices: its echo is not another player
		var twin := InputPrompts.twin_of(id)
		if twin >= 0 and slot_of(LocalPlayers.pad_dev(twin)) >= 0:
			return
		swap = bool(Game.settings.get("nintendo_swap", true)) and id in Input.get_connected_joypads() \
			and InputPrompts.family(InputPrompts.detect_style(id)) == "nintendo"
	var role := _role(event, swap)
	if role == "":
		return
	var i := slot_of(dev)
	if i < 0:
		if role == "accept" or role == "start":
			_join(dev)
		elif role == "back":
			back.emit()
		return
	match role:
		"left":
			_step_racer(i, -1)
		"right":
			_step_racer(i, 1)
		"up":
			_step_vehicle(i, -1)
		"down":
			_step_vehicle(i, 1)
		"accept":
			_set_ready(i, not players[i]["ready"])
		"start":
			if can_start():
				go()
			else:
				_set_ready(i, true)
		"back":
			if players[i]["ready"]:
				_set_ready(i, false)
			else:
				_leave(i)


## LocalPlayers.menu_role, with a stick counted once a push (not for every motion past the line).
func _role(event: InputEvent, swap: bool) -> String:
	var m := event as InputEventJoypadMotion
	if m == null:
		return LocalPlayers.menu_role(event, swap)
	if m.axis != JOY_AXIS_LEFT_X and m.axis != JOY_AXIS_LEFT_Y:
		return ""
	var key := "%d/%d" % [m.device, m.axis]
	var was := int(_stick.get(key, 0))
	var now := was
	if absf(m.axis_value) < STICK_REARM:
		now = 0
	elif absf(m.axis_value) >= LocalPlayers.STICK:
		now = 1 if m.axis_value > 0.0 else -1
	_stick[key] = now
	return LocalPlayers.menu_role(event, swap) if now != 0 and now != was else ""


## The focus safety net (InputPrompts): this screen keeps the focus off whatever is under it.
func focus_default() -> bool:
	return is_visible_in_tree()


func _on_pad(pad: int, _pad_name: String, connected: bool) -> void:
	if not connected:
		var i := slot_of(LocalPlayers.pad_dev(pad))
		if i >= 0:
			players.remove_at(i)
	_rebuild.call_deferred()


# ---------------------------------------------------------------- the screen

func _buttons_row() -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	back_button = UiKit.button("BACK", 170)
	back_button.focus_mode = Control.FOCUS_NONE
	back_button.pressed.connect(func(): back.emit())
	h.add_child(back_button)
	var gap := Control.new()
	gap.custom_minimum_size.x = 14
	h.add_child(gap)
	# two players: how the screen is cut
	layout_row = HBoxContainer.new()
	layout_row.add_theme_constant_override("separation", 10)
	layout_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(layout_row)
	var lt := UiKit.label("TWO PLAYERS:", 15, UiKit.TEXT_DIM, true)
	lt.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	layout_row.add_child(lt)
	var now := 1 if str(Game.settings.get("split_layout", "rows")) == "columns" else 0
	var seg := UiKit.segmented(["ONE ABOVE THE OTHER", "SIDE BY SIDE"], now, func(i: int) -> void:
		Game.settings["split_layout"] = "columns" if i == 1 else "rows")
	seg.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	for b in seg.get_children():
		(b as Button).focus_mode = Control.FOCUS_NONE
		(b as Button).custom_minimum_size.x = 230
		_layout_buttons.append(b)
	layout_row.add_child(seg)
	start_button = UiKit.button("START RACE", 280)
	start_button.focus_mode = Control.FOCUS_NONE
	start_button.custom_minimum_size.y = 54
	start_button.add_theme_font_size_override("font_size", 22)
	var o := UiKit.ORANGE
	start_button.add_theme_stylebox_override("normal", UiKit.box(Color(o.r, o.g, o.b, 0.85), o, 1, 3, 18))
	start_button.add_theme_stylebox_override("hover", UiKit.box(o.lightened(0.2), Color.WHITE, 2, 3, 18))
	start_button.add_theme_stylebox_override("pressed", UiKit.box(o.darkened(0.15), Color.WHITE, 2, 3, 18))
	start_button.add_theme_stylebox_override("disabled", UiKit.box(Color(1, 1, 1, 0.08), Color(1, 1, 1, 0.12), 1, 3, 18))
	for c in ["font_color", "font_hover_color", "font_pressed_color"]:
		start_button.add_theme_color_override(c, Color.BLACK)
	start_button.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.35))
	start_button.pressed.connect(go)
	h.add_child(start_button)
	return h


func _rebuild() -> void:
	if _cols == null:
		return
	for c in _cols.get_children():
		_cols.remove_child(c)
		c.queue_free()
	for i in SLOTS:
		_cols.add_child(_player_column(i) if i < players.size() else _empty_column(i))
	var n := players.size()
	start_button.disabled = not can_start()
	var two := n == 2
	for b in _layout_buttons:
		b.disabled = not two
	layout_row.modulate.a = 1.0 if two else 0.35
	if n < 2:
		_hint.text = "Player %d: press Space, Enter or a gamepad's button to join (or click a device)." % (n + 1)
	elif players.all(func(p: Dictionary) -> bool: return p["ready"]):
		_hint.text = "Everyone is ready."
	else:
		_hint.text = "Pick a racer and a vehicle with your own keys, then press READY. %s" % (
			"Up to %d more can join." % (SLOTS - n) if n < SLOTS else "")


func _panel(border: Color, width: int, bg: Color) -> PanelContainer:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.size_flags_vertical = Control.SIZE_EXPAND_FILL
	p.add_theme_stylebox_override("panel", UiKit.box(bg, border, width, 5, 14))
	return p


## A player's column: its number and device, the racer and the vehicle with a button either side
## (the device's own key on each), the keys it drives with, READY and LEAVE.
func _player_column(i: int) -> Control:
	var p: Dictionary = players[i]
	var dev := str(p["dev"])
	var col := LocalPlayers.color(i)
	var ready: bool = p["ready"]
	var panel := _panel(col if ready else Color(col.r, col.g, col.b, 0.55), 3 if ready else 2,
		Color(col.r * 0.16, col.g * 0.16, col.b * 0.16, 0.9) if ready else Color(0, 0, 0, 0.55))
	panel.name = "Player%d" % (i + 1)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	panel.add_child(v)
	v.add_child(UiKit.label("PLAYER %d" % (i + 1), 24, col, true))
	v.add_child(UiKit.label(LocalPlayers.title(dev), 13, UiKit.TEXT_DIM))
	var c: Dictionary = Game.CHARACTERS[int(p["racer"])]
	v.add_child(_pick_row(i, "Racer", "res://assets/ui/portraits/%s.png" % c["id"], Vector2(132, 132),
		"left", "right", func(by: int) -> void: _step_racer(i, by), ready))
	var nm := UiKit.label(str(c["name"]).to_upper(), 18, Color.WHITE, true)
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nm.clip_text = true
	v.add_child(nm)
	var veh: Dictionary = Game.VEHICLES[int(p["vehicle"])]
	v.add_child(_pick_row(i, "Vehicle", "res://assets/ui/vehicles/%s.png" % veh["id"], Vector2(132, 82),
		"up", "down", func(by: int) -> void: _step_vehicle(i, by), ready))
	var vn := UiKit.label(str(veh["name"]).to_upper(), 14, UiKit.TEXT)
	vn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vn.clip_text = true
	v.add_child(vn)
	var keys := PlayerKeys.new(dev, 20.0, 13)
	keys.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	keys.size_flags_vertical = Control.SIZE_EXPAND | Control.SIZE_SHRINK_CENTER
	keys.modulate.a = 0.9
	v.add_child(keys)
	var foot := VBoxContainer.new()
	foot.add_theme_constant_override("separation", 6)
	v.add_child(foot)
	var rb := _key_button("READY!" if ready else "READY?", _menu_event(dev, "accept"), dev)
	rb.name = "Ready"
	rb.custom_minimum_size.y = 46
	rb.add_theme_font_size_override("font_size", 19)
	if ready:
		rb.add_theme_stylebox_override("normal", UiKit.box(Color(col.r, col.g, col.b, 0.9), Color.WHITE, 1, 3, 10))
		rb.add_theme_stylebox_override("hover", UiKit.box(col.lightened(0.15), Color.WHITE, 2, 3, 10))
		for fc in ["font_color", "font_hover_color", "font_pressed_color"]:
			rb.add_theme_color_override(fc, Color.BLACK)
	rb.pressed.connect(func(): _set_ready(i, not players[i]["ready"]))
	foot.add_child(rb)
	var lb := _key_button("BACK" if ready else "LEAVE", _menu_event(dev, "back"), dev)
	lb.name = "Leave"
	lb.custom_minimum_size.y = 34
	lb.add_theme_font_size_override("font_size", 13)
	lb.pressed.connect(func():
		if players[i]["ready"]:
			_set_ready(i, false)
		else:
			_leave(i))
	foot.add_child(lb)
	return panel


## [key] picture [key]: the buttons step the pick back and on, as the device's keys on them do.
func _pick_row(i: int, what: String, picture: String, size_px: Vector2, prev_role: String, next_role: String,
		step: Callable, locked: bool) -> Control:
	var dev := str(players[i]["dev"])
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 10)
	var a := _key_button("", _menu_event(dev, prev_role), dev)
	a.name = what + "Prev"
	a.disabled = locked
	a.pressed.connect(func(): step.call(-1))
	h.add_child(a)
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", UiKit.box(Color(0, 0, 0, 0.5), Color(1, 1, 1, 0.12), 1, 4, 3))
	var tex := TextureRect.new()
	tex.texture = load(picture) if ResourceLoader.exists(picture) else null
	tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tex.custom_minimum_size = size_px
	tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(tex)
	h.add_child(frame)
	var b := _key_button("", _menu_event(dev, next_role), dev)
	b.name = what + "Next"
	b.disabled = locked
	b.pressed.connect(func(): step.call(1))
	h.add_child(b)
	return h


## A button with a device's key on it (its icon, or its name on a keycap): a click does what
## that key does.
func _key_button(text: String, ev: InputEvent, dev: String) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(46, 42)
	if ev != null:
		b.icon = PlayerKeys.glyph_texture(ev, GLYPH, LocalPlayers.style(dev))
	b.add_theme_constant_override("h_separation", 8)
	b.pressed.connect(func(): Game.play_ui("res://assets/sound/ui/buttonclick.wav", -8.0))
	return b


## The input a device gives a role on this screen with (its first), bound to that device.
static func _menu_event(dev: String, role: String) -> InputEvent:
	if LocalPlayers.MENU_KEYS.has(dev):
		var keys: Array = LocalPlayers.MENU_KEYS[dev].get(role, [])
		return LocalPlayers._key_event(keys[0][0], keys[0][1]) if not keys.is_empty() else null
	if not LocalPlayers.is_pad(dev):
		return null
	var jb := InputEventJoypadButton.new()
	jb.device = LocalPlayers.pad_id(dev)
	var swap := bool(Game.settings.get("nintendo_swap", true)) and InputPrompts.family(LocalPlayers.style(dev)) == "nintendo"
	jb.button_index = {"left": JOY_BUTTON_DPAD_LEFT, "right": JOY_BUTTON_DPAD_RIGHT, "up": JOY_BUTTON_DPAD_UP,
		"down": JOY_BUTTON_DPAD_DOWN, "accept": JOY_BUTTON_B if swap else JOY_BUTTON_A,
		"back": JOY_BUTTON_A if swap else JOY_BUTTON_B}.get(role, JOY_BUTTON_A)
	return jb


## A free column: the first one lists the devices that can join (a press on the device, or a
## click on its line); the others only wait.
func _empty_column(i: int) -> Control:
	var panel := _panel(Color(1, 1, 1, 0.1), 1, Color(0, 0, 0, 0.3))
	panel.name = "Free%d" % (i + 1)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(v)
	var col := LocalPlayers.color(i)
	var t := UiKit.label("PLAYER %d" % (i + 1), 24, Color(col.r, col.g, col.b, 0.45 if i > players.size() else 0.9), true)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	if i > players.size():
		return panel
	var how := UiKit.label("PRESS TO JOIN" if i >= 1 else "PRESS TO PLAY", 15, UiKit.TEXT_DIM, true)
	how.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(how)
	var free := free_devices()
	for dev in free:
		var b := _key_button(LocalPlayers.title(dev), _menu_event(dev, "accept"), dev)
		b.name = "Join_" + dev.replace(":", "")
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size.y = 46
		b.add_theme_font_size_override("font_size", 14)
		b.clip_text = true
		var d := dev
		b.pressed.connect(func(): _join(d))
		v.add_child(b)
	if not free.any(func(d: String) -> bool: return LocalPlayers.is_pad(d)):
		var pad := UiKit.label("A gamepad joins too: plug it in and press its bottom button.", 13, UiKit.TEXT_DIM)
		pad.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		pad.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(pad)
	return panel
