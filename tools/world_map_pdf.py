"""World map PDF: every zone placed where its edges join it, drawn in the game's isometric
view (grid up = screen north-east), with names, sizes, regions, every link and every door.

  godot --headless --path . -s res://tools/dump_zone_links.gd -- zones.json
  python3 tools/world_map_pdf.py zones.json world_map.pdf

Zones are placed from Millbrook outward through their edges (the exact tile offsets the
game uses). A link whose other side disagrees, or a second path that puts a zone somewhere
else, is drawn in red and listed on page 2. Dungeons (reached by a door, not an edge) are
drawn beside the zone that holds their door, joined by a dashed line.
"""
import json
import sys
from collections import deque

from reportlab.lib import colors
from reportlab.lib.pagesizes import A2, landscape
from reportlab.pdfgen import canvas

SIDE_WORD = {(1, 0): "south-east", (-1, 0): "north-west", (0, 1): "south-west", (0, -1): "north-east"}
REGION_FILL = {
    "HEARTLAND": (0.55, 0.75, 0.42),
    "BEDRUN": (0.80, 0.55, 0.38),
    "VAEL": (0.70, 0.78, 0.86),
    "TIDEREACH": (0.36, 0.66, 0.62),
    "ASHKARA": (0.85, 0.45, 0.35),
}


def offset_of(a, b, edge):
    """Where zone b's origin sits relative to zone a's when a's edge leads to b."""
    sx, sy = edge["side"]
    off = edge["offset"]
    if (sx, sy) == (1, 0):
        return (a["w"], -off)
    if (sx, sy) == (-1, 0):
        return (-b["w"], -off)
    if (sx, sy) == (0, 1):
        return (-off, a["h"])
    return (-off, -b["h"])


def edge_cells(z, edge):
    """The tiles on z's side that this edge covers (its span, or the whole side)."""
    sx, sy = edge["side"]
    n = z["h"] if sx != 0 else z["w"]
    lo, hi = edge["span"]
    if lo < 0:
        lo, hi = 0, n - 1
    return sx, sy, lo, hi


