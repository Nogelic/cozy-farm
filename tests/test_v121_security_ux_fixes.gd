extends GutTest

const MAIN_SCENE := preload("res://scenes/main/Main.tscn")
const HUD_SCENE := preload("res://scenes/ui/HUD.tscn")
const BAG_SCRIPT := preload("res://scenes/ui/panels/BagPanel.gd")
const CRAFT_SCRIPT := preload("res://scenes/ui/panels/CraftPanel.gd")
const MINE_SCRIPT := preload("res://scenes/mine/MineController.gd")
const FARM_SCRIPT := preload("res://scenes/farm/FarmTileManager.gd")
const NPC_SCRIPT := preload("res://scenes/npc/NPCBase.gd")

func before_each() -> void:
	SaveManager.reset_all_managers()

func after_each() -> void:
	SaveManager.reset_all_managers()

func _encode_cozyfarm1(payload: Dictionary) -> String:
	var json_bytes: PackedByteArray = JSON.stringify(payload).to_utf8_buffer()
	var gz: PackedByteArray = json_bytes.compress(FileAccess.COMPRESSION_GZIP)
	var b64: String = Marshalls.raw_to_base64(gz)
	var chk: String = b64.sha256_text().substr(0, 8)
	return "COZYFARM1:%s:%s" % [chk, b64]

func _count_static_bodies(node: Node) -> int:
	var total: int = 0
	for c in node.get_children():
		if c is StaticBody2D and not c.is_queued_for_deletion():
			total += 1
		total += _count_static_bodies(c)
	return total

func test_cozyfarm1_security_fuzzing_and_allow_backup() -> void:
	# 1. Malformed clock/player types must be rejected safely without crashing
	var bad_clock := _encode_cozyfarm1({
		"clock": [],
		"player": { "gold": 100 },
		"farm_tiles": {},
		"meta": { "farm_name": "BadClock" }
	})
	assert_false(SaveManager.preview_import_code(bad_clock).get("ok", true), "Malformed clock array must fail preview")
	assert_false(SaveManager.import_slot_code(1, bad_clock).get("ok", true), "Malformed clock array must fail import")

	var bad_player := _encode_cozyfarm1({
		"clock": { "year": 1, "season_index": 0, "day": 1 },
		"player": "bad",
		"farm_tiles": {},
		"meta": { "farm_name": "BadPlayer" }
	})
	assert_false(SaveManager.preview_import_code(bad_player).get("ok", true), "Malformed player string must fail preview")
	assert_false(SaveManager.import_slot_code(1, bad_player).get("ok", true), "Malformed player string must fail import")

	# 2. Valid structure with hostile values: BBCode/oversized farm_name, negative gold, house_level 99, arbitrary upgrades
	var hostile_code := _encode_cozyfarm1({
		"clock": { "year": 2, "season_index": 1, "day": 5 },
		"player": {
			"gold": -999,
			"house_level": 99,
			"upgrades": {
				"watering_lv2": true,
				"evil_injected_key": true,
				"__proto__": "hack"
			}
		},
		"farm_tiles": {},
		"meta": { "farm_name": "[b]Kebun\nSultan\tSuperPanjangSekali12345[/b]" }
	})
	var preview: Dictionary = SaveManager.preview_import_code(hostile_code)
	assert_true(preview.get("ok", false), "Valid structure must pass preview")
	var p_name: String = str(preview.get("farm_name", ""))
	assert_false("[" in p_name or "]" in p_name, "Preview farm_name must strip BBCode brackets")
	assert_lte(p_name.length(), 24, "Preview farm_name must clamp to <= 24 chars")

	assert_true(SaveManager.import_slot_code(1, hostile_code).get("ok", false), "Import with valid dict structure must succeed")
	assert_false(SaveManager.load_game(1).is_empty(), "load_game must succeed on imported slot")
	assert_gte(InventoryManager.gold, 0, "Negative gold must be clamped >= 0")
	assert_eq(InventoryManager.house_level, 3, "house_level 99 must be clamped to 1..3")
	assert_false(InventoryManager.has_meta("evil_injected_key"), "Arbitrary upgrade key must be stripped by allowlist")
	assert_false(InventoryManager.has_meta("__proto__"), "__proto__ key must be stripped by allowlist")
	assert_true(bool(InventoryManager.get_meta("watering_lv2", false)), "Allowlisted upgrade key must be preserved")

	# 3. export_presets.cfg must have user_data_backup/allow=false
	var cfg := FileAccess.open("res://export_presets.cfg", FileAccess.READ)
	assert_not_null(cfg)
	var cfg_text := cfg.get_as_text()
	cfg.close()
	assert_true("user_data_backup/allow=false" in cfg_text, "export_presets.cfg must disable Android allowBackup")
	assert_false("user_data_backup/allow=true" in cfg_text, "export_presets.cfg must not enable Android allowBackup")

