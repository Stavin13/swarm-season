# Owner: B (presentation). HUD, banners, screens, juice.
# Listens to Events (never edits gameplay state) and reads World's public fields
# read-only for per-frame values the contract does not carry (positions, cooldowns).
# Reverse direction goes through Events: tower_selected, authorize_pressed, restart_pressed.
# SPACE (start wave) and P (pause) are World's keys; the on-screen buttons call
# World's public gameplay method start_wave() directly since the contract has no signal for it.
extends CanvasLayer

const GREEN := Color(0.35, 1.0, 0.55)
const RED := Color(1.0, 0.25, 0.3)
const GOLD := Color(1.0, 0.82, 0.3)
const CYAN := Color(0.3, 0.9, 1.0)

static var _title_seen := false
static var _auto_restart_done := false

var world: Node2D
var consts := {}
var stage_layer: CanvasLayer
var stage: FxStage
var fx: FxParticles
var backdrop_layer: CanvasLayer
var fx_layer: CanvasLayer

var root: Control
var top_bar: PanelContainer
var bottom_bar: PanelContainer
var lbl_commits: Label
var lbl_base: Label
var base_bar: ProgressBar
var lbl_wave: Label
var lbl_tokens: Label
var lbl_info: Label
var tower_buttons := {}
var btn_authorize: Button
var btn_wave: Button
var banner: Label
var banner_sub: Label
var red_flash: ColorRect
var white_flash: ColorRect
var alarm_tint: ColorRect
var pause_label: Label
var title_panel: Control
var end_panel: Control
var end_title: Label
var end_stats: Label
var _banner_tween: Tween
var _last_info := ""

# juice + presentation-side stats
var _time := 0.0
var shake := 0.0
var _kills := 0
var _horses_seen := 0
var _steals_seen := 0
var _hp_pulse := {}             # honeypot cell -> last seen pulse_t
var _waves_survived := 0
var _injected := false
var _contained := false
var _last_flipped := Vector2(640, 360)
var _contained_at := -100.0
var _over := false

# Dev flags (after `--`): --autoplay --speed=N --screenshot=SEC --quit-after-shot --quit-at-end
var _autoplay := false
var _shot_at := -1.0
var _shot_quit := false
var _quit_at_end := false
var _skip_title := false
var _hover_at := Vector2.INF
var _auto_restart := false
var _spawn_type := ""
var _shot_done := false
var _real_t0 := 0
var _bot_t := 0.0


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	if get_parent() and get_parent().has_node("World"):
		world = get_parent().get_node("World") as Node2D
	if world:
		consts = world.get_script().get_script_constant_map()

	_setup_glow()
	_setup_layers()
	_connect_events()

	var f := SystemFont.new()
	f.font_names = PackedStringArray(["JetBrains Mono", "Cascadia Mono", "Consolas", "monospace"])
	f.font_weight = 600
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var th := Theme.new()
	th.default_font = f
	th.default_font_size = 16
	root.theme = th
	add_child(root)
	_build_overlays()
	_build_top()
	_build_bottom()
	_build_banner()
	_build_title()
	_build_end()

	_parse_args()
	if _auto_restart and _auto_restart_done:
		print("RESTART OK wave=%d in_wave=%s over=%s commits=%d hp=%d" % [world.wave, world.in_wave, world.over, world.commits, world.base_hp])
		get_tree().quit.call_deferred()
		return
	if _title_seen or _autoplay or _skip_title:
		title_panel.visible = false
		set_gameplay_visible(true)
	else:
		show_title()
	if _spawn_type != "" and world and is_instance_valid(world) and world.has_method("spawn"):
		world.spawn(_spawn_type)


func _parse_args() -> void:
	_real_t0 = Time.get_ticks_msec()
	for a in OS.get_cmdline_user_args():
		if a == "--autoplay":
			_autoplay = true
		elif a == "--quit-after-shot":
			_shot_quit = true
		elif a == "--quit-at-end":
			_quit_at_end = true
		elif a == "--skip-title":
			_skip_title = true
		elif a == "--auto-restart":
			_auto_restart = true
		elif a.begins_with("--spawn="):
			_spawn_type = a.trim_prefix("--spawn=")
		elif a.begins_with("--hover="):
			var xy := a.trim_prefix("--hover=").split(",")
			if xy.size() == 2:
				_hover_at = Vector2(float(xy[0]), float(xy[1]))
		elif a.begins_with("--speed="):
			Engine.time_scale = float(a.trim_prefix("--speed="))
		elif a.begins_with("--screenshot="):
			_shot_at = float(a.trim_prefix("--screenshot="))


