extends Node2D

const TILE_SIZE: int = 16

# Key: "x,y" -> { tilled: bool, watered: bool, crop_id: String, days_grown: int, withered: bool, ready: bool }
var tiles: Dictionary = {}
var target_grid_pos: Vector2i = Vector2i.ZERO

func _ready() -> void:
	EventBus.tile_interacted.connect(_on_tile_interacted)
	EventBus.day_started.connect(_on_day_started)
	if tiles.is_empty():
		_spawn_trees(6)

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
			if state.get("watered", false):
				draw_rect(Rect2(rect.position + Vector2(2, 2), Vector2(3, 3)), Color(0.35, 0.72, 0.98, 0.85))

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

		if state.get("tree", false):
			draw_rect(Rect2(rect.position + Vector2(6, 9), Vector2(4, 6)), Color(0.42, 0.24, 0.12))
			draw_rect(Rect2(rect.position + Vector2(3, 2), Vector2(10, 8)), Color(0.18, 0.56, 0.22))

		if state.get("sprinkler", false):
			draw_rect(Rect2(rect.position + Vector2(5, 5), Vector2(6, 6)), Color(0.45, 0.85, 0.95))

		if state.get("scarecrow", false):
			draw_rect(Rect2(rect.position + Vector2(5, 3), Vector2(6, 10)), Color(0.95, 0.55, 0.20))

	# Target tile cursor & Lv.2 / Sprinkler area preview
	var active_id: String = InventoryManager.get_active_item().get("item_id", "")
	if (active_id == "tool_hoe" and InventoryManager.get_meta("hoe_lv2", false)) or (active_id == "tool_watering_can" and InventoryManager.get_meta("watering_lv2", false)):
		for off in [Vector2i(-1, 0), Vector2i.ZERO, Vector2i(1, 0)]:
			var p: Vector2i = target_grid_pos + off
			draw_rect(Rect2(p.x * TILE_SIZE, p.y * TILE_SIZE, TILE_SIZE, TILE_SIZE), Color(0.4, 0.9, 1.0, 0.45), false, 1.0)
	elif active_id == "craft_sprinkler":
		for dx in [-1, 0, 1]:
			for dy in [-1, 0, 1]:
				var p: Vector2i = target_grid_pos + Vector2i(dx, dy)
				draw_rect(Rect2(p.x * TILE_SIZE, p.y * TILE_SIZE, TILE_SIZE, TILE_SIZE), Color(0.45, 0.85, 0.95, 0.35), false, 1.0)
	var cursor_rect := Rect2(target_grid_pos.x * TILE_SIZE, target_grid_pos.y * TILE_SIZE, TILE_SIZE, TILE_SIZE)
	draw_rect(cursor_rect, Color(1.0, 1.0, 1.0, 0.65), false, 1.0)

func _key(pos: Vector2i) -> String:
	return "%d,%d" % [pos.x, pos.y]

