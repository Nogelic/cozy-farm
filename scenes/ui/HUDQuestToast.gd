extends Node

const QUEST_TARGET: int = 2
const QUEST_REWARD: int = 50

var _toast_panel: PanelContainer
var _toast_label: Label
var _toast_tween: Tween
var _quest_label: Label
var _quest_progress: int = 0
var _quest_done: bool = false

func setup(parent: CanvasLayer, quest_label: Label) -> void:
	_quest_label = quest_label
	_quest_progress = int(InventoryManager.get_meta("quest_progress", 0))
	_quest_done = bool(InventoryManager.get_meta("quest_done", false))
	_toast_panel = PanelContainer.new()
	_toast_panel.name = "ToastPill"
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.visible = false
	_toast_panel.custom_minimum_size = Vector2(220, 22)
	_toast_panel.position = Vector2(210, 36)
	var pill_sb := StyleBoxFlat.new()
	pill_sb.bg_color = Color(0.14, 0.10, 0.07, 0.90)
	pill_sb.border_color = Color(0.86, 0.70, 0.36, 0.90)
	pill_sb.set_border_width_all(1)
	pill_sb.set_corner_radius_all(10)
	pill_sb.content_margin_left = 10.0
	pill_sb.content_margin_right = 10.0
	pill_sb.content_margin_top = 3.0
	pill_sb.content_margin_bottom = 3.0
	_toast_panel.add_theme_stylebox_override("panel", pill_sb)

	_toast_label = Label.new()
	_toast_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.add_theme_font_size_override("font_size", 10)
	_toast_label.add_theme_color_override("font_color", Color(1.0, 0.94, 0.58))
	_toast_panel.add_child(_toast_label)
	parent.add_child(_toast_panel)
	update_quest_text()

func position_toast(vp_size: Vector2, m: Dictionary) -> void:
	if _toast_panel == null:
		return
	var left_m: float = float(m.get("left", 0.0))
	var top_m: float = float(m.get("top", 0.0))
	var right_m: float = float(m.get("right", 0.0))
	var usable_w: float = maxf(180.0, vp_size.x - left_m - right_m - 20.0)
	var pill_w: float = minf(260.0, usable_w)
	_toast_panel.custom_minimum_size = Vector2(pill_w, 22.0)
	_toast_panel.position = Vector2(left_m + (vp_size.x - left_m - right_m - pill_w) * 0.5, 36.0 + top_m)

func show_toast(msg: String) -> void:
	if _toast_label == null or _toast_panel == null:
		return
	if _toast_tween and _toast_tween.is_valid():
		_toast_tween.kill()
	_toast_label.text = msg
	_toast_panel.modulate.a = 1.0
	_toast_panel.visible = true
	_toast_tween = create_tween()
	_toast_tween.tween_interval(1.6)
	_toast_tween.tween_property(_toast_panel, "modulate:a", 0.0, 0.4)
	_toast_tween.tween_callback(func(): _toast_panel.visible = false)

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
