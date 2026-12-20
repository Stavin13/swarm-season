# Owner: B (presentation). The visible game: pixel-tile board, towers, enemies,
# flipped-tower tracers and the placement ghost. It reads World's public state
# (read-only) and draws on a CanvasLayer above World's placeholder _draw().
class_name FxStage
extends Node2D

const DIRS: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
const BITS: Array[int] = [1, 2, 4, 8]
const PULSE_TIME := 0.4  # matches World's Rate Limiter pulse_t lifetime
const TOWER_DRAW := 78.0

var world: Node2D
var C := {}                      # World's script constants (CELL, COLS, ROWS, ORIGIN, TOWERS, ...)
var _tiles: Texture2D
var _base_tex: Texture2D
var _bullet_tex: Texture2D
var _horse_tex: Texture2D
var _horse_icon: Texture2D
var _tower_tex := {}
var _enemy_tex := {}
var _entry_cell := Vector2i.ZERO
var _exit_cell := Vector2i.ZERO
var _shot_prev := {}             # cell -> last seen flipped-tower shot_t
var _tracers: Array[Dictionary] = []
var _t := 0.0


func setup(w: Node2D) -> void:
	world = w
	_tiles = FxAssets.tex("tiles/tileset.png")
	_base_tex = FxAssets.tex("base_core.png")
	_bullet_tex = FxAssets.tex("bullet.png")
	_horse_tex = FxAssets.tex(FxAssets.HORSE_TEX)
	_horse_icon = FxAssets.tex(FxAssets.HORSE_ICON_TEX)
	for k in FxAssets.TOWERS:
		_tower_tex[k] = FxAssets.tex(FxAssets.TOWERS[k].tex)
	for k in FxAssets.ENEMIES:
		_enemy_tex[k] = FxAssets.tex(FxAssets.ENEMIES[k].tex)
	if w:
		C = w.get_script().get_script_constant_map()
		var wp: Array = C.get("WAYPOINTS", [])
		if wp.size() >= 2:
			_entry_cell = Vector2i(wp[0].x + 1, wp[0].y)
			_exit_cell = Vector2i(wp[-1].x - 1, wp[-1].y)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _process(delta: float) -> void:
	_t += delta
	for i in range(_tracers.size() - 1, -1, -1):
		var tr: Dictionary = _tracers[i]
		tr.t += delta
		if tr.t >= 0.45:
			_tracers.remove_at(i)
	queue_redraw()


# ---------- small helpers ----------

func _alive() -> bool:
	return world != null and is_instance_valid(world)

func _cell_px() -> float:
	return float(C.get("CELL", 88))

func _origin() -> Vector2:
	return C.get("ORIGIN", Vector2(112, 56))

func _cols() -> int:
	return int(C.get("COLS", 12))

func _rows() -> int:
	return int(C.get("ROWS", 7))

func _path_cells() -> Dictionary:
	return world.path_cells if _alive() else {}

func _tower_def(type: String) -> Dictionary:
	return (C.get("TOWERS", {}) as Dictionary).get(type, {})

func _tile(rect: Rect2, tx: int, ty: int, mod := Color.WHITE) -> void:
	if _tiles:
		draw_texture_rect_region(_tiles, rect, Rect2(tx * 16, ty * 16, 16, 16), mod)

func _cell_rect(c: Vector2i) -> Rect2:
	return Rect2(_origin() + Vector2(c) * _cell_px(), Vector2(_cell_px(), _cell_px()))

func _buildable(c: Vector2i) -> bool:
	if c.x < 0 or c.y < 0 or c.x >= _cols() or c.y >= _rows():
		return false
	var pc := _path_cells()
	if pc.has(c):
		return false
	for dx in [-1, 0, 1]:
		for dy in [-1, 0, 1]:
			if pc.has(c + Vector2i(dx, dy)):
				return true
	return false

func _lane_mask(c: Vector2i) -> int:
	var pc := _path_cells()
	var m := 0
	for i in 4:
		var n: Vector2i = c + DIRS[i]
		var linked := pc.has(n)
		if not linked and n.x < 0 and c == _entry_cell:
			linked = true
		elif not linked and n.x >= _cols() and c == _exit_cell:
			linked = true
		if linked:
			m |= BITS[i]
	return m

