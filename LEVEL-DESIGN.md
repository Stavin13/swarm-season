# SWARM SEASON — Level Design Guide (Godot 4.5, GDScript)

Open the project: run Godot 4.5 → Import → `project.godot`.
Play: **F5** (title screen lists every level). Play the open level only: **F6**.

## Make a new level
1. In the FileSystem dock, right-click `scenes/levels/level_01.tscn` → **Duplicate** → `level_02.tscn`.
   Every `.tscn` in `scenes/levels/` shows up on the title screen automatically (sorted by filename).
2. Open it and select the **Map** node (a TileMapLayer). The TileMap panel opens at the bottom. Paint with the
   tiles from `assets/tiles/tileset.tres`.
3. The editor overlay shows the traced enemy route (arrows), SPAWN/BASE labels, pad numbers, and the yellow
   **PLAYFIELD** box (the HUD covers everything outside it: one row at the top, ~1.5 rows at the bottom).
   If the level is broken, a red **LEVEL ERROR** bar tells you why.

## Painting rules (the tiles ARE the gameplay)
The grid is 16 px art at 3× scale, so each cell is 48 px. The screen is 27 × 15 cells, and rows 1–12 are fully playable.

| Tile (atlas position) | Meaning |
|---|---|
| Lane (rows 1–2, any of the 16) | The enemy route. **Paint with any lane tile.** They auto-connect into the right straight, corner or T piece. |
| Spawn portal (red, row 3 col 1) | Where enemies enter. Exactly **one** per level. Put it at the screen edge, touching a lane. |
| Base pad (green, row 3 col 2) | What enemies attack (the base core is drawn on it). Exactly **one**, at the end of a lane. |
| Build pad (cyan brackets, row 3 col 0) | A tower slot. Put pads next to the lane: Firewalls burn 85 px around them (~1.8 cells). |
| Ground / chip / vent / rack / cable / LEDs / hazard | Decoration only. Nothing can be built there. |

The route is the **shortest** lane path from spawn to base. Branches and loops are allowed, but enemies only walk
the shortest route, so a dead-end branch is pure decoration.

Ground variety: in the TileMap panel, select several ground tiles and enable **Place Random Tile** (dice icon)
to scatter them.

## Editing the art (Aseprite)
- Source: `assets/aseprite/tiles.aseprite` (8×4 grid of 16 px tiles). Edit it, then **File → Export As**
  `assets/textures/tiles/tileset.png`. Keep the layout: rows 1–2 are the lane pieces, indexed by
  connection mask N=1 E=2 S=4 W=8 (tile index = mask, 8 per row).
- Or regenerate the whole procedural set:
  `D:/Tech/Aseprite/aseprite.exe -b --script-param root=D:/Projects/swarm-season --script tools/aseprite/make_tiles.lua`
- You only need `godot --headless --script res://tools/build_tileset.gd` if you change which tile means what
  (the `kind` custom data: `lane` / `spawn` / `base` / `pad` / `ground` / `deco`). You can also edit it in the TileSet editor.
- `tools/level_01.txt` is level 1 as an ASCII map (`tools/build_level_01.gd` rebuilds it). This is optional,
  for people who like typing maps.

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
- Switchbacks two cells apart let one pad cover both lanes (prime Firewall spots = interesting choices).
- Put the twist on a wave where the player has 3–5 towers, so the flip hurts but they can still contain it.
- Vampires near clusters of slots punish turtling. Spawn them with a `delay` so they arrive mid-wave.
- Keep the boss wave survivable without AUTHORIZE, but make AUTHORIZE feel great.
