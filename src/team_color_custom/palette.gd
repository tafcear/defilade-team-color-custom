extends RefCounted

const PRESET_NAMES := ["原版蓝红", "青橙高辨识", "蓝黄高对比", "自定义"]
const PRESETS := {
	"原版蓝红": {"friend": [41, 97, 189], "enemy": [199, 56, 41]},
	"青橙高辨识": {"friend": [53, 200, 255], "enemy": [255, 138, 61]},
	"蓝黄高对比": {"friend": [77, 159, 255], "enemy": [255, 212, 71]},
}

static func get_preset(preset_name: String) -> Dictionary:
	var data: Dictionary = PRESETS.get(preset_name, PRESETS["原版蓝红"])
	return {
		"friend": Color8(data["friend"][0], data["friend"][1], data["friend"][2]),
		"enemy": Color8(data["enemy"][0], data["enemy"][1], data["enemy"][2]),
	}

static func from_channels(values: Dictionary, prefix: String) -> Color:
	return Color(
		clampi(int(values.get(prefix + "_r", 0)), 0, 255) / 255.0,
		clampi(int(values.get(prefix + "_g", 0)), 0, 255) / 255.0,
		clampi(int(values.get(prefix + "_b", 0)), 0, 255) / 255.0,
		1.0
	)
