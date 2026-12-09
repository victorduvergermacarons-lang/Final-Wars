# Playthrough checklist: the Act I rework (levels 10–20)

For the whole party, no programming needed. Act I now runs from level 10 to 20 and
starts with an opening for Multiplayer characters. Tick each box and write down
anything that reads wrong, feels unfair, or breaks. Quests are listed in
`docs/quests.md`; every line of dialogue is in `content/dialogue/act1.json`; art
still to come is in `docs/missing-art.md`.

Expect about 2–3 hours and level 20 at the end.

## 1. Making a character

- [ ] Main menu → Create: after choosing an element, choose **Solo (level 1)** or
      **Multiplayer (level 10)**.
- [ ] A Multiplayer character starts at **level 10**, with clearly higher stats than a
      level-1 one, its element's starting gear, and no extra items or AP.
- [ ] The character list shows "(Multiplayer, level 10)" beside it.
- [ ] **Known gap:** a Solo character starts at level 1 and Act I now begins at level 10.
      Solo play from level 1 isn't balanced yet (an "Act Zero" for levels 1–10 is planned).

## 2. The opening (Multiplayer characters only)

- [ ] Entering the game with a new Multiplayer character shows its **backstory**:
      four panels for its element (Bedrun for Earth, Tidereach for Water, Ashkara for
      Fire, Vael for Air), each with a line of text, on a background in the element's
      colours. The pictures are placeholders.
- [ ] Next moves on; Skip jumps to the journey; with no press a panel moves on by itself
      after 8 s.
- [ ] **The journey:** five short scenes, about 18 s in all: walking by day, a campfire,
      walking at dusk, a campfire under stars, a wagon ride. Your own hero walks or sits.
- [ ] **Ready:** at the end the screen dims over Millbrook and lists the party with
      "ready" or "watching" beside each name. Your keys and mouse do nothing meanwhile.
- [ ] A guest sees "Waiting for the host to start".
- [ ] The **host** has **Start the fight**. A host whose own character has no opening (a
      Solo or older character) sees a small panel at the bottom with the markers and the
      button.
- [ ] Start the fight: everyone still in the opening (ready or not) appears together in
      Millbrook's fields across the river, at full health, with three level-10 wolves
      coming at them.
- [ ] Log out and back in: the opening doesn't play again.

## 3. Heartland: Millbrook and the Crossing

- [ ] **Millbrook:** eight thatched cottages (two designs, alternated and mirrored), the
      healer's slate hut by the graveyard, the well on the cobbled green with Hilda's fruit
      stall, crates, a signpost at the south gate, apple trees in the orchard and birches
      along the hedges. The river runs **blue**.
- [ ] **The Crossing:** the Floor Guild Hall (grey stone, blue banners) on its plinth, the
      Crossed Keys Inn with a cobbled yard behind and crates, two plain cottages south of
      the inn, three market stalls by the well, the graveyard shrine under an oak and
      birches, signposts on the three roads, thorn trees on the rocky hill, the Guild Board's
      notice board. The stream runs blue.
- [ ] Walk round every building: you can't walk into one, you can walk right up to its
      walls, and **standing in front of a wall you are drawn in front of it; behind a
      building, it hides you**. Check a corner of the Guild Hall and the inn.
- [ ] Buildings and trees block line of sight (a Fire Dart stops on them).
- [ ] Every person can still be talked to (Dorne, Harrow, Caedan, Maren, Bram, Sabra,
      Tamsin, Odo, Wenna, Hilda, Rowan, Ilyth, Ottilie).

## 4. The north borders (edge strips)

- [ ] Millbrook, the Crossing, Greenfields and the Wilds: the two far borders (top-left and
      top-right of the screen) are cliffs, hedges, ivy walls or tree lines 2–6 levels high,
      in pieces four tiles long. Neighbouring pieces meet within a level of each other.
- [ ] Where a road leaves through a north border (Millbrook to the Wilds, the Crossing to
      Millbrook and to the Windsteppe) the wall steps down beside the road; the road still
      leads to the next map.
- [ ] Where a river leaves (Millbrook, the Crossing) a waterfall piece stands over it.
- [ ] Little stones and ferns finish the ends of a run.
- [ ] The Road to Deepcut and Deepcut have red placeholder cliffs along their north borders.
- [ ] You can't walk onto a border piece; nothing walks through them.

## 5. Act I quests (levels 10–20)