func _on_tile_interacted(grid_pos: Vector2i, item_id: String) -> void:
	var k := _key(grid_pos)
	var state: Dictionary = tiles.get(k, {})

	if item_id == "tool_hoe":
		if not InventoryManager.consume_stamina(2):
			EventBus.toast_requested.emit("Stamina habis! Makan atau tidur.")
			return
		var offsets: Array[Vector2i] = [Vector2i.ZERO]
		if InventoryManager.get_meta("hoe_lv2", false):
			offsets = [Vector2i(-1, 0), Vector2i.ZERO, Vector2i(1, 0)]
		var tilled_any: bool = false
		for off in offsets:
			var p: Vector2i = grid_pos + off
			var pk: String = _key(p)
			if tiles.get(pk, {}).is_empty():
				tiles[pk] = { "tilled": true, "watered": false, "crop_id": "", "days_grown": 0, "withered": false, "ready": false }
				_spawn_vfx(p, Color(0.55, 0.35, 0.18))
				tilled_any = true
		if tilled_any:
			AudioManager.play_sfx_named("till")
	elif item_id == "tool_watering_can":
		var offsets: Array[Vector2i] = [Vector2i.ZERO]
		if InventoryManager.get_meta("watering_lv2", false):
			offsets = [Vector2i(-1, 0), Vector2i.ZERO, Vector2i(1, 0)]
		var has_tilled: bool = false
		for off in offsets:
			var pk: String = _key(grid_pos + off)
			if tiles.has(pk) and tiles[pk].get("tilled", false):
				has_tilled = true
				break
		if has_tilled:
			if not InventoryManager.consume_stamina(2):
				EventBus.toast_requested.emit("Stamina habis! Makan atau tidur.")
				return
			for off in offsets:
				var p: Vector2i = grid_pos + off
				var pk: String = _key(p)
				if tiles.has(pk) and tiles[pk].get("tilled", false):
					tiles[pk]["watered"] = true
					_spawn_vfx(p, Color(0.35, 0.72, 0.98))
			AudioManager.play_sfx_named("water")
	elif item_id == "tool_axe":
		if state.get("tree", false):
			var wood_qty: int = randi_range(6, 10)
			if not InventoryManager.consume_stamina(3):
				EventBus.toast_requested.emit("Stamina habis! Makan atau tidur.")
				return
			if not InventoryManager.add_item("res_wood", wood_qty):
				EventBus.toast_requested.emit("Tas penuh!")
				return
			tiles.erase(k)
			AudioManager.play_sfx_named("till")
			_spawn_vfx(grid_pos, Color(0.45, 0.28, 0.14))
			EventBus.toast_requested.emit("+%d Kayu!" % wood_qty)
		elif state.get("sprinkler", false):
			if not InventoryManager.add_item("craft_sprinkler", 1):
				EventBus.toast_requested.emit("Tas penuh!")
				return
			state.erase("sprinkler")
			AudioManager.play_sfx_named("till")
		elif state.get("scarecrow", false):
			if not InventoryManager.add_item("craft_scarecrow", 1):
				EventBus.toast_requested.emit("Tas penuh!")
				return
			state.erase("scarecrow")
			AudioManager.play_sfx_named("till")
	elif item_id == "tool_scythe":
		if state.get("withered", false):
			state["crop_id"] = ""
			state["withered"] = false
			state["days_grown"] = 0
			state["ready"] = false
			AudioManager.play_sfx_named("till")
			_spawn_vfx(grid_pos, Color(0.55, 0.50, 0.42))
	elif item_id.begins_with("seed_"):
		if state.get("tilled", false) and state.get("crop_id", "") == "" and not state.get("tree", false):
			var crop_id := _find_crop_by_seed(item_id)
			if crop_id != "":
				var crop_def := GameData.get_crop(crop_id)
				if TimeManager.get_season() in crop_def.get("seasons", []):
					if InventoryManager.remove_item_at(InventoryManager.active_slot, 1):
						state["crop_id"] = crop_id
						state["days_grown"] = 0
						state["ready"] = false
						AudioManager.play_sfx_named("plant")
						_spawn_vfx(grid_pos, Color(0.40, 0.85, 0.40))
				else:
					EventBus.toast_requested.emit("Benih tidak cocok musim ini!")
	elif item_id == "craft_sprinkler":
		_place_farm_object(grid_pos, k, state, "sprinkler", Color(0.45, 0.85, 0.95))
	elif item_id == "craft_scarecrow":
		_place_farm_object(grid_pos, k, state, "scarecrow", Color(0.95, 0.55, 0.20))
	elif state.get("ready", false):
		_harvest_tile(state, grid_pos)

func _place_farm_object(grid_pos: Vector2i, k: String, state: Dictionary, prop: String, vfx_color: Color) -> void:
	if state.get(prop, false) or state.get("tree", false):
		return
	if InventoryManager.remove_item_at(InventoryManager.active_slot, 1):
		if state.is_empty():
			tiles[k] = { "tilled": false, "watered": false, "crop_id": "", "days_grown": 0, "withered": false, "ready": false, prop: true }
		else:
			state[prop] = true
		AudioManager.play_sfx_named("plant")
		_spawn_vfx(grid_pos, vfx_color)

