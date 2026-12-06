# Water physics abilities: the Water bench, final values (2026-12-06)

Companion to `water-physics-abilities.md` (the earlier approved demo decisions) and the Claude Code prompt `water-bench-implementation-prompt.md`. This replaces the 2026-12-02 version of this file: every value below is the bench's current default, which includes everything approved in the browser and exported on 2026-12-06.

Bench: `water-ability-reference.html` (project doc, the source of truth for the look and the code to port). Built from `design/Water_Stance_Plan.xlsx` (sheets Water kit and Mechanics), branch `feature/stances-ultimates`.

- **Mastery:** every look value has a Mastery 0 value and a Limit; shown = Mastery 0 + (Limit − Mastery 0) × g, g = x ÷ (180 + x).
- **Units:** ground px (1 tile edge = 22.63 px; screen tile 32 × 16), frames at 60 a second unless the unit says s, heights in px (8 per level).
- **Hitboxes** keep the same value at every Mastery unless the row says it scales.
- Values marked * are still guesses (tuned on the bench but never confirmed as final numbers).
- Same numbers as JSON: `water-bench-approved.json`.


## Water stance (rope)

### Water stance (the rope) (approved)

**Control:** Stance button, tap  
**Effect:** Switch to the water rope (24 points, refilled from the pouch or nearby water).  
**Look and behaviour:** Approved rope (water_whip_reference.html). Cast drains it and forms it again from the pouch.  
**Gameplay work:** -  
**Idle look while it is selected:** rope  

| Setting | Mastery 0 | Limit |
|---|---|---|
| Orbit radius (px) | 24 | 24 |
| Orbit height (px) | 16 | 16 |
| Seconds per loop (s) | 3 | 3 |
| Ripple height (px) | 2 | 2 |
| Refill: a point every (frames) | 26 | 26 |

### W02 Water Whip (approved)

**Control:** Square / X / Left click · tap  
**Effect:** Lash the enemy nearest your aim within 5 tiles; it is left Wet. Press again within 1.5 s to call the water back.  
**Look and behaviour:** Approved (water_whip_reference.html). The demo presses again at 0.5 s (100% of the water comes back).  
**Gameplay work:** Kit: move to Square; apply Wet.  
**Idle look while it is selected:** rope  

| Setting | Mastery 0 | Limit |
|---|---|---|
| Max return speed (px/f) | 4 | 4 |
| Half-trip speed (share) | 0.4 | 0.4 |
| Return delay (frames) | 0 | 0 |
| Orbit brake time (s) | 1.6 | 1.6 |
| Water called back (press at 0.5 s) (share) | 1 | 1 |
| Hitbox: Range (tiles) | 5 | 5 |
| Hitbox: Hit radius at the target (px) * | 8 | 8 |

### W20 Octopus Arms (approved)

**Control:** Square / X / Left click · hold 1 s  
**Effect:** 4 water arms rise round you and wait up to 2 min; each strikes once at the nearest enemy within 3 tiles (push 1 tile, Wet), then fades. Cast again for 4 more (8 at most); at the 8th every arm out gains a second strike.  
**Look and behaviour:** Loop casts twice (4 + 4) to show the 8-arm second strike (arms with a second strike glow at the base). Dummies walk back home after a push.  
**Gameplay work:** Arm entities on the host (see Mechanics: Octopus arms).  
**Idle look while it is selected:** none  

| Setting | Mastery 0 | Limit |
|---|---|---|
| Ground ring joining the arms (px) * | 1.5 | 3.5 |
| Ring round you (px) * | 13 | 16 |
| Arm height (px) * | 12 | 28 |
| Arm thickness at the base (px) * | 2.2 | 4 |
| Sway (px) * | 2.5 | 3 |
| Rise time (frames) * | 24 | 26 |
| Strike time (frames) * | 14 | 12 |
| Wait between strikes (s) * | 0.5 | 0.5 |
| Outward lean (px) * | 6 | 12 |
| Hitbox: Arm reach (tiles) | 3 | 3 |
| Hitbox: Push (tiles) | 1 | 1 |

### W06 Water Pulse (approved)

**Control:** Triangle / Y / Right click · tap  
**Effect:** A wave down a 5-tile line that damages and pushes enemies back 1 tile; leaves the enemies and the tiles Wet.  
**Look and behaviour:** No idle rope. Water runs from the river (or the pouch) to your feet, rises into a curling wave and rolls down the line. A block 2+ levels high stops the wave: the crest bursts into a dome of white water that rains down into a spreading pool (option D). Its crest is highest from 30% to two thirds of the way, then drops; from a third of the way the wave narrows a little and its edges sink, so it looks like it is running out of water. The crest and its back slope keep the full water colour; behind them a thin sheet of water trails out and blends smoothly (an ease, no hard step) from bright water into the wet-tile look, ending as wet ground. The water is spent.  
**Gameplay work:** Apply Wet; wet tiles.  
**Idle look while it is selected:** none  

