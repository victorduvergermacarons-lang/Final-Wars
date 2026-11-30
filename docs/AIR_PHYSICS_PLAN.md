# Air physics: plan (branch `feature/air-physics`, 2026-11-30)

Sources: `air-physics-abilities.md` (approved values, bench v9.3), `air-ability-reference.html`
(the bench script), `air-ability-tree.md`, `design/Ability_Tree.xlsx`. Waiting for approval.

## What the branch already has

- `feature/air-physics` = `feature/stances-ultimates` + `design/air-rework` (merged; the
  sheet's Wind Snare, Storm Front, Sky Dancer, Weightless and Hurricane wording).
- The fluid fire (`view/fire/`: 12 windows of 128 x 128 cells, fragment passes on
  SubViewports) and the water rope and its abilities (`view/water_rope.gd`, `WaterRopes`):
  both there (merged into the stances branch in 3a168c5).
- Not there: the last three `fire-optimization` commits (enemies far from heroes rest,
  off-screen actors not drawn, footsteps within hearing).
- Air on this branch: kits **Air** (Y Air Blast, A Air Step, B Air Palm, ultimate Tornado) and
  **Gale** (X Wind Fists, Y Airflow held, A Air Scooter, B Cyclone Spin, ultimate Suffocate
  with Suffocating Grip); combat is instant (`action_combat`); Air has no host stance. Built:
  A01 A02 A03 A05 A09 A10 A12 A13 A24 A25 A26. Not built: A04 A06 A07 A11 A14 A15 A16 A17 A18
  A19 A20 A21 A22.

## Units

- 1 bench cell = 1/16 tile, the fire's own cell (no rescaling). 60 steps per second of game
  time (the game speed slider scales it, as the fire).
- Speeds: c/f x 3.75 = tiles/s. Air Palm reach 30-42 cells = 1.9-2.6 tiles; Wind Walk 112 =
  7 tiles; Air Step top 0.6-0.8 c/f = 2.25-3.0 tiles/s (heroes walk at 3), its dash 2.0-2.4 =
  7.5-9 tiles/s; Scooter 0.8-1.1 c/f = 3-4.1 tiles/s (+ up to 3-4.5 built up); Sky Dancer
  1.0-1.3 c/f = 3.75-4.9 tiles/s.
- Heights: bench px are drawn x 1.55 art px (the fire port's `height_scale`; the bench's chest
  13 px = our ~20). A height level is 8 art px, so Sky Dancer's 22 px flight draws at ~34 art
  px (~4 levels), Updraft's 78 px at ~121 (~15 levels), lifted enemies 18-24 px at 28-37.

## Structure (needs approval)

1. **No compute shaders.** The game runs on the GL Compatibility renderer (the laptop), which
   has no compute. The air goes the fire's way: fragment passes on the same windows.
2. **The air is analytic, written into textures only where fire is.** `AirField` (sim-free,
   `view/air/air_field.gd`) holds the live fronts and elements (a few dozen) and steps them on
   the CPU (positions, ages, drift, wander, carried by spinning ones). Each fire window gets one
   new pass, `air_w` (pass 36), that evaluates every front and element per cell from a small
   uniform texture (like `t_src`) and writes **wind (u, v), lift, air left** and **spin, cut**
   into two RGBA16F textures. The fire passes read them where the bench's fire step reads
   Wu/Wv/WL/OXY/SPN/CUT.
3. **Everything else samples the same analytic air on the CPU** (`AirField.wind_at` etc.): the
   rope's 24-33 points, drops, mist, steam, dust, feathers, wisps and wind streaks (a few
   hundred points a frame; no GPU readback).
