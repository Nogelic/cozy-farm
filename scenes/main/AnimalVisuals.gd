extends Node2D

const TEX_CHICKEN: Texture2D = preload("res://assets/sprites/chicken.png")
const TEX_COW: Texture2D = preload("res://assets/sprites/cow.png")
const TEX_SPIRIT_FOX: Texture2D = preload("res://assets/sprites/spirit_fox.png")
const TEX_SLIME: Texture2D = preload("res://assets/sprites/slime.png")

const TEX_BY_TYPE: Dictionary = {
	"chicken": TEX_CHICKEN,
	"cow": TEX_COW,
	"spirit_fox": TEX_SPIRIT_FOX,
	"slime": TEX_SLIME,
}

const COOP_ORIGIN: Vector2 = Vector2(-112.0, -48.0)
const PEN_SLOTS: Array[Vector2] = [
	Vector2(-34.0, 16.0),
	Vector2(-14.0, 24.0),
	Vector2(8.0, 24.0),
	Vector2(28.0, 16.0),
	Vector2(-40.0, 34.0),
	Vector2(-18.0, 42.0),
	Vector2(6.0, 42.0),
	Vector2(30.0, 34.0),
]

var _sprites: Array[Sprite2D] = []
var _phases: Array[float] = []
var _bases: Array[Vector2] = []
var _time: float = 0.0
var _synced_count: int = -1

func _ready() -> void:
	y_sort_enabled = true

func _process(delta: float) -> void:
	_time += delta
	var animal_manager: Node = get_node_or_null("../AnimalManager")
	if animal_manager == null:
		return
	var animals: Array = animal_manager.animals
	if animals.size() != _synced_count:
		_rebuild(animals)
	for i in range(_sprites.size()):
		var sprite: Sprite2D = _sprites[i]
		var bob: float = sin(_time * 2.2 + _phases[i]) * 1.2
		sprite.position = _bases[i] + Vector2(0.0, bob)

func _rebuild(animals: Array) -> void:
	_synced_count = animals.size()
	for sprite in _sprites:
		sprite.queue_free()
	_sprites.clear()
	_phases.clear()
	_bases.clear()
	for i in range(animals.size()):
		var animal: Dictionary = animals[i]
		var tex: Texture2D = TEX_BY_TYPE.get(str(animal.get("type", "chicken")), TEX_CHICKEN)
		var slot: Vector2 = PEN_SLOTS[i % PEN_SLOTS.size()]
		var sprite := Sprite2D.new()
		sprite.texture = tex
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sprite.flip_h = i % 2 == 1
		var base: Vector2 = COOP_ORIGIN + slot
		sprite.position = base
		add_child(sprite)
		_sprites.append(sprite)
		_bases.append(base)
		_phases.append(float(i) * 1.37)
