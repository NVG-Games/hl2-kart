class_name SplitView
extends TextureRect
## One player's part of a split screen: a SubViewport on the race's own 3D world with that player's
## camera and Hud in it, shown at its place on the screen (LocalPlayers.rects). The viewport has
## exactly as many pixels as its place has on the window, whatever the window's size; its Hud is
## laid out on a larger canvas (LocalPlayers.hud_scale), so it comes out smaller than the
## full-screen one. Nothing in it takes input (the pause menu and the results are the race's
## overlay Hud, over every view).

## Viewport settings a view takes from the window's own (OPTIONS > VIDEO set them there).
const QUALITY: Array[String] = ["msaa_3d", "screen_space_aa", "use_taa", "use_debanding", "scaling_3d_mode",
	"scaling_3d_scale", "fsr_sharpness", "texture_mipmap_bias", "anisotropic_filtering_level", "mesh_lod_threshold",
	"positional_shadow_atlas_size", "positional_shadow_atlas_16_bits", "use_occlusion_culling"]

var race
var kart: Kart
var index := 0
var count := 2
var layout := "rows"
var device := ""
var sub: SubViewport
var camera: RaceCamera
var hud: Hud


func setup(r, k: Kart, i: int, n: int, layout_: String) -> void:
	race = r
	kart = k
	index = i
	count = n
	layout = layout_
	var pc := k.controller as PlayerController
	device = pc.device if pc != null else ""
	name = "Player%d" % (i + 1)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_SCALE
	sub = SubViewport.new()
	sub.name = "View"
	sub.own_world_3d = false
	sub.audio_listener_enable_3d = true
	sub.gui_disable_input = true
	sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	sub.size_2d_override_stretch = true
	add_child(sub)
	camera = RaceCamera.new()
	camera.view_index = i
	fit()  # (the view's size, and with it the camera's angle, before the camera is in the tree)
	sub.add_child(camera)
	camera.target = k
	camera.make_current()
	apply_quality()
	hud = Hud.new()
	sub.add_child(hud)
	hud.setup(r, Hud.Mode.VIEW, self)
	texture = sub.get_texture()
	get_viewport().size_changed.connect(fit)
	Game.settings_changed.connect(apply_quality)


## Where this view is on the window, in whole pixels, and its viewport as large.
func fit() -> void:
	var win := get_viewport()
	if win == null or sub == null:
		return
	var canvas := win.get_visible_rect().size
	var px := Vector2((win as Window).size) if win is Window else canvas
	if canvas.x < 1.0 or canvas.y < 1.0 or px.x < 1.0 or px.y < 1.0:
		return
	var sc := Vector2(px.x / canvas.x, px.y / canvas.y)
	var r := LocalPlayers.rects(count, layout, canvas)[index]
	var a := (r.position * sc).round()
	var b := (r.end * sc).round()
	var size_px := Vector2i(maxi(int(b.x - a.x), 2), maxi(int(b.y - a.y), 2))
	position = a / sc
	size = Vector2(size_px) / sc
	if sub.size != size_px:
		sub.size = size_px
	if camera != null:
		camera.fov_scale = LocalPlayers.fov_scale(Vector2(size_px))
	var canvas_2d := Vector2i((r.size / LocalPlayers.hud_scale(count)).round())
	if sub.size_2d_override != canvas_2d:
		sub.size_2d_override = canvas_2d


## The window's anti-aliasing, scaling and shadow settings, on this view's viewport too.
func apply_quality() -> void:
	var from := get_viewport()
	if from == null or sub == null:
		return
	for prop in QUALITY:
		if prop in from and prop in sub:
			sub.set(prop, from.get(prop))
	for q in 4:
		sub.set_positional_shadow_atlas_quadrant_subdiv(q, from.get_positional_shadow_atlas_quadrant_subdiv(q))


## The lines between the views and, with three players, the free quarter: the map with every
## racer on it and the standings.
class Frame extends Control:
	const LINE := 4.0

	var race
	var count := 2
	var layout := "rows"
	var _map: Minimap
	var _rows: Array[Label] = []
	var _info: Control

	func _init(r, n: int, layout_: String) -> void:
		race = r
		count = n
		layout = layout_
		name = "Frame"
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		if n == 3:
			_build_info()

	func _build_info() -> void:
		_info = Panel.new()
		_info.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_info.add_theme_stylebox_override("panel", UiKit.box(Color(0.045, 0.045, 0.045, 1.0), Color(0, 0, 0, 0), 0, 0, 0))
		_info.anchor_left = 0.5
		_info.anchor_top = 0.5
		_info.anchor_right = 1.0
		_info.anchor_bottom = 1.0
		add_child(_info)
		var h := HBoxContainer.new()
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		h.offset_left = 28
		h.offset_right = -28
		h.offset_top = 22
		h.offset_bottom = -22
		h.add_theme_constant_override("separation", 28)
		_info.add_child(h)
		_map = Minimap.new()
		_map.race = race
		_map.everyone = true
		_map.custom_minimum_size = Vector2(380, 380)
		_map.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(_map)
		var v := VBoxContainer.new()
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		v.add_theme_constant_override("separation", 5)
		h.add_child(v)
		var title := Hl2Style.label(str(race.track.data.get("name", "")).to_upper(), 22, Hl2Style.BRIGHT)
		title.clip_text = true
		v.add_child(title)
		var gap := Control.new()
		gap.custom_minimum_size.y = 6
		v.add_child(gap)
		for i in 8:
			var l := Hl2Style.label("", 21, Color(1, 1, 1, 0.8))
			l.clip_text = true
			v.add_child(l)
			_rows.append(l)

	func _process(_delta: float) -> void:
		if _rows.is_empty() or race == null:
			return
		var sorted: Array = race.karts.duplicate()
		sorted.sort_custom(func(a, b): return a.place < b.place)
		for i in _rows.size():
			var l := _rows[i]
			l.visible = i < sorted.size()
			if not l.visible:
				continue
			var k: Kart = sorted[i]
			var li: int = race.locals.find(k)
			var who := str(k.char_data.get("name", k.character_id))
			l.text = "%d   %s%s" % [k.place, "P%d  " % (li + 1) if li >= 0 else "", who]
			l.label_settings.font_color = LocalPlayers.color(li) if li >= 0 else Color(1, 1, 1, 0.75)

	func _draw() -> void:
		var s := size
		var col := Color(0, 0, 0, 1)
		var across := count >= 3 or layout != "columns"
		var down := count >= 3 or layout == "columns"
		if across:
			draw_rect(Rect2(0.0, s.y * 0.5 - LINE * 0.5, s.x, LINE), col)
		if down:
			draw_rect(Rect2(s.x * 0.5 - LINE * 0.5, 0.0, LINE, s.y), col)
