extends CanvasLayer

@onready var top_bar: Control = $TopBar
@onready var date_label: Label = $TopBar/DateLabel
@onready var time_label: Label = $TopBar/TimeLabel
@onready var gold_label: Label = $TopBar/GoldLabel

var _mute_btn: Button
var _quest_label: Label
var _quest_progress: int = 0
const QUEST_TARGET: int = 2
const QUEST_REWARD: int = 50
var _quest_done: bool = false

func _ready() -> void:
	_apply_style()
	_setup_hud_extras()
	EventBus.minute_changed.connect(_on_minute_changed)
	EventBus.gold_changed.connect(_on_gold_changed)
	EventBus.day_started.connect(_on_day_started)
	EventBus.item_shipped.connect(_on_item_shipped)
	_on_minute_changed(TimeManager.year, TimeManager.get_season(), TimeManager.day, TimeManager.minute_of_day)
	_on_gold_changed(InventoryManager.gold, 0)

func _apply_style() -> void:
	if top_bar is PanelContainer:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.16, 0.12, 0.09, 0.85)
		sb.border_color = Color(0.75, 0.58, 0.35, 0.9)
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(6)
		sb.set_content_margin_all(6)
		top_bar.add_theme_stylebox_override("panel", sb)

func _on_minute_changed(year: int, season: String, day: int, _minute: int) -> void:
	var fest: String = TimeManager.get_today_festival()
	var fest_tag: String = " ★ %s" % fest if fest != "" else ""
	date_label.text = "%s %d, Y%d (%s)%s" % [season.capitalize(), day, year, TimeManager.weather_today, fest_tag]
	time_label.text = TimeManager.format_time()

func _on_gold_changed(new_gold: int, _delta: int) -> void:
	gold_label.text = "%dg" % new_gold

func _setup_hud_extras() -> void:
	_mute_btn = Button.new()
	_mute_btn.text = "SFX: ON"
	_mute_btn.custom_minimum_size = Vector2(64, 24)
	_mute_btn.pressed.connect(func():
		AudioManager.set_muted(not AudioManager.muted)
		_mute_btn.text = "SFX: OFF" if AudioManager.muted else "SFX: ON"
		if not AudioManager.muted:
			AudioManager.play_sfx_named("ui_click"))
	top_bar.add_child(_mute_btn)

	_quest_label = Label.new()
	_quest_label.position = Vector2(10, 44)
	_quest_label.add_theme_font_size_override("font_size", 11)
	_quest_label.add_theme_color_override("font_color", Color(1.0, 0.94, 0.72))
	add_child(_quest_label)
	_update_quest_text()

func _on_day_started(_y: int, _s: String, _d: int, _w: String) -> void:
	_quest_progress = 0
	_quest_done = false
	_update_quest_text()

func _on_item_shipped(_item_id: String, qty: int, _val: int) -> void:
	if _quest_done:
		return
	_quest_progress = mini(_quest_progress + qty, QUEST_TARGET)
	if _quest_progress >= QUEST_TARGET:
		_quest_done = true
		InventoryManager.add_gold(QUEST_REWARD)
		AudioManager.play_sfx_named("quest_complete")
	_update_quest_text()

func _update_quest_text() -> void:
	if _quest_label == null:
		return
	if _quest_done:
		_quest_label.text = "Quest Harian: Selesai! (+%dg)" % QUEST_REWARD
	else:
		_quest_label.text = "Quest: Kirim %d/%d hasil (+%dg)" % [_quest_progress, QUEST_TARGET, QUEST_REWARD]
