# Owner: B (presentation). Pooled particles, expanding rings and floating numbers.
# Driven by Events only (see hud.gd). Lives on its own CanvasLayer above the stage.
class_name FxParticles
extends Node2D

const MAX_P := 2000

var _pos := PackedVector2Array()
var _vel := PackedVector2Array()
var _life := PackedFloat32Array()
var _max := PackedFloat32Array()
var _size := PackedFloat32Array()
var _col := PackedColorArray()
var _n := 0
var _rings: Array[Dictionary] = []
var _texts: Array[Dictionary] = []
var _ptex: Texture2D
var _rtex: Texture2D
var _font: Font


func _ready() -> void:
	_pos.resize(MAX_P); _vel.resize(MAX_P); _life.resize(MAX_P)
	_max.resize(MAX_P); _size.resize(MAX_P); _col.resize(MAX_P)
	_ptex = FxAssets.tex("particle.png")
	_rtex = FxAssets.tex("ring.png")
	_font = ThemeDB.fallback_font


func burst(at: Vector2, color: Color, count: int, speed := 160.0, psize := 5.0, life := 0.6) -> void:
	for i in count:
		if _n >= MAX_P:
			return
		var a := randf() * TAU
		var s := speed * randf_range(0.25, 1.0)
		_pos[_n] = at
		_vel[_n] = Vector2(cos(a), sin(a)) * s
		var l := life * randf_range(0.6, 1.2)
		_life[_n] = l
		_max[_n] = l
		_size[_n] = psize * randf_range(0.6, 1.3)
		_col[_n] = color
		_n += 1


func ring(at: Vector2, color: Color, r_from: float, r_to: float, life := 0.5, width := 3.0) -> void:
	_rings.append({"pos": at, "col": color, "r0": r_from, "r1": r_to, "t": 0.0, "life": life, "w": width})


func text(at: Vector2, s: String, color: Color, fsize := 16) -> void:
	_texts.append({"pos": at + Vector2(randf_range(-8, 8), 0), "s": s, "col": color, "t": 0.0, "life": 0.8, "fs": fsize})


func clear_all() -> void:
	_n = 0
	_rings.clear()
	_texts.clear()
	queue_redraw()


func _process(delta: float) -> void:
	var i := 0
	while i < _n:
		_life[i] -= delta
		if _life[i] <= 0.0:
			_n -= 1
			_pos[i] = _pos[_n]; _vel[i] = _vel[_n]; _life[i] = _life[_n]
			_max[i] = _max[_n]; _size[i] = _size[_n]; _col[i] = _col[_n]
			continue
		_pos[i] += _vel[i] * delta
		_vel[i] *= 0.92
		i += 1
	for j in range(_rings.size() - 1, -1, -1):
		_rings[j].t += delta
		if _rings[j].t >= _rings[j].life:
			_rings.remove_at(j)
	for j in range(_texts.size() - 1, -1, -1):
		_texts[j].t += delta
		_texts[j].pos += Vector2(0, -40) * delta
		if _texts[j].t >= _texts[j].life:
			_texts.remove_at(j)
	queue_redraw()


func _draw() -> void:
	for i in _n:
		var k := _life[i] / _max[i]
		var c := _col[i]
		c.a *= k
		var s := _size[i] * (0.4 + 0.6 * k)
		if _ptex:
			draw_texture_rect(_ptex, Rect2(_pos[i] - Vector2(s, s), Vector2(s * 2, s * 2)), false, c)
		else:
			draw_circle(_pos[i], s * 0.6, c)
	for r in _rings:
		var k: float = r.t / r.life
		var rad: float = lerpf(r.r0, r.r1, 1.0 - pow(1.0 - k, 2.0))
		var c: Color = r.col
		c.a *= 1.0 - k
		draw_arc(r.pos, rad, 0, TAU, 72, c, r.w)
	for tx in _texts:
		var k: float = tx.t / tx.life
		var c: Color = tx.col
		c.a *= 1.0 - k * k
		draw_string_outline(_font, tx.pos, tx.s, HORIZONTAL_ALIGNMENT_LEFT, -1, tx.fs, 4, Color(0, 0, 0, c.a * 0.8))
		draw_string(_font, tx.pos, tx.s, HORIZONTAL_ALIGNMENT_LEFT, -1, tx.fs, c)
