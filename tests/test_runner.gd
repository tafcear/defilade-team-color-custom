extends Node

var failures: Array[String] = []

func run(api, output_path: String) -> void:
	_check(api.manifest.get("id", "") == "team_color_custom", "模组 id 正确")
	_check(api.manifest.get("name", "") == "敌我颜色自定义", "模组名称为中文")
	_check(api.has_method("get_player_team"), "SE API 5 可用")
	test_palette(api)
	test_snapshot_store(api)
	test_radar_adapter(api)
	test_unit_marks_adapter(api)
	test_player_recoloring(api)
	test_f9_and_online(api)
	test_player_catalog(api)
	test_color_panel(api)
	_finish(output_path)

func test_palette(api) -> void:
	var p = api.load_script(api.mod_dir.path_join("palette.gd"))
	_check(p != null, "palette.gd 可编译")
	if p == null:
		return
	var original: Dictionary = p.get_preset("原版蓝红")
	_check(original["friend"] == Color8(41, 97, 189), "原版友军色精确")
	_check(original["enemy"] == Color8(199, 56, 41), "原版敌军色精确")
	var cyan_orange: Dictionary = p.get_preset("青橙高辨识")
	_check(cyan_orange["friend"] == Color8(53, 200, 255), "青橙友军色精确")
	_check(cyan_orange["enemy"] == Color8(255, 138, 61), "青橙敌军色精确")
	var blue_yellow: Dictionary = p.get_preset("蓝黄高对比")
	_check(blue_yellow["friend"] == Color8(77, 159, 255), "蓝黄友军色精确")
	_check(blue_yellow["enemy"] == Color8(255, 212, 71), "蓝黄敌军色精确")
	var c: Color = p.from_channels({"friend_r": -4, "friend_g": 128, "friend_b": 300}, "friend")
	_check(c == Color(0.0, 128.0 / 255.0, 1.0), "RGB 通道限制在 0 到 255")

func test_snapshot_store(api) -> void:
	var scr = api.load_script(api.mod_dir.path_join("snapshot_store.gd"))
	_check(scr != null, "snapshot_store.gd 可编译")
	if scr == null:
		return
	var store = scr.new()
	var rect := ColorRect.new()
	add_child(rect)
	rect.color = Color(0.1, 0.2, 0.3, 0.4)
	_check(store.recolor_property(rect, "color", Color8(53, 200, 255)), "原生颜色可写")
	_check(is_equal_approx(rect.color.a, 0.4), "原生 alpha 保留")
	store.restore_all()
	_check(rect.color == Color(0.1, 0.2, 0.3, 0.4), "原生颜色精确恢复")
	_check(store.recolor_property(rect, "color", Color8(53, 200, 255)), "再次改色成功")
	rect.color = Color(0.9, 0.8, 0.7, 0.6)
	store.restore_all()
	_check(rect.color == Color(0.9, 0.8, 0.7, 0.6), "其他模组后续改色不被覆盖")
	rect.queue_free()

	var panel := PanelContainer.new()
	add_child(panel)
	var shared := StyleBoxFlat.new()
	shared.bg_color = Color(0.2, 0.3, 0.4, 0.5)
	panel.add_theme_stylebox_override("panel", shared)
	_check(store.recolor_stylebox(panel, "panel", "bg_color", Color8(255, 138, 61)), "样式副本可改色")
	_check(shared.bg_color == Color(0.2, 0.3, 0.4, 0.5), "共享原样式未被修改")
	_check(panel.get_theme_stylebox("panel") != shared, "节点使用独立样式副本")
	store.restore_all()
	_check(panel.get_theme_stylebox("panel") == shared, "恢复原覆盖资源引用")
	panel.remove_theme_stylebox_override("panel")
	_check(store.recolor_stylebox(panel, "panel", "bg_color", Color8(77, 159, 255)), "无原覆盖时也可改色")
	store.restore_all()
	_check(not panel.has_theme_stylebox_override("panel"), "无原覆盖时恢复为无覆盖")
	panel.queue_free()

	var label := Label.new()
	add_child(label)
	_check(store.recolor_theme_color(label, "font_color", Color8(53, 200, 255)), "主题颜色可改色")
	_check(label.has_theme_color_override("font_color"), "主题颜色覆盖已建立")
	store.restore_all()
	_check(not label.has_theme_color_override("font_color"), "主题颜色无覆盖状态恢复")
	label.queue_free()

