extends Node2D

const InteractionHandler = preload("res://scenes/main/InteractionHandler.gd")
const WorldTilemapBuilder = preload("res://scenes/farm/WorldTilemapBuilder.gd")
const FarmPathfinder = preload("res://scenes/farm/FarmPathfinder.gd")
const POND_WATER_CELLS: Array[Vector2i] = [
	Vector2i(-9, 3), Vector2i(-8, 3), Vector2i(-7, 3),
	Vector2i(-9, 4), Vector2i(-8, 4), Vector2i(-7, 4)
]

@onready var ground_layer: TileMapLayer = get_node_or_null("GroundLayer") as TileMapLayer
@onready var path_layer: TileMapLayer = get_node_or_null("PathLayer") as TileMapLayer
@onready var day_night_modulate: CanvasModulate = get_node_or_null("DayNightModulate") as CanvasModulate
@onready var ysort_root: Node2D = get_node_or_null("YSortRoot") as Node2D
@onready var house_light: Sprite2D = get_node_or_null("YSortRoot/Bed/HouseLight") as Sprite2D
@onready var mine_light: Sprite2D = get_node_or_null("YSortRoot/MineSpot/MineLight") as Sprite2D
@onready var player: CharacterBody2D = $YSortRoot/Player
@onready var farm_tiles: Node2D = $FarmTileManager
@onready var bed: Node2D = $YSortRoot/Bed
@onready var shipping_bin: Node2D = $YSortRoot/ShippingBin
@onready var shop_counter: Node2D = $YSortRoot/ShopCounter
@onready var notice_board: Node2D = get_node_or_null("YSortRoot/NoticeBoard") as Node2D
@onready var npc_aria: CharacterBody2D = $YSortRoot/NPCAria
@onready var pond_spot: Node2D = $PondSpot
@onready var coop_spot: Node2D = $YSortRoot/CoopSpot
@onready var mine_spot: Node2D = $YSortRoot/MineSpot
@onready var festival_stand: Node2D = get_node_or_null("YSortRoot/FestivalStand") as Node2D
@onready var festival_decor: Node2D = get_node_or_null("FestivalDecor") as Node2D
@onready var fishing_logic: Node = $FishingMinigame/Logic
@onready var animal_manager: Node = $AnimalManager
@onready var mine_generator: Node = $MineGenerator

var _weather_particles: CPUParticles2D
var _fade_layer: CanvasLayer
var _fade_rect: ColorRect
var _fade_tween: Tween
var pathfinder: FarmPathfinder = FarmPathfinder.new()
var npc_bima: CharacterBody2D
var mine_controller: Node2D
var _mine_return_pos: Vector2 = Vector2.ZERO
var current_mine_floor: int = 1
var max_mine_floor: int = 1
var _cached_mine_floor: int = -1
var _cached_floor_layout: Dictionary = {}
var _low_stamina_warned: bool = false
var _midnight_warned: bool = false
var _last_hud_gpos: Vector2i = Vector2i(999999, 999999)
var _last_hud_slot: int = -1
var _last_tile_rev: int = -1
var _last_ctx_pos: Vector2 = Vector2(999999, 999999)
var _pond_shimmer_accum: float = 0.0
var _pond_shimmer_frame: int = 0
@onready var touch_controls: CanvasLayer = get_node_or_null("TouchControls")
@onready var hud: CanvasLayer = get_node_or_null("HUD")

