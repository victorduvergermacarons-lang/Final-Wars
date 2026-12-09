# Playtest checklist: fire physics

The fire is now drawn as moving flame (a small fluid simulation on your graphics card)
instead of sprites, burning ground spreads across the ground, and eight Fire abilities
that only existed on paper now work. This list walks through all of it. Tick each line;
note anything that looks or feels wrong, with the ability and roughly when.

**Getting ready**
- [ ] Play from the Godot editor (debug build), with a Fire character, or any character
      and the debug console (` key): `master F12`, `master F16` … for the abilities below,
      `mastery Fire 0` / `mastery Fire 1000` to compare the weakest and strongest look,
      `spawn wolf 1` for something to hit.
- [ ] Escape menu → Gameplay test: "Low graphics fire" is **off**.

## 1. How it looks

- [ ] Fire Stream (F12): a continuous jet from the hand. At Fire Mastery 0 it reaches about
      2 tiles; at 1000 about 5½, hotter (more white and yellow) and wider.
- [ ] The stream splashes and curls around a target it hits, and bursts out where it lands.
- [ ] Flames are pixel art: hard pixels, a dithered edge, no blur, no smoke.
- [ ] A wall or house in front of the fire hides it; fire in front of a unit covers it.
- [ ] The fire looks the same with the game speed slider at ×0.5 (Escape → Gameplay test),
      only slower.

## 2. Burning ground

- [ ] Burning Ground (F08): fire starts in the middle of the area and spreads outward
      across it; it never burns outside the marked area.
- [ ] When the area's time is up the flames go out on time and leave dark burnt ground with
      a few glowing embers.
- [ ] Burnt grass stays dark for about **30 seconds**; burnt stone, earth or paths fade in about
      **5 seconds**.
- [ ] Flowers, weeds and tall grass on the area disappear when it burns, and grow back
      **about a minute** after the fire ends.
- [ ] Nothing burns on water tiles.
- [ ] Flame Dash's trail, Inferno, the Sunscale Drake's breath and dive, and the Salamander
      Hound's ember trail all leave the same kind of spreading ground fire.
- [ ] Turn "Low graphics fire" **on**: the old flame sprites come back for burning ground and
      the abilities; turn it off again.

## 3. Water and air on fire

- [ ] With a Water character in stance 1, stand near burning ground: where the rope's water
      passes low or splashes, the ground fire goes out and the ground looks wet for a while.
- [ ] Water Whip or Frost Shard thrown through flames dims them where they pass.
- [ ] An Air ability (Gust, Air Palm, Air Blast) near fire pushes the flames in its direction.

## 4. The fifteen Fire abilities

For each: cast it at an enemy, look at it at Fire Mastery 0 and at 1000.
- [ ] Fire Punch (F01): a burst from the fist.
- [ ] Fire Kick (F02): a sweeping arc of flame from the foot; the target keeps burning for a
      few seconds. **No timing bar.**
- [ ] Blazing Combo (F09): two punches, then the kick; the last hit pushes the flames past the
      target. **No timing bar.**
- [ ] Fire Dart (F03): a small fast bolt that bursts on the first thing it hits. **No timing bar.**
- [ ] Sun Warrior's Breath (F04): golden motes breathed out.
- [ ] Fire Stream (F12): see section 1. It lasts 2 seconds; with more Fire Mastery it hits
      things farther away.
- [ ] Overheat (F23): sparks fly to the target, flames lick up it for 8 seconds with a heat
      shimmer above it that builds up, then it bursts; enemies next to it are hit by the burst.
      The burn hurts more each second.
- [ ] Fire Whip (F06): the whip reaches out and cracks; the hit lands at the crack, **the same
      time (about ¾ second) whether the target is near or far.** **No timing bar.**
- [ ] Jet Propulsion (F11): the hero rises on jets of sparks with fire splashing under them for
      3 seconds; you can fly over water and low walls; when it ends you come down on the
      nearest ground you can stand on.
- [ ] Phoenix Kick (F15): the hero leaps at the target, trailing sparks and dropping fire,
      lands a tile short of it with a ring of fire; enemies close to the landing are hit when
      you land. Small patches of ground fire where the drops land.
- [ ] Fireball (F07): flies to **where the mouse points** (or the first enemy in the way) and
      explodes; a ragged patch of ground fire is left there. **No timing bar.**
- [ ] Flame Wheel (F10): a spinning kick of fire all around you; everyone next to you is hit.
- [ ] Inferno (F16): place it with the mouse; a red dotted outline blinks for under a second,
      then fire rains down inside it, lights where it lands and spreads over the whole circle
      for 4 seconds. Only enemies inside the outline are hurt.
- [ ] Breath of Fire (F14): a cone of fire about 5 tiles long; enemies hit take more magic
      damage for 8 seconds.
- [ ] Combustion Blast (F18): a thin laser from the eyes, then a beam, then an explosion on the
      target **1 second** after the cast; a patch of burning ground after.

## 5. Playing together

- [ ] Host and join (two instances, see `docs/local-multiplayer-testing.md`): both players see
      the same burning ground in the same places, going out at the same moment.
- [ ] Join a game **while** an Inferno or Burning Ground is burning: you see it burning too.
- [ ] Each player sees the other's Fire abilities.

## 6. Speed

- [ ] Four players (or four instances) cast Fire abilities together, Infernos included: the
      game stays smooth. If it doesn't, note your graphics card.
- [ ] Run the stress bench once (open `tests/visual/fire_bench.tscn`, set the FireBench node's
      **Ability** to `stress`, press F6) and send the three "STRESS" lines from the Output panel.

## Playtest fixes (8 Dec 2026)

- [ ] Fire Punch's flame comes out of the fist, not above it.
- [ ] Jet Propulsion: the hero flies standing up, facing any direction.
- [ ] Hover over an enemy with Jet Propulsion: it takes a small hit every second.
