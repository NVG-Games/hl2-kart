extends Node
## Split screen (LocalPlayers, SplitView, the Hud's view and overlay modes), driven the way players
## drive it: key and pad events through Input.parse_input_event, as the system sends them.
##  - units: where the views go, the two halves of the keyboard (left and right Shift / Ctrl told
##    apart), a pad a player, the players' own actions, the keys panel;
##  - a race for two on one keyboard (needs the built content, skipped without it): eight karts with
##    the two players last on the grid, a view, a camera and a Hud each, W A S D moves player 1's
##    kart alone and the arrows player 2's, items, the pause menu over both views with each
##    player's keys, each finish in its own view, the results once both are in;
##  - three and four players (keyboard halves and two pads): a view each, the right devices;
##  - the players screen (NEW RACE > SPLIT SCREEN), by real clicks and key presses: joining by a
##    press or a click, each device picking for its own player alone, nobody twice, READY, leaving,
##    the race it starts, and START RACE alone after it (an ordinary race again).
## Prints each failure and a total; exits 1 on any failure.
## usage: godot --headless --path . res://tests/split_test.tscn [-- ci] [-- shots <dir>] [-- only two|many|screen]
##   ci: the units only. shots <dir>: run in a window and save pictures of each step there.
##   only: one part of the races (two players, three and four, the players screen).

func _ready() -> void:
	var r := Runner.new()
	get_tree().root.add_child.call_deferred(r)
	r.ready.connect(r._run, CONNECT_ONE_SHOT)


