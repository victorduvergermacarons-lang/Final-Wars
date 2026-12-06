# Playtest checklist: Earth bench (branch `feature/earth-bench`)

What changed: the ten Earth kit abilities now look like the approved Earth bench
(`docs/reference/earth/earth-physics-abilities.md`). Rocks break into real chunks that
bounce, settle and shrink away. Dust billows and fades. Cracks snap open and seal. Whole
tiles heave as a ring passes. Stone Skin is now stone plates that fly onto the hero. A few
abilities also changed how they play (listed at the end). Tick each line.

## Getting ready

- Start the game from the Godot editor (debug build), so the debug console works.
- Play the **Earth Tester** (it knows every Earth ability), or make an Earth character
  and type `mastery Earth 1000` in the console (` key).
- Open, flat ground helps: `goto deepcut` (the mine yard), or the Wilds.
- For something to hit: `spawn wolf 1 3` (three wolves), or `spawn training_dummy`.
- Try each ability at `mastery Earth 0`, `mastery Earth 180` and `mastery Earth 1000`.
  It should grow bigger, rockier and dustier as Mastery rises. At 180 it should look about
  halfway between 0 and 1000.
- Buttons (keyboard / controller): Square = left click / X, Triangle = right click / Y,
  Cross = Q / A, Circle = F / B. Tap R / R1 to switch between the **Earth** and **Quake**
  stances; hold it for the ultimate.

## Earth stance

- [ ] **Stone Fist** (Triangle tap): the hero punches, and a small rock flies from the fist
      and breaks on the first enemy into chunks and dust. At 1000, pebbles trail the rock and
      the ground cracks at the enemy's feet.
- [ ] **Stone Fist into your pillar** (raise a pillar with Circle, then punch it): the pillar
      slides along the ground, throwing dust and pebbles. It knocks back an enemy it hits,
      and that enemy is thrown back.
- [ ] **Rock Throw** (hold Triangle): the hero roots, and a rock pops out of the ground and
      rises to shoulder height. On release the punch hurls it; it breaks on impact into
      chunks with a dust cloud. Only **one** rock is drawn (there used to be two).
- [ ] **Stone Skin** (Cross tap, up to 3 times): stone plates arc up from the ground and snap
      onto the legs (1st press), the torso (2nd) and the head (3rd), each with a small flash.
      At 3 stacks a glint sweeps across the hero every 1.5 s.
- [ ] Walk and turn with Stone Skin on: the plates follow every facing and every animation
      (no stripes, no gaps, the black outline kept).
- [ ] Take a hit with Stone Skin on: the top section cracks for a moment, then its plates
      burst off. It forms again while the stacks last.
- [ ] When Stone Skin runs out, the plates drop off and crumble on the ground like rock chunks.
- [ ] **Seismic Stomp** (hold Cross): the ground heaves in a ring around the hero, with cracks
      and dust. There is **no red blinking area** any more. Each enemy it taunts shows a
      **red "!"** over its head for about 4 s.
- [ ] **Raise Pillar** (Circle, held to grow): the pillar rises out of the ground with dust;
      held longer it goes up a level more. It comes back down with dust when it ends.
- [ ] **Unbreakable Defense** (hold R / R1 in the Earth stance): the whole hero turns to stone
      quickly, with a glint. An enemy hitting the hero gets a rock thrown back at it.

## Quake stance

- [ ] **Stone Fist** (Square): as in the Earth stance.
- [ ] **Earthquake** (hold Triangle, the cone grows): while held, the hero stands wide, and a
      fan of cracks opens at the feet. On release the hands press the ground, and a wave of
      heaving tiles runs out along the cone with a band of cracks in front of it.
- [ ] The enemies near the hero are hit first and the far ones a moment later, as the wave
      reaches them. An enemy that steps out of the cone before the wave arrives isn't hit.
- [ ] **Earth Leap** (hold Cross; it grows in about a third of a second): the hero leaps on
      the jump animation, flies a short arc and lands with a ring of heaving tiles, cracks
      and chunks. Enemies near the landing are hurt **when he lands**, not when he jumps.
- [ ] **Sinkhole** (Circle): the tile 2 ahead rumbles and cracks, then sinks (deeper at 1000),
      with a ring of dust. The enemy on it is stuck when it sinks, not before. The hole stays
      open about 2 s, then rises back.
- [ ] **Seismic Blast** (hold R / R1 in the Quake stance): the 9 tiles 2 ahead rumble and
      crack for 1 s, **with no red area**. Then, as the hero slams, they heave up together
      with chunks off the edges and a big shake. Enemies there are hurt and stunned at that
      moment.

## Everyone sees the same

- [ ] With a second player (Host / Join): the other player sees your rocks, cracks, dust,
      plates and heaving tiles too, including what happens **while you hold** a button (the
      fan of cracks, the rising rock).
- [ ] The heaving tiles carry the units and rubble standing on them up and down.

## Things to watch for

- [ ] Frame rate with several earthbenders casting Seismic Blast and Earthquake at once (the
      heaviest case). Does it stutter?
- [ ] Walls, houses and units in front still cover the rocks, dust and cracks behind them.
- [ ] On red or busy ground (Deepcut), are the cracks and the heave easy to see?
- [ ] Stone Fist, Stone Fist into a pillar and Rock Throw are still being tuned on the bench:
      note anything that feels off.
- [ ] The hero's earth_root pose while holding is close to standing still; does the wind-up
      read clearly?

## How they play now (changes)

- [ ] Seismic Stomp hits a 5 × 5 square around the hero (7 × 7 from 1000 Earth Mastery), and it
      lands when the foot comes down.
- [ ] Earthquake reaches far enemies later than near ones (about 0.25 s at the hero's feet,
      0.8 s at 4 tiles).
- [ ] Sinkhole goes off about half a second after the press; Seismic Blast after 1 s.
- [ ] Rock Throw's hold is a little shorter (0.9 s); Earth Leap reaches its full distance after
      a third of a second of holding.
