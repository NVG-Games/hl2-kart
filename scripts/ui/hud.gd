class_name Hud
extends CanvasLayer
## Race HUD laid out like HL2's HudLayout.res (640x480 units scaled up):
## POSITION/LAP where HEALTH/SUIT sit, MPH where AMMO sits, AUX POWER bar
## for drift charge, weapon-selection box for the held item. Every control it names shows as the
## player's binding on the device in use (PromptLabel): the rescue hint, the intro's SKIP, the
## item box's corner and the hints under the pause menu and the results. Beside the pause menu a
## panel shows the controls on a picture of the pad or keyboard in use (PauseControls).
## In a split-screen race (Race.split) there is one Hud a player, in its view (Mode.VIEW: that
## player's counters, item, messages and prompts, with its own device's keys), and one over the
## whole screen (Mode.OVERLAY: the pause menu, each player's keys beside it, and the results).
## In a battle (Race.battle) the LAP box counts FRAGS, TIME counts down, the standings are the
## scoreboard, a feed under TIME says who hit whom, the map is the arena's plan and the line under
## the item box tells of the arena's air strike.

## FULL: the whole Hud of an ordinary race. VIEW: one split-screen player's, inside its view.
## OVERLAY: what the split-screen players share, over every view.
enum Mode { FULL, VIEW, OVERLAY }

const U := Hl2Style.UNIT
# HudHealth / HudSuit geometry (layout units): the label, the big digits and the small "/N"
# sit on one baseline; digits and "/N" are right-aligned on the box's inner edge, and the boxes
# are wide enough for the longest label, a gap and "8/8"
const PAD := 8.0  # text_xpos: label inset, and the space kept right of the "/N"
const BASELINE := 30.0  # from the box top: 30 U digits come out centred in the 38 U box
const LABEL_GAP := 7.0  # between the longest label and the digit column
const OF_GAP := 1.5  # between the digits and the small "/N"
const WRONG_RED := Color8(255, 48, 32)
## The test drive's errors under PAUSED: a lighter red that reads on the pause dim.
const PAUSE_RED := Color(1.0, 0.35, 0.3)

var race
var mode := Mode.FULL
## A view's Hud: the kart it is for and the camera that follows it (null: the race's player and camera).
var kart: Kart
var cam: Camera3D
## A view's Hud: its player's number (0-3; -1 otherwise), device and action prefix ("p2_").
var index := -1
var device := ""
var prefix := ""
var root: Control
var pos_num: Label
var pos_of: Label
var lap_num: Label
var lap_of: Label
var speed_num: Label
var time_lbl: Label
var aux_bar: Array[ColorRect] = []
var aux_label: Label
var item_box: Panel
var item_name: Label
var item_view: SubViewport
var item_holder: Node3D
var item_tex: TextureRect
var big: Label
var big_t := 0.0
## a smaller line under the big message for what the driving earns (SLIPSTREAM!, TRICK!): flair()
var flair_lbl: Label
var _flair_t := 0.0
## a battle's feed under the TIME box: who scored on whom, newest at the foot
var feed_box: VBoxContainer
var _feed_seen := -1
const FLAIR_TIME := 1.1
const SLIP_BLUE := Color8(150, 220, 255, 235)
## the big message's type size, for a message that fits its box (big_text sets a longer one smaller)
const BIG_FONT := 92
var rescue_hint: Control
var rescue_label: PromptLabel
var _rescue_t := 0.0
var skip_hint: PromptLabel  # offline intro: "[A] SKIP"
var item_glyph: InputGlyph  # use_item's button in the item box's corner
var standings: VBoxContainer
var minimap: Control
var pause_panel: Control
## PHOTO MODE while it is open (from the pause menu of an offline race), and its menu entry
var photo: PhotoMode
var _photo_item: Button
## Beside the pause column (and the online MENU): the controls for the device in use.
var controls_panel: Control
var results_panel: Control
var _shown_item := ""
var _roulette_t := 0.0
# online: chat feed (HL-style, bottom left) and the say line
var chat_feed: VBoxContainer
var chat_input: LineEdit
var _results_left := -1.0
var _results_note: Label
var _counter_w := 118.0  # POSITION / LAP / AUX POWER box width, fitted to the label + "8/8"
var _tint: ColorRect  # a splash of water / slime over the screen when the player goes in
var _lock_ui: Control  # a hazard's gun locked on the player: a chevron pointing at it
var _lock_beep := 0.0
# under the item box: WRONG WAY, or the first time the player nears a fork, where the shortcut goes
var _notice: Panel
var _notice_lbl: Label
var _wrong_t := 0.0  # seconds the player's kart has been driving against its road
var _wrong_back := 0.0  # metres of road it went back meanwhile
var _wrong_beep := 0.0
var _wrong_route := -2
var _wrong_pos := 0.0
var _hinted := {}  # branch index -> its fork was shown
var _hint := ""
var _hint_t := 0.0
var _pad_note: Label  # beside PAUSED: the pad the player was using went away / is back
var _pad_sub: Label  # ...and under it what to do
## A test drive: "TEST DRIVE" above the AUX POWER box, with the track's validation errors when it
## has some ("TEST DRIVE · 2 ERRORS: fix them before you host"); watching a bot, how to fast forward.
## Paused, the line shows under PAUSED instead (pause_test_line): the pause menu covers this one.
var test_line: Label
## The test drive's line in the pause menu, under PAUSED ("TEST DRIVE · 1 ERROR: fix it before you
## host"); null outside a test drive.
var pause_test_line: Label


## `view`: the SplitView a Mode.VIEW Hud belongs to (its kart, camera, player number and device).
func setup(r, mode_ := Mode.FULL, view: SplitView = null) -> void:
	race = r
	mode = mode_
	if view != null:
		kart = view.kart
		cam = view.camera
		index = view.index
		device = view.device
		prefix = LocalPlayers.prefix(index)
	layer = 5
	process_mode = Node.PROCESS_MODE_ALWAYS
	root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	if mode == Mode.OVERLAY:
		_setup_overlay()
		return
	# under every panel: a wash of colour when the player's kart goes into water / slime
	_tint = ColorRect.new()
	_tint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tint.color = Color(0, 0, 0, 0)
	root.add_child(_tint)
	_build_counters()
	_build_aux()
	_build_item()
	_build_time()
	_build_standings()
	_build_minimap()
	_build_lock_warning()
	_build_notice()
	if race.is_test_drive():
		_build_test_line()
	_build_big()
	_build_flair()
	_build_rescue_hint()
	if race.battle != null:
		_build_feed()
		race.battle.fragged.connect(_on_frag)
	if mode == Mode.VIEW:
		_build_tag()
		# (one view draws every item's model once; the others share what it loaded)
		if index == 0:
			_prewarm_items()
		return
	_build_skip_hint()
	_build_pause()
	add_to_group(InputPrompts.SCREEN_GROUP)
	# the pad the player was using went away: offline the race pauses, online a notice shows
	InputPrompts.controller_lost.connect(_on_controller_lost)
	InputPrompts.controller_back.connect(_on_controller_back)
	if race.online:
		_build_chat()
	# what effects, items and hazards first draw mid-race is drawn once now, while the race loads
	Effects.prewarm(race.camera, race.track)
	_prewarm_items()


## The split-screen players' shared Hud: the intro's SKIP, the pause menu and the results.
func _setup_overlay() -> void:
	_build_big()
	_build_skip_hint()
	_build_pause()
	add_to_group(InputPrompts.SCREEN_GROUP)
	# a player's own pad went away: the race pauses and says whose
	InputPrompts.pad_disconnected.connect(_on_player_pad.bind(false))
	InputPrompts.pad_connected.connect(_on_player_pad.bind(true))
	Effects.prewarm(race.camera, race.track)


## The kart this Hud shows: its view's player, or the race's.
func _kart() -> Kart:
	return kart if kart != null else race.player


func _cam() -> Camera3D:
	return cam if cam != null else race.camera


func _build_big() -> void:
	big = Hl2Style.number("", 120, Hl2Style.BRIGHT)
	big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	big.set_anchors_preset(Control.PRESET_CENTER)
	big.position = Vector2(-500, -220)
	big.size = Vector2(1000, 160)
	big.label_settings.font = Hl2Style.text_font(true)
	big.label_settings.font_size = BIG_FONT
	root.add_child(big)


