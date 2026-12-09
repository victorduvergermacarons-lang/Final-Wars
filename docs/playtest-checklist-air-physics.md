# Playtest checklist: air physics (branch `feature/air-physics`)

What changed: every Air ability now moves real air. The wind pushes, spins, lifts and
starves the fire and the bent water around it, and the 21 Air abilities all play as the
approved bench (`air-ability-reference.html`) shows them. This list is for checking it in
the game; tick each line.

## Getting ready

- Start the game from the Godot editor (debug build), so the debug console works.
- Make an **Air** character (element screen). Open the console with ` (backquote).
- `mastery Air 1000` lets you use every Air ability. `cast A10` (or any ID below) casts it
  for real toward your mouse, with no cooldown or mana. `cast A10 20 15` casts at tile (20, 15).
- For fire and water to play with: a second player (Host / Join) who is a Fire or Water
  bender, or `spawn salamander_hound` for enemy fire.
- Try each ability once with `mastery Air 0`, once with `mastery Air 1000`: everything
  should get bigger, stronger or longer at 1000.

## The air and the fire

- [ ] Air Palm (A01) or Air Blast (A05) into an **enemy's** flame (a Fire Stream, a hound's
      fire): the flame is turned around and races back at its caster, glowing **gold**.
- [ ] If that enemy firebender is within about 3.5 tiles, he is interrupted and shows
      **circling stars** over his head for about 1.5 s. A boss is only interrupted.
- [ ] Hold Gust (A02) and sweep the mouse: the turned flame follows to the enemy nearest
      your aim (it switches targets as you sweep).
- [ ] Near air, an ally's flame has a **green** edge and an enemy's a **red** edge. Far from
      any air, there are no green/red edges.
- [ ] An ally's flame caught in your spin (Vortex A06, Cyclone Spin A13) gets hotter, not put out.
- [ ] Vortex over enemy flame: the flame is pulled round into it and thrown back out again
      and again while it lasts.
- [ ] Stolen Breath (A07) or Suffocate (A12) on an enemy firebender: his flame round him
      dies quickly. An **ally's** flame inside is never made hotter and allies are never
      healed by it.
- [ ] Updraft (A16) or Tornado (A10) where an ally's fire passes: the column lights up (a
      fire tornado).
- [ ] Air Sphere (A11) on yourself: an enemy's fire that reaches it is caught and spun round
      the bubble. Your next cast flings it out all round.

## The air and the water

- [ ] Air Palm across an **ally** waterbender's rope: you and the waterbender each heal a
      little (green "+" mist).
- [ ] Spin abilities (Vortex, Cyclone Spin) on an **enemy** waterbender's rope (duel a
      friend): his rope is ripped away, he leaves his Water stance and can't take one again
      for 3 s ("water ripped").
- [ ] Air Blade (A22) through an enemy's rope: the rope drops.
- [ ] Pressure Lock (A18) on a waterbender whose Water Mastery is below your Air Mastery:
      his rope is pinned (dropped).
- [ ] Storm Front (A17) rolling over a rope or water: from then on it rains behind it, and
      the rain puts flame out in steam.

## Each ability

| ID | Ability | What to check |
|----|---------|---------------|
| A01 | Air Palm | Knocks an enemy beside you back a tile; a short arc of air. |
| A02 | Gust | Hold it: a stream of puffs follows your mouse for up to 3 s; interrupts a cast. |
| A03 | Air Step | 10 s glide with W A S D: a dash each time you change direction, smooth speed; crosses holes, drops from a height without a fall; a wind charge. |
| A22 | Air Blade | A fast thin blade; hurts the first enemy. |
| A04 | Wind Snare | A gust flies straight; the first enemy it touches is lifted up (drawn in the air) and can't move for 5 s. |
| A07 | Stolen Breath | Pale wisps spiral into the target; it is silenced 2 s. |
| A09 | Air Scooter | 12 s ride on a spinning ball: builds speed holding a direction, sheds it on turns; running into an enemy hurts and shoves it; a hit knocks you off. |
| A17 | Storm Front | A wall of wind rolls forward: enemies it passes are hurt and slowed, allies get Haste. |
| A05 | Air Blast | A wide push: knockback 3, more damage if it slams into a wall. |
| A11 | Air Sphere | A bubble on the target (or nearest to your aim, or you) for 4 s: enemy shots bounce back at their shooter. On an enemy, his own shots die as they leave it. |
| A14 | Wind Walk | Blink up to 7 tiles; puffs of air at both ends. |
| A06 | Vortex | Enemies within 2 tiles of the spot are pulled toward it. |
| A16 | Updraft | The enemy is thrown high (drawn up in the air) for 2 s, then slammed down and hurt. |
| A12 | Suffocate | Hold it: the enemy is stunned and hurt every second for up to 3 s. |
| A19 | Sky Dancer | 10 s of flight with W A S D: over walls, water and cliffs (not house walls); speeding up swoops you lower, slowing lifts you back up after a moment. |
| A10 | Tornado | Appears at your aim; enemies it touches are caught (drawn up in it) and carried for 5 s, then dropped. **Drag with the left mouse button** to send it: press where it is, drag the way it should go (further = faster), let go and it keeps going. Press again to set a new point to drag from. |
| A13 | Cyclone Spin | Rings of air round you; enemies beside you are knocked back 2 tiles. |
| A18 | Pressure Lock | A ring closes on the spot you aim at, then enemies inside are **squashed flat** (drawn half height) and can't act for 2 s. |
| A20 | Weightless | Every ally near you glides for 20 s; feathers drift round them. |
| A15 | Hurricane | A big slow storm for 6 s: rain, gusts; enemies inside are hurt, slowed and shoved about. |
| A21 | Eye of the Storm | With A21 mastered (`master A21`), Hurricane also lifts every enemy inside, carries them round into the middle and drops them there, stunned. |

## Playing together (two or more players)

- [ ] Everyone sees the same Tornado in the same place, moving the way its caster drags it.
- [ ] Everyone sees an enemy lifted by Updraft or caught by Tornado up in the air.
- [ ] Everyone sees another player gliding (Air Step) or flying (Sky Dancer).
- [ ] A player who joins (or walks into the zone) while a Tornado, Hurricane, Storm Front
      or Pressure Lock is going sees it too.

## Smoothness

- [ ] Four Air players casting Hurricane, Tornado, Storm Front and Cyclone Spin at once next
      to fire and water: the game stays playable. Note your frame rate if it drops.

## Playtest fixes (8 Dec 2026)

- [ ] After Air Step, no faint puff stays around the hero.
- [ ] Air Step goes about a third further on one press.
- [ ] The Tornado holds an enemy for about a second and a half before throwing it.
- [ ] Wind Fists shows clear white wind streaks from the fist on each punch.
- [ ] Glide down a high ledge with Weightless a few times: the frame rate stays the same. If it drops, note the zone and the spot.
