extends RefCounted

const STYLE_FIELDS := ["bg_color", "border_color", "shadow_color"]

var _records: Dictionary = {}
var conflicts: Array[String] = []

func _has_prop(obj: Object, prop_name: String) -> bool:
	for p in obj.get_property_list():
		if str(p.get("name", "")) == prop_name:
			return true
	return false

func _style_signature(style: StyleBox) -> String:
	var parts := PackedStringArray()
	for p in style.get_property_list():
		var usage := int(p.get("usage", 0))
		if (usage & PROPERTY_USAGE_STORAGE) == 0:
			continue
		var prop_name := str(p.get("name", ""))
		parts.append("%s=%s" % [prop_name, str(style.get(prop_name))])
	return "|".join(parts)

func recolor_property(node: Object, prop_name: String, color: Color) -> bool:
	if node == null or not is_instance_valid(node) or not _has_prop(node, prop_name):
		return false
	var before_v = node.get(prop_name)
	if not (before_v is Color):
		return false
	var before: Color = before_v
	var key := "%d:p:%s" % [node.get_instance_id(), prop_name]
	if not _records.has(key):
		_records[key] = {
			"kind": "property",
			"node": node,
			"original": before,
			"applied": before,
			"prop": prop_name,
		}
	var rec: Dictionary = _records[key]
	if node.get(prop_name) != rec["applied"]:
		conflicts.append("属性已被其他修改接管：" + prop_name)
		return false
	var desired := Color(color.r, color.g, color.b, before.a)
	node.set(prop_name, desired)
	if node.get(prop_name) != desired:
		node.set(prop_name, before)
		return false
	rec["applied"] = desired
	return true

func recolor_stylebox(control: Control, theme_name: String, field: String, color: Color) -> bool:
	if control == null or not is_instance_valid(control) or field not in STYLE_FIELDS:
		return false
	var key := "%d:s:%s" % [control.get_instance_id(), theme_name]
	if not _records.has(key):
		var effective = control.get_theme_stylebox(theme_name)
		if not (effective is StyleBoxFlat):
			return false
		var had_override := control.has_theme_stylebox_override(theme_name)
		var original_override = control.get_theme_stylebox(theme_name) if had_override else null
		var work = effective.duplicate()
		control.add_theme_stylebox_override(theme_name, work)
		_records[key] = {
			"kind": "stylebox",
			"node": control,
			"theme": theme_name,
			"had_override": had_override,
			"original_override": original_override,
			"work": work,
			"signature": _style_signature(work),
		}
	var rec: Dictionary = _records[key]
	var work_style = rec["work"]
	if control.get_theme_stylebox(theme_name) != work_style:
		conflicts.append("样式资源已被其他修改接管：" + theme_name)
		return false
	if _style_signature(work_style) != str(rec["signature"]):
		conflicts.append("样式属性已被其他修改接管：" + theme_name)
		return false
	var before: Color = work_style.get(field)
	var desired := Color(color.r, color.g, color.b, before.a)
	work_style.set(field, desired)
	rec["signature"] = _style_signature(work_style)
	return true

func recolor_theme_color(control: Control, theme_name: String, color: Color) -> bool:
	if control == null or not is_instance_valid(control):
		return false
	var key := "%d:c:%s" % [control.get_instance_id(), theme_name]
	if not _records.has(key):
		var had_override := control.has_theme_color_override(theme_name)
		_records[key] = {
			"kind": "theme_color",
			"node": control,
			"theme": theme_name,
			"had_override": had_override,
			"original": control.get_theme_color(theme_name),
			"applied": control.get_theme_color(theme_name),
		}
	var rec: Dictionary = _records[key]
	if not control.has_theme_color_override(theme_name) and _records.size() > 0 and rec["applied"] != rec["original"]:
		conflicts.append("主题颜色覆盖已被移除：" + theme_name)
		return false
	if control.get_theme_color(theme_name) != rec["applied"]:
		conflicts.append("主题颜色已被其他修改接管：" + theme_name)
		return false
	var before: Color = control.get_theme_color(theme_name)
	var desired := Color(color.r, color.g, color.b, before.a)
	control.add_theme_color_override(theme_name, desired)
	rec["applied"] = desired
	return true

func restore_all() -> void:
	for rec in _records.values():
		var node = rec.get("node")
		if node == null or not is_instance_valid(node):
			continue
		match str(rec["kind"]):
			"property":
				if node.get(rec["prop"]) == rec["applied"]:
					node.set(rec["prop"], rec["original"])
			"stylebox":
				var control := node as Control
				var work = rec["work"]
				if control.get_theme_stylebox(rec["theme"]) == work and _style_signature(work) == str(rec["signature"]):
					if rec["had_override"]:
						control.add_theme_stylebox_override(rec["theme"], rec["original_override"])
					else:
						control.remove_theme_stylebox_override(rec["theme"])
			"theme_color":
				var control := node as Control
				if control.has_theme_color_override(rec["theme"]) and control.get_theme_color(rec["theme"]) == rec["applied"]:
					if rec["had_override"]:
						control.add_theme_color_override(rec["theme"], rec["original"])
					else:
						control.remove_theme_color_override(rec["theme"])
	_records.clear()
