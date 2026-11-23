extends CanvasLayer

@onready var date_label: Label = $TopBar/DateLabel
@onready var time_label: Label = $TopBar/TimeLabel
@onready var gold_label: Label = $TopBar/GoldLabel

func _ready() -> void:
	EventBus.minute_changed.connect(_on_minute_changed)
	EventBus.gold_changed.connect(_on_gold_changed)
	_on_minute_changed(TimeManager.year, TimeManager.get_season(), TimeManager.day, TimeManager.minute_of_day)
	_on_gold_changed(500, 0)

func _on_minute_changed(year: int, season: String, day: int, _minute: int) -> void:
	date_label.text = "%s %d, Y%d (%s)" % [season.capitalize(), day, year, TimeManager.weather_today]
	time_label.text = TimeManager.format_time()

func _on_gold_changed(new_gold: int, _delta: int) -> void:
	gold_label.text = "%dg" % new_gold
