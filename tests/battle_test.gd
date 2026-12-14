extends Node
## The battle mode (Battle, BattleStrike, BattleAI) in the Crossfire arena, checked the way it is
## played (keys through Input.parse_input_event, karts on the real arena with the real physics):
##  - units: the arena's entries, the battle's rules in the settings;
##  - the arena as built on this machine (skipped without the built content): its world, its
##    doors, the drive grid and routes over it, spawns, crates, the plan for the map;
##  - a battle: eight karts at the spawns, the Hud's frags, clock, scoreboard and feed, a hit is a
##    frag (and one of its own a frag less), the guard after a hit, the frag limit and the time
##    limit end it, the results;
##  - the air strike: the button's wait, the pad, the sirens' countdown, the doors, the blast on
##    everyone outside and nobody inside, the frags it gives, the wait before the next;
##  - the computer drivers on their own: they get round, score, press the button, take shelter;
##  - the BATTLE screen from the main menu, by real clicks and keys, and the battle it starts.
## Prints each failure and a total; exits 1 on any failure.
## usage: godot --headless --path . res://tests/battle_test.tscn [-- ci] [-- shots <dir>]
##        [-- only arena|rules|strike|bots|split|menu] [-- stats <seconds> [<time scale>]] [-- pit]
##   ci: the units only. shots <dir>: run in a window and save pictures of each step there.
##   stats: eight computer drivers battle for <seconds> and what they did is printed.
##   pit: all eight are put in the button's pit; how long each takes to drive out is printed.

func _ready() -> void:
	var r := Runner.new()
	get_tree().root.add_child.call_deferred(r)
	r.ready.connect(r._run, CONNECT_ONE_SHOT)


