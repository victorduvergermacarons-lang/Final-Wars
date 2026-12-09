"""One-off (2026-12-09, playtest item 42): icons for the abilities and items that had
none, picked from the unused icons of the bought sheets (art-drafts branch, icons/sliced/).

    git archive -o /tmp/icons.tar origin/art-drafts icons   (then extract it)
    python3 tools/once/fill_icon_gaps.py <extracted>/icons/sliced
    godot --headless --path . --import
    python3 tools/once/link_item_icons.py        (points the item files at the new icons)
    python3 tools/once/fill_icon_cells.py        (the sheet's Icon column)
    godot --headless --path . -s res://tools/import_ability_tree.gd

What it makes (the same way as the first set, icons/README.md on art-drafts):
- Ability icons (33x33) copied from the spells sheet's unused icons, by element row.
  Air has no unused icons left: Wind's Grace and Suffocation take Lightning-row icons
  turned to the Air blue (like Air Blade and Wind Fists, 2026-12-06). Unbreakable
  Defense and Airflow reuse the icons of the abilities merged into them (E10 Fortress
  Stance, A08 Glide), which were unused since.
- Element set pieces and the Water Pouch (36x36) copied from the gear and items sheets,
  in each set's colours (Emberstitch red, Riverweave blue, Quarryman's tan, Breezecloth
  cream).
- Scrolls: the parchment scroll with the ability's icon set in (its middle 26 px,
  box-filtered to 14 px at (11, 10)); codices: the element's tome (13 px at (10, 7)).
  This reproduces the first set's scrolls pixel for pixel.
The five Legs items still have none (the sheets have no trousers).
"""
import colorsys
import os
import shutil
import sys

from PIL import Image

sys.path.insert(0, os.path.join(os.path.dirname(__file__), ".."))
from pull_icons import write_import  # noqa: E402

AB = "assets/icons/abilities/"
IT = "assets/icons/items/"

# ability id -> sliced spell (or "=<ID>" for a game icon already there)
ABILITIES = {
	"F22": "fire/fire_23",  # Scorch: a figure set alight
	"F23": "fire/fire_24",  # Overheat (Kindling Heart): a burning heart
	"E21": "earth/earth_17",  # Metal Shards: scattered shards
	"E22": "earth/earth_06",  # Metal Cable: a taut band
	"E23": "earth/earth_18",  # Boulder Crush: a boulder
	"E24": "earth/earth_15",  # Bedrock: solid rock
	"E25": "earth/earth_21",  # Stone Fist: a stone fist
	"E26": "earth/earth_24",  # Earth Leap: an arc
	"E27": "=E10",  # Unbreakable Defense (was Fortress Stance)
	"W24": "ice/ice_05",  # Ice Wall
	"W25": "ice/ice_13",  # Ice Slide: streaks
	"W26": "ice/ice_20",  # Frost Ring: a ring of ice
	"W27": "water/water_18",  # Water Dash: a rushing wave
	"W28": "water/water_01",  # Water Blessing: water bubbles
	"W29": "blood/blood_08",  # Life Extraction: a draining heart
	"W30": "ice/ice_18",  # Ice Punch: an ice strike
	"W31": "ice/ice_08",  # Freeze: a snowflake
	"W32": "ice/ice_22",  # Frost Breath: a frost blast
	"W33": "ice/ice_28",  # Ice Skating: a blade on ice
	"W34": "blood/blood_16",  # Blood Stance (Blood Moon Codex): a bleeding moon
	"A23": "~lightning/lightning_20",  # Wind's Grace: a wind rose
	"A25": "=A08",  # Airflow (Glide's flowing air)
	"A26": "~lightning/lightning_10",  # Suffocation: a figure in a whirl
}

