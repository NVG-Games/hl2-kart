extends Node
## The game's languages (Lang, locale/ru.po):
##  - how text is looked up: an exact text, its capitals, a pattern with the script's own format in
##    it, a word by a number (1 фраг, 2 фрага, 5 фрагов), pieces in another order, a piece that is
##    translated too, button pictures' names left alone;
##  - the Russian file itself: it is read, no entry asks for a piece its English does not have, the
##    texts the game is known by are there;
##  - Controls: what a Label, a Button and a prompt line show follows the language, there and back;
##  - the first-start screen (the first thing a new player sees) in English and in Russian, in each
##    of its states: the games found, every step of the build with the message tools/setup_assets.py
##    sends for it, a failure, a game missing, no Python. It fits, and in Russian nothing is left
##    in English;
##  - with the built content: a race and a battle in Russian. Every text on the Hud, the pause menu
##    and the results has an entry (nothing left in English), and fits its box;
##  - OPTIONS > GAME > Language by real clicks: РУССКИЙ turns the menu Russian at once, ENGLISH back.
## Linux draws the text with DejaVu Sans, which is not as wide as Windows' Verdana: to see a screen
## fit as Linux lays it out, run this on Windows with HL2KART_UI_FONT=<DejaVuSans.ttf>;<DejaVuSans-Bold.ttf>
## (Hl2Style.FONT_ENV).
## Prints each failure and a total; exits 1 on any failure.
## usage: godot --headless --path . res://tests/lang_test.tscn [-- ci] [-- shots <dir>]
##   ci: without the built content (the first four parts). shots <dir>: run in a window and save
##   pictures of the first-start screen and of the race's screens in Russian there.

func _ready() -> void:
	var r := Runner.new()
	get_tree().root.add_child.call_deferred(r)
	r.ready.connect(r._run, CONNECT_ONE_SHOT)


