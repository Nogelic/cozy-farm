extends PanelContainer

signal closed

var _list: VBoxContainer

func _ready() -> void:
	visible = false
	position = Vector2(180, 54)
	custom_minimum_size = Vector2(280, 210)
	var wrapper := VBoxContainer.new()
	var close_btn := Button.new()
	close_btn.text = "Tutup Tas (X)"
	close_btn.pressed.connect(func():
		visible = false
		closed.emit()
	)
	wrapper.add_child(close_btn)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(260, 175)
	_list = VBoxContainer.new()
	scroll.add_child(_list)
	wrapper.add_child(scroll)
	add_child(wrapper)

func rebuild() -> void:
	for c in _list.get_children():
		c.queue_free()
	var title := Label.new()
	title.text = "Isi Tas (Klik untuk jual 1)"
	_list.add_child(title)
	for i in range(InventoryManager.slots.size()):
		var slot: Dictionary = InventoryManager.slots[i]
		var item_id: String = slot.get("item_id", "")
		var qty: int = slot.get("qty", slot.get("quantity", 0))
		if item_id == "" or qty <= 0:
			continue
		var item_def := GameData.get_item(item_id)
		var q: int = slot.get("quality", 0)
		var q_tag: String = " ★★" if q == 2 else (" ★" if q == 1 else "")
		var base_price: int = item_def.get("sell_price", 0)
		var mult: float = 1.5 if q == 2 else (1.25 if q == 1 else 1.0)
		var sell_price: int = int(floor(base_price * mult))
		var btn := Button.new()
		if item_id.begins_with("tool_") or sell_price <= 0:
			btn.text = "%s%s x%d" % [item_def.get("name", item_id), q_tag, qty]
			btn.disabled = true
			_list.add_child(btn)
		else:
			var row := HBoxContainer.new()
			if item_def.get("edible", false):
				var eat_btn := Button.new()
				var energy: int = item_def.get("energy_restore", 0)
				eat_btn.text = "Makan %s%s (+%d⚡)" % [item_def.get("name", item_id), q_tag, energy]
				var e_idx := i
				eat_btn.pressed.connect(func():
					if InventoryManager.eat_item_at(e_idx):
						AudioManager.play_tone(540.0, 0.08, 0.15)
						rebuild())
				row.add_child(eat_btn)
			btn.text = "Jual %s%s x%d (+%dg)" % [item_def.get("name", item_id), q_tag, qty, sell_price]
			var idx := i
			btn.pressed.connect(func():
				if InventoryManager.remove_item_at(idx, 1):
					InventoryManager.add_gold(sell_price)
					AudioManager.play_sfx_named("coin")
					rebuild())
			row.add_child(btn)
			_list.add_child(row)
