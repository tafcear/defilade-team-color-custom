extends CanvasLayer

var ours := [
	{"id": 101, "col": Color(0.24, 0.62, 1.0, 0.85)},
]
var theirs := [
	{"id": 202, "col": Color(0.9, 0.25, 0.2, 0.70)},
]
var _root: Node2D = null

func _init() -> void:
	_root = Node2D.new()
	add_child(_root)
