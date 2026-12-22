extends RefCounted

static var _cached_theme: Theme = null

static func _make_9slice(path: String, margin: float = 6.0, content_pad: float = 6.0) -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	if ResourceLoader.exists(path):
		sb.texture = load(path) as Texture2D
	sb.texture_margin_left = margin
	sb.texture_margin_top = margin
	sb.texture_margin_right = margin
	sb.texture_margin_bottom = margin
	sb.content_margin_left = content_pad
	sb.content_margin_top = content_pad
	sb.content_margin_right = content_pad
	sb.content_margin_bottom = content_pad
	return sb

static func get_theme() -> Theme:
	if _cached_theme != null:
		return _cached_theme
	var t := Theme.new()

	var panel_wood := _make_9slice("res://assets/ui/panel_wood_9slice.png", 6.0, 8.0)
	var panel_parchment := _make_9slice("res://assets/ui/panel_parchment_9slice.png", 5.0, 6.0)
	var btn_normal := _make_9slice("res://assets/ui/button_wood_9slice.png", 5.0, 6.0)
	var btn_pressed := _make_9slice("res://assets/ui/button_wood_pressed_9slice.png", 5.0, 6.0)
	var btn_hover := _make_9slice("res://assets/ui/button_wood_9slice.png", 5.0, 6.0)
	btn_hover.modulate_color = Color(1.08, 1.05, 0.98, 1.0)

	t.set_stylebox("panel", "PanelContainer", panel_wood)
	t.set_stylebox("panel", "Panel", panel_parchment)

	t.set_stylebox("normal", "Button", btn_normal)
	t.set_stylebox("hover", "Button", btn_hover)
	t.set_stylebox("pressed", "Button", btn_pressed)
	t.set_stylebox("focus", "Button", btn_hover)
	t.set_color("font_color", "Button", Color(0.99, 0.96, 0.88))
	t.set_color("font_hover_color", "Button", Color(1.0, 0.98, 0.92))
	t.set_color("font_pressed_color", "Button", Color(0.92, 0.86, 0.74))
	t.set_color("font_outline_color", "Button", Color(0.24, 0.13, 0.06, 0.85))
	t.set_constant("outline_size", "Button", 1)

	t.set_color("font_color", "Label", Color(0.24, 0.14, 0.07))
	t.set_color("font_shadow_color", "Label", Color(0.98, 0.93, 0.82, 0.5))

	t.set_type_variation("WoodLabel", "Label")
	t.set_color("font_color", "WoodLabel", Color(0.99, 0.96, 0.88))
	t.set_color("font_shadow_color", "WoodLabel", Color(0.18, 0.10, 0.05, 0.75))

	var pb_bg := StyleBoxFlat.new()
	pb_bg.bg_color = Color(0.22, 0.13, 0.07, 0.85)
	pb_bg.set_corner_radius_all(3)
	var pb_fill := StyleBoxFlat.new()
	pb_fill.bg_color = Color(0.45, 0.82, 0.34, 1.0)
	pb_fill.set_corner_radius_all(2)
	t.set_stylebox("background", "ProgressBar", pb_bg)
	t.set_stylebox("fill", "ProgressBar", pb_fill)

	_cached_theme = t
	return t

static func get_slot_stylebox(selected: bool = false) -> StyleBoxTexture:
	var sb := _make_9slice("res://assets/ui/slot_frame_9slice.png", 4.0, 4.0)
	if selected:
		sb.modulate_color = Color(1.18, 1.08, 0.72, 1.0)
	return sb

static func apply_to_control(ctrl: Control) -> void:
	if ctrl != null:
		ctrl.theme = get_theme()
