extends Node

const SAVE_DIR: String = "user://saves/"
const SAVE_PATH: String = "user://saves/slot_1.json"
const TMP_PATH: String = "user://saves/slot_1.tmp"

func get_save_path(slot_index: int = 1) -> String:
	return "%sslot_%d.json" % [SAVE_DIR, clampi(slot_index, 1, 3)]

func get_tmp_path(slot_index: int = 1) -> String:
	return "%sslot_%d.tmp" % [SAVE_DIR, clampi(slot_index, 1, 3)]

func save_game(farm_tiles: Dictionary = {}, shipping_bin: Array = [], extra: Dictionary = {}, slot_index: int = 1) -> bool:
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)
	var save_path := get_save_path(slot_index)
	var tmp_path := get_tmp_path(slot_index)
	var upgrades_dict: Dictionary = {
		"watering_lv2": InventoryManager.get_meta("watering_lv2", false),
		"watering_lv3": InventoryManager.get_meta("watering_lv3", false),
		"hoe_lv2": InventoryManager.get_meta("hoe_lv2", false),
		"hoe_lv3": InventoryManager.get_meta("hoe_lv3", false),
		"bag_lv2": InventoryManager.get_meta("bag_lv2", false),
		"coop_lv2": InventoryManager.get_meta("coop_lv2", false),
		"pickaxe_lv2": InventoryManager.get_meta("pickaxe_lv2", false),
		"pickaxe_lv3": InventoryManager.get_meta("pickaxe_lv3", false),
		"rod_lv2": InventoryManager.get_meta("rod_lv2", false),
		"rod_lv3": InventoryManager.get_meta("rod_lv3", false),
		"wisp_helper": InventoryManager.get_meta("wisp_helper", false),
		"ancient_tree_xp": InventoryManager.get_meta("ancient_tree_xp", 0),
		"ancient_tree_level": InventoryManager.get_meta("ancient_tree_level", 0),
		"quest_progress": InventoryManager.get_meta("quest_progress", 0),
		"quest_done": InventoryManager.get_meta("quest_done", false),
		"catalog_claimed_25": InventoryManager.get_meta("catalog_claimed_25", false),
		"catalog_claimed_50": InventoryManager.get_meta("catalog_claimed_50", false),
		"catalog_claimed_75": InventoryManager.get_meta("catalog_claimed_75", false),
		"catalog_claimed_100": InventoryManager.get_meta("catalog_claimed_100", false)
	}
	for mk in InventoryManager.get_meta_list():
		var mks := str(mk)
		if mks.begins_with("fest_gift_") or mks.begins_with("fest_contest_"):
			upgrades_dict[mks] = InventoryManager.get_meta(mk, false)
		"schema_version": 2,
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
			"mana": InventoryManager.mana,
			"max_mana": InventoryManager.max_mana,
			"inventory": InventoryManager.slots,
			"discovered_items": InventoryManager.discovered_items,
			"upgrades": {
				"watering_lv2": InventoryManager.get_meta("watering_lv2", false),
				"watering_lv3": InventoryManager.get_meta("watering_lv3", false),
				"hoe_lv2": InventoryManager.get_meta("hoe_lv2", false),
				"hoe_lv3": InventoryManager.get_meta("hoe_lv3", false),
				"bag_lv2": InventoryManager.get_meta("bag_lv2", false),
				"coop_lv2": InventoryManager.get_meta("coop_lv2", false),
				"pickaxe_lv2": InventoryManager.get_meta("pickaxe_lv2", false),
				"pickaxe_lv3": InventoryManager.get_meta("pickaxe_lv3", false),
				"rod_lv2": InventoryManager.get_meta("rod_lv2", false),
				"rod_lv3": InventoryManager.get_meta("rod_lv3", false),
				"wisp_helper": InventoryManager.get_meta("wisp_helper", false),
				"ancient_tree_xp": InventoryManager.get_meta("ancient_tree_xp", 0),
				"ancient_tree_level": InventoryManager.get_meta("ancient_tree_level", 0),
				"quest_progress": InventoryManager.get_meta("quest_progress", 0),
				"quest_done": InventoryManager.get_meta("quest_done", false),
				"catalog_claimed_25": InventoryManager.get_meta("catalog_claimed_25", false),
				"catalog_claimed_50": InventoryManager.get_meta("catalog_claimed_50", false),
				"catalog_claimed_75": InventoryManager.get_meta("catalog_claimed_75", false),
				"catalog_claimed_100": InventoryManager.get_meta("catalog_claimed_100", false)
			}
		},
		"friendship": FriendshipManager.relations,
		"animals": extra.get("animals", []),
		"mine_floor": extra.get("mine_floor", 1),
		"max_mine_floor": extra.get("max_mine_floor", 1),
		"farm_tiles": farm_tiles,
		"shipping_bin": shipping_bin
	}

	var file := FileAccess.open(tmp_path, FileAccess.WRITE)
	if file == null:
		push_error("SaveManager: Failed to open tmp file")
		return false
	file.store_string(JSON.stringify(data, "\t"))
	file.flush()
	file.close()

	var err := DirAccess.rename_absolute(tmp_path, save_path)
	if err != OK:
		push_error("SaveManager: Atomic rename failed: %d" % err)
		return false
	return true

