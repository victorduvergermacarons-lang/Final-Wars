# Dec 13 playtest: what changed and how to play

Branch `playtest/dec13`, from `feature/act1-rework-tidereach`. Four players, about 3 hours,
Act I and Act II.

## What changed

- **Sounds.** 146 files from the playtest pack are now in the game. They were installed only
  for keys the sound catalog knows, and never over a file the game already had (none clashed).
  - **Sound effects:**

    | Group | Files |
    |-------|-------|
    | Creatures | 53 |
    | Fire | 17 |
    | Weapons | 12 |
    | World | 12 |
    | Footsteps | 11 |
    | Water | 11 |
    | UI | 7 |
    | Earth | 6 |
    | Air | 5 |

  - **Music:**
    - New tracks: generic exploration, generic combat, Deepcut town, the Drowned Dig, and the Riverwyrm boss.
    - The Earth Golem boss track now has its file.
  - **Stings:**
    - The victory sting plays when an act ends (`world_act_complete`).
    - The defeat sting plays on a party wipe (`world_party_wipe`).
  - **Ambience:** Millbrook (town), Greenfields, Deepcut, the Windsteppe, River Lowlands and the
    Silent Shaft. The pack's "enemy testing" ambience became the Silent Shaft's (that map has gone).
  - **Credits:** every CC-BY and Pixabay work is in `CREDITS.md`. Nothing is non-commercial or
    share-alike.