| Setting | Mastery 0 | Limit |
|---|---|---|
| Width at the end of its travel (look; narrows from a third of the way) (×) * | 0.78 | 0.78 |
| Feed stream drains into the wave over (frames) * | 14 | 14 |
| Splash against a tall block (drops) * | 26 | 30 |
| Wave speed (px/f) * | 2.8 | 4.1 |
| Crest height (px) * | 12 | 20 |
| Back slope length (px) * | 14 | 21 |
| Front face depth (px) * | 4 | 4 |
| Curl lip (px) * | 3 | 6 |
| Middle leads the edges by (px) * | 4 | 7 |
| Wet sheet behind (most) (px) * | 64 | 104 |
| Sheet thickness (px) * | 1.2 | 1.2 |
| Feed water reaches the wave in (frames) * | 14 | 14 |
| Rise time (after the water arrives) (frames) * | 12 | 12 |
| Rises this far ahead (px) * | 8 | 8 |
| Feed stream thickness (px) * | 1.4 | 2.1 |
| Spray (per frame) * | 0.3 | 0.6 |
| Hitbox: Line length (tiles) | 5 | 6.5 |
| Hitbox: Line width (tiles) | 1.2 | 1.2 |
| Hitbox: Push (tiles) | 1 | 1 |

### W11 Water Jet (approved)

**Control:** Triangle / Y / Right click · held  
**Effect:** Held: a high-pressure jet that keeps pushing back the first enemy it hits, up to 4 s; damage every 0.25 s*.  
**Look and behaviour:** The demo holds 2.5 s. The rope unwinds into the jet first (no rope circles while it runs); once the rope is spent, river water (or the pouch) feeds the back of the jet in one unbroken stream. With the pouch the jet starts out in front of the hand; with a river the water comes from the river spot nearest the point a third of the way from you to the mouse (it slides smoothly along the river as you aim); the river stream rises at once and meets the end of the rope at a start point in the middle of that river spot, you and the mouse, which keeps easing after the mouse. When you let go, the river (or pouch) water stops first; the jet keeps firing until the last of it reaches the start point. The tip is a wobbling rounded head (option B). Range 6 tiles, shorter the further the water has to travel from its source to the start point (past 1.5 tiles, 100% less per extra tile at Mastery 0 and 50% at the limit, never below 45% / 50% of full range). The jet follows the mouse: move the pointer (or drag a finger) while it runs.  
**Gameplay work:** Held channel that pushes each tick (Fire Stream + knockback).  
**Idle look while it is selected:** rope  

| Setting | Mastery 0 | Limit |
|---|---|---|
| Water source this close costs no range (tiles) * | 1.5 | 1.5 |
| Range lost per extra tile to the source (share) * | 1 | 0.5 |
| Shortest range (share of full) * | 0.45 | 0.5 |
| Feed bend (how far it rises and curves in) (px) * | 12 | 12 |
| Demo hold (s) * | 2.5 | 2.5 |
| Jet radius (px) * | 1.3 | 2.6 |
| Jet speed (px/f) * | 6 | 7 |
| Turn speed toward the mouse (rad/frame) * | 0.12 | 0.14 |
| Pouch: jet starts this far out (px) * | 16 | 16 |
| River: start point height (px) * | 14 | 14 |
| Start point follows (ease per frame) * | 0.12 | 0.12 |
| River stream rises in (frames) * | 12 | 12 |
| Fall per frame (px/f²) * | 0.03 | 0.03 |
| Feed stream thickness (px) * | 1.7 | 2 |
| Impact spray (per frame) * | 1.5 | 4 |
| Hitbox: Range (tiles) * | 6 | 6 |
| Hitbox: Width (tiles) * | 0.5 | 0.5 |
| Hitbox: Push per tick (0.25 s) (tiles) * | 0.25 | 0.25 |

### W27 Water Dash (approved)

**Control:** Cross / A / Q · tap  
**Effect:** Ride a wave 3 tiles* the way you walk, through enemies; the enemies crossed are left Wet.  
**Look and behaviour:** No rope stance: water runs from the river (or the pouch) to the feet; only when it arrives does the wave rise, starting narrow at the feet and widening out, and the hero sets off at once. A block 2+ levels high stops it: the wave bursts into white water (option D) and the hero stays at its base; a wet sheet stays behind and the water is spent. The hero walks back for the next cast.  
**Gameplay work:** Dash exists (Ice Slide); wet the units crossed.  
**Idle look while it is selected:** none  

