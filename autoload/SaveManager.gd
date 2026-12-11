extends Node

const SAVE_DIR: String = "user://saves/"
const SAVE_PATH: String = "user://saves/slot_1.json"
const TMP_PATH: String = "user://saves/slot_1.tmp"

var active_slot: int = 1
var _last_saved_unix_by_slot: Dictionary = {}

const STARTER_TOOLS: Array[String] = [
	"tool_hoe",
	"tool_watering_can",
	"tool_scythe",
	"tool_axe",
	"tool_pickaxe",
	"tool_rod"
]

const RESETTABLE_UPGRADE_KEYS: Array[String] = [
	"watering_lv2", "watering_lv3",
	"hoe_lv2", "hoe_lv3",
	"bag_lv2", "coop_lv2",
	"pickaxe_lv2", "pickaxe_lv3",
	"rod_lv2", "rod_lv3",
	"wisp_helper",
	"ancient_tree_xp", "ancient_tree_level",
	"quest_progress", "quest_done",
	"daily_reward_claimed_day", "daily_streak",
	"daily_action_done",
	"catalog_claimed_25", "catalog_claimed_50",
	"catalog_claimed_75", "catalog_claimed_100"
]

func get_save_path(slot_index: int = 1) -> String:
	return "%sslot_%d.json" % [SAVE_DIR, clampi(slot_index, 1, 3)]

func get_tmp_path(slot_index: int = 1) -> String:
	return "%sslot_%d.tmp" % [SAVE_DIR, clampi(slot_index, 1, 3)]

func get_bak_path(slot_index: int = 1) -> String:
	return "%sslot_%d.bak" % [SAVE_DIR, clampi(slot_index, 1, 3)]

func clone_weekly_quests(raw: Variant) -> Dictionary:
	if typeof(raw) != TYPE_DICTIONARY:
		return {}
	var src: Dictionary = raw
	var out: Dictionary = {}
	for npc_k in src.keys():
		var q_raw: Variant = src[npc_k]
		if typeof(q_raw) == TYPE_DICTIONARY:
			var q_src: Dictionary = q_raw
			var q_copy: Dictionary = q_src.duplicate(true)
			if q_copy.has("item_id"):
				q_copy["item_id"] = str(q_copy["item_id"])
			if q_copy.has("qty"):
				q_copy["qty"] = int(q_copy["qty"])
			if q_copy.has("gold"):
				q_copy["gold"] = int(q_copy["gold"])
			if q_copy.has("points"):
				q_copy["points"] = int(q_copy["points"])
			if q_copy.has("completed"):
				q_copy["completed"] = (q_copy["completed"] == true)
			out[str(npc_k)] = q_copy
	return out