func _setup_glow() -> void:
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


func _setup_layers() -> void:
	backdrop_layer = CanvasLayer.new()
	backdrop_layer.layer = -2
	add_child(backdrop_layer)
	backdrop_layer.add_child(FxBackdrop.new())

	stage_layer = CanvasLayer.new()
	stage_layer.layer = 1
	add_child(stage_layer)
	stage = FxStage.new()
	stage_layer.add_child(stage)
	stage.setup(world)

	fx_layer = CanvasLayer.new()
	fx_layer.layer = 2
	add_child(fx_layer)
	fx = FxParticles.new()
	fx_layer.add_child(fx)


# ======================= events =======================

func _connect_events() -> void:
	Events.enemy_hit.connect(_on_enemy_hit)
	Events.enemy_killed.connect(_on_enemy_killed)
	Events.base_hit.connect(_on_base_hit)
	Events.commits_changed.connect(_on_commits_changed)
	Events.tokens_changed.connect(_on_tokens_changed)
	Events.wave_started.connect(_on_wave_started)
	Events.wave_cleared.connect(_on_wave_cleared)
	Events.tower_placed.connect(_on_tower_placed)
	Events.tower_flipped.connect(_on_tower_flipped)
	Events.injection_pending.connect(_on_injection_pending)
	Events.injection_contained.connect(_on_injection_contained)
	Events.emp_pulse.connect(_on_emp_pulse)
	Events.nuke_fired.connect(_on_nuke_fired)
	Events.game_over.connect(_on_game_over)


func _base_pos() -> Vector2:
	if world and world.path.size() > 0:
		return world.path[world.path.size() - 1]
	return Vector2(1212, 540)


func _tower_color(type: String) -> Color:
	return ((consts.get("TOWERS", {}) as Dictionary).get(type, {}) as Dictionary).get("color", Color.WHITE)


func _enemy_color(type: String) -> Color:
	return (FxAssets.ENEMIES.get(type, FxAssets.ENEMIES["bug"]) as Dictionary).color


func _enemy_reward(type: String) -> int:
	return int((((consts.get("ENEMIES", {}) as Dictionary).get(type, {}) as Dictionary)).get("reward", 0))


func _on_enemy_hit(pos: Vector2, dmg: int) -> void:
	if fx == null or dmg <= 0:
		return
	fx.text(pos + Vector2(-6, -16), str(dmg), Color(1.6, 1.3, 0.5), 13 if dmg < 25 else 17)


func _on_enemy_killed(type: String, pos: Vector2) -> void:
	_kills += 1
	var col := _enemy_color(type)
	var big := type == "boss" or type == "jensin"
	var n := 34 if big else (10 if type == "swarmlet" else 17)
	fx.burst(pos, col * Color(1.6, 1.6, 1.6, 1.0), n, 200.0, 3.0 if type == "swarmlet" else 5.0, 0.6)
	fx.ring(pos, Color(col.r * 1.6, col.g * 1.6, col.b * 1.6, 0.8), 4.0, 26.0 + n, 0.3, 2.0)
	var reward := _enemy_reward(type)
	if reward > 0:
		fx.text(pos + Vector2(-8, -14), "+%d" % reward, Color(0.5, 1.8, 0.7), 14)
	shake = maxf(shake, 30.0 if big else 2.0)
	if big:
		fx.burst(pos, Color(2.0, 0.5, 1.8), 150, 400, 8, 1.4)
		fx.ring(pos, Color(2.0, 0.5, 1.8), 20, 420, 1.0, 6)
		_sfx(&"boom")
	else:
		_sfx(&"kill", -6.0, 0.2)


func _on_base_hit(dmg: int, hp_left: int) -> void:
	flash_red(0.18 + 0.03 * dmg)
	shake = maxf(shake, 4.0 + dmg)
	var bp := _base_pos()
	fx.burst(bp, Color(2.0, 0.3, 0.3), 10 + dmg * 3, 180, 5, 0.5)
	fx.text(bp + Vector2(-10, -52), "-%d" % dmg, Color(2.0, 0.4, 0.4), 22)
	_sfx(&"hit")


