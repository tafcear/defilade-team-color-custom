extends RefCounted

var settings := {
	"enabled": true,
	"radar_enabled": true,
	"unit_marks_enabled": true,
	"preset": "原版蓝红",
	"friend_r": 41, "friend_g": 97, "friend_b": 189,
	"enemy_r": 199, "enemy_g": 56, "enemy_b": 41,
}

func is_online_mp() -> bool:
	return false

func get_setting(key: String, default_value = null):
	return settings.get(key, default_value)