class Runner:
	extends Node

	const RACE := "res://scenes/race.tscn"
	const ARENA := "dm_crossfire"

	var failures := 0
	var checks := 0
	var shots := ""
	var ci := false
	var only := ""
	var _saved := {}

	func _init() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS

	func _run() -> void:
		var args := OS.get_cmdline_user_args()
		ci = "ci" in args
		var si := args.find("shots")
		if si >= 0 and si + 1 < args.size():
			shots = args[si + 1]
			DirAccess.make_dir_recursive_absolute(shots)
		var oi := args.find("only")
		only = args[oi + 1] if oi >= 0 and oi + 1 < args.size() else ""
		if DisplayServer.get_name() == "headless":
			get_tree().root.size = Vector2i(1280, 720)
		await _frames(2)
		for key in ["tutorial_seen", "track", "laps", "controls_card", "hazards", "difficulty", "music_volume",
				"character", "vehicle", "demo", "crowds", "arena", "battle_time", "battle_frags"]:
			_saved[key] = Game.settings.get(key)
		if DisplayServer.get_name() != "headless":
			await get_tree().create_timer(1.0).timeout
		Game.settings["tutorial_seen"] = true
		Game.settings["character"] = "alyx"
		Game.settings["vehicle"] = "buggy"
		Game.settings["controls_card"] = false
		Game.settings["difficulty"] = 1
		Game.settings["demo"] = false
		Game.settings["music_volume"] = 0.0
		Game.settings["arena"] = ARENA
		Game.locals = []
		if "pit" in args:
			await _pit()
			_restore()
			get_tree().quit(0)
			return
		var sti := args.find("stats")
		if sti >= 0:
			var secs := float(args[sti + 1]) if sti + 1 < args.size() else 120.0
			var scale := float(args[sti + 2]) if sti + 2 < args.size() and args[sti + 2].is_valid_float() else 1.0
			await _stats(secs, scale)
			_restore()
			get_tree().quit(0)
			return
		_units()
		if ci:
			print("  ci: the units only")
		elif not Game.track_installed(ARENA):
			print("  skip the arena: not built on this machine")
		else:
			if only in ["", "arena"]:
				await _arena()
			if only in ["", "rules"]:
				await _rules()
			if only in ["", "strike"]:
				await _strike()
			if only in ["", "bots"]:
				await _bots()
			if only in ["", "split"]:
				await _split()
			if only in ["", "menu"]:
				await _menu()
		_restore()
		var last := get_tree().current_scene
		if last != null and last.scene_file_path == RACE:
			get_tree().paused = false
			last.queue_free()
			await _frames(3)
		LocalPlayers.clear()
		print("battle_test: %d checks, failures: %d" % [checks, failures])
		get_tree().quit(1 if failures > 0 else 0)

	func _restore() -> void:
		for key in _saved:
			if _saved[key] == null:
				Game.settings.erase(key)
			else:
				Game.settings[key] = _saved[key]
		Game.locals = []
		Game.mode = "race"
		Engine.time_scale = 1.0
		Game.stop_music()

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
		# (on from an ordinary frame, not from inside the draw: a kart moved from in there stays put)
		await get_tree().process_frame
		await get_tree().physics_frame

	func _key(code: Key, down: bool) -> void:
		var e := InputEventKey.new()
		e.physical_keycode = code
		e.keycode = code
		e.pressed = down
		Input.parse_input_event(e)

	func _tap(code: Key) -> void:
		_key(code, true)
		await _frames(2)
		await _physics(3)
		_key(code, false)
		await _frames(2)
		await _physics(3)

	## A gamepad's button, pressed and let go.
	func _pad(b: JoyButton) -> void:
		for down in [true, false]:
			var e := InputEventJoypadButton.new()
			e.button_index = b
			e.pressed = down
			e.device = 1
			Input.parse_input_event(e)
			await _frames(2)

	func _focus() -> Control:
		return get_viewport().gui_get_focus_owner()

	func _focus_text() -> String:
		var f := _focus()
		return (f as Button).text if f is Button else str(f)

	# ---------------------------------------------------------------- units

	func _units() -> void:
		check(not Game.ARENAS.is_empty() and Game.track(ARENA).get("mode") == "battle" and Game.track(ARENA).get("name") == "Crossfire",
			"Crossfire is an arena the game knows")
		check(Game.track("city17_circuit").get("mode", "race") != "battle", "a circuit is no arena")
		check(Game.mode == "race", "an ordinary race unless the BATTLE screen says otherwise")
		check(int(Game.settings.get("battle_time", 0)) in Game.BATTLE_TIMES and int(_saved.get("battle_frags", 15)) in Game.BATTLE_FRAGS,
			"the saved time and frag limits are ones the screen offers")
		check(Battle.GUARD > 0.5 and Battle.SPAWN_GUARD >= Battle.GUARD, "a moment's guard after a hit, a longer one on appearing")

	# ---------------------------------------------------------------- a battle to try things in

	## A battle in the arena, the fly-by skipped, past GO. `demo`: every kart a computer driver.
	func _start(demo := false, time := 180, frags := 15) -> Node:
		Game.locals = []
		Game.test_drive = {}
		Game.mode = "battle"
		Game.settings["arena"] = ARENA
		Game.settings["battle_time"] = time
		Game.settings["battle_frags"] = frags
		Game.settings["demo"] = demo
		get_tree().paused = false
		get_tree().change_scene_to_file(RACE)
		var race: Node = null
		for i in 2400:
			var cs := get_tree().current_scene
			if cs != null and cs.scene_file_path == RACE and cs.is_node_ready() and cs.get("_phase") in ["intro", "count", "race"]:
				race = cs
				break
			await _frames(1)
		if race == null:
			return null
		await _frames(2)
		await _tap(KEY_ENTER)
		for i in 1500:
			if race.racing:
				break
			await _physics(1)
		return race

	## (in the canvas's own coordinates, as the controls' rectangles are)
	func _push(e: InputEvent) -> void:
		get_viewport().push_input(e, true)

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

	## Puts a kart on the arena's floor at a place (a little over it), standing still, nose to `face`.
	func _put(k: Kart, at: Vector3, face := Vector3.FORWARD) -> void:
		k.global_transform = Transform3D(Basis.looking_at(face, Vector3.UP), at + Vector3.UP * 0.7)
		k.linear_velocity = Vector3.ZERO
		k.angular_velocity = Vector3.ZERO
		k.state = Kart.State.NORMAL
		k.guard_time = 0.0
		k.star_time = 0.0

	## A computer driver that does nothing (its kart stays where the test puts it).
	class Sitter:
		extends RefCounted
		func drive(k: Kart, _delta: float) -> void:
			k.in_throttle = 0.0
			k.in_brake = 1.0
			k.in_steer = 0.0
			k.in_drift = false
			k.in_item = false

	func _sit(race: Node, but: Array = []) -> void:
		for k: Kart in race.karts:
			if not (k in but) and k != race.player:
				k.controller = Sitter.new()

	# ---------------------------------------------------------------- the arena

	func _arena() -> void:
		print("-- the arena")
		var race := await _start()
		check(race != null and race.battle != null, "a battle starts in the arena")
		if race == null or race.battle == null:
			return
		var b: Battle = race.battle
		var data: Dictionary = race.track.data
		check(race.track.is_bsp and race.track.bsp != null and str(data.get("mode")) == "battle", "the track is the converted map, marked as an arena")
		check(race.track.gantry == null and race.track.hazards != null and race.track.hazards.list.is_empty(), "no start arch and no track hazards in it")
		check(Rescuer.kind_of(race.track) == "teleport", "a Black Mesa teleport rescues there")
		check(race.karts.size() == 8 and race.player.is_player and race.player.controller is PlayerController, "eight karts, one the player's")
		var bots := 0
		var apart := INF
		var floored := 0
		for k: Kart in race.karts:
			bots += 1 if k.controller is BattleAI else 0
			check(k.battle == b, "%s is in the battle" % k.character_id)
			for o: Kart in race.karts:
				if o != k:
					apart = minf(apart, race.track.spawn_transform(race.karts.find(k)).origin.distance_to(race.track.spawn_transform(race.karts.find(o)).origin))
			var near := b.node_near(k.global_position)
			floored += 1 if near >= 0 and b.nav_pos[near].distance_to(k.global_position) < 6.0 else 0
		check(bots == 7, "seven computer drivers of the arena's kind (%d)" % bots)
		check(apart > 12.0, "the start places are well apart (%.0f m the nearest two)" % apart)
		check(floored == 8, "every kart is on the drive grid (%d)" % floored)
		# the grid
		var n := b.nav_pos.size()
		check(n == int(data["nav"]["nodes"]) and n > 5000 and b.nav.get_point_count() == n, "the drive grid is loaded (%d nodes)" % n)
		var st := b.strike
		check(st != null, "the arena has its air strike")
		if st == null:
			return
		var from: Vector3 = race.track.spawn_transform(0).origin
		var way := b.route(from, st.pad)
		var gap := 0.0
		for i in way.size() - 1:
			gap = maxf(gap, way[i].distance_to(way[i + 1]))
		check(way.size() > 20 and gap < 2.2 and way[way.size() - 1].distance_to(st.pad) < 2.0,
			"a way over the grid from a start place to the strike's button (%d points, no step over %.1f m)" % [way.size(), gap])
		var free_min := INF
		for i in n:
			free_min = minf(free_min, b.nav_free[i])
		check(free_min >= 1.4, "no node closer than a kart's half width to a wall (%.1f m)" % free_min)
		check(not b.shelter.is_empty() and st.safe(st.pad + Vector3.UP) and not st.safe(from + Vector3.UP),
			"the button is under shelter, a start place in the yard is not (%d sheltered nodes)" % b.shelter.size())
		# doors
		var shelters := 0
		var covers := 0
		for d in st.doors:
			var body := d["body"] as AnimatableBody3D
			var shapes := 0
			for c in body.get_children():
				shapes += 1 if c is CollisionShape3D else 0
			check(shapes > 0 and body.collision_layer == Game.LAYER_WORLD, "%s is solid" % body.name)
			if d["role"] == "shelter":
				shelters += 1
				check(is_equal_approx(float(d["a"]), 1.0) and (d["open"] as Vector3).length() > 2.0, "%s stands open, a travel of %.1f m" % [body.name, (d["open"] as Vector3).length()])
			else:
				covers += 1
				check(is_equal_approx(float(d["a"]), 0.0), "the button's cover is shut")
		check(shelters == 3 and covers == 1, "the bunker's three doors and the button's cover (%d, %d)" % [shelters, covers])
		# crates and spawns
		var on_grid := 0
		for box in race.track.item_boxes:
			var j := b.node_near(box.global_position)
			on_grid += 1 if j >= 0 and b.nav_pos[j].distance_to(box.global_position) < 2.5 and b.nav_free[j] >= 2.5 else 0
		check(race.track.item_boxes.size() >= 16 and on_grid == race.track.item_boxes.size(), "the supply crates stand on the grid with room round them (%d of %d)" % [on_grid, race.track.item_boxes.size()])
		check(is_equal_approx(race.track.item_boxes[0].respawn, Battle.CRATE_BACK), "a smashed crate takes longer to come back than in a race")
		check(b.spawns.size() >= 10, "places to appear at (%d)" % b.spawns.size())
		# the Hud
		var hud: Hud = race.hud
		var title := ""
		for c in hud.lap_num.get_parent().get_children():
			if c is Label and (c as Label).text in ["FRAGS", "LAP"]:
				title = (c as Label).text
		check(title == "FRAGS", "the LAP box counts FRAGS (%s)" % title)
		if hud.minimap._pts.is_empty():
			hud.minimap._prepare()
		check(hud.minimap._plan != null and hud.minimap._plan_rect.size.x > 20.0, "the map is the arena's plan")
		var pm: Vector2 = hud.minimap._map(race.player.global_position)
		check(hud.minimap._plan_rect.grow(2.0).has_point(pm), "the player's blip is on it (%s in %s)" % [pm, hud.minimap._plan_rect])
		check(hud.feed_box != null and hud.time_lbl.text.begins_with("3:0") or hud.time_lbl.text.begins_with("2:5"), "the clock starts at the time limit (%s)" % hud.time_lbl.text)
		await _shot("arena_1_start")
		# real driving: W moves the player's kart over the arena's floor
		var me: Kart = race.player
		var y0 := me.global_position.y
		var ahead: Dictionary = race.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(
			me.global_position + Vector3.UP, me.global_position + Vector3.UP - me.global_basis.z * 60.0, Game.LAYER_WORLD))
		var room_ahead: float = me.global_position.distance_to(ahead["position"]) if not ahead.is_empty() else 60.0
		_key(KEY_W, true)
		var fastest := 0.0
		for i in 240:
			await _physics(1)
			fastest = maxf(fastest, me.speed)
		_key(KEY_W, false)
		check(fastest > 6.0, "W drives the player's kart (%.0f m/s at most; %.0f m of room ahead of its start place, grounded %s, throttle %.1f)" % [
			fastest, room_ahead, me.grounded, me.in_throttle])
		check(room_ahead > 14.0, "its start place faces open ground (%.0f m)" % room_ahead)
		check(absf(me.global_position.y - y0) < 6.0 and me.state == Kart.State.NORMAL, "on the arena's floor, not through it")
		await _shot("arena_2_driving")
		# out in the yard, nose to the bunker (a picture of the place)
		var far := st.pad
		for q in race.track.path.center:
			if q.distance_to(st.pad) > far.distance_to(st.pad):
				far = q
		var to_bunker := st.pad - far
		to_bunker.y = 0.0
		_put(me, far, to_bunker)
		await _physics(90)
		check(not st.safe(me.global_position + Vector3.UP) and me.grounded, "the yard is open ground, under the strike")
		await _shot("arena_3_yard")
		# an item by its key
		me.give_item("battery")
		me.roulette = 0.0
		await _tap(KEY_E)
		check(me.boost_time > 0.0 and me.last_item == "battery", "E uses the item (a battery's boost)")
		# a rescue puts a kart at a spawn, guarded
		_put(me, st.pad)
		await _physics(10)
		var state_before: int = me.state
		me.start_respawn()
		var state_after: int = me.state
		var waited := 0
		# (the rescuer's flight goes by the frames drawn: with the PC busy it takes many more ticks)
		for i in 2400:
			await _physics(1)
			waited += 1
			if me.state == Kart.State.NORMAL:
				break
		var nearest := INF
		for sp in b.spawns:
			nearest = minf(nearest, sp.origin.distance_to(me.global_position))
		check(me.state == Kart.State.NORMAL and nearest < 4.0, "the rescuer puts the kart at one of the spawns (%.1f m off; state %d before the call, %d after it, %d now, %d ticks, %.1f m from the pad)" % [
			nearest, state_before, state_after, me.state, waited, me.global_position.distance_to(st.pad)])
		check(me.guard_time > 0.5, "guarded for a moment there")

	# ---------------------------------------------------------------- the rules

	func _rules() -> void:
		print("-- the rules")
		var race := await _start(false, 120, 3)
		check(race != null and race.battle != null, "a battle to three frags starts")
		if race == null or race.battle == null:
			return
		var b: Battle = race.battle
		var me: Kart = race.player
		var hud: Hud = race.hud
		_sit(race)
		var a: Kart = race.karts[0]
		var c: Kart = race.karts[1]
		check(b.started and not b.over and b.frag_limit == 3 and is_equal_approx(b.time_limit, 120.0), "the clock runs from GO, with the screen's limits")
		check(b.score(me) == 0 and b.order().size() == 8, "nobody has a frag yet")
		# a hit is a frag
		await _physics(30)
		a.spin_out(me)
		await _physics(2)
		check(b.score(me) == 1 and int(b.deaths[a]) == 1, "the player's hit on another racer: a frag")
		check(a.guard_time > 1.0, "whoever was hit is guarded for a moment")
		a.spin_out(me)
		a.tumble(me, Vector3.UP * a.mass)
		await _physics(2)
		check(b.score(me) == 1, "...and can not be hit again meanwhile")
		await _frames(3)
		check(hud.lap_num.text == "1" and hud.lap_of.text == "/3", "the FRAGS box reads 1 of 3 (%s%s)" % [hud.lap_num.text, hud.lap_of.text])
		check(hud.flair_lbl.visible and hud.flair_lbl.text.begins_with("FRAG!"), "FRAG! under the big message (%s)" % hud.flair_lbl.text)
		var line := (hud.feed_box.get_child(0) as Label)
		check(line.visible and line.text.contains("»") and line.text.begins_with("ALYX"), "the feed says who hit whom (%s)" % line.text)
		check(me.place == 1 and (hud.standings.get_child(0).get_child(0) as Label).text.strip_edges().begins_with("1"), "the player leads the scoreboard")
		await _shot("rules_1_frag")
		# its own hit takes one away; a hit by nobody changes nobody's score
		c.spin_out(c)
		await _physics(2)
		check(b.score(c) == -1 and int(b.deaths[c]) == 1, "a hit a racer does itself: a frag less")
		var before := b.score(me)
		race.karts[2].spin_out(null)
		await _physics(2)
		check(b.score(me) == before and int(b.deaths[race.karts[2]]) == 1, "a hit by nobody is nobody's frag")
		me.spin_out(a)
		await _physics(2)
		await _frames(2)
		check(b.score(a) == 1 and hud.flair_lbl.text.begins_with("HIT BY"), "hit by another racer: HIT BY (%s)" % hud.flair_lbl.text)
		# the frag limit ends it
		await get_tree().create_timer(Battle.GUARD + 0.3, false).timeout
		a.spin_out(me)
		await _physics(2)
		check(b.score(me) == 2 and not b.over, "two of three: still on")
		await get_tree().create_timer(Battle.GUARD + 0.3, false).timeout
		a.spin_out(me)
		await _physics(3)
		check(b.over and race._phase == "done", "the third frag ends the battle")
		var done := 0
		for k: Kart in race.karts:
			done += 1 if k.finished and k.state == Kart.State.FINISHED else 0
		check(done == 8 and me.place == 1, "every kart is done, the player first")
		await _frames(3)
		check(hud.big.text == "YOU WIN!", "YOU WIN! (%s)" % hud.big.text)
		check(race.camera.mode == RaceCamera.Mode.ORBIT, "the camera circles the winner")
		await _shot("rules_2_win")
		for i in 900:
			await _physics(1)
			if hud.results_panel != null:
				break
		check(hud.results_panel != null, "then the results")
		var texts := []
		if hud.results_panel:
			for l in hud.results_panel.find_children("*", "Label", true, false):
				texts.append((l as Label).text)
		check("BATTLE RESULTS" in texts and "FRAGS" in texts and "TIMES HIT" in texts and "Alyx Vance" in texts, "BATTLE RESULTS with the frags and the times hit")
		var again: Button = hud.results_panel.get_meta("first") if hud.results_panel else null
		check(again != null and again.text == "BATTLE AGAIN" and get_viewport().gui_get_focus_owner() == again, "BATTLE AGAIN has the focus")
		await _shot("rules_3_results")
		# BATTLE AGAIN, by its key: another battle
		await _tap(KEY_ENTER)
		race = null
		for i in 2400:
			var cs := get_tree().current_scene
			if cs != null and cs.scene_file_path == RACE and cs.is_node_ready() and cs.get("battle") != null and cs.get("_phase") in ["intro", "count", "race"]:
				race = cs
				break
			await _frames(1)
		check(race != null and Game.mode == "battle", "Enter on BATTLE AGAIN: a new battle")
		if race == null:
			return
		await _frames(2)
		await _tap(KEY_ENTER)
		for i in 1500:
			if race.racing:
				break
			await _physics(1)
		b = race.battle
		_sit(race)
		# the last half minute, and the time limit
		b.time_left = Battle.HURRY + 0.3
		await _physics(60)
		await _frames(2)
		check(is_equal_approx(Game.music_rate, race.FINAL_LAP_RATE) and race.hud.big.text == "30 SECONDS", "thirty seconds left: the music picks up (%s)" % race.hud.big.text)
		race.karts[3].spin_out(race.karts[4])
		await _physics(2)
		b.time_left = 0.2
		await _physics(60)
		await _frames(3)
		check(b.over and b.order()[0] == race.karts[4], "the time is up: the most frags wins")
		check(race.hud.big.text.ends_with("WINS") and is_equal_approx(Game.music_rate, 1.0), "the Hud names the winner (%s)" % race.hud.big.text)
		# QUIT TO MAIN MENU leaves the battle mode behind
		race.to_menu()
		await _frames(20)
		check(Game.mode == "race", "back in the menu the next race is a race again")

	# ---------------------------------------------------------------- the air strike

	func _strike() -> void:
		print("-- the air strike")
		var race := await _start(false, 300, 0)
		check(race != null and race.battle != null and race.battle.strike != null, "a battle with no frag limit starts")
		if race == null or race.battle == null or race.battle.strike == null:
			return
		var b: Battle = race.battle
		var st: BattleStrike = b.strike
		var me: Kart = race.player
		var hud: Hud = race.hud
		_sit(race)
		check(st.state == BattleStrike.State.CHARGING and st.seconds_to_ready() > st.first - 3.0, "the button does not work yet (%.0f s to go)" % st.seconds_to_ready())
		check(not st.press(me), "pressing it now does nothing")
		var cover: Dictionary = {}
		var doors: Array = []
		for d in st.doors:
			if d["role"] == "cover":
				cover = d
			else:
				doors.append(d)
		# quicker times for the test
		st.first = 1.5
		st.close_at = 2.0
		st.blast_at = 5.0
		st.open_at = 8.0
		st.again = 3.0
		# three in the yard, one in the shelter with the player
		var yard: Array[Kart] = [race.karts[0], race.karts[1], race.karts[2]]
		var inside: Kart = race.karts[3]
		var spot := 0
		for i in b.nav_pos.size():
			if b.nav_free[i] > 8.0 and not st.safe(b.nav_pos[i] + Vector3.UP) and spot < 3 and i % 97 == 0:
				_put(yard[spot], b.nav_pos[i])
				spot += 1
		check(spot == 3, "three karts stand out in the yard")
		# (sheltered, but well off the pad: a kart standing on it would press the button)
		var nook := st.pad
		for i in b.shelter:
			var d := b.nav_pos[i].distance_to(st.pad)
			if d > 16.0 and d < 34.0 and b.nav_free[i] >= 3.0:
				nook = b.nav_pos[i]
				break
		check(nook != st.pad, "the shelter has room away from the button")
		_put(inside, nook)
		await get_tree().create_timer(2.2, false).timeout
		check(st.state == BattleStrike.State.READY, "after its wait the button works")
		await _frames(2)
		check(st._label.text.contains("DRIVE IN") and hud._notice.visible and hud._notice_lbl.text.contains("AIR STRIKE READY"), "the pad and the Hud say so (%s)" % hud._notice_lbl.text)
		var ls := hud._notice_lbl.label_settings
		check(ls.font.get_string_size(hud._notice_lbl.text, HORIZONTAL_ALIGNMENT_LEFT, -1, ls.font_size).x <= hud._notice.size.x,
			"the line fits its box (%d px type)" % ls.font_size)
		await get_tree().create_timer(BattleStrike.DOOR_TIME + 0.3, false).timeout
		check(not cover.is_empty() and float(cover["a"]) > 0.95, "the button's cover has opened")
		await _shot("strike_1_ready")
		# the player drives onto the pad, over the floor it stands on
		var run_up := st.pad
		for i in b.nav_pos.size():
			var q := b.nav_pos[i]
			var d := Vector2(q.x - st.pad.x, q.z - st.pad.z).length()
			if absf(q.y - st.pad.y) < 0.25 and d > 9.0 and d < 11.0 and b.nav_free[i] >= 3.0:
				run_up = q
				break
		check(run_up != st.pad, "level floor leads up to the pad")
		var face := st.pad - run_up
		face.y = 0.0
		_put(me, run_up, face)
		_key(KEY_W, true)
		for i in 600:
			await _physics(1)
			if i % 60 == 0 and "debug" in OS.get_cmdline_user_args():
				print("    dbg t=%d pos %s (pad %s, run-up %s) v %.1f throttle %.1f state %d grounded %s up %.2f" % [i, me.global_position.round(), st.pad.round(), run_up.round(), me.speed, me.in_throttle, me.state, me.grounded, me.global_basis.y.y])
			if st.state == BattleStrike.State.CALLED:
				break
		_key(KEY_W, false)
		check(st.state == BattleStrike.State.CALLED and st.by == me, "the player's kart on the pad: the strike is called")
		await _frames(2)
		check(hud.big.text == "AIR STRIKE!", "AIR STRIKE! across the screen (%s)" % hud.big.text)
		check(hud._notice_lbl.text.contains("AIR STRIKE IN") and hud._notice_lbl.text.contains("SHELTERED"), "the Hud counts down, and says the player is sheltered (%s)" % hud._notice_lbl.text)
		check(st.notice_for(yard[0])[0].contains("TO THE BUNKER") and bool(st.notice_for(yard[0])[2]), "a racer in the yard is told to get to the bunker")
		var sirens := 0
		for sp in st._sirens:
			sirens += 1 if sp.playing else 0
		check(st._sirens.is_empty() or sirens > 0 or st._sirens[0].stream == null, "the sirens sound (%d of %d)" % [sirens, st._sirens.size()])
		check(float(doors[0]["a"]) > 0.95 and not st.sealed(), "the bunker's doors are still open")
		await _shot("strike_2_called")
		# the doors come down
		for i in 600:
			await _physics(1)
			if st.sealed():
				break
		await get_tree().create_timer(BattleStrike.DOOR_TIME + 0.4, false).timeout
		var shut := 0
		for d in doors:
			shut += 1 if float(d["a"]) < 0.02 else 0
		check(shut == doors.size() and st.sealed(), "then the bunker's doors are shut (%d of %d)" % [shut, doors.size()])
		# (a ray through the main doorway now stops at the door)
		var mid: Dictionary = doors[0]
		for d in doors:
			if (d["box"] as AABB).size.x > (mid["box"] as AABB).size.x and (d["box"] as AABB).size.y > 3.0:
				mid = d
		var c := (mid["box"] as AABB).get_center()
		var across := Vector3(0, 0, 1) if (mid["box"] as AABB).size.x > (mid["box"] as AABB).size.z else Vector3(1, 0, 0)
		var hit: Dictionary = race.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(c - across * 6.0, c + across * 6.0, Game.LAYER_WORLD))
		check(not hit.is_empty() and hit["collider"] == mid["body"], "a shut door is a wall")
		await _shot("strike_3_sealed")
		# the blast
		var frags0 := b.score(me)
		for i in 900:
			await _physics(1)
			if st.blasted:
				break
		await _physics(3)
		var thrown := 0
		for k in yard:
			thrown += 1 if k.state == Kart.State.TUMBLE else 0
		check(st.blasted and thrown == 3, "the blast throws every kart in the yard (%d of 3)" % thrown)
		check(inside.state == Kart.State.NORMAL and me.state == Kart.State.NORMAL, "and nobody in the shelter")
		check(b.score(me) >= frags0 + 3, "a frag each for whoever pressed the button (%d)" % (b.score(me) - frags0))
		await _frames(2)
		check(hud.feed_box.get_child(0).visible, "the feed lists them")
		await _shot("strike_4_blast")
		# the doors open, and the button waits again
		for i in 900:
			await _physics(1)
			if st.state == BattleStrike.State.CHARGING:
				break
		await get_tree().create_timer(BattleStrike.DOOR_TIME + 0.4, false).timeout
		var open := 0
		for d in doors:
			open += 1 if float(d["a"]) > 0.98 else 0
		check(st.state != BattleStrike.State.CALLED and open == doors.size(), "the doors open again (%d of %d)" % [open, doors.size()])
		check(st.used == 1, "one strike so far")
		# whoever presses it and stays outside loses a frag to its own strike
		for i in 900:
			await _physics(1)
			if st.state == BattleStrike.State.READY:
				break
		var fool: Kart = yard[0]
		for k in yard:
			_put(k, k.global_position)
		var f0 := b.score(fool)
		var hit0 := {}
		for k: Kart in race.karts:
			hit0[k] = int(b.deaths[k])
		check(st.press(fool), "a racer in the yard gets the strike called (pressed for it)")
		for i in 1200:
			await _physics(1)
			if st.blasted:
				break
		await _physics(3)
		var others := 0
		for k: Kart in race.karts:
			if k != fool:
				others += int(b.deaths[k]) - int(hit0[k])
		check(int(b.deaths[fool]) - int(hit0[fool]) == 1 and others >= 2, "left outside, it is caught by its own strike (with %d others)" % others)
		check(b.score(fool) == f0 + others - 1, "which costs it a frag of the %d it made: %d" % [others, b.score(fool) - f0])

	# ---------------------------------------------------------------- the computer drivers

	func _bots() -> void:
		print("-- the computer drivers")
		var race := await _start(true, 300, 0)
		check(race != null and race.battle != null, "a battle of computer drivers starts")
		if race == null or race.battle == null:
			return
		var b: Battle = race.battle
		var st := b.strike
		st.first = 8.0
		Engine.time_scale = 2.0
		Engine.max_physics_steps_per_frame = 64
		var start := {}
		var last := {}
		var drove := {}
		for k: Kart in race.karts:
			last[k] = k.global_position
			drove[k] = 0.0
		var t0: float = race.race_time
		var called := false
		var sheltered := -1
		# (75 s of the battle; the first strike is waited for and out to its blast, 150 s at most: when
		# a computer driver gets to the button is a matter of where the crates sent it)
		while race.race_time - t0 < 75.0 or (sheltered < 0 and race.race_time - t0 < 150.0):
			await _physics(1)
			for k: Kart in race.karts:
				if k.state != Kart.State.RESPAWN:
					drove[k] += k.global_position.distance_to(last[k])
				last[k] = k.global_position
			called = called or st.state == BattleStrike.State.CALLED
			if st.blasted and sheltered < 0:
				sheltered = 0
				for k: Kart in race.karts:
					sheltered += 1 if st.safe(k.global_position + Vector3.UP * 0.8) else 0
		Engine.time_scale = 1.0
		var least := INF
		var total := 0
		var rescues := 0
		for k: Kart in race.karts:
			least = minf(least, drove[k])
			total += maxi(b.score(k), 0)
			rescues += k.respawns
		check(least > 250.0, "every one of them gets round (the least drove %.0f m in 75 s)" % least)
		check(total >= 4, "they score (%d frags)" % total)
		check(rescues <= 6, "and seldom need the rescuer (%d rescues)" % rescues)
		check(called, "one of them calls the air strike when its button works")
		# (how many are in the bunker at one blast is a matter of where the sirens found them: 2 to 5 of
		# 8 in eight runs of this part, and once 1. "Some" is one or more; `-- stats` prints the numbers)
		check(sheltered >= 1, "and some take shelter (%d of 8 at the blast)" % sheltered)
		await _shot("bots_1")

	# ---------------------------------------------------------------- two players on one PC

	func _split() -> void:
		print("-- a battle for two on one PC")
		Game.test_drive = {}
		Game.mode = "battle"
		Game.settings["arena"] = ARENA
		Game.settings["battle_time"] = 120
		Game.settings["battle_frags"] = 15
		Game.settings["demo"] = false
		Game.locals = [{"dev": "kb1", "character": "alyx", "vehicle": "buggy"}, {"dev": "kb2", "character": "gordon", "vehicle": "jalopy"}]
		get_tree().paused = false
		get_tree().change_scene_to_file(RACE)
		var race: Node = null
		for i in 2400:
			var cs := get_tree().current_scene
			if cs != null and cs.scene_file_path == RACE and cs.is_node_ready() and cs.get("_phase") in ["intro", "count", "race"] and cs.get("split") == true:
				race = cs
				break
			await _frames(1)
		check(race != null and race.battle != null and race.views.size() == 2, "a battle for two starts, a view each")
		if race == null or race.battle == null:
			Game.locals = []
			return
		await _frames(2)
		await _tap(KEY_SPACE)
		for i in 1500:
			if race.racing:
				break
			await _physics(1)
		var b: Battle = race.battle
		var p1: Kart = race.locals[0]
		var p2: Kart = race.locals[1]
		_sit(race, [p1, p2])
		var h1: Hud = race.views[0].hud
		var h2: Hud = race.views[1].hud
		check(p1.battle == b and p2.battle == b and p1.controller is PlayerController and p2.controller is PlayerController, "both players are in it, on their own keys")
		check(h1.feed_box != null and h2.feed_box != null and h1.minimap != null, "each view has the battle's Hud")
		# W is player 1's, Up player 2's
		_key(KEY_UP, true)
		await _physics(60)
		check(p2.in_throttle > 0.5 and p1.in_throttle == 0.0, "Up drives player 2 alone")
		_key(KEY_UP, false)
		# player 2 hits player 1
		await _physics(10)
		p1.spin_out(p2)
		await _physics(2)
		await _frames(3)
		check(b.score(p2) == 1 and b.score(p1) == 0, "player 2's hit on player 1: a frag for player 2")
		check(h2.lap_num.text == "1" and h1.lap_num.text == "0", "each view counts its own player's frags (%s, %s)" % [h1.lap_num.text, h2.lap_num.text])
		check(h2.flair_lbl.visible and h2.flair_lbl.text.begins_with("FRAG!") and h1.flair_lbl.text.begins_with("HIT BY"),
			"FRAG! in player 2's view, HIT BY in player 1's (%s / %s)" % [h2.flair_lbl.text, h1.flair_lbl.text])
		await _shot("split_1_frag")
		# the time is up
		b.time_left = 0.2
		await _physics(60)
		await _frames(3)
		check(b.over and h2.big.text == "YOU WIN!" and h1.big.text.ends_with("WINS"), "the time is up: each view says who won (%s / %s)" % [h1.big.text, h2.big.text])
		for i in 900:
			await _physics(1)
			if race.hud.results_panel != null:
				break
		var texts := []
		if race.hud.results_panel:
			for l in race.hud.results_panel.find_children("*", "Label", true, false):
				texts.append((l as Label).text)
		check("BATTLE RESULTS" in texts and "P1" in texts and "P2" in texts, "the results mark both players")
		await _shot("split_2_results")
		Game.locals = []

	# ---------------------------------------------------------------- the BATTLE screen

	func _menu() -> void:
		print("-- the BATTLE screen")
		Game.settings["demo"] = false
		Game.mode = "race"
		get_tree().paused = false
		get_tree().change_scene_to_file("res://scenes/main.tscn")
		var menu: Node = null
		for i in 600:
			var cs := get_tree().current_scene
			if cs != null and cs.scene_file_path == "res://scenes/main.tscn" and cs.is_node_ready() and cs.get("items") != null:
				menu = cs
				break
			await _frames(1)
		check(menu != null, "the main menu is up")
		if menu == null:
			return
		await _frames(10)
		var item: Button = null
		for c in menu.items.get_children():
			if c is Button and (c as Button).text == "BATTLE":
				item = c
		check(item != null and menu.items.get_child(1) == item and (menu.items.get_child(0) as Button).text == "NEW RACE", "BATTLE stands under NEW RACE")
		var screen := get_viewport().get_visible_rect()
		var lowest := menu.items.get_child(menu.items.get_child_count() - 1) as Control
		check(screen.encloses(lowest.get_global_rect()) and screen.encloses(item.get_global_rect()), "the whole menu is on the screen")
		await _shot("menu_0_main")
		if item == null:
			return
		await _click(item)
		await _frames(6)
		var setup: RaceSetup = menu.setup
		check(setup != null and setup.battle and Game.mode == "battle", "a click on it opens the BATTLE screen")
		if setup == null:
			return
		var card := setup.find_child("Track_" + ARENA, true, false) as Button
		check(card != null and card.button_pressed and not card.disabled, "Crossfire is picked")
		check(setup.start_button.text == "START BATTLE" and not setup.start_button.disabled, "START BATTLE")
		check(setup.track_desc.text.contains("air strike"), "its description is shown")
		check(screen.encloses(setup.start_button.get_global_rect()) and screen.encloses(card.get_global_rect()), "everything on the screen")
		# with a gamepad: the D-pad reaches the arena, every row of the rules and the bottom row; A picks
		var diffs: Array = Game.DIFFICULTIES.map(func(x: Dictionary) -> String: return str(x["name"]))
		var times: Array = Game.BATTLE_TIMES.map(func(sec: int) -> String: return "%d MIN" % (sec / 60))
		var limits: Array = Game.BATTLE_FRAGS.map(func(n: int) -> String: return str(n) if n > 0 else "NONE")
		setup.focus_default()
		await _frames(2)
		check(_focus() == setup.start_button, "pad: START BATTLE has the focus (%s)" % _focus_text())
		await _pad(JOY_BUTTON_DPAD_UP)
		check(_focus() == card, "pad: up from START BATTLE is the arena's card (%s)" % _focus_text())
		await _pad(JOY_BUTTON_DPAD_LEFT)
		check(_focus_text() in limits + times + diffs, "pad: left of the card are the rules (%s)" % _focus_text())
		for i in 2:
			if not _focus_text() in diffs:
				await _pad(JOY_BUTTON_DPAD_UP)
		check(_focus_text() in diffs, "pad: up to the DIFFICULTY row (%s)" % _focus_text())
		await _pad(JOY_BUTTON_DPAD_DOWN)
		var on_time := _focus_text()
		check(on_time in times, "pad: down is the TIME LIMIT row (%s)" % on_time)
		if on_time in times:
			# (along its row, away from the end it is at)
			await _pad(JOY_BUTTON_DPAD_LEFT if times.find(on_time) == times.size() - 1 else JOY_BUTTON_DPAD_RIGHT)
			check(_focus_text() in times and _focus_text() != on_time, "pad: left and right walk the row (%s)" % _focus_text())
			on_time = _focus_text()
			await _pad(JOY_BUTTON_A)
			check(on_time in times and int(Game.settings["battle_time"]) == int(Game.BATTLE_TIMES[times.find(on_time)]) and (_focus() as Button).button_pressed,
				"pad: A picks the time limit under the focus (%s: %s)" % [on_time, Game.settings["battle_time"]])
		await _pad(JOY_BUTTON_DPAD_DOWN)
		var on_frags := _focus_text()
		check(on_frags in limits, "pad: down again is the FRAG LIMIT row (%s)" % on_frags)
		if on_frags in limits:
			await _pad(JOY_BUTTON_DPAD_RIGHT if limits.find(on_frags) == 0 else JOY_BUTTON_DPAD_LEFT)
			on_frags = _focus_text()
			await _pad(JOY_BUTTON_A)
			check(on_frags in limits and int(Game.settings["battle_frags"]) == int(Game.BATTLE_FRAGS[limits.find(on_frags)]),
				"pad: A picks the frag limit under the focus (%s: %s)" % [on_frags, Game.settings["battle_frags"]])
		await _pad(JOY_BUTTON_DPAD_DOWN)
		check(_focus() in [setup.start_button, setup.split_button, setup.back_button], "pad: and down is the bottom row (%s)" % _focus_text())
		# the limits, by clicks
		var five: Button = null
		var none: Button = null
		for bt in setup.find_children("*", "Button", true, false):
			if (bt as Button).text == "5 MIN":
				five = bt
			if (bt as Button).text == "NONE":
				none = bt
		check(five != null and none != null, "the time and frag limits are there to pick")
		if five and none:
			await _click(five)
			await _click(none)
			check(int(Game.settings["battle_time"]) == 300 and int(Game.settings["battle_frags"]) == 0, "5 MIN and NONE are taken (%s, %s)" % [Game.settings["battle_time"], Game.settings["battle_frags"]])
		await _shot("menu_1_battle")
		await _click(setup.start_button)
		var race: Node = null
		for i in 2400:
			var cs := get_tree().current_scene
			if cs != null and cs.scene_file_path == RACE and cs.is_node_ready() and cs.get("_phase") in ["intro", "count", "race"]:
				race = cs
				break
			await _frames(1)
		check(race != null and race.battle != null and is_equal_approx(race.battle.time_limit, 300.0) and race.battle.frag_limit == 0,
			"START BATTLE starts a battle with those limits")
		if race == null:
			return
		await _frames(30)
		await _shot("menu_2_intro")
		race.to_menu()
		await _frames(20)
		# NEW RACE is still a race
		menu = get_tree().current_scene
		for i in 600:
			menu = get_tree().current_scene
			if menu != null and menu.scene_file_path == "res://scenes/main.tscn" and menu.is_node_ready() and menu.get("items") != null:
				break
			await _frames(1)
		if menu != null and menu.get("items") != null:
			await _frames(6)
			await _click(menu.items.get_child(0) as Button)
			await _frames(6)
			check(menu.setup != null and not menu.setup.battle and Game.mode == "race" and menu.setup.start_button.text == "START RACE", "NEW RACE is still a race")

	## Can the computer drivers get out of the button's pit? All eight are put on its floor and
	## the seconds each takes to be back up on the bunker's own floor are printed.
	func _pit() -> void:
		var race := await _start(true, 600, 0)
		if race == null or race.battle == null or race.battle.strike == null:
			print("pit: no battle")
			return
		var b: Battle = race.battle
		var st := b.strike
		st.first = 9999.0
		var floor_nodes: Array = []
		for i in b.nav_pos.size():
			if absf(b.nav_pos[i].y - st.pad.y) < 0.3 and b.nav_free[i] >= 2.5 and b.nav_pos[i].distance_to(st.pad) < 22.0:
				floor_nodes.append(b.nav_pos[i])
		print("pit: %d roomy nodes on its floor, pad at %s" % [floor_nodes.size(), st.pad.round()])
		var out := {}
		for j in race.karts.size():
			var k: Kart = race.karts[j]
			_put(k, floor_nodes[(j * 37) % floor_nodes.size()])
		var t0: float = race.race_time
		while race.race_time - t0 < 40.0 and out.size() < race.karts.size():
			await _physics(1)
			for k: Kart in race.karts:
				if not out.has(k) and k.global_position.y > st.pad.y + 3.0 and k.state == Kart.State.NORMAL and k.respawns == 0:
					out[k] = race.race_time - t0
		for k: Kart in race.karts:
			var ai := k.controller as BattleAI
			print("  %-10s %-6s %s  (rescues %d, goal %s, at %s)" % [k.character_id, k.spec.id,
				"out after %.1f s" % out[k] if out.has(k) else "STILL DOWN", k.respawns, ai.goal if ai else "-", k.global_position.round()])

	# ---------------------------------------------------------------- what the bots do, in numbers

	func _stats(seconds: float, scale: float) -> void:
		if not Game.track_installed(ARENA):
			print("stats: the arena is not built on this machine")
			return
		var race := await _start(true, int(seconds) + 30, 0)
		if race == null or race.battle == null:
			print("stats: the battle did not start (%s)" % [race.failed if race else "no race"])
			return
		var b: Battle = race.battle
		Engine.time_scale = scale
		Engine.max_physics_steps_per_frame = 64
		var moved := {}
		var last := {}
		var slow := {}
		var goals := {}
		for k: Kart in race.karts:
			moved[k] = 0.0
			last[k] = k.global_position
			slow[k] = 0.0
		var t := 0.0
		var next := 10.0
		var strikes := 0
		var backs := 0
		var backing := {}
		var spots_back := {}
		var where := {"yard": 0.0, "under": 0.0, "shelter": 0.0}
		var seen_state := b.strike.state if b.strike else -1
		var t0: float = race.race_time
		var ground := 0.0
		for sp in b.spawns:
			ground += sp.origin.y / b.spawns.size()
		while t < seconds and not b.over:
			await _physics(1)
			# (a physics step is as long as the time scale makes it: the race's own clock says how long)
			var dt: float = race.race_time - t0 - t
			t += dt
			for k: Kart in race.karts:
				var ai2 := k.controller as BattleAI
				if ai2 and ai2._back > 0.0 and not backing.get(k, false):
					backs += 1
					var cell := "%d,%d,%d %s" % [roundi(k.global_position.x / 6.0) * 6, roundi(k.global_position.y / 4.0) * 4,
						roundi(k.global_position.z / 6.0) * 6, ai2.goal.left(2)]
					spots_back[cell] = int(spots_back.get(cell, 0)) + 1
				backing[k] = ai2 != null and ai2._back > 0.0
				var spot := "shelter" if b.strike and b.strike.safe(k.global_position + Vector3.UP * 0.8) else (
					"under" if k.global_position.y < ground - 4.0 else "yard")
				where[spot] += dt
			for k: Kart in race.karts:
				moved[k] += k.global_position.distance_to(last[k]) if k.state != Kart.State.RESPAWN else 0.0
				last[k] = k.global_position
				if k.speed < 2.0 and k.state == Kart.State.NORMAL:
					slow[k] += dt
				var ai := k.controller as BattleAI
				if ai:
					goals[ai.goal] = float(goals.get(ai.goal, 0.0)) + dt
			if b.strike and b.strike.state != seen_state:
				seen_state = b.strike.state
				if seen_state == BattleStrike.State.CALLED:
					strikes += 1
					print("  t=%.0f the strike is called by %s" % [t, b.strike.by.character_id])
			if b.strike and b.strike.blasted and not has_meta("blast_%d" % b.strike.used):
				set_meta("blast_%d" % b.strike.used, true)
				var inside := 0
				for k: Kart in race.karts:
					inside += 1 if b.strike.safe(k.global_position + Vector3.UP * 0.8) else 0
				print("  t=%.0f the blast: %d of %d karts under shelter" % [t, inside, race.karts.size()])
			if t >= next:
				next += 10.0
				var line := "t=%.0f " % t
				for k: Kart in race.karts:
					var ai := k.controller as BattleAI
					line += "%s:%d/%s/v%.0f%s " % [k.character_id.left(4), b.score(k), ai.goal.left(2) if ai else "--", k.speed,
						"*" if k.state != Kart.State.NORMAL else ""]
				print(line)
		print("BATTLE %.0f s: over=%s time_left=%.0f strikes=%d" % [t, b.over, b.time_left, strikes])
		var total := 0
		for k: Kart in b.order():
			total += b.score(k)
			print("%-10s %-6s frags=%2d hit=%2d rescues=%d drove=%.0f m (%.1f m/s) standing=%.0f s" % [k.character_id, k.spec.id,
				b.score(k), int(b.deaths[k]), k.respawns, moved[k], moved[k] / maxf(t, 1.0), slow[k]])
		var share := ""
		var all := 0.0
		for g in goals:
			all += float(goals[g])
		for g in goals:
			share += "%s %.0f%%  " % [g, 100.0 * float(goals[g]) / maxf(all, 1.0)]
		var top: Array = spots_back.keys()
		top.sort_custom(func(a2, b2): return int(spots_back[a2]) > int(spots_back[b2]))
		var worst := ""
		for c in top.slice(0, 14):
			worst += "[%s]x%d " % [c, spots_back[c]]
		print("BACKED OFF at (x,y,z goal): ", worst)
		var spots := ""
		for w in where:
			spots += "%s %.0f%%  " % [w, 100.0 * float(where[w]) / maxf(t * race.karts.size(), 1.0)]
		print("SUMMARY frags=%d (%.1f a minute) rescues=%d backed off=%d (%.1f a kart a minute)  minds: %s where: %s" % [total,
			total / maxf(t / 60.0, 0.01), race.karts.reduce(func(acc: int, k: Kart) -> int: return acc + k.respawns, 0),
			backs, backs / maxf(t / 60.0 * race.karts.size(), 0.01), share, spots])
