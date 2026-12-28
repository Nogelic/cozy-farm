extends Node2D

const TILE_SIZE: int = 16
const MAX_HARVEST_FX: int = 6
const FarmTileRenderer = preload("res://scenes/farm/FarmTileRenderer.gd")
const WorldTilemapBuilder = preload("res://scenes/farm/WorldTilemapBuilder.gd")
const DECO_IDS: Array[String] = ["deco_lantern", "deco_stone_path", "deco_fence", "deco_flower_pot", "deco_bench"]
const MACHINE_IDS: Array[String] = ["artisan_preserves_jar", "artisan_cheese_press"]
const PRESERVES_FRUIT_ITEMS: Array[String] = ["crop_strawberry", "crop_melon", "crop_moonberry", "forage_berry"]
const PRESERVES_HOURS: int = 6
const CHEESE_HOURS: int = 4
const ANIM_DECOR_TEX_PATH: String = "res://assets/sprites/animals_and_decor.png"
const GLOW_TEX_PATH: String = "res://assets/sprites/light_glow.png"

# Key: "x,y" -> { tilled: bool, watered: bool, crop_id: String, days_grown: int, withered: bool, ready: bool }
var tiles: Dictionary = {}
var decorations: Dictionary = {}
# Key: "x,y" -> { machine_id: String, input_item: String, output_item: String, output_quality: int, hours_remaining: int }
var machines: Dictionary = {}
var target_grid_pos: Vector2i = Vector2i.ZERO
var _cached_ready_count: int = 0
var _ready_dirty: bool = true
var _deco_dirty: bool = true
var _machine_dirty: bool = true
var _machine_minute_accum: int = 0
var _last_machine_minute: int = -1
var _tile_revision: int = 0
var _visual_revision: int = -1
var soil_layer: TileMapLayer = null
var _prop_sprites: Dictionary = {}
var _sway_sprites: Array[Sprite2D] = []
var _ambient_sway_time: float = 0.0
var _deco_sprites: Dictionary = {}
var _machine_sprites: Dictionary = {}
var _lantern_glows: Array[Sprite2D] = []
var _crops_tex: Texture2D = null
var _tree_tex: Texture2D = null
var _particle_tex: Texture2D = null
var _anim_decor_tex: Texture2D = null
var _glow_tex: Texture2D = null

var _ysort_root: Node2D = null
var _pathfinder: RefCounted = null
static var _shared_lantern_mat: CanvasItemMaterial = null

static func _get_shared_lantern_material() -> CanvasItemMaterial:
	if _shared_lantern_mat == null:
		_shared_lantern_mat = CanvasItemMaterial.new()
		_shared_lantern_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return _shared_lantern_mat

static func get_lv2_area_offsets(facing: Vector2) -> Array[Vector2i]:
	return FarmTileRenderer.get_lv2_area_offsets(facing)

func set_pathfinder(pf: RefCounted) -> void:
	_pathfinder = pf
	if _pathfinder != null and _pathfinder.has_method("rebuild"):
		_pathfinder.rebuild(self)

func _get_prop_parent() -> Node2D:
	if is_instance_valid(_ysort_root):
		return _ysort_root
	var p: Node = get_parent()
	if p != null:
		var ys := p.get_node_or_null("YSortRoot") as Node2D
		if ys != null:
			_ysort_root = ys
			return _ysort_root
	return self

func _get_player_node() -> Node2D:
	var candidates: Array[Node] = []
	if get_parent() != null:
		candidates.append(get_parent())
	if is_inside_tree() and get_tree() != null and get_tree().current_scene != null:
		candidates.append(get_tree().current_scene)
	for scene in candidates:
		var p: Variant = scene.get("player")
		if p is Node2D and is_instance_valid(p):
			return p as Node2D
		var p_node: Node2D = scene.get_node_or_null("YSortRoot/Player") as Node2D
		if p_node != null:
			return p_node
		var p_direct: Node2D = scene.get_node_or_null("Player") as Node2D
		if p_direct != null:
			return p_direct
	return null

func _ready() -> void:
	y_sort_enabled = true
	_ensure_visual_layers()
	EventBus.tile_interacted.connect(_on_tile_interacted)
	EventBus.day_started.connect(_on_day_started)
	EventBus.minute_changed.connect(_on_minute_changed_lantern)
	EventBus.minute_changed.connect(_on_minute_changed_machines)
	EventBus.active_hotbar_changed.connect(_on_active_hotbar_changed)
	_last_machine_minute = TimeManager.minute_of_day if is_instance_valid(TimeManager) else 360
	if tiles.is_empty():
		_spawn_trees(6)
	_sync_tile_visuals()

func _exit_tree() -> void:
	if EventBus.tile_interacted.is_connected(_on_tile_interacted):
		EventBus.tile_interacted.disconnect(_on_tile_interacted)
	if EventBus.day_started.is_connected(_on_day_started):
		EventBus.day_started.disconnect(_on_day_started)
	if EventBus.minute_changed.is_connected(_on_minute_changed_lantern):
		EventBus.minute_changed.disconnect(_on_minute_changed_lantern)
	if EventBus.minute_changed.is_connected(_on_minute_changed_machines):
		EventBus.minute_changed.disconnect(_on_minute_changed_machines)
	if EventBus.active_hotbar_changed.is_connected(_on_active_hotbar_changed):
		EventBus.active_hotbar_changed.disconnect(_on_active_hotbar_changed)

func _on_active_hotbar_changed(_idx: int) -> void:
	queue_redraw()

func _ensure_visual_layers() -> void:
	if soil_layer == null:
		soil_layer = get_node_or_null("SoilLayer") as TileMapLayer
		if soil_layer == null:
			soil_layer = TileMapLayer.new()
			soil_layer.name = "SoilLayer"
			soil_layer.z_index = -8
			add_child(soil_layer)
		soil_layer.tile_set = WorldTilemapBuilder.get_terrain_tileset()
	if _crops_tex == null and ResourceLoader.exists(FarmTileRenderer.CROPS_TEX_PATH):
		_crops_tex = load(FarmTileRenderer.CROPS_TEX_PATH) as Texture2D
	if _tree_tex == null and ResourceLoader.exists("res://assets/sprites/tree.png"):
		_tree_tex = load("res://assets/sprites/tree.png") as Texture2D
	if _particle_tex == null and ResourceLoader.exists("res://assets/sprites/particle_firefly.png"):
		_particle_tex = load("res://assets/sprites/particle_firefly.png") as Texture2D
	if _anim_decor_tex == null and ResourceLoader.exists(ANIM_DECOR_TEX_PATH):
		_anim_decor_tex = load(ANIM_DECOR_TEX_PATH) as Texture2D
	if _glow_tex == null and ResourceLoader.exists(GLOW_TEX_PATH):
		_glow_tex = load(GLOW_TEX_PATH) as Texture2D

func mark_dirty() -> void:
	_ready_dirty = true
	_tile_revision += 1
	_sync_tile_visuals()
	queue_redraw()

func set_tiles_data(data: Dictionary) -> void:
	tiles = data.duplicate(true)
	for k in tiles.keys():
		var st: Variant = tiles[k]
		if typeof(st) != TYPE_DICTIONARY:
			tiles.erase(k)
			continue
		if not st.get("tilled", false) and str(st.get("crop_id", "")) == "" and not st.get("tree", false) and not st.get("sprinkler", false) and not st.get("sprinkler_lv2", false) and not st.get("scarecrow", false) and str(st.get("forage_id", "")) == "":
			tiles.erase(k)
	mark_dirty()

func set_target_grid_pos(pos: Vector2i) -> void:
	if pos != target_grid_pos:
		target_grid_pos = pos
		queue_redraw()

func reset_state(spawn_default_trees: bool = true) -> void:
	tiles.clear()
	decorations.clear()
	machines.clear()
	_deco_dirty = true
	_machine_dirty = true
	_machine_minute_accum = 0
	_last_machine_minute = TimeManager.minute_of_day if is_instance_valid(TimeManager) else 360
	target_grid_pos = Vector2i.ZERO
	_cached_ready_count = 0
	_ready_dirty = true
	if spawn_default_trees:
		_spawn_trees(6)
	mark_dirty()

