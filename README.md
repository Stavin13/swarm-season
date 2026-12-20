# SWARM SEASON

Tower defense where your own trusted tower gets prompt-injected.
Team contract and ownership: [TEAM-SPLIT.md](TEAM-SPLIT.md). Game spec: [GAME-SPEC.md](GAME-SPEC.md).

## Run the team build (`game/`)

Open `game/project.godot` in Godot (team targets 4.8; verified on 4.5.1 too), press F5, or:

```
godot --path game
```

| Key | Action |
|---|---|
| `1` / `2` / `3` | pick Firewall / Rate Limiter / Sandbox |
| Left click | build on a cell next to the lane, or upgrade a tower (max L3) |
| `Q` | AUTHORIZE (150 commits + 1 approval) |
| `SPACE` | start the next wave |
| `P` | pause |
| `R` | restart after game over |
| `F11` | fullscreen |

Headless gameplay self-check:

```
godot --headless --path game res://tests/sim.tscn
```

Dev flags for smoke runs (after `--`): `--autoplay`, `--speed=6`, `--screenshot=SECONDS`,
`--skip-title`, `--hover=X,Y`, `--auto-restart`, `--quit-after-shot`, `--quit-at-end`.

## Layout

```
game/                   team build (single Godot project)
  Events.gd             shared signal contract (autoload Events)
  scripts/game/         Person A: grid, path, towers, enemies, economy, waves, twist
  scripts/fx/           Person B: HUD, stage renderer, FX, backdrop, audio (autoload Sfx)
  assets/textures/      sprites + Aseprite pixel tileset (see assets/aseprite/)
  tools/aseprite/       make_tiles.lua regenerates the tileset in Aseprite
  tests/sim.tscn        Person A's headless self-check
```

Editing the tiles: open `game/assets/aseprite/tiles.aseprite` in Aseprite and export over
`game/assets/textures/tiles/tileset.png` (keep the 8x4 grid of 16 px tiles), or re-run the generator:

```
D:/Tech/Aseprite/aseprite.exe -b --script-param root=D:/Projects/swarm-season/game --script game/tools/aseprite/make_tiles.lua
```

## Earlier prototype (repo root)

The root `project.godot` is the earlier standalone GDScript prototype with tile-painted
levels (Path2D / TileMapLayer) and its own guide in [LEVEL-DESIGN.md](LEVEL-DESIGN.md). It is kept for
reference; the team build lives in `game/`.