func save_game(farm_tiles: Dictionary = {}, shipping_bin: Array = [], extra: Dictionary = {}, slot_index: int = -1) -> bool:
	var target_slot: int = active_slot if slot_index <= 0 else clampi(slot_index, 1, 3)
	active_slot = target_slot
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)
	var save_path: String = get_save_path(target_slot)
	var tmp_path: String = get_tmp_path(target_slot)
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
		"daily_reward_claimed_day": InventoryManager.get_meta("daily_reward_claimed_day", ""),
		"daily_streak": InventoryManager.get_meta("daily_streak", 0),
		"daily_action_done": InventoryManager.get_meta("daily_action_done", false) == true,
		"catalog_claimed_25": InventoryManager.get_meta("catalog_claimed_25", false),
		"catalog_claimed_50": InventoryManager.get_meta("catalog_claimed_50", false),
		"catalog_claimed_75": InventoryManager.get_meta("catalog_claimed_75", false),
		"catalog_claimed_100": InventoryManager.get_meta("catalog_claimed_100", false)
	}
	for mk in InventoryManager.get_meta_list():
		var mks: String = str(mk)
		if mks.begins_with("fest_gift_") or mks.begins_with("fest_contest_") or mks.begins_with("fest_talk_"):
			upgrades_dict[mks] = InventoryManager.get_meta(mk, false)

	var saved_buff: Dictionary = {}
	if InventoryManager.has_meta("active_buff"):
		var buff_meta: Variant = InventoryManager.get_meta("active_buff", {})
		if typeof(buff_meta) == TYPE_DICTIONARY:
			var buff_dict: Dictionary = buff_meta
			if not buff_dict.is_empty():
				saved_buff = buff_dict.duplicate(true)

	var wq_raw: Variant = extra.get("weekly_quests", FriendshipManager.weekly_quests)
	var saved_weekly_quests: Dictionary = clone_weekly_quests(wq_raw)

	var now_unix: int = int(Time.get_unix_time_from_system())
	var prev_unix: int = int(_last_saved_unix_by_slot.get(target_slot, 0))
	var safe_unix: int = maxi(prev_unix, now_unix)
	_last_saved_unix_by_slot[target_slot] = safe_unix

	var data: Dictionary = {
		"schema_version": 2,
		"meta": {
			"last_saved_unix": safe_unix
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
			"water_charge": InventoryManager.get_watering_can_charge(),
			"inventory": InventoryManager.slots,
			"discovered_items": InventoryManager.discovered_items,
			"almanac": InventoryManager.almanac,
			"daily_orders": InventoryManager.daily_orders,
			"upgrades": upgrades_dict,
			"active_buff": saved_buff
		},
		"friendship": FriendshipManager.relations,
		"npc_gifted_today": FriendshipManager.npc_gifted_today.duplicate(true),
		"npc_milestones": FriendshipManager.npc_milestones.duplicate(true),
		"weekly_quests": saved_weekly_quests,
		"festival_trophies": InventoryManager.festival_trophies.duplicate(true),
		"festival_entered_season": InventoryManager.festival_entered_season,
		"animals": extra.get("animals", []),
		"trough_hay": int(extra.get("trough_hay", 0)),
		"decorations": extra.get("decorations", {}),
		"mine_floor": extra.get("mine_floor", 1),
		"max_mine_floor": extra.get("max_mine_floor", 1),
		"farm_tiles": farm_tiles,
		"shipping_bin": shipping_bin
	}
	var ppos_raw: Variant = extra.get("player_pos", null)
	if typeof(ppos_raw) == TYPE_DICTIONARY:
		var ppos_dict: Dictionary = ppos_raw
		if ppos_dict.has("x") and ppos_dict.has("y") and (typeof(ppos_dict["x"]) == TYPE_FLOAT or typeof(ppos_dict["x"]) == TYPE_INT) and (typeof(ppos_dict["y"]) == TYPE_FLOAT or typeof(ppos_dict["y"]) == TYPE_INT):
			data["player_pos"] = {
				"x": float(ppos_dict["x"]),
				"y": float(ppos_dict["y"])
			}

	var file := FileAccess.open(tmp_path, FileAccess.WRITE)
	if file == null:
		push_error("SaveManager: Failed to open tmp file")
		return false
	file.store_string(JSON.stringify(data, "\t"))
	file.flush()
	file.close()

	var bak_path := get_bak_path(target_slot)
	if FileAccess.file_exists(save_path):
		DirAccess.copy_absolute(save_path, bak_path)

	var err := DirAccess.rename_absolute(tmp_path, save_path)
	if err != OK:
		push_error("SaveManager: Atomic rename failed: %d" % err)
		return false
	return true