func _ready() -> void:
	TimeManager.is_paused = false
	if is_inside_tree() and get_tree():
		get_tree().set_quit_on_go_back(false)
		get_tree().set_auto_accept_quit(false)
	EventBus.action_button_pressed.connect(_on_action_pressed)
	EventBus.day_started.connect(_on_day_started)
	EventBus.stamina_changed.connect(_on_stamina_changed)
	EventBus.minute_changed.connect(_on_minute_changed)
	EventBus.inventory_updated.connect(update_notice_board_badge)
	EventBus.gold_changed.connect(_on_notice_badge_gold_changed)
	if EventBus.has_signal("house_upgraded"):
		EventBus.house_upgraded.connect(_on_house_upgraded)
	_setup_weather_particles()
	_setup_fade_overlay()
	WorldTilemapBuilder.populate_world_layers(ground_layer, path_layer)
	apply_seasonal_palette(TimeManager.get_season())
	_update_weather_particles(TimeManager.weather_today)
	_update_day_night_lighting(TimeManager.minute_of_day)
	_spawn_npc_bima()
	mine_controller = preload("res://scenes/mine/MineController.gd").new()
	mine_controller.name = "MineController"
	mine_controller.position = Vector2(2000, 2000)
	add_child(mine_controller)
	EventBus.passed_out_overnight.connect(_on_passed_out_in_mine)
	if animal_manager and animal_manager.animals.is_empty():
		animal_manager.add_animal("chicken", "Chicky")
		animal_manager.add_animal("cow", "Moomoo")
	_update_festival_decor()
	if fishing_logic:
		fishing_logic.fish_caught.connect(func(fid):
			AudioManager.play_tone(660.0, 0.12)
			var item_def: Dictionary = GameData.get_item(fid)
			var fish_name: String = str(item_def.get("name", fid))
			var q: int = fishing_logic.last_catch_quality if "last_catch_quality" in fishing_logic else 0
			var star_suffix: String = " ★★" if q >= 2 else (" ★" if q == 1 else "")
			EventBus.dialog_requested.emit("Memancing", ["Dapat ikan: %s%s!" % [fish_name, star_suffix]]))
		fishing_logic.fish_escaped.connect(func():
			AudioManager.play_tone(220.0, 0.15)
			EventBus.dialog_requested.emit("Memancing", ["Yah, ikannya lepas!"]))
	var is_new_farm: bool = SaveManager.consume_pending_new_farm()
	if is_new_farm:
		SaveManager.save_game(farm_tiles.tiles, shipping_bin.queued_items, _get_save_extra())
	else:
		var saved: Dictionary = SaveManager.load_game()
		if not saved.is_empty():
			_apply_loaded_state(saved)
	if hud and hud.has_method("refresh_tutorial"):
		hud.refresh_tutorial()
	_on_house_upgraded(InventoryManager.house_level)
	update_notice_board_badge()
	_wire_pathfinder()
	if SaveManager.has_meta("_pending_scene_fade_in") and bool(SaveManager.get_meta("_pending_scene_fade_in", false)):
		SaveManager.remove_meta("_pending_scene_fade_in")
		_play_morning_fade_in(0.26, 1.0)

