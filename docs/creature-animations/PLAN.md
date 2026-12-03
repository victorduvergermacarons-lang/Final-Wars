# Creature animation pipeline: plan (step 1 of 4, for approval)

Branch `creature-animations`, made from `main` (2026-12-03). Nothing is built yet: this is
the "read and plan" step. It covers the art rules found in the project, the frame size of
each creature, the animation list of each creature, the approach, and open questions.

Scale lineup (every creature at its reference's own pixel size, on a game grass tile, with
the hero): `docs/creature-animations/plan_scale_lineup.png`.

## 1. What I read

| Source | What it is | Notes |
|---|---|---|
| `reference/creatures/*_concept.png` | Your six images, added under the names in your brief, plus `hound_se.png` copied from `art-drafts` | See the facing column below |
| `assets/creatures/wolf/` | Critter-pack wolf, 64×64 frames, rows SW SE NW NE; idle 4, run 8, bite 15, howl 9, death 12 | `wolf_concept.png` is exactly the SE idle frame enlarged 3× |
| `assets/creatures/boar/` | Critter-pack boar, 41×30 frames, idle 7 + run 4 only (no attack or death art; the game uses the lunge and tip-over fallbacks) | `boar_concept.png` is the SE idle frame enlarged 3×. NW/NE are mirrors of each other, and so are SW/SE |
| `assets/heroes/pl01/` | The hero, 48×48 frames, **8 rows** (sw se nw ne s e n w), feet (24, 38) | The loader already supports 8 rows (`CreatureArtDef.direction_for_angle`) |
| `content/heroes/pl01_anchors.json` (via `anchors_path`) | Per-frame anchors: art px from the feet, x right, y up | I'll write the same format for creatures |
| `art-drafts`: `approved/EN-05-1.png`, `art/EN-05/` | Moon Jaguar still (48×48 canvas, body 44×33) and its PixelLab 8-dir and animation drafts | `moon_jaguar_concept.png` is EN-05-1 enlarged 2× |
| `art-drafts`: `art/AN-02/AN-02-8`, `AN-02-9` | Anteater (64×48 canvas) and axolotl (48×48) stills | Identical to the concepts at 1× |
| `art-drafts`: `approved/TR-02-3.png`, `art/TR-02/` | Healer Frog still, 8-dir sheet, hop and idle animations facing screen-right (PixelLab calls it "south-east") | These right-facing hop and idle loops are the style target |
| `art-drafts`: `art/TR-03/swamp_alligator.aseprite`, `art/BE-02/granite_tortoise.aseprite` | RGBA, one layer per direction (SE, NE), one tag per animation, 9 frames per tag | The Aseprite format to match |

Facing of each reference (in screen terms): wolf SE, boar SE, anteater SE, axolotl SE,
jaguar SW (faces left), frog SW (faces left).

None of the Moon Jaguar, Anteater, Healer Frog or Wellkeeper Axolotl exists in the game
yet (no enemy, NPC or zone entry). See question Q6.

## 2. Art rules found in the project

**Camera and grid**
- A tile is 32×16 art px on top (`iso_basic`: 32×32 cells, `top_y` 8). One height level is
  8 art px. The world draws art at 2× (`PixelCamera.ART_SCALE`), at whole-pixel zooms only.
- Grid axes run at 2:1 on screen. **SE and NE (and SW, NW) are the grid axes**: a creature
  facing SE walks along a 2-px-across / 1-px-down line. **E, W, N and S are grid diagonals**
  (screen-horizontal and screen-vertical). The hero's rows follow this; enemies today pick
  only the 4 grid facings (`CreatureArtDef.direction_for`).
- The rig works in 3D grid space and is drawn through this exact projection, so every
  facing lines up with the grid by construction (no rotated or skewed sprites).

**Pixel density and size.** Every approved sprite is 1 art px = 1 art px: none are
resampled. The hero is 17×32 (SE idle). Sizes in the lineup:

| Creature | Reference body (SE/SW still) | Compared with the hero |
|---|---|---|
| Wolf (game) | 26×28 incl. shadow, body 25×25 | knee to chest high |
| Boar (game) | 37×24 | long and low |
| Moon Jaguar | 44×33 | larger than the boar |
| Anteater | 49×38 incl. the raised tail | the biggest of the six |
| Healer Frog | 20×18 | knee high |
| Axolotl | 32×37 incl. the raised tail | as big as the boar |

