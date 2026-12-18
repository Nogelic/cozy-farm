extends GutTest

const MAIN_SCENE := preload("res://scenes/main/Main.tscn")
const MINE_CTRL_SCRIPT := preload("res://scenes/mine/MineController.gd")

func test_json_cross_references_and_npc_gifts() -> void:
	assert_false(GameData.items.is_empty(), "items.json must not be empty")
	assert_false(GameData.recipes.is_empty(), "recipes.json must not be empty")
	assert_false(GameData.npcs.is_empty(), "npcs.json must not be empty")

	for rec in GameData.recipes:
		var out_id: String = str(rec.get("output_item_id", ""))
		assert_false(GameData.get_item(out_id).is_empty(), "Recipe %s output %s missing in items.json" % [str(rec.get("id", "")), out_id])
		for ing in rec.get("ingredients", []):
			var iid: String = str(ing.get("item_id", ""))
			assert_false(GameData.get_item(iid).is_empty(), "Recipe %s ingredient %s missing in items.json" % [str(rec.get("id", "")), iid])

	for crop_id in GameData.crops.keys():
		var cdef: Dictionary = GameData.crops[crop_id]
		var seed_id: String = str(cdef.get("seed_id", ""))
		if seed_id != "":
			assert_false(GameData.get_item(seed_id).is_empty(), "Crop %s seed %s missing in items.json" % [crop_id, seed_id])

	for npc_id in GameData.npcs.keys():
		var ndef: Dictionary = GameData.npcs[npc_id]
		var gifts: Dictionary = ndef.get("gifts", {})
		var loved: Array = gifts.get("loved", [])
		assert_true("food_golden_pudding" in loved, "NPC %s must love food_golden_pudding" % npc_id)
		for bucket in ["loved", "liked", "disliked"]:
			for gid in gifts.get(bucket, []):
				assert_false(GameData.get_item(str(gid)).is_empty(), "NPC %s %s gift %s missing in items.json" % [npc_id, bucket, str(gid)])

func test_cooking_recipes_no_duplicates_and_economy_balance() -> void:
	var seen_cooking_outputs: Dictionary = {}
	var cooking_count: int = 0
	for rec in GameData.recipes:
		var out_id: String = str(rec.get("output_item_id", ""))
		var out_qty: int = int(rec.get("output_qty", 1))
		var out_def: Dictionary = GameData.get_item(out_id)
		var is_cooking: bool = str(rec.get("type", "")) == "cooking"
		if is_cooking:
			cooking_count += 1
			assert_false(seen_cooking_outputs.has(out_id), "Duplicate cooking recipe output: %s" % out_id)
			seen_cooking_outputs[out_id] = true
		if out_id.begins_with("food_"):
			var raw_sell_sum: int = 0
			var raw_buy_sum: int = 0
			var all_buyable: bool = true
			for ing in rec.get("ingredients", []):
				var idef: Dictionary = GameData.get_item(str(ing.get("item_id", "")))
				var qty: int = int(ing.get("qty", 1))
				raw_sell_sum += int(idef.get("sell_price", 0)) * qty
				var bprice: int = int(idef.get("buy_price", 0))
				if bprice <= 0:
					all_buyable = false
				else:
					raw_buy_sum += bprice * qty
			var out_revenue: int = int(out_def.get("sell_price", 0)) * out_qty
			assert_gte(out_revenue, raw_sell_sum, "Food recipe %s loses gold (%d < %d)" % [str(rec.get("id", "")), out_revenue, raw_sell_sum])
			if all_buyable:
				assert_lte(out_revenue, raw_buy_sum, "Buy-to-cook infinite gold exploit in %s (%d > %d)" % [str(rec.get("id", "")), out_revenue, raw_buy_sum])
	assert_eq(cooking_count, 18, "Must have all 18 structured cooking recipes")

