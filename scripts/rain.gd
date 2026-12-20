class_name Rain
extends Node2D
## Cheap matrix-rain background of tiny monospace glyphs.

const COL_W := 20
const TRAIL := 14
const GLYPHS := "01{}[]<>=+*/;:$#@abcdef()!?&|"

var paused := false
var _heads := PackedFloat32Array()
var _speeds := PackedFloat32Array()
var _chars: Array[PackedInt32Array] = []
var _font: Font
var _swap_t := 0.0


func _ready() -> void:
	z_index = -2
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
	if paused:
		return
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
	for c in _heads.size():
		var x := float(c * COL_W + 4)
		for k in TRAIL:
			var y := _heads[c] - k * 16.0
			if y < 0 or y > 720:
				continue
			var a := (1.0 - float(k) / TRAIL) * 0.09
			var col := Color(0.3, 1.0, 0.5, a) if k > 0 else Color(0.7, 1.0, 0.8, 0.18)
			draw_char(_font, Vector2(x, y), GLYPHS[_chars[c][k]], 13, col)
