extends Node

const TOKENS := ["radar", "card", "marker", "plate", "squad", "unit", "brain"]
const DETAIL_SCRIPTS := [
	"res://scripts/ui/rts_radar.gd",
	"res://scripts/ui/squad_card.gd",
	"res://scripts/ui/hull_card.gd",
	"res://scripts/ui/unit_marks.gd",
	"res://scripts/ui/squad_deck.gd",
	"res://scripts/ui/hover_plate.gd",
	"res://scripts/ui/unit_roster.gd",
	"res://scripts/ai/squad.gd",
	"res://scripts/ai/brain.gd",
]
var _api = null
var _output_path := ""
var _watch_match := false
var _capture_started := false
var _adapter = null
var _adapter_marks = null

func run(api, output_path: String) -> void:
	_api = api
	_output_path = output_path
	_watch_match = "--team-color-watch-match" in OS.get_cmdline_user_args()
	if _watch_match:
		_api.on("match_started", _on_match_started)
	else:
		await get_tree().create_timer(1.5).timeout
		_capture_and_finish("main-menu")

func _on_match_started(_game) -> void:
	if _capture_started:
		return
	_capture_started = true
	var wait_seconds := 90.0 if "--team-color-long-probe" in OS.get_cmdline_user_args() else 8.0
	await get_tree().create_timer(wait_seconds).timeout
	if "--team-color-adapter-experiment" in OS.get_cmdline_user_args():
		_start_adapter_experiment()
	elif "--team-color-visual-experiment" in OS.get_cmdline_user_args():
		_run_visual_experiment()
	else:
		_capture_and_finish("skirmish")

func _capture_and_finish(mode: String) -> void:
	var candidates: Array = []
	_walk(get_tree().root, candidates)
	var payload := {
		"ok": true,
		"mode": mode,
		"game_version": "0.1.283",
		"player_team": _api.get_player_team(),
		"seat_config": _collect_seat_config(),
		"mark_entries": _collect_mark_entries(),
		"candidates": candidates,
	}
	var f := FileAccess.open(_output_path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(payload, "\t"))
		f.close()
	var image := get_viewport().get_texture().get_image()
	if image != null and not image.is_empty():
		var base := _output_path.get_base_dir()
		var filename := "probe-main-menu.jpg" if mode == "main-menu" else "probe-skirmish.jpg"
		image.save_jpg(base.path_join(filename), 0.90)
	await get_tree().process_frame
	get_tree().quit(0)

func _process(_delta: float) -> void:
	if _adapter != null and _adapter_marks != null and is_instance_valid(_adapter_marks):
		_adapter.apply(_adapter_marks, Color8(53, 200, 255), Color8(255, 138, 61))

func _start_adapter_experiment() -> void:
	var scr = _api.load_script(_api.mod_dir.path_join("unit_marks_adapter.gd"))
	if scr == null:
		_finish_with_error("共享适配器无法编译")
		return
	var marks_nodes = _api.find_nodes("UnitMarks", "CanvasLayer")
	if marks_nodes.is_empty():
		_finish_with_error("未找到 UnitMarks")
		return
	_adapter = scr.new()
	_adapter_marks = marks_nodes[0]
	set_process(true)
	await get_tree().create_timer(10.0).timeout
	_save_image("adapter-marks-custom.jpg")
	var applied_colors: Array = []
	for entry in _adapter_marks.get("ours"):
		applied_colors.append(str(entry.get("col")))
	_adapter.restore()
	set_process(false)
	await get_tree().create_timer(1.0).timeout
	_save_image("adapter-marks-restored.jpg")
	var restored_colors: Array = []
	for entry in _adapter_marks.get("ours"):
		restored_colors.append(str(entry.get("col")))
	var f := FileAccess.open(_output_path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"ok": true, "applied_colors": applied_colors, "restored_colors": restored_colors}, "\t"))
		f.close()
	get_tree().quit(0)

func _save_image(filename: String) -> void:
	var image := get_viewport().get_texture().get_image()
	if image != null and not image.is_empty():
		image.save_jpg(_output_path.get_base_dir().path_join(filename), 0.92)

