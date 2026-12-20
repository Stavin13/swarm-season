# THE CONTRACT. Shared by both people; change only by agreement.
# Autoload "Events" (project.godot). Emit: Events.enemy_killed.emit("bug", pos)
# Listen: Events.enemy_killed.connect(_on_enemy_killed)
extends Node

# gameplay -> presentation
signal enemy_hit(pos: Vector2, dmg: int)
signal enemy_killed(type: String, pos: Vector2)
signal base_hit(dmg: int, hp_left: int)
signal commits_changed(total: int)
signal tokens_changed(count: int)
signal wave_started(n: int, title: String)
signal wave_cleared(n: int)
signal tower_placed(type: String, pos: Vector2)
signal tower_flipped(pos: Vector2)
signal injection_pending()
signal injection_contained()
signal emp_pulse(pos: Vector2, radius: float)
signal nuke_fired()
signal game_over(won: bool, commits: int, towers: int, contained: bool)

# presentation -> gameplay (the only reverse direction)
signal authorize_pressed()
signal tower_selected(type: String)
signal restart_pressed()
