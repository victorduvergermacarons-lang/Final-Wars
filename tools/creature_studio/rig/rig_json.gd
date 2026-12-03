class_name RigJson
extends RefCounted
## Writes rig files the way they are hand-written: one entry per line in lists of
## objects (parts, bones, keys), nested objects indented with tabs, numbers
## without trailing zeros. Keeps diffs of fitted rigs readable.


static func write(path: String, doc: Dictionary) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(pretty(doc, 0) + "\n")
	f.close()


static func pretty(v, depth: int) -> String:
	var ind := "\t".repeat(depth + 1)
	var end := "\t".repeat(depth)
	if v is Dictionary:
		if v.is_empty():
			return "{}"
		if _flat(v):
			return compact(v)
		var lines := PackedStringArray()
		for k in v:
			lines.append(ind + JSON.stringify(str(k)) + ": " + pretty(v[k], depth + 1))
		return "{\n" + ",\n".join(lines) + "\n" + end + "}"
	if v is Array:
		if v.is_empty():
			return "[]"
		var simple := true
		for x in v:
			if x is Dictionary or (x is Array and not _numbers(x)):
				simple = false
		if simple:
			return compact(v)
		var lines := PackedStringArray()
		for x in v:
			lines.append(ind + (compact(x) if x is Dictionary or x is Array else pretty(x, depth + 1)))
		return "[\n" + ",\n".join(lines) + "\n" + end + "]"
	return compact(v)


## A dictionary small enough for one line: only numbers, strings, bools and
## short lists of them.
static func _flat(d: Dictionary) -> bool:
	if d.size() > 8:
		return false
	for k in d:
		var x = d[k]
		if x is Dictionary:
			return false
		if x is Array and (not _numbers(x) or x.size() > 6):
			return false
	return compact(d).length() < 110


static func _numbers(a: Array) -> bool:
	for x in a:
		if x is Dictionary or x is Array:
			return false
	return true


static func compact(v) -> String:
	if v is Dictionary:
		var parts := PackedStringArray()
		for k in v:
			parts.append(JSON.stringify(str(k)) + ": " + compact(v[k]))
		return "{" + ", ".join(parts) + "}"
	if v is Array:
		var parts := PackedStringArray()
		for x in v:
			parts.append(compact(x))
		return "[" + ", ".join(parts) + "]"
	if v is float:
		return number(v)
	if v is int:
		return str(v)
	return JSON.stringify(v)


static func number(x: float) -> String:
	var r := snappedf(x, 0.01)
	if is_equal_approx(r, roundf(r)):
		return str(int(roundf(r)))
	var s := "%.2f" % r
	while s.ends_with("0"):
		s = s.substr(0, s.length() - 1)
	return s