4. **The fire's sides.** A new state texture `fd` (RGBA16F): owner OW, turned share TS, flung
   marker SF, spin hold SH, advected like the bench (mass-weighted OW and TS; the turned/enemy
   mix rule). `fc` gains ZL (lift memory) beside ZH. Sources carry their owner. The band pass
   outlines by owner (green #8fe39a, red #ff6b5e, gold #ffd36b).
5. **"Ally" is per viewer.** Each client runs its own look, so a flame's owner is fixed when
   the effect starts: +1 if its caster is the viewer's ally, -1 if hostile to the viewer.
   Air on it is judged against the **air's caster**: the fire pass gets, per element, whether
   its caster is on the flame's side (a per-window "side of the caster" flip), so a duel looks
   right to everyone.
6. **Water:** `WaterRope` gets an external-force hook (wind drag, lift, spray) and two new
   states, `dump` (falls as puddles, back after a time) and `cut`; mist, steam and rain are
   `AirParticles` (`view/air/air_particles.gd`), drawn in the back-to-front pass like
   FxPainter items.
7. **Gameplay stays on the host** (`sim/combat/air_rules.gd` + ability data): shapes and
   timings from the behavior files; the look only follows host events.

## Gameplay rules where the bench decides from the fields (proposals)

| Bench | Proposed host rule |
|---|---|
| A caster hit by his own turned flame is staggered 1.5 s | A Push ability whose hitbox touches the **line of an enemy's flame channel or the path of an enemy fire projectile** (Fire Stream, Breath, the drake's breath...) while its caster is within 3.5 tiles (55 cells) of the push's origin: that caster is staggered 1.5 s (interrupted, can't cast) and takes the push target's turned hit (proposal: the enemy ability's own tick damage x 1.5). Bosses: interrupted only. |
| Mist puffs heal the first ally they reach | Push or Spin on **ally water** (an ally in a Water stance within the ability's area + 0.5 tile): heal you and that ally (Push), or allies within 2 tiles of the mist (Tornado: 2 tiles = 32 cells), by a fixed **water-power heal: 0.25 x the air ability's tier-default heal per cast, once per ally per cast** (open question 3 of the doc: capped per cast). Storm Front rain: 0.1 x per second while an ally stands in it after it picked up water. |
| Tornado catches enemies within 1.6 core radii | The host moves the tornado (drag points are intents); an enemy within 1.6 core radii (0.35-0.45 tiles + its body) is **caught**: stunned, untargetable by melee, carried, dropped when it ends (+ the sheet's damage). |
| Eye of the Storm carries enemies in | Enemies inside the storm at cast + 0.5 s are carried (stunned) on the bench's spiral (inward 0.16-0.2 c/f = 0.6-0.75 tiles/s), dropped in the eye and stunned 1.5-2.5 s; on the way when it ends: dropped there. |
| Wind Snare lifts the first enemy | A projectile (speed and radius from the doc); the first enemy hit is rooted and silenced 5 s, drawn lifted. |
| Updraft throws enemies up | Enemies within 1.5 column radii at cast: stunned and untargetable until the column ends, then slammed (damage) with a small knockback ring. |
| Pressure Lock pins enemies | Enemies inside when the ring closes: stunned while it holds (2.5-3.5 s), drawn squashed to 0.45. Water: an enemy waterbender inside with Water Mastery below your Air Mastery loses his stance water (back in the pouch, the rope drops). Allies' water too (doc's open question 1, as the bench). |
| Spin rips enemy water away | An enemy in a Water stance inside a spin's area: his stance water is dropped (to the pouch) and he can't use Water abilities for 3 s. |
| Cut drops enemy water | Air Blade hitting an enemy in a Water stance: his stance water drops (to the pouch). |
| Air Sphere deflects shots | On an ally / you: enemy projectiles entering the bubble are destroyed (the sheet: reflected with bonus damage at your next cast). On an enemy: his projectiles are destroyed as they leave. |

## Phases

1. **Air core.** `AirField` (fronts: arc, ring, blade, wall, closing ring; band, wake, falloff,
   spin share, carry, cut; elements: vortex, puff, shell, void, press; fades, drift, wander,
   carried by spins), the `air_w` pass, the `fd` texture and owner sources, the shared rules in
   the fire passes (push, feed, blow-out, jet breakup, starving, lift, press, cooling with
   height) and on the rope and particles (drag, spray, droplets, mist, rain to steam). A bench
   scene `tests/visual/air_bench.tscn` (an enemy Fire Stream, an ally rope, a dummy) with Air
   Palm, Gust held, Air Blast and Vortex at mastery 0 and 1000; frame times.
2. **The rules.** `content/rules/air_rules.tres` (`AirRulesDef`: every R value, approved
   numbers) and the verb rules in the fire passes and the rope: push turning (target picking,
   30-frame window, chain, cooling, burn-out, no-turn zone), cut, spin (brake, hold, pulses),
   lift heat and the fire tornado, starve, neither side slows, no burst on its own side, mist
   healing (look) and the host rules above.
3. **The abilities**, by verb, settings as `AirLookDef` resources (`content/effects/air/<ID>.tres`,
   mastery 0 and limit, the fire's growth rule), gameplay in the behavior files. New states:
   `lifted` (drawn height, rooted, silenced), `caught` (stunned, carried), `pinned` (stunned,
   squash), `staggered` (interrupt + silence). Movement abilities through the Mover: a
   `glide` buff (acceleration, braking, dash on each new direction with a dash charge, puffs),
   `scooter` (start burst, build-up, angle shedding), `sky_dance` (bird flight, swoop, rise
   delay, quick reversal); intents are the usual `move` ones, so prediction keeps working.
4. **Performance and co-op.** Four heroes (Hurricane + Eye, Tornado, Storm Front, Cyclone Spin,
   Gust held) beside two Fire Streams and a rope, on llvmpipe and the laptop numbers; the party
   check gets an `air` mode (casts, push targets, lifts, Tornado paths, glides, late join).
5. **Tests, screenshots beside the bench, docs, checklist, pull request** into
   `feature/stances-ultimates`.
