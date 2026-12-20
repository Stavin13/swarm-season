# Owner: A (gameplay). Grid, path, towers, enemies, economy, waves, the twist.
# Placeholder visuals only (_draw shapes). Polish is B's job via Events.
# Type strings sent through Events:
#   towers:  "firewall" | "ratelimiter" | "sandbox"
#   enemies: "bug" | "regression" | "vampire" | "boss" | "swarmlet"
# Dev keys: Space start wave, P pause, 1/2/3 select tower, N authorize, R restart (after game over).
extends Node2D

const CELL := 88
const COLS := 12
const ROWS := 7
const ORIGIN := Vector2(112, 56)  # 1056x616 grid centered; top/bottom 56px left for B's HUD
# S-curve in cell coords. Enemies enter off-grid left; the base is the last point (off-grid right).
const WAYPOINTS := [Vector2i(-1, 1), Vector2i(9, 1), Vector2i(9, 3), Vector2i(2, 3), Vector2i(2, 5), Vector2i(12, 5)]

# EXTREME DIFFICULTY tuning lives in this block and the two multipliers below.
const ENEMY_HP_MULT := 2.0      # every enemy spawns with double HP
const ENEMY_SPEED_MULT := 1.2   # ... and walks 20% faster

const TOWERS := {
	"firewall":    {name = "Firewall",     cost = 50,  radius = 1.4, dps = 12.0, cap = 3, color = Color(1, 0.55, 0.1)},
	"ratelimiter": {name = "Rate Limiter", cost = 90,  radius = 0.0, cd = 7.0, color = Color(0.3, 0.8, 1)},
	"sandbox":     {name = "Sandbox",      cost = 130, radius = 1.8, dps = 16.0, trap = 3.5, color = Color(0.7, 0.4, 1)},
	# Honeypot: lures enemies back down the lane while they are in its zone, then springs for AoE + a commit bounty.
	"honeypot":    {name = "Honeypot",     cost = 100, radius = 1.8, cd = 10.0, pull = 52.0, dmg = 60.0, bounty = 5, color = Color(1, 0.45, 0.75)},
}
const ENEMIES := {
	"bug":        {hp = 20.0,   speed = 64.0,  reward = 3,   dmg = 2,  r = 9.0,  color = Color(0.5, 1, 0.3)},
	"regression": {hp = 45.0,   speed = 125.0, reward = 6,   dmg = 3,  r = 11.0, color = Color(1, 0.9, 0.2)},
	"vampire":    {hp = 160.0,  speed = 45.0,  reward = 15,  dmg = 5,  r = 15.0, color = Color(0.8, 0.2, 0.9)},
	"boss":       {hp = 2600.0, speed = 24.0,  reward = 120, dmg = 15, r = 30.0, color = Color(1, 0.2, 0.3)},
	"swarmlet":   {hp = 10.0,   speed = 80.0,  reward = 1,   dmg = 2,  r = 6.0,  color = Color(0.7, 1, 0.5)},
	"dario":      {hp = 320.0,  speed = 40.0,  reward = 25,  dmg = 8,  r = 18.0, color = Color(0.95, 0.82, 0.7)},  # throws horses at the base
	"jensin":     {hp = 1500.0, speed = 30.0,  reward = 80,  dmg = 25, r = 26.0, color = Color(1.0, 0.72, 0.45)},  # GPU thief boss: steals GPUs (your HP)
}
# groups spawn in parallel: [type, count, seconds between spawns]
const WAVES := [
	{title = "WAVE 1 — BUG SWARM", groups = [["bug", 12, 0.7]]},
	{title = "WAVE 2 — THE SWARM GROWS", groups = [["bug", 18, 0.45], ["regression", 6, 1.1]]},
	{title = "WAVE 3 — REGRESSIONS INCOMING", groups = [["regression", 16, 0.65], ["bug", 14, 0.45]]},
	{title = "WAVE 4 — DEPENDENCY VAMPIRES & DARIO", groups = [["bug", 18, 0.35], ["regression", 10, 0.7], ["vampire", 4, 2.6], ["dario", 2, 6.0]]},
	{title = "WAVE 5 — THE GPU THIEF", groups = [["vampire", 6, 2.2], ["regression", 16, 0.55], ["bug", 24, 0.3], ["dario", 3, 5.0], ["jensin", 1, 0.0]]},
	{title = "WAVE 6 — THE CVE", groups = [["boss", 1, 0.0], ["jensin", 1, 6.0], ["dario", 3, 6.0], ["bug", 30, 0.45], ["regression", 12, 0.8]]},
]

