# Quests

Every quest in the game, written by `tools/write_quest_list.gd` from `content/quests/`
(regenerate with `godot --headless --path . -s res://tools/write_quest_list.gd`; don't edit
this file by hand). What people say is in `content/dialogue/act1.json`.

15 quests: 7 main, 8 side.

| Quest | Kind | Level | Where | Giver → hand in | XP | Gold |
|-------|------|-------|-------|-----------------|----|------|
| [1-01 Arrival](#1-01-arrival) | Main | 10 | Millbrook | Maren Voss (Millbrook) | 350 | 15 |
| [1-02 Applicants Wanted](#1-02-applicants-wanted) | Main | 10 | The Crossing | Maren Voss (The Crossing) | 300 | 20 |
| [1-03 Wells for the Windsteppe](#1-03-wells-for-the-windsteppe) | Main | 11 | Windsteppe | Maren Voss (The Crossing) → Saran (Windsteppe) | 700 | 40 |
| [1-04 Grain for Deepcut](#1-04-grain-for-deepcut) | Main | 12 | Road to Deepcut | Guild Board (The Crossing) → Steward Brann (Deepcut) | 750 | 40 |
| [1-05 Beasts on the Farms](#1-05-beasts-on-the-farms) | Main | 14 | Millbrook | Guild Board (The Crossing) → Healer Wenna Ashby (Millbrook) | 700 | 40 |
| [1-06 Recognition](#1-06-recognition) | Main | 15 | The Crossing | Maren Voss (The Crossing) → Prince Caedan Ashvale (The Crossing) | 700 | 60 |
| [1-07 The Silent Shaft](#1-07-the-silent-shaft) | Main | 16 | The Silent Shaft | Prince Caedan Ashvale (The Crossing) → Prince Caedan Ashvale | 2600 | 120 |
| [Wolves at the Gate](#wolves-at-the-gate) | Side | 1 | Greenfields | Captain Rowan (Millbrook) | 120 | 20 |
| [Word to Hilda](#word-to-hilda) | Side | 1 | Millbrook | Old Ottilie (Millbrook) → Hilda the Trader (Millbrook) | 40 | 5 |
| [Goblin Fetishes](#goblin-fetishes) | Side | 2 | Greenfields | Old Ottilie (Millbrook) | 180 | 25 |
| [The Bandit Camp](#the-bandit-camp) | Side | 2 | Greenfields | Captain Rowan (Millbrook) | 220 | 30 |
| [The White Death](#the-white-death) | Side | 12 | Windsteppe | Saran (Windsteppe) | 500 | 30 |
| [Shift Bell](#shift-bell) | Side | 13 | Deepcut | Mine Board (Deepcut) → Miner Ostrik (Deepcut) | 550 | 45 |
| [The Beast of Greenfields](#the-beast-of-greenfields) | Side | 14 | Greenfields | Captain Rowan (Millbrook) | 500 | 60 |
| [Pins on the Map](#pins-on-the-map) | Side | 15 | The Crossing | Guild Board (The Crossing) → Maren Voss (The Crossing) | 900 | 40 |

## 1-01 Arrival

- **Id:** `act1_01_guild_comes_to_millbrook` (`content/quests/act1_01_guild_comes_to_millbrook.tres`)
- **Main quest**, level 10, Millbrook
- **Giver:** Maren Voss (Millbrook); **hand in:** Maren Voss (Millbrook)
- **Objectives:**
  - Kill: 3 × Wolf ("Wolves driven off the fields")
  - Kill: 2 × Boar ("Boars driven off the fields")
- **Rewards:** 350 XP, 15 gold, 2 × Minor Health Potion
  - Earth heroes: given Quarryman's Gloves
  - Water heroes: given Riverweave Gloves
  - Fire heroes: given Emberstitch Gloves
  - Air heroes: given Breezecloth Wraps

> You're the ones off the wagon from the south road? Good timing, or bad. Wolves came down off the hills last night, and the boars followed them into the fields beyond the south bridge. I'm Maren Voss, of the Floor Guild. Help me drive them off, three wolves and two boars, and I'll see what you're made of.

## 1-02 Applicants Wanted

- **Id:** `act1_02_applicants_wanted` (`content/quests/act1_02_applicants_wanted.tres`)
- **Main quest**, level 10, The Crossing
- **Giver:** Maren Voss (The Crossing); **hand in:** Maren Voss (The Crossing)
- **Needs first:** 1-01 Arrival
- **Objectives:**
  - Talk: Warden Iska Dorne (The Crossing) ("Register with Warden Dorne at the Guild Hall")
  - Talk: Quartermaster Ilse Harrow (The Crossing) ("Draw a Guild kit from the quartermaster")
- **Rewards:** 300 XP, 20 gold
  - Choice of one: Minor Mana Potion, Minor Health Potion
  - Earth heroes: given Quarryman's Hood
  - Water heroes: given Riverweave Hood
  - Fire heroes: given Emberstitch Cap
  - Air heroes: given Breezecloth Hood

> The Guild takes anyone willing, but there's a ledger for everything. Register with Warden Dorne at the hall door and draw a kit from Quartermaster Harrow. Then I'll have real work for you.

## 1-03 Wells for the Windsteppe

- **Id:** `act1_03_wells_for_the_windsteppe` (`content/quests/act1_03_wells_for_the_windsteppe.tres`)
- **Main quest**, level 11, Windsteppe
- **Giver:** Maren Voss (The Crossing); **hand in:** Saran (Windsteppe)
- **Needs first:** 1-02 Applicants Wanted
- **Objectives:**
  - Escort: Well-Digging Crew in Windsteppe, 4 waypoints ("Escort the well-diggers to Tsaga's Camp")
  - Kill: 4 × Iron Wolf ("Iron wolves driven off")
- **Rewards:** 700 XP, 40 gold, 2 × Minor Health Potion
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
- **Rewards:** 750 XP, 40 gold, 2 × Minor Health Potion
  - Earth heroes: in the choice of one: Granite Ring, Pillar Scroll
  - Water heroes: in the choice of one: Tidestone Ring, Frost Shard Scroll
  - Fire heroes: in the choice of one: Cinder Ring, Spark Scroll
  - Air heroes: in the choice of one: Gale Ring, Featherstep Scroll

> RELIEF: A grain wagon is bound for Deepcut, where the miners' families have had a lean season. Escort required: bandits reported on the road. Report to Steward Brann on arrival. (Floor Guild)

## 1-05 Beasts on the Farms

- **Id:** `act1_05_beasts_on_the_farms` (`content/quests/act1_05_beasts_on_the_farms.tres`)
- **Main quest**, level 14, Millbrook
- **Giver:** Guild Board (The Crossing); **hand in:** Healer Wenna Ashby (Millbrook)
- **Needs first:** 1-02 Applicants Wanted
- **Objectives:**
  - Kill: 4 × Wolf ("Wolves driven off Millbrook's farms")
  - Kill: 3 × Boar ("Boars driven off Millbrook's farms")
  - Investigate: 2 spots in Millbrook ("The beasts' tracks examined at the field edges")
- **Rewards:** 700 XP, 40 gold, 2 × Minor Health Potion, 2 × Minor Mana Potion
  - Choice of one: Rusty Shortsword, Hunter's Shortbow, Iron Mallet
  - Earth heroes: in the choice of one: Bedrock Charm
  - Water heroes: in the choice of one: Pearl Pendant
  - Fire heroes: in the choice of one: Ashglass Pendant
  - Air heroes: in the choice of one: Feather Charm

> HELP WANTED: Wolves and boars are raiding the farms around Millbrook, north and west of the village. Farmhands hurt, stock lost. Drive the beasts off, then report to Healer Wenna, who is tending the wounded. (Floor Guild)

## 1-06 Recognition

- **Id:** `act1_06_recognition` (`content/quests/act1_06_recognition.tres`)
- **Main quest**, level 15, The Crossing
- **Giver:** Maren Voss (The Crossing); **hand in:** Prince Caedan Ashvale (The Crossing)
- **Needs first:** 1-03 Wells for the Windsteppe, 1-04 Grain for Deepcut, 1-05 Beasts on the Farms
- **Objectives:**
  - Talk: Prince Caedan Ashvale (The Crossing) ("Hear out Prince Caedan Ashvale")
- **Rewards:** 700 XP, 60 gold
  - Earth heroes: given Stomp Scroll
  - Fire heroes: given Sun Warrior's Breath Scroll
- **Sets world flag:** `brann_descended`

> Three missions, three successes. The ledgers are delighted with you, and Prince Caedan has come to the Crossing himself. He has asked to meet our newest members. Come to the hall.

## 1-07 The Silent Shaft

- **Id:** `act1_07_the_silent_shaft` (`content/quests/act1_07_the_silent_shaft.tres`)
- **Main quest**, level 16, The Silent Shaft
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

## Wolves at the Gate

- **Id:** `wolves_at_the_gate` (`content/quests/wolves_at_the_gate.tres`)
- **Side quest**, level 1, Greenfields
- **Giver:** Captain Rowan (Millbrook); **hand in:** Captain Rowan (Millbrook)
- **Objectives:**
  - Kill: 4 × Wolf ("Wolves slain")
- **Rewards:** 120 XP, 20 gold

> Wolves have been taking sheep right outside the east gate. Thin the pack: four should teach them.

## Word to Hilda

- **Id:** `word_to_hilda` (`content/quests/word_to_hilda.tres`)
- **Side quest**, level 1, Millbrook
- **Giver:** Old Ottilie (Millbrook); **hand in:** Hilda the Trader (Millbrook)
- **Objectives:**
  - Talk: Hilda the Trader (Millbrook) ("Tell Hilda about the herbs")
- **Rewards:** 40 XP, 5 gold, 2 × Minor Health Potion

> Hilda at the stall has been asking after my herbs. Tell her the frost got them this year, would you? My knees won't carry me there.

## Goblin Fetishes

- **Id:** `goblin_fetishes` (`content/quests/goblin_fetishes.tres`)
- **Side quest**, level 2, Greenfields
- **Giver:** Old Ottilie (Millbrook); **hand in:** Old Ottilie (Millbrook)
- **Objectives:**
  - Collect: 5 × Goblin Fetish ("Goblin Fetishes")
- **Rewards:** 180 XP, 25 gold
  - Choice of one: Iron Helm, Swift Boots, Hunter's Shortbow

> The goblin shamans on the western hill carve fetishes that sour the wells. Bring me five and I'll see them burned.

## The Bandit Camp

- **Id:** `bandit_camp` (`content/quests/bandit_camp.tres`)
- **Side quest**, level 2, Greenfields
- **Giver:** Captain Rowan (Millbrook); **hand in:** Captain Rowan (Millbrook)
- **Needs first:** Wolves at the Gate
- **Objectives:**
  - Reach: within 2 tiles of (22, 20) in Greenfields ("Find the bandit camp")
  - Kill: 2 × Bandit Brute ("Bandit Brutes broken")
- **Rewards:** 220 XP, 30 gold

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
- **Rewards:** 500 XP, 30 gold, 3 × Minor Health Potion

> The cold is killing what's left of the herds, and the clan with them. Bring me iron wolf pelts to line the gers, four will do, and take these stores to Elder Tsaga. The Guild sent them; she'll want them from Guild hands.

## Shift Bell

- **Id:** `act1_side_shift_bell` (`content/quests/act1_side_shift_bell.tres`)
- **Side quest**, level 13, Deepcut
- **Giver:** Mine Board (Deepcut); **hand in:** Miner Ostrik (Deepcut)
- **Needs first:** 1-04 Grain for Deepcut
- **Objectives:**
  - Use: Collapsed Shaft (Deepcut) ("Rubble cleared from the collapsed shaft")
  - Kill: 3 × Burrowing Wyrm ("Wyrms driven off")
  - Talk: Miner Ostrik (Deepcut) ("Bring Miner Ostrik out")
- **Rewards:** 550 XP, 45 gold, 2 × Minor Health Potion

> SHIFT BELL: Shaft Seven has rung its bell. Men trapped below. Volunteers wanted to clear the rubble. Something has been tunnelling near the old workings: go armed. (Steward Brann)

## The Beast of Greenfields

- **Id:** `beast_of_greenfields` (`content/quests/beast_of_greenfields.tres`)
- **Side quest**, level 14, Greenfields
- **Giver:** Captain Rowan (Millbrook); **hand in:** Captain Rowan (Millbrook)
- **Needs first:** The Bandit Camp
- **Objectives:**
  - Kill: 1 × Old Grizzlehide ("Old Grizzlehide slain")
- **Rewards:** 500 XP, 60 gold
  - Choice of one: Scorch Scroll, Frost Shard Scroll, Pillar Scroll, Featherstep Scroll
- **Sets world flag:** `grizzlehide_slain`

> Old Grizzlehide. He roams the fields between the river crossings and nothing alone survives him. Gather friends — at least four — and end him.

## Pins on the Map

- **Id:** `act1_side_pins_on_the_map` (`content/quests/act1_side_pins_on_the_map.tres`)
- **Side quest**, level 15, The Crossing
- **Giver:** Guild Board (The Crossing); **hand in:** Maren Voss (The Crossing)
- **Needs first:** 1-06 Recognition
- **Objectives:**
  - Reach: within 2 tiles of (22, 20) in Millbrook ("Millbrook's river visited")
  - Reach: within 2 tiles of (15, 21) in Windsteppe ("Tsaga's Camp visited")
  - Reach: within 2 tiles of (31, 9) in Road to Deepcut ("The ambush on the Road to Deepcut visited")
  - Reach: within 2 tiles of (32, 21) in Deepcut ("Deepcut's tailings pond visited")
  - Use: Guild Map (The Crossing) ("Every site marked on the Guild Map")
- **Rewards:** 900 XP, 40 gold, 2 × Minor Mana Potion

> SURVEY: Confirm every site the Guild has relieved this season, Millbrook's river, Tsaga's Camp, the Deepcut road and the Deepcut works, and mark them on the great map in the hall. (Floor Guild)