func _build_flair() -> void:
	flair_lbl = Hl2Style.label("", 40, Hl2Style.BRIGHT)
	flair_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	flair_lbl.label_settings.outline_size = 10
	flair_lbl.label_settings.outline_color = Color(0, 0, 0, 0.55)
	flair_lbl.set_anchors_preset(Control.PRESET_CENTER)
	flair_lbl.position = Vector2(-400, -60)
	flair_lbl.size = Vector2(800, 56)
	flair_lbl.pivot_offset = Vector2(400, 28)
	flair_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flair_lbl.visible = false
	root.add_child(flair_lbl)


## A short line under the big message: what the driving has just earned (SLIPSTREAM!, TRICK!). It
## pops in a little larger and fades; the big message (LAP 2/3, FINAL LAP) stays as it is.
func flair(text: String, color := Hl2Style.BRIGHT) -> void:
	if flair_lbl == null:
		return
	flair_lbl.text = text
	flair_lbl.label_settings.font_color = color
	flair_lbl.visible = true
	flair_lbl.modulate.a = 1.0
	flair_lbl.scale = Vector2(1.35, 1.35)
	_flair_t = FLAIR_TIME


## A battle's feed: up to Battle.FEED_MAX lines under the TIME box, right-aligned.
func _build_feed() -> void:
	feed_box = VBoxContainer.new()
	feed_box.anchor_left = 1.0
	feed_box.anchor_right = 1.0
	feed_box.offset_left = -16 * U - 420
	feed_box.offset_right = -16 * U
	feed_box.offset_top = 40 * U
	feed_box.add_theme_constant_override("separation", 1)
	feed_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(feed_box)
	for i in Battle.FEED_MAX:
		var l := Hl2Style.label("", 7.5 * U, Color.WHITE)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		l.label_settings.outline_size = 5
		l.label_settings.outline_color = Color(0, 0, 0, 0.7)
		l.visible = false
		feed_box.add_child(l)


## "ALYX  »  BARNEY  ·  MANHACK", a line a hit, each fading after Battle.FEED_TIME; this Hud's own
## racer's lines in the HUD's yellow.
func _update_feed() -> void:
	var feed: Array = race.battle.feed
	var now := Time.get_ticks_msec()
	var mine := _kart()
	for i in feed_box.get_child_count():
		var l := feed_box.get_child(i) as Label
		var e: Dictionary = feed[i] if i < feed.size() else {}
		var age: float = (now - int(e.get("at", 0))) * 0.001 if not e.is_empty() else INF
		l.visible = age < Battle.FEED_TIME
		if not l.visible:
			continue
		var by: Kart = e["by"]
		var victim: Kart = e["victim"]
		var vn := _racer_name(victim)
		if by == null or not is_instance_valid(by):
			l.text = "%s  WAS HIT" % vn
		elif by == victim:
			l.text = "%s  HIT ITSELF" % vn
		else:
			var item := str(e.get("item", ""))
			var with := "  ·  " + Lang.t(str(Items.INFO[item]["name"]).trim_prefix("3x ")) if Items.INFO.has(item) else ""
			if item == "airstrike":
				with = Lang.t("  ·  AIR STRIKE")
			l.text = "%s  »  %s%s" % [_racer_name(by), vn, with]
		l.label_settings.font_color = Hl2Style.BRIGHT if by == mine or victim == mine else Color(1, 1, 1, 0.9)
		l.modulate.a = clampf(Battle.FEED_TIME - age, 0.0, 1.0)


static func _racer_name(k: Kart) -> String:
	if k == null or not is_instance_valid(k):
		return "?"
	return Lang.t(str(k.char_data.get("short", k.char_data.get("name", k.character_id)))).to_upper()


## A hit in a battle that is this Hud's racer's business: its own frag, or it was hit.
func _on_frag(by: Kart, victim: Kart, _item: String) -> void:
	var mine := _kart()
	if mine == null or flair_lbl == null:
		return
	if by == mine and victim != mine:
		flair("FRAG!  %s" % _racer_name(victim))
		if mine.is_player:
			Game.play_ui("res://assets/sound/buttons/button17.wav", -5.0)
	elif victim == mine and by == mine:
		flair("YOUR OWN  -1", WRONG_RED)
	elif victim == mine and by != null:
		flair("HIT BY %s" % _racer_name(by), WRONG_RED)


func _build_rescue_hint() -> void:
	# respawn (R, View, Create, minus...) calls the track's own rescuer (Rescuer.kind_of)
	var how: String = {"teleport": "TO TELEPORT OUT", "xen_portal": "TO OPEN A PORTAL", "crane": "TO CALL THE CRANE",
		"combine_teleport": "TO CALL A TELEPORT", "vortigaunt": "TO CALL THE VORTIGAUNTS"}.get(Rescuer.kind_of(race.track),
		"TO CALL A SCANNER")
	# (a split-screen player: its own device's key)
	rescue_label = _hud_prompt("STUCK?  PRESS {%srespawn} %s" % [prefix, how], 13 * U)
	if mode == Mode.VIEW:
		rescue_label.style = LocalPlayers.style(device)
	rescue_hint = _bottom_center(rescue_label, 150)
	rescue_hint.visible = false


func _build_skip_hint() -> void:
	# offline the intro's fly-by skips on confirm (race.gd): just above the MPH box (12-50 U up)
	skip_hint = _hud_prompt("{ui_accept} SKIP", 9 * U)
	skip_hint.anchor_left = 1.0
	skip_hint.anchor_right = 1.0
	skip_hint.anchor_top = 1.0
	skip_hint.anchor_bottom = 1.0
	skip_hint.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	skip_hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	skip_hint.offset_left = -16 * U
	skip_hint.offset_right = -16 * U
	skip_hint.offset_top = -56 * U
	skip_hint.offset_bottom = -56 * U
	skip_hint.visible = false
	root.add_child(skip_hint)


## A split-screen view's corner: PLAYER 2 in the player's colour, and who it drives as.
func _build_tag() -> void:
	var tf := Hl2Style.text_font(true)
	var title := "PLAYER %d" % (index + 1)
	var who := str(kart.char_data.get("short", kart.char_data.get("name", ""))).to_upper() if kart else ""
	# as wide as both need: the number, a gap, the racer's name
	var tw := _w(tf, title, 9.5 * U)
	var w := ceilf(PAD + tw + 10.0 + _w(tf, who, 7.0 * U) + PAD)
	var p := _box(16, 10, w, 26, false, false)
	var t := Hl2Style.label(title, 9.5 * U, LocalPlayers.color(index))
	t.position = Vector2(PAD, 6) * U
	p.add_child(t)
	var n := Hl2Style.label(who, 7.0 * U, Color(1, 1, 1, 0.8))
	n.position = Vector2(PAD + tw + 10.0, 8.5) * U
	p.add_child(n)


## A HUD line with input icons in it, in the HUD's Verdana bold and yellow (icons tinted to match).
static func _hud_prompt(text: String, size_px: float, color := Hl2Style.BRIGHT) -> PromptLabel:
	var l := PromptLabel.new(text, int(size_px), color)
	l.add_theme_font_override("normal_font", Hl2Style.text_font(true))
	l.icon_color = color
	return l


## A full-width strip `from_bottom` px above the screen's foot, centring `c` in it.
func _bottom_center(c: Control, from_bottom: float) -> Control:
	var strip := CenterContainer.new()
	strip.anchor_left = 0.0
	strip.anchor_right = 1.0
	strip.anchor_top = 1.0
	strip.anchor_bottom = 1.0
	strip.offset_top = -from_bottom
	strip.offset_bottom = -from_bottom + 40 * U
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.add_child(c)
	root.add_child(strip)
	return strip


func _box(x: float, y: float, w: float, h: float, anchor_right := false, anchor_bottom := true) -> Panel:
	var p := Panel.new()
	p.add_theme_stylebox_override("panel", Hl2Style.panel_style())
	p.size = Vector2(w, h) * U
	var px := x * U
	var py := y * U
	if anchor_right:
		p.anchor_left = 1.0
		p.anchor_right = 1.0
		px = -px - w * U
	if anchor_bottom:
		p.anchor_top = 1.0
		p.anchor_bottom = 1.0
		py = -py - h * U
	p.offset_left = px
	p.offset_top = py
	p.offset_right = px + w * U
	p.offset_bottom = py + h * U
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(p)
	return p


