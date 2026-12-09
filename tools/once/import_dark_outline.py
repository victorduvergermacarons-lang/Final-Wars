"""Imports the dark-outline creature sheets (playtest 2026-12-08, item 25).

The user's "New Creatures and Hero" artifact draws every creature twice: as the
game had it, and with the hero's dark outline (its `outline/` folder). The user
copies the outlined sheets to `assets/creatures/_dark_outline/`:

    _dark_outline/README.txt          which short name is which creature
    _dark_outline/<name>-<anim>.png    shadowed sheets (the game's `sheets`)
    _dark_outline/no_shadow/<name>-<anim>.png   shadowless (`flash_sheets`)

This script moves each sheet into its creature's folder, laid out like
`assets/creatures/old_grizzlehide/v2/`:

    assets/creatures/<creature>/dark_outline/<prefix>-<anim>.png
    assets/creatures/<creature>/dark_outline/no_shadow/<prefix>-<anim>.png

checks each against the creature's art data (frame size, number of rows, frames
per animation against the sheet it replaces, where the feet stand), and points
every `content/creatures/*_art.tres` that used the old sheet at the new one. An
animation the art doesn't have yet (the bear's "maul") is added to `sheets` and
`flash_sheets`. The old sheets stay on disk (delete them once the new ones are
approved). A sheet that fails a check is skipped, and the art keeps its old one.

Usage (from the repository root):

    python3 tools/once/import_dark_outline.py [SRC] [--dry-run] [--keep]

    SRC        default assets/creatures/_dark_outline
    --dry-run  only print what it would do
    --keep     copy instead of move (leave SRC as it is)

Then: `godot --headless --path . --import` (Godot writes the .import files), and
run tests/unit/test_creature_art_sheets.gd.

Names: the README's lines `<name> = <creature>` (also `:` or `-`) are read; the
names below are known already (the README in the user's message: grizz = Old
Grizzlehide, golem = Earth Golem, wyrm = Burrowing / Hollowed Wyrm, slime /
slimem / slimes = Mire Slime sizes). Another name is matched to an enemy by its
display name (content/enemies/*.tres) and goes to that enemy's art folder.
"""
import glob, os, re, shutil, sys

from PIL import Image

ROOT = os.path.normpath(os.path.join(os.path.dirname(__file__), "..", ".."))
CREATURES = os.path.join(ROOT, "assets", "creatures")
ARTS = os.path.join(ROOT, "content", "creatures")
ENEMIES = os.path.join(ROOT, "content", "enemies")
EIGHT_ROWS = ["sw", "se", "nw", "ne", "s", "e", "n", "w"]

# name -> folder under assets/creatures, file prefix, art files, anim renames.
KNOWN = {
    "grizz": {"folder": "old_grizzlehide", "prefix": "old_grizzlehide",
              "arts": ["old_grizzlehide_art"]},
    "golem": {"folder": "earth_golem", "prefix": "golem", "arts": ["earth_golem_art"]},
    "wyrm": {"folder": "burrowing_wyrm", "prefix": "wyrm",
             "arts": ["burrowing_wyrm_art", "hollowed_wyrm_art"]},
    "slime": {"folder": "mire_slime", "prefix": "mire_slime", "arts": ["mire_slime_art"],
              "anims": {"roam": "run", "attack": "lash"}},
    # The 35% slime is the game's slimelet (32x32 frames).
    "slimes": {"folder": "mire_slimelet", "prefix": "mire_slimelet", "arts": ["mire_slimelet_art"],
               "anims": {"roam": "run", "attack": "lash"}},
    # The 55% split slime: no enemy is that size today.
    "slimem": None,
}


def read_readme(src):
    names = {}
    path = os.path.join(src, "README.txt")
    if not os.path.exists(path):
        return names
    for line in open(path, encoding="utf-8", errors="replace"):
        m = re.match(r"\s*([A-Za-z0-9_]+)\s*(?:=|:|-|–)\s*(.+?)\s*$", line)
        if m:
            names[m.group(1).lower()] = m.group(2)
    return names


def enemy_arts():
    """display name (lower case) -> art file name, for enemies with art."""
    out = {}
    for f in glob.glob(os.path.join(ENEMIES, "*.tres")):
        s = open(f, encoding="utf-8").read()
        name = re.search(r'^display_name = "([^"]*)"', s, re.M)
        art = re.search(r'path="res://content/creatures/([a-z0-9_]+)\.tres"', s)
        if name and art:
            out[name.group(1).lower()] = art.group(1)
    return out