func test_radar_adapter(api) -> void:
	var scr = api.load_script(api.mod_dir.path_join("radar_adapter.gd"))
	_check(scr != null, "radar_adapter.gd 可编译")
	if scr == null:
		return
	var fixture_path := OS.get_environment("TEAM_COLOR_TEST_RUNNER").get_base_dir().path_join("fixtures/writable_radar.gd")
	var fixture = api.load_script(fixture_path)
	_check(fixture != null, "可写雷达测试夹具可编译")
	if fixture == null:
		return
	var store_script = api.load_script(api.mod_dir.path_join("snapshot_store.gd"))
	var adapter = scr.new(store_script)
	var radar = fixture.new()
	add_child(radar)
	_check(adapter.apply(radar, Color8(53, 200, 255), Color8(255, 138, 61)), "雷达直接改色成功")
	_check(radar.COL_FRIEND == Color8(53, 200, 255), "雷达友军色精确")
	_check(radar.COL_ENEMY == Color8(255, 138, 61), "雷达敌军色精确")
	_check(radar.COL_LIVE == Color(53.0 / 255.0, 200.0 / 255.0, 1.0, 0.78), "雷达实时色保留 alpha")
	adapter.restore()
	_check(radar.COL_FRIEND == Color(0.16, 0.38, 0.74, 1.0), "雷达友军原色恢复")
	_check(radar.COL_ENEMY == Color(0.78, 0.22, 0.16, 1.0), "雷达敌军原色恢复")
	_check(radar.COL_LIVE == Color(0.16, 0.38, 0.74, 0.78), "雷达实时原色恢复")
	radar.queue_free()
	var invalid := Control.new()
	add_child(invalid)
	_check(not adapter.apply(invalid, Color.WHITE, Color.BLACK), "无颜色挂点时安全跳过")
	invalid.queue_free()

func test_unit_marks_adapter(api) -> void:
	var scr = api.load_script(api.mod_dir.path_join("unit_marks_adapter.gd"))
	_check(scr != null, "unit_marks_adapter.gd 可编译")
	if scr == null:
		return
	var fixture_path := OS.get_environment("TEAM_COLOR_TEST_RUNNER").get_base_dir().path_join("fixtures/unit_marks.gd")
	var fixture = api.load_script(fixture_path)
	_check(fixture != null, "兵牌测试夹具可编译")
	if fixture == null:
		return
	var adapter = scr.new()
	var marks = fixture.new()
	add_child(marks)
	_check(adapter.apply(marks, Color8(53, 200, 255), Color8(255, 138, 61)), "兵牌共享颜色应用成功")
	_check(marks.ours[0]["col"] == Color(53.0 / 255.0, 200.0 / 255.0, 1.0, 0.85), "友军兵牌保留原 alpha")
	_check(marks.theirs[0]["col"] == Color(1.0, 138.0 / 255.0, 61.0 / 255.0, 0.70), "敌军兵牌保留原 alpha")
	marks.ours[0]["col"] = Color(0.24, 0.62, 1.0, 0.85)
	marks.theirs[0]["col"] = Color(0.9, 0.25, 0.2, 0.70)
	adapter.apply(marks, Color8(53, 200, 255), Color8(255, 138, 61))
	_check(marks.ours[0]["col"] == Color(53.0 / 255.0, 200.0 / 255.0, 1.0, 0.85), "原生重建后重新应用友军色")
	_check(marks.theirs[0]["col"] == Color(1.0, 138.0 / 255.0, 61.0 / 255.0, 0.70), "原生重建后重新应用敌军色")
	adapter.restore()
	_check(marks.ours[0]["col"] == Color(0.24, 0.62, 1.0, 0.85), "友军兵牌原色恢复")
	_check(marks.theirs[0]["col"] == Color(0.9, 0.25, 0.2, 0.70), "敌军兵牌原色恢复")
	adapter.apply(marks, Color8(53, 200, 255), Color8(255, 138, 61))
	marks.ours[0]["col"] = Color(0.8, 0.7, 0.6, 0.5)
	adapter.restore()
	_check(marks.ours[0]["col"] == Color(0.8, 0.7, 0.6, 0.5), "第三方后续改色不被覆盖")
	marks.queue_free()

