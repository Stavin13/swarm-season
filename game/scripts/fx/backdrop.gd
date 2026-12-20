# Owner: B (presentation). Backdrop: dark gradient + scrolling matrix-rain glyphs.
# Drawn on its own CanvasLayer behind everything; the stage covers the board area,
# so the rain reads as a frame around the playfield.
class_name FxBackdrop
extends Node2D

const COL_W := 20
const TRAIL := 12
const GLYPHS := "01{}[]<>=+*/;:$#@abcdef()!?&|"

var _heads := PackedFloat32Array()
var _speeds := PackedFloat32Array()
var _chars: Array[PackedInt32Array] = []
var _font: Font
var _swap_t := 0.0


func _ready() -> void:
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["JetBrains Mono", "Cascadia Mono", "Consolas", "monospace"])
	_font = f
	var cols := 1280 / COL_W
	_heads.resize(cols)
	_speeds.resize(cols)
	for c in cols:
		_heads[c] = randf() * 900.0
		_speeds[c] = randf_range(40.0, 140.0)
		var arr := PackedInt32Array()
		arr.resize(TRAIL)
		for k in TRAIL:
			arr[k] = randi() % GLYPHS.length()
		_chars.append(arr)


func _process(delta: float) -> void:
	_swap_t += delta
	for c in _heads.size():
		_heads[c] += _speeds[c] * delta
		if _heads[c] - TRAIL * 16 > 720:
			_heads[c] = randf_range(-200.0, 0.0)
			_speeds[c] = randf_range(40.0, 140.0)
	if _swap_t > 0.08:
		_swap_t = 0.0
		var c := randi() % _chars.size()
		_chars[c][randi() % TRAIL] = randi() % GLYPHS.length()
	queue_redraw()


func _draw() -> void:
	# Vertical gradient bands (cheap, no shader).
	for i in 12:
		var k := float(i) / 11.0
		var col := Color(0.025, 0.035, 0.075).lerp(Color(0.01, 0.014, 0.032), k)
		draw_rect(Rect2(0, i * 60, 1280, 61), col)
	# Faint central bloom behind the board.
	var center := Vector2(640, 360)
	for i in 5:
		draw_circle(center, 620 - i * 110, Color(0.06, 0.12, 0.22, 0.035))
	for c in _heads.size():
		var x := float(c * COL_W + 4)
		for k in TRAIL:
			var y := _heads[c] - k * 16.0
			if y < 0 or y > 720:
				continue
			var a := (1.0 - float(k) / TRAIL) * 0.16
			var col := Color(0.3, 1.0, 0.5, a) if k > 0 else Color(0.7, 1.0, 0.8, 0.32)
			draw_char(_font, Vector2(x, y), GLYPHS[_chars[c][k]], 13, col)
