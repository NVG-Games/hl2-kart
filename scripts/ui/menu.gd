extends Node3D
## Main menu in the manner of Half-Life 2's GameUI: a full-screen scene
## (sharp in-game stills, slow drift and cross-fade), the HALF-LIFE² logo,
## a short column of Verdana menu entries, a now-playing strip. B on the menu goes to QUIT (it
## does not quit); a pad plugged in or pulled out shows a note in the top right corner.
## TRACK EDITOR opens EditorHome; coming back from the editor (EditorSession.return_to) reopens
## it or CREATE SERVER with the track; `-- --editor [file.hl2kt | template:<id>]` opens the home,
## a file or a new track at start.

## the stills behind the menu (tests/render_ui_assets): Highway 17's own shots, then every other
## track's (named by its id, Game.TRACKS) that has been rendered
const BACKGROUNDS := ["grid", "city", "coast", "canal"]
const BG_SECONDS := 18.0
const EDITOR_SCENE := "res://scenes/editor.tscn"
const RACE_SCENE := "res://scenes/race.tscn"
## TRACK EDITOR's place in the column (after CREATE SERVER)
const EDITOR_ITEM := 4

## The command line's --editor was acted on (once per run)
static var _args_done := false

var ui: CanvasLayer
var root: Control
var bg_a: TextureRect
var bg_b: TextureRect
var title_box: Control
var items: VBoxContainer
var now_playing: NowPlaying
var update_box: Control
var setup: RaceSetup
var home: EditorHome
var lobby: Lobby
var dialog: Dialog
var _connecting: MessageBox
var _toast: PanelContainer
var _toast_label: Label
var _toast_tween: Tween
var _bg_index := 0
var _bg_t := 0.0
var _textures: Array[Texture2D] = []


func _ready() -> void:
	if Net.headless_role():
		return
	Game.settings["demo"] = false
	add_to_group(InputPrompts.SCREEN_GROUP)
	ui = CanvasLayer.new()
	add_child(ui)
	root = Control.new()
	root.theme = UiKit.theme()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.add_child(root)
	_build_background()
	_build_title()
	_build_items()
	now_playing = NowPlaying.new()
	now_playing.anchor_left = 1.0
	now_playing.anchor_right = 1.0
	now_playing.anchor_top = 1.0
	now_playing.anchor_bottom = 1.0
	# grows to the left from the corner, however long the title is
	now_playing.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	now_playing.offset_left = -36
	now_playing.offset_right = -36
	now_playing.offset_top = -82
	now_playing.offset_bottom = -32
	now_playing.open_soundtrack.connect(func(): _open(SoundtrackPanel.new()))
	root.add_child(now_playing)
	_build_version()
	_build_toast()
	InputPrompts.pad_connected.connect(_on_pad_connected)
	InputPrompts.pad_disconnected.connect(_on_pad_disconnected)
	if Game.now_playing == "":
		Game.play_music_mode("menu")
	Net.joined.connect(_on_joined)
	Net.connect_failed.connect(_on_connect_failed)
	Net.left.connect(_on_left)
	if Net.active and Net.state in ["lobby", "race_wait"]:
		_open_lobby.call_deferred()
		return
	if _apply_return() or _apply_args():
		return
	if Net.notice != "":
		_message.call_deferred("DISCONNECTED", Net.notice)
		Net.notice = ""
	if not Game.settings.get("tutorial_seen", false):
		Game.settings["tutorial_seen"] = true
		Game.save_settings()
		_open.call_deferred(HowToPlay.new())
	else:
		(items.get_child(0) as Control).grab_focus.call_deferred()


# ---------------------------------------------------------------- background
func _build_background() -> void:
	for n: String in BACKGROUNDS + Game.TRACKS.map(func(tr: Dictionary) -> String: return tr["id"]):
		var path := "res://assets/ui/backgrounds/%s.png" % n
		var t: Texture2D = load(path) if ResourceLoader.exists(path) else null
		if t:
			_textures.append(t)
	_textures.shuffle()
	bg_a = _bg_rect()
	bg_a.set_meta("bleed", true)
	bg_b = _bg_rect()
	bg_b.set_meta("bleed", true)
	bg_b.modulate.a = 0.0
	bg_a.texture = _textures[0] if not _textures.is_empty() else null
	var shade := TextureRect.new()
	var g := GradientTexture2D.new()
	var grad := Gradient.new()
	grad.set_color(0, Color(0, 0, 0, 0.82))
	grad.add_point(0.45, Color(0, 0, 0, 0.35))
	grad.set_color(grad.get_point_count() - 1, Color(0, 0, 0, 0.05))
	g.gradient = grad
	g.fill_to = Vector2(1, 0)
	shade.texture = g
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(shade)


