extends Node2D

const TEX_GRASS_TUFT: Texture2D = preload("res://assets/sprites/grass_tuft.png")
const TEX_FLOWER_RED: Texture2D = preload("res://assets/sprites/flower_red.png")
const TEX_FLOWER_BLUE: Texture2D = preload("res://assets/sprites/flower_blue.png")
const TEX_ROCK: Texture2D = preload("res://assets/sprites/rock_small.png")
const TEX_BUSH: Texture2D = preload("res://assets/sprites/bush.png")

const SCATTER_SEED: int = 20260411
const SCATTER_RECT: Rect2 = Rect2(-370.0, -280.0, 740.0, 560.0)
const SPAWN_CLEAR_RADIUS: float = 72.0
const PROP_CLEAR_RADIUS: float = 26.0
const PROP_POINTS: PackedVector2Array = PackedVector2Array([
	Vector2(64, -48),
	Vector2(-64, -48),
	Vector2(112, 48),
	Vector2(-112, 48),
	Vector2(-112, -48),
	Vector2(112, -48),
	Vector2(80, 48),
])

func _ready() -> void:
	_scatter()

func _scatter() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = SCATTER_SEED
	_scatter_props(rng, TEX_GRASS_TUFT, 90, Vector2.ONE)
	_scatter_props(rng, TEX_FLOWER_RED, 12, Vector2.ONE)
	_scatter_props(rng, TEX_FLOWER_BLUE, 12, Vector2.ONE)
	_scatter_props(rng, TEX_ROCK, 10, Vector2.ONE)
	_scatter_props(rng, TEX_BUSH, 12, Vector2(1.25, 1.25))

func _scatter_props(rng: RandomNumberGenerator, tex: Texture2D, count: int, prop_scale: Vector2) -> void:
	var placed: int = 0
	var attempts: int = 0
	while placed < count and attempts < count * 20:
		attempts += 1
		var pos := Vector2(
			roundf(rng.randf_range(SCATTER_RECT.position.x, SCATTER_RECT.end.x)),
			roundf(rng.randf_range(SCATTER_RECT.position.y, SCATTER_RECT.end.y))
		)
		if not _is_clear(pos):
			continue
		var sprite := Sprite2D.new()
		sprite.texture = tex
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sprite.position = pos
		sprite.scale = prop_scale
		sprite.flip_h = rng.randf() < 0.5
		add_child(sprite)
		placed += 1

func _is_clear(pos: Vector2) -> bool:
	if pos.distance_to(Vector2.ZERO) < SPAWN_CLEAR_RADIUS:
		return false
	for point in PROP_POINTS:
		if pos.distance_to(point) < PROP_CLEAR_RADIUS:
			return false
	return true