def guess(name, label, arts_by_name):
    """A creature for a README name nobody listed in KNOWN: by display name."""
    for part in re.split(r"[/,;]| or | and ", label.lower()):
        part = part.strip(" .()")
        for display, art in arts_by_name.items():
            if part and (part == display or part in display):
                tres = parse_art(art)
                first = next(iter(tres["paths"].values()), "")
                folder = first.split("/")[2] if first.count("/") >= 3 else art.replace("_art", "")
                prefix = os.path.basename(first).split("-")[0] if first else folder
                return {"folder": folder, "prefix": prefix, "arts": [art]}
    return None


def parse_art(art):
    path = os.path.join(ARTS, art + ".tres")
    s = open(path, encoding="utf-8").read()
    ext = {m.group(2): m.group(1) for m in re.finditer(
        r'\[ext_resource type="Texture2D" path="res://([^"]+)" id="([^"]+)"\]', s)}
    def block(key):
        m = re.search(r"^%s = \{\n(.*?)\n?\}" % key, s, re.M | re.S)
        out = {}
        if m:
            for e in re.finditer(r'"([^"]+)": ExtResource\("([^"]+)"\)', m.group(1)):
                out[e.group(1)] = e.group(2)
        return out
    fs = re.search(r"frame_size = Vector2i\((\d+), (\d+)\)", s)
    rows = re.search(r"^rows = PackedStringArray\((.*)\)", s, re.M)
    feet = re.search(r"^feet = Vector2\(([\d.]+), ([\d.]+)\)", s, re.M)
    sheets = block("sheets")
    return {
        "path": path, "text": s, "ext": ext, "sheets": sheets, "flash": block("flash_sheets"),
        "frame": (int(fs.group(1)), int(fs.group(2))) if fs else (64, 64),
        "rows": re.findall(r'"([a-z]+)"', rows.group(1)) if rows else ["sw", "se", "nw", "ne"],
        "feet": (float(feet.group(1)), float(feet.group(2))) if feet else (32.0, 46.0),
        "paths": {a: ext.get(i, "") for a, i in sheets.items()},
    }


def bottom_of_first_frame(img, fw, fh):
    """The lowest opaque row of frame 0 in the first row (where the feet stand)."""
    box = img.crop((0, 0, fw, fh)).getbbox()
    return box[3] if box else None


