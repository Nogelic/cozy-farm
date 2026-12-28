extends RefCounted

const TERRAIN_TEX_PATH := "res://assets/sprites/terrain_tileset.png"
const CROPS_TEX_PATH := "res://assets/sprites/crops_and_props.png"
const CURSOR_TEX_PATH := "res://assets/sprites/tile_cursor.png"
const FARM_MIN_GRID: int = -26
const FARM_MAX_GRID: int = 26

const CROP_ROW_MAP := {
	"crop_parsnip": 0,
	"crop_strawberry": 1,
	"crop_melon": 2,
	"crop_pumpkin": 3,
	"crop_moonberry": 4,
	"crop_glowshroom": 5,
}

static var _coord_cache: Dictionary = {}
static var _seed_crop_cache: Dictionary = {}
static var _seed_cache_size: int = -1
static var _cursor_tex: Texture2D = null

static func is_within_farm_bounds(grid_pos: Vector2i) -> bool:
	return grid_pos.x >= FARM_MIN_GRID and grid_pos.x <= FARM_MAX_GRID and grid_pos.y >= FARM_MIN_GRID and grid_pos.y <= FARM_MAX_GRID

static func get_sprinkler_preview_offsets(item_id: String) -> Array[Vector2i]:
	var offsets: Array[Vector2i] = []
	var radius: int = 0
	if item_id == "craft_sprinkler":
		radius = 1
	elif item_id == "sprinkler_lv2":
		radius = 2
	else:
		return offsets
	for dx in range(-radius, radius + 1):
		for dy in range(-radius, radius + 1):
			if dx == 0 and dy == 0:
				continue
			offsets.append(Vector2i(dx, dy))
	return offsets

static func get_cursor_texture() -> Texture2D:
	if _cursor_tex == null and ResourceLoader.exists(CURSOR_TEX_PATH):
		_cursor_tex = load(CURSOR_TEX_PATH) as Texture2D
	return _cursor_tex

static func get_crop_region(crop_id: String, state: Dictionary) -> Rect2:
	var row: int = int(CROP_ROW_MAP.get(crop_id, 0))
	var col: int = 0
	if state.get("withered", false):
		col = 4
	elif state.get("ready", false):
		col = 3
	else:
		var days: int = int(state.get("days_grown", 0))
		var crop_def: Dictionary = GameData.get_crop(crop_id)
		var total_days: int = maxi(1, int(crop_def.get("total_days", 4)))
		var ratio: float = float(days) / float(total_days)
		if days <= 0:
			col = 0
		elif ratio < 0.5:
			col = 1
		else:
			col = 2
	return Rect2(col * 16, row * 16, 16, 16)

static func get_lv2_area_offsets(facing: Vector2) -> Array[Vector2i]:
	if absf(facing.x) > absf(facing.y):
		return [Vector2i(0, -1), Vector2i.ZERO, Vector2i(0, 1)]
	return [Vector2i(-1, 0), Vector2i.ZERO, Vector2i(1, 0)]

