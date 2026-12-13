class_name PlayerKeys
extends GridContainer
## One split-screen player's controls: each driving action with the keys or the pad buttons of that
## player's device (LocalPlayers), as the same icons and keycaps the rest of the game shows. Used
## on the players screen (SplitSetup) and beside the pause menu (SplitControls). Never takes the
## mouse or the focus.

## [title, actions]: an action's first two bindings, or the first of each when there are two.
const ROWS := [["STEER", ["steer_left", "steer_right"]], ["GAS", ["accelerate"]], ["BRAKE", ["brake"]],
	["DRIFT", ["drift"]], ["ITEM", ["use_item"]], ["LOOK BACK", ["look_back"]], ["RESCUE", ["respawn"]]]

var device := ""
var glyph_px := 22.0
var text_size := 14


func _init(dev := "", px := 22.0, size_ := 14) -> void:
	glyph_px = px
	text_size = size_
	columns = 2
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("h_separation", 12)
	add_theme_constant_override("v_separation", 4)
	set_device(dev)


func set_device(dev: String) -> void:
	device = dev
	for c in get_children():
		remove_child(c)
		c.queue_free()
	if dev == "":
		return
	var st := LocalPlayers.style(dev)
	for r in ROWS:
		var l := UiKit.label(r[0], text_size, UiKit.TEXT_DIM, true)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(l)
		var h := HBoxContainer.new()
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_theme_constant_override("separation", 4)
		var acts: Array = r[1]
		for act in acts:
			var evs := LocalPlayers.events(dev, str(act))
			for ev in evs.slice(0, 1 if acts.size() > 1 else 2):
				h.add_child(glyph(ev, glyph_px, st))
		add_child(h)


## An input's icon in a prompt style, or its name on a keycap, `px` high.
static func glyph_texture(ev: InputEvent, px: float, style: String) -> Texture2D:
	var tex: Texture2D = InputPrompts.event_icon(ev, px, style)
	if tex == null:
		var t := InputPrompts.event_text(ev, style if style in InputPrompts.PAD_STYLES else "xbox")
		tex = KeycapTexture.of(t if t != "" else "?", px)
	return tex


## The same as a picture to put in a row.
static func glyph(ev: InputEvent, px: float, style: String) -> TextureRect:
	var tex := glyph_texture(ev, px, style)
	var r := TextureRect.new()
	r.texture = tex
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = Vector2(maxf(px, px * tex.get_width() / maxf(tex.get_height(), 1.0)), px)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r
