extends Node

var items: Dictionary = {}
var crops: Dictionary = {}
var npcs: Dictionary = {}
var recipes: Array = []

func _ready() -> void:
	_load_json_dict("res://data/items.json", items)
	_load_json_dict("res://data/crops.json", crops)
	_load_json_dict("res://data/npcs.json", npcs)
	_load_json_array("res://data/recipes.json", recipes)

func _load_json_array(path: String, target: Array) -> void:
	if not FileAccess.file_exists(path):
		push_warning("GameData: File not found: " + path)
		return
	var file := FileAccess.open(path, FileAccess.READ)
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) == TYPE_ARRAY:
		for entry in parsed:
			if typeof(entry) == TYPE_DICTIONARY:
				target.append(entry)
	else:
		push_error("GameData: Invalid JSON array in " + path)

func _load_json_dict(path: String, target: Dictionary) -> void:
	if not FileAccess.file_exists(path):
		push_warning("GameData: File not found: " + path)
		return
	var file := FileAccess.open(path, FileAccess.READ)
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) == TYPE_ARRAY:
		for entry in parsed:
			if typeof(entry) == TYPE_DICTIONARY and entry.has("id"):
				target[entry["id"]] = entry
	else:
		push_error("GameData: Invalid JSON array in " + path)

func get_item(item_id: String) -> Dictionary:
	return items.get(item_id, {})

func get_crop(crop_id: String) -> Dictionary:
	return crops.get(crop_id, {})

func get_npc(npc_id: String) -> Dictionary:
	return npcs.get(npc_id, {})
