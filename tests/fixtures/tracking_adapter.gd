extends RefCounted

var apply_count := 0
var restore_count := 0

func apply(_target, _friend: Color, _enemy: Color) -> bool:
	apply_count += 1
	return true

func apply_player_colors(_target, _players: Array, _overrides: Dictionary) -> bool:
	apply_count += 1
	return true

func restore() -> void:
	restore_count += 1