func _draw() -> void:
	var pl: Node2D = _get_player_node()
	var facing: Vector2 = pl.get("facing_dir") if (pl != null and "facing_dir" in pl) else Vector2.DOWN
	FarmTileRenderer.draw_cursor_overlay(self, tiles, target_grid_pos, TILE_SIZE, facing)

func _process(delta: float) -> void:
	if _sway_sprites.is_empty():
		return
	if TimeManager.is_paused:
		return
	var juice_on: bool = (not is_instance_valid(AudioManager)) or AudioManager.screen_juice_enabled
	if not juice_on:
		for sp in _sway_sprites:
			if is_instance_valid(sp) and sp.rotation != 0.0:
				sp.rotation = 0.0
		return
	_ambient_sway_time += minf(delta, 0.05)
	for sp in _sway_sprites:
		if is_instance_valid(sp):
			sp.rotation = sin(_ambient_sway_time * 1.9 + sp.position.x * 0.07 + sp.position.y * 0.05) * 0.045

func _sync_tile_visuals() -> void:
	if _visual_revision == _tile_revision:
		return
	_visual_revision = _tile_revision
	_ensure_visual_layers()
	if soil_layer != null:
		soil_layer.clear()
	_sway_sprites.clear()
	var active_cells: Dictionary = {}
	for k in tiles.keys():
		var parts: PackedStringArray = str(k).split(",")
		if parts.size() != 2:
			continue
		var cell := Vector2i(int(parts[0]), int(parts[1]))
		var state: Dictionary = tiles[k]
		if state.get("tilled", false) and soil_layer != null:
			var col_idx: int = (4 if state.get("watered", false) else 0) + (absi(cell.x + cell.y) % 4)
			soil_layer.set_cell(cell, 0, Vector2i(col_idx, 3))
		var crop_id: String = str(state.get("crop_id", ""))
		var forage_id: String = str(state.get("forage_id", ""))
		var is_tree: bool = bool(state.get("tree", false))
		var is_sprinkler: bool = bool(state.get("sprinkler", false))
		var is_sprinkler_lv2: bool = bool(state.get("sprinkler_lv2", false))
		var is_scarecrow: bool = bool(state.get("scarecrow", false))
		if crop_id != "" or forage_id != "" or is_tree or is_sprinkler or is_sprinkler_lv2 or is_scarecrow:
			active_cells[cell] = true
			var sp: Sprite2D = _prop_sprites.get(cell, null) as Sprite2D
			var prop_parent: Node2D = _get_prop_parent()
			if sp == null or not is_instance_valid(sp):
				sp = Sprite2D.new()
				sp.centered = true
				prop_parent.add_child(sp)
				_prop_sprites[cell] = sp
			elif sp.get_parent() != prop_parent:
				sp.reparent(prop_parent)
			sp.position = Vector2(cell.x * TILE_SIZE + TILE_SIZE * 0.5, cell.y * TILE_SIZE + TILE_SIZE * 0.5)
			if is_tree and _tree_tex != null:
				sp.texture = _tree_tex
				sp.region_enabled = false
				sp.offset = Vector2(0, -10)
				if sp.get_node_or_null("TreeCollider") == null:
					var tree_body := StaticBody2D.new()
					tree_body.name = "TreeCollider"
					tree_body.position = Vector2(0, 2)
					var tree_cs := CollisionShape2D.new()
					var tree_rect := RectangleShape2D.new()
					tree_rect.size = Vector2(12, 10)
					tree_cs.shape = tree_rect
					tree_body.add_child(tree_cs)
					sp.add_child(tree_body)
			else:
				var old_tc: Node = sp.get_node_or_null("TreeCollider")
				if old_tc != null:
					old_tc.queue_free()
				if crop_id != "" and _crops_tex != null:
					sp.texture = _crops_tex
					sp.region_enabled = true
					sp.region_rect = FarmTileRenderer.get_crop_region(crop_id, state)
					sp.offset = Vector2(0, -2)
					if not state.get("withered", false):
						_sway_sprites.append(sp)
					else:
						sp.rotation = 0.0
				elif is_sprinkler and _crops_tex != null:
					sp.texture = _crops_tex
					sp.region_enabled = true
					sp.region_rect = Rect2(0, 96, 16, 16)
					sp.offset = Vector2.ZERO
				elif is_sprinkler_lv2 and _crops_tex != null:
					sp.texture = _crops_tex
					sp.region_enabled = true
					sp.region_rect = Rect2(112, 96, 16, 16)
					sp.offset = Vector2.ZERO
				elif is_scarecrow and _crops_tex != null:
					sp.texture = _crops_tex
					sp.region_enabled = true
					sp.region_rect = Rect2(16, 96, 16, 16)
					sp.offset = Vector2(0, -2)
				elif forage_id != "" and _crops_tex != null:
					sp.texture = _crops_tex
					sp.region_enabled = true
					var fx_x: int = 0 if forage_id == "forage_berry" else (16 if forage_id == "forage_mushroom" else 32)
					sp.region_rect = Rect2(fx_x, 112, 16, 16)
					sp.offset = Vector2(0, -2)
	for cell_key in _prop_sprites.keys():
		if not active_cells.has(cell_key):
			var old_sp: Sprite2D = _prop_sprites[cell_key] as Sprite2D
			if old_sp != null and is_instance_valid(old_sp):
				old_sp.queue_free()
			_prop_sprites.erase(cell_key)
	_sync_decoration_visuals()
	_sync_machine_visuals()
	if _pathfinder != null and _pathfinder.has_method("rebuild"):
		_pathfinder.rebuild(self)

func set_decorations_data(data: Dictionary) -> void:
	decorations = {}
	for k in data.keys():
		var did: String = str(data[k])
		if did in DECO_IDS:
			decorations[str(k)] = did
	_deco_dirty = true
	mark_dirty()

func _is_blocked_landmark_or_zone(grid_pos: Vector2i) -> bool:
	if grid_pos == Vector2i.ZERO:
		return true
	# Pond basin (-10..-6, 2..5)
	if grid_pos.x >= -10 and grid_pos.x <= -6 and grid_pos.y >= 2 and grid_pos.y <= 5:
		return true
	# Coop / pasture zone (-10..-4, -5..-2)
	if grid_pos.x >= -10 and grid_pos.x <= -4 and grid_pos.y >= -5 and grid_pos.y <= -2:
		return true
	# Landmarks & NPCs: Bed(4,-3), ShippingBin(-4,-3), ShopCounter(7,3), NoticeBoard(9,3), PondSpot(-7,3),
	# CoopSpot(-7,-3), FeedingTrough(-6,-3), MineSpot(7,-3), FestivalStand(1,4), NPCAria(5,3), NPCBima(18,6)
	const BLOCKED_LANDMARKS: Array[Vector2i] = [
		Vector2i(4, -3), Vector2i(-4, -3), Vector2i(7, 3), Vector2i(9, 3), Vector2i(-7, 3),
		Vector2i(-7, -3), Vector2i(-6, -3), Vector2i(7, -3), Vector2i(1, 4),
		Vector2i(5, 3), Vector2i(18, 6)
	]
	return grid_pos in BLOCKED_LANDMARKS

func is_valid_decoration_tile(grid_pos: Vector2i) -> bool:
	var k: String = _key(grid_pos)
	if decorations.has(k) or machines.has(k):
		return false
	var st: Dictionary = tiles.get(k, {})
	if not st.is_empty():
		if st.get("tilled", false) or str(st.get("crop_id", "")) != "" or st.get("tree", false) or st.get("sprinkler", false) or st.get("sprinkler_lv2", false) or st.get("scarecrow", false) or str(st.get("forage_id", "")) != "":
			return false
	if _is_blocked_landmark_or_zone(grid_pos):
		return false
	return true

