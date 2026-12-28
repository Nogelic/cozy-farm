extends Node2D

signal exited_mine

const ARENA_W: int = 12
const ARENA_H: int = 10
const TILE_SIZE: int = 16
const MAX_FLOOR: int = 15
const SHEET_PATH := "res://assets/sprites/mine_and_kitchen.png"

var active: bool = false
var current_floor: int = 1
var deepest_floor: int = 1
var nodes: Dictionary = {} # "x,y" -> { type: String, hp: int, max_hp: int }
var downward_ladder_pos: Vector2i = Vector2i(-1, -1)
var exit_ladder_pos: Vector2i = Vector2i(1, 1)

var _floor_layer: Node2D
var _floor_tilemap: TileMapLayer
var _mine_tileset: TileSet
var _props_layer: Node2D
var _node_sprites: Dictionary = {}
var _ladder_sprite: Sprite2D
var _exit_sprite: Sprite2D
var _sheet_tex: Texture2D
var _torch_anim_time: float = 0.0
var _torches: Array[Sprite2D] = []

func _ready() -> void:
	visible = false
	y_sort_enabled = true
	_sheet_tex = load(SHEET_PATH)
	_mine_tileset = _build_mine_tileset()
	_floor_layer = Node2D.new()
	_floor_layer.name = "MineFloorLayer"
	_floor_layer.z_index = -10
	add_child(_floor_layer)
	_props_layer = Node2D.new()
	_props_layer.name = "MinePropsLayer"
	_props_layer.y_sort_enabled = true
	add_child(_props_layer)

func _exit_tree() -> void:
	_mine_tileset = null

func _build_mine_tileset() -> TileSet:
	var ts := TileSet.new()
	ts.tile_size = Vector2i(TILE_SIZE, TILE_SIZE)
	if _sheet_tex != null:
		var src := TileSetAtlasSource.new()
		src.texture = _sheet_tex
		src.texture_region_size = Vector2i(TILE_SIZE, TILE_SIZE)
		src.create_tile(Vector2i(0, 4)) # Floor (0, 64)
		src.create_tile(Vector2i(1, 4)) # Wall (16, 64)
		ts.add_source(src, 0)
	return ts

func _process(delta: float) -> void:
	if not active:
		return
	var dt: float = minf(delta, 0.05)
	_torch_anim_time += dt * 5.0
	for i in range(_torches.size()):
		var t: Sprite2D = _torches[i]
		if is_instance_valid(t):
			var flicker: float = 0.85 + 0.15 * sin(_torch_anim_time + float(i) * 1.7)
			t.modulate = Color(1.0, 0.78, 0.42, flicker)

func enter_mine(floor_num: int, player: Node2D = null) -> void:
	current_floor = clampi(floor_num, 1, MAX_FLOOR)
	deepest_floor = maxi(deepest_floor, current_floor)
	if is_instance_valid(InventoryManager):
		InventoryManager.set_meta("mine_deepest_floor", clampi(maxi(int(InventoryManager.get_meta("mine_deepest_floor", 0)), deepest_floor), 0, MAX_FLOOR))
	active = true
	visible = true
	_build_floor(current_floor)
	if player != null:
		player.global_position = to_global(Vector2(float(exit_ladder_pos.x) * TILE_SIZE + 8.0, float(exit_ladder_pos.y + 1) * TILE_SIZE + 8.0))
	if is_instance_valid(AudioManager) and AudioManager.has_method("set_mine_context"):
		AudioManager.set_mine_context(true)
	EventBus.toast_requested.emit("Tambang Lantai %d" % current_floor)

func exit_mine(player: Node2D = null, return_world_pos: Vector2 = Vector2.ZERO) -> void:
	if not active:
		return
	active = false
	visible = false
	_clear_arena()
	if player != null and return_world_pos != Vector2.ZERO:
		player.global_position = return_world_pos
	if is_instance_valid(AudioManager) and AudioManager.has_method("set_mine_context"):
		AudioManager.set_mine_context(false)
	exited_mine.emit()

func _clear_arena() -> void:
	for c in _floor_layer.get_children():
		c.queue_free()
	for c in _props_layer.get_children():
		c.queue_free()
	_node_sprites.clear()
	_torches.clear()
	_floor_tilemap = null
	_ladder_sprite = null
	_exit_sprite = null

