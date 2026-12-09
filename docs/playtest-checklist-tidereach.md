# Playthrough checklist: Act II, Tidereach (levels 20–36)

For the whole party, no programming needed. Act II, "The River Wars", follows Act I:
the Ember Hand escorts the Floor Guild's Sunstone fleet into Tidereach. Tick each box
and write down anything that reads wrong, feels unfair, or breaks. Quests are listed in
`docs/quests.md`; every line of Act II is in `content/dialogue/act2.json`; art still to
come is in `docs/missing-art.md` (the "Tidereach" rows). Screenshots: `docs/tidereach/`.

Expect about 2–3 hours and level 36 at the end. Start from a party that finished Act I
(level 20), or use the debug console: `level 20`, then `goto blackwater_run`.

## 1. Getting there

- [ ] Prince Caedan, at the Floor Guild hall in the Crossing, offers **2-01 Down the
      River** once Act I is done.
- [ ] Walking off **Deepcut's south edge** (the lower canyon) leads into **Black-water
      Run**: the grey river comes down out of the canyon and turns black in the swamp.
- [ ] The map's north borders have cliff and canopy strips (Heartland pieces standing
      in until Tidereach strips are drawn).

## 2. 2-01 Down the River

- [ ] The **Guild Fleet** (a steamboat sprite) waits at the top of the run with Pilot
      Jory. Talking to it sets it sailing down the river's middle lane.
- [ ] It waits while nobody on the quest is within 6 tiles, and goes on when you catch up.
- [ ] Swamp Alligators and Mire Slimes along the banks: alligators snap and sweep their
      tails (a ring shows); slimes lash a line of mud (it slows), spit bog puddles, and
      **split into two slimelets** when they die.
- [ ] If the fleet sinks, the quest fails and Caedan offers it again.
- [ ] The fleet reaches the south gate; walk on into **Lunhaven** and hand in to
      Guild Factor Pell (by the Guild Station, north-west isle).

## 3. Lunhaven

- [ ] Islands joined by boardwalks over white and black water; the Council of Tides'
      round hall in the middle, the Guild Station (long house), stilt houses, pumps, a
      moored steamboat, lanterns, lily pads.
- [ ] People: Pell, Sela, Councillor Oru, Elder Naia, Weir the Trader (potions and the
      Water Pouch), the Tide Board.
- [ ] Exits: north to Black-water Run, east to the River Lowlands, west to the
      Moonwave Estuary, south to the Moonwater Lagoon.

## 4. The quests

- [ ] **2-02 A House Divided:** hear Oru (for Sunstone) and Naia (against). Naia says
      her grandchildren bend weaker than she did, and nobody listens; she mentions the
      old tidesong. Hand in to Sela.
- [ ] **2-03 The First Burn:** clear 5 Mire Slimes off the River Lowlands' pump line,
      then start Weaverfall's three pumps (E at each Guild Pump). Hand in to Headwoman Ilo.
- [ ] **Weaverfall:** a canopy village under a waterfall; huts, pumps, Tamo the
      showing-off waterbender.
- [ ] **2-04 Jaguars at Night:** examine the claw marks at the three pumps, then beat 4
      Jaguar Order warriors and 2 moonseers in the Canopy Walk (south of Weaverfall).
      They are people: the hero's sprite in night blue and silver. Warriors circle to
      your flank and pounce; moonseers keep their distance and throw bolts.
- [ ] **Canopy Walk:** boardwalks over a black mire between giant trees; three Giant
      Hornet Nests that never move but call hornets and sting whoever comes close.
- [ ] **2-05 Beasts Follow the Smoke:** in the Moonwave Estuary, drive off 4 Crown
      Harpies (they fly and dive along a marked line) and 4 Moon Jaguars (they pounce
      onto a marked spot beside you), and examine the three wrecked steamboats. Sela
      voices her hunch: the attacks follow the machines. She can't say why.
- [ ] **2-06 The Holdouts, a choice:** two quests are offered, and taking one shuts the
      other ("You chose the other path"):
  - [ ] **Enforce the Deal** (from Pell): put the Guild's terms to Grandmother Ysel at
        Ark Landing (she refuses), then break the Jaguar Order on the Moonwater Lagoon.
  - [ ] **Stand Firm** (from Grandmother Ysel): turn back 5 Sunburnt Tidecallers
        (Sunstone-boosted waterbenders, rust and gold) in the Cleared Lands, then tell
        Oru in Lunhaven that Ark Landing stands.
- [ ] **2-07 The Drowned Dig** (either path): the dungeon's mouth is a cave at the end
      of the estuary's south piers. It needs the quest and a party of three (or the
      dungeon testing setting).