def check(new_path, art, anim, problems, notes):
    img = Image.open(new_path)
    fw, fh = art["frame"]
    w, h = img.size
    if w % fw or h % fh:
        problems.append("%s: %dx%d is not a whole number of %dx%d frames" % (new_path, w, h, fw, fh))
        return None
    rows = h // fh
    if rows not in (len(art["rows"]), 8):
        problems.append("%s: %d rows, the art has %d" % (new_path, rows, len(art["rows"])))
        return None
    old = art["paths"].get(anim, "")
    if old and os.path.exists(os.path.join(ROOT, old)):
        o = Image.open(os.path.join(ROOT, old))
        if o.size[0] // fw != w // fw:
            notes.append("%s: %d frames, the old sheet had %d (check fps and hit frames)"
                         % (anim, w // fw, o.size[0] // fw))
        a, b = bottom_of_first_frame(o, fw, fh), bottom_of_first_frame(img, fw, fh)
        if a is not None and b is not None and abs(a - b) > 2:
            notes.append("%s: the body's lowest pixel moved %+d px (feet at %s)" % (anim, b - a, art["feet"]))
    return rows


def set_texture(text, ext_id, res_path):
    return re.sub(r'(\[ext_resource type="Texture2D" path=")res://[^"]+(" id="%s"\])' % re.escape(ext_id),
                  r"\g<1>res://%s\g<2>" % res_path, text)


def add_entry(text, key, anim, ext_id, res_path):
    line = '[ext_resource type="Texture2D" path="res://%s" id="%s"]\n' % (res_path, ext_id)
    if ('id="%s"]' % ext_id) not in text:
        last = list(re.finditer(r"^\[ext_resource [^\n]*\]\n", text, re.M))[-1]
        text = text[:last.end()] + line + text[last.end():]
    m = re.search(r"^%s = \{\n" % key, text, re.M)
    if m:
        close = text.index("\n}", m.end() - 1)
        body = text[m.end():close]
        sep = ",\n" if body.strip() else ""
        text = text[:close] + sep + '"%s": ExtResource("%s")' % (anim, ext_id) + text[close:]
    return text


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    dry = "--dry-run" in sys.argv
    keep = "--keep" in sys.argv
    src = os.path.abspath(args[0] if args else os.path.join(CREATURES, "_dark_outline"))
    if not os.path.isdir(src):
        sys.exit("No folder %s: copy the dark-outline sheets there first." % src)
    readme = read_readme(src)
    arts_by_name = enemy_arts()
    files = sorted(glob.glob(os.path.join(src, "*-*.png")))
    if not files:
        sys.exit("No <name>-<anim>.png sheets in %s." % src)
    by_name = {}
    for f in files:
        name, anim = os.path.basename(f)[:-4].split("-", 1)
        by_name.setdefault(name.lower(), []).append((anim, f))
    edits = {}  # art -> text
    problems, report = [], []
    for name, sheets in sorted(by_name.items()):
        spec = KNOWN.get(name, "?")
        if spec == "?":
            spec = guess(name, readme.get(name, name), arts_by_name)
        if spec is None:
            report.append("%s: no creature in the game uses it (skipped)" % name)
            continue
        out_dir = os.path.join(CREATURES, spec["folder"], "dark_outline")
        for art_name in spec["arts"]:
            art = parse_art(art_name)
            art["text"] = edits.get(art_name, art["text"])
            notes, rows_seen = [], set()
            for anim, f in sheets:
                game_anim = spec.get("anims", {}).get(anim, anim)
                shadowless = os.path.join(src, "no_shadow", os.path.basename(f))
                rows = check(f, art, game_anim, problems, notes)
                if rows is None:
                    continue
                if os.path.exists(shadowless) and check(shadowless, art, game_anim, problems, []) is None:
                    continue
                rows_seen.add(rows)
                rel = "assets/creatures/%s/dark_outline/%s-%s.png" % (spec["folder"], spec["prefix"], game_anim)
                rel_f = "assets/creatures/%s/dark_outline/no_shadow/%s-%s.png" % (spec["folder"], spec["prefix"], game_anim)
                if not os.path.exists(shadowless):
                    notes.append("%s: no no_shadow sheet; the flash uses the shadowed one" % anim)
                    rel_f = rel
                t = art["text"]
                for key, rel_path, table in (("sheets", rel, art["sheets"]), ("flash_sheets", rel_f, art["flash"])):
                    if game_anim in table:
                        t = set_texture(t, table[game_anim], rel_path)
                    else:
                        t = add_entry(t, key, game_anim, "do_%s%s" % ("f" if key == "flash_sheets" else "", game_anim), rel_path)
                art["text"] = t
                report.append("%s %s -> %s (%s)" % (name, anim, rel, art_name))
            if len(rows_seen) == 1 and 8 in rows_seen and len(art["rows"]) != 8:
                art["text"] = re.sub(r"^rows = PackedStringArray\(.*\)$",
                                     "rows = PackedStringArray(%s)" % ", ".join('"%s"' % r for r in EIGHT_ROWS),
                                     art["text"], flags=re.M)
                notes.append("rows: 4 -> 8 (the new sheets have eight facings)")
            edits[art_name] = art["text"]
            report.extend("  %s: %s" % (art_name, n) for n in notes)
        if dry:
            continue
        os.makedirs(os.path.join(out_dir, "no_shadow"), exist_ok=True)
        for anim, f in sheets:
            game_anim = spec.get("anims", {}).get(anim, anim)
            pairs = [(f, os.path.join(out_dir, "%s-%s.png" % (spec["prefix"], game_anim)))]
            ns = os.path.join(src, "no_shadow", os.path.basename(f))
            if os.path.exists(ns):
                pairs.append((ns, os.path.join(out_dir, "no_shadow", "%s-%s.png" % (spec["prefix"], game_anim))))
            for a, b in pairs:
                if any(a in p for p in problems):
                    continue
                (shutil.copyfile if keep else shutil.move)(a, b)
    print("\n".join(report))
    if problems:
        print("\nSkipped (the art keeps its old sheet):\n  " + "\n  ".join(problems))
    if dry:
        print("\n(dry run: nothing changed)")
        return
    for art_name, text in edits.items():
        open(os.path.join(ARTS, art_name + ".tres"), "w", encoding="utf-8").write(text)
    print("\nNow run: godot --headless --path . --import")


if __name__ == "__main__":
    main()
