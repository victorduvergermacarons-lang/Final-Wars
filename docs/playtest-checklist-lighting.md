# Playtest checklist: lighting and height (prototype)

A test map to judge whether a Sea of Stars–style look (day and night, lamps and torches,
shadows, stacked height levels) works for our game. Nothing in the real zones changes.

## Getting there

- [ ] In the Godot editor, open `scenes/prototype/lighting_test.tscn` and press **F6**.
      You start as "Lumen", a Fire hero who knows Fire Punch, Fire Dart, Fireball, Fire Stream, Flame Wheel and Combustion Blast, on
      the test map.
- [ ] Or, in any game started from the editor: press **`** (the key under Esc) to open the
      console and type `goto lighting_test`.
- [ ] The map is not linked to any other map, and a game exported for players doesn't
      have it.

## Height and layers

- [ ] There are three levels: the grass (bottom), the stone terrace in the middle (a grey
      rock cliff all round it) and the rocky plateau in the far corner.
- [ ] Climb the stairs on the terrace's east side (two steps) to get onto the terrace,
      and the stairs on the plateau's east side to get up there.
- [ ] Walk off the plateau's edge anywhere but the stairs: you drop onto the terrace.
      Try to walk back up the cliff: you can't (it's three levels, your Jump is two).
- [ ] The terrace's cliff can't be climbed from the grass either; only the stairs work.
- [ ] Walk behind a tree, a stone pillar, the lamp posts: they hide you.
- [ ] Walk into the courtyard through the stone archway on its east side. When
      you stand inside, just behind the arch, the arch is drawn in front of you; when
      you stand under it, its top covers your head; in front of it, you are in front.
- [ ] The courtyard is open toward the camera: its two walls are the back ones. Walk
      behind them (on the terrace to the north and west): they hide you.
- [ ] Spawn an enemy (console: `spawn wolf`) and lead it behind the trees and the
      walls: it is hidden the same way.

## Day and night

- [ ] The whole map slowly changes colour: a pink dawn, a white day, an orange dusk and
      a dark blue night. One full day takes **2 minutes** (set in
      `content/prototype/lighting/lighting_test.tres`, *Cycle Seconds*).
- [ ] Esc → **Gameplay test** → *Time of day*: **Dawn**, **Day**, **Dusk**, **Night** stop
      the day at that hour; **Let it run** starts it again. Console: `time night`,
      `time hold dusk`, `time run`.
- [ ] With two players (one hosts, one joins), both see the same hour at the same time,
      and the buttons change it for both.

## Lamps, torches and fire

- [ ] At night the two torches on the courtyard's walls light the wall around them and
      the courtyard floor in front, warm and flickering; the torch on the cliff face and
      the fire lamp on the grass throw a warm pool of light on the ground.
- [ ] The Sunstone lamps (iron posts with a gold crystal: one at the top of the terrace's stairs, one on the
      plateau) glow gold and steady; they still give a little light by day.
- [ ] Lights are much stronger at night than by day.
- [ ] Throw a Fire Punch (target a dummy or a wolf next to you): a bright orange flash
      lights the ground and the people around it.
- [ ] Cast Fireball: its light flies with it, and it flashes where it bursts; its fire
      on the ground keeps giving light while it burns (Burning Ground, Inferno and
      Combustion Blast's fire too).
- [ ] Hold Fire Stream: the ground between you and its target is lit while it flows.

## Shadows

- [ ] Stand on the terrace behind the courtyard's walls at night (north or west of them):
      the courtyard's torches light the inside, but not the terrace behind the walls.
- [ ] From the plateau, the light of its Sunstone lamp stops at the cliff edge: the
      terrace below stays dark.
- [ ] By day, the cliff, the walls, the pillars and the trees cast a soft shadow on the
      ground to their lower right.
- [ ] At night, stand near a torch or the fire lamp: your hero casts a shadow on the
      ground, away from the light. Walk around the lamp: the shadow turns.
- [ ] The lower ground looks a little darker than the high ground, more so at night.

## Normal maps

- [ ] Esc → **Gameplay test** → *Normal maps*: switch it off and on while standing near a
      torch at night. On: your hero, the wolf, the salamander hound, the stone walls,
      the cobbles, the cliff face, the wooden wall, the archway and the trees are lit on
      the side facing the light and darker on the other side. Off: they are lit evenly.
- [ ] Only these have normal maps for now; everything else is lit evenly either way.

## Lighting cost

- [ ] Esc → **Gameplay test** → *Lighting cost*: **Auto** (the default: the glow version
      on a laptop's built-in graphics, Full on a gaming graphics card), **Full**, **Saver** (only the big lamps
      cast shadows; fire merged into a few lights) and **Saver, fire as a glow** (fire paints
      a soft orange glow instead of lighting). Cast Fire abilities at night in each: which
      looks good enough, and which feels smooth?

## Switching it all off

- [ ] Esc → **Gameplay test** → *Lighting*: off brings back the map exactly as the game
      looks today (no tint, no lights, no shadows).
- [ ] The other maps (Millbrook, the Crossing…) look exactly as before: they have no
      lighting.

## Speed on your computer

- [ ] In the Godot editor, open `tests/visual/lighting_check.tscn` and press **F6**. The
      demo plays four times (as the game looks now, full lighting, Saver, Saver with the
      fire as a glow), about 30 seconds each, then a black panel shows the frame rate of each pass
      on your graphics card. The same text is saved to `lighting_check.txt` (the panel
      shows where). Esc quits.
- [ ] Send us that file (or a photo of the panel).

## Tell us

- Does the night feel like Sea of Stars' campfire scene? Too dark, too blue, too orange?
- Are the torches too strong or too weak? Do they flicker too much?
- Do the normal maps make characters look better, or noisier?
- Which height situations looked wrong (someone drawn in front of a wall they're behind,
  or the other way round)?
