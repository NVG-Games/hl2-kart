class_name LocalPlayers
extends RefCounted
## Split screen: two to four players on one PC. Each has a device, a racer and a vehicle
## (Game.locals: [{dev, character, vehicle}], empty or one entry in an ordinary race) and drives
## through InputMap actions of its own, "p<n>_<action>", built here from that device:
##   "kb1"        the keyboard's W A S D side
##   "kb2"        the keyboard's arrow side (two players share one keyboard)
##   "pad:<id>"   a gamepad, with the pad bindings of OPTIONS > CONTROLLER on that pad only
## Pause, chat and the menus stay everyone's (the ordinary actions). Here too: where each player's
## view goes on the screen (rects), how big its HUD and how wide its camera are, and which device
## an input event comes from (the players screen).

const MAX := 4
const KB1 := "kb1"
const KB2 := "kb2"
## What a player drives with (InputBindings.ACTIONS without pause and chat).
const ACTIONS: Array[String] = ["accelerate", "brake", "steer_left", "steer_right", "drift", "use_item",
	"look_back", "respawn"]
## PLAYER 1-4 in the views' corners, the map and the standings.
const COLORS: Array[Color] = [Color8(255, 155, 0), Color8(80, 170, 255), Color8(120, 220, 90), Color8(240, 100, 210)]
const LEFT := KEY_LOCATION_LEFT
const RIGHT := KEY_LOCATION_RIGHT
## The two halves of the keyboard: action -> [[physical key, location (0: either)], ...].
const KEYS := {
	KB1: {
		"accelerate": [[KEY_W, 0]], "brake": [[KEY_S, 0]], "steer_left": [[KEY_A, 0]], "steer_right": [[KEY_D, 0]],
		"drift": [[KEY_SHIFT, LEFT], [KEY_SPACE, 0]], "use_item": [[KEY_E, 0], [KEY_CTRL, LEFT]],
		"look_back": [[KEY_Q, 0]], "respawn": [[KEY_R, 0]],
	},
	KB2: {
		"accelerate": [[KEY_UP, 0]], "brake": [[KEY_DOWN, 0]], "steer_left": [[KEY_LEFT, 0]], "steer_right": [[KEY_RIGHT, 0]],
		"drift": [[KEY_SHIFT, RIGHT], [KEY_KP_0, 0]], "use_item": [[KEY_ENTER, 0], [KEY_CTRL, RIGHT], [KEY_KP_ENTER, 0]],
		# (Delete, not the key beside right Shift: that one is "/" or "." by the keyboard's language)
		"look_back": [[KEY_DELETE, 0], [KEY_KP_1, 0]], "respawn": [[KEY_BACKSPACE, 0]],
	},
}
## The players screen: what a device's inputs mean there. Keys: [physical key, location].
const MENU_KEYS := {
	KB1: {"left": [[KEY_A, 0]], "right": [[KEY_D, 0]], "up": [[KEY_W, 0]], "down": [[KEY_S, 0]],
		"accept": [[KEY_SPACE, 0], [KEY_E, 0]], "back": [[KEY_Q, 0]]},
	KB2: {"left": [[KEY_LEFT, 0]], "right": [[KEY_RIGHT, 0]], "up": [[KEY_UP, 0]], "down": [[KEY_DOWN, 0]],
		"accept": [[KEY_ENTER, 0], [KEY_KP_ENTER, 0]], "back": [[KEY_BACKSPACE, 0]]},
}
const STICK := 0.6  # a stick past this is a direction on the players screen
## How much of the full-screen HUD's size a view's HUD keeps (by the number of views).
const HUD_SCALE := {1: 1.0, 2: 0.8, 3: 0.7, 4: 0.7}
## The widest angle a view's camera sees across, in degrees: a view wider than 16:9 (two views one
## above the other are 32:9) narrows its upright angle to keep to it, or its sides would stretch
## like a fisheye.
const MAX_ACROSS := 114.0
const MIN_FOV_SCALE := 0.45


static func prefix(index: int) -> String:
	return "p%d_" % (index + 1)


static func is_pad(dev: String) -> bool:
	return dev.begins_with("pad:")


## The device id of "pad:<id>" (-1 for a keyboard half).
static func pad_id(dev: String) -> int:
	return int(dev.substr(4)) if is_pad(dev) and dev.substr(4).is_valid_int() else -1


static func pad_dev(id: int) -> String:
	return "pad:%d" % id


## The locals of a split-screen race (two or more valid entries), else [].
static func players() -> Array:
	var g := _game()
	var l = g.get("locals") if g != null else null
	if not (l is Array) or (l as Array).size() < 2:
		return []
	return (l as Array).slice(0, MAX)


