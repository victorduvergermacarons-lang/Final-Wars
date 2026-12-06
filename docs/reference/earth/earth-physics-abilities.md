# Earth physics: approved decisions (2026-12-05)

All earth physics are approved: debris, shockwave, cracks, dust and chunks disappearing. Final bench with every approved value: `earth-chunk-ripple-shed.html`. All of Eloi's in-game Earth abilities with these physics: `earth-abilities-bench.html`.

Demos: `earth-physics-demos.html` (debris and shockwave), `earth-dust-prototypes.html` (dust, still open). Branch the abilities come from: `feature/stances-ultimates`, `design/Earth_Stance_Plan.xlsx`.

Units as on the other benches: ground cells (16 per tile edge), screen px (8 px per terrain level), frames at 60 a second.

## Status of the Earth abilities bench (2026-12-05)
- **Approved:** Seismic Stomp, Raise Pillar, Unbreakable Defense, Earthquake, Earth Leap (at both Mastery ends), Sinkhole, Seismic Blast.
- **Still being tuned:** Stone Fist, Stone Fist into a pillar, Rock Throw, Stone Skin (its look is approved; see below).

## Stance looks
- There are no stance visuals like Water's rope and hoop, and none for the Quake stance.
- The hero's stance look is the stone shell, built up by the Stone Skin stacks (1 to 3).
- No orbiting stones.

## Stone Skin stacks (approved 2026-12-05): look 3, stone plates fly on
- The game already has 3 stacks (`content/buffs/stone_skin.tres`: `max_stacks = 3`, each stack a third of +20 Physical Defense, 10 s).
- **Stacking:** stone plates fly on. Stack 1 covers the legs (body rows 0 to −10 above the feet), stack 2 the torso (−11 to −21), stack 3 the head (−22 and up).
  - Each plate arcs up from the ground beside the hero at its own moment and snaps on with a small flash.
  - At 3 stacks a glint sweeps across the hero.
- **Drawn in code:** the plates are drawn from the hero's own animation frame, so they work in all 8 directions and on every animation (tested on idle and run).
  - There's no new sprite art and no Pixel Lab: the `stone_shatter` frames didn't match idle across directions.
  - Each frame is cut into brick-shaped plates, 5 px wide and 4 px tall, with every other row offset by half a plate.
- **Approved colour look: look 3, "shader toward stone sprite colours", with the extra outline.** It's a shader-style gradient map toward the stone sprite's colours, with none of its orange:
  - Each pixel's brightness is 40% its plate's average and 60% its own. That keeps the hero's folds and details readable while the plates still show.
  - That brightness, from 12 to 230, maps smoothly through this ramp: (36,21,39), (47,34,49), (74,54,49), (91,68,51), (105,82,62), (121,96,72), (137,119,98), (153,134,109), (166,146,120), (178,160,134).
  - Each plate's shade varies by up to ±4%. Seams (right and bottom plate edges) are × 0.72, and top and left plate edges are × 1.07.
  - Stone tint 0.85: the final colour is 85% stone and 15% the hero's own colour.
  - The hero's black outline (brightness under 12) stays black.
  - **Each stack adds a 1-pixel dark outline** in (26,13,28) around the outside of the section it covers: left, right and top, never below the feet. The outline pixels belong to the plate next to them, so they fly on and drop off with it.
- **When a stack ends:** the plates drop off and crumble, using the approved chunk physics (shrink on each landing, pebble shedding, dust, then pixel-step vanish). Rejected: plates flying back into the ground.
- **A hit** cracks the top section for 0.15 s, then its plates burst off.
- **Starting values:** form time 0.35 s, plate stagger 0.45, plate size 5 px, crack before break 0.15 s, break speed 1×, glint every 1.5 s, stone tint 0.85.
- **Not chosen** (kept on the bench for comparison): 1 grey shader, 2 stone sprite palette with purple seams, 4 stone sprite overlaid on the hero, 5 look 3 with the outline grown toward the sprite.
- **Engine note:** this replaces the `stone_25` / `stone_50` / `stone_75` recolor looks in `content/heroes/pl01_art.tres`.
- Bench: `earth-stone-skin-8dir.html` (look 3 button).
- Art note: `assets/heroes/pl01/run.png` has a stray light diagonal line at the top edge of the NE row, frames 6–8.

