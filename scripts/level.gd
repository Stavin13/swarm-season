@tool
class_name Level
extends Node2D
## A playable level. LEVEL DESIGNERS: everything here is editable in the
## Godot editor — see LEVEL-DESIGN.md.
##   Path         (Path2D)  — the route enemies walk. First point = spawn,
##                            last point = the base (main branch).
##   BuildSlots   (Node2D)  — drop Marker2D children where towers may go.
##   Inspector    — economy, twist wave and the wave list.

@export var level_name: String = "Untitled Level"
@export_multiline var briefing: String = ""
@export_group("Economy")
@export var starting_commits: int = 120
@export var base_hp: int = 100
@export_range(0, 3) var starting_tokens: int = 2
@export_group("Twist")
## 1-based wave on which a trusted tower gets prompt-injected. 0 = never.
@export var twist_wave: int = 4
@export_group("Look")
@export var path_width: float = 56.0:
	set(v):
		path_width = v
		_rebuild()
@export var ground_tint: Color = Color(1, 1, 1):
	set(v):
		ground_tint = v
		_rebuild()
@export_group("")
@export var waves: Array[WaveData] = []

var path: Path2D
var _line: Line2D
var _ground: Node2D
var _length := 0.0
var _connected_curve: Curve2D


func _ready() -> void:
	path = get_node_or_null("Path") as Path2D
	_ground = Node2D.new()
	_ground.z_index = -3
	_ground.draw.connect(_draw_ground)
	add_child(_ground, false, Node.INTERNAL_MODE_FRONT)
	_line = Line2D.new()
	_line.z_index = -1
	_line.joint_mode = Line2D.LINE_JOINT_ROUND
	_line.begin_cap_mode = Line2D.LINE_CAP_ROUND
	_line.end_cap_mode = Line2D.LINE_CAP_ROUND
	_line.texture_mode = Line2D.LINE_TEXTURE_TILE
	_line.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	add_child(_line, false, Node.INTERNAL_MODE_FRONT)
	_rebuild()


func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		# Keep the preview live while the designer drags points/markers.
		if path == null:
			path = get_node_or_null("Path") as Path2D
		if path and path.curve != _connected_curve:
			_rebuild()
		queue_redraw()


func _rebuild() -> void:
	if not is_inside_tree() or _line == null:
		return
	if path and path.curve and path.curve != _connected_curve:
		if _connected_curve and _connected_curve.changed.is_connected(_rebuild):
			_connected_curve.changed.disconnect(_rebuild)
		_connected_curve = path.curve
		_connected_curve.changed.connect(_rebuild)
	_line.clear_points()
	_line.width = path_width
	var tex := Defs.tex("res://assets/textures/tiles/path.png")
	_line.texture = tex
	_line.default_color = Color(1.7, 1.7, 1.9) if tex else Color(0.16, 0.18, 0.24)
	if path and path.curve and path.curve.point_count >= 2:
		for p in path.curve.get_baked_points():
			_line.add_point(path.transform * p)
		_length = path.curve.get_baked_length()
	_ground.queue_redraw()
	queue_redraw()


# ---------- API used by the game ----------

func length() -> float:
	return _length


func point_at(dist: float) -> Vector2:
	return path.transform * path.curve.sample_baked(clampf(dist, 0.0, _length))


func dir_at(dist: float) -> Vector2:
	var a := point_at(dist - 3.0)
	var b := point_at(dist + 3.0)
	var d := b - a
	return d.normalized() if d.length_squared() > 0.0001 else Vector2.RIGHT


func spawn_position() -> Vector2:
	return point_at(0.0)


func base_position() -> Vector2:
	return point_at(_length)


func get_slots() -> Array[Vector2]:
	var out: Array[Vector2] = []
	var holder := get_node_or_null("BuildSlots")
	if holder:
		for c in holder.get_children():
			if c is Node2D:
				out.append(to_local((c as Node2D).global_position))
	return out


# ---------- drawing ----------

func _draw_ground() -> void:
	var rect := Rect2(Vector2.ZERO, Vector2(1280, 720))
	var g := Defs.tex("res://assets/textures/tiles/ground.png")
	if g:
		_ground.draw_texture_rect(g, rect, true, ground_tint)
	else:
		_ground.draw_rect(rect, Color(0.03, 0.05, 0.1) * ground_tint)


func _draw() -> void:
	var slot_tex := Defs.tex("res://assets/textures/tiles/build_slot.png")
	for s in get_slots():
		if slot_tex:
			draw_texture_rect(slot_tex, Rect2(s - Vector2(32, 32), Vector2(64, 64)), false, Color(1, 1, 1, 0.55))
		else:
			draw_rect(Rect2(s - Vector2(26, 26), Vector2(52, 52)), Color(0.2, 0.9, 1.0, 0.35), false, 2.0)
	if path == null or path.curve == null or path.curve.point_count < 2:
		return
	var bp := base_position()
	var base_tex := Defs.tex("res://assets/textures/base_core.png")
	if base_tex:
		draw_texture_rect(base_tex, Rect2(bp - Vector2(48, 48), Vector2(96, 96)), false)
	else:
		draw_circle(bp, 34, Color(0.2, 1.0, 0.5, 0.9))
	if Engine.is_editor_hint():
		_draw_editor_guides()


func _draw_editor_guides() -> void:
	var font := ThemeDB.fallback_font
	# Playfield bounds (the HUD covers everything outside this).
	draw_rect(Defs.PLAYFIELD, Color(1, 1, 0, 0.6), false, 2.0)
	draw_string(font, Defs.PLAYFIELD.position + Vector2(6, 16), "PLAYFIELD (HUD covers outside)", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 1, 0, 0.8))
	var sp := spawn_position()
	draw_circle(sp, 10, Color(1, 0.3, 0.3))
	draw_string(font, sp + Vector2(12, -12), "SPAWN", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 0.4, 0.4))
	draw_string(font, base_position() + Vector2(-20, -56), "BASE", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.4, 1, 0.6))
	# Direction arrows every 120px.
	var d := 60.0
	while d < _length:
		var p := point_at(d)
		var dir := dir_at(d)
		var n := dir.orthogonal()
		draw_colored_polygon(PackedVector2Array([p + dir * 10, p - dir * 6 + n * 7, p - dir * 6 - n * 7]), Color(1, 1, 1, 0.5))
		d += 120.0
	var i := 0
	for s in get_slots():
		draw_string(font, s + Vector2(-6, 5), str(i), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.4, 0.9, 1))
		i += 1
	draw_string(font, Vector2(8, 700), "%s  |  path %.0f px  |  %d slots  |  %d waves  |  twist on wave %d" % [level_name, _length, i, waves.size(), twist_wave], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 1, 1, 0.8))
