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

	t.set_color("font_color", "Label", Color(0.18, 0.10, 0.05))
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

static func configure_touch_scroll(scroll: ScrollContainer) -> void:
	if scroll == null:
		return
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.scroll_deadzone = 12

static func animate_panel_open(panel: Control) -> void:
	if panel == null or not is_instance_valid(panel):
		return
	if panel.has_meta("_panel_tween"):
		var prev_tw: Variant = panel.get_meta("_panel_tween")
		if prev_tw is Tween and (prev_tw as Tween).is_valid():
			(prev_tw as Tween).kill()
		panel.remove_meta("_panel_tween")
	panel.visible = true
	var juice_on: bool = true
	if Engine.get_main_loop() is SceneTree:
		var am: Node = (Engine.get_main_loop() as SceneTree).root.get_node_or_null("AudioManager")
		if am != null and "screen_juice_enabled" in am:
			juice_on = bool(am.get("screen_juice_enabled"))
	if DisplayServer.get_name() == "headless" or not juice_on or not panel.is_inside_tree():
		panel.scale = Vector2.ONE
		panel.modulate.a = 1.0
		return
	var sz: Vector2 = panel.size if panel.size.x > 0.0 and panel.size.y > 0.0 else panel.get_combined_minimum_size()
	panel.pivot_offset = sz * 0.5
	panel.scale = Vector2(0.94, 0.94)
	panel.modulate.a = 0.0
	var tw: Tween = panel.create_tween()
	tw.set_parallel(true)
	tw.tween_property(panel, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(panel, "modulate:a", 1.0, 0.14).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	panel.set_meta("_panel_tween", tw)