- **Mix.**
  - **Levels:** sound effects at about −16 LUFS with peaks at or below −1 dBTP, UI 3 dB under,
    ambience about −26, music about −20 (older tracks brought to the same level).
  - **Trimming:**
    - One-shots have their leading silence trimmed.
    - Sound effects are cut to 3 s.
    - Exceptions: roars and aggro cries run to 6 s; level-up and mastered to 5 s.
  - **Loops:** music and ambience loops are crossfaded at the loop point, so they don't click.
  - **In a 4-player fight:**
    - Footsteps and steps sit 10 dB under casts, hurt cries 5 dB, and repeated hits 2 dB.
    - The music ducks under the Riverwyrm's, Brood-Mother's and Golem's big moments.
    - It stays down through a sting (10 s for a wipe, 18 s for an act's end).
- **Leveling.**
  - Every map now has a level band (table below).
  - Quest XP is retuned so a party of four is within about a level of each zone's band: about
    level 21 after 1-07 and 36 after 2-07.
  - The main quests alone still reach level 20 by the end of 1-07.
  - 1-06 now needs level 14 (was 15), and 1-07 needs 15 (was 16). Without this, the side quests
    were effectively required.
- **Checks (new tests):**
  - `tests/unit/test_quest_graph.gd`: every giver and hand-in can be reached, chains have no
    gaps or loops, both 2-06 branches lead to 2-07, every objective can be done with four
    players, map links work both ways, and every map has under 30 enemies.
  - `tests/integration/test_leveling_route.gd`: plays the route below as a party of four and
    solo, including kills on the way, and checks each hand-in against its zone's band.
  - `tests/integration/test_heartland_side_quests.gd`: plays Rowan's chain and Word to Hilda as
    a party of four.
  - `tests/unit/test_audio_content.gd`: every sound key's file loads, every music track loops,
    and every map's ambience resolves.
- **Merged:** Eloi's `perf/side-pc-frame-time` (see "The perf branch" at the end).

## Quest graph

```
ACT I (levels 10-20)
1-01 The Guild Comes to Millbrook  (Maren Voss, Millbrook fields)
  └─ 1-02 Applicants Wanted  (→ Warden Dorne, the Crossing)
       ├─ 1-03 Wells for the Windsteppe  (Dorne → Saran, Windsteppe)
       │    └─ side: The White Death  (Saran)
       └─ 1-04 Grain for Deepcut  (Guild Board → Steward Brann, Deepcut)
            ├─ side: Shift Bell  (Mine Board → Miner Ostrik)
            └─ 1-05 Beasts on the Farms  (Guild Board → Maren Voss)
1-03 + 1-04 + 1-05
  └─ 1-06 Recognition  (Dorne → Caedan, the Crossing)
       ├─ side: Pins on the Map  (Guild Board → Dorne)
       └─ 1-07 The Silent Shaft  (Caedan → Caedan in the shaft)  ENDS ACT I

ACT II (levels 20-36)
1-07
  └─ 2-01 Down the River  (Caedan → Factor Pell, Lunhaven)
       └─ 2-02 A House Divided  (Pell → Sela)
            └─ 2-03 The First Burn  (Sela → Headwoman Ilo, Weaverfall)
                 └─ 2-04 Jaguars at Night  (Ilo)
                      └─ 2-05 Beasts Follow the Smoke  (Ilo → Sela)
                           ├─ 2-06 Enforce the Deal  (Pell)        ┐ one or the other
                           └─ 2-06 Stand Firm  (Grandmother Ysel)  ┘ (each shuts the other out)
                                └─ 2-07 The Drowned Dig  (Sela; needs either 2-06)  ENDS ACT II

OLDER HEARTLAND SIDE QUESTS (Millbrook, level 12+, no prerequisites)
Word to Hilda  (Old Ottilie → Hilda)
Wolves at the Gate → The Bandit Camp → The Beast of Greenfields  (Captain Rowan)
Goblin Fetishes  (Old Ottilie)  ORPHANED: no Goblin Shaman spawns anywhere
```

- Every quest above was played start to finish through the game's own intents:
  - as a party of four from level 10;
  - solo for Act I;
  - both 2-06 branches, each leading into 2-07.
- In every case, rewards reached every hero, and the accept and complete sounds have files.
- The older Heartland quests can be reached and are meant to be in the game (they were raised to
  level 12 on 2026-12-09).
- **Goblin Fetishes** can be accepted but can't be finished: the Goblin Shamans that drop the
  fetishes were taken out of Greenfields in the 2026-11-17 map edit. It is left in, not deleted.
  To fix it, put a pair of shamans back somewhere, or take the quest off Old Ottilie.

## Zone level bands

| Map | Band | Map | Band |
|-----|------|-----|------|
| Millbrook | 10-16 | Black-water Run | 20-22 |
| The Crossing | 10-20 | Lunhaven (town) | 20-32 |
| Greenfields | 12-15 | River Lowlands | 22-25 |
| Windsteppe | 11-14 | Weaverfall (town) | 22-27 |
| Road to Deepcut | 12-15 | Canopy Walk | 25-28 |
| Deepcut | 13-16 | Moonwave Estuary | 27-30 |
| Silent Shaft | 16-20 | Moonwater Lagoon | 29-32 |
| | | Ark Landing (town) | 20-32 |
| | | Glowfen Ponds, Cleared Lands | 30-33 |
| | | The Drowned Dig | 32-36 |
| | | The Moon Tide | 35-36 |

## Leveling table

"Co-op" is a party of four on the route below (main quests, the three Act I side quests, and a
few kills on the way, as players would make). "Solo" is one Multiplayer-mode character (level 10)
on the same Act I route.

| Quest | Zone | Band | Min level (old → new) | XP old → new | Co-op accept → turn-in | Solo accept → turn-in |
|-------|------|------|-----------------------|--------------|------------------------|-----------------------|
| 1-01 | Millbrook | 10-16 | 10 | 350 → 500 | 10 → 11 | 10 → 11 |
| 1-02 | the Crossing | 10-20 | 10 | 300 → 600 | 11 → 11 | 11 → 11 |
| 1-03 | Windsteppe | 11-14 | 11 | 700 → 1000 | 11 → 13 | 11 → 13 |
| The White Death | Windsteppe | 11-14 | 12 | 500 → 200 | 13 → 14 | 13 → 14 |
| 1-04 | Road to Deepcut | 12-15 | 12 | 750 → 800 | 14 → 15 | 14 → 15 |
| Shift Bell | Deepcut | 13-16 | 13 | 550 → 250 | 15 → 16 | 15 → 16 |
| 1-05 | Millbrook | 10-16 | 12 | 700 → 500 | 16 → 17 | 16 → 17 |
| 1-06 | the Crossing | 10-20 | 15 → 14 | 700 → 1100 | 17 → 18 | 17 → 18 |
| Pins on the Map | the Crossing | 10-20 | 15 | 900 → 400 | 18 → 18 | 18 → 18 |
| 1-07 | Silent Shaft | 16-20 | 16 → 15 | 2600 → 2600 | 18 → 21 | 18 → 21 |
| 2-01 | Black-water Run | 20-22 | 20 | 2300 → 2100 | 21 → 23 | |
| 2-02 | Lunhaven | 20-32 | 21 | 2300 → 2100 | 23 → 23 | |
| 2-03 | River Lowlands | 22-25 | 22 | 3000 → 2700 | 23 → 25 | |
| 2-04 | Canopy Walk | 25-28 | 23 | 3900 → 3500 | 25 → 27 | |
| 2-05 | Moonwave Estuary | 27-30 | 25 | 4600 → 3900 | 27 → 30 | |
| 2-06 (either) | Cleared Lands / Lagoon | 29-33 | 28 | 4800 → 4100 | 30 → 32 | |
| 2-07 | The Drowned Dig | 32-36 | 31 | 6000 → 4800 | 32 → 36 | |

- **Main quests only, no side quests (co-op):** 1-04 13 → 14, 1-05 14 → 15, 1-06 15 → 16,
  1-07 16 → 20.
- **Fights cut short:** the scripted playthrough skips the travel kills. It still ends Act I at
  level 20 (solo and party) and Act II at 35.
- **Older side quests:** played after 1-04, they hand in at 13-16. They are a small buffer and
  not needed.

## Sounds still silent (304 of 457 keys)

| Group | Keys without a file |
|-------|---------------------|
| Creatures (mostly Tidereach enemies, hurt and step sounds) | 159 |
| Air | 35 |
| Fire | 26 |
| Footsteps (Tidereach terrains, mine floor, grey rock) | 22 |
| Water | 21 |
| Earth | 19 |
| Ambience | 13 |
| World | 9 |

- **Ambience missing:** the Crossing, Road to Deepcut, and every Tidereach map. Tidereach still
  has the water song.
- **World sounds missing:** dungeon enter, lift, way out, wipe respawn, the five loot rarities.
- **Pack files not installed** (no matching catalog key): `footstep_rocky_dirt`,
  `water_pulse_hit`, `water_ice_spikes_hit`. Water Pulse and Ice Spikes run on the water rules,
  so they never ask for a `_hit` sound.
- The full key list is in `AUDIO_SPEC.md`.

## Known issues

- **Solo-mode characters start at level 1 and can't take any quest** (Act I starts at 10, the
  older side quests at 12). Use Multiplayer characters for the playtest. Act Zero is still to come.