**Style.** There are two styles in the approved art:
- *Critter pack* (wolf, boar, salamander hound): 6–15 colours, **no outline** (edge pixels
  are as bright as the inside), soft drop shadow baked in, flat shading.
- *PixelLab* (hero, jaguar, anteater, frog, axolotl): 10–47 colours, a **dark selective
  outline** (the jaguar's edge is near-black, the anteater's and frog's a dark tone of the
  body), more shading.

In every sprite the top is lighter than the bottom: light comes from above, slightly from
the camera side. No sprite has semi-transparent pixels except the baked shadows.
Proposal: each creature keeps its own reference's style (colour count, edge treatment),
since that is what "matches the reference" means; the shared renderer has an outline
setting per creature. See Q2.

**Filtering.** Nearest-neighbour, whole scales, no blur, no dithering unless the reference
has it (none does), no single pixels that flicker from frame to frame (the self-test
checks this).

## 3. Frame size per creature (proposed)

Frames are bigger than the body so N/S views, leaps, death sprawls and the shadow never
touch the frame edge (the self-test fails a frame with an opaque pixel on its border).

| Creature | Body size (Q1) | Frame | Feet point | Notes |
|---|---|---|---|---|
| Wolf | as now (25 long) | 64×64 | (32, 46) | Unchanged, so the wolf code, hit frames and corpse timings keep working |
| Boar | as now (37 long) | 64×48 | (32, 38) | Was 41×30: too tight for the charge, the death and the N/S views |
| Moon Jaguar | 44 long (native) | 80×64 | (40, 50) | Room for the pounce arc |
| Anteater | 49 → 40 long (80%) | 72×56 | (36, 44) | Recommended smaller; native would be bigger than the jaguar |
| Healer Frog | 20 → 13 long (65%) | 40×48 | (20, 38) | Recommended smaller ("a frog is small"); tall frame for the hop |
| Axolotl | 32 → 24 long (75%) | 56×48 | (28, 38) | Recommended smaller; the raised tail needs height |

Sheets: one PNG per animation, 8 rows in the hero's order (sw, se, nw, ne, s, e, n, w),
frames left to right. A `no_shadow/` copy for the hit flash, as today.

## 4. Animations per creature (proposed)

Frame rates are chosen so frames fall on the 20 Hz sim tick where it matters (20, 10 fps);
the game already picks every frame from host time, so speed never depends on the frame rate.
Walk and run cycles play by distance walked (`run_px_per_frame`, measured from the planted
foot by the tool and written into the art data).

**Core set for all six:** `idle` (breathing, blinking, ears/tail/gills/throat), `walk`,
`run` (or the creature's own gait), an attack, `hit` (new, 0.2–0.3 s), `death` (collapse,
go limp, settle; ends lying still for the corpse timer).

| Creature | Animations (frames @ fps) | Events in the metadata | Ties to game data |
|---|---|---|---|
| Wolf | idle 8@6 · walk 8 · run 8 · bite (lunging) 15@50, hit frame 12 · howl 9@10, calls the pack as it ends (0.9 s) · hit 5@20 · death 12@10 | bite_hit, howl_call, footsteps | Keeps every sheet name, hit frame and timing the game uses now (bite lands at 0.24 s, howl 0.9 s) |
| Boar | idle 8@7 · root (idle variant) 12@8 · walk 8 · run 6 · charge_windup (pawing) 16@25 = 0.64 s · charge 6 · tusk_hit 8@33, hit frame 8 = 0.24 s · hit · death 12@10 | tusk_hit, charge_launch, paw_scrape | `boar_gore` 0.24 s wind-up, `boar_charge` 0.64 s wind-up |
| Moon Jaguar | idle 10@6 · walk (stalk: low, slow) 8 · run 8 · water_walk 8 (ripple anchor per paw) · pounce_swipe 14@20 · hit · death 14@10 | swipe_hit, pounce_launch, land, paw contacts | No game data yet: hit frames become the wind-ups when it is added |
| Anteater | idle 10@6 · walk 8 · run 8 · claw_swipe 10@20 · dig 12@10 (loops) · raise_mound 14@12 (mound anchor, rise frame) · hit · death 14@10 | swipe_hit, mound_rise, dig_scrape | As above |
| Healer Frog | idle (throat inflation, blink) 12@8 · glow_pulse 12@10 (glow-centre anchor) · hop 10@15: crouch, launch, airborne (body clear of the ground), land, settle · attack (tongue flick or bump, Q4) 8@20 · hit · death 12@10 | hop launch/land, hit | Style target: the approved right-facing hop and idle |
| Axolotl | idle (gills ripple) 10@6 · crawl 8 · swim 10 (body undulating, gills trailing) · mist_heal 14@12 (mist anchor) · water_lash 10@20 (lash origin anchor) · hit · death 12@10 | mist_release, lash_hit | No game data yet |

