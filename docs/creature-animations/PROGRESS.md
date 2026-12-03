# Creature animation pipeline: progress

Brief: the user's "8-Direction Creature Animation Pipeline" (2026-12-03). Plan: `PLAN.md`.
How to use the tool: `docs/creature-tool.md`. Branch: `creature-animations` (from `main`).

| Step | State |
|---|---|
| 1. Read and plan | Done, approved 2026-12-03 (answers below) |
| 2. Shared tool + wolf | **Built 2026-12-03, waiting for the user's visual approval** |
| 3. Boar, Moon Jaguar, Anteater, Healer Frog, Axolotl | Not started (in that order, one approval each) |
| 4. Integration and cleanup | Partly done with the wolf (see below) |

## The user's answers to the plan (2026-12-03)

1. Sizes: wolf and boar as in the game; axolotl at its own size (already the boar's);
   anteater and frog scaled down (80% and 65% planned); jaguar native.
2. One style for all six. Chosen: the in-game wolf and boar's (no outline, soft
   shadow), which also matches the tiles. One setting in `content/creatures/rigs/_style.json`.
3. The Moon Jaguar's eyes: both glow.
4. Healer Frog's attack: poison spit.
5. The frog without its ground tile.
6. New creatures (jaguar, anteater, frog, axolotl): art data and preview only, no enemies.
7. Wolf bite: keep the game's 0.24 s.
8. Hit reactions in game: yes (and keep the flash).
9. Hidden parts: no lighter wolf belly in any other facing; the other guesses are fine.

## Step 2: what exists

- Tool code: `tools/creature_studio/` (rig/, export/, the studio scene, `fit_check.gd`,
  `strip.gd`); command line in `autoload/creature_tool.gd`.
- Wolf rig: `content/creatures/rigs/wolf.json`, fitted to the in-game SE idle frame
  (92% outline overlap, 100% colour match where they overlap). Animations: idle (12),
  walk (8), run (8, gallop), bite (15 @ 50 fps, hit on frame 12 = 0.24 s, unchanged),
  howl (9 @ 10 fps, calls the pack at the end, unchanged), hit (5), death (12).
  Palette variant "iron" for the Iron Wolf.
- In the game: `wolf.tres` and `iron_wolf.tres` use `wolf_art_v2.tres` /
  `iron_wolf_art_v2.tres` (written by the tool). Old sheets and art files are kept.
- Game changes: enemies with 8-row art face their exact angle
  (`CreatureAnimator._pick`), creatures with a `hit` sheet play it when hit
  (`CreatureAnimator.note_hit` from `WorldView`), walks and runs can have their own
  stride (`CreatureArtDef.run_px_per_frame` per animation).
- Checks: `tests/unit/test_creature_art.gd` and `test_creature_animator.gd` updated for
  the new wolf (19/19 pass); the full unit suite passed except those two files before
  the update (1012/1015). `tests/visual/creature_v2_shots.tscn` (the wolf in game, new
  and old side by side) and `tests/visual/creature_studio_shots.tscn` (drives every
  studio control; 0 problems) run under xvfb.
- Review images: `docs/creature-animations/wolf/` (contact sheet, reference
  comparison, old vs new, GIFs).

## Old Grizzlehide (from a 3D model, 2026-12-03)

Not part of the rig tool: the WildMesh 3D bear (CC BY 4.0) rendered through the same 2:1
projection and style outside the repo, approved by the user and added to the game
(`old_grizzlehide_art.tres`). See **Creature tool** in `CLAUDE.md`. The scripts that made
it (a three.js renderer and a styling step) aren't in the repo yet.

## Matching the old wolf (2026-12-03, user request)

Goal: the rig's wolf closer to the in-game wolf in SW, SE, NW and NE, same frame counts,
fewer differing pixels per frame. Tool: `tools/creature_studio/match.gd` +
`rig/rig_matcher.gd` (shape, per-frame pose and skeleton passes, scored on all 192 old
frames). Log: `docs/creature-animations/wolf/match_log.md`; pictures
`match_result_<facing>.png` (old / before / now).
- 313.6 -> 223.1 differing pixels per frame (idle 143, run 221, bite 201, howl 186, death 306).
- An unguarded first run reached 213 but melted the wolf into a blob; redone with limits
  anchored to the hand-measured rig (`content/creatures/rigs/anchors/wolf.json`), pose
  limits, colours checked in the search.
- Skeleton: shorter back kept; taller hind legs made the outline better but colours worse
  (not kept).
- **Not exported yet:** the game still shows the earlier export; the self-test will report
  the rig changed until `--export-creatures wolf` is run.

## Known issues / to decide with the user

- N, NE and NW views show the wolf's raised head stacked over its shoulders (the
  reference's pose); the current NE/NW art turned the head sideways instead.
- Turning: no in-between turn frames yet (the facing switches between the 8 rows).
- Export takes about a minute per creature and variant (GDScript); fine for now.

## Notes for a new session

- Godot 4.7.2 isn't installed in cloud containers by default: download
  `Godot_v4.7.2-stable_linux.x86_64.zip` from the godotengine GitHub releases.
  `xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . <scene>` gives a window for
  the visual checks.
- PixelLab drafts and approved stills are on the `art-drafts` branch (`approved/`, `art/<ID>/`).
- After adding new class_name scripts, run `godot --headless --path . --import` once.
