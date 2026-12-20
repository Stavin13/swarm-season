extends SceneTree
## Regenerates res://scenes/levels/level_01.tscn (the reference level).
## Run: godot --headless --script res://tools/build_level_01.gd
## Level designers: you don't need this — edit the .tscn in the editor.

func _init() -> void:
	var lvl := Node2D.new()
	lvl.name = "Level01"
	lvl.set_script(load("res://scripts/level.gd"))
	lvl.set("level_name", "Level 1 — Main Branch")
	lvl.set("briefing", "Build Firewalls next to the lane. Wave 4 will test your trust.")
	lvl.set("starting_commits", 120)
	lvl.set("twist_wave", 4)

	var path := Path2D.new()
	path.name = "Path"
	var c := Curve2D.new()
	c.bake_interval = 4.0
	var R := 45.0
	c.add_point(Vector2(-40, 150))
	c.add_point(Vector2(940, 150), Vector2.ZERO, Vector2(R, 0))
	c.add_point(Vector2(1000, 210), Vector2(0, -R))
	c.add_point(Vector2(1000, 285), Vector2.ZERO, Vector2(0, R))
	c.add_point(Vector2(940, 345), Vector2(R, 0))
	c.add_point(Vector2(340, 345), Vector2.ZERO, Vector2(-R, 0))
	c.add_point(Vector2(280, 405), Vector2(0, -R))
	c.add_point(Vector2(280, 480), Vector2.ZERO, Vector2(0, R))
	c.add_point(Vector2(340, 540), Vector2(-R, 0))
	c.add_point(Vector2(1130, 540))
	path.curve = c
	lvl.add_child(path)
	path.owner = lvl

	var holder := Node2D.new()
	holder.name = "BuildSlots"
	lvl.add_child(holder)
	holder.owner = lvl
	var pts := [
		Vector2(300, 95), Vector2(650, 95),
		Vector2(180, 205), Vector2(460, 205), Vector2(740, 205),
		Vector2(320, 290), Vector2(600, 290), Vector2(880, 290),
		Vector2(480, 400), Vector2(760, 400),
		Vector2(620, 485), Vector2(900, 485),
		Vector2(460, 600), Vector2(800, 600), Vector2(1060, 600),
		Vector2(1075, 248), Vector2(200, 442), Vector2(1050, 400),
	]
	var i := 0
	for p in pts:
		var m := Marker2D.new()
		m.name = "Slot%02d" % i
		m.position = p
		holder.add_child(m)
		m.owner = lvl
		i += 1

	var B := 0  # Defs.EnemyKind.BUG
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
	if err != OK:
		push_error("pack failed %d" % err)
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute("res://scenes/levels")
	err = ResourceSaver.save(ps, "res://scenes/levels/level_01.tscn")
	print("saved level_01.tscn err=", err)
	lvl.free()
	quit(0 if err == OK else 1)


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