Turns: a creature turning by 45° shows one in-between frame where the head leads
(a short `turn` pose per neighbouring pair, made from the rig). Transitions idle ↔ move ↔
attack ↔ hit are blended by starting each animation from the rig's current pose, checked in
the preview and in the transition GIFs.

## 5. Approach

**One 3D rig per creature, drawn through the game's own projection.**
- *Rig* (data file per creature, `content/creatures/rigs/<id>.tres` or JSON): a skeleton of
  bones in grid space (spine chain, neck, head, jaw, legs as 2- or 3-bone chains, tail,
  ears, gills, tusks), each with a simple solid (ellipsoid, tapered capsule or a flat shape
  for ears and tusks), a colour ramp sampled from the reference, and markings fixed to the
  body surface (rosettes, back bands, frog spots, belly colour) so they move with it.
- *Colours from the reference itself:* the reference is projected onto the rig from its own
  facing (camera projection), so the colour and markings of every body point come from the
  approved pixels; the far side takes the near side's colours (the creatures are
  left-right symmetric except where noted). The SE view is then compared with the
  reference, pixel by pixel (silhouette overlap and colour difference), and the rig
  proportions are adjusted until they match.
- *Drawing:* each frame is rasterised at 1× with a depth buffer through the iso projection
  (near and far legs overlap correctly in every facing), shaded with the fixed light and
  snapped to the creature's ramp, then cleaned: the outline rule, orphan pixels removed,
  thin parts kept at least 1 px wide.
- *Motion (shared code):* gait cycles with per-leg phases (walk, trot, gallop, bound for
  the jaguar's pounce, hop for the frog, lateral undulation for the axolotl); feet planted
  in world space with 2-bone IK so they don't slide and point the way the body faces;
  spring-damper chains for tails, ears and gills, stepped at a fixed 1/60 s inside each
  frame and run for two cycles so loops close without a seam; anticipation and
  follow-through as keyed poses with eased curves, not one sine on every part.
- *Determinism:* only the tool's own arithmetic (no physics engine, no randomness except a
  fixed seed); a re-run must give the same pixels, which the self-test checks by hashing.
  Floating-point results from `sin`/`cos` could in theory differ between operating systems;
  the self-test will tell you on your PC.

**Why not cut the reference into 2D parts?** That reproduces the SE view perfectly but
cannot draw N, S or NE, and mixing it with a 3D rig would make the views disagree, which
is the PixelLab failure again. The 3D rig with projected reference colours is the one
technique that keeps the creature the same in all 8 facings. The trade-off: the rig's SE
view will be close to the reference, not pixel-identical. I'll report the remaining
differences per creature.

**Mirroring.** W, SW and NW are drawn mirrored from E, SE and NE where the creature is
symmetric. The Moon Jaguar's single glowing eye (Q3) breaks this, so its W, SW and NW
would be drawn from the rig instead.

**Palette swaps** (the Iron Wolf): a palette map in the creature data (ramp → new ramp),
applied when exporting, so the Iron Wolf gets its own exact sheets. The current shader
recolour keeps working meanwhile.

## 6. Output and tools

- `assets/creatures/<id>/v2/<id>-<anim>.png` (+ `no_shadow/`), `<id>.json` metadata: frame
  size, frame count, fps, loop, feet point, rows and which are mirrored, events (hit,
  footsteps, call), anchors per frame (mouth, head, feet, glow, mound, mist, lash), in the
  hero anchors' format so `CreatureArtDef.anchor()` reads them. The old sheets stay until
  you approve the new ones; `<id>_art.tres` switches to the new ones in the integration step.
