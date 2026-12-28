extends CanvasLayer

const SafeAreaHelper = preload("res://scenes/ui/SafeAreaHelper.gd")
const CozyTheme = preload("res://scenes/ui/CozyTheme.gd")

@onready var container: HBoxContainer = $HotbarContainer

var _buttons: Array[Button] = []
var _icon_rects: Array[TextureRect] = []
var _qty_labels: Array[Label] = []
var _qual_labels: Array[Label] = []
var _water_bars: Array[ProgressBar] = []
var _selected_label: Label
var _style_normal: StyleBox
var _style_active: StyleBox

func _ready() -> void:
	CozyTheme.apply_to_control(container)
	_style_normal = CozyTheme.get_slot_stylebox(false)
	_style_active = CozyTheme.get_slot_stylebox(true)

	for i in range(InventoryManager.HOTBAR_SIZE):
		var btn: Button = Button.new()
		btn.focus_mode = Control.FOCUS_NONE
		btn.custom_minimum_size = Vector2(40, 40)
		btn.add_theme_font_size_override("font_size", 9)
		btn.pressed.connect(func():
			AudioManager.play_sfx_named("ui_click")
			InventoryManager.set_active_slot(i))
		container.add_child(btn)
		_buttons.append(btn)

		var icon_rect := TextureRect.new()
		icon_rect.name = "SlotIcon"
		icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon_rect.custom_minimum_size = Vector2(16, 16)
		icon_rect.set_anchors_preset(Control.PRESET_CENTER)
		icon_rect.offset_left = -8.0
		icon_rect.offset_top = -9.0
		icon_rect.offset_right = 8.0
		icon_rect.offset_bottom = 7.0
		icon_rect.visible = false
		btn.add_child(icon_rect)
		_icon_rects.append(icon_rect)

		var qual_lbl := Label.new()
		qual_lbl.name = "QualityLabel"
		qual_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		qual_lbl.set_anchors_preset(Control.PRESET_TOP_LEFT)
		qual_lbl.offset_left = 2.0
		qual_lbl.offset_top = 0.0
		qual_lbl.offset_right = 20.0
		qual_lbl.offset_bottom = 11.0
		qual_lbl.add_theme_font_size_override("font_size", 7)
		qual_lbl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.25))
		qual_lbl.add_theme_color_override("font_outline_color", Color(0.14, 0.08, 0.03, 0.95))
		qual_lbl.add_theme_constant_override("outline_size", 2)
		qual_lbl.visible = false
		btn.add_child(qual_lbl)
		_qual_labels.append(qual_lbl)

		var qty_lbl := Label.new()
		qty_lbl.name = "QtyLabel"
		qty_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		qty_lbl.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		qty_lbl.offset_left = -30.0
		qty_lbl.offset_top = -13.0
		qty_lbl.offset_right = -2.0
		qty_lbl.offset_bottom = -1.0
		qty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		qty_lbl.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		qty_lbl.add_theme_font_size_override("font_size", 8)
		qty_lbl.add_theme_color_override("font_color", Color(1.0, 0.98, 0.90))
		qty_lbl.add_theme_color_override("font_outline_color", Color(0.12, 0.08, 0.04, 0.95))
		qty_lbl.add_theme_constant_override("outline_size", 2)
		qty_lbl.visible = false
		btn.add_child(qty_lbl)
		_qty_labels.append(qty_lbl)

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

	_selected_label = Label.new()
	_selected_label.name = "SelectedItemLabel"
	_selected_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_selected_label.anchor_left = 0.5
	_selected_label.anchor_top = 1.0
	_selected_label.anchor_right = 0.5
	_selected_label.anchor_bottom = 1.0
	_selected_label.offset_left = -153.0
	_selected_label.offset_top = -63.0
	_selected_label.offset_right = 87.0
	_selected_label.offset_bottom = -47.0
	_selected_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_selected_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_selected_label.add_theme_font_size_override("font_size", 10)
	_selected_label.add_theme_color_override("font_color", Color(1.0, 0.96, 0.84))
	_selected_label.add_theme_color_override("font_outline_color", Color(0.14, 0.08, 0.03, 0.95))
	_selected_label.add_theme_constant_override("outline_size", 2)
	var sel_sb := StyleBoxFlat.new()
	sel_sb.bg_color = Color(0.13, 0.09, 0.06, 0.82)
	sel_sb.border_color = Color(0.68, 0.52, 0.30, 0.85)
	sel_sb.set_border_width_all(1)
	sel_sb.set_corner_radius_all(4)
	sel_sb.content_margin_left = 6.0
	sel_sb.content_margin_right = 6.0
	sel_sb.content_margin_top = 1.0
	sel_sb.content_margin_bottom = 1.0
	_selected_label.add_theme_stylebox_override("normal", sel_sb)
	_selected_label.visible = false
	add_child(_selected_label)

	EventBus.inventory_updated.connect(_refresh)
	EventBus.water_charge_changed.connect(_on_water_charge_changed)
	EventBus.active_hotbar_changed.connect(_on_active_hotbar_changed)
	_refresh()
	_apply_safe_area()
	if get_viewport() and not get_viewport().size_changed.is_connected(_apply_safe_area):
		get_viewport().size_changed.connect(_apply_safe_area)

