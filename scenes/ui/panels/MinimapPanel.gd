extends PanelContainer

var _player_dot: ColorRect

func _ready() -> void:
	position = Vector2(560, 44)
	custom_minimum_size = Vector2(70, 56)
	var bg := ColorRect.new()
	bg.color = Color(0.12, 0.22, 0.14, 0.85)
	bg.custom_minimum_size = Vector2(66, 52)
	add_child(bg)
	_player_dot = ColorRect.new()
	_player_dot.color = Color(1.0, 0.95, 0.3)
	_player_dot.size = Vector2(4, 4)
	bg.add_child(_player_dot)

func _process(_delta: float) -> void:
	if _player_dot == null or not is_inside_tree():
		return
	var tree: SceneTree = get_tree()
	var scene: Node = tree.current_scene if tree else null
	var player: Node2D = scene.get_node_or_null("Player") as Node2D if scene else null
	if player:
		var nx: float = clampf((player.global_position.x + 400.0) / 800.0, 0.0, 1.0)
		var ny: float = clampf((player.global_position.y + 400.0) / 800.0, 0.0, 1.0)
		_player_dot.position = Vector2(nx * 60.0, ny * 46.0)
