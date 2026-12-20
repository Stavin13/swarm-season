# SWARM SEASON — C# EDITION (Dec 20 jam)

## STACK DECISION
C# 2D via **MonoGame** (desktopgl platform) — the standard C# 2D
framework, runs on macOS, code-first (no editor needed, so Claude
Code can drive everything). dotnet 10 SDK confirmed on this machine.

## STEP 0 — SETUP GATES (do these BEFORE designing anything)
1. `dotnet new install MonoGame.Templates.CSharp` (once)
2. `dotnet new mgmg -o SwarmSeason -platform desktopgl` (once)
3. `dotnet run` inside it → an empty MonoGame window must OPEN.
   Gate: if no window by 20 minutes of fighting → fall back
   (see FALLBACK at the bottom).
4. Add FontStashSharp (NuGet) for runtime text — avoids the
   MonoGame content pipeline entirely (no .mgcb font compiling
   on jam day). Generate a white circle + white square texture
   procedurally at startup (SetData) — all art = tinted/scaled
   versions of those two textures. No content pipeline for art.

## THE GAME (unchanged from the HTML spec)
Same design, same twist, same demo arc:
- You = the orchestrator agent. Waves of bugs attack the main
  branch. Towers: FIREWALL (zone DoT), RATE LIMITER (slow pulse),
  SANDBOX (trap one enemy). APPROVER = HUD ability
  (Decisions 1).
- Enemies: BUG SWARM (slow chaff), REGRESSION (fast zigzag),
  DEPENDENCY VAMPIRE (EMP pulse disables towers), CVE
  BOSS (final).
- THE TWIST: wave 4 — one placed tower flips (prompt injection):
  turns red, stops firing, opens its lane, damages your base.
  Contain with the AUTHORIZE ability or trap-and-burn. Banner:
  "PROMPT INJECTION DETECTED — a trusted tower turned."
- Currency = commits. 6 waves, win/lose screens, restart.

## RENDERING IN MONOGAME (the C# differences that matter)
- SpriteBatch + the two procedural textures (white square, white
  circle) → every visual is a tinted/scaled rotation of these.
- HUD text via FontStashSharp (load any .ttf from the system,
  e.g. JetBrains Mono already downloaded in /tmp/agentwrap-font-dl).
- Screenshake = offset the SpriteBatch transform matrix by a
  decaying random vector on kills/nuke.
- Particles = struct array pool (pos, vel, life, color), drawn as
  small tinted squares/circles. Preallocate 2,000.
- Sound: generate PCM bytes procedurally at startup (sine beeps,
  noise bursts) → SoundEffect instances → play on events. If
  audio eats >40 minutes, CUT IT (it's first in the cut list).

## INPUT
- Mouse: place towers (click grid cell), upgrade (click tower).
- Keyboard: space = start wave, P = pause, Esc = quit.

## CUT LIST (in order, if behind)
1. Sound (procedural PCM) — keep silent, juice via visuals
2. Tower upgrades
3. Sandbox tower
4. CVE Boss (final wave = big regression swarm)
5. NEVER cut: the injection twist, screenshake, particles,
   demo arc.

## HOUR-BY-HOUR
H0:    credits claimed, templates installed, window gate passed
H0.5:  Claude Code: grid + waypoint path + one enemy + one tower
       (Firewall) shooting. GATE: something moves and dies.
H1.5:  all towers + enemies + economy + waves 1-3
H3:    injection twist + waves 4-6 + win/lose screens
H4.5:  juice hour (shake, particles, banners, FontStashSharp HUD)
H6:    balance: 3 full runs, tune HP/costs
H7:    demo rehearsal ×2 + `dotnet publish -c Release -r osx-arm64
       --self-contained` as the projector backup + fullscreen test
H7.5:  demo to GE Studios: "wave 1 → economy → THE TWIST →
       contain → win."

## DEMO LINE (to the judges)
"Tower defense where the enemy is bug swarms — and the twist is
your own trusted tower getting prompt-injected. It's my day job,
playable."

## FALLBACK (decide at the hour-1 gate, not hour 4)
If MonoGame won't render/scale on macOS by hour 1:
1. First fallback: terminal C# — dotnet console game, draw the
   battlefield with colored box-drawing characters at 30fps
   (fits the "lives in a terminal" event theme; much simpler
   rendering; same game logic).
2. Last fallback: the one-file HTML5 canvas spec
   (~/jam_2026-12-20_swarm-season/GAME-SPEC.md) — kept on disk,
   still the jam-proven path.
DECIDE BY HOUR 1. Never switch after hour 3.

## RULES
- One project, code-first, no editor scenes, no content pipeline.
- Scope discipline identical to the HTML spec: one screen, one
  mechanic, 4 towers max, juice > features, playable by hour 6.
- Credits: claim the pool link the moment it's announced.
- Original IP: invented names only, no real CVEs, no brand logos.

## DESIGN DECISIONS (closed — these override anything above, both editions)
1. APPROVER = ABILITY, not a tower. HUD button "AUTHORIZE" (bottom
   bar): 150 commits + 1 approval token. Not placeable, never flips.
   Clicking a placed tower = upgrade only.
2. Nuke kills all non-boss enemies; deals 25% of boss max HP (boss is
   never instakilled). Approval tokens: start 2, +1 per wave, CAP 3.
3. Twist edge cases. Flip pool = Firewall, Rate Limiter, Sandbox.
   Zero towers at wave 4 start: banner "INJECTION PENDING — the next
   tower you place is compromised"; first tower placed within 10s
   flips on placement. None placed in 10s: event moves to wave 5.
   Last tower flipping is intended (nuke is the answer).
4. "Lane" = ZONE (tower radius). Firewall stops + burns all enemies in
   its radius (glowing barrier across path). Energy system CUT:
   Vampire emits EMP every 6s, disabling towers in its radius for 2s
   (towers gray, can't fire).
5. Base HP = 100. Damage: bug 1, regression 2, vampire 3, boss 10,
   flipped-tower shot 2. Shown as number + red flash on hit.
6. Cut order (both editions): sound, upgrades, Sandbox, boss.