func set_machines_data(data: Dictionary) -> void:
	machines = {}
	for k in data.keys():
		var raw_m: Variant = data[k]
		if typeof(raw_m) != TYPE_DICTIONARY:
			continue
		var md: Dictionary = raw_m
		var mid: String = str(md.get("machine_id", ""))
		if not (mid in MACHINE_IDS):
			continue
		machines[str(k)] = {
			"machine_id": mid,
			"input_item": str(md.get("input_item", "")),
			"output_item": str(md.get("output_item", "")),
			"output_quality": clampi(int(md.get("output_quality", 0)), 0, 2),
			"output_sell_value": maxi(0, int(md.get("output_sell_value", 0))),
			"hours_remaining": maxi(0, int(md.get("hours_remaining", 0)))
		}
	_machine_dirty = true
	_machine_minute_accum = 0
	_last_machine_minute = TimeManager.minute_of_day if is_instance_valid(TimeManager) else 360
	mark_dirty()

func is_valid_machine_tile(grid_pos: Vector2i) -> bool:
	return is_valid_decoration_tile(grid_pos)

func place_machine(grid_pos: Vector2i, machine_id: String, consume_inventory: bool = true) -> bool:
	if not (machine_id in MACHINE_IDS):
		return false
	if not is_valid_machine_tile(grid_pos):
		EventBus.toast_requested.emit("Petak ini tidak bisa dipasangi mesin!")
		return false
	if consume_inventory:
		if InventoryManager.get_active_item().get("item_id", "") == machine_id:
			if not InventoryManager.remove_item_at(InventoryManager.active_slot, 1):
				return false
		elif not InventoryManager.remove_item(machine_id, 1):
			return false
	machines[_key(grid_pos)] = {
		"machine_id": machine_id,
		"input_item": "",
		"output_item": "",
		"output_quality": 0,
		"output_sell_value": 0,
		"hours_remaining": 0
	}
	_machine_dirty = true
	AudioManager.play_sfx_named("deco_place")
	_spawn_vfx(grid_pos, Color(0.95, 0.85, 0.45))
	mark_dirty()
	return true

func _consume_machine_input(item_id: String) -> Dictionary:
	var active: Dictionary = InventoryManager.get_active_item()
	if str(active.get("item_id", "")) == item_id:
		var q_active: int = clampi(int(active.get("quality", 0)), 0, 2)
		if InventoryManager.remove_item_at(InventoryManager.active_slot, 1):
			return { "ok": true, "quality": q_active }
	for q in range(3):
		for slot in InventoryManager.slots:
			if str(slot.get("item_id", "")) == item_id and clampi(int(slot.get("quality", 0)), 0, 2) == q:
				if InventoryManager.remove_item(item_id, 1):
					return { "ok": true, "quality": q }
				return { "ok": false, "quality": 0 }
	return { "ok": false, "quality": 0 }

static func compute_artisan_sell_value(output_item_id: String, output_quality: int, input_item_id: String, input_quality: int) -> int:
	var out_base: int = int(GameData.get_item(output_item_id).get("sell_price", 0))
	var out_q_mult: float = 1.5 if output_quality >= 2 else (1.25 if output_quality == 1 else 1.0)
	var base_artisan: int = int(floor(float(out_base) * out_q_mult))
	var in_base: int = int(GameData.get_item(input_item_id).get("sell_price", 0))
	var in_q_mult: float = 1.5 if input_quality >= 2 else (1.25 if input_quality == 1 else 1.0)
	var input_sell_value: int = int(floor(float(in_base) * in_q_mult))
	return maxi(base_artisan, int(floor(float(input_sell_value) * 1.4)))

func _resolve_artisan_recipe(machine_id: String, item_id: String, input_quality: int) -> Dictionary:
	if machine_id == "artisan_preserves_jar":
		if item_id.begins_with("crop_") or item_id == "forage_berry":
			var out_id: String = "artisan_berry_jam" if item_id in PRESERVES_FRUIT_ITEMS else "artisan_pickles"
			var out_q: int = maxi(input_quality, 2) if item_id in ["crop_melon", "crop_pumpkin"] else input_quality
			var sell_val: int = compute_artisan_sell_value(out_id, out_q, item_id, input_quality)
			return { "output_item": out_id, "output_quality": out_q, "output_sell_value": sell_val, "hours": PRESERVES_HOURS }
	elif machine_id == "artisan_cheese_press":
		if item_id in ["prod_milk", "prod_golden_milk", "prod_milk_gold"] or item_id.begins_with("milk_"):
			var is_gold: bool = (item_id in ["prod_golden_milk", "prod_milk_gold"]) or input_quality > 0
			var out_id: String = "artisan_golden_cheese" if is_gold else "artisan_aged_cheese"
			var out_q: int = input_quality if item_id in ["prod_golden_milk", "prod_milk_gold"] else 0
			var sell_val: int = compute_artisan_sell_value(out_id, out_q, item_id, input_quality)
			return { "output_item": out_id, "output_quality": out_q, "output_sell_value": sell_val, "hours": CHEESE_HOURS }
	return {}

func interact_machine(grid_pos: Vector2i, item_id: String) -> bool:
	var k: String = _key(grid_pos)
	if not machines.has(k):
		return false
	var m: Dictionary = machines[k]
	var machine_id: String = str(m.get("machine_id", ""))
	var machine_name: String = str(GameData.get_item(machine_id).get("name", machine_id))
	var out_item: String = str(m.get("output_item", ""))
	var hours_rem: int = int(m.get("hours_remaining", 0))

	if out_item != "" and hours_rem <= 0:
		var out_qual: int = clampi(int(m.get("output_quality", 0)), 0, 2)
		var out_sell_val: int = maxi(0, int(m.get("output_sell_value", 0)))
		var out_base: int = int(GameData.get_item(out_item).get("sell_price", 0))
		var out_q_mult: float = 1.5 if out_qual >= 2 else (1.25 if out_qual == 1 else 1.0)
		var default_val: int = int(floor(float(out_base) * out_q_mult))
		var override_price: int = out_sell_val if out_sell_val > default_val else 0
		if not InventoryManager.add_item(out_item, 1, out_qual, override_price):
			AudioManager.play_tone(220.0, 0.1)
			EventBus.toast_requested.emit("Tas penuh!")
			return false
		if InventoryManager.has_method("record_almanac"):
			InventoryManager.record_almanac(out_item, 1)
		var out_name: String = str(GameData.get_item(out_item).get("name", out_item))
		m["input_item"] = ""
		m["output_item"] = ""
		m["output_quality"] = 0
		m["output_sell_value"] = 0
		m["hours_remaining"] = 0
		_machine_dirty = true
		AudioManager.play_sfx_named("harvest")
		_pulse_player_sprite()
		var m_holder: Node2D = _machine_sprites.get(k, null) as Node2D
		if m_holder != null:
			pulse_node_squash(m_holder, Vector2(1.15, 0.86), 0.12)
		_spawn_vfx(grid_pos, Color(1.0, 0.88, 0.35))
		_spawn_floating_text(grid_pos, "+1 %s" % out_name, Color(1.0, 0.94, 0.45))
		EventBus.toast_requested.emit("Mengambil %s!" % out_name)
		mark_dirty()
		return true

	if out_item != "" and hours_rem > 0:
		var proc_name: String = str(GameData.get_item(out_item).get("name", out_item))
		EventBus.toast_requested.emit("%s memproses %s (%d jam lagi)." % [machine_name, proc_name, hours_rem])
		return false

	if item_id in ["tool_axe", "tool_pickaxe"]:
		if not InventoryManager.add_item(machine_id, 1):
			EventBus.toast_requested.emit("Tas penuh!")
			return false
		machines.erase(k)
		_machine_dirty = true
		AudioManager.play_sfx_named("till")
		_spawn_vfx(grid_pos, Color(0.85, 0.78, 0.55))
		mark_dirty()
		return true

	if item_id != "":
		var preview: Dictionary = _resolve_artisan_recipe(machine_id, item_id, 0)
		if not preview.is_empty():
			var consumed: Dictionary = _consume_machine_input(item_id)
			if bool(consumed.get("ok", false)):
				var resolved: Dictionary = _resolve_artisan_recipe(machine_id, item_id, int(consumed.get("quality", 0)))
				m["input_item"] = item_id
				m["output_item"] = str(resolved["output_item"])
				m["output_quality"] = int(resolved["output_quality"])
				m["output_sell_value"] = int(resolved.get("output_sell_value", 0))
				m["hours_remaining"] = int(resolved["hours"])
				_machine_dirty = true
				AudioManager.play_sfx_named("deco_place")
				_spawn_vfx(grid_pos, Color(0.55, 0.90, 0.55))
				var dest_name: String = str(GameData.get_item(m["output_item"]).get("name", m["output_item"]))
				EventBus.toast_requested.emit("Memproses %s (%d jam)..." % [dest_name, m["hours_remaining"]])
				mark_dirty()
				return true

	if machine_id == "artisan_preserves_jar":
		EventBus.toast_requested.emit("Masukkan hasil panen atau beri liar ke Gentong Selai.")
	else:
		EventBus.toast_requested.emit("Masukkan susu ke Pengepres Keju.")
	return false

