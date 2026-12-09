# One-off (kept for the record): writes the Act II quests (Tidereach, "The River Wars",
# levels 20-36): 2-01 to 2-07, with 2-06 a choice of two paths. Their lines are in
# content/dialogue/act2.json. Edit the .tres files directly now; running this again
# overwrites them. Uses make_act1_quests.py's writer.
# Usage: python3 tools/once/make_act2_quests.py <project>
import os, sys

root = sys.argv[1]
here = os.path.dirname(os.path.abspath(__file__))
src = open(os.path.join(here, "make_act1_quests.py")).read()
exec(compile(src[:src.index("\nquest(")], "make_act1_quests.py", "exec"))

POT = [("minor_health_potion", 2), ("minor_mana_potion", 2)]
Q = ["act2_01_down_the_river", "act2_02_a_house_divided", "act2_03_the_first_burn", "act2_04_jaguars_at_night",
     "act2_05_beasts_follow_the_smoke", "act2_06_enforce_the_deal", "act2_06_stand_firm", "act2_07_the_drowned_dig"]


def extra(qid, lines):
    """Adds fields make_act1_quests.py's writer doesn't know."""
    path = "%s/content/quests/%s.tres" % (root, qid)
    text = open(path).read().rstrip("\n") + "\n" + "\n".join(lines) + "\n"
    open(path, "w").write(text)


quest(Q[0], "2-01 Down the River", MAIN, "Black-water Run", "caedan_ashvale", [
    {"kind": "escort", "text": "Escort the Guild fleet down Black-water Run", "npc": "guild_fleet",
     "zone": "blackwater_run", "path": [(24, 2), (26, 8), (36, 16), (44, 22), (42, 30), (35, 37), (33, 46)]},
    {"kind": "reach", "text": "Lunhaven reached", "zone": "lunhaven", "tile": (31, 8), "radius": 3},
], 2300, 120, turn_in="guild_factor_pell", prereq=["act1_07_the_silent_shaft"], min_level=20, items=POT)

quest(Q[1], "2-02 A House Divided", MAIN, "Lunhaven", "guild_factor_pell", [
    {"kind": "talk", "text": "Hear Councillor Oru", "npc": "councillor_oru"},
    {"kind": "talk", "text": "Hear Elder Naia", "npc": "elder_naia"},
], 2300, 90, turn_in="sela", prereq=[Q[0]], min_level=21, items=POT)

quest(Q[2], "2-03 The First Burn", MAIN, "River Lowlands", "sela", [
    {"kind": "kill", "text": "Mire Slimes cleared off the pump line", "count": 5, "enemy": "mire_slime"},
    {"kind": "interact", "text": "Weaverfall's east pump started", "npc": "weaverfall_pump_1"},
    {"kind": "interact", "text": "Weaverfall's fall pump started", "npc": "weaverfall_pump_2"},
    {"kind": "interact", "text": "Weaverfall's south pump started", "npc": "weaverfall_pump_3"},
], 3000, 140, turn_in="headwoman_ilo", prereq=[Q[1]], min_level=22, items=POT)

quest(Q[3], "2-04 Jaguars at Night", MAIN, "Canopy Walk", "headwoman_ilo", [
    {"kind": "investigate", "text": "Claw marks examined at the pumps", "zone": "weaverfall",
     "spots": [(15, 18), (30, 21), (16, 37)]},
    {"kind": "kill", "text": "Jaguar Order warriors defeated", "count": 4, "enemy": "jaguar_warrior"},
    {"kind": "kill", "text": "Jaguar Order moonseers defeated", "count": 2, "enemy": "jaguar_moonseer"},
], 3900, 170, turn_in="headwoman_ilo", prereq=[Q[2]], min_level=23, items=POT)

quest(Q[4], "2-05 Beasts Follow the Smoke", MAIN, "Moonwave Estuary", "headwoman_ilo", [
    {"kind": "kill", "text": "Crown harpies driven off", "count": 4, "enemy": "crown_harpy"},
    {"kind": "kill", "text": "Moon jaguars driven off", "count": 4, "enemy": "moon_jaguar"},
    {"kind": "investigate", "text": "The wrecked steamboats examined", "zone": "moonwave_estuary",
     "spots": [(46, 23), (49, 46), (38, 14)]},
], 4600, 200, turn_in="sela", prereq=[Q[3]], min_level=25, items=POT)

quest(Q[5], "2-06 The Holdouts: Enforce the Deal", MAIN, "Moonwater Lagoon", "guild_factor_pell", [
    {"kind": "talk", "text": "Put the Guild's terms to Grandmother Ysel", "npc": "grandmother_ysel"},
    {"kind": "kill", "text": "Jaguar Order defenders at the lagoon broken", "count": 5, "enemy": "jaguar_warrior"},
    {"kind": "kill", "text": "Jaguar Order moonseers at the lagoon broken", "count": 2, "enemy": "jaguar_moonseer"},
], 4800, 240, turn_in="guild_factor_pell", prereq=[Q[4]], min_level=28, items=POT)

quest(Q[6], "2-06 The Holdouts: Stand Firm", MAIN, "The Cleared Lands", "grandmother_ysel", [
    {"kind": "kill", "text": "Sunburnt Tidecallers turned back", "count": 5, "enemy": "sunburnt_tidecaller"},
    {"kind": "talk", "text": "Tell Councillor Oru that Ark Landing stands", "npc": "councillor_oru"},
], 4800, 240, turn_in="grandmother_ysel", prereq=[Q[4]], min_level=28, items=POT)

quest(Q[7], "2-07 The Drowned Dig", MAIN, "The Drowned Dig", "sela", [
    {"kind": "reach", "text": "The Mother's Pool found", "zone": "drowned_dig", "tile": (50, 12), "radius": 4},
    {"kind": "kill", "text": "The Riverwyrm slain", "count": 1, "enemy": "riverwyrm"},
], 6000, 400, turn_in="sela", min_level=31, items=POT, flag="act2_complete", ends_act=2, return_zone="lunhaven")

extra(Q[5], ['excludes = Array[StringName]([&"%s"])' % Q[6]])
extra(Q[6], ['excludes = Array[StringName]([&"%s"])' % Q[5]])
extra(Q[7], ['prerequisites_any = Array[StringName]([&"%s", &"%s"])' % (Q[5], Q[6])])
print("wrote", len(Q), "quests")
