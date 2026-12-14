extends RefCounted
## editor/case_lang (CI): the track editor in Russian. Every tool's options, an inspector of each
## kind the test track has, the EDITOR MENU, the validation drawer, the help and a card: nothing
## left in English (no entry in locale/ru.po for a text on show), nothing outside the window or
## squeezed below its minimum, and no button's text cut.

const NEEDS_CONTENT := false
const Sel := preload("res://tests/editor/case_select.gd")
const Layout := preload("res://tests/editor/case_layout.gd")
## Text that stays as it is in every language: keys, units and names.
const KEEP := ["HALF-LIFE", "KART", "CT17", "G-MAN", "G-Man", "HECU", "CITY 17", "XEN", "SDFGI", "GI", "FPS", "OK", "HUD", "UI",
	"TAB", "ENTER", "ESC", "SHIFT", "CTRL", "ALT", "SPACE", "DEL", "MMB", "RMB", "LMB", "Ctrl", "Shift", "Alt", "Delete",
	"Test Track", "TEST TRACK", "hl2kt", "PNG", "lat", "Half-Life", "Episode Two", "WOOD CRATE"]

var _latin := RegEx.create_from_string("[A-Za-z]{3,}")
var _braces := RegEx.create_from_string("\\{[a-z0-9_]+\\}")
var _file_like := RegEx.create_from_string("\\b[A-Za-z0-9]*[0-9_/][A-Za-z0-9_/]*\\b|\\b(?:BRACKETLEFT|BRACKETRIGHT|Select)\\b")


func run(t: Node) -> void:
	var root: Window = t.get_tree().root
	var size0 := root.size
	root.size = Vector2i(1600, 900)
	Lang.apply("ru")
	var ed: TrackEditor = await Sel.open_editor(t, Sel.test_doc())
	var ui := ed.ui
	var top: Node = ed.get_node("UI")
	await t.frames(4)
	var vr := ed.get_viewport().get_visible_rect()
	t.check(Lang.current() == "ru" and t.tr("ROAD") != "ROAD", "the editor is in Russian (ROAD is %s)" % t.tr("ROAD"))
	var left := {}
	_collect(top, "the screen", left)
	# (in a window with "shots <folder>": a picture of each tool's screen, to look at)
	var args := OS.get_cmdline_user_args()
	var shots := args[args.find("shots") + 1] if args.find("shots") >= 0 and args.find("shots") + 1 < args.size() else ""
	for id in TrackEditor.TOOL_IDS:
		ed.selection.clear()
		ed.set_tool(id)
		await t.frames(4)
		_collect(top, id, left)
		if shots != "" and DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			DirAccess.make_dir_recursive_absolute(shots)
			ed.get_viewport().get_texture().get_image().save_png(shots.path_join("editor_ru_%s.png" % id))
			await t.frames(1)
		var bad := Layout.problems(top, vr)
		t.check(bad.is_empty(), "%s: nothing outside the window or squeezed (%d: %s)" % [id, bad.size(), str(bad.slice(0, 4))])
		var cut := _cut(ui.options_box, t)
		t.check(cut.is_empty(), "%s: no option's text is cut (%d: %s)" % [id, cut.size(), str(cut.slice(0, 5))])
		var want := ui.options_box.get_combined_minimum_size().x
		var vb := ui.options_scroll.get_v_scroll_bar()
		var room := ui.options_scroll.size.x - (vb.size.x if vb.visible else 0.0)
		t.check(want <= room + 0.5, "%s: the options fit the column's width (want %d, room %d)" % [id, int(want), int(room)])
	# an inspector of each kind the test track has
	var d := ed.doc.data
	for pair in [["objects", int(d.props[0].uid)], ["objects", int(d.lights[0].uid)], ["items", int(d.pads[0].uid)]]:
		ed.set_tool(pair[0])
		ed.select(PackedInt32Array([pair[1]]))
		await t.frames(3)
		ui.inspector.rebuild()
		await t.frames(2)
		_collect(top, "%s inspector" % ed.kind_of(pair[1]), left)
		var cut := _cut(ui.inspector.box, t)
		t.check(cut.is_empty(), "the inspector of %s: no text is cut (%d: %s)" % [ed.kind_of(pair[1]), cut.size(), str(cut.slice(0, 5))])
	ed.selection.clear()
	ed.set_tool("select")
	# the validation drawer, a card, a toast
	ui.set_report(Layout._report())
	ui.toggle_validation()
	ui.show_card("PREPARING TEST DRIVE...")
	ui.toast("Saved")
	await t.wait(0.3)
	_collect(top, "validation", left)
	var bad2 := Layout.problems(top, vr)
	t.check(bad2.is_empty(), "the validation drawer, a card and a toast fit (%d: %s)" % [bad2.size(), str(bad2.slice(0, 4))])
	ui.toggle_validation()
	ui.hide_card()
	# the EDITOR MENU and the help
	ui.open_menu()
	await t.frames(3)
	_collect(top, "the EDITOR MENU", left)
	bad2 = Layout.problems(top, vr)
	t.check(bad2.is_empty(), "the EDITOR MENU fits (%d: %s)" % [bad2.size(), str(bad2.slice(0, 4))])
	if ui.menu != null:
		ui.menu.close()
	await t.frames(2)
	ui.open_help()
	await t.frames(3)
	_collect(top, "the help", left)
	bad2 = Layout.problems(top, vr)
	t.check(bad2.is_empty(), "the help fits (%d: %s)" % [bad2.size(), str(bad2.slice(0, 4))])
	for c in top.find_children("*", "HelpOverlay", true, false):
		c.queue_free()
	await t.frames(2)
	for txt: String in left:
		t.log("left in English [%s]: %s" % [left[txt], txt.replace("\n", "\\n").left(140)])
	t.check(left.is_empty(), "nothing is left in English (%d texts)" % left.size())
	await Sel.close_editor(t, ed)
	Lang.apply("en")
	root.size = size0
	await t.frames(2)