func _ground_tile(c: Vector2i) -> Vector2i:
	var h := absi((c.x * 73856093) ^ (c.y * 19349663) ^ 0x5bd1e995)
	var r := h % 100
	if r < 56:
		return Vector2i(h % 4, 0)
	if r < 64:
		return Vector2i(4 + (h / 7) % 2, 0)
	if r < 70:
		return Vector2i(7, 0)
	if r < 75:
		return Vector2i(6, 0)
	if r < 80:
		return Vector2i(5, 3)
	if r < 83:
		return Vector2i(3, 3)
	if r < 86:
		return Vector2i(4, 3)
	if r < 88:
		return Vector2i(7, 3)
	return Vector2i((h / 11) % 4, 0)

func _tex_size(tex: Texture2D, size: float, pos: Vector2, mod := Color.WHITE) -> void:
	if tex:
		draw_texture_rect(tex, Rect2(pos - Vector2(size, size) * 0.5, Vector2(size, size)), false, mod)


# ---------- draw ----------

func _draw() -> void:
	if not _alive() or world.path.is_empty():
		return
	var cell := _cell_px()
	var cols := _cols()
	var rows := _rows()
	var pc: Dictionary = world.path_cells

	# 1. Board: lane tiles auto-connect, buildable cells get pads, rest is ground.
	for y in rows:
		for x in cols:
			var c := Vector2i(x, y)
			var r := _cell_rect(c)
			if pc.has(c):
				var m := _lane_mask(c)
				_tile(r, m % 8, 1 + m / 8)
			elif _buildable(c):
				# Ground first, then a dim pad frame so the board stays calm until hovered.
				var gg := _ground_tile(c)
				_tile(r, gg.x, gg.y)
				_tile(r, 0, 3, Color(1.0, 1.0, 1.0, 0.42))
			else:
				var g := _ground_tile(c)
				_tile(r, g.x, g.y)

	# 2. Spawn portal (off-grid left) + base (off-grid right).
	var spawn_pos: Vector2 = world.path[0]
	var base_pos: Vector2 = world.path[world.path.size() - 1]
	_tile(Rect2(spawn_pos - Vector2(cell, cell) * 0.5, Vector2(cell, cell)), 1, 3)
	_tile(Rect2(base_pos - Vector2(cell, cell) * 0.5, Vector2(cell, cell)), 2, 3)
	var base_pulse := 0.5 + 0.5 * sin(_t * 3.0)
	if _base_tex:
		_tex_size(_base_tex, 98.0, base_pos, Color(1.0, 1.0 + 0.15 * base_pulse, 1.0 + 0.1 * base_pulse, 1.0))
	draw_arc(base_pos, 50.0 + 4.0 * base_pulse, 0, TAU, 48, Color(0.3, 1.0, 0.55, 0.25), 2.0)

	# 3. Board frame.
	var board := Rect2(_origin() - Vector2(2, 2), Vector2(cols * cell + 4, rows * cell + 4))
	draw_rect(board, Color(0.2, 0.75, 1.0, 0.35), false, 2.0)

	# 4. Towers.
	var towers: Dictionary = world.towers
	for c: Vector2i in towers:
		_draw_tower(towers[c])

	# 5. Flipped-tower tracers.
	for tr in _tracers:
		var k: float = tr.t / 0.45
		var from: Vector2 = tr.from
		var tip := from.lerp(base_pos, k)
		draw_line(from, tip, Color(2.0, 0.3, 0.3, 0.6), 3.0)
		_tex_size(_bullet_tex, 18.0, tip, Color(2.2, 0.6, 0.6))

	# 6. Enemies.
	var enemies: Array = world.enemies
	for e in enemies:
		_draw_enemy(e)

	# 6a. Honeypot tethers: show which enemies are being reeled in.
	if not enemies.is_empty() and not towers.is_empty():
		var honeys: Array = []
		for tc: Vector2i in towers:
			if towers[tc].type == "honeypot" and not towers[tc].flipped:
				honeys.append(towers[tc])
		if not honeys.is_empty():
			for e in enemies:
				if not e.alive or float(e.lure_t) <= 0.0 or float(e.trap_t) > 0.0:
					continue
				var ep: Vector2 = e.pos
				var best: Dictionary = honeys[0]
				for hp in honeys:
					if ep.distance_squared_to(hp.pos) < ep.distance_squared_to(best.pos):
						best = hp
				draw_dashed_line(ep, best.pos, Color(1.0, 0.5, 0.8, 0.28 + 0.14 * sin(_t * 9.0 + ep.x * 0.05)), 2.0, 9.0)

	# 6b. Dario's horses in flight + Jensin's stolen GPU chips flying from the base.
	for h in world.horses:
		_draw_horse(h, base_pos)
	for h in world.steals:
		_draw_steal(h, base_pos)

	# 7. Ghost / hover feedback.
	_draw_hover(cell)