| Setting | Mastery 0 | Limit |
|---|---|---|
| Dash time (s) * | 0.35 | 0.27 |
| Feed water reaches your feet in (frames) * | 12 | 12 |
| Wave widens from the feet over (frames) * | 8 | 8 |
| Splash against a tall block (drops) * | 22 | 26 |
| Wave width (px) * | 18 | 20 |
| Wave height (px) * | 11 | 15 |
| Back slope length (px) * | 12 | 13 |
| Curl lip (px) * | 3 | 4 |
| Wet sheet behind (most) (px) * | 30 | 34 |
| Extra ride height (px) * | 0 | 0 |
| Spray (per frame) * | 1.5 | 2 |
| Hitbox: Dash length (tiles) * | 3 | 3 |
| Hitbox: Width for crossing (tiles) * | 0.6 | 0.6 |

### W28 Water Blessing (Moon) (approved)

**Control:** Cross / A / Q · hold 1 s (Moon)  
**Effect:** You and every ally within 4 tiles* gain a water shield for 10 s*, as strong as your rope’s water.  
**Look and behaviour:** Each ally gets the approved shield bubble (water_shield_demo_approved.html), in the Moon look. The demo hits each shield every 2 s; at the end they unwind and come home. Selecting it turns the Moon scheme on.  
**Gameplay work:** Shield on every ally in the circle; water held while they last.  
**Idle look while it is selected:** rope  

| Setting | Mastery 0 | Limit |
|---|---|---|
| Each farther shield heads home this much later (frames) * | 8 | 8 |
| Shield lasts (s) * | 10 | 10 |
| Bubble radius (dummy-size) (px) | 15 | 15 |
| Spin speed (px/f) | 2 | 2 |
| Length stretch (×) | 2 | 2 |
| Width at full stretch | 0.67 | 0.67 |
| Demo: a hit every (s) * | 2 | 2 |
| Hitbox: Circle (tiles) * | 4 | 4 |

### W19 Bloodbending (Blood) (approved)

**Control:** Cross / A / Q · hold 1 s (Blood)  
**Effect:** Seize one enemy within 6 tiles for 3 s: it attacks the nearest other enemy within 4 tiles*, else runs away from you; damage every second. Wet: lasts 1 s longer*.  
**Look and behaviour:** Red threads from your hand to the enemy’s head, hands and feet; it is tinted red and jerks like a puppet. A pulse runs down the threads on each damage tick. Selecting it turns the Blood scheme on.  
**Gameplay work:** Enemy AI taken over: flee or turn on its allies.  
**Idle look while it is selected:** none  

| Setting | Mastery 0 | Limit |
|---|---|---|
| Seized for (s) * | 3 | 3 |
| Threads * | 4 | 4 |
| Thread sag (px) * | 6 | 6 |
| Thread wave (px) * | 1.2 | 1.5 |
| Red tint on the enemy * | 0.45 | 0.55 |
| Twitch (px) * | 1 | 1 |
| Walk speed while seized (px/f) * | 0.5 | 0.5 |
| Hitbox: Range (tiles) * | 6 | 6 |
| Hitbox: Turns on enemies within (tiles) * | 4 | 4 |

Colours: thread #8E1B25, pulse #FF5A64

### W01 Healing Touch (approved)

**Control:** Circle / B / F · tap  
**Effect:** Heal yourself or an ally within 4 tiles with the whole rope; what full health turns away comes back. Two presses: the first picks the ally.  
**Look and behaviour:** Approved (healing_touch_demo.html): orbit arc, travel arc, helix, mist at the top; the rope refills from the waterskin. Loop alternates the ally nearest the aim and yourself.  
**Gameplay work:** -  
**Idle look while it is selected:** rope  

| Setting | Mastery 0 | Limit |
|---|---|---|
| Heal time (frames) | 72 | 72 |
| Loops, self | 2 | 2 |
| Loops, far | 1 | 1 |
| Wrap radius (px) | 10 | 10 |
| Hitbox: Range (tiles) | 4 | 4 |

### W17 Healing Rain (approved)

