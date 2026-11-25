extends CanvasLayer

@onready var panel: PanelContainer = $Panel
@onready var name_label: Label = $Panel/VBox/NameLabel
@onready var text_label: Label = $Panel/VBox/TextLabel

var _lines: Array = []
var _index: int = 0

func _ready() -> void:
	panel.visible = false
	EventBus.dialog_requested.connect(_on_dialog_requested)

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
	if not panel.visible:
		return
	if (event is InputEventScreenTouch and event.pressed) or (event is InputEventMouseButton and event.pressed):
		get_viewport().set_input_as_handled()
		_advance()

func _advance() -> void:
	_index += 1
	if _index >= _lines.size():
		panel.visible = false
		TimeManager.is_paused = false
	else:
		text_label.text = str(_lines[_index])
