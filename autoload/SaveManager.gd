extends Node

const SAVE_DIR: String = "user://saves/"
const SAVE_PATH: String = "user://saves/slot_1.json"
const TMP_PATH: String = "user://saves/slot_1.tmp"

func save_game(farm_tiles: Dictionary = {}, shipping_bin: Array = []) -> bool:
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)
	var data: Dictionary = {
		"schema_version": 1,
		"meta": {
			"last_saved_unix": Time.get_unix_time_from_system()
		},
		"clock": {
			"year": TimeManager.year,
			"season": TimeManager.get_season(),
			"day": TimeManager.day,
			"minute_of_day": TimeManager.minute_of_day,
			"weather_today": TimeManager.weather_today,
			"weather_tomorrow": TimeManager.weather_tomorrow
		},
		"player": {
			"gold": InventoryManager.gold,
			"stamina": InventoryManager.stamina,
			"max_stamina": InventoryManager.max_stamina,
			"inventory": InventoryManager.slots
		},
		"farm_tiles": farm_tiles,
		"shipping_bin": shipping_bin
	}

	var file := FileAccess.open(TMP_PATH, FileAccess.WRITE)
	if file == null:
		push_error("SaveManager: Failed to open tmp file")
		return false
	file.store_string(JSON.stringify(data, "\t"))
	file.flush()
	file.close()

	var err := DirAccess.rename_absolute(TMP_PATH, SAVE_PATH)
	if err != OK:
		push_error("SaveManager: Atomic rename failed: %d" % err)
		return false
	return true

func load_game() -> Dictionary:
	if not FileAccess.file_exists(SAVE_PATH):
		return {}
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}

	var clock: Dictionary = parsed.get("clock", {})
	TimeManager.year = clock.get("year", 1)
	TimeManager.day = clock.get("day", 1)
	TimeManager.minute_of_day = clock.get("minute_of_day", TimeManager.START_MINUTE)
	TimeManager.weather_today = clock.get("weather_today", "sunny")
	TimeManager.weather_tomorrow = clock.get("weather_tomorrow", "sunny")
	var s_idx: int = TimeManager.SEASONS.find(clock.get("season", "spring"))
	TimeManager.season_index = s_idx if s_idx >= 0 else 0

	var p: Dictionary = parsed.get("player", {})
	InventoryManager.gold = p.get("gold", 500)
	InventoryManager.stamina = p.get("stamina", 270)
	InventoryManager.max_stamina = p.get("max_stamina", 270)
	var loaded_inv: Array = p.get("inventory", [])
	for i in range(mini(loaded_inv.size(), InventoryManager.MAX_SLOTS)):
		InventoryManager.slots[i] = loaded_inv[i]

	EventBus.inventory_updated.emit()
	EventBus.gold_changed.emit(InventoryManager.gold, 0)
	EventBus.stamina_changed.emit(InventoryManager.stamina, InventoryManager.max_stamina)
	return parsed
