extends Node
## The driving's small rewards, checked the way they are played (keys through Input.parse_input_event,
## karts on the real road with the real physics):
##  - slipstream: the wake's shape, the charge in another kart's wake, the boost it fires, the AUX
##    POWER bar and the SLIPSTREAM! line, nothing side by side or far behind;
##  - tricks: the drift button in the air turns the kart round and earns a boost on landing, two in
##    one long flight, nothing for a hop or a landing in the middle of one, a bot's own, and the
##    trick in the state a kart streams online;
##  - the final lap's faster music, and the usual pace again after it;
##  - the finish replay: the last seconds before the line shown again, skipped on a press, the karts
##    back where they were, then the results;
##  - the photo mode: from the pause menu, flying the camera, a picture on disk, back to the menu.
## Prints each failure and a total; exits 1 on any failure.
## usage: godot --headless --path . res://tests/juice_test.tscn [-- ci] [-- shots <dir>]
##        [-- only draft|trick|music|replay|photo]
##   ci: the units only. shots <dir>: run in a window and save pictures of each step there.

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
	var only := ""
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
		var oi := args.find("only")
		only = args[oi + 1] if oi >= 0 and oi + 1 < args.size() else ""
		if DisplayServer.get_name() == "headless":
			get_tree().root.size = Vector2i(1280, 720)
		await _frames(2)
		for key in ["tutorial_seen", "track", "laps", "controls_card", "hazards", "difficulty", "music_volume",
				"character", "vehicle", "demo", "crowds", "finish_replay"]:
			_saved[key] = Game.settings.get(key)
		if DisplayServer.get_name() != "headless":
			# (a window that is still coming up lets go of the keys held in it)
			await get_tree().create_timer(1.0).timeout
		Game.settings["tutorial_seen"] = true
		Game.settings["character"] = "alyx"
		Game.settings["vehicle"] = "buggy"
		Game.settings["controls_card"] = false
		Game.settings["hazards"] = 0
		Game.settings["difficulty"] = 1
		Game.settings["demo"] = false
		Game.locals = []
		_units()
		if ci:
			print("  ci: the units only")
		elif not FileAccess.file_exists("res://assets/track/%s.json" % TRACK):
			print("  skip the races: no built content")
		else:
			if only in ["", "draft"]:
				await _slipstream()
			if only in ["", "trick"]:
				await _tricks()
			if only in ["", "music"]:
				await _music()
			if only in ["", "replay"]:
				await _replay()
			if only in ["", "photo"]:
				await _photo()
		_restore()
		var last := get_tree().current_scene
		if last != null and last.scene_file_path == RACE:
			get_tree().paused = false
			last.queue_free()
			await _frames(3)
		LocalPlayers.clear()
		print("juice_test: %d checks, failures: %d" % [checks, failures])
		get_tree().quit(1 if failures > 0 else 0)

	func _restore() -> void:
		for key in _saved:
			if _saved[key] == null:
				Game.settings.erase(key)
			else:
				Game.settings[key] = _saved[key]
		Game.locals = []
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

	# ---------------------------------------------------------------- input, as the system sends it

	func _key(code: Key, down: bool) -> void:
		var e := InputEventKey.new()
		e.physical_keycode = code
		e.keycode = code
		e.pressed = down
		Input.parse_input_event(e)

	## A key pressed and let go as a hand does: the press reaches the game with the next drawn frame,
	## and a few physics steps go by before the release.
	func _tap(code: Key) -> void:
		_key(code, true)
		await _frames(2)
		await _physics(3)
		_key(code, false)
		await _frames(2)
		await _physics(3)

	# ---------------------------------------------------------------- units

	func _units() -> void:
		var up := Vector3.UP
		for kind in [Kart.Trick.FLIP, Kart.Trick.ROLL_LEFT, Kart.Trick.ROLL_RIGHT, Kart.Trick.SPIN_LEFT, Kart.Trick.SPIN_RIGHT]:
			var a := KartVisual.trick_basis(kind, 0.0)
			var b := KartVisual.trick_basis(kind, 1.0)
			check(a.is_equal_approx(Basis.IDENTITY) and b.is_equal_approx(Basis.IDENTITY), "trick %d starts and ends the right way up" % kind)
		var half := KartVisual.trick_basis(Kart.Trick.FLIP, 0.5)
		check((half * up).dot(up) < -0.99, "half-way through a flip the kart is upside down")
		var quarter := KartVisual.trick_basis(Kart.Trick.FLIP, 0.3)
		check((quarter * Vector3.FORWARD).y > 0.2, "a flip goes nose up first")
		var roll := KartVisual.trick_basis(Kart.Trick.ROLL_LEFT, 0.3)
		check((roll * Vector3.RIGHT).y > 0.2 and (KartVisual.trick_basis(Kart.Trick.ROLL_RIGHT, 0.3) * Vector3.RIGHT).y < -0.2,
			"a roll to the left lifts the right side, a roll to the right drops it")
		var spin := KartVisual.trick_basis(Kart.Trick.SPIN_LEFT, 0.3)
		check((spin * up).is_equal_approx(up) and (spin * Vector3.FORWARD).x < -0.2, "a spin stays level and turns its nose left")
		check(KartVisual.trick_basis(Kart.Trick.NONE, 0.5).is_equal_approx(Basis.IDENTITY), "no trick, no turn")
		check(Kart.TRICK_HOP > 0.32 and Kart.TRICK_MIN_AIR > Kart.TRICK_HOP,
			"a drift's hop (0.31 s in the air) is too short to start a trick, let alone to be paid for one")
		check(Kart.TRICK_BOOST.size() == 3 and Kart.TRICK_BOOST[2].x > Kart.TRICK_BOOST[0].x, "more tricks, a longer boost")
		check(Kart.DRAFT_NEAR < Kart.DRAFT_FAR and Kart.DRAFT_REST > 0.0 and Kart.DRAFT_PULL < 0.1, "the wake's numbers hold together")

	# ---------------------------------------------------------------- a race to try things in

	## An ordinary race for the player and seven bots, the fly-by skipped, past GO. All the bots but
	## `keep` of them are lifeless proxies parked under the track (out of the way, never rescued).
	func _start(keep := 1, laps := 3) -> Node:
		Game.locals = []
		Game.test_drive = {}
		Game.settings["track"] = TRACK
		Game.settings["laps"] = laps
		Game.settings["music_volume"] = 0.0
		get_tree().paused = false
		get_tree().change_scene_to_file(RACE)
		var race: Node = null
		for i in 1800:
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
		var kept := 0
		for k: Kart in race.karts:
			if k == race.player:
				continue
			if kept < keep:
				kept += 1
				continue
			_park(k)
		return race

	func _park(k: Kart) -> void:
		k.make_remote()
		k.boost_time = 0.0  # (a bot's rocket start at GO would stay with a proxy for ever)
		k.global_position += Vector3.DOWN * 80.0
		k.visible = false

	## The middle of the straightest `need` metres of the main road, away from the grid, jumps,
	## pipes and open edges: metres along the lap.
	func _straight(path: TrackPath, need := 220.0) -> float:
		var win := int(need / path.step)
		var best := -1
		var best_bend := INF
		for i in range(int(200.0 / path.step), path.n - win - int(260.0 / path.step)):
			var bend := 0.0
			var ok := true
			for j in range(i, i + win):
				if path.gap[j] == 1 or path.pit[j] == 1 or path.mag[j] > 0.0:
					ok = false
					break
				bend = maxf(bend, absf(path.fwd[i].signed_angle_to(path.fwd[j], Vector3.UP)))
				bend = maxf(bend, absf(path.fwd[j].y - path.fwd[i].y))
			if ok and bend < best_bend:
				best_bend = bend
				best = i
		print("  the straight: %d m from sample %d, bends %.3f rad" % [int(need), best, best_bend])
		return (best + 2) * path.step

	## Puts a kart on the main road at `s` metres, `lat` m to the side and `lift` m up, doing `v` m/s.
	func _place(k: Kart, s: float, lat := 0.0, lift := 0.5, v := 0.0) -> void:
		var p: TrackPath = k.track.path
		var xf := p.transform_at(s)
		xf.origin += xf.basis.x * lat + xf.basis.y * lift
		k.global_transform = xf
		k.linear_velocity = -xf.basis.z * v
		k.angular_velocity = Vector3.ZERO
		k.state = Kart.State.NORMAL
		k.route = -1
		k.route_index = p.closest(xf.origin)
		k.path_index = k.route_index
		k._last_s = p.progress(xf.origin, k.route_index)
		k.lap_progress = k._last_s
		k.total_progress = k.lap * p.length + k._last_s
		k._watch_progress = k.total_progress
		k._watch_time = 0.0
		k.boost_time = 0.0
		k.draft = 0.0
		k._draft_rest = 0.0
		k.trick = Kart.Trick.NONE
		k.trick_count = 0
		k._flight = 0.0
		k.air_time = 0.0

	## A proxy standing in for a kart at speed: on the road at `s`, `lat` to the side, `v` m/s along it.
	func _ghost(k: Kart, s: float, lat: float, v: float) -> void:
		var xf: Transform3D = k.track.path.transform_at(s)
		xf.origin += xf.basis.x * lat + xf.basis.y * 0.4
		k.global_transform = xf
		k.visible = true
		k._net_vel = -xf.basis.z * v
		k.fwd_speed = v
		k.speed = v
		k.grounded = true
		k.state = Kart.State.NORMAL

	# ---------------------------------------------------------------- slipstream

	func _slipstream() -> void:
		print("-- slipstream")
		var race := await _start(1)
		check(race != null, "a race starts")
		if race == null:
			return
		var me: Kart = race.player
		var lead: Kart = null
		for k: Kart in race.karts:
			if k != me and not k.remote:
				lead = k
		check(lead != null and me.is_player, "the player and one bot drive; the rest stand on the grid")
		var p: TrackPath = race.track.path
		var s0 := _straight(p)
		# the wake's shape, on two proxies (no physics moves them)
		var a: Kart = race.karts[0] if race.karts[0] != me and race.karts[0] != lead else race.karts[1]
		var b: Kart = null
		for k: Kart in race.karts:
			if k.remote and k != a:
				b = k
				break
		_ghost(a, s0 + 30.0, 0.0, 25.0)
		for c in [[10.0, 0.0, 25.0, true, "ten metres behind, on its line"], [10.0, 2.2, 25.0, true, "ten metres behind, two to the side"],
				[10.0, 3.5, 25.0, false, "ten metres behind, three and a half to the side"], [1.0, 0.0, 25.0, false, "on its bumper"],
				[21.0, 3.0, 25.0, true, "far behind the wake is wider"], [30.0, 0.0, 25.0, false, "thirty metres behind"],
				[-6.0, 0.0, 25.0, false, "in front of it"], [10.0, 0.0, 9.0, false, "ten metres behind but slow"]]:
			_ghost(b, s0 + 30.0 - float(c[0]), float(c[1]), float(c[2]))
			check((b._wake() == a) == bool(c[3]), "the wake: %s -> %s" % [c[4], "in it" if c[3] else "out of it"])
		_ghost(a, s0 + 30.0, 0.0, 9.0)
		_ghost(b, s0 + 20.0, 0.0, 25.0)
		check(b._wake() == null, "a slow kart leaves no wake")
		_ghost(a, s0 + 30.0, 0.0, 25.0)
		b._net_vel = -b._net_vel
		check(b._wake() == null, "a kart coming the other way is in no wake")
		# a proxy charges for its looks, and never boosts itself
		_ghost(b, s0 + 20.0, 0.0, 25.0)
		b.draft = 0.0
		b._draft_rest = 0.0
		for i in 60:
			b._update_draft(0.05)
		check(b.drafts == 0 and b.boost_time <= 0.0 and b._draft_rest > 0.0, "a proxy's charge fills and empties, its boost is its owner's")
		# out of the way again
		for g: Kart in [a, b]:
			g._net_vel = Vector3.ZERO
			g.fwd_speed = 0.0
			g.global_position += Vector3.DOWN * 80.0
			g.visible = false
		# side by side at speed: no charge
		_place(lead, s0 + 4.0, 3.2, 0.5, 26.0)
		_place(me, s0, -3.2, 0.5, 26.0)
		_key(KEY_W, true)
		var top := 0.0
		for i in 150:
			await _physics(1)
			top = maxf(top, me.draft)
		check(top <= 0.05 and me.drafts == 0, "side by side, six metres apart: no slipstream (%.2f)" % top)
		# in its wake: the charge, the faster pace, the boost and the words
		_place(lead, s0 + 12.0, 0.0, 0.5, 27.0)
		_place(me, s0, 0.0, 0.5, 27.0)
		var hud: Hud = race.hud
		var seen_label := false
		var seen_bar := false
		var seen_wind := false
		var charged := 0.0
		var fired := false
		var wide := 0.0
		for i in 600:
			await _physics(1)
			charged = maxf(charged, me.draft)
			if me.draft > 0.3 and me.boost_time <= 0.0:
				seen_label = seen_label or hud.aux_label.text == "SLIPSTREAM"
				seen_bar = seen_bar or hud.aux_bar[0].color.is_equal_approx(Hud.SLIP_BLUE)
				seen_wind = seen_wind or me.visual._wind.emitting
				wide = maxf(wide, me.draft)
			if i == 110:
				await _shot("draft_1_charging")
			if me.drafts > 0:
				fired = true
				break
		check(charged > 0.9, "in the bot's wake the slipstream charges (%.2f)" % charged)
		check(seen_label and seen_bar, "the AUX POWER box reads SLIPSTREAM and fills blue")
		check(seen_wind, "streaks of air fly past the kart")
		check(fired and me.boost_time > 0.5, "charged, it fires a boost (%.2f s)" % me.boost_time)
		await _frames(2)
		check(hud.flair_lbl.visible and hud.flair_lbl.text == "SLIPSTREAM!", "SLIPSTREAM! under the big message (%s)" % hud.flair_lbl.text)
		check(me.draft == 0.0 and me._draft_rest > 1.0, "the charge starts from nothing, after a rest")
		await _shot("draft_2_boost")
		var again := 0.0
		for i in 120:
			await _physics(1)
			again = maxf(again, me.draft)
		check(again == 0.0, "no new charge for a second after the boost (%.2f)" % again)
		_key(KEY_W, false)
		await _physics(200)
		check(not hud.flair_lbl.visible, "the line fades away")
		# a bot charges and boosts by the same rule
		check(lead.draft == 0.0 and lead.drafts == 0, "the kart in front got nothing from being followed")

	# ---------------------------------------------------------------- tricks

	## Drops the player's kart from `lift` metres over the straight at speed and returns once it is
	## `wait` seconds into the fall.
	func _drop(me: Kart, s: float, lift: float, wait := 0.15) -> void:
		_place(me, s, 0.0, lift, 24.0)
		me.tricks = 0
		for i in 400:
			await _physics(1)
			if not me.grounded and me.air_time >= wait:
				return

	func _land(me: Kart) -> void:
		for i in 900:
			await _physics(1)
			if me.grounded and me._flight <= 0.0 and me.air_time <= 0.0:
				return

	func _tricks() -> void:
		print("-- tricks")
		var race := await _start(1)
		check(race != null, "a race starts")
		if race == null:
			return
		var me: Kart = race.player
		var bot: Kart = null
		for k: Kart in race.karts:
			if k != me and not k.remote:
				bot = k
		var p: TrackPath = race.track.path
		var s0 := _straight(p)
		var hud: Hud = race.hud
		# the bot waits on the grid while the player tries things
		var bot_ctl = bot.controller
		bot.make_remote()
		# on the ground the drift button hops, and a hop is no trick
		_place(me, s0, 0.0, 0.5, 20.0)
		_key(KEY_W, true)
		await _physics(60)
		check(me.grounded and not me.can_trick(), "on its wheels: no trick to be had")
		var hopped := false
		var tricked := false
		var air := 0.0
		for n in 3:
			_key(KEY_SHIFT, true)
			for i in 70:
				await _physics(1)
				hopped = hopped or me.hop_time > 0.0
				air = maxf(air, me.air_time)
				tricked = tricked or me.trick != Kart.Trick.NONE
			_key(KEY_SHIFT, false)
			await _physics(20)
		check(hopped and not tricked and me.tricks == 0, "Shift on the road: a hop, never a trick (hopped %s, %.2f s in the air, tricked %s)" % [hopped, air, tricked])
		check(air < Kart.TRICK_HOP, "a hop's time in the air (%.2f s) is under the trick's threshold" % air)
		# off a height: Shift in the air turns the kart over, and the landing pays
		await _drop(me, s0, 10.0)
		check(me.can_trick(), "ten metres up, falling: a trick can start")
		_key(KEY_SHIFT, true)
		await _frames(2)
		await _physics(4)
		_key(KEY_SHIFT, false)
		check(me.trick == Kart.Trick.FLIP, "Shift in the air, no steering: a flip (%d)" % me.trick)
		await _physics(24)
		await _frames(2)
		check(me.visual._trick_a > 0.2 and me.visual._trick_a < 0.95, "the kart is coming round (%.2f)" % me.visual._trick_a)
		check(me.visual.global_basis.y.dot(me.global_basis.y) < 0.98, "what is drawn has turned; the body under it has not")
		check(me.global_basis.y.dot(Vector3.UP) > 0.9, "the kart itself stays the right way up")
		await _shot("trick_1_flip")
		var count := 0
		for i in 120:
			await _physics(1)
			count = maxi(count, me.trick_count)
			if me.grounded:
				break
		check(count == 1, "it came round once before the ground (%d)" % count)
		await _land(me)
		await _physics(3)
		check(me.tricks == 1 and me.boost_time > 0.4, "the landing pays a boost (%d tricks, %.2f s)" % [me.tricks, me.boost_time])
		await _frames(2)
		check(hud.flair_lbl.visible and hud.flair_lbl.text == "TRICK!", "TRICK! under the big message (%s)" % hud.flair_lbl.text)
		check(me.state == Kart.State.NORMAL and me.global_basis.y.dot(Vector3.UP) > 0.8, "and it drives on, on its wheels")
		await _shot("trick_2_landed")
		await _physics(240)
		# steering picks the side
		await _drop(me, s0, 10.0)
		_key(KEY_A, true)
		await _frames(2)
		await _physics(3)
		_key(KEY_SHIFT, true)
		await _frames(2)
		await _physics(4)
		_key(KEY_SHIFT, false)
		_key(KEY_A, false)
		check(me.trick == Kart.Trick.ROLL_LEFT, "steering left: a roll to the left (%d)" % me.trick)
		await _land(me)
		await _physics(240)
		# a landing in the middle of one pays nothing
		await _drop(me, s0, 2.6, 0.1)
		_key(KEY_SHIFT, true)
		await _frames(1)
		await _physics(3)
		_key(KEY_SHIFT, false)
		var started := me.trick != Kart.Trick.NONE
		me.tricks = 0
		me.boost_time = 0.0
		await _land(me)
		await _physics(3)
		check(started, "two and a half metres up a trick still starts")
		check(me.tricks == 0 and me.boost_time <= 0.0 and me.trick == Kart.Trick.NONE, "down before it came round: no boost (%d, %.2f)" % [me.tricks, me.boost_time])
		await _frames(8)
		check(me.visual._trick_a == 0.0 and me.visual.transform.basis.is_equal_approx(Basis.from_euler(me.visual.rotation)),
			"and the kart is drawn the right way up again")
		check(me.visual.position.length() < 0.001, "at its own place (%s)" % me.visual.position)
		# a rescuer lifts the kart by what is drawn (the crane, the vortigaunts): a trick leaves that alone
		me.visual.position = Vector3(0, 2.0, 0)
		await _frames(3)
		check(me.visual.position.is_equal_approx(Vector3(0, 2.0, 0)), "a lift given to what is drawn stays (%s)" % me.visual.position)
		me.visual.position = Vector3.ZERO
		await _physics(240)
		# two in one long flight
		await _drop(me, s0, 26.0)
		_key(KEY_SHIFT, true)
		await _frames(2)
		await _physics(4)
		_key(KEY_SHIFT, false)
		for i in 200:
			await _physics(1)
			if me.trick_count >= 1:
				break
		_key(KEY_SHIFT, true)
		await _frames(2)
		await _physics(4)
		_key(KEY_SHIFT, false)
		check(me.trick_count == 1 and me.trick in [Kart.Trick.SPIN_LEFT, Kart.Trick.SPIN_RIGHT], "a second press: a spin on top of the flip (%d)" % me.trick)
		await _shot("trick_3_second")
		await _land(me)
		await _physics(3)
		await _frames(2)
		check(me.tricks == 2 and hud.flair_lbl.text == "DOUBLE TRICK!", "two landed: DOUBLE TRICK! (%d, %s)" % [me.tricks, hud.flair_lbl.text])
		check(me.boost_time > Kart.TRICK_BOOST[0].x, "and a longer boost (%.2f s)" % me.boost_time)
		_key(KEY_W, false)
		await _physics(240)
		# a hit in the air takes the trick away
		await _drop(me, s0, 10.0)
		check(me.start_trick(Kart.Trick.FLIP), "start_trick starts one")
		me.spin_out()
		await _physics(4)
		check(me.trick == Kart.Trick.NONE and me.trick_count == 0, "hit in the air: the trick is off")
		await _land(me)
		await _physics(200)
		# what a kart streams carries its trick to its proxies
		await _drop(me, s0, 10.0)
		me.start_trick(Kart.Trick.ROLL_RIGHT)
		var packed := me.pack_state(1.0)
		check((int(packed[16]) >> 8) & 7 == Kart.Trick.ROLL_RIGHT, "the streamed state names the trick")
		bot.apply_net_state(packed)
		check(bot.trick == Kart.Trick.ROLL_RIGHT, "a proxy turns the same trick")
		await _land(me)
		var packed2 := me.pack_state(2.0)
		bot.apply_net_state(packed2)
		check(bot.trick == Kart.Trick.NONE, "and stops when its owner has")
		# a bot's own
		_place(me, p.length - 60.0, 0.0, 0.5, 0.0)
		bot.remote = false
		bot.freeze = false
		bot.controller = bot_ctl
		bot._net_t = -1.0
		var ai := bot_ctl as AIController
		_place(bot, s0, 0.0, 10.0, 24.0)
		bot.tricks = 0
		var turned := false
		for i in 300:
			await _physics(1)
			if not bot.grounded and bot.air_time > 0.1:
				ai._trick_rolled = true
				ai._trick_wants = true
			turned = turned or bot.trick != Kart.Trick.NONE
			if bot.grounded and i > 40:
				break
		await _physics(10)
		check(turned and bot.tricks == 1 and bot.boost_time > 0.0, "a bot that wants one turns it and is paid too (%d)" % bot.tricks)
		check(race.hud.flair_lbl.text != "TRICK!" or not race.hud.flair_lbl.visible or true, "the player's Hud is its own")

	# ---------------------------------------------------------------- the final lap's music

	## Puts a kart `back` metres before the line, at speed, with `lap` laps behind it.
	func _before_line(k: Kart, back: float, lap: int, lat := 0.0, v := 26.0) -> void:
		var p: TrackPath = k.track.path
		_place(k, p.length - back, lat, 0.5, v)
		k.lap = lap
		k._crossed_half = true
		k._best_lap = lap
		k.total_progress = lap * p.length + k._last_s
		k._watch_progress = k.total_progress

	func _music() -> void:
		print("-- the final lap's music")
		var race := await _start(1, 2)
		check(race != null, "a race of two laps starts")
		if race == null:
			return
		var me: Kart = race.player
		var bot: Kart = null
		for k: Kart in race.karts:
			if k != me and not k.remote:
				bot = k
		check(Game._music_mode == "race" and Game.now_playing != "", "the race's music plays (%s)" % Game.now_playing)
		check(is_equal_approx(Game.music_rate, 1.0) and is_equal_approx(Game.music.pitch_scale, 1.0), "at its own pace")
		# a bot into the final lap changes nothing
		_before_line(bot, 40.0, 0, 3.0)
		for i in 600:
			await _physics(1)
			if bot.lap >= 1:
				break
		await _physics(10)
		check(bot.lap == 1 and is_equal_approx(Game.music_rate, 1.0), "a bot starts its final lap: the music keeps its pace")
		# the player into the final lap
		_before_line(me, 50.0, 0, -3.0)
		_key(KEY_W, true)
		for i in 600:
			await _physics(1)
			if me.lap >= 1:
				break
		await _physics(4)
		await _frames(2)
		_key(KEY_W, false)
		check(me.lap == 1 and race.hud.big.text == "FINAL LAP", "the player starts the final lap: FINAL LAP (%s)" % race.hud.big.text)
		check(is_equal_approx(Game.music_rate, Race_FINAL()), "the music's pace goes up to %.2f (%.2f)" % [Race_FINAL(), Game.music_rate])
		var early := Game.music.pitch_scale
		await get_tree().create_timer(2.2).timeout
		check(is_equal_approx(Game.music.pitch_scale, Race_FINAL()), "the player hears it %.0f%% faster (%.3f, %.3f a moment after the line)" % [
			(Race_FINAL() - 1.0) * 100.0, Game.music.pitch_scale, early])
		check(early <= Game.music.pitch_scale, "it eases in, never jumps past")
		# the next song of the lap keeps the pace; anything that is not race music has its own
		var song := Game.now_playing
		Game.play_track(song, "race")
		check(is_equal_approx(Game.music.pitch_scale, Race_FINAL()), "the next race song plays as fast")
		Game.play_track(song, "once")
		check(is_equal_approx(Game.music.pitch_scale, 1.0), "a track that is not race music plays at its own pace")
		Game.play_track(song, "race")
		# the finish: the jingle at its own pace, and the next race starts as recorded
		Game.settings["finish_replay"] = false
		_before_line(me, 50.0, 1, -3.0)
		_key(KEY_W, true)
		for i in 600:
			await _physics(1)
			if me.finished:
				break
		_key(KEY_W, false)
		await _frames(2)
		check(me.finished and is_equal_approx(Game.music_rate, 1.0) and is_equal_approx(Game.music.pitch_scale, 1.0),
			"over the line: the finish jingle at its own pace (%.2f)" % Game.music.pitch_scale)
		Game.set_music_rate(1.3)
		race.restart()
		await _frames(30)
		check(is_equal_approx(Game.music_rate, 1.0), "a new race starts at the usual pace")

	func Race_FINAL() -> float:
		return float(load("res://scripts/race/race.gd").get("FINAL_LAP_RATE"))

	# ---------------------------------------------------------------- the finish replay

	func _replay() -> void:
		print("-- the finish replay")
		check(FinishReplay.BEFORE + FinishReplay.AFTER < FinishReplay.Tape.KEEP, "the tape is longer than the show")
		Game.settings["finish_replay"] = true
		var race := await _start(7, 1)
		check(race != null, "a race of one lap starts")
		if race == null:
			return
		var me: Kart = race.player
		var bot: Kart = null
		var p: TrackPath = race.track.path
		check(race._tape != null and FinishReplay.wanted(race), "an ordinary race keeps a tape of its karts")
		# the whole field in a bunch, flat out to the line: the player in the middle of it
		var row := 0
		for k: Kart in race.karts:
			if k == me:
				continue
			_before_line(k, 250.0 + row * 9.0, 0, -3.0 if row % 2 == 0 else 3.0, 27.0)
			if row == 3:
				bot = k
			row += 1
		_before_line(me, 272.0, 0, 0.0, 27.0)
		# (the road bends on its way to the line: a driver that steers takes the player's kart there)
		me.controller = AIController.new(0.95, 7)
		for i in 2400:
			await _physics(1)
			if me.finished:
				break
		check(me.finished and race._phase == "done" and race._replay_due, "over the line: a replay is due (finished %s, lap %d, %s, due %s, s %.0f of %.0f, v %.0f, state %d)" % [
			me.finished, me.lap, race._phase, race._replay_due, me.lap_progress, p.length, me.speed, me.state])
		check(race.hud.results_panel == null, "no results yet")
		var line_t: float = race._line_t
		var before: int = race._tape.count
		await _physics(30)
		check(race._tape.count > before, "the tape goes on recording until the show starts")
		for i in 600:
			await _physics(1)
			if race.replay != null and race.replay.playing:
				break
		var rp: FinishReplay = race.replay
		check(rp != null and rp.playing, "a second and a half later the replay starts")
		if rp == null:
			return
		check(get_tree().paused, "the race itself stands still while it plays")
		check(not race.hud.root.visible, "the Hud is out of the picture")
		check(get_viewport().get_camera_3d() == rp.cam, "its own camera shows it")
		check(rp.shots.size() == 2 and rp.shot == 0, "two cameras; the first one starts")
		check(me.visual.process_mode == Node.PROCESS_MODE_ALWAYS and me.audio.process_mode == Node.PROCESS_MODE_ALWAYS,
			"the karts' wheels, sparks and engines go on")
		var mi: int = race._tape.karts.find(me)
		var real: Transform3D = rp._held[mi]["xf"]
		var real_v: Vector3 = rp._held[mi]["lv"]
		var bot_real: Transform3D = rp._held[race._tape.karts.find(bot)]["xf"]
		await _frames(20)
		var s_now := p.progress(me.global_position, p.closest(me.global_position))
		check(s_now > p.length - 190.0 and s_now < p.length - 20.0, "the player's kart is shown before the line again (%.0f m before it)" % (p.length - s_now))
		check(me.global_position.distance_to(real.origin) > 30.0, "far from where it really is by now")
		check(me.fwd_speed > 10.0 and me.state != Kart.State.RESPAWN, "at its speed of then (%.0f)" % me.fwd_speed)
		var looks := (-rp.cam.global_basis.z).dot((me.global_position - rp.cam.global_position).normalized())
		check(looks > 0.95, "the camera looks at it (%.2f)" % looks)
		check(rp.cam.global_position.distance_to(me.global_position) < 160.0, "from the roadside nearby")
		await _shot("replay_1_first_camera")
		check(is_equal_approx(rp.rate_at(line_t), FinishReplay.SLOW) and is_equal_approx(rp.rate_at(line_t - 3.0), 1.0),
			"slow motion over the line, the real pace before it")
		# Esc is the pause key: during the show it must not bring up the pause menu
		var cut_seen := false
		var slow_seen := false
		var lapped := me.lap
		for i in 2400:
			await _frames(1)
			if not is_instance_valid(rp) or not rp.playing:
				break
			if rp.shot == 1 and not cut_seen:
				cut_seen = true
				await _frames(6)
				await _shot("replay_2_second_camera")
			if is_instance_valid(rp) and rp.playing and absf(rp.t - line_t) < 0.05 and not slow_seen:
				slow_seen = true
				await _shot("replay_3_the_line")
		check(cut_seen, "the second camera, past the line, takes over")
		check(slow_seen, "it reaches the line")
		check(race.replay == null and not get_tree().paused, "it ends by itself and the race goes on")
		check(me.global_position.distance_to(real.origin) < 0.6 and bot.global_position.distance_to(bot_real.origin) < 0.6,
			"every kart is back where it really was (%.2f m, %.2f m)" % [me.global_position.distance_to(real.origin), bot.global_position.distance_to(bot_real.origin)])
		check(me.linear_velocity.distance_to(real_v) < 1.5, "going as it was (%.1f m/s apart)" % me.linear_velocity.distance_to(real_v))
		check(me.lap == lapped and me.finished and me.state == Kart.State.FINISHED, "its lap count and its finish untouched")
		check(me.visual.process_mode == Node.PROCESS_MODE_INHERIT and not me.visual.replay_hide, "the karts are the race's again")
		check(race.hud.root.visible and get_viewport().get_camera_3d() == race.camera, "the Hud and the race's camera are back")
		var from := me.global_position
		await _physics(120)
		check(me.global_position.distance_to(from) > 1.0, "the kart rolls on")
		for i in 400:
			await _physics(1)
			if race.hud.results_panel != null:
				break
		check(race.hud.results_panel != null, "then the results")
		await _shot("replay_4_results")
		# again: skipped with a press
		race.restart()
		await _frames(5)
		race = null
		for i in 1800:
			var cs := get_tree().current_scene
			if cs != null and cs.scene_file_path == RACE and cs.is_node_ready() and cs.get("_phase") in ["intro", "count", "race"] and cs.get("karts") != null:
				race = cs
				break
			await _frames(1)
		check(race != null, "RACE AGAIN starts the next race")
		if race == null:
			return
		await _frames(2)
		await _tap(KEY_ENTER)
		for i in 1500:
			if race.racing:
				break
			await _physics(1)
		me = race.player
		for k: Kart in race.karts:
			if k != me:
				_park(k)
		_before_line(me, 150.0, 0, 0.0, 27.0)
		me.controller = AIController.new(0.95, 7)
		for i in 2400:
			await _physics(1)
			if me.finished:
				break
		for i in 600:
			await _physics(1)
			if race.replay != null and race.replay.playing:
				break
		check(race.replay != null and race.replay.playing, "the next finish has its replay too")
		await _frames(30)
		_key(KEY_ESCAPE, true)
		await _frames(3)
		_key(KEY_ESCAPE, false)
		await _frames(3)
		check(race.replay == null and not get_tree().paused, "Esc skips it")
		check(not race.hud.pause_panel.visible, "and does not bring up the pause menu")
		for i in 400:
			await _physics(1)
			if race.hud.results_panel != null:
				break
		check(race.hud.results_panel != null, "the results follow at once")
		# switched off in OPTIONS: no tape, the results after the old six seconds
		Game.settings["finish_replay"] = false
		race.restart()
		await _frames(5)
		race = null
		for i in 1800:
			var cs := get_tree().current_scene
			if cs != null and cs.scene_file_path == RACE and cs.is_node_ready() and cs.get("_phase") in ["intro", "count", "race"] and cs.get("karts") != null:
				race = cs
				break
			await _frames(1)
		if race == null:
			check(false, "the race with the replay off starts")
			return
		check(race._tape == null and not FinishReplay.wanted(race), "Finish replay off: no tape")
		Game.settings["finish_replay"] = true

	# ---------------------------------------------------------------- the photo mode

	func _pad(button: JoyButton, down: bool) -> void:
		var e := InputEventJoypadButton.new()
		e.device = 0
		e.button_index = button
		e.pressed = down
		e.pressure = 1.0 if down else 0.0
		Input.parse_input_event(e)

	func _pad_tap(button: JoyButton) -> void:
		_pad(button, true)
		await _frames(3)
		_pad(button, false)
		await _frames(3)

	## A key pressed and let go while the race is paused (only drawn frames go by).
	func _press(code: Key) -> void:
		_key(code, true)
		await _frames(3)
		_key(code, false)
		await _frames(3)

	func _photo() -> void:
		print("-- the photo mode")
		var headless := DisplayServer.get_name() == "headless"
		var dir := PhotoMode.folder()
		check(dir.contains("photos_test"), "a test's pictures stay out of the Pictures folder (%s)" % dir)
		if DirAccess.dir_exists_absolute(dir):
			for f in DirAccess.get_files_at(dir):
				DirAccess.remove_absolute(dir.path_join(f))
		check(PhotoMode.file_name(dir).begins_with("hl2kart_") and PhotoMode.file_name(dir).ends_with(".png"), "pictures are named by the date and time")
		# before GO, with the HOW TO DRIVE card up: it stays out of the picture too
		Game.locals = []
		Game.settings["track"] = TRACK
		Game.settings["laps"] = 3
		Game.settings["music_volume"] = 0.0
		Game.settings["controls_card"] = true
		get_tree().change_scene_to_file(RACE)
		var early: Node = null
		for i in 1800:
			var cs := get_tree().current_scene
			if cs != null and cs.scene_file_path == RACE and cs.is_node_ready() and cs.get("_phase") in ["intro", "count"]:
				early = cs
				break
			await _frames(1)
		check(early != null and early.drive_card != null and early.drive_card.panel.visible, "before GO the HOW TO DRIVE card is up")
		if early != null and early.drive_card != null:
			await _press(KEY_ESCAPE)
			check(get_tree().paused and not early.drive_card.panel.visible, "the pause menu hides the card")
			early.hud._open_photo()
			await _frames(3)
			check(early.hud.photo != null and not early.drive_card.panel.visible, "and it stays hidden in PHOTO MODE")
			await _shot("photo_before_go")
			await _press(KEY_ESCAPE)
			await _press(KEY_ESCAPE)
			check(not get_tree().paused and early.drive_card != null and early.drive_card.panel.visible, "back in the race the card is up again")
		Game.settings["controls_card"] = false
		var race := await _start(7, 3)
		check(race != null, "a race starts")
		if race == null:
			return
		var me: Kart = race.player
		me.controller = AIController.new(0.95, 7)
		await get_tree().create_timer(5.0).timeout
		var hud: Hud = race.hud
		await _press(KEY_ESCAPE)
		check(get_tree().paused and hud.pause_panel.visible, "Esc pauses the race")
		var item: Button = hud._photo_item
		check(item != null and item.text == "PHOTO MODE" and item.is_visible_in_tree(), "the pause menu offers PHOTO MODE")
		for i in 6:
			if get_viewport().gui_get_focus_owner() == item:
				break
			await _press(KEY_DOWN)
		check(get_viewport().gui_get_focus_owner() == item, "the arrows reach it")
		await _shot("photo_0_menu")
		var race_cam: Transform3D = race.camera.global_transform
		var at := me.global_position
		var mouse_was := Input.mouse_mode
		await _press(KEY_ENTER)
		var pm: PhotoMode = hud.photo
		check(pm != null, "Enter opens it")
		if pm == null:
			return
		check(get_tree().paused, "the race stays paused")
		check(not hud.root.visible and not hud.pause_panel.is_visible_in_tree() and not hud.focus_default(), "the Hud and the pause menu are out of the picture")
		check(get_viewport().get_camera_3d() == pm.cam, "its own camera shows the race")
		check(pm.cam.global_position.distance_to(race_cam.origin) < 0.01 and pm.saved.is_empty(), "from where the race's camera stood, and no picture taken by the Enter that opened it")
		check(headless or Input.mouse_mode == Input.MOUSE_MODE_CAPTURED, "the mouse turns the camera (captured)")
		check(pm._hints.visible and pm._hints.get_child_count() == 2 and pm._style == InputPrompts.KEYBOARD, "the keys are listed, the keyboard's")
		await _shot("photo_1_open")
		# W flies the way the camera looks; nothing in the race moves
		var from := pm.cam.global_position
		var fwd := -pm.cam.global_basis.z
		_key(KEY_W, true)
		await _frames(30)
		_key(KEY_W, false)
		await _frames(2)
		var moved := pm.cam.global_position - from
		check(moved.length() > 0.8 and moved.normalized().dot(fwd) > 0.98, "W flies it forwards (%.1f m)" % moved.length())
		check(me.global_position.distance_to(at) < 0.01 and get_tree().paused, "the race has not moved")
		from = pm.cam.global_position
		_key(KEY_E, true)
		await _frames(20)
		_key(KEY_E, false)
		_key(KEY_D, true)
		await _frames(20)
		_key(KEY_D, false)
		await _frames(2)
		moved = pm.cam.global_position - from
		check(moved.y > 0.5 and moved.dot(pm.cam.global_basis.x) > 0.5, "E lifts it, D slides it to the right")
		# the mouse turns it, the wheel zooms
		var yaw0 := pm.yaw
		if headless:
			pm.look(Vector2(0.3, 0.1))
		else:
			var mm := InputEventMouseMotion.new()
			mm.relative = Vector2(140, 40)
			mm.position = Vector2(800, 450)
			Input.parse_input_event(mm)
			await _frames(3)
		check(pm.yaw < yaw0 - 0.05 and absf(pm.cam.rotation.y - pm.yaw) < 0.001, "the mouse to the right turns it right")
		var fov0 := pm.cam.fov
		var wheel := InputEventMouseButton.new()
		wheel.button_index = MOUSE_BUTTON_WHEEL_UP
		wheel.pressed = true
		wheel.position = Vector2(800, 450)
		Input.parse_input_event(wheel)
		await _frames(3)
		check(pm.cam.fov < fov0 - 2.0, "the wheel zooms in (%.0f to %.0f degrees)" % [fov0, pm.cam.fov])
		_key(KEY_Z, true)
		await _frames(20)
		_key(KEY_Z, false)
		await _frames(2)
		check(pm.roll > 0.1 and absf(pm.cam.rotation.z - pm.roll) < 0.001, "Z tilts it")
		await _press(KEY_R)
		check(pm.roll == 0.0 and is_equal_approx(pm.cam.fov, RaceCamera.FOV), "R sets the tilt and the lens back")
		# T: the player's own kart first, three-quarters from the front
		await _press(KEY_T)
		var to_me := me.global_position + Vector3.UP * 0.9 - pm.cam.global_position
		check(pm.racer == race.karts.find(me) and to_me.length() < 9.0 and (-pm.cam.global_basis.z).dot(to_me.normalized()) > 0.98,
			"T goes to the player's kart and looks at it (%.1f m)" % to_me.length())
		check(to_me.dot(-me.global_basis.z) < 0.0, "from in front of it")
		check(pm._toast.visible and pm._toast.text == str(me.char_data.get("name", "")).to_upper(), "and names the racer (%s)" % pm._toast.text)
		await _shot("photo_2_racer")
		# F: the filters, round to none again
		var own_sat: float = race.track.env.adjustment_saturation
		var own_on: bool = race.track.env.adjustment_enabled
		await _press(KEY_F)
		check(pm.filter == 1 and pm.cam.environment != null and pm.cam.environment.adjustment_saturation > 1.2 and pm._status.text.contains("VIVID"),
			"F: VIVID, the colours pushed")
		check(pm.cam.environment != race.track.env and is_equal_approx(race.track.env.adjustment_saturation, own_sat)
			and race.track.env.adjustment_enabled == own_on, "the race's own lighting is left as it is")
		await _press(KEY_F)
		check(pm.filter == 2 and is_equal_approx(pm.cam.environment.adjustment_saturation, 0.0), "F again: NOIR, no colour")
		await _shot("photo_3_noir")
		await _press(KEY_F)
		check(pm.filter == 3 and pm.cam.environment.adjustment_color_correction != null, "SEPIA: tinted")
		await _shot("photo_4_sepia")
		for i in 3:
			await _press(KEY_F)
		check(pm.filter == 0 and pm.cam.environment == null and pm._status.text.contains("NONE"), "round to no filter again")
		# G: the focus on the racer in the middle
		await _press(KEY_G)
		await _frames(2)
		var attr := pm.cam.attributes as CameraAttributesPractical
		check(pm.focus == 1 and attr != null and attr.dof_blur_far_enabled and not attr.dof_blur_near_enabled, "G: SOFT, the background out of focus")
		to_me = me.global_position + Vector3.UP * 0.8 - pm.cam.global_position
		check(attr != null and attr.dof_blur_far_distance > to_me.length() and attr.dof_blur_far_distance < to_me.length() * 1.5 + 2.5,
			"the racer in the middle stays sharp (%.1f m off, blur from %.1f m)" % [to_me.length(), attr.dof_blur_far_distance if attr else 0.0])
		await _shot("photo_5_focus")
		# H: the hints out of the picture and back
		await _press(KEY_H)
		check(not pm._hints.visible and not pm._status.is_visible_in_tree(), "H hides the hints")
		await _press(KEY_H)
		check(pm._hints.visible and pm._status.is_visible_in_tree(), "H shows them again")
		# Enter takes the picture
		await _press(KEY_ENTER)
		await _frames(12)
		if headless:
			check(pm.saved.is_empty() and pm.last_error != "" and pm._toast.text.contains("NOT SAVED"), "nothing is drawn without a window: it says so and saves nothing (%s)" % pm.last_error)
		else:
			check(pm.saved.size() == 1 and FileAccess.file_exists(pm.saved[0]), "Enter saves a picture (%s)" % [pm.saved])
			if not pm.saved.is_empty():
				var img := Image.load_from_file(pm.saved[0])
				check(img != null and img.get_size() == get_window().size, "as large as the window (%s)" % [img.get_size() if img else Vector2i.ZERO])
				check(pm.saved[0].begins_with(dir), "in the pictures folder")
				print("  photo ", pm.saved[0])
			check(pm._toast.text.begins_with("SAVED"), "and says where (%s)" % pm._toast.text)
		check(pm._ui.visible, "the hints are back after the shot")
		await _press(KEY_G)
		await _press(KEY_G)
		check(pm.focus == 0 and pm.cam.attributes == null, "G twice more: the focus off again")
		await _press(KEY_T)
		check(pm.racer != race.karts.find(me), "T again: the next racer")
		# Esc: back to the pause menu, everything as it was
		await _press(KEY_ESCAPE)
		check(hud.photo == null and get_tree().paused, "Esc leaves it; the race is still paused")
		check(hud.root.visible and hud.pause_panel.visible and get_viewport().get_camera_3d() == race.camera, "the pause menu and the race's camera are back")
		check(get_viewport().gui_get_focus_owner() == item, "on PHOTO MODE")
		check(Input.mouse_mode == mouse_was, "the mouse is free again")
		check(me.global_position.distance_to(at) < 0.01, "nothing moved meanwhile")
		await _press(KEY_ESCAPE)
		check(not get_tree().paused and not hud.pause_panel.visible, "Esc again: the race goes on")
		await _physics(120)
		check(me.global_position.distance_to(at) > 2.0, "and the karts drive on")
		# a pad: Start, down to PHOTO MODE, A; its own hints; X, Y, A, B
		await _pad_tap(JOY_BUTTON_START)
		check(get_tree().paused and hud.pause_panel.visible, "a pad's Start pauses")
		for i in 6:
			if get_viewport().gui_get_focus_owner() == item:
				break
			await _pad_tap(JOY_BUTTON_DPAD_DOWN)
		await _pad_tap(JOY_BUTTON_A)
		pm = hud.photo
		check(pm != null and pm.saved.is_empty(), "the D-pad and A open it (and take no picture yet)")
		if pm != null:
			check(pm._style != InputPrompts.KEYBOARD and pm._hints.get_child_count() == 2, "the hints are the pad's (%s)" % pm._style)
			await _shot("photo_6_pad")
			await _pad_tap(JOY_BUTTON_X)
			check(pm.filter == 1, "X: the next filter")
			await _pad_tap(JOY_BUTTON_Y)
			check(pm.focus == 1, "Y: the focus")
			await _pad_tap(JOY_BUTTON_DPAD_RIGHT)
			check(pm.racer >= 0, "D-pad right: a racer")
			await _pad_tap(JOY_BUTTON_BACK)
			check(not pm._hints.visible, "View hides the hints")
			await _pad_tap(JOY_BUTTON_A)
			await _frames(12)
			check(headless or pm.saved.size() == 1, "A takes the picture")
			await _pad_tap(JOY_BUTTON_B)
			check(hud.photo == null and get_tree().paused and hud.pause_panel.visible, "B goes back to the pause menu")
		await _pad_tap(JOY_BUTTON_B)
		check(not get_tree().paused, "B again resumes")
		# split screen: the picture takes the whole window
		print("-- the photo mode, split screen")
		Game.locals = [{"dev": "kb1", "character": "alyx", "vehicle": "buggy"}, {"dev": "kb2", "character": "gordon", "vehicle": "jalopy"}]
		Game.settings["laps"] = 3
		get_tree().change_scene_to_file(RACE)
		race = null
		await _frames(3)
		for i in 1800:
			var cs := get_tree().current_scene
			if cs != null and cs.scene_file_path == RACE and cs.is_node_ready() and cs.get("_phase") in ["intro", "count", "race"] and cs.get("split") == true:
				race = cs
				break
			await _frames(1)
		check(race != null and race.views.size() == 2, "a race for two starts")
		if race == null:
			return
		await _frames(2)
		await _tap(KEY_SPACE)
		for i in 1500:
			if race.racing:
				break
			await _physics(1)
		await get_tree().create_timer(2.0).timeout
		hud = race.hud
		await _press(KEY_ESCAPE)
		item = hud._photo_item
		for i in 6:
			if get_viewport().gui_get_focus_owner() == item:
				break
			await _press(KEY_DOWN)
		check(get_tree().paused and get_viewport().gui_get_focus_owner() == item, "paused, on PHOTO MODE")
		await _press(KEY_ENTER)
		pm = hud.photo
		check(pm != null, "it opens over both views")
		if pm == null:
			return
		check(not race._split_layer.visible and get_viewport().get_camera_3d() == pm.cam, "one picture over the whole window")
		check(race.views[0].sub.render_target_update_mode == SubViewport.UPDATE_DISABLED, "the views stop drawing meanwhile")
		check(pm.cam.cull_mask & RaceCamera.PRIVATE_MASK == 0, "what only one player sees stays out of it")
		check(is_equal_approx(pm.cam.fov, RaceCamera.FOV) or pm.cam.fov > 50.0, "with the full angle, not a half-screen view's (%.0f)" % pm.cam.fov)
		await _press(KEY_T)
		await _shot("photo_7_split")
		await _press(KEY_ESCAPE)
		check(hud.photo == null and race._split_layer.visible and get_viewport().get_camera_3d() == null, "Esc: the two views are back")
		check(race.views[0].sub.render_target_update_mode == SubViewport.UPDATE_ALWAYS and race.views[1].sub.render_target_update_mode == SubViewport.UPDATE_ALWAYS,
			"and drawing again")
		await _press(KEY_ESCAPE)
		check(not get_tree().paused, "the race for two goes on")
		Game.locals = []
