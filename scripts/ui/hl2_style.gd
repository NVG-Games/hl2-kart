class_name Hl2Style
## HL2 clientscheme.res values: FgColor 255 220 0 100, BgColor 0 0 0 76,
## BrightFg 255 220 0 255; HudNumbers = "HalfLife2" font, labels Verdana bold.

const FG := Color8(255, 220, 0, 100)
const FG_TEXT := Color8(255, 220, 0, 200)
const BRIGHT := Color8(255, 220, 0, 255)
const BG := Color8(0, 0, 0, 76)
const DAMAGED := Color8(180, 0, 0, 230)
const UNIT := 900.0 / 480.0  # HUD layout units (640x480) -> our 1600x900 canvas

## The text font's names, in the order they are tried: Verdana is the font of HL2's own menus
## (Windows and macOS have it), DejaVu Sans is what most of Linux has in its place; a machine with
## none of them gets Godot's own font, which is narrower than both. Verdana and DejaVu Sans are
## not equally wide: a screen must fit with either (see FONT_ENV).
const TEXT_FONTS := ["Verdana", "Tahoma", "DejaVu Sans"]
## HL2KART_UI_FONT=<regular.ttf>;<bold.ttf> draws the text with those two files instead of the
## system's font, and HL2KART_UI_FONT=none as on a machine that has none of TEXT_FONTS (Godot's own
## font is used then). The checks lay a screen out on Windows the way Linux lays it out with them.
const FONT_ENV := "HL2KART_UI_FONT"

static var _numbers: FontFile
static var _text: Font
static var _text_bold: Font


static func numbers_font() -> Font:
	if _numbers == null:
		_numbers = load("res://assets/fonts/halflife2.ttf")
	return _numbers


static func text_font(bold := true) -> Font:
	if _text == null:
		var asked := OS.get_environment(FONT_ENV)
		var files := asked.split(";", false)
		var names := PackedStringArray() if asked == "none" else PackedStringArray(TEXT_FONTS)
		_text = _text_face(files[0] if files.size() == 2 else "", names, 400)
		_text_bold = _text_face(files[1] if files.size() == 2 else "", names, 700)
	return _text_bold if bold else _text


static func _text_face(file: String, names: PackedStringArray, weight: int) -> Font:
	var sf := SystemFont.new()
	sf.font_names = names
	sf.font_weight = weight
	if file != "":
		var ff := FontFile.new()
		if ff.load_dynamic_font(file) == OK:
			# (a font made from a file places its letters on whole pixels, a system font on parts of
			# one: with the system font's settings the file's text is exactly as wide as the system's)
			for p in ["antialiasing", "hinting", "subpixel_positioning", "force_autohinter", "oversampling",
					"disable_embedded_bitmaps", "keep_rounding_remainders", "allow_system_fallback"]:
				ff.set(p, sf.get(p))
			return ff
		push_warning("%s: cannot read the font %s" % [FONT_ENV, file])
	return sf


static func panel_style(bg := BG, radius := 8) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(int(radius * UNIT))
	sb.anti_aliasing = true
	return sb


static func label(text: String, size_px: float, color := FG_TEXT, bold := true) -> Label:
	var l := Label.new()
	l.text = text
	var ls := LabelSettings.new()
	ls.font = text_font(bold)
	ls.font_size = int(size_px)
	ls.font_color = color
	l.label_settings = ls
	return l


## Big HUD digits with the additive glow (HudNumbersGlow: blur 4).
static func number(text: String, size_px: float, color := FG_TEXT) -> Label:
	var l := Label.new()
	l.text = text
	var ls := LabelSettings.new()
	ls.font = numbers_font()
	ls.font_size = int(size_px)
	ls.font_color = color
	ls.outline_size = int(size_px * 0.12)
	ls.outline_color = Color(color.r, color.g, color.b, 0.12)
	ls.shadow_size = int(size_px * 0.25)
	ls.shadow_color = Color(color.r, color.g, color.b, 0.18)
	ls.shadow_offset = Vector2.ZERO
	l.label_settings = ls
	return l


static func button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.flat = true
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_override("font", text_font(true))
	b.add_theme_font_size_override("font_size", 26)
	b.add_theme_color_override("font_color", Color(1, 1, 1, 0.78))
	b.add_theme_color_override("font_hover_color", Color(1, 1, 1, 1))
	b.add_theme_color_override("font_focus_color", Color(1, 1, 1, 1))
	b.add_theme_color_override("font_pressed_color", BRIGHT)
	var empty := StyleBoxEmpty.new()
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(st, empty)
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_entered.connect(func(): Game.play_ui("res://assets/sound/ui/buttonrollover.wav", -6.0))
	b.focus_entered.connect(func(): Game.play_ui("res://assets/sound/ui/buttonrollover.wav", -8.0))
	b.pressed.connect(func(): Game.play_ui("res://assets/sound/ui/buttonclickrelease.wav", -4.0))
	return b
