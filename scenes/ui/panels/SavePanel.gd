extends PanelContainer

signal closed
signal loaded

var _list: VBoxContainer

func _ready() -> void:
	visible = false
	set_anchors_preset(Control.PRESET_CENTER)
	custom_minimum_size = Vector2(360, 210)
	offset_left = -180.0
	offset_top = -105.0
	offset_right = 180.0
	offset_bottom = 105.0
	var wrapper := VBoxContainer.new()
	var header := HBoxContainer.new()
	var title := Label.new()
	title.text = "Simpan / Muat Slot (1-3)"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var mute_btn := Button.new()
	mute_btn.text = "Suara: Off" if AudioManager.muted else "Suara: On"
	mute_btn.pressed.connect(func():
		AudioManager.set_muted(not AudioManager.muted)
		mute_btn.text = "Suara: Off" if AudioManager.muted else "Suara: On"
	)
	header.add_child(mute_btn)
	var close_btn := Button.new()
	close_btn.text = "Tutup"
	close_btn.pressed.connect(func():
		visible = false
		closed.emit()
	)
	header.add_child(close_btn)
	wrapper.add_child(header)
	_list = VBoxContainer.new()
	wrapper.add_child(_list)
	add_child(wrapper)

func rebuild() -> void:
	for c in _list.get_children():
		c.queue_free()
	for slot in [1, 2, 3]:
		var row := HBoxContainer.new()
		var info: Dictionary = SaveManager.get_slot_summary(slot)
		var lbl := Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if info.get("exists", false):
			var fn: String = str(info.get("farm_name", "Kebun"))
			lbl.text = "Slot %d (%s): Th %d %s Hr %d (%dG)" % [slot, fn, int(info.get("year", 1)), str(info.get("season", "spring")), int(info.get("day", 1)), int(info.get("gold", 0))]
		elif info.get("corrupted", false):
			lbl.text = "Slot %d: Data Rusak!" % slot
		else:
			lbl.text = "Slot %d: Kosong" % slot
		row.add_child(lbl)
		var save_btn := Button.new()
		save_btn.text = "Simpan"
		save_btn.pressed.connect(func():
			var main_node := get_tree().current_scene
			var ok: bool = false
			if main_node and main_node.has_method("_get_save_extra") and main_node.get("farm_tiles") and main_node.get("shipping_bin"):
				ok = SaveManager.save_game(main_node.farm_tiles.tiles, main_node.shipping_bin.queued_items, main_node._get_save_extra(), slot)
			else:
				ok = SaveManager.save_game({}, [], {}, slot)
			if ok:
				EventBus.toast_requested.emit("Slot %d tersimpan!" % slot)
			rebuild()
		)
		row.add_child(save_btn)
		var load_btn := Button.new()
		load_btn.text = "Muat"
		load_btn.disabled = not info.get("exists", false)
		load_btn.pressed.connect(func():
			if not bool(SaveManager.get_slot_summary(slot).get("exists", false)):
				return
			var main_node := get_tree().current_scene
			SaveManager.reset_all_managers(main_node)
			var parsed: Dictionary = SaveManager.load_game(slot)
			if not parsed.is_empty():
				if main_node and main_node.has_method("_apply_loaded_state"):
					main_node._apply_loaded_state(parsed)
				EventBus.toast_requested.emit("Slot %d dimuat!" % slot)
				visible = false
				loaded.emit()
		)
		row.add_child(load_btn)
		_list.add_child(row)
