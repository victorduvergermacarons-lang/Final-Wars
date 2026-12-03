# Creature tool: 8-direction creature animations

The creature tool turns one approved creature picture into game-ready pixel-art
animations in all 8 facings. Each creature has a **rig** (a simple 3D body made of
rounded solids, built once to match the approved art); every facing and every
animation is posed from that same rig and drawn onto the pixel grid, so the creature
looks the same from every side. No outside service is used (no PixelLab); everything
runs inside Godot, in GDScript.

Plan, decisions and progress: `docs/creature-animations/PLAN.md` and
`docs/creature-animations/PROGRESS.md`.

## Running it

**Preview (Creature Studio).** Open `tools/creature_studio/creature_studio.tscn` in the
editor and press **F6** (Run Current Scene).
- Left column: creature, animation, facing (or "All 8 facings"), speed, Play/Pause,
  "< Frame" / "Frame >", slow motion, and the overlays: rig (bones), foot contacts
  (green = on the ground, red = in the air), anchors (mouth, head...), shadow.
- Middle: the approved reference beside the animation, at the same pixel size.
- Bottom: a test field on the game's grass with the hero standing there for scale.
  Steer the creature with **WASD or the arrow keys** (8 directions); hold **Shift** to
  run. It walks, runs and idles and picks its facing from where it goes.
- Buttons: **Re-export this creature**, **Re-export all creatures**, **Import Aseprite
  edits…**, **Import edited sheet PNG…**, **Open export folders**, **Reload rig file**
  (after editing a rig file by hand).

**Export from a terminal** (no window):

```bash
godot --headless --path . -- --export-creatures
```

Add creature ids to export only some (`-- --export-creatures wolf`), and
`--no-reviews` to skip the contact sheets and GIFs (faster). About a minute per
creature and palette variant.

**Self-test:**

```bash
godot --headless --path . -- --creature-self-test
```

It bakes every creature twice and checks that both bakes give exactly the same
pixels, that the files in the project are what the rig makes now, that no frame
touches its edge (cut off), that every number in the metadata is valid, and that each
sheet's size matches its metadata. It prints the problems and exits with code 1 if
there are any.

## What it writes

For creature `<id>`:

| File | What |
|---|---|
| `assets/creatures/<id>/v2/<id>-<anim>.png` | One sheet per animation: frames left to right, 8 rows (SW, SE, NW, NE, S, E, N, W, the hero's order) |
| `assets/creatures/<id>/v2/no_shadow/…` | The same without the baked shadow (the hit flash uses these) |
| `assets/creatures/<id>/v2/<id>.json` | Metadata: frame size, feet point, rows, per animation its frames, frame rate, loop, events (hit frame, howl call...), footstep frames, distance per frame; per-frame anchors (feet, mouth, head, effect points) in the hero anchors' format; foot contacts; a hash of every pixel |
| `content/creatures/<id>_art_v2.tres` | The game's art file for these sheets, written by the tool (never edit it by hand) |
| `art/creatures/<id>/<id>.aseprite` | For hand corrections: one layer per facing, one tag per animation |
| `docs/creature-animations/<id>/` | Review images: `contact_sheet.png` (every animation × 8 facings, the reference at the top), `reference_compare.png`, and `gifs/` (every animation in 8 facings, walks and runs moving over the grass, turning on the spot, transitions) |

Palette variants (the Iron Wolf) get their own sheets: `<id>_<variant>-<anim>.png`.

## Correcting frames by hand

1. Open `art/creatures/<id>/<id>.aseprite` in Aseprite. Each facing is a layer (only SE
   is visible at first; show the one you want), each animation a tag.
2. Paint over any frames. Save (keep the file's size and its layer and tag names).
3. In Creature Studio, press **Import Aseprite edits…** and pick the file. Or, in a
   terminal:

   ```bash
   godot --headless --path . -- --import-creature <id>
   ```

4. The frames you changed are stored in `art/creatures/<id>/edits/` and laid over the
   rig's output on every export, so re-running the tool keeps them. If a later change to
   the rig changes a frame you corrected, the export says so ("Edited frame … the rig's
   output changed"), so you can check it. Frames you set back to the rig's output drop
   their edit. Palette variants don't take hand edits (they are painted in the base
   colours).

You can also edit an exported sheet PNG directly (`assets/creatures/<id>/v2/<id>-<anim>.png`,
same layout) and bring it back with **Import edited sheet PNG…**.

## The rig file

`content/creatures/rigs/<id>.json`, plus the shared look in `content/creatures/rigs/_style.json`
(light, shadow, colour steps; one style for every creature). Units are "true pixels":
one tile is 22.6 along a grid axis; the creature faces +forward, "left" is its left,
"up" is up; the origin is on the ground between its feet and lands on the frame's feet
point.

- `frame`, `feet`: frame size and the feet point (the pixel on the tile centre).
- `references`: the approved picture(s): file, the region of it, which way it faces,
  and where the creature's origin is in it. Colours are taken from the first.
- `materials`: colour ramps (dark to light) sampled from the reference.
- `bones`, `legs` (IK legs: hip, segment lengths, stance), `parts` (ellipsoids and
  tapered limbs on bones; `"mirror": true` makes the right-hand copy), `marks` (eyes,
  nose: small coloured spots, which can close for a blink), `springs` (tails, ears:
  follow-through), `anchors` (named points written per frame).
- `animations`: frames, fps, loop, `gait` (walk, trot, gallop, bound, crawl: feet stay
  planted while the game moves the sprite) and `tracks` (keyframes per channel, e.g.
  `"head.pitch": [[0, 0], [0.5, 30], [1, 0]]`, times 0–1 over the animation).
- `game`: what the game's art file needs (which ability plays which animation and its
  hit frame, recovery frames, corpse timings).
- `variants`: palette swaps.

**Fitting a rig to its reference.** After measuring a rig by hand, the fitter adjusts
its sizes and positions a little to match the reference's outline:

```bash
godot --headless --path . -s res://tools/creature_studio/fit_check.gd -- <id> /tmp/fit.png --fit --write --turn
```

Without `--write` it only shows the result. `/tmp/fit.png` shows reference | rig |
difference; `/tmp/fit_turn.png` the 8 facings. To see one animation quickly:
`-s res://tools/creature_studio/strip.gd -- <id> <anim> /tmp/strip.png se,s,w 3`.

## How the drawing works

- **Projection:** the game's own 2:1 view; SE faces grid +x, so every facing lines up
  with the grid.
- **Colours:** every point of the body takes the colour the approved reference shows
  there (or, for the side the reference can't show, the colour of the matching point
  on the other side). It is then lit by a fixed light from above, toward the camera,
  moving at most one colour step, so the creature keeps its own colours.
- **Pixels:** 4×4 samples per pixel. A pixel is filled when half its samples hit the
  body, and it takes the most common colour, so colours are never blended. Single stray
  pixels are removed.
- **Shadow:** each body part's outline straight down on the ground, soft, in the
  wolf's shadow colour; it stays on the ground when the body leaves it.
- **Motion:** legs are placed with IK on planted feet; tails and ears follow through on
  springs simulated at a fixed 1/120 s; loops are simulated for three cycles so they
  close without a seam. Nothing is random: the same rig always gives the same pixels.
