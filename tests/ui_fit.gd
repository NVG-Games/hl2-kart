extends Node
## Layout check for every menu screen (TRACK EDITOR's home on each tab, NEW RACE's track browser and
## its split-screen players screen, the server browser and the lobby with their TRACK columns included): lists controls that stick out of the
## window or are squeezed below their minimum size, and saves a screenshot of
## each screen. Run at a few window shapes (1600x900, 1280x1024, 2560x1080): --resolution with a
## window, or the optional second argument, which also works headless (it sizes the root window:
## 1280x720 gives a 1600x900 canvas, 1280x1024 1600x1280, 2560x1080 2133x900). Headless the
## screenshots fail to save (no renderer): harmless.
## With a language as the third argument ("ru") the screens are built in it: Russian runs longer
## than English, so each language is checked for fit, and the text a screen still shows in English
## is listed at the end (UNTRANSLATED: no entry in locale/<language>.po; not counted as a problem).
## The font matters as much as the language: Windows draws the text with Verdana, most of Linux
## with DejaVu Sans, and the two are not equally wide. With the environment variable
## HL2KART_UI_FONT=<DejaVuSans.ttf>;<DejaVuSans-Bold.ttf> (Hl2Style.FONT_ENV) the screens are laid
## out on Windows exactly as Linux lays them out, and with HL2KART_UI_FONT=none as a machine that
## has neither font does (1280x800 is the Steam Deck's screen).
## usage: godot --path . --resolution 1600x900 res://tests/ui_fit.tscn -- <out_prefix> [WxH] [language]


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var r := Runner.new(args[0] if args.size() > 0 else "ui_fit", args[1] if args.size() > 1 else "")
	r.lang = args[2] if args.size() > 2 else ""
	get_tree().root.add_child.call_deferred(r)