**Control:** Circle / B / F · hold 1 s  
**Effect:** A 3x3 rain zone that follows you for 10 s, healing allies inside every second; enemies inside are left Wet.  
**Look and behaviour:** No idle rope: the moment you press, water runs straight from the river (or the pouch) to the tangent point on the stance-1 circle and starts a spiral up from there; the tip leads and the body follows exactly. Every point turns at the same rate, but the front of the rope keeps turning for 1.5 turns while the back stops after 0.5, so together they end round a full ring, each point widening out to its own spot in the zone as it climbs. As soon as it starts climbing it breaks into sections that keep splitting (every 8th link, then every 4th, every 2nd, then all) until they are single points drifting apart. Each point slows down early and hard (from 55% of its path) and swells a little as it comes to rest; once stopped it swells a touch more for about 5 frames, then pops: a flat ring of 8 droplets flies out and a cloud puff blooms from the burst at about three quarters of its size, speckled for a moment, then soft, and starts raining at once. Zone: 3 × 3 around your tile at Mastery 0; at the limit, tiles whose centre is within 2 tiles of your character’s centre point, which is 4 × 4, or 5 × 5 when you stand centred on a tile. The demo runs 5 s.  
**Gameplay work:** A zone that follows its caster (as Hurricane does), heal ticks.  
**Idle look while it is selected:** none  

| Setting | Mastery 0 | Limit |
|---|---|---|
| Demo length (s) * | 5 | 5 |
| Cloud height (px) * | 46 | 46 |
| Rope water (whip rope = 24) (points) * | 24 | 24 |
| Spiral turns, front of the rope * | 1.5 | 1.5 |
| Spiral turns, back of the rope * | 0.5 | 0.5 |
| Inner end of the ring (share of the cloud spread) * | 0.35 | 0.35 |
| Starts slowing at (share of the path) * | 0.55 | 0.55 |
| Slow-to-stop stretch (share of the path) * | 1.1 | 1.1 |
| Starts swelling at (share of the slowdown) * | 0.75 | 0.75 |
| Swell once stopped, before the pop (frames) * | 5 | 5 |
| Rope travel time (gather to cloud) (s) * | 2.4 | 2.4 |
| Starts breaking up at (share of the climb) * | 0 | 0 |
| Single water point size (×) * | 1.4 | 1.4 |
| Speckled puff-to-cloud change over (frames) * | 14 | 14 |
| Cloud spread (share of the zone) * | 1 | 1 |
| Cloud opacity * | 0.45 | 0.5 |
| Rain (drops per frame) * | 2.5 | 3.5 |
| Fall speed (px/f) * | 3.5 | 3.5 |
| Streak length (px) * | 3 | 3 |
| Hitbox: Zone width (centred on you) (tiles) | 3 | 4 |

### W23 Tidal Resurgence (Moon ult) (approved)

**Control:** Ultimate (hold R1) · Moon  
**Effect:** Revive every fallen ally within 12 tiles* at 30% health.  
**Look and behaviour:** The front ally starts fallen. No idle rope: water from the river (or the pouch) gathers at your feet, and a wave rises and rolls to each fallen ally in range exactly like Water Pulse (a block 2+ levels high in the way stops it: the crest bursts into white water and that ally is not revived) (the feed drains into it once it moves; its crest is highest from 30% to two thirds of the way, then drops; from a third of the way it narrows and its edges sink; spray at the crest, tiles turn wet behind it, a thin wet sheet trails out), then crashes into them: a burst of white water and spray is thrown back up the wave. The spray is caught into spiral bands that grow from the middle up and down and close into a swirling vortex round the ally, in the wave’s own colours (see-through at the front). The low sheet the wave left behind fades within a few frames, and the water settles into a flat swirling pool under the vortex, with ripples running out and foam lines turning with it. The vortex forms over 0.5 s and holds for the column time; then its bands spin faster, widen and fly off outward as a ring of drops, the ally gets up halfway through, and the pool drains into the base, leaving the tiles round the ally wet. Selecting it turns the Moon scheme on. (Water ball radius, Wave flows round them in and Ball swirl speed belong to the older ball and are not used.)  
**Gameplay work:** Range 4 → about 12 tiles.  
**Idle look while it is selected:** none  

