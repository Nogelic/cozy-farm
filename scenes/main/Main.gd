extends Node2D

const INTERACT_RANGE: float = 28.0

@onready var player: CharacterBody2D = $Player
@onready var farm_tiles: Node2D = $FarmTileManager
@onready var bed: Node2D = $Bed
@onready var shipping_bin: Node2D = $ShippingBin
@onready var shop_counter: Node2D = $ShopCounter
@onready var npc_aria: CharacterBody2D = $NPCAria
@onready var pond_spot: Node2D = $PondSpot
@onready var coop_spot: Node2D = $CoopSpot
@onready var mine_spot: Node2D = $MineSpot
@onready var fishing_logic: Node = $FishingMinigame/Logic
@onready var animal_manager: Node = $AnimalManager
@onready var mine_generator: Node = $MineGenerator

var _weather_particles: CPUParticles2D
var npc_bima: CharacterBody2D
var current_mine_floor: int = 1
var max_mine_floor: int = 1
var _cached_mine_floor: int = -1
var _cached_floor_layout: Dictionary = {}
var _low_stamina_warned: bool = false
var _midnight_warned: bool = false
@onready var touch_controls: CanvasLayer = get_node_or_null("TouchControls")

func _ready() -> void:
	EventBus.action_button_pressed.connect(_on_action_pressed)
	EventBus.day_started.connect(_on_day_started)
	EventBus.stamina_changed.connect(_on_stamina_changed)
	EventBus.minute_changed.connect(_on_minute_changed)
	_setup_weather_particles()
	_update_weather_particles(TimeManager.weather_today)
	_spawn_npc_bima()
	if animal_manager and animal_manager.animals.is_empty():
		animal_manager.add_animal("chicken", "Chicky")
		animal_manager.add_animal("cow", "Moomoo")
	if fishing_logic:
		fishing_logic.fish_caught.connect(func(fid):
			AudioManager.play_tone(660.0, 0.12)
			EventBus.dialog_requested.emit("Memancing", ["Dapat ikan: %s!" % fid]))
		fishing_logic.fish_escaped.connect(func():
			AudioManager.play_tone(220.0, 0.15)
			EventBus.dialog_requested.emit("Memancing", ["Yah, ikannya lepas!"]))
	var saved: Dictionary = SaveManager.load_game()
	if not saved.is_empty():
		farm_tiles.set_tiles_data(saved.get("farm_tiles", {}))
		var bin_items: Array = saved.get("shipping_bin", [])
		for entry in bin_items:
			if typeof(entry) == TYPE_DICTIONARY:
				shipping_bin.queued_items.append(entry)
		var saved_animals: Array = saved.get("animals", [])
		if animal_manager and saved_animals.size() > 0:
			animal_manager.animals.clear()
			for a in saved_animals:
				if typeof(a) == TYPE_DICTIONARY:
					animal_manager.animals.append(a)
		current_mine_floor = int(saved.get("mine_floor", 1))
		max_mine_floor = maxi(current_mine_floor, int(saved.get("max_mine_floor", 1)))

func _process(_delta: float) -> void:
	if player and farm_tiles:
		farm_tiles.set_target_grid_pos(player.get_target_grid_pos())
	if touch_controls and player and touch_controls.has_method("set_action_label"):
		touch_controls.set_action_label(_get_context_action_label())

func _get_context_action_label() -> String:
	var p := player.global_position
	if bed and p.distance_to(bed.global_position) <= INTERACT_RANGE:
		return "Tidur"
	if (npc_aria and p.distance_to(npc_aria.global_position) <= INTERACT_RANGE) or (npc_bima and p.distance_to(npc_bima.global_position) <= INTERACT_RANGE):
		return "Bicara"
	if shop_counter and p.distance_to(shop_counter.global_position) <= INTERACT_RANGE:
		return "Toko"
	if pond_spot and p.distance_to(pond_spot.global_position) <= INTERACT_RANGE:
		return "Mancing"
	if coop_spot and p.distance_to(coop_spot.global_position) <= INTERACT_RANGE:
		return "Kandang"
	if mine_spot and p.distance_to(mine_spot.global_position) <= INTERACT_RANGE:
		return "Tambang"
	if shipping_bin and p.distance_to(shipping_bin.global_position) <= INTERACT_RANGE:
		return "Jual"
	return "Pakai"

func _get_save_extra() -> Dictionary:
	return {
		"animals": animal_manager.animals if animal_manager else [],
		"mine_floor": current_mine_floor,
		"max_mine_floor": max_mine_floor
	}

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		SaveManager.save_game(farm_tiles.tiles, shipping_bin.queued_items, _get_save_extra())

