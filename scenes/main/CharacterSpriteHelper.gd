extends RefCounted

static func build_character_frames(sheet_path: String, has_tool_row: bool = false) -> SpriteFrames:
	var sf := SpriteFrames.new()
	var tex := load(sheet_path) as Texture2D
	if tex == null:
		return sf
	var dirs := ["down", "up", "left", "right"]
	for row in range(4):
		var d: String = dirs[row]
		var idle_name: String = "idle_" + d
		sf.add_animation(idle_name)
		sf.set_animation_speed(idle_name, 3.0)
		sf.set_animation_loop(idle_name, true)
		for col in [0, 2]:
			var at := AtlasTexture.new()
			at.atlas = tex
			at.region = Rect2(col * 16, row * 24, 16, 24)
			sf.add_frame(idle_name, at)

		var walk_name: String = "walk_" + d
		sf.add_animation(walk_name)
		sf.set_animation_speed(walk_name, 8.0)
		sf.set_animation_loop(walk_name, true)
		for col in range(4):
			var at := AtlasTexture.new()
			at.atlas = tex
			at.region = Rect2(col * 16, row * 24, 16, 24)
			sf.add_frame(walk_name, at)

	if has_tool_row:
		for col in range(4):
			var tool_name: String = "tool_" + dirs[col]
			sf.add_animation(tool_name)
			sf.set_animation_speed(tool_name, 14.0)
			sf.set_animation_loop(tool_name, false)
			var windup := AtlasTexture.new()
			windup.atlas = tex
			windup.region = Rect2(16, col * 24, 16, 24)
			sf.add_frame(tool_name, windup)
			var impact := AtlasTexture.new()
			impact.atlas = tex
			impact.region = Rect2(col * 16, 96, 16, 24)
			sf.add_frame(tool_name, impact)
			var follow := AtlasTexture.new()
			follow.atlas = tex
			follow.region = Rect2(48, col * 24, 16, 24)
			sf.add_frame(tool_name, follow)
	return sf

static func dir_suffix(v: Vector2) -> String:
	if absf(v.x) > absf(v.y):
		return "right" if v.x >= 0.0 else "left"
	return "down" if v.y >= 0.0 else "up"
