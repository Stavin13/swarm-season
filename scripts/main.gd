extends Node2D
## SWARM SEASON — game loop, economy, waves, the injection twist, juice.

enum Phase { TITLE, BUILD, WAVE, WON, LOST }

const LEVEL_DIR := "res://scenes/levels/"

var phase: Phase = Phase.TITLE
var level: Level
var level_path := ""
var commits := 0
var base_hp := 100
var base_max := 100
var tokens := 2
var wave_idx := -1
var wave_time := 0.0
var spawn_queue: Array = []  # [[time, kind, hp_mult], ...] sorted by time
var towers: Array[Tower] = []
var enemies: Array[Enemy] = []
var bullets: Array[Dictionary] = []
var slots: Array[Vector2] = []
var slot_taken: Array[Tower] = []
var selected_kind := -1
var hover_slot := -1
var hover_tower: Tower = null
var paused := false
var twist_wave := 4
var twist_done := false
var pending_injection := false
var pending_t := 0.0
var stats := {}
var shake := 0.0
var darkness := 0.0
var boss_alive := false
var _screenshot_at := -1.0
var _autoplay := false
var _time := 0.0

var world: Node2D
var entities: Node2D
var fx: Fx
var rain: Rain
var camera: Camera2D
var hud: Hud
var dark_rect: ColorRect
var ghost: Node2D
var bullet_tex: Texture2D


func _ready() -> void:
	randomize()
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_CANVAS
	e.glow_enabled = true
	e.glow_intensity = 0.9
	e.glow_strength = 1.0
	e.glow_bloom = 0.05
	e.glow_hdr_threshold = 0.85
	e.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	e.set_glow_level(0, 1.0)
	e.set_glow_level(1, 1.0)
	e.set_glow_level(2, 0.6)
	env.environment = e
	add_child(env)

	camera = Camera2D.new()
	camera.position = Vector2(640, 360)
	add_child(camera)
	world = Node2D.new()
	add_child(world)
	rain = Rain.new()
	add_child(rain)
	entities = Node2D.new()
	add_child(entities)
	ghost = Node2D.new()
	ghost.z_index = 15
	ghost.draw.connect(_draw_ghost)
	add_child(ghost)
	fx = Fx.new()
	add_child(fx)
	var dl := CanvasLayer.new()
	dl.layer = 5
	add_child(dl)
	dark_rect = ColorRect.new()
	dark_rect.color = Color(0, 0, 0, 0)
	dark_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	dark_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dl.add_child(dark_rect)
	hud = Hud.new()
	add_child(hud)
	hud.tower_selected.connect(_select_tower)
	hud.authorize_pressed.connect(authorize)
	hud.start_wave_pressed.connect(start_wave)
	hud.level_chosen.connect(load_level)
	hud.restart_pressed.connect(func() -> void: load_level(level_path))
	hud.title_pressed.connect(show_title)
	bullet_tex = Defs.tex("res://assets/textures/bullet.png")

	# Command-line helpers: --level=res://... --screenshot=seconds --autoplay
	var args := OS.get_cmdline_user_args()
	var start_level := ""
	for a in args:
		if a.begins_with("--level="):
			start_level = a.trim_prefix("--level=")
		elif a.begins_with("--screenshot="):
			_screenshot_at = float(a.trim_prefix("--screenshot="))
		elif a == "--autoplay":
			_autoplay = true
		elif a.begins_with("--speed="):
			Engine.time_scale = float(a.trim_prefix("--speed="))
	if start_level != "":
		load_level(start_level)
	else:
		show_title()


# ======================= level lifecycle =======================

func list_levels() -> Array:
	var out: Array = []
	for f in ResourceLoader.list_directory(LEVEL_DIR):
		if f.ends_with(".tscn"):
			var p := LEVEL_DIR + f
			var name := f.get_basename().capitalize()
			var ps := load(p) as PackedScene
			if ps:
				var st := ps.get_state()
				for i in st.get_node_property_count(0):
					if st.get_node_property_name(0, i) == &"level_name":
						name = st.get_node_property_value(0, i)
			out.append({"path": p, "name": name})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.path < b.path)
	return out