func _run_visual_experiment() -> void:
	var result := {"ok": true, "mode": "visual-experiment", "mark_colors": [], "radar": [], "roster": {}}
	var marks_nodes = _api.find_nodes("UnitMarks", "CanvasLayer")
	var saved_colors: Array = []
	if not marks_nodes.is_empty():
		var marks = marks_nodes[0]
		for list_name in ["ours", "theirs"]:
			var entries = marks.get(list_name)
			if not (entries is Array):
				continue
			for i in range(entries.size()):
				var entry = entries[i]
				if not (entry is Dictionary) or not (entry.get("col") is Color):
					continue
				saved_colors.append({"list": list_name, "index": i, "color": entry["col"]})
				entry["col"] = Color8(53, 200, 255) if list_name == "ours" else Color8(255, 138, 61)
		result["mark_colors"] = saved_colors
		if marks.has_method("_refresh"):
			marks.call("_refresh")
		var roster_for_refresh = _api.find_nodes("UnitRoster", "CanvasLayer")
		if not roster_for_refresh.is_empty() and roster_for_refresh[0].has_method("_rebuild"):
			roster_for_refresh[0].call("_rebuild")
		await get_tree().create_timer(1.0).timeout
		var after_colors: Array = []
		for list_name in ["ours", "theirs"]:
			var current_entries = marks.get(list_name)
			for entry in current_entries:
				after_colors.append({"list": list_name, "color": str(entry.get("col"))})
		result["after_colors"] = after_colors
		_save_image("experiment-marks.jpg")
		for saved in saved_colors:
			var saved_entries = marks.get(saved["list"])
			saved_entries[saved["index"]]["col"] = saved["color"]
		if marks.has_method("_refresh"):
			marks.call("_refresh")
		if not roster_for_refresh.is_empty() and roster_for_refresh[0].has_method("_rebuild"):
			roster_for_refresh[0].call("_rebuild")
	var roster_nodes = _api.find_nodes("UnitRoster", "CanvasLayer")
	if not roster_nodes.is_empty():
		var roster = roster_nodes[0]
		result["roster"] = _describe(roster, roster.get_script().resource_path)
	for radar in _api.find_nodes_by_script("rts_radar.gd"):
		var before_friend = radar.get("COL_FRIEND")
		var before_enemy = radar.get("COL_ENEMY")
		var before_live = radar.get("COL_LIVE")
		radar.set("COL_FRIEND", Color8(53, 200, 255))
		radar.set("COL_ENEMY", Color8(255, 138, 61))
		if before_live is Color:
			radar.set("COL_LIVE", Color(53.0 / 255.0, 200.0 / 255.0, 1.0, before_live.a))
		radar.queue_redraw()
		result["radar"].append({
			"path": str(radar.get_path()),
			"before_friend": str(before_friend),
			"before_enemy": str(before_enemy),
			"before_live": str(before_live),
			"actual_friend": str(radar.get("COL_FRIEND")),
			"actual_enemy": str(radar.get("COL_ENEMY")),
			"actual_live": str(radar.get("COL_LIVE")),
		})
		await get_tree().create_timer(0.5).timeout
		_save_image("experiment-radar.jpg")
		radar.set("COL_FRIEND", before_friend)
		radar.set("COL_ENEMY", before_enemy)
		if before_live is Color:
			radar.set("COL_LIVE", before_live)
		radar.queue_redraw()
	await get_tree().create_timer(0.5).timeout
	_save_image("experiment-restored.jpg")
	var f := FileAccess.open(_output_path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(result, "\t"))
		f.close()
	get_tree().quit(0)

func _finish_with_error(message: String) -> void:
	var f := FileAccess.open(_output_path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"ok": false, "failures": [message]}, "\t"))
		f.close()
	get_tree().quit(1)