func test_craft_panel_excludes_cooking_and_mine_colliders() -> void:
	var craft := CRAFT_SCRIPT.new()
	add_child_autofree(craft)
	await get_tree().process_frame
	craft.rebuild()
	var list_node: VBoxContainer = craft.get("_list")
	for c in list_node.get_children():
		if c is HBoxContainer:
			for sub in c.get_children():
				if sub is Button:
					assert_false("Masakan" in sub.text, "CraftPanel must not show cooking recipes")
	for rec in GameData.recipes:
		var rid: String = str(rec.get("id", ""))
		if rid.begins_with("food_"):
			assert_eq(str(rec.get("type", "")), "cooking", "All food_* recipes must be typed cooking")

	var mine := MINE_SCRIPT.new()
	add_child_autofree(mine)
	await get_tree().process_frame
	mine.enter_mine(1, null)
	var bodies: int = _count_static_bodies(mine)
	assert_gt(bodies, 4, "MineController must build perimeter + per-rock StaticBody2D colliders")
	var rock_keys: Array = mine.nodes.keys()
	if rock_keys.size() > 0:
		var first_key: String = str(rock_keys[0])
		var parts: PackedStringArray = first_key.split(",")
		var first_rock := Vector2i(int(parts[0]), int(parts[1]))
		var before_bodies: int = _count_static_bodies(mine)
		mine.nodes[first_key]["hp"] = 1
		mine.hit_node_at(first_rock)
		await get_tree().process_frame
		var after_bodies: int = _count_static_bodies(mine)
		assert_lt(after_bodies, before_bodies, "Breaking a rock must free its StaticBody2D collider")

func test_farm_logic_withered_pond_and_stacking() -> void:
	var ft := FARM_SCRIPT.new()
	add_child_autofree(ft)
	await get_tree().process_frame
	ft.reset_state(false)

	# Withered ready crop cannot be harvested
	var pos_w := Vector2i(1, 1)
	var k_w: String = ft._key(pos_w)
	ft.tiles[k_w] = { "tilled": true, "watered": false, "crop": "crop_parsnip", "days_grown": 4, "ready": true, "withered": true }
	assert_eq(ft.count_ready_crops(), 0, "Withered crops must not count as ready")
	var harv_res: Dictionary = ft.harvest_all_ready()
	assert_eq(int(harv_res.get("count", 0)), 0, "harvest_all_ready must not harvest withered crops")
	assert_eq(ft._harvest_tile(ft.tiles[k_w], pos_w, true, false), 0, "_harvest_tile must reject withered crops")

	# Pond tiles must reject decorations
	assert_false(ft.is_valid_decoration_tile(Vector2i(-7, 3)), "Pond tile must reject decorations")

	# Sprinklers/scarecrows cannot stack on occupied tiles
	InventoryManager.add_item("craft_sprinkler", 2)
	InventoryManager.add_item("craft_scarecrow", 2)
	var pos_s := Vector2i(2, 2)
	ft._on_tile_interacted(pos_s, "craft_sprinkler")
	assert_true(bool(ft.tiles.get(ft._key(pos_s), {}).get("sprinkler", false)), "First sprinkler must place")
	var before_count: int = InventoryManager.count_item("craft_scarecrow")
	ft._on_tile_interacted(pos_s, "craft_scarecrow")
	assert_eq(InventoryManager.count_item("craft_scarecrow"), before_count, "Scarecrow must not stack on sprinkler tile")

