"""Cut the Vael gers (felt tents) out of the art draft WO-04-2.

Usage: python3 tools/once/make_vael_ger_art.py <WO-04-2.png> [--show]

WO-04-2 (art-drafts branch, art/WO-04/) draws four gers, one big and three
small, each on a little square of grass. The grass squares are cut away (the
zone's own ground shows under the tent) and each ger is saved trimmed to its
opaque box in assets/props/vael/:
  ger_big.png, ger_small_1.png (door, top left), ger_small_2.png (top right),
  ger_small_3.png (bottom left).
The Windsteppe's gers are ZoneDecor of kind GER with one of these as `art`.
"""
import os
import sys
from collections import deque

from PIL import Image

OUT = "assets/props/vael"
OUTLINE = (2, 1, 4, 255)


def components(im):
	W, H = im.size
	px = im.load()
	seen = set()
	comps = []
	for y in range(H):
		for x in range(W):
			if px[x, y][3] == 0 or (x, y) in seen:
				continue
			q = deque([(x, y)])
			seen.add((x, y))
			pts = []
			while q:
				p = q.popleft()
				pts.append(p)
				for d in ((1, 0), (-1, 0), (0, 1), (0, -1)):
					n = (p[0] + d[0], p[1] + d[1])
					if 0 <= n[0] < W and 0 <= n[1] < H and n not in seen and px[n][3] > 0:
						seen.add(n)
						q.append(n)
			comps.append(pts)
	comps.sort(key=len, reverse=True)
	return comps


def ground_kind(c):
	"""'grass', 'soil' (the plates' brown rim), 'dark' (outlines) or None (tent)."""
	r, g, b, a = c
	if a == 0:
		return "soil"
	if g > b + 25 and g >= r - 10:  # greens and yellow-greens
		return "grass"
	if r + g + b < 45:
		return "dark"
	if r > g and b < g * 0.7 and r + g + b < 330:
		return "soil"
	return None


# What a flood through the plate may step onto from each kind: grass never
# leads onto an outline, so the tent's own outline (which stands on the grass)
# stays, and the flood can't get through it into the door.
STEPS = {"soil": ("soil", "grass", "dark"), "dark": ("soil", "dark"), "grass": ("grass", "soil")}


def strip_plate(pts, im):
	"""Removes the plate: a flood from outside through grass, soil and the
	plate's outline, then small leftover specks (grass tufts, stakes)."""
	px = im.load()
	inside = set(pts)
	edge = deque()
	gone = set()
	for p in pts:
		if ground_kind(px[p]) not in ("soil", "dark"):
			continue
		if ground_kind(px[p]) == "dark" and not any(
				ground_kind(px[(p[0] + d[0], p[1] + d[1])]) in ("soil", "grass")
				for d in ((1, 0), (-1, 0), (0, 1), (0, -1))
				if (p[0] + d[0], p[1] + d[1]) in inside):
			continue  # the tent's own outline against the sky
		for d in ((1, 0), (-1, 0), (0, 1), (0, -1)):
			n = (p[0] + d[0], p[1] + d[1])
			if n not in inside:
				gone.add(p)
				edge.append(p)
				break
	def rim(q):
		"""Soil and outline count as the plate's rim only right beside grass or
		the empty outside (the rim is 1-3 pixels thick; the doors are wider)."""
		kind = ground_kind(px[q])
		if kind == "grass":
			return True
		r = 1 if kind == "dark" else 2
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				m = (q[0] + dx, q[1] + dy)
				if m not in inside or ground_kind(px[m]) == "grass":
					return True
		return False

	while edge:
		p = edge.popleft()
		k = ground_kind(px[p])
		for d in ((1, 0), (-1, 0), (0, 1), (0, -1)):
			n = (p[0] + d[0], p[1] + d[1])
			if n in inside and n not in gone and ground_kind(px[n]) in STEPS[k] and rim(n):
				gone.add(n)
				edge.append(n)
	keep = set(p for p in pts if p not in gone)
	# drop specks: pieces of fewer than 12 pixels
	out = set()
	seen = set()
	for p in keep:
		if p in seen:
			continue
		q = deque([p])
		seen.add(p)
		piece = []
		while q:
			c = q.popleft()
			piece.append(c)
			for d in ((1, 0), (-1, 0), (0, 1), (0, -1)):
				n = (c[0] + d[0], c[1] + d[1])
				if n in keep and n not in seen:
					seen.add(n)
					q.append(n)
		if len(piece) >= 12:
			out.update(piece)
	# where the grass touched the felt, close the outline with a dark pixel
	for p in list(gone):
		if ground_kind(px[p]) != "grass":
			continue
		for d in ((1, 0), (-1, 0), (0, 1), (0, -1)):
			n = (p[0] + d[0], p[1] + d[1])
			if n in out and ground_kind(px[n]) is None:
				px[p] = OUTLINE
				out.add(p)
				break
	return list(out)


def main():
	src = sys.argv[1]
	im = Image.open(src).convert("RGBA")
	comps = components(im)[:4]
	# biggest = big ger; the rest by position
	big = comps[0]
	small = sorted(comps[1:], key=lambda c: (min(p[1] for p in c) > 80, min(p[0] for p in c)))
	names = [("ger_big", big)] + [("ger_small_%d" % (i + 1), c) for i, c in enumerate(small)]
	os.makedirs(OUT, exist_ok=True)
	px = im.load()
	for name, pts in names:
		keep = strip_plate(pts, im)
		xs = [p[0] for p in keep]
		ys = [p[1] for p in keep]
		x0, y0, x1, y1 = min(xs), min(ys), max(xs) + 1, max(ys) + 1
		out = Image.new("RGBA", (x1 - x0, y1 - y0), (0, 0, 0, 0))
		o = out.load()
		for p in keep:
			o[p[0] - x0, p[1] - y0] = px[p]
		path = os.path.join(OUT, name + ".png")
		out.save(path)
		print(path, out.size)
		if "--show" in sys.argv:
			out.resize((out.size[0] * 4, out.size[1] * 4), Image.NEAREST).save(path + ".big.png")


if __name__ == "__main__":
	main()