func show_title() -> void:
	_clear_level()
	phase = Phase.TITLE
	hud.show_title(list_levels())


func _clear_level() -> void:
	for n in entities.get_children():
		n.queue_free()
	towers.clear()
	enemies.clear()
	bullets.clear()
	fx.clear_all()
	if level:
		level.queue_free()
		level = null
	darkness = 0.0
	hud.set_alarm(0.0)


func load_level(path: String) -> void:
	_clear_level()
	var ps := load(path) as PackedScene
	if ps == null:
		push_error("Could not load level " + path)
		show_title()
		return
	level_path = path
	level = ps.instantiate() as Level
	world.add_child(level)
	if not level.has_route():
		push_error("Level %s is broken: %s" % [path, level.route_error])
		show_title()
		return
	slots = level.get_slots()
	slot_taken.clear()
	slot_taken.resize(slots.size())
	commits = level.starting_commits
	base_max = level.base_hp
	base_hp = base_max
	tokens = level.starting_tokens
	twist_wave = level.twist_wave
	twist_done = false
	pending_injection = false
	wave_idx = -1
	spawn_queue.clear()
	selected_kind = -1
	paused = false
	boss_alive = false
	stats = {"commits_earned": 0, "towers_built": 0, "kills": 0, "waves_survived": 0, "injected": false, "contained": false}
	phase = Phase.BUILD
	hud.hide_screens()
	hud.set_paused(false)
	hud.show_banner(level.level_name.to_upper(), Hud.GREEN, level.briefing if level.briefing != "" else "Build defenses, then press SPACE", 2.8)


# ======================= input =======================

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var k := (event as InputEventKey).keycode
		match k:
			KEY_F11:
				var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)
			KEY_ESCAPE:
				if selected_kind >= 0:
					selected_kind = -1
				elif phase == Phase.TITLE:
					get_tree().quit()
				else:
					show_title()
			KEY_R:
				if phase in [Phase.WON, Phase.LOST]:
					load_level(level_path)
		if phase not in [Phase.BUILD, Phase.WAVE]:
			return
		match k:
			KEY_1: _select_tower(Defs.TowerKind.FIREWALL)
			KEY_2: _select_tower(Defs.TowerKind.RATE_LIMITER)
			KEY_3: _select_tower(Defs.TowerKind.SANDBOX)
			KEY_Q: authorize()
			KEY_SPACE: start_wave()
			KEY_P:
				paused = not paused
				hud.set_paused(paused)
				fx.paused = paused
				rain.paused = paused
	elif event is InputEventMouseMotion:
		_update_hover(get_global_mouse_position())
	elif event is InputEventMouseButton and event.pressed:
		if phase not in [Phase.BUILD, Phase.WAVE] or paused:
			return
		var mb := event as InputEventMouseButton
		_update_hover(get_global_mouse_position())
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			selected_kind = -1
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if selected_kind >= 0 and hover_slot >= 0 and slot_taken[hover_slot] == null:
				place_tower(selected_kind, hover_slot)
			elif hover_tower:
				upgrade_tower(hover_tower)


func _select_tower(kind: int) -> void:
	if phase not in [Phase.BUILD, Phase.WAVE]:
		return
	selected_kind = -1 if selected_kind == kind else kind


func _update_hover(m: Vector2) -> void:
	hover_slot = -1
	if hover_tower:
		hover_tower.hovered = false
	hover_tower = null
	if level == null:
		return
	var best := 34.0 * 34.0
	for i in slots.size():
		var d := slots[i].distance_squared_to(m)
		if d < best:
			best = d
			hover_slot = i
	if hover_slot >= 0 and slot_taken[hover_slot] != null:
		hover_tower = slot_taken[hover_slot]
		hover_tower.hovered = true
		var tw := hover_tower
		if tw.flipped:
			hud.set_info("COMPROMISED %s — contain it: AUTHORIZE, or trap it with a Sandbox and burn it with Firewalls." % tw.def.name)
		elif tw.level < Defs.MAX_TOWER_LEVEL:
			hud.set_info("%s L%d — click to upgrade (%d commits): +40%% power, +15%% range." % [tw.def.name, tw.level, Defs.upgrade_cost(tw.kind, tw.level)])
		else:
			hud.set_info("%s L%d — max level." % [tw.def.name, tw.level])
	elif selected_kind >= 0:
		hud.set_info("Placing %s — click a slot. Right-click / Esc to cancel." % Defs.TOWERS[selected_kind].name)