| Setting | Mastery 0 | Limit |
|---|---|---|
| Wave flows round them in (frames) * | 18 | 18 |
| Wave speed (px/f) * | 2.8 | 4.1 |
| Crest height (px) * | 12 | 20 |
| Wave width (px) * | 27 | 27 |
| Width at the end of its run (narrows from a third of the way) (×) * | 0.78 | 0.78 |
| Back slope length (px) * | 14 | 21 |
| Front face depth (px) * | 4 | 4 |
| Curl lip (px) * | 3 | 6 |
| Middle leads the edges by (px) * | 4 | 7 |
| Wet sheet behind (most) (px) * | 64 | 104 |
| Sheet thickness (px) * | 1.2 | 1.2 |
| Feed water reaches your feet in (frames) * | 14 | 14 |
| Rise time (after the water arrives) (frames) * | 12 | 12 |
| Rises this far ahead (px) * | 8 | 8 |
| Feed stream drains into the waves over (frames) * | 14 | 14 |
| Feed stream thickness (px) * | 1.4 | 2.1 |
| Spray (per frame) * | 0.3 | 0.6 |
| Water ball radius (px) * | 10 | 10 |
| Ball swirl speed * | 0.07 | 0.07 |
| Revive column height (px) * | 40 | 46 |
| Column time (s) * | 0.8 | 0.8 |
| Glow * | 0.5 | 0.6 |
| Hitbox: Circle (tiles) * | 12 | 12 |

### W29 Life Extraction (Blood ult) (approved)

**Control:** Ultimate (hold R1) · Blood  
**Effect:** A circle of 4 tiles* round you: drains a large share of enemies’ health over 3 s*, the ground loses its colour, and your Water Pouch fills up. Wet enemies are drained 25% more*.  
**Look and behaviour:** Red streams flow from every enemy in the circle to your hip; the ground in the circle drains of colour. The bar over your head is a demo marker for the pouch. Selecting it turns the Blood scheme on.  
**Gameplay work:** Drain over time in an area (no heal for now), pouch refill, ground tint.  
**Idle look while it is selected:** none  

| Setting | Mastery 0 | Limit |
|---|---|---|
| Drain time (s) * | 3 | 3 |
| Ground colour lost * | 0.85 | 0.9 |
| Ground darkened * | 0.15 | 0.2 |
| Stream radius (px) * | 0.55 | 0.7 |
| Flow speed (px/f) * | 2 | 2.4 |
| Stream bow * | 0.25 | 0.25 |
| Hitbox: Circle (tiles) * | 4 | 5 |


## Ice stance (hoop)

### Ice stance (the hoop) (approved)

**Control:** Stance button, tap  
**Effect:** Switch to the ice hoop (needs 27 water in all).  
**Look and behaviour:** Approved hoop (water_stance2_demo_approved.html). Cast forms it from the rope.  
**Gameplay work:** -  
**Idle look while it is selected:** hoop  

| Setting | Mastery 0 | Limit |
|---|---|---|
| Hoop radius (px) | 22 | 22 |
| Hoop height (px) | 20 | 20 |
| Seconds per lap (s) | 4 | 4 |
| Thickness (×) | 1.5 | 1.5 |
| Breathing (px) | 2 | 2 |

### W30 Ice Punch (approved)

**Control:** Square / X / Left click · tap  
**Effect:** Ice knuckles: a quick punch at the enemies just in front; frozen enemies take the frozen bonus.  
**Look and behaviour:** Water runs from the nearest wet tile between you and the target (or the pouch) to the fist and freezes into knuckles (no hoop), the punch snaps out, ice chips and a frost puff burst in the cone. A frozen enemy in the cone shatters.  
**Gameplay work:** Melee cone (as Fire Punch); a single punch.  
**Idle look while it is selected:** none  

| Setting | Mastery 0 | Limit |
|---|---|---|
| Knuckles form (frames) * | 8 | 6 |
| Punch time (frames) * | 6 | 6 |
| Knuckles form this far out from you (px) * | 10 | 10 |
| Fist reach (px) * | 40 | 25 |
| Ice chips * | 8 | 16 |
| Frost puff * | 0.6 | 1.5 |
| Knuckle size (px) * | 4 | 8 |
| Hitbox: Cone length (tiles) | 1.4 | 1.4 |
| Hitbox: Cone angle (°) * | 90 | 90 |

Sprite slots (the code-drawn version is the one in use): knuckles

### W31 Freeze (approved)

**Control:** Square / X / Left click · hold 1 s  
**Effect:** Freeze a Wet enemy within 5 tiles* for 2 s: it can’t move or act, and the next hit shatters the ice. It is no longer Wet. A dry enemy is only slowed*.  
**Look and behaviour:** While you hold, a very thin strand of water runs from the nearest wet tile between you and the enemy (or the pouch) and wets the enemy when it touches; then the ice block grows on the enemy with no link back to you. Untick the demo option to see the dry slow.  
**Gameplay work:** Frozen state (see Mechanics: Freeze).  
**Idle look while it is selected:** none  

