@tool
class_name Level
extends Node2D
## A playable level, painted with tiles. See LEVEL-DESIGN.md.
##   Map (TileMapLayer) — paint the level. Lane tiles auto-connect.
##     spawn tile = where enemies enter, base tile = what they attack,
##     lane tiles = the route between them, build pads = tower slots.
##   Inspector — economy, twist wave and the wave list.

const ATLAS_SOURCE := 0
const WALKABLE := ["lane", "spawn", "base"]
const DIRS: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]  # mask bits 1,2,4,8

@export var level_name: String = "Untitled Level"
@export_multiline var briefing: String = ""
@export_group("Economy")
@export var starting_commits: int = 120
@export var base_hp: int = 100
@export_range(0, 3) var starting_tokens: int = 2
@export_group("Twist")
## 1-based wave on which a trusted tower gets prompt-injected. 0 = never.
@export var twist_wave: int = 4
@export_group("")
@export var waves: Array[WaveData] = []

var map: TileMapLayer
var route_error := ""
var _curve := Curve2D.new()
var _length := 0.0
var _slots: Array[Vector2] = []
var _kinds := {}  # Vector2i -> String
var _busy := false
var _dirty := false


func _ready() -> void:
	map = get_node_or_null("Map") as TileMapLayer
	if map:
		map.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		map.z_index = -3
		if not map.changed.is_connected(_on_map_changed):
			map.changed.connect(_on_map_changed)
	_rebuild()


func _on_map_changed() -> void:
	if _busy or _dirty:
		return
	_dirty = true
	_rebuild.call_deferred()


func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		queue_redraw()


# ---------- tiles -> gameplay ----------

func _kind_at(c: Vector2i) -> String:
	return _kinds.get(c, "")


func _rebuild() -> void:
	_dirty = false
	if map == null or map.tile_set == null:
		route_error = "Add a TileMapLayer child named 'Map' using assets/tiles/tileset.tres"
		return
	_busy = true
	_kinds.clear()
	for c in map.get_used_cells():
		var td := map.get_cell_tile_data(c)
		_kinds[c] = String(td.get_custom_data("kind")) if td else ""
	_autotile_lanes()
	_slots.clear()
	var spawn := Vector2i(-9999, 0)
	var base := Vector2i(-9999, 0)
	var spawns := 0
	var bases := 0
	for c: Vector2i in _kinds:
		match _kinds[c]:
			"pad": _slots.append(cell_center(c))
			"spawn":
				spawn = c
				spawns += 1
			"base":
				base = c
				bases += 1
	_slots.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	route_error = ""
	if spawns != 1 or bases != 1:
		route_error = "Need exactly 1 spawn tile and 1 base tile (found %d spawn, %d base)" % [spawns, bases]
	else:
		var cells := _find_route(spawn, base)
		if cells.is_empty():
			route_error = "No lane connects the spawn to the base"
		else:
			_build_curve(cells)
	_busy = false
	queue_redraw()


func _autotile_lanes() -> void:
	for c: Vector2i in _kinds:
		if _kinds[c] != "lane":
			continue
		var mask := 0
		for i in 4:
			if _kind_at(c + DIRS[i]) in WALKABLE:
				mask |= 1 << i
		var want := Vector2i(mask % 8, 1 + mask / 8)
		if map.get_cell_atlas_coords(c) != want:
			map.set_cell(c, ATLAS_SOURCE, want)


func _find_route(from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	var prev := {from: from}
	var queue: Array[Vector2i] = [from]
	while not queue.is_empty():
		var c: Vector2i = queue.pop_front()
		if c == to:
			break
		for d in DIRS:
			var n := c + d
			if not prev.has(n) and _kind_at(n) in WALKABLE:
				prev[n] = c
				queue.append(n)
	var out: Array[Vector2i] = []
	if not prev.has(to):
		return out
	var cur := to
	while cur != from:
		out.push_front(cur)
		cur = prev[cur]
	out.push_front(from)
	return out


func _build_curve(cells: Array[Vector2i]) -> void:
	_curve = Curve2D.new()
	_curve.bake_interval = 4.0
	var r := cell_size() * 0.5
	_curve.add_point(cell_center(cells[0]))
	for i in range(1, cells.size() - 1):
		var din := Vector2(cells[i] - cells[i - 1])
		var dout := Vector2(cells[i + 1] - cells[i])
		if din == dout:
			continue
		var p := cell_center(cells[i])
		_curve.add_point(p - din * r, Vector2.ZERO, din * r * 0.55)
		_curve.add_point(p + dout * r, -dout * r * 0.55, Vector2.ZERO)
	_curve.add_point(cell_center(cells[cells.size() - 1]))
	_length = _curve.get_baked_length()


# ---------- API used by the game ----------

func cell_size() -> float:
	return 16.0 * (map.scale.x if map else 1.0)


func cell_center(c: Vector2i) -> Vector2:
	return map.position + map.map_to_local(c) * map.scale


func has_route() -> bool:
	return route_error == "" and _length > 0.0


func length() -> float:
	return _length


func point_at(dist: float) -> Vector2:
	return _curve.sample_baked(clampf(dist, 0.0, _length))


func dir_at(dist: float) -> Vector2:
	var d := point_at(dist + 3.0) - point_at(dist - 3.0)
	return d.normalized() if d.length_squared() > 0.0001 else Vector2.RIGHT


func spawn_position() -> Vector2:
	return point_at(0.0)


func base_position() -> Vector2:
	return point_at(_length)


func get_slots() -> Array[Vector2]:
	return _slots.duplicate()


# ---------- drawing ----------

func _draw() -> void:
	if has_route():
		var base_tex := Defs.tex("res://assets/textures/base_core.png")
		var bp := base_position()
		if base_tex:
			draw_texture_rect(base_tex, Rect2(bp - Vector2(40, 46), Vector2(80, 80)), false)
		else:
			draw_circle(bp, 30, Color(0.2, 1.0, 0.5, 0.9))
	if Engine.is_editor_hint():
		_draw_editor_guides()


func _draw_editor_guides() -> void:
	var font := ThemeDB.fallback_font
	draw_rect(Defs.PLAYFIELD, Color(1, 1, 0, 0.6), false, 2.0)
	draw_string(font, Defs.PLAYFIELD.position + Vector2(6, 16), "PLAYFIELD (HUD covers outside)", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 1, 0, 0.8))
	if route_error != "":
		draw_rect(Rect2(0, 330, 1280, 60), Color(0.4, 0, 0, 0.8))
		draw_string(font, Vector2(20, 368), "LEVEL ERROR: " + route_error, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1, 0.6, 0.6))
	else:
		draw_polyline(_curve.get_baked_points(), Color(1, 1, 1, 0.25), 2.0)
		var d := 40.0
		while d < _length:
			var p := point_at(d)
			var dir := dir_at(d)
			var n := dir.orthogonal()
			draw_colored_polygon(PackedVector2Array([p + dir * 9, p - dir * 5 + n * 6, p - dir * 5 - n * 6]), Color(1, 1, 1, 0.55))
			d += 96.0
		draw_string(font, spawn_position() + Vector2(-24, -28), "SPAWN", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 0.5, 0.5))
		draw_string(font, base_position() + Vector2(-18, -52), "BASE", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.5, 1, 0.6))
	for i in _slots.size():
		draw_string(font, _slots[i] + Vector2(-6, 5), str(i), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.5, 0.95, 1))
	draw_string(font, Vector2(8, 700), "%s  |  route %.0f px  |  %d pads  |  %d waves  |  twist on wave %d" % [level_name, _length, _slots.size(), waves.size(), twist_wave], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 1, 1, 0.85))
