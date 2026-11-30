"""Write a layered, tagged .aseprite file (RGBA) from PNG frames, for hand edits.

write_ase(path, width, height, layers, tags, duration_ms)
  layers: [(name, x_offset, [PIL RGBA frame or None for each frame])]  (all the same length)
  tags:   [(name, first_frame, last_frame)]
Format: https://github.com/aseprite/aseprite/blob/main/docs/ase-file-specs.md
"""
import struct, zlib

def _string(s):
    b = s.encode("utf-8")
    return struct.pack("<H", len(b)) + b

def _chunk(kind, data):
    return struct.pack("<IH", 6 + len(data), kind) + data

def _layer(name):
    # flags: visible | editable; normal layer; child level 0; blend normal; opacity 255
    return _chunk(0x2004, struct.pack("<HHHHHHB3x", 3, 0, 0, 0, 0, 0, 255) + _string(name))

def _cel(index, x, y, im):
    raw = im.tobytes()  # RGBA rows
    body = struct.pack("<HhhBHh5x", index, x, y, 255, 2, 0) + struct.pack("<HH", im.width, im.height) + zlib.compress(raw)
    return _chunk(0x2005, body)

def _tags(tags):
    body = struct.pack("<H8x", len(tags))
    for name, a, b in tags:
        body += struct.pack("<HHBH6x3Bx", a, b, 0, 0, 0, 0, 0) + _string(name)
    return _chunk(0x2018, body)

def _frame(chunks, duration):
    data = b"".join(chunks)
    n = len(chunks)
    return struct.pack("<IHHH2xI", 16 + len(data), 0xF1FA, n if n < 0xFFFF else 0xFFFF, duration, n) + data

def write_ase(path, width, height, layers, tags, duration_ms=100):
    nframes = len(layers[0][2])
    frames = []
    for f in range(nframes):
        chunks = []
        if f == 0:
            chunks += [_layer(name) for name, _, _ in layers]
            if tags:
                chunks.append(_tags(tags))
        for li, (_, xoff, ims) in enumerate(layers):
            im = ims[f]
            if im is None:
                continue
            im = im.convert("RGBA")
            bb = im.getbbox()
            if not bb:
                continue
            crop = im.crop(bb)
            chunks.append(_cel(li, xoff + bb[0], bb[1], crop))
        frames.append(_frame(chunks, duration_ms))
    body = b"".join(frames)
    header = struct.pack("<IHHHHHIHII", 128 + len(body), 0xA5E0, nframes, width, height, 32, 1, 100, 0, 0)
    header += struct.pack("<B3xHBBhhHH", 0, 0, 1, 1, 0, 0, 16, 16)
    header += b"\0" * (128 - len(header))
    with open(path, "wb") as fh:
        fh.write(header + body)