class Runner:
	extends Node
	## Text that stays as it is in every language: names of keys, pads, formats and the like.
	const KEEP := ["HALF-LIFE", "KART", "CT17", "G-Man", "Crossfire", "CROSSFIRE", "LAN", "UDP", "ENGLISH", "OK", "HUD",
		"Xbox", "XBOX", "PlayStation", "PLAYSTATION", "Nintendo", "NINTENDO", "Steam Deck", "STEAM DECK", "Half-Life",
		"WASD", "ESC", "TAB", "ENTER", "SHIFT", "CTRL", "ALT", "SPACE", "CAPS", "BKSP", "HOME", "END", "DEL", "INS",
		"Song", "Bonus", "github.com", "UPnP", "v0."]
	var out := ""
	var win := Vector2i.ZERO  # the root window's size to test at (ZERO: as it is)
	var lang := ""  # the language to build the screens in ("" = as the settings have it)
	var problems := 0
	var untranslated := {}  # text -> the screen it was first seen on
	var _latin := RegEx.create_from_string("[A-Za-z]{3,}")

	func _init(o: String, size_arg := "") -> void:
		out = o
		var p := size_arg.to_lower().split("x")
		if p.size() == 2 and p[0].is_valid_int() and p[1].is_valid_int():
			win = Vector2i(int(p[0]), int(p[1]))
		process_mode = Node.PROCESS_MODE_ALWAYS

	func _check(screen: String) -> void:
		await get_tree().create_timer(0.7).timeout
		var vr := get_viewport().get_visible_rect()
		var bad := []
		for c in get_tree().root.find_children("*", "Control", true, false):
			var ctl := c as Control
			if not ctl.is_visible_in_tree() or ctl is ScrollBar or ctl.get_parent() is ScrollContainer:
				continue
			if _inside_scroll(ctl):
				continue
			var r := ctl.get_global_rect()
			if r.size.x < 1 or r.size.y < 1:
				continue
			var grow := vr.grow(1.0)
			if not grow.encloses(r) and r.intersects(vr) and not ctl.get_meta("bleed", false):
				var kids := ""
				if ctl is Container:
					for k in ctl.get_children():
						if k is Control and (k as Control).visible:
							kids += " | %s min %s" % [_name(k), (k as Control).get_combined_minimum_size()]
				bad.append("OUTSIDE %s %s%s" % [_name(ctl), r, kids])
			var m := ctl.get_combined_minimum_size()
			if ctl is Label and (ctl as Label).clip_text:
				m.x = 0
			if ctl.size.x + 1 < m.x or ctl.size.y + 1 < m.y:
				bad.append("SQUEEZED %s size %s < min %s" % [_name(ctl), ctl.size, m])
		if lang != "" and lang != "en":
			_leftovers(screen)
		print("[%s] viewport %s: %d problems" % [screen, vr.size, bad.size()])
		for b in bad.slice(0, 12):
			print("    ", b)
		problems += bad.size()
		var img := get_viewport().get_texture().get_image()
		if img:
			img.save_png("%s_%s.png" % [out, screen])

	## The text on show that the language has no entry for (English words left on the screen).
	func _leftovers(screen: String) -> void:
		for c in get_tree().root.find_children("*", "Control", true, false):
			var ctl := c as Control
			if not ctl.is_visible_in_tree() or not ctl.can_auto_translate():
				continue
			var texts: Array = []
			if ctl is PromptLabel:
				texts.append((ctl as PromptLabel).prompt)
			elif ctl is Label or ctl is Button or ctl is LinkButton:
				texts.append(str(ctl.get("text")))
			elif ctl is LineEdit:
				texts.append((ctl as LineEdit).placeholder_text)
			elif ctl is TabBar:
				for i in (ctl as TabBar).tab_count:
					texts.append((ctl as TabBar).get_tab_title(i))
			elif ctl is OptionButton:
				for i in (ctl as OptionButton).item_count:
					texts.append((ctl as OptionButton).get_item_text(i))
			if ctl.tooltip_text != "":
				texts.append(ctl.tooltip_text)
			for t: String in texts:
				# (the now-playing line is a song's own title)
				if t == "" or untranslated.has(t) or tr(t) != t or t.begins_with("♪"):
					continue
				var rest := t
				for k: String in KEEP:
					rest = rest.replace(k, "")
				# (button pictures' names in braces are not text)
				rest = RegEx.create_from_string("\\{[a-z0-9_]+\\}").sub(rest, "", true)
				if _latin.search(rest) != null:
					untranslated[t] = screen

	func _inside_scroll(c: Node) -> bool:
		var p := c.get_parent()
		while p:
			if p is ScrollContainer:
				return true
			p = p.get_parent()
		return false

	func _name(c: Control) -> String:
		var s := "%s:%s" % [c.get_class(), c.name]
		if c is Label:
			s += " '%s'" % (c as Label).text.left(30)
		elif c is Button:
			s += " '%s'" % (c as Button).text.left(30)
		return s

	func _ready() -> void:
		Game.settings["tutorial_seen"] = true
		if lang != "":
			Game.settings["language"] = lang
			Lang.apply(lang)
		if win != Vector2i.ZERO:
			get_tree().root.size = win
			await get_tree().process_frame
		print("window %s, canvas %s" % [get_tree().root.size, get_viewport().get_visible_rect().size])
		get_tree().change_scene_to_file("res://scenes/main.tscn")
		await get_tree().create_timer(1.5).timeout
		var menu: Node = get_tree().current_scene
		await _check("main")
		menu._open_setup()
		await _check("setup")
		print("  rects: root ", menu.root.get_global_rect(), " setup ", menu.setup.get_global_rect(), " margin ", menu.setup.get_child(2).get_global_rect())
		# NEW RACE > MY TRACKS: the track browser over it
		menu.setup.my_card.pressed.emit()
		await _check("track_browser")
		if menu.setup.browser and is_instance_valid(menu.setup.browser):
			menu.setup.browser.close()
		# NEW RACE > SPLIT SCREEN: the players screen with one player, then with four
		menu.setup.open_split()
		await _check("split_one")
		for d in ["kb2", "pad:0", "pad:1"]:
			menu.setup.split._join(d, false)
		await _check("split_four")
		menu.setup._close_split()
		menu.setup.back.emit()
		# BATTLE: the same screen with a battle's rules and the arenas
		await get_tree().process_frame
		menu._open_setup(true)
		await _check("battle")
		menu.setup.back.emit()
		await get_tree().process_frame
		# TRACK EDITOR's home, each tab (the first-visit card shows on TEMPLATES)
		menu._open_editor_home()
		await get_tree().process_frame
		var home: EditorHome = menu.home
		if home._dialog_open():
			home.dialog.queue_free()
		for t in EditorHome.TABS:
			home.show_tab(t)
			await _check("editor_home_" + t)
		home.back.emit()
		var o := OptionsPanel.new()
		menu._open(o)
		for i in o.pages.size():
			o._show_tab(i)
			await _check("options_%d" % i)
		o.close()
		var h := HowToPlay.new()
		menu._open(h)
		for i in h.pages.size():
			h._show(i)
			await _check("howto_%d" % i)
		h.close()
		menu._open(SoundtrackPanel.new())
		await _check("soundtrack")
		menu.dialog.close()
		menu._open_browser()
		# a server on a custom track (a fake LAN reply), selected: the TRACK column and its line
		var sb := menu.dialog as ServerBrowser
		sb._on_found({"address": "192.0.2.10", "port": 27015, "name": "Canal GP", "map": "Canal Run With A Very Long Name Here",
			"cu": 1, "msha": "0123456789abcdef", "mkb": 1400, "mau": "Sasha", "players": 3, "max": 8, "state": "lobby",
			"ping": 42, "compatible": true, "list": ["Gordon", "Alyx", "Barney"]})
		var row := sb.list.get_root().get_child(sb.list.get_root().get_child_count() - 1)
		sb.list.set_selected(row, 1)
		sb._show_selected()
		await _check("browser")
		menu.dialog.close()
		menu._open_create()
		await _check("create")
		Game.settings["host_port"] = 27290
		Game.settings["host_upnp"] = false
		(menu.dialog as CreateServer)._start()
		await get_tree().create_timer(1.0).timeout
		await _check("lobby")
		# the TRACK column's longest text
		var lobby: Lobby = menu.lobby
		if lobby and lobby._track_cells.has(1):
			Lobby.fill_track_cell(lobby._track_cells[1], {"track": "fail", "why": "stalled"})
			await _check("lobby_no_track")
		Net.leave()
		if lang != "" and lang != "en":
			print("UNTRANSLATED %d" % untranslated.size())
			for t: String in untranslated:
				print("    [%s] %s" % [untranslated[t], t.replace("\n", "\\n").left(150)])
		print("TOTAL PROBLEMS ", problems)
		get_tree().quit()
