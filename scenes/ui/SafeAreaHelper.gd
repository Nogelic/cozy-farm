extends RefCounted

static func compute_safe_margins(safe_rect: Rect2i, window_size: Vector2i, viewport_size: Vector2) -> Dictionary:
	if window_size.x <= 0 or window_size.y <= 0 or viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		return { "left": 0.0, "top": 0.0, "right": 0.0, "bottom": 0.0 }
	if safe_rect.size.x <= 0 or safe_rect.size.y <= 0:
		return { "left": 0.0, "top": 0.0, "right": 0.0, "bottom": 0.0 }

	var safe_end_x: int = mini(window_size.x, safe_rect.position.x + safe_rect.size.x)
	var safe_end_y: int = mini(window_size.y, safe_rect.position.y + safe_rect.size.y)
	var left_px: float = maxf(0.0, float(safe_rect.position.x))
	var top_px: float = maxf(0.0, float(safe_rect.position.y))
	var right_px: float = maxf(0.0, float(window_size.x - safe_end_x))
	var bottom_px: float = maxf(0.0, float(window_size.y - safe_end_y))

	var sx: float = viewport_size.x / float(window_size.x)
	var sy: float = viewport_size.y / float(window_size.y)

	return {
		"left": left_px * sx,
		"top": top_px * sy,
		"right": right_px * sx,
		"bottom": bottom_px * sy
	}

static func get_viewport_safe_margins(viewport: Viewport) -> Dictionary:
	if viewport == null:
		return { "left": 0.0, "top": 0.0, "right": 0.0, "bottom": 0.0 }
	var vp_size: Vector2 = viewport.get_visible_rect().size
	var win_size: Vector2i = DisplayServer.window_get_size()
	var safe_rect: Rect2i = DisplayServer.get_display_safe_area()
	return compute_safe_margins(safe_rect, win_size, vp_size)

static func center_panel_in_viewport(panel: Control, base_size: Vector2, m: Dictionary, vp_size: Vector2 = Vector2(640.0, 360.0)) -> void:
	if panel == null:
		return
	var left_m: float = float(m.get("left", 0.0))
	var top_m: float = float(m.get("top", 0.0))
	var right_m: float = float(m.get("right", 0.0))
	var bottom_m: float = float(m.get("bottom", 0.0))
	var usable_w: float = maxf(200.0, vp_size.x - left_m - right_m - 16.0)
	var usable_h: float = maxf(160.0, vp_size.y - top_m - bottom_m - 16.0)
	var w: float = minf(base_size.x, usable_w)
	var h: float = minf(base_size.y, usable_h)
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size = Vector2(w, h)
	var shift_x: float = (left_m - right_m) * 0.5
	var shift_y: float = (top_m - bottom_m) * 0.5
	panel.offset_left = -w * 0.5 + shift_x
	panel.offset_right = w * 0.5 + shift_x
	panel.offset_top = -h * 0.5 + shift_y
	panel.offset_bottom = h * 0.5 + shift_y