## Width of `text` in layout units, in the font and pixel size a Hl2Style label would use.
static func _w(font: Font, text: String, size_px: float) -> float:
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(size_px)).x / U


## Puts a label's first baseline at `base` (a Label draws it at its top + the font ascent).
static func _on_baseline(l: Label, x: float, base: float) -> void:
	var ls := l.label_settings
	l.position = Vector2(x, base - ls.font.get_ascent(ls.font_size))


func _counter(x: float, w: float, title: String, digit_x: float, anchor_right := false) -> Array:
	var p := _box(x, 12, w, 38, anchor_right)
	var t := Hl2Style.label(title, 8.5 * U)
	_on_baseline(t, PAD * U, BASELINE * U)
	p.add_child(t)
	var n := Hl2Style.number("0", 30 * U)
	_on_baseline(n, digit_x * U, BASELINE * U)
	p.add_child(n)
	var of := Hl2Style.label("", 10 * U)
	_on_baseline(of, digit_x * U, BASELINE * U)
	p.add_child(of)
	return [n, of]


func _build_counters() -> void:
	# POSITION and LAP boxes alike, just wide enough for the longer label and "8/8" with the
	# same inset on both sides
	var tf := Hl2Style.text_font(true)
	var col := maxf(54.0, PAD + _w(tf, "POSITION", 8.5 * U) + LABEL_GAP)
	# (a battle's FRAGS run to two digits, of a two-digit limit)
	var widest: Array = ["88", "/88"] if race.battle != null else ["8", "/8"]
	_counter_w = ceilf(col + _w(Hl2Style.numbers_font(), widest[0], 30 * U) + OF_GAP + _w(tf, widest[1], 10 * U) + PAD)
	var a := _counter(16, _counter_w, "POSITION", col)
	pos_num = a[0]
	pos_of = a[1]
	var b := _counter(16 + _counter_w + 12, _counter_w, "FRAGS" if race.battle != null else "LAP", col)
	lap_num = b[0]
	lap_of = b[1]
	var c := _counter(16, 118, "MPH", maxf(54.0, PAD + _w(tf, "MPH", 8.5 * U) + LABEL_GAP), true)
	speed_num = c[0]
	(c[1] as Label).text = ""


## Digits and their small "/N", right-aligned on the box's inner edge: "1/3" ends where "8/8"
## does, in both boxes, whatever the label and the digits' widths.
func _set_counter(n: Label, of: Label, value: String, total: String) -> void:
	if n.text == value and of.text == total:
		return
	n.text = value
	of.text = total
	of.position.x = (_counter_w - PAD - _w(of.label_settings.font, total, of.label_settings.font_size)) * U
	n.position.x = of.position.x - (_w(n.label_settings.font, value, n.label_settings.font_size) + OF_GAP) * U


func _build_aux() -> void:
	var p := _box(16, 56, _counter_w, 26)
	aux_label = Hl2Style.label("AUX POWER", 7.5 * U)
	aux_label.position = Vector2(8, 3) * U
	p.add_child(aux_label)
	# ten HL2 chunks (6 U) spread so the bar has the same 8 U inset on both sides
	var pitch := (_counter_w - 2.0 * PAD - 6.0) / 9.0
	for i in 10:
		var r := ColorRect.new()
		r.color = Hl2Style.FG
		r.position = Vector2(PAD + i * pitch, 15) * U
		r.size = Vector2(6, 5) * U
		p.add_child(r)
		aux_bar.append(r)


func _build_item() -> void:
	item_box = Panel.new()
	item_box.add_theme_stylebox_override("panel", Hl2Style.panel_style())
	item_box.anchor_left = 0.5
	item_box.anchor_right = 0.5
	item_box.offset_left = -60 * U
	item_box.offset_right = 60 * U
	item_box.offset_top = 10 * U
	item_box.offset_bottom = 92 * U
	item_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(item_box)
	item_view = SubViewport.new()
	item_view.size = Vector2i(256, 256)
	item_view.transparent_bg = true
	item_view.own_world_3d = true
	item_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(item_view)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 0.25, 2.2)
	cam.fov = 40.0
	item_view.add_child(cam)
	var l := DirectionalLight3D.new()
	l.rotation_degrees = Vector3(-35, 30, 0)
	l.light_energy = 1.6
	item_view.add_child(l)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.55, 0.55, 0.6)
	env.environment = e
	item_view.add_child(env)
	item_holder = Node3D.new()
	item_view.add_child(item_holder)
	item_tex = TextureRect.new()
	item_tex.texture = item_view.get_texture()
	item_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	item_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	item_tex.position = Vector2(10, 2) * U
	item_tex.size = Vector2(100, 66) * U
	item_box.add_child(item_tex)
	item_name = Hl2Style.label("", 7.5 * U)
	item_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	item_name.position = Vector2(0, 68) * U
	item_name.size = Vector2(120, 12) * U
	item_box.add_child(item_name)
	# which button fires it, small in the corner (for the first races); a name on a keycap grows
	# to the left
	item_glyph = InputGlyph.new(prefix + "use_item", 15 * U)
	if mode == Mode.VIEW:
		item_glyph.style = LocalPlayers.style(device)
	item_glyph.anchor_left = 1.0
	item_glyph.anchor_right = 1.0
	item_glyph.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	item_glyph.offset_left = -18 * U
	item_glyph.offset_right = -3 * U
	item_glyph.offset_top = 3 * U
	item_glyph.offset_bottom = 18 * U
	item_glyph.modulate = Hl2Style.FG_TEXT
	item_box.add_child(item_glyph)


func _build_time() -> void:
	var p := _box(16, 10, 118, 26, true, false)
	var t := Hl2Style.label("TIME", 7.5 * U)
	t.position = Vector2(8, 8) * U
	p.add_child(t)
	time_lbl = Hl2Style.label("0:00.00", 12 * U)
	time_lbl.label_settings.font = Hl2Style.text_font(true)
	time_lbl.position = Vector2(40, 4) * U
	p.add_child(time_lbl)


func _build_standings() -> void:
	standings = VBoxContainer.new()
	standings.position = Vector2(16, 60) * U
	standings.add_theme_constant_override("separation", int(2 * U))
	root.add_child(standings)
	for i in 8:
		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", Hl2Style.panel_style(Hl2Style.BG, 4))
		var l := Hl2Style.label("", 7.5 * U)
		l.custom_minimum_size = Vector2(108, 11) * U
		row.add_child(l)
		standings.add_child(row)


func _build_minimap() -> void:
	minimap = Minimap.new()
	minimap.race = race
	minimap.kart = kart
	minimap.anchor_left = 1.0
	minimap.anchor_right = 1.0
	minimap.anchor_top = 0.5
	minimap.anchor_bottom = 0.5
	minimap.offset_left = -150 * U
	minimap.offset_right = -14 * U
	minimap.offset_top = -40 * U
	minimap.offset_bottom = 96 * U
	root.add_child(minimap)
	minimap.visible = Game.settings.get("show_minimap", true)


## The test drive's line above the AUX POWER box (5.4): TEST DRIVE, and the errors the track still
## has in red (C2 M4); WATCH A BOT LAP says how to fast forward it.
func _build_test_line() -> void:
	test_line = Hl2Style.label("", 8.5 * U, Hl2Style.BRIGHT)
	test_line.label_settings.font = Hl2Style.text_font(true)
	test_line.anchor_top = 1.0
	test_line.anchor_bottom = 1.0
	test_line.grow_vertical = Control.GROW_DIRECTION_BEGIN
	test_line.offset_left = 16 * U
	test_line.offset_bottom = -88 * U
	test_line.offset_top = -88 * U
	test_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(test_line)
	_set_test_line()


func _set_test_line() -> void:
	if test_line == null:
		return
	var t := "TEST DRIVE"
	if race.test_from() == "watch":
		t = "FAST FORWARD" if race.fast_forward() else "WATCH A BOT LAP · HOLD TAB / RT TO FAST FORWARD"
	var n: int = race.test_errors()
	var errs := ""
	if n == 1:
		errs = " · 1 ERROR: fix it before you host"
	elif n > 1:
		errs = " · %d ERRORS: fix them before you host" % n
	if test_line.text != t + errs:
		test_line.text = t + errs
		test_line.label_settings.font_color = WRONG_RED if n > 0 else Hl2Style.BRIGHT
	var paused := pause_panel != null and pause_panel.visible
	test_line.visible = not paused
	if pause_test_line and pause_test_line.text != "TEST DRIVE" + errs:
		pause_test_line.text = "TEST DRIVE" + errs
		pause_test_line.add_theme_color_override("font_color", PAUSE_RED if n > 0 else Hl2Style.BRIGHT)


