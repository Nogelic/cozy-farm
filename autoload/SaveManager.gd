extends Node

const SAVE_DIR: String = "user://saves/"
const SAVE_PATH: String = "user://saves/slot_1.json"
const TMP_PATH: String = "user://saves/slot_1.tmp"
const META_PATH: String = "user://save_meta.json"
const SETTINGS_PATH: String = "user://settings.json"
const DEFAULT_FARM_NAME: String = "Kebun Harapan"
const SANITIZE_FALLBACK_FARM_NAME: String = "Kebun Cozy"
const MAX_SLOTS: int = 3
const MAX_IMPORT_CODE_LEN: int = 131072
const MAX_IMPORT_FARM_TILES: int = 4096
const MAX_IMPORT_ANIMALS: int = 32
const MAX_IMPORT_MACHINES: int = 512
const ALLOWED_BUFF_TYPES: Array[String] = ["speed", "speed_boost", "mining", "mine_luck", "fishing", "energy_saver"]
const LEGACY_SINGLE_PATHS: Array[String] = [
	"user://save_slot_1.json",
	"user://save.json",
	"user://savegame.json"
]

var active_slot: int = 1
var active_farm_name: String = DEFAULT_FARM_NAME
var tutorial_step: int = 1
var tutorial_completed: bool = false
var tutorial_tilled: bool = false
var tutorial_planted: bool = false
var tutorial_shipped: bool = false
var _pending_new_farm: bool = false
var _last_saved_unix_by_slot: Dictionary = {}
var _migrated_once: bool = false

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
	"mine_deepest_floor",
	"catalog_claimed_25", "catalog_claimed_50",
	"catalog_claimed_75", "catalog_claimed_100"
]

func _ready() -> void:
	if EventBus.has_signal("tutorial_action"):
		EventBus.tutorial_action.connect(_on_tutorial_action)
	if EventBus.has_signal("item_shipped"):
		EventBus.item_shipped.connect(_on_tutorial_item_shipped)
	migrate_legacy_saves()

func get_save_path(slot_index: int = 1) -> String:
	return "%sslot_%d.json" % [SAVE_DIR, clampi(slot_index, 1, MAX_SLOTS)]

func get_tmp_path(slot_index: int = 1) -> String:
	return "%sslot_%d.tmp" % [SAVE_DIR, clampi(slot_index, 1, MAX_SLOTS)]

func get_bak_path(slot_index: int = 1) -> String:
	return "%sslot_%d.bak" % [SAVE_DIR, clampi(slot_index, 1, MAX_SLOTS)]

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

func _atomic_write_json(target_path: String, payload: Dictionary, tmp_path: String = "", backup_path: String = "") -> bool:
	var dir_path: String = target_path.get_base_dir()
	if dir_path != "":
		DirAccess.make_dir_recursive_absolute(dir_path)
	var effective_tmp: String = tmp_path if tmp_path != "" else (target_path + ".tmp")
	var json_str: String = JSON.stringify(payload, "\t")
	if json_str.is_empty():
		push_error("SaveManager: Empty JSON payload for %s" % target_path)
		return false

	var file := FileAccess.open(effective_tmp, FileAccess.WRITE)
	if file == null:
		push_error("SaveManager: Failed to open tmp file: %s" % effective_tmp)
		return false
	file.store_string(json_str)
	file.flush()
	file.close()

	# Verify tmp write succeeded and parses cleanly before replacing target
	var verify_file := FileAccess.open(effective_tmp, FileAccess.READ)
	if verify_file == null or verify_file.get_length() <= 0:
		if verify_file != null:
			verify_file.close()
		push_error("SaveManager: Tmp file verification failed (empty): %s" % effective_tmp)
		return false
	var verify_text: String = verify_file.get_as_text()
	verify_file.close()
	if typeof(JSON.parse_string(verify_text)) != TYPE_DICTIONARY:
		push_error("SaveManager: Tmp file verification failed (invalid JSON): %s" % effective_tmp)
		return false

	if backup_path != "" and FileAccess.file_exists(target_path):
		var bak_err: Error = DirAccess.copy_absolute(target_path, backup_path)
		if bak_err != OK:
			push_error("SaveManager: Failed to create backup (%s -> %s): %d" % [target_path, backup_path, bak_err])
			return false

	var err: Error = DirAccess.rename_absolute(effective_tmp, target_path)
	if err != OK:
		push_error("SaveManager: Atomic rename failed (%s -> %s): %d" % [effective_tmp, target_path, err])
		return false
	return true

func _read_meta_file() -> Dictionary:
	var parsed: Dictionary = _read_parsed_save(META_PATH)
	if parsed.is_empty():
		return {
			"schema_version": 1,
			"last_slot": 0,
			"slots": {}
		}
	if typeof(parsed.get("slots", null)) != TYPE_DICTIONARY:
		parsed["slots"] = {}
	return parsed

func _write_meta_file(meta_doc: Dictionary) -> bool:
	return _atomic_write_json(META_PATH, meta_doc, META_PATH + ".tmp", "")