func _harvest_tile(state: Dictionary, grid_pos: Vector2i = Vector2i.ZERO) -> void:
	var crop_def := GameData.get_crop(state["crop_id"])
	if crop_def.is_empty():
		return
	var harvest_id: String = crop_def.get("harvest_item_id", "")
	var has_scarecrow: bool = _has_scarecrow_near(grid_pos)
	var r: float = randf()
	var quality: int = 0
	if has_scarecrow:
		quality = 2 if r < 0.15 else (1 if r < 0.50 else 0)
	else:
		quality = 2 if r < 0.05 else (1 if r < 0.20 else 0)
	if state["crop_id"] == "crop_moonberry" and TimeManager.minute_of_day >= 1080:
		quality = max(quality, 1)
	if InventoryManager.add_item(harvest_id, crop_def.get("harvest_min", 1), quality):
		AudioManager.play_sfx_named("harvest")
		_spawn_vfx(grid_pos, Color(0.98, 0.86, 0.25))
		if quality > 0:
			var q_tag: String = "★★" if quality == 2 else "★"
			EventBus.toast_requested.emit("Panen kualitas %s!" % q_tag)
		var regrow: int = crop_def.get("regrow_days", 0)
		if regrow > 0:
			state["ready"] = false
			state["days_grown"] = crop_def.get("total_days", 4) - regrow
		else:
			state["crop_id"] = ""
			state["days_grown"] = 0
			state["ready"] = false

func _has_scarecrow_near(grid_pos: Vector2i) -> bool:
	for dx in range(-2, 3):
		for dy in range(-2, 3):
			var nk := "%d,%d" % [grid_pos.x + dx, grid_pos.y + dy]
			if tiles.has(nk) and tiles[nk].get("scarecrow", false):
				return true
	return false

func _spawn_trees(target_count: int) -> void:
	var existing: int = 0
	for k in tiles.keys():
		if tiles[k].get("tree", false):
			existing += 1
	var attempts: int = 0
	while existing < target_count and attempts < 40:
		attempts += 1
		var tx: int = randi_range(2, 18)
		var ty: int = randi_range(2, 10)
		var tk := "%d,%d" % [tx, ty]
		if not tiles.has(tk):
			tiles[tk] = { "tilled": false, "watered": false, "crop_id": "", "days_grown": 0, "withered": false, "ready": false, "tree": true }
			existing += 1

func _spawn_vfx(grid_pos: Vector2i, color: Color) -> void:
	var p := CPUParticles2D.new()
	p.position = Vector2(grid_pos.x * TILE_SIZE + TILE_SIZE * 0.5, grid_pos.y * TILE_SIZE + TILE_SIZE * 0.5)
	p.emitting = true
	p.one_shot = true
	p.amount = 10
	p.lifetime = 0.35
	p.explosiveness = 0.9
	p.direction = Vector2(0, -1)
	p.spread = 110.0
	p.initial_velocity_min = 18.0
	p.initial_velocity_max = 38.0
	p.gravity = Vector2(0, 90)
	p.scale_amount_min = 1.5
	p.scale_amount_max = 2.5
	p.color = color
	add_child(p)
	get_tree().create_timer(0.45).timeout.connect(p.queue_free)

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
				var growth_step: int = 2 if (crop_id == "crop_glowshroom" and is_raining) else 1
				state["days_grown"] += growth_step
				if state["days_grown"] >= crop_def.get("total_days", 4):
					state["ready"] = true
		state["watered"] = is_raining
	# Auto-water 3x3 around placed sprinklers
	for k in tiles.keys():
		if tiles[k].get("sprinkler", false):
			var parts: PackedStringArray = k.split(",")
			if parts.size() == 2:
				var sx: int = int(parts[0])
				var sy: int = int(parts[1])
				for dx in range(-1, 2):
					for dy in range(-1, 2):
						var nk := "%d,%d" % [sx + dx, sy + dy]
						if tiles.has(nk) and tiles[nk].get("tilled", false):
							tiles[nk]["watered"] = true
	# Respawn trees slowly up to 6
	_spawn_trees(6)
	queue_redraw()

func _find_crop_by_seed(seed_id: String) -> String:
	for cid in GameData.crops.keys():
		if GameData.crops[cid].get("seed_item_id", "") == seed_id:
			return cid
	return ""
