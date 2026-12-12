# Quests

Every quest in the game, written by `tools/write_quest_list.gd` from `content/quests/`
(regenerate with `godot --headless --path . -s res://tools/write_quest_list.gd`; don't edit
this file by hand). What people say is in `content/dialogue/` (act1.json, act2.json).

23 quests: 15 main, 8 side.

| Quest | Kind | Level | Where | Giver → hand in | XP | Gold |
|-------|------|-------|-------|-----------------|----|------|
| [1-01 Arrival](#1-01-arrival) | Main | 10 | Millbrook | Maren Voss (Millbrook) | 500 | 15 |
| [1-02 Applicants Wanted](#1-02-applicants-wanted) | Main | 10 | The Crossing | Maren Voss (Millbrook) → Warden Iska Dorne (The Crossing) | 600 | 20 |
| [1-03 Wells for the Windsteppe](#1-03-wells-for-the-windsteppe) | Main | 11 | Windsteppe | Warden Iska Dorne (The Crossing) → Saran (Windsteppe) | 1000 | 40 |
| [1-04 Grain for Deepcut](#1-04-grain-for-deepcut) | Main | 12 | Road to Deepcut | Guild Board (The Crossing) → Steward Brann (Deepcut) | 800 | 40 |
| [1-05 Beasts on the Farms](#1-05-beasts-on-the-farms) | Main | 12 | Millbrook | Guild Board (The Crossing) → Maren Voss (Millbrook) | 500 | 40 |
| [1-06 Recognition](#1-06-recognition) | Main | 14 | The Crossing | Warden Iska Dorne (The Crossing) → Prince Caedan Ashvale (The Crossing) | 1100 | 60 |
| [1-07 The Silent Shaft](#1-07-the-silent-shaft) | Main | 15 | The Silent Shaft | Prince Caedan Ashvale (The Crossing) → Prince Caedan Ashvale | 2600 | 120 |
| [2-01 Down the River](#2-01-down-the-river) | Main | 20 | Black-water Run | Prince Caedan Ashvale (The Crossing) → Guild Factor Pell (Lunhaven) | 2100 | 120 |
| [2-02 A House Divided](#2-02-a-house-divided) | Main | 21 | Lunhaven | Guild Factor Pell (Lunhaven) → Sela (Lunhaven) | 2100 | 90 |
| [2-03 The First Burn](#2-03-the-first-burn) | Main | 22 | River Lowlands | Sela (Lunhaven) → Headwoman Ilo (Weaverfall) | 2700 | 140 |
| [2-04 Jaguars at Night](#2-04-jaguars-at-night) | Main | 23 | Canopy Walk | Headwoman Ilo (Weaverfall) | 3500 | 170 |
| [2-05 Beasts Follow the Smoke](#2-05-beasts-follow-the-smoke) | Main | 25 | Moonwave Estuary | Headwoman Ilo (Weaverfall) → Sela (Lunhaven) | 3900 | 200 |
| [2-06 The Holdouts: Enforce the Deal](#2-06-the-holdouts-enforce-the-deal) | Main | 28 | Moonwater Lagoon | Guild Factor Pell (Lunhaven) | 4100 | 240 |
| [2-06 The Holdouts: Stand Firm](#2-06-the-holdouts-stand-firm) | Main | 28 | The Cleared Lands | Grandmother Ysel (Ark Landing) | 4100 | 240 |
| [2-07 The Drowned Dig](#2-07-the-drowned-dig) | Main | 31 | The Drowned Dig | Sela (Lunhaven) | 4800 | 400 |
| [Goblin Fetishes](#goblin-fetishes) | Side | 12 | Greenfields | Old Ottilie (Millbrook) | 550 | 30 |
| [The Bandit Camp](#the-bandit-camp) | Side | 12 | Greenfields | Captain Rowan (Millbrook) | 600 | 35 |
| [The White Death](#the-white-death) | Side | 12 | Windsteppe | Saran (Windsteppe) | 200 | 30 |
| [Wolves at the Gate](#wolves-at-the-gate) | Side | 12 | Greenfields | Captain Rowan (Millbrook) | 450 | 25 |
| [Word to Hilda](#word-to-hilda) | Side | 12 | Millbrook | Old Ottilie (Millbrook) → Hilda the Trader (Millbrook) | 250 | 15 |
| [Shift Bell](#shift-bell) | Side | 13 | Deepcut | Mine Board (Deepcut) → Miner Ostrik (Deepcut) | 250 | 45 |
| [The Beast of Greenfields](#the-beast-of-greenfields) | Side | 14 | Greenfields | Captain Rowan (Millbrook) | 1200 | 70 |
| [Pins on the Map](#pins-on-the-map) | Side | 15 | The Crossing | Guild Board (The Crossing) → Warden Iska Dorne (The Crossing) | 400 | 40 |

## 1-01 Arrival

- **Id:** `act1_01_guild_comes_to_millbrook` (`content/quests/act1_01_guild_comes_to_millbrook.tres`)
- **Main quest**, level 10, Millbrook
- **Giver:** Maren Voss (Millbrook); **hand in:** Maren Voss (Millbrook)
- **Objectives:**
  - Kill: 3 × Wolf ("Wolves driven off the fields")
  - Kill: 2 × Boar ("Boars driven off the fields")
- **Rewards:** 500 XP, 15 gold, 2 × Minor Health Potion
  - Earth heroes: given Quarryman's Gloves
  - Water heroes: given Riverweave Gloves
  - Fire heroes: given Emberstitch Gloves
  - Air heroes: given Breezecloth Wraps

> You're the ones off the wagon from the south road? Good timing, or bad. Wolves came down off the hills last night, and the boars followed them into the fields beyond the south bridge. I'm Maren Voss, of the Floor Guild. Help me drive them off, three wolves and two boars, and I'll see what you're made of.

## 1-02 Applicants Wanted

- **Id:** `act1_02_applicants_wanted` (`content/quests/act1_02_applicants_wanted.tres`)
- **Main quest**, level 10, The Crossing
- **Giver:** Maren Voss (Millbrook); **hand in:** Warden Iska Dorne (The Crossing)
- **Needs first:** 1-01 Arrival
- **Objectives:**
  - Talk: Warden Iska Dorne (The Crossing) ("Register with Warden Dorne at the Guild Hall")
  - Talk: Quartermaster Ilse Harrow (The Crossing) ("Draw a Guild kit from the quartermaster")
- **Rewards:** 600 XP, 20 gold
  - Choice of one: Minor Mana Potion, Minor Health Potion
  - Earth heroes: given Quarryman's Hood
  - Water heroes: given Riverweave Hood
  - Fire heroes: given Emberstitch Cap
  - Air heroes: given Breezecloth Hood

> The Guild takes anyone willing, but there's a ledger for everything. Go down the south road to the Crossing. Register with Warden Dorne at the Guild Hall and draw a kit from Quartermaster Harrow. Then report back to Dorne for real work.

## 1-03 Wells for the Windsteppe

- **Id:** `act1_03_wells_for_the_windsteppe` (`content/quests/act1_03_wells_for_the_windsteppe.tres`)
- **Main quest**, level 11, Windsteppe
- **Giver:** Warden Iska Dorne (The Crossing); **hand in:** Saran (Windsteppe)
- **Needs first:** 1-02 Applicants Wanted
- **Objectives:**
  - Escort: Well-Digging Crew in Windsteppe, 4 waypoints ("Escort the well-diggers to Tsaga's Camp")
  - Kill: 4 × Iron Wolf ("Iron wolves driven off")
- **Rewards:** 1000 XP, 40 gold, 2 × Minor Health Potion
  - Earth heroes: given Quarryman's Boots
  - Water heroes: given Riverweave Sandals
  - Fire heroes: given Emberstitch Boots
  - Air heroes: given Breezecloth Shoes

> The clans on the Windsteppe have lost their wells to the drought, and their herds are thinning. The Guild has hired a digging crew. Walk them out to Tsaga's Camp, where the iron wolves have grown bold, and see the wells sunk. Saran will meet you there.

## 1-04 Grain for Deepcut

- **Id:** `act1_04_grain_for_deepcut` (`content/quests/act1_04_grain_for_deepcut.tres`)
- **Main quest**, level 12, Road to Deepcut
- **Giver:** Guild Board (The Crossing); **hand in:** Steward Brann (Deepcut)
- **Needs first:** 1-02 Applicants Wanted
- **Objectives:**
  - Escort: Guild Grain Wagon in Road to Deepcut, 5 waypoints ("Escort the grain wagon to Deepcut's end of the road")
- **Rewards:** 800 XP, 40 gold, 2 × Minor Health Potion
  - Earth heroes: in the choice of one: Granite Ring, Pillar Scroll
  - Water heroes: in the choice of one: Tidestone Ring, Frost Shard Scroll
  - Fire heroes: in the choice of one: Cinder Ring, Spark Scroll
  - Air heroes: in the choice of one: Gale Ring, Featherstep Scroll

> RELIEF: A grain wagon is bound for Deepcut, where the miners' families have had a lean season. Escort required: bandits reported on the road. Report to Steward Brann on arrival. (Floor Guild)

## 1-05 Beasts on the Farms

- **Id:** `act1_05_beasts_on_the_farms` (`content/quests/act1_05_beasts_on_the_farms.tres`)
- **Main quest**, level 12, Millbrook
- **Giver:** Guild Board (The Crossing); **hand in:** Maren Voss (Millbrook)
- **Needs first:** 1-04 Grain for Deepcut
- **Objectives:**
  - Kill: 4 × Wolf ("Wolves driven off Millbrook's farms")
  - Kill: 3 × Boar ("Boars driven off Millbrook's farms")
  - Investigate: 2 spots in Millbrook ("The beasts' tracks examined at the field edges")
- **Rewards:** 500 XP, 40 gold, 2 × Minor Health Potion, 2 × Minor Mana Potion
  - Choice of one: Rusty Shortsword, Hunter's Shortbow, Iron Mallet
  - Earth heroes: in the choice of one: Bedrock Charm
  - Water heroes: in the choice of one: Pearl Pendant
  - Fire heroes: in the choice of one: Ashglass Pendant
  - Air heroes: in the choice of one: Feather Charm

> HELP WANTED: Wolves and boars are raiding the farms around Millbrook, north and west of the village. Farmhands hurt, stock lost. Drive the beasts off, then report to Maren Voss of the Guild, by the south bridge in Millbrook. (Floor Guild)

## 1-06 Recognition

- **Id:** `act1_06_recognition` (`content/quests/act1_06_recognition.tres`)
- **Main quest**, level 14, The Crossing
- **Giver:** Warden Iska Dorne (The Crossing); **hand in:** Prince Caedan Ashvale (The Crossing)
- **Needs first:** 1-03 Wells for the Windsteppe, 1-04 Grain for Deepcut, 1-05 Beasts on the Farms
- **Objectives:**
  - Talk: Prince Caedan Ashvale (The Crossing) ("Hear out Prince Caedan Ashvale")
- **Rewards:** 1100 XP, 60 gold
  - Earth heroes: given Stomp Scroll
  - Fire heroes: given Sun Warrior's Breath Scroll
- **Sets world flag:** `brann_descended`

> Three missions, three successes. The ledgers are delighted with you, and Prince Caedan has come to the Crossing himself. He has asked to meet our newest members. Come to the hall.

## 1-07 The Silent Shaft

- **Id:** `act1_07_the_silent_shaft` (`content/quests/act1_07_the_silent_shaft.tres`)
- **Main quest**, level 15, The Silent Shaft
- **Giver:** Prince Caedan Ashvale (The Crossing); **hand in:** Prince Caedan Ashvale
- **Needs first:** 1-06 Recognition
- **Objectives:**
  - Reach: within 3 tiles of (26, 20) in The Silent Shaft ("Ride the lift down to the deep seams")
  - Talk: Steward Brann (The Silent Shaft) ("Find Steward Brann")
  - Reach: within 2 tiles of (49, 14) in The Silent Shaft ("Find where the silence comes from")
  - Kill: 1 × Earth Golem ("Bring down the Earth Golem")
  - Talk: Prince Caedan Ashvale ("Speak with Prince Caedan")
- **Rewards:** 2600 XP, 120 gold, 3 × Minor Health Potion, 3 × Minor Mana Potion
  - Choice of one: Scorch Scroll, Frost Shard Scroll, Pillar Scroll, Featherstep Scroll
- **Sets world flag:** `act1_complete`
- **Ends Act 1**

> The deep seams went silent three days ago. Then Steward Brann went down after his miners, alone, and the silence took him too. I can't order anyone into that dark. I'm asking. The mine entrance is in Deepcut's yard. Take friends: three of you at the least.

## 2-01 Down the River

- **Id:** `act2_01_down_the_river` (`content/quests/act2_01_down_the_river.tres`)
- **Main quest**, level 20, Black-water Run
- **Giver:** Prince Caedan Ashvale (The Crossing); **hand in:** Guild Factor Pell (Lunhaven)
- **Needs first:** 1-07 The Silent Shaft
- **Objectives:**
  - Escort: Guild Fleet in Black-water Run, 7 waypoints ("Escort the Guild fleet down Black-water Run")
  - Reach: within 3 tiles of (31, 8) in Lunhaven ("Lunhaven reached")
- **Rewards:** 2100 XP, 120 gold, 2 × Minor Health Potion, 2 × Minor Mana Potion

> You've earned my trust in the dark, so I'll spend it in the light. The Guild is sending a fleet down into Tidereach: steamboats, pumps, clean wells, enough to raise the floor for every river village from here to the sea. Beasts have been at the boats. Go with them, see them safe to Lunhaven, and put yourselves at Factor Pell's service. The way in is north-west, through Ark Landing to Lunhaven. The boats wait at the top of Black-water Run, north-east of Lunhaven.

## 2-02 A House Divided

- **Id:** `act2_02_a_house_divided` (`content/quests/act2_02_a_house_divided.tres`)
- **Main quest**, level 21, Lunhaven
- **Giver:** Guild Factor Pell (Lunhaven); **hand in:** Sela (Lunhaven)
- **Needs first:** 2-01 Down the River
- **Objectives:**
  - Talk: Councillor Oru (Lunhaven) ("Hear Councillor Oru")
  - Talk: Elder Naia (Lunhaven) ("Hear Elder Naia")
- **Rewards:** 2100 XP, 90 gold, 2 × Minor Health Potion, 2 × Minor Mana Potion

> Lunhaven's split down the middle. Councillor Oru will sign anything with a Sunstone cell in it; Elder Naia won't let one through her door. The Council listens to people from outside, so hear them both, then go and see Sela. She has the healers' ear, and the healers have everyone's.

## 2-03 The First Burn

- **Id:** `act2_03_the_first_burn` (`content/quests/act2_03_the_first_burn.tres`)
- **Main quest**, level 22, River Lowlands
- **Giver:** Sela (Lunhaven); **hand in:** Headwoman Ilo (Weaverfall)
- **Needs first:** 2-02 A House Divided
- **Objectives:**
  - Kill: 5 × Mire Slime ("Mire Slimes cleared off the pump line")
  - Use: Guild Pump (Weaverfall) ("Weaverfall's east pump started")
  - Use: Guild Pump (Weaverfall) ("Weaverfall's fall pump started")
  - Use: Guild Pump (Weaverfall) ("Weaverfall's south pump started")
- **Rewards:** 2700 XP, 140 gold, 2 × Minor Health Potion, 2 × Minor Mana Potion

> Weaverfall voted yes. They want their pumps running before the dry month, and the Guild sent the machines up the River Lowlands, but the pump line is crawling with mire slimes. Clear the line, then go up to Weaverfall and start the three pumps for Headwoman Ilo. I'd go myself, but someone has to mend the people who already tried.

## 2-04 Jaguars at Night

- **Id:** `act2_04_jaguars_at_night` (`content/quests/act2_04_jaguars_at_night.tres`)
- **Main quest**, level 23, Canopy Walk
- **Giver:** Headwoman Ilo (Weaverfall); **hand in:** Headwoman Ilo (Weaverfall)
- **Needs first:** 2-03 The First Burn
- **Objectives:**
  - Investigate: 3 spots in Weaverfall ("Claw marks examined at the pumps")
  - Kill: 4 × Jaguar Order Warrior ("Jaguar Order warriors defeated")
  - Kill: 2 × Jaguar Order Moonseer ("Jaguar Order moonseers defeated")
- **Rewards:** 3500 XP, 170 gold, 2 × Minor Health Potion, 2 × Minor Mana Potion

> We woke to claw marks on every pump, and the south one's housing torn half open. It's the jaguar order. They've watched the canopy since before the Ark landed, and they've decided our pumps are an insult. I won't have my people fighting their own. Will you? Find their raiders in the Canopy Walk, south of the village, and break them.

## 2-05 Beasts Follow the Smoke

- **Id:** `act2_05_beasts_follow_the_smoke` (`content/quests/act2_05_beasts_follow_the_smoke.tres`)
- **Main quest**, level 25, Moonwave Estuary
- **Giver:** Headwoman Ilo (Weaverfall); **hand in:** Sela (Lunhaven)
- **Needs first:** 2-04 Jaguars at Night
- **Objectives:**
  - Kill: 4 × Crown Harpy ("Crown harpies driven off")
  - Kill: 4 × Moon Jaguar ("Moon jaguars driven off")
  - Investigate: 3 spots in Moonwave Estuary ("The wrecked steamboats examined")
- **Rewards:** 3900 XP, 200 gold, 2 × Minor Health Potion, 2 × Minor Mana Potion

> It isn't only the jaguar order. The Guild's steamboats on the estuary are being torn apart, and not by people: crown harpies out of the sky, moon jaguars off the banks. Two crews lost this week. Sela asked after you. Go west of Lunhaven to the Moonwave Estuary, drive the beasts off and look at the wrecks, then take what you find to her.

## 2-06 The Holdouts: Enforce the Deal

- **Id:** `act2_06_enforce_the_deal` (`content/quests/act2_06_enforce_the_deal.tres`)
- **Main quest**, level 28, Moonwater Lagoon
- **Giver:** Guild Factor Pell (Lunhaven); **hand in:** Guild Factor Pell (Lunhaven)
- **Needs first:** 2-05 Beasts Follow the Smoke
- **Objectives:**
  - Talk: Grandmother Ysel (Ark Landing) ("Put the Guild's terms to Grandmother Ysel")
  - Kill: 5 × Jaguar Order Warrior ("Jaguar Order defenders at the lagoon broken")
  - Kill: 2 × Jaguar Order Moonseer ("Jaguar Order moonseers at the lagoon broken")
- **Rewards:** 4100 XP, 240 gold, 2 × Minor Health Potion, 2 × Minor Mana Potion

> The Guild signed with the Council of Tides, and Ark Landing is in the Council. They don't get to opt out because a grandmother has a feeling. Take the terms to Ysel. When she refuses, and she will, the jaguar order will be guarding her lagoon. Clear them. Once there's nobody with claws between us and the village, she'll see sense.

## 2-06 The Holdouts: Stand Firm

- **Id:** `act2_06_stand_firm` (`content/quests/act2_06_stand_firm.tres`)
- **Main quest**, level 28, The Cleared Lands
- **Giver:** Grandmother Ysel (Ark Landing); **hand in:** Grandmother Ysel (Ark Landing)
- **Needs first:** 2-05 Beasts Follow the Smoke
- **Objectives:**
  - Kill: 5 × Sunburnt Tidecaller ("Sunburnt Tidecallers turned back")
  - Talk: Councillor Oru (Lunhaven) ("Tell Councillor Oru that Ark Landing stands")
- **Rewards:** 4100 XP, 240 gold, 2 × Minor Health Potion, 2 × Minor Mana Potion

> Oru's people are coming with their new strength and the Guild's paper. Burning stone makes them strong and makes them sure, and sure people are dangerous. Their tidecallers are working the Cleared Lands, where the jungle used to be. Turn them back. Then go to Oru in Lunhaven and tell him Ark Landing stands, and stays standing.

## 2-07 The Drowned Dig

- **Id:** `act2_07_the_drowned_dig` (`content/quests/act2_07_the_drowned_dig.tres`)
- **Main quest**, level 31, The Drowned Dig
- **Giver:** Sela (Lunhaven); **hand in:** Sela (Lunhaven)
- **Objectives:**
  - Reach: within 4 tiles of (50, 12) in The Drowned Dig ("The Mother's Pool found")
  - Kill: 1 × The Riverwyrm ("The Riverwyrm slain")
- **Rewards:** 4800 XP, 400 gold, 2 × Minor Health Potion, 2 × Minor Mana Potion
- **Sets world flag:** `act2_complete`
- **Ends Act 2**

> The Guild's river station at the mouth of the estuary is gone. Not burned: dragged under, the whole platform, crew and all, in one night. The fishers say the Riverwyrm rose. The River's Mother. She hasn't been seen in two hundred years. Pell has the station's divers' map. There's a way down through the wreck into what's left. I need you to go and finish it, before she takes Lunhaven's piers next. Take your strongest friends.

## Goblin Fetishes

- **Id:** `goblin_fetishes` (`content/quests/goblin_fetishes.tres`)
- **Side quest**, level 12, Greenfields
- **Giver:** Old Ottilie (Millbrook); **hand in:** Old Ottilie (Millbrook)
- **Objectives:**
  - Collect: 5 × Goblin Fetish ("Goblin Fetishes")
- **Rewards:** 550 XP, 30 gold
  - Choice of one: Iron Helm, Swift Boots, Hunter's Shortbow

> The goblin shamans on the western hill carve fetishes that sour the wells. Bring me five and I'll see them burned.

## The Bandit Camp

- **Id:** `bandit_camp` (`content/quests/bandit_camp.tres`)
- **Side quest**, level 12, Greenfields
- **Giver:** Captain Rowan (Millbrook); **hand in:** Captain Rowan (Millbrook)
- **Needs first:** Wolves at the Gate
- **Objectives:**
  - Reach: within 2 tiles of (22, 20) in Greenfields ("Find the bandit camp")
  - Kill: 2 × Bandit Brute ("Bandit Brutes broken")
- **Rewards:** 600 XP, 35 gold

> Those wolves were fleeing something. Scouts saw bandits camped at the southern end of Greenfields, across the river. Find their camp (look for the red banner) and break their two brutes.

## The White Death

- **Id:** `act1_side_the_white_death` (`content/quests/act1_side_the_white_death.tres`)
- **Side quest**, level 12, Windsteppe
- **Giver:** Saran (Windsteppe); **hand in:** Saran (Windsteppe)
- **Needs first:** 1-03 Wells for the Windsteppe
- **Handed over on accepting:** Winter Stores
- **Objectives:**
  - Collect: 4 × Iron Wolf Pelt ("Iron wolf pelts")
  - Deliver: 1 × Winter Stores to Elder Tsaga (Windsteppe) ("Winter stores brought to Elder Tsaga")
- **Rewards:** 200 XP, 30 gold, 3 × Minor Health Potion

> The cold is killing what's left of the herds, and the clan with them. Bring me iron wolf pelts to line the gers, four will do, and take these stores to Elder Tsaga. The Guild sent them; she'll want them from Guild hands.

## Wolves at the Gate

- **Id:** `wolves_at_the_gate` (`content/quests/wolves_at_the_gate.tres`)
- **Side quest**, level 12, Greenfields
- **Giver:** Captain Rowan (Millbrook); **hand in:** Captain Rowan (Millbrook)
- **Objectives:**
  - Kill: 4 × Wolf ("Wolves slain")
- **Rewards:** 450 XP, 25 gold

> Wolves have been taking sheep right outside the east gate. Thin the pack: four should teach them.

## Word to Hilda

- **Id:** `word_to_hilda` (`content/quests/word_to_hilda.tres`)
- **Side quest**, level 12, Millbrook
- **Giver:** Old Ottilie (Millbrook); **hand in:** Hilda the Trader (Millbrook)
- **Objectives:**
  - Talk: Hilda the Trader (Millbrook) ("Tell Hilda about the herbs")
- **Rewards:** 250 XP, 15 gold, 2 × Minor Health Potion

> Hilda at the stall has been asking after my herbs. Tell her the frost got them this year, would you? My knees won't carry me there.

## Shift Bell

- **Id:** `act1_side_shift_bell` (`content/quests/act1_side_shift_bell.tres`)
- **Side quest**, level 13, Deepcut
- **Giver:** Mine Board (Deepcut); **hand in:** Miner Ostrik (Deepcut)
- **Needs first:** 1-04 Grain for Deepcut
- **Objectives:**
  - Use: Collapsed Shaft (Deepcut) ("Rubble cleared from the collapsed shaft")
  - Kill: 3 × Burrowing Wyrm ("Wyrms driven off")
  - Talk: Miner Ostrik (Deepcut) ("Bring Miner Ostrik out")
- **Rewards:** 250 XP, 45 gold, 2 × Minor Health Potion

> SHIFT BELL: Shaft Seven has rung its bell. Men trapped below. Volunteers wanted to clear the rubble. Something has been tunnelling near the old workings: go armed. (Steward Brann)

## The Beast of Greenfields

- **Id:** `beast_of_greenfields` (`content/quests/beast_of_greenfields.tres`)
- **Side quest**, level 14, Greenfields
- **Giver:** Captain Rowan (Millbrook); **hand in:** Captain Rowan (Millbrook)
- **Needs first:** The Bandit Camp
- **Objectives:**
  - Kill: 1 × Old Grizzlehide ("Old Grizzlehide slain")
- **Rewards:** 1200 XP, 70 gold
  - Choice of one: Scorch Scroll, Frost Shard Scroll, Pillar Scroll, Featherstep Scroll
- **Sets world flag:** `grizzlehide_slain`

> Old Grizzlehide. He roams the fields between the river crossings and nothing alone survives him. Gather friends — at least four — and end him.

## Pins on the Map

- **Id:** `act1_side_pins_on_the_map` (`content/quests/act1_side_pins_on_the_map.tres`)
- **Side quest**, level 15, The Crossing
- **Giver:** Guild Board (The Crossing); **hand in:** Warden Iska Dorne (The Crossing)
- **Needs first:** 1-06 Recognition
- **Objectives:**
  - Reach: within 2 tiles of (22, 20) in Millbrook ("Millbrook's river visited")
  - Reach: within 2 tiles of (15, 21) in Windsteppe ("Tsaga's Camp visited")
  - Reach: within 2 tiles of (31, 9) in Road to Deepcut ("The ambush on the Road to Deepcut visited")
  - Reach: within 2 tiles of (32, 21) in Deepcut ("Deepcut's tailings pond visited")
  - Use: Guild Map (The Crossing) ("Every site marked on the Guild Map")
- **Rewards:** 400 XP, 40 gold, 2 × Minor Mana Potion

> SURVEY: Confirm every site the Guild has relieved this season, Millbrook's river, Tsaga's Camp, the Deepcut road and the Deepcut works, and mark them on the great map in the hall. (Floor Guild)