# ======================= actions =======================

func place_tower(kind: int, slot: int) -> void:
	var d: Dictionary = Defs.TOWERS[kind]
	if commits < d.cost:
		_deny("Not enough commits")
		return
	commits -= d.cost
	var tw := Tower.new()
	tw.setup(kind, slot)
	tw.position = slots[slot]
	entities.add_child(tw)
	towers.append(tw)
	slot_taken[slot] = tw
	stats.towers_built += 1
	fx.burst(tw.position, d.color, 24, 180, 5, 0.5)
	fx.ring(tw.position, d.color * Color(1.5, 1.5, 1.5, 1), 10, 60, 0.4)
	_sfx(&"place")
	if commits < d.cost:
		selected_kind = -1
	if pending_injection:
		pending_injection = false
		flip_tower(tw)


func upgrade_tower(tw: Tower) -> void:
	if tw.flipped or tw.level >= Defs.MAX_TOWER_LEVEL:
		return
	var cost := Defs.upgrade_cost(tw.kind, tw.level)
	if commits < cost:
		_deny("Upgrade needs %d commits" % cost)
		return
	commits -= cost
	tw.level += 1
	tw.flash_t = 0.15
	fx.burst(tw.position, Color(1.5, 1.5, 0.6), 30, 200, 4, 0.6)
	fx.text(tw.position + Vector2(-20, -40), "LEVEL %d" % tw.level, Color(1.4, 1.4, 0.6), 16)
	_sfx(&"place")
	_update_hover(get_global_mouse_position())


func start_wave() -> void:
	if phase != Phase.BUILD or level == null or wave_idx + 1 >= level.waves.size():
		return
	wave_idx += 1
	_log("wave %d start, commits=%d towers=%d" % [wave_idx + 1, commits, towers.size()])
	var w: WaveData = level.waves[wave_idx]
	spawn_queue.clear()
	if w:
		for g in w.groups:
			if g == null:
				continue
			for i in g.count:
				spawn_queue.append([g.delay + i * g.interval, int(g.enemy), w.hp_mult])
	spawn_queue.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	wave_time = 0.0
	phase = Phase.WAVE
	var title := "WAVE %d" % (wave_idx + 1)
	var sub := w.banner if w and w.banner != "" else ""
	hud.show_banner(title, Hud.CYAN, sub)
	_sfx(&"wave")
	if wave_idx + 1 == twist_wave and not twist_done:
		_trigger_twist()


func _trigger_twist() -> void:
	var pool: Array[Tower] = []
	for tw in towers:
		if not tw.flipped:
			pool.append(tw)
	if pool.is_empty():
		pending_injection = true
		_log("INJECTION PENDING")
		pending_t = Defs.INJECTION_GRACE
		hud.show_banner("INJECTION PENDING", Hud.RED, "the next tower you place is compromised", 3.0)
		_sfx(&"alarm")
		return
	flip_tower(pool.pick_random())


func flip_tower(tw: Tower) -> void:
	twist_done = true
	_log("FLIP %s" % tw.def.name)
	stats.injected = true
	tw.flipped = true
	tw.max_hp = 90.0 + 40.0 * (tw.level - 1)
	tw.hp = tw.max_hp
	tw.shoot_t = 1.0
	tw.flash_t = 0.3
	shake = maxf(shake, 18.0)
	fx.burst(tw.position, Color(2, 0.2, 0.2), 60, 260, 6, 0.9)
	fx.ring(tw.position, Color(2, 0.2, 0.2), 10, 220, 0.8, 5)
	hud.show_banner("PROMPT INJECTION DETECTED", Hud.RED, "a trusted tower turned — valid credentials, unverified authority", 3.2)
	hud.flash_red(0.5)
	_sfx(&"alarm")