func test_player_recoloring(api) -> void:
	var catalog = api.load_script(api.mod_dir.path_join("player_catalog.gd"))
	var scr = api.load_script(api.mod_dir.path_join("unit_marks_adapter.gd"))
	_check(scr != null, "逐玩家适配器可编译")
	if scr == null:
		return
	var fixture_path := OS.get_environment("TEAM_COLOR_TEST_RUNNER").get_base_dir().path_join("fixtures/unit_marks.gd")
	var fixture = api.load_script(fixture_path)
	var marks = fixture.new()
	add_child(marks)
	var adapter = scr.new(catalog)
	var players: Array = catalog.scan(marks, {"3D9EFF": {"seat": "w1", "label": "我"}, "E64033": {"seat": "e1", "label": "敌方 1"}})
	_check(players.size() == 2, "测试局包含两个身份")
	var overrides := {players[0]["id"]: Color8(53, 200, 255)}
	var applied: bool = adapter.apply_player_colors(marks, players, overrides)
	_check(applied, "逐玩家颜色应用成功")
	_check(marks.ours[0]["col"] == Color(53.0 / 255.0, 200.0 / 255.0, 1.0, 0.85), "被选玩家单独换色")
	_check(marks.theirs[0]["col"] == Color(0.9, 0.25, 0.2, 0.70), "未选玩家保持原生身份色")
	marks.ours[0]["col"] = Color(0.24, 0.62, 1.0, 0.85)
	adapter.apply_player_colors(marks, players, overrides)
	_check(marks.ours[0]["col"] == Color(53.0 / 255.0, 200.0 / 255.0, 1.0, 0.85), "原生重建后仍按身份换色")
	var native_view: Dictionary = adapter.native_marks(marks)
	_check(native_view["ours"][0]["col"] == Color(0.24, 0.62, 1.0, 0.85), "目录仍读取原生身份色")
	adapter.restore()
	_check(marks.ours[0]["col"] == Color(0.24, 0.62, 1.0, 0.85), "被选玩家原色恢复")
	_check(marks.theirs[0]["col"] == Color(0.9, 0.25, 0.2, 0.70), "未选玩家原色不变")
	marks.queue_free()

