# SWARM SEASON — Level Design Guide (Godot 4.5, GDScript)

Open the project: run Godot 4.5 → Import → `project.godot`.
Play: **F5** (title screen lists every level). Play the open level only: **F6**.

## Make a new level
1. In the FileSystem dock, right-click `scenes/levels/level_01.tscn` → **Duplicate** → `level_02.tscn`.
   Every `.tscn` in `scenes/levels/` shows up automatically on the title screen (sorted by filename).
2. Open it. The root node (`Level`) shows everything live in the editor: ground, lane, slots, base,
   SPAWN marker, direction arrows, and the yellow **PLAYFIELD** box (the HUD covers everything outside it,
   y 44–644).

## The three things you edit
| Node / place | What it controls |
|---|---|
| `Path` (Path2D) | The single enemy route. Select it and use the curve tools in the toolbar (add/move points, drag the handles to round corners). **First point = spawn** (put it just off-screen), **last point = base**. |
| `BuildSlots` (Node2D) | Each `Marker2D` child is a tower slot. Duplicate one (Ctrl+D) and drag it. Slot numbers show in the editor. Firewalls cover 85 px around them, so put slots ~50–60 px from the lane centre if you want Firewalls there. |
| Root `Level` Inspector | Name, briefing, economy, twist wave, look, and **Waves**. |

## Inspector fields (root node)
- **level_name / briefing** — title-screen name and the subtitle under the opening banner.
- **Economy:** `starting_commits` (120), `base_hp` (100), `starting_tokens` (approvals, 0–3).
- **Twist:** `twist_wave` — the 1-based wave where a random placed tower gets prompt-injected. 0 = never.
- **Look:** `path_width` (lane thickness), `ground_tint`.
- **Waves** — an array of `WaveData`. Each wave has:
  - `banner` — the subtitle under "WAVE n"
  - `clear_bonus` — commits paid out when it's cleared
  - `hp_mult` — multiplies every enemy's HP in the wave
  - `groups` — `SpawnGroup`s that run **in parallel**: `enemy` (Bug / Regression / Vampire / Boss),
    `count`, `interval` (seconds between spawns), `delay` (seconds after the wave starts).
  The last wave in the list is the final wave: clearing it wins.

## Enemy cheat sheet (base stats in `scripts/defs.gd`)
| Enemy | HP | Speed | Reward | Base dmg | Notes |
|---|---|---|---|---|---|
| Bug | 14 | 55 | 4 | 1 | chaff |
| Regression | 30 | 105 | 8 | 2 | fast, zigzags |
| Vampire | 150 | 38 | 25 | 3 | EMP every 6 s disables towers within 150 px for 2 s |
| Boss | 1800 | 20 | 200 | 10 | spawns 3 bugs every 3.5 s, darkens the screen |

Towers: Firewall 50 (85 px zone, holds + burns), Rate Limiter 80 (global 40% slow every 6 s),
Sandbox 120 (150 px, traps one enemy 4 s). AUTHORIZE = 150 commits + 1 approval.

## Testing fast
- Bot playthrough at 6× speed with an event log (from the project folder):
  `Godot_console.exe --headless --path . -- --level=res://scenes/levels/level_02.tscn --autoplay --speed=6 --quit-at-end`
- Screenshot after N seconds: `-- --level=... --screenshot=20 --quit-after-shot` (saved to `screenshots/`).
- The bot is dumb. If it wins with lots of HP left, your level is too easy.

## Design tips
- Long lanes with switchbacks make one slot cover the lane twice (great Firewall spots = interesting choices).
- Put the twist on a wave where the player has 3–5 towers, so the flip hurts but they can still contain it.
- Vampires near clusters of slots punish turtling. Spawn them with a `delay` so they arrive mid-wave.
- Keep the boss wave survivable without AUTHORIZE, but make AUTHORIZE feel great.
