# Plan: the 2026-12-13 playtest

Goal: 4 players start at level 1 and finish Act I in about 2 hours. All four elements are
playable in both stances, the first stance refined like Fire's. Abilities unlock quest by
quest and improve fight by fight (a new Mastery system). No weapons: each element starts
with its own punch. Enemies keep their attack timings and get more HP or come in bigger
groups with lower damage.

Status: revised 2026-12-06; the Mastery system approved with the user's answers:
- the hold part of a button unlocks at rank 3 of its tap;
- Water starts with Water Whip (no Water punch); Ice uses Ice Punch;
- tree Mastery stays beside the ranks (both count for power and looks);
- the unlocks follow the final game: every ability built today is unlocked by the end of
  the game, so Act I unlocks only part of each element, from both stances (some of the
  second stance), and the rest waits for later acts.

## One job per system (approved 2026-12-06)

| System | Its one job | Comes from |
|---|---|---|
| Quest unlocks (new) | Which abilities you have | Quest hand-ins, by element |
| Ability rank 1-5 (new) | How good each ability is: power, cooldown, its hold part at rank 3, extras | Fights where it hit |
| Tree Mastery (kept) | A stat like Magic Attack: element-wide power, grander looks | Gear and item growth only |
| Gear + item growth | Your stats and build | Quest sets, drops, levels |
| Level | Turns gear into lasting stats; XP pacing | Kills, quests |

Removed for element abilities: scrolls, the learning slot, AP, Mastery Required,
prerequisites, Mastery on Learn, per-use Mastery. Removed: weapons and their trees.
Unchanged (in-fight choices): stats and their formula, potions, buffs, charges, passives,
Water's stance water, timing bars.

## The new Mastery system

- **Ranks:** each element ability has ranks 1 to 5. Rank 1 is the basic version.
- **Unlocks by quest:** a new character starts with its element's punch (Water: Water Whip)
  and one spell. Each quest handed in unlocks the next ability of the hero's element, from a
  table per element across the whole game; Act I's quests unlock a part of it, from both
  stances (a stance opens with its first unlocked ability).
- **Mastery by fight:** when a fight ends, each ability that hit an enemy in it gains
  points (1 per hit, at most 5 per ability per fight). Ranks at 10 / 30 / 60 / 100 points
  (to tune so a well-used ability reaches rank 3 or 4 by the end of Act I). The rank-ups
  are announced after the fight.
- **What a rank gives:** per ability, in its data. The default is +10% power and −5%
  cooldown per rank. Some ranks add something instead (a size, a charge, a longer burn),
  and the hold part of a button (Fireball on Fire Dart's button, Inferno on Burning
  Ground's) unlocks at rank 3 of the tap. Fire's and Air's looks grow with the rank, as
  they do with Mastery today.
- **Goes away for element abilities:** scrolls, the learning slot, AP and Mastery Required.
  Tree Mastery stays and still adds power and grander looks, beside the rank. Vendors and loot stop selling scrolls and weapons.
- **Shown:** rank pips on the wheel's squares, rank and points in the tooltip.
- **Saved** with the character (points per ability).

## Gantt

```mermaid
gantt
    dateFormat  YYYY-MM-DD
    axisFormat  %a %d
    section Systems
    Mastery design approved, enemy audit       :a1, 2026-12-06, 1d
    Mastery system, punches, no weapons        :s1, 2026-12-07, 1d
    Unlock table and rank data, all elements   :s2, 2026-12-11, 1d
    Enemy rework (HP or groups)                :s3, 2026-12-11, 1d
    section Elements
    Earth stance (Earth plan, cut)             :e2, 2026-12-08, 1d
    Water stance + Wet                         :e3, 2026-12-09, 1d
    Ice stance + Freeze; Air polish            :e4, 2026-12-10, 1d
    section Ship
    4-hero Act I run, balance, checklist, build :p1, 2026-12-12, 1d
    Playtest                                   :milestone, 2026-12-13, 0d
```

## Day by day

| Day | Work | You play |
|-----|------|----------|
| Sat 6 | Mastery system agreed. Audit: Act I enemies, groups and times-to-kill with 4 heroes. | |
| Sun 7 | Mastery system (ranks, points after fights, unlock on hand-in, wheel pips). Weapons removed from heroes, rewards and vendors. Starting moves: Earth Stone Fist, Air Wind Fists, Water Whip (Fire keeps its combo). | Evening: a new character, a few fights. |
| Mon 8 | Earth stance: Rock Throw in a line, Seismic Shout, Stone Skin shields; the rest kept as built. | Evening: Earth. |
| Tue 9 | Water stance: Whip on Square, Pulse, Jet held, Water Dash, Healing Rain; Wet on enemies and tiles. | |
| Wed 10 | Ice stance with the simplest spells (Frost Shard, Ice Slide, Frost Ring, Ice Prison) + Freeze and shatter. Air polish. | Evening: Water and Ice. |
| Thu 11 | Unlock table per element, rank data for every ability. Enemies: HP or bigger groups with lower damage, by zone. | |
| Fri 12 | Act I played through by 4 bots (the existing playthrough test) and by you from level 1; balance; checklist; Windows build; buffer. | Full run. |
| Sat 13 | Playtest. | |

## Cut first if late

1. Earth's Boulder Crush, Raise Pillar damage, Protection Wall, Earth shield ultimate (keep today's).
2. Water's Moon / Blood schemes (Tidal Resurgence stays the ultimate); Octopus Arms (already later).
3. Per-ability rank extras: every ability on the default +10% / −5%.
4. Air polish beyond bugs.