func _bg_rect() -> TextureRect:
	var r := TextureRect.new()
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(r)
	return r


func _process(delta: float) -> void:
	if bg_a == null:
		return
	_bg_t += delta
	# slow push-in on the current still, cross-fade to the next one
	var k := clampf(_bg_t / BG_SECONDS, 0.0, 1.0)
	var vs := get_viewport().get_visible_rect().size
	for r in [bg_a, bg_b]:
		r.pivot_offset = vs * 0.5
	bg_a.scale = Vector2.ONE * (1.0 + 0.045 * k)
	if _bg_t > BG_SECONDS - 2.0 and _textures.size() > 1:
		var f := clampf((_bg_t - (BG_SECONDS - 2.0)) / 2.0, 0.0, 1.0)
		if bg_b.texture == null or f == 0.0:
			bg_b.texture = _textures[(_bg_index + 1) % _textures.size()]
		bg_b.scale = Vector2.ONE
		bg_b.modulate.a = f
		if f >= 1.0:
			_bg_index = (_bg_index + 1) % _textures.size()
			bg_a.texture = bg_b.texture
			bg_a.scale = Vector2.ONE
			bg_b.modulate.a = 0.0
			bg_b.texture = null
			_bg_t = 0.0


# ---------------------------------------------------------------- title + items
func _build_title() -> void:
	title_box = Control.new()
	title_box.position = Vector2(118, 150)
	root.add_child(title_box)
	var logo_font := FontVariation.new()
	logo_font.base_font = Hl2Style.numbers_font()
	logo_font.spacing_glyph = -20
	var logo := Label.new()
	logo.text = "HALF-LIFE'"
	logo.add_theme_font_override("font", logo_font)
	logo.add_theme_font_size_override("font_size", 82)
	logo.add_theme_color_override("font_color", Color(1, 1, 1, 0.96))
	title_box.add_child(logo)
	var kart_font := FontVariation.new()
	kart_font.base_font = UiKit.font(true)
	kart_font.spacing_glyph = 10
	var kart := Label.new()
	kart.text = "KART"
	kart.add_theme_font_override("font", kart_font)
	kart.add_theme_font_size_override("font_size", 40)
	kart.add_theme_color_override("font_color", Hl2Style.BRIGHT)
	kart.position = Vector2(8, 98)
	title_box.add_child(kart)


func _build_items() -> void:
	items = VBoxContainer.new()
	items.anchor_top = 1.0
	items.anchor_bottom = 1.0
	items.offset_left = 120
	items.offset_top = -548
	items.offset_right = 700
	items.offset_bottom = -110
	items.add_theme_constant_override("separation", 18)
	root.add_child(items)
	var entries := [
		["NEW RACE", _open_setup],
		["BATTLE", _open_setup.bind(true)],
		["FIND SERVERS", _open_browser],
		["CREATE SERVER", _open_create],
		["TRACK EDITOR", _open_editor_home],
		["HOW TO PLAY", func(): _open(HowToPlay.new())],
		["SOUNDTRACK", func(): _open(SoundtrackPanel.new())],
		["OPTIONS", func(): _open(OptionsPanel.new())],
		["QUIT", func(): get_tree().quit()],
	]
	for e in entries:
		var b := UiKit.menu_item(e[0])
		b.pressed.connect(e[1])
		items.add_child(b)