func _build_floor(floor_num: int) -> void:
	_clear_arena()
	nodes.clear()
	downward_ladder_pos = Vector2i(-1, -1)
	exit_ladder_pos = Vector2i(1, 1)

	# Build cavern floor & border walls (12x10) with a single TileMapLayer
	if _mine_tileset == null:
		_mine_tileset = _build_mine_tileset()
	_floor_tilemap = TileMapLayer.new()
	_floor_tilemap.name = "MineFloorTileMap"
	_floor_tilemap.tile_set = _mine_tileset
	_floor_tilemap.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for y in range(ARENA_H):
		for x in range(ARENA_W):
			var is_wall: bool = (x == 0 or y == 0 or x == ARENA_W - 1 or y == ARENA_H - 1)
			_floor_tilemap.set_cell(Vector2i(x, y), 0, Vector2i(1 if is_wall else 0, 4))
	_floor_layer.add_child(_floor_tilemap)

	# Perimeter StaticBody2D walls around 12x10 arena
	var arena_w_px: float = float(ARENA_W * TILE_SIZE)
	var arena_h_px: float = float(ARENA_H * TILE_SIZE)
	var wall_specs: Array[Array] = [
		[Vector2(arena_w_px * 0.5, float(TILE_SIZE) * 0.5), Vector2(arena_w_px, float(TILE_SIZE))],
		[Vector2(arena_w_px * 0.5, arena_h_px - float(TILE_SIZE) * 0.5), Vector2(arena_w_px, float(TILE_SIZE))],
		[Vector2(float(TILE_SIZE) * 0.5, arena_h_px * 0.5), Vector2(float(TILE_SIZE), arena_h_px)],
		[Vector2(arena_w_px - float(TILE_SIZE) * 0.5, arena_h_px * 0.5), Vector2(float(TILE_SIZE), arena_h_px)]
	]
	for spec in wall_specs:
		var wall_body := StaticBody2D.new()
		wall_body.position = spec[0]
		var wall_cs := CollisionShape2D.new()
		var wall_rect := RectangleShape2D.new()
		wall_rect.size = spec[1]
		wall_cs.shape = wall_rect
		wall_body.add_child(wall_cs)
		_floor_layer.add_child(wall_body)

	# Wall torches using Sprite2D + CanvasItemMaterial BLEND_MODE_ADD (ZERO PointLight2D)
	var add_mat := CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	for tx in [2, 6, 9]:
		var torch := Sprite2D.new()
		torch.texture = _sheet_tex
		torch.region_enabled = true
		torch.region_rect = Rect2(144, 64, 16, 16)
		torch.material = add_mat
		torch.position = Vector2(float(tx * TILE_SIZE + 8), 10.0)
		_props_layer.add_child(torch)
		_torches.append(torch)

	# Always-accessible Exit Ladder at (1, 1)
	_exit_sprite = Sprite2D.new()
	_exit_sprite.texture = _sheet_tex
	_exit_sprite.region_enabled = true
	_exit_sprite.region_rect = Rect2(112, 64, 16, 16)
	_exit_sprite.position = Vector2(float(exit_ladder_pos.x * TILE_SIZE + 8), float(exit_ladder_pos.y * TILE_SIZE + 8))
	_props_layer.add_child(_exit_sprite)

	# Spawn rock/ore nodes (keep exit ladder, player spawn (1,2), and adjacent escape tiles clear)
	var spawn_tile := Vector2i(exit_ladder_pos.x, exit_ladder_pos.y + 1)
	var rock_count: int = randi_range(12, 18)
	for _i in range(rock_count):
		var gx: int = randi_range(1, ARENA_W - 2)
		var gy: int = randi_range(2, ARENA_H - 2)
		var gpos := Vector2i(gx, gy)
		if gpos == exit_ladder_pos or gpos == spawn_tile or gpos == Vector2i(spawn_tile.x + 1, spawn_tile.y) or gpos == Vector2i(spawn_tile.x, spawn_tile.y + 1):
			continue
		var k := "%d,%d" % [gx, gy]
		if nodes.has(k):
			continue
		var node_data: Dictionary = _roll_node_for_floor(floor_num)
		nodes[k] = node_data
		var spr := Sprite2D.new()
		spr.texture = _sheet_tex
		spr.region_enabled = true
		spr.region_rect = _get_node_rect(str(node_data.get("type", "rock")))
		spr.position = Vector2(float(gx * TILE_SIZE + 8), float(gy * TILE_SIZE + 8))
		var rock_body := StaticBody2D.new()
		var rock_cs := CollisionShape2D.new()
		var rock_rect := RectangleShape2D.new()
		rock_rect.size = Vector2(14, 14)
		rock_cs.shape = rock_rect
		rock_body.add_child(rock_cs)
		spr.add_child(rock_body)
		_props_layer.add_child(spr)
		_node_sprites[k] = spr

