extends CanvasLayer

const SafeAreaHelper = preload("res://scenes/ui/SafeAreaHelper.gd")
const CozyTheme = preload("res://scenes/ui/CozyTheme.gd")

@onready var container: HBoxContainer = $HotbarContainer

var _buttons: Array[Button] = []
var _water_bars: Array[ProgressBar] = []
var _style_normal: StyleBox
var _style_active: StyleBox

func _ready() -> void:
	CozyTheme.apply_to_control(container)
	_style_normal = CozyTheme.get_slot_stylebox(false)
	_style_active = CozyTheme.get_slot_stylebox(true)

	for i in range(InventoryManager.HOTBAR_SIZE):
		var btn: Button = Button.new()
		btn.focus_mode = Control.FOCUS_NONE
		btn.custom_minimum_size = Vector2(36, 38)
		btn.add_theme_font_size_override("font_size", 9)
		btn.pressed.connect(func():
			AudioManager.play_sfx_named("ui_click")
			InventoryManager.set_active_slot(i))
		container.add_child(btn)
		_buttons.append(btn)
		var wbar := ProgressBar.new()
		wbar.name = "WaterBar"
		wbar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		wbar.show_percentage = false
		wbar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		wbar.offset_left = 3.0
		wbar.offset_right = -3.0
		wbar.offset_top = -5.0
		wbar.offset_bottom = -2.0
		wbar.visible = false
		var wbg := StyleBoxFlat.new()
		wbg.bg_color = Color(0.10, 0.12, 0.16, 0.85)
		wbg.set_corner_radius_all(1)
		wbar.add_theme_stylebox_override("background", wbg)
		var wfill := StyleBoxFlat.new()
		wfill.bg_color = Color(0.28, 0.74, 0.98, 1.0)
		wfill.set_corner_radius_all(1)
		wbar.add_theme_stylebox_override("fill", wfill)
		btn.add_child(wbar)
		_water_bars.append(wbar)

	EventBus.inventory_updated.connect(_refresh)
	EventBus.water_charge_changed.connect(func(_c: int, _m: int): _refresh())
	EventBus.active_hotbar_changed.connect(func(_idx): _refresh())
	_refresh()
	_apply_safe_area()
	if get_viewport() and not get_viewport().size_changed.is_connected(_apply_safe_area):
		get_viewport().size_changed.connect(_apply_safe_area)

func _apply_safe_area() -> void:
	if not is_inside_tree() or get_viewport() == null:
		return
	var m: Dictionary = SafeAreaHelper.get_viewport_safe_margins(get_viewport())
	apply_safe_area_margins(m)

func apply_safe_area_margins(m: Dictionary) -> void:
	if container == null:
		return
	var bottom_m: float = float(m.get("bottom", 0.0))
	container.offset_top = -44.0 - bottom_m
	container.offset_bottom = -6.0 - bottom_m

func _unhandled_input(event: InputEvent) -> void:
	if TimeManager.is_paused:
		return
	if event is InputEventKey:
		var ke: InputEventKey = event
		if not ke.pressed or ke.echo:
			return
		var code: Key = ke.keycode if ke.keycode != KEY_NONE else ke.physical_keycode
		var target_slot: int = -1
		if code >= KEY_1 and code <= KEY_9:
			target_slot = int(code) - int(KEY_1)
		elif code == KEY_0:
			target_slot = 9
		elif code == KEY_MINUS:
			target_slot = 10
		elif code == KEY_EQUAL:
			target_slot = 11
		if target_slot >= 0 and target_slot < InventoryManager.HOTBAR_SIZE:
			AudioManager.play_sfx_named("ui_click")
			InventoryManager.set_active_slot(target_slot)
			var vp_key: Viewport = get_viewport()
			if vp_key:
				vp_key.set_input_as_handled()
		return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if not mb.pressed:
			return
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			var prev_slot: int = (InventoryManager.active_slot - 1 + InventoryManager.HOTBAR_SIZE) % InventoryManager.HOTBAR_SIZE
			AudioManager.play_sfx_named("ui_click")
			InventoryManager.set_active_slot(prev_slot)
			var vp_up: Viewport = get_viewport()
			if vp_up:
				vp_up.set_input_as_handled()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			var next_slot: int = (InventoryManager.active_slot + 1) % InventoryManager.HOTBAR_SIZE
			AudioManager.play_sfx_named("ui_click")
			InventoryManager.set_active_slot(next_slot)
			var vp_down: Viewport = get_viewport()
			if vp_down:
				vp_down.set_input_as_handled()

func _refresh() -> void:
	for i in range(_buttons.size()):
		var item: Dictionary = InventoryManager.slots[i]
		var btn := _buttons[i]
		var wbar: ProgressBar = _water_bars[i] if i < _water_bars.size() else null
		var is_active: bool = (i == InventoryManager.active_slot)
		btn.add_theme_stylebox_override("normal", _style_active if is_active else _style_normal)
		if item.is_empty():
			btn.text = "-"
			btn.tooltip_text = ""
			btn.modulate = Color(1, 1, 1, 0.7)
			if wbar:
				wbar.visible = false
		else:
			var item_def: Dictionary = GameData.get_item(item["item_id"])
			var full_name: String = item_def.get("name", item["item_id"])
			var display: String = full_name.substr(0, 5)
			var q: int = item.get("quality", 0)
			var q_tag: String = "★★" if q == 2 else ("★" if q == 1 else "")
			var category: String = str(item_def.get("category", ""))
			if str(item["item_id"]).begins_with("tool_"):
				category = "tool"
			elif str(item["item_id"]).begins_with("seed_"):
				category = "seed"
			var kind: String = "Item"
			var tint: Color = Color(1.0, 0.90, 0.68)
			if category == "tool":
				kind = "Alat"
				tint = Color(0.78, 0.88, 1.0)
			elif category == "seed":
				kind = "Benih"
				tint = Color(0.72, 1.0, 0.78)
			btn.text = "%s%s\n%d" % [display, q_tag, item["qty"]]
			btn.tooltip_text = "%s: %s (%d)" % [kind, full_name, item["qty"]]
			btn.modulate = tint
			if wbar:
				if str(item["item_id"]) == "tool_watering_can":
					var w_cur: int = InventoryManager.get_watering_can_charge()
					var w_max: int = InventoryManager.get_watering_can_max()
					wbar.max_value = float(w_max)
					wbar.value = float(w_cur)
					wbar.visible = true
					btn.tooltip_text = "%s: %s (%d/%d)" % [kind, full_name, w_cur, w_max]
				else:
					wbar.visible = false
