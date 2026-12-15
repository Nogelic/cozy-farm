extends PanelContainer

signal closed

var _list: VBoxContainer

func _ready() -> void:
	visible = false
	set_anchors_preset(Control.PRESET_CENTER)
	custom_minimum_size = Vector2(340, 220)
	offset_left = -170.0
	offset_top = -110.0
	offset_right = 170.0
	offset_bottom = 110.0
	var wrapper := VBoxContainer.new()
	wrapper.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var top_row := HBoxContainer.new()
	var close_btn := Button.new()
	close_btn.text = "Tutup Tas (X)"
	close_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	close_btn.pressed.connect(func():
		visible = false
		closed.emit()
	)
	top_row.add_child(close_btn)
	var sort_btn := Button.new()
	sort_btn.text = "Rapikan"
	sort_btn.pressed.connect(_sort_inventory)
	top_row.add_child(sort_btn)
	wrapper.add_child(top_row)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(320, 175)
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)
	wrapper.add_child(scroll)
	add_child(wrapper)

func rebuild() -> void:
	for c in _list.get_children():
		c.queue_free()
	var title := Label.new()
	title.text = "Isi Tas (Jual 1 / Semua)"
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
		var quick_sell_price: int = maxi(1, int(floor(sell_price * 0.9)))
		var btn := Button.new()
		btn.add_theme_font_size_override("font_size", 10)
		if item_id.begins_with("tool_") or sell_price <= 0:
			var tool_row := HBoxContainer.new()
			tool_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			tool_row.add_child(ItemIconAtlas.create_icon_rect(item_id, 16))
			btn.text = "%s%s x%d" % [item_def.get("name", item_id), q_tag, qty]
			btn.disabled = true
			btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			tool_row.add_child(btn)
			if i >= 12:
				var tool_hb_btn := Button.new()
				tool_hb_btn.text = "Ke Hotbar"
				tool_hb_btn.add_theme_font_size_override("font_size", 10)
				var th_idx := i
				tool_hb_btn.pressed.connect(func(): _move_to_hotbar(th_idx))
				tool_row.add_child(tool_hb_btn)
			_list.add_child(tool_row)
		else:
			var item_box := VBoxContainer.new()
			item_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var row1 := HBoxContainer.new()
			row1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row1.add_child(ItemIconAtlas.create_icon_rect(item_id, 16))
			btn.text = "Jual %s%s x%d (+%dg)" % [item_def.get("name", item_id), q_tag, qty, quick_sell_price]
			btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var idx := i
			btn.pressed.connect(func(): _sell_from_slot(idx, item_id, q, quick_sell_price, false))
			row1.add_child(btn)
			if qty > 1:
				var sell_all_btn := Button.new()
				sell_all_btn.text = "Semua (+%dg)" % (quick_sell_price * qty)
				sell_all_btn.add_theme_font_size_override("font_size", 10)
				sell_all_btn.pressed.connect(func(): _sell_from_slot(idx, item_id, q, quick_sell_price, true))
				row1.add_child(sell_all_btn)
			item_box.add_child(row1)
			if item_def.get("edible", false) or i >= 12:
				var row2 := HBoxContainer.new()
				row2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				if item_def.get("edible", false):
					var eat_btn := Button.new()
					var energy: int = item_def.get("energy_restore", 0)
					eat_btn.text = "Makan %s%s (+%d⚡)" % [item_def.get("name", item_id), q_tag, energy]
					eat_btn.add_theme_font_size_override("font_size", 10)
					eat_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
					var e_idx := i
					eat_btn.pressed.connect(func():
						if InventoryManager.eat_item_at(e_idx):
							AudioManager.play_tone(540.0, 0.08, 0.15)
							rebuild())
					row2.add_child(eat_btn)
				if i >= 12:
					var hotbar_btn := Button.new()
					hotbar_btn.text = "Ke Hotbar"
					hotbar_btn.add_theme_font_size_override("font_size", 10)
					var h_idx := i
					hotbar_btn.pressed.connect(func(): _move_to_hotbar(h_idx))
					row2.add_child(hotbar_btn)
				item_box.add_child(row2)
			_list.add_child(item_box)

func _sell_from_slot(slot_index: int, expected_item_id: String, expected_quality: int, unit_price: int, sell_all: bool) -> void:
	if unit_price <= 0 or slot_index < 0 or slot_index >= InventoryManager.slots.size():
		return
	var slot: Dictionary = InventoryManager.slots[slot_index]
	if slot.is_empty() or str(slot.get("item_id", "")) != expected_item_id or int(slot.get("quality", 0)) != expected_quality:
		rebuild()
		return
	var qty: int = int(slot.get("qty", slot.get("quantity", 0)))
	var sell_qty: int = qty if sell_all else mini(1, qty)
	if sell_qty <= 0:
		rebuild()
		return
	if InventoryManager.remove_item_at(slot_index, sell_qty):
		InventoryManager.add_gold(unit_price * sell_qty)
		AudioManager.play_sfx_named("coin")
		rebuild()

func _move_to_hotbar(slot_index: int) -> void:
	if slot_index < 12 or slot_index >= InventoryManager.slots.size():
		return
	var max_hb: int = mini(InventoryManager.HOTBAR_SIZE, InventoryManager.slots.size()) - 1
	if max_hb < 0:
		return
	var target: int = clampi(InventoryManager.active_slot, 0, max_hb)
	var tmp: Dictionary = InventoryManager.slots[slot_index]
	InventoryManager.slots[slot_index] = InventoryManager.slots[target]
	InventoryManager.slots[target] = tmp
	EventBus.inventory_updated.emit()
	AudioManager.play_sfx_named("ui_click")
	rebuild()

func _sort_inventory() -> void:
	var merged: Array[Dictionary] = []
	for slot in InventoryManager.slots:
		if slot.is_empty():
			continue
		var item_id: String = str(slot.get("item_id", ""))
		var qty: int = int(slot.get("qty", slot.get("quantity", 0)))
		var q: int = int(slot.get("quality", 0))
		if item_id == "" or qty <= 0:
			continue
		var stack_max: int = int(GameData.get_item(item_id).get("stack_max", 99))
		for m in merged:
			if m["item_id"] == item_id and m["quality"] == q and m["qty"] < stack_max:
				var add: int = mini(stack_max - m["qty"], qty)
				m["qty"] += add
				qty -= add
				if qty <= 0:
					break
		while qty > 0:
			var chunk: int = mini(stack_max, qty)
			merged.append({ "item_id": item_id, "qty": chunk, "quality": q })
			qty -= chunk
	for i in range(InventoryManager.slots.size()):
		InventoryManager.slots[i] = merged[i] if i < merged.size() else {}
	AudioManager.play_sfx_named("ui_click")
	EventBus.inventory_updated.emit()
	EventBus.toast_requested.emit("Tas dirapikan!")
	rebuild()