class Runner:
	extends Node

	const RACE := "res://scenes/race.tscn"
	const Layout := preload("res://tests/editor/case_layout.gd")
	## Text that stays as it is in every language.
	const KEEP := ["HALF-LIFE", "Half-Life", "KART", "CT17", "G-Man", "G-MAN", "Crossfire", "CROSSFIRE", "LAN", "UDP", "OK", "HUD", "MPH", "AUX", "ENGLISH",
		"TAB", "ENTER", "ESC", "SHIFT", "CTRL", "SPACE", "W A S D"]

	var failures := 0
	var checks := 0
	var shots := ""
	var ci := false
	var _saved := {}
	var _latin := RegEx.create_from_string("[A-Za-z]{3,}")
	var _braces := RegEx.create_from_string("\\{[a-z0-9_]+\\}")

	func _init() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS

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

	func _shot(name: String) -> void:
		if shots == "":
			return
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shots.path_join(name + ".png"))
		print("  shot ", name)
		await get_tree().process_frame
		await get_tree().physics_frame

	func _run() -> void:
		var args := OS.get_cmdline_user_args()
		ci = "ci" in args
		var si := args.find("shots")
		if si >= 0 and si + 1 < args.size():
			shots = args[si + 1]
			DirAccess.make_dir_recursive_absolute(shots)
		if DisplayServer.get_name() == "headless":
			get_tree().root.size = Vector2i(1280, 720)
		await _frames(2)
		# (Linux has no Verdana: the log says which font the text was laid out with)
		print("  the interface's font here: %s" % Hl2Style.text_font(false).get_font_name())
		check(Lang.under_test() and Lang.current() == "en",
			"under a test the game starts in English whatever this machine's settings say (language: %s)" % str(Game.settings.get("language", "auto")))
		for key in ["language", "tutorial_seen", "track", "laps", "controls_card", "difficulty", "music_volume", "character",
				"vehicle", "demo", "arena", "battle_time", "battle_frags", "finish_replay"]:
			_saved[key] = Game.settings.get(key)
		_lookup()
		_file()
		await _controls()
		await _first_start()
		if ci:
			print("  ci: without the built content")
		elif not Game.track_installed("city17_circuit"):
			print("  skip the race: no built content on this machine")
		else:
			await _race()
			if Game.track_installed("dm_crossfire"):
				await _battle()
			await _options()
		for key in _saved:
			if _saved[key] == null:
				Game.settings.erase(key)
			else:
				Game.settings[key] = _saved[key]
		# (the click on a language wrote the tests' settings file with this test's race in it: the
		# next test must find what was there before, the HOW TO DRIVE card and the music included)
		if not ci:
			Game.save_settings()
		Lang.apply("en")
		Game.mode = "race"
		Game.stop_music()
		var last := get_tree().current_scene
		if last != null and last.scene_file_path in [RACE, "res://scenes/main.tscn"]:
			get_tree().paused = false
			last.queue_free()
			await _frames(3)
		print("lang_test: %d checks, failures: %d" % [checks, failures])
		get_tree().quit(1 if failures > 0 else 0)

	# ---------------------------------------------------------------- how a text is looked up

	func _lookup() -> void:
		print("-- looking a text up")
		var c := Lang.Catalog.new()
		c.add("NEW RACE", "НОВАЯ ГОНКА")
		c.add("Alyx Vance", "Аликс Вэнс")
		c.add("LAP %d/%d", "КРУГ %d/%d")
		c.add("%s WINS", "ПОБЕДА: %s")
		c.add("%d frags", "%d {1|фраг|фрага|фрагов}")
		c.add("%s by %s", "{2}: %s")
		c.add("{ui_accept} SELECT", "{ui_accept} ВЫБОР")
		c.add("STUCK?  PRESS {%srespawn} %s", "ЗАСТРЯЛИ?  ЖМИТЕ {%srespawn} %s")
		c.add("TO CALL THE CRANE", "— ВЫЗВАТЬ КРАН")
		c.add("by %s", "автор: %s")
		c.add("VOLUME %d%%", "ГРОМКОСТЬ %d %%")
		c.finish()
		check(c.text_for("NEW RACE") == "НОВАЯ ГОНКА", "an exact text")
		check(c.text_for("ALYX VANCE") == "АЛИКС ВЭНС", "its capitals, with no entry of their own")
		check(c.text_for("START RACE") == "", "a text with no entry: none (it is shown as it is)")
		check(c.text_for("LAP 2/3") == "КРУГ 2/3", "a pattern with numbers")
		check(c.text_for("ALYX VANCE WINS") == "ПОБЕДА: АЛИКС ВЭНС", "a pattern whose piece is translated too (%s)" % c.text_for("ALYX VANCE WINS"))
		check(c.text_for("Lonagi WINS") == "ПОБЕДА: Lonagi", "and a piece with no entry is put back as it came")
		check(c.text_for("1 frags") == "1 фраг" and c.text_for("3 frags") == "3 фрага" and c.text_for("5 frags") == "5 фрагов"
			and c.text_for("11 frags") == "11 фрагов" and c.text_for("21 frags") == "21 фраг" and c.text_for("112 frags") == "112 фрагов",
			"a word by the number: 1 фраг, 3 фрага, 5 фрагов, 11 фрагов, 21 фраг")
		check(c.text_for("Canal Run by Sasha") == "Sasha: Canal Run", "pieces in another order (%s)" % c.text_for("Canal Run by Sasha"))
		check(c.text_for("{ui_accept} SELECT") == "{ui_accept} ВЫБОР", "a button picture's name is left alone")
		check(c.text_for("STUCK?  PRESS {p2_respawn} TO CALL THE CRANE") == "ЗАСТРЯЛИ?  ЖМИТЕ {p2_respawn} — ВЫЗВАТЬ КРАН",
			"a pattern with a piece inside a picture's name (%s)" % c.text_for("STUCK?  PRESS {p2_respawn} TO CALL THE CRANE"))
		check(c.text_for("by %s") == "автор: %s", "the format itself, for a script that fills it in")
		check(c.text_for("VOLUME 70%") == "ГРОМКОСТЬ 70 %", "a percent sign in a format (%s)" % c.text_for("VOLUME 70%"))
		check(c.text_for("1:23.45") == "" and c.text_for("8/8") == "" and c.text_for("") == "", "numbers alone are never looked up")
		check(Lang.Catalog.plural(2, PackedStringArray(["один", "много"])) == "много", "two forms: the second serves for the rest")
		check(Lang.wanted("ru") == "ru" and Lang.wanted("en") == "en" and Lang.wanted("auto") == "en" and Lang.wanted("xx") == "en",
			"the setting: a language by name; under a test \"auto\" is English")

	# ---------------------------------------------------------------- the Russian file

	func _file() -> void:
		print("-- locale/ru.po")
		var c := Lang.catalog("ru")
		check(c != null and c.count > 700, "it is read (%d entries)" % (c.count if c else 0))
		if c == null:
			return
		var bad := []
		for r: Dictionary in c.rules:
			var groups := (r["rx"] as RegEx).get_group_count()
			for p in r["parts"]:
				var n := 0
				if p is int:
					n = p
				elif p is Array:
					n = int(p[0])
				if n > groups or (not p is String and n < 1):
					bad.append((r["rx"] as RegEx).get_pattern())
		check(bad.is_empty(), "no entry asks for a piece its English does not have %s" % [bad.slice(0, 3)])
		check(c.duplicates.is_empty(), "no English text has two entries %s" % [c.duplicates.slice(0, 5)])
		var empty := 0
		for id: String in c.exact:
			if str(c.exact[id]).strip_edges() == "" and id.strip_edges() != "":
				empty += 1
		check(empty == 0, "no entry is empty")
		for pair in [["NEW RACE", "НОВАЯ ГОНКА"], ["OPTIONS", "НАСТРОЙКИ"], ["Gordon Freeman", "Гордон Фримен"],
				["GORDON FREEMAN", "ГОРДОН ФРИМЕН"], ["LAP 2/3", "КРУГ 2/3"], ["FINAL LAP", "ПОСЛЕДНИЙ КРУГ"],
				["30 SECONDS", "30 СЕКУНД"], ["1 SECONDS", "1 СЕКУНДА"], ["FRAG!  ALYX", "ФРАГ!  АЛИКС"],
				["{ui_accept} SELECT", "{ui_accept} ВЫБОР"], ["3 MIN", "3 МИН"]]:
			check(c.text_for(pair[0]) == pair[1], "%s is %s (%s)" % [pair[0], pair[1], c.text_for(pair[0])])

	# ---------------------------------------------------------------- Controls follow the language

	func _controls() -> void:
		print("-- Controls")
		var box := VBoxContainer.new()
		add_child(box)
		var label := Label.new()
		label.text = "NEW RACE"
		box.add_child(label)
		var prompt := PromptLabel.new("{ui_accept} SELECT", 16)
		box.add_child(prompt)
		var typed := Label.new()
		typed.text = "BACK"
		Lang.as_typed(typed)
		box.add_child(typed)
		await _frames(2)
		var wide_en := label.get_minimum_size().x
		check(tr("NEW RACE") == "NEW RACE" and prompt.get_parsed_text().contains("SELECT"), "English as the scripts have it")
		Lang.apply("ru")
		await _frames(2)
		check(Lang.current() == "ru" and tr("NEW RACE") == "НОВАЯ ГОНКА", "Russian: a text is looked up")
		check(not is_equal_approx(label.get_minimum_size().x, wide_en), "a Label on show takes the new text by itself (its width changed)")
		check(prompt.get_parsed_text().contains("ВЫБОР") and not prompt.get_parsed_text().contains("SELECT"),
			"a prompt line is built again in it (%s)" % prompt.get_parsed_text().strip_edges())
		var typed_wide := typed.get_minimum_size().x
		Lang.apply("en")
		await _frames(2)
		check(Lang.current() == "en" and is_equal_approx(label.get_minimum_size().x, wide_en) and prompt.get_parsed_text().contains("SELECT"),
			"and back to English")
		check(is_equal_approx(typed.get_minimum_size().x, typed_wide), "a Control marked as typed text is never touched")
		box.queue_free()
		await _frames(1)

	# ---------------------------------------------------------------- the first-start screen

	## The messages tools/setup_assets.py sends for its steps (LABELS there).
	func _setup_labels() -> Array:
		var src := FileAccess.get_file_as_string("res://tools/setup_assets.py")
		var from := src.find("LABELS = {")
		var to := src.find("}", from)
		var out := []
		if from >= 0 and to > from:
			for m in RegEx.create_from_string("\"\\w+\":\\s*\"([^\"]+)\"").search_all(src.substr(from, to - from)):
				out.append(m.get_string(1))
		return out

	## What is wrong with the screen as it stands, added to `bad`: ui_fit's rule (outside the window,
	## squeezed), a label cut, and in another language a text left in English.
	func _boot_state(boot: Control, lang: String, state: String, bad: Array) -> void:
		await _frames(3)
		for p: String in Layout.problems(boot, get_viewport().get_visible_rect()):
			bad.append("%s: %s" % [state, p])
		for c: String in _cut(boot):
			bad.append("%s: cut %s" % [state, c])
		if lang != "en":
			for t: String in _leftovers(boot):
				# (a found game's line is its folder: this machine's own words)
				if not t.begins_with("✔"):
					bad.append("%s: in English: %s" % [state, t.left(60)])
		await _shot("boot_%s_%s" % [lang, state.replace(" ", "_")])

	func _first_start() -> void:
		print("-- the first-start screen")
		var labels := _setup_labels()
		check(labels.size() >= 6, "the build's step messages are read from tools/setup_assets.py (%d)" % labels.size())
		for lang: String in ["en", "ru"]:
			Lang.apply(lang)
			var boot: Control = load("res://scripts/ui/boot.gd").new()
			boot.preview = true
			add_child(boot)
			var bad := []
			# both games found: the build is about to start
			boot._python = "python"
			boot._paths = {"hl2": "C:/Program Files (x86)/Steam/steamapps/common/Half-Life 2",
				"hl1": "C:/Program Files (x86)/Steam/steamapps/common/Half-Life", "hl2_ok": true, "hl1_ok": true}
			boot._refresh()
			boot._status.text = "Found Half-Life 2 and Half-Life. Building starts in a moment..."
			await _boot_state(boot, lang, "found", bad)
			# the build: every step's message
			boot._build.disabled = true
			boot._bar.visible = true
			for i in labels.size():
				boot._bar.value = float(i + 1) / labels.size()
				boot._status.text = "Step %d of %d:  %s..." % [i + 1, labels.size(), labels[i]]
				await _boot_state(boot, lang, "step %d" % (i + 1), bad)
			boot._status.text = "Done. Starting the game..."
			await _boot_state(boot, lang, "done", bad)
			# it failed
			boot._fail("The setup stopped before finishing.")
			await _boot_state(boot, lang, "failed", bad)
			# a game is missing
			boot._error.text = ""
			boot._log_button.visible = false
			boot._paths["hl1"] = ""
			boot._paths["hl1_ok"] = false
			boot._refresh()
			await _boot_state(boot, lang, "a game missing", bad)
			# no Python
			boot._python = ""
			boot._detect()
			await _boot_state(boot, lang, "no python", bad)
			check(bad.is_empty(), "%s: every state of it fits%s (%d: %s)" % [lang, "" if lang == "en" else ", nothing is left in English",
				bad.size(), str(bad.slice(0, 6))])
			boot.queue_free()
			await _frames(2)
		Lang.apply("en")

	# ---------------------------------------------------------------- OPTIONS > GAME > Language

	## A hand's click: move, press, two frames, release (in the canvas's own coordinates).
	func _click(c: Control) -> void:
		var p := c.get_global_rect().get_center()
		var m := InputEventMouseMotion.new()
		m.position = p
		m.global_position = p
		get_viewport().push_input(m, true)
		await _frames(1)
		for down in [true, false]:
			var b := InputEventMouseButton.new()
			b.position = p
			b.global_position = p
			b.button_index = MOUSE_BUTTON_LEFT
			b.pressed = down
			b.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
			get_viewport().push_input(b, true)
			await _frames(2)

	func _button(from: Node, text: String) -> Button:
		for b in from.find_children("*", "Button", true, false):
			if (b as Button).text == text and (b as Button).is_visible_in_tree():
				return b
		return null

	func _options() -> void:
		print("-- OPTIONS > GAME > Language, by clicks")
		Game.mode = "race"
		Game.settings["language"] = "en"
		Lang.apply("en")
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
		var first := menu.items.get_child(0) as Button
		var wide_en := first.get_minimum_size().x
		var o := OptionsPanel.new()
		menu._open(o)
		await _frames(4)
		o.tabs.current_tab = 2
		await _frames(4)
		var ru := _button(o, "РУССКИЙ")
		var en := _button(o, "ENGLISH")
		check(ru != null and en != null and en.button_pressed, "the GAME tab offers ENGLISH and РУССКИЙ, ENGLISH picked")
		if ru == null or en == null:
			return
		await _click(ru)
		await _frames(4)
		check(Lang.current() == "ru" and str(Game.settings["language"]) == "ru", "a click on РУССКИЙ: the game is in Russian (%s)" % Lang.current())
		check(tr("NEW RACE") == "НОВАЯ ГОНКА" and not is_equal_approx(first.get_minimum_size().x, wide_en),
			"the menu behind the dialog changed with it (NEW RACE is %s)" % tr("NEW RACE"))
		check(_leftovers(o).is_empty(), "the GAME tab in Russian: nothing left in English %s" % [_leftovers(o)])
		await _shot("ru_options_game")
		await _click(en)
		await _frames(4)
		check(Lang.current() == "en" and str(Game.settings["language"]) == "en" and is_equal_approx(first.get_minimum_size().x, wide_en),
			"a click on ENGLISH: back to English")
		o.close()
		await _frames(3)

	# ---------------------------------------------------------------- a race and a battle in Russian

	## The text on show under `from` that the language has no entry for.
	func _leftovers(from: Node) -> Array:
		var out := []
		for c in from.find_children("*", "Control", true, false):
			var ctl := c as Control
			if not ctl.is_visible_in_tree() or not ctl.can_auto_translate():
				continue
			var t := ""
			if ctl is PromptLabel:
				t = (ctl as PromptLabel).prompt
			elif ctl is Label or ctl is Button:
				t = str(ctl.get("text"))
			if t == "" or tr(t) != t or t in out:
				continue
			var rest := _braces.sub(t, "", true)
			for k: String in KEEP:
				rest = rest.replace(k, "")
			if _latin.search(rest) != null:
				out.append(t)
		return out

	## Labels whose text is wider than the box they are drawn in.
	func _cut(from: Node) -> Array:
		var out := []
		for c in from.find_children("*", "Label", true, false):
			var l := c as Label
			if not l.is_visible_in_tree() or l.text == "" or l.autowrap_mode != TextServer.AUTOWRAP_OFF or l.clip_text:
				continue
			if l.get_minimum_size().x > l.size.x + 2.0:
				out.append("%s (%d > %d)" % [tr(l.text).left(30), l.get_minimum_size().x, l.size.x])
		return out

	func _start(battle: bool) -> Node:
		Game.locals = []
		Game.test_drive = {}
		Game.mode = "battle" if battle else "race"
		Game.settings["language"] = "ru"
		Game.settings["tutorial_seen"] = true
		Game.settings["controls_card"] = false
		Game.settings["finish_replay"] = false
		Game.settings["track"] = "city17_circuit"
		Game.settings["arena"] = "dm_crossfire"
		Game.settings["battle_time"] = 120
		Game.settings["battle_frags"] = 15
		Game.settings["laps"] = 1
		Game.settings["music_volume"] = 0.0
		Game.settings["character"] = "alyx"
		Game.settings["vehicle"] = "buggy"
		Game.settings["demo"] = false
		Lang.apply("ru")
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

	func _race() -> void:
		print("-- a race in Russian")
		var race := await _start(false)
		check(race != null and race.racing, "a race starts")
		if race == null:
			return
		var hud: Hud = race.hud
		await _frames(10)
		check(_leftovers(hud).is_empty(), "the Hud at GO: nothing left in English %s" % [_leftovers(hud)])
		check(_cut(hud).is_empty(), "and every label fits its box %s" % [_cut(hud)])
		await _shot("ru_race_1_go")
		# the messages a race shows
		for msg in ["FINAL LAP", "SHORTCUT!", "SLIPSTREAM!", "TRICK!", "DOUBLE TRICK!", "FINISH!  1ST", "WRONG WAY", "GO!",
				"LAP 2/3", "1ST PLACE!", "OUT OF THE CAVES!"]:
			check(tr(msg) != msg, "\"%s\" has its Russian (%s)" % [msg, tr(msg)])
		hud.flair("SLIPSTREAM!")
		hud.big_text("FINAL LAP", 2.0)
		await _frames(6)
		check(_cut(hud).is_empty(), "the big messages fit %s" % [_cut(hud)])
		await _shot("ru_race_2_messages")
		# the pause menu
		await _tap(KEY_ESCAPE)
		await _frames(6)
		check(get_tree().paused and hud.pause_panel != null and hud.pause_panel.visible, "Esc pauses")
		check(_leftovers(hud).is_empty(), "the pause menu: nothing left in English %s" % [_leftovers(hud)])
		check(_cut(hud).is_empty(), "and it fits %s" % [_cut(hud)])
		await _shot("ru_race_3_pause")
		await _tap(KEY_ESCAPE)
		await _frames(4)
		# the results
		hud.show_results(race.karts)
		await _frames(8)
		check(hud.results_panel != null, "the results are up")
		check(_leftovers(hud).is_empty(), "the results: nothing left in English %s" % [_leftovers(hud)])
		check(_cut(hud).is_empty(), "and they fit %s" % [_cut(hud)])
		await _shot("ru_race_4_results")

	func _battle() -> void:
		print("-- a battle in Russian")
		var race := await _start(true)
		check(race != null and race.battle != null and race.racing, "a battle starts")
		if race == null or race.battle == null:
			return
		var hud: Hud = race.hud
		var b: Battle = race.battle
		await _frames(10)
		check(_leftovers(hud).is_empty(), "the Hud in a battle: nothing left in English %s" % [_leftovers(hud)])
		check(_cut(hud).is_empty(), "and it fits %s" % [_cut(hud)])
		# a frag, the feed and the strike's line
		var other: Kart = null
		for k: Kart in race.karts:
			if k != race.player:
				other = k
				break
		other.guard_time = 0.0
		other.spin_out(race.player)
		b.strike.state = BattleStrike.State.CALLED
		b.strike.t = 3.0
		b.strike.blasted = false
		await _physics(4)
		await _frames(6)
		check(_leftovers(hud).is_empty(), "a frag, the feed and the strike's countdown: nothing left in English %s" % [_leftovers(hud)])
		check(_cut(hud).is_empty(), "and they fit %s" % [_cut(hud)])
		await _shot("ru_battle_1_frag")
		for msg in ["AIR STRIKE!", "AIR STRIKE IN 5  ·  SHELTERED", "AIR STRIKE IN 5  ·  TO THE BUNKER!", "AIR STRIKE READY IN THE BUNKER",
				"AIR STRIKE\nDRIVE IN", "AIR STRIKE\n1:05", "YOU WIN!", "ALYX WINS", "30 SECONDS", "HIT THE OTHER RACERS: A FRAG A HIT"]:
			check(tr(msg) != msg, "\"%s\" has its Russian (%s)" % [msg.replace("\n", " / "), tr(msg).replace("\n", " / ")])
		hud.show_results(race.karts)
		await _frames(8)
		check(_leftovers(hud).is_empty(), "the battle's results: nothing left in English %s" % [_leftovers(hud)])
		check(_cut(hud).is_empty(), "and they fit %s" % [_cut(hud)])
		await _shot("ru_battle_2_results")
