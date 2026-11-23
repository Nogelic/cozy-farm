extends Node2D

const TILE_SIZE: int = 16

# Key: "x,y" -> { tilled: bool, watered: bool, crop_id: String, days_grown: int, withered: bool, ready: bool }
var tiles: Dictionary = {}
var target_grid_pos: Vector2i = Vector2i.ZERO

func _ready() -> void:
	EventBus.tile_interacted.connect(_on_tile_interacted)
	EventBus.day_started.connect(_on_day_started)

func set_tiles_data(data: Dictionary) -> void:
	tiles = data.duplicate(true)
	queue_redraw()

func set_target_grid_pos(pos: Vector2i) -> void:
	if pos != target_grid_pos:
		target_grid_pos = pos
		queue_redraw()

func _draw() -> void:
	for k in tiles.keys():
		var parts: PackedStringArray = k.split(",")
		if parts.size() != 2:
			continue
		var gx: int = int(parts[0])
		var gy: int = int(parts[1])
		var state: Dictionary = tiles[k]
		var rect := Rect2(gx * TILE_SIZE, gy * TILE_SIZE, TILE_SIZE, TILE_SIZE)

		if state.get("tilled", false):
			var soil_color := Color(0.26, 0.15, 0.07) if state.get("watered", false) else Color(0.45, 0.28, 0.14)
			draw_rect(rect.grow(-1.0), soil_color)

		var crop_id: String = state.get("crop_id", "")
		if crop_id != "":
			if state.get("withered", false):
				draw_rect(Rect2(rect.position + Vector2(4, 4), Vector2(8, 8)), Color(0.42, 0.36, 0.30))
			elif state.get("ready", false):
				draw_rect(Rect2(rect.position + Vector2(2, 2), Vector2(12, 12)), Color(0.95, 0.85, 0.25))
			else:
				var days: int = state.get("days_grown", 0)
				var sz: float = clampf(4.0 + float(days) * 2.0, 4.0, 10.0)
				var offset: float = (TILE_SIZE - sz) * 0.5
				draw_rect(Rect2(rect.position + Vector2(offset, offset), Vector2(sz, sz)), Color(0.30, 0.82, 0.30))

	# Target tile cursor
	var cursor_rect := Rect2(target_grid_pos.x * TILE_SIZE, target_grid_pos.y * TILE_SIZE, TILE_SIZE, TILE_SIZE)
	draw_rect(cursor_rect, Color(1.0, 1.0, 1.0, 0.65), false, 1.0)

func _key(pos: Vector2i) -> String:
	return "%d,%d" % [pos.x, pos.y]

func _on_tile_interacted(grid_pos: Vector2i, item_id: String) -> void:
	var k := _key(grid_pos)
	var state: Dictionary = tiles.get(k, {})

	if item_id == "tool_hoe":
		if state.is_empty() and InventoryManager.consume_stamina(2):
			tiles[k] = { "tilled": true, "watered": false, "crop_id": "", "days_grown": 0, "withered": false, "ready": false }
	elif item_id == "tool_watering_can":
		if not state.is_empty() and state.get("tilled", false) and InventoryManager.consume_stamina(2):
			state["watered"] = true
	elif item_id == "tool_scythe":
		if state.get("withered", false):
			state["crop_id"] = ""
			state["withered"] = false
			state["days_grown"] = 0
			state["ready"] = false
	elif item_id.begins_with("seed_"):
		if state.get("tilled", false) and state.get("crop_id", "") == "":
			var crop_id := _find_crop_by_seed(item_id)
			if crop_id != "":
				var crop_def := GameData.get_crop(crop_id)
				if TimeManager.get_season() in crop_def.get("seasons", []):
					if InventoryManager.remove_item_at(InventoryManager.active_slot, 1):
						state["crop_id"] = crop_id
						state["days_grown"] = 0
						state["ready"] = false
	elif state.get("ready", false):
		_harvest_tile(state)

func _harvest_tile(state: Dictionary) -> void:
	var crop_def := GameData.get_crop(state["crop_id"])
	if crop_def.is_empty():
		return
	var harvest_id: String = crop_def.get("harvest_item_id", "")
	if InventoryManager.add_item(harvest_id, crop_def.get("harvest_min", 1)):
		var regrow: int = crop_def.get("regrow_days", 0)
		if regrow > 0:
			state["ready"] = false
			state["days_grown"] = crop_def.get("total_days", 4) - regrow
		else:
			state["crop_id"] = ""
			state["days_grown"] = 0
			state["ready"] = false

func _on_day_started(_year: int, season: String, _day: int, weather: String) -> void:
	var is_raining: bool = (weather == "rain" or weather == "storm")
	for k in tiles.keys():
		var state: Dictionary = tiles[k]
		var crop_id: String = state.get("crop_id", "")
		if crop_id != "" and not state.get("withered", false):
			var crop_def := GameData.get_crop(crop_id)
			if not (season in crop_def.get("seasons", [])):
				state["withered"] = true
			elif state.get("watered", false):
				state["days_grown"] += 1
				if state["days_grown"] >= crop_def.get("total_days", 4):
					state["ready"] = true
		state["watered"] = is_raining
	queue_redraw()

func _find_crop_by_seed(seed_id: String) -> String:
	for cid in GameData.crops.keys():
		if GameData.crops[cid].get("seed_item_id", "") == seed_id:
			return cid
	return ""
