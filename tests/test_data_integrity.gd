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
	assert_eq(cooking_count, 10, "Must have exactly 10 structured cooking recipes")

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

	var main := MAIN_SCENE.instantiate()
	add_child_autofree(main)
	await get_tree().process_frame
	var stack: Array[Node] = [main]
	var pl_count: int = 0
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is PointLight2D:
			pl_count += 1
		for ch in n.get_children():
			stack.append(ch)
	assert_eq(pl_count, 0, "Main.tscn + MineController must have 0 PointLight2D nodes")
