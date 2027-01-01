extends RefCounted

func is_online_mp() -> bool:
	return true

func get_setting(_key: String, default_value = null):
	return true if _key == "enabled" else default_value