func _on_commits_changed(_total: int) -> void:
	pass  # polled every frame in _update_state()


func _on_tokens_changed(_count: int) -> void:
	pass  # polled every frame in _update_state()


func _log_event(msg: String) -> void:
	if _autoplay:
		print("[%6.1fs] %s" % [_time, msg])


func _on_wave_started(_n: int, title: String) -> void:
	_log_event("wave %d start | %s" % [_n, title])
	title_panel.visible = false
	set_gameplay_visible(true)
	var main := title
	var sub := ""
	var sep := title.find(" — ")
	if sep >= 0:
		main = title.substr(0, sep)
		sub = title.substr(sep + 3)
	show_banner(main, CYAN, sub, 2.2)
	_sfx(&"wave")


func _on_wave_cleared(n: int) -> void:
	_log_event("wave %d cleared, kills=%d" % [n, _kills])
	_waves_survived = maxi(_waves_survived, n)
	var bonus := int(consts.get("WAVE_BONUS", 15) as int) + int(consts.get("WAVE_BONUS_STEP", 8) as int) * n
	show_banner("WAVE %d CLEARED" % n, GREEN, "+%d commits · +1 approval · SPACE for next wave" % bonus, 1.8)
	_sfx(&"wave", -6.0)


func _on_tower_placed(type: String, pos: Vector2) -> void:
	var col := _tower_color(type)
	fx.burst(pos, col * Color(1.5, 1.5, 1.5, 1.0), 24, 180, 5, 0.5)
	fx.ring(pos, Color(col.r * 1.5, col.g * 1.5, col.b * 1.5, 1.0), 10, 62, 0.4, 3.0)
	_sfx(&"place")


func _on_tower_flipped(pos: Vector2) -> void:
	_log_event("FLIP at %s" % str(pos))
	_injected = true
	_last_flipped = pos
	shake = maxf(shake, 18.0)
	fx.burst(pos, Color(2.0, 0.2, 0.2), 60, 260, 6, 0.9)
	fx.ring(pos, Color(2.0, 0.2, 0.2), 10, 220, 0.8, 5)
	show_banner("PROMPT INJECTION DETECTED", RED, "a trusted tower turned — valid credentials, unverified authority", 3.2)
	flash_red(0.5)
	_sfx(&"alarm")


func _on_injection_pending() -> void:
	show_banner("INJECTION PENDING", RED, "the next tower you place is compromised", 3.0)
	_sfx(&"alarm")


func _on_injection_contained() -> void:
	if _contained:
		return
	_log_event("CONTAINED")
	_contained = true
	_contained_at = _time
	fx.burst(_last_flipped, Color(2.0, 0.3, 0.3), 80, 300, 7, 1.0)
	fx.burst(_last_flipped, Color(1.5, 1.5, 1.5), 30, 200, 4, 0.6)
	fx.ring(_last_flipped, Color(1.6, 1.6, 1.6), 10, 170, 0.6, 4)
	shake = maxf(shake, 14.0)
	show_banner("AUTHORITY REVOKED", GREEN, "trust rebuilt — injected tower contained", 2.6)
	_sfx(&"boom")


func _on_emp_pulse(pos: Vector2, radius: float) -> void:
	fx.ring(pos, Color(0.6, 0.8, 2.0), 10, radius, 0.5, 4)
	fx.burst(pos, Color(0.6, 0.8, 2.0), 16, 200, 3, 0.4)
	shake = maxf(shake, 3.0)
	_sfx(&"emp", -2.0)


func _on_nuke_fired() -> void:
	flash_white(0.9)
	shake = maxf(shake, 26.0)
	fx.ring(_base_pos(), Color(2.0, 1.7, 0.6), 20, 1400, 1.0, 8)
	fx.burst(_base_pos(), Color(2.0, 1.7, 0.6), 50, 380, 6, 0.9)
	_sfx(&"boom")
	# World emits injection_contained before nuke_fired, so don't stomp that banner.
	if _time - _contained_at > 0.3:
		show_banner("HUMAN APPROVAL GRANTED", GOLD, "", 1.6)