func contain_tower(tw: Tower) -> void:
	stats.contained = true
	_log("CONTAINED")
	fx.burst(tw.position, Color(2, 0.3, 0.3), 80, 300, 7, 1.0)
	fx.burst(tw.position, Color(1.5, 1.5, 1.5), 30, 200, 4, 0.6)
	fx.ring(tw.position, Color(1.6, 1.6, 1.6), 10, 160, 0.6, 4)
	shake = maxf(shake, 14.0)
	_remove_tower(tw)
	hud.show_banner("AUTHORITY REVOKED", Hud.GREEN, "trust rebuilt — injected tower contained", 2.6)
	_sfx(&"boom")


func _remove_tower(tw: Tower) -> void:
	towers.erase(tw)
	if tw.slot >= 0 and tw.slot < slot_taken.size() and slot_taken[tw.slot] == tw:
		slot_taken[tw.slot] = null
	if hover_tower == tw:
		hover_tower = null
	tw.queue_free()


func authorize() -> void:
	if phase not in [Phase.BUILD, Phase.WAVE] or paused:
		return
	if tokens < 1:
		_deny("No approval tokens left")
		return
	if commits < Defs.AUTHORIZE_COST:
		_deny("AUTHORIZE needs %d commits" % Defs.AUTHORIZE_COST)
		return
	commits -= Defs.AUTHORIZE_COST
	_log("AUTHORIZE")
	tokens -= 1
	hud.flash_white(0.9)
	shake = maxf(shake, 26.0)
	_sfx(&"boom")
	fx.ring(level.base_position(), Color(2, 1.7, 0.6), 20, 1400, 1.0, 8)
	for e: Enemy in enemies.duplicate():
		if e.is_boss():
			_damage_enemy(e, e.max_hp * 0.25, true)
		else:
			_damage_enemy(e, e.hp + 1.0, false)
	for tw: Tower in towers.duplicate():
		if tw.flipped:
			contain_tower(tw)
	hud.show_banner("HUMAN APPROVAL GRANTED", Hud.GOLD, "", 1.6)


func _deny(msg: String) -> void:
	hud.set_info(msg)
	_sfx(&"click")


# ======================= simulation =======================

func _process(delta: float) -> void:
	_time += delta
	if _screenshot_at >= 0.0 and _time >= _screenshot_at:
		_screenshot_at = -1.0
		_take_screenshot()
	if level and phase in [Phase.BUILD, Phase.WAVE] and not paused:
		var dt := minf(delta, 0.05 * Engine.time_scale)
		if _autoplay:
			_autoplay_step()
		_update_waves(dt)
		_update_towers(dt)
		_update_enemies(dt)
		_update_bullets(dt)
		if pending_injection:
			pending_t -= dt
			if pending_t <= 0.0:
				pending_injection = false
				twist_wave += 1  # silently roll the event to the next wave
		_check_wave_end()
	# juice
	shake = move_toward(shake, 0.0, 60.0 * delta)
	camera.offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * shake if shake > 0.1 else Vector2.ZERO
	var dark_target := 0.35 if boss_alive else 0.0
	darkness = move_toward(darkness, dark_target, delta * 0.8)
	dark_rect.color.a = darkness
	var any_flipped := false
	for tw in towers:
		if tw.flipped:
			any_flipped = true
	hud.set_alarm((0.06 + 0.05 * sin(_time * 6.0)) if any_flipped else 0.0)
	ghost.queue_redraw()
	if phase in [Phase.BUILD, Phase.WAVE]:
		hud.update_state({
			"commits": commits, "base_hp": base_hp, "base_max": base_max, "tokens": tokens,
			"wave": wave_idx + 1, "waves": level.waves.size() if level else 0,
			"level_name": level.level_name if level else "", "selected": selected_kind,
			"can_start": phase == Phase.BUILD,
		})


