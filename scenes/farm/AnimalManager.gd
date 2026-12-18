extends Node

const AnimalEntityScript = preload("res://scenes/animals/AnimalEntity.gd")
const MAX_CHICKENS: int = 4
const MAX_COWS: int = 2
const MAX_TROUGH_HAY: int = 12
const POINTS_PER_HEART: int = 100
const PASTURE_BOUNDS: Rect2 = Rect2(-152, -72, 80, 44)

# [{ id: String, type: "chicken"|"cow", name: String, fed_today: bool, petted_today: bool, friendship: int }]
var animals: Array[Dictionary] = []
var trough_hay: int = 0
var pasture_open: bool = true
var golden_chance_override: float = -1.0
var _entities: Array[Node2D] = []

func _ready() -> void:
	EventBus.day_started.connect(_on_day_started)
	call_deferred("sync_entities")

func reset_state() -> void:
	animals.clear()
	trough_hay = 0
	pasture_open = true
	golden_chance_override = -1.0
	sync_entities()

func get_max_animals() -> int:
	return 8 if InventoryManager.get_meta("coop_lv2", false) else 6

func get_max_chickens() -> int:
	return 6 if InventoryManager.get_meta("coop_lv2", false) else MAX_CHICKENS

func get_max_cows() -> int:
	return 4 if InventoryManager.get_meta("coop_lv2", false) else MAX_COWS

func get_animal_count_by_type(animal_type: String) -> int:
	var c: int = 0
	for a in animals:
		if str(a.get("type", "")) == animal_type:
			c += 1
	return c

func can_buy_animal(animal_type: String) -> bool:
	if not can_add_animal():
		return false
	if animal_type == "chicken":
		return get_animal_count_by_type("chicken") < get_max_chickens()
	if animal_type == "cow":
		return get_animal_count_by_type("cow") < get_max_cows()
	return true

func can_add_animal() -> bool:
	return animals.size() < get_max_animals()

func add_animal(animal_type: String, animal_name: String) -> bool:
	if not can_buy_animal(animal_type):
		var cap_msg: String = "Maks %d Ayam!" % get_max_chickens() if animal_type == "chicken" else ("Maks %d Sapi!" % get_max_cows() if animal_type == "cow" else "Kandang penuh! Maks %d ternak." % get_max_animals())
		EventBus.toast_requested.emit(cap_msg)
		return false
	animals.append({
		"id": "%s_%d" % [animal_type, animals.size() + 1],
		"type": animal_type,
		"name": animal_name,
		"fed_today": false,
		"petted_today": false,
		"friendship": 0
	})
	sync_entities()
	return true

func get_animal_hearts(index: int) -> int:
	if index < 0 or index >= animals.size():
		return 0
	return clampi(int(animals[index].get("friendship", 0)) / POINTS_PER_HEART, 0, 5)

func add_hay_to_trough(amount: int = 1) -> bool:
	if amount <= 0 or trough_hay >= MAX_TROUGH_HAY:
		return false
	trough_hay = mini(MAX_TROUGH_HAY, trough_hay + amount)
	_update_trough_visual()
	return true

func pet_animal(index: int) -> bool:
	if index < 0 or index >= animals.size():
		return false
	if not animals[index]["petted_today"]:
		animals[index]["petted_today"] = true
		animals[index]["friendship"] = mini(1000, int(animals[index].get("friendship", 0)) + 50)
		if index < _entities.size() and is_instance_valid(_entities[index]) and _entities[index].has_method("show_heart_popup"):
			_entities[index].show_heart_popup()
		update_mood_bubbles()
		return true
	return false

func feed_animal(index: int) -> void:
	if index >= 0 and index < animals.size():
		animals[index]["fed_today"] = true
		update_mood_bubbles()

func sync_entities() -> void:
	if not is_inside_tree():
		return
	var parent_node: Node = get_parent()
	if parent_node == null:
		return
	for e in _entities:
		if is_instance_valid(e):
			e.queue_free()
	_entities.clear()
	var spawn_parent: Node = parent_node.get_node_or_null("YSortRoot")
	if spawn_parent == null:
		spawn_parent = parent_node
	for i in range(animals.size()):
		var a_type: String = str(animals[i].get("type", "chicken"))
		if not (a_type in ["chicken", "cow", "spirit_fox", "slime"]):
			continue
		var ent := AnimalEntityScript.new()
		ent.name = "AnimalEntity_%d" % i
		spawn_parent.add_child(ent)
		ent.setup(i, a_type, PASTURE_BOUNDS)
		_entities.append(ent)
	update_mood_bubbles()