func _draw_tower(t: Dictionary) -> void:
	var type: String = t.type
	var pos: Vector2 = t.pos
	var level: int = t.level
	var cell := _cell_px()
	var td := _tower_def(type)
	var col: Color = td.get("color", Color.WHITE)
	var flipped: bool = t.flipped
	var disabled: bool = t.off_t > 0.0 and not flipped
	var d := float(level - 1)

	if flipped:
		var flip_r: float = float(C.get("FLIP_RADIUS", 1.6 * cell))
		var pulse := 0.5 + 0.5 * sin(_t * 6.0)
		draw_circle(pos, flip_r, Color(1.0, 0.12, 0.15, 0.07 + 0.04 * pulse))
		draw_arc(pos, flip_r, 0, TAU, 64, Color(1.0, 0.15, 0.2, 0.55 + 0.25 * pulse), 2.5)
		_tex_size(_tower_tex.get(type), TOWER_DRAW, pos, Color(2.4, 0.42, 0.42))
		draw_arc(pos, TOWER_DRAW * 0.5, 0, TAU, 40, Color(1.0, 0.2, 0.2, 0.7), 2.0)
		# containment HP bar
		var max_hp: float = float(C.get("FLIP_HP", 80.0))
		var frac := clampf(float(t.hp) / max_hp, 0.0, 1.0)
		var bw := 64.0
		draw_rect(Rect2(pos + Vector2(-bw * 0.5, -TOWER_DRAW * 0.5 - 14), Vector2(bw, 7)), Color(0.08, 0.0, 0.0, 0.9))
		draw_rect(Rect2(pos + Vector2(-bw * 0.5 + 1, -TOWER_DRAW * 0.5 - 13), Vector2((bw - 2) * frac, 5)), Color(1.0, 0.25, 0.25))
		draw_string(ThemeDB.fallback_font, pos + Vector2(-22, -TOWER_DRAW * 0.5 - 20), "ROGUE", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1.0, 0.4, 0.4))
		_shot_tracker(t)
		return

	_shot_prev.erase(t.cell)
	if type != "ratelimiter":
		# Zone radius (Firewall burn / Sandbox trap).
		var radius: float = float(td.get("radius", 0.0)) * cell * (1.0 + 0.15 * d)
		if radius > 0.0:
			draw_circle(pos, radius, Color(col.r, col.g, col.b, 0.07 if not disabled else 0.02))
			draw_arc(pos, radius, 0, TAU, 56, Color(col.r, col.g, col.b, 0.38 if not disabled else 0.12), 2.0)

	var mod := Color(0.42, 0.45, 0.52) if disabled else Color.WHITE
	_tex_size(_tower_tex.get(type), TOWER_DRAW, pos, mod)
	if disabled:
		# EMP'd: grayed-out badge + arcs.
		draw_arc(pos, TOWER_DRAW * 0.5, 0, TAU, 36, Color(0.55, 0.65, 0.95, 0.55), 2.0)
		draw_string(ThemeDB.fallback_font, pos + Vector2(-17, 5), "EMP", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.65, 0.75, 1.0))

	# Level pips.
	for i in level:
		var px := pos.x - 14.0 + i * 11.0
		draw_rect(Rect2(px, pos.y + TOWER_DRAW * 0.5 - 6.0, 8, 4), col.lerp(Color.WHITE, 0.4))

	if type == "ratelimiter" and not disabled:
		var cd_max: float = maxf(0.1, float(td.get("cd", 6.0)) - d)
		var frac := clampf(1.0 - float(t.cd) / cd_max, 0.0, 1.0)
		draw_arc(pos, TOWER_DRAW * 0.5 + 2.0, -PI * 0.5, -PI * 0.5 + TAU * frac, 40, Color(col.r, col.g, col.b, 0.75), 2.5)
		if t.pulse_t > 0.0:
			var k: float = 1.0 - float(t.pulse_t) / PULSE_TIME
			var rad := 30.0 + 900.0 * (1.0 - pow(1.0 - k, 2.0))
			var a: float = clampf(float(t.pulse_t) / PULSE_TIME, 0.0, 1.0)
			draw_arc(pos, rad, 0, TAU, 72, Color(0.4, 1.8, 2.2, a * 0.8), 4.0)
			draw_circle(pos, rad, Color(0.3, 1.0, 1.4, a * 0.05))
	if type == "sandbox":
		var tgt = t.target
		if tgt != null and tgt.alive and t.trap_t > 0.0:
			draw_line(pos, tgt.pos, Color(col.r, col.g, col.b, 0.55), 2.0)
	if type == "honeypot" and not disabled:
		var zone: float = float(td.get("radius", 1.9)) * cell * (1.0 + 0.15 * d)
		var sonar := 0.5 + 0.5 * sin(_t * 4.0)
		draw_arc(pos, zone * (0.5 + 0.12 * sonar), 0, TAU, 48, Color(col.r, col.g, col.b, 0.22 + 0.14 * sonar), 2.0)
		var hcd_max: float = maxf(0.1, float(td.get("cd", 9.0)) - 0.8 * d)
		var hfrac: float = clampf(1.0 - float(t.cd) / hcd_max, 0.0, 1.0)
		draw_arc(pos, TOWER_DRAW * 0.5 + 2.0, -PI * 0.5, -PI * 0.5 + TAU * hfrac, 40, Color(col.r, col.g, col.b, 0.8), 2.5)
		if t.pulse_t > 0.0:
			# SPRUNG: shockwave out to the zone edge + flash fill.
			var k: float = 1.0 - clampf(float(t.pulse_t) / 0.5, 0.0, 1.0)
			var rad: float = 18.0 + (zone - 18.0) * (1.0 - pow(1.0 - k, 2.0))
			draw_circle(pos, zone, Color(1.0, 0.45, 0.75, 0.20 * (1.0 - k)))
			draw_arc(pos, maxf(rad, 18.0), 0, TAU, 64, Color(1.5, 0.6, 1.1, 1.0 - k), 5.0)