func _update_waves(dt: float) -> void:
	if phase != Phase.WAVE:
		return
	wave_time += dt
	while not spawn_queue.is_empty() and spawn_queue[0][0] <= wave_time:
		var s: Array = spawn_queue.pop_front()
		spawn_enemy(s[1], 0.0, s[2])


func spawn_enemy(kind: int, at_dist: float, hp_mult: float) -> Enemy:
	var e := Enemy.new()
	e.setup(kind, at_dist, hp_mult)
	e.position = level.point_at(at_dist)
	entities.add_child(e)
	enemies.append(e)
	if e.is_boss():
		boss_alive = true
		shake = maxf(shake, 20.0)
		hud.show_banner("CVE-0000-0001 DETECTED", Color(1.6, 0.3, 1.4), "critical severity — it spawns swarmlets", 3.0)
		_sfx(&"alarm")
	return e


func _update_towers(dt: float) -> void:
	for tw: Tower in towers.duplicate():
		tw.disabled_t = maxf(0.0, tw.disabled_t - dt)
		tw.flash_t = maxf(0.0, tw.flash_t - dt)
		tw.burning = false
		if tw.flipped:
			_update_flipped(tw, dt)
			continue
		if tw.disabled_t > 0.0:
			continue
		match tw.kind:
			Defs.TowerKind.RATE_LIMITER:
				tw.cd -= dt
				if tw.cd <= 0.0 and not enemies.is_empty():
					tw.cd = tw.cooldown()
					var factor: float = float(tw.def.slow) - 0.05 * (tw.level - 1)
					for e in enemies:
						e.slow_t = float(tw.def.slow_time)
						e.slow_factor = minf(e.slow_factor, factor) if e.slow_t > 0.0 else factor
					fx.ring(tw.position, Color(0.4, 1.8, 2.0), 10, 700, 0.9, 4)
					fx.ring(tw.position, Color(0.4, 1.8, 2.0, 0.6), 10, tw.radius(), 0.5, 2)
					_sfx(&"whoosh", -4.0)
			Defs.TowerKind.SANDBOX:
				tw.cd -= dt
				if tw.cd <= 0.0:
					var r := tw.radius()
					var target_tower: Tower = null
					for other in towers:
						if other.flipped and other.trapped_t <= 0.0 and other.position.distance_to(tw.position) <= r + 30.0:
							target_tower = other
							break
					if target_tower:
						target_tower.trapped_t = float(tw.def.trap_time)
						target_tower.trap_dps = float(tw.def.dps) * tw.power() * 1.5
						_trap_fx(tw, target_tower.position)
						tw.cd = tw.cooldown()
					else:
						var best: Enemy = null
						for e in enemies:
							if e.trapped_t > 0.0 or e.position.distance_to(tw.position) > r:
								continue
							if best == null or e.hp > best.hp:
								best = e
						if best:
							best.trapped_t = float(tw.def.trap_time) * (0.5 if best.is_boss() else 1.0)
							best.trap_dps = float(tw.def.dps) * tw.power()
							_trap_fx(tw, best.position)
							tw.cd = tw.cooldown()
			Defs.TowerKind.FIREWALL:
				tw.cd -= dt  # used only to throttle the burn sound


func _trap_fx(tw: Tower, at: Vector2) -> void:
	fx.burst(at, Color(1.2, 0.7, 2.0), 20, 140, 4, 0.5)
	fx.ring(at, Color(1.2, 0.7, 2.0), 60, 20, 0.3, 3)
	fx.ring(tw.position, Color(1.2, 0.7, 2.0, 0.5), 10, 40, 0.3, 2)
	_sfx(&"lock")


