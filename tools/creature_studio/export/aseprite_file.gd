class_name AsepriteFile
extends RefCounted
## Writes and reads .aseprite files (RGBA): one layer per facing, one tag per
## animation, frames in order, like art/TR-03/swamp_alligator.aseprite. Only
## what the creature tool needs: layers, compressed image cels, tags, durations.
## Format: https://github.com/aseprite/aseprite/blob/main/docs/ase-file-specs.md

## Layers bottom to top: [{"name": String, "visible": bool}]
var layers: Array = []
## Tags: [{"name", "from", "to"}]
var tags: Array = []
## Per frame: {"duration_ms": int, "cels": {layer index: Image}} (images of the canvas size)
var frames: Array = []
var width := 64
var height := 64


# --- Writing -------------------------------------------------------------------

func save(path: String) -> Error:
	var body := PackedByteArray()
	for fi in frames.size():
		body.append_array(_frame_bytes(fi))
	var out := PackedByteArray()
	_dword(out, 128 + body.size())
	_word(out, 0xA5E0)
	_word(out, frames.size())
	_word(out, width)
	_word(out, height)
	_word(out, 32)
	_dword(out, 1)
	_word(out, 100)
	_dword(out, 0)
	_dword(out, 0)
	out.append(0) # transparent index
	out.append_array(PackedByteArray([0, 0, 0]))
	_word(out, 0) # colours
	out.append(1) # pixel width
	out.append(1) # pixel height
	_word(out, 0)
	_word(out, 0)
	_word(out, 16)
	_word(out, 16)
	var pad := PackedByteArray()
	pad.resize(84)
	out.append_array(pad)
	out.append_array(body)
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_buffer(out)
	f.close()
	return OK


func _frame_bytes(fi: int) -> PackedByteArray:
	var chunks: Array = []
	if fi == 0:
		for l in layers:
			chunks.append(_layer_chunk(l))
		if not tags.is_empty():
			chunks.append(_tags_chunk())
	var fr: Dictionary = frames[fi]
	var cels: Dictionary = fr.cels
	var keys := cels.keys()
	keys.sort()
	for li in keys:
		var c := _cel_chunk(int(li), cels[li])
		if not c.is_empty():
			chunks.append(c)
	var data := PackedByteArray()
	for c in chunks:
		data.append_array(c)
	var out := PackedByteArray()
	_dword(out, 16 + data.size())
	_word(out, 0xF1FA)
	_word(out, mini(chunks.size(), 0xFFFF))
	_word(out, int(fr.get("duration_ms", 100)))
	out.append_array(PackedByteArray([0, 0]))
	_dword(out, chunks.size())
	out.append_array(data)
	return out


func _chunk(type: int, data: PackedByteArray) -> PackedByteArray:
	var out := PackedByteArray()
	_dword(out, 6 + data.size())
	_word(out, type)
	out.append_array(data)
	return out


func _layer_chunk(l: Dictionary) -> PackedByteArray:
	var d := PackedByteArray()
	_word(d, (1 if bool(l.get("visible", true)) else 0) | 2)
	_word(d, 0) # normal layer
	_word(d, 0) # child level
	_word(d, 0)
	_word(d, 0)
	_word(d, 0) # blend normal
	d.append(255)
	d.append_array(PackedByteArray([0, 0, 0]))
	_string(d, str(l.name))
	return _chunk(0x2004, d)


func _tags_chunk() -> PackedByteArray:
	var d := PackedByteArray()
	_word(d, tags.size())
	var z := PackedByteArray()
	z.resize(8)
	d.append_array(z)
	for t in tags:
		_word(d, int(t.from))
		_word(d, int(t.to))
		d.append(0) # forward
		_word(d, 0) # repeat
		var z6 := PackedByteArray()
		z6.resize(6)
		d.append_array(z6)
		d.append_array(PackedByteArray([0, 0, 0, 0]))
		_string(d, str(t.name))
	return _chunk(0x2018, d)


func _cel_chunk(li: int, img: Image) -> PackedByteArray:
	var used := img.get_used_rect()
	if used.size.x <= 0 or used.size.y <= 0:
		return PackedByteArray()
	var region := img.get_region(used)
	region.convert(Image.FORMAT_RGBA8)
	var d := PackedByteArray()
	_word(d, li)
	_word(d, used.position.x)
	_word(d, used.position.y)
	d.append(255)
	_word(d, 2) # compressed image
	_word(d, 0) # z-index
	var z := PackedByteArray()
	z.resize(5)
	d.append_array(z)
	_word(d, used.size.x)
	_word(d, used.size.y)
	d.append_array(region.get_data().compress(FileAccess.COMPRESSION_DEFLATE))
	return _chunk(0x2005, d)


