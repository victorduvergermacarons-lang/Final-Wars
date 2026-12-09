"""One-off (2026-12-09, the 2026-12-08 playtest, branch pt/d2-abilities): Air Step (A03)
dashes 2.2 tiles (1.7, +29%); the Tornado (A10) spins what it catches 1.4 s (0.8), and
stuns bosses half that, 0.7 s (0.4). Patched as XML like water_physics_sheet.py.
Running it again changes nothing.

    python3 tools/once/pt_d2_abilities_sheet.py
    godot --headless --path . -s res://tools/import_ability_tree.gd
"""
import sys

sys.path.insert(0, "tools/once")
import water_physics_sheet as w  # noqa: E402

w.CHANGES = {
    "A03": {"Hitbox Range": "2.2",
            "Effect": "Dash 2.2 tiles the way you walk, passing through units. 3 charges, each back 3 s after use. Fills a wind charge."},
    "A10": {"Effect": "Gale stance, Circle held at least 1 s (its path shows while held, growing): a tornado starts a tile ahead and travels straight along your aim, 4 tiles at the shortest hold, its whole 13.5 tiles held 3 s more; enemies it catches are spun 1.4 s and thrown 1.5 tiles out, at most 3 times (bosses and large enemies are stunned 0.7 s instead); drag it with the mouse to steer it."},
}

if __name__ == "__main__":
    w.main()
