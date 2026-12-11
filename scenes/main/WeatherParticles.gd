extends CPUParticles2D

var _tex_rain: Texture2D
var _tex_snow: Texture2D
var _tex_leaf: Texture2D
var _tex_firefly: Texture2D

func _ready() -> void:
	name = "WeatherParticles"
	amount = 60
	lifetime = 1.2
	emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	emission_rect_extents = Vector2(240, 20)
	position = Vector2(0, -140)
	emitting = false
	if ResourceLoader.exists("res://assets/sprites/particle_rain.png"):
		_tex_rain = load("res://assets/sprites/particle_rain.png") as Texture2D
	if ResourceLoader.exists("res://assets/sprites/particle_snow.png"):
		_tex_snow = load("res://assets/sprites/particle_snow.png") as Texture2D
	if ResourceLoader.exists("res://assets/sprites/particle_leaf.png"):
		_tex_leaf = load("res://assets/sprites/particle_leaf.png") as Texture2D
	if ResourceLoader.exists("res://assets/sprites/particle_firefly.png"):
		_tex_firefly = load("res://assets/sprites/particle_firefly.png") as Texture2D

func apply_weather(weather: String) -> void:
	match weather:
		"rain", "storm":
			texture = _tex_rain
			position = Vector2(0, -140)
			emission_rect_extents = Vector2(240, 20)
			direction = Vector2(-0.2, 1.0)
			spread = 5.0
			initial_velocity_min = 180.0
			initial_velocity_max = 260.0
			scale_amount_min = 0.9
			scale_amount_max = 1.2
			color = Color(0.85, 0.95, 1.0, 0.85)
			emitting = true
		"snow":
			texture = _tex_snow
			position = Vector2(0, -140)
			emission_rect_extents = Vector2(240, 20)
			direction = Vector2(0.1, 1.0)
			spread = 25.0
			initial_velocity_min = 40.0
			initial_velocity_max = 75.0
			scale_amount_min = 0.7
			scale_amount_max = 1.2
			color = Color(0.95, 0.98, 1.0, 0.9)
			emitting = true
		"windy":
			texture = _tex_leaf
			position = Vector2(-180, -60)
			emission_rect_extents = Vector2(40, 120)
			direction = Vector2(1.0, 0.25)
			spread = 15.0
			initial_velocity_min = 70.0
			initial_velocity_max = 130.0
			scale_amount_min = 0.8
			scale_amount_max = 1.2
			color = Color(1.0, 0.88, 0.72, 0.85)
			emitting = true
		"fireflies":
			texture = _tex_firefly
			position = Vector2(0, 0)
			emission_rect_extents = Vector2(180, 110)
			direction = Vector2(0.0, -1.0)
			spread = 180.0
			initial_velocity_min = 6.0
			initial_velocity_max = 16.0
			scale_amount_min = 0.6
			scale_amount_max = 1.1
			color = Color(1.0, 0.95, 0.55, 0.85)
			emitting = true
		_:
			emitting = false