func _update_flipped(tw: Tower, dt: float) -> void:
	tw.shoot_t -= dt
	if tw.shoot_t <= 0.0:
		tw.shoot_t = Defs.FLIPPED_SHOT_EVERY
		var bp := level.base_position()
		bullets.append({"pos": tw.position, "vel": (bp - tw.position).normalized() * 380.0})
		fx.burst(tw.position, Color(2, 0.2, 0.2), 6, 80, 3, 0.3)
		_sfx(&"laser", -6.0)
	var dmg := 0.0
	if tw.trapped_t > 0.0:
		tw.trapped_t -= dt
		dmg += tw.trap_dps * dt
	for fw in towers:
		if fw.kind == Defs.TowerKind.FIREWALL and fw.active() and fw.position.distance_to(tw.position) <= fw.radius() + 30.0:
			dmg += float(fw.def.dps) * fw.power() * dt
			fw.burning = true
	if dmg > 0.0:
		tw.hp -= dmg
		if randf() < 0.3:
			fx.burst(tw.position + Vector2(randf_range(-20, 20), randf_range(-20, 20)), Color(2, 0.5, 0.2), 2, 60, 3, 0.4)
		if tw.hp <= 0.0:
			contain_tower(tw)


func _update_enemies(dt: float) -> void:
	var length := level.length()
	var i := enemies.size() - 1
	while i >= 0:
		var e := enemies[i]
		i -= 1
		if not is_instance_valid(e):
			continue
		e.t += dt
		e.flash_t = maxf(0.0, e.flash_t - dt)
		e.slow_t = maxf(0.0, e.slow_t - dt)
		if e.slow_t <= 0.0:
			e.slow_factor = 1.0
		var mult := 1.0
		var burn := 0.0
		if e.trapped_t > 0.0:
			e.trapped_t -= dt
			burn += e.trap_dps
			mult = 0.0
		else:
			mult *= e.slow_factor
		var hold := 1.0
		for tw in towers:
			var d2 := tw.position.distance_squared_to(e.position)
			var r := tw.radius()
			if d2 > r * r:
				continue
			if tw.flipped:
				mult *= 2.0
				e.hp = minf(e.max_hp, e.hp + Defs.FLIPPED_HEAL * dt)
			elif tw.kind == Defs.TowerKind.FIREWALL and tw.active():
				hold = minf(hold, float(tw.def.boss_hold) if e.is_boss() else float(tw.def.hold))
				burn += float(tw.def.dps) * tw.power()
				tw.burning = true
				if tw.cd <= 0.0:
					tw.cd = 0.35
					_sfx(&"laser", -14.0, 0.15)
		mult *= hold
		e.dist += float(e.def.speed) * mult * dt
		var p := level.point_at(e.dist)
		var dir := level.dir_at(e.dist)
		if e.kind == Defs.EnemyKind.REGRESSION:
			p += dir.orthogonal() * sin(e.t * 7.0) * 16.0
		e.position = p
		e.heading = dir.angle()
		# specials
		if e.kind == Defs.EnemyKind.VAMPIRE:
			e.emp_t -= dt
			if e.emp_t <= 0.0:
				e.emp_t = float(e.def.emp_every)
				_emp(e)
		elif e.kind == Defs.EnemyKind.BOSS:
			e.spawn_t -= dt
			if e.spawn_t <= 0.0:
				e.spawn_t = float(e.def.spawn_every)
				for k in int(e.def.spawn_count):
					var s := spawn_enemy(Defs.EnemyKind.BUG, maxf(0.0, e.dist - 30.0 - k * 14.0), 1.0)
					s.t = randf() * 10.0
				fx.burst(e.position, Color(1.6, 0.3, 1.4), 20, 160, 5, 0.5)
		if burn > 0.0:
			_damage_enemy(e, burn * dt, false)
			if not is_instance_valid(e) or e.hp <= 0.0:
				continue
		if e.dist >= length:
			_hit_base(int(e.def.damage), e.position)
			_kill_enemy(e, false)
			continue
		e.queue_redraw()


