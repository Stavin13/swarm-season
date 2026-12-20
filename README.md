# SWARM SEASON

Tower defense where your own trusted tower gets prompt-injected.
Team contract and ownership: [TEAM-SPLIT.md](TEAM-SPLIT.md). Game spec: [GAME-SPEC.md](GAME-SPEC.md).

## Run the team build (`game/`)

Open `game/project.godot` in Godot (team targets 4.8; verified on 4.5.1 too), press F5, or:

```
godot --path game
```

> **Difficulty: EXTREME.** Enemies have 2× HP and 1.2× speed, waves are larger, hits hurt more (bug 2, regression 3, vampire 5, horse 7, boss 15, Jensin 25 GPUs), the economy is tighter (lower rewards/bonuses, pricier towers), EMP/brood/horse/GPU-theft cycles are faster, and the rogue tower is tankier. Tuning lives in the `EXTREME DIFFICULTY` block at the top of `game/scripts/game/world.gd`.

Your GPUs are your health (top-bar `GPUs N`). Enemies: bugs, regressions, vampires (EMP), **Dario** (throws horses at your GPUs), **Jensin** (GPU-thief boss: sends GPU chips flying out of your base), the CVE boss and its swarmlets.

| Key | Action |
|---|---|
| `1` / `2` / `3` / `4` | pick Firewall / Rate Limiter / Sandbox / Honeypot |
| Left click | build on a cell next to the lane, or upgrade a tower (max L3) |
| `Q` | AUTHORIZE (150 commits + 1 approval; deals 25% to bosses, swats horses & stolen GPU chips) |
| `SPACE` | start the next wave |
| `P` | pause |
| `R` | restart after game over |
| `F11` | fullscreen |

Towers: **Firewall** (zone hold + burn), **Rate Limiter** (global slow pulse), **Sandbox** (traps one enemy, can cage a rogue tower), **Honeypot** (steals the spotlight: drags non-boss enemies back down the lane, then springs for AoE + commit bounty; never gets prompt-injected).

Headless gameplay self-check:

```
godot --headless --path game res://tests/sim.tscn
```

Dev flags for smoke runs (after `--`): `--autoplay`, `--speed=6`, `--screenshot=SECONDS`,
`--skip-title`, `--hover=X,Y`, `--spawn=TYPE`, `--auto-restart`, `--quit-after-shot`, `--quit-at-end`.

## Play in the browser (localhost / itch.io)

The Web preset in `game/export_presets.cfg` uses the standard Godot 4.5.1 web templates
(standard editor, single-threaded variant, no COOP/COEP headers needed).

```
# export (any standard Godot 4.5.1 editor works; build output goes to ./build/web)
godot --headless --path game --export-release "Web" ../build/web/index.html

# run locally
python -m http.server 8080 --bind 127.0.0.1 --directory build/web
# open http://localhost:8080

# itch.io: upload build/swarm-season-web.zip (index.html at the zip root)
python -c "import shutil; shutil.make_archive('build/swarm-season-web','zip','build/web')"
```

On itch.io create an HTML5 project and upload that zip; set the viewport to 1280 x 720
and enable "Fullscreen button". Desktop keeps Forward+ glow; the web build renders with
Compatibility (WebGL2) without the bloom pass.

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