func _apply_loaded_state(saved: Dictionary) -> void:
	var tiles_raw: Variant = saved.get("farm_tiles", {})
	if farm_tiles:
		farm_tiles.set_tiles_data(tiles_raw if typeof(tiles_raw) == TYPE_DICTIONARY else {})
		var decos_raw: Variant = saved.get("decorations", {})
		if farm_tiles.has_method("set_decorations_data"):
			farm_tiles.set_decorations_data(decos_raw if typeof(decos_raw) == TYPE_DICTIONARY else {})
		var machines_raw: Variant = saved.get("machines", {})
		if farm_tiles.has_method("set_machines_data"):
			farm_tiles.set_machines_data(machines_raw if typeof(machines_raw) == TYPE_DICTIONARY else {})
	_last_tile_rev = -1
	_last_hud_gpos = Vector2i(999999, 999999)
	_last_ctx_pos = Vector2(999999, 999999)
	if shipping_bin:
		shipping_bin.queued_items.clear()
		var bin_raw: Variant = saved.get("shipping_bin", [])
		var bin_items: Array = bin_raw if typeof(bin_raw) == TYPE_ARRAY else []
		for entry in bin_items:
			if typeof(entry) == TYPE_DICTIONARY:
				shipping_bin.queued_items.append(entry)
	var animals_raw: Variant = saved.get("animals", [])
	var saved_animals: Array = animals_raw if typeof(animals_raw) == TYPE_ARRAY else []
	if animal_manager and not bool(saved.get("_preserve_starter_animals", false)):
		animal_manager.animals.clear()
		for a in saved_animals:
			if typeof(a) == TYPE_DICTIONARY:
				animal_manager.animals.append(a)
		animal_manager.trough_hay = maxi(0, int(saved.get("trough_hay", 0)))
		if animal_manager.has_method("sync_entities"):
			animal_manager.sync_entities()
	FriendshipManager.weekly_quests = SaveManager.clone_weekly_quests(saved.get("weekly_quests", {}))
	var ppos_raw: Variant = saved.get("player_pos", null)
	if player and typeof(ppos_raw) == TYPE_DICTIONARY:
		var ppos: Dictionary = ppos_raw
		if ppos.has("x") and ppos.has("y") and (typeof(ppos["x"]) == TYPE_FLOAT or typeof(ppos["x"]) == TYPE_INT) and (typeof(ppos["y"]) == TYPE_FLOAT or typeof(ppos["y"]) == TYPE_INT):
			var target_pos := Vector2(float(ppos["x"]), float(ppos["y"]))
			if target_pos.x > 1000.0 or target_pos.y > 1000.0:
				target_pos = get_mine_return_pos()
			if player.is_inside_tree():
				player.global_position = target_pos
			else:
				player.position = target_pos
			if farm_tiles and player.has_method("get_target_grid_pos"):
				farm_tiles.set_target_grid_pos(player.get_target_grid_pos())
	current_mine_floor = maxi(1, int(saved.get("mine_floor", 1)))
	max_mine_floor = maxi(current_mine_floor, int(saved.get("mine_deepest_floor", saved.get("max_mine_floor", 1))))
	if mine_controller:
		mine_controller.deepest_floor = max_mine_floor
	if is_instance_valid(InventoryManager):
		InventoryManager.set_meta("mine_deepest_floor", clampi(max_mine_floor, 0, 15))
	_cached_mine_floor = -1
	_cached_floor_layout.clear()
	_update_weather_particles(TimeManager.weather_today)
	apply_seasonal_palette(TimeManager.get_season())
	if hud and hud.has_method("refresh_quest_toast"):
		hud.refresh_quest_toast()
	if hud and hud.has_method("refresh_tutorial"):
		hud.refresh_tutorial()
	_on_house_upgraded(InventoryManager.house_level)
	update_notice_board_badge()
	_wire_pathfinder()

func _wire_pathfinder() -> void:
	if pathfinder == null:
		pathfinder = FarmPathfinder.new()
	if farm_tiles != null and farm_tiles.has_method("set_pathfinder"):
		farm_tiles.set_pathfinder(pathfinder)
	else:
		pathfinder.rebuild(farm_tiles)
	if player != null and player.has_method("set_pathfinder"):
		player.set_pathfinder(pathfinder)
	if npc_aria != null and npc_aria.has_method("set_pathfinder"):
		npc_aria.set_pathfinder(pathfinder)
	if npc_bima != null and npc_bima.has_method("set_pathfinder"):
		npc_bima.set_pathfinder(pathfinder)

func is_in_mine() -> bool:
	return mine_controller != null and mine_controller.active

func get_mine_return_pos() -> Vector2:
	if _mine_return_pos != Vector2.ZERO:
		return _mine_return_pos
	if mine_spot != null:
		return mine_spot.global_position + Vector2(0, 22)
	return Vector2(64, -20)

func enter_mine(floor_num: int) -> void:
	if mine_controller == null:
		return
	_mine_return_pos = get_mine_return_pos() if not is_in_mine() else _mine_return_pos
	current_mine_floor = clampi(floor_num, 1, 15)
	max_mine_floor = maxi(max_mine_floor, current_mine_floor)
	if is_instance_valid(InventoryManager):
		InventoryManager.set_meta("mine_deepest_floor", clampi(maxi(int(InventoryManager.get_meta("mine_deepest_floor", 0)), max_mine_floor), 0, 15))
	play_fade_transition(func():
		if is_instance_valid(mine_controller):
			mine_controller.enter_mine(current_mine_floor, player)
			max_mine_floor = maxi(max_mine_floor, mine_controller.deepest_floor)
			if is_instance_valid(InventoryManager):
				InventoryManager.set_meta("mine_deepest_floor", clampi(maxi(int(InventoryManager.get_meta("mine_deepest_floor", 0)), max_mine_floor), 0, 15))
	)

func exit_mine() -> void:
	if mine_controller != null and mine_controller.active:
		play_fade_transition(func():
			if is_instance_valid(mine_controller):
				mine_controller.exit_mine(player, get_mine_return_pos())
		)