func _on_action_pressed() -> void:
	if TimeManager.is_paused:
		return
	if player.global_position.distance_to(bed.global_position) <= INTERACT_RANGE:
		EventBus.sleep_requested.emit()
		return

	if npc_aria and player.global_position.distance_to(npc_aria.global_position) <= INTERACT_RANGE:
		npc_aria.interact()
		return

	if npc_bima and player.global_position.distance_to(npc_bima.global_position) <= INTERACT_RANGE:
		npc_bima.interact()
		return

	if shop_counter and player.global_position.distance_to(shop_counter.global_position) <= INTERACT_RANGE:
		EventBus.shop_requested.emit("seed_shop")
		return

	if pond_spot and player.global_position.distance_to(pond_spot.global_position) <= INTERACT_RANGE:
		var rod_lv2: bool = InventoryManager.get_meta("rod_lv2", false)
		var using_rod: bool = InventoryManager.get_active_item().get("item_id", "") == "tool_rod"
		var fish_cost: int = 5 if rod_lv2 else 8
		if not InventoryManager.consume_stamina(fish_cost):
			EventBus.toast_requested.emit("Stamina habis! Makan atau tidur.")
		elif fishing_logic:
			var bonus_bar: float = (18.0 if using_rod else 0.0) + (18.0 if rod_lv2 else 0.0)
			var buff: Dictionary = InventoryManager.get_meta("active_buff", {})
			if buff.get("type", "") == "fishing":
				bonus_bar += float(buff.get("value", 16.0))
			var fish_id: String = fishing_logic.pick_fish_for_conditions(TimeManager.get_season(), TimeManager.weather_today)
			fishing_logic.start_minigame(fish_id, bonus_bar)
		return

	if coop_spot and player.global_position.distance_to(coop_spot.global_position) <= INTERACT_RANGE:
		if animal_manager and animal_manager.animals.size() > 0:
			var names: Array[String] = []
			var newly_cared: int = 0
			for i in range(animal_manager.animals.size()):
				var a: Dictionary = animal_manager.animals[i]
				var was_cared: bool = a.get("petted_today", false) and a.get("fed_today", false)
				animal_manager.pet_animal(i)
				animal_manager.feed_animal(i)
				if not was_cared:
					newly_cared += 1
				if i < 4:
					var hearts: int = int(a.get("friendship", 0)) / 200
					names.append("%s (♥%d)" % [a.get("name", "Hewan"), hearts])
			AudioManager.play_tone(520.0, 0.08, 0.18)
			var summary: String = ", ".join(names)
			if animal_manager.animals.size() > 4:
				summary += " +%d lainnya" % (animal_manager.animals.size() - 4)
			var msg: String = "Semua %d hewan sudah diberi makan & disayang! Besok pagi ada hasil ternak." % animal_manager.animals.size() if newly_cared > 0 else "Semua %d hewan sudah dirawat hari ini." % animal_manager.animals.size()
			EventBus.dialog_requested.emit("Kandang", [
				msg,
				summary
			])
		return

	if mine_spot and player.global_position.distance_to(mine_spot.global_position) <= INTERACT_RANGE:
		var pick_lv2: bool = InventoryManager.get_meta("pickaxe_lv2", false)
		var using_pickaxe: bool = InventoryManager.get_active_item().get("item_id", "") == "tool_pickaxe"
		var mine_cost: int = 2 if pick_lv2 else 4
		if not InventoryManager.consume_stamina(mine_cost):
			EventBus.toast_requested.emit("Stamina habis! Makan atau tidur.")
		elif mine_generator:
			if _cached_mine_floor != current_mine_floor or _cached_floor_layout.is_empty():
				_cached_mine_floor = current_mine_floor
				_cached_floor_layout = mine_generator.generate_floor(current_mine_floor)
			var mine_res: Dictionary = mine_generator.mine_from_layout(_cached_floor_layout, current_mine_floor)
			var got_item: String = mine_res["item_id"]
			var qty: int = 2 if (using_pickaxe or pick_lv2) else 1
			if not InventoryManager.add_item(got_item, qty):
				EventBus.toast_requested.emit("Tas penuh! Hasil tambang tidak muat.")
				return
			AudioManager.play_sfx_named("till")
			var item_def := GameData.get_item(got_item)
			var msg := "Lantai %d (%d batu tersisa): dapat %s x%d!" % [current_mine_floor, _cached_floor_layout.size(), item_def.get("name", got_item), qty]
			if mine_res["found_ladder"]:
				current_mine_floor += 1
				max_mine_floor = maxi(max_mine_floor, current_mine_floor)
				_cached_floor_layout.clear()
				msg += " Menemukan tangga ke lantai %d!" % current_mine_floor
			EventBus.dialog_requested.emit("Tambang", [msg])
		elif max_mine_floor >= 5 and hud != null and hud.has_method("show_mine_elevator"):
			hud.show_mine_elevator(max_mine_floor, current_mine_floor, func(target_floor: int):
				current_mine_floor = target_floor
				_cached_floor_layout.clear()
				EventBus.toast_requested.emit("Elevator ke Lantai %d" % current_mine_floor)
			)
		return

	var active_item: Dictionary = InventoryManager.get_active_item()
	var item_id: String = active_item.get("item_id", "")

	if player.global_position.distance_to(shipping_bin.global_position) <= INTERACT_RANGE:
		if item_id != "" and not item_id.begins_with("tool_"):
			var quality: int = active_item.get("quality", 0)
			if InventoryManager.remove_item_at(InventoryManager.active_slot, 1):
				EventBus.item_shipped.emit(item_id, 1, quality)
				AudioManager.play_tone(580.0, 0.08, 0.16)
				var item_name: String = GameData.get_item(item_id).get("name", item_id)
				EventBus.toast_requested.emit("Dijual ke kotak: %s" % item_name)
		return

	var grid_pos: Vector2i = player.get_target_grid_pos()
	EventBus.tile_interacted.emit(grid_pos, item_id)
	farm_tiles.queue_redraw()

