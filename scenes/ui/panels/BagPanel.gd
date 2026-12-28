extends PanelContainer

signal closed

const CozyTheme = preload("res://scenes/ui/CozyTheme.gd")

var _list: VBoxContainer
var _confirm_panel: PanelContainer
var _confirm_label: Label
var _pending_sell: Dictionary = {}

func _ready() -> void:
	visible = false
	set_anchors_preset(Control.PRESET_CENTER)
	custom_minimum_size = Vector2(340, 226)
	offset_left = -170.0
	offset_top = -113.0
	offset_right = 170.0
	offset_bottom = 113.0
	var wrapper := VBoxContainer.new()
	wrapper.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var top_row := HBoxContainer.new()
	var close_btn := Button.new()
	close_btn.text = "Tutup Tas (X)"
	close_btn.custom_minimum_size = Vector2(0, 40)
	close_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	close_btn.pressed.connect(func():
		_reset_confirm_state()
		visible = false
		closed.emit()
	)
	top_row.add_child(close_btn)
	var sort_btn := Button.new()
	sort_btn.text = "Rapikan"
	sort_btn.custom_minimum_size = Vector2(78, 40)
	sort_btn.pressed.connect(_sort_inventory)
	top_row.add_child(sort_btn)
	wrapper.add_child(top_row)
	var scroll := ScrollContainer.new()
	CozyTheme.configure_touch_scroll(scroll)
	scroll.custom_minimum_size = Vector2(320, 170)
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)
	wrapper.add_child(scroll)
	add_child(wrapper)
	_setup_confirm_panel()
	visibility_changed.connect(_on_visibility_changed)

func _on_visibility_changed() -> void:
	if not visible:
		_reset_confirm_state()

func _reset_confirm_state() -> void:
	_pending_sell.clear()
	if _confirm_panel != null:
		_confirm_panel.visible = false

func _setup_confirm_panel() -> void:
	_confirm_panel = PanelContainer.new()
	_confirm_panel.name = "SellConfirmPanel"
	_confirm_panel.visible = false
	_confirm_panel.set_anchors_preset(Control.PRESET_CENTER)
	_confirm_panel.custom_minimum_size = Vector2(260, 100)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.14, 0.10, 0.07, 0.96)
	sb.border_color = Color(0.90, 0.65, 0.30, 0.95)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(10)
	_confirm_panel.add_theme_stylebox_override("panel", sb)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	_confirm_label = Label.new()
	_confirm_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_confirm_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_confirm_label.add_theme_font_size_override("font_size", 10)
	_confirm_label.add_theme_color_override("font_color", Color(0.99, 0.96, 0.88))
	vb.add_child(_confirm_label)
	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 10)
	var yes_btn := Button.new()
	yes_btn.name = "ConfirmSellButton"
	yes_btn.text = "Ya, Jual"
	yes_btn.custom_minimum_size = Vector2(88, 40)
	yes_btn.add_theme_font_size_override("font_size", 10)
	yes_btn.pressed.connect(_on_confirm_sell_yes)
	hb.add_child(yes_btn)
	var no_btn := Button.new()
	no_btn.name = "CancelSellButton"
	no_btn.text = "Batal"
	no_btn.custom_minimum_size = Vector2(82, 40)
	no_btn.add_theme_font_size_override("font_size", 10)
	no_btn.pressed.connect(func():
		_reset_confirm_state()
	)
	hb.add_child(no_btn)
	vb.add_child(hb)
	_confirm_panel.add_child(vb)
	add_child(_confirm_panel)

func _on_confirm_sell_yes() -> void:
	if _confirm_panel:
		_confirm_panel.visible = false
	if _pending_sell.is_empty():
		return
	var p: Dictionary = _pending_sell.duplicate()
	_pending_sell.clear()
	_sell_from_slot(
		int(p.get("slot_index", -1)),
		str(p.get("item_id", "")),
		int(p.get("quality", 0)),
		int(p.get("unit_price", 0)),
		bool(p.get("sell_all", false)),
		true
	)

static func needs_sell_confirmation(item_id: String, quality: int, unit_price: int, sell_qty: int) -> bool:
	if quality > 0:
		return true
	if item_id.begins_with("gem_") or item_id.begins_with("bar_"):
		return true
	return (unit_price * sell_qty) >= 50