- `art/creatures/<id>/<id>.aseprite`: written directly (one RGBA layer per facing, one tag
  per animation, like the alligator and tortoise). **Your edits come back in** with the
  preview's Import button (or `-- --import-creature <id>`): changed frames are stored as
  overrides (`art/creatures/<id>/edits/`) and laid over the rig's output on every export,
  so a re-run keeps them; if the rig changes under an edited frame, the tool lists it.
- Command line: `godot --headless --path . -- --export-creatures [id]` and
  `-- --creature-self-test` (non-zero exit on failure). This needs a small autoload,
  `CreatureTool`, that does nothing unless one of those flags is given (a structure change:
  please approve).
- Preview: `tools/creature_studio/creature_studio.tscn` with the pickers, speed, pause,
  frame-step, slow motion, all-8-directions grid, rig / foot-contact / anchor toggles, the
  reference beside it, a keyboard-driven test area on real terrain with the hero, export,
  import and re-export buttons.
- Checks: per creature a labelled contact sheet (reference at the top, every animation ×
  8 facings), GIFs of every loop, the turn ring and the transitions, all in
  `docs/creature-animations/<id>/`. I run the tool headless here (Godot 4.7.2 works in this
  container) and look at the images myself. What I can't check here: the preview's
  interaction by hand and the look in a real window, so I'll give you steps for that.

## 7. Order of work

1. This plan → **your approval**.
2. Shared tool + the wolf, end to end, in the game → **visual approval**.
3. Boar → Moon Jaguar → Anteater → Healer Frog → Axolotl, one at a time, each approved.
4. Integration (animator: 8-way facing for enemies, hit reactions, new sheet names), cleanup.

Progress: `docs/creature-animations/PROGRESS.md`.

## 8. Open questions

- **Q1 Sizes.** Keep the wolf and boar as they are, the jaguar native (44 long). Shrink the
  anteater to 80%, the frog to 65% and the axolotl to 75% (my recommendation), or keep all
  at their reference's size? Only a number in each creature's data either way.
- **Q2 Style.** Each creature keeps its own reference's edge style (wolf and boar no
  outline; jaguar, anteater, frog and axolotl a dark outline)? Or one style for all six?
- **Q3 Moon Jaguar's eye.** The reference shows one glowing blue eye (the near one). Do both
  eyes glow, or only one (and which: its left or its right)? This decides whether its
  left-facing views can be mirrored.
- **Q4 Healer Frog attack.** It's a quest creature; what is its attack: a tongue flick, a
  poison spit, or a body bump? (The brief's core set asks for one.)
- **Q5 Frog reference and ground tile.** The frog image I received has no ground tile in it
  (20×18 frog on a transparent 26×24 canvas, same as `approved/TR-02-3.png`). Is there
  another version with the tile, or is this the right one?
- **Q6 New creatures in the game.** The jaguar, anteater, frog and axolotl have no enemy or
  NPC data yet. For integration, art data plus the preview only (my recommendation), or
  should I also add them as enemies (stats, abilities and spawns are design decisions you
  would give me)?
- **Q7 Wolf bite timing.** The game plays the bite at 50 fps (hit frame 12 → 0.24 s); the
  design doc still says 30 fps (0.4 s). I'll keep the game's 0.24 s. Correct?
- **Q8 Hit reaction in game.** Enemies only flash white when hit today. Play the new `hit`
  animation as well (0.2–0.3 s, interrupted by anything else), keeping the flash?
- **Q9 Unseen parts** (my guesses, consistent with the references, no new features):
  - wolf belly and back lighter grey as on the chest;
  - boar's far tusk the same as the near one, the back plain black with the bristle ridge;
  - jaguar rosettes continuing evenly on the far side and the back;
  - anteater's back bands (white and dark stripes) running across the spine, so both sides
    show them, and the belly the body's tan;
  - frog's back yellow spots continuing on the far side, belly white as in the 8-dir draft;
  - axolotl gills the same on both sides, belly pink all along.
- **Q10 Branch.** I made `creature-animations` from `main` (the session's branch was a month
  behind and lacks the boar and hero sheets). Branch names can't contain spaces.