func tick_machines_hours(hours: int) -> void:
	if hours <= 0:
		return
	var finished_any: bool = false
	for k in machines.keys():
		var m: Dictionary = machines[k]
		if str(m.get("output_item", "")) != "" and int(m.get("hours_remaining", 0)) > 0:
			var next_h: int = maxi(0, int(m["hours_remaining"]) - hours)
			m["hours_remaining"] = next_h
			if next_h == 0:
				finished_any = true
	if finished_any:
		_machine_dirty = true
		_sync_machine_visuals()
		queue_redraw()

func _on_minute_changed_machines(_year: int, _season: String, _day: int, minute: int) -> void:
	if _last_machine_minute < 0:
		_last_machine_minute = minute
		return
	if minute < _last_machine_minute:
		_last_machine_minute = minute
		return
	var delta: int = minute - _last_machine_minute
	if delta <= 0:
		return
	_last_machine_minute = minute
	_machine_minute_accum += delta
	var elapsed_hours: int = _machine_minute_accum / 60
	if elapsed_hours > 0:
		_machine_minute_accum %= 60
		tick_machines_hours(elapsed_hours)

func _sync_machine_visuals() -> void:
	if not _machine_dirty:
		return
	_ensure_visual_layers()
	for k in _machine_sprites.keys():
		var old_n: Node = _machine_sprites[k] as Node
		if old_n != null and is_instance_valid(old_n):
			old_n.queue_free()
	_machine_sprites.clear()
	for k in machines.keys():
		var parts: PackedStringArray = str(k).split(",")
		if parts.size() != 2:
			continue
		var cell := Vector2i(int(parts[0]), int(parts[1]))
		var m: Dictionary = machines[k]
		var machine_id: String = str(m.get("machine_id", ""))
		var holder := Node2D.new()
		holder.name = "Machine_%d_%d" % [cell.x, cell.y]
		holder.position = Vector2(cell.x * TILE_SIZE + TILE_SIZE * 0.5, cell.y * TILE_SIZE + TILE_SIZE * 0.5)
		if _crops_tex != null:
			var sp := Sprite2D.new()
			sp.texture = _crops_tex
			sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			sp.region_enabled = true
			sp.region_rect = Rect2(80, 96, 16, 16) if machine_id == "artisan_preserves_jar" else Rect2(96, 96, 16, 16)
			holder.add_child(sp)
		if _anim_decor_tex != null:
			var shadow := Sprite2D.new()
			shadow.texture = _anim_decor_tex
			shadow.region_enabled = true
			shadow.region_rect = Rect2(96, 32, 16, 16)
			shadow.position = Vector2(0, 4)
			shadow.z_index = -1
			holder.add_child(shadow)
		var body := StaticBody2D.new()
		var shape := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(12, 10)
		shape.shape = rect
		body.add_child(shape)
		holder.add_child(body)
		var out_item: String = str(m.get("output_item", ""))
		var is_processing: bool = out_item != "" and int(m.get("hours_remaining", 0)) > 0
		if is_processing:
			var m_sp: Sprite2D = holder.get_child(0) as Sprite2D if holder.get_child_count() > 0 else null
			if m_sp != null:
				var bob_tw := holder.create_tween().set_loops()
				bob_tw.tween_property(m_sp, "scale", Vector2(1.06, 0.94), 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
				bob_tw.tween_property(m_sp, "scale", Vector2(0.96, 1.05), 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			var steam := CPUParticles2D.new()
			steam.name = "ProcessingSteam"
			steam.position = Vector2(0, -8)
			steam.amount = 4
			steam.lifetime = 0.9
			steam.direction = Vector2(0, -1)
			steam.spread = 22.0
			steam.initial_velocity_min = 6.0
			steam.initial_velocity_max = 12.0
			steam.gravity = Vector2(0, -4)
			steam.scale_amount_min = 0.5
			steam.scale_amount_max = 0.9
			if _particle_tex != null:
				steam.texture = _particle_tex
			steam.color = Color(0.96, 0.96, 0.98, 0.45)
			holder.add_child(steam)
		var ready_bubble := Sprite2D.new()
		ready_bubble.name = "ReadyBubble"
		ready_bubble.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ready_bubble.position = Vector2(0, -15)
		ready_bubble.scale = Vector2(0.75, 0.75)
		ready_bubble.z_index = 15
		if out_item != "" and int(m.get("hours_remaining", 0)) <= 0:
			ready_bubble.texture = ItemIconAtlas.get_icon(out_item)
			ready_bubble.visible = ready_bubble.texture != null
		else:
			ready_bubble.visible = false
		holder.add_child(ready_bubble)
		_get_prop_parent().add_child(holder)
		_machine_sprites[str(k)] = holder
	_machine_dirty = false

func place_decoration(grid_pos: Vector2i, deco_id: String, consume_inventory: bool = true) -> bool:
	if not (deco_id in DECO_IDS):
		return false
	if not is_valid_decoration_tile(grid_pos):
		EventBus.toast_requested.emit("Petak ini tidak bisa dipasangi dekorasi!")
		return false
	if consume_inventory:
		if InventoryManager.get_active_item().get("item_id", "") == deco_id:
			if not InventoryManager.remove_item_at(InventoryManager.active_slot, 1):
				return false
		elif not InventoryManager.remove_item(deco_id, 1):
			return false
	decorations[_key(grid_pos)] = deco_id
	_deco_dirty = true
	AudioManager.play_sfx_named("deco_place")
	_spawn_vfx(grid_pos, Color(0.95, 0.85, 0.45))
	mark_dirty()
	return true

func reclaim_decoration(grid_pos: Vector2i) -> bool:
	var k: String = _key(grid_pos)
	if not decorations.has(k):
		return false
	var deco_id: String = str(decorations[k])
	if not InventoryManager.add_item(deco_id, 1):
		EventBus.toast_requested.emit("Tas penuh!")
		return false
	decorations.erase(k)
	_deco_dirty = true
	AudioManager.play_sfx_named("deco_place")
	_spawn_vfx(grid_pos, Color(0.85, 0.78, 0.55))
	mark_dirty()
	return true

static func get_lantern_glow_alpha(minute_of_day: int) -> float:
	if minute_of_day < 960:
		return 0.0
	if minute_of_day < 1140:
		return clampf(float(minute_of_day - 960) / 180.0, 0.0, 1.0) * 0.45
	return 0.45 + clampf(float(minute_of_day - 1140) / 120.0, 0.0, 1.0) * 0.35

func _on_minute_changed_lantern(_year: int, _season: String, _day: int, minute_of_day: int) -> void:
	update_lantern_glow(minute_of_day)

func update_lantern_glow(minute_of_day: int) -> void:
	var alpha: float = get_lantern_glow_alpha(minute_of_day)
	for g in _lantern_glows:
		if is_instance_valid(g):
			g.modulate = Color(1.0, 0.82, 0.42, alpha)

func _sync_decoration_visuals() -> void:
	if not _deco_dirty:
		return
	_ensure_visual_layers()
	for k in _deco_sprites.keys():
		var old_n: Node = _deco_sprites[k] as Node
		if old_n != null and is_instance_valid(old_n):
			old_n.queue_free()
	_deco_sprites.clear()
	_lantern_glows.clear()
	if _anim_decor_tex == null:
		_deco_dirty = false
		return
	var deco_cols: Dictionary = {
		"deco_lantern": 0,
		"deco_stone_path": 1,
		"deco_fence": 2,
		"deco_flower_pot": 3,
		"deco_bench": 4
	}
	for k in decorations.keys():
		var parts: PackedStringArray = str(k).split(",")
		if parts.size() != 2:
			continue
		var cell := Vector2i(int(parts[0]), int(parts[1]))
		var deco_id: String = str(decorations[k])
		var col: int = int(deco_cols.get(deco_id, 0))
		var holder := Node2D.new()
		holder.position = Vector2(cell.x * TILE_SIZE + TILE_SIZE * 0.5, cell.y * TILE_SIZE + TILE_SIZE * 0.5)
		holder.z_index = -7 if deco_id == "deco_stone_path" else 0
		var sp := Sprite2D.new()
		sp.texture = _anim_decor_tex
		sp.region_enabled = true
		sp.region_rect = Rect2(col * 16, 32, 16, 16)
		holder.add_child(sp)
		if deco_id != "deco_stone_path":
			var shadow := Sprite2D.new()
			shadow.texture = _anim_decor_tex
			shadow.region_enabled = true
			shadow.region_rect = Rect2(96, 32, 16, 16)
			shadow.position = Vector2(0, 4)
			shadow.z_index = -1
			holder.add_child(shadow)
			var body := StaticBody2D.new()
			var shape := CollisionShape2D.new()
			var rect := RectangleShape2D.new()
			rect.size = Vector2(12, 10)
			shape.shape = rect
			body.add_child(shape)
			holder.add_child(body)
		if deco_id == "deco_lantern" and _glow_tex != null:
			var glow := Sprite2D.new()
			glow.name = "LanternGlow"
			glow.texture = _glow_tex
			glow.scale = Vector2(0.85, 0.85)
			glow.position = Vector2(0, -3)
			glow.z_index = 2
			glow.material = _get_shared_lantern_material()
			holder.add_child(glow)
			_lantern_glows.append(glow)
		var deco_parent: Node2D = self if deco_id == "deco_stone_path" else _get_prop_parent()
		deco_parent.add_child(holder)
		_deco_sprites[str(k)] = holder
	var cur_min: int = TimeManager.minute_of_day if is_instance_valid(TimeManager) else 360
	update_lantern_glow(cur_min)
	_deco_dirty = false

func _key(pos: Vector2i) -> String:
	return "%d,%d" % [pos.x, pos.y]

func _on_tile_interacted(grid_pos: Vector2i, item_id: String) -> void:
	_tile_revision += 1
	var k := _key(grid_pos)
	var state: Dictionary = tiles.get(k, {})

	if machines.has(k):
		interact_machine(grid_pos, item_id)
		return
	if decorations.has(k) and item_id in ["tool_hoe", "tool_axe", "tool_pickaxe"]:
		reclaim_decoration(grid_pos)
		return
	if item_id in MACHINE_IDS:
		place_machine(grid_pos, item_id, true)
		return
	if item_id in DECO_IDS:
		place_decoration(grid_pos, item_id, true)
		return

	if str(state.get("forage_id", "")) != "":
		var fid: String = str(state.get("forage_id", ""))
		var fname: String = str(GameData.get_item(fid).get("name", fid))
		if InventoryManager.add_item(fid, 1):
			if InventoryManager.has_method("record_almanac"):
				InventoryManager.record_almanac(fid, 1)
			tiles.erase(k)
			_ready_dirty = true
			AudioManager.play_sfx_named("harvest")
			_spawn_vfx(grid_pos, Color(0.50, 0.90, 0.45))
			_spawn_floating_text(grid_pos, "+1 %s" % fname, Color(0.55, 1.0, 0.55))
			EventBus.toast_requested.emit("Memetik %s!" % fname)
			EventBus.tutorial_action.emit("foraged")
			_sync_tile_visuals()
			queue_redraw()
		else:
			EventBus.toast_requested.emit("Tas penuh!")
		return

	if item_id == "tool_hoe":
		var offsets: Array[Vector2i] = [Vector2i.ZERO]
		if InventoryManager.get_meta("hoe_lv2", false):
			var pl: Node2D = _get_player_node()
			var facing: Vector2 = pl.get("facing_dir") if (pl != null and "facing_dir" in pl) else Vector2.DOWN
			offsets = get_lv2_area_offsets(facing)
		var can_till: bool = false
		for off in offsets:
			var p: Vector2i = grid_pos + off
			if is_valid_farm_spawn_tile(p) and tiles.get(_key(p), {}).is_empty():
				can_till = true
				break
		if not can_till:
			if state.get("ready", false) and not state.get("withered", false):
				_harvest_tile(state, grid_pos)
			return
		var hoe_cost: int = InventoryManager.get_effective_stamina_cost(1 if InventoryManager.get_meta("hoe_lv3", false) else 2)
		if not InventoryManager.consume_stamina(hoe_cost):
			EventBus.toast_requested.emit("Stamina habis! Makan atau tidur.")
			return
		for off in offsets:
			var p: Vector2i = grid_pos + off
			var pk: String = _key(p)
			if is_valid_farm_spawn_tile(p) and tiles.get(pk, {}).is_empty():
				tiles[pk] = { "tilled": true, "watered": false, "crop_id": "", "days_grown": 0, "withered": false, "ready": false }
				_spawn_vfx(p, Color(0.55, 0.35, 0.18))
		_ready_dirty = true
		AudioManager.play_sfx_named("till")
		_pulse_player_sprite()
		EventBus.tutorial_action.emit("tilled")
	elif item_id == "tool_watering_can":
		var offsets: Array[Vector2i] = [Vector2i.ZERO]
		if InventoryManager.get_meta("watering_lv2", false):
			var pl_w: Node2D = _get_player_node()
			var facing_w: Vector2 = pl_w.get("facing_dir") if (pl_w != null and "facing_dir" in pl_w) else Vector2.DOWN
			offsets = get_lv2_area_offsets(facing_w)
		var needs_water: bool = false
		for off in offsets:
			var pk: String = _key(grid_pos + off)
			if tiles.has(pk) and tiles[pk].get("tilled", false) and not tiles[pk].get("watered", false):
				needs_water = true
				break
		if needs_water:
			if InventoryManager.get_watering_can_charge() <= 0:
				AudioManager.play_sfx_named("ui_click")
				EventBus.toast_requested.emit("Penyiram kosong — isi ulang di kolam!")
				_spawn_floating_text(grid_pos, "Kosong!", Color(1.0, 0.55, 0.35))
				return
			var water_cost: int = InventoryManager.get_effective_stamina_cost(1 if InventoryManager.get_meta("watering_lv3", false) else 2)
			if not InventoryManager.consume_stamina(water_cost):
				EventBus.toast_requested.emit("Stamina habis! Makan atau tidur.")
				return
			InventoryManager.use_water_charge(1)
			var watered_planted: bool = false
			for off in offsets:
				var p: Vector2i = grid_pos + off
				var pk: String = _key(p)
				if tiles.has(pk) and tiles[pk].get("tilled", false) and not tiles[pk].get("watered", false):
					tiles[pk]["watered"] = true
					if str(tiles[pk].get("crop_id", "")) != "":
						watered_planted = true
					_spawn_vfx(p, Color(0.35, 0.72, 0.98))
					_bounce_prop_sprite(p)
			AudioManager.play_sfx_named("water")
			if watered_planted:
				EventBus.tutorial_action.emit("watered")
		elif state.get("ready", false) and not state.get("withered", false):
			_harvest_tile(state, grid_pos)
	elif item_id == "tool_axe":
		if state.get("tree", false):
			var wood_qty: int = randi_range(6, 10)
			if not InventoryManager.can_add_item("res_wood", wood_qty):
				EventBus.toast_requested.emit("Tas penuh!")
				return
			var axe_cost: int = InventoryManager.get_effective_stamina_cost(3)
			if not InventoryManager.consume_stamina(axe_cost):
				EventBus.toast_requested.emit("Stamina habis! Makan atau tidur.")
				return
			InventoryManager.add_item("res_wood", wood_qty)
			tiles.erase(k)
			AudioManager.play_sfx_named("till")
			_pulse_player_sprite()
			_flash_player_sprite()
			_spawn_vfx(grid_pos, Color(0.45, 0.28, 0.14))
			_spawn_vfx(grid_pos, Color(0.32, 0.70, 0.28))
			if is_inside_tree() and get_tree() != null and get_tree().current_scene != null and get_tree().current_scene.has_method("trigger_camera_shake"):
				get_tree().current_scene.trigger_camera_shake(2.2, 0.08)
			EventBus.toast_requested.emit("+%d Kayu!" % wood_qty)
		elif state.get("sprinkler", false):
			if not InventoryManager.add_item("craft_sprinkler", 1):
				EventBus.toast_requested.emit("Tas penuh!")
				return
			state.erase("sprinkler")
			if not state.get("tilled", false) and str(state.get("crop_id", "")) == "":
				tiles.erase(k)
			AudioManager.play_sfx_named("till")
		elif state.get("sprinkler_lv2", false):
			if not InventoryManager.add_item("sprinkler_lv2", 1):
				EventBus.toast_requested.emit("Tas penuh!")
				return
			state.erase("sprinkler_lv2")
			if not state.get("tilled", false) and str(state.get("crop_id", "")) == "":
				tiles.erase(k)
			AudioManager.play_sfx_named("till")
		elif state.get("scarecrow", false):
			if not InventoryManager.add_item("craft_scarecrow", 1):
				EventBus.toast_requested.emit("Tas penuh!")
				return
			state.erase("scarecrow")
			if not state.get("tilled", false) and str(state.get("crop_id", "")) == "":
				tiles.erase(k)
			AudioManager.play_sfx_named("till")
	elif item_id == "tool_scythe":
		if state.get("withered", false):
			state["crop_id"] = ""
			state["withered"] = false
			state["days_grown"] = 0
			state["ready"] = false
			_ready_dirty = true
			AudioManager.play_sfx_named("till")
			_spawn_vfx(grid_pos, Color(0.55, 0.50, 0.42))
			if randf() < 0.20 and InventoryManager.add_item("item_hay", 1):
				EventBus.toast_requested.emit("Dapat +1 Jerami!")
		elif state.get("ready", false) and not state.get("withered", false):
			_harvest_tile(state, grid_pos)
		elif state.is_empty():
			AudioManager.play_sfx_named("till")
			_spawn_vfx(grid_pos, Color(0.45, 0.78, 0.35))
			if randf() < 0.20 and InventoryManager.add_item("item_hay", 1):
				EventBus.toast_requested.emit("Dapat +1 Jerami!")
	elif item_id.begins_with("seed_"):
		if state.get("tilled", false) and state.get("crop_id", "") == "" and not state.get("tree", false) and not state.get("sprinkler", false) and not state.get("sprinkler_lv2", false) and not state.get("scarecrow", false):
			var crop_id := _find_crop_by_seed(item_id)
			if crop_id != "":
				var crop_def := GameData.get_crop(crop_id)
				var seasons: Array = crop_def.get("seasons", [])
				var greenhouse_blessing: bool = is_instance_valid(InventoryManager) and InventoryManager.ancient_tree_restored
				if (TimeManager.get_season() in seasons) or greenhouse_blessing:
					var total_days: int = int(crop_def.get("total_days", 4))
					var remaining_days: int = TimeManager.DAYS_PER_SEASON - TimeManager.day + 1
					var next_season: String = TimeManager.SEASONS[(TimeManager.season_index + 1) % TimeManager.SEASONS.size()]
					if not greenhouse_blessing and remaining_days < total_days and not (next_season in seasons):
						EventBus.toast_requested.emit("Peringatan: sisa %d hari musim ini (< %d hari tumbuh)!" % [remaining_days, total_days])
					if InventoryManager.remove_item_at(InventoryManager.active_slot, 1):
						state["crop_id"] = crop_id
						state["days_grown"] = 0
						state["ready"] = false
						_ready_dirty = true
						AudioManager.play_sfx_named("plant")
						_spawn_vfx(grid_pos, Color(0.40, 0.85, 0.40))
						EventBus.tutorial_action.emit("planted")
				else:
					EventBus.toast_requested.emit("Benih tidak cocok musim ini!")
		elif state.get("ready", false) and not state.get("withered", false):
			_harvest_tile(state, grid_pos)
		elif state.get("crop_id", "") != "":
			var info: String = get_tile_status_text(grid_pos)
			if info != "":
				EventBus.toast_requested.emit(info)
	elif item_id == "craft_sprinkler":
		_place_farm_object(grid_pos, k, state, "sprinkler", Color(0.45, 0.85, 0.95), item_id)
	elif item_id == "sprinkler_lv2":
		_place_farm_object(grid_pos, k, state, "sprinkler_lv2", Color(0.95, 0.85, 0.35), item_id)
	elif item_id == "craft_scarecrow":
		_place_farm_object(grid_pos, k, state, "scarecrow", Color(0.95, 0.55, 0.20), item_id)
	elif state.get("ready", false):
		_harvest_tile(state, grid_pos)
	elif state.get("crop_id", "") != "":
		var info: String = get_tile_status_text(grid_pos)
		if info != "":
			EventBus.toast_requested.emit(info)
	_sync_tile_visuals()
	queue_redraw()

func _place_farm_object(grid_pos: Vector2i, k: String, state: Dictionary, prop: String, vfx_color: Color, item_id: String = "") -> void:
	if not is_valid_farm_spawn_tile(grid_pos):
		return
	if machines.has(k) or decorations.has(k) or state.get(prop, false) or state.get("tree", false) or state.get("sprinkler", false) or state.get("sprinkler_lv2", false) or state.get("scarecrow", false) or str(state.get("crop_id", "")) != "" or str(state.get("forage_id", "")) != "":
		return
	var consume_id: String = item_id
	if consume_id == "":
		consume_id = "craft_sprinkler" if prop == "sprinkler" else ("craft_scarecrow" if prop == "scarecrow" else prop)
	var consumed: bool = false
	if str(InventoryManager.get_active_item().get("item_id", "")) == consume_id:
		consumed = InventoryManager.remove_item_at(InventoryManager.active_slot, 1)
	else:
		consumed = InventoryManager.remove_item(consume_id, 1)
	if consumed:
		if state.is_empty():
			tiles[k] = { "tilled": false, "watered": false, "crop_id": "", "days_grown": 0, "withered": false, "ready": false, prop: true }
		else:
			state[prop] = true
		AudioManager.play_sfx_named("plant")
		_spawn_vfx(grid_pos, vfx_color)

func _harvest_tile(state: Dictionary, grid_pos: Vector2i = Vector2i.ZERO, silent: bool = false, fx: bool = true) -> int:
	if state.get("withered", false):
		return 0
	var crop_def := GameData.get_crop(str(state.get("crop_id", "")))
	if crop_def.is_empty():
		return 0
	var harvest_id: String = str(crop_def.get("harvest_item_id", ""))
	var h_min: int = int(crop_def.get("harvest_min", 1))
	var h_max: int = maxi(h_min, int(crop_def.get("harvest_max", h_min)))
	var qty: int = randi_range(h_min, h_max)
	var has_scarecrow: bool = _has_scarecrow_near(grid_pos)
	var r: float = randf()
	if is_instance_valid(InventoryManager) and InventoryManager.ancient_tree_restored:
		r = maxf(0.0, r - 0.15)
	var quality: int = 0
	if has_scarecrow:
		quality = 2 if r < 0.15 else (1 if r < 0.50 else 0)
	else:
		quality = 2 if r < 0.05 else (1 if r < 0.20 else 0)
	if state["crop_id"] == "crop_moonberry" and TimeManager.minute_of_day >= 1080:
		quality = maxi(quality, 1)
	if InventoryManager.add_item(harvest_id, qty, quality):
		if InventoryManager.has_method("record_almanac"):
			InventoryManager.record_almanac(harvest_id, qty)
		if not silent:
			AudioManager.play_sfx_named("harvest")
			_pulse_player_sprite()
			if is_inside_tree() and get_tree() != null and get_tree().current_scene != null and get_tree().current_scene.has_method("trigger_camera_shake"):
				get_tree().current_scene.trigger_camera_shake(1.5, 0.08)
		var q_tag: String = "★★" if quality == 2 else ("★" if quality == 1 else "")
		var crop_name: String = str(GameData.get_item(harvest_id).get("name", ""))
		var regrow: int = int(crop_def.get("regrow_days", 0))
		if fx:
			_spawn_vfx(grid_pos, Color(0.98, 0.86, 0.25))
			if regrow > 0:
				_bounce_prop_sprite(grid_pos)
				_flash_prop_sprite(grid_pos)
			var pop_txt: String = "+%d %s%s" % [qty, crop_name, q_tag] if crop_name != "" else "+%d%s" % [qty, q_tag]
			_spawn_floating_text(grid_pos, pop_txt, Color(1.0, 0.94, 0.45))
		if not silent and quality > 0:
			EventBus.toast_requested.emit("Panen kualitas %s!" % q_tag)
		if regrow > 0:
			state["ready"] = false
			state["days_grown"] = int(crop_def.get("total_days", 4)) - regrow
		else:
			state["crop_id"] = ""
			state["days_grown"] = 0
			state["ready"] = false
		_ready_dirty = true
		return qty
	if not silent:
		AudioManager.play_tone(220.0, 0.1)
		EventBus.toast_requested.emit("Tas penuh! Kosongkan slot untuk memanen.")
	return 0

func harvest_all_ready() -> Dictionary:
	var plots_harvested: int = 0
	var items_collected: int = 0
	var bag_full: bool = false
	var fx_origin: Vector2i = target_grid_pos
	var player: Node2D = _get_player_node()
	if player != null:
		var local_pos: Vector2 = to_local(player.global_position)
		fx_origin = Vector2i(floori(local_pos.x / float(TILE_SIZE)), floori(local_pos.y / float(TILE_SIZE)))
	var candidates: Array[Dictionary] = []
	for k in tiles.keys():
		var state: Variant = tiles[k]
		if typeof(state) != TYPE_DICTIONARY:
			continue
		var st: Dictionary = state
		if not st.get("ready", false) or st.get("crop_id", "") == "" or st.get("withered", false):
			continue
		var parts: PackedStringArray = str(k).split(",")
		var gpos := Vector2i(int(parts[0]), int(parts[1])) if parts.size() == 2 else Vector2i.ZERO
		candidates.append({ "key": str(k), "state": st, "pos": gpos })
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var pa: Vector2i = a["pos"]
		var pb: Vector2i = b["pos"]
		var da: int = absi(pa.x - fx_origin.x) + absi(pa.y - fx_origin.y)
		var db: int = absi(pb.x - fx_origin.x) + absi(pb.y - fx_origin.y)
		return da < db if da != db else str(a["key"]) < str(b["key"])
	)
	var fx_spawned: int = 0
	for cand in candidates:
		var st: Dictionary = cand["state"]
		var gpos: Vector2i = cand["pos"]
		var spawn_fx: bool = fx_spawned < MAX_HARVEST_FX
		var got: int = _harvest_tile(st, gpos, true, spawn_fx)
		if got > 0:
			plots_harvested += 1
			items_collected += got
			if spawn_fx:
				fx_spawned += 1
		else:
			bag_full = true
			break
	if plots_harvested > 0:
		mark_dirty()
		AudioManager.play_sfx_named("harvest")
		var msg := "Panen Semua: +%d hasil dari %d petak!" % [items_collected, plots_harvested]
		if bag_full:
			msg += " (Tas penuh!)"
		EventBus.toast_requested.emit(msg)
	elif bag_full:
		AudioManager.play_tone(220.0, 0.1)
		EventBus.toast_requested.emit("Tas penuh! Kosongkan slot untuk memanen.")
	else:
		AudioManager.play_sfx_named("ui_click")
		EventBus.toast_requested.emit("Belum ada tanaman yang siap dipanen.")
	return { "plots": plots_harvested, "items": items_collected, "bag_full": bag_full }

func count_ready_crops() -> int:
	if not _ready_dirty:
		return _cached_ready_count
	var count: int = 0
	for k in tiles.keys():
		var st: Variant = tiles[k]
		if typeof(st) == TYPE_DICTIONARY and st.get("ready", false) and st.get("crop_id", "") != "" and not st.get("withered", false):
			count += 1
	_cached_ready_count = count
	_ready_dirty = false
	return count

func get_tile_status_text(grid_pos: Vector2i) -> String:
	var k: String = _key(grid_pos)
	if machines.has(k):
		var m: Dictionary = machines[k]
		var m_name: String = str(GameData.get_item(str(m.get("machine_id", ""))).get("name", "Mesin"))
		var out_id: String = str(m.get("output_item", ""))
		var hours_rem: int = int(m.get("hours_remaining", 0))
		if out_id != "" and hours_rem <= 0:
			var out_name: String = str(GameData.get_item(out_id).get("name", out_id))
			return "✨ %s: Siap Ambil %s!" % [m_name, out_name]
		if out_id != "":
			var proc_name: String = str(GameData.get_item(out_id).get("name", out_id))
			return "⚙️ %s: %s (%dj lg)" % [m_name, proc_name, hours_rem]
		return "🪵 %s: Kosong (Isi bahan)" % m_name
	var state: Dictionary = tiles.get(k, {})
	if state.is_empty():
		return ""
	if state.get("sprinkler_lv2", false):
		return "💧 Sprinkler Lv2 (Area 5x5)"
	if state.get("tree", false):
		return "🌲 Pohon (Tebang dgn Kapak)"

	if str(state.get("forage_id", "")) != "":
		var fid: String = str(state.get("forage_id", ""))
		var fname: String = str(GameData.get_item(fid).get("name", fid))
		return "🌿 %s (Ambil gratis)" % fname
	if state.get("withered", false):
		return "🥀 Tanaman Layu (Bersihkan dgn Sabit)"
	var crop_id: String = str(state.get("crop_id", ""))
	if crop_id != "":
		var crop_def: Dictionary = GameData.get_crop(crop_id)
		var h_id: String = str(crop_def.get("harvest_item_id", crop_id))
		var crop_name: String = str(GameData.get_item(h_id).get("name", crop_id))
		if state.get("ready", false):
			return "✨ %s: Siap Panen!" % crop_name
		var days: int = int(state.get("days_grown", 0))
		var total_days: int = maxi(1, int(crop_def.get("total_days", 4)))
		var rem: int = maxi(1, total_days - days)
		var water_tag: String = "💧Basah" if state.get("watered", false) else "☀️Belum disiram"
		return "🌱 %s: %d/%d hr (%dh lg) • %s" % [crop_name, days, total_days, rem, water_tag]
	if state.get("tilled", false):
		return "🟫 Tanah Gembur • %s" % ("💧Basah" if state.get("watered", false) else "Siap Tanam")
	return ""

func _has_scarecrow_near(grid_pos: Vector2i) -> bool:
	for dx in range(-2, 3):
		for dy in range(-2, 3):
			var nk := "%d,%d" % [grid_pos.x + dx, grid_pos.y + dy]
			if tiles.has(nk) and tiles[nk].get("scarecrow", false):
				return true
	return false

func is_valid_farm_spawn_tile(grid_pos: Vector2i) -> bool:
	if _is_blocked_landmark_or_zone(grid_pos):
		return false
	var k: String = _key(grid_pos)
	if decorations.has(k) or machines.has(k):
		return false
	# Paths from WorldTilemapBuilder
	if grid_pos.y == -2 and grid_pos.x >= -7 and grid_pos.x <= 8:
		return false
	if grid_pos.x == 4 and grid_pos.y >= -3 and grid_pos.y <= 3:
		return false
	if grid_pos.y == 3 and grid_pos.x >= 4 and grid_pos.x <= 9:
		return false
	if grid_pos.x == -6 and grid_pos.y >= -2 and grid_pos.y <= 3:
		return false
	if grid_pos.y == -5 and grid_pos.x >= -9 and grid_pos.x <= 9:
		if grid_pos.x == -9 or grid_pos.x == 9 or (absi(grid_pos.x - 4) > 1 and absi(grid_pos.x + 4) > 1):
			return false
	return true

func _spawn_trees(target_count: int) -> void:
	var existing: int = 0
	for k in tiles.keys():
		if tiles[k].get("tree", false):
			existing += 1
	var attempts: int = 0
	while existing < target_count and attempts < 60:
		attempts += 1
		var tx: int = randi_range(2, 18)
		var ty: int = randi_range(2, 10)
		var pos := Vector2i(tx, ty)
		if not is_valid_farm_spawn_tile(pos):
			continue
		var tk := "%d,%d" % [tx, ty]
		if not tiles.has(tk):
			tiles[tk] = { "tilled": false, "watered": false, "crop_id": "", "days_grown": 0, "withered": false, "ready": false, "tree": true }
			existing += 1

func spawn_daily_forageables(target_count: int = 4) -> void:
	var existing: int = 0
	for k in tiles.keys():
		if str(tiles[k].get("forage_id", "")) != "":
			existing += 1
	var season: String = TimeManager.get_season()
	var pool: Array = ["forage_berry", "forage_wildflower"] if season in ["spring", "summer"] else ["forage_mushroom", "forage_berry"]
	if season == "winter":
		pool = ["forage_mushroom"]
	var attempts: int = 0
	while existing < target_count and attempts < 60:
		attempts += 1
		var fx: int = randi_range(1, 18)
		var fy: int = randi_range(1, 11)
		if fx <= 2 and fy <= 2:
			continue
		var pos := Vector2i(fx, fy)
		if not is_valid_farm_spawn_tile(pos):
			continue
		var fk := "%d,%d" % [fx, fy]
		if not tiles.has(fk):
			var fid: String = pool[randi() % pool.size()]
			tiles[fk] = { "tilled": false, "watered": false, "crop_id": "", "days_grown": 0, "withered": false, "ready": false, "forage_id": fid }
			existing += 1

static func pulse_node_squash(node: Node2D, peak_scale: Vector2 = Vector2(1.15, 0.88), duration: float = 0.12) -> void:
	if node == null or not is_instance_valid(node) or not node.is_inside_tree():
		return
	if is_instance_valid(AudioManager) and not AudioManager.screen_juice_enabled:
		return
	var prev_tw: Variant = node.get_meta("_squash_tween") if node.has_meta("_squash_tween") else null
	if prev_tw is Tween and (prev_tw as Tween).is_valid():
		(prev_tw as Tween).kill()
	node.scale = peak_scale
	var tw := node.create_tween()
	tw.tween_property(node, "scale", Vector2.ONE, duration).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	node.set_meta("_squash_tween", tw)

static func flash_node_hit(node: CanvasItem, flash_color: Color = Color(1.8, 1.8, 1.8, 1.0), duration: float = 0.03) -> void:
	if node == null or not is_instance_valid(node) or not node.is_inside_tree():
		return
	if is_instance_valid(AudioManager) and not AudioManager.screen_juice_enabled:
		return
	var prev_tw: Variant = node.get_meta("_hit_flash_tween") if node.has_meta("_hit_flash_tween") else null
	if prev_tw is Tween and (prev_tw as Tween).is_valid():
		(prev_tw as Tween).kill()
	node.modulate = flash_color
	var tw := node.create_tween()
	tw.tween_property(node, "modulate", Color.WHITE, maxf(0.02, duration))
	node.set_meta("_hit_flash_tween", tw)

func _pulse_player_sprite(peak_scale: Vector2 = Vector2(1.15, 0.88), duration: float = 0.12) -> void:
	var pl: Node2D = _get_player_node()
	if pl == null or not is_instance_valid(pl):
		return
	var sp: Node2D = pl.get_node_or_null("AnimatedSprite2D") as Node2D
	if sp != null:
		pulse_node_squash(sp, peak_scale, duration)

func _flash_player_sprite() -> void:
	var pl: Node2D = _get_player_node()
	if pl == null or not is_instance_valid(pl):
		return
	var sp: CanvasItem = pl.get_node_or_null("AnimatedSprite2D") as CanvasItem
	if sp != null:
		flash_node_hit(sp, Color(1.45, 1.45, 1.35, 1.0), 0.03)

func _bounce_prop_sprite(grid_pos: Vector2i) -> void:
	if not is_inside_tree():
		return
	var sp: Sprite2D = _prop_sprites.get(grid_pos, null) as Sprite2D
	if sp == null or not is_instance_valid(sp):
		return
	pulse_node_squash(sp, Vector2(1.15, 0.86), 0.12)

func _flash_prop_sprite(grid_pos: Vector2i) -> void:
	if not is_inside_tree():
		return
	var sp: Sprite2D = _prop_sprites.get(grid_pos, null) as Sprite2D
	if sp == null or not is_instance_valid(sp):
		return
	flash_node_hit(sp, Color(1.7, 1.65, 1.3, 1.0), 0.03)

func _spawn_vfx(grid_pos: Vector2i, color: Color) -> void:
	if not is_inside_tree():
		return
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
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.1
	if _particle_tex != null:
		p.texture = _particle_tex
	p.color = color
	add_child(p)
	get_tree().create_timer(0.45).timeout.connect(p.queue_free)

func _spawn_floating_text(grid_pos: Vector2i, text: String, color: Color) -> void:
	if not is_inside_tree():
		return
	var lbl := Label.new()
	lbl.text = text
	lbl.position = Vector2(grid_pos.x * TILE_SIZE, grid_pos.y * TILE_SIZE - 6)
	lbl.add_theme_font_size_override("font_size", 9)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_outline_color", Color(0.10, 0.06, 0.03, 0.95))
	lbl.add_theme_constant_override("outline_size", 1)
	lbl.z_index = 10
	add_child(lbl)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(lbl, "position:y", lbl.position.y - 12.0, 0.5)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.5)
	tw.chain().tween_callback(lbl.queue_free)

