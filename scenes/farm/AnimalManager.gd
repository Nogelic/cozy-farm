extends Node

# [{ id: String, type: "chicken"|"cow", name: String, fed_today: bool, petted_today: bool, friendship: int }]
var animals: Array[Dictionary] = []

func _ready() -> void:
	EventBus.day_started.connect(_on_day_started)

func add_animal(animal_type: String, animal_name: String) -> void:
	animals.append({
		"id": "%s_%d" % [animal_type, animals.size() + 1],
		"type": animal_type,
		"name": animal_name,
		"fed_today": false,
		"petted_today": false,
		"friendship": 0
	})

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
	for a in animals:
		if a["fed_today"]:
			var prod_id: String = "prod_egg" if a["type"] == "chicken" else "prod_milk"
			InventoryManager.add_item(prod_id, 1)
		a["fed_today"] = false
		a["petted_today"] = false
