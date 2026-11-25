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

func on_day_started() -> void:
	_quest_progress = 0
	_quest_done = false
	InventoryManager.set_meta("quest_progress", 0)
	InventoryManager.set_meta("quest_done", false)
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