func _on_game_over(won: bool, commits_earned: int, towers_built: int, contained: bool) -> void:
	_log_event("GAME OVER won=%s commits_earned=%d towers=%d contained=%s kills=%d waves=%d" % [won, commits_earned, towers_built, contained, _kills, _waves_survived])
	_over = true
	if not won:
		shake = 30.0
		flash_red(0.8)
		fx.burst(_base_pos(), Color(2.0, 0.2, 0.2), 200, 500, 8, 1.6)
		_sfx(&"gameover")
	else:
		_sfx(&"win")
	await get_tree().create_timer(1.2).timeout
	if not _over:
		return
	_show_end(won, commits_earned, towers_built, contained)
	if _auto_restart and not _auto_restart_done:
		_auto_restart_done = true
		await get_tree().create_timer(0.4).timeout
		Events.restart_pressed.emit()
		return
	if _quit_at_end:
		await get_tree().create_timer(0.5).timeout
		get_tree().quit()


func _take_screenshot() -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://screenshots"))
	var p := "res://screenshots/shot_%d.png" % Time.get_ticks_msec()
	img.save_png(p)
	print("SCREENSHOT ", ProjectSettings.globalize_path(p))
	if _shot_quit:
		get_tree().quit()


# Headless-friendly bot for smoke runs (--autoplay). Uses only public surfaces.
func _autoplay_step(delta: float) -> void:
	_bot_t -= delta
	if _bot_t > 0.0 or world.over:
		return
	_bot_t = 0.4
	if title_panel.visible:
		_begin_game()
	for t in world.towers.values():
		if t.flipped and world.tokens > 0 and world.commits >= int(consts.get("AUTHORIZE_COST", 150)):
			Events.authorize_pressed.emit()
			return
	if not world.in_wave and world.wave < int((consts.get("WAVES", []) as Array).size()):
		world.start_wave()
		return
	var defs: Dictionary = consts.get("TOWERS", {})
	# Make sure the smoke bot tries the Honeypot early (one bait tower), then builds the usual mix.
	var order := ["firewall", "honeypot", "sandbox", "ratelimiter"]
	var honey_count := 0
	for t in world.towers.values():
		if t.type == "honeypot":
			honey_count += 1
	if honey_count == 0 and world.wave >= 2 and world.commits >= int((defs.get("honeypot", {}) as Dictionary).get("cost", 90)) + 20:
		order = ["honeypot", "firewall", "sandbox", "ratelimiter"]
	for type in order:
		var cost := int((defs.get(type, {}) as Dictionary).get("cost", 0))
		if world.commits < cost + 20:
			continue
		var cols := int(consts.get("COLS", 12))
		var rows := int(consts.get("ROWS", 7))
		for y in rows:
			for x in cols:
				var c := Vector2i(x, y)
				if world.can_place(c):
					Events.tower_selected.emit(type)
					world.click(c)
					return


# ======================= per-frame =======================

func _process(delta: float) -> void:
	_time += delta
	if _shot_at >= 0.0 and not _shot_done and (Time.get_ticks_msec() - _real_t0) / 1000.0 >= _shot_at:
		_shot_done = true
		_take_screenshot()
	if _autoplay and world and is_instance_valid(world):
		_autoplay_step(delta)
	if _hover_at != Vector2.INF:
		Input.warp_mouse(_hover_at)
		_hover_at = Vector2.INF
	shake = move_toward(shake, 0.0, 60.0 * delta)
	var off := Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * shake if shake > 0.1 else Vector2.ZERO
	if stage_layer:
		stage_layer.offset = off
	if fx_layer:
		fx_layer.offset = off
	if world == null or not is_instance_valid(world):
		return
	var paused := get_tree().paused
	var playing := not _over and not paused and not title_panel.visible
	pause_label.visible = paused and not _over and not title_panel.visible

	var any_flipped := false
	for t in world.towers.values():
		if t.flipped:
			any_flipped = true
	if any_flipped and not _over:
		alarm_tint.color.a = 0.06 + 0.05 * sin(_time * 6.0)
	else:
		alarm_tint.color.a = move_toward(alarm_tint.color.a, 0.0, delta * 0.6)

	_poll_horses()
	_poll_steals()
	_poll_honeypots()
	_update_state(paused)
	_update_info(playing)