const START_COMMITS := 120
const WAVE_BONUS := 15          # + 8 per wave number
const WAVE_BONUS_STEP := 8
const AUTHORIZE_COST := 150
const TOKEN_CAP := 3
const BOSS_NUKE_FRACTION := 0.25
const SLOW_MULT := 0.4
const SLOW_TIME := 2.0
const EMP_CD := 4.5
const EMP_TIME := 2.5
const EMP_RADIUS := 2.2 * CELL
const BROOD_CD := 3.5           # boss spawns 3 swarmlets this often
const TWIST_WAVE := 4
const PENDING_TIME := 10.0
const FLIP_HP := 110.0
const FLIP_RADIUS := 1.8 * CELL
const FLIP_SHOT_CD := 1.2
const FLIP_SHOT_DMG := 2
const FLIP_HEAL := 8.0          # hp/s for enemies in a flipped tower's zone
const HIT_EVENT_EVERY := 0.25   # batch DoT into enemy_hit events
const HORSE_CD := 4.0           # Dario throws a horse this often
const HORSE_FIRST := 1.8        # first throw after spawning
const HORSE_TIME := 1.15        # seconds the horse spends in the air
const HORSE_DMG := 7            # base damage when a horse lands
const HONEYPOT_LINGER := 0.9      # seconds the lure keeps dragging after an enemy leaves the zone
const GPU_STEAL_CD := 4.0         # Jensin sends a GPU chip this often
const GPU_STEAL_FIRST := 2.0      # first theft after spawning
const GPU_STEAL_DMG := 4          # GPUs (base HP) lost per landed chip
const GPU_STEAL_HEAL := 35.0      # HP Jensin repairs per stolen GPU chip
const GPU_STEAL_TIME := 0.75      # seconds the chip spends flying from the base to Jensin
const HONEYPOT_CD_STEP := 0.8     # each honeypot level cuts its spring cooldown
const HONEYPOT_MIN_CD := 2.5

var path := PackedVector2Array()
var path_cells := {}            # Vector2i -> true
var towers := {}                # Vector2i -> tower dict
var enemies := []               # enemy dicts
var horses := []                # Dario's thrown horses in flight: {from, t, dur, dmg, spin}
var steals := []                # Jensin's GPU chips in flight: {target, t, dur, dmg}
var spawn_queue := []           # [time, type], sorted
var wave := 0                   # number of waves started
var wave_t := 0.0
var in_wave := false
var base_hp := 100
var commits := START_COMMITS
var commits_earned := 0
var towers_built := 0
var tokens := 2
var selected := "firewall"
var twist_wave := TWIST_WAVE
var twist_done := false
var pending_t := 0.0            # > 0 while "INJECTION PENDING"
var contained := false
var over := false
var hit_t := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # so P can unpause; update checks paused itself
	for w in WAYPOINTS:
		path.append(cell_center(w))
	for i in WAYPOINTS.size() - 1:
		var a: Vector2i = WAYPOINTS[i]
		var b: Vector2i = WAYPOINTS[i + 1]
		var step := Vector2i(signi(b.x - a.x), signi(b.y - a.y))
		var c := a
		while true:
			if in_grid(c):
				path_cells[c] = true
			if c == b:
				break
			c += step
	Events.tower_selected.connect(_on_tower_selected)
	Events.authorize_pressed.connect(authorize)
	Events.restart_pressed.connect(restart)
	_announce.call_deferred()  # after B's HUD has connected


func _announce() -> void:
	Events.commits_changed.emit(commits)
	Events.tokens_changed.emit(tokens)


func _on_tower_selected(type: String) -> void:
	if TOWERS.has(type):
		selected = type


# ---------- input ----------

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_SPACE: start_wave()
			KEY_P: if not over: get_tree().paused = not get_tree().paused
			KEY_1: selected = "firewall"
			KEY_2: selected = "ratelimiter"
			KEY_3: selected = "sandbox"
			KEY_4: selected = "honeypot"
			KEY_N: authorize()
			KEY_R: if over: restart()
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		if not get_tree().paused and not over:
			click(to_cell(get_global_mouse_position()))