func _emp(e: Enemy) -> void:
	var r: float = e.def.emp_radius
	fx.ring(e.position, Color(0.6, 0.8, 2.0), 10, r, 0.5, 4)
	fx.burst(e.position, Color(0.6, 0.8, 2.0), 16, 200, 3, 0.4)
	var hit := false
	for tw in towers:
		if not tw.flipped and tw.position.distance_to(e.position) <= r:
			tw.disabled_t = float(e.def.emp_disable)
			fx.burst(tw.position, Color(0.6, 0.8, 2.0), 10, 120, 3, 0.4)
			hit = true
	_sfx(&"emp", 0.0 if hit else -8.0)


func _damage_enemy(e: Enemy, amount: float, big_number: bool) -> void:
	if not is_instance_valid(e) or e.hp <= 0.0:
		return
	e.hp -= amount
	e.dmg_accum += amount
	if amount >= 1.0:
		e.flash_t = 0.06
	e.dmg_num_t -= get_process_delta_time()
	if big_number or e.dmg_num_t <= 0.0 and e.dmg_accum >= 1.0:
		fx.text(e.position + Vector2(0, -e.def.radius - 14), str(int(round(e.dmg_accum))), Color(1.6, 1.3, 0.5) if not big_number else Color(2, 1.8, 0.6), 18 if big_number else 13)
		e.dmg_accum = 0.0
		e.dmg_num_t = 0.35
		e.flash_t = 0.06
	if e.hp <= 0.0:
		_kill_enemy(e, true)


func _kill_enemy(e: Enemy, rewarded: bool) -> void:
	enemies.erase(e)
	var col: Color = e.def.color
	if rewarded:
		var reward: int = e.def.reward
		commits += reward
		stats.commits_earned += reward
		stats.kills += 1
		fx.burst(e.position, col * Color(1.6, 1.6, 1.6, 1), 14 + int(e.def.radius), 200, 5, 0.6)
		fx.text(e.position + Vector2(-8, -10), "+%d" % reward, Color(0.5, 1.8, 0.7), 14)
		shake = maxf(shake, 2.0 if not e.is_boss() else 30.0)
		_sfx(&"kill", -6.0, 0.2)
		if e.is_boss():
			fx.burst(e.position, Color(2, 0.5, 1.8), 150, 400, 8, 1.4)
			fx.ring(e.position, Color(2, 0.5, 1.8), 20, 400, 1.0, 6)
			_sfx(&"boom")
	if e.is_boss():
		boss_alive = false
		for o in enemies:
			if o.is_boss():
				boss_alive = true
	e.queue_free()


func _hit_base(dmg: int, at: Vector2) -> void:
	if phase != Phase.WAVE and phase != Phase.BUILD:
		return
	base_hp -= dmg
	hud.flash_red(0.18 + 0.03 * dmg)
	shake = maxf(shake, 4.0 + dmg)
	var bp := level.base_position()
	fx.burst(bp, Color(2, 0.3, 0.3), 10 + dmg * 3, 180, 5, 0.5)
	fx.text(bp + Vector2(-10, -50), "-%d" % dmg, Color(2, 0.4, 0.4), 22)
	_sfx(&"hit")
	if base_hp <= 0:
		_end(false)


func _update_bullets(dt: float) -> void:
	var bp := level.base_position()
	for j in range(bullets.size() - 1, -1, -1):
		var b := bullets[j]
		b.pos += b.vel * dt
		if (b.pos as Vector2).distance_to(bp) < 26.0:
			bullets.remove_at(j)
			_hit_base(Defs.FLIPPED_SHOT_DAMAGE, b.pos)
		elif not Rect2(-100, -100, 1480, 920).has_point(b.pos):
			bullets.remove_at(j)


func _check_wave_end() -> void:
	if phase != Phase.WAVE or not spawn_queue.is_empty() or not enemies.is_empty():
		return
	var w: WaveData = level.waves[wave_idx]
	var bonus := w.clear_bonus if w else 0
	commits += bonus
	stats.commits_earned += bonus
	stats.waves_survived = wave_idx + 1
	tokens = mini(Defs.TOKEN_CAP, tokens + 1)
	if wave_idx + 1 >= level.waves.size():
		_end(true)
		return
	phase = Phase.BUILD
	hud.show_banner("WAVE %d CLEARED" % (wave_idx + 1), Hud.GREEN, "+%d commits · +1 approval · SPACE for next wave" % bonus, 2.0)