# Jensin's GPU chips lift off from the base and fly to her; call each theft out.
func _poll_steals() -> void:
	var cur: int = world.steals.size()
	if cur > _steals_seen:
		var bp := _base_pos()
		for i in range(_steals_seen, cur):
			fx.ring(bp, Color(1.6, 1.05, 0.35), 12, 110, 0.4, 3.0)
			fx.burst(bp, Color(1.6, 1.05, 0.35), 14, 150, 4, 0.45)
			fx.text(bp + Vector2(-64, -74), "GPU STOLEN!", Color(1.7, 1.05, 0.4), 17)
			_sfx(&"lock", -2.0, 0.1)
	_steals_seen = cur


# A Honeypot "springs" when its pulse_t jumps up: add punch, ring and sound.
func _poll_honeypots() -> void:
	for t in world.towers.values():
		if t.type != "honeypot":
			continue
		var prev: float = float(_hp_pulse.get(t.cell, 0.0))
		var cur: float = float(t.pulse_t)
		if cur > prev + 0.05:
			var col := Color(1.0, 0.45, 0.75)
			fx.burst(t.pos, Color(col.r * 1.6, col.g * 1.4, col.b * 1.6), 22, 190, 5, 0.5)
			fx.text(t.pos + Vector2(-34, -44), "SPRUNG!", Color(1.6, 0.7, 1.2), 15)
			shake = maxf(shake, 5.0)
			_sfx(&"boom", -9.0, 0.1)
		_hp_pulse[t.cell] = cur


# World exposes its thrown horses read-only; announce each new throw.
func _poll_horses() -> void:
	var cur: int = world.horses.size()
	if cur > _horses_seen:
		for i in range(_horses_seen, cur):
			var h: Dictionary = world.horses[i]
			fx.ring(h.from, Color(1.0, 0.65, 0.3), 8, 74, 0.35, 3.0)
			fx.text(h.from + Vector2(-26, -38), "HORSE!", Color(1.6, 0.9, 0.4), 16)
			_sfx(&"whoosh", -2.0, 0.1)
	_horses_seen = cur


func _update_state(paused: bool) -> void:
	var commits: int = world.commits
	var hp: int = world.base_hp
	var tokens: int = world.tokens
	var wave: int = world.wave
	var waves := int((consts.get("WAVES", []) as Array).size())
	if waves <= 0:
		waves = 6
	var in_wave: bool = world.in_wave
	var over: bool = world.over
	var selected: String = world.selected
	var blocked := paused or over

	lbl_commits.text = "◆ %d commits" % commits
	lbl_base.text = "GPUs %d" % maxi(0, hp)
	base_bar.max_value = 100
	base_bar.value = hp
	var fill := base_bar.get_theme_stylebox("fill") as StyleBoxFlat
	fill.bg_color = GREEN.lerp(RED, 1.0 - clampf(float(hp) / 100.0, 0.0, 1.0))
	var shown_wave := clampi(wave if in_wave else wave + 1, 1, waves)
	lbl_wave.text = "WAVE %d/%d" % [shown_wave, waves]
	var tk := ""
	var token_cap := int(consts.get("TOKEN_CAP", 3))
	for i in token_cap:
		tk += "●" if i < tokens else "○"
	lbl_tokens.text = "APPROVALS " + tk

	var defs: Dictionary = consts.get("TOWERS", {})
	for type in tower_buttons:
		var b: Button = tower_buttons[type]
		var cost := int((defs.get(type, {}) as Dictionary).get("cost", 0))
		b.disabled = blocked or commits < cost
		b.set_pressed_no_signal(selected == type)
	var auth_cost := int(consts.get("AUTHORIZE_COST", 150))
	btn_authorize.disabled = blocked or commits < auth_cost or tokens < 1
	var can_start := not in_wave and not over and wave < waves
	btn_wave.disabled = blocked or not can_start
	btn_wave.text = "[SPACE] START WAVE %d" % (wave + 1) if can_start else ("[SPACE] WAVE %d LIVE" % wave if in_wave else "[SPACE] ALL WAVES DONE")


func _update_info(playing: bool) -> void:
	var txt := ""
	if playing:
		txt = _hover_text()
	if txt != _last_info:
		_last_info = txt
		lbl_info.text = txt