## "KEYBOARD · W A S D", "KEYBOARD · ARROWS", "XBOX CONTROLLER" (the pad's own family; "CONTROLLER 2"
## when it is not plugged in).
static func title(dev: String) -> String:
	if dev == KB1:
		return "KEYBOARD · W A S D"
	if dev == KB2:
		return "KEYBOARD · ARROWS"
	var id := pad_id(dev)
	if id < 0:
		return "NO DEVICE"
	var ip := _prompts()
	if ip != null and id in Input.get_connected_joypads():
		var fam := str(ip.call("family", ip.call("detect_style", id)))
		var nm: String = {"xbox": "XBOX CONTROLLER", "playstation": "PLAYSTATION CONTROLLER", "nintendo": "NINTENDO CONTROLLER",
			"steamdeck": "STEAM DECK"}.get(fam, "CONTROLLER")
		return "%s %d" % [nm, id + 1]
	return "CONTROLLER %d" % (id + 1)


## The icon style of a device's prompts: "keyboard", or the pad's own (InputPrompts.PAD_STYLES).
static func style(dev: String) -> String:
	if not is_pad(dev):
		return "keyboard"
	var ip := _prompts()
	var id := pad_id(dev)
	if ip != null and id in Input.get_connected_joypads():
		return str(ip.call("detect_style", id))
	return "xbox"


## The devices a player can take now: both keyboard halves, then every pad plugged in.
static func available() -> Array[String]:
	var out: Array[String] = [KB1, KB2]
	for id in Input.get_connected_joypads():
		out.append(pad_dev(id))
	return out


## The binding specs (InputBindings: "k<key>", "b<button>", "a<axis>+") a device drives `action`
## with, first the one its prompts show.
static func specs(dev: String, action: String) -> Array[String]:
	var out: Array[String] = []
	if KEYS.has(dev):
		for k in KEYS[dev].get(action, []):
			out.append(InputBindings.key_spec(k[0]))
		return out
	if is_pad(dev):
		var t := InputBindings.resolve(InputBindings._overrides())
		if t.has(action):
			for s in t[action][InputBindings.PAD]:
				if str(s) != "":
					out.append(str(s))
	return out


## The events of `action` on a device, each bound to that device alone.
static func events(dev: String, action: String) -> Array[InputEvent]:
	var out: Array[InputEvent] = []
	if KEYS.has(dev):
		for k in KEYS[dev].get(action, []):
			out.append(_key_event(k[0], k[1]))
		return out
	var id := pad_id(dev)
	if id < 0:
		return out
	for s in specs(dev, action):
		var ev := InputBindings.event_of(s)
		if ev != null:
			ev.device = id
			out.append(ev)
	return out


static func _key_event(code: Key, location: int) -> InputEventKey:
	var ke := InputEventKey.new()
	ke.physical_keycode = code
	ke.location = location as KeyLocation
	ke.device = InputBindings.ALL_DEVICES
	return ke


## Builds every player's actions ("p1_accelerate" ...) from `list` ([{dev}, ...]) and drops the
## ones of players that are not there. Steering takes the stick dead zone of OPTIONS.
static func apply(list: Array) -> void:
	var dz := clampf(float(_setting("stick_deadzone", InputBindings.DEADZONE)), 0.05, 0.9)
	for i in MAX:
		var dev := str((list[i] as Dictionary).get("dev", "")) if i < list.size() and list[i] is Dictionary else ""
		for act in ACTIONS:
			var name := prefix(i) + act
			if InputMap.has_action(name):
				InputMap.action_erase_events(name)
			elif dev != "":
				InputMap.add_action(name, InputBindings.DEADZONE)
			if dev == "":
				if InputMap.has_action(name):
					InputMap.erase_action(name)
				continue
			InputMap.action_set_deadzone(name, dz if act in InputBindings.STEER else InputBindings.DEADZONE)
			for ev in events(dev, act):
				InputMap.action_add_event(name, ev)


static func clear() -> void:
	apply([])


## The device an input event comes from: "kb1" / "kb2" for a key of that half (driving or the
## players screen), "pad:<id>" for a pad's button or stick, "" for anything else.
static func device_of(ev: InputEvent) -> String:
	if ev is InputEventJoypadButton or ev is InputEventJoypadMotion:
		return pad_dev(ev.device)
	if ev is InputEventKey:
		for dev in [KB1, KB2]:
			for table in [MENU_KEYS[dev], KEYS[dev]]:
				for act in table:
					if _key_in(ev, table[act]):
						return dev
	return ""


