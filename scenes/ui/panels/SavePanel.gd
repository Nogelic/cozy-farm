extends PanelContainer

signal closed
signal loaded

var _list: VBoxContainer
var _mute_btn: Button
var _haptic_btn: Button

func _enter_tree() -> void:
	if not AudioManager.audio_settings_changed.is_connected(sync_mute_button):
		AudioManager.audio_settings_changed.connect(sync_mute_button)

func _exit_tree() -> void:
	if AudioManager.audio_settings_changed.is_connected(sync_mute_button):
		AudioManager.audio_settings_changed.disconnect(sync_mute_button)

func sync_mute_button() -> void:
	if _mute_btn != null:
		_mute_btn.text = "Suara: Off" if AudioManager.muted else "Suara: On"
	if _haptic_btn != null:
		_haptic_btn.text = "Efek Dinamis: On" if AudioManager.screen_juice_enabled else "Efek Dinamis: Off"

func _ready() -> void:
	visible = false
	set_anchors_preset(Control.PRESET_CENTER)
	custom_minimum_size = Vector2(390, 224)
	offset_left = -195.0
	offset_top = -112.0
	offset_right = 195.0
	offset_bottom = 112.0
	var wrapper := VBoxContainer.new()
	wrapper.add_theme_constant_override("separation", 6)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 4)
	var title := Label.new()
	title.text = "Simpan / Muat Slot"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.theme_type_variation = &"WoodLabel"
	title.add_theme_color_override("font_color", Color(0.97, 0.87, 0.52))
	header.add_child(title)
	_mute_btn = Button.new()
	_mute_btn.name = "MuteButton"
	_mute_btn.custom_minimum_size = Vector2(68, 40)
	_mute_btn.pressed.connect(AudioManager.toggle_mute_and_save)
	header.add_child(_mute_btn)
	_haptic_btn = Button.new()
	_haptic_btn.name = "ScreenJuiceButton"
	_haptic_btn.custom_minimum_size = Vector2(106, 40)
	_haptic_btn.pressed.connect(AudioManager.toggle_screen_juice_and_save)
	header.add_child(_haptic_btn)
	sync_mute_button()
	var close_btn := Button.new()
	close_btn.text = "Tutup"
	close_btn.custom_minimum_size = Vector2(54, 40)
	close_btn.pressed.connect(func():
		visible = false
		closed.emit()
	)
	header.add_child(close_btn)
	wrapper.add_child(header)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 6)
	wrapper.add_child(_list)
	add_child(wrapper)

func rebuild() -> void:
	sync_mute_button()
	for c in _list.get_children():
		c.queue_free()
	for slot in [1, 2, 3]:
		var row := HBoxContainer.new()
		var info: Dictionary = SaveManager.get_slot_summary(slot)
		var lbl := Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.theme_type_variation = &"WoodLabel"
		if info.get("exists", false):
			var fn: String = str(info.get("farm_name", "Kebun"))
			lbl.text = "Slot %d (%s): Th %d %s Hr %d (%dG)" % [slot, fn, int(info.get("year", 1)), TimeManager.season_label_id(str(info.get("season", "spring"))), int(info.get("day", 1)), int(info.get("gold", 0))]
		elif info.get("corrupted", false):
			lbl.text = "Slot %d: Data Rusak!" % slot
		else:
			lbl.text = "Slot %d: Kosong" % slot
		row.add_child(lbl)
		var save_btn := Button.new()
		save_btn.text = "Simpan"
		save_btn.custom_minimum_size = Vector2(64, 40)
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
		load_btn.custom_minimum_size = Vector2(60, 40)
		load_btn.disabled = not info.get("exists", false)
		load_btn.pressed.connect(func():
			if not bool(SaveManager.get_slot_summary(slot).get("exists", false)):
				return
			var main_node := get_tree().current_scene
			if main_node != null:
				var mine_ctrl: Variant = main_node.get("mine_controller")
				if mine_ctrl != null and bool(mine_ctrl.get("active")):
					var ret_pos: Vector2 = main_node.get_mine_return_pos() if main_node.has_method("get_mine_return_pos") else Vector2.ZERO
					mine_ctrl.exit_mine(main_node.get("player"), ret_pos)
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
