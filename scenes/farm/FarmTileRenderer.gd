extends RefCounted

static var _coord_cache: Dictionary = {}
static var _seed_crop_cache: Dictionary = {}
static var _seed_cache_size: int = -1

static func draw_tiles(canvas: Variant, tiles: Dictionary, target_grid_pos: Vector2i, tile_size: int) -> void:
	var cull_rect := Rect2()
	var do_cull: bool = false
	var vp: Viewport = canvas.get_viewport() if canvas != null and canvas.has_method("get_viewport") else null
	if vp != null:
		var gtrans: Transform2D = canvas.get_global_transform()
		var to_local: Transform2D = (vp.get_canvas_transform() * gtrans).affine_inverse()
		cull_rect = (to_local * vp.get_visible_rect()).grow(float(tile_size) * 2.0)
		do_cull = true
	for k in tiles.keys():
		var key: String = str(k)
		var gx: int = 0
		var gy: int = 0
		if _coord_cache.has(key):
			var cached: Vector2i = _coord_cache[key]
			gx = cached.x
			gy = cached.y
		else:
			var parts: PackedStringArray = key.split(",")
			if parts.size() != 2:
				continue
			gx = int(parts[0])
			gy = int(parts[1])
			_coord_cache[key] = Vector2i(gx, gy)
		var state: Dictionary = tiles[k]
		var rect := Rect2(gx * tile_size, gy * tile_size, tile_size, tile_size)
		if do_cull and not cull_rect.intersects(rect):
			continue

		if state.get("tilled", false):
			var soil_color := Color(0.26, 0.15, 0.07) if state.get("watered", false) else Color(0.45, 0.28, 0.14)
			canvas.draw_rect(rect.grow(-1.0), soil_color)
			if state.get("watered", false):
				canvas.draw_rect(Rect2(rect.position + Vector2(2, 2), Vector2(3, 3)), Color(0.35, 0.72, 0.98, 0.85))

		var crop_id: String = state.get("crop_id", "")
		if crop_id != "":
			if state.get("withered", false):
				canvas.draw_rect(Rect2(rect.position + Vector2(4, 4), Vector2(8, 8)), Color(0.42, 0.36, 0.30))
			elif state.get("ready", false):
				canvas.draw_rect(Rect2(rect.position + Vector2(2, 2), Vector2(12, 12)), Color(0.95, 0.85, 0.25))
				canvas.draw_rect(Rect2(rect.position + Vector2(2, 2), Vector2(12, 12)), Color(1.0, 0.96, 0.65, 0.9), false, 1.0)
				canvas.draw_rect(Rect2(rect.position + Vector2(4, 4), Vector2(3, 3)), Color(1.0, 1.0, 0.88))
			else:
				var days: int = int(state.get("days_grown", 0))
				var crop_def: Dictionary = GameData.get_crop(crop_id)
				var total_days: int = maxi(1, int(crop_def.get("total_days", 4)))
				var sz: float = clampf(4.0 + float(days) * 2.0, 4.0, 10.0)
				var offset: float = (tile_size - sz) * 0.5
				canvas.draw_rect(Rect2(rect.position + Vector2(offset, offset), Vector2(sz, sz)), Color(0.30, 0.82, 0.30))
				# Mini growth progress bar & dry indicator
				var prog_w: float = clampf(float(days) / float(total_days), 0.0, 1.0) * 12.0
				canvas.draw_rect(Rect2(rect.position + Vector2(2, 13), Vector2(12, 2)), Color(0.08, 0.08, 0.08, 0.7))
				if prog_w > 0.0:
					canvas.draw_rect(Rect2(rect.position + Vector2(2, 13), Vector2(prog_w, 2)), Color(0.55, 0.95, 0.40))
				if not state.get("watered", false):
					canvas.draw_rect(Rect2(rect.position + Vector2(11, 2), Vector2(3, 3)), Color(1.0, 0.65, 0.20, 0.9))

		if state.get("tree", false):
			canvas.draw_rect(Rect2(rect.position + Vector2(6, 9), Vector2(4, 6)), Color(0.42, 0.24, 0.12))
			canvas.draw_rect(Rect2(rect.position + Vector2(3, 2), Vector2(10, 8)), Color(0.18, 0.56, 0.22))

		if state.get("sprinkler", false):
			canvas.draw_rect(Rect2(rect.position + Vector2(5, 5), Vector2(6, 6)), Color(0.45, 0.85, 0.95))

		if state.get("scarecrow", false):
			canvas.draw_rect(Rect2(rect.position + Vector2(5, 3), Vector2(6, 10)), Color(0.95, 0.55, 0.20))

	# Target tile cursor & Lv.2 / Sprinkler area preview
	var active_id: String = InventoryManager.get_active_item().get("item_id", "")
	if (active_id == "tool_hoe" and InventoryManager.get_meta("hoe_lv2", false)) or (active_id == "tool_watering_can" and InventoryManager.get_meta("watering_lv2", false)):
		for off in [Vector2i(-1, 0), Vector2i.ZERO, Vector2i(1, 0)]:
			var p: Vector2i = target_grid_pos + off
			canvas.draw_rect(Rect2(p.x * tile_size, p.y * tile_size, tile_size, tile_size), Color(0.4, 0.9, 1.0, 0.45), false, 1.0)
	elif active_id == "craft_sprinkler":
		for dx in [-1, 0, 1]:
			for dy in [-1, 0, 1]:
				var p: Vector2i = target_grid_pos + Vector2i(dx, dy)
				canvas.draw_rect(Rect2(p.x * tile_size, p.y * tile_size, tile_size, tile_size), Color(0.45, 0.85, 0.95, 0.35), false, 1.0)
	var cursor_color := Color(1.0, 1.0, 1.0, 0.65)
	if active_id.begins_with("seed_"):
		if _seed_cache_size != GameData.crops.size():
			_seed_crop_cache.clear()
			for cid in GameData.crops.keys():
				_seed_crop_cache[str(GameData.crops[cid].get("seed_item_id", ""))] = str(cid)
			_seed_cache_size = GameData.crops.size()
		var seed_crop_id: String = str(_seed_crop_cache.get(active_id, ""))
		var seed_crop_def: Dictionary = GameData.get_crop(seed_crop_id) if seed_crop_id != "" else {}
		var season_ok: bool = seed_crop_id != "" and (TimeManager.get_season() in seed_crop_def.get("seasons", []))
		var target_key: String = "%d,%d" % [target_grid_pos.x, target_grid_pos.y]
		var target_state: Dictionary = tiles.get(target_key, {})
		var tile_ready_plant: bool = target_state.get("tilled", false) and str(target_state.get("crop_id", "")) == "" and not target_state.get("tree", false)
		var crop_ready: bool = target_state.get("ready", false) and str(target_state.get("crop_id", "")) != ""
		if season_ok and (tile_ready_plant or crop_ready):
			cursor_color = Color(0.35, 0.92, 0.42, 0.85)
		else:
			cursor_color = Color(0.92, 0.30, 0.30, 0.55)
	var cursor_rect := Rect2(target_grid_pos.x * tile_size, target_grid_pos.y * tile_size, tile_size, tile_size)
	canvas.draw_rect(cursor_rect, cursor_color, false, 1.0)