## What a press means on the players screen for the device it comes from: "left", "right", "up",
## "down", "accept", "back", or "" (a release, another key, a stick near its rest). `swap`: this
## pad confirms with its right face button (a Nintendo pad).
static func menu_role(ev: InputEvent, swap := false) -> String:
	if ev is InputEventKey:
		var ke := ev as InputEventKey
		if not ke.pressed or ke.echo:
			return ""
		for dev in [KB1, KB2]:
			for role in MENU_KEYS[dev]:
				if _key_in(ke, MENU_KEYS[dev][role]):
					return role
		return ""
	if ev is InputEventJoypadButton:
		var jb := ev as InputEventJoypadButton
		if not jb.pressed:
			return ""
		match jb.button_index:
			JOY_BUTTON_DPAD_LEFT:
				return "left"
			JOY_BUTTON_DPAD_RIGHT:
				return "right"
			JOY_BUTTON_DPAD_UP:
				return "up"
			JOY_BUTTON_DPAD_DOWN:
				return "down"
			JOY_BUTTON_A:
				return "back" if swap else "accept"
			JOY_BUTTON_B:
				return "accept" if swap else "back"
			JOY_BUTTON_START:
				return "start"
		return ""
	if ev is InputEventJoypadMotion:
		var jm := ev as InputEventJoypadMotion
		if absf(jm.axis_value) < STICK:
			return ""
		if jm.axis == JOY_AXIS_LEFT_X:
			return "right" if jm.axis_value > 0.0 else "left"
		if jm.axis == JOY_AXIS_LEFT_Y:
			return "down" if jm.axis_value > 0.0 else "up"
	return ""


static func _key_in(ev: InputEvent, keys: Array) -> bool:
	var ke := ev as InputEventKey
	if ke == null:
		return false
	var code := ke.physical_keycode if ke.physical_keycode != KEY_NONE else ke.keycode
	for k in keys:
		if code == k[0] and (int(k[1]) == 0 or ke.location == KEY_LOCATION_UNSPECIFIED or int(ke.location) == int(k[1])):
			return true
	return false


# ---------------------------------------------------------------- the views

## Where each of `n` views goes in a screen of `size`: one above the other ("rows") or side by
## side ("columns") for two, the quarters of the screen for three and four (with three the fourth
## quarter is free: info_rect).
static func rects(n: int, layout: String, size: Vector2) -> Array[Rect2]:
	var w := size.x
	var h := size.y
	var out: Array[Rect2] = []
	if n <= 1:
		out.append(Rect2(Vector2.ZERO, size))
	elif n == 2:
		if layout == "columns":
			out.append(Rect2(0, 0, w * 0.5, h))
			out.append(Rect2(w * 0.5, 0, w * 0.5, h))
		else:
			out.append(Rect2(0, 0, w, h * 0.5))
			out.append(Rect2(0, h * 0.5, w, h * 0.5))
	else:
		for i in mini(n, MAX):
			out.append(Rect2((i % 2) * w * 0.5, (i / 2) * h * 0.5, w * 0.5, h * 0.5))
	return out


## With three views: the free quarter (the map and the standings go there). An empty rect otherwise.
static func info_rect(n: int, size: Vector2) -> Rect2:
	return Rect2(size.x * 0.5, size.y * 0.5, size.x * 0.5, size.y * 0.5) if n == 3 else Rect2()


static func hud_scale(n: int) -> float:
	return float(HUD_SCALE.get(clampi(n, 1, MAX), 0.6))


## The camera's field of view in a view of this size, as a share of the full screen's
## (RaceCamera.fov_scale): 1 up to about 16:9, less for a wider view (MAX_ACROSS).
static func fov_scale(view: Vector2) -> float:
	var aspect := view.x / maxf(view.y, 1.0)
	var upright := rad_to_deg(2.0 * atan(tan(deg_to_rad(MAX_ACROSS * 0.5)) / maxf(aspect, 0.01)))
	return clampf(upright / RaceCamera.FOV, MIN_FOV_SCALE, 1.0)


static func color(index: int) -> Color:
	return COLORS[clampi(index, 0, COLORS.size() - 1)]


static func _game() -> Node:
	var t := Engine.get_main_loop() as SceneTree
	return t.root.get_node_or_null("Game") if t != null else null


static func _prompts() -> Node:
	var t := Engine.get_main_loop() as SceneTree
	return t.root.get_node_or_null("InputPrompts") if t != null else null


static func _setting(key: String, def: Variant) -> Variant:
	var g := _game()
	var s = g.get("settings") if g != null else null
	return (s as Dictionary).get(key, def) if s is Dictionary else def
