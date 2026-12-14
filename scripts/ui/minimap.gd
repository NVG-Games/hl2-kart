class_name Minimap
extends Control
## Top-down track outline with racer blips (HUD yellow; player bright). Branches are drawn
## first, as bright dashes on the same dark edge as the main loop, so a shortcut stands out
## from the lap, and forks, merges and crossings read (a cave, under the lap, is left out).
## Track hazards are small triangles on it. In a split-screen race every player of this PC is a
## larger blip in its own colour, this map's own player the largest.
## A battle arena has no outline: its floor plan (tools/arena.py: a pixel a square metre, what lies
## under another floor darker) with the blips on it, the air strike's button, and while a strike
## is on its way the ground it will hit.

const DASH := 5.0  # branch dash and gap lengths (px)
const DASH_GAP := 3.0

var race
## The kart this map is for (a split-screen view's player; null: the race's player).
var kart: Kart
## No kart of its own: every player alike (the map in a three-player split screen's free quarter).
var everyone := false
var _pts := PackedVector2Array()
var _branch_pts: Array[PackedVector2Array] = []
var _branch_dashes: Array[PackedVector2Array] = []  # start / end pairs of each branch's dashes
var _min := Vector2.ZERO
var _scale := 1.0
var _plan: Texture2D  # an arena's floor plan (null: a circuit, drawn as its outline)
var _plan_rect := Rect2()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _prepare() -> void:
	var path: TrackPath = race.track.path
	var plan = race.track.data.get("plan")
	if plan is Dictionary and _load_plan(plan):
		_pts.append(Vector2.ZERO)  # (prepared)
		return
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for g: TrackPath in [path] + path.branches:
		for c in g.center:
			lo = lo.min(Vector2(c.x, c.z))
			hi = hi.max(Vector2(c.x, c.z))
	_min = lo
	var span := hi - lo
	_scale = minf(size.x / span.x, size.y / span.y) * 0.92
	var off := (size - span * _scale) * 0.5
	_min -= off / _scale
	for c in path.center:
		_pts.append(_map(c))
	_pts.append(_pts[0])
	for b in path.branches:
		# a cave is no shortcut (dashes mark those): it lies under the lap and is got into only by
		# falling in, so it is not drawn (a kart down there is still a blip)
		if b.kind == "cave":
			continue
		var line := PackedVector2Array()
		for c in b.center:
			line.append(_map(c))
		_branch_pts.append(line)
		_branch_dashes.append(_dashes(line))