- **Goblin Fetishes is orphaned** (see the quest graph).
- **Full suite on this branch:** 1547 tests pass and 1 fails. The failure is
  `test_salamander_hound_is_a_fair_level_2_fight`: a level-2 starter beats the hound every time
  but loses 89% of its HP, against a target of 85% or less. It fails on the base branch too, and
  changing the target or the hound is a design call, so I left it.
- **Four other base-branch failures were stale tests**, now updated to the current design: tree
  item count 166, Moon Stance at 100, Fire Whip's drag, 14 Greenfields enemies.
- **Spiky sound effects:** some (claps, impacts) stop at the −1 dBTP ceiling before they reach
  −16 LUFS, so they play a little quieter than the rest.
- **Deepcut's ambience** is quieter than the others (about −32 LUFS: it is mostly drips).
- **The Tidereach water song** (an earlier upload) still loops with a gap. It wasn't changed,
  since the brief said not to touch shipped files.
- **Generic combat music:** every zone without its own combat track now plays it. Fights used to
  keep whatever was playing.

## A 3-hour route for 4 players

Make four **Multiplayer** characters (one per element). The host plays the opening; everyone
lands in Millbrook's fields at level 10.

| Time | Where | Do |
|------|-------|----|
| 0:00-0:20 | Millbrook | Opening fight. 1-01 (Maren Voss in the fields). Optional: Rowan's Wolves at the Gate. |
| 0:20-0:30 | the Crossing | 1-02: talk to Dorne. Take 1-03 from Dorne and 1-04 from the Guild Board. |
| 0:30-0:50 | Windsteppe (Millbrook's north-east side) | 1-03 escort and iron wolves; The White Death for Saran. |
| 0:50-1:10 | Road to Deepcut, Deepcut | 1-04 grain escort; Shift Bell from the Mine Board. |
| 1:10-1:25 | Guild Board → Millbrook | 1-05 Beasts on the Farms, handed in to Maren Voss. |
| 1:25-1:35 | the Crossing | 1-06 Recognition (Dorne → Caedan); take 1-07. |
| 1:35-2:05 | the Silent Shaft (Deepcut's mine) | Find Brann, the Brood-Mother (optional), the Earth Golem. End of Act I, back at the Crossing. **Break.** |
| 2:05-2:15 | the Crossing → Ark Landing → Lunhaven | 2-01 from Caedan; travel north-west into Tidereach. 2-02 in Lunhaven. |
| 2:15-2:35 | River Lowlands, Weaverfall | 2-03 pumps; 2-04 jaguars. |
| 2:35-2:50 | Moonwave Estuary | 2-05; pick a side: Enforce the Deal (Pell) or Stand Firm (Ysel). |
| 2:50-3:00+ | the Drowned Dig | 2-07, the Riverwyrm. End of Act II. |

Act II will likely run past 3 hours. If time is short, stop after 2-05 and save the Drowned Dig
for the next session. The dungeon needs 2-07 and a party of 3 or more (or the "dungeon testing"
switch in the Escape menu).

## The perf branch

`origin/perf/side-pc-frame-time` (3 commits: unvisited zones sleep from the start; the world
view remembers tile boxes, covering tiles and block lists) is merged.

- **Merge:** it applied cleanly. The only overlap was a decisions-log row in CLAUDE.md, where
  both rows were kept.
- **Tests on its own:** its full run failed the same 5 tests as the base branch and no others.
- **Tests after the merge:** the full suite on `playtest/dec13` with it merged passed 1547 of
  1548. The one failure is the hound balance target above.
- **Boot check:** the game boots headless with only the five known missing-icon warnings (the
  Legs items).