func test_f9_and_online(api) -> void:
	var se = api.get_se()
	var mods: Dictionary = se.get("mods")
	var main = mods["team_color_custom"]["instance"]
	_check(main.has_method("apply_all"), "主控制器提供 apply_all")
	_check(main.has_method("restore_all"), "主控制器提供 restore_all")
	_check(main.process_priority == 1000, "本模组固定在原生 UI 之后处理")
	_check(main.process_mode == Node.PROCESS_MODE_ALWAYS, "暂停时仍保持统一处理顺序")
	var registered: Dictionary = se.get("registered_settings")
	var specs: Array = registered.get("team_color_custom", [])
	_check(specs.size() == 5, "F9 注册 5 项精简设置")
	if specs.size() != 5:
		return
	var by_key := {}
	for spec in specs:
		by_key[spec["key"]] = spec
	var expected_labels := {
		"enabled": "启用敌我自定义颜色",
		"radar_enabled": "小地图与雷达换色",
		"unit_marks_enabled": "兵牌卡片与头顶标识换色",
		"open_panel_action": "打开玩家配色面板",
		"restore_action": "关闭并恢复原版颜色",
	}
	for key in expected_labels:
		_check(by_key.has(key), "设置项存在：" + key)
		_check(str(by_key[key].get("label", "")) == expected_labels[key], "中文标签：" + key)
	var defaults := {"enabled": true, "radar_enabled": true, "unit_marks_enabled": true}
	for key in defaults:
		api.set_setting(key, defaults[key])
	for key in defaults:
		_check(api.get_setting(key, null) == defaults[key], "默认值正确：" + key)
	by_key["open_panel_action"]["callback"].call(true)
	_check(main._color_panel != null and is_instance_valid(main._color_panel), "动作按钮打开玩家配色面板")
	main._color_panel.close()
	_check(main._color_panel == null, "关闭面板释放引用")
	by_key["restore_action"]["callback"].call(true)
	_check(not bool(api.get_setting("enabled", true)), "恢复按钮关闭总开关")

	var fixture_dir := OS.get_environment("TEAM_COLOR_TEST_RUNNER").get_base_dir().path_join("fixtures")
	var online_api = api.load_script(fixture_dir.path_join("online_api.gd")).new()
	var tracking_script = api.load_script(fixture_dir.path_join("tracking_adapter.gd"))
	var radar_tracking = tracking_script.new()
	var marks_tracking = tracking_script.new()
	var fake_main = main.get_script().new()
	fake_main._api = online_api
	fake_main._radar_adapter = radar_tracking
	fake_main._unit_marks_adapter = marks_tracking
	fake_main.apply_all()
	_check(radar_tracking.restore_count == 1, "联机时雷达恢复")
	_check(marks_tracking.restore_count == 1, "联机时兵牌恢复")
	_check(radar_tracking.apply_count == 0 and marks_tracking.apply_count == 0, "联机时不应用换色")
	fake_main.free()

	var offline_api = api.load_script(fixture_dir.path_join("offline_api.gd")).new()
	var original_radar_tracking = tracking_script.new()
	var original_marks_tracking = tracking_script.new()
	var original_main = main.get_script().new()
	var native_target := Node.new()
	original_main._api = offline_api
	original_main._palette = main._palette
	original_main._radar_adapter = original_radar_tracking
	original_main._unit_marks_adapter = original_marks_tracking
	original_main._radars = [native_target]
	original_main._unit_marks = native_target
	original_main._overrides = {}
	original_main.apply_all()
	_check(original_radar_tracking.apply_count == 0, "无覆盖配置不修改雷达原色")
	_check(original_marks_tracking.apply_count == 0, "无覆盖配置不修改兵牌原色")
	_check(original_radar_tracking.restore_count == 1, "无覆盖配置恢复雷达原色")
	_check(original_marks_tracking.restore_count == 1, "无覆盖配置恢复兵牌原色")
	original_main._overrides = {"ours:3D9EFF": [53, 200, 255]}
	original_main._players = [{"id": "ours:3D9EFF", "side": "ours", "native_color": Color(0.24, 0.62, 1.0)}]
	original_main.apply_all()
	_check(original_radar_tracking.apply_count == 1, "玩家覆盖配置应用雷达颜色")
	_check(original_marks_tracking.apply_count == 1, "玩家覆盖配置应用兵牌颜色")
	original_main.free()
	native_target.free()
	for key in defaults:
		api.set_setting(key, defaults[key])