| Setting | Mastery 0 | Limit |
|---|---|---|
| Thin water reaches the enemy in (frames) * | 18 | 18 |
| Thin water radius (px) * | 0.5 | 0.9 |
| Stream reach time (frames) * | 12 | 10 |
| Stream radius (px) * | 1.1 | 1.1 |
| Slowed tint (dry) * | 0.3 | 0.5 |
| Frost at the feet (dry) (px) * | 6 | 12 |
| Hitbox: Range (tiles) * | 5 | 5 |

Sprite slots (the code-drawn version is the one in use): block, shatter

### W04 Frost Shard (approved)

**Control:** Triangle / Y / Right click · tap  
**Effect:** Range 6; 4 points of the hoop freeze into a shard that damages and slows the target for 2 s.  
**Look and behaviour:** No hoop: a short run of water gathers from the nearest wet tile between you and the target (or from the pouch) in front of the hand, then flies, pulls together and freezes in flight (approved shard motion) and shatters on the hit. Plan: 4 points.  
**Gameplay work:** -  
**Idle look while it is selected:** none  

| Setting | Mastery 0 | Limit |
|---|---|---|
| Water gathers in (frames) * | 12 | 12 |
| Wind-up (frames) | 9 | 9 |
| Piece size (points) | 4 | 4 |
| Freeze time (frames) | 9 | 9 |
| Shard speed (px/f) | 5 | 5 |
| Shard length (px) | 9 | 9 |
| Hitbox: Range (tiles) | 6.5 | 6.5 |
| Hitbox: Hit radius (px) | 7 | 7 |

### W32 Frost Breath (approved)

**Control:** Triangle / Y / Right click · held  
**Effect:** Held, up to 3 s*: a 4-tile* cone of frost; light damage, slows, and freezes Wet enemies it keeps in the cone for 1 s*.  
**Look and behaviour:** Cold mist pours from the mouth through the cone and frost creeps over the ground; slowed enemies go pale, wet ones ice over across their 1 s in the cone, then freeze. When the breath ends, the frosted ground melts into wet tiles. The demo holds 2.5 s and wets Dummy 1.  
**Gameplay work:** Held cone channel exists; slow; freeze check.  
**Idle look while it is selected:** none  

| Setting | Mastery 0 | Limit |
|---|---|---|
| Demo hold (s) * | 2.5 | 2.5 |
| Mist (puffs per frame) * | 2.4 | 5.5 |
| Mist speed (px/f) * | 1.7 | 2.6 |
| Mist life (frames) * | 34 | 56 |
| Ground frost build-up (per s) * | 1 | 2.2 |
| Ground frost melts over (s) * | 1.5 | 1.5 |
| Hitbox: Cone length (tiles) * | 4 | 4 |
| Hitbox: Cone angle (°) | 60 | 60 |
| Hitbox: Wet enemies freeze after (s) * | 1 | 1 |

### W25 Ice Slide (approved)

**Control:** Cross / A / Q · tap  
**Effect:** Slide on ice up to 4 tiles the way you walk; Wet enemies you slide through are frozen.  
**Look and behaviour:** Ice forms under the feet as a strip that stays a moment; chips spray behind. The demo wets the dummies in the path first.  
**Gameplay work:** Freeze the Wet units crossed.  
**Idle look while it is selected:** none  

| Setting | Mastery 0 | Limit |
|---|---|---|
| Slide time (s) * | 0.4 | 0.4 |
| Strip width (px) * | 5 | 6 |
| Strip lasts (s) * | 2 | 2 |
| Chips (per frame) * | 1 | 1.5 |
| Hitbox: Slide length (tiles) | 4 | 4 |
| Hitbox: Width for crossing (tiles) * | 0.6 | 0.6 |

### W26 Frost Ring (approved)

**Control:** Circle / B / F · tap  
**Effect:** Frost bursts round you, damaging and slowing enemies within 2 tiles for 2 s; freezes Wet ones*.  
**Look and behaviour:** The hoop blows out to 2 tiles and drops to the ground, crystallises into a ring of ice spikes over a disc of frost, then breaks into chips; the water is spent. The hoop gathers as thin as the stance rope and thins further as it spreads into the ring (settings).  
**Gameplay work:** Freeze check.  
**Idle look while it is selected:** none  

| Setting | Mastery 0 | Limit |
|---|---|---|
| Hoop blows out over (frames) * | 8 | 8 |
| Spikes in the ring * | 24 | 40 |
| Spike height (px) * | 6 | 12 |
| Frost disc * | 0.5 | 0.6 |
| Ring stands for (s) * | 0.5 | 0.5 |
| Hoop thickness (like the stance rope) (×) * | 0.55 | 0.8 |
| Thickness when it reaches the ring (×) * | 0.28 | 0.4 |
| Hitbox: Circle (tiles) | 2 | 2 |