def schematic_page(c, zones, problems, W, H, margin, pos):
    """Page 1: one box per map at its map's real place (the centre of page 2's layout),
    pushed apart only where boxes would overlap, with each link between the boxes and
    named by the side it leaves from."""
    def iso(gx, gy):
        return (gx - gy, (gx + gy) / 2.0)

    centre = {}
    for i, (ox, oy) in pos.items():
        z = zones[i]
        centre[i] = list(iso(ox + z["w"] / 2.0, oy + z["h"] / 2.0))
    # dungeons: out from their host, past the door
    for a, z in zones.items():
        for x in z["exits"]:
            b = x["to"]
            if b in zones and zones[b]["dungeon"] and b != a:
                dx, dy = iso(pos[a][0] + x["tile"][0], pos[a][1] + x["tile"][1])
                hx, hy = centre[a]
                vx, vy = dx - hx, dy - hy
                n = max(1e-6, (vx * vx + vy * vy) ** 0.5)
                centre[b] = [dx + vx / n * 45, dy + vy / n * 45]
    xs = [v[0] for v in centre.values()]
    ys = [v[1] for v in centre.values()]
    top = 110
    bw, bh = 165, 50
    sx = (W - 2 * margin - bw - 20) / max(1, max(xs) - min(xs))
    sy = (H - 2 * margin - top - bh - 60) / max(1, max(ys) - min(ys))
    k = min(sx, sy * 1.0)
    page = {i: [margin + bw / 2 + 10 + (v[0] - min(xs)) * k, (v[1] - min(ys)) * k] for i, v in centre.items()}
    # push overlapping boxes apart (page units, y down)
    ids = list(page)
    for _ in range(800):
        moved = False
        for ai in range(len(ids)):
            for bi in range(ai + 1, len(ids)):
                a, b = page[ids[ai]], page[ids[bi]]
                dx, dy = b[0] - a[0], b[1] - a[1]
                ox = (bw + 24) - abs(dx)
                oy = (bh + 30) - abs(dy)
                if ox > 0 and oy > 0:
                    moved = True
                    if ox / (bw + 24) < oy / (bh + 30):
                        d = ox / 2 * (1 if dx >= 0 else -1)
                        a[0] -= d; b[0] += d
                    else:
                        d = oy / 2 * (1 if dy >= 0 else -1)
                        a[1] -= d; b[1] += d
        if not moved:
            break
    px = [v[0] for v in page.values()]
    py = [v[1] for v in page.values()]
    fx = min(1.0, (W - 2 * margin - bw) / max(1, max(px) - min(px)))
    fy = min(1.0, (H - 2 * margin - top - bh - 50) / max(1, max(py) - min(py)))
    cell = {i: ((v[0] - min(px)) * fx, (v[1] - min(py)) * fy) for i, v in page.items()}

    def at(i):
        x, y = cell[i]
        return (margin + bw / 2 + x, H - margin - top - bh / 2 - y)

    c.setFont("Helvetica-Bold", 22)
    c.setFillColor(colors.black)
    c.drawString(margin, H - margin - 10, "Final Wars: how the maps connect today (feature/act1-rework-tidereach)")
    c.setFont("Helvetica", 11)
    c.drawString(margin, H - margin - 30, "One box per map. A line joins two maps you can walk between; the words near each end say which side of that map you leave by")
    c.drawString(margin, H - margin - 46, "(the game's screen directions: north-east = up-right). Dashed purple: a door (cave or mine) into a dungeon. Red line: the two maps' links disagree.")
    c.drawString(margin, H - margin - 62, "Boxes sit where their maps sit, nudged apart where they would overlap. Page 2 draws the maps at their real sizes and offsets; page 3 lists every link.")
    bad = set()
    for line in problems:
        for a in zones.values():
            for b in zones.values():
                if a is not b and line.startswith(a["name"]) and b["name"] in line:
                    bad.add(frozenset((a["id"], b["id"])))
    done = set()
    for a, z in zones.items():
        for e in z["edges"]:
            b = e["to"]
            if b not in zones:
                continue
            key = frozenset((a, b))
            pa, pb = at(a), at(b)
            if key not in done:
                done.add(key)
                c.setStrokeColor(colors.red if key in bad else colors.Color(0.15, 0.25, 0.7))
                c.setLineWidth(3)
                c.line(*pa, *pb)
    for i, z in zones.items():
        x, y = at(i)
        fill = REGION_FILL.get(z["region"], (0.7, 0.7, 0.7))
        c.setFillColor(colors.Color(*fill))
        c.setStrokeColor(colors.black)
        c.setLineWidth(1.2)
        if z["dungeon"]:
            c.setDash(4, 3)
        c.roundRect(x - bw / 2, y - bh / 2, bw, bh, 8, fill=1, stroke=1)
        c.setDash()
        c.setFillColor(colors.black)
        c.setFont("Helvetica-Bold", 12)
        c.drawCentredString(x, y + 8, z["name"])
        c.setFont("Helvetica", 8.5)
        c.drawCentredString(x, y - 4, "%s · %d×%d · %s" % (i, z["w"], z["h"], z["region"].title()))
        extra = []
        if z["dungeon"]:
            extra.append("dungeon")
        if z.get("respawn_zone"):
            extra.append("respawn: " + zones.get(z["respawn_zone"], {"name": z["respawn_zone"]})["name"])
        if extra:
            c.drawCentredString(x, y - 15, ", ".join(extra))
    for a, z in zones.items():
        for e in z["edges"]:
            b = e["to"]
            if b not in zones:
                continue
            pa, pb = at(a), at(b)
            t = 0.36
            lx, ly = pa[0] + (pb[0] - pa[0]) * t, pa[1] + (pb[1] - pa[1]) * t
            word = SIDE_WORD[tuple(e["side"])] + ("" if e["span"][0] < 0 else " (rows %d-%d)" % tuple(e["span"]))
            c.setFont("Helvetica", 9)
            w = c.stringWidth(word, "Helvetica", 9)
            c.setFillColor(colors.white)
            c.rect(lx - w / 2 - 2, ly - 3, w + 4, 11, fill=1, stroke=0)
            c.setFillColor(colors.Color(0.15, 0.25, 0.7))
            c.drawCentredString(lx, ly, word)
        for x in z["exits"]:
            b = x["to"]
            if not b or b == a or b not in zones:
                continue
            key = frozenset((a, b, "door"))
            if key in done:
                continue
            done.add(key)
            pa, pb = at(a), at(b)
            c.setStrokeColor(colors.Color(0.45, 0.1, 0.55))
            c.setLineWidth(2)
            c.setDash(6, 4)
            c.line(*pa, *pb)
            c.setDash()
            mx, my = (pa[0] + pb[0]) / 2, (pa[1] + pb[1]) / 2
            c.setFont("Helvetica-Oblique", 9)
            c.setFillColor(colors.Color(0.45, 0.1, 0.55))
            c.drawCentredString(mx, my + 4, "door at (%d, %d)" % tuple(x["tile"]))
    lx, ly = margin, margin + 10
    c.setFont("Helvetica", 10)
    for k, (name, col) in enumerate(REGION_FILL.items()):
        c.setFillColor(colors.Color(*col))
        c.setStrokeColor(colors.black)
        c.rect(lx + k * 130, ly, 14, 14, fill=1, stroke=1)
        c.setFillColor(colors.black)
        c.drawString(lx + k * 130 + 20, ly + 3, name.title())
    c.showPage()