func click(c: Vector2i) -> void:
	if towers.has(c):
		var t: Dictionary = towers[c]
		if not t.flipped and t.level < 3 and spend(upgrade_cost(t)):
			t.level += 1
		return
	if not can_place(c) or not spend(TOWERS[selected].cost):
		return
	var t := {type = selected, cell = c, pos = cell_center(c), level = 1, off_t = 0.0,
		flipped = false, hp = FLIP_HP, cd = 0.0, target = null, trap_t = 0.0, shot_t = 0.0, pulse_t = 0.0}
	towers[c] = t
	towers_built += 1
	Events.tower_placed.emit(selected, t.pos)
	if pending_t > 0 and selected != "honeypot":
		flip(t)  # "the next tower you place is compromised"


func restart() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()


# ---------- economy ----------

func spend(n: int) -> bool:
	if commits < n:
		return false
	commits -= n
	Events.commits_changed.emit(commits)
	return true


func earn(n: int) -> void:
	commits += n
	commits_earned += n
	Events.commits_changed.emit(commits)


func upgrade_cost(t: Dictionary) -> int:
	return int(TOWERS[t.type].cost * 0.6 * t.level)


func authorize() -> void:
	if over or tokens < 1 or not spend(AUTHORIZE_COST):
		return
	tokens -= 1
	Events.tokens_changed.emit(tokens)
	for e in enemies:
		if e.type == "boss" or e.type == "jensin":
			damage(e, e.max * BOSS_NUKE_FRACTION)
		else:
			damage(e, e.hp)
	for t in towers.values():
		if t.flipped:
			hurt_tower(t, t.hp)
	horses.clear()  # AUTHORIZE swats the horses out of the air too
	steals.clear()  # ... and returns any GPU chips mid-flight to the base
	Events.nuke_fired.emit()


# ---------- waves + the twist ----------

func start_wave() -> void:
	if in_wave or over or wave >= WAVES.size():
		return
	var w: Dictionary = WAVES[wave]
	wave += 1
	in_wave = true
	wave_t = 0.0
	spawn_queue.clear()
	for g in w.groups:
		for i in g[1]:
			spawn_queue.append([i * g[2], g[0]])
	spawn_queue.sort_custom(func(a, b): return a[0] < b[0])
	Events.wave_started.emit(wave, w.title)
	if wave == twist_wave and not twist_done:
		inject()


func inject() -> void:
	# Flip pool is Firewall / Rate Limiter / Sandbox only (Decisions v1.1); Honeypots are bait, not trusted crew.
	var pool := towers.values().filter(func(t): return not t.flipped and t.type != "honeypot")
	if pool.is_empty():
		pending_t = PENDING_TIME
		Events.injection_pending.emit()
	else:
		flip(pool.pick_random())


func flip(t: Dictionary) -> void:
	t.flipped = true
	t.hp = FLIP_HP
	t.shot_t = FLIP_SHOT_CD
	twist_done = true
	pending_t = 0.0
	Events.tower_flipped.emit(t.pos)


func end(won: bool) -> void:
	if over:
		return
	over = true
	Events.game_over.emit(won, commits_earned, towers_built, contained)


# ---------- simulation ----------

func _physics_process(dt: float) -> void:
	if get_tree().paused or over:
		return
	step(dt)


func step(dt: float) -> void:
	if pending_t > 0:
		pending_t -= dt
		if pending_t <= 0:
			pending_t = 0.0
			if twist_wave == TWIST_WAVE:
				twist_wave += 1  # nobody built in time: silently move to the next wave
			else:
				twist_done = true
	wave_t += dt
	while not spawn_queue.is_empty() and spawn_queue[0][0] <= wave_t:
		spawn(spawn_queue.pop_front()[1])
	update_towers(dt)
	update_enemies(dt)
	update_horses(dt)
	update_steals(dt)
	sweep(dt)
	if in_wave and spawn_queue.is_empty() and enemies.is_empty() and not over:
		in_wave = false
		earn(WAVE_BONUS + WAVE_BONUS_STEP * wave)
		tokens = mini(tokens + 1, TOKEN_CAP)
		Events.tokens_changed.emit(tokens)
		Events.wave_cleared.emit(wave)
		if wave == WAVES.size():
			end(true)
	queue_redraw()


func spawn(type: String, parent = null) -> void:
	var d: Dictionary = ENEMIES[type]
	enemies.append({type = type, pos = parent.pos if parent else path[0], seg = parent.seg if parent else 1,
		hp = d.hp * ENEMY_HP_MULT, max = d.hp * ENEMY_HP_MULT, slow_t = 0.0, trap_t = 0.0, emp_t = EMP_CD, brood_t = BROOD_CD,
		horse_t = HORSE_FIRST + randf() * 1.0, lure = 0.0, lure_t = 0.0,
		steal_t = GPU_STEAL_FIRST + randf() * 1.0, stolen = 0,
		t = randf() * TAU, acc = 0.0, held = false, alive = true})