## Earthquake (approved 2026-12-05): option 4, cracks lead the heave and close behind it
- Quake stance, Triangle (grow): held, the cone grows from 30% to full at 1 s, up to 5 tiles long.
- **While held:** the hero plays `earth_root` (15 fps). **He holds its wide "mountain stance" pose (frame 4) from frame 19 to frame 38 of the hold (0.32 s to 0.63 s)**, then finishes the animation and goes into `earth_hold`. A short fan of cracks opens at his feet, growing to about 1 tile over the hold.
- **On release:** the hero plays the press animation (`bend_press`, 16 fps). **The tiles start heaving the moment his hands touch the ground: frame 4, 15 game frames (0.25 s) after release.** The first ring at his feet is already up on that frame; the ring then runs out at the approved wave speed (1.4 cells per frame).
- **Cracks:** at the same moment, the cracks run out at the same speed as the heave, about 1 tile ahead of the rising tiles (they're advanced 2 tiles at the start). They close about 1.5 tiles (24 cells) behind the crest, so only a band of cracks travels with the wave and nothing stays behind it.
- Enemies the ring reaches are damaged and slowed 3 s.
- **Earth Mastery:** see the scaling section below for the table.
- Not chosen (on `earth-quake-cracks.html`): the soft fade behind the tiles (option 3), cracks leading then closing from the hero outward, the full-length fan that closes from the tips, the single rift, the wave-only cracks, and the tile seams.
- Bench: `earth-abilities-bench.html` (Earthquake, with the Earth Mastery buttons), and option 4 on `earth-quake-cracks.html`.

## Earth Mastery scaling (proposed, visuals only; areas, damage and effects don't change unless noted)
Values go evenly from Mastery 0 to the limit at 1000; the bench shows 0, 180 and 1000.

- **Stone Fist** (being tuned): the punch rock grows to 6 px at 0, 8.5 px at 1000 (a little bigger than before, and its chunks with it). At the limit, pebbles trail it and kick up under the hero; it breaks into 8 chunks instead of 4, with more dust; on a hit, cracks open at the enemy's feet and the screen shakes a little. The tiles don't lift (removed 2026-12-05).
- **Stone Fist into a pillar** (being tuned): at the limit, about 2 chunks break off the pillar's top when it's punched, every tile it slides off throws more dust and pebbles and leaves short cracks that then seal, and the crash into the enemy throws up to 4 chunks and heaves the nearby tiles (up to 5 px). Shake is light: 0.3–0.5× at the punch and 0.5–0.8× at the crash (reduced 2026-12-05, along with 30% fewer chunks).
- **Rock Throw** (being tuned): the rock is 9 px at 0 and 12 px at 1000. Its pop out of the ground cracks a wider spot and throws more pebbles (and small chunks at the limit); a dust trail follows it in flight; it breaks into up to 4 more chunks, with more dust, an impact cloud and a screen shake.
- **Seismic Stomp** (approved): 2 tiles around the hero up to 999, 3 tiles at 1000 (a gameplay change), and a stronger stomp (8 px lift, more cracks, dust and shake) at 1000.
- **Raise Pillar** (approved): the game's own rule: one level higher from 500 Earth Mastery.
- **Earthquake** (approved):

  | | Mastery 0 | Mastery 1000 (limit) |
  |---|---|---|
  | Heave lift (near / far end) | 6 px / 1 px | 8 px, a full level / 2 px |
  | Cracks on release | 4, width 1 | 7, width 1.4 |
  | Fan while held | 4 cracks, 1 tile | 6 cracks, 1.5 tiles, plus a crushed spot at the feet |
  | Pebbles while held | none | pebbles hop in the cone, more often toward the limit |
  | Release dust | 4 puffs | 8 bigger, longer-lasting puffs |
  | Crest | dust off each lifted tile | dust plus small rock chunks kicked off most lifted tiles (approved chunk physics) |
  | Screen shake | 1× | 1.6× |

- **Earth Leap** (approved at both ends): at the limit, take-off cracks the ground and kicks up pebbles, the arc is 10 px higher and a bit longer with a dust trail, and the landing lifts the tiles a full level in a wider ring (2.7 tiles instead of 1.8), with 10 cracks instead of 6, 6 chunks thrown out, more dust and more shake. The damage area stays 1.5 tiles.
- **Sinkhole** (approved): the tile sinks 1 level (8 px) at 0 and 2 levels (16 px) at 1000, a pixel deeper for every 125 Mastery. More cracks, pebbles and dust toward the limit. Its cracks stay open until the ground comes back up.
- **Seismic Blast** (approved): the 9 tiles rise 1 level (8 px) at 0 and 2 levels (16 px) at 1000. At 0, chunks fly off the 4 corners; from 500, off all 8 edges, with more chunks each and an impact cloud at every edge. At the limit, a heave ring (up to 5 px) runs out around the area, the rumble throws pebbles twice as often, there are 12 longer, wider cracks instead of 8, and the shake is about twice as strong.

## Other bench changes asked for (2026-12-05, not yet in the game)
- **Rock Throw:** the rock pops out of the ground at frame 16 (0.27 s), already full size, and follows the approved gravity (0.14 px per frame²). It rises to about 24 px (28 px at the limit), around shoulder height, and falls; no hover. At full hold the punch meets it at waist height (about 12 px) on the way down and hurls it at the enemy.
- **Seismic Stomp:** reaches 2 tiles around the hero (the 5 × 5; the game has 1). No red highlight on the taunt area (the game blinks the area red); the red "!" over each taunted enemy stays.
- **Earth Leap:** the jump animation starts at frame 20 (0.33 s) at full hold; the landing distance scales with the hold up to that point (the kit file has 1.6 s).
- Dust amount 1.4× on the abilities bench.
- Rocks and chunks are drawn in the colours of the game's rock sprite (`assets/effects/rock.png`): a plum-brown body, tan patches on the lit side and a dark plum outline, with the same sizes and shrinking.

## Debris (approved): solid chunks only
- The rock breaks into real chunks (Voronoi fracture) that tumble, bounce and settle as rubble, then fade out.
- No grit, and no chunks-plus-grit mix.
- Starting values: rock size 9 px, 7 chunks, spray speed 1×, bounce 0.3, rubble stays 1.5 s.

## Shockwave (approved): tile heave + cracks
- Whole tiles heave. Each tile pops up and drops back as an expanding ring passes it.
- The lift is largest on the tiles next to the impact (8 px, one terrain level) and drops to 1 px at the edge of the reach.
- The impact tile never changes height (changed 2026-12-05; it used to sink 4 px).
- Cracks spread out from the impact across the moving tiles. Rubble, units and cracks ride the tiles up and down.
- Starting values:
  - wave speed 1.4 cells per frame
  - crest width 8 cells
  - reach 3.5 tiles
  - screen shake 2 px
- Cracks (approved 2026-12-05): **snap open, seal from the tips**.
  - The 7 cracks, 1.6 tiles long, shoot out at about 4× the normal speed, so they're fully open almost the moment the boulder lands.
  - They stay open 0.2 s, then seal back toward the impact over 1.0 s; the crushed spot at the centre is the last to go.
  - Crack pixels are drawn solid (ground × 0.32 inside, a light lip on the top-left edge), never dithered.
  - Bench: `earth-crack-recede.html`.
- Engine note: the game's terrain already moves whole tiles. This look needs the ring to step a tile's height in pixels instead of in full levels; it needs no ground shader.

## Dust (approved 2026-12-05): billow puffs that fade out
- Small solid clouds with three shades: a light top-left, a mid tone and a shaded underside. Their soft outer edge is half see-through.
- Each puff swells a little, drifts outward and rises slightly.
- It fades from the moment it appears (fade starts at 0 of its life) on a curve: opacity = (1 − life share)^2.5, so it drops quickly at first and then lingers faint (approved, fade curve 2.5).
- The opacity moves in eight flat steps, with no dithering. Over the last 30% of its life the puff also shrinks to half its size, so it ends small and faint rather than vanishing all at once.
- When a chunk lands hard, it raises a cloud sized to the chunk (0.9 × the chunk's size); bigger chunks raise a second, smaller puff.
- Starting values:
  - Rock Throw's hit on the enemy: 4 puffs about 2.3–4 px, a little smaller than before (Rock hit cloud slider at 1×).
  - Boulder Crush impact: 9 puffs, 4–6.5 px, lasting 75 frames.
  - A tile dropping back raises 2 small puffs.
  - Travel 1×, rise 0.5, puff size 1×, dust amount 1×, dust life 1×.
- Boulder Crush shows no red area outline.
- Rejected: dithered puffs, the rolling ground ring, fine motes, the fluid cloud, and the split, crumble and wisp break-ups.
- Bench: `earth-chunk-vanish.html` (pause and frame-by-frame controls).

## Chunks disappearing (approved 2026-12-05): pixel steps + shed pebbles
- Every hard landing (falling faster than 0.9 px a frame) shrinks the chunk by up to 20% of its size, more for harder hits. A chunk never drops below 35% of its size from bouncing alone. It raises a landing cloud matching its current size.
- Each chunk starts disappearing 0.1 s after it comes to rest. The ripple delay is now 0, but the slider is still on the bench.
- It shrinks a whole pixel at a time, with the steps spread evenly over 0.6 s. While shrinking it flicks off a few small puffs and 1-pixel pebbles.
- Pebble shedding is at a third of the earlier amount (Shedding 0.33×): on average 2/3 of a pebble per hard landing, and about one pebble for every three it used to shed while shrinking.
- Rejected: sinking into the ground, crumbling, and melting.
- Bench: `earth-chunk-ripple-shed.html`.