func _hover_text() -> String:
	var c: Vector2i = world.to_cell(get_viewport().get_mouse_position())
	var defs: Dictionary = consts.get("TOWERS", {})
	if world.towers.has(c):
		var t: Dictionary = world.towers[c]
		var td: Dictionary = defs.get(t.type, {})
		var tname := String(td.get("name", t.type))
		if t.flipped:
			return "COMPROMISED %s — contain it: AUTHORIZE, or trap + burn it." % tname
		if int(t.level) < 3:
			var cost := int(td.get("cost", 0)) * 0.6 * int(t.level)
			return "%s L%d — click to upgrade (%d commits)." % [tname, int(t.level), cost]
		return "%s L%d — max level." % [tname, int(t.level)]
	if world.can_place(c):
		var sel: String = world.selected
		if defs.has(sel):
			var sd: Dictionary = defs[sel]
			var cost := int(sd.get("cost", 0))
			if world.commits < cost:
				return "Not enough commits for %s (%d)." % [String(sd.get("name", sel)), cost]
			return "Placing %s (%d commits) — click to build." % [String(sd.get("name", sel)), cost]
	return "1/2/3/4 tower · click near lane to build · click tower to upgrade"


# ======================= builders =======================

func _panel_style(bg: Color, border: Color, bw := 1) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(4)
	s.content_margin_left = 10
	s.content_margin_right = 10
	s.content_margin_top = 3
	s.content_margin_bottom = 3
	return s


func _label(text: String, size := 16, color := Color.WHITE) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _button(text: String, accent: Color, icon: Texture2D = null) -> Button:
	var b := Button.new()
	b.text = text
	b.icon = icon
	b.expand_icon = false
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_stylebox_override("normal", _panel_style(Color(0.05, 0.07, 0.12, 0.95), accent * Color(1, 1, 1, 0.6)))
	b.add_theme_stylebox_override("hover", _panel_style(Color(0.08, 0.12, 0.2, 0.95), accent, 2))
	b.add_theme_stylebox_override("pressed", _panel_style(accent * Color(0.4, 0.4, 0.4, 1), accent, 2))
	b.add_theme_stylebox_override("disabled", _panel_style(Color(0.04, 0.04, 0.06, 0.9), Color(0.25, 0.25, 0.3)))
	b.add_theme_color_override("font_color", accent.lerp(Color.WHITE, 0.3))
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_disabled_color", Color(0.4, 0.4, 0.45))
	b.add_theme_font_size_override("font_size", 13)
	b.add_theme_constant_override("icon_max_width", 24)
	b.add_theme_constant_override("h_separation", 6)
	b.pressed.connect(func() -> void: _sfx(&"click"))
	return b


func _full_rect(color: Color) -> ColorRect:
	var r := ColorRect.new()
	r.color = color
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(r)
	return r


func _build_overlays() -> void:
	alarm_tint = _full_rect(Color(1, 0, 0, 0))
	red_flash = _full_rect(Color(1, 0, 0, 0))
	white_flash = _full_rect(Color(1, 1, 1, 0))


func _build_top() -> void:
	top_bar = PanelContainer.new()
	top_bar.add_theme_stylebox_override("panel", _panel_style(Color(0.02, 0.03, 0.06, 0.96), Color(0.2, 0.9, 0.5, 0.4)))
	top_bar.position = Vector2(0, 0)
	top_bar.size = Vector2(1280, 44)
	root.add_child(top_bar)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 18)
	top_bar.add_child(h)
	lbl_commits = _label("◆ 0 commits", 18, GREEN)
	h.add_child(lbl_commits)
	var bb := HBoxContainer.new()
	bb.add_theme_constant_override("separation", 8)
	lbl_base = _label("GPUs 100", 16, Color.WHITE)
	bb.add_child(lbl_base)
	base_bar = ProgressBar.new()
	base_bar.custom_minimum_size = Vector2(170, 14)
	base_bar.show_percentage = false
	base_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var fill := StyleBoxFlat.new()
	fill.bg_color = GREEN
	fill.set_corner_radius_all(3)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.1, 0.1, 0.12)
	bg.set_corner_radius_all(3)
	base_bar.add_theme_stylebox_override("fill", fill)
	base_bar.add_theme_stylebox_override("background", bg)
	base_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bb.add_child(base_bar)
	h.add_child(bb)
	lbl_wave = _label("WAVE 1/6", 18, CYAN)
	h.add_child(lbl_wave)
	lbl_tokens = _label("APPROVALS ●●○", 16, GOLD)
	h.add_child(lbl_tokens)
	lbl_info = _label("", 12, Color(0.75, 0.85, 0.9))
	lbl_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_info.max_lines_visible = 2
	lbl_info.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(lbl_info)