func _shot_tracker(t: Dictionary) -> void:
	# World fires a flipped tower's shot by resetting shot_t to FLIP_SHOT_CD; catch that
	# rising edge and draw a tracer toward the base.
	var key: Vector2i = t.cell
	var prev = _shot_prev.get(key, null)
	if prev != null and float(t.shot_t) > float(prev) + 0.01:
		_tracers.append({"from": t.pos, "t": 0.0})
	_shot_prev[key] = float(t.shot_t)


func _draw_enemy(e: Dictionary) -> void:
	if not e.alive:
		return
	var type: String = e.type
	var vis: Dictionary = FxAssets.ENEMIES.get(type, FxAssets.ENEMIES["bug"])
	var size: float = float(vis.size)
	var p: Vector2 = e.pos
	var path: PackedVector2Array = world.path
	var seg: int = e.seg
	if type == "regression" and seg < path.size():
		var dir: Vector2 = (path[seg] - p).normalized()
		if dir.length_squared() > 0.001:
			p += Vector2(-dir.y, dir.x) * sin(float(e.t) * 8.0) * 14.0
	elif type == "dario":
		p.y += sin(float(e.t) * 7.0) * 2.5  # jaunty walk
	elif type == "jensin":
		p.y += sin(float(e.t) * 4.0) * 3.0  # menacing hover-walk

	var mod := Color.WHITE
	if e.slow_t > 0.0:
		mod = Color(0.55, 1.25, 1.65)
	elif e.held:
		mod = Color(1.25, 1.05, 0.85)
	if float(e.lure_t) > 0.0 and float(e.trap_t) <= 0.0:
		mod = mod.lerp(Color(1.5, 0.9, 1.35), 0.5)
	var tex: Texture2D = _enemy_tex.get(type)
	# Soft colored glow under the sprite.
	var col: Color = vis.color
	draw_circle(p, size * 0.34, Color(col.r, col.g, col.b, 0.10))
	var sw: float = float(vis.get("w", size))
	var sh: float = float(vis.get("h", size))
	if tex:
		draw_texture_rect(tex, Rect2(p - Vector2(sw, sh) * 0.5, Vector2(sw, sh)), false, mod)

	if e.trap_t > 0.0:
		# Sandbox cage.
		var half := size * 0.5 + 4.0
		draw_rect(Rect2(p - Vector2(half, half), Vector2(half, half) * 2.0), Color(1.5, 0.8, 2.4, 0.95), false, 2.5)
		draw_rect(Rect2(p - Vector2(half + 3, half + 3), Vector2(half + 3, half + 3) * 2.0), Color(0.7, 0.4, 1.0, 0.35), false, 1.5)

	if type == "vampire":
		# EMP charge-up warning in the last second.
		var emp_t: float = e.emp_t
		if emp_t < 1.0:
			draw_arc(p, size * 0.62, 0, TAU, 32, Color(0.6, 0.8, 2.0, 0.25 + 0.3 * (1.0 - emp_t)), 2.0)
	elif type == "boss":
		var brood_t: float = e.brood_t
		if brood_t < 1.0:
			draw_arc(p, size * 0.55, 0, TAU, 40, Color(1.0, 0.4, 1.6, 0.3 + 0.3 * (1.0 - brood_t)), 3.0)
	elif type == "dario":
		# Wind-up: a little horse hovers over his head just before he throws it.
		var horse_t: float = e.horse_t
		if horse_t < 0.95 and e.trap_t <= 0.0 and float(e.lure_t) <= 0.0:
			var k: float = 1.0 - clampf(horse_t / 0.95, 0.0, 1.0)
			draw_arc(p, size * 0.58, 0, TAU, 36, Color(1.0, 0.65, 0.3, 0.25 + 0.5 * k), 2.5)
			if _horse_icon:
				draw_texture_rect(_horse_icon, Rect2(p + Vector2(-22.0, -size * 0.5 - 14.0 - 28.0 + 4.0 * k), Vector2(44, 28)), false, Color(1, 1, 1, 0.55 + 0.45 * k))
	elif type == "jensin":
		# Wind-up: a GPU chip lifts off the base toward her; flash the chip in her hand.
		var steal_t: float = e.steal_t
		if steal_t < 0.9 and e.trap_t <= 0.0:
			var k: float = 1.0 - clampf(steal_t / 0.9, 0.0, 1.0)
			draw_arc(p, size * 0.52, 0, TAU, 40, Color(1.6, 1.05, 0.35, 0.25 + 0.55 * k), 3.0)
			_draw_gpu_chip(p + Vector2(size * 0.36, -size * 0.30 - 4.0 * k), 10.0, 0.6 + 0.4 * k)

	var bar_w := clampf(size * 0.8, 26.0, 96.0)
	if float(e.hp) < float(e.max) or type == "jensin":
		var frac := clampf(float(e.hp) / float(e.max), 0.0, 1.0)
		var top := p + Vector2(-bar_w * 0.5, -size * 0.5 - 10.0)
		draw_rect(Rect2(top, Vector2(bar_w, 5)), Color(0.03, 0.04, 0.06, 0.9))
		var hp_col := Color(0.35, 1.0, 0.5).lerp(Color(1.0, 0.25, 0.3), 1.0 - frac)
		draw_rect(Rect2(top + Vector2(1, 1), Vector2((bar_w - 2) * frac, 3)), hp_col)
	if type == "jensin":
		# Trophy counter: how many GPUs she has already lifted from the base.
		_draw_gpu_chip(p + Vector2(-bar_w * 0.5 + 8.0, -size * 0.5 - 26.0), 8.0, 1.0)
		draw_string(ThemeDB.fallback_font, p + Vector2(-bar_w * 0.5 + 21.0, -size * 0.5 - 21.0), "GPU x%d" % int(e.stolen), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1.6, 1.15, 0.5))


