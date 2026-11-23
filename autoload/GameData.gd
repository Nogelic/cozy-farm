extends Node

var items: Dictionary = {}
var crops: Dictionary = {}

func _ready() -> void:
	_load_json_dict("res://data/items.json", items)
	_load_json_dict("res://data/crops.json", crops)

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
