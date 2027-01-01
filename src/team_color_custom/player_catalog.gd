extends RefCounted

const SWATCHES := [
	"4363D8", "35C8FF", "00A8A8", "3CB54B", "2E8B57", "7A52CC",
	"E6194B", "F58231", "FFD447", "FFE119", "FF6B6B", "C2185B",
	"F4F4F0", "D4D4D4", "9E9E9E", "666666", "333333", "000000",
	"0077BB", "44AA99", "88CCEE", "AA4499", "DDCC77", "332288",
]

static func color_key(color: Color) -> String:
	return "%02X%02X%02X" % [
		clampi(int(round(color.r * 255.0)), 0, 255),
		clampi(int(round(color.g * 255.0)), 0, 255),
		clampi(int(round(color.b * 255.0)), 0, 255),
	]

static func color_from_hex(value: String) -> Color:
	return Color.html("#" + value.trim_prefix("#"))

static func scan(marks, identity: Dictionary) -> Array:
	var groups := {}
	for side in ["ours", "theirs"]:
		var entries = marks.get(side) if not (marks is Dictionary) else marks.get(side, [])
		for entry in entries:
			if not (entry is Dictionary) or not (entry.get("col") is Color):
				continue
			var native_color: Color = entry["col"]
			var native_key := color_key(native_color)
			var player_id: String = side + ":" + native_key
			if not groups.has(player_id):
				var known: Dictionary = identity.get(native_key, {})
				var seat := str(known.get("seat", side + "-" + str(groups.size() + 1)))
				var label := str(known.get("label", "友军" if side == "ours" else "敌方"))
				groups[player_id] = {
					"id": player_id,
					"side": side,
					"native_key": native_key,
					"native_color": native_color,
					"seat": seat,
					"label": label,
					"is_local": false,
					"entry_count": 0,
				}
			var group: Dictionary = groups[player_id]
			group["entry_count"] = int(group["entry_count"]) + 1
			if bool(entry.get("mine", false)):
				group["is_local"] = true
				group["label"] = "我"
	var players := groups.values()
	players.sort_custom(func(a, b):
		if a["side"] != b["side"]:
			return a["side"] == "ours"
		if bool(a["is_local"]) != bool(b["is_local"]):
			return bool(a["is_local"])
		return str(a["seat"]).naturalnocasecmp_to(str(b["seat"])) < 0
	)
	return players
