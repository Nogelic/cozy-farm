extends CanvasLayer

@onready var container: HBoxContainer = $HotbarContainer

var _buttons: Array[Button] = []

func _ready() -> void:
	for i in range(InventoryManager.HOTBAR_SIZE):
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(36, 36)
		btn.pressed.connect(func(): InventoryManager.set_active_slot(i))
		container.add_child(btn)
		_buttons.append(btn)

	EventBus.inventory_updated.connect(_refresh)
	EventBus.active_hotbar_changed.connect(func(_idx): _refresh())
	_refresh()

func _refresh() -> void:
	for i in range(_buttons.size()):
		var item: Dictionary = InventoryManager.slots[i]
		var btn := _buttons[i]
		if item.is_empty():
			btn.text = "-"
		else:
			var short_name: String = item["item_id"].split("_")[-1].substr(0, 4)
			btn.text = "%s\n%d" % [short_name, item["qty"]]
		btn.modulate = Color(1, 0.9, 0.4) if i == InventoryManager.active_slot else Color(1, 1, 1)
