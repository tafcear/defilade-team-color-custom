extends Node

const DEFAULTS := {
	"enabled": true,
	"radar_enabled": true,
	"unit_marks_enabled": true,
	"friend_r": 41, "friend_g": 97, "friend_b": 189,
	"enemy_r": 199, "enemy_g": 56, "enemy_b": 41,
}
const OVERRIDE_FILE := "user://team_color_custom/player_colors.json"

var _api = null
var _palette = null
var _catalog = null
var _panel_script = null
var _radar_adapter = null
var _unit_marks_adapter = null
var _identity: Dictionary = {}
var _players: Array = []
var _overrides: Dictionary = {}
var _color_panel = null
var _radars: Array = []
var _unit_marks = null
var _scan_accum := 0.0
var _test_mode := false
var _shutting_down := false

func _mod_init(api) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 1000
	_api = api
	_test_mode = "--team-color-self-test" in OS.get_cmdline_user_args()
	_palette = _api.load_script(_api.mod_dir.path_join("palette.gd"))
	_catalog = _api.load_script(_api.mod_dir.path_join("player_catalog.gd"))
	_panel_script = _api.load_script(_api.mod_dir.path_join("color_panel.gd"))
	var targets: Dictionary = _api.load_json("targets.json", {})
	_identity = targets.get("player_identity", {}).get("native_colors", {})
	var store_script = _api.load_script(_api.mod_dir.path_join("snapshot_store.gd"))
	var radar_script = _api.load_script(_api.mod_dir.path_join("radar_adapter.gd"))
	var marks_script = _api.load_script(_api.mod_dir.path_join("unit_marks_adapter.gd"))
	if store_script != null and radar_script != null:
		_radar_adapter = radar_script.new(store_script)
	if marks_script != null:
		_unit_marks_adapter = marks_script.new(_catalog)
	_load_overrides()
	_register_settings()
	if _test_mode:
		return
	_api.on("match_started", _on_match_started)
	_api.on("match_ended", _on_match_ended)
	_api.watch_nodes("rts_radar.gd", _on_radar_node)
	_api.watch_nodes("unit_marks.gd", _on_unit_marks_node)
	set_process(true)

func _mod_ready(api) -> void:
	if _test_mode:
		var runner_path := OS.get_environment("TEAM_COLOR_TEST_RUNNER")
		var scr = api.load_script(runner_path)
		if scr == null:
			get_tree().quit(2)
			return
		var runner = scr.new()
		add_child(runner)
		runner.call_deferred("run", api, OS.get_environment("TEAM_COLOR_TEST_OUTPUT"))
		return
	call_deferred("apply_all")

func _mod_unload() -> void:
	_shutting_down = true
	set_process(false)
	if _color_panel != null and is_instance_valid(_color_panel):
		_color_panel.close()
	restore_all()
	_radars.clear()
	_unit_marks = null
	_players.clear()

func _register_settings() -> void:
	_api.register_setting("enabled", {
		"type": "bool", "label": "启用敌我自定义颜色", "default": true,
		"description": "关闭后立即恢复本模组修改前的原生颜色。",
		"callback": _on_enabled_changed,
	})
	_api.register_setting("radar_enabled", {
		"type": "bool", "label": "小地图与雷达换色", "default": true,
		"description": "设置原生雷达和紧凑雷达的敌我颜色。",
		"callback": _on_scope_changed,
	})
	_api.register_setting("unit_marks_enabled", {
		"type": "bool", "label": "兵牌卡片与头顶标识换色", "default": true,
		"description": "按原生身份色逐玩家设置卡片和头顶标识。",
		"callback": _on_scope_changed,
	})
	_api.register_setting("open_panel_action", {
		"type": "action", "label": "打开玩家配色面板", "default": false,
		"description": "按本局玩家逐行选色，使用直观色板，无需理解数字通道。",
		"callback": _on_open_panel,
	})
	_api.register_setting("restore_action", {
		"type": "action", "label": "关闭并恢复原版颜色", "default": false,
		"description": "清空玩家覆盖配置并恢复修改前的实际颜色。",
		"callback": _on_restore_action,
	})

func _on_enabled_changed(_value) -> void:
	if bool(_value):
		apply_all()
	else:
		restore_all()

func _on_scope_changed(_value) -> void:
	apply_all()

func _can_apply() -> bool:
	if _api == null or _test_mode or _shutting_down:
		return false
	if DisplayServer.get_name() == "headless":
		return false
	if not bool(_api.get_setting("enabled", true)):
		return false
	return not bool(_api.is_online_mp())

func _is_original_palette() -> bool:
	return _overrides.is_empty()

func _override_color(player_id: String) -> Color:
	var data: Array = _overrides.get(player_id, [0, 0, 0])
	return Color8(
		clampi(int(data[0]), 0, 255),
		clampi(int(data[1]), 0, 255),
		clampi(int(data[2]), 0, 255),
	)