def main(src, out):
    zones = {z["id"]: z for z in json.load(open(src))}
    pos = {}
    problems = []
    start = "town" if "town" in zones else next(iter(zones))
    for root in [start] + sorted(zones):
        if root in pos or zones[root]["dungeon"] or not zones[root]["edges"]:
            if root in pos or zones[root]["dungeon"]:
                continue
        if root in pos:
            continue
        if root != start and any(e for e in zones[root]["edges"]):
            # an island not reached from Millbrook: place it below everything
            pass
        if root != start:
            continue
        pos[root] = (0, 0)
        q = deque([root])
        while q:
            a = q.popleft()
            for e in zones[a]["edges"]:
                b = e["to"]
                if b not in zones:
                    problems.append("%s links to an unknown map '%s'." % (zones[a]["name"], b))
                    continue
                dx, dy = offset_of(zones[a], zones[b], e)
                want = (pos[a][0] + dx, pos[a][1] + dy)
                if b not in pos:
                    pos[b] = want
                    q.append(b)
                elif pos[b] != want:
                    problems.append("%s -> %s: this link puts %s at (%d, %d), another path at (%d, %d)."
                                    % (zones[a]["name"], zones[b]["name"], zones[b]["name"], want[0], want[1], pos[b][0], pos[b][1]))
    # the other side of each link must come back
    for a, z in zones.items():
        for e in z["edges"]:
            b = zones.get(e["to"])
            if b is None:
                continue
            back = [f for f in b["edges"] if f["to"] == a and tuple(f["side"]) == (-e["side"][0], -e["side"][1])]
            if not back:
                problems.append("%s's %s side leads to %s, but %s has no %s side back."
                                % (z["name"], SIDE_WORD[tuple(e["side"])], b["name"], b["name"], SIDE_WORD[(-e["side"][0], -e["side"][1])]))
            elif all(f["offset"] != -e["offset"] for f in back):
                problems.append("%s -> %s: offsets don't match (%d and %s)." % (z["name"], b["name"], e["offset"], [f["offset"] for f in back]))
    # dungeons and anything unplaced: beside the zone with a door to them
    doors = []
    for a, z in zones.items():
        for x in z["exits"]:
            if x["to"] and x["to"] != a and x["to"] in zones:
                doors.append((a, x["to"], x["tile"]))
    def rect(i, at):
        return (at[0], at[1], at[0] + zones[i]["w"], at[1] + zones[i]["h"])

    def hits(r, s, gap=0):
        return r[0] < s[2] + gap and s[0] < r[2] + gap and r[1] < s[3] + gap and s[1] < r[3] + gap

    # maps on the grid must not overlap
    grid_ids = sorted(pos)
    for n, a in enumerate(grid_ids):
        for b in grid_ids[n + 1:]:
            if hits(rect(a, pos[a]), rect(b, pos[b])):
                problems.append("%s and %s overlap on the grid." % (zones[a]["name"], zones[b]["name"]))
    unplaced = [i for i in zones if i not in pos]
    for i in unplaced:
        host = next((d[0] for d in doors if d[1] == i and d[0] in pos), None)
        if host is not None:
            # off the grid: the nearest free spot beside the zone with its door, clear of
            # every map already drawn (dungeons aren't on the grid; they only need a door)
            hx, hy = pos[host]
            free = None
            for ring in range(0, 400, 8):
                for dx, dy in [(1, -1), (-1, -1), (1, 1), (-1, 1), (1, 0), (0, -1), (-1, 0), (0, 1)]:
                    cand = (hx + dx * (zones[host]["w"] + 12 + ring), hy + dy * (zones[i]["h"] + 12 + ring))
                    if not any(hits(rect(i, cand), rect(k, p), 6) for k, p in pos.items()):
                        free = cand
                        break
                if free:
                    break
            pos[i] = free or (hx + zones[host]["w"] + 20, hy - zones[i]["h"] - 20)
        else:
            mx = max(p[0] + zones[k]["w"] for k, p in pos.items()) if pos else 0
            pos[i] = (mx + 30, 0)
            problems.append("%s is not joined to the rest by any edge or door." % zones[i]["name"])

    # iso projection (tile units): screen x = gx - gy, y = (gx + gy) / 2 (down)
    def iso(gx, gy):
        return (gx - gy, (gx + gy) / 2.0)

    pts = []
    for i, (ox, oy) in pos.items():
        z = zones[i]
        for cx, cy in [(0, 0), (z["w"], 0), (0, z["h"]), (z["w"], z["h"])]:
            pts.append(iso(ox + cx, oy + cy))
    minx = min(p[0] for p in pts)
    maxx = max(p[0] for p in pts)
    miny = min(p[1] for p in pts)
    maxy = max(p[1] for p in pts)
    W, H = landscape(A2)
    margin = 40
    title_h = 70
    scale = min((W - 2 * margin) / (maxx - minx), (H - 2 * margin - title_h) / (maxy - miny))

    def to_page(gx, gy):
        sx, sy = iso(gx, gy)
        return (margin + (sx - minx) * scale, H - margin - title_h - (sy - miny) * scale)

    c = canvas.Canvas(out, pagesize=(W, H))
    c.setTitle("Final Wars world map")
    schematic_page(c, zones, problems, W, H, margin, pos)
    c.setFont("Helvetica-Bold", 22)
    c.drawString(margin, H - margin - 10, "The maps at their real sizes, placed by the exact offsets of their edges (overlaps show where links collide)")
    c.setFont("Helvetica", 11)
    c.drawString(margin, H - margin - 30,
                 "Each map is drawn tile by tile (lighter = walkable, darker = blocked or water, blank = no tile). Blue bars: map edges that lead somewhere.")
    c.drawString(margin, H - margin - 46, "Dashed lines: doors (dungeon entrances). Red: links that disagree. Page 3 lists every link.")
    # tiles
    for i, (ox, oy) in pos.items():
        z = zones[i]
        base = REGION_FILL.get(z["region"], (0.7, 0.7, 0.7))
        step = 2 if z["w"] * z["h"] > 1500 else 1
        for y in range(0, z["h"], step):
            row = z["walk"][y] if y < len(z["walk"]) else ""
            hrow = z["heights"][y] if y < len(z["heights"]) else ""
            for x in range(0, z["w"], step):
                hch = hrow[x] if x < len(hrow) else " "
                if hch == " ":
                    continue
                walk = x < len(row) and row[x] != "#"
                h = int(hch) if hch.isdigit() else 0
                k = (0.85 + 0.05 * h) if walk else 0.5
                col = colors.Color(min(1, base[0] * k), min(1, base[1] * k), min(1, base[2] * k))
                c.setFillColor(col)
                c.setStrokeColor(col)
                p = c.beginPath()
                a = to_page(ox + x, oy + y)
                b = to_page(ox + x + step, oy + y)
                d = to_page(ox + x + step, oy + y + step)
                e = to_page(ox + x, oy + y + step)
                p.moveTo(*a); p.lineTo(*b); p.lineTo(*d); p.lineTo(*e); p.close()
                c.drawPath(p, fill=1, stroke=1)
        # outline
        c.setStrokeColor(colors.black)
        c.setLineWidth(1.2)
        p = c.beginPath()
        for k2, (cx, cy) in enumerate([(0, 0), (z["w"], 0), (z["w"], z["h"]), (0, z["h"])]):
            (p.moveTo if k2 == 0 else p.lineTo)(*to_page(ox + cx, oy + cy))
        p.close()
        c.setDash(4, 3) if z["dungeon"] else c.setDash()
        c.drawPath(p, fill=0, stroke=1)
        c.setDash()

    bad_pairs = set()
    for line in problems:
        for a in zones.values():
            if line.startswith(a["name"]):
                bad_pairs.add(a["id"])
    # edges
    for i, (ox, oy) in pos.items():
        z = zones[i]
        for e in z["edges"]:
            sx, sy, lo, hi = edge_cells(z, e)
            if (sx, sy) == (1, 0):
                p0, p1 = (ox + z["w"], oy + lo), (ox + z["w"], oy + hi + 1)
            elif (sx, sy) == (-1, 0):
                p0, p1 = (ox, oy + lo), (ox, oy + hi + 1)
            elif (sx, sy) == (0, 1):
                p0, p1 = (ox + lo, oy + z["h"]), (ox + hi + 1, oy + z["h"])
            else:
                p0, p1 = (ox + lo, oy), (ox + hi + 1, oy)
            b = zones.get(e["to"])
            want_ok = b is not None and e["to"] in pos and pos[e["to"]] == (ox + offset_of(z, b, e)[0], oy + offset_of(z, b, e)[1])
            c.setStrokeColor(colors.Color(0.1, 0.2, 0.9) if want_ok else colors.red)
            c.setLineWidth(4)
            c.line(*to_page(*p0), *to_page(*p1))
    # doors
    c.setFont("Helvetica-Oblique", 9)
    for a, b, tile in doors:
        if a not in pos or b not in pos:
            continue
        p0 = to_page(pos[a][0] + tile[0] + 0.5, pos[a][1] + tile[1] + 0.5)
        zb = zones[b]
        p1 = to_page(pos[b][0] + zb["w"] / 2, pos[b][1] + zb["h"] / 2)
        c.setStrokeColor(colors.Color(0.4, 0.1, 0.5))
        c.setLineWidth(1.5)
        c.setDash(5, 4)
        c.line(*p0, *p1)
        c.setDash()
        c.setFillColor(colors.Color(0.4, 0.1, 0.5))
        c.circle(*p0, 4, fill=1, stroke=0)
    # labels
    for i, (ox, oy) in pos.items():
        z = zones[i]
        cx, cy = to_page(ox + z["w"] / 2, oy + z["h"] / 2)
        name = z["name"] + ("  (dungeon)" if z["dungeon"] else "")
        sub = "%s · %d×%d · %s" % (z["id"], z["w"], z["h"], z["region"].title())
        c.setFont("Helvetica-Bold", 15)
        tw = c.stringWidth(name, "Helvetica-Bold", 15)
        c.setFillColor(colors.Color(1, 1, 1, alpha=0.8))
        c.roundRect(cx - tw / 2 - 5, cy - 16, tw + 10, 34, 4, fill=1, stroke=0)
        c.setFillColor(colors.black)
        c.drawCentredString(cx, cy + 3, name)
        c.setFont("Helvetica", 9)
        c.drawCentredString(cx, cy - 11, sub)
    # compass
    cx0, cy0 = W - margin - 70, margin + 70
    c.setStrokeColor(colors.black); c.setFillColor(colors.black); c.setLineWidth(1)
    c.setFont("Helvetica-Bold", 10)
    for (gx, gy), word in [((0, -1), "NE (grid up)"), ((1, 0), "SE (grid right)"), ((0, 1), "SW (grid down)"), ((-1, 0), "NW (grid left)")]:
        sx, sy = iso(gx, gy)
        ex, ey = cx0 + sx * 40, cy0 - sy * 40
        c.line(cx0, cy0, ex, ey)
        c.drawCentredString(cx0 + sx * 58, cy0 - sy * 58 - 3, word)
    c.showPage()

    # page 2: the links
    c.setFont("Helvetica-Bold", 18)
    y = H - margin
    c.drawString(margin, y, "Every link (as in the zone files)")
    y -= 28
    c.setFont("Helvetica", 11)
    for i in sorted(zones, key=lambda k: zones[k]["name"]):
        z = zones[i]
        lines = []
        for e in z["edges"]:
            b = zones.get(e["to"], {"name": e["to"]})
            span = "" if e["span"][0] < 0 else " (rows/columns %d–%d)" % tuple(e["span"])
            lines.append("%s side%s → %s (offset %+d)" % (SIDE_WORD[tuple(e["side"])], span, b["name"], e["offset"]))
        for x in z["exits"]:
            if x["to"] and x["to"] != i:
                lines.append("door at tile (%d, %d) → %s, arriving at (%d, %d)" % (x["tile"][0], x["tile"][1], zones.get(x["to"], {"name": x["to"]})["name"], x["to_tile"][0], x["to_tile"][1]))
        if z.get("respawn_zone"):
            lines.append("released heroes go to %s" % zones.get(z["respawn_zone"], {"name": z["respawn_zone"]})["name"])
        c.setFont("Helvetica-Bold", 11)
        c.drawString(margin, y, "%s (%s, %d×%d, %s)" % (z["name"], i, z["w"], z["h"], z["region"].title()))
        y -= 15
        c.setFont("Helvetica", 10)
        for l in lines or ["(no links)"]:
            c.drawString(margin + 18, y, l)
            y -= 13
        y -= 6
        if y < margin + 60:
            c.showPage(); y = H - margin; c.setFont("Helvetica", 11)
    y -= 10
    c.setFont("Helvetica-Bold", 14)
    c.setFillColor(colors.red if problems else colors.black)
    c.drawString(margin, y, "Links that disagree: %s" % ("none" if not problems else len(problems)))
    c.setFillColor(colors.black)
    y -= 18
    c.setFont("Helvetica", 10)
    for line in problems:
        c.drawString(margin + 18, y, line)
        y -= 13
    c.save()
    print("wrote", out, "; problems:", len(problems))
    for line in problems:
        print(" -", line)


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