func test_player_catalog(api) -> void:
	var scr = api.load_script(api.mod_dir.path_join("player_catalog.gd"))
	_check(scr != null, "player_catalog.gd 可编译")
	if scr == null:
		return
	var marks = {
		"ours": [
			{"id": 1, "col": Color8(67, 99, 216), "mine": true},
			{"id": 2, "col": Color8(255, 225, 25), "mine": false},
			{"id": 3, "col": Color8(60, 181, 75), "mine": false},
			{"id": 4, "col": Color8(60, 181, 75), "mine": false},
		],
		"theirs": [
			{"id": 5, "col": Color8(230, 25, 75), "mine": false},
			{"id": 6, "col": Color8(244, 244, 240), "mine": false},
			{"id": 7, "col": Color8(245, 130, 49), "mine": false},
		],
	}
	var identity := {
		"4363D8": {"seat": "w1", "label": "我"},
		"FFE119": {"seat": "w2", "label": "友军 2"},
		"3CB54B": {"seat": "w3", "label": "友军 3"},
		"E6194B": {"seat": "e1", "label": "敌方 1"},
		"F4F4F0": {"seat": "e2", "label": "敌方 2"},
		"F58231": {"seat": "e3", "label": "敌方 3"},
	}
	var players: Array = scr.scan(marks, identity)
	_check(players.size() == 6, "六组身份色归并为六个玩家")
	_check(scr.color_key(Color8(67, 99, 216)) == "4363D8", "身份色转换为稳定键")
	_check(players[0]["label"] == "我" and players[0]["is_local"], "本地玩家识别正确")
	_check(players[2]["entry_count"] == 2, "同色多单位归并计数")
	_check(players[3]["seat"] == "e1" and players[5]["seat"] == "e3", "敌方席位映射正确")
	var unknown_marks := {"ours": [{"id": 8, "col": Color8(1, 2, 3), "mine": false}], "theirs": []}
	var unknown: Array = scr.scan(unknown_marks, identity)
	_check(unknown.size() == 1 and unknown[0]["seat"] == "ours-1", "未知身份色也独立占位")
	_check(scr.SWATCHES.size() == 24, "提供 24 个直观色块")
	_check(scr.color_from_hex("35C8FF") == Color8(53, 200, 255), "色板颜色解析正确")

func test_color_panel(api) -> void:
	var catalog = api.load_script(api.mod_dir.path_join("player_catalog.gd"))
	var scr = api.load_script(api.mod_dir.path_join("color_panel.gd"))
	_check(scr != null, "color_panel.gd 可编译")
	if scr == null:
		return
	var marks = {
		"ours": [
			{"id": 1, "col": Color8(67, 99, 216), "mine": true},
			{"id": 2, "col": Color8(255, 225, 25), "mine": false},
			{"id": 3, "col": Color8(60, 181, 75), "mine": false},
		],
		"theirs": [
			{"id": 4, "col": Color8(230, 25, 75), "mine": false},
			{"id": 5, "col": Color8(244, 244, 240), "mine": false},
			{"id": 6, "col": Color8(245, 130, 49), "mine": false},
		],
	}
	var identity := {
		"4363D8": {"seat": "w1", "label": "我"}, "FFE119": {"seat": "w2", "label": "友军 2"},
		"3CB54B": {"seat": "w3", "label": "友军 3"}, "E6194B": {"seat": "e1", "label": "敌方 1"},
		"F4F4F0": {"seat": "e2", "label": "敌方 2"}, "F58231": {"seat": "e3", "label": "敌方 3"},
	}
	var players: Array = catalog.scan(marks, identity)
	var panel = scr.new()
	add_child(panel)
	var chosen := {}
	var closed := {"value": false}
	panel.setup(api, players, {}, {
		"choose": func(player_id, color): chosen["id"] = player_id; chosen["color"] = color,
		"defaults": func(): chosen.clear(),
		"restore": func(): pass,
		"close": func(): closed["value"] = true,
	})
	_check(panel.title_text == "玩家配色（3 对 3）", "面板动态显示 3 对 3")
	_check(panel.layer > 128, "面板位于 F9 之上")
	_check(panel.player_rows.size() == 6, "面板生成六个玩家行")
	_check(panel.swatch_buttons.size() == 24, "面板生成 24 个色块")
	panel.select_player(1)
	panel.choose_swatch("35C8FF")
	_check(chosen.get("id", "") == players[1]["id"], "色块回调选中正确玩家")
	_check(chosen.get("color") == Color8(53, 200, 255), "色块回调颜色正确")
	_check(panel.get_current_color(players[1]) == Color8(53, 200, 255), "当前颜色预览同步")
	panel.close()
	_check(closed["value"], "关闭面板回调正确")

func _check(ok: bool, label: String) -> void:
	if not ok:
		failures.append(label)

func _finish(output_path: String) -> void:
	var f := FileAccess.open(output_path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"ok": failures.is_empty(), "failures": failures}, "\t"))
		f.close()
	await get_tree().process_frame
	get_tree().quit(0 if failures.is_empty() else 1)