func test_mobile_ui_ux_topbar_treepanel_npc_bag() -> void:
	# 1. HUD TopBar + TreePanel centering
	var hud := HUD_SCENE.instantiate()
	add_child_autofree(hud)
	await get_tree().process_frame
	assert_true(hud.top_bar is PanelContainer, "TopBar must be a styled PanelContainer")
	assert_not_null(hud.get_node_or_null("TopBar/TopBarHBox/DateLabel"), "DateLabel must be inside TopBarHBox")

	hud.apply_safe_area_margins({ "left": 20.0, "top": 10.0, "right": 10.0, "bottom": 0.0 }, Vector2(640, 360))
	var tp: PanelContainer = hud.get("_tree_panel")
	assert_not_null(tp)
	assert_ne(tp.position, Vector2(-150, -115), "TreePanel must not use off-screen (-150, -115) position")
	assert_gte(tp.offset_left, -320.0, "TreePanel must be centered within viewport")

	# 2. NPC talking with res_wood does not auto-gift or deduct wood/friendship
	InventoryManager.slots[0] = { "item_id": "res_wood", "qty": 5, "quality": 0 }
	InventoryManager.set_active_slot(0)
	var npc := NPC_SCRIPT.new()
	npc.npc_id = "npc_aria"
	add_child_autofree(npc)
	await get_tree().process_frame
	var pts_before: int = int(FriendshipManager.relations.get("npc_aria", {}).get("points", 0))
	npc.interact()
	assert_eq(InventoryManager.count_item("res_wood"), 5, "Talking to NPC while holding res_wood must not consume wood")
	assert_false(FriendshipManager.has_gifted_today("npc_aria"), "res_wood must not trigger auto-gifting")
	var pts_after: int = int(FriendshipManager.relations.get("npc_aria", {}).get("points", 0))
	assert_gt(pts_after, pts_before, "Normal talk must still grant +20 friendship")

	# 3. BagPanel keeps tools pinned in slots 0..5 and requires confirmation for starred / >=50g items
	InventoryManager.slots.resize(24)
	for i in range(24):
		InventoryManager.slots[i] = {}
	InventoryManager.slots[0] = { "item_id": "tool_hoe", "qty": 1, "quality": 0 }
	InventoryManager.slots[2] = { "item_id": "tool_pickaxe", "qty": 1, "quality": 0 }
	InventoryManager.slots[1] = { "item_id": "crop_parsnip", "qty": 2, "quality": 1 }
	InventoryManager.slots[8] = { "item_id": "crop_parsnip", "qty": 1, "quality": 0 }
	var bag := BAG_SCRIPT.new()
	add_child_autofree(bag)
	await get_tree().process_frame
	bag._sort_inventory()
	assert_eq(InventoryManager.slots[0].get("item_id", ""), "tool_hoe", "tool_hoe must stay pinned in slot 0")
	assert_eq(InventoryManager.slots[2].get("item_id", ""), "tool_pickaxe", "tool_pickaxe must stay pinned in slot 2")

	assert_true(BAG_SCRIPT.needs_sell_confirmation("crop_parsnip", 1, 10, 1), "Starred item must require sell confirmation")
	assert_true(BAG_SCRIPT.needs_sell_confirmation("gem_ruby", 0, 20, 1), "Gem must require sell confirmation")
	assert_true(BAG_SCRIPT.needs_sell_confirmation("crop_melon", 0, 25, 2), "Stack >= 50g must require sell confirmation")
	assert_false(BAG_SCRIPT.needs_sell_confirmation("crop_parsnip", 0, 15, 1), "Cheap unstarred item < 50g should quick-sell directly")
