class_name Hud
extends CanvasLayer
## All UI, built in code. Emits intent signals; main.gd owns game state.

signal tower_selected(kind: int)
signal authorize_pressed
signal start_wave_pressed
signal level_chosen(path: String)
signal restart_pressed
signal title_pressed

const GREEN := Color(0.35, 1.0, 0.55)
const RED := Color(1.0, 0.25, 0.3)
const GOLD := Color(1.0, 0.82, 0.3)
const CYAN := Color(0.3, 0.9, 1.0)

var font: Font
var root: Control
var top_bar: PanelContainer
var bottom_bar: PanelContainer
var lbl_commits: Label
var lbl_base: Label
var base_bar: ProgressBar
var lbl_wave: Label
var lbl_tokens: Label
var lbl_level: Label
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
var title_levels: VBoxContainer
var end_panel: Control
var end_title: Label
var end_stats: Label
var _banner_tween: Tween


func _ready() -> void:
	layer = 10
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["JetBrains Mono", "Cascadia Mono", "Consolas", "monospace"])
	f.font_weight = 600
	font = f
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var th := Theme.new()
	th.default_font = font
	th.default_font_size = 16
	root.theme = th
	add_child(root)
	_build_overlays()
	_build_top()
	_build_bottom()
	_build_banner()
	_build_title()
	_build_end()


# ---------------- builders ----------------

func _panel_style(bg: Color, border: Color, bw := 1) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(4)
	s.content_margin_left = 10
	s.content_margin_right = 10
	s.content_margin_top = 4
	s.content_margin_bottom = 4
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
	b.add_theme_font_size_override("font_size", 15)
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
	top_bar.add_theme_stylebox_override("panel", _panel_style(Color(0.02, 0.03, 0.06, 0.92), Color(0.2, 0.9, 0.5, 0.4)))
	top_bar.position = Vector2(0, 0)
	top_bar.size = Vector2(1280, 44)
	root.add_child(top_bar)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 28)
	top_bar.add_child(h)
	lbl_commits = _label("◆ 0 commits", 18, GREEN)
	h.add_child(lbl_commits)
	var bb := HBoxContainer.new()
	bb.add_theme_constant_override("separation", 8)
	lbl_base = _label("MAIN 100", 16, Color.WHITE)
	bb.add_child(lbl_base)
	base_bar = ProgressBar.new()
	base_bar.custom_minimum_size = Vector2(160, 14)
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
	lbl_wave = _label("WAVE 0/0", 18, CYAN)
	h.add_child(lbl_wave)
	lbl_tokens = _label("APPROVALS ○○○", 16, GOLD)
	h.add_child(lbl_tokens)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(spacer)
	lbl_level = _label("", 14, Color(0.6, 0.7, 0.8))
	h.add_child(lbl_level)


func _build_bottom() -> void:
	bottom_bar = PanelContainer.new()
	bottom_bar.add_theme_stylebox_override("panel", _panel_style(Color(0.02, 0.03, 0.06, 0.92), Color(0.2, 0.9, 0.5, 0.4)))
	bottom_bar.position = Vector2(0, 644)
	bottom_bar.size = Vector2(1280, 76)
	root.add_child(bottom_bar)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	bottom_bar.add_child(h)
	for k in Defs.TOWERS:
		var d: Dictionary = Defs.TOWERS[k]
		var b := _button("[%s] %s\n%d" % [d.hotkey, d.name, d.cost], d.color, Defs.tex(d.icon))
		b.custom_minimum_size = Vector2(190, 64)
		b.toggle_mode = true
		b.pressed.connect(func() -> void: tower_selected.emit(k))
		b.mouse_entered.connect(func() -> void: set_info("%s — %s. Cost %d." % [d.name, d.desc, d.cost]))
		b.mouse_exited.connect(func() -> void: set_info(""))
		h.add_child(b)
		tower_buttons[k] = b
	btn_authorize = _button("[Q] AUTHORIZE\n%d + 1 approval" % Defs.AUTHORIZE_COST, GOLD, Defs.tex("res://assets/textures/icon_authorize.png"))
	btn_authorize.custom_minimum_size = Vector2(200, 64)
	btn_authorize.pressed.connect(func() -> void: authorize_pressed.emit())
	btn_authorize.mouse_entered.connect(func() -> void: set_info("HUMAN APPROVER — kills every non-boss enemy, 25% to bosses, revokes injected towers."))
	btn_authorize.mouse_exited.connect(func() -> void: set_info(""))
	h.add_child(btn_authorize)
	lbl_info = _label("", 14, Color(0.75, 0.85, 0.9))
	lbl_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_info.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(lbl_info)
	btn_wave = _button("[SPACE]\nSTART WAVE", GREEN)
	btn_wave.custom_minimum_size = Vector2(150, 64)
	btn_wave.pressed.connect(func() -> void: start_wave_pressed.emit())
	h.add_child(btn_wave)


