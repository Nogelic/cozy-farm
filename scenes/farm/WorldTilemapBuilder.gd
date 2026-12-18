extends RefCounted

const TERRAIN_TEX_PATH := "res://assets/sprites/terrain_tileset.png"
const TILE_SIZE := 16

static var _cached_tileset: TileSet = null

static func get_terrain_tileset() -> TileSet:
	if _cached_tileset != null:
		return _cached_tileset
	var tex := load(TERRAIN_TEX_PATH) as Texture2D
	var ts := TileSet.new()
	ts.tile_size = Vector2i(TILE_SIZE, TILE_SIZE)
	if tex != null:
		var src := TileSetAtlasSource.new()
		src.texture = tex
		src.texture_region_size = Vector2i(TILE_SIZE, TILE_SIZE)
		for y in range(5):
			for x in range(8):
				src.create_tile(Vector2i(x, y))
		ts.add_source(src, 0)
	_cached_tileset = ts
	return ts

static func populate_world_layers(ground_layer: TileMapLayer, path_layer: TileMapLayer) -> void:
	var ts := get_terrain_tileset()
	if ground_layer != null:
		ground_layer.tile_set = ts
		ground_layer.z_index = -10
		ground_layer.clear()
		for gx in range(-26, 27):
			for gy in range(-26, 27):
				var h: int = absi((gx * 73856093) ^ (gy * 19349663)) % 100
				var col: int = 0
				if h < 22:
					col = 1
				elif h < 42:
					col = 2
				elif h < 58:
					col = 3
				elif h < 66:
					col = 4  # daisies
				elif h < 72:
					col = 5  # wildflowers
				elif h < 77:
					col = 6  # clover
				elif h < 81:
					col = 7  # pebbles
				ground_layer.set_cell(Vector2i(gx, gy), 0, Vector2i(col, 0))
		# Pond water basin around PondSpot (-112, 48) -> (-7, 3)
		for gx in range(-10, -5):
			for gy in range(2, 6):
				if gx == -10:
					ground_layer.set_cell(Vector2i(gx, gy), 0, Vector2i(5, 2))
				elif gx == -6:
					ground_layer.set_cell(Vector2i(gx, gy), 0, Vector2i(6, 2))
				elif gy == 2:
					ground_layer.set_cell(Vector2i(gx, gy), 0, Vector2i(3, 2))
				elif gy == 5:
					ground_layer.set_cell(Vector2i(gx, gy), 0, Vector2i(4, 2))
				else:
					var frame: int = (absi(gx + gy)) % 3
					ground_layer.set_cell(Vector2i(gx, gy), 0, Vector2i(frame, 2))

	if path_layer != null:
		path_layer.tile_set = ts
		path_layer.z_index = -9
		path_layer.clear()
		# Horizontal main path at y = -2 from x = -7 to x = 8
		for gx in range(-7, 9):
			path_layer.set_cell(Vector2i(gx, -2), 0, Vector2i(0, 1))
		# Vertical path from Bed (4, -3) down to Shop/NoticeBoard/NPC (5..9, 3)
		for gy in range(-3, 4):
			path_layer.set_cell(Vector2i(4, gy), 0, Vector2i(0, 1))
		for gx in range(4, 10):
			path_layer.set_cell(Vector2i(gx, 3), 0, Vector2i(0, 1))
		# Path to ShippingBin (-4, -3) and Coop (-7, -3)
		path_layer.set_cell(Vector2i(-4, -3), 0, Vector2i(6, 1))
		path_layer.set_cell(Vector2i(-7, -3), 0, Vector2i(6, 1))
		# Path to Pond (-6, 3)
		for gy in range(-2, 4):
			path_layer.set_cell(Vector2i(-6, gy), 0, Vector2i(6 if gy % 2 == 0 else 0, 1))
		# Decorative wooden fence along top border of farmyard
		for gx in range(-9, 10):
			if abs(gx - 4) > 1 and abs(gx + 4) > 1:
				path_layer.set_cell(Vector2i(gx, -5), 0, Vector2i(1, 4))
		path_layer.set_cell(Vector2i(-9, -5), 0, Vector2i(0, 4))
		path_layer.set_cell(Vector2i(9, -5), 0, Vector2i(0, 4))

static func get_seasonal_ground_modulate(season: String) -> Color:
	match season.to_lower():
		"spring":
			return Color(1.0, 1.0, 1.0, 1.0)
		"summer":
			return Color(1.04, 0.99, 0.86, 1.0)
		"fall":
			return Color(1.10, 0.84, 0.56, 1.0)
		"winter":
			return Color(0.86, 0.94, 1.08, 1.0)
		_:
			return Color(1.0, 1.0, 1.0, 1.0)

static func get_seasonal_path_modulate(season: String) -> Color:
	match season.to_lower():
		"spring":
			return Color(1.0, 1.0, 1.0, 1.0)
		"summer":
			return Color(1.03, 0.98, 0.90, 1.0)
		"fall":
			return Color(1.05, 0.90, 0.72, 1.0)
		"winter":
			return Color(0.88, 0.93, 1.02, 1.0)
		_:
			return Color(1.0, 1.0, 1.0, 1.0)

static func apply_seasonal_palette(ground_layer: TileMapLayer, path_layer: TileMapLayer, season: String) -> void:
	if ground_layer != null:
		ground_layer.modulate = get_seasonal_ground_modulate(season)
	if path_layer != null:
		path_layer.modulate = get_seasonal_path_modulate(season)