func _has_meaningful_progress(parsed: Dictionary) -> bool:
	var clock_raw: Variant = parsed.get("clock", {})
	var clock: Dictionary = clock_raw if typeof(clock_raw) == TYPE_DICTIONARY else {}
	var yr: int = int(clock.get("year", 1))
	var dy: int = int(clock.get("day", 1))
	var sn: String = str(clock.get("season", "spring"))
	if yr > 1 or dy > 1 or sn != "spring":
		return true
	var p_raw: Variant = parsed.get("player", {})
	var p: Dictionary = p_raw if typeof(p_raw) == TYPE_DICTIONARY else {}
	if int(p.get("gold", 500)) != 500:
		return true
	var tiles_raw: Variant = parsed.get("farm_tiles", {})
	if typeof(tiles_raw) == TYPE_DICTIONARY:
		var tiles_dict: Dictionary = tiles_raw
		for k in tiles_dict.keys():
			var st: Variant = tiles_dict[k]
			if typeof(st) == TYPE_DICTIONARY:
				var td: Dictionary = st
				if td.get("tilled", false) or str(td.get("crop_id", "")) != "" or td.get("sprinkler", false) or td.get("sprinkler_lv2", false) or td.get("scarecrow", false):
					return true
	var machines_raw: Variant = parsed.get("machines", {})
	if typeof(machines_raw) == TYPE_DICTIONARY and not (machines_raw as Dictionary).is_empty():
		return true
	var alm_raw: Variant = p.get("almanac", {})
	if typeof(alm_raw) == TYPE_DICTIONARY and not (alm_raw as Dictionary).is_empty():
		return true
	return false

func _extract_summary_from_save(slot_index: int, parsed: Dictionary) -> Dictionary:
	var meta_raw: Variant = parsed.get("meta", {})
	var meta: Dictionary = meta_raw if typeof(meta_raw) == TYPE_DICTIONARY else {}
	var clock_raw: Variant = parsed.get("clock", {})
	var clock: Dictionary = clock_raw if typeof(clock_raw) == TYPE_DICTIONARY else {}
	var p_raw: Variant = parsed.get("player", {})
	var p: Dictionary = p_raw if typeof(p_raw) == TYPE_DICTIONARY else {}
	var animals_raw: Variant = parsed.get("animals", [])
	var animals_count: int = int(meta.get("livestock_count", (animals_raw as Array).size() if typeof(animals_raw) == TYPE_ARRAY else 0))
	var fname: String = sanitize_farm_name(meta.get("farm_name", parsed.get("farm_name", DEFAULT_FARM_NAME)))
	var tut_raw: Variant = parsed.get("tutorial", {})
	var tut_done: bool = false
	var tut_step: int = 1
	if typeof(tut_raw) == TYPE_DICTIONARY and not (tut_raw as Dictionary).is_empty():
		tut_done = bool((tut_raw as Dictionary).get("completed", false))
		tut_step = clampi(int((tut_raw as Dictionary).get("step", 1)), 1, 4)
	elif parsed.has("tutorial_completed"):
		tut_done = bool(parsed.get("tutorial_completed", false))
		tut_step = clampi(int(parsed.get("tutorial_step", 1)), 1, 4)
	else:
		tut_done = _has_meaningful_progress(parsed)
		tut_step = 4 if tut_done else 1
	return {
		"exists": true,
		"corrupted": false,
		"slot": slot_index,
		"farm_name": fname,
		"year": maxi(1, int(clock.get("year", 1))),
		"season": str(clock.get("season", "spring")),
		"day": clampi(int(clock.get("day", 1)), 1, TimeManager.DAYS_PER_SEASON),
		"gold": maxi(0, int(p.get("gold", 0))),
		"livestock_count": maxi(0, animals_count),
		"last_saved_unix": maxi(0, int(meta.get("last_saved_unix", 0))),
		"tutorial_step": tut_step,
		"tutorial_completed": tut_done,
		"ancient_tree_restored": bool(p.get("ancient_tree_restored", false))
	}

func _update_meta_for_slot(slot_index: int, parsed: Dictionary, update_last_slot: bool = true) -> void:
	var meta_doc: Dictionary = _read_meta_file()
	var slots_dict: Dictionary = meta_doc["slots"]
	var summary: Dictionary = _extract_summary_from_save(slot_index, parsed)
	slots_dict[str(slot_index)] = summary
	if update_last_slot:
		meta_doc["last_slot"] = slot_index
	_write_meta_file(meta_doc)