func _end(won: bool) -> void:
	phase = Phase.WON if won else Phase.LOST
	_log("END won=%s hp=%d stats=%s" % [won, base_hp, stats])
	selected_kind = -1
	if not won:
		shake = 30.0
		hud.flash_red(0.8)
		fx.burst(level.base_position(), Color(2, 0.2, 0.2), 200, 500, 8, 1.6)
	_sfx(&"win" if won else &"gameover")
	await get_tree().create_timer(1.2).timeout
	if phase == (Phase.WON if won else Phase.LOST):
		hud.set_gameplay_visible(false)
		hud.show_end(won, stats)
		if OS.get_cmdline_user_args().has("--quit-at-end"):
			get_tree().quit()


# ======================= drawing (ghost / bullets) =======================

func _draw_ghost() -> void:
	for b in bullets:
		if bullet_tex:
			ghost.draw_texture_rect(bullet_tex, Rect2(b.pos - Vector2(10, 10), Vector2(20, 20)), false, Color(2, 0.6, 0.6))
		else:
			ghost.draw_circle(b.pos, 5, Color(2, 0.3, 0.3))
	if selected_kind < 0 or level == null or phase not in [Phase.BUILD, Phase.WAVE]:
		return
	var d: Dictionary = Defs.TOWERS[selected_kind]
	var col: Color = d.color
	for i in slots.size():
		if slot_taken[i] == null:
			ghost.draw_arc(slots[i], 30, 0, TAU, 32, Color(col.r, col.g, col.b, 0.25 + 0.15 * sin(_time * 5.0)), 2.0)
	if hover_slot >= 0 and slot_taken[hover_slot] == null:
		var p := slots[hover_slot]
		var ok := commits >= int(d.cost)
		var c := col if ok else Color(1, 0.2, 0.2)
		ghost.draw_circle(p, float(d.radius), Color(c.r, c.g, c.b, 0.12))
		ghost.draw_arc(p, float(d.radius), 0, TAU, 64, Color(c.r, c.g, c.b, 0.7), 2.0)
		var t := Defs.tex(d.tex)
		if t:
			ghost.draw_texture_rect(t, Rect2(p - Vector2(28, 30), Vector2(56, 56)), false, Color(1, 1, 1, 0.55))


# ======================= helpers =======================

func _log(msg: String) -> void:
	if _autoplay:
		print("[%6.1fs] %s" % [_time, msg])


func _sfx(n: StringName, vol := 0.0, jitter := 0.05) -> void:
	var s := get_node_or_null("/root/Sfx")
	if s:
		s.play(n, vol, jitter)


func _take_screenshot() -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute("res://screenshots")
	var p := "res://screenshots/shot_%d.png" % Time.get_ticks_msec()
	img.save_png(p)
	print("SCREENSHOT ", ProjectSettings.globalize_path(p))
	if OS.get_cmdline_user_args().has("--quit-after-shot") or OS.get_cmdline_user_args().has("--quit-at-end"):
		get_tree().quit()


# Simple bot used for automated smoke tests (--autoplay).
var _bot_t := 0.0
func _autoplay_step() -> void:
	_bot_t -= get_process_delta_time()
	if _bot_t > 0.0:
		return
	_bot_t = 0.5
	if phase == Phase.BUILD:
		start_wave()
	for kind in [Defs.TowerKind.FIREWALL, Defs.TowerKind.SANDBOX, Defs.TowerKind.RATE_LIMITER]:
		if commits >= int(Defs.TOWERS[kind].cost) + 20:
			for i in slots.size():
				if slot_taken[i] == null:
					place_tower(kind, i)
					return
	for tw in towers:
		if tw.flipped and tokens > 0 and commits >= Defs.AUTHORIZE_COST:
			authorize()
			return
