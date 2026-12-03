class_name GifWriter
extends RefCounted
## Writes looping animated GIFs (for the review pages: every loop, the turn and
## the transition tests). Frames are opaque images of one size with at most 255
## colours (sprites over a flat background); more colours are snapped to the
## nearest already used.


static func save(path: String, frames: Array, delays_cs: PackedInt32Array) -> Error:
	if frames.is_empty():
		return ERR_INVALID_PARAMETER
	var w: int = (frames[0] as Image).get_width()
	var h: int = (frames[0] as Image).get_height()
	# Palette of every colour used (first come, first served; max 256).
	var pal := {}
	var colours := PackedInt32Array()
	var indexed: Array = []
	for f in frames:
		var img: Image = f
		img.convert(Image.FORMAT_RGBA8)
		var data := img.get_data()
		var idx := PackedByteArray()
		idx.resize(w * h)
		for i in w * h:
			var c := (data[i * 4] << 16) | (data[i * 4 + 1] << 8) | data[i * 4 + 2]
			var k: int = pal.get(c, -1)
			if k < 0:
				if colours.size() < 256:
					k = colours.size()
					pal[c] = k
					colours.append(c)
				else:
					k = _nearest(colours, c)
					pal[c] = k
			idx[i] = k
		indexed.append(idx)
	var out := PackedByteArray()
	out.append_array("GIF89a".to_ascii_buffer())
	_word(out, w)
	_word(out, h)
	out.append(0xF7) # global colour table, 256 entries
	out.append(0)
	out.append(0)
	for i in 256:
		var c := colours[i] if i < colours.size() else 0
		out.append((c >> 16) & 0xFF)
		out.append((c >> 8) & 0xFF)
		out.append(c & 0xFF)
	# Loop forever.
	out.append_array(PackedByteArray([0x21, 0xFF, 0x0B]))
	out.append_array("NETSCAPE2.0".to_ascii_buffer())
	out.append_array(PackedByteArray([0x03, 0x01, 0x00, 0x00, 0x00]))
	for fi in indexed.size():
		var delay := delays_cs[fi] if fi < delays_cs.size() else 10
		out.append_array(PackedByteArray([0x21, 0xF9, 0x04, 0x04]))
		_word(out, delay)
		out.append_array(PackedByteArray([0x00, 0x00]))
		out.append(0x2C)
		_word(out, 0)
		_word(out, 0)
		_word(out, w)
		_word(out, h)
		out.append(0)
		out.append(8) # minimum code size
		var lzw := _lzw(indexed[fi])
		var o := 0
		while o < lzw.size():
			var n := mini(255, lzw.size() - o)
			out.append(n)
			out.append_array(lzw.slice(o, o + n))
			o += n
		out.append(0)
	out.append(0x3B)
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_buffer(out)
	f.close()
	return OK


static func _nearest(colours: PackedInt32Array, c: int) -> int:
	var best := 0
	var bd := 1 << 30
	for i in colours.size():
		var o := colours[i]
		var dr := ((o >> 16) & 0xFF) - ((c >> 16) & 0xFF)
		var dg := ((o >> 8) & 0xFF) - ((c >> 8) & 0xFF)
		var db := (o & 0xFF) - (c & 0xFF)
		var d := dr * dr + dg * dg + db * db
		if d < bd:
			bd = d
			best = i
	return best


## GIF LZW (8-bit codes, variable width up to 12 bits).
static func _lzw(idx: PackedByteArray) -> PackedByteArray:
	var clear := 256
	var eoi := 257
	var out := PackedByteArray()
	var bitbuf := 0
	var bitcount := 0
	var size := 9
	var next := 258
	var dict := {}
	var codes := PackedInt32Array()
	var widths := PackedInt32Array()
	codes.append(clear)
	widths.append(size)
	if idx.is_empty():
		codes.append(eoi)
		widths.append(size)
	else:
		var prefix := int(idx[0])
		for i in range(1, idx.size()):
			var k := int(idx[i])
			var key := (prefix << 8) | k
			if dict.has(key):
				prefix = dict[key]
				continue
			codes.append(prefix)
			widths.append(size)
			if next < 4096:
				dict[key] = next
				next += 1
				if next > (1 << size) and size < 12:
					size += 1
			else:
				codes.append(clear)
				widths.append(size)
				dict.clear()
				next = 258
				size = 9
			prefix = k
		codes.append(prefix)
		widths.append(size)
		codes.append(eoi)
		widths.append(size)
	for i in codes.size():
		bitbuf |= codes[i] << bitcount
		bitcount += widths[i]
		while bitcount >= 8:
			out.append(bitbuf & 0xFF)
			bitbuf >>= 8
			bitcount -= 8
	if bitcount > 0:
		out.append(bitbuf & 0xFF)
	return out


static func _word(b: PackedByteArray, v: int) -> void:
	b.append(v & 0xFF)
	b.append((v >> 8) & 0xFF)
