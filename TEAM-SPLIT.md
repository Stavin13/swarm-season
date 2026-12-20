# SWARM SEASON — TEAM SPLIT (2 devs, Godot 4.8 .NET / C#)

Principle: Person A builds the GAME and emits events. Person B builds
the FEEL and only listens. No file is edited by both people. The one
shared file is `Events.cs`, and it changes only when both agree.

## Setup (both, H0–H0.5)
- Install Godot 4.8 .NET (`brew install --cask godot-mono`). Use the same build on both machines.
- Repo: `/Volumes/data&proj/swarm-season`. The Godot project lives in `game/`.
- `.gitignore`: `.godot/`, `bin/`, `obj/`, `._*`, `.DS_Store`
- Register `Events.cs` as an Autoload named `Events` (Project Settings → Globals).
- Gate: both people open the project, press F5, and see an empty window.

## The contract — `game/Events.cs`
```csharp
using Godot;

public partial class Events : Node
{
    public static Events I { get; private set; }
    public override void _EnterTree() => I = this;

    // gameplay -> presentation
    [Signal] public delegate void EnemyHitEventHandler(Vector2 pos, int dmg);
    [Signal] public delegate void EnemyKilledEventHandler(string type, Vector2 pos);
    [Signal] public delegate void BaseHitEventHandler(int dmg, int hpLeft);
    [Signal] public delegate void CommitsChangedEventHandler(int total);
    [Signal] public delegate void TokensChangedEventHandler(int count);
    [Signal] public delegate void WaveStartedEventHandler(int n, string title);
    [Signal] public delegate void WaveClearedEventHandler(int n);
    [Signal] public delegate void TowerPlacedEventHandler(string type, Vector2 pos);
    [Signal] public delegate void TowerFlippedEventHandler(Vector2 pos);
    [Signal] public delegate void InjectionPendingEventHandler();
    [Signal] public delegate void InjectionContainedEventHandler();
    [Signal] public delegate void EmpPulseEventHandler(Vector2 pos, float radius);
    [Signal] public delegate void NukeFiredEventHandler();
    [Signal] public delegate void GameOverEventHandler(bool won, int commits, int towers, bool contained);

    // presentation -> gameplay (the only reverse direction)
    [Signal] public delegate void AuthorizePressedEventHandler();
    [Signal] public delegate void TowerSelectedEventHandler(string type);
    [Signal] public delegate void RestartPressedEventHandler();
}
```
Emit: `Events.I.EmitSignal(Events.SignalName.EnemyKilled, "bug", pos);`
Listen: `Events.I.EnemyKilled += (type, pos) => ...;`

## Person A — GAMEPLAY
Owns: `World.tscn`, `scripts/game/*`
- 12×7 grid, S-curve waypoint path, placement on cells next to the path, upgrades (click a tower)
- Towers: Firewall (zone stop + burn), Rate Limiter (40% slow for 2s, 6s cooldown), Sandbox (trap one enemy for 4s + DoT), EMP-disabled state (gray, 2s)
- Enemies: Bug, Regression (zigzag), Vampire (EMP every 6s), Boss (spawns swarmlets)
- Economy: commits, tokens (start 2, +1 per wave, cap 3), AUTHORIZE (150 commits + 1 token; kills non-bosses, deals 25% of boss max HP)
- Base HP 100. Hit damage: bug 1, regression 2, vampire 3, boss 10, flipped-tower shot 2
- Waves 1–6
- THE TWIST: at wave 4, a random Firewall, Rate Limiter or Sandbox flips. If there are zero towers, the injection is pending for 10s and otherwise moves to wave 5. Containment = AUTHORIZE, or trap the tower and burn it down.
- Placeholder visuals only (Draw shapes). No polish.

## Person B — PRESENTATION
Owns: `HUD.tscn`, `Screens.tscn`, `scripts/fx/*` (FX, Audio, Background)
- HUD: commits, HP number + red flash, tokens, tower picker, AUTHORIZE button
- Banners: wave slide-in, "PROMPT INJECTION DETECTED — a trusted tower turned.", "INJECTION PENDING — the next tower you place is compromised", "authority revoked — trust rebuilt."
- Screens: title (with pitch line), win (stats), lose ("PRODUCTION DOWN" + restart)
- FX: screenshake (Camera2D offset), GPUParticles2D bursts per enemy type, hit flash, floating damage numbers, matrix-rain background, WorldEnvironment glow
- Sound: AudioStreamGenerator beeps and noise. FIRST CUT if behind.
- Export build + projector fullscreen test
- Debug keys (F1–F6) fire fake signals, so B never waits on A

## Timeline
| Hour     | A (gameplay)                              | B (presentation)                        | Sync                         |
|----------|-------------------------------------------|-----------------------------------------|------------------------------|
| H0–0.5   | Godot install, project skeleton           | Godot install, Events.cs, autoload      | agree on contract, push      |
| H0.5–1.5 | path, 1 enemy, Firewall                   | HUD + picker on fake data               | merge: something moves + dies |
| H1.5–3   | all towers/enemies, economy, waves 1–3    | banners, particles, shake, dmg numbers  | merge                        |
| H3–4.5   | twist, waves 4–6, AUTHORIZE, boss         | screens, injection visuals, background  | merge: FULL RUN PLAYABLE     |
| H4.5–6   | bug fixes                                 | sound, glow polish                      | merge                        |
| H6–7     | balance (3 full runs)                     | export + projector test                 | —                            |
| H7–7.5   | BOTH: demo rehearsal ×2 (30s arc)         |                                         | freeze                       |

## Rules
- Edit only your own files. A change to `Events.cs` needs both people to agree.
- Commit small, pull often, merge at every sync row. Never merge a build that doesn't run.
- Cut order (both): sound, upgrades, Sandbox, boss.
- If A falls behind, B takes over the cut-list items.
- NEVER cut: the injection twist, screenshake, particles, the demo arc.
- Hard rule: playable start to finish by H4.5–H6. No new systems after H7.