## A box under the item box for one line of warning or advice (WRONG WAY, a shortcut ahead).
func _build_notice() -> void:
	_notice = Panel.new()
	_notice.add_theme_stylebox_override("panel", Hl2Style.panel_style())
	_notice.anchor_left = 0.5
	_notice.anchor_right = 0.5
	_notice.offset_left = -95 * U
	_notice.offset_right = 95 * U
	_notice.offset_top = 98 * U
	_notice.offset_bottom = 124 * U
	_notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_notice.visible = false
	root.add_child(_notice)
	_notice_lbl = Hl2Style.label("", 14 * U, Hl2Style.BRIGHT)
	_notice_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_notice_lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_notice.add_child(_notice_lbl)


## WRONG WAY: the player's kart has been driving against the road it is on (the branch, or the
## main loop) for over a second, facing that way, and has gone 8 m of it back. Spins, tumbles,
## rescues, the air, slow turning and reversing never count; the warning flashes, beeps every
## 1.6 s and clears as soon as the kart runs along its road again. Returns whether it shows.
func _update_wrong_way(k: Kart, delta: float) -> bool:
	if get_tree().paused:
		return _wrong_t > 1.0 and _wrong_back > 8.0
	var g := k.geo()
	var f := g.fwd[k.route_index]
	var v := k.linear_velocity
	var sp := v.length()
	var at := k.route_pos()
	var moved := at - _wrong_pos
	if k.route < 0:
		moved = wrapf(moved, -g.length * 0.5, g.length * 0.5)
	# the same road and no jump (a rescue, a portal): its metres compare
	var same := k.route == _wrong_route and absf(moved) < 30.0
	_wrong_route = k.route
	_wrong_pos = at
	var back := k.state == Kart.State.NORMAL and k.wheels_on_ground >= 2 and sp > 5.0 \
		and v.dot(f) < -0.5 * sp and (-k.global_basis.z).dot(f) < -0.3
	if not race.racing or k.finished or not k.is_player or k.state == Kart.State.RESPAWN \
			or (sp > 3.0 and v.dot(f) > 0.3 * sp):
		_wrong_t = 0.0
		_wrong_back = 0.0
	elif back:
		_wrong_t += delta
		if same:
			_wrong_back += maxf(-moved, 0.0)
	var on := _wrong_t > 1.0 and _wrong_back > 8.0
	if not on:
		_wrong_beep = 0.0
		return false
	_wrong_beep -= delta
	if _wrong_beep <= 0.0:
		_wrong_beep = 1.6
		Game.play_ui("res://assets/sound/" + ("buttons/button19.wav" if Game.stream("buttons/button19.wav") \
			else "hl1/fvox/beep.wav"), -4.0)
		k.rumble(0.15, 0.0, 0.08)
	return true


## The first time the player nears a fork on the main road (30-160 m before it): the shortcut's
## name with an arrow on the side it leaves, for three seconds.
func _update_fork_hint(k: Kart, delta: float) -> void:
	var p: TrackPath = race.track.path
	if race.racing and k.is_player and k.route < 0 and k.state == Kart.State.NORMAL and not k.finished:
		for br in p.branches:
			if br.kind == "cave":
				continue  # (no fork: a kart falls into a cave)
			var d := fposmod(br.fork_s - k.lap_progress, p.length)
			if d > 30.0 and d < 160.0 and not _hinted.has(br.index):
				_hinted[br.index] = true
				var what := "%s: %s" % [Lang.t("SHORTCUT" if br.saves > 0.0 else "OTHER ROUTE"), Lang.t(br.title).to_upper()]
				_hint = ("%s  »" if br.side > 0 else "«  %s") % what
				_hint_t = 3.0
				Game.play_ui("res://assets/sound/buttons/blip1.wav", -8.0)
	_hint_t = maxf(_hint_t - delta, 0.0)


