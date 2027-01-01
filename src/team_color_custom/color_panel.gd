extends CanvasLayer

var title_text := ""
var player_rows: Array = []
var swatch_buttons: Array = []

var _api = null
var _players: Array = []
var _overrides: Dictionary = {}
var _callbacks: Dictionary = {}
var _selected := 0
var _selected_label: Label = null
var _rows_box: VBoxContainer = null
var _is_open := true

func setup(api, players: Array, overrides: Dictionary, callbacks: Dictionary) -> void:
	_api = api
	_players = players
	_overrides = overrides.duplicate()
	_callbacks = callbacks
	title_text = "玩家配色（%d 对 %d）" % [_side_count("ours"), _side_count("theirs")]
	_build_ui()

func _side_count(side: String) -> int:
	var count := 0
	for player in _players:
		if player["side"] == side:
			count += 1
	return count

func _style(color: Color, border := Color(0.42, 0.48, 0.56, 0.8)) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(5)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	return sb

func _build_ui() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 140
	var backdrop := ColorRect.new()
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.0, 0.0, 0.0, 0.48)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(backdrop)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -480
	panel.offset_right = 480
	panel.offset_top = -330
	panel.offset_bottom = 330
	panel.add_theme_stylebox_override("panel", _style(Color(0.035, 0.045, 0.06, 0.98), Color(0.72, 0.62, 0.38, 0.9)))
	backdrop.add_child(panel)

	var main := VBoxContainer.new()
	main.add_theme_constant_override("separation", 10)
	panel.add_child(main)

	var title := Label.new()
	title.text = title_text
	title.add_theme_font_size_override("font_size", 21)
	title.add_theme_color_override("font_color", Color(0.96, 0.88, 0.68))
	main.add_child(title)

	var hint := Label.new()
	hint.text = "先点玩家，再点右侧色块。颜色立即生效，关闭后可逐项恢复。"
	hint.add_theme_font_size_override("font_size", 13)
	hint.add_theme_color_override("font_color", Color(0.72, 0.78, 0.84))
	main.add_child(hint)

	var content := HBoxContainer.new()
	content.add_theme_constant_override("separation", 16)
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main.add_child(content)

	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(390, 0)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_child(left)

	var players_label := Label.new()
	players_label.text = "本局玩家"
	players_label.add_theme_font_size_override("font_size", 16)
	left.add_child(players_label)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(scroll)
	_rows_box = VBoxContainer.new()
	_rows_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows_box.add_theme_constant_override("separation", 6)
	scroll.add_child(_rows_box)
	_build_rows()

	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(430, 0)
	content.add_child(right)
	_selected_label = Label.new()
	_selected_label.add_theme_font_size_override("font_size", 16)
	right.add_child(_selected_label)

	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	right.add_child(grid)
	for hex_value in _catalog_swatches():
		var button := Button.new()
		button.custom_minimum_size = Vector2(94, 46)
		button.tooltip_text = "选择 #" + hex_value
		var color := Color.html("#" + hex_value)
		button.add_theme_stylebox_override("normal", _style(color, Color(0.82, 0.86, 0.92, 0.72)))
		button.add_theme_stylebox_override("hover", _style(color.lightened(0.12), Color(1.0, 1.0, 1.0, 1.0)))
		button.add_theme_stylebox_override("pressed", _style(color.darkened(0.08), Color(1.0, 0.86, 0.42, 1.0)))
		button.pressed.connect(choose_swatch.bind(hex_value))
		grid.add_child(button)
		swatch_buttons.append(button)

	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 8)
	main.add_child(bottom)
	_add_bottom_button(bottom, "恢复本局默认配色", _on_defaults)
	_add_bottom_button(bottom, "全部恢复原版颜色", _on_restore)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(spacer)
	_add_bottom_button(bottom, "关闭", close)
	select_player(0)

func _catalog_swatches() -> Array:
	return [
		"4363D8", "35C8FF", "00A8A8", "3CB54B", "2E8B57", "7A52CC",
		"E6194B", "F58231", "FFD447", "FFE119", "FF6B6B", "C2185B",
		"F4F4F0", "D4D4D4", "9E9E9E", "666666", "333333", "000000",
		"0077BB", "44AA99", "88CCEE", "AA4499", "DDCC77", "332288",
	]

func _build_rows() -> void:
	player_rows.clear()
	for child in _rows_box.get_children():
		child.queue_free()
	for i in range(_players.size()):
		var player: Dictionary = _players[i]
		var row := PanelContainer.new()
		row.custom_minimum_size = Vector2(0, 52)
		row.add_theme_stylebox_override("panel", _style(Color(0.075, 0.095, 0.125, 0.96)))
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 8)
		row.add_child(hb)
		var label := Label.new()
		label.text = "%s · %s" % [player["label"], player["seat"]]
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.add_theme_font_size_override("font_size", 15)
		hb.add_child(label)
		var preview := ColorRect.new()
		preview.custom_minimum_size = Vector2(52, 28)
		preview.color = get_current_color(player)
		hb.add_child(preview)
		var choose := Button.new()
		choose.text = "选色"
		choose.custom_minimum_size = Vector2(66, 34)
		choose.pressed.connect(select_player.bind(i))
		hb.add_child(choose)
		_rows_box.add_child(row)
		player_rows.append({"root": row, "preview": preview, "button": choose})

func _add_bottom_button(parent: HBoxContainer, text: String, callback: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(0, 38)
	button.pressed.connect(callback)
	parent.add_child(button)

func select_player(index: int) -> void:
	if index < 0 or index >= _players.size():
		return
	_selected = index
	var player: Dictionary = _players[_selected]
	if _selected_label != null:
		_selected_label.text = "为 %s（%s）选色" % [player["label"], player["seat"]]
		_selected_label.add_theme_color_override("font_color", get_current_color(player))

func choose_swatch(hex_value: String) -> void:
	if _selected < 0 or _selected >= _players.size() or hex_value not in _catalog_swatches():
		return
	var player: Dictionary = _players[_selected]
	var color := Color.html("#" + hex_value)
	_overrides[player["id"]] = color
	_refresh_previews()
	select_player(_selected)
	var callback = _callbacks.get("choose")
	if callback is Callable and callback.is_valid():
		callback.call(player["id"], color)

func get_current_color(player: Dictionary) -> Color:
	return _overrides.get(player["id"], player["native_color"])

func _refresh_previews() -> void:
	for i in range(player_rows.size()):
		player_rows[i]["preview"].color = get_current_color(_players[i])

func _on_defaults() -> void:
	_overrides.clear()
	_refresh_previews()
	select_player(_selected)
	var callback = _callbacks.get("defaults")
	if callback is Callable and callback.is_valid():
		callback.call()

func _on_restore() -> void:
	_overrides.clear()
	_refresh_previews()
	select_player(_selected)
	var callback = _callbacks.get("restore")
	if callback is Callable and callback.is_valid():
		callback.call()

func close() -> void:
	if not _is_open:
		return
	_is_open = false
	var callback = _callbacks.get("close")
	if callback is Callable and callback.is_valid():
		callback.call()
	queue_free()
