extends Node

const MAX_POINTS: int = 2500
const POINTS_PER_HEART: int = 250
const MAX_GIFTS_PER_WEEK: int = 2

# npc_id -> { points: int, talked_today: bool, gifts_this_week: int }
var relations: Dictionary = {}
var weekly_quests: Dictionary = {}
var npc_gifted_today: Dictionary = {}
var npc_milestones: Dictionary = {}
var seen_heart_events: Array[String] = []

func _ready() -> void:
	EventBus.day_started.connect(_on_day_started)

func reset_state() -> void:
	relations.clear()
	weekly_quests.clear()
	npc_gifted_today.clear()
	npc_milestones.clear()
	seen_heart_events.clear()

func _ensure_npc(npc_id: String) -> Dictionary:
	if not relations.has(npc_id):
		relations[npc_id] = { "points": 0, "talked_today": false, "gifts_this_week": 0 }
	return relations[npc_id]

func get_hearts(npc_id: String) -> int:
	return _ensure_npc(npc_id)["points"] / POINTS_PER_HEART

func talk_to_npc(npc_id: String) -> void:
	var rel := _ensure_npc(npc_id)
	if not rel["talked_today"]:
		rel["talked_today"] = true
		rel["points"] = clampi(rel["points"] + 20, 0, MAX_POINTS)

func add_points(npc_id: String, delta: int) -> void:
	var rel := _ensure_npc(npc_id)
	rel["points"] = clampi(rel["points"] + delta, 0, MAX_POINTS)

func has_gifted_today(npc_id: String) -> bool:
	return bool(npc_gifted_today.get(npc_id, false))

func mark_gifted_today(npc_id: String) -> void:
	npc_gifted_today[npc_id] = true

func get_gift_tier(item_id: String, npc_def: Dictionary) -> String:
	var gifts: Dictionary = npc_def.get("gifts", {})
	if item_id in gifts.get("loved", []):
		return "loved"
	if item_id in gifts.get("liked", []):
		return "liked"
	if item_id in gifts.get("disliked", []):
		return "disliked"
	return "neutral"

func check_and_grant_milestone(npc_id: String) -> Dictionary:
	var hearts: int = get_hearts(npc_id)
	var key2: String = "%s_2" % npc_id
	if hearts >= 2 and not bool(npc_milestones.get(key2, false)):
		if npc_id == "npc_bima":
			if InventoryManager.add_item("item_hay", 3):
				npc_milestones[key2] = true
				return { "hearts": 2, "reward_text": "Hadiah Persahabatan 2♥ dari Bima: +3 Jerami!" }
			EventBus.toast_requested.emit("Tas penuh! Kosongkan slot untuk hadiah 2♥ Bima.")
			return {}
		else:
			if InventoryManager.add_item("seed_strawberry", 2):
				npc_milestones[key2] = true
				return { "hearts": 2, "reward_text": "Hadiah Persahabatan 2♥ dari Aria: +2 Benih Stroberi!" }
			EventBus.toast_requested.emit("Tas penuh! Kosongkan slot untuk hadiah 2♥ Aria.")
			return {}
	var key4: String = "%s_4" % npc_id
	if hearts >= 4 and not bool(npc_milestones.get(key4, false)):
		npc_milestones[key4] = true
		InventoryManager.add_gold(150)
		return { "hearts": 4, "reward_text": "Hadiah Persahabatan 4♥: +150g!" }
	return {}

func has_seen_heart_event(event_id: String) -> bool:
	return event_id != "" and (event_id in seen_heart_events)

func mark_heart_event_seen(event_id: String) -> void:
	if event_id != "" and not (event_id in seen_heart_events):
		seen_heart_events.append(event_id)

func get_next_unseen_heart_event(npc_id: String) -> Dictionary:
	var npc_def: Dictionary = GameData.get_npc(npc_id)
	var raw_events: Variant = npc_def.get("heart_events", [])
	if typeof(raw_events) != TYPE_ARRAY:
		return {}
	var hearts: int = get_hearts(npc_id)
	var best_ev: Dictionary = {}
	var best_hearts: int = 999
	for raw in raw_events:
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var ev: Dictionary = raw
		var ev_id: String = str(ev.get("id", ""))
		var req_hearts: int = int(ev.get("hearts", 99))
		if ev_id != "" and hearts >= req_hearts and not has_seen_heart_event(ev_id):
			if req_hearts < best_hearts:
				best_hearts = req_hearts
				best_ev = ev.duplicate(true)
				best_ev["npc_id"] = npc_id
	return best_ev