func _update_notice(k: Kart, delta: float) -> void:
	var ls := _notice_lbl.label_settings
	if race.battle != null:
		# an arena has no way to go wrong and no forks: the line is the air strike's
		var st: BattleStrike = race.battle.strike
		var n: Array = st.notice_for(k) if st != null and race.racing else ["", Color.WHITE, false]
		# the first seconds of a battle: what it is about
		if str(n[0]) == "" and race.racing and race.battle.started and not race.battle.over \
				and race.battle.time_limit - race.battle.time_left < 7.0:
			n = ["HIT THE OTHER RACERS: A FRAG A HIT", Hl2Style.BRIGHT, false]
		_notice.visible = str(n[0]) != ""
		if _notice.visible:
			_notice_lbl.text = str(n[0])
			ls.font_color = n[1]
			# (as large as the line fits its box, up to the size of a shortcut's name)
			var wide := ls.font.get_string_size(str(n[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(10.5 * U)).x
			ls.font_size = int(10.5 * U * minf(1.0, (_notice.size.x - 10.0 * U) / maxf(wide, 1.0)))
			_notice.modulate.a = 1.0 if not bool(n[2]) or fmod(Time.get_ticks_msec() * 0.001, 0.5) < 0.32 else 0.35
			if bool(n[2]) and k.is_player:
				_wrong_beep -= delta
				if _wrong_beep <= 0.0:
					_wrong_beep = 1.0
					Game.play_ui("res://assets/sound/" + ("buttons/button19.wav" if Game.stream("buttons/button19.wav") \
						else "hl1/fvox/beep.wav"), -6.0)
		return
	_update_fork_hint(k, delta)
	var wrong := _update_wrong_way(k, delta)
	if race.online and InputPrompts.is_controller_lost():
		_notice.visible = true
		_notice_lbl.text = "CONTROLLER DISCONNECTED"
		ls.font_color = WRONG_RED
		ls.font_size = int(11 * U)
		_notice.modulate.a = 1.0 if fmod(Time.get_ticks_msec() * 0.001, 0.8) < 0.55 else 0.4
	elif wrong:
		_notice.visible = true
		_notice_lbl.text = "WRONG WAY"
		ls.font_color = WRONG_RED
		ls.font_size = int(14 * U)
		_notice.modulate.a = 1.0 if fmod(Time.get_ticks_msec() * 0.001, 0.5) < 0.32 else 0.3
	elif _hint_t > 0.0:
		_notice.visible = true
		_notice_lbl.text = _hint
		ls.font_color = Hl2Style.BRIGHT
		ls.font_size = int(10.5 * U)
		_notice.modulate.a = clampf(_hint_t * 2.0, 0.0, 1.0)
	else:
		_notice.visible = false


## A track hazard's gun has locked on the player: a red chevron at the edge of the view
## points at it, pulsing and beeping faster as the shot nears.
func _build_lock_warning() -> void:
	_lock_ui = Control.new()
	_lock_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_lock_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lock_ui.visible = false
	_lock_ui.draw.connect(_draw_lock)
	root.add_child(_lock_ui)


func _update_lock(k: Kart, delta: float) -> void:
	var on: bool = k.hazard_lock > 0.0 and _cam() != null and not get_tree().paused
	_lock_ui.visible = on
	if not on:
		_lock_beep = 0.0
		return
	_lock_ui.queue_redraw()
	_lock_beep -= delta
	if _lock_beep <= 0.0:
		_lock_beep = 0.1 + k.hazard_lock * 0.25
		var ping := "npc/turret_floor/ping.wav" if Game.stream("npc/turret_floor/ping.wav") else "buttons/blip1.wav"
		Game.play_ui("res://assets/sound/" + ping, -6.0)
		k.rumble(0.08, 0.0, 0.03)


func _draw_lock() -> void:
	var k := _kart()
	var view := _cam()
	if k == null or view == null:
		return
	var c := _lock_ui.size * 0.5
	# (a view's camera draws into its own viewport, as many pixels as the view has: the point comes
	# back in those, the Hud's canvas is the size its layout was made for)
	var at := view.unproject_position(k.hazard_lock_from) * _canvas_scale(view)
	if view.is_position_behind(k.hazard_lock_from):
		at = c - (at - c) * 100.0  # behind: towards the other side, out at the edge
	var m := 46.0 * U
	var p := at.clamp(Vector2(m, m), _lock_ui.size - Vector2(m, m))
	var dir := (at - c).normalized() if at.distance_to(c) > 1.0 else Vector2.UP
	var n := Vector2(-dir.y, dir.x)
	var pulse := 0.55 + 0.45 * sin(Time.get_ticks_msec() * 0.001 * TAU * (2.0 + 4.0 / maxf(k.hazard_lock, 0.12)))
	var col := Color(1.0, 0.15, 0.1, pulse)
	var sz := 16.0 * U
	for j in 2:
		var tip := p - dir * sz * 0.7 * j
		_lock_ui.draw_polyline(PackedVector2Array([tip - dir * sz + n * sz * 0.8, tip, tip - dir * sz - n * sz * 0.8]),
			col, 3.0 * U, true)


func _build_pause() -> void:
	# HL2 in-game menu: dimmed scene, logo-less title, the same flat menu entries and the button
	# hints under them. It stands above the AUX POWER box (56-82 U up) and grows upwards, so it
	# never covers the POSITION / LAP / AUX POWER boxes
	pause_panel = Control.new()
	pause_panel.theme = UiKit.theme()
	pause_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pause_panel.visible = false
	root.add_child(pause_panel)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pause_panel.add_child(dim)
	var v := VBoxContainer.new()
	_pause_col = v
	v.anchor_top = 1.0
	v.anchor_bottom = 1.0
	v.offset_left = 120
	v.offset_right = 680  # (the pad-lost note ends about 648; the controls panel starts at 692)
	v.offset_bottom = -(82 * U + 24)
	v.offset_top = v.offset_bottom
	v.grow_vertical = Control.GROW_DIRECTION_BEGIN
	v.add_theme_constant_override("separation", 18)
	pause_panel.add_child(v)
	# the title, and beside it the note when the pad in use went away (so nothing moves)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 26)
	v.add_child(head)
	var title := UiKit.label("PAUSED", 42, Color.WHITE, true)
	head.add_child(title)
	var note := VBoxContainer.new()
	note.add_theme_constant_override("separation", 2)
	note.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(note)
	_pad_note = UiKit.label("", 16, Hl2Style.BRIGHT, true)
	_pad_note.visible = false
	note.add_child(_pad_note)
	_pad_sub = UiKit.label("", 14, UiKit.TEXT_DIM)
	_pad_sub.visible = false
	note.add_child(_pad_sub)
	if race.is_test_drive():
		# the HUD's TEST DRIVE line, here where it is read (the dim and the prompts cover the HUD's)
		pause_test_line = UiKit.label("TEST DRIVE", 18, Hl2Style.BRIGHT, true)
		pause_test_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(pause_test_line)
	var gap := Control.new()
	gap.custom_minimum_size.y = 10
	v.add_child(gap)
	var what := "BATTLE" if race.battle != null else "RACE"
	var entries := [
		["RESUME " + what, _toggle_pause],
		["RESTART " + what, func(): race.restart()],
		["PHOTO MODE", _open_photo],
		["OPTIONS", _open_options],
		["QUIT TO MAIN MENU", func(): race.to_menu()],
	]
	var hints := [["{ui_accept} SELECT"], ["{ui_cancel} RESUME"]]
	if race.online:
		title.text = "MENU"
		entries = [["RESUME RACE", _toggle_pause], ["OPTIONS", _open_options]]
		if Net.is_server:
			entries.append(["RETURN EVERYONE TO LOBBY", func(): Net.back_to_lobby()])
		entries.append(["STOP SERVER" if Net.is_server else "DISCONNECT", func(): race.to_menu()])
	elif race.is_test_drive():
		# the editor's test drive (1.7): back to the editor second; X on a pad does it too (Back /
		# View is the respawn in some layouts)
		entries = [
			["RESUME", _toggle_pause],
			["BACK TO EDITOR", func(): race.to_editor()],
			["RESTART HERE" if race.test_from() == "here" else "RESTART", func(): race.restart()],
			["PHOTO MODE", _open_photo],
			["OPTIONS", _open_options],
		]
		hints.append(["{ui_clear} BACK TO EDITOR", "pad"])
	for e in entries:
		var b := UiKit.menu_item(e[0])
		b.pressed.connect(e[1])
		v.add_child(b)
		if not pause_panel.has_meta("first"):
			pause_panel.set_meta("first", b)
		if e[0] == "PHOTO MODE":
			_photo_item = b
	v.add_child(PromptBar.new(hints, 16))
	# the controls beside it, for the pad or the keyboard in use (never focused: the D-pad stays
	# here); split screen: every player's own keys
	if mode == Mode.OVERLAY:
		controls_panel = SplitControls.new(race.views)
	else:
		controls_panel = PauseControls.new(race.online)
	pause_panel.add_child(controls_panel)


## The safety net (InputPrompts): RACE AGAIN on the results, RESUME in the pause menu. False in
## the race itself (nothing there takes the focus).
func focus_default() -> bool:
	if photo != null and is_instance_valid(photo):
		return false  # (PHOTO MODE has the screen: nothing of this Hud's is to be focused)
	if results_panel and is_instance_valid(results_panel) and results_panel.has_meta("first"):
		(results_panel.get_meta("first") as Control).grab_focus()
		return true
	if pause_panel and pause_panel.visible and (_options == null or not is_instance_valid(_options)):
		(pause_panel.get_meta("first") as Control).grab_focus()
		return true
	return false


var _options: OptionsPanel
var _pause_col: VBoxContainer  # PAUSED (MENU) and its entries


func _open_options() -> void:
	_options = OptionsPanel.new()
	pause_panel.add_child(_options)
	# (OPTIONS shows the controls itself; the panel is back, with any change, when it closes; the
	# column goes too, or its words would show through the dialog)
	controls_panel.visible = false
	_pause_col.visible = false
	_options.closed.connect(func():
		_options = null
		controls_panel.visible = true
		_pause_col.visible = true
		_show_minimaps()
		if mode == Mode.OVERLAY:
			_players_changed()
		(pause_panel.get_meta("first") as Button).grab_focus())


## PHOTO MODE (PhotoMode): the race stays paused, this Hud with its pause menu goes out of the
## picture until it closes (PhotoMode hides `root`; the menu itself stays "shown" under it, so
## what hides while the menu is up, the HOW TO DRIVE card, stays hidden); then the menu is back,
## on the entry that opened it.
func _open_photo() -> void:
	if (photo != null and is_instance_valid(photo)) or race.online or not get_tree().paused:
		return
	photo = PhotoMode.new()
	race.add_child(photo)
	photo.closed.connect(_photo_closed)
	photo.start(race, self)


func _photo_closed() -> void:
	photo = null
	var b: Control = _photo_item if _photo_item != null else pause_panel.get_meta("first")
	b.grab_focus()


func _toggle_pause() -> void:
	if race.online:
		# the race never stops online; the menu only takes the controls away
		var o := not pause_panel.visible
		pause_panel.visible = o
		race.input_blocked = o
		if o:
			InputPrompts.stop_rumble()
			(pause_panel.get_meta("first") as Button).grab_focus()
			Game.play_ui("res://assets/sound/ui/buttonclick.wav")
		else:
			_set_pad_note("")
			if _options and is_instance_valid(_options):
				_options.close()
		return
	var p := not get_tree().paused
	get_tree().paused = p
	pause_panel.visible = p
	_set_test_line()
	if p:
		InputPrompts.stop_rumble()
		(pause_panel.get_meta("first") as Button).grab_focus()
		Game.play_ui("res://assets/sound/ui/buttonclick.wav")
	else:
		_set_pad_note("")
		if _options and is_instance_valid(_options):
			_options.close()


## Split screen, OPTIONS closed: a pad binding or the stick's dead zone may have changed, so the
## players' own actions are built again, and the keys beside the pause menu with them.
func _players_changed() -> void:
	LocalPlayers.apply(LocalPlayers.players())
	var was := controls_panel.visible
	controls_panel.queue_free()
	controls_panel = SplitControls.new(race.views)
	controls_panel.visible = was
	pause_panel.add_child(controls_panel)


## OPTIONS closed: the map shows as its switch there says (every view's, in split screen).
func _show_minimaps() -> void:
	var on: bool = Game.settings.get("show_minimap", true)
	if minimap:
		minimap.visible = on
	if mode == Mode.OVERLAY:
		for v in race.views:
			if v.hud and v.hud.minimap:
				v.hud.minimap.visible = on


## Split screen: a pad went away or came back. A player's own pad going pauses the race and says
## whose it was; back, the note says so (the race stays paused until someone resumes it).
func _on_player_pad(pad: int, _pad_name: String, back: bool) -> void:
	for v in race.views:
		if LocalPlayers.pad_id(v.device) != pad:
			continue
		if back:
			if pause_panel.visible and _pad_note.visible:
				_set_pad_note("PLAYER %d: CONTROLLER CONNECTED" % (v.index + 1))
			return
		_set_pad_note("PLAYER %d: CONTROLLER DISCONNECTED" % (v.index + 1), "Reconnect it to carry on.")
		if not get_tree().paused and results_panel == null and race._phase in ["intro", "count", "race"]:
			_toggle_pause()
		return


## How many canvas units of this Hud one pixel of `view`'s viewport is (1 in an ordinary race; a
## split-screen view's Hud is laid out on a canvas larger than the view has pixels).
func _canvas_scale(view: Camera3D) -> Vector2:
	var vp := view.get_viewport()
	if vp == null or mode != Mode.VIEW:
		return Vector2.ONE
	var px := Vector2(vp.size) if vp is SubViewport else vp.get_visible_rect().size
	var canvas := vp.get_visible_rect().size
	return Vector2(canvas.x / maxf(px.x, 1.0), canvas.y / maxf(px.y, 1.0))


## The note beside PAUSED ("" hides it) and the smaller line under it.
func _set_pad_note(text: String, sub := "") -> void:
	_pad_note.text = text
	_pad_note.visible = text != ""
	_pad_sub.text = sub
	_pad_sub.visible = text != "" and sub != ""


## The pad the player was using went away (InputPrompts.controller_lost): offline, a race that
## is under way pauses; online (it can not) the notice box says so (_update_notice). Never resumes
## on its own.
func _on_controller_lost() -> void:
	_set_pad_note("CONTROLLER DISCONNECTED", "Reconnect it, or carry on with the keyboard.")
	if not race.online and not get_tree().paused and results_panel == null \
			and race._phase in ["intro", "count", "race"]:
		_toggle_pause()


func _on_controller_back(by_pad: bool) -> void:
	if by_pad and pause_panel.visible and _pad_note.visible:
		_set_pad_note("CONTROLLER CONNECTED")
	else:
		_set_pad_note("")


func _unhandled_input(event: InputEvent) -> void:
	if mode == Mode.VIEW:
		return
	if chat_input and event.is_action_pressed("chat") and not chat_input.visible and not pause_panel.visible:
		get_viewport().set_input_as_handled()
		_open_chat()
		return
	if chat_input and chat_input.visible and event.is_action_pressed("ui_cancel"):
		# (Esc is the field's own; a pad's B that ended up there closes it too)
		get_viewport().set_input_as_handled()
		_close_chat()
		return
	var no_options := _options == null or not is_instance_valid(_options)
	if race.is_test_drive():
		# F5 goes back to the editor at once (paused or not, results up or not); in the pause menu
		# so does the pad's X (ui_clear: its keys, Delete / Backspace, stay out of it)
		var f5: bool = event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F5
		var pad_x: bool = event is InputEventJoypadButton and event.is_action_pressed("ui_clear") \
			and pause_panel.visible and no_options
		if f5 or pad_x:
			get_viewport().set_input_as_handled()
			race.to_editor()
			return
	if event.is_action_pressed("pause") and results_panel == null and no_options:
		get_viewport().set_input_as_handled()
		_toggle_pause()
	elif event.is_action_pressed("ui_cancel") and pause_panel.visible and results_panel == null and no_options:
		# B resumes, as on every console (player_controller ignores the still-held B: no item fires)
		get_viewport().set_input_as_handled()
		Game.play_ui("res://assets/sound/ui/buttonclickrelease.wav", -5.0)
		_toggle_pause()


## The player's kart went into water / slime: a quick wash of colour over the view.
func liquid_flash(kind: int) -> void:
	_tint.color = Color(0.45, 1.0, 0.2, 0.45) if kind == Effects.SLIME else Color(0.35, 0.55, 0.62, 0.4)
	var tw := _tint.create_tween()
	tw.tween_property(_tint, "color:a", 0.0, 0.9).set_ease(Tween.EASE_IN)


## 1 -> "1ST", 2 -> "2ND", 3 -> "3RD", 4 -> "4TH".
static func ordinal(n: int) -> String:
	var tail := "TH"
	if n % 100 < 11 or n % 100 > 13:
		tail = {1: "ST", 2: "ND", 3: "RD"}.get(n % 10, "TH")
	return "%d%s" % [n, tail]


func big_text(t: String, seconds: float) -> void:
	big.text = t
	# a long message ("ANTLION CAVES: DRIVE OUT!") is set smaller, so it fits the box across the
	# screen's middle instead of running off its edge (92 px fits about 16 letters)
	var ls := big.label_settings
	var w := ls.font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, BIG_FONT).x + 2.0 * ls.outline_size
	ls.font_size = BIG_FONT if w <= big.size.x * 0.96 else maxi(int(BIG_FONT * big.size.x * 0.96 / w), 32)
	big_t = seconds
	big.modulate.a = 1.0
	big.scale = Vector2.ONE


func _process(delta: float) -> void:
	if race == null:
		return
	if mode == Mode.OVERLAY:
		skip_hint.visible = race._phase == "intro" and not get_tree().paused
		_fade_big(delta)
		return
	var k := _kart()
	if k == null:
		return
	var total: int = race.karts.size()
	_set_counter(pos_num, pos_of, str(k.place), "/%d" % total)
	if race.battle != null:
		var limit: int = race.battle.frag_limit
		_set_counter(lap_num, lap_of, str(race.battle.score(k)), "/%d" % limit if limit > 0 else "")
	elif race.free_drive():
		# a test drive from "here": no lap count, only the laps driven
		_set_counter(lap_num, lap_of, str(maxi(k.lap + 1, 1)), "")
	else:
		_set_counter(lap_num, lap_of, str(clampi(k.lap + 1, 1, race.laps)), "/%d" % race.laps)
	if test_line:
		_set_test_line()
	# a kart being rescued (sinking, falling, being taken back to the road) is not moving, whatever it last did
	speed_num.text = "0" if k.state == Kart.State.RESPAWN or k.freeze else str(int(absf(k.fwd_speed) * 2.237))
	var t: float = race.race_time if race.racing or race._phase == "done" else 0.0
	if k.finished:
		t = k.finish_time
	if race.battle != null:
		# a battle's clock runs down
		t = race.battle.time_left
		time_lbl.label_settings.font_color = WRONG_RED if t <= Battle.HURRY and race.battle.started and not race.battle.over \
			and fmod(t, 1.0) > 0.5 else Hl2Style.FG_TEXT
	time_lbl.text = "%d:%05.2f" % [int(t / 60.0), fmod(t, 60.0)]
	if feed_box != null:
		_update_feed()
	# AUX POWER: drift charge (blue -> orange) or remaining boost
	var fill := 0.0
	var col := Hl2Style.FG
	if k.drifting:
		fill = clampf(k.drift_charge / 2.2, 0.0, 1.0)
		col = Color8(255, 220, 0, 200) if k.drift_level == 0 else (Color8(90, 170, 255, 230) if k.drift_level == 1 else Color8(255, 130, 20, 240))
	elif k.boost_time > 0.0:
		fill = clampf(k.boost_time / 1.5, 0.0, 1.0)
		col = Color8(255, 130, 20, 230)
	elif k.star_time > 0.0:
		fill = clampf(k.star_time / 7.0, 0.0, 1.0)
		col = Hl2Style.BRIGHT
	elif k.draft > 0.02:
		# in another kart's wake: the slipstream charging (full, it fires a boost)
		fill = clampf(k.draft, 0.0, 1.0)
		col = SLIP_BLUE
	for i in aux_bar.size():
		aux_bar[i].color = col if float(i) / aux_bar.size() < fill else Color(col.r, col.g, col.b, 0.12)
	if k.drifting:
		aux_label.text = "DRIFT" if k.drift_level == 0 else ("MINI-TURBO" if k.drift_level == 1 else "SUPER TURBO")
	else:
		aux_label.text = "SLIPSTREAM" if k.draft > 0.02 and k.boost_time <= 0.0 and k.star_time <= 0.0 else "AUX POWER"
	_update_item(k, delta)
	_update_lock(k, delta)
	_update_notice(k, delta)
	# offer the rescue when the player is slow off the tarmac or wedged
	var struggling: bool = race.racing and k.state == Kart.State.NORMAL and 		((k.offroad and k.speed < 9.0) or (k.speed < 2.0 and k.in_throttle > 0.5))
	_rescue_t = _rescue_t + delta if struggling else 0.0
	rescue_hint.visible = _rescue_t > 2.0
	if rescue_hint.visible:
		rescue_hint.modulate.a = 0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.008)
	if skip_hint:
		skip_hint.visible = race._phase == "intro" and not race.online and not race.demo and not get_tree().paused
	_update_standings()
	_fade_big(delta)
	if item_holder.get_child_count() > 0:
		(item_holder.get_child(0) as Node3D).rotation.y += delta * 1.5


