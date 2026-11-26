extends Node

const QUEST_TARGET: int = 2
const QUEST_REWARD: int = 50

var _toast_label: Label
var _toast_tween: Tween
var _quest_label: Label
var _quest_progress: int = 0
var _quest_done: bool = false

func setup(parent: CanvasLayer, quest_label: Label) -> void:
	_quest_label = quest_label
	_quest_progress = int(InventoryManager.get_meta("quest_progress", 0))
	_quest_done = bool(InventoryManager.get_meta("quest_done", false))
	_toast_label = Label.new()
	_toast_label.position = Vector2(180, 82)
	_toast_label.visible = false
	_toast_label.add_theme_font_size_override("font_size", 12)
	_toast_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.45))
	parent.add_child(_toast_label)
	update_quest_text()

func show_toast(msg: String) -> void:
	if _toast_label == null:
		return
	if _toast_tween and _toast_tween.is_valid():
		_toast_tween.kill()
	_toast_label.text = msg
	_toast_label.modulate.a = 1.0
	_toast_label.visible = true
	_toast_tween = create_tween()
	_toast_tween.tween_interval(1.6)
	_toast_tween.tween_property(_toast_label, "modulate:a", 0.0, 0.4)
	_toast_tween.tween_callback(func(): _toast_label.visible = false)

func refresh_from_meta() -> void:
	_quest_progress = int(InventoryManager.get_meta("quest_progress", 0))
	_quest_done = bool(InventoryManager.get_meta("quest_done", false))
	update_quest_text()

func on_day_started() -> void:
	_quest_progress = 0
	_quest_done = false
	InventoryManager.set_meta("quest_progress", 0)
	InventoryManager.set_meta("quest_done", false)
	InventoryManager.set_meta("daily_action_done", false)
	update_quest_text()

func on_item_shipped(qty: int) -> void:
	if _quest_done:
		return
	_quest_progress = mini(_quest_progress + qty, QUEST_TARGET)
	if _quest_progress >= QUEST_TARGET:
		_quest_done = true
		InventoryManager.add_gold(QUEST_REWARD)
		AudioManager.play_sfx_named("quest_complete")
	InventoryManager.set_meta("quest_progress", _quest_progress)
	InventoryManager.set_meta("quest_done", _quest_done)
	update_quest_text()

func update_quest_text() -> void:
	if _quest_label == null:
		return
	if _quest_done:
		_quest_label.text = "Quest Harian: Selesai! (+%dg)" % QUEST_REWARD
	else:
		_quest_label.text = "Quest: Kirim %d/%d hasil (+%dg)" % [_quest_progress, QUEST_TARGET, QUEST_REWARD]

func is_daily_reward_claimed() -> bool:
	var today_key: String = "%d_%s_%d" % [TimeManager.year, TimeManager.get_season(), TimeManager.day]
	return str(InventoryManager.get_meta("daily_reward_claimed_day", "")) == today_key

func claim_daily_reward() -> Dictionary:
	if is_daily_reward_claimed():
		return { "claimed": false }
	if not bool(InventoryManager.get_meta("daily_action_done", false)) and _quest_progress <= 0:
		EventBus.toast_requested.emit("Lakukan 1 aktivitas dulu (tanam/siram/jual/tambang) untuk klaim Bekal!")
		return { "claimed": false }
	var today_key: String = "%d_%s_%d" % [TimeManager.year, TimeManager.get_season(), TimeManager.day]
	var streak: int = int(InventoryManager.get_meta("daily_streak", 0)) + 1
	InventoryManager.set_meta("daily_reward_claimed_day", today_key)
	InventoryManager.set_meta("daily_streak", streak)
	var gold_bonus: int = 20 + 5 * mini(streak, 5)
	InventoryManager.add_gold(gold_bonus)
	var extra_msg: String = ""
	if streak % 3 == 0:
		var season_seed: String = "seed_parsnip"
		match TimeManager.get_season():
			"summer": season_seed = "seed_melon"
			"fall": season_seed = "seed_pumpkin"
			"winter": season_seed = "seed_glowshroom"
		if InventoryManager.add_item(season_seed, 2):
			var s_name: String = str(GameData.get_item(season_seed).get("name", season_seed))
			extra_msg = " + 2x %s" % s_name
		else:
			InventoryManager.restore_stamina(20)
			extra_msg = " + 20 Stamina"
	AudioManager.play_sfx_named("bonus")
	EventBus.toast_requested.emit("Bekal Pagi (Hari #%d): +%dg%s!" % [streak, gold_bonus, extra_msg])
	return { "claimed": true, "streak": streak, "gold": gold_bonus }