## The texts on show under `from` that Russian has no entry for.
func _collect(from: Node, where: String, into: Dictionary) -> void:
	for c in from.find_children("*", "Control", true, false):
		var ctl := c as Control
		if not ctl.is_visible_in_tree() or not ctl.can_auto_translate():
			continue
		var texts: Array = []
		if ctl is PromptLabel:
			texts.append((ctl as PromptLabel).prompt)
		elif ctl is Label or ctl is Button:
			texts.append(str(ctl.get("text")))
		elif ctl is LineEdit:
			texts.append((ctl as LineEdit).placeholder_text)
		if ctl is OptionButton:
			for i in (ctl as OptionButton).item_count:
				texts.append((ctl as OptionButton).get_item_text(i))
		if ctl.tooltip_text != "":
			texts.append(ctl.tooltip_text)
		for txt: String in texts:
			if txt == "" or into.has(txt) or ctl.tr(txt) != txt or txt.begins_with("#"):
				continue
			var rest := _braces.sub(txt, "", true)
			for k: String in KEEP:
				rest = rest.replace(k, "")
			# (a model's, a material's or a sky's name is its file's: capitals, digits, no spaces)
			rest = _file_like.sub(rest, "", true)
			if _latin.search(rest) != null:
				into[txt] = where


## Buttons under n whose Russian text is wider than they are (one that trims and has its whole
## text in the tooltip aside).
func _cut(n: Node, t: Node) -> Array:
	var bad := []
	for c in n.find_children("*", "Button", true, false):
		var b := c as Button
		if not b.is_visible_in_tree() or b is OptionButton or b.text == "":
			continue
		var txt := t.tr(b.text) if b.auto_translate_mode != Node.AUTO_TRANSLATE_MODE_DISABLED else b.text
		var sb := b.get_theme_stylebox("normal")
		var pad := sb.get_content_margin(SIDE_LEFT) + sb.get_content_margin(SIDE_RIGHT) if sb != null else 0.0
		# (a picture beside the text takes room from it; one above or below it does not)
		if b.icon != null and b.vertical_icon_alignment == VERTICAL_ALIGNMENT_CENTER:
			pad += b.icon.get_width() + b.get_theme_constant("h_separation")
		var f := b.get_theme_font("font")
		var w := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, b.get_theme_font_size("font_size")).x + pad if f != null else 0.0
		var trims := b.text_overrun_behavior != TextServer.OVERRUN_NO_TRIMMING and b.tooltip_text != ""
		if w > b.size.x + 1.0 and not trims:
			bad.append("%s needs %d of %d" % [txt.left(24), int(w), int(b.size.x)])
	return bad