static func _word(b: PackedByteArray, v: int) -> void:
	b.append(v & 0xFF)
	b.append((v >> 8) & 0xFF)


static func _dword(b: PackedByteArray, v: int) -> void:
	for i in 4:
		b.append((v >> (8 * i)) & 0xFF)


static func _string(b: PackedByteArray, s: String) -> void:
	var u := s.to_utf8_buffer()
	_word(b, u.size())
	b.append_array(u)


# --- Reading -------------------------------------------------------------------

## Reads an .aseprite file (RGBA, normal layers, image/compressed/linked cels).
static func load_file(path: String) -> AsepriteFile:
	if not FileAccess.file_exists(path):
		return null
	var b := FileAccess.get_file_as_bytes(path)
	var a := AsepriteFile.new()
	if b.size() < 128 or b.decode_u16(4) != 0xA5E0:
		return null
	var nframes := b.decode_u16(6)
	a.width = b.decode_u16(8)
	a.height = b.decode_u16(10)
	if b.decode_u16(12) != 32:
		push_error("Only RGBA .aseprite files are supported: " + path)
		return null
	var o := 128
	for fi in nframes:
		var fsize := b.decode_u32(o)
		var old_chunks := b.decode_u16(o + 6)
		var dur := b.decode_u16(o + 8)
		var new_chunks := b.decode_u32(o + 12)
		var nchunks := new_chunks if new_chunks != 0 else old_chunks
		var fr := {"duration_ms": dur, "cels": {}}
		var co := o + 16
		for _c in nchunks:
			var csize := b.decode_u32(co)
			var ctype := b.decode_u16(co + 4)
			var d := co + 6
			match ctype:
				0x2004:
					var flags := b.decode_u16(d)
					var nl := b.decode_u16(d + 16)
					var name := b.slice(d + 18, d + 18 + nl).get_string_from_utf8()
					a.layers.append({"name": name, "visible": (flags & 1) != 0})
				0x2005:
					var li := b.decode_u16(d)
					var x := b.decode_s16(d + 2)
					var y := b.decode_s16(d + 4)
					var ctype2 := b.decode_u16(d + 7)
					var img: Image = null
					if ctype2 == 1:
						var link := b.decode_u16(d + 16)
						var src: Dictionary = a.frames[link].cels if link < a.frames.size() else {}
						if src.has(li):
							img = (src[li] as Image).duplicate()
					elif ctype2 == 0 or ctype2 == 2:
						var w := b.decode_u16(d + 16)
						var h := b.decode_u16(d + 18)
						var raw := b.slice(d + 20, co + csize)
						if ctype2 == 2:
							raw = raw.decompress_dynamic(-1, FileAccess.COMPRESSION_DEFLATE)
						if raw.size() >= w * h * 4:
							var cel := Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, raw.slice(0, w * h * 4))
							img = Image.create_empty(a.width, a.height, false, Image.FORMAT_RGBA8)
							img.blit_rect(cel, Rect2i(0, 0, w, h), Vector2i(x, y))
					if img != null:
						fr.cels[li] = img
				0x2018:
					var nt := b.decode_u16(d)
					var to := d + 10
					for _t in nt:
						var from := b.decode_u16(to)
						var tto := b.decode_u16(to + 2)
						var nl := b.decode_u16(to + 17)
						var name := b.slice(to + 19, to + 19 + nl).get_string_from_utf8()
						a.tags.append({"name": name, "from": from, "to": tto})
						to += 19 + nl
			co += csize
		a.frames.append(fr)
		o += fsize
	return a


## The frame image of layer `layer_name` at frame `fi` (empty if no cel).
func cel(fi: int, layer_name: String) -> Image:
	var li := -1
	for i in layers.size():
		if str(layers[i].name) == layer_name:
			li = i
	var cels: Dictionary = frames[fi].cels if fi < frames.size() else {}
	if li >= 0 and cels.has(li):
		return cels[li]
	return Image.create_empty(width, height, false, Image.FORMAT_RGBA8)