## Version in the corner, and a download button when GitHub has a newer release.
func _build_version() -> void:
	var col := VBoxContainer.new()
	col.anchor_top = 1.0
	col.anchor_bottom = 1.0
	col.offset_left = 120
	col.offset_bottom = -32
	col.grow_vertical = Control.GROW_DIRECTION_BEGIN
	col.add_theme_constant_override("separation", 8)
	root.add_child(col)
	update_box = col
	# the version, and with a pad what confirms (the first screen a pad player sees)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 30)
	col.add_child(row)
	var ver := UiKit.label("v" + Game.version, 14, Color(1, 1, 1, 0.4))
	ver.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(ver)
	row.add_child(PromptBar.new([["{ui_accept} SELECT", "pad"]]))
	var up := Updater.new()
	add_child(up)
	up.update_available.connect(func(new_version: String, url: String):
		var b := UiKit.button("UPDATE AVAILABLE: v%s  ·  DOWNLOAD" % new_version, 380)
		b.add_theme_color_override("font_color", UiKit.ORANGE)
		b.pressed.connect(func(): OS.shell_open(url))
		col.add_child(b)
		col.move_child(b, 0))
	up.check()


## The safety net (InputPrompts): the first entry, while the menu shows (NEW RACE and the lobby
## have their own).
func focus_default() -> bool:
	if items == null or not items.visible or items.get_child_count() == 0:
		return false
	(items.get_child(0) as Control).grab_focus()
	return true


func _unhandled_input(event: InputEvent) -> void:
	# B on the main menu itself: to QUIT, as on a console (a second press is up to the player)
	if items and items.visible and event.is_action_pressed("ui_cancel") and (dialog == null or not is_instance_valid(dialog)):
		get_viewport().set_input_as_handled()
		var quit := items.get_child(items.get_child_count() - 1) as Control
		if not quit.has_focus():
			quit.grab_focus()


# ---------------------------------------------------------------- pad notes
func _build_toast() -> void:
	_toast = PanelContainer.new()
	_toast.add_theme_stylebox_override("panel", UiKit.box(Color(0, 0, 0, 0.72), Color(1, 1, 1, 0.1), 1, 4, 14))
	# top right: no dialog reaches the screen's top there (bottom right it hid CLOSE and DONE)
	_toast.anchor_left = 1.0
	_toast.anchor_right = 1.0
	_toast.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_toast.offset_left = -36
	_toast.offset_right = -36
	_toast.offset_top = 24
	_toast.offset_bottom = 24
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast.visible = false
	_toast_label = UiKit.label("", 16, Hl2Style.BRIGHT, true)
	_toast.add_child(_toast_label)
	ui.add_child(_toast)


## A short note top right (over NEW RACE and the lobby too) that fades after a few seconds.
func toast(text: String) -> void:
	if _toast == null:
		return
	_toast_label.text = text
	_toast.visible = true
	_toast.modulate.a = 1.0
	if _toast_tween:
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_interval(3.0)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.6)
	_toast_tween.tween_callback(func(): _toast.visible = false)


func _on_pad_connected(_device: int, pad_name: String) -> void:
	toast("%s connected" % (pad_name if pad_name != "" else "Controller"))
	Game.play_ui("res://assets/sound/buttons/blip1.wav", -8.0)


func _on_pad_disconnected(_device: int, pad_name: String) -> void:
	toast("%s disconnected" % (pad_name if pad_name != "" else "Controller"))


func _set_menu_visible(v: bool) -> void:
	title_box.visible = v
	items.visible = v
	now_playing.visible = v
	if update_box:
		update_box.visible = v


func _open(d: Dialog) -> void:
	if dialog and is_instance_valid(dialog):
		dialog.queue_free()
	dialog = d
	root.add_child(d)
	# the version and the pad's SELECT hint sit just under a tall dialog: a second, stale hint
	if update_box:
		update_box.visible = false
	var last := get_viewport().gui_get_focus_owner()
	d.closed.connect(func():
		if update_box and items.visible:
			update_box.visible = true
		if setup == null and lobby == null and home == null and items.get_child_count() > 0:
			(items.get_child(0) if last == null or not is_instance_valid(last) else last).grab_focus())


## NEW RACE, or with `battle` the BATTLE screen (the same screen with a battle's rules and arenas).
func _open_setup(battle := false) -> void:
	setup = RaceSetup.new(battle)
	root.add_child(setup)
	_set_menu_visible(false)
	setup.back.connect(func():
		Game.save_settings()
		Game.mode = "race"
		setup.queue_free()
		setup = null
		_set_menu_visible(true)
		(items.get_child(1 if battle else 0) as Control).grab_focus())
	setup.start.connect(_go_race)
	setup.focus_default.call_deferred()