ITEMS = {
	"emberstitch_gloves": "gear/gloves/gloves_18",
	"emberstitch_cap": "gear/headpiece/headpiece_18",
	"emberstitch_boots": "gear/boots/boots_17",
	"cinder_ring": "gear/ring/ring_26",
	"ashglass_pendant": "gear/amulet/amulet_34",
	"riverweave_gloves": "gear/gloves/gloves_16",
	"riverweave_hood": "gear/headpiece/headpiece_35",
	"riverweave_sandals": "gear/boots/boots_15",
	"tidestone_ring": "gear/ring/ring_16",
	"pearl_pendant": "gear/amulet/amulet_30",
	"quarrymans_gloves": "gear/gloves/gloves_28",
	"quarrymans_hood": "gear/headpiece/headpiece_48",
	"quarrymans_boots": "gear/boots/boots_33",
	"granite_ring": "gear/ring/ring_11",
	"bedrock_charm": "gear/amulet/amulet_12",
	"breezecloth_wraps": "gear/gloves/gloves_21",
	"breezecloth_hood": "gear/headpiece/headpiece_46",
	"breezecloth_shoes": "gear/boots/boots_20",
	"gale_ring": "gear/ring/ring_21",
	"feather_charm": "gear/amulet/amulet_24",
	"water_pouch": "items/misc/misc_56",
}

# scroll item -> ability it teaches; codices use their element's tome
SCROLLS = {
	"scorch_scroll": "F22", "kindling_heart_scroll": "F23",
	"shrapnel_scroll": "E21", "iron_cable_scroll": "E22", "boulder_crush_scroll": "E23",
	"bedrock_codex": "E24", "stone_fist_scroll": "E25", "earth_leap_scroll": "E26",
	"unbreakable_defense_scroll": "E27",
	"glacier_wall_scroll": "W24", "ice_slide_scroll": "W25", "frost_ring_scroll": "W26",
	"water_dash_scroll": "W27", "water_blessing_scroll": "W28", "life_extraction_codex": "W29",
	"ice_knuckles_scroll": "W30", "freeze_scroll": "W31", "frost_breath_scroll": "W32",
	"ice_skates_scroll": "W33", "blood_moon_codex": "W34",
	"gentle_wind_codex": "A23", "airflow_scroll": "A25", "suffocation_scroll": "A26",
	"wind_blade_scroll": "A22", "wind_fists_scroll": "A24",
}
# a scroll and a codex of the first set, as the blank to set the icon into
PARCHMENT = ("scroll_of_the_fireball", (11, 10), 14)
TOMES = {"F": "codex_of_the_zenith_sun", "W": "codex_of_returning_tides", "E": "tectonic_codex",
	"A": "eye_of_the_storm_codex"}
TOME_AT = ((10, 7), 13)


def to_air_blue(im):
	"""Turns the Lightning row's violets and cyans into the Air row's blue (hue 215)."""
	px = im.load()
	for y in range(im.size[1]):
		for x in range(im.size[0]):
			r, g, b, a = px[x, y]
			if a == 0:
				continue
			h, s, v = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
			if s < 0.15:
				continue
			h = 215 / 360
			r2, g2, b2 = colorsys.hsv_to_rgb(h, s, v)
			px[x, y] = (round(r2 * 255), round(g2 * 255), round(b2 * 255), a)
	return im


def save(im, path):
	im.save(path)
	write_import(path)
	print(path)


def main():
	src = sys.argv[1].rstrip("/") + "/"
	for aid, s in ABILITIES.items():
		out = AB + aid + ".png"
		if s.startswith("="):
			shutil.copyfile(AB + s[1:] + ".png", out)
			write_import(out)
			print(out)
			continue
		im = Image.open(src + "spells/" + s.lstrip("~") + ".png").convert("RGBA")
		if s.startswith("~"):
			im = to_air_blue(im)
		save(im, out)
	for iid, s in ITEMS.items():
		save(Image.open(src + s + ".png").convert("RGBA"), IT + iid + ".png")
	for iid, aid in SCROLLS.items():
		if os.path.exists(IT + iid + ".png"):
			continue
		if iid.endswith("_codex"):
			base, (at, n) = TOMES[aid[0]], TOME_AT
		else:
			base, at, n = PARCHMENT
		im = Image.open(IT + base + ".png").convert("RGBA")
		spell = Image.open(AB + aid + ".png").convert("RGBA").crop((3, 3, 29, 29)).resize((n, n), Image.BOX)
		im.paste(spell, at)
		save(im, IT + iid + ".png")


if __name__ == "__main__":
	main()