- [ ] **The Riverwyrm:** an elite at the Mother's Pool. It bites in a wide arc, drives a
      Tidal Surge down a marked lane (knocks you back), dives under and bursts up beneath
      a hero (a 1.5 s stun), calls slimelets, and below a quarter of its health turns
      furious (harder hits, quicker abilities). It is a still picture for now.
- [ ] Handing 2-07 to Sela ends **Act II**: the end-of-act screen ("Act II: The River
      Wars") with the party's records, then back to Lunhaven.

## 5. The other places

- [ ] **Ark Landing:** the holdouts' village on a beach, the Ark (a great turtle with a
      house on its shell) in the water, the Ark Turtle and Little Pim.
- [ ] **Glowfen Ponds** (east of the lagoon): black ponds, glowing black trees, Glowfen
      Spitters that rise out of holes and spit green crystals, Frogkeeper Mossa and a
      healer frog. Mossa's quest is **coming soon** (she says so).
- [ ] **The Cleared Lands** (south of the Lowlands): torn earth, a grey stream, pumps,
      the Guild works camp; Kade of the Black Fish, whose quest is **coming soon**.
- [ ] **The Moon Tide** (the cave on the lagoon's island): the jaguar order's tide
      caves, open after 2-07 is taken, level 35–36 (no quest yet).

## 6. Levels and fairness

- [ ] A party doing the main quests ends Act II at about **level 36** (the scripted run:
      about 44,000 XP, from level 20).
- [ ] No map ever has more than 29 enemies at once (spawns, hornets and slimelets
      counted).
- [ ] Note any fight that feels unfair at its level: these are first numbers.

## Playtest fixes (8 Dec 2026)

- [ ] Walk out of Deepcut on its north-west side, below the road, beside the river. You arrive on Black-water Run's south-east side.
- [ ] From Black-water Run, north-west leads to Canopy Walk and south-west to Lunhaven.
- [ ] From Lunhaven: north-west is Weaverfall, south-east the Cleared Lands, south-west River Lowlands.
- [ ] In Weaverfall, the cave at the west end of the road leads to the Moon Tide. In River Lowlands, the cave at the east end of the road leads to the Drowned Dig.
- [ ] Black water looks like dark rippling water, with no orange specks. White water looks like pale foam.
- [ ] The Moon Tide has no stone wall round it: tide water surrounds the caves, and you still can't walk off the map.
- [ ] In Lunhaven, walk up the Council of Tides' steps to its door (next to the Tide Board).
- [ ] The long Guild Station house is gone, from Lunhaven and from the Cleared Lands.
- [ ] Talk to the Guild Fleet without quest 2-01: it says which quest it is waiting for. With 2-01 it sets off.
- [ ] Mire Slimes, Tidecallers and Moonseers attack with water jets and waves. Moonseers heal themselves with a rain cloud.
- [ ] Swamp Alligators notice you from about 6 tiles away.
- [ ] The water song keeps playing through every Tidereach zone, towns and dungeons included, without restarting.
- [ ] Big jungle trees stand in clumps in the wild zones.
- [ ] Giant Hornets fly with beating wings and sting. Hornet Nests pulse when they call hornets.
- [ ] Mire Slimes and Slimelets have a dark outline and face every direction.
- [ ] From the Crossing, walk off its north-west (top-left) side by the road. You arrive in Ark Landing. Walk out its top-left gate (the clay patch by the blue hut) into Lunhaven's right-hand boardwalk. Walk back.
- [ ] In Ark Landing, cross the new boardwalk past the Ark turtle, going down-left. You arrive in the Cleared Lands.
- [ ] From Lunhaven, take the long south boardwalk down-left to River Lowlands. Go up-right into Black-water Run, then out its top-left side to Canopy Walk. From Canopy Walk go down-left into Weaverfall: you come through a cut in the plateau at its west end. Leave Weaverfall bottom-right and you are back in Lunhaven.
- [ ] From Weaverfall go down-left to the Estuary, down-left to the Lagoon, and down-right to River Lowlands.

## Tidereach look (2026-12-09)
- [ ] In River Lowlands, walk under a big tree's crown: your hero gets darker, then normal again when you step out.
- [ ] The ground under trees has dark shade with ragged, dotted edges. Clearings have a soft pool of light with a faint sunbeam slanting up-left. No beam shows through tree crowns.
- [ ] Mist drifts over the rivers and fireflies blink round the trees.
- [ ] Black-water Run's river is near-black with small pale glints. The fleet's channel is olive. Rivers in River Lowlands and Lunhaven are tan and silty, with lily pads.
- [ ] Moss is covered in ferns with a few red flowers. You see no brown root lattice and no white star tiles anywhere.
- [ ] Where moss meets dark mud, the border is dotted, not a straight tile edge.
- [ ] In Lunhaven and Weaverfall, no big tree grows over a house.
- [ ] The health bars and the ability wheel are not darkened.