static func draw_cursor_overlay(canvas: CanvasItem, tiles: Dictionary, target_grid_pos: Vector2i, tile_size: int, facing_dir: Vector2 = Vector2.DOWN) -> void:
	var active_id: String = InventoryManager.get_active_item().get("item_id", "")
	var cursor_tex := get_cursor_texture()
	if (active_id == "tool_hoe" and InventoryManager.get_meta("hoe_lv2", false)) or (active_id == "tool_watering_can" and InventoryManager.get_meta("watering_lv2", false)):
		for off in get_lv2_area_offsets(facing_dir):
			var p: Vector2i = target_grid_pos + off
			var r := Rect2(p.x * tile_size, p.y * tile_size, tile_size, tile_size)
			if cursor_tex != null:
				canvas.draw_texture_rect(cursor_tex, r, false, Color(0.55, 0.92, 1.0, 0.65))
	var target_key_overlay: String = "%d,%d" % [target_grid_pos.x, target_grid_pos.y]
	var target_state_overlay: Dictionary = tiles.get(target_key_overlay, {})
	var is_held_sprinkler: bool = active_id == "craft_sprinkler" or active_id == "sprinkler_lv2"
	var sprinkler_offsets: Array[Vector2i] = []
	if is_held_sprinkler:
		sprinkler_offsets = get_sprinkler_preview_offsets(active_id)
	elif bool(target_state_overlay.get("sprinkler_lv2", false)):
		sprinkler_offsets = get_sprinkler_preview_offsets("sprinkler_lv2")
	elif bool(target_state_overlay.get("sprinkler", false)):
		sprinkler_offsets = get_sprinkler_preview_offsets("craft_sprinkler")

	if not sprinkler_offsets.is_empty() and cursor_tex != null:
		var ring_col := Color(0.42, 0.90, 1.0, 0.42) if is_held_sprinkler else Color(0.42, 0.90, 1.0, 0.28)
		for off in sprinkler_offsets:
			var p: Vector2i = target_grid_pos + off
			if not is_within_farm_bounds(p):
				continue
			var r := Rect2(p.x * tile_size, p.y * tile_size, tile_size, tile_size)
			canvas.draw_texture_rect(cursor_tex, r, false, ring_col)

	var cursor_color := Color(1.0, 0.97, 0.80, 0.85)
	if is_held_sprinkler:
		cursor_color = Color(0.98, 0.96, 0.65, 0.95)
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
			cursor_color = Color(0.45, 0.96, 0.52, 0.95)
		else:
			cursor_color = Color(0.96, 0.38, 0.35, 0.75)

	var cursor_rect := Rect2(target_grid_pos.x * tile_size, target_grid_pos.y * tile_size, tile_size, tile_size)
	if cursor_tex != null:
		canvas.draw_texture_rect(cursor_tex, cursor_rect, false, cursor_color)

static func draw_tiles(canvas: Variant, tiles: Dictionary, target_grid_pos: Vector2i, tile_size: int) -> void:
	var cull_rect := Rect2()
	var do_cull: bool = false
	var vp: Viewport = canvas.get_viewport() if canvas != null and canvas.has_method("get_viewport") else null
	if vp != null:
		var gtrans: Transform2D = canvas.get_global_transform()
		var to_local: Transform2D = (vp.get_canvas_transform() * gtrans).affine_inverse()
		cull_rect = (to_local * vp.get_visible_rect()).grow(float(tile_size) * 2.0)
		do_cull = true

	var use_tex: bool = canvas != null and canvas.has_method("draw_texture_rect_region")
	var terrain_tex: Texture2D = load(TERRAIN_TEX_PATH) as Texture2D if use_tex else null
	var crops_tex: Texture2D = load(CROPS_TEX_PATH) as Texture2D if use_tex else null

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
			if use_tex and terrain_tex != null:
				var col_idx: int = (4 if state.get("watered", false) else 0) + (absi(gx + gy) % 4)
				canvas.draw_texture_rect_region(terrain_tex, rect, Rect2(col_idx * 16, 48, 16, 16))
			else:
				var soil_color := Color(0.26, 0.15, 0.07) if state.get("watered", false) else Color(0.45, 0.28, 0.14)
				canvas.draw_rect(rect.grow(-1.0), soil_color)

		var crop_id: String = state.get("crop_id", "")
		if crop_id != "":
			if use_tex and crops_tex != null:
				canvas.draw_texture_rect_region(crops_tex, rect, get_crop_region(crop_id, state))
			else:
				canvas.draw_rect(Rect2(rect.position + Vector2(3, 3), Vector2(10, 10)), Color(0.30, 0.82, 0.30))

	if use_tex and canvas is CanvasItem:
		var draw_facing: Vector2 = Vector2.DOWN
		if canvas.has_method("_get_player_node"):
			var pl: Variant = canvas.call("_get_player_node")
			if pl is Node2D and is_instance_valid(pl) and "facing_dir" in pl:
				draw_facing = pl.get("facing_dir")
		draw_cursor_overlay(canvas, tiles, target_grid_pos, tile_size, draw_facing)
	else:
		# Fallback for headless MockDrawCanvas tests
		if _seed_cache_size != GameData.crops.size():
			_seed_crop_cache.clear()
			for cid in GameData.crops.keys():
				_seed_crop_cache[str(GameData.crops[cid].get("seed_item_id", ""))] = str(cid)
			_seed_cache_size = GameData.crops.size()
		var cursor_rect := Rect2(target_grid_pos.x * tile_size, target_grid_pos.y * tile_size, tile_size, tile_size)
		canvas.draw_rect(cursor_rect, Color(1.0, 1.0, 1.0, 0.65), false, 1.0)
