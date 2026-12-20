# Owner: B (presentation). HUD, banners, screens.
extends CanvasLayer

# Debug: fire fake signals so B never waits on A. Remove before demo build.
func _unhandled_input(e: InputEvent) -> void:
	if not (e is InputEventKey and e.pressed): return
	var c := Vector2(640, 360)
	match e.keycode:
		KEY_F1: Events.tower_flipped.emit(c)
		KEY_F2: Events.enemy_killed.emit("bug", c)
		KEY_F3: Events.wave_started.emit(3, "WAVE 3 — REGRESSIONS INCOMING")
		KEY_F4: Events.base_hit.emit(10, 90)
		KEY_F5: Events.injection_pending.emit()
		KEY_F6: Events.nuke_fired.emit()