class Runner:
	extends Node

	const RACE := "res://scenes/race.tscn"
	const TRACK := "city17_circuit"

	var failures := 0
	var checks := 0
	var shots := ""
	var ci := false
	var _saved := {}

	func _init() -> void:
		# (a scene change frees the current scene: the checks run from the root)
		process_mode = Node.PROCESS_MODE_ALWAYS

	func _run() -> void:
		var args := OS.get_cmdline_user_args()
		ci = "ci" in args
		var si := args.find("shots")
		if si >= 0 and si + 1 < args.size():
			shots = args[si + 1]
			DirAccess.make_dir_recursive_absolute(shots)
		if DisplayServer.get_name() == "headless":
			# a 16:9 canvas (1600x900), as ui_fit does: headless the window is tiny and the canvas
			# would be square, so a panel below y 900 would still count as on the screen
			get_tree().root.size = Vector2i(1280, 720)
		await _frames(2)
		for key in ["tutorial_seen", "track", "laps", "split_layout", "controls_card", "hazards", "difficulty", "music_volume",
				"split_players", "character", "vehicle", "demo"]:
			_saved[key] = Game.settings.get(key)
			if _saved[key] is Array or _saved[key] is Dictionary:
				_saved[key] = _saved[key].duplicate(true)
		if DisplayServer.get_name() != "headless":
			# (a window that is still coming up lets go of the keys held in it)
			await get_tree().create_timer(1.0).timeout
		Game.settings["tutorial_seen"] = true
		Game.settings["split_players"] = []
		Game.settings["character"] = "alyx"
		Game.settings["vehicle"] = "buggy"
		if "perf" in args:
			await _perf()
			_restore()
			print("split_test: perf only")
			get_tree().quit(0)
			return
		_units()
		await _actions()
		_widgets()
		if ci:
			print("  ci: the units only")
		elif not FileAccess.file_exists("res://assets/track/%s.json" % TRACK):
			print("  skip the races: no built content")
		else:
			var oi := args.find("only")
			var only := args[oi + 1] if oi >= 0 and oi + 1 < args.size() else ""
			if only in ["", "two"]:
				await _race_two("rows")
				if shots != "":
					await _race_two("columns")
			if only in ["", "many"]:
				await _race_many(3)
				await _race_many(4)
			if only in ["", "screen"]:
				await _players_screen()
		_restore()
		# (the last race goes before its players' actions do)
		var last := get_tree().current_scene
		if last != null and last.scene_file_path == RACE:
			get_tree().paused = false
			last.queue_free()
			await _frames(3)
		LocalPlayers.clear()
		print("split_test: %d checks, failures: %d" % [checks, failures])
		get_tree().quit(1 if failures > 0 else 0)

	func _restore() -> void:
		for key in _saved:
			if _saved[key] == null:
				Game.settings.erase(key)
			else:
				Game.settings[key] = _saved[key]
		Game.locals = []

	## Frames a second in a window, everyone driving: one player (the ordinary race), two views
	## either way, four. Each race runs 5 s before 5 s are counted (the first seconds compile shaders).
	func _perf() -> void:
		var devs := ["kb1", "kb2", "pad:0", "pad:1"]
		var chars := ["alyx", "gordon", "barney", "eli"]
		for cfg in [[1, "rows"], [2, "rows"], [2, "columns"], [3, "rows"], [4, "rows"], [1, "rows"]]:
			var n: int = cfg[0]
			var players := []
			for i in n:
				players.append({"dev": devs[i], "character": chars[i], "vehicle": "buggy"})
			var race := await _start(players if n >= 2 else [], str(cfg[1]))
			if race == null:
				print("  perf: the race for %d did not start" % n)
				continue
			await _tap(KEY_SPACE)
			await _wait_racing(race)
			await get_tree().create_timer(5.0).timeout
			var frames := 0
			var worst := 0.0
			var t0 := Time.get_ticks_usec()
			var last := t0
			while Time.get_ticks_usec() - t0 < 5000000:
				await get_tree().process_frame
				var now := Time.get_ticks_usec()
				worst = maxf(worst, (now - last) / 1000.0)
				last = now
				frames += 1
			var secs := (Time.get_ticks_usec() - t0) / 1000000.0
			print("  perf: %d %s %s: %.0f frames a second (the longest frame %.1f ms), window %s" % [n,
				"player" if n == 1 else "players", "" if n != 2 else str(cfg[1]), frames / secs, worst, get_window().size])

	func check(ok: bool, what: String) -> void:
		checks += 1
		if not ok:
			failures += 1
			print("  FAIL ", what)
		else:
			print("    ok ", what)

	func _frames(n: int) -> void:
		for i in n:
			await get_tree().process_frame

	func _physics(n: int) -> void:
		for i in n:
			await get_tree().physics_frame

	func _shot(name: String) -> void:
		if shots == "":
			return
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		img.save_png(shots.path_join(name + ".png"))
		print("  shot ", name, " ", img.get_size())

	# ---------------------------------------------------------------- input, as the system sends it

	func _key(code: Key, down: bool, location := KEY_LOCATION_UNSPECIFIED) -> void:
		var e := InputEventKey.new()
		e.physical_keycode = code
		e.keycode = code
		e.location = location
		e.pressed = down
		Input.parse_input_event(e)

	## A key pressed and let go as a hand does: the press reaches the game with the next drawn frame,
	## and a few physics steps go by before the release.
	func _tap(code: Key, location := KEY_LOCATION_UNSPECIFIED) -> void:
		_key(code, true, location)
		await _frames(2)
		await _physics(3)
		_key(code, false, location)
		await _frames(2)
		await _physics(3)

	func _pad_event(ev: InputEvent, down: bool) -> void:
		var e := ev.duplicate() as InputEvent
		if e is InputEventJoypadButton:
			(e as InputEventJoypadButton).pressed = down
			(e as InputEventJoypadButton).pressure = 1.0 if down else 0.0
		elif e is InputEventJoypadMotion:
			var m := e as InputEventJoypadMotion
			m.axis_value = (1.0 if m.axis_value >= 0.0 else -1.0) if down else 0.0
		Input.parse_input_event(e)

	# ---------------------------------------------------------------- units

	func _units() -> void:
		var s := Vector2(1600, 900)
		var rows := LocalPlayers.rects(2, "rows", s)
		check(rows.size() == 2 and rows[0] == Rect2(0, 0, 1600, 450) and rows[1] == Rect2(0, 450, 1600, 450),
			"two players: one above the other (%s)" % [rows])
		var cols := LocalPlayers.rects(2, "columns", s)
		check(cols[0] == Rect2(0, 0, 800, 900) and cols[1] == Rect2(800, 0, 800, 900), "two players side by side (%s)" % [cols])
		for n in [3, 4]:
			var q := LocalPlayers.rects(int(n), "rows", s)
			var ok: bool = q.size() == n
			var area := 0.0
			for i in q.size():
				ok = ok and q[i].size == Vector2(800, 450)
				area += q[i].get_area()
				for j in i:
					ok = ok and not q[i].intersects(q[j])
			check(ok and is_equal_approx(area, 800.0 * 450.0 * n), "%d players: quarters that never overlap (%s)" % [n, q])
		check(LocalPlayers.info_rect(3, s) == Rect2(800, 450, 800, 450) and LocalPlayers.info_rect(4, s) == Rect2(),
			"three players: the fourth quarter is free for the map; four: none is")
		check(LocalPlayers.hud_scale(2) < 1.0 and LocalPlayers.hud_scale(4) < LocalPlayers.hud_scale(2) and LocalPlayers.hud_scale(1) == 1.0,
			"a view's Hud is smaller than the full-screen one, smaller still with four")
		check(LocalPlayers.fov_scale(Vector2(1600, 450)) < 0.8 and LocalPlayers.fov_scale(Vector2(800, 900)) == 1.0
			and LocalPlayers.fov_scale(Vector2(800, 450)) == 1.0 and LocalPlayers.fov_scale(Vector2(1600, 900)) == 1.0,
			"a view wider than 16:9 has a narrower camera angle; the others the usual one")
		check(LocalPlayers.fov_scale(Vector2(2560, 540)) < LocalPlayers.fov_scale(Vector2(1920, 540))
			and LocalPlayers.fov_scale(Vector2(9000, 100)) == LocalPlayers.MIN_FOV_SCALE, "the wider the view, the narrower, down to a floor")
		for shape: Vector2 in [Vector2(1600, 450), Vector2(2560, 540), Vector2(3440, 720)]:
			var up := RaceCamera.FOV * LocalPlayers.fov_scale(shape)
			var across := rad_to_deg(2.0 * atan(tan(deg_to_rad(up * 0.5)) * shape.x / shape.y))
			check(across <= LocalPlayers.MAX_ACROSS + 0.5, "%s: %.0f degrees across at most" % [shape, across])
		# every size a window may have: a Hud canvas wide enough for the counters and the item box
		for n in [2, 3, 4]:
			for layout in ["rows", "columns"]:
				var r: Rect2 = LocalPlayers.rects(int(n), str(layout), s)[0]
				var canvas: Vector2 = r.size / LocalPlayers.hud_scale(int(n))
				check(canvas.x >= 1000.0 and canvas.y >= 560.0, "%d %s: the Hud's canvas %s holds its boxes" % [n, layout, canvas])
		# the devices
		check(LocalPlayers.is_pad("pad:2") and LocalPlayers.pad_id("pad:2") == 2 and not LocalPlayers.is_pad("kb1")
			and LocalPlayers.pad_id("kb2") == -1 and LocalPlayers.pad_dev(3) == "pad:3", "device names: kb1, kb2, pad:<id>")
		check(LocalPlayers.prefix(0) == "p1_" and LocalPlayers.prefix(3) == "p4_", "p1_ ... p4_")
		var av := LocalPlayers.available()
		check(av.size() >= 2 and av[0] == "kb1" and av[1] == "kb2", "both halves of the keyboard are always there (%s)" % [av])
		check(LocalPlayers.title("kb1").contains("W A S D") and LocalPlayers.title("kb2").contains("ARROWS")
			and LocalPlayers.title("pad:5") == "CONTROLLER 6", "the devices' names")
		# no key belongs to both halves
		var seen := {}
		var clash := ""
		for dev in [LocalPlayers.KB1, LocalPlayers.KB2]:
			for table in [LocalPlayers.KEYS[dev], LocalPlayers.MENU_KEYS[dev]]:
				for act in table:
					for k in table[act]:
						var id := "%d/%d" % [k[0], k[1]]
						if seen.has(id) and seen[id] != dev:
							clash = "%s %s" % [OS.get_keycode_string(k[0]), act]
						seen[id] = dev
		check(clash == "", "no key is on both halves of the keyboard (%s)" % clash)
		for dev in [LocalPlayers.KB1, LocalPlayers.KB2]:
			var all := true
			for act in LocalPlayers.ACTIONS:
				all = all and not LocalPlayers.events(dev, act).is_empty()
			check(all, "%s has a key for every driving action" % dev)
		# which device an input comes from
		check(_dev_of_key(KEY_W) == "kb1" and _dev_of_key(KEY_UP) == "kb2" and _dev_of_key(KEY_ENTER) == "kb2"
			and _dev_of_key(KEY_SPACE) == "kb1" and _dev_of_key(KEY_F7) == "", "a key's half of the keyboard")
		check(_dev_of_key(KEY_SHIFT, KEY_LOCATION_LEFT) == "kb1" and _dev_of_key(KEY_SHIFT, KEY_LOCATION_RIGHT) == "kb2"
			and _dev_of_key(KEY_CTRL, KEY_LOCATION_RIGHT) == "kb2", "left Shift is player 1's, right Shift and right Ctrl player 2's")
		var jb := InputEventJoypadButton.new()
		jb.device = 3
		jb.button_index = JOY_BUTTON_A
		jb.pressed = true
		check(LocalPlayers.device_of(jb) == "pad:3" and LocalPlayers.menu_role(jb) == "accept" and LocalPlayers.menu_role(jb, true) == "back",
			"a pad's A: its own device, accept (back on a Nintendo pad)")
		var jm := InputEventJoypadMotion.new()
		jm.axis = JOY_AXIS_LEFT_X
		jm.axis_value = -0.9
		check(LocalPlayers.menu_role(jm) == "left", "a stick pushed left")
		jm.axis_value = -0.3
		check(LocalPlayers.menu_role(jm) == "", "a stick near its rest is nothing")
		var kd := InputEventKey.new()
		kd.physical_keycode = KEY_D
		kd.pressed = true
		check(LocalPlayers.menu_role(kd) == "right", "D on the players screen: right")
		kd.pressed = false
		check(LocalPlayers.menu_role(kd) == "", "a release is nothing")
		# names
		var ls := LocalPlayers._key_event(KEY_SHIFT, KEY_LOCATION_LEFT)
		var rs := LocalPlayers._key_event(KEY_SHIFT, KEY_LOCATION_RIGHT)
		check(InputPrompts.event_text(ls, "xbox") == "L SHIFT" and InputPrompts.event_text(rs, "xbox") == "R SHIFT",
			"the two Shifts read L SHIFT and R SHIFT (%s, %s)" % [InputPrompts.event_text(ls, "xbox"), InputPrompts.event_text(rs, "xbox")])
		check(InputPrompts.event_text(InputBindings.event_of(InputBindings.key_spec(KEY_SHIFT)), "xbox") == "SHIFT",
			"an ordinary binding's Shift is still SHIFT")
		check(Hud.ordinal(1) == "1ST" and Hud.ordinal(2) == "2ND" and Hud.ordinal(3) == "3RD" and Hud.ordinal(4) == "4TH"
			and Hud.ordinal(8) == "8TH" and Hud.ordinal(11) == "11TH", "1ST 2ND 3RD 4TH 8TH 11TH")
		# a view's own render layer
		var cam := RaceCamera.new()
		check(cam.cull_mask == RaceCamera.ALL_LAYERS or cam.cull_mask == 0xFFFFF, "an ordinary race camera draws every layer")
		cam.view_index = 1
		check(cam.private_layer() == 1 << 16 and (cam.cull_mask & (1 << 16)) != 0 and (cam.cull_mask & (1 << 15)) == 0
			and (cam.cull_mask & (1 << 17)) == 0 and (cam.cull_mask & 1) != 0,
			"view 2's camera draws the world and its own layer, not the other views' (%x)" % cam.cull_mask)
		check(cam.others_layers() == ((1 << 15) | (1 << 17) | (1 << 18)), "...and what the others alone see is on their three")
		cam.free()

	func _dev_of_key(code: Key, location := KEY_LOCATION_UNSPECIFIED) -> String:
		var e := InputEventKey.new()
		e.physical_keycode = code
		e.location = location
		e.pressed = true
		return LocalPlayers.device_of(e)

	## The players' own actions, pressed through Input as the system does.
	func _actions() -> void:
		LocalPlayers.apply([{"dev": "kb1"}, {"dev": "kb2"}])
		check(InputMap.has_action("p1_accelerate") and InputMap.has_action("p2_respawn") and not InputMap.has_action("p3_accelerate"),
			"two players: p1_ and p2_ actions, no p3_")
		_key(KEY_W, true)
		await _frames(2)
		check(Input.is_action_pressed("p1_accelerate") and not Input.is_action_pressed("p2_accelerate"), "W is player 1's gas alone")
		_key(KEY_W, false)
		_key(KEY_UP, true)
		await _frames(2)
		check(Input.is_action_pressed("p2_accelerate") and not Input.is_action_pressed("p1_accelerate"), "Up is player 2's gas alone")
		_key(KEY_UP, false)
		_key(KEY_SHIFT, true, KEY_LOCATION_LEFT)
		await _frames(2)
		check(Input.is_action_pressed("p1_drift") and not Input.is_action_pressed("p2_drift"), "left Shift drifts player 1 alone")
		_key(KEY_SHIFT, false, KEY_LOCATION_LEFT)
		_key(KEY_SHIFT, true, KEY_LOCATION_RIGHT)
		await _frames(2)
		check(Input.is_action_pressed("p2_drift") and not Input.is_action_pressed("p1_drift"), "right Shift drifts player 2 alone")
		_key(KEY_SHIFT, false, KEY_LOCATION_RIGHT)
		_key(KEY_A, true)
		_key(KEY_RIGHT, true)
		await _frames(2)
		check(Input.get_action_strength("p1_steer_left") > 0.5 and Input.get_action_strength("p2_steer_right") > 0.5
			and Input.get_action_strength("p1_steer_right") < 0.1 and Input.get_action_strength("p2_steer_left") < 0.1,
			"A and Right at once: player 1 left, player 2 right")
		_key(KEY_A, false)
		_key(KEY_RIGHT, false)
		await _frames(2)
		check(not Input.is_action_pressed("p1_steer_left") and not Input.is_action_pressed("p2_steer_right"), "let go: neither steers")
		# two pads: the same button, each pad its own player
		LocalPlayers.apply([{"dev": "pad:0"}, {"dev": "pad:1"}, {"dev": "kb1"}])
		check(InputMap.has_action("p3_accelerate") and not InputMap.has_action("p4_accelerate"), "three players: p3_, no p4_")
		var gas := LocalPlayers.events("pad:0", "accelerate")
		check(not gas.is_empty() and gas[0].device == 0, "pad 1's gas is bound to device 0 (%s)" % [gas])
		if not gas.is_empty():
			_pad_event(gas[0], true)
			await _frames(2)
			check(Input.is_action_pressed("p1_accelerate") and not Input.is_action_pressed("p2_accelerate"), "pad 1's gas moves player 1 alone")
			_pad_event(gas[0], false)
			var other := gas[0].duplicate() as InputEvent
			other.device = 1
			_pad_event(other, true)
			await _frames(2)
			check(Input.is_action_pressed("p2_accelerate") and not Input.is_action_pressed("p1_accelerate"), "the same button on pad 2: player 2 alone")
			_pad_event(other, false)
			await _frames(2)
		_key(KEY_W, true)
		await _frames(2)
		check(Input.is_action_pressed("p3_accelerate") and not Input.is_action_pressed("p1_accelerate"), "player 3 on W A S D")
		_key(KEY_W, false)
		await _frames(2)
		LocalPlayers.clear()
		check(not InputMap.has_action("p1_accelerate") and not InputMap.has_action("p3_drift"), "cleared: no player actions left")
		check(InputMap.has_action("accelerate") and InputMap.has_action("pause"), "the ordinary actions are untouched")

	func _widgets() -> void:
		var pk := PlayerKeys.new("kb2")
		check(pk.get_child_count() == PlayerKeys.ROWS.size() * 2, "the keys panel: a title and its keys for each of %d rows" % PlayerKeys.ROWS.size())
		var keys := 0
		for c in pk.get_children():
			if c is HBoxContainer:
				keys += c.get_child_count()
		check(keys >= 9, "...with a keycap for every key (%d)" % keys)
		pk.set_device("pad:0")
		check(pk.get_child_count() == PlayerKeys.ROWS.size() * 2, "the same panel for a pad")
		pk.free()

	# ---------------------------------------------------------------- races

	func _start(players: Array, layout: String) -> Node:
		Game.locals = players
		Game.settings["track"] = TRACK
		Game.settings["laps"] = 1
		Game.settings["split_layout"] = layout
		Game.settings["music_volume"] = 0.0
		get_tree().change_scene_to_file(RACE)
		var race: Node = null
		for i in 1800:
			var cs := get_tree().current_scene
			if cs != null and cs.scene_file_path == RACE and cs.is_node_ready() and cs.get("_phase") in ["intro", "count", "race"]:
				race = cs
				break
			await _frames(1)
		return race

	func _wait_racing(race: Node) -> void:
		for i in 1500:
			if race.racing:
				return
			await _physics(1)

	## Two on one keyboard, from the fly-by to the results.
	func _race_two(layout: String) -> void:
		print("-- two players, %s" % layout)
		var race := await _start([{"dev": "kb1", "character": "alyx", "vehicle": "buggy"},
			{"dev": "kb2", "character": "gordon", "vehicle": "jalopy"}], layout)
		check(race != null, "the race for two starts")
		if race == null:
			return
		check(race.split and race.locals.size() == 2 and race.views.size() == 2, "split: two players, two views")
		check(race.karts.size() == 8, "eight karts on the grid (%d)" % race.karts.size())
		var a: Kart = race.locals[0]
		var b: Kart = race.locals[1]
		check(a.character_id == "alyx" and b.character_id == "gordon" and a.is_player and b.is_player, "Alyx and Gordon, both players")
		check(race.karts.find(a) == 6 and race.karts.find(b) == 7, "the players start last on the grid")
		var humans := 0
		var names := {}
		for k: Kart in race.karts:
			humans += 1 if k.is_player else 0
			names[k.character_id] = true
		check(humans == 2 and names.size() == 8, "six computer drivers, nobody twice (%s)" % [names.keys()])
		var pa := a.controller as PlayerController
		var pb := b.controller as PlayerController
		check(pa != null and pb != null and pa.prefix == "p1_" and pb.prefix == "p2_" and pa.device == "kb1" and pb.device == "kb2",
			"each has its own controller and device")
		check(RaceCamera.views.size() == 2 and RaceCamera.of(a) == race.views[0].camera and RaceCamera.of(b) == race.views[1].camera,
			"a camera each, on its own kart")
		check(get_viewport().get_camera_3d() == null, "the window itself draws no 3D view of its own")
		var win := Vector2(get_window().size)
		var v0: SplitView = race.views[0]
		var v1: SplitView = race.views[1]
		var total := v0.sub.size.x * v0.sub.size.y + v1.sub.size.x * v1.sub.size.y
		check(absf(total - win.x * win.y) <= win.x + win.y, "the two views have the window's pixels between them (%s + %s of %s)" % [v0.sub.size, v1.sub.size, win])
		if layout == "rows":
			check(v0.sub.size.x == int(win.x) and v1.position.y > v0.position.y and v0.camera.fov_scale < 1.0, "one above the other, a narrower angle")
		else:
			check(v0.sub.size.y == int(win.y) and v1.position.x > v0.position.x and is_equal_approx(v0.camera.fov_scale, 1.0), "side by side")
		check(v0.sub.find_world_3d() == get_viewport().find_world_3d() and v1.sub.find_world_3d() == get_viewport().find_world_3d(),
			"both views look at the race's own world")
		check(v0.sub.audio_listener_enable_3d and v1.sub.audio_listener_enable_3d, "each view hears the race")
		check(v0.hud.mode == Hud.Mode.VIEW and v1.hud.mode == Hud.Mode.VIEW and race.hud.mode == Hud.Mode.OVERLAY,
			"a Hud in each view, and one over both")
		check(v0.hud.pause_panel == null and race.hud.pause_panel != null and race.hud.pos_num == null and v0.hud.pos_num != null,
			"the views have the counters, the overlay the pause menu")
		check(race.hud_of(a) == v0.hud and race.hud_of(b) == v1.hud and race.hud_of(race.karts[0]) == null, "hud_of: each player's own")
		check(race.drive_card == null, "no HOW TO DRIVE card over the views")
		check(not race.track.env.sdfgi_enabled and not race.track.env.ssr_enabled, "no realtime GI or SSR with two views")
		await _shot("%s_1_intro" % layout)
		# the fly-by skips on confirm
		await _frames(2)
		check(race._phase == "intro" and race.hud.skip_hint.visible, "the fly-by, with SKIP on the overlay")
		await _tap(KEY_SPACE)
		check(race._phase == "count", "Space skips the fly-by (%s)" % race._phase)
		check(v0.camera.mode == RaceCamera.Mode.CHASE and v1.camera.mode == RaceCamera.Mode.CHASE, "both cameras behind their karts")
		# player 2 holds the gas through the count: a rocket start for it alone
		_key(KEY_UP, true)
		await _wait_racing(race)
		check(race.racing, "GO")
		await _physics(2)
		check(b.boost_time > 0.0 and a.boost_time <= 0.0, "player 2 held Up through the count: its rocket start alone (%.2f / %.2f)" % [a.boost_time, b.boost_time])
		check(v0.hud.big.text == "GO!" and v1.hud.big.text == "GO!", "GO! in both views")
		await _shot("%s_2_go" % layout)
		await _physics(40)
		check(b.in_throttle > 0.5 and a.in_throttle == 0.0, "Up: player 2's gas, not player 1's")
		check(b.speed > 3.0 and a.speed < 1.0, "player 2's kart moves, player 1's stands (%.1f / %.1f)" % [b.speed, a.speed])
		_key(KEY_UP, false)
		_key(KEY_W, true)
		_key(KEY_A, true)
		_key(KEY_RIGHT, true)
		await _physics(30)
		check(a.in_throttle > 0.5 and b.in_throttle == 0.0, "W: player 1's gas, not player 2's")
		check(a.in_steer < -0.5 and b.in_steer > 0.5, "A steers player 1 left while Right steers player 2 right (%.1f / %.1f)" % [a.in_steer, b.in_steer])
		_key(KEY_A, false)
		_key(KEY_RIGHT, false)
		await _physics(60)
		check(a.speed > 3.0, "player 1's kart moves (%.1f)" % a.speed)
		await _shot("%s_3_driving" % layout)
		if shots != "":
			print("  2 views: %d frames a second" % Engine.get_frames_per_second())
		# the Huds: each its own kart
		check(v0.hud.pos_num.text == str(a.place) and v1.hud.pos_num.text == str(b.place), "each view's POSITION is its own kart's (%s, %s)" % [v0.hud.pos_num.text, v1.hud.pos_num.text])
		check(v0.hud.speed_num.text != v1.hud.speed_num.text or absf(a.fwd_speed - b.fwd_speed) < 0.5, "each view's MPH is its own kart's")
		check(v0.hud.minimap.kart == a and v1.hud.minimap.kart == b, "each map marks its own kart")
		# a headcrab on player 1's lens: in its view alone; the other view sees one on the driver's head
		check(a.blind(3.0), "a headcrab leaps at player 1")
		await _frames(4)
		await _physics(4)
		var crab := a.face_crab as FaceCrab
		check(crab != null and is_instance_valid(crab) and crab.get_parent() == v0.camera, "it clings to player 1's own camera")
		if crab != null and is_instance_valid(crab):
			var meshes := crab.find_children("*", "VisualInstance3D", true, false)
			var own := not meshes.is_empty()
			for m in meshes:
				own = own and (m as VisualInstance3D).layers == v0.camera.private_layer()
			check(own and (v1.camera.cull_mask & v0.camera.private_layer()) == 0, "...drawn in player 1's view, never in player 2's (%d meshes)" % meshes.size())
			var head: Node3D = crab._head
			check(head != null and is_instance_valid(head) and head.get_parent() == a, "a second one sits on the driver")
			if head != null:
				var hm := head.find_children("*", "VisualInstance3D", true, false)
				var others := not hm.is_empty()
				for m in hm:
					others = others and (m as VisualInstance3D).layers == v0.camera.others_layers()
				check(others and (v1.camera.cull_mask & v0.camera.others_layers()) != 0 and (v0.camera.cull_mask & v0.camera.others_layers()) == 0,
					"...drawn in player 2's view, not in player 1's own")
			await _frames(6)
			await _shot("%s_3b_headcrab" % layout)
			crab._leave()
			await get_tree().create_timer(0.8).timeout
			check(not is_instance_valid(crab) and (head == null or not is_instance_valid(head)), "it lets go: both are gone")
		# items: Enter fires player 2's, E player 1's
		a.give_item("battery", 1)
		b.give_item("battery", 1)
		a.roulette = 0.0
		b.roulette = 0.0
		await _frames(4)
		check(v0.hud.item_box.visible and v1.hud.item_box.visible, "both item boxes show the item")
		# (a kart that is spinning or being rescued uses nothing: the key is pressed until it can)
		for i in 60:
			if b.item == "":
				break
			await _tap(KEY_ENTER)
		check(b.item == "" and a.item == "battery", "Enter uses player 2's item alone (%s / %s)" % [a.item, b.item])
		for i in 60:
			if a.item == "":
				break
			await _tap(KEY_E)
		check(a.item == "", "E uses player 1's (%s)" % a.item)
		# messages go to the right view
		race.on_cave(b, 0)
		await _frames(2)
		check(v1.hud.big.text.begins_with("ANTLION CAVES") and not v0.hud.big.text.begins_with("ANTLION CAVES"), "a message for player 2 shows in its view alone")
		# pause: over both views, with each player's keys
		_key(KEY_W, false)
		await _tap(KEY_ESCAPE)
		check(get_tree().paused and race.hud.pause_panel.visible, "Esc pauses, the menu is on the overlay")
		check(race.hud.controls_panel is SplitControls and race.hud.controls_panel.is_visible_in_tree(), "each player's keys beside it")
		var first: Control = race.hud.pause_panel.get_meta("first")
		check(get_viewport().gui_get_focus_owner() == first, "RESUME RACE has the focus")
		var cp := (race.hud.controls_panel as Control).get_global_rect()
		check(get_viewport().get_visible_rect().encloses(cp), "the keys panel is on the screen (%s)" % cp)
		await _frames(3)
		await _shot("%s_4_pause" % layout)
		await _tap(KEY_ESCAPE)
		check(not get_tree().paused and not race.hud.pause_panel.visible, "Esc again resumes")
		# the finish: each in its own view; the results once both are in
		race._finish(b)
		await _frames(3)
		check(b.finished and v1.camera.mode == RaceCamera.Mode.ORBIT and v0.camera.mode == RaceCamera.Mode.CHASE, "player 2 finished: its camera circles, player 1 races on")
		check(v1.hud.big.text.contains("1ST") and race._phase == "race" and race.hud.results_panel == null, "its place in its view; no results yet (%s)" % v1.hud.big.text)
		await _shot("%s_5_one_finished" % layout)
		race._finish(a)
		await _frames(3)
		check(race._phase == "done" and v0.camera.mode == RaceCamera.Mode.ORBIT, "both in: the race is done")
		check(v0.hud.big.text.contains("FINISH") and v0.hud.big.text.contains("2ND"), "player 1 came second (%s)" % v0.hud.big.text)
		var t0: float = race.race_time
		var ms0 := Time.get_ticks_msec()
		for i in 1500:
			if race.hud.results_panel != null:
				break
			await _physics(1)
		check(race.hud.results_panel != null, "the results come up on the overlay (shown %s, %.1f s of race, %d ms, paused %s)" % [
			race._results_shown, race.race_time - t0, Time.get_ticks_msec() - ms0, get_tree().paused])
		if race.hud.results_panel != null:
			var rows := _labels(race.hud.results_panel)
			var gi := rows.find("Gordon Freeman")
			var ai := rows.find("Alyx Vance")
			check(gi > 0 and ai > 0 and rows[gi - 1] == "P2" and rows[ai - 1] == "P1", "both players are named with their numbers (%s)" % [rows.slice(0, 14)])
			check(get_viewport().gui_get_focus_owner() == null, "RACE AGAIN does not take the focus at once (a player may still be on Enter)")
			await get_tree().create_timer(1.0).timeout
			check(get_viewport().gui_get_focus_owner() == race.hud.results_panel.get_meta("first"), "...and has it a moment later")
			await _shot("%s_6_results" % layout)
		check(InputMap.has_action("p1_accelerate"), "the players' actions live while the race does")

	func _labels(n: Node) -> Array:
		var out := []
		for l in n.find_children("*", "Label", true, false):
			out.append((l as Label).text)
		return out

	## Three and four players: two halves of the keyboard and two pads.
	func _race_many(n: int) -> void:
		print("-- %d players" % n)
		var devs := ["kb1", "kb2", "pad:0", "pad:1"]
		var chars := ["alyx", "gordon", "barney", "eli"]
		var rides := ["buggy", "jalopy", "apc", "dog"]
		var players := []
		for i in n:
			players.append({"dev": devs[i], "character": chars[i], "vehicle": rides[i]})
		var race := await _start(players, "rows")
		check(race != null, "the race for %d starts" % n)
		if race == null:
			return
		check(race.locals.size() == n and race.views.size() == n and race.karts.size() == 8, "%d views, eight karts" % n)
		var win := Vector2(get_window().size)
		var ok := true
		for i in n:
			var v: SplitView = race.views[i]
			ok = ok and absi(v.sub.size.x - int(win.x) / 2) <= 1 and absi(v.sub.size.y - int(win.y) / 2) <= 1
			ok = ok and v.kart == race.locals[i] and v.device == devs[i] and is_equal_approx(v.camera.fov_scale, 1.0)
			ok = ok and race.karts.find(race.locals[i]) == 8 - n + i
		check(ok, "each a quarter of the window, its own kart and device, at the back of the grid in order")
		var frame: SplitView.Frame = race._split_layer.get_node("Frame")
		check((frame._map != null) == (n == 3), "three players: the map and the standings in the free quarter; four: no free quarter")
		await _tap(KEY_SPACE)
		await _wait_racing(race)
		# the third player's pad: its gas moves its kart alone
		var gas := LocalPlayers.events("pad:0", "accelerate")
		if not gas.is_empty():
			_pad_event(gas[0], true)
			await _physics(50)
			var c: Kart = race.locals[2]
			check(c.in_throttle > 0.5 and race.locals[0].in_throttle == 0.0 and race.locals[1].in_throttle == 0.0,
				"pad 1's gas is player 3's alone")
			check(c.speed > 3.0, "player 3's kart moves (%.1f)" % c.speed)
			if n == 4:
				check(race.locals[3].in_throttle == 0.0, "...not player 4's, on the other pad")
			_pad_event(gas[0], false)
		_key(KEY_W, true)
		_key(KEY_UP, true)
		await _physics(60)
		await _shot("%dp_1_driving" % n)
		if shots != "":
			print("  %d views: %d frames a second" % [n, Engine.get_frames_per_second()])
		_key(KEY_W, false)
		_key(KEY_UP, false)
		await _tap(KEY_ESCAPE)
		check(get_tree().paused and race.hud.controls_panel.is_visible_in_tree(), "paused, %d players' keys" % n)
		var cp := (race.hud.controls_panel as Control).get_global_rect()
		check(get_viewport().get_visible_rect().encloses(cp), "the keys panel is on the screen (%s)" % cp)
		await _frames(3)
		await _shot("%dp_2_pause" % n)
		await _tap(KEY_ESCAPE)
		check(not get_tree().paused, "resumed")

	# ---------------------------------------------------------------- the players screen

	func _push(ev: InputEvent) -> void:
		get_viewport().push_input(ev, true)

	## A hand's click: move, press, two frames, release.
	func _click(c: Control) -> void:
		var p := c.get_global_rect().get_center()
		var m := InputEventMouseMotion.new()
		m.position = p
		m.global_position = p
		_push(m)
		await _frames(1)
		for down in [true, false]:
			var b := InputEventMouseButton.new()
			b.position = p
			b.global_position = p
			b.button_index = MOUSE_BUTTON_LEFT
			b.pressed = down
			b.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
			_push(b)
			await _frames(2)

	func _pad_button(device: int, button: JoyButton) -> void:
		for down in [true, false]:
			var e := InputEventJoypadButton.new()
			e.device = device
			e.button_index = button
			e.pressed = down
			e.pressure = 1.0 if down else 0.0
			Input.parse_input_event(e)
			await _frames(3)

	func _named(root: Node, node_name: String) -> Control:
		return root.find_child(node_name, true, false) as Control

	func _open_menu() -> Node:
		get_tree().paused = false
		get_tree().change_scene_to_file("res://scenes/main.tscn")
		for i in 600:
			var cs := get_tree().current_scene
			if cs != null and cs.scene_file_path == "res://scenes/main.tscn" and cs.is_node_ready() and cs.get("items") != null:
				await get_tree().create_timer(1.0).timeout
				return cs
			await _frames(1)
		return null

	func _players_screen() -> void:
		print("-- the players screen")
		Game.settings["demo"] = false
		var menu := await _open_menu()
		check(menu != null, "the main menu is up")
		if menu == null:
			return
		menu._open_setup()
		await _frames(6)
		var setup: RaceSetup = menu.setup
		check(setup != null and setup.split_button != null and setup.split_button.is_visible_in_tree(), "NEW RACE has SPLIT SCREEN")
		if setup == null:
			return
		var screen := get_viewport().get_visible_rect()
		var sb := setup.split_button.get_global_rect()
		var st := setup.start_button.get_global_rect()
		check(screen.encloses(sb) and screen.encloses(st) and not sb.intersects(st) and sb.end.x <= st.position.x,
			"SPLIT SCREEN stands left of START RACE, both on the screen (%s, %s)" % [sb, st])
		await _shot("setup_0_new_race")
		await _click(setup.split_button)
		var ss: SplitSetup = setup.split
		check(ss != null and ss.is_visible_in_tree(), "a click on SPLIT SCREEN opens the players screen")
		if ss == null:
			return
		await _frames(3)
		check(ss.players.size() == 1 and ss.players[0]["dev"] == "kb1", "whoever opened it is player 1, on W A S D (%s)" % [ss.players])
		check(Game.CHARACTERS[ss.players[0]["racer"]]["id"] == "alyx", "...with NEW RACE's racer")
		check(ss.start_button.disabled, "START RACE waits for a second player")
		check(_named(ss, "Join_kb2") != null and _named(ss, "Join_kb1") == null, "the arrows' half can join, W A S D is taken")
		check(get_viewport().gui_get_focus_owner() == null, "nothing under it keeps the focus")
		await _shot("setup_1_one_player")
		# player 2 joins with its own key
		await _tap(KEY_ENTER)
		check(ss.players.size() == 2 and ss.players[1]["dev"] == "kb2", "Enter: the arrows' half joins as player 2")
		check(ss.players[0]["racer"] != ss.players[1]["racer"], "...as another racer")
		check(not ss.start_button.disabled, "two players: START RACE is there")
		check(not ss.players[0]["ready"], "(Enter did not make player 1 ready)")
		# each device picks for its own player
		var r1: int = ss.players[0]["racer"]
		var r2: int = ss.players[1]["racer"]
		await _tap(KEY_RIGHT)
		check(ss.players[1]["racer"] != r2 and ss.players[0]["racer"] == r1, "Right: player 2's racer alone (%s -> %s, player 1 %s -> %s)" % [
			r2, ss.players[1]["racer"], r1, ss.players[0]["racer"]])
		await _tap(KEY_D)
		check(ss.players[0]["racer"] != r1, "D: player 1's racer")
		var v1: int = ss.players[0]["vehicle"]
		var v2: int = ss.players[1]["vehicle"]
		await _tap(KEY_DOWN)
		check(ss.players[1]["vehicle"] != v2 and ss.players[0]["vehicle"] == v1, "Down: player 2's vehicle alone (%s -> %s, player 1 %s -> %s)" % [
			v2, ss.players[1]["vehicle"], v1, ss.players[0]["vehicle"]])
		await _tap(KEY_W)
		check(ss.players[0]["vehicle"] != v1, "W: player 1's vehicle")
		# nobody twice: stepping all the way round never lands on the other's racer
		var clash := false
		for i in Game.CHARACTERS.size() + 2:
			await _tap(KEY_LEFT)
			clash = clash or ss.players[1]["racer"] == ss.players[0]["racer"]
		check(not clash, "player 2 steps round every racer and never onto player 1's")
		# the mouse does the same
		r2 = ss.players[1]["racer"]
		var next := _named(_named(ss, "Player2"), "RacerNext")
		check(next != null and next.is_visible_in_tree(), "player 2's racer has a button either side")
		if next:
			await _click(next)
			check(ss.players[1]["racer"] != r2, "a click on it steps the racer")
		check(screen.encloses(_named(ss, "Player1").get_global_rect()) and screen.encloses(_named(ss, "Free4").get_global_rect()),
			"the four columns are on the screen")
		for pn in ["Player1", "Player2"]:
			var col := _named(ss, pn)
			var inside := true
			for b in col.find_children("*", "Button", true, false):
				inside = inside and col.get_global_rect().grow(1.0).encloses((b as Control).get_global_rect())
			check(inside, "%s: every button is inside its column" % pn)
		await _shot("setup_2_two_players")
		# a pad joins and leaves
		await _pad_button(0, JOY_BUTTON_A)
		check(ss.players.size() == 3 and ss.players[2]["dev"] == "pad:0", "a pad's A: player 3")
		await _pad_button(0, JOY_BUTTON_DPAD_RIGHT)
		check(ss.players[2]["racer"] != ss.players[0]["racer"] and ss.players[2]["racer"] != ss.players[1]["racer"], "its D-pad picks, nobody twice")
		await _shot("setup_3_three_players")
		await _pad_button(0, JOY_BUTTON_B)
		check(ss.players.size() == 2, "its B leaves again")
		# ready: locks the picks, back takes it back
		await _tap(KEY_SPACE)
		check(ss.players[0]["ready"] and not ss.players[1]["ready"], "Space: player 1 is ready, player 2 not yet")
		r1 = ss.players[0]["racer"]
		await _tap(KEY_D)
		check(ss.players[0]["racer"] == r1, "ready: the pick is locked")
		await _tap(KEY_Q)
		check(not ss.players[0]["ready"] and ss.players.size() == 2, "Q takes READY back (and does not leave)")
		await _tap(KEY_SPACE)
		await _shot("setup_4_one_ready")
		# side by side, by a click
		var side: Button = ss._layout_buttons[1]
		await _click(side)
		check(Game.settings.get("split_layout") == "columns", "a click on SIDE BY SIDE: the screen is cut that way")
		var want := [Game.CHARACTERS[ss.players[0]["racer"]]["id"], Game.CHARACTERS[ss.players[1]["racer"]]["id"]]
		var rides := [Game.VEHICLES[ss.players[0]["vehicle"]]["id"], Game.VEHICLES[ss.players[1]["vehicle"]]["id"]]
		# player 2 ready by a click on its READY: everyone is, the race starts
		await _click(_named(_named(ss, "Player2"), "Ready"))
		check(Game.locals.size() == 2 and Game.locals[0]["dev"] == "kb1" and Game.locals[1]["dev"] == "kb2", "everyone ready: the players are set (%s)" % [Game.locals])
		var race: Node = null
		for i in 2400:
			var cs := get_tree().current_scene
			if cs != null and cs.scene_file_path == RACE and cs.is_node_ready() and cs.get("_phase") in ["intro", "count", "race"]:
				race = cs
				break
			await _frames(1)
		check(race != null and race.split and race.locals.size() == 2, "...and the race starts, split")
		if race != null and race.split:
			check(race.locals[0].character_id == want[0] and race.locals[1].character_id == want[1], "with the racers they picked (%s)" % [want])
			check(str(race.locals[0].spec.def.get("id", "")) == rides[0] and str(race.locals[1].spec.def.get("id", "")) == rides[1], "and their vehicles (%s)" % [rides])
			check(race.views[0].sub.size.y > race.views[0].sub.size.x * 0.9, "side by side, as chosen")
		check((Game.settings.get("split_players", []) as Array).size() == 2, "the picks are kept for the next time")
		if race != null:
			race.to_menu()
		# back in the menu: an ordinary race is an ordinary race
		for i in 600:
			var cs := get_tree().current_scene
			if cs != null and cs.scene_file_path == "res://scenes/main.tscn" and cs.is_node_ready() and cs.get("items") != null:
				break
			await _frames(1)
		await get_tree().create_timer(1.0).timeout
		menu = get_tree().current_scene
		check(Game.locals.is_empty(), "back in the menu: no split players left over")
		menu._open_setup()
		await _frames(6)
		setup = menu.setup
		await _click(setup.split_button)
		ss = setup.split
		await _frames(3)
		check(ss != null and ss.players.size() == 1, "SPLIT SCREEN again: player 1 alone")
		# player 1 may leave too, to come back on another device
		await _tap(KEY_Q)
		check(ss.players.is_empty() and _named(ss, "Join_kb1") != null and _named(ss, "Join_kb2") != null,
			"alone, Q leaves: the screen stays, both halves of the keyboard are offered")
		check(ss.start_button.disabled, "nobody: START RACE is off")
		await _click(_named(ss, "Join_kb1"))
		check(ss.players.size() == 1 and ss.players[0]["dev"] == "kb1", "a click on W A S D's line: player 1 again")
		# the mouse alone: a click on a device's line joins it
		var join := _named(ss, "Join_kb2")
		check(join != null, "the arrows' half is offered")
		if join:
			await _click(join)
			check(ss.players.size() == 2 and ss.players[1]["dev"] == "kb2", "a click on its line joins it")
			check(Game.CHARACTERS[ss.players[1]["racer"]]["id"] == want[1], "with the racer it had last time (%s)" % want[1])
		# Esc: back to NEW RACE, and START RACE there is one player's race
		await _tap(KEY_ESCAPE)
		check(setup.split == null and menu.setup == setup, "Esc: back on NEW RACE")
		await _frames(3)
		check(get_viewport().gui_get_focus_owner() == setup.split_button, "SPLIT SCREEN has the focus again")
		# a pad on NEW RACE: left of START RACE is SPLIT SCREEN, A opens it, B comes back
		await _pad_button(0, JOY_BUTTON_DPAD_RIGHT)
		check(get_viewport().gui_get_focus_owner() == setup.start_button, "D-pad right of SPLIT SCREEN: START RACE")
		await _pad_button(0, JOY_BUTTON_DPAD_LEFT)
		check(get_viewport().gui_get_focus_owner() == setup.split_button, "D-pad left of START RACE: SPLIT SCREEN")
		await _pad_button(0, JOY_BUTTON_A)
		ss = setup.split
		check(ss != null and ss.players.size() == 1, "A on it opens the players screen")
		if ss != null:
			await _pad_button(0, JOY_BUTTON_A)
			check(ss.players.size() == 2 and ss.players[1]["dev"] == "pad:0", "A again: the pad joins")
			await _pad_button(0, JOY_BUTTON_B)
			check(ss.players.size() == 1, "B: it leaves")
			await _pad_button(0, JOY_BUTTON_B)
			check(setup.split == null and menu.setup == setup, "B from a pad that is not playing: back on NEW RACE")
			await _frames(3)
		Game.locals = [{"dev": "kb1"}, {"dev": "kb2"}]  # (as if left over)
		await _click(setup.start_button)
		check(Game.locals.is_empty(), "START RACE: one player")
		race = null
		for i in 2400:
			var cs := get_tree().current_scene
			if cs != null and cs.scene_file_path == RACE and cs.is_node_ready() and cs.get("_phase") in ["intro", "count", "race"]:
				race = cs
				break
			await _frames(1)
		check(race != null and not race.split and race.views.is_empty() and race.hud.mode == Hud.Mode.FULL and RaceCamera.views.size() == 1,
			"the ordinary race: one camera, one Hud, no views")
		if race != null:
			check(get_viewport().get_camera_3d() == race.camera and (race.player.controller as PlayerController).prefix == "",
				"the window's own camera, the ordinary controls")
			check(not InputMap.has_action("p1_accelerate"), "no player actions left over")
