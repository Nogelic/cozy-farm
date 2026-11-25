extends PanelContainer

signal closed

var _list: VBoxContainer

func _ready() -> void:
	visible = false
	position = Vector2(180, 70)
	custom_minimum_size = Vector2(260, 190)
	var wrapper := VBoxContainer.new()
	var header := HBoxContainer.new()
	var title := Label.new()
	title.text = "Elevator Tambang"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close_btn := Button.new()
	close_btn.text = "Tutup"
	close_btn.pressed.connect(func():
		visible = false
		closed.emit()
	)
	header.add_child(close_btn)
	wrapper.add_child(header)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(240, 140)
	_list = VBoxContainer.new()
	scroll.add_child(_list)
	wrapper.add_child(scroll)
	add_child(wrapper)

func open_floors(max_floor: int, current_floor: int, on_select: Callable) -> void:
	for c in _list.get_children():
		c.queue_free()
	var floors: Array[int] = [1]
	var f: int = 5
	while f <= max_floor:
		floors.append(f)
		f += 5
	for fl in floors:
		var btn := Button.new()
		btn.text = "Lantai %d%s" % [fl, " (Saat ini)" if fl == current_floor else ""]
		btn.pressed.connect(func():
			visible = false
			closed.emit()
			on_select.call(fl)
		)
		_list.add_child(btn)
	visible = true
