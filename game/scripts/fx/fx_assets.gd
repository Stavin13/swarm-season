# Owner: B (presentation). Lookup tables + texture cache for the presentation layer.
# Type strings match the Events contract ("firewall" | "ratelimiter" | "sandbox",
# "bug" | "regression" | "vampire" | "boss" | "swarmlet").
class_name FxAssets
extends RefCounted

const TEX_DIR := "res://assets/textures/"

const ENEMIES := {
	"bug":        {tex = "enemies/bug.png",        size = 34.0,  color = Color(0.5, 1.0, 0.3)},
	"regression": {tex = "enemies/regression.png", size = 46.0,  color = Color(1.0, 0.9, 0.2)},
	"vampire":    {tex = "enemies/vampire.png",    size = 64.0,  color = Color(0.8, 0.2, 0.9)},
	"boss":       {tex = "enemies/boss.png",       size = 132.0, color = Color(1.0, 0.3, 0.6)},
	"swarmlet":   {tex = "enemies/bug.png",        size = 22.0,  color = Color(0.7, 1.0, 0.5)},
	"dario":      {tex = "enemies/dario.png",      size = 80.0,  color = Color(0.95, 0.82, 0.7)},
	"jensin":     {tex = "enemies/jensin.png",     size = 150.0, w = 150.0, h = 129.0, color = Color(1.0, 0.72, 0.45)},
}
const HORSE_TEX := "horse.png"
const HORSE_ICON_TEX := "horse_icon.png"
const HORSE_SIZE := Vector2(160, 100)  # native pixels of horse.png (drawn 1:1 under nearest filter)

const TOWERS := {
	"firewall":    {tex = "towers/firewall.png",     icon = "icon_firewall.png",     name = "Firewall",     hotkey = "1", desc = "Zone: holds + burns everything inside."},
	"ratelimiter": {tex = "towers/rate_limiter.png", icon = "icon_rate_limiter.png", name = "Rate Limiter", hotkey = "2", desc = "Pulse: slows ALL enemies to 40% for 2s."},
	"sandbox":     {tex = "towers/sandbox.png",      icon = "icon_sandbox.png",      name = "Sandbox",      hotkey = "3", desc = "Traps one enemy 4s + burns it; can cage a rogue tower."},
	"honeypot":    {tex = "towers/honeypot.png",     icon = "icon_honeypot.png",     name = "Honeypot",     hotkey = "4", desc = "Bait: drags enemies back while in its zone, then springs for AoE + commits."},
}
const TOWER_ORDER := ["firewall", "ratelimiter", "sandbox", "honeypot"]

const GREEN := Color(0.35, 1.0, 0.55)
const RED := Color(1.0, 0.25, 0.3)
const GOLD := Color(1.0, 0.82, 0.3)
const CYAN := Color(0.3, 0.9, 1.0)

static var _cache := {}


static func tex(rel: String) -> Texture2D:
	var path := rel if rel.begins_with("res://") else TEX_DIR + rel
	if _cache.has(path):
		return _cache[path]
	var t: Texture2D = null
	if ResourceLoader.exists(path):
		t = load(path) as Texture2D
	_cache[path] = t
	return t