func _on_passed_out_in_mine() -> void:
	if is_in_mine():
		var home_pos: Vector2 = bed.global_position + Vector2(0, 18) if bed != null else get_mine_return_pos()
		mine_controller.exit_mine(player, home_pos)

func _on_house_upgraded(level: int) -> void:
	if not is_instance_valid(bed):
		return
	var vis := bed.get_node_or_null("BedVisual") as Sprite2D
	if vis == null:
		return
	if level >= 3:
		vis.texture = load("res://assets/sprites/mine_and_kitchen.png")
		vis.region_enabled = true
		vis.region_rect = Rect2(48, 0, 48, 48)
	elif level == 2:
		vis.texture = load("res://assets/sprites/mine_and_kitchen.png")
		vis.region_enabled = true
		vis.region_rect = Rect2(0, 0, 48, 48)
	else:
		vis.texture = load("res://assets/sprites/landmark_house.png")
		vis.region_enabled = false

func _process(delta: float) -> void:
	if not TimeManager.is_paused and ground_layer != null and not is_in_mine():
		if not is_instance_valid(AudioManager) or AudioManager.screen_juice_enabled:
			_pond_shimmer_accum += minf(delta, 0.05)
			if _pond_shimmer_accum >= 0.65:
				_pond_shimmer_accum -= 0.65
				_pond_shimmer_frame = (_pond_shimmer_frame + 1) % 3
				for cell in POND_WATER_CELLS:
					var frame_col: int = (absi(cell.x + cell.y) + _pond_shimmer_frame) % 3
					ground_layer.set_cell(cell, 0, Vector2i(frame_col, 2))
	if player and farm_tiles:
		var gpos: Vector2i = player.get_target_grid_pos()
		farm_tiles.set_target_grid_pos(gpos)
		var cur_rev: int = int(farm_tiles.get("_tile_revision"))
		var cur_slot: int = InventoryManager.active_slot
		var pos_changed: bool = player.global_position.distance_squared_to(_last_ctx_pos) > 4.0
		if gpos != _last_hud_gpos or cur_slot != _last_hud_slot or cur_rev != _last_tile_rev:
			_last_hud_gpos = gpos
			_last_hud_slot = cur_slot
			_last_tile_rev = cur_rev
			if hud and hud.has_method("update_farm_hud") and farm_tiles.has_method("get_tile_status_text"):
				hud.update_farm_hud(farm_tiles.get_tile_status_text(gpos), farm_tiles.count_ready_crops())
			if touch_controls and touch_controls.has_method("set_action_label"):
				touch_controls.set_action_label(_get_context_action_label())
				_last_ctx_pos = player.global_position
		elif pos_changed and touch_controls and touch_controls.has_method("set_action_label"):
			_last_ctx_pos = player.global_position
			touch_controls.set_action_label(_get_context_action_label())

func _get_context_action_label() -> String:
	return InteractionHandler.get_context_action_label(self)

func _get_save_extra() -> Dictionary:
	var extra: Dictionary = {
		"farm_name": SaveManager.active_farm_name,
		"animals": animal_manager.animals if animal_manager else [],
		"trough_hay": animal_manager.trough_hay if animal_manager else 0,
		"decorations": farm_tiles.decorations.duplicate(true) if farm_tiles else {},
		"machines": farm_tiles.machines.duplicate(true) if farm_tiles else {},
		"mine_floor": current_mine_floor,
		"max_mine_floor": max_mine_floor,
		"mine_deepest_floor": max_mine_floor,
		"weekly_quests": SaveManager.clone_weekly_quests(FriendshipManager.weekly_quests)
	}
	if player:
		var pos_val: Vector2 = get_mine_return_pos() if is_in_mine() else (player.global_position if player.is_inside_tree() else player.position)
		extra["player_pos"] = {
			"x": float(pos_val.x),
			"y": float(pos_val.y)
		}
	return extra

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if hud and hud.has_method("handle_back_request"):
			hud.handle_back_request()
		return
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		AudioManager.on_app_paused()
		if farm_tiles and shipping_bin:
			SaveManager.save_game(farm_tiles.tiles, shipping_bin.queued_items, _get_save_extra())
		TimeManager.is_paused = true
		if touch_controls and touch_controls.has_method("cancel_active_inputs"):
			touch_controls.cancel_active_inputs()
		if what == NOTIFICATION_APPLICATION_PAUSED:
			EventBus.toast_requested.emit("Auto-save tersimpan")
		elif what == NOTIFICATION_WM_CLOSE_REQUEST:
			if is_inside_tree() and get_tree() and get_tree().current_scene == self:
				get_tree().quit()
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN or what == NOTIFICATION_APPLICATION_RESUMED:
		AudioManager.on_app_resumed()
		if hud and hud.has_method("_sync_pause_state"):
			hud._sync_pause_state()
		else:
			TimeManager.is_paused = false

