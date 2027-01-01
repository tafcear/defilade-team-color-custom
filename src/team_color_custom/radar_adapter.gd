extends RefCounted

var _store = null

func _init(store_script) -> void:
	_store = store_script.new()

func apply(radar: Control, friend: Color, enemy: Color) -> bool:
	if radar == null or not is_instance_valid(radar):
		return false
	var friend_ok: bool = _store.recolor_property(radar, "COL_FRIEND", friend)
	var enemy_ok: bool = _store.recolor_property(radar, "COL_ENEMY", enemy)
	var live_ok: bool = _store.recolor_property(radar, "COL_LIVE", friend)
	if friend_ok and enemy_ok and live_ok:
		radar.queue_redraw()
		return true
	_store.restore_all()
	radar.queue_redraw()
	return false

func restore() -> void:
	_store.restore_all()
