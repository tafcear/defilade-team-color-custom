extends RefCounted

var _marks = null
var _originals: Dictionary = {}
var conflicts: Array[String] = []
var _catalog = null

func _init(catalog_script = null) -> void:
	_catalog = catalog_script

func _entry_key(list_name: String, entry: Dictionary, index: int) -> String:
	var identity = entry.get("id", entry.get("set", 0))
	if str(identity) != "0" and str(identity) != "":
		return "%s:%s" % [list_name, str(identity)]
	return "%s:index:%d" % [list_name, index]

func apply(marks, friend: Color, enemy: Color) -> bool:
	if marks == null or not is_instance_valid(marks):
		return false
	_marks = marks
	var changed := false
	var matched := false
	for list_name in ["ours", "theirs"]:
		var entries = marks.get(list_name)
		if not (entries is Array):
			continue
		var target := friend if list_name == "ours" else enemy
		for i in range(entries.size()):
			var entry = entries[i]
			if not (entry is Dictionary) or not (entry.get("col") is Color):
				continue
			matched = true
			var key := _entry_key(list_name, entry, i)
			var current: Color = entry["col"]
			if not _originals.has(key):
				_originals[key] = {"original": current, "applied": current}
			var rec: Dictionary = _originals[key]
			if current != rec["applied"] and current != rec["original"]:
				if not key in conflicts:
					conflicts.append(key)
				continue
			var desired := Color(target.r, target.g, target.b, current.a)
			if current != desired:
				entry["col"] = desired
				changed = true
			rec["applied"] = desired
	if changed:
		_request_redraw(marks)
	return matched

func _apply_entry_color(list_name: String, entry: Dictionary, index: int, target: Color) -> bool:
	var key := _entry_key(list_name, entry, index)
	var current: Color = entry["col"]
	if not _originals.has(key):
		_originals[key] = {"original": current, "applied": current}
	var rec: Dictionary = _originals[key]
	if current != rec["applied"] and current != rec["original"]:
		if not key in conflicts:
			conflicts.append(key)
		return false
	var desired := Color(target.r, target.g, target.b, current.a)
	if current != desired:
		entry["col"] = desired
		rec["applied"] = desired
		return true
	rec["applied"] = desired
	return false

func apply_player_colors(marks, players: Array, overrides: Dictionary) -> bool:
	if _catalog == null or marks == null or not is_instance_valid(marks):
		return false
	_marks = marks
	var native_by_id := {}
	for player in players:
		native_by_id[str(player["id"])] = player["native_color"]
	var changed := false
	var matched := false
	for list_name in ["ours", "theirs"]:
		var entries = marks.get(list_name)
		if not (entries is Array):
			continue
		for i in range(entries.size()):
			var entry = entries[i]
			if not (entry is Dictionary) or not (entry.get("col") is Color):
				continue
			var identity_color: Color = entry["col"]
			var record_key := _entry_key(list_name, entry, i)
			if _originals.has(record_key):
				identity_color = _originals[record_key]["original"]
			var player_id: String = list_name + ":" + _catalog.color_key(identity_color)
			if not native_by_id.has(player_id):
				continue
			matched = true
			var target: Color = overrides.get(player_id, native_by_id[player_id])
			changed = _apply_entry_color(list_name, entry, i, target) or changed
	if changed:
		_request_redraw(marks)
	return matched

func native_marks(marks) -> Dictionary:
	var out := {"ours": [], "theirs": []}
	if marks == null or not is_instance_valid(marks):
		return out
	for list_name in ["ours", "theirs"]:
		var entries = marks.get(list_name)
		if not (entries is Array):
			continue
		for i in range(entries.size()):
			var entry = entries[i]
			if not (entry is Dictionary):
				continue
			var copy: Dictionary = entry.duplicate()
			var key := _entry_key(list_name, entry, i)
			if _originals.has(key):
				copy["col"] = _originals[key]["original"]
			out[list_name].append(copy)
	return out

func restore() -> void:
	if _marks == null or not is_instance_valid(_marks):
		_originals.clear()
		_marks = null
		return
	var changed := false
	for list_name in ["ours", "theirs"]:
		var entries = _marks.get(list_name)
		if not (entries is Array):
			continue
		for i in range(entries.size()):
			var entry = entries[i]
			if not (entry is Dictionary) or not (entry.get("col") is Color):
				continue
			var key := _entry_key(list_name, entry, i)
			if not _originals.has(key):
				continue
			var rec: Dictionary = _originals[key]
			if entry["col"] == rec["applied"]:
				entry["col"] = rec["original"]
				changed = true
	if changed:
		_request_redraw(_marks)
	_originals.clear()
	_marks = null

func _request_redraw(marks) -> void:
	var root = marks.get("_root")
	if root is CanvasItem:
		root.queue_redraw()
	var nodes = marks.get("_nodes")
	if nodes is Dictionary:
		for item in nodes.values():
			if item is CanvasItem and is_instance_valid(item):
				item.queue_redraw()
	var command = marks.get("command")
	if command is Node and is_instance_valid(command):
		var roster = command.get_node_or_null("UnitRoster")
		if roster != null:
			var roster_root = roster.get("_root")
			if roster_root is CanvasItem:
				roster_root.queue_redraw()
			var items = roster.get("_items")
			if items is Array:
				for item in items:
					if item is CanvasItem and is_instance_valid(item):
						item.queue_redraw()
