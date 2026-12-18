extends RefCounted
class_name FarmPathfinder

const TILE_SIZE: int = 16
const GRID_MIN: int = -25
const GRID_MAX: int = 25

var grid: AStarGrid2D = AStarGrid2D.new()

func _init() -> void:
	grid.region = Rect2i(GRID_MIN, GRID_MIN, GRID_MAX - GRID_MIN + 1, GRID_MAX - GRID_MIN + 1)
	grid.cell_size = Vector2(TILE_SIZE, TILE_SIZE)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	rebuild(null)

func rebuild(farm_tiles: Node = null) -> void:
	grid.fill_solid_region(grid.region, false)
	# Pond basin (-10..-6, 2..5)
	for x in range(-10, -5):
		for y in range(2, 6):
			_set_solid_safe(Vector2i(x, y), true)
	# Solid world landmarks
	const SOLID_LANDMARKS: Array[Vector2i] = [
		Vector2i(4, -4), Vector2i(4, -3),
		Vector2i(-4, -3),
		Vector2i(7, 3),
		Vector2i(9, 3),
		Vector2i(-7, -3), Vector2i(-6, -3),
		Vector2i(7, -3),
		Vector2i(1, 4)
	]
	for c in SOLID_LANDMARKS:
		_set_solid_safe(c, true)

	if farm_tiles != null:
		var tiles_dict: Variant = farm_tiles.get("tiles")
		if typeof(tiles_dict) == TYPE_DICTIONARY:
			for k in tiles_dict.keys():
				var st: Variant = tiles_dict[k]
				if typeof(st) == TYPE_DICTIONARY and (st.get("tree", false) or st.get("scarecrow", false)):
					var cell := _parse_cell(str(k))
					if cell != Vector2i(999999, 999999):
						_set_solid_safe(cell, true)
		var decos_dict: Variant = farm_tiles.get("decorations")
		if typeof(decos_dict) == TYPE_DICTIONARY:
			for k in decos_dict.keys():
				if str(decos_dict[k]) != "deco_stone_path":
					var cell := _parse_cell(str(k))
					if cell != Vector2i(999999, 999999):
						_set_solid_safe(cell, true)
		var machines_dict: Variant = farm_tiles.get("machines")
		if typeof(machines_dict) == TYPE_DICTIONARY:
			for k in machines_dict.keys():
				var cell := _parse_cell(str(k))
				if cell != Vector2i(999999, 999999):
					_set_solid_safe(cell, true)

func _set_solid_safe(cell: Vector2i, solid: bool) -> void:
	if grid.is_in_boundsv(cell):
		grid.set_point_solid(cell, solid)

func _parse_cell(key: String) -> Vector2i:
	var parts: PackedStringArray = key.split(",")
	if parts.size() != 2:
		return Vector2i(999999, 999999)
	return Vector2i(int(parts[0]), int(parts[1]))

func world_to_cell(world_pos: Vector2) -> Vector2i:
	var cx: int = clampi(floori(world_pos.x / float(TILE_SIZE)), GRID_MIN, GRID_MAX)
	var cy: int = clampi(floori(world_pos.y / float(TILE_SIZE)), GRID_MIN, GRID_MAX)
	return Vector2i(cx, cy)

func cell_to_world_center(cell: Vector2i) -> Vector2:
	return Vector2(float(cell.x) * float(TILE_SIZE) + float(TILE_SIZE) * 0.5, float(cell.y) * float(TILE_SIZE) + float(TILE_SIZE) * 0.5)

func is_cell_solid(cell: Vector2i) -> bool:
	if not grid.is_in_boundsv(cell):
		return true
	return grid.is_point_solid(cell)

func get_world_path(from_world: Vector2, to_world: Vector2) -> PackedVector2Array:
	var from_cell: Vector2i = world_to_cell(from_world)
	var to_cell: Vector2i = world_to_cell(to_world)
	var restore_from_solid: bool = false
	if is_cell_solid(from_cell):
		_set_solid_safe(from_cell, false)
		restore_from_solid = true
	var id_path: Array[Vector2i] = grid.get_id_path(from_cell, to_cell, true)
	if restore_from_solid:
		_set_solid_safe(from_cell, true)
	var result := PackedVector2Array()
	if id_path.is_empty():
		result.append(to_world)
		return result
	var start_idx: int = 1 if id_path.size() > 1 else 0
	for i in range(start_idx, id_path.size()):
		result.append(cell_to_world_center(id_path[i]))
	if not is_cell_solid(to_cell) and result.size() > 0:
		result[result.size() - 1] = to_world
	return result
