extends Node

const FLOOR_WIDTH: int = 16
const FLOOR_HEIGHT: int = 12

# Returns Dictionary: "x,y" -> { type: "rock"|"copper"|"iron"|"gold"|"ladder", hp: int }
func generate_floor(floor_num: int) -> Dictionary:
	var layout: Dictionary = {}
	var rock_count: int = randi_range(12, 22)

	for i in range(rock_count):
		var x: int = randi_range(1, FLOOR_WIDTH - 2)
		var y: int = randi_range(1, FLOOR_HEIGHT - 2)
		var k := "%d,%d" % [x, y]
		if layout.has(k):
			continue
		layout[k] = _roll_node(floor_num)

	return layout

func _roll_node(floor_num: int) -> Dictionary:
	var r: float = randf()
	if floor_num >= 25 and r < 0.18:
		return { "type": "gold", "hp": 4 }
	elif floor_num >= 10 and r < 0.25:
		return { "type": "iron", "hp": 3 }
	elif r < 0.30:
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