func _collect_mark_entries() -> Array:
	var out: Array = []
	var marks_nodes = _api.find_nodes("UnitMarks", "CanvasLayer")
	if marks_nodes.is_empty():
		return out
	var marks = marks_nodes[0]
	for list_name in ["ours", "theirs"]:
		var entries = marks.get(list_name)
		if not (entries is Array):
			continue
		for entry in entries:
			if not (entry is Dictionary):
				continue
			out.append({
				"list": list_name,
				"id": str(entry.get("id", "")),
				"tone": int(entry.get("tone", -1)),
				"faction": int(entry.get("faction", -1)),
				"mine": bool(entry.get("mine", false)),
				"theirs": bool(entry.get("theirs", false)),
				"col": str(entry.get("col", "")),
				"set": str(entry.get("set", "")),
				"key": int(entry.get("key", -1)),
			})
	return out

func _collect_seat_config() -> Dictionary:
	var out := {}
	var game = _api.get_game()
	if game == null:
		return out
	var cfg = game.get("cfg")
	if cfg == null:
		return out
	for p in cfg.get_property_list():
		var pn := str(p.get("name", ""))
		var lower := pn.to_lower()
		if "seat" in lower or "force" in lower or "player" in lower or "team" in lower:
			out[pn] = str(cfg.get(pn)).substr(0, 2000)
	return out

func _walk(node: Node, out: Array) -> void:
	var scr: Script = node.get_script()
	var script_path := scr.resource_path if scr != null else ""
	var haystack := (str(node.name) + "/" + script_path).to_lower()
	var matched := script_path.begins_with("res://scripts/")
	if matched:
		matched = false
		for token in TOKENS:
			if token in haystack:
				matched = true
				break
	if matched:
		out.append(_describe(node, script_path))
	for child in node.get_children():
		_walk(child, out)

func _describe(node: Node, script_path: String) -> Dictionary:
	var info := {
		"instance_id": node.get_instance_id(),
		"path": str(node.get_path()),
		"name": str(node.name),
		"class": node.get_class(),
		"script": script_path,
		"properties": [],
		"methods": [],
		"styleboxes": [],
		"theme_colors": [],
		"script_properties": [],
		"metadata": {},
	}
	for meta_name in node.get_meta_list():
		info["metadata"][str(meta_name)] = str(node.get_meta(meta_name)).substr(0, 500)
	if node is Control:
		info["visible"] = node.is_visible_in_tree()
		info["rect"] = str(node.get_global_rect())
		info["mouse_filter"] = node.mouse_filter
	for p in node.get_property_list():
		var pn := str(p.get("name", ""))
		var lower := pn.to_lower()
		if "col" in lower or "team" in lower or "mark" in lower or "friend" in lower or "contact" in lower or "fog" in lower:
			info["properties"].append({
				"name": pn,
				"usage": int(p.get("usage", 0)),
				"type": int(p.get("type", 0)),
				"value": str(node.get(pn)).substr(0, 500),
			})
	if node.get_script() != null:
		for p in node.get_script().get_script_property_list():
			var pn := str(p.get("name", ""))
			if script_path in DETAIL_SCRIPTS:
				info["script_properties"].append({
					"name": pn,
					"usage": int(p.get("usage", 0)),
					"type": int(p.get("type", 0)),
					"value": str(node.get(pn)).substr(0, 1000),
				})
		for m in node.get_script().get_script_method_list():
			var mn := str(m.get("name", ""))
			if script_path in DETAIL_SCRIPTS:
				var args := PackedStringArray()
				for a in m.get("args", []):
					args.append(str(a.get("name", "")))
				info["methods"].append("%s(%s)" % [mn, ", ".join(args)])
			elif "draw" in mn or "map" in mn or "team" in mn or "mark" in mn or "visible" in mn or "fog" in mn:
				info["methods"].append(mn)
	if node is Control:
		for theme_name in ["panel", "normal", "background", "fill"]:
			var sb: StyleBox = node.get_theme_stylebox(theme_name)
			if sb != null:
				info["styleboxes"].append({
					"name": theme_name,
					"type": sb.get_class(),
					"override": node.has_theme_stylebox_override(theme_name),
					"value": str(sb),
				})
		for theme_name in ["font_color", "font_color_normal", "font_color_hover", "default_color"]:
			info["theme_colors"].append({
				"name": theme_name,
				"override": node.has_theme_color_override(theme_name),
				"value": str(node.get_theme_color(theme_name)),
			})
	return info