func _build_bottom() -> void:
	bottom_bar = PanelContainer.new()
	bottom_bar.add_theme_stylebox_override("panel", _panel_style(Color(0.02, 0.03, 0.06, 0.96), Color(0.2, 0.9, 0.5, 0.4)))
	bottom_bar.position = Vector2(0, 674)
	bottom_bar.size = Vector2(1280, 46)
	root.add_child(bottom_bar)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	bottom_bar.add_child(h)
	var defs: Dictionary = consts.get("TOWERS", {})
	for type in FxAssets.TOWER_ORDER:
		var meta: Dictionary = FxAssets.TOWERS[type]
		var cost := int((defs.get(type, {}) as Dictionary).get("cost", 0))
		var accent := _tower_color(type)
		var b := _button("[%s] %s %d" % [meta.hotkey, meta.name, cost], accent, FxAssets.tex(meta.icon))
		b.custom_minimum_size = Vector2(158, 38)
		b.toggle_mode = true
		b.pressed.connect(func() -> void: Events.tower_selected.emit(type))
		b.mouse_entered.connect(func() -> void: _set_info_preview("%s  %s Cost %d commits." % [meta.name, meta.desc, cost]))
		b.mouse_exited.connect(func() -> void: _clear_info_preview())
		h.add_child(b)
		tower_buttons[type] = b
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(spacer)
	btn_authorize = _button("[Q] AUTHORIZE %d + 1●" % int(consts.get("AUTHORIZE_COST", 150)), GOLD, FxAssets.tex("icon_authorize.png"))
	btn_authorize.custom_minimum_size = Vector2(206, 38)
	btn_authorize.pressed.connect(func() -> void: Events.authorize_pressed.emit())
	btn_authorize.mouse_entered.connect(func() -> void: _set_info_preview("HUMAN APPROVER — kills every non-boss enemy, 25% to bosses, revokes injected towers, swats horses + returns stolen GPU chips."))
	btn_authorize.mouse_exited.connect(func() -> void: _clear_info_preview())
	h.add_child(btn_authorize)
	btn_wave = _button("[SPACE] START WAVE 1", GREEN)
	btn_wave.custom_minimum_size = Vector2(172, 38)
	btn_wave.pressed.connect(_on_wave_button)
	h.add_child(btn_wave)


func _build_banner() -> void:
	banner = _label("", 40, Color.WHITE)
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.position = Vector2(0, 228)
	banner.size = Vector2(1280, 60)
	banner.add_theme_constant_override("outline_size", 10)
	banner.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	banner.modulate.a = 0.0
	root.add_child(banner)
	banner_sub = _label("", 18, Color(0.85, 0.9, 1.0))
	banner_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner_sub.position = Vector2(0, 288)
	banner_sub.size = Vector2(1280, 30)
	banner_sub.add_theme_constant_override("outline_size", 6)
	banner_sub.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	banner_sub.modulate.a = 0.0
	root.add_child(banner_sub)
	pause_label = _label("PAUSED  —  [P] to resume", 32, CYAN)
	pause_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pause_label.position = Vector2(0, 340)
	pause_label.size = Vector2(1280, 40)
	pause_label.add_theme_constant_override("outline_size", 8)
	pause_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	pause_label.visible = false
	root.add_child(pause_label)


func _screen_panel() -> Control:
	var c := ColorRect.new()
	c.color = Color(0.012, 0.018, 0.035, 1.0)
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(c)
	return c


func _build_title() -> void:
	title_panel = _screen_panel()
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.add_theme_constant_override("separation", 14)
	title_panel.add_child(v)
	var t := _label("SWARM SEASON", 72, Color(0.5, 1.6, 0.8))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var pitch := _label("You are the orchestrator agent. Your GPUs are your health — defend them from the swarm.\nMid-game, one of your own trusted towers gets prompt-injected —\nvalid credentials, unverified authority.", 18, Color(0.8, 0.9, 1.0))
	pitch.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(pitch)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 14)
	v.add_child(gap)
	var start := _button("▶  ENTER THE CODEBASE", GREEN)
	start.custom_minimum_size = Vector2(360, 52)
	start.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	start.add_theme_font_size_override("font_size", 20)
	start.pressed.connect(_begin_game)
	v.add_child(start)
	var help := _label("1/2/3/4 pick tower · click a cell next to the lane to build · click a tower to upgrade\nQ authorize · SPACE next wave · P pause · F11 fullscreen", 14, Color(0.55, 0.65, 0.75))
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(help)


