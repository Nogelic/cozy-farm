extends GutTest

var _exported_card_paths: Array[String] = []

func before_each() -> void:
	InventoryManager.reset_state()
	_exported_card_paths.clear()

func after_each() -> void:
	for p in _exported_card_paths:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	_exported_card_paths.clear()
	InventoryManager.reset_state()

func test_almanac_milestones_idempotent_full_bag_and_sell_bonus() -> void:
	# Discover 100% of items
	for iid in GameData.items.keys():
		InventoryManager.record_almanac(iid, 1)
	var prog: Dictionary = InventoryManager.get_almanac_progress()
	assert_eq(int(prog.get("pct", 0)), 100, "Almanac should reach 100%")

	# Fill all bag slots so full-bag guard triggers for 25% milestone
	for i in range(InventoryManager.slots.size()):
		InventoryManager.slots[i] = { "item_id": "forage_berry", "qty": 1 }
	var full_res: Dictionary = InventoryManager.claim_almanac_milestone("25")
	assert_false(full_res.get("ok", false), "Should block claim when bag is full")
	assert_eq(str(full_res.get("reason", "")), "bag_full")
	assert_false("25" in InventoryManager.claimed_almanac_rewards)

	# Clear bag and claim all 4 milestones idempotently
	for i in range(InventoryManager.slots.size()):
		InventoryManager.slots[i] = {}
	var gold_before: int = InventoryManager.gold
	for mid in ["25", "50", "75", "100"]:
		var res: Dictionary = InventoryManager.claim_almanac_milestone(mid)
		assert_true(res.get("ok", false), "Milestone %s should claim" % mid)
		var dup: Dictionary = InventoryManager.claim_almanac_milestone(mid)
		assert_false(dup.get("ok", false), "Milestone %s should be idempotent" % mid)
	assert_eq(InventoryManager.gold, gold_before + 500 + 1500 + 3000 + 10000)
	assert_true(InventoryManager.count_item("trophy_ancient_tree") >= 1)
	assert_almost_eq(InventoryManager.get_sell_price_multiplier(), 1.1, 0.001, "100% milestone grants +10% sell bonus")

	# Save/Load roundtrip
	assert_true(SaveManager.save_game({}, [], {}, 99))
	InventoryManager.reset_state()
	assert_false("100" in InventoryManager.claimed_almanac_rewards)
	assert_false(SaveManager.load_game(99).is_empty())
	assert_true("100" in InventoryManager.claimed_almanac_rewards)
	assert_almost_eq(InventoryManager.get_sell_price_multiplier(), 1.1, 0.001)
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://save_slot_99.json"))

func test_ancient_tree_restoration_prevents_wither_and_persists() -> void:
	var tree_panel: PanelContainer = load("res://scenes/ui/panels/TreePanel.gd").new()
	add_child_autofree(tree_panel)

	InventoryManager.house_level = 3
	InventoryManager.set_meta("mine_deepest_floor", 15)
	InventoryManager.gold = 6000
	InventoryManager.add_item("artisan_berry_jam", 1)
	InventoryManager.add_item("artisan_aged_cheese", 1)
	InventoryManager.add_item("gem_emerald", 1)

	var res: Dictionary = tree_panel.try_restore_ancient_tree()
	assert_true(res.get("ok", false), "Ancient Tree restoration should succeed")
	assert_true(InventoryManager.ancient_tree_restored)
	assert_eq(InventoryManager.gold, 1000)

	# Verify crop does not wither on season change
	var ftm: Node2D = load("res://scenes/farm/FarmTileManager.gd").new()
	add_child_autofree(ftm)
	ftm.tiles["5,5"] = { "tilled": true, "watered": true, "crop_id": "crop_turnip", "days_grown": 0, "withered": false, "ready": false }
	ftm._on_day_started(1, "winter", 1, "sunny")
	assert_false(bool(ftm.tiles["5,5"].get("withered", false)), "Turnip should not wither in winter with Berkah Pohon Kuno")

	# Persist & reset
	assert_true(SaveManager.save_game({}, [], {}, 98))
	InventoryManager.reset_state()
	assert_false(InventoryManager.ancient_tree_restored)
	assert_false(SaveManager.load_game(98).is_empty())
	assert_true(InventoryManager.ancient_tree_restored)
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://save_slot_98.json"))

func test_farm_card_exporter_generates_valid_png() -> void:
	var res: Dictionary = FarmCardExporter.export_card(97)
	assert_true(res.get("ok", false), "FarmCardExporter should succeed in headless mode")
	var path: String = str(res.get("path", ""))
	_exported_card_paths.append(path)
	assert_true(FileAccess.file_exists(path), "Exported PNG should exist")
	var f := FileAccess.open(path, FileAccess.READ)
	assert_not_null(f)
	var header: PackedByteArray = f.get_buffer(8)
	f.close()
	assert_eq(header, PackedByteArray([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]), "Valid PNG magic header")
	var img := Image.load_from_file(ProjectSettings.globalize_path(path))
	assert_not_null(img)
	assert_eq(img.get_width(), 640)
	assert_eq(img.get_height(), 360)