func _build_banner() -> void:
	banner = _label("", 40, Color.WHITE)
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.position = Vector2(0, 230)
	banner.size = Vector2(1280, 60)
	banner.add_theme_constant_override("outline_size", 10)
	banner.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	banner.modulate.a = 0.0
	root.add_child(banner)
	banner_sub = _label("", 18, Color(0.85, 0.9, 1.0))
	banner_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner_sub.position = Vector2(0, 290)
	banner_sub.size = Vector2(1280, 30)
	banner_sub.add_theme_constant_override("outline_size", 6)
	banner_sub.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	banner_sub.modulate.a = 0.0
	root.add_child(banner_sub)
	pause_label = _label("PAUSED  —  [P] to resume", 32, CYAN)
	pause_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pause_label.position = Vector2(0, 340)
	pause_label.size = Vector2(1280, 40)
	pause_label.visible = false
	root.add_child(pause_label)


func _screen_panel() -> Control:
	var c := ColorRect.new()
	c.color = Color(0.01, 0.02, 0.04, 0.88)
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
	var s := _label("You are the orchestrator agent. Defend main from the swarm.\nMid-game, one of your own trusted towers gets prompt-injected.", 18, Color(0.8, 0.9, 1.0))
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(s)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 16)
	v.add_child(gap)
	title_levels = VBoxContainer.new()
	title_levels.alignment = BoxContainer.ALIGNMENT_CENTER
	title_levels.add_theme_constant_override("separation", 8)
	title_levels.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(title_levels)
	var help := _label("1/2/3 pick tower · click slot to build · click tower to upgrade · Q authorize · SPACE next wave · P pause · F11 fullscreen", 14, Color(0.55, 0.65, 0.75))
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
	r.pressed.connect(func() -> void: restart_pressed.emit())
	row.add_child(r)
	var m := _button("LEVEL SELECT", CYAN)
	m.custom_minimum_size = Vector2(220, 50)
	m.pressed.connect(func() -> void: title_pressed.emit())
	row.add_child(m)


# ---------------- public API ----------------

func show_title(levels: Array) -> void:
	for c in title_levels.get_children():
		c.queue_free()
	for entry in levels:
		var b := _button("▶  %s" % entry.name, GREEN)
		b.custom_minimum_size = Vector2(380, 48)
		b.add_theme_font_size_override("font_size", 20)
		var p: String = entry.path
		b.pressed.connect(func() -> void: level_chosen.emit(p))
		title_levels.add_child(b)
	title_panel.visible = true
	end_panel.visible = false
	set_gameplay_visible(false)


func hide_screens() -> void:
	title_panel.visible = false
	end_panel.visible = false
	set_gameplay_visible(true)


func set_gameplay_visible(v: bool) -> void:
	top_bar.visible = v
	bottom_bar.visible = v


func update_state(s: Dictionary) -> void:
	lbl_commits.text = "◆ %d commits" % s.commits
	lbl_base.text = "MAIN %d" % maxi(0, s.base_hp)
	base_bar.max_value = s.base_max
	base_bar.value = s.base_hp
	var fill := base_bar.get_theme_stylebox("fill") as StyleBoxFlat
	fill.bg_color = GREEN.lerp(RED, 1.0 - float(s.base_hp) / float(s.base_max))
	lbl_wave.text = "WAVE %d/%d" % [s.wave, s.waves]
	var tk := ""
	for i in Defs.TOKEN_CAP:
		tk += "●" if i < s.tokens else "○"
	lbl_tokens.text = "APPROVALS " + tk
	lbl_level.text = s.level_name
	for k in tower_buttons:
		var b: Button = tower_buttons[k]
		b.disabled = s.commits < Defs.TOWERS[k].cost
		b.set_pressed_no_signal(s.selected == k)
	btn_authorize.disabled = s.commits < Defs.AUTHORIZE_COST or s.tokens < 1
	btn_wave.disabled = not s.can_start
	btn_wave.text = "[SPACE]\nSTART WAVE %d" % (s.wave + 1) if s.can_start else "[SPACE]\nWAVE LIVE"


func set_info(t: String) -> void:
	lbl_info.text = t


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


func set_alarm(level: float) -> void:
	alarm_tint.color.a = level


func set_paused(p: bool) -> void:
	pause_label.visible = p


func show_end(won: bool, stats: Dictionary) -> void:
	end_title.text = "MAIN BRANCH DEFENDED" if won else "PRODUCTION DOWN"
	end_title.add_theme_color_override("font_color", Color(0.5, 1.6, 0.8) if won else Color(1.6, 0.3, 0.3))
	var inj := "not triggered"
	if stats.injected:
		inj = "CONTAINED ✓" if stats.contained else "NOT CONTAINED ✗"
	end_stats.text = "commits earned  %d\ntowers built  %d\nbugs squashed  %d\nwaves survived  %d\nprompt injection  %s" % [stats.commits_earned, stats.towers_built, stats.kills, stats.waves_survived, inj]
	end_panel.visible = true
	end_panel.modulate.a = 0.0
	create_tween().tween_property(end_panel, "modulate:a", 1.0, 0.6)


func _sfx(n: StringName) -> void:
	var s := get_node_or_null("/root/Sfx")
	if s:
		s.play(n)
