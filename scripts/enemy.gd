class_name Enemy
extends Node2D

var kind: int = 0
var def: Dictionary
var hp := 1.0
var max_hp := 1.0
var dist := 0.0
var t := 0.0
var slow_t := 0.0
var slow_factor := 1.0
var trapped_t := 0.0
var trap_dps := 0.0
var flash_t := 0.0
var emp_t := 3.0
var spawn_t := 2.0
var heading := 0.0
var dmg_accum := 0.0
var dmg_num_t := 0.0
var tex: Texture2D
var size := 32.0


func setup(k: int, start_dist: float, hp_mult: float) -> void:
	kind = k
	def = Defs.ENEMIES[k]
	max_hp = float(def.hp) * hp_mult
	hp = max_hp
	dist = start_dist
	tex = Defs.tex(def.tex)
	size = def.size
	t = randf() * 10.0
	emp_t = float(def.get("emp_every", 6.0)) * 0.5
	spawn_t = float(def.get("spawn_every", 3.0))


func is_boss() -> bool:
	return kind == Defs.EnemyKind.BOSS


func _draw() -> void:
	var r: float = def.radius
	if trapped_t > 0.0:
		var c := Color(0.75, 0.45, 1.0, 0.9)
		var s := r + 8.0
		draw_rect(Rect2(-s, -s, s * 2, s * 2), Color(0.5, 0.2, 1.0, 0.18))
		draw_rect(Rect2(-s, -s, s * 2, s * 2), c * Color(1.6, 1.6, 1.6, 1), false, 2.0)
		draw_line(Vector2(-s, -s), Vector2(-s + 6, -s - 6), c, 2.0)
		draw_line(Vector2(s, -s), Vector2(s + 6, -s - 6), c, 2.0)
		draw_line(Vector2(-s + 6, -s - 6), Vector2(s + 6, -s - 6), c, 2.0)
	var mod := Color(1, 1, 1)
	if flash_t > 0.0:
		mod = Color(4, 4, 4)
	elif slow_t > 0.0:
		mod = Color(0.6, 0.95, 1.4)
	draw_set_transform(Vector2.ZERO, heading, Vector2.ONE)
	if tex:
		draw_texture_rect(tex, Rect2(-size * 0.5, -size * 0.5, size, size), false, mod)
	else:
		var col: Color = def.color
		draw_circle(Vector2.ZERO, r, col * mod)
		draw_circle(Vector2(r * 0.5, 0), r * 0.3, Color(0, 0, 0, 0.6))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if hp < max_hp:
		var w := maxf(24.0, r * 2.0)
		var y := -r - 10.0
		draw_rect(Rect2(-w * 0.5, y, w, 4), Color(0, 0, 0, 0.7))
		draw_rect(Rect2(-w * 0.5, y, w * clampf(hp / max_hp, 0, 1), 4), Color(1.0, 0.3, 0.3).lerp(Color(0.3, 1.0, 0.4), hp / max_hp))