func rebuild() -> void:
	for c in _list.get_children():
		c.queue_free()
	var title := Label.new()
	title.text = "Isi Tas (Jual 1 / Semua)"
	title.theme_type_variation = &"WoodLabel"
	title.add_theme_color_override("font_color", Color(0.97, 0.87, 0.52))
	_list.add_child(title)
	var shown_any: bool = false
	for i in range(InventoryManager.slots.size()):
		var slot: Dictionary = InventoryManager.slots[i]
		var item_id: String = slot.get("item_id", "")
		var qty: int = slot.get("qty", slot.get("quantity", 0))
		if item_id == "" or qty <= 0:
			continue
		shown_any = true
		var item_def := GameData.get_item(item_id)
		var q: int = slot.get("quality", 0)
		var q_tag: String = " ★★" if q == 2 else (" ★" if q == 1 else "")
		var sell_bonus: float = InventoryManager.get_sell_price_multiplier() if is_instance_valid(InventoryManager) else 1.0
		var price_ovr: int = maxi(0, int(slot.get("sell_price_override", 0)))
		var sell_price: int = 0
		if price_ovr > 0:
			sell_price = int(floor(float(price_ovr) * sell_bonus))
		else:
			var base_price: int = item_def.get("sell_price", 0)
			var mult: float = 1.5 if q == 2 else (1.25 if q == 1 else 1.0)
			sell_price = int(floor(base_price * mult * sell_bonus))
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
			btn.text = "Jual %s%s x%d (+%dG)" % [item_def.get("name", item_id), q_tag, qty, quick_sell_price]
			btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var idx := i
			btn.pressed.connect(func(): _sell_from_slot(idx, item_id, q, quick_sell_price, false))
			row1.add_child(btn)
			if qty > 1:
				var sell_all_btn := Button.new()
				sell_all_btn.text = "Semua (+%dG)" % (quick_sell_price * qty)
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
	if not shown_any:
		var empty_lbl := Label.new()
		empty_lbl.name = "EmptyStateLabel"
		empty_lbl.text = "Tas masih kosong — cangkul, tanam, atau panen di kebun!"
		empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty_lbl.theme_type_variation = &"WoodLabel"
		empty_lbl.add_theme_font_size_override("font_size", 10)
		_list.add_child(empty_lbl)

func _sell_from_slot(slot_index: int, expected_item_id: String, expected_quality: int, unit_price: int, sell_all: bool, confirmed: bool = false) -> void:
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
	if not confirmed and needs_sell_confirmation(expected_item_id, expected_quality, unit_price, sell_qty):
		_pending_sell = {
			"slot_index": slot_index,
			"item_id": expected_item_id,
			"quality": expected_quality,
			"unit_price": unit_price,
			"sell_all": sell_all,
		}
		if _confirm_label and _confirm_panel:
			var item_name: String = str(GameData.get_item(expected_item_id).get("name", expected_item_id))
			var q_tag: String = " ★★" if expected_quality == 2 else (" ★" if expected_quality == 1 else "")
			_confirm_label.text = "Yakin jual %s%s x%d (+%dG)?" % [item_name, q_tag, sell_qty, unit_price * sell_qty]
			_confirm_panel.visible = true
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
	var pinned_indices: Dictionary = {}
	var merged: Array[Dictionary] = []
	for i in range(InventoryManager.slots.size()):
		var slot: Dictionary = InventoryManager.slots[i]
		if slot.is_empty():
			continue
		var item_id: String = str(slot.get("item_id", ""))
		var qty: int = int(slot.get("qty", slot.get("quantity", 0)))
		var q: int = int(slot.get("quality", 0))
		if item_id == "" or qty <= 0:
			continue
		if i < 6 and item_id.begins_with("tool_"):
			pinned_indices[i] = true
			continue
		var stack_max: int = int(GameData.get_item(item_id).get("stack_max", 99))
		var p_ovr: int = maxi(0, int(slot.get("sell_price_override", 0)))
		for m in merged:
			if m["item_id"] == item_id and m["quality"] == q and int(m.get("sell_price_override", 0)) == p_ovr and m["qty"] < stack_max:
				var add: int = mini(stack_max - m["qty"], qty)
				m["qty"] += add
				qty -= add
				if qty <= 0:
					break
		while qty > 0:
			var chunk: int = mini(stack_max, qty)
			var entry: Dictionary = { "item_id": item_id, "qty": chunk, "quality": q }
			if p_ovr > 0:
				entry["sell_price_override"] = p_ovr
			merged.append(entry)
			qty -= chunk
	var m_idx: int = 0
	for i in range(InventoryManager.slots.size()):
		if pinned_indices.has(i):
			continue
		if m_idx < merged.size():
			InventoryManager.slots[i] = merged[m_idx]
			m_idx += 1
		else:
			InventoryManager.slots[i] = {}
	AudioManager.play_sfx_named("ui_click")
	EventBus.inventory_updated.emit()
	EventBus.toast_requested.emit("Tas dirapikan!")
	rebuild()