func update_mood_bubbles() -> void:
	for i in range(mini(animals.size(), _entities.size())):
		var ent: Node2D = _entities[i]
		if not is_instance_valid(ent) or not ent.has_method("set_mood"):
			continue
		var a: Dictionary = animals[i]
		var mood: String = ""
		if bool(a.get("produce_ready", false)):
			mood = "produce"
		elif not bool(a.get("fed_today", false)):
			mood = "hungry"
		elif not bool(a.get("petted_today", false)):
			mood = "pet"
		ent.set_mood(mood)
	_update_trough_visual()

func _update_trough_visual() -> void:
	if not is_inside_tree():
		return
	var parent_node: Node = get_parent()
	if parent_node == null:
		return
	var coop: Node2D = parent_node.get_node_or_null("YSortRoot/CoopSpot") as Node2D
	if coop == null:
		coop = parent_node.get_node_or_null("CoopSpot") as Node2D
	if coop == null:
		return
	var trough: Sprite2D = coop.get_node_or_null("FeedingTrough") as Sprite2D
	if trough != null:
		trough.region_rect = Rect2(96 if trough_hay > 0 else 80, 16, 16, 16)

func find_tapped_animal_index(world_pos: Vector2, max_dist: float = 16.0) -> int:
	var best_idx: int = -1
	var best_d: float = max_dist
	for e in _entities:
		if is_instance_valid(e):
			var d: float = world_pos.distance_to(e.global_position)
			if d <= best_d:
				best_d = d
				best_idx = int(e.get("animal_index"))
	return best_idx

func get_animal_world_pos(idx: int) -> Vector2:
	for e in _entities:
		if is_instance_valid(e) and int(e.get("animal_index")) == idx:
			return e.global_position
	return Vector2.ZERO

func _on_day_started(_year: int, _season: String, _day: int, weather: String) -> void:
	var fox_mana_bonus: int = 0
	var slime_stamina_bonus: int = 0
	var is_rainy: bool = weather in ["rain", "storm", "snow"]
	for a in animals:
		var was_fed: bool = bool(a.get("fed_today", false))
		if not was_fed:
			if not is_rainy and pasture_open:
				was_fed = true
			elif is_rainy and trough_hay > 0:
				trough_hay -= 1
				was_fed = true
		if was_fed:
			var a_type: String = str(a.get("type", "chicken"))
			var fr: int = int(a.get("friendship", 0))
			var hearts: int = clampi(fr / POINTS_PER_HEART, 0, 5)
			var golden_p: float = golden_chance_override if golden_chance_override >= 0.0 else 0.35
			var is_golden: bool = hearts >= 3 and randf() < golden_p
			var prod_id: String = "prod_egg"
			match a_type:
				"chicken":
					prod_id = "prod_golden_egg" if is_golden else "prod_egg"
				"cow":
					prod_id = "prod_golden_milk" if is_golden else "prod_milk"
				"spirit_fox":
					prod_id = "prod_mana_dew"
					if fr >= 200:
						fox_mana_bonus += 15
				"slime":
					prod_id = "prod_slime_jelly"
					if fr >= 200:
						slime_stamina_bonus += 10
			var quality: int = 2 if fr >= 500 else (1 if fr >= 200 else 0)
			if InventoryManager.add_item(prod_id, 1, quality):
				if InventoryManager.has_method("record_almanac"):
					InventoryManager.record_almanac(prod_id, 1)
			else:
				EventBus.item_shipped.emit(prod_id, 1, quality)
				EventBus.toast_requested.emit("Tas penuh! Hasil ternak dikirim ke kotak jual.")
		a["fed_today"] = false
		a["petted_today"] = false
	update_mood_bubbles()
	if fox_mana_bonus > 0:
		InventoryManager.restore_mana(fox_mana_bonus)
		EventBus.toast_requested.emit("Spirit Fox memberi +%d Mana pagi!" % fox_mana_bonus)
	if slime_stamina_bonus > 0:
		InventoryManager.restore_stamina(slime_stamina_bonus)
		EventBus.toast_requested.emit("Slime memberi +%d Stamina pagi!" % slime_stamina_bonus)