func _draw_gpu_chip(pos: Vector2, half: float, alpha: float = 1.0) -> void:
	# A little glowing GPU: dark die, gold package, three traces, green core.
	var gold := Color(1.5, 1.05, 0.35, alpha)
	draw_rect(Rect2(pos - Vector2(half, half), Vector2(half, half) * 2.0), Color(0.10, 0.08, 0.03, 0.92 * alpha))
	draw_rect(Rect2(pos - Vector2(half, half), Vector2(half, half) * 2.0), gold, false, 2.0)
	for i in 3:
		var off := (i - 1) * half * 0.42
		draw_line(pos + Vector2(-half * 0.55, off), pos + Vector2(half * 0.55, off), Color(1.4, 0.85, 0.25, 0.8 * alpha), 1.5)
	draw_circle(pos, half * 0.26, Color(0.4, 1.0, 0.6, alpha))


func _draw_steal(h: Dictionary, base_pos: Vector2) -> void:
	var e = h.target
	if e == null or not e.alive:
		return
	var k: float = clampf(float(h.t) / float(h.dur), 0.0, 1.0)
	var tpos: Vector2 = e.pos
	var pos := base_pos.lerp(tpos, k) + Vector2(0.0, -sin(k * PI) * 46.0)
	draw_line(pos, pos.lerp(base_pos, 0.3), Color(1.4, 1.0, 0.4, 0.55), 2.5)
	_draw_gpu_chip(pos, 11.0, 1.0)
	draw_arc(pos, 18.0 + 4.0 * sin(_t * 14.0), 0, TAU, 24, Color(1.5, 1.0, 0.4, 0.45), 2.0)
	draw_arc(base_pos, 44.0 + 8.0 * sin(_t * 10.0), 0, TAU, 28, Color(1.5, 1.0, 0.4, 0.3 + 0.3 * k), 2.5)