func _on_action_pressed() -> void:
	InteractionHandler.handle_action_pressed(self)

func _setup_weather_particles() -> void:
	_weather_particles = load("res://scenes/main/WeatherParticles.gd").new()
	if player:
		player.add_child(_weather_particles)
	else:
		add_child(_weather_particles)

func _setup_fade_overlay() -> void:
	_fade_layer = CanvasLayer.new()
	_fade_layer.name = "FadeOverlayLayer"
	_fade_layer.layer = 120
	add_child(_fade_layer)
	_fade_rect = ColorRect.new()
	_fade_rect.name = "FadeRect"
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_rect.color = Color(0.05, 0.04, 0.07, 0.0)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_layer.add_child(_fade_rect)

func apply_seasonal_palette(season: String = TimeManager.get_season()) -> void:
	WorldTilemapBuilder.apply_seasonal_palette(ground_layer, path_layer, season)

func _is_headless_env() -> bool:
	return DisplayServer.get_name() == "headless"

func play_fade_transition(mid_callback: Callable = Callable(), duration: float = 0.19) -> void:
	if _fade_rect == null or not is_inside_tree() or _is_headless_env():
		if mid_callback.is_valid():
			mid_callback.call()
		if _fade_rect != null:
			_fade_rect.color.a = 0.0
			_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	_fade_tween = create_tween()
	_fade_tween.tween_property(_fade_rect, "color:a", 1.0, duration)
	if mid_callback.is_valid():
		_fade_tween.tween_callback(mid_callback)
	_fade_tween.tween_property(_fade_rect, "color:a", 0.0, duration)
	_fade_tween.tween_callback(func():
		if is_instance_valid(_fade_rect):
			_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	)

func _play_morning_fade_in(duration: float = 0.22, start_alpha: float = 0.85) -> void:
	if _fade_rect == null or not is_inside_tree() or _is_headless_env():
		if _fade_rect != null:
			_fade_rect.color.a = 0.0
			_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	_fade_rect.color.a = clampf(start_alpha, 0.0, 1.0)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_tween = create_tween()
	_fade_tween.tween_property(_fade_rect, "color:a", 0.0, duration)

func _update_weather_particles(weather: String) -> void:
	if _weather_particles:
		_weather_particles.apply_weather(weather)

func _on_stamina_changed(cur: int, _max_val: int) -> void:
	if cur > 0 and cur <= 20 and not _low_stamina_warned:
		_low_stamina_warned = true
		AudioManager.play_tone(300.0, 0.12)
		EventBus.toast_requested.emit("Stamina menipis! Segera makan atau tidur.")
	elif cur > 20:
		_low_stamina_warned = false

func _on_minute_changed(_year: int, _season: String, _day: int, minute_of_day: int) -> void:
	_update_day_night_lighting(minute_of_day)
	if minute_of_day >= 1440 and not _midnight_warned:
		_midnight_warned = true
		AudioManager.play_tone(330.0, 0.12)
		EventBus.toast_requested.emit("Sudah larut malam (12:00 AM)! Segera tidur.")

