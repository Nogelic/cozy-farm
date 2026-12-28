extends PanelContainer

signal closed

const CozyTheme = preload("res://scenes/ui/CozyTheme.gd")
const SafeAreaHelper = preload("res://scenes/ui/SafeAreaHelper.gd")

var _list: VBoxContainer

func _ready() -> void:
	visible = false
	CozyTheme.apply_to_control(self)
	custom_minimum_size = Vector2(260, 200)
	var wrapper := VBoxContainer.new()
	var header := HBoxContainer.new()
	var title := Label.new()
	title.text = "Elevator Tambang"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.theme_type_variation = &"WoodLabel"
	title.add_theme_color_override("font_color", Color(0.97, 0.87, 0.52))
	header.add_child(title)
	var close_btn := Button.new()
	close_btn.text = "Tutup"
	close_btn.custom_minimum_size = Vector2(68, 40)
	close_btn.pressed.connect(func():
		visible = false
		closed.emit()
	)
	header.add_child(close_btn)
	wrapper.add_child(header)
	var scroll := ScrollContainer.new()
	CozyTheme.configure_touch_scroll(scroll)
	scroll.custom_minimum_size = Vector2(240, 144)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)
	wrapper.add_child(scroll)
	add_child(wrapper)

func open_floors(max_floor: int, current_floor: int, on_select: Callable) -> void:
	for c in _list.get_children():
		c.queue_free()
	var clamped_max: int = clampi(max_floor, 1, 15)
	var floors: Array[int] = [1]
	for cp in [5, 10, 15]:
		if cp <= clamped_max:
			floors.append(cp)
	for fl in floors:
		var btn := Button.new()
		btn.text = "Lantai %d%s" % [fl, " (Saat ini)" if fl == current_floor else ""]
		btn.custom_minimum_size = Vector2(0, 40)
		btn.pressed.connect(func():
			visible = false
			closed.emit()
			on_select.call(fl)
		)
		_list.add_child(btn)
	if is_inside_tree() and get_viewport() != null:
		var m: Dictionary = SafeAreaHelper.get_viewport_safe_margins(get_viewport())
		SafeAreaHelper.center_panel_in_viewport(self, Vector2(260.0, 200.0), m, get_viewport().get_visible_rect().size)
	CozyTheme.animate_panel_open(self)