func _fade_big(delta: float) -> void:
	if big_t > 0.0:
		big_t -= delta
		big.modulate.a = clampf(big_t * 2.0, 0.0, 1.0)
		if big_t <= 0.0:
			big.text = ""
	if flair_lbl != null and _flair_t > 0.0:
		_flair_t -= delta
		var pop := clampf((FLAIR_TIME - _flair_t) / 0.15, 0.0, 1.0)
		flair_lbl.scale = Vector2.ONE * lerpf(1.35, 1.0, pop)
		flair_lbl.modulate.a = clampf(_flair_t * 3.0, 0.0, 1.0)
		if _flair_t <= 0.0:
			flair_lbl.visible = false


func _update_item(k: Kart, delta: float) -> void:
	var shown := k.item
	if k.roulette > 0.0:
		item_box.visible = true
		_roulette_t -= delta
		if _roulette_t <= 0.0:
			_roulette_t = 0.09
			# flick through what this place could really get now, not all sixteen alike (no
			# headcrab while one is held or after one was just used)
			shown = Items.roll(k.place, race.karts.size(), race.karts)
			if k.is_player:
				Game.play_ui("res://assets/sound/buttons/blip1.wav", -14.0)
			_set_item_model(shown)
		return
	if shown != _shown_item:
		_set_item_model(shown)
		if shown != "" and k.is_player:
			Game.play_ui("res://assets/sound/items/ammo_pickup.wav", -6.0)
	var title := ""
	if shown != "":
		# a triple counts down on its plain name: "MANHACK  x3", "x2", then "MANHACK"
		title = str(Items.INFO[shown]["name"]).trim_prefix("3x ")
		if k.item_count > 1:
			title += "  x%d" % k.item_count
	item_name.text = title
	item_box.visible = shown != ""


