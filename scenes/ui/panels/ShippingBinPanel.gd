extends PanelContainer

signal closed

const CozyTheme = preload("res://scenes/ui/CozyTheme.gd")
const SafeAreaHelper = preload("res://scenes/ui/SafeAreaHelper.gd")

var _list: VBoxContainer
var _banner: Label
var _bin: Node

func _ready() -> void:
	visible = false
	set_anchors_preset(Control.PRESET_CENTER)
	custom_minimum_size = Vector2(340, 240)
	offset_left = -170.0
	offset_top = -120.0
	offset_right = 170.0
	offset_bottom = 120.0
	var wrapper := VBoxContainer.new()
	wrapper.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var top_row := HBoxContainer.new()
	var close_btn := Button.new()
	close_btn.text = "Tutup Kotak Jual (X)"
	close_btn.custom_minimum_size = Vector2(0, 40)
	close_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	close_btn.pressed.connect(func():
		visible = false
		closed.emit()
	)
	top_row.add_child(close_btn)
	wrapper.add_child(top_row)
	_banner = Label.new()
	_banner.theme_type_variation = &"WoodLabel"
	_banner.add_theme_font_size_override("font_size", 11)
	_banner.add_theme_color_override("font_color", Color(0.97, 0.87, 0.52))
	wrapper.add_child(_banner)
	var scroll := ScrollContainer.new()
	CozyTheme.configure_touch_scroll(scroll)
	scroll.custom_minimum_size = Vector2(320, 174)
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)
	wrapper.add_child(scroll)
	add_child(wrapper)

func open(bin: Node) -> void:
	_bin = bin
	rebuild()
	if is_inside_tree() and get_viewport() != null:
		var m: Dictionary = SafeAreaHelper.get_viewport_safe_margins(get_viewport())
		SafeAreaHelper.center_panel_in_viewport(self, Vector2(340.0, 240.0), m, get_viewport().get_visible_rect().size)
	CozyTheme.animate_panel_open(self)

static func unit_price(item_id: String, quality: int, price_override: int = 0) -> int:
	var item_def := GameData.get_item(item_id)
	if item_def.is_empty():
		return 0
	var sell_bonus: float = InventoryManager.get_sell_price_multiplier() if is_instance_valid(InventoryManager) else 1.0
	if price_override > 0:
		return int(floor(float(price_override) * sell_bonus))
	var base_price: int = item_def.get("sell_price", 0)
	var mult: float = 1.5 if quality == 2 else (1.25 if quality == 1 else 1.0)
	return int(floor(base_price * mult * sell_bonus))

func _get_queued_items() -> Array:
	if _bin == null:
		return []
	return _bin.get("queued_items")

func _estimate_queued_value() -> int:
	var total: int = 0
	for entry in _get_queued_items():
		var eid: String = str(entry.get("item_id", ""))
		var eqty: int = int(entry.get("qty", 0))
		var eq: int = int(entry.get("quality", 0))
		var eovr: int = maxi(0, int(entry.get("sell_price_override", 0)))
		total += unit_price(eid, eq, eovr) * eqty
	return total

func rebuild() -> void:
	for c in _list.get_children():
		c.queue_free()
	_banner.text = "Estimasi Cair Besok: +%dG" % _estimate_queued_value()
	var title := Label.new()
	title.text = "Kirim ke Kotak Jual (harga 100%)"
	title.theme_type_variation = &"WoodLabel"
	_list.add_child(title)
	var sellable_count: int = 0
	for i in range(InventoryManager.slots.size()):
		var slot: Dictionary = InventoryManager.slots[i]
		var item_id: String = slot.get("item_id", "")
		var qty: int = int(slot.get("qty", slot.get("quantity", 0)))
		if item_id == "" or qty <= 0:
			continue
		var item_def := GameData.get_item(item_id)
		var q: int = int(slot.get("quality", 0))
		var p_ovr: int = maxi(0, int(slot.get("sell_price_override", 0)))
		var q_tag: String = " ★★" if q == 2 else (" ★" if q == 1 else "")
		var price: int = unit_price(item_id, q, p_ovr)
		if item_id.begins_with("tool_") or price <= 0:
			continue
		sellable_count += 1
		var row := HBoxContainer.new()
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(ItemIconAtlas.create_icon_rect(item_id, 16))
		var lbl := Label.new()
		lbl.text = "%s%s x%d" % [item_def.get("name", item_id), q_tag, qty]
		lbl.theme_type_variation = &"WoodLabel"
		lbl.add_theme_font_size_override("font_size", 10)
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(lbl)
		var send1 := Button.new()
		send1.text = "Kirim 1 (+%dG)" % price
		send1.custom_minimum_size.y = 36.0
		send1.add_theme_font_size_override("font_size", 10)
		var idx1 := i
		send1.pressed.connect(func(): _ship_from_slot(idx1, item_id, q, price, false))
		row.add_child(send1)
		var send_all := Button.new()
		send_all.text = "Semua (+%dG)" % (price * qty)
		send_all.custom_minimum_size.y = 36.0
		send_all.add_theme_font_size_override("font_size", 10)
		var idx2 := i
		send_all.pressed.connect(func(): _ship_from_slot(idx2, item_id, q, price, true))
		row.add_child(send_all)
		_list.add_child(row)
	var queued: Array = _get_queued_items()
	if queued.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.name = "EmptyStateLabel"
		empty_lbl.text = "Kotak kirim kosong — taruh hasil panen untuk dijual besok pagi."
		empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty_lbl.theme_type_variation = &"WoodLabel"
		empty_lbl.add_theme_font_size_override("font_size", 10)
		_list.add_child(empty_lbl)
	elif not queued.is_empty():
		var q_title := Label.new()
		q_title.text = "Antrean di Kotak:"
		q_title.theme_type_variation = &"WoodLabel"
		q_title.add_theme_color_override("font_color", Color(0.97, 0.87, 0.52))
		_list.add_child(q_title)
		for qi in range(queued.size()):
			var entry: Dictionary = queued[qi]
			var eid: String = str(entry.get("item_id", ""))
			var eqty: int = int(entry.get("qty", 0))
			var eq: int = int(entry.get("quality", 0))
			var edef := GameData.get_item(eid)
			var eq_tag: String = " ★★" if eq == 2 else (" ★" if eq == 1 else "")
			var qrow := HBoxContainer.new()
			qrow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			qrow.add_child(ItemIconAtlas.create_icon_rect(eid, 16))
			var qlbl := Label.new()
			qlbl.text = "%s%s x%d" % [edef.get("name", eid), eq_tag, eqty]
			qlbl.theme_type_variation = &"WoodLabel"
			qlbl.add_theme_font_size_override("font_size", 10)
			qlbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			qrow.add_child(qlbl)
			var undo_btn := Button.new()
			undo_btn.text = "Ambil Kembali"
			undo_btn.custom_minimum_size.y = 36.0
			undo_btn.add_theme_font_size_override("font_size", 10)
			var qi2 := qi
			undo_btn.pressed.connect(func(): _take_back(qi2))
			qrow.add_child(undo_btn)
			_list.add_child(qrow)