func save_game(farm_tiles: Dictionary = {}, shipping_bin: Array = [], extra: Dictionary = {}, slot_index: int = -1) -> bool:
	var target_slot: int = active_slot if slot_index <= 0 else clampi(slot_index, 1, MAX_SLOTS)
	active_slot = target_slot
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)
	var save_path: String = get_save_path(target_slot)
	var tmp_path: String = get_tmp_path(target_slot)
	var bak_path: String = get_bak_path(target_slot)

	var farm_name_arg: Variant = extra.get("farm_name", active_farm_name)
	active_farm_name = sanitize_farm_name(farm_name_arg)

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

	var animals_raw: Variant = extra.get("animals", [])
	var livestock_count: int = (animals_raw as Array).size() if typeof(animals_raw) == TYPE_ARRAY else 0

	var data: Dictionary = {
		"schema_version": 3,
		"meta": {
			"last_saved_unix": safe_unix,
			"farm_name": active_farm_name,
			"livestock_count": livestock_count
		},
		"tutorial": {
			"step": tutorial_step,
			"completed": tutorial_completed,
			"tilled": tutorial_tilled,
			"planted": tutorial_planted,
			"shipped": tutorial_shipped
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
			"house_level": InventoryManager.house_level,
			"unlocked_recipes": InventoryManager.unlocked_recipes.duplicate(),
			"water_charge": InventoryManager.get_watering_can_charge(),
			"inventory": InventoryManager.slots,
			"discovered_items": InventoryManager.discovered_items,
			"almanac": InventoryManager.almanac,
			"claimed_almanac_rewards": InventoryManager.claimed_almanac_rewards.duplicate(),
			"ancient_tree_restored": InventoryManager.ancient_tree_restored,
			"daily_orders": InventoryManager.daily_orders,
			"upgrades": upgrades_dict,
			"active_buff": saved_buff
		},
		"friendship": FriendshipManager.relations,
		"npc_gifted_today": FriendshipManager.npc_gifted_today.duplicate(true),
		"npc_milestones": FriendshipManager.npc_milestones.duplicate(true),
		"seen_heart_events": FriendshipManager.seen_heart_events.duplicate(),
		"weekly_quests": saved_weekly_quests,
		"festival_trophies": InventoryManager.festival_trophies.duplicate(true),
		"festival_entered_season": InventoryManager.festival_entered_season,
		"animals": animals_raw,
		"trough_hay": int(extra.get("trough_hay", 0)),
		"decorations": extra.get("decorations", {}),
		"machines": extra.get("machines", {}),
		"mine_floor": extra.get("mine_floor", 1),
		"max_mine_floor": extra.get("max_mine_floor", 1),
		"mine_deepest_floor": clampi(maxi(int(extra.get("mine_deepest_floor", extra.get("max_mine_floor", 1))), int(InventoryManager.get_meta("mine_deepest_floor", 0))), 0, 15),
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

	if not _atomic_write_json(save_path, data, tmp_path, bak_path):
		return false
	_update_meta_for_slot(target_slot, data, true)
	return true

func _read_parsed_save(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	return parsed

func sanitize_farm_name(raw_name: Variant, fallback: String = SANITIZE_FALLBACK_FARM_NAME) -> String:
	var s: String = str(raw_name).replace("[", "").replace("]", "")
	var cleaned: String = ""
	for i in range(s.length()):
		var ch: String = s[i]
		if ch in ["/", "\\", ":", "*", "?", "\"", "<", ">", "|"]:
			continue
		var code: int = s.unicode_at(i)
		if code < 32 or code == 127:
			continue
		if code >= 0x80 and code <= 0x9F:
			continue
		if code == 0x00AD or code == 0x061C or code == 0xFEFF:
			continue
		if code >= 0x200B and code <= 0x200F:
			continue
		if code >= 0x202A and code <= 0x202E:
			continue
		if code >= 0x2066 and code <= 0x2069:
			continue
		cleaned += ch
	cleaned = cleaned.strip_edges()
	if cleaned.length() > 24:
		cleaned = cleaned.substr(0, 24).strip_edges()
	return cleaned if cleaned != "" else fallback

func _sanitize_active_buff(raw: Variant) -> Dictionary:
	if typeof(raw) != TYPE_DICTIONARY:
		return {}
	var src: Dictionary = raw as Dictionary
	var btype: String = str(src.get("type", "")).strip_edges().to_lower()
	if not (btype in ALLOWED_BUFF_TYPES):
		return {}
	var out: Dictionary = { "type": btype }
	if src.has("label"):
		var lbl: String = sanitize_farm_name(src.get("label", ""), "")
		if lbl != "":
			out["label"] = lbl
	if src.has("duration") and (typeof(src["duration"]) == TYPE_INT or typeof(src["duration"]) == TYPE_FLOAT):
		out["duration"] = clampi(int(src["duration"]), 0, 1440)
	if src.has("expires_at_minute") and (typeof(src["expires_at_minute"]) == TYPE_INT or typeof(src["expires_at_minute"]) == TYPE_FLOAT):
		out["expires_at_minute"] = clampi(int(src["expires_at_minute"]), 0, 2000)
	return out

func _is_allowed_upgrade_key(key: String) -> bool:
	return (key in RESETTABLE_UPGRADE_KEYS) or key.begins_with("fest_gift_") or key.begins_with("fest_contest_") or key.begins_with("fest_talk_")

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
	migrate_legacy_saves()
	var target_slot: int = active_slot if slot_index <= 0 else clampi(slot_index, 1, MAX_SLOTS)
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
	var meta: Dictionary = meta_raw if typeof(meta_raw) == TYPE_DICTIONARY else {}
	_last_saved_unix_by_slot[target_slot] = maxi(0, int(meta.get("last_saved_unix", 0)))
	var fname: String = sanitize_farm_name(meta.get("farm_name", parsed.get("farm_name", DEFAULT_FARM_NAME)))
	active_farm_name = fname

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
	InventoryManager.house_level = clampi(int(p.get("house_level", 1)), 1, 3)
	InventoryManager.max_stamina = maxi(50, int(p.get("max_stamina", 270)))
	InventoryManager.stamina = clampi(int(p.get("stamina", InventoryManager.max_stamina)), 0, InventoryManager.max_stamina)
	InventoryManager.max_mana = maxi(50, int(p.get("max_mana", 100)))
	InventoryManager.mana = clampi(int(p.get("mana", InventoryManager.max_mana)), 0, InventoryManager.max_mana)
	InventoryManager.unlocked_recipes.clear()
	var loaded_recipes: Variant = p.get("unlocked_recipes", [])
	if typeof(loaded_recipes) == TYPE_ARRAY:
		for rid in loaded_recipes:
			var rstr: String = str(rid)
			if rstr != "" and not (rstr in InventoryManager.unlocked_recipes):
				InventoryManager.unlocked_recipes.append(rstr)

	_reset_player_meta_for_load()
	var upg_raw: Variant = p.get("upgrades", {})
	var upg: Dictionary = upg_raw if typeof(upg_raw) == TYPE_DICTIONARY else {}
	for k in upg.keys():
		var ks: String = str(k)
		if ks == "active_buff":
			var ub_clean: Dictionary = _sanitize_active_buff(upg[k])
			if not ub_clean.is_empty():
				InventoryManager.set_meta("active_buff", ub_clean)
		elif _is_allowed_upgrade_key(ks):
			InventoryManager.set_meta(ks, upg[k])
	var buff_clean: Dictionary = _sanitize_active_buff(p.get("active_buff", {}))
	if not buff_clean.is_empty():
		InventoryManager.set_meta("active_buff", buff_clean)
	var loaded_mine_deepest: int = int(parsed.get("mine_deepest_floor", parsed.get("max_mine_floor", 0)))
	var meta_mine_deepest: int = int(InventoryManager.get_meta("mine_deepest_floor", 0))
	var synced_mine_floor: int = clampi(maxi(loaded_mine_deepest, meta_mine_deepest), 0, 15)
	if synced_mine_floor > 0:
		InventoryManager.set_meta("mine_deepest_floor", synced_mine_floor)

	var max_water: int = InventoryManager.get_watering_can_max()
	if p.has("water_charge"):
		InventoryManager.water_charge = clampi(int(p.get("water_charge", max_water)), 0, max_water)
	else:
		InventoryManager.water_charge = max_water
	var loaded_almanac: Variant = p.get("almanac", {})
	InventoryManager.almanac = loaded_almanac.duplicate(true) if typeof(loaded_almanac) == TYPE_DICTIONARY else {}
	var loaded_claimed: Variant = p.get("claimed_almanac_rewards", [])
	InventoryManager.claimed_almanac_rewards.clear()
	if typeof(loaded_claimed) == TYPE_ARRAY:
		for cid in loaded_claimed:
			InventoryManager.claimed_almanac_rewards.append(str(cid))
	InventoryManager.ancient_tree_restored = bool(p.get("ancient_tree_restored", false))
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
				var loaded_slot: Dictionary = {
					"item_id": item_id,
					"qty": qty,
					"quality": quality
				}
				var p_ovr: int = clampi(int(slot_data.get("sell_price_override", 0)), 0, 100000)
				if p_ovr > 0:
					loaded_slot["sell_price_override"] = p_ovr
				InventoryManager.slots[i] = loaded_slot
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
	FriendshipManager.seen_heart_events.clear()
	var loaded_events: Variant = parsed.get("seen_heart_events", [])
	if typeof(loaded_events) == TYPE_ARRAY:
		for ev_id in loaded_events:
			var ev_str: String = str(ev_id)
			if ev_str != "" and not (ev_str in FriendshipManager.seen_heart_events):
				FriendshipManager.seen_heart_events.append(ev_str)
	var loaded_trophies: Variant = parsed.get("festival_trophies", {})
	InventoryManager.festival_trophies = loaded_trophies.duplicate(true) if typeof(loaded_trophies) == TYPE_DICTIONARY else {}
	InventoryManager.festival_entered_season = str(parsed.get("festival_entered_season", ""))

	var tut_raw: Variant = parsed.get("tutorial", {})
	if typeof(tut_raw) == TYPE_DICTIONARY and not (tut_raw as Dictionary).is_empty():
		var tut: Dictionary = tut_raw
		tutorial_step = clampi(int(tut.get("step", 1)), 1, 4)
		tutorial_completed = bool(tut.get("completed", false))
		tutorial_tilled = bool(tut.get("tilled", false))
		tutorial_planted = bool(tut.get("planted", false))
		tutorial_shipped = bool(tut.get("shipped", false))
	elif parsed.has("tutorial_completed"):
		tutorial_completed = bool(parsed.get("tutorial_completed", false))
		tutorial_step = clampi(int(parsed.get("tutorial_step", 1)), 1, 4)
		tutorial_tilled = false
		tutorial_planted = false
		tutorial_shipped = false
	else:
		# Auto-skip tutorial for migrated saves with day > 1 or existing progress
		tutorial_completed = _has_meaningful_progress(parsed)
		tutorial_step = 4 if tutorial_completed else 1
		tutorial_tilled = false
		tutorial_planted = false
		tutorial_shipped = false

	active_slot = target_slot
	_update_meta_for_slot(target_slot, parsed, true)

	EventBus.inventory_updated.emit()
	EventBus.gold_changed.emit(InventoryManager.gold, 0)
	EventBus.stamina_changed.emit(InventoryManager.stamina, InventoryManager.max_stamina)
	EventBus.mana_changed.emit(InventoryManager.mana, InventoryManager.max_mana)
	EventBus.water_charge_changed.emit(InventoryManager.get_watering_can_charge(), InventoryManager.get_watering_can_max())
	EventBus.minute_changed.emit(TimeManager.year, TimeManager.get_season(), TimeManager.day, TimeManager.minute_of_day)
	EventBus.house_upgraded.emit(InventoryManager.house_level)
	EventBus.tutorial_updated.emit(tutorial_step, tutorial_completed)
	return parsed

func get_slot_summary(slot_index: int) -> Dictionary:
	migrate_legacy_saves()
	var slot: int = clampi(slot_index, 1, MAX_SLOTS)
	var path: String = get_save_path(slot)
	var bak_path: String = get_bak_path(slot)
	if not FileAccess.file_exists(path) and not FileAccess.file_exists(bak_path):
		var meta_doc: Dictionary = _read_meta_file()
		var slots_dict: Dictionary = meta_doc["slots"]
		if slots_dict.has(str(slot)):
			slots_dict.erase(str(slot))
			if int(meta_doc.get("last_slot", 0)) == slot:
				meta_doc["last_slot"] = _pick_fallback_last_slot(slots_dict)
			_write_meta_file(meta_doc)
		return { "exists": false, "corrupted": false, "slot": slot }

	var parsed: Dictionary = _read_parsed_save(path)
	if parsed.is_empty():
		parsed = _read_parsed_save(bak_path)
	if parsed.is_empty():
		return { "exists": false, "corrupted": true, "slot": slot }

	var summary: Dictionary = _extract_summary_from_save(slot, parsed)
	var meta_doc: Dictionary = _read_meta_file()
	var slots_dict: Dictionary = meta_doc["slots"]
	if not slots_dict.has(str(slot)) or int(slots_dict[str(slot)].get("day", -1)) != int(summary["day"]) or int(slots_dict[str(slot)].get("gold", -1)) != int(summary["gold"]) or str(slots_dict[str(slot)].get("season", "")) != str(summary["season"]) or bool(slots_dict[str(slot)].get("ancient_tree_restored", false)) != bool(summary["ancient_tree_restored"]):
		slots_dict[str(slot)] = summary
		if int(meta_doc.get("last_slot", 0)) <= 0:
			meta_doc["last_slot"] = slot
		_write_meta_file(meta_doc)
	return summary

func get_all_slot_summaries() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for s in range(1, MAX_SLOTS + 1):
		out.append(get_slot_summary(s))
	return out

func has_any_save() -> bool:
	for s in range(1, MAX_SLOTS + 1):
		if bool(get_slot_summary(s).get("exists", false)):
			return true
	return false

func get_last_slot() -> int:
	migrate_legacy_saves()
	var meta_doc: Dictionary = _read_meta_file()
	var candidate: int = int(meta_doc.get("last_slot", 0))
	if candidate >= 1 and candidate <= MAX_SLOTS and bool(get_slot_summary(candidate).get("exists", false)):
		return candidate
	var best_slot: int = 0
	var best_unix: int = -1
	for s in range(1, MAX_SLOTS + 1):
		var info: Dictionary = get_slot_summary(s)
		if bool(info.get("exists", false)):
			var u: int = int(info.get("last_saved_unix", 0))
			if best_slot == 0 or u > best_unix:
				best_slot = s
				best_unix = u
	return best_slot

func _pick_fallback_last_slot(slots_dict: Dictionary) -> int:
	var best_slot: int = 0
	var best_unix: int = -1
	for k in slots_dict.keys():
		var s: int = int(k)
		if s >= 1 and s <= MAX_SLOTS and (FileAccess.file_exists(get_save_path(s)) or FileAccess.file_exists(get_bak_path(s))):
			var u: int = int(slots_dict[k].get("last_saved_unix", 0))
			if best_slot == 0 or u > best_unix:
				best_slot = s
				best_unix = u
	return best_slot

func delete_slot(slot_index: int) -> bool:
	var slot: int = clampi(slot_index, 1, MAX_SLOTS)
	for path in [get_save_path(slot), get_tmp_path(slot), get_bak_path(slot)]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	var meta_doc: Dictionary = _read_meta_file()
	var slots_dict: Dictionary = meta_doc["slots"]
	slots_dict.erase(str(slot))
	if int(meta_doc.get("last_slot", 0)) == slot:
		meta_doc["last_slot"] = _pick_fallback_last_slot(slots_dict)
	_write_meta_file(meta_doc)
	_last_saved_unix_by_slot.erase(slot)
	return true

func migrate_legacy_saves(custom_legacy_paths: Array[String] = []) -> bool:
	if _migrated_once and custom_legacy_paths.is_empty():
		return false
	if custom_legacy_paths.is_empty():
		_migrated_once = true
	var migrated_any: bool = false
	var legacy_candidates: Array[String] = custom_legacy_paths if not custom_legacy_paths.is_empty() else LEGACY_SINGLE_PATHS

	# Case 1: Legacy single save file exists while Slot 1 does not
	var slot1_path: String = get_save_path(1)
	if not FileAccess.file_exists(slot1_path):
		for leg_path in legacy_candidates:
			if not FileAccess.file_exists(leg_path):
				continue
			var parsed: Dictionary = _read_parsed_save(leg_path)
			if parsed.is_empty():
				continue
			if typeof(parsed.get("meta", null)) != TYPE_DICTIONARY:
				parsed["meta"] = {}
			var meta: Dictionary = parsed["meta"]
			if str(meta.get("farm_name", "")).strip_edges() == "":
				meta["farm_name"] = DEFAULT_FARM_NAME
			if not meta.has("livestock_count"):
				var anims: Variant = parsed.get("animals", [])
				meta["livestock_count"] = (anims as Array).size() if typeof(anims) == TYPE_ARRAY else 0
			if not meta.has("last_saved_unix"):
				meta["last_saved_unix"] = int(Time.get_unix_time_from_system())
			if typeof(parsed.get("tutorial", null)) != TYPE_DICTIONARY:
				var skip_tut: bool = _has_meaningful_progress(parsed)
				parsed["tutorial"] = {
					"step": 4 if skip_tut else 1,
					"completed": skip_tut,
					"tilled": false,
					"planted": false,
					"shipped": false
				}
			if _atomic_write_json(slot1_path, parsed, get_tmp_path(1), get_bak_path(1)):
				_update_meta_for_slot(1, parsed, true)
				DirAccess.rename_absolute(leg_path, leg_path + ".migrated.bak")
				migrated_any = true
				break

	# Case 2: Existing v0.5.0 slot files on disk missing save_meta.json or tutorial metadata
	for s in range(1, MAX_SLOTS + 1):
		var sp: String = get_save_path(s)
		if not FileAccess.file_exists(sp):
			continue
		var meta_doc: Dictionary = _read_meta_file()
		var slots_dict: Dictionary = meta_doc["slots"]
		var parsed: Dictionary = _read_parsed_save(sp)
		if parsed.is_empty():
			continue
		var needs_meta_sync: bool = not slots_dict.has(str(s))
		if needs_meta_sync:
			_update_meta_for_slot(s, parsed, int(meta_doc.get("last_slot", 0)) <= 0)
			migrated_any = true
	return migrated_any

func reset_all_managers(main_scene: Node = null) -> void:
	TimeManager.reset_state()
	InventoryManager.reset_state()
	FriendshipManager.reset_state()
	active_farm_name = DEFAULT_FARM_NAME
	tutorial_step = 1
	tutorial_completed = false
	tutorial_tilled = false
	tutorial_planted = false
	tutorial_shipped = false

	var target: Node = main_scene
	if target == null and is_inside_tree() and get_tree():
		target = get_tree().current_scene
	if target != null:
		var ft: Node = target.get("farm_tiles") if target.get("farm_tiles") != null else target.get_node_or_null("FarmTileManager")
		if ft != null and ft.has_method("reset_state"):
			ft.reset_state(true)
		var am: Node = target.get("animal_manager") if target.get("animal_manager") != null else target.get_node_or_null("AnimalManager")
		if am != null and am.has_method("reset_state"):
			am.reset_state()
		var sb: Node = target.get("shipping_bin") if target.get("shipping_bin") != null else target.get_node_or_null("ShippingBin")
		if sb != null and "queued_items" in sb:
			sb.queued_items.clear()
		if "current_mine_floor" in target:
			target.current_mine_floor = 1
		if "max_mine_floor" in target:
			target.max_mine_floor = 1
		var mc: Variant = target.get("mine_controller")
		if mc != null:
			if bool(mc.get("active")):
				var ret_pos: Vector2 = target.get_mine_return_pos() if target.has_method("get_mine_return_pos") else Vector2.ZERO
				mc.exit_mine(target.get("player"), ret_pos)
			if "deepest_floor" in mc:
				mc.deepest_floor = 1
		if "_cached_mine_floor" in target:
			target._cached_mine_floor = -1
		if "_cached_floor_layout" in target and target._cached_floor_layout is Dictionary:
			target._cached_floor_layout.clear()
	if is_instance_valid(AudioManager) and AudioManager.has_method("set_mine_context"):
		AudioManager.set_mine_context(false)

	EventBus.tutorial_updated.emit(tutorial_step, tutorial_completed)

func prepare_new_farm(slot_index: int, farm_name: String = DEFAULT_FARM_NAME) -> void:
	var slot: int = clampi(slot_index, 1, MAX_SLOTS)
	delete_slot(slot)
	reset_all_managers()
	active_slot = slot
	active_farm_name = sanitize_farm_name(farm_name)
	_pending_new_farm = true

func prepare_load_slot(slot_index: int) -> void:
	var slot: int = clampi(slot_index, 1, MAX_SLOTS)
	reset_all_managers()
	active_slot = slot
	_pending_new_farm = false

func consume_pending_new_farm() -> bool:
	var res: bool = _pending_new_farm
	_pending_new_farm = false
	return res

func skip_tutorial() -> void:
	if tutorial_completed:
		return
	tutorial_completed = true
	EventBus.tutorial_updated.emit(tutorial_step, tutorial_completed)

func _on_tutorial_item_shipped(_item_id: String, _qty: int, _quality: int) -> void:
	_on_tutorial_action("shipped")

func _on_tutorial_action(action_name: String) -> void:
	if tutorial_completed:
		return
	var changed: bool = false
	match tutorial_step:
		1:
			if action_name == "tilled" and not tutorial_tilled:
				tutorial_tilled = true
				changed = true
			elif action_name == "planted" and not tutorial_planted:
				tutorial_planted = true
				changed = true
			if tutorial_tilled and tutorial_planted:
				tutorial_step = 2
				changed = true
				EventBus.toast_requested.emit("Langkah 1 selesai! Lanjut: Siram tanaman.")
		2:
			if action_name == "watered":
				tutorial_step = 3
				changed = true
				EventBus.toast_requested.emit("Langkah 2 selesai! Lanjut: Jelajah kebun.")
		3:
			if action_name == "foraged" or action_name == "talked_npc":
				tutorial_step = 4
				changed = true
				EventBus.toast_requested.emit("Langkah 3 selesai! Lanjut: Jual 1 item & tidur.")
		4:
			if action_name == "shipped" and not tutorial_shipped:
				tutorial_shipped = true
				changed = true
			elif action_name == "slept" and tutorial_shipped:
				tutorial_completed = true
				changed = true
				InventoryManager.add_gold(50)
				AudioManager.play_sfx_named("bonus")
				EventBus.toast_requested.emit("★ Tutorial Day-1 selesai! Bonus pemula +50g!")
	if changed:
		EventBus.tutorial_updated.emit(tutorial_step, tutorial_completed)

func save_settings(settings: Dictionary) -> bool:
	return _atomic_write_json(SETTINGS_PATH, settings, SETTINGS_PATH + ".tmp", "")

func load_settings() -> Dictionary:
	return _read_parsed_save(SETTINGS_PATH)

func export_slot_code(slot: int) -> String:
	var target_slot: int = clampi(slot, 1, MAX_SLOTS)
	var parsed: Dictionary = _read_parsed_save(get_save_path(target_slot))
	if parsed.is_empty():
		parsed = _read_parsed_save(get_bak_path(target_slot))
	if parsed.is_empty():
		return ""
	var json_bytes: PackedByteArray = JSON.stringify(parsed).to_utf8_buffer()
	var gz: PackedByteArray = json_bytes.compress(FileAccess.COMPRESSION_GZIP)
	var b64: String = Marshalls.raw_to_base64(gz)
	var chk: String = b64.sha256_text().substr(0, 8)
	return "COZYFARM1:%s:%s" % [chk, b64]

func preview_import_code(code: String) -> Dictionary:
	if code.length() > MAX_IMPORT_CODE_LEN:
		return { "ok": false, "error": "Kode backup terlalu panjang (maksimal 128 KB)." }
	var clean: String = code.strip_edges()
	if not clean.begins_with("COZYFARM1:"):
		return { "ok": false, "error": "Format kode tidak valid (harus diawali COZYFARM1:)." }
	var parts: PackedStringArray = clean.split(":", false)
	if parts.size() != 3:
		return { "ok": false, "error": "Struktur kode backup rusak." }
	var chk: String = parts[1]
	var b64: String = parts[2]
	if chk.length() != 8 or b64 == "" or b64.sha256_text().substr(0, 8) != chk:
		return { "ok": false, "error": "Checksum tidak cocok! Kode backup korup atau diubah." }
	var gz: PackedByteArray = Marshalls.base64_to_raw(b64)
	if gz.is_empty():
		return { "ok": false, "error": "Payload Base64 tidak valid." }
	var raw: PackedByteArray = gz.decompress_dynamic(262144, FileAccess.COMPRESSION_GZIP)
	if raw.is_empty():
		return { "ok": false, "error": "Gagal dekompresi data backup (melebihi batas 256 KB atau korup)." }
	var parsed_var: Variant = JSON.parse_string(raw.get_string_from_utf8())
	if typeof(parsed_var) != TYPE_DICTIONARY:
		return { "ok": false, "error": "Data JSON di dalam kode backup tidak valid." }
	var parsed: Dictionary = parsed_var as Dictionary
	if typeof(parsed.get("clock", null)) != TYPE_DICTIONARY or typeof(parsed.get("player", null)) != TYPE_DICTIONARY or typeof(parsed.get("farm_tiles", null)) != TYPE_DICTIONARY:
		return { "ok": false, "error": "Skema save tidak valid (clock/player/farm_tiles harus berupa objek)." }
	if parsed.has("meta") and typeof(parsed["meta"]) != TYPE_DICTIONARY:
		return { "ok": false, "error": "Skema save tidak valid (meta harus berupa objek)." }
	if (parsed["farm_tiles"] as Dictionary).size() > MAX_IMPORT_FARM_TILES:
		return { "ok": false, "error": "Jumlah petak kebun melebihi batas aman (%d)." % MAX_IMPORT_FARM_TILES }
	if parsed.has("animals"):
		if typeof(parsed["animals"]) != TYPE_ARRAY or (parsed["animals"] as Array).size() > MAX_IMPORT_ANIMALS:
			return { "ok": false, "error": "Data ternak tidak valid atau melebihi batas aman (%d)." % MAX_IMPORT_ANIMALS }
	if parsed.has("machines"):
		if typeof(parsed["machines"]) != TYPE_DICTIONARY or (parsed["machines"] as Dictionary).size() > MAX_IMPORT_MACHINES:
			return { "ok": false, "error": "Data mesin tidak valid atau melebihi batas aman (%d)." % MAX_IMPORT_MACHINES }
	var clock: Dictionary = parsed["clock"] as Dictionary
	var player: Dictionary = parsed["player"] as Dictionary
	var meta_raw: Variant = parsed.get("meta", {})
	var meta: Dictionary = meta_raw as Dictionary if typeof(meta_raw) == TYPE_DICTIONARY else {}
	var raw_farm_name: Variant = meta.get("farm_name", parsed.get("farm_name", DEFAULT_FARM_NAME))
	var summary := {
		"farm_name": sanitize_farm_name(raw_farm_name),
		"season": str(clock.get("season", "spring")),
		"day": maxi(1, int(clock.get("day", 1))),
		"year": maxi(1, int(clock.get("year", 1))),
		"gold": maxi(0, int(player.get("gold", 0))),
		"house_level": clampi(int(player.get("house_level", 1)), 1, 3)
	}
	return { "ok": true, "data": parsed, "summary": summary }

func import_slot_code(slot: int, code: String) -> Dictionary:
	var preview: Dictionary = preview_import_code(code)
	if not bool(preview.get("ok", false)):
		return preview
	var target_slot: int = clampi(slot, 1, MAX_SLOTS)
	var parsed: Dictionary = (preview["data"] as Dictionary).duplicate(true)
	if typeof(parsed.get("clock", null)) != TYPE_DICTIONARY or typeof(parsed.get("player", null)) != TYPE_DICTIONARY or typeof(parsed.get("farm_tiles", null)) != TYPE_DICTIONARY:
		return { "ok": false, "error": "Skema save tidak valid." }
	if (parsed["farm_tiles"] as Dictionary).size() > MAX_IMPORT_FARM_TILES:
		return { "ok": false, "error": "Jumlah petak kebun melebihi batas aman." }
	if parsed.has("animals") and (typeof(parsed["animals"]) != TYPE_ARRAY or (parsed["animals"] as Array).size() > MAX_IMPORT_ANIMALS):
		return { "ok": false, "error": "Data ternak melebihi batas aman." }
	if parsed.has("machines") and (typeof(parsed["machines"]) != TYPE_DICTIONARY or (parsed["machines"] as Dictionary).size() > MAX_IMPORT_MACHINES):
		return { "ok": false, "error": "Data mesin melebihi batas aman." }
	if parsed.has("meta") and typeof(parsed["meta"]) != TYPE_DICTIONARY:
		return { "ok": false, "error": "Skema meta save tidak valid." }
	var meta: Dictionary = parsed["meta"] as Dictionary if parsed.has("meta") else {}
	var safe_farm_name: String = sanitize_farm_name(meta.get("farm_name", parsed.get("farm_name", DEFAULT_FARM_NAME)))
	meta["farm_name"] = safe_farm_name
	meta["slot"] = target_slot
	parsed["meta"] = meta
	var player: Dictionary = parsed["player"] as Dictionary
	player["gold"] = maxi(0, int(player.get("gold", 0)))
	player["house_level"] = clampi(int(player.get("house_level", 1)), 1, 3)
	if player.has("active_buff"):
		var clean_buff: Dictionary = _sanitize_active_buff(player["active_buff"])
		if clean_buff.is_empty():
			player.erase("active_buff")
		else:
			player["active_buff"] = clean_buff
	if player.has("upgrades"):
		if typeof(player["upgrades"]) == TYPE_DICTIONARY:
			var raw_upg: Dictionary = player["upgrades"] as Dictionary
			var filtered_upg: Dictionary = {}
			for uk in raw_upg.keys():
				var uks: String = str(uk)
				if uks == "active_buff":
					var clean_ub: Dictionary = _sanitize_active_buff(raw_upg[uk])
					if not clean_ub.is_empty():
						filtered_upg[uks] = clean_ub
				elif _is_allowed_upgrade_key(uks):
					filtered_upg[uks] = raw_upg[uk]
			player["upgrades"] = filtered_upg
		else:
			player["upgrades"] = {}
	if not _atomic_write_json(get_save_path(target_slot), parsed, get_tmp_path(target_slot), get_bak_path(target_slot)):
		return { "ok": false, "error": "Gagal menulis file save ke slot %d." % target_slot }
	_update_meta_for_slot(target_slot, parsed, true)
	return { "ok": true, "summary": preview["summary"] }
