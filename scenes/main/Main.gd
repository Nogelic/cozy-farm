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

func _ready() -> void:
	EventBus.action_button_pressed.connect(_on_action_pressed)
	EventBus.day_started.connect(_on_day_started)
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

func _process(_delta: float) -> void:
	if player and farm_tiles:
		farm_tiles.set_target_grid_pos(player.get_target_grid_pos())

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		SaveManager.save_game(farm_tiles.tiles, shipping_bin.queued_items)

func _on_action_pressed() -> void:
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
		if InventoryManager.consume_stamina(8) and fishing_logic:
			fishing_logic.start_minigame("fish_carp")
		return

	if coop_spot and player.global_position.distance_to(coop_spot.global_position) <= INTERACT_RANGE:
		if animal_manager and animal_manager.animals.size() > 0:
			for i in range(animal_manager.animals.size()):
				animal_manager.pet_animal(i)
				animal_manager.feed_animal(i)
			AudioManager.play_tone(520.0, 0.08, 0.18)
			EventBus.dialog_requested.emit("Kandang", ["Chicky & Moomoo sudah diberi makan & disayang! Besok pagi ada telur & susu."])
		return

	if mine_spot and player.global_position.distance_to(mine_spot.global_position) <= INTERACT_RANGE:
		if InventoryManager.consume_stamina(4) and mine_generator:
			var floor_data: Dictionary = mine_generator.generate_floor(1)
			var got_item: String = "ore_copper" if randf() < 0.35 else "res_stone"
			InventoryManager.add_item(got_item, 1)
			EventBus.dialog_requested.emit("Tambang", ["Menambang (%d batu di lantai 1): dapat %s!" % [floor_data.size(), got_item]])
		return

	var active_item: Dictionary = InventoryManager.get_active_item()
	var item_id: String = active_item.get("item_id", "")

	if player.global_position.distance_to(shipping_bin.global_position) <= INTERACT_RANGE:
		if item_id != "" and not item_id.begins_with("tool_"):
			if InventoryManager.remove_item_at(InventoryManager.active_slot, 1):
				EventBus.item_shipped.emit(item_id, 1, 0)
		return

	var grid_pos: Vector2i = player.get_target_grid_pos()
	EventBus.tile_interacted.emit(grid_pos, item_id)
	AudioManager.play_tone(320.0, 0.05, 0.12)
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

func _on_day_started(_year: int, _season: String, _day: int, weather: String) -> void:
	_update_weather_particles(weather)
	SaveManager.save_game(farm_tiles.tiles, shipping_bin.queued_items)
	var festival: String = TimeManager.get_today_festival()
	if festival != "":
		AudioManager.play_tone(523.25, 0.15, 0.25)
		InventoryManager.add_gold(50)
		EventBus.dialog_requested.emit("Festival Hari Ini!", ["Selamat %s! Kamu mendapat bonus +50g dari warga desa." % festival])

func _spawn_npc_bima() -> void:
	var npc_scene := load("res://scenes/npc/NPCBase.tscn") as PackedScene
	if npc_scene:
		npc_bima = npc_scene.instantiate() as CharacterBody2D
		npc_bima.name = "NPCBima"
		npc_bima.npc_id = "npc_bima"
		npc_bima.position = Vector2(288, 96)
		npc_bima.modulate = Color(1.0, 0.72, 0.55, 1.0)
		add_child(npc_bima)
