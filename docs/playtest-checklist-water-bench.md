# Playtest checklist: the Water bench port

What changed: every Water and Ice kit ability now looks like the approved Water bench, and
the new Water and Ice moves work in play. Water leaves enemies **Wet** and the ground wet; ice
**freezes** Wet enemies, and the next hit **shatters** them.

How to start: play a Water character (or the Water Tester), go to Greenfields by the river
(the water is free within 4 tiles of a river), and spawn a few enemies with the debug console
(`spawn wolf 3 3`). R / R1 switches between the **Water** stance (the rope) and the **Ice**
stance (the hoop). Hold a button for its hold ability; hold R / R1 for the ultimate.

Tick each box when it works. Write down anything that looks wrong, with what you pressed.

## 1. Wet and Frozen
- [ ] Water Pulse (Water, Triangle): a wave rises ahead of you and rolls along the line.
  Enemies it reaches turn a deeper blue (Wet) and drip.
- [ ] The ground behind the wave turns dark and glossy (wet) and dries after about 12 s.
- [ ] Walk an enemy onto wet ground: it becomes Wet too.
- [ ] Your own heroes never turn Wet.
- [ ] Switch to Ice and Freeze (Ice, hold Square) a Wet enemy: a block of ice grows round it
  and it stops moving and attacking for about 2 s.
- [ ] Hit a frozen enemy: the ice shatters into chunks, with one big hit.
- [ ] Leave a frozen enemy alone: the ice thaws, the enemy is Wet again and the ground under
  it is wet.
- [ ] Right after a thaw, the same enemy can't be frozen again for a few seconds.
- [ ] Hit a Wet enemy with Fire: it stops being Wet and doesn't burn.
- [ ] Ice on wet ground turns it to frozen ground; walking on it is slower; it melts back to
  wet ground.

## 2. Water stance (the rope)
- [ ] **Water Whip** (Square tap) still works as before.
- [ ] **Octopus Arms** (Square hold): arms of water rise round you and strike nearby
  enemies, then fade. Casting it again adds arms; with 8 out they glow and strike twice.
- [ ] **Water Pulse** (Triangle tap): see section 1. A 2-high block or a wall in the way stops
  the wave in a burst of foam; nothing behind the block gets hit.
- [ ] **Water Jet** (Triangle held): a jet of water from you toward the enemy while held,
  pushing it back a little and wetting it; it follows your aim and stops when you let go.
- [ ] **Water Dash** (Cross tap): water pours under you, a wave carries you about 3 tiles,
  through enemies; the ground behind is wet. A wall stops it.
- [ ] **Water Blessing** (Cross hold, Moon): a bubble of water wraps each nearby ally and
  shields them; it unwinds when the shield ends.
- [ ] **Bloodbending** (Cross hold, Blood): red threads from your hands to the enemy; it is
  held and walked into its friends; an elite or boss is only slowed.
- [ ] **Healing Touch** (Circle tap) still works as before.
- [ ] **Healing Rain** (Circle hold): water spirals up into a cloud over you that rains for
  10 s, following you; allies inside get healed (green pluses), enemies inside get Wet.
- [ ] **Tidal Resurgence** (ultimate, Moon): with fallen allies nearby, a wave rolls to each
  one, wraps it in a whirl of water and brings it back up at about a third of its health. An
  ally behind a tall block isn't reached.
- [ ] **Life Extraction** (ultimate, Blood): the ground round you goes grey and dark; dark
  streams flow from each enemy within about 5 tiles to you for 3 s; they lose a large share of
  their health (more if Wet); your Water Pouch fills.

## 3. Ice stance (the hoop)
- [ ] **Ice Punch** (Square tap): a punch of ice in front of you; chips fly; enemies hit are
  slowed for a moment.
- [ ] **Freeze** (Square hold): see section 1. A dry enemy gets wet by a thin run of water
  first, then freezes.
- [ ] **Frost Shard** (Triangle tap) still works as before.
- [ ] **Frost Breath** (Triangle held): a cone of frost while held; Wet enemies kept in it
  freeze; the ground in the cone frosts over.
- [ ] **Ice Slide** (Cross): you slide about 4 tiles on a trail of ice, through enemies.
- [ ] **Frost Ring** (Circle tap): the hoop spreads to the ground and a ring of ice spikes
  rises round you; enemies inside are hit and slowed.
- [ ] **Frost Spikes** (Circle hold): spikes burst from the ground where you aim.
- [ ] **Ice Prison** (ultimate): the hoop flares out; every enemy within 3 tiles freezes for
  3 s, Wet or not; a ring of frost runs over the ground.

## 4. Moon and Blood, skating
- [ ] Out of combat, pick Moon or Blood under the wheel (R3 / G steps them). In combat the
  choice can't change.
- [ ] Moon: your water shows lighter highlights; heals and shields are stronger; freezes
  last a little longer.
- [ ] Blood: your water turns dark red; damage is stronger; Cross hold and the ultimate
  become Bloodbending and Life Extraction.
- [ ] **Ice Skating** (L3 / Shift): you glide faster; blade marks follow you; you can skate
  over the river, which freezes under you; it costs a little water a second; press again to
  stop. Out of water it stops by itself.

## 5. Mastery and co-op
- [ ] With `mastery Water 1000` (debug console), the waves, arms, rain and ice are bigger
  and stronger-looking than at 0.
- [ ] With a friend connected, they see your water exactly as you do (same waves, same
  frozen enemies, same wet ground), and a friend who joins late sees the wet ground already
  there.

## 6. Performance
- [ ] Four players casting water at once: the game stays smooth. Note the frame rate if it
  drops.

## Known differences from the bench
- Tidal Resurgence's whirl round the ally is simpler than the bench's water bubble.
- Life Extraction greys the ground by blending over it (the bench recolours each pixel).
- Ultimates and holds go off as the button's hold ends, so they start later than in the
  bench, which plays its hold and casts at once.

## Playtest fixes (8 Dec 2026)

- [ ] Alone, Circle heals you at once. With an ally near, a bubble says "Choose an ally, press again"; it gives up after 5 s. A heal that can't go says why.
- [ ] Square in another stance: "Building whip…" floats over you while the water comes in.
- [ ] A call-back in the yellow zone brings all the water back, and the whip can be thrown again at once.
- [ ] In Ice, press Cross, then quickly switch to Water: no Octopus Arms.
- [ ] By a river, switch stances a few times: the Water Pouch doesn't fill.
- [ ] Walk into the next zone in Water stance: the rope is still there, whole, and the pouch is unchanged.
- [ ] Spend rope water: the tail drips off point by point, one drop each.
