extends GutTest

const MAIN_SCENE := preload("res://scenes/main/Main.tscn")
const TITLE_SCENE := preload("res://scenes/ui/TitleScreen.tscn")
const CatalogPanelScript := preload("res://scenes/ui/panels/CatalogPanel.gd")
const TreePanelScript := preload("res://scenes/ui/panels/TreePanel.gd")

func before_each() -> void:
	InventoryManager.reset_state()
	FriendshipManager.reset_state()

func after_each() -> void:
	InventoryManager.reset_state()
	FriendshipManager.reset_state()

func test_glowshroom_positive_base_roi_and_zero_arbitrage() -> void:
	var seed_def: Dictionary = GameData.get_item("seed_glowshroom")
	var crop_def: Dictionary = GameData.get_item("crop_glowshroom")
	var buy_p: int = int(seed_def.get("buy_price", 0))
	var sell_p: int = int(crop_def.get("sell_price", 0))
	assert_gt(buy_p, 0, "seed_glowshroom must have positive buy_price")
	assert_gt(sell_p, buy_p, "crop_glowshroom base sell_price must exceed seed buy_price")

	# Verify cooking recipes using glowshroom remain profitable vs ingredient sell prices
	for rec in GameData.recipes:
		var out_id: String = str(rec.get("output_item_id", ""))
		var out_qty: int = maxi(1, int(rec.get("output_qty", 1)))
		var out_sell: int = int(GameData.get_item(out_id).get("sell_price", 0)) * out_qty
		var buy_cost: int = 0
		var all_buyable: bool = true
		for ing in rec.get("ingredients", []):
			var iid: String = str(ing.get("item_id", ""))
			var iqty: int = int(ing.get("qty", 1))
			var bp: int = int(GameData.get_item(iid).get("buy_price", 0))
			if bp <= 0:
				all_buyable = false
			else:
				buy_cost += bp * iqty
		if all_buyable and buy_cost > 0:
			assert_lte(out_sell, buy_cost, "No buy-craft-sell arbitrage loop for %s" % out_id)

func test_heart_event_full_bag_guard_and_retry() -> void:
	FriendshipManager.add_points("npc_aria", 500)
	var ev: Dictionary = FriendshipManager.get_next_unseen_heart_event("npc_aria")
	assert_false(ev.is_empty(), "Aria 2-heart event should be available")
	var ev_id: String = str(ev.get("id", ""))
	var pts_before: int = int(FriendshipManager.relations["npc_aria"]["points"])

	# Fill all bag slots with non-stack-matching item
	for i in range(InventoryManager.slots.size()):
		InventoryManager.slots[i] = { "item_id": "forage_berry", "qty": 1 }

	var blocked: Dictionary = FriendshipManager.complete_heart_event("npc_aria", ev, 0)
	assert_false(bool(blocked.get("ok", false)), "Full bag must block heart event completion")
	assert_true(bool(blocked.get("bag_full", false)), "Response must flag bag_full")
	assert_false(FriendshipManager.has_seen_heart_event(ev_id), "Event must remain unseen when bag is full")
	assert_eq(int(FriendshipManager.relations["npc_aria"]["points"]), pts_before, "Points must not be awarded on blocked attempt")

	# Free 1 slot and retry
	InventoryManager.slots[0] = {}
	var ok_res: Dictionary = FriendshipManager.complete_heart_event("npc_aria", ev, 0)
	assert_true(bool(ok_res.get("ok", false)), "Retry with free slot must succeed")
	assert_true(bool(ok_res.get("reward_granted", false)), "Keepsake must be granted on retry")
	assert_true(FriendshipManager.has_seen_heart_event(ev_id), "Event must now be marked seen")
	assert_eq(InventoryManager.count_item(str(ev.get("reward_item", ""))), int(ev.get("reward_qty", 1)))

	# Third attempt must be blocked as already_seen (zero duplicate keepsake)
	var dup_res: Dictionary = FriendshipManager.complete_heart_event("npc_aria", ev, 0)
	assert_false(bool(dup_res.get("ok", false)))
	assert_eq(str(dup_res.get("reason", "")), "already_seen")

func test_farm_card_exporter_uses_dynamic_project_version() -> void:
	var expected_ver: String = str(ProjectSettings.get_setting("application/config/version", ""))
	assert_ne(expected_ver, "")
	var summary: String = FarmCardExporter.build_summary_text(1)
	assert_true(("v%s" % expected_ver) in summary, "FarmCardExporter summary must include project version")
	assert_false("v1.4.0" in summary, "FarmCardExporter must not hardcode v1.4.0")

func test_catalog_panel_single_milestone_bar_and_hud_simpan() -> void:
	var cat := CatalogPanelScript.new()
	add_child_autofree(cat)
	cat.rebuild()
	assert_not_null(cat.find_child("AlmanacMilestoneBar", true, false), "CatalogPanel must keep unified AlmanacMilestoneBar")
	for child in cat.find_children("*", "Button", true, false):
		var b := child as Button
		assert_false("Milestone 25%" in b.text, "Legacy duplicate milestone buttons must be removed")

	var tp := TreePanelScript.new()
	add_child_autofree(tp)
	assert_not_null(tp.theme, "TreePanel must have CozyTheme applied")

	var main := MAIN_SCENE.instantiate() as Node2D
	add_child_autofree(main)
	await get_tree().process_frame
	assert_eq(main.hud._save_btn.text, "Simpan", "HUD save button must use Indonesian 'Simpan'")

func test_title_screen_about_license_modal() -> void:
	var title := TITLE_SCENE.instantiate()
	add_child_autofree(title)
	await get_tree().process_frame

	var about_btn := title.find_child("AboutButton", true, false) as Button
	assert_not_null(about_btn, "TitleScreen must expose AboutButton")
	about_btn.pressed.emit()

	var about_modal := title.find_child("AboutModal", true, false) as PanelContainer
	assert_not_null(about_modal, "AboutModal must exist")
	assert_true(about_modal.visible, "AboutModal must open when AboutButton is pressed")

	var license_lbl := title.find_child("AboutLicenseText", true, false) as Label
	assert_not_null(license_lbl)
	assert_true("Godot" in license_lbl.text, "AboutModal must contain Godot notice")
	assert_true("MIT" in license_lbl.text, "AboutModal must contain MIT license notice")

	assert_true(title.handle_back_request(), "Back request must close AboutModal")
	assert_false(about_modal.visible, "AboutModal must be hidden after Back")