func _setup_weather_particles() -> void:
	_weather_particles = CPUParticles2D.new()
	_weather_particles.name = "WeatherParticles"
	_weather_particles.amount = 60
	_weather_particles.lifetime = 1.2
	_weather_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_weather_particles.emission_rect_extents = Vector2(240, 20)
	_weather_particles.position = Vector2(0, -140)
	_weather_particles.emitting = false
	if player:
		player.add_child(_weather_particles)
	else:
		add_child(_weather_particles)

func _update_weather_particles(weather: String) -> void:
	if not _weather_particles:
		return
	match weather:
		"rain", "storm":
			_weather_particles.direction = Vector2(-0.2, 1.0)
			_weather_particles.spread = 5.0
			_weather_particles.initial_velocity_min = 180.0
			_weather_particles.initial_velocity_max = 260.0
			_weather_particles.scale_amount_min = 1.5
			_weather_particles.scale_amount_max = 2.0
			_weather_particles.color = Color(0.6, 0.8, 1.0, 0.7)
			_weather_particles.emitting = true
		"snow":
			_weather_particles.direction = Vector2(0.1, 1.0)
			_weather_particles.spread = 25.0
			_weather_particles.initial_velocity_min = 40.0
			_weather_particles.initial_velocity_max = 75.0
			_weather_particles.scale_amount_min = 2.0
			_weather_particles.scale_amount_max = 3.5
			_weather_particles.color = Color(0.95, 0.98, 1.0, 0.85)
			_weather_particles.emitting = true
		"windy":
			_weather_particles.direction = Vector2(1.0, 0.25)
			_weather_particles.spread = 15.0
			_weather_particles.initial_velocity_min = 90.0
			_weather_particles.initial_velocity_max = 150.0
			_weather_particles.scale_amount_min = 2.0
			_weather_particles.scale_amount_max = 3.0
			_weather_particles.color = Color(0.9, 0.6, 0.3, 0.8)
			_weather_particles.emitting = true
		_:
			_weather_particles.emitting = false

func _on_stamina_changed(cur: int, _max_val: int) -> void:
	if cur > 0 and cur <= 20 and not _low_stamina_warned:
		_low_stamina_warned = true
		AudioManager.play_tone(300.0, 0.12)
		EventBus.toast_requested.emit("Stamina menipis! Segera makan atau tidur.")
	elif cur > 20:
		_low_stamina_warned = false

func _on_minute_changed(_year: int, _season: String, _day: int, minute_of_day: int) -> void:
	if minute_of_day >= 1440 and not _midnight_warned:
		_midnight_warned = true
		AudioManager.play_tone(330.0, 0.12)
		EventBus.toast_requested.emit("Sudah larut malam (12:00 AM)! Segera tidur.")

func _on_day_started(_year: int, _season: String, _day: int, weather: String) -> void:
	_midnight_warned = false
	_low_stamina_warned = false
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
			farm_tiles.queue_redraw()
			EventBus.toast_requested.emit("Roh Wisp menyiram %d tanaman!" % watered_by_wisp)
	var fest: String = TimeManager.get_today_festival()
	if fest != "":
		InventoryManager.add_gold(100)
		AudioManager.play_sfx_named("quest_complete")
		EventBus.dialog_requested.emit("Festival", [
			"Selamat datang di %s!" % fest,
			"Warga desa memberimu hadiah festival +100g!"
		])
	SaveManager.save_game(farm_tiles.tiles, shipping_bin.queued_items, _get_save_extra())

func _spawn_npc_bima() -> void:
	var npc_scene := load("res://scenes/npc/NPCBase.tscn") as PackedScene
	if npc_scene:
		npc_bima = npc_scene.instantiate() as CharacterBody2D
		npc_bima.name = "NPCBima"
		npc_bima.npc_id = "npc_bima"
		npc_bima.position = Vector2(288, 96)
		npc_bima.modulate = Color(1.0, 0.72, 0.55, 1.0)
		add_child(npc_bima)
