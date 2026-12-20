# Headless gameplay self-check (A). Run:
#   godot --headless --path game res://tests/sim.tscn
extends Node

func _ready() -> void:
	var ok := true
	ok = check("firewalls clear wave 1", wave1()) and ok
	ok = check("twist flips a tower at wave 4, nuke contains it", twist()) and ok
	ok = check("zero towers: pending, next placed tower flips", pending()) and ok
	ok = check("nuke deals 25% to boss, never kills it", boss_nuke()) and ok
	ok = check("dario throws a horse that hits the base; authorize clears horses", dario()) and ok
	print("SIM ", "PASS" if ok else "FAIL")
	get_tree().quit(0 if ok else 1)


func check(name: String, passed: bool) -> bool:
	print(("  ok   " if passed else "  FAIL ") + name)
	return passed


func world() -> Node2D:
	var w: Node2D = load("res://scenes/World.tscn").instantiate()
	add_child(w)
	w.set_physics_process(false)  # we drive step() ourselves
	return w


func run_wave(w: Node2D, max_s := 120.0) -> void:
	w.start_wave()
	var t := 0.0
	while w.in_wave and not w.over and t < max_s:
		w.step(1.0 / 60.0)
		t += 1.0 / 60.0


func wave1() -> bool:
	var w := world()
	w.click(Vector2i(3, 0))
	w.click(Vector2i(4, 0))
	run_wave(w)
	var r: bool = w.wave == 1 and not w.in_wave and w.base_hp == 100 and w.commits > 20
	w.free()
	return r


func twist() -> bool:
	var w := world()
	w.commits = 99999
	for c in [Vector2i(3, 0), Vector2i(5, 2), Vector2i(6, 2), Vector2i(1, 4)]:
		w.click(c)
	for i in 3:
		run_wave(w)
	w.start_wave()  # wave 4
	var flipped: Array = w.towers.values().filter(func(t): return t.flipped)
	if flipped.size() != 1:
		return false
	w.authorize()
	var r: bool = w.contained and w.towers.size() == 3 and w.tokens == 3 - 1 + 0
	w.free()
	return r


func pending() -> bool:
	var w := world()
	w.wave = 3
	w.start_wave()
	var was_pending: bool = w.pending_t > 0
	w.click(Vector2i(3, 0))
	var r: bool = was_pending and w.towers[Vector2i(3, 0)].flipped and w.pending_t == 0.0
	var w2 := world()  # nobody builds: event moves to wave 5
	w2.wave = 3
	w2.start_wave()
	for i in 11 * 60:
		w2.step(1.0 / 60.0)
	r = r and w2.twist_wave == 5 and not w2.twist_done
	w.free()
	w2.free()
	return r


func dario() -> bool:
	var w := world()
	var horse_dmg: int = int(w.get_script().get_script_constant_map()["HORSE_DMG"])
	w.spawn("dario")
	var saw_horse := false
	var t := 0.0
	while w.base_hp == 100 and t < 10.0:
		w.step(1.0 / 60.0)
		t += 1.0 / 60.0
		if not w.horses.is_empty():
			saw_horse = true
	var landed: bool = saw_horse and w.base_hp == 100 - horse_dmg
	w.commits = 150
	while w.horses.is_empty() and t < 25.0:  # wait for the next throw
		w.step(1.0 / 60.0)
		t += 1.0 / 60.0
	var had_horse: bool = not w.horses.is_empty()
	w.authorize()
	var r: bool = landed and had_horse and w.horses.is_empty()
	w.free()
	return r


func boss_nuke() -> bool:
	var w := world()
	w.commits = 150
	w.spawn("boss")
	w.spawn("bug")
	w.authorize()
	w.step(1.0 / 60.0)
	var r: bool = w.enemies.size() == 1 and w.enemies[0].type == "boss" and absf(w.enemies[0].hp - 1800.0) < 1.0
	w.free()
	return r