func update_towers(dt: float) -> void:
	for e in enemies:
		e.held = false
		e.lure_t = maxf(e.lure_t - dt, 0.0)
	for t in towers.values():
		t.off_t = maxf(t.off_t - dt, 0.0)
		t.pulse_t = maxf(t.pulse_t - dt, 0.0)
		if t.flipped:
			t.shot_t -= dt
			if t.shot_t <= 0:
				t.shot_t = FLIP_SHOT_CD
				hurt_base(FLIP_SHOT_DMG)
			continue
		if t.off_t > 0:
			continue  # EMP'd
		var d: Dictionary = TOWERS[t.type]
		var power: float = 1.0 + 0.3 * (t.level - 1)
		var r := radius_px(t)
		match t.type:
			"firewall":
				var held := 0
				for e in enemies:
					if e.alive and e.pos.distance_to(t.pos) <= r:
						damage(e, d.dps * power * dt)
						if held < d.cap + t.level - 1 and e.type != "boss" and e.type != "jensin":
							e.held = true  # capacity-limited so one firewall can't hold a whole wave
							held += 1
				var f = flipped_near(t.pos, r)
				if f:
					hurt_tower(f, d.dps * power * dt)
			"ratelimiter":
				t.cd -= dt
				if t.cd <= 0:
					t.cd = d.cd - (t.level - 1)
					t.pulse_t = 0.4
					for e in enemies:
						e.slow_t = SLOW_TIME
			"honeypot":
				t.cd -= dt
				var in_zone := 0
				for e in enemies:
					if e.alive and e.pos.distance_to(t.pos) <= r:
						in_zone += 1
						if e.type != "boss" and e.type != "jensin":  # bosses shrug off the lure (they still take the spring)
							e.lure = maxf(e.lure, float(d.pull) * power)
							e.lure_t = HONEYPOT_LINGER
				if t.cd <= 0.0 and in_zone > 0:
					t.cd = maxf(HONEYPOT_MIN_CD, float(d.cd) - HONEYPOT_CD_STEP * (t.level - 1))
					t.pulse_t = 0.5
					var hits := 0
					for e in enemies:
						if e.alive and e.pos.distance_to(t.pos) <= r:
							damage(e, float(d.dmg) * power)
							hits += 1
					if hits > 0:
						earn(int(d.bounty) * hits)  # bounty for every intruder caught in the trap
			"sandbox":
				var f = flipped_near(t.pos, r)
				if f:  # trap-and-burn containment takes priority
					hurt_tower(f, d.dps * power * dt)
					continue
				if t.target and t.target.alive and t.trap_t > 0:
					t.trap_t -= dt
					damage(t.target, d.dps * power * dt)
					continue
				t.target = null
				t.cd -= dt
				if t.cd <= 0:
					var best = null
					for e in enemies:
						if e.alive and e.trap_t <= 0 and e.pos.distance_to(t.pos) <= r and (best == null or e.seg > best.seg):
							best = e
					if best:
						t.target = best
						t.trap_t = d.trap
						best.trap_t = d.trap
						t.cd = 1.0


