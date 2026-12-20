# SWARM SEASON — game jam build spec (Dec 20, 2026)

## THE PITCH (one line)
You are the orchestrator agent defending a codebase from attacking
swarms — and mid-game, one of your own towers gets prompt-injected
and turns. Valid credentials, unverified authority: the tutorial
is the research.

## DEMO SCRIPT (30 seconds — memorize this arc)
1. Wave 1 arrives, place one Firewall, survive (10s)
2. Economy builds, place Rate Limiter + Sandbox (10s)
3. WAVE 4 EVENT: a tower flips — lanes OPEN, alarm color (10s)
4. Spend the Human Approver nuke, contain it, final wave dies,
   big win screen (5s)
One sentence to the judges: "Tower defense where the enemy is
bug swarms and the twist is your own trusted tower getting
injected — it's my research as a game."

## TECH CONSTRAINTS (non-negotiable, jam-proven)
- ONE file: index.html (canvas + vanilla JS + CSS inline).
  No frameworks, no build step, no npm install. Runs by double-
  click, fullscreen-ready on a projector browser.
- 60fps target: object pools for bullets/particles, no per-frame
  allocations in hot loops, requestAnimationFrame delta-time.
- All art = canvas primitives (rects, circles, glow via
  shadowBlur, gradient backgrounds). No image assets. Sound =
  WebAudio oscillator beeps + noise bursts (procedural, no files).
- Input: mouse only (place/upgrade towers). Keyboard: space =
  start wave, P = pause.

## CORE SYSTEMS
1. Game loop: fixed-timestep update + rAF render, delta-capped.
2. Grid: 12×7 lanes battlefield, path defined as waypoints
   (single S-curve path, enemies follow waypoints).
3. Entities:
   TOWERS (4, placed on grid cells adjacent to path):
     FIREWALL  — blocks its lane segment: enemies in range stop
                 and take damage over time (wall of fire dots)
     RATE LIMITER — slows all enemies on screen to 40% for 2s,
                 6s cooldown (pulse ring visual)
     SANDBOX   — traps ONE enemy in place for 4s, DOT while
                 trapped (cube cage visual)
     APPROVER  — nuke: instant kill of EVERYTHING on screen,
                 consumes 1 approval token; tokens regen 1 per
                 wave + start with 2
   ENEMIES (4):
     BUG SWARM — slow, many, low HP (the chaff wave)
     REGRESSION — fast, dodges (zigzags), medium HP
     DEPENDENCY VAMPIRE — drains tower energy in range, high HP
     THE CVE BOSS — final wave, huge HP, spawns bug swarmlets,
                    screen darkens on spawn
4. Economy: currency = "commits". Kill = commits. Wave clear
   bonus. Tower costs: Firewall 50, Rate Limiter 80, Sandbox
   120, Approver 150 (+token). Upgrades: +damage/+range, 2
   levels each.
5. THE TWIST (the signature — build this second, after core loop):
   At the START of wave 4, pick a random placed tower → it
   flips: turns RED, stops attacking, OPENS the path (enemies
   in its lane speed up 2x and heal), and it starts SHOOTING
   your base. UI: red banner "PROMPT INJECTION DETECTED — a
   trusted tower turned." Contain it: Approver nuke kills it
   (and everything else) OR Sandbox-trap it and let DPS finish.
   After containment: banner "authority revoked — trust rebuilt."
6. Waves: 6 total, escalating. Wave 6 = CVE Boss + remaining
   swarmlets. Win screen with stats (commits earned, towers
   built, injection contained). Lose screen = "PRODUCTION DOWN"
   with restart.

## JUICE CHECKLIST (the hour that wins the jam — do not skip)
- screenshake on kills + nuke
- hit-flash white on damaged enemies
- particle bursts on every death (colored per enemy type)
- floating damage numbers
- wave banner slides in ("WAVE 3 — REGRESSIONS INCOMING")
- procedural sound: laser beep (firewall), slow whoosh (rate
  limiter), lock click (sandbox), big boom (approver), low alarm
  (injection event), game-over sting
- background: dark gradient + scrolling matrix-rain of tiny
  monospace characters (cheap, thematic)
- everything has a slight glow. Dark bg + glow = "looks
  professional" for free.

## SCOPE DISCIPLINE — THE CUT LIST (in order, if behind)
1. Cut upgrades (towers at base power) — keep the twist
2. Cut Sandbox tower — Firewall + Rate Limiter + Approver is
   enough variety
3. Cut the CVE Boss — final wave = big regression swarm
4. NEVER cut: the injection twist, screenshake, particles,
   the demo arc. Those are the entry.
HARD RULE: by hour 6, the game must be playable start-to-finish.
After hour 6: juice only. No new systems after hour 7.

## HOUR-BY-HOUR PLAN
H0:    kickoff, credits claimed IMMEDIATELY, register, laptop+
       charger set up, projector browser test
H0.5:  feed this spec to Claude Code → core loop + grid + path
       + one enemy + one tower moving. PLAYABLE SKELETON.
H1.5:  all 4 towers + 4 enemies + economy + waves 1-3
H3:    the injection twist + wave 4-6 + win/lose screens
H4.5:  JUICE HOUR (sound, particles, shake, banners)
H6:    balance pass (play 3 full runs, tune HP/costs)
H7:    demo rehearsal ×2 (the 30s arc), fullscreen test,
       restart button, title screen with the pitch line
H7.5:  demo to GE Studios.

## COMPLIANCE
- Original IP: all names invented, no real CVE IDs (use fake
  "CVE-0000-0001" gag if wanted), no brand logos, no existing
  game assets, procedural sound only.
- Credits: claim the pool link the moment it's announced.

## IF CLAUDE CODE STALLS
Fallback build order as single prompts (each self-contained):
1. "HTML5 canvas single-file tower defense skeleton: 12×7 grid,
   S-curve waypoint path, one enemy type following waypoints at
   constant speed, one tower that shoots nearest enemy, commits
   currency, wave timer."
2. Then: add the remaining towers/enemies per the spec above.
3. Then: the injection twist event system.
4. Then: juice pass list item by item.
One prompt at a time; play between each; never accept code that
doesn't run — roll back to the last working version and
re-prompt with the error text.