func _read_parsed_save(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	return parsed

func _reset_player_meta_for_load() -> void:
	for k in RESETTABLE_UPGRADE_KEYS:
		if InventoryManager.has_meta(k):
			InventoryManager.remove_meta(k)
	var meta_keys: Array[StringName] = InventoryManager.get_meta_list()
	for mk in meta_keys:
		var mks: String = str(mk)
		if mks.begins_with("fest_gift_") or mks.begins_with("fest_contest_") or mks.begins_with("fest_talk_") or mks == "active_buff":
			InventoryManager.remove_meta(mk)

func _ensure_starter_tools() -> void:
	for tool_id in STARTER_TOOLS:
		if InventoryManager.count_item(tool_id) <= 0:
			InventoryManager.add_item(tool_id, 1)

func load_game(slot_index: int = -1) -> Dictionary:
	var target_slot: int = active_slot if slot_index <= 0 else clampi(slot_index, 1, 3)
	var save_path: String = get_save_path(target_slot)
	var parsed: Dictionary = _read_parsed_save(save_path)
	if parsed.is_empty():
		var bak_path: String = get_bak_path(target_slot)
		parsed = _read_parsed_save(bak_path)
		if parsed.is_empty():
			return {}
		push_warning("SaveManager: Loaded backup for slot %d" % target_slot)

	var schema_ver: int = int(parsed.get("schema_version", 1))
	if schema_ver < 2 and not parsed.has("animals"):
		parsed["_preserve_starter_animals"] = true

	var meta_raw: Variant = parsed.get("meta", {})
	if typeof(meta_raw) == TYPE_DICTIONARY:
		_last_saved_unix_by_slot[target_slot] = maxi(0, int(meta_raw.get("last_saved_unix", 0)))

	var clock_raw: Variant = parsed.get("clock", {})
	var clock: Dictionary = clock_raw if typeof(clock_raw) == TYPE_DICTIONARY else {}
	TimeManager.year = maxi(1, int(clock.get("year", 1)))
	TimeManager.day = clampi(int(clock.get("day", 1)), 1, TimeManager.DAYS_PER_SEASON)
	TimeManager.minute_of_day = clampi(int(clock.get("minute_of_day", TimeManager.START_MINUTE)), 0, TimeManager.PASS_OUT_MINUTE)
	TimeManager._accum = 0.0
	TimeManager.weather_today = str(clock.get("weather_today", "sunny"))
	TimeManager.weather_tomorrow = str(clock.get("weather_tomorrow", "sunny"))
	var s_idx: int = TimeManager.SEASONS.find(str(clock.get("season", "spring")))
	TimeManager.season_index = s_idx if s_idx >= 0 else 0

	var p_raw: Variant = parsed.get("player", {})
	var p: Dictionary = p_raw if typeof(p_raw) == TYPE_DICTIONARY else {}
	InventoryManager.gold = maxi(0, int(p.get("gold", 500)))
	InventoryManager.max_stamina = maxi(50, int(p.get("max_stamina", 270)))
	InventoryManager.stamina = clampi(int(p.get("stamina", InventoryManager.max_stamina)), 0, InventoryManager.max_stamina)
	InventoryManager.max_mana = maxi(50, int(p.get("max_mana", 100)))
	InventoryManager.mana = clampi(int(p.get("mana", InventoryManager.max_mana)), 0, InventoryManager.max_mana)

	_reset_player_meta_for_load()
	var upg_raw: Variant = p.get("upgrades", {})
	var upg: Dictionary = upg_raw if typeof(upg_raw) == TYPE_DICTIONARY else {}
	for k in upg.keys():
		var ks: String = str(k)
		if ks == "active_buff":
			var ub: Variant = upg[k]
			if typeof(ub) == TYPE_DICTIONARY:
				var ub_dict: Dictionary = ub
				if not ub_dict.is_empty():
					InventoryManager.set_meta("active_buff", ub_dict.duplicate(true))
		else:
			InventoryManager.set_meta(ks, upg[k])
	var buff_raw: Variant = p.get("active_buff", {})
	if typeof(buff_raw) == TYPE_DICTIONARY:
		var buff_dict: Dictionary = buff_raw
		if not buff_dict.is_empty():
			InventoryManager.set_meta("active_buff", buff_dict.duplicate(true))

	var max_water: int = InventoryManager.get_watering_can_max()
	if p.has("water_charge"):
		InventoryManager.water_charge = clampi(int(p.get("water_charge", max_water)), 0, max_water)
	else:
		InventoryManager.water_charge = max_water
	var loaded_almanac: Variant = p.get("almanac", {})
	InventoryManager.almanac = loaded_almanac.duplicate(true) if typeof(loaded_almanac) == TYPE_DICTIONARY else {}
	var loaded_orders: Variant = p.get("daily_orders", [])
	if typeof(loaded_orders) == TYPE_ARRAY and not (loaded_orders as Array).is_empty():
		InventoryManager.daily_orders.clear()
		for o in loaded_orders:
			if typeof(o) == TYPE_DICTIONARY:
				InventoryManager.daily_orders.append(o.duplicate(true))
	else:
		InventoryManager.generate_daily_orders()

	var target_slots: int = 36 if bool(upg.get("bag_lv2", false)) else InventoryManager.MAX_SLOTS
	if not bool(upg.get("bag_lv2", false)):
		InventoryManager.set_meta("bag_lv2", false)
	InventoryManager.slots.resize(target_slots)
	for i in range(target_slots):
		InventoryManager.slots[i] = {}

	var loaded_inv_raw: Variant = p.get("inventory", [])
	var loaded_inv: Array = loaded_inv_raw if typeof(loaded_inv_raw) == TYPE_ARRAY else []
	for i in range(mini(loaded_inv.size(), InventoryManager.slots.size())):
		var slot_data: Variant = loaded_inv[i]
		if typeof(slot_data) == TYPE_DICTIONARY and not slot_data.is_empty():
			var item_id: String = str(slot_data.get("item_id", ""))
			var qty: int = int(slot_data.get("qty", slot_data.get("quantity", 0)))
			var quality: int = clampi(int(slot_data.get("quality", 0)), 0, 2)
			if item_id != "" and qty > 0 and not GameData.get_item(item_id).is_empty():
				InventoryManager.slots[i] = {
					"item_id": item_id,
					"qty": qty,
					"quality": quality
				}
	_ensure_starter_tools()

	InventoryManager.discovered_items = {}
	var loaded_disc: Variant = p.get("discovered_items", {})
	if typeof(loaded_disc) == TYPE_DICTIONARY:
		for dk in loaded_disc.keys():
			var dks: String = str(dk)
			if loaded_disc[dk] and not GameData.get_item(dks).is_empty():
				InventoryManager.discovered_items[dks] = true

	var fr: Variant = parsed.get("friendship", {})
	FriendshipManager.relations = {}
	if typeof(fr) == TYPE_DICTIONARY:
		for npc_k in fr.keys():
			var rel: Variant = fr[npc_k]
			if typeof(rel) == TYPE_DICTIONARY:
				FriendshipManager.relations[npc_k] = {
					"points": clampi(int(rel.get("points", 0)), 0, FriendshipManager.MAX_POINTS),
					"talked_today": bool(rel.get("talked_today", false)),
					"gifts_this_week": maxi(0, int(rel.get("gifts_this_week", 0)))
				}

	var loaded_wq: Dictionary = clone_weekly_quests(parsed.get("weekly_quests", {}))
	FriendshipManager.weekly_quests = loaded_wq
	parsed["weekly_quests"] = clone_weekly_quests(loaded_wq)

	var loaded_gifted: Variant = parsed.get("npc_gifted_today", {})
	FriendshipManager.npc_gifted_today = loaded_gifted.duplicate(true) if typeof(loaded_gifted) == TYPE_DICTIONARY else {}
	var loaded_milestones: Variant = parsed.get("npc_milestones", {})
	FriendshipManager.npc_milestones = loaded_milestones.duplicate(true) if typeof(loaded_milestones) == TYPE_DICTIONARY else {}
	var loaded_trophies: Variant = parsed.get("festival_trophies", {})
	InventoryManager.festival_trophies = loaded_trophies.duplicate(true) if typeof(loaded_trophies) == TYPE_DICTIONARY else {}
	InventoryManager.festival_entered_season = str(parsed.get("festival_entered_season", ""))

	active_slot = target_slot
	EventBus.inventory_updated.emit()
	EventBus.gold_changed.emit(InventoryManager.gold, 0)
	EventBus.stamina_changed.emit(InventoryManager.stamina, InventoryManager.max_stamina)
	EventBus.mana_changed.emit(InventoryManager.mana, InventoryManager.max_mana)
	EventBus.water_charge_changed.emit(InventoryManager.get_watering_can_charge(), InventoryManager.get_watering_can_max())
	EventBus.minute_changed.emit(TimeManager.year, TimeManager.get_season(), TimeManager.day, TimeManager.minute_of_day)
	return parsed

func get_slot_summary(slot_index: int) -> Dictionary:
	var path := get_save_path(slot_index)
	if not FileAccess.file_exists(path) and not FileAccess.file_exists(get_bak_path(slot_index)):
		return { "exists": false, "corrupted": false, "slot": slot_index }
	var parsed: Dictionary = _read_parsed_save(path)
	if parsed.is_empty():
		parsed = _read_parsed_save(get_bak_path(slot_index))
	if parsed.is_empty():
		return { "exists": false, "corrupted": true, "slot": slot_index }
	var clock_raw: Variant = parsed.get("clock", {})
	var clock: Dictionary = clock_raw if typeof(clock_raw) == TYPE_DICTIONARY else {}
	var p_raw: Variant = parsed.get("player", {})
	var p: Dictionary = p_raw if typeof(p_raw) == TYPE_DICTIONARY else {}
	return {
		"exists": true,
		"corrupted": false,
		"slot": slot_index,
		"year": maxi(1, int(clock.get("year", 1))),
		"season": str(clock.get("season", "spring")),
		"day": clampi(int(clock.get("day", 1)), 1, TimeManager.DAYS_PER_SEASON),
		"gold": maxi(0, int(p.get("gold", 0)))
	}

const SETTINGS_PATH: String = "user://settings.json"

func save_settings(settings: Dictionary) -> bool:
	var file := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(settings, "\t"))
	file.flush()
	file.close()
	return true

func load_settings() -> Dictionary:
	return _read_parsed_save(SETTINGS_PATH)
