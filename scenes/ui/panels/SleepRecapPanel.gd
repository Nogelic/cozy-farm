extends PanelContainer

signal closed

const CozyTheme = preload("res://scenes/ui/CozyTheme.gd")

var _list: VBoxContainer

func _ready() -> void:
	visible = false
	set_anchors_preset(Control.PRESET_CENTER)
	custom_minimum_size = Vector2(300, 210)
	offset_left = -150.0
	offset_top = -105.0
	offset_right = 150.0
	offset_bottom = 105.0
	var vbox := VBoxContainer.new()
	_list = VBoxContainer.new()
	vbox.add_child(_list)
	var ok_btn := Button.new()
	ok_btn.text = "Mulai Hari Baru"
	ok_btn.custom_minimum_size = Vector2(0, 40)
	ok_btn.pressed.connect(func():
		AudioManager.play_sfx_named("ui_click")
		visible = false
		closed.emit()
	)
	vbox.add_child(ok_btn)
	add_child(vbox)

func show_recap(total_gold: int, items: Array) -> void:
	for c in _list.get_children():
		c.queue_free()
	var header := Label.new()
	var season_str: String = TimeManager.season_label_id(TimeManager.get_season()) if is_instance_valid(TimeManager) else "Semi"
	var day_num: int = TimeManager.day if is_instance_valid(TimeManager) else 1
	header.text = "Rekap Penjualan — %s Hari %d" % [season_str, day_num]
	header.theme_type_variation = &"WoodLabel"
	header.add_theme_color_override("font_color", Color(0.97, 0.87, 0.52))
	_list.add_child(header)
	var forecast_lbl := Label.new()
	var w_tom: String = TimeManager.weather_label_id(TimeManager.weather_tomorrow) if is_instance_valid(TimeManager) else "Cerah"
	forecast_lbl.text = "Prakiraan Besok: %s" % w_tom
	forecast_lbl.add_theme_color_override("font_color", Color(0.70, 0.88, 1.0))
	_list.add_child(forecast_lbl)
	if items.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.theme_type_variation = &"WoodLabel"
		empty_lbl.text = "Tidak ada barang terjual semalam."
		_list.add_child(empty_lbl)
	else:
		var scroll := ScrollContainer.new()
		CozyTheme.configure_touch_scroll(scroll)
		scroll.custom_minimum_size = Vector2(280, 96)
		var item_box := VBoxContainer.new()
		item_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.add_child(item_box)
		for entry in items:
			var row := Label.new()
			row.theme_type_variation = &"WoodLabel"
			row.text = "• %s ×%d = +%dG" % [entry.get("name", "?"), entry.get("qty", 1), entry.get("subtotal", 0)]
			item_box.add_child(row)
		_list.add_child(scroll)
	var total_lbl := Label.new()
	total_lbl.text = "Total Pendapatan: +%dG" % total_gold
	total_lbl.add_theme_color_override("font_color", Color(0.55, 1.0, 0.55))
	_list.add_child(total_lbl)
	CozyTheme.animate_panel_open(self)