func complete_heart_event(npc_id: String, event_def: Dictionary, choice_index: int) -> Dictionary:
	var ev_id: String = str(event_def.get("id", ""))
	if ev_id == "" or has_seen_heart_event(ev_id):
		return { "ok": false, "reason": "already_seen" }
	var reward_item: String = str(event_def.get("reward_item", ""))
	var reward_qty: int = maxi(1, int(event_def.get("reward_qty", 1)))
	if reward_item != "" and not InventoryManager.can_add_item(reward_item, reward_qty):
		return {
			"ok": false,
			"reason": "bag_full",
			"event_id": ev_id,
			"reward_item": reward_item,
			"reward_qty": reward_qty,
			"reward_granted": false,
			"bag_full": true
		}
	mark_heart_event_seen(ev_id)
	var choices: Array = event_def.get("choices", [])
	var safe_idx: int = clampi(choice_index, 0, maxi(0, choices.size() - 1))
	var chosen: Dictionary = choices[safe_idx] if safe_idx < choices.size() and typeof(choices[safe_idx]) == TYPE_DICTIONARY else {}
	var pts: int = int(chosen.get("points", 10))
	add_points(npc_id, pts)
	var reply: String = str(chosen.get("reply", "Terima kasih sudah meluangkan waktu."))
	var reward_granted: bool = false
	var bag_full: bool = false
	if reward_item != "":
		if InventoryManager.add_item(reward_item, reward_qty):
			reward_granted = true
		else:
			bag_full = true
	return {
		"ok": true,
		"event_id": ev_id,
		"points": pts,
		"reply": reply,
		"reward_item": reward_item,
		"reward_qty": reward_qty,
		"reward_granted": reward_granted,
		"bag_full": bag_full
	}

func give_gift(npc_id: String, item_id: String, npc_def: Dictionary) -> bool:
	var rel := _ensure_npc(npc_id)
	var bday: Dictionary = npc_def.get("birthday", {})
	var is_bday: bool = (bday.get("season", "") == TimeManager.get_season() and bday.get("day", -1) == TimeManager.day)

	if not is_bday and rel["gifts_this_week"] >= MAX_GIFTS_PER_WEEK:
		return false

	var tier: String = get_gift_tier(item_id, npc_def)
	var delta: int = 10 # neutral
	if tier == "loved":
		delta = 45
	elif tier == "liked":
		delta = 20
	elif tier == "disliked":
		delta = -10

	if is_bday:
		delta *= 8

	rel["points"] = clampi(rel["points"] + delta, 0, MAX_POINTS)
	rel["gifts_this_week"] += 1
	return true

func _on_day_started(_year: int, _season: String, day: int, _weather: String) -> void:
	var is_sunday: bool = (day % 7 == 0)
	npc_gifted_today.clear()
	for npc_id in relations.keys():
		relations[npc_id]["talked_today"] = false
		if is_sunday:
			relations[npc_id]["gifts_this_week"] = 0
	if is_sunday:
		weekly_quests.clear()

func get_weekly_quest(npc_id: String, season: String = "") -> Dictionary:
	if weekly_quests.has(npc_id):
		return weekly_quests[npc_id]
	var s: String = season.to_lower() if season != "" else TimeManager.get_season().to_lower()
	var q: Dictionary = { "item_id": "crop_parsnip", "qty": 2, "gold": 120, "points": 100, "completed": false }
	if npc_id == "npc_bima":
		match s:
			"spring": q = { "item_id": "ore_copper", "qty": 3, "gold": 100, "points": 100, "completed": false }
			"summer": q = { "item_id": "fish_tuna", "qty": 1, "gold": 160, "points": 120, "completed": false }
			"fall": q = { "item_id": "ore_iron", "qty": 3, "gold": 150, "points": 120, "completed": false }
			"winter": q = { "item_id": "fish_ice_perch", "qty": 1, "gold": 180, "points": 150, "completed": false }
	else:
		match s:
			"spring": q = { "item_id": "crop_parsnip", "qty": 2, "gold": 120, "points": 100, "completed": false }
			"summer": q = { "item_id": "crop_melon", "qty": 1, "gold": 180, "points": 120, "completed": false }
			"fall": q = { "item_id": "crop_pumpkin", "qty": 1, "gold": 220, "points": 120, "completed": false }
			"winter": q = { "item_id": "crop_glowshroom", "qty": 2, "gold": 240, "points": 150, "completed": false }
	weekly_quests[npc_id] = q
	return q

func try_complete_weekly_quest(npc_id: String, allow_any_slot: bool = false) -> bool:
	var q: Dictionary = get_weekly_quest(npc_id)
	if q.get("completed", false):
		return false
	var req_id: String = str(q.get("item_id", ""))
	var req_qty: int = int(q.get("qty", 1))
	var removed: bool = false
	var active: Dictionary = InventoryManager.get_active_item()
	if active.get("item_id", "") == req_id and int(active.get("qty", 0)) >= req_qty:
		removed = InventoryManager.remove_item_at(InventoryManager.active_slot, req_qty)
	elif allow_any_slot and InventoryManager.count_item(req_id) >= req_qty:
		removed = InventoryManager.remove_item(req_id, req_qty)
	if removed:
		q["completed"] = true
		InventoryManager.add_gold(int(q.get("gold", 0)))
		var rel := _ensure_npc(npc_id)
		rel["points"] = clampi(rel["points"] + int(q.get("points", 0)), 0, MAX_POINTS)
		EventBus.toast_requested.emit("Quest selesai! +%dG & +%d Friendship" % [int(q.get("gold", 0)), int(q.get("points", 0))])
		return true
	return false
