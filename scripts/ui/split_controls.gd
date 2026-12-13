class_name SplitControls
extends PanelContainer
## Beside a split-screen race's pause menu (where PauseControls stands in an ordinary race): every
## player's own controls, a column each under PLAYER 1 ... in the player's colour with the device
## it drives with. Never takes the focus or the mouse.

const U := Hl2Style.UNIT


func _init(views: Array) -> void:
	focus_mode = Control.FOCUS_NONE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := UiKit.box(Color(0.075, 0.075, 0.075, 0.94), Color(1, 1, 1, 0.1), 1, 4, 16)
	sb.content_margin_top = 16
	sb.content_margin_bottom = 16
	add_theme_stylebox_override("panel", sb)
	anchor_left = 0.0
	anchor_right = 0.0
	anchor_top = 1.0
	anchor_bottom = 1.0
	offset_left = PauseControls.LEFT
	offset_right = PauseControls.LEFT
	grow_horizontal = Control.GROW_DIRECTION_END
	offset_bottom = -(82 * U + 24)  # the pause column's bottom line
	offset_top = offset_bottom
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	box.add_child(UiKit.section("CONTROLS"))
	var cols := HBoxContainer.new()
	cols.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# four columns must fit between the pause column and the screen's right edge
	var n := views.size()
	cols.add_theme_constant_override("separation", 30 if n <= 2 else (20 if n == 3 else 14))
	box.add_child(cols)
	var px := 22.0 if n <= 2 else (20.0 if n == 3 else 18.0)
	var ts := 14 if n <= 3 else 12
	for v in views:
		var col := VBoxContainer.new()
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_theme_constant_override("separation", 5)
		cols.add_child(col)
		col.add_child(UiKit.label("PLAYER %d" % (int(v.index) + 1), 18 if n <= 3 else 16, LocalPlayers.color(int(v.index)), true))
		var dev := UiKit.label(LocalPlayers.title(str(v.device)), 12 if n <= 3 else 11, UiKit.TEXT_DIM)
		col.add_child(dev)
		col.add_child(PlayerKeys.new(str(v.device), px, ts))
