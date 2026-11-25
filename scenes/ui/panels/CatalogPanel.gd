extends PanelContainer

signal closed

var _list: VBoxContainer

func _ready() -> void:
	visible = false
	position = Vector2(160, 54)
	custom_minimum_size = Vector2(320, 220)
	var wrapper := VBoxContainer.new()
	var close_btn := Button.new()
	close_btn.text = "Tutup Koleksi (X)"
	close_btn.pressed.connect(func():
		visible = false
		closed.emit()
	)
	wrapper.add_child(close_btn)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(300, 185)
	_list = VBoxContainer.new()
	scroll.add_child(_list)
	wrapper.add_child(scroll)
	add_child(wrapper)

func rebuild() -> void:
	for c in _list.get_children():
		c.queue_free()
	var total: int = GameData.items.size()
	var found: int = InventoryManager.discovered_items.size()
	var title := Label.new()
	title.text = "Koleksi Item (%d / %d)" % [found, total]
	_list.add_child(title)
	for item_id in GameData.items.keys():
		var item_def: Dictionary = GameData.items[item_id]
		var known: bool = InventoryManager.discovered_items.has(item_id)
		var lbl := Label.new()
		lbl.text = ("[✓] %s" % item_def.get("name", item_id)) if known else "[ ] ???"
		_list.add_child(lbl)