## START RACE: the screen fades out, then the race loads. A custom track that is not built in memory
## yet is compiled first behind the fade (CustomTracks.prepare, "PREPARING TRACK..."), so the race
## scene never compiles; a failure fades back to NEW RACE with the reason.
func _go_race() -> void:
	Game.save_settings()
	Game.play_ui("res://assets/sound/buttons/combine_button1.wav", -2.0)
	Game.stop_music()
	var id := str(Game.settings.get("arena" if Game.mode == "battle" else "track", ""))
	var prep := CustomTracks.is_custom(id) and id != CustomTracks.EDIT_ID and not CustomTracks.is_prepared(id)
	var cover := _cover("PREPARING TRACK..." if prep else "LOADING...")
	var tw := create_tween()
	tw.tween_property(cover[0], "color:a", 1.0, 0.35)
	tw.parallel().tween_property(cover[1], "modulate:a", 1.0, 0.35)
	tw.tween_interval(0.05)
	if not prep:
		tw.tween_callback(_load_race.bind(id))
		return
	tw.tween_callback(func(): CustomTracks.prepare(id, _on_prepared.bind(id, cover)))


func _on_prepared(ok: bool, reason: String, id: String, cover: Array) -> void:
	if ok:
		(cover[1] as Label).text = "LOADING..."
		_load_race(id)
		return
	# back to NEW RACE, with why
	var tw := create_tween()
	tw.tween_property(cover[0], "color:a", 0.0, 0.3)
	tw.parallel().tween_property(cover[1], "modulate:a", 0.0, 0.3)
	tw.tween_callback(func():
		for n in cover:
			(n as Node).queue_free())
	Game.play_music_mode("menu")
	if setup:
		setup.start_failed()
	_message("TRACK", "%s could not be prepared: %s" % [Game.track(id).get("name", "The track"), reason if reason != "" else "unknown error"])


func _load_race(id: String) -> void:
	if CustomTracks.is_custom(id) and id != CustomTracks.EDIT_ID:
		CustomTracks.set_current(id)
	get_tree().change_scene_to_file(RACE_SCENE)


## A black cover over the screen with a line in the corner, both transparent: [ColorRect, Label].
func _cover(text: String) -> Array:
	var fade := ColorRect.new()
	fade.color = Color(0, 0, 0, 0)
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(fade)
	# (where the race's loading card has its word: it does not jump at the scene change)
	var loading := UiKit.loading_word(text)
	loading.modulate.a = 0.0
	root.add_child(loading)
	return [fade, loading]


# ---------------------------------------------------------------- track editor
## TRACK EDITOR: its home, the RaceSetup way (the menu hidden, BACK brings it back on TRACK EDITOR).
func _open_editor_home(tab := "") -> void:
	if home != null and is_instance_valid(home):
		return
	if dialog and is_instance_valid(dialog):
		dialog.queue_free()
	home = EditorHome.new()
	home.start_tab = tab
	root.add_child(home)
	_set_menu_visible(false)
	home.back.connect(_close_home.bind(true))
	home.open_editor.connect(_go_editor)
	home.play.connect(_on_home_play)
	home.host.connect(_on_home_host)
	home.focus_default.call_deferred()


func _close_home(focus := true) -> void:
	Game.save_settings()
	if home != null and is_instance_valid(home):
		home.queue_free()
	home = null
	_set_menu_visible(true)
	if focus:
		(items.get_child(EDITOR_ITEM) as Control).grab_focus()


## PLAY in the home: NEW RACE with the track picked (EditorHome set it).
func _on_home_play(_id: String) -> void:
	_close_home(false)
	_open_setup()


## HOST in the home: EditorHome set return_to "host" and host_track; CREATE SERVER takes them.
func _on_home_host(_id: String) -> void:
	_close_home(false)
	_apply_return()


## The editor scene with the session's track (EditorSession.current() holds it), behind a fade.
func _go_editor() -> void:
	Game.save_settings()
	var cover := _cover("LOADING...")
	var tw := create_tween()
	tw.tween_property(cover[0], "color:a", 1.0, 0.25)
	tw.parallel().tween_property(cover[1], "modulate:a", 1.0, 0.25)
	tw.tween_callback(func(): get_tree().change_scene_to_file(EDITOR_SCENE))