### W09 Frost Spikes (approved)

**Control:** Circle / B / F · hold 0.5 s  
**Effect:** Spikes erupt in a 3x3 area: damage and slow 3 s, freezing Wet enemies*.  
**Look and behaviour:** A gob of water from the nearest wet tile between you and the area (or from the pouch) arcs to the middle; spikes burst out of the 9 tiles and crumble after a second. No pillar.  
**Gameplay work:** Raised ice tile (Raise Pillar’s terrain, ice look).  
**Idle look while it is selected:** none  

| Setting | Mastery 0 | Limit |
|---|---|---|
| Spike thickness (×) * | 1 | 1.5 |
| Frozen ground * | 0.5 | 0.65 |
| Water arcs over (frames) * | 14 | 14 |
| Spikes per tile * | 3 | 6 |
| Spike height (px) * | 12 | 22 |
| Spikes stand for (s) * | 1 | 1.6 |
| Hitbox: Area (tiles) | 3 | 3 |
| Hitbox: Range (tiles) | 6 | 6 |

Sprite slots (the code-drawn version is the one in use): spikes

### W13 Ice Prison (ult) (approved)

**Control:** Ultimate (hold R1)  
**Effect:** Freeze every enemy within 3 tiles for 3 s, Wet or not; the next hit on each shatters its ice for the set shatter damage.  
**Look and behaviour:** The hoop flares up and out to 3 tiles, slams down as a frost ring, and every enemy inside is locked in ice (the Frozen look).  
**Gameplay work:** Use the shared Frozen state.  
**Idle look while it is selected:** none  

| Setting | Mastery 0 | Limit |
|---|---|---|
| Hoop thickness (×) * | 0.4 | 0.9 |
| Hoop flares over (frames) * | 10 | 10 |
| Frost disc * | 0.55 | 0.6 |
| Frost ring thickness (px) * | 4 | 5 |
| Hitbox: Circle (tiles) | 3 | 3 |
| Hitbox: Frozen for (s) | 3 | 3 |

Sprite slots (the code-drawn version is the one in use): block, shatter


## Shared

### Stance switch (rope ↔ hoop) (approved)

**Control:** Stance button  
**Effect:** The rope rises to the chest and closes into the hoop, or opens and sinks back to the waist.  
**Look and behaviour:** Approved entry and exit. Pose swaps to Embrace the Moon at 50%. Leaving the hoop sheds the extra water as drops.  
**Gameplay work:** -  

| Setting | Mastery 0 | Limit |
|---|---|---|
| Entry / exit time (frames) | 48 | 48 |
| Follow spring | 0.12 | 0.12 |
| Hoop: a point joins every (frames) | 4 | 4 |
| Leaving: a point sheds every (frames) | 4 | 4 |

### Moon / Blood looks on the rope and hoop (not approved yet)

**Control:** Passive (R3 / G)  
**Effect:** Moon: a pale glow on the rope. Blood: the rope tinted red. Same in both stances.  
**Look and behaviour:** Cast cycles None → Moon → Blood. Every water effect made from the rope takes the tint too.  
**Gameplay work:** Passive picks the scheme (see Mechanics).  

| Setting | Mastery 0 | Limit |
|---|---|---|
| Moon: glow opacity * | 0.35 | 0.5 |
| Moon: glow width (px) * | 2 | 2.8 |
| Moon: motes (per s) * | 3 | 6 |
| Moon: highlight lift * | 0.35 | 0.5 |
| Blood: tint amount * | 0.3 | 0.38 |
| Blood: pulse * | 0.08 | 0.12 |

Colours: moonC #E3F0FB, bOut #3E0A12, bBody #A3242F, bHi #E27A7E, bDrop #C2444E

### W33 Ice Skating (approved)

**Control:** Flight (L3 / LS / Shift) · toggle  
**Effect:** Glide on the ground about 20%* faster than walking; water under you freezes so you can skate across rivers, but not over obstacles.  
**Look and behaviour:** Cast toggles it. On, steer with WASD (or the arrow keys); the hero glides and keeps some speed when you let go: blade marks behind, and the river freezes into a strip under the feet and melts behind.  
**Gameplay work:** Toggle buff + crossing water, not obstacles (hover exists for Air Scooter).  
**Idle look while it is selected:** none  

| Setting | Mastery 0 | Limit |
|---|---|---|
| Skate speed (px/f) * | 1.1 | 1.2 |
| Push (share of top speed per frame) * | 0.08 | 0.08 |
| Glide (speed kept per frame) * | 0.985 | 0.985 |
| Blade marks last (s) * | 1.5 | 1.5 |
| Frozen strip radius (px) * | 9 | 10 |
| Frozen strip lasts (s) * | 2 | 2 |
| Sway (px) * | 1 | 1 |
| Hitbox: Speed vs walking (×) * | 1.2 | 1.2 |


