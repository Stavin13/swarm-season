extends SceneTree
## Regenerates res://scenes/levels/level_01.tscn from tools/level_01.txt (ASCII map).
## Run: godot --headless --script res://tools/build_level_01.gd
## Level designers: you don't need this — paint levels in the editor.
## ASCII legend: . ground   # lane   S spawn   B base   o build pad
##               x server rack   * random deco   ! hazard plate

const MAP_FILE := "res://tools/level_01.txt"
const OUT := "res://scenes/levels/level_01.tscn"

func _init() -> void:
	seed(2026)
	var lvl := Node2D.new()
	lvl.name = "Level01"
	lvl.set_script(load("res://scripts/level.gd"))
	lvl.set("level_name", "Level 1 — Main Branch")
	lvl.set("briefing", "Build Firewalls next to the lane. Wave 4 will test your trust.")
	lvl.set("starting_commits", 120)
	lvl.set("twist_wave", 4)

	var map := TileMapLayer.new()
	map.name = "Map"
	map.tile_set = load("res://assets/tiles/tileset.tres")
	map.scale = Vector2(3, 3)
	map.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	lvl.add_child(map)
	map.owner = lvl
	var rows := FileAccess.get_file_as_string(MAP_FILE).strip_edges(false, true).split("\n")
	for y in rows.size():
		var row := rows[y].strip_edges(false, true)
		for x in row.length():
			map.set_cell(Vector2i(x, y), 0, _atlas_for(row[x]))

	var B := 0
	var RG := 1
	var V := 2
	var BOSS := 3
	var waves: Array[WaveData] = [
		_wave("BUG SWARM — the chaff", 30, 1.0, [[B, 8, 1.1, 0.0]]),
		_wave("more bugs, and something fast", 40, 1.0, [[B, 14, 0.75, 0.0], [RG, 3, 1.5, 7.0]]),
		_wave("REGRESSIONS INCOMING", 50, 1.0, [[RG, 10, 0.9, 0.0], [B, 12, 0.6, 3.0]]),
		_wave("a DEPENDENCY VAMPIRE joins", 60, 1.1, [[B, 14, 0.6, 0.0], [RG, 6, 1.0, 4.0], [V, 1, 1.0, 8.0]]),
		_wave("supply-chain pressure", 70, 1.2, [[V, 2, 6.0, 2.0], [RG, 12, 0.7, 0.0], [B, 18, 0.45, 5.0]]),
		_wave("FINAL — the CVE Boss", 0, 1.25, [[BOSS, 1, 1.0, 2.0], [B, 20, 0.6, 0.0], [RG, 8, 1.2, 10.0]]),
	]
	lvl.set("waves", waves)

	var ps := PackedScene.new()
	var err := ps.pack(lvl)
	if err == OK:
		DirAccess.make_dir_recursive_absolute("res://scenes/levels")
		err = ResourceSaver.save(ps, OUT)
	print("saved ", OUT, " err=", err)
	lvl.free()
	quit(err)


func _atlas_for(ch: String) -> Vector2i:
	match ch:
		"#": return Vector2i(7, 2)  # any lane tile; the level auto-connects them
		"S": return Vector2i(1, 3)
		"B": return Vector2i(2, 3)
		"o": return Vector2i(0, 3)
		"x": return Vector2i(3, 3)
		"!": return Vector2i(7, 3)
		"*": return [Vector2i(6, 0), Vector2i(7, 0), Vector2i(5, 3), Vector2i(4, 3)].pick_random()
	var r := randf()
	if r < 0.05:
		return Vector2i(6, 3)
	if r < 0.08:
		return [Vector2i(4, 0), Vector2i(5, 0)].pick_random()
	return Vector2i(randi() % 4, 0)


func _wave(banner: String, bonus: int, hp_mult: float, groups: Array) -> WaveData:
	var w := WaveData.new()
	w.banner = banner
	w.clear_bonus = bonus
	w.hp_mult = hp_mult
	var gs: Array[SpawnGroup] = []
	for g in groups:
		var s := SpawnGroup.new()
		s.enemy = g[0]
		s.count = g[1]
		s.interval = g[2]
		s.delay = g[3]
		gs.append(s)
	w.groups = gs
	return w