func update_enemies(dt: float) -> void:
	var flipped := towers.values().filter(func(t): return t.flipped)
	var born := []
	for e in enemies:
		if not e.alive:
			continue
		var d: Dictionary = ENEMIES[e.type]
		e.t += dt
		e.slow_t -= dt
		e.trap_t -= dt
		var mult := 1.0
		if e.slow_t > 0:
			mult *= SLOW_MULT
		if e.held or e.trap_t > 0:
			mult = 0.0
		if e.lure_t > 0.0 and e.lure > 0.0 and e.trap_t <= 0:
			rewind(e, e.lure * dt)  # Honeypot: dragged back toward the start of the lane
			mult = 0.0
		for f in flipped:
			if e.pos.distance_to(f.pos) <= FLIP_RADIUS:
				mult *= 2.0
				e.hp = minf(e.hp + FLIP_HEAL * dt, e.max)
		if e.type == "vampire":
			e.emp_t -= dt
			if e.emp_t <= 0:
				e.emp_t = EMP_CD
				for t in towers.values():
					if not t.flipped and t.pos.distance_to(e.pos) <= EMP_RADIUS:
						t.off_t = EMP_TIME
				Events.emp_pulse.emit(e.pos, EMP_RADIUS)
		elif e.type == "boss":
			e.brood_t -= dt
			if e.brood_t <= 0:
				e.brood_t = BROOD_CD
				born.append(e)
		elif e.type == "dario":
			if e.trap_t <= 0.0 and e.lure_t <= 0.0:  # a caged or reeled-in Dario can't wind up
				e.horse_t -= dt
				if e.horse_t <= 0:
					e.horse_t = HORSE_CD
					throw_horse(e)
		elif e.type == "jensin":
			if e.trap_t <= 0.0:  # caged: no GPUs for you
				e.steal_t -= dt
				if e.steal_t <= 0:
					e.steal_t = GPU_STEAL_CD
					steal_gpu(e)
		advance(e, d.speed * ENEMY_SPEED_MULT * mult * dt)
		if e.seg >= path.size():
			e.alive = false
			hurt_base(d.dmg)
	for b in born:
		for i in 3:
			spawn("swarmlet", b)


func throw_horse(e: Dictionary) -> void:
	horses.append({from = e.pos, t = 0.0, dur = HORSE_TIME, dmg = HORSE_DMG, spin = 1.0 if randf() < 0.5 else -1.0})


func update_horses(dt: float) -> void:
	var j := horses.size() - 1
	while j >= 0:
		var h: Dictionary = horses[j]
		h.t += dt
		if h.t >= h.dur:
			horses.remove_at(j)
			hurt_base(h.dmg)
		j -= 1


func steal_gpu(e: Dictionary) -> void:
	# A GPU chip lifts off from the base and flies to Jensin. If it lands, the base loses
	# GPUs (base HP) and Jensin repairs itself. Kill Jensin mid-flight and the theft fizzles.
	steals.append({target = e, t = 0.0, dur = GPU_STEAL_TIME, dmg = GPU_STEAL_DMG})


func update_steals(dt: float) -> void:
	var j := steals.size() - 1
	while j >= 0:
		var h: Dictionary = steals[j]
		h.t += dt
		if h.t >= h.dur:
			steals.remove_at(j)
			var e = h.target
			if e != null and e.alive:
				e.hp = minf(e.max, e.hp + GPU_STEAL_HEAL)
				e.stolen += 1
				hurt_base(int(h.dmg))
		j -= 1


func advance(e: Dictionary, dist: float) -> void:
	while dist > 0 and e.seg < path.size():
		var to: Vector2 = path[e.seg]
		var gap: float = e.pos.distance_to(to)
		if gap > dist:
			e.pos = e.pos.move_toward(to, dist)
			return
		e.pos = to
		dist -= gap
		e.seg += 1


func rewind(e: Dictionary, dist: float) -> void:
	while dist > 0 and e.seg > 0:
		var to: Vector2 = path[e.seg - 1]
		var gap: float = e.pos.distance_to(to)
		if gap > dist:
			e.pos = e.pos.move_toward(to, dist)
			return
		e.pos = to
		dist -= gap
		e.seg -= 1


func sweep(dt: float) -> void:
	hit_t -= dt
	var flush := hit_t <= 0
	if flush:
		hit_t = HIT_EVENT_EVERY
	for e in enemies:
		if (flush or e.hp <= 0) and e.acc >= 1.0:
			Events.enemy_hit.emit(e.pos, int(e.acc))
			e.acc = 0.0
		if e.alive and e.hp <= 0:
			e.alive = false
			earn(ENEMIES[e.type].reward)
			Events.enemy_killed.emit(e.type, e.pos)
	enemies = enemies.filter(func(e): return e.alive)


func damage(e: Dictionary, amount: float) -> void:
	e.hp -= amount
	e.acc += amount


func hurt_tower(t: Dictionary, amount: float) -> void:
	t.hp -= amount
	if t.hp <= 0 and towers.has(t.cell):
		towers.erase(t.cell)
		contained = true
		Events.injection_contained.emit()


func hurt_base(n: int) -> void:
	base_hp = maxi(base_hp - n, 0)
	Events.base_hit.emit(n, base_hp)
	if base_hp == 0:
		end(false)


# ---------- grid helpers ----------

func cell_center(c: Vector2i) -> Vector2:
	return ORIGIN + (Vector2(c) + Vector2(0.5, 0.5)) * CELL


