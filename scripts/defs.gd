class_name Defs
extends RefCounted
## Central stat tables. Tune balance here.

enum EnemyKind { BUG, REGRESSION, VAMPIRE, BOSS }
enum TowerKind { FIREWALL, RATE_LIMITER, SANDBOX }

const PLAYFIELD := Rect2(0, 44, 1280, 600)  # area between the HUD bars

const ENEMIES := {
	EnemyKind.BUG: {
		"name": "Bug Swarm", "hp": 14.0, "speed": 55.0, "reward": 4, "damage": 1,
		"radius": 11.0, "size": 32.0, "color": Color(0.35, 1.0, 0.45),
		"tex": "res://assets/textures/enemies/bug.png",
	},
	EnemyKind.REGRESSION: {
		"name": "Regression", "hp": 30.0, "speed": 105.0, "reward": 8, "damage": 2,
		"radius": 13.0, "size": 40.0, "color": Color(1.0, 0.9, 0.2),
		"tex": "res://assets/textures/enemies/regression.png",
	},
	EnemyKind.VAMPIRE: {
		"name": "Dependency Vampire", "hp": 150.0, "speed": 38.0, "reward": 25, "damage": 3,
		"radius": 20.0, "size": 56.0, "color": Color(1.0, 0.2, 0.3),
		"tex": "res://assets/textures/enemies/vampire.png",
		"emp_every": 6.0, "emp_radius": 150.0, "emp_disable": 2.0,
	},
	EnemyKind.BOSS: {
		"name": "The CVE Boss", "hp": 1800.0, "speed": 20.0, "reward": 200, "damage": 10,
		"radius": 44.0, "size": 128.0, "color": Color(1.0, 0.2, 0.85),
		"tex": "res://assets/textures/enemies/boss.png",
		"spawn_every": 3.5, "spawn_count": 3,
	},
}

const TOWERS := {
	TowerKind.FIREWALL: {
		"name": "Firewall", "cost": 50, "radius": 85.0, "dps": 16.0, "hold": 0.2, "boss_hold": 0.6,
		"color": Color(1.0, 0.55, 0.15), "hotkey": "1",
		"tex": "res://assets/textures/towers/firewall.png",
		"icon": "res://assets/textures/icon_firewall.png",
		"desc": "Zone: holds + burns everything inside",
	},
	TowerKind.RATE_LIMITER: {
		"name": "Rate Limiter", "cost": 80, "radius": 120.0, "cooldown": 6.0, "slow": 0.4, "slow_time": 2.0,
		"color": Color(0.2, 0.9, 1.0), "hotkey": "2",
		"tex": "res://assets/textures/towers/rate_limiter.png",
		"icon": "res://assets/textures/icon_rate_limiter.png",
		"desc": "Pulse: slows ALL enemies to 40% for 2s",
	},
	TowerKind.SANDBOX: {
		"name": "Sandbox", "cost": 120, "radius": 150.0, "cooldown": 5.0, "trap_time": 4.0, "dps": 12.0,
		"color": Color(0.7, 0.4, 1.0), "hotkey": "3",
		"tex": "res://assets/textures/towers/sandbox.png",
		"icon": "res://assets/textures/icon_sandbox.png",
		"desc": "Traps one enemy 4s + burns it. Can trap a flipped tower",
	},
}

const MAX_TOWER_LEVEL := 3
const AUTHORIZE_COST := 150
const TOKEN_CAP := 3
const FLIPPED_SHOT_DAMAGE := 2
const FLIPPED_SHOT_EVERY := 1.6
const FLIPPED_ZONE := 110.0
const FLIPPED_HEAL := 6.0  # hp/s healed on enemies in a flipped zone
const INJECTION_GRACE := 10.0

static var _tex_cache := {}

static func tex(path: String) -> Texture2D:
	if _tex_cache.has(path):
		return _tex_cache[path]
	var t: Texture2D = null
	if ResourceLoader.exists(path):
		t = load(path) as Texture2D
	_tex_cache[path] = t
	return t

static func upgrade_cost(kind: int, level: int) -> int:
	return int(TOWERS[kind].cost * 0.75 * level)