func _update_day_night_lighting(minute_of_day: int) -> void:
	var target_col := Color(1.0, 1.0, 1.0, 1.0)
	var light_energy: float = 0.0
	if minute_of_day < 450:
		var t: float = clampf(float(minute_of_day - 360) / 90.0, 0.0, 1.0)
		target_col = Color(0.88, 0.90, 0.98, 1.0).lerp(Color(1.0, 1.0, 1.0, 1.0), t)
	elif minute_of_day >= 960 and minute_of_day < 1140:
		var t: float = clampf(float(minute_of_day - 960) / 180.0, 0.0, 1.0)
		target_col = Color(1.0, 1.0, 1.0, 1.0).lerp(Color(1.0, 0.80, 0.62, 1.0), t)
		light_energy = t * 0.45
	elif minute_of_day >= 1140:
		var t: float = clampf(float(minute_of_day - 1140) / 120.0, 0.0, 1.0)
		target_col = Color(1.0, 0.80, 0.62, 1.0).lerp(Color(0.42, 0.48, 0.72, 1.0), t)
		light_energy = 0.45 + t * 0.45
	if day_night_modulate != null:
		day_night_modulate.color = target_col
	if house_light != null:
		house_light.modulate.a = light_energy
	if mine_light != null:
		mine_light.modulate.a = light_energy
	if _weather_particles != null and TimeManager.weather_today == "sunny":
		if minute_of_day >= 1140:
			_weather_particles.apply_weather("fireflies")
		else:
			_weather_particles.apply_weather("sunny")

func _on_day_started(_year: int, season: String, _day: int, weather: String) -> void:
	_midnight_warned = false
	_low_stamina_warned = false
	apply_seasonal_palette(season)
	_play_morning_fade_in()
	_update_weather_particles(weather)
	if InventoryManager.get_meta("wisp_helper", false) and farm_tiles:
		var watered_by_wisp: int = 0
		for k in farm_tiles.tiles.keys():
			if watered_by_wisp >= 6:
				break
			var t: Dictionary = farm_tiles.tiles[k]
			if typeof(t) == TYPE_DICTIONARY and t.get("crop_id", "") != "" and not t.get("watered", false):
				t["watered"] = true
				watered_by_wisp += 1
		if watered_by_wisp > 0:
			farm_tiles.mark_dirty()
			EventBus.toast_requested.emit("Roh Wisp menyiram %d tanaman!" % watered_by_wisp)
	var fest: String = TimeManager.get_today_festival()
	_update_festival_decor()
	update_notice_board_badge()
	if fest != "":
		InventoryManager.add_gold(100)
		AudioManager.play_sfx_named("festival_fanfare")
		EventBus.toast_requested.emit("★ %s dimulai hari ini!" % fest)
		EventBus.dialog_requested.emit("Festival", [
			"Selamat datang di %s!" % fest,
			"Warga desa memberimu hadiah festival +100G! Kunjungi Stan Festival untuk Pameran Panen!"
		])
	SaveManager.save_game(farm_tiles.tiles, shipping_bin.queued_items, _get_save_extra())

func _update_festival_decor() -> void:
	if festival_decor != null:
		festival_decor.visible = TimeManager.is_end_of_season_festival() or TimeManager.get_today_festival() != ""

func has_pending_notice_board_tasks() -> bool:
	for o in InventoryManager.daily_orders:
		if not bool(o.get("completed", false)):
			return true
	for npc_id in ["npc_aria", "npc_bima"]:
		var wq: Dictionary = FriendshipManager.get_weekly_quest(npc_id)
		if not bool(wq.get("completed", false)):
			return true
	return false

func _on_notice_badge_gold_changed(_new_gold: int, _delta: int) -> void:
	update_notice_board_badge()

func update_notice_board_badge() -> void:
	if notice_board == null or not is_instance_valid(notice_board):
		return
	var badge: Sprite2D = notice_board.get_node_or_null("NoticeBadge") as Sprite2D
	if badge != null:
		badge.visible = has_pending_notice_board_tasks()

func trigger_camera_shake(intensity: float = 2.5, duration: float = 0.12) -> void:
	if player != null and player.has_method("trigger_camera_shake"):
		player.trigger_camera_shake(intensity, duration)

func _spawn_npc_bima() -> void:
	var npc_scene := load("res://scenes/npc/NPCBase.tscn") as PackedScene
	if npc_scene:
		npc_bima = npc_scene.instantiate() as CharacterBody2D
		npc_bima.name = "NPCBima"
		npc_bima.npc_id = "npc_bima"
		npc_bima.position = Vector2(288, 96)
		if ysort_root != null:
			ysort_root.add_child(npc_bima)
		else:
			add_child(npc_bima)
