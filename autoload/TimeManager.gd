extends Node

const SEASONS: Array[String] = ["spring", "summer", "fall", "winter"]
const DAYS_PER_SEASON: int = 28
const FESTIVALS: Dictionary = {
	"spring_13": "Festival Telur",
	"summer_11": "Festival Luau",
	"fall_16": "Festival Panen Raya",
	"winter_25": "Pesta Bintang Salju",
}
const START_MINUTE: int = 360   # 06:00
const PASS_OUT_MINUTE: int = 1560 # 02:00 next day
const REAL_SECONDS_PER_TICK: float = 7.0
const IN_GAME_MINUTES_PER_TICK: int = 10

var year: int = 1
var season_index: int = 0
var day: int = 1
var minute_of_day: int = START_MINUTE
var weather_today: String = "sunny"
var weather_tomorrow: String = "sunny"
var is_paused: bool = false

var _accum: float = 0.0

func _process(delta: float) -> void:
	if is_paused:
		return
	_accum += minf(delta, 0.5)
	if _accum >= REAL_SECONDS_PER_TICK:
		_accum -= REAL_SECONDS_PER_TICK
		advance_minutes(IN_GAME_MINUTES_PER_TICK)

func advance_minutes(mins: int) -> void:
	minute_of_day += mins
	EventBus.minute_changed.emit(year, get_season(), day, minute_of_day)
	if minute_of_day >= PASS_OUT_MINUTE:
		if EventBus.passed_out_overnight.get_connections().size() > 0:
			EventBus.passed_out_overnight.emit()
		else:
			advance_day(true)

func advance_day(passed_out: bool = false) -> void:
	day += 1
	if day > DAYS_PER_SEASON:
		day = 1
		season_index = (season_index + 1) % SEASONS.size()
		if season_index == 0:
			year += 1

	minute_of_day = START_MINUTE
	_accum = 0.0
	weather_today = weather_tomorrow
	weather_tomorrow = _roll_weather(get_season())

	if passed_out:
		var fee: int = mini(50, int(InventoryManager.gold * 0.1))
		if fee > 0:
			InventoryManager.add_gold(-fee)
		if InventoryManager.house_level >= 3:
			InventoryManager.stamina = InventoryManager.max_stamina
		else:
			InventoryManager.stamina = maxi(1, InventoryManager.max_stamina / 2)
		EventBus.stamina_changed.emit(InventoryManager.stamina, InventoryManager.max_stamina)

	EventBus.day_started.emit(year, get_season(), day, weather_today)
	EventBus.minute_changed.emit(year, get_season(), day, minute_of_day)

func get_season() -> String:
	return SEASONS[season_index]

func reset_state() -> void:
	year = 1
	season_index = 0
	day = 1
	minute_of_day = START_MINUTE
	_accum = 0.0
	weather_today = "sunny"
	weather_tomorrow = "sunny"
	is_paused = false
	EventBus.minute_changed.emit(year, get_season(), day, minute_of_day)

static func season_label_id(season: String) -> String:
	match season.to_lower():
		"spring": return "Semi"
		"summer": return "Panas"
		"fall", "autumn": return "Gugur"
		"winter": return "Salju"
		_: return season.capitalize()

static func weather_label_id(weather: String) -> String:
	match weather.to_lower():
		"sunny", "clear": return "Cerah"
		"rain", "rainy": return "Hujan"
		"storm": return "Badai"
		"windy": return "Berangin"
		"snow": return "Salju"
		_: return weather.capitalize()

func is_end_of_season_festival() -> bool:
	return day == DAYS_PER_SEASON

func get_today_festival() -> String:
	if is_end_of_season_festival():
		return "Festival Panen %s" % season_label_id(get_season())
	var key: String = "%s_%d" % [get_season(), day]
	return str(FESTIVALS.get(key, ""))

func get_season_festivals(season: String = "") -> Array[String]:
	var target: String = (season if season != "" else get_season()).to_lower()
	var prefix: String = target + "_"
	var entries: Array[Dictionary] = []
	var has_harvest_day: bool = false
	for k in FESTIVALS.keys():
		if str(k).begins_with(prefix):
			var d_num: int = int(str(k).substr(prefix.length()))
			if d_num == DAYS_PER_SEASON:
				has_harvest_day = true
			entries.append({ "day": d_num, "label": "Hari %d: %s" % [d_num, str(FESTIVALS[k])] })
	if not has_harvest_day:
		entries.append({ "day": DAYS_PER_SEASON, "label": "Hari %d: Festival Panen %s" % [DAYS_PER_SEASON, season_label_id(target)] })
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["day"]) < int(b["day"]))
	var list: Array[String] = []
	for e in entries:
		list.append(str(e["label"]))
	return list

func format_time() -> String:
	var normalized: int = minute_of_day % 1440
	var hour24: int = normalized / 60
	var mins: int = normalized % 60
	var ampm: String = "AM" if hour24 < 12 else "PM"
	var hour12: int = hour24 % 12
	if hour12 == 0:
		hour12 = 12
	return "%02d:%02d %s" % [hour12, mins, ampm]

func _roll_weather(season: String) -> String:
	if year == 1 and season == "spring" and day <= 3:
		return "sunny"
	var r: float = randf()
	match season:
		"spring":
			return "sunny" if r < 0.65 else ("rain" if r < 0.95 else "storm")
		"summer":
			return "sunny" if r < 0.70 else ("rain" if r < 0.85 else "storm")
		"fall":
			return "sunny" if r < 0.60 else ("rain" if r < 0.90 else "windy")
		"winter":
			return "sunny" if r < 0.55 else "snow"
	return "sunny"
