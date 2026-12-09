extends CanvasModulate

const COLOR_NIGHT: Color = Color(0.44, 0.50, 0.74)
const COLOR_DAWN: Color = Color(1.0, 0.88, 0.76)
const COLOR_DAY: Color = Color(1.0, 1.0, 1.0)
const COLOR_DUSK: Color = Color(1.0, 0.74, 0.56)

func _ready() -> void:
	EventBus.minute_changed.connect(_on_minute_changed)
	_apply_for_minute(TimeManager.minute_of_day)

func _on_minute_changed(_year: int, _season: String, _day: int, minute: int) -> void:
	_apply_for_minute(minute)

func _apply_for_minute(minute: int) -> void:
	color = _color_for_minute(minute)

func _color_for_minute(minute: int) -> Color:
	var t: float = float(minute % 1440)
	if t < 300.0:
		return COLOR_NIGHT
	if t < 420.0:
		return COLOR_NIGHT.lerp(COLOR_DAWN, smoothstep(300.0, 420.0, t))
	if t < 1020.0:
		return COLOR_DAWN.lerp(COLOR_DAY, smoothstep(420.0, 540.0, t))
	if t < 1140.0:
		return COLOR_DAY.lerp(COLOR_DUSK, smoothstep(1020.0, 1140.0, t))
	if t < 1260.0:
		return COLOR_DUSK.lerp(COLOR_NIGHT, smoothstep(1140.0, 1260.0, t))
	return COLOR_NIGHT
