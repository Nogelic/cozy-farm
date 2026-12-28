extends CanvasLayer

const SafeAreaHelper = preload("res://scenes/ui/SafeAreaHelper.gd")
const CozyTheme = preload("res://scenes/ui/CozyTheme.gd")

@onready var panel: PanelContainer = $Panel
@onready var name_label: Label = $Panel/VBox/NameLabel
@onready var text_label: Label = $Panel/VBox/TextLabel

var _lines: Array = []
var _index: int = 0

func _ready() -> void:
	CozyTheme.apply_to_control(panel)
	if name_label != null:
		name_label.theme_type_variation = &"WoodLabel"
		name_label.add_theme_color_override("font_color", Color(0.97, 0.87, 0.52))
	if text_label != null:
		text_label.theme_type_variation = &"WoodLabel"
	panel.visible = false
	EventBus.dialog_requested.connect(_on_dialog_requested)
	_apply_safe_area()
	if get_viewport() and not get_viewport().size_changed.is_connected(_apply_safe_area):
		get_viewport().size_changed.connect(_apply_safe_area)

func _apply_safe_area() -> void:
	if panel == null:
		return
	var m: Dictionary = SafeAreaHelper.get_viewport_safe_margins(get_viewport())
	var left_m: float = float(m.get("left", 0.0))
	var right_m: float = float(m.get("right", 0.0))
	var bottom_m: float = float(m.get("bottom", 0.0))
	panel.offset_left = 40.0 + left_m
	panel.offset_right = -40.0 - right_m
	panel.offset_bottom = -16.0 - bottom_m
	panel.offset_top = -100.0 - bottom_m

func _on_dialog_requested(npc_id: String, lines: Array) -> void:
	if lines.is_empty():
		return
	_lines = lines
	_index = 0
	var npc_def: Dictionary = GameData.get_npc(npc_id)
	name_label.text = npc_def.get("name", npc_id.replace("npc_", "").capitalize())
	text_label.text = str(_lines[0])
	panel.visible = true
	TimeManager.is_paused = true

func _input(event: InputEvent) -> void:
	if not visible or panel == null or not panel.visible:
		return
	if (event is InputEventScreenTouch and event.pressed) or (event is InputEventMouseButton and event.pressed):
		var vp_ptr: Viewport = get_viewport()
		if vp_ptr:
			vp_ptr.set_input_as_handled()
		_advance()
		return
	if event.is_action_pressed("ui_accept", false):
		var vp_acc: Viewport = get_viewport()
		if vp_acc:
			vp_acc.set_input_as_handled()
		_advance()
		return
	if event.is_action_pressed("ui_cancel", false):
		var vp_esc: Viewport = get_viewport()
		if vp_esc:
			vp_esc.set_input_as_handled()
		_close_dialog()
		return

func _find_hud() -> Node:
	if not is_inside_tree():
		return null
	var tree: SceneTree = get_tree()
	if tree and tree.current_scene:
		var scene_hud: Node = tree.current_scene.get_node_or_null("HUD")
		if scene_hud:
			return scene_hud
	var p: Node = get_parent()
	while p != null:
		var sibling_hud: Node = p.get_node_or_null("HUD")
		if sibling_hud:
			return sibling_hud
		p = p.get_parent()
	return null

func close_dialog() -> void:
	_close_dialog()

func _close_dialog() -> void:
	_index = _lines.size()
	panel.visible = false
	var hud: Node = _find_hud()
	if hud and hud.has_method("_sync_pause_state"):
		hud._sync_pause_state()
	else:
		TimeManager.is_paused = false

func _advance() -> void:
	_index += 1
	if _index >= _lines.size():
		_close_dialog()
	else:
		text_label.text = str(_lines[_index])