## A polyline cut into DASH-long pieces DASH_GAP apart, as start / end pairs (draw_multiline).
static func _dashes(line: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	var phase := 0.0  # px into the current dash and gap
	for i in line.size() - 1:
		var a := line[i]
		var seg := a.distance_to(line[i + 1])
		var u := 0.0
		while u < seg:
			var step := minf(seg - u, (DASH if phase < DASH else DASH + DASH_GAP) - phase)
			if phase < DASH:
				out.append(a.lerp(line[i + 1], u / seg))
				out.append(a.lerp(line[i + 1], (u + step) / seg))
			u += step
			phase = fmod(phase + step, DASH + DASH_GAP)
	return out


func _map(p: Vector3) -> Vector2:
	return (Vector2(p.x, p.z) - _min) * _scale


## An arena's plan and where it lies: the picture fills the map as large as it goes, centred.
func _load_plan(d: Dictionary) -> bool:
	var path := "res://assets/track/%s" % str(d.get("file", ""))
	if ResourceLoader.exists(path):
		_plan = load(path)
	elif FileAccess.file_exists(path):
		# (built a moment ago, not imported yet)
		var img := Image.load_from_file(ProjectSettings.globalize_path(path))
		_plan = ImageTexture.create_from_image(img) if img else null
	if _plan == null:
		return false
	var cell := float(d.get("cell", 1.0))
	var span := Vector2(float(d.get("w", 1)), float(d.get("h", 1))) * cell
	_scale = minf(size.x / span.x, size.y / span.y) * 0.98
	_min = Vector2(float(d.get("x0", 0.0)), float(d.get("z0", 0.0))) - (size - span * _scale) * 0.5 / _scale
	_plan_rect = Rect2((size - span * _scale) * 0.5, span * _scale)
	return true


## A battle's air strike on the plan: its button (green when it works, grey while it does not), and
## while one is on its way the boxes its blast reaches, flashing red.
func _draw_strike() -> void:
	var st: BattleStrike = race.battle.strike if race.get("battle") != null else null
	if st == null:
		return
	var blink := int(Time.get_ticks_msec() / 200.0) % 2 == 0
	var q := _map(st.pad)
	if st.state == BattleStrike.State.CALLED and not st.blasted:
		for b in st.pain:
			var a := _map(b.position)
			var c := _map(b.end)
			draw_rect(Rect2(a, c - a).abs(), Color(1.0, 0.15, 0.1, 0.34 if blink else 0.14))
		draw_circle(q, 6.0, Color(1.0, 0.6, 0.1, 1.0 if blink else 0.4))
	elif st.state == BattleStrike.State.READY:
		draw_circle(q, 6.5, Color(0, 0, 0, 0.6))
		draw_circle(q, 5.0, Color(0.3, 1.0, 0.4, 1.0 if blink else 0.55))
	else:
		draw_circle(q, 4.0, Color(0.7, 0.7, 0.7, 0.5))


func _process(_d: float) -> void:
	queue_redraw()


## Track hazards: small orange triangles on the outline, blinking red while one is firing.
func _draw_hazards() -> void:
	var hz: HazardDirector = race.track.hazards
	if hz == null:
		return
	var t := hz.clock()
	var blink := int(Time.get_ticks_msec() / 150.0) % 2 == 0
	for h in hz.list:
		if not h.on_map():
			continue
		var col := Color8(255, 140, 0, 220)
		if h.is_active(t):
			col = Color(1.0, 0.15, 0.1, 1.0 if blink else 0.35)
		var q := _map(race.track.path.center_at(h.s))
		draw_colored_polygon(PackedVector2Array([q + Vector2(0, -6), q + Vector2(5, 4), q + Vector2(-5, 4)]), col)


func _draw() -> void:
	if race == null or race.track == null:
		return
	if _pts.is_empty():
		_prepare()
	if _plan != null:
		draw_rect(_plan_rect.grow(3.0), Color(0, 0, 0, 0.3))
		draw_texture_rect(_plan, _plan_rect, false, Color8(255, 220, 0, 120))
		_draw_strike()
	for line in _branch_pts:
		draw_polyline(line, Color(0, 0, 0, 0.35), 9.0, true)
	for dashes in _branch_dashes:
		if not dashes.is_empty():
			draw_multiline(dashes, Color8(255, 220, 0, 235), 4.0, true)
	if _plan == null:
		draw_polyline(_pts, Color(0, 0, 0, 0.35), 9.0, true)
		draw_polyline(_pts, Color8(255, 220, 0, 110), 4.0, true)
		_draw_hazards()
	var mine: Kart = null if everyone else (kart if kart != null else race.player)
	var humans: Array = race.locals if race.get("split") == true else []
	for k in race.karts:
		if k == mine or k in humans:
			continue
		draw_circle(_map(k.global_position), 5.0, Color(k.char_data.get("color", Color.WHITE), 0.95))
	# split screen: the other players of this PC, each in its own colour
	for i in humans.size():
		if humans[i] == mine:
			continue
		var q: Vector2 = _map(humans[i].global_position)
		draw_circle(q, 7.0, Color(0, 0, 0, 0.6))
		draw_circle(q, 5.5, LocalPlayers.color(i))
	if mine:
		var p: Vector2 = _map(mine.global_position)
		var li := humans.find(mine)
		draw_circle(p, 8.0, Color(0, 0, 0, 0.6))
		draw_circle(p, 6.0, LocalPlayers.color(li) if li >= 0 else Hl2Style.BRIGHT)
		if li >= 0:
			draw_arc(p, 9.5, 0.0, TAU, 20, Color(1, 1, 1, 0.9), 1.5, true)
