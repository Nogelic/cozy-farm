extends CPUParticles2D

func _ready() -> void:
	name = "WeatherParticles"
	amount = 60
	lifetime = 1.2
	emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	emission_rect_extents = Vector2(240, 20)
	position = Vector2(0, -140)
	emitting = false

func apply_weather(weather: String) -> void:
	match weather:
		"rain", "storm":
			direction = Vector2(-0.2, 1.0)
			spread = 5.0
			initial_velocity_min = 180.0
			initial_velocity_max = 260.0
			scale_amount_min = 1.5
			scale_amount_max = 2.0
			color = Color(0.6, 0.8, 1.0, 0.7)
			emitting = true
		"snow":
			direction = Vector2(0.1, 1.0)
			spread = 25.0
			initial_velocity_min = 40.0
			initial_velocity_max = 75.0
			scale_amount_min = 2.0
			scale_amount_max = 3.5
			color = Color(0.95, 0.98, 1.0, 0.85)
			emitting = true
		"windy":
			direction = Vector2(1.0, 0.25)
			spread = 15.0
			initial_velocity_min = 90.0
			initial_velocity_max = 150.0
			scale_amount_min = 2.0
			scale_amount_max = 3.0
			color = Color(0.9, 0.6, 0.3, 0.8)
			emitting = true
		_:
			emitting = false
