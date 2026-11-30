extends PanelContainer

const LANDMARK_NODES: Array[String] = ["Bed", "ShopCounter", "PondSpot", "CoopSpot", "MineSpot"]

var _player_dot: ColorRect
var _player: Node2D
var _last_player_pos: Vector2 = Vector2(-1000.0, -1000.0)

func _ready() -> void:
	position = Vector2(560, 44)
	custom_minimum_size = Vector2(70, 56)
	var bg := ColorRect.new()
	bg.color = Color(0.12, 0.22, 0.14, 0.85)
	bg.custom_minimum_size = Vector2(66, 52)
	add_child(bg)
	for node_name in LANDMARK_NODES:
		var anchor: Node2D = _find_node(node_name) as Node2D
		if anchor == null:
			continue
		var dot := ColorRect.new()
		dot.color = _landmark_color(node_name)
		dot.size = Vector2(3, 3)
		dot.set_meta("landmark", node_name)
		dot.position = _minimap_pos(anchor.global_position)
		bg.add_child(dot)
	_player_dot = ColorRect.new()
	_player_dot.color = Color(1.0, 0.95, 0.3)
	_player_dot.size = Vector2(4, 4)
	bg.add_child(_player_dot)

func _process(_delta: float) -> void:
	if _player_dot == null or not is_inside_tree() or TimeManager.is_paused:
		return
	if _player == null or not is_instance_valid(_player):
		_player = _find_node("Player") as Node2D
	if _player == null:
		return
	var p: Vector2 = _minimap_pos(_player.global_position)
	if p.distance_squared_to(_last_player_pos) < 1.0:
		return
	_last_player_pos = p
	_player_dot.position = p

func _find_node(node_name: String) -> Node:
	var tree: SceneTree = get_tree()
	var scene: Node = tree.current_scene if tree != null else null
	if scene != null:
		var found: Node = scene.get_node_or_null(node_name)
		if found != null:
			return found
	var cur: Node = get_parent()
	while cur != null:
		var n: Node = cur.get_node_or_null(node_name)
		if n != null:
			return n
		cur = cur.get_parent()
	return null

func _minimap_pos(world_pos: Vector2) -> Vector2:
	var nx: float = clampf((world_pos.x + 400.0) / 800.0, 0.0, 1.0)
	var ny: float = clampf((world_pos.y + 400.0) / 800.0, 0.0, 1.0)
	return Vector2(nx * 60.0, ny * 46.0)

func _landmark_color(node_name: String) -> Color:
	match node_name:
		"Bed":
			return Color(0.95, 0.55, 0.35)
		"ShopCounter":
			return Color(0.35, 0.85, 0.55)
		"PondSpot":
			return Color(0.35, 0.65, 1.0)
		"CoopSpot":
			return Color(0.95, 0.75, 0.35)
		"MineSpot":
			return Color(0.75, 0.55, 0.95)
	return Color(1.0, 1.0, 1.0)
