extends PanelContainer

signal closed
signal loaded

var _list: VBoxContainer

func _ready() -> void:
	visible = false
	position = Vector2(130, 56)
	custom_minimum_size = Vector2(360, 210)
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
			lbl.text = "Slot %d: Th %d %s Hr %d (%dG)" % [slot, int(info.get("year", 1)), str(info.get("season", "spring")), int(info.get("day", 1)), int(info.get("gold", 0))]
		else:
			lbl.text = "Slot %d: Kosong" % slot
		row.add_child(lbl)
		var save_btn := Button.new()
		save_btn.text = "Simpan"
		save_btn.pressed.connect(func():
			SaveManager.save_game(slot)
			rebuild()
		)
		row.add_child(save_btn)
		var load_btn := Button.new()
		load_btn.text = "Muat"
		load_btn.disabled = not info.get("exists", false)
		load_btn.pressed.connect(func():
			if SaveManager.load_game(slot):
				visible = false
				loaded.emit()
		)
		row.add_child(load_btn)
		_list.add_child(row)