func _build_end() -> void:
	end_panel = _screen_panel()
	end_panel.visible = false
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.add_theme_constant_override("separation", 18)
	end_panel.add_child(v)
	end_title = _label("", 64, GREEN)
	end_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(end_title)
	end_stats = _label("", 20, Color(0.85, 0.9, 1.0))
	end_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(end_stats)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 20)
	v.add_child(row)
	var r := _button("RESTART  [R]", GREEN)
	r.custom_minimum_size = Vector2(220, 50)
	r.pressed.connect(func() -> void: Events.restart_pressed.emit())
	row.add_child(r)
	var q := _button("QUIT", CYAN)
	q.custom_minimum_size = Vector2(160, 50)
	q.pressed.connect(func() -> void: get_tree().quit())
	row.add_child(q)


# ======================= public-ish =======================

func show_title() -> void:
	title_panel.visible = true
	end_panel.visible = false
	set_gameplay_visible(false)
	_last_info = ""
	lbl_info.text = ""


func _begin_game() -> void:
	_title_seen = true
	title_panel.visible = false
	set_gameplay_visible(true)


func set_gameplay_visible(v: bool) -> void:
	top_bar.visible = v
	bottom_bar.visible = v


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F11:
		var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)


func _on_wave_button() -> void:
	if world and world.has_method("start_wave"):
		world.start_wave()


func _set_info_preview(t: String) -> void:
	lbl_info.text = t
	_last_info = t


func _clear_info_preview() -> void:
	_last_info = "__dirty__"  # force the poller to rewrite the line next frame


func show_banner(text: String, color := Color.WHITE, sub := "", hold := 2.2) -> void:
	if _banner_tween:
		_banner_tween.kill()
	banner.text = text
	banner.add_theme_color_override("font_color", color)
	banner_sub.text = sub
	banner.position.x = -300
	banner.modulate.a = 0.0
	banner_sub.modulate.a = 0.0
	_banner_tween = create_tween()
	_banner_tween.set_parallel(true)
	_banner_tween.tween_property(banner, "position:x", 0.0, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_banner_tween.tween_property(banner, "modulate:a", 1.0, 0.2)
	_banner_tween.tween_property(banner_sub, "modulate:a", 1.0, 0.3).set_delay(0.15)
	_banner_tween.chain().tween_interval(hold)
	_banner_tween.chain().set_parallel(true)
	_banner_tween.tween_property(banner, "modulate:a", 0.0, 0.4)
	_banner_tween.tween_property(banner_sub, "modulate:a", 0.0, 0.4)


func flash_red(strength := 0.35) -> void:
	red_flash.color.a = strength
	create_tween().tween_property(red_flash, "color:a", 0.0, 0.35)


func flash_white(strength := 0.9) -> void:
	white_flash.color.a = strength
	create_tween().tween_property(white_flash, "color:a", 0.0, 0.6)


func _show_end(won: bool, commits_earned: int, towers_built: int, contained: bool) -> void:
	set_gameplay_visible(false)
	end_title.text = "MAIN BRANCH DEFENDED" if won else "PRODUCTION DOWN"
	end_title.add_theme_color_override("font_color", Color(0.5, 1.6, 0.8) if won else Color(1.6, 0.3, 0.3))
	var inj := "not triggered"
	if _injected:
		inj = "CONTAINED ✓" if (contained or _contained) else "NOT CONTAINED ✗"
	var gpus_left: int = maxi(0, world.base_hp) if (world and is_instance_valid(world)) else 0
	end_stats.text = "commits earned  %d\ntowers built  %d\nenemies squashed  %d\nwaves survived  %d\nGPUs left  %d\nprompt injection  %s" % [commits_earned, towers_built, _kills, _waves_survived, gpus_left, inj]
	end_panel.visible = true
	end_panel.modulate.a = 0.0
	create_tween().tween_property(end_panel, "modulate:a", 1.0, 0.6)


func _sfx(n: StringName, vol := 0.0, jitter := 0.05) -> void:
	var s := get_node_or_null("/root/Sfx")
	if s:
		s.play(n, vol, jitter)