func _roll_node_for_floor(floor_num: int) -> Dictionary:
	var r: float = randf()
	if floor_num <= 5:
		if r < 0.35:
			return { "type": "copper", "hp": 2, "max_hp": 2 }
		return { "type": "rock", "hp": 1, "max_hp": 1 }
	elif floor_num <= 10:
		if r < 0.40:
			return { "type": "iron", "hp": 4, "max_hp": 4 }
		return { "type": "rock", "hp": 2, "max_hp": 2 }
	else:
		if r < 0.45:
			return { "type": "gold", "hp": 6, "max_hp": 6 }
		return { "type": "rock", "hp": 3, "max_hp": 3 }

func _get_node_rect(node_type: String) -> Rect2:
	match node_type:
		"copper":
			return Rect2(48, 64, 16, 16)
		"iron":
			return Rect2(64, 64, 16, 16)
		"gold":
			return Rect2(80, 64, 16, 16)
		_:
			return Rect2(32, 64, 16, 16)

func get_pickaxe_damage() -> int:
	if InventoryManager.get_meta("pickaxe_lv3", false):
		return 3
	if InventoryManager.get_meta("pickaxe_lv2", false):
		return 2
	return 1

func _roll_drop_for_node(node_type: String, floor_num: int) -> Dictionary:
	var luck_bonus: float = 0.15 if InventoryManager.has_active_buff("mine_luck") else 0.0
	var r: float = randf()
	if floor_num <= 5:
		if node_type == "copper":
			return { "item_id": "ore_copper", "qty": 2 if randf() < 0.3 + luck_bonus else 1, "is_gem": false }
		if r < 0.14 + luck_bonus:
			return { "item_id": "gem_quartz", "qty": 1, "is_gem": true }
		if r < 0.40:
			return { "item_id": "res_coal", "qty": 1, "is_gem": false }
		return { "item_id": "res_stone", "qty": 1, "is_gem": false }
	elif floor_num <= 10:
		if node_type == "iron":
			return { "item_id": "ore_iron", "qty": 2 if randf() < 0.3 + luck_bonus else 1, "is_gem": false }
		if r < 0.16 + luck_bonus:
			return { "item_id": "gem_amethyst", "qty": 1, "is_gem": true }
		if r < 0.42:
			return { "item_id": "res_coal", "qty": 1, "is_gem": false }
		return { "item_id": "res_stone", "qty": 1, "is_gem": false }
	else:
		if node_type == "gold":
			return { "item_id": "ore_gold", "qty": 2 if randf() < 0.3 + luck_bonus else 1, "is_gem": false }
		if r < 0.10 + luck_bonus * 0.5:
			return { "item_id": "gem_emerald", "qty": 1, "is_gem": true }
		if r < 0.24 + luck_bonus:
			return { "item_id": "gem_ruby", "qty": 1, "is_gem": true }
		return { "item_id": "res_stone", "qty": 1, "is_gem": false }

func interact_at_world(world_pos: Vector2, player: Node2D = null, farm_return_pos: Vector2 = Vector2.ZERO) -> String:
	if not active:
		return "inactive"
	var local_pos: Vector2 = to_local(world_pos)
	var gx: int = clampi(floori(local_pos.x / TILE_SIZE), 0, ARENA_W - 1)
	var gy: int = clampi(floori(local_pos.y / TILE_SIZE), 0, ARENA_H - 1)
	var gpos := Vector2i(gx, gy)
	if gpos == exit_ladder_pos:
		exit_mine(player, farm_return_pos)
		return "exit"
	if downward_ladder_pos != Vector2i(-1, -1) and gpos == downward_ladder_pos:
		if current_floor < MAX_FLOOR:
			enter_mine(current_floor + 1, player)
		else:
			EventBus.toast_requested.emit("Sudah di Lantai %d (Dasar Tambang)!" % MAX_FLOOR)
		return "descend"
	return hit_node_at(gpos)