## States

### Water sources (river, then stance, then pouch) (not approved yet)

**Effect:** An ability takes water from a nearby river first, then from the stance water, then from the pouch. Abilities with no idle rope gather what they need when cast.  
**Look and behaviour:** Cast drops the water and gathers a hoop from the current source. Drag the hero away from the river (more than the reach) to see the pouch used instead.  
**Gameplay work:** Find the nearest river tile within reach; otherwise use the pouch. Gathering is the stance refill run fast from that point.  

| Setting | Mastery 0 | Limit |
|---|---|---|
| River reach (tiles) * | 4 | 4 |
| Gather speed (points per frame) * | 2 | 2 |

### Wet (on a unit) (not approved yet)

**Effect:** Water abilities that hit an enemy leave it Wet (6 s). Freezing removes it. Allies are never Wet.  
**Look and behaviour:** Cast wets the enemy nearest the aim (a splash).  
**Gameplay work:** A wet debuff with an end time; wets flags on abilities.  

| Setting | Mastery 0 | Limit |
|---|---|---|
| Lasts (s) * | 6 | 6 |
| Darkening * | 0.32 | 0.32 |
| Glints * | 1 | 1 |
| A drip every (s) * | 0.35 | 0.35 |
| Splash drops * | 10 | 10 |
| Hitbox: Unit hit radius (px) * | 7 | 7 |

### Wet tiles (not approved yet)

**Effect:** Water Pulse, Water Jet, Water Dash and Healing Rain wet the tiles they cover (6 s). An enemy on a wet tile becomes Wet.  
**Look and behaviour:** Cast wets 3 tiles in a line the way you face.  
**Gameplay work:** Wet tiles on the host with an end time (WET tile mode exists).  

| Setting | Mastery 0 | Limit |
|---|---|---|
| Lasts (s) * | 12 | 12 |
| Darkening * | 0.3 | 0.3 |
| Shimmer * | 0.35 | 0.35 |
| Dries out over the last (s) * | 1.5 | 1.5 |
| Ragged edge (px) * | 2 | 2 |
| Water curve size (share of a tile) * | 0.3 | 0.3 |
| Hitbox: Line length (tiles) * | 3 | 3 |

### Frozen (ice block and its shatter) (approved)

**Effect:** Frozen 2 s: can’t move or act. The next hit shatters the ice for the set shatter damage. Freezing removes Wet. No new freeze for 4 s*.  
**Look and behaviour:** Cast freezes the enemy nearest the aim; cast again while frozen to shatter it (Loop shatters it at 1.2 s). Left alone it thaws.  
**Gameplay work:** A frozen debuff (stun; the next hit shatters it); immunity timer.  

| Setting | Mastery 0 | Limit |
|---|---|---|
| Frozen for (s) | 2 | 2 |
| Ice grows over (s) * | 0.25 | 0.25 |
| Block half-width (px) * | 10 | 14 |
| Block top above the head (px) * | 4 | 7 |
| Jagged top (px) * | 2 | 3 |
| Front faces opacity * | 0.55 | 0.55 |
| Top face opacity * | 0.8 | 0.8 |
| Unit tint inside * | 0.3 | 0.3 |
| Shatter chunks * | 16 | 24 |
| Chunk speed (px/f) * | 1.2 | 1.2 |
| Shatter flash (frames) * | 6 | 6 |
| Thaw over (s) * | 0.4 | 0.4 |
| Hitbox: Unit hit radius (px) * | 7 | 7 |

Sprite slots (the code-drawn version is the one in use): block, shatter

### Frozen tiles (not approved yet)

**Effect:** An ice ability hitting wet tiles turns them into frozen tiles, which slow enemies on them (×1.5*) for the time the wet tile had left.  
**Look and behaviour:** Cast wets a 3 × 3 at the aim if nothing is wet, then an ice hit at the aim freezes the wet tiles, spreading from the hit.  
**Gameplay work:** Frozen tiles on the host with an end time; slow.  

| Setting | Mastery 0 | Limit |
|---|---|---|
| Frost spreads at (px/f) * | 3 | 3 |
| Frost cover * | 0.6 | 0.6 |
| Cracks * | 1 | 1 |
| Sparkles (per s) * | 6 | 6 |
| Melts over the last (s) * | 1.5 | 1.5 |
| Hitbox: Wet zone used by the demo (tiles) * | 3 | 3 |


