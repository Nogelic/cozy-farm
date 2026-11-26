extends Node

# [{ id: String, type: "chicken"|"cow", name: String, fed_today: bool, petted_today: bool, friendship: int }]
var animals: Array[Dictionary] = []

func _ready() -> void:
	EventBus.day_started.connect(_on_day_started)

func get_max_animals() -> int:
	return 8 if InventoryManager.get_meta("coop_lv2", false) else 4

func can_add_animal() -> bool:
	return animals.size() < get_max_animals()

func add_animal(animal_type: String, animal_name: String) -> bool:
	if not can_add_animal():
		EventBus.toast_requested.emit("Kandang penuh! Maks %d ternak." % get_max_animals())
		return false
	animals.append({
		"id": "%s_%d" % [animal_type, animals.size() + 1],
		"type": animal_type,
		"name": animal_name,
		"fed_today": false,
		"petted_today": false,
		"friendship": 0
	})
	return true

func pet_animal(index: int) -> void:
	if index < 0 or index >= animals.size():
		return
	if not animals[index]["petted_today"]:
		animals[index]["petted_today"] = true
		animals[index]["friendship"] = mini(1000, animals[index]["friendship"] + 15)

func feed_animal(index: int) -> void:
	if index >= 0 and index < animals.size():
		animals[index]["fed_today"] = true

func _on_day_started(_year: int, _season: String, _day: int, _weather: String) -> void:
	var fox_mana_bonus: int = 0
	var slime_stamina_bonus: int = 0
	for a in animals:
		if a["fed_today"]:
			var prod_id: String = "prod_egg"
			match a.get("type", "chicken"):
				"cow":
					prod_id = "prod_milk"
				"spirit_fox":
					prod_id = "prod_mana_dew"
					if int(a.get("friendship", 0)) >= 200:
						fox_mana_bonus += 15
				"slime":
					prod_id = "prod_slime_jelly"
					if int(a.get("friendship", 0)) >= 200:
						slime_stamina_bonus += 10
			var fr: int = a.get("friendship", 0)
			var quality: int = 2 if fr >= 500 else (1 if fr >= 200 else 0)
			if not InventoryManager.add_item(prod_id, 1, quality):
				EventBus.item_shipped.emit(prod_id, 1, quality)
				EventBus.toast_requested.emit("Tas penuh! Hasil ternak dikirim ke kotak jual.")
		a["fed_today"] = false
		a["petted_today"] = false
	if fox_mana_bonus > 0:
		InventoryManager.restore_mana(fox_mana_bonus)
		EventBus.toast_requested.emit("Spirit Fox memberi +%d Mana pagi!" % fox_mana_bonus)
	if slime_stamina_bonus > 0:
		InventoryManager.restore_stamina(slime_stamina_bonus)
		EventBus.toast_requested.emit("Slime memberi +%d Stamina pagi!" % slime_stamina_bonus)
