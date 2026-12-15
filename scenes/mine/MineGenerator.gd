extends Node

const FLOOR_WIDTH: int = 16
const FLOOR_HEIGHT: int = 12

# Returns Dictionary: "x,y" -> { type: "rock"|"copper"|"iron"|"gold"|"ladder", hp: int }
func generate_floor(floor_num: int) -> Dictionary:
	var layout: Dictionary = {}
	var rock_count: int = randi_range(12, 22)
	var attempts: int = 0
	var max_attempts: int = rock_count * 8

	while layout.size() < rock_count and attempts < max_attempts:
		attempts += 1
		var x: int = randi_range(1, FLOOR_WIDTH - 2)
		var y: int = randi_range(1, FLOOR_HEIGHT - 2)
		var k := "%d,%d" % [x, y]
		if not layout.has(k):
			layout[k] = _roll_node(floor_num)

	return layout

func _roll_node(floor_num: int) -> Dictionary:
	var r: float = randf()
	if floor_num >= 10 and r < 0.12:
		return { "type": "slime", "hp": 2 }
	elif floor_num >= 25 and r < 0.25:
		return { "type": "gold", "hp": 4 }
	elif floor_num >= 10 and r < 0.35:
		return { "type": "iron", "hp": 3 }
	elif r < 0.35:
		return { "type": "copper", "hp": 2 }
	return { "type": "rock", "hp": 1 }

func mine_at_floor(floor_num: int) -> Dictionary:
	var r: float = randf()
	var item_id: String = "res_stone"
	if floor_num >= 20 and r < 0.35:
		item_id = "ore_gold"
	elif floor_num >= 15 and r < 0.20:
		item_id = "ore_gold"
	elif floor_num >= 5 and r < 0.35:
		item_id = "ore_iron"
	elif r < 0.55:
		item_id = "ore_copper"
	var found_ladder: bool = randf() < 0.35
	return { "item_id": item_id, "found_ladder": found_ladder }

func mine_from_layout(layout: Dictionary, floor_num: int) -> Dictionary:
	if layout.is_empty():
		return mine_at_floor(floor_num)
	var keys := layout.keys()
	var k: String = keys[randi() % keys.size()]
	var node: Dictionary = layout[k]
	layout.erase(k)
	var item_id: String = "res_stone"
	match node.get("type", "rock"):
		"slime":
			item_id = "prod_slime_jelly"
		"copper":
			item_id = "ore_copper"
		"iron":
			item_id = "ore_iron"
		"gold":
			item_id = "ore_gold"
	var found_ladder: bool = layout.is_empty() or randf() < 0.35
	return { "item_id": item_id, "found_ladder": found_ladder }