func _on_day_started(_year: int, season: String, _day: int, weather: String) -> void:
	var is_raining: bool = (weather == "rain" or weather == "storm")
	for k in tiles.keys():
		var state: Dictionary = tiles[k]
		var crop_id: String = state.get("crop_id", "")
		if crop_id != "" and not state.get("withered", false):
			var crop_def := GameData.get_crop(crop_id)
			var greenhouse_blessing: bool = is_instance_valid(InventoryManager) and InventoryManager.ancient_tree_restored
			if not (season in crop_def.get("seasons", [])) and not greenhouse_blessing:
				state["withered"] = true
				state["ready"] = false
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
	# Auto-water 5x5 around placed Sprinkler Lv2
	for k in tiles.keys():
		if tiles[k].get("sprinkler_lv2", false):
			var parts: PackedStringArray = k.split(",")
			if parts.size() == 2:
				var sx: int = int(parts[0])
				var sy: int = int(parts[1])
				for dx in range(-2, 3):
					for dy in range(-2, 3):
						if dx == 0 and dy == 0:
							continue
						var nk := "%d,%d" % [sx + dx, sy + dy]
						if tiles.has(nk) and tiles[nk].get("tilled", false):
							tiles[nk]["watered"] = true
	# Finish overnight artisan machine batches
	for mk in machines.keys():
		var m: Dictionary = machines[mk]
		if str(m.get("output_item", "")) != "" and int(m.get("hours_remaining", 0)) > 0:
			m["hours_remaining"] = 0
			_machine_dirty = true
	_machine_minute_accum = 0
	_last_machine_minute = TimeManager.START_MINUTE
	# Respawn trees slowly up to 6
	_spawn_trees(6)
	spawn_daily_forageables(randi_range(3, 6))
	if is_raining:
		EventBus.toast_requested.emit("Hujan pagi — semua tanaman tersiram otomatis!")
	_ready_dirty = true
	_tile_revision += 1
	_sync_tile_visuals()
	queue_redraw()

func _find_crop_by_seed(seed_id: String) -> String:
	for cid in GameData.crops.keys():
		if GameData.crops[cid].get("seed_item_id", "") == seed_id:
			return cid
	return ""