func _draw_horse(h: Dictionary, base_pos: Vector2) -> void:
	var k: float = clampf(float(h.t) / float(h.dur), 0.0, 1.0)
	var from: Vector2 = h.from
	var ground := from.lerp(base_pos, k)
	var arc := sin(k * PI) * 150.0
	var pos := ground + Vector2(0.0, -arc)
	# Landing telegraph on the base.
	draw_arc(base_pos, 38.0 + 18.0 * (1.0 - k), 0, TAU, 32, Color(1.0, 0.45, 0.2, 0.25 + 0.45 * k), 3.0)
	var size := FxAssets.HORSE_SIZE
	var ang := k * TAU * 1.4 * float(h.spin)
	if _horse_tex:
		draw_set_transform(Vector2(pos.x, pos.y), ang, Vector2.ONE)
		draw_texture_rect(_horse_tex, Rect2(-size.x * 0.5, -size.y * 0.5, size.x, size.y), false)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		draw_circle(pos, 22.0, Color(0.8, 0.5, 0.3))
	# Launch puff from Dario's hands.
	if k < 0.22:
		var a: float = 1.0 - k / 0.22
		draw_arc(from, 14.0 + k * 170.0, 0, TAU, 28, Color(1.0, 0.7, 0.35, a * 0.7), 2.5)


func _draw_hover(cell: float) -> void:
	if world.over:
		return
	var mouse: Vector2 = get_viewport().get_mouse_position()
	var c: Vector2i = world.to_cell(mouse)
	if not world.in_grid(c):
		return
	var center: Vector2 = world.cell_center(c)
	var defs: Dictionary = C.get("TOWERS", {})
	var towers: Dictionary = world.towers
	if towers.has(c):
		var t: Dictionary = towers[c]
		var col: Color = _tower_def(t.type).get("color", Color.WHITE)
		if not t.flipped and t.type != "ratelimiter":
			var radius: float = float(_tower_def(t.type).get("radius", 0.0)) * cell * (1.0 + 0.15 * (t.level - 1))
			draw_arc(center, radius, 0, TAU, 56, Color(col.r, col.g, col.b, 0.75), 2.5)
		_draw_corners(center, cell * 0.5 - 3.0, Color.WHITE, 2.5)
		return
	if not world.can_place(c) or world.over:
		return
	var sel: String = world.selected
	if not defs.has(sel):
		return
	var d: Dictionary = defs[sel]
	var col: Color = d.get("color", Color.WHITE)
	var ok: bool = world.commits >= int(d.get("cost", 0))
	var cc := col if ok else Color(1.0, 0.25, 0.3)
	var r1: float = float(d.get("radius", 0.0)) * cell
	if r1 > 0.0:
		draw_circle(center, r1, Color(cc.r, cc.g, cc.b, 0.13))
		draw_arc(center, r1, 0, TAU, 64, Color(cc.r, cc.g, cc.b, 0.8), 2.5)
	_draw_corners(center, cell * 0.5 - 3.0, Color(cc.r, cc.g, cc.b, 0.95), 3.0)
	_tex_size(_tower_tex.get(sel), TOWER_DRAW, center, Color(1, 1, 1, 0.55))
	if not ok:
		draw_line(center + Vector2(-cell * 0.25, -cell * 0.25), center + Vector2(cell * 0.25, cell * 0.25), Color(1.0, 0.3, 0.3, 0.7), 3.0)
		draw_line(center + Vector2(cell * 0.25, -cell * 0.25), center + Vector2(-cell * 0.25, cell * 0.25), Color(1.0, 0.3, 0.3, 0.7), 3.0)


func _draw_corners(center: Vector2, half: float, col: Color, w: float) -> void:
	var len := 12.0
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			var corner := center + Vector2(sx * half, sy * half)
			draw_line(corner, corner + Vector2(-sx * len, 0), col, w)
			draw_line(corner, corner + Vector2(0, -sy * len), col, w)