func test_sprite_atlas_bounds_and_zero_point_lights() -> void:
	var tex_mk := load("res://assets/sprites/mine_and_kitchen.png") as Texture2D
	assert_not_null(tex_mk, "mine_and_kitchen.png must load")
	assert_eq(tex_mk.get_size(), Vector2(192, 96), "mine_and_kitchen.png must be 192x96")
	var sheet_rect := Rect2(Vector2.ZERO, tex_mk.get_size())
	for r in [
		Rect2(0, 0, 48, 48), Rect2(48, 0, 48, 48),
		Rect2(0, 48, 16, 16), Rect2(144, 48, 16, 16),
		Rect2(0, 64, 16, 16), Rect2(144, 64, 16, 16),
		Rect2(0, 80, 16, 16), Rect2(112, 80, 16, 16)
	]:
		assert_true(sheet_rect.encloses(r), "Region %s must fit inside mine_and_kitchen.png" % str(r))

	var tex_icons := load("res://assets/sprites/item_icons.png") as Texture2D
	assert_not_null(tex_icons, "item_icons.png must load")
	assert_eq(tex_icons.get_size(), Vector2(128, 80), "item_icons.png must be 128x80")

	var tex_board := load("res://assets/sprites/landmark_notice_board.png") as Texture2D
	assert_not_null(tex_board, "landmark_notice_board.png must load")
	assert_eq(tex_board.get_size(), Vector2(24, 28), "landmark_notice_board.png must be 24x28")

	var main := MAIN_SCENE.instantiate()
	add_child_autofree(main)
	await get_tree().process_frame
	var nb: Node = main.find_child("NoticeBoard", true, false)
	assert_not_null(nb, "Main.tscn must contain NoticeBoard landmark")
	assert_true(nb.get_node_or_null("NoticeBadge") is Sprite2D, "NoticeBoard/NoticeBadge must be Sprite2D")

	var stack: Array[Node] = [main]
	var pl_count: int = 0
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is PointLight2D:
			pl_count += 1
		for ch in n.get_children():
			stack.append(ch)
	assert_eq(pl_count, 0, "Main.tscn (including NoticeBoard & MineController) must have 0 PointLight2D nodes")

	var standalone_mine := MINE_CTRL_SCRIPT.new()
	add_child_autofree(standalone_mine)
	var mine_stack: Array[Node] = [standalone_mine]
	var mine_pl_count: int = 0
	while not mine_stack.is_empty():
		var mn: Node = mine_stack.pop_back()
		if mn is PointLight2D:
			mine_pl_count += 1
		for ch in mn.get_children():
			mine_stack.append(ch)
	assert_eq(mine_pl_count, 0, "Standalone MineController must have 0 PointLight2D nodes")

func test_all_item_icons_atlas_coverage_and_bounds() -> void:
	assert_false(GameData.items.is_empty(), "items.json must not be empty")
	var covered: int = 0
	for raw_id in GameData.items.keys():
		var item_id: String = str(raw_id)
		var icon: AtlasTexture = ItemIconAtlas.get_icon(item_id)
		assert_not_null(icon, "Item %s must resolve to a non-null AtlasTexture" % item_id)
		assert_true(icon is AtlasTexture, "Item %s icon must be AtlasTexture" % item_id)
		assert_not_null(icon.atlas, "Item %s AtlasTexture.atlas must be non-null" % item_id)
		var bounds := Rect2(Vector2.ZERO, icon.atlas.get_size())
		assert_true(bounds.encloses(icon.region), "Item %s region %s must fit inside %s" % [item_id, str(icon.region), str(bounds)])
		assert_eq(icon.region.size, Vector2(16, 16), "Item %s icon region must be 16x16" % item_id)
		covered += 1
	assert_eq(covered, GameData.items.size(), "100% of items in items.json must have valid 16x16 AtlasTexture icons")

func test_bgm_ogg_vorbis_migration_and_no_leftover_wavs() -> void:
	for key in ["day", "night", "rain", "mine"]:
		var expected_path := "res://assets/audio/bgm_%s.ogg" % key
		assert_eq(str(AudioManager.BGM_PATHS.get(key, "")), expected_path, "AudioManager.BGM_PATHS[%s] must point to .ogg" % key)
		assert_true(ResourceLoader.exists(expected_path), "%s must exist" % expected_path)
		var stream := load(expected_path) as AudioStreamOggVorbis
		assert_not_null(stream, "%s must load as AudioStreamOggVorbis" % expected_path)
		assert_true(stream.loop, "%s import must enable loop=true" % expected_path)
		var legacy_wav := "res://assets/audio/bgm_%s.wav" % key
		assert_false(FileAccess.file_exists(legacy_wav), "Legacy uncompressed %s must be removed" % legacy_wav)
		assert_false(FileAccess.file_exists(legacy_wav + ".import"), "Legacy %s.import must be removed" % legacy_wav)
	for sfx_key in AudioManager.SFX_PATHS.keys():
		var sfx_path: String = str(AudioManager.SFX_PATHS[sfx_key])
		assert_true(sfx_path.ends_with(".wav"), "Tactile SFX %s must remain .wav" % sfx_key)
		assert_true(ResourceLoader.exists(sfx_path), "SFX %s must exist" % sfx_path)
