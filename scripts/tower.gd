class_name Tower
extends Node2D

var kind: int = 0
var def: Dictionary
var level := 1
var slot := -1
var cd := 0.5
var disabled_t := 0.0
var flipped := false
var hp := 0.0
var max_hp := 0.0
var shoot_t := 0.0
var trapped_t := 0.0
var trap_dps := 0.0
var hovered := false
var t := 0.0
var flash_t := 0.0
var burning := false
var tex: Texture2D
var base_tex: Texture2D


func setup(k: int, slot_index: int) -> void:
	kind = k
	def = Defs.TOWERS[k]
	slot = slot_index
	tex = Defs.tex(def.tex)
	base_tex = Defs.tex("res://assets/textures/towers/tower_base.png")
	t = randf() * 5.0


func radius() -> float:
	if flipped:
		return Defs.FLIPPED_ZONE
	return float(def.radius) * (1.0 + 0.15 * (level - 1))


func power() -> float:
	return 1.0 + 0.4 * (level - 1)


func cooldown() -> float:
	return float(def.get("cooldown", 1.0)) * (1.0 - 0.12 * (level - 1))


func active() -> bool:
	return not flipped and disabled_t <= 0.0


func _process(delta: float) -> void:
	t += delta
	queue_redraw()


func _draw() -> void:
	var col: Color = def.color
	var r := radius()
	if flipped:
		var pulse := 0.5 + 0.5 * sin(t * 8.0)
		draw_circle(Vector2.ZERO, r, Color(1, 0, 0, 0.08 + 0.06 * pulse))
		draw_arc(Vector2.ZERO, r, 0, TAU, 64, Color(1.5, 0.1, 0.1, 0.7), 2.0)
	elif kind == Defs.TowerKind.FIREWALL:
		var a := 0.10 + (0.08 * (0.5 + 0.5 * sin(t * 10.0)) if burning else 0.0)
		draw_circle(Vector2.ZERO, r, Color(col.r, col.g, col.b, a if active() else 0.04))
		draw_arc(Vector2.ZERO, r, 0, TAU, 64, Color(col.r * 1.5, col.g * 1.5, col.b, 0.55 if active() else 0.15), 2.0)
	if hovered and not flipped:
		draw_arc(Vector2.ZERO, r, 0, TAU, 64, Color(1, 1, 1, 0.6), 1.5)
	var mod := Color(1, 1, 1)
	if flipped:
		mod = Color(2.2, 0.25, 0.25)
	elif disabled_t > 0.0:
		mod = Color(0.35, 0.35, 0.4)
	if flash_t > 0.0:
		mod = Color(4, 4, 4)
	if base_tex:
		draw_texture_rect(base_tex, Rect2(-32, -32, 64, 64), false, mod if flipped or disabled_t > 0.0 else Color(1, 1, 1))
	else:
		draw_circle(Vector2.ZERO, 26, Color(0.12, 0.14, 0.2))
	var bob := sin(t * 3.0) * 1.5 if active() else 0.0
	if tex:
		draw_texture_rect(tex, Rect2(-28, -30 + bob, 56, 56), false, mod)
	else:
		draw_rect(Rect2(-16, -18 + bob, 32, 32), col * mod)
	# Level pips
	for i in level:
		draw_circle(Vector2(-10 + i * 10, 26), 3.0, Color(1.6, 1.6, 0.6) if not flipped else Color(1.6, 0.2, 0.2))
	if disabled_t > 0.0 and not flipped:
		draw_string(ThemeDB.fallback_font, Vector2(-22, -36), "EMP", HORIZONTAL_ALIGNMENT_CENTER, 44, 14, Color(0.6, 0.8, 1.6))
	if flipped:
		var w := 54.0
		draw_rect(Rect2(-w * 0.5, -46, w, 5), Color(0, 0, 0, 0.8))
		draw_rect(Rect2(-w * 0.5, -46, w * clampf(hp / max_hp, 0, 1), 5), Color(1.8, 0.2, 0.2))
		if trapped_t > 0.0:
			draw_rect(Rect2(-36, -36, 72, 72), Color(0.8, 0.5, 1.6), false, 3.0)