## Every item's model in the item view (a world of its own) for half a second while the race
## loads, so the roulette never stalls on a model it shows for the first time.
func _prewarm_items() -> void:
	for id in Items.INFO:
		var m := Game.spawn_model(Items.INFO[id]["model"], "", int(Items.INFO[id].get("skin", 0)))
		m.scale = Vector3.ONE * 0.01
		item_holder.add_child(m)
	var tw := create_tween()
	tw.tween_interval(0.5)
	tw.tween_callback(func():
		if _shown_item == "":
			for c in item_holder.get_children():
				c.queue_free())


func _set_item_model(id: String) -> void:
	_shown_item = id
	for c in item_holder.get_children():
		c.queue_free()
	if id == "":
		return
	var key: String = Items.INFO[id]["model"]
	var m := Game.spawn_model(key, "", int(Items.INFO[id].get("skin", 0)))
	var aabb := Game.model_aabb(key)
	var s := 1.3 / maxf(aabb.size.length(), 0.01)
	m.scale = Vector3.ONE * s
	m.position = -aabb.get_center() * s
	var pivot := Node3D.new()
	pivot.add_child(m)
	item_holder.add_child(pivot)


func _update_standings() -> void:
	var sorted: Array = race.karts.duplicate()
	sorted.sort_custom(func(a, b): return a.place < b.place)
	var mine := _kart()
	for i in mini(sorted.size(), standings.get_child_count()):
		var k: Kart = sorted[i]
		var row := standings.get_child(i) as PanelContainer
		var l := row.get_child(0) as Label
		row.visible = true
		# (a player's own name as typed; a racer's in the game's language)
		var who: String = k.nick if race.online and k.nick != "" else Lang.t(str(k.char_data.get("name", k.character_id)))
		# (a battle's scoreboard: the frags where a race has the place)
		l.text = " %d  %s" % [race.battle.score(k) if race.battle != null else k.place, who]
		var me: bool = k == mine
		var col := Hl2Style.BRIGHT if me else Color(1, 1, 1, 0.75)
		var bg := Hl2Style.BG
		# split screen: every player of this PC in its own colour, this view's on a lit row
		var li: int = race.locals.find(k) if race.split else -1
		if li >= 0:
			col = LocalPlayers.color(li)
			if me:
				bg = Color(col.r * 0.75, col.g * 0.75, col.b * 0.75, 0.75)
				col = Color.WHITE
			else:
				# (a colour reads on a darker row, over a bright sky too)
				bg = Color(0, 0, 0, 0.55)
				col = col.lightened(0.2)
		l.label_settings.font_color = col
		row.get_theme_stylebox("panel").bg_color = bg
	for i in range(sorted.size(), standings.get_child_count()):
		standings.get_child(i).visible = false


func show_results(karts: Array) -> void:
	InputPrompts.stop_rumble()
	# the pause menu (online: the MENU, which never stops the race) goes first: nothing can close it
	# under the results
	if pause_panel and pause_panel.visible:
		_toggle_pause()
	results_panel = Panel.new()
	results_panel.theme = UiKit.theme()
	results_panel.add_theme_stylebox_override("panel", Hl2Style.panel_style(Color(0, 0, 0, 0.55), 0))
	results_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(results_panel)
	var box := Panel.new()
	box.add_theme_stylebox_override("panel", Hl2Style.panel_style(Color(0, 0, 0, 0.6), 10))
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.offset_left = -420
	box.offset_right = 420
	box.offset_top = -330
	box.offset_bottom = 330
	results_panel.add_child(box)
	var v := VBoxContainer.new()
	v.position = Vector2(40, 30)
	v.size = Vector2(760, 600)
	v.add_theme_constant_override("separation", 6)
	box.add_child(v)
	var fight: Battle = race.battle
	v.add_child(Hl2Style.label("BATTLE RESULTS" if fight != null else "RACE RESULTS", 34, Hl2Style.BRIGHT))
	var sorted := karts.duplicate()
	sorted.sort_custom(func(a, b): return a.place < b.place)
	var pts := [15, 12, 10, 8, 6, 4, 2, 1]
	if fight != null:
		# what the two numbers are, over their columns
		var head := HBoxContainer.new()
		for cell in [["", 60], ["", 52 if race.split else 0], ["", 380], ["FRAGS", 150], ["TIMES HIT", 150]]:
			if int(cell[1]) > 0:
				var hl := Hl2Style.label(str(cell[0]), 16, Color(1, 1, 1, 0.6))
				hl.custom_minimum_size.x = cell[1]
				head.add_child(hl)
		v.add_child(head)
	for k in sorted:
		var row := HBoxContainer.new()
		var me: bool = k == race.player
		var c := Hl2Style.BRIGHT if me else Color(1, 1, 1, 0.85)
		var who := str(k.char_data.get("name", ""))
		# split screen: every player of this PC in its own colour, with its number in a column
		# of its own (the names stay in line)
		var li: int = race.locals.find(k) if race.split else -1
		if li >= 0:
			c = LocalPlayers.color(li)
		elif race.split:
			c = Color(1, 1, 1, 0.85)
		var a := Hl2Style.label("%d." % k.place, 24, c)
		a.custom_minimum_size.x = 60
		row.add_child(a)
		if race.split:
			var tag := Hl2Style.label("P%d" % (li + 1) if li >= 0 else "", 24, c)
			tag.custom_minimum_size.x = 52
			row.add_child(tag)
		var b := Hl2Style.label(who, 24, c)
		b.custom_minimum_size.x = 380
		row.add_child(b)
		if fight != null:
			for val: int in [fight.score(k), int(fight.deaths.get(k, 0))]:
				var num := Hl2Style.label(str(val), 24, c)
				num.custom_minimum_size.x = 150
				row.add_child(num)
			v.add_child(row)
			continue
		var tt: String = "%d:%05.2f" % [int(k.finish_time / 60.0), fmod(k.finish_time, 60.0)] if k.finished else "--:--.--"
		var d := Hl2Style.label(tt, 24, c)
		d.custom_minimum_size.x = 150 if race.split else 200
		row.add_child(d)
		if _add_shortcuts(row, k, c):
			b.custom_minimum_size.x = 250
		row.add_child(Hl2Style.label("+%d" % pts[k.place - 1], 24, c))
		v.add_child(row)
	var sp := Control.new()
	sp.custom_minimum_size.y = 30
	v.add_child(sp)
	var drive: bool = race.is_test_drive()
	var again := UiKit.menu_item("DRIVE AGAIN" if drive else ("BATTLE AGAIN" if fight != null else "RACE AGAIN"))
	again.pressed.connect(func(): race.restart())
	v.add_child(again)
	var menu := UiKit.menu_item("BACK TO EDITOR" if drive else "MAIN MENU")
	if drive:
		menu.pressed.connect(func(): race.to_editor())
	else:
		menu.pressed.connect(func(): race.to_menu())
	v.add_child(menu)
	var gap := Control.new()
	gap.custom_minimum_size.y = 8
	v.add_child(gap)
	v.add_child(PromptBar.new([["{ui_accept} SELECT"]], 16))
	results_panel.set_meta("first", again)
	if race.split:
		# (a player still pressing its item key, Enter on the arrows' half, must not start the next
		# race by accident: the focus comes a moment later)
		get_tree().create_timer(0.8).timeout.connect(func():
			if is_instance_valid(again) and get_viewport().gui_get_focus_owner() == null:
				again.grab_focus())
	else:
		again.grab_focus()