- [ ] **1-01 Arrival** (Maren Voss, Millbrook fields): wolves and boars, level 10.
- [ ] **1-02 Applicants Wanted** (the Crossing): Dorne and Harrow.
- [ ] **1-03 Wells for the Windsteppe**: the escort and the iron wolves (level 12–13).
- [ ] **1-04 Grain for Deepcut**: the wagon down the widened Road to Deepcut (two fords,
      scrub flats, mesas; wolves 13, brutes 14, burrowing wyrms 14).
- [ ] **1-05 Beasts on the Farms** (no more fever): wolves and boars on Millbrook's farms
      (level 14), then follow the tracks at the two marked spots.
- [ ] **1-06 Recognition**: Caedan, "widely regarded as the greatest bending prodigy in a
      hundred years, having mastered all four elements".
- [ ] **1-07 The Silent Shaft**: find **Steward Brann alive** in the deep seams, then bring
      down the **Earth Golem**; Caedan recruits the party into the Ember Hand.
- [ ] Side quests: The White Death (12), Shift Bell (13: three Burrowing Wyrms), The Beast
      of Greenfields (14: Old Grizzlehide, now a level-15 bear), Pins on the Map (15).
- [ ] Doing every main quest (and the side quests you meet) ends Act I at **level 20**.

## 6. Burrowing wyrms (Road to Deepcut, Deepcut)

- [ ] A wyrm bites up close and spits gravel (a lob) from range.
- [ ] Every so often it dives: it sinks, a **mound of dirt in the ground's own colour**
      travels under the ground toward a hero, leaving a fading trail.
- [ ] A red circle marks where it will come up; stand there and you are hit and stunned 1 s.
      Step out and it misses. The tile it comes up on rises a level for a while.
- [ ] While underground it can't be targeted or hit.

## 7. The Silent Shaft

- [ ] No Human Husks, Foreman or Grey Heart any more. **Hollowed Wyrms** (grey) in the
      upper tunnels and the deep seams, on every height.
- [ ] **The Brood Hollow** (south, through the Golem's chamber): the Hollow Brood-Mother
      (elite) keeps calling wyrmlings; kill her and her brood dies with her.
- [ ] **The Grey Galleries** beyond it: two more Hollowed Wyrms.
- [ ] **Steward Brann** waits in the deep seams by the old office.
- [ ] **The Earth Golem:** it lies as rubble until you come close, then rises ("It
      wakes!").
  - [ ] Its fist is a wide swing with a clear wind-up: step out of it.
  - [ ] It hurls boulders (marked circles) at the hero it is fighting when they stand 3 or more tiles away.
  - [ ] Every 20 s **Patience**: it goes still, takes far less damage and throws back
        some of each melee hit. Stop hitting it in melee, use the time.
  - [ ] Crowd it with two or more heroes and it **stomps** (stun).
  - [ ] Stand far away and an **earth wall** rises between you and it.
  - [ ] Below 60% the floor splits: wyrmlings climb out of the cracks.
  - [ ] Below 25% **Hollow Fury**: it hits harder and faster.
  - [ ] When it falls, adds vanish and Caedan comes down to the chamber door.
- [ ] A party wipe stands everyone up at the entrance and the Golem goes back to the start
      of its phase.

## 8. Creatures

- [ ] **Old Grizzlehide** is drawn as a bear (walks, runs, attacks), level 15.
- [ ] The **Salamander Hound** dies with its new death animation (falls and fades).

## Playtest fixes (8 Dec 2026)

- [ ] Fight a Burrowing Wyrm. Above ground it only bites; it never walks. To come after you it sinks, a dirt mound moves under the ground, and it comes up next to you.
- [ ] Pull a wyrm far away until it gives up. It goes back home underground, not on foot.
- [ ] Old Grizzlehide has a dark outline. When it charges it plays a maul, and its feet don't slide when it walks or runs.
- [ ] The Earth Golem and the wyrms have a dark outline.
- [ ] On the Windsteppe, the tents at Tsaga's Camp and the south camp are white felt gers. You can't walk or see through them.
- [ ] On the Road to Deepcut, the Guild Grain Wagon is a covered wagon with a horse. During 1-04 it faces the way it drives.
- [ ] Breezecloth Wraps, every Earth ability (Metal Shards to Unbreakable Defense) and their scrolls show icons in the bag, the trees and the action bar.