func _color_overrides() -> Dictionary:
	var out := {}
	for player_id in _overrides:
		out[player_id] = _override_color(player_id)
	return out

func _side_color(side: String) -> Color:
	for player in _players:
		if player["side"] == side and _overrides.has(player["id"]):
			return _override_color(player["id"])
	if side == "ours":
		return Color8(41, 97, 189)
	return Color8(199, 56, 41)

func apply_all() -> void:
	if not _can_apply() or _is_original_palette():
		restore_all()
		return
	if bool(_api.get_setting("radar_enabled", true)) and _radar_adapter != null:
		for radar in _radars:
			if radar != null and is_instance_valid(radar):
				_radar_adapter.apply(radar, _side_color("ours"), _side_color("theirs"))
	elif _radar_adapter != null:
		_radar_adapter.restore()
	if bool(_api.get_setting("unit_marks_enabled", true)):
		if _unit_marks_adapter != null and _unit_marks != null and is_instance_valid(_unit_marks) and not _players.is_empty():
			_unit_marks_adapter.apply_player_colors(_unit_marks, _players, _color_overrides())
	elif _unit_marks_adapter != null:
		_unit_marks_adapter.restore()

func restore_all() -> void:
	if _radar_adapter != null:
		_radar_adapter.restore()
	if _unit_marks_adapter != null:
		_unit_marks_adapter.restore()

func _process(delta: float) -> void:
	if _test_mode or _shutting_down:
		return
	if not _can_apply() or _is_original_palette():
		restore_all()
	else:
		if bool(_api.get_setting("unit_marks_enabled", true)) and _unit_marks_adapter != null and _unit_marks != null and is_instance_valid(_unit_marks) and not _players.is_empty():
			_unit_marks_adapter.apply_player_colors(_unit_marks, _players, _color_overrides())
		_scan_accum += delta
		if _scan_accum >= 0.5:
			_scan_accum = 0.0
			_scan_targets()
			apply_all()

func _scan_targets() -> void:
	_radars = _api.find_nodes_by_script("rts_radar.gd")
	var marks_nodes = _api.find_nodes("UnitMarks", "CanvasLayer")
	_unit_marks = marks_nodes[0] if not marks_nodes.is_empty() else null
	if _unit_marks != null and _unit_marks_adapter != null and _catalog != null:
		var native_view: Dictionary = _unit_marks_adapter.native_marks(_unit_marks)
		_players = _catalog.scan(native_view, _identity)
	else:
		_players = []

func _on_radar_node(node: Node) -> void:
	if node.get_script() == null or node.get_script().resource_path != "res://scripts/ui/rts_radar.gd":
		return
	if node not in _radars:
		_radars.append(node)
	apply_all()

func _on_unit_marks_node(node: Node) -> void:
	if node.get_script() == null or node.get_script().resource_path != "res://scripts/ui/unit_marks.gd":
		return
	_unit_marks = node
	_scan_targets()
	apply_all()

func _on_match_started(_game) -> void:
	restore_all()
	_scan_targets()
	apply_all()

func _on_match_ended(_game) -> void:
	restore_all()
	_radars.clear()
	_unit_marks = null
	_players.clear()
	if _color_panel != null and is_instance_valid(_color_panel):
		_color_panel.close()

func _on_open_panel(_value) -> void:
	if _color_panel != null and is_instance_valid(_color_panel):
		_color_panel.close()
		return
	if _panel_script == null:
		return
	_scan_targets()
	_color_panel = _panel_script.new()
	_api.add_overlay(_color_panel)
	_color_panel.setup(_api, _players, _color_overrides(), {
		"choose": _on_player_color,
		"defaults": _on_defaults,
		"restore": _on_restore_action,
		"close": _on_panel_closed,
	})

func _on_panel_closed() -> void:
	_color_panel = null

func _on_player_color(player_id: String, color: Color) -> void:
	_overrides[player_id] = [
		int(round(color.r * 255.0)),
		int(round(color.g * 255.0)),
		int(round(color.b * 255.0)),
	]
	_save_overrides()
	apply_all()

func _on_defaults() -> void:
	_overrides.clear()
	_save_overrides()
	restore_all()

func _on_restore_action(_value) -> void:
	_overrides.clear()
	_save_overrides()
	if bool(_api.get_setting("enabled", true)):
		_api.set_setting("enabled", false)
	else:
		restore_all()
	if _color_panel != null and is_instance_valid(_color_panel):
		_color_panel.close()

func _load_overrides() -> void:
	var data: Dictionary = _api.load_json(OVERRIDE_FILE, {})
	for player_id in data:
		var channels = data[player_id]
		if channels is Array and channels.size() == 3:
			_overrides[str(player_id)] = [
				clampi(int(channels[0]), 0, 255),
				clampi(int(channels[1]), 0, 255),
				clampi(int(channels[2]), 0, 255),
			]

func _save_overrides() -> void:
	_api.save_json(OVERRIDE_FILE, _overrides)