## On a circuit with branches: a racer's "SHORTCUTS 2/3" (branches it got through to their
## merge, of those it turned into; Race.branch_log) as a small column of its results row.
## Returns false, adding nothing, on a circuit without branches.
func _add_shortcuts(row: HBoxContainer, k: Kart, color: Color) -> bool:
	if race.track.path.branches.is_empty():
		return false
	var sum := Vector2i.ZERO
	if k:
		for v: Vector2i in (race.branch_log.get(k, {}) as Dictionary).values():
			sum += v
	var l := Hl2Style.label("SHORTCUTS %d/%d" % [sum.y, sum.x], 16, color)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.custom_minimum_size.x = 150
	row.add_child(l)
	return true


# ---------------------------------------------------------------- online
func _build_chat() -> void:
	chat_feed = VBoxContainer.new()
	chat_feed.anchor_top = 1.0
	chat_feed.anchor_bottom = 1.0
	chat_feed.offset_left = 16 * U
	chat_feed.offset_right = 16 * U + 652  # (clear of the pause menu's controls panel, x 692..)
	chat_feed.offset_top = -(92 * U) - 200
	chat_feed.offset_bottom = -(92 * U) - 34
	chat_feed.alignment = BoxContainer.ALIGNMENT_END
	chat_feed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(chat_feed)
	chat_input = LineEdit.new()
	chat_input.theme = UiKit.theme()
	chat_input.anchor_top = 1.0
	chat_input.anchor_bottom = 1.0
	chat_input.offset_left = 16 * U
	chat_input.offset_right = 16 * U + 600
	chat_input.offset_top = -(92 * U) - 30
	chat_input.offset_bottom = -(92 * U)
	chat_input.placeholder_text = "Say: (Enter to send, Esc to cancel)"
	chat_input.max_length = 160
	chat_input.visible = false
	chat_input.add_theme_stylebox_override("normal", UiKit.box(Color(0, 0, 0, 0.7), Hl2Style.BRIGHT, 1, 2, 8))
	chat_input.add_theme_stylebox_override("focus", UiKit.box(Color(0, 0, 0, 0.7), Hl2Style.BRIGHT, 1, 2, 8))
	chat_input.text_submitted.connect(func(t: String):
		Net.say(t)
		_close_chat())
	chat_input.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventKey and ev.pressed and ev.keycode == KEY_ESCAPE:
			chat_input.accept_event()
			_close_chat())
	root.add_child(chat_input)
	Net.chat_received.connect(add_chat)


func _open_chat() -> void:
	chat_input.text = ""
	chat_input.visible = true
	chat_input.grab_focus()
	race.input_blocked = true


func _close_chat() -> void:
	chat_input.visible = false
	chat_input.release_focus()
	race.input_blocked = pause_panel.visible


func add_chat(nick: String, text: String, kind: String) -> void:
	if chat_feed == null:
		return
	var l := Label.new()
	l.theme = UiKit.theme()
	l.add_theme_font_size_override("font_size", 19)
	l.add_theme_constant_override("outline_size", 6)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	if kind == "info" or nick == "":
		l.text = text
		l.add_theme_color_override("font_color", Color(1, 1, 1, 0.75))
	else:
		l.text = "%s: %s" % [nick, text]
		l.add_theme_color_override("font_color", Hl2Style.BRIGHT)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	chat_feed.add_child(l)
	while chat_feed.get_child_count() > 6:
		chat_feed.get_child(0).free()
	Game.play_ui("res://assets/sound/friends/message.wav", -12.0)
	var tw := l.create_tween()
	tw.tween_interval(9.0)
	tw.tween_property(l, "modulate:a", 0.0, 1.0)
	tw.tween_callback(l.queue_free)


## Results from the server (players by nickname, bots marked), then the lobby.
func show_net_results(order: Array, seconds: float) -> void:
	InputPrompts.stop_rumble()
	if results_panel:
		results_panel.queue_free()
	if pause_panel.visible:
		_toggle_pause()
	results_panel = Panel.new()
	results_panel.theme = UiKit.theme()
	results_panel.add_theme_stylebox_override("panel", Hl2Style.panel_style(Color(0, 0, 0, 0.55), 0))
	results_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	results_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(results_panel)
	var box := Panel.new()
	box.add_theme_stylebox_override("panel", Hl2Style.panel_style(Color(0, 0, 0, 0.6), 10))
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.offset_left = -470
	box.offset_right = 470
	box.offset_top = -330
	box.offset_bottom = 330
	results_panel.add_child(box)
	var v := VBoxContainer.new()
	v.position = Vector2(40, 30)
	v.size = Vector2(860, 600)
	v.add_theme_constant_override("separation", 6)
	box.add_child(v)
	v.add_child(Hl2Style.label("RACE RESULTS", 34, Hl2Style.BRIGHT))
	var pts := [15, 12, 10, 8, 6, 4, 2, 1]
	for i in order.size():
		var e: Dictionary = order[i]
		var me: bool = race.player and int(e["slot"]) == race.player.net_slot and race.player.is_player
		var c := Hl2Style.BRIGHT if me else Color(1, 1, 1, 0.85)
		var row := HBoxContainer.new()
		var a := Hl2Style.label("%d." % (i + 1), 24, c)
		a.custom_minimum_size.x = 60
		row.add_child(a)
		var who := Hl2Style.label(str(e["nick"]) + ("  BOT" if e["bot"] else ""), 24, c)
		who.custom_minimum_size.x = 420
		who.clip_text = true
		row.add_child(who)
		var t: float = e["time"]
		var d := Hl2Style.label("%d:%05.2f" % [int(t / 60.0), fmod(t, 60.0)] if t >= 0.0 else "--:--.--", 24, c)
		d.custom_minimum_size.x = 200
		row.add_child(d)
		if _add_shortcuts(row, race.kart_by_slot(int(e["slot"])), c):
			who.custom_minimum_size.x = 290
		row.add_child(Hl2Style.label("+%d" % pts[mini(i, pts.size() - 1)], 24, c))
		v.add_child(row)
	var sp := Control.new()
	sp.custom_minimum_size.y = 24
	v.add_child(sp)
	_results_note = Hl2Style.label("", 20, Color(1, 1, 1, 0.7))
	v.add_child(_results_note)
	_results_left = seconds


func _notification(what: int) -> void:
	if what == NOTIFICATION_INTERNAL_PROCESS:
		pass


func _physics_process(delta: float) -> void:
	if _results_left > 0.0 and _results_note:
		_results_left -= delta
		_results_note.text = "Back to the lobby in %d..." % ceili(maxf(_results_left, 0.0))