func hit_node_at(gpos: Vector2i) -> String:
	var k := "%d,%d" % [gpos.x, gpos.y]
	if not nodes.has(k):
		return "empty"
	var base_cost: int = 2
	var cost: int = InventoryManager.get_effective_stamina_cost(base_cost)
	if InventoryManager.stamina < cost:
		EventBus.toast_requested.emit("Stamina habis! Makan atau keluar tambang.")
		return "no_stamina"
	var node_data: Dictionary = nodes[k]
	var dmg: int = get_pickaxe_damage()
	var new_hp: int = int(node_data.get("hp", 1)) - dmg
	AudioManager.play_sfx_named("mine_hit")
	var rock_world: Vector2 = global_position + Vector2(float(gpos.x * TILE_SIZE + 8), float(gpos.y * TILE_SIZE + 8))
	if new_hp > 0:
		InventoryManager.consume_stamina(cost)
		node_data["hp"] = new_hp
		nodes[k] = node_data
		_flash_mine_node(k)
		_spawn_rock_burst(rock_world, Color(0.75, 0.72, 0.68), 4)
		_trigger_main_shake(1.6, 0.07)
		return "damaged"
	# Node will break — Full-Bag Guard BEFORE removing node!
	var drop: Dictionary = _roll_drop_for_node(str(node_data.get("type", "rock")), current_floor)
	var drop_id: String = str(drop.get("item_id", "res_stone"))
	var drop_qty: int = int(drop.get("qty", 1))
	if not InventoryManager.can_add_item(drop_id, drop_qty):
		EventBus.toast_requested.emit("Tas penuh!")
		return "bag_full"
	InventoryManager.consume_stamina(cost)
	InventoryManager.add_item(drop_id, drop_qty)
	InventoryManager.record_almanac(drop_id, drop_qty)
	nodes.erase(k)
	if _node_sprites.has(k):
		var spr: Sprite2D = _node_sprites[k]
		if is_instance_valid(spr):
			spr.queue_free()
		_node_sprites.erase(k)
	var is_gem: bool = bool(drop.get("is_gem", false))
	_spawn_rock_burst(rock_world, Color(0.45, 0.88, 1.0) if is_gem else Color(0.68, 0.65, 0.60), 6)
	_trigger_main_shake(2.4, 0.08)
	if is_gem:
		AudioManager.play_sfx_named("gem_found")
	var item_name: String = str(GameData.get_item(drop_id).get("name", drop_id))
	EventBus.toast_requested.emit("+%dx %s" % [drop_qty, item_name])
	# Guarantee downward ladder by final rock
	if downward_ladder_pos == Vector2i(-1, -1) and current_floor < MAX_FLOOR:
		if nodes.is_empty() or randf() < 0.25:
			downward_ladder_pos = gpos
			_ladder_sprite = Sprite2D.new()
			_ladder_sprite.texture = _sheet_tex
			_ladder_sprite.region_enabled = true
			_ladder_sprite.region_rect = Rect2(96, 64, 16, 16)
			_ladder_sprite.position = Vector2(float(gpos.x * TILE_SIZE + 8), float(gpos.y * TILE_SIZE + 8))
			_props_layer.add_child(_ladder_sprite)
			EventBus.toast_requested.emit("Tangga turun ke Lantai %d terbuka!" % (current_floor + 1))
	return "broken"

func _flash_mine_node(k: String) -> void:
	if not is_inside_tree() or not _node_sprites.has(k):
		return
	if is_instance_valid(AudioManager) and not AudioManager.screen_juice_enabled:
		return
	var spr: Sprite2D = _node_sprites[k] as Sprite2D
	if spr == null or not is_instance_valid(spr) or not spr.is_inside_tree():
		return
	spr.modulate = Color(2.2, 2.2, 2.2, 1.0)
	spr.scale = Vector2(1.14, 0.88)
	var tw: Tween = spr.create_tween()
	tw.set_parallel(true)
	tw.tween_property(spr, "modulate", Color.WHITE, 0.03)
	tw.tween_property(spr, "scale", Vector2.ONE, 0.08).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _spawn_rock_burst(world_pos: Vector2, color: Color, count: int = 5) -> void:
	if not is_inside_tree() or _props_layer == null or not is_instance_valid(_props_layer):
		return
	var local_origin: Vector2 = _props_layer.to_local(world_pos)
	for i in range(count):
		var chip := ColorRect.new()
		chip.size = Vector2(3, 3)
		chip.color = color
		chip.position = local_origin - Vector2(1.5, 1.5)
		chip.z_index = 12
		_props_layer.add_child(chip)
		var angle: float = randf_range(0.0, TAU)
		var dist: float = randf_range(5.0, 12.0)
		var tw: Tween = chip.create_tween()
		tw.set_parallel(true)
		tw.tween_property(chip, "position", chip.position + Vector2(cos(angle), sin(angle)) * dist, 0.22)
		tw.tween_property(chip, "modulate:a", 0.0, 0.22)
		tw.chain().tween_callback(chip.queue_free)

func _trigger_main_shake(intensity: float, duration: float) -> void:
	if not is_inside_tree() or get_tree() == null:
		return
	var scene: Node = get_tree().current_scene
	if scene != null and scene.has_method("trigger_camera_shake"):
		scene.trigger_camera_shake(intensity, duration)
