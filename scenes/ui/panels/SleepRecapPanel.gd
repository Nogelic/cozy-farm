extends PanelContainer

signal closed

var _list: VBoxContainer

func _ready() -> void:
	visible = false
	position = Vector2(170, 70)
	custom_minimum_size = Vector2(300, 200)
	var vbox := VBoxContainer.new()
	_list = VBoxContainer.new()
	vbox.add_child(_list)
	var ok_btn := Button.new()
	ok_btn.text = "Mulai Hari Baru"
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
	header.text = "Rekap Penjualan Semalam (Hari %d)" % TimeManager.day
	_list.add_child(header)
	if items.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "Tidak ada barang terjual semalam."
		_list.add_child(empty_lbl)
	else:
		for entry in items:
			var row := Label.new()
			row.text = "- %s x%d : +%dg" % [entry.get("name", "?"), entry.get("qty", 1), entry.get("subtotal", 0)]
			_list.add_child(row)
	var total_lbl := Label.new()
	total_lbl.text = "Total Pendapatan: +%dg" % total_gold
	_list.add_child(total_lbl)
	visible = true
