extends Node

const MAX_POINTS: int = 2500
const POINTS_PER_HEART: int = 250
const MAX_GIFTS_PER_WEEK: int = 2

# npc_id -> { points: int, talked_today: bool, gifts_this_week: int }
var relations: Dictionary = {}

func _ready() -> void:
	EventBus.day_started.connect(_on_day_started)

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

func give_gift(npc_id: String, item_id: String, npc_def: Dictionary) -> bool:
	var rel := _ensure_npc(npc_id)
	var bday: Dictionary = npc_def.get("birthday", {})
	var is_bday: bool = (bday.get("season", "") == TimeManager.get_season() and bday.get("day", -1) == TimeManager.day)

	if not is_bday and rel["gifts_this_week"] >= MAX_GIFTS_PER_WEEK:
		return false

	var gifts: Dictionary = npc_def.get("gifts", {})
	var delta: int = 20 # neutral
	if item_id in gifts.get("loved", []):
		delta = 80
	elif item_id in gifts.get("liked", []):
		delta = 45
	elif item_id in gifts.get("disliked", []):
		delta = -20

	if is_bday:
		delta *= 8

	rel["points"] = clampi(rel["points"] + delta, 0, MAX_POINTS)
	rel["gifts_this_week"] += 1
	return true

func _on_day_started(_year: int, _season: String, day: int, _weather: String) -> void:
	var is_sunday: bool = (day % 7 == 0)
	for npc_id in relations.keys():
		relations[npc_id]["talked_today"] = false
		if is_sunday:
			relations[npc_id]["gifts_this_week"] = 0