func to_cell(p: Vector2) -> Vector2i:
	return Vector2i(((p - ORIGIN) / CELL).floor())


func in_grid(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < COLS and c.y < ROWS


func can_place(c: Vector2i) -> bool:
	if not in_grid(c) or path_cells.has(c) or towers.has(c):
		return false
	for dx in [-1, 0, 1]:
		for dy in [-1, 0, 1]:
			if path_cells.has(c + Vector2i(dx, dy)):
				return true
	return false


func radius_px(t: Dictionary) -> float:
	return TOWERS[t.type].radius * CELL * (1.0 + 0.15 * (t.level - 1))


func flipped_near(p: Vector2, r: float):
	for t in towers.values():
		if t.flipped and t.pos.distance_to(p) <= r:
			return t
	return null


# ---------- placeholder rendering ----------

func _draw() -> void:
	for x in COLS:
		for y in ROWS:
			var c := Vector2i(x, y)
			var rect := Rect2(ORIGIN + Vector2(c) * CELL, Vector2(CELL, CELL))
			draw_rect(rect, Color(0.12, 0.15, 0.22) if path_cells.has(c) else Color(0.05, 0.06, 0.09))
			draw_rect(rect, Color(1, 1, 1, 0.04), false)
	draw_polyline(path, Color(0.2, 0.9, 1, 0.25), 4)
	draw_rect(Rect2(path[-1] - Vector2(30, 30), Vector2(60, 60)), Color(0.2, 1, 0.6))

	var hover := to_cell(get_global_mouse_position())
	if not over and can_place(hover):
		var ghost: Color = TOWERS[selected].color
		draw_rect(Rect2(cell_center(hover) - Vector2(26, 26), Vector2(52, 52)), Color(ghost, 0.3))
		draw_arc(cell_center(hover), TOWERS[selected].radius * CELL, 0, TAU, 48, Color(ghost, 0.3))

	for t in towers.values():
		var col: Color = TOWERS[t.type].color
		if t.flipped:
			col = Color(1, 0.1, 0.1)
		elif t.off_t > 0:
			col = Color(0.4, 0.4, 0.4)
		draw_rect(Rect2(t.pos - Vector2(26, 26), Vector2(52, 52)), col)
		for i in t.level:
			draw_rect(Rect2(t.pos + Vector2(-22 + i * 12, 30), Vector2(8, 4)), Color.WHITE)
		if t.flipped:
			draw_arc(t.pos, FLIP_RADIUS, 0, TAU, 48, Color(1, 0, 0, 0.5), 2)
			draw_rect(Rect2(t.pos + Vector2(-26, -36), Vector2(52 * t.hp / FLIP_HP, 5)), Color.RED)
		elif t.type == "ratelimiter":
			if t.pulse_t > 0:
				draw_arc(t.pos, (0.4 - t.pulse_t) * 3000, 0, TAU, 64, Color(col, t.pulse_t * 2), 3)
		else:
			draw_arc(t.pos, radius_px(t), 0, TAU, 48, Color(col, 0.25))
			if t.target and t.target.alive:
				draw_line(t.pos, t.target.pos, col, 2)

	for e in enemies:
		var d: Dictionary = ENEMIES[e.type]
		var p: Vector2 = e.pos
		if e.type == "regression" and e.seg < path.size():
			var dir: Vector2 = (path[e.seg] - e.pos).normalized()
			p += Vector2(-dir.y, dir.x) * sin(e.t * 8.0) * 14.0
		draw_circle(p, d.r, Color(0.6, 0.6, 1) if e.slow_t > 0 else d.color)
		if e.trap_t > 0:
			draw_rect(Rect2(p - Vector2(d.r + 4, d.r + 4), Vector2(d.r, d.r) * 2 + Vector2(8, 8)), Color(0.7, 0.4, 1), false, 2)
		if e.hp < e.max:
			draw_rect(Rect2(p + Vector2(-d.r, -d.r - 7), Vector2(2 * d.r * e.hp / e.max, 3)), Color.GREEN)

	# dev readout; B's HUD replaces this
	var info := "WAVE %d/6  HP %d  COMMITS %d  TOKENS %d  [%s]  %s" % [wave, base_hp, commits, tokens, selected,
		"PENDING %.0fs" % pending_t if pending_t > 0 else ""]
	draw_string(ThemeDB.fallback_font, Vector2(12, 24), info, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.WHITE)
