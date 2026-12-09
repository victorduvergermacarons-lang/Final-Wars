"""One-off (2026-12-09, playtest item 42): fills the empty cells of the Abilities tab's
Icon column in design/Ability_Tree.xlsx for every ability whose
assets/icons/abilities/<ID>.png now exists. Patched as XML like add_icon_column.py
(the sheet's formulas keep their cached results); a cell already filled is left
alone. Then re-import:

    python3 tools/once/fill_icon_cells.py
    godot --headless --path . -s res://tools/import_ability_tree.gd
"""
import os
import re
import shutil
import tempfile
import zipfile
from xml.sax.saxutils import escape

SHEET = "design/Ability_Tree.xlsx"
ABILITIES = "xl/worksheets/sheet1.xml"


def col_letter(n):
	s = ""
	while n:
		n, r = divmod(n - 1, 26)
		s = chr(65 + r) + s
	return s


def col_number(ref):
	n = 0
	for ch in ref:
		n = n * 26 + ord(ch) - 64
	return n


def main():
	z = zipfile.ZipFile(SHEET)
	files = {n: z.read(n) for n in z.namelist()}
	z.close()
	shared = re.findall(r"<si>(.*?)</si>", files.get("xl/sharedStrings.xml", b"").decode(), re.S)
	texts = ["".join(re.findall(r"<t[^>]*>(.*?)</t>", s, re.S)) for s in shared]
	xml = files[ABILITIES].decode()

	def cell_text(c):
		v = re.search(r"<v>(.*?)</v>", c)
		if 't="s"' in c and v:
			return texts[int(v.group(1))]
		t = re.search(r"<t[^>]*>(.*?)</t>", c, re.S)
		return t.group(1) if t else (v.group(1) if v else "")

	header = re.search(r'<row r="1".*?</row>', xml, re.S).group(0)
	icon_col = None
	for c in re.findall(r'<c r="[A-Z]+1"[^>]*?(?:/>|>.*?</c>)', header, re.S):
		if cell_text(c).strip() == "Icon":
			icon_col = re.search(r'<c r="([A-Z]+)1"', c).group(1)
	if icon_col is None:
		raise SystemExit("no Icon column")
	icon_n = col_number(icon_col)
	done = []
	for row in re.findall(r'<row r="\d+".*?</row>', xml, re.S):
		n = re.search(r'<row r="(\d+)"', row).group(1)
		if n == "1":
			continue
		first = re.search(rf'<c r="A{n}"[^>]*?(?:/>|>.*?</c>)', row, re.S)
		rid = cell_text(first.group(0)).strip() if first else ""
		path = f"assets/icons/abilities/{rid}.png"
		if not rid or not os.path.exists(path):
			continue
		cells = re.findall(rf'<c r="[A-Z]+{n}"[^>]*?(?:/>|>.*?</c>)', row, re.S)
		existing = [c for c in cells if re.match(rf'<c r="{icon_col}{n}"', c)]
		if existing and cell_text(existing[0]).strip() != "":
			continue
		style = None
		for c in cells:
			m = re.match(rf'<c r="([A-Z]+){n}"[^>]*?s="(\d+)"', c)
			if m and col_number(m.group(1)) < icon_n:
				style = m.group(2)
		st = f' s="{style}"' if style else ""
		cell = f'<c r="{icon_col}{n}"{st} t="inlineStr"><is><t>{escape(path)}</t></is></c>'
		if existing:
			new_row = row.replace(existing[0], cell, 1)
		else:
			after = [c for c in cells if col_number(re.match(r'<c r="([A-Z]+)', c).group(1)) > icon_n]
			new_row = row.replace(after[0], cell + after[0], 1) if after else row.replace("</row>", cell + "</row>")
		xml = xml.replace(row, new_row, 1)
		done.append(rid)
	files[ABILITIES] = xml.encode()
	tmp = tempfile.mktemp(suffix=".xlsx")
	with zipfile.ZipFile(tmp, "w", zipfile.ZIP_DEFLATED) as out:
		for name, data in files.items():
			out.writestr(name, data)
	shutil.move(tmp, SHEET)
	print("icons filled:", ", ".join(done) if done else "none")


if __name__ == "__main__":
	main()