func load_game(slot_index: int = 1) -> Dictionary:
	var save_path := get_save_path(slot_index)
	if not FileAccess.file_exists(save_path):
		return {}
	var file := FileAccess.open(save_path, FileAccess.READ)
	if file == null:
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}

	var clock: Dictionary = parsed.get("clock", {})
	TimeManager.year = int(clock.get("year", 1))
	TimeManager.day = int(clock.get("day", 1))
	TimeManager.minute_of_day = int(clock.get("minute_of_day", TimeManager.START_MINUTE))
	TimeManager.weather_today = clock.get("weather_today", "sunny")
	TimeManager.weather_tomorrow = clock.get("weather_tomorrow", "sunny")
	var s_idx: int = TimeManager.SEASONS.find(clock.get("season", "spring"))
	TimeManager.season_index = s_idx if s_idx >= 0 else 0

	var p: Dictionary = parsed.get("player", {})
	InventoryManager.gold = int(p.get("gold", 500))
	InventoryManager.stamina = int(p.get("stamina", 270))
	InventoryManager.max_stamina = int(p.get("max_stamina", 270))
	InventoryManager.mana = int(p.get("mana", 100))
	InventoryManager.max_mana = int(p.get("max_mana", 100))
	var upg: Dictionary = p.get("upgrades", {})
	for k in upg.keys():
		InventoryManager.set_meta(k, upg[k])
	if upg.get("bag_lv2", false) and InventoryManager.slots.size() < 36:
		while InventoryManager.slots.size() < 36:
			InventoryManager.slots.append({})
	var loaded_inv: Array = p.get("inventory", [])
	for i in range(mini(loaded_inv.size(), InventoryManager.slots.size())):
		var slot_data: Variant = loaded_inv[i]
		if typeof(slot_data) == TYPE_DICTIONARY and not slot_data.is_empty():
			InventoryManager.slots[i] = {
				"item_id": str(slot_data.get("item_id", "")),
				"qty": int(slot_data.get("qty", 0)),
				"quality": int(slot_data.get("quality", 0))
			}
		else:
			InventoryManager.slots[i] = {}
	var loaded_disc: Variant = p.get("discovered_items", {})
	if typeof(loaded_disc) == TYPE_DICTIONARY:
		InventoryManager.discovered_items = loaded_disc

	var fr: Variant = parsed.get("friendship", {})
	if typeof(fr) == TYPE_DICTIONARY:
		FriendshipManager.relations = {}
		for npc_k in fr.keys():
			var rel: Variant = fr[npc_k]
			if typeof(rel) == TYPE_DICTIONARY:
				FriendshipManager.relations[npc_k] = {
					"points": int(rel.get("points", 0)),
					"talked_today": bool(rel.get("talked_today", false)),
					"gifts_this_week": int(rel.get("gifts_this_week", 0))
				}

	EventBus.inventory_updated.emit()
	EventBus.gold_changed.emit(InventoryManager.gold, 0)
	EventBus.stamina_changed.emit(InventoryManager.stamina, InventoryManager.max_stamina)
	EventBus.mana_changed.emit(InventoryManager.mana, InventoryManager.max_mana)
	return parsed

func get_slot_summary(slot_index: int) -> Dictionary:
	var path := get_save_path(slot_index)
	if not FileAccess.file_exists(path):
		return { "exists": false, "slot": slot_index }
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return { "exists": false, "slot": slot_index }
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return { "exists": false, "slot": slot_index }
	var clock: Dictionary = parsed.get("clock", {})
	var p: Dictionary = parsed.get("player", {})
	return {
		"exists": true,
		"slot": slot_index,
		"year": int(clock.get("year", 1)),
		"season": str(clock.get("season", "spring")),
		"day": int(clock.get("day", 1)),
		"gold": int(p.get("gold", 0))
	}