func _exit_tree() -> void:
	if EventBus.inventory_updated.is_connected(_refresh):
		EventBus.inventory_updated.disconnect(_refresh)
	if EventBus.water_charge_changed.is_connected(_on_water_charge_changed):
		EventBus.water_charge_changed.disconnect(_on_water_charge_changed)
	if EventBus.active_hotbar_changed.is_connected(_on_active_hotbar_changed):
		EventBus.active_hotbar_changed.disconnect(_on_active_hotbar_changed)
	var vp: Viewport = get_viewport()
	if vp != null and vp.size_changed.is_connected(_apply_safe_area):
		vp.size_changed.disconnect(_apply_safe_area)

func _on_water_charge_changed(_c: int, _m: int) -> void:
	_refresh()

func _on_active_hotbar_changed(_idx: int) -> void:
	_refresh()

func _apply_safe_area() -> void:
	if not is_inside_tree() or get_viewport() == null:
		return
	var m: Dictionary = SafeAreaHelper.get_viewport_safe_margins(get_viewport())
	apply_safe_area_margins(m)

func apply_safe_area_margins(m: Dictionary) -> void:
	if container == null:
		return
	var left_m: float = float(m.get("left", 0.0))
	var right_m: float = float(m.get("right", 0.0))
	var bottom_m: float = float(m.get("bottom", 0.0))
	var vp_w: float = get_viewport().get_visible_rect().size.x if (is_inside_tree() and get_viewport() != null) else 640.0
	var shift_x: float = (left_m - right_m) * 0.5
	var desired_left: float = -284.0 + shift_x
	var desired_right: float = 218.0 + shift_x
	var min_left_offset: float = left_m - vp_w * 0.5
	var max_right_offset: float = vp_w * 0.5 - right_m
	if desired_left < min_left_offset:
		var push_r: float = min_left_offset - desired_left
		desired_left += push_r
		desired_right += push_r
	if desired_right > max_right_offset:
		var push_l: float = desired_right - max_right_offset
		desired_left -= push_l
		desired_right -= push_l
	container.offset_left = desired_left
	container.offset_right = desired_right
	container.offset_top = -46.0 - bottom_m
	container.offset_bottom = -6.0 - bottom_m
	if _selected_label != null:
		_selected_label.offset_left = desired_left + 131.0
		_selected_label.offset_right = desired_left + 371.0
		_selected_label.offset_top = -66.0 - bottom_m
		_selected_label.offset_bottom = -50.0 - bottom_m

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
		var icon_rect: TextureRect = _icon_rects[i] if i < _icon_rects.size() else null
		var qty_lbl: Label = _qty_labels[i] if i < _qty_labels.size() else null
		var qual_lbl: Label = _qual_labels[i] if i < _qual_labels.size() else null
		var wbar: ProgressBar = _water_bars[i] if i < _water_bars.size() else null
		var is_active: bool = (i == InventoryManager.active_slot)
		btn.add_theme_stylebox_override("normal", _style_active if is_active else _style_normal)
		if item.is_empty():
			btn.text = "-"
			btn.tooltip_text = ""
			btn.modulate = Color(1, 1, 1, 0.7)
			if icon_rect:
				icon_rect.texture = null
				icon_rect.visible = false
			if qty_lbl:
				qty_lbl.visible = false
			if qual_lbl:
				qual_lbl.visible = false
			if wbar:
				wbar.visible = false
		else:
			var item_id: String = str(item.get("item_id", ""))
			var qty: int = int(item.get("qty", item.get("quantity", 0)))
			var item_def: Dictionary = GameData.get_item(item_id)
			var full_name: String = str(item_def.get("name", item_id))
			var q: int = int(item.get("quality", 0))
			var q_tag: String = "★★" if q == 2 else ("★" if q == 1 else "")
			var category: String = str(item_def.get("category", ""))
			if item_id.begins_with("tool_"):
				category = "tool"
			elif item_id.begins_with("seed_"):
				category = "seed"
			var kind: String = "Alat" if category == "tool" else ("Benih" if category == "seed" else "Item")

			var icon_tex: AtlasTexture = ItemIconAtlas.get_icon(item_id)
			if icon_rect:
				icon_rect.texture = icon_tex
				icon_rect.visible = (icon_tex != null)
			btn.text = "" if icon_tex != null else full_name.substr(0, 5)
			btn.modulate = Color.WHITE
			btn.tooltip_text = "%s: %s (%d)" % [kind, full_name, qty]

			if qual_lbl:
				qual_lbl.text = q_tag
				qual_lbl.visible = (q > 0)
			if qty_lbl:
				var show_qty: bool = (not item_id.begins_with("tool_")) or qty > 1
				qty_lbl.text = "x%d" % qty
				qty_lbl.visible = show_qty

			if wbar:
				if item_id == "tool_watering_can":
					var w_cur: int = InventoryManager.get_watering_can_charge()
					var w_max: int = InventoryManager.get_watering_can_max()
					wbar.max_value = float(w_max)
					wbar.value = float(w_cur)
					wbar.visible = true
					btn.tooltip_text = "%s: %s (%d/%d)" % [kind, full_name, w_cur, w_max]
				else:
					wbar.visible = false

	if _selected_label != null:
		var active: Dictionary = InventoryManager.get_active_item()
		if active.is_empty():
			_selected_label.text = ""
			_selected_label.visible = false
		else:
			var active_id: String = str(active.get("item_id", ""))
			var active_def: Dictionary = GameData.get_item(active_id)
			var active_name: String = str(active_def.get("name", active_id))
			var active_q: int = int(active.get("quality", 0))
			if active_id == "tool_watering_can":
				var w_lv: String = " Lv.3" if InventoryManager.get_meta("watering_lv3", false) else (" Lv.2" if InventoryManager.get_meta("watering_lv2", false) else "")
				active_name = "%s%s (%d/%d)" % [active_name, w_lv, InventoryManager.get_watering_can_charge(), InventoryManager.get_watering_can_max()]
			elif active_id == "tool_hoe":
				if InventoryManager.get_meta("hoe_lv3", false):
					active_name += " Lv.3"
				elif InventoryManager.get_meta("hoe_lv2", false):
					active_name += " Lv.2"
			elif active_id == "tool_pickaxe":
				if InventoryManager.get_meta("pickaxe_lv3", false):
					active_name += " Lv.3"
				elif InventoryManager.get_meta("pickaxe_lv2", false):
					active_name += " Lv.2"
			elif active_id == "tool_rod":
				if InventoryManager.get_meta("rod_lv3", false):
					active_name += " Lv.3"
				elif InventoryManager.get_meta("rod_lv2", false):
					active_name += " Lv.2"
			if active_q == 2:
				active_name += " ★★"
			elif active_q == 1:
				active_name += " ★"
			_selected_label.text = active_name
			_selected_label.visible = true