func _ship_from_slot(slot_index: int, expected_item_id: String, expected_quality: int, unit_price_val: int, ship_all: bool) -> void:
	if unit_price_val <= 0 or slot_index < 0 or slot_index >= InventoryManager.slots.size():
		return
	var slot: Dictionary = InventoryManager.slots[slot_index]
	if slot.is_empty() or str(slot.get("item_id", "")) != expected_item_id or int(slot.get("quality", 0)) != expected_quality:
		rebuild()
		return
	var qty: int = int(slot.get("qty", slot.get("quantity", 0)))
	var ship_qty: int = qty if ship_all else mini(1, qty)
	if ship_qty <= 0:
		rebuild()
		return
	var p_ovr: int = maxi(0, int(slot.get("sell_price_override", 0)))
	if InventoryManager.remove_item_at(slot_index, ship_qty):
		InventoryManager.set_meta("daily_action_done", true)
		if p_ovr > 0:
			InventoryManager.set_meta("_pending_ship_price_override", p_ovr)
		EventBus.item_shipped.emit(expected_item_id, ship_qty, expected_quality)
		AudioManager.play_tone(580.0, 0.08, 0.16)
		EventBus.toast_requested.emit("Dikirim ke kotak: %s x%d" % [GameData.get_item(expected_item_id).get("name", expected_item_id), ship_qty])
		rebuild()

const QUEST_QUOTA: int = 2

func _total_queued_qty() -> int:
	var total: int = 0
	for entry in _get_queued_items():
		total += int(entry.get("qty", 0))
	return total

func _take_back(entry_index: int) -> void:
	var queued: Array = _get_queued_items()
	if entry_index < 0 or entry_index >= queued.size():
		return
	var entry: Dictionary = queued[entry_index]
	var eid: String = str(entry.get("item_id", ""))
	var eqty: int = int(entry.get("qty", 0))
	var eq: int = int(entry.get("quality", 0))
	var eovr: int = maxi(0, int(entry.get("sell_price_override", 0)))
	if eid == "" or eqty <= 0:
		return
	var take_qty: int = eqty
	if bool(InventoryManager.get_meta("quest_done", false)):
		var refundable: int = _total_queued_qty() - QUEST_QUOTA
		if refundable <= 0:
			EventBus.toast_requested.emit("Hadiah Quest Harian sudah cair — kuota 2 item tidak bisa diambil kembali.")
			return
		take_qty = mini(eqty, refundable)
	if not InventoryManager.can_add_item(eid, take_qty, eq, eovr):
		EventBus.toast_requested.emit("Tas penuh! Tidak bisa mengambil kembali.")
		return
	if take_qty >= eqty:
		queued.remove_at(entry_index)
	else:
		entry["qty"] = eqty - take_qty
	InventoryManager.add_item(eid, take_qty, eq, eovr)
	if not bool(InventoryManager.get_meta("quest_done", false)):
		var progress: int = int(InventoryManager.get_meta("quest_progress", 0))
		InventoryManager.set_meta("quest_progress", maxi(0, progress - take_qty))
		var hud: Node = get_parent()
		if hud and hud.has_method("refresh_quest_toast"):
			hud.refresh_quest_toast()
	AudioManager.play_sfx_named("ui_click")
	EventBus.toast_requested.emit("Diambil kembali: %s x%d" % [GameData.get_item(eid).get("name", eid), take_qty])
	rebuild()