## Back from the editor (EditorSession.return_to, used once): "home" reopens TRACK EDITOR's home,
## "host" opens CREATE SERVER with the track picked (it takes EditorSession.host_track).
func _apply_return() -> bool:
	var s = Game.editor
	if s == null:
		return false
	var to := str(s.get("return_to"))
	if to == "":
		return false
	s.set("return_to", "")
	match to:
		"home":
			_open_editor_home.call_deferred()
		"host":
			_open_create.call_deferred()
		_:
			return false
	return true


## The command line, once a run (open_from_args).
func _apply_args() -> bool:
	if _args_done:
		return false
	_args_done = true
	return open_from_args(OS.get_cmdline_user_args()) != ""


## `-- --editor` opens TRACK EDITOR's home, `-- --editor <file.hl2kt>` that file in the editor,
## `-- --editor template:<id>` a new unsaved track from the template. "home" | "editor" | "" (no
## --editor). A file that does not open: the home, with why in the corner.
func open_from_args(a: PackedStringArray) -> String:
	var i := a.find("--editor")
	if i < 0:
		return ""
	var what := a[i + 1] if i + 1 < a.size() and not a[i + 1].begins_with("--") else ""
	if what == "":
		_open_editor_home.call_deferred()
		return "home"
	var s := EditorSession.current()
	if what.begins_with(TrackList.TEMPLATE_PREFIX):
		s.create(what.trim_prefix(TrackList.TEMPLATE_PREFIX))
	else:
		var why := s.open(what)
		if why != "":
			push_warning("--editor %s: %s" % [what, why])
			_open_editor_home.call_deferred()
			toast.call_deferred("%s: %s" % [what.get_file(), why])
			return "home"
	s.return_to = ""
	_go_editor.call_deferred()
	return "editor"


# ---------------------------------------------------------------- multiplayer
func _message(title: String, text: String) -> void:
	_open(MessageBox.new(title, text))


func _open_browser() -> void:
	var b := ServerBrowser.new()
	b.join_requested.connect(_join)
	_open(b)


func _open_create() -> void:
	var c := CreateServer.new()
	c.hosted.connect(func(): _open_lobby.call_deferred())
	_open(c)


func _join(address: String, port: int, password: String) -> void:
	if Net.join(address, port, password) != OK:
		_connect_error("CONNECT", Net.last_error)
		return
	_connecting = MessageBox.new("CONNECTING", "Connecting to %s:%d ..." % [address, port], false, false, "", "CANCEL")
	_connecting.answered.connect(func(_ok, _t):
		_connecting = null
		Net.leave())
	root.add_child(_connecting)


## The CONNECTING box goes (without answering: that would leave the server); the focus goes back
## where it was before it opened (the browser's list or CONNECT).
func _close_connecting() -> void:
	if _connecting and is_instance_valid(_connecting):
		var c := _connecting
		_connecting = null
		for con in c.answered.get_connections():
			c.answered.disconnect(con["callable"])
		c.close()


func _on_joined() -> void:
	_close_connecting()
	if dialog and is_instance_valid(dialog):
		dialog.queue_free()
	_open_lobby()


func _on_connect_failed(reason: String) -> void:
	_close_connecting()
	_connect_error("COULD NOT CONNECT", reason)


## A failed connection: said under FIND SERVERS' list when it is open (the player stays in it),
## otherwise in a message.
func _connect_error(title: String, reason: String) -> void:
	if is_instance_valid(dialog) and dialog is ServerBrowser and not dialog.is_queued_for_deletion():
		(dialog as ServerBrowser).show_error("%s: %s" % [title.capitalize(), reason])
	else:
		_message(title, reason)


func _on_left(reason: String) -> void:
	Net.notice = ""
	if lobby and is_instance_valid(lobby):
		lobby.queue_free()
		lobby = null
		_set_menu_visible(true)
		(items.get_child(0) as Control).grab_focus()
	if reason != "":
		_message("DISCONNECTED", reason)


func _open_lobby() -> void:
	if lobby and is_instance_valid(lobby):
		return
	if not Net.active:
		return
	lobby = Lobby.new()
	root.add_child(lobby)
	_set_menu_visible(false)
	lobby.leave_requested.connect(func():
		Game.save_settings()
		Net.leave()
		if lobby and is_instance_valid(lobby):
			lobby.queue_free()
		lobby = null
		_set_menu_visible(true)
		(items.get_child(0) as Control).grab_focus())
