extends GutTest

const MAIN_SCENE := preload("res://scenes/main/Main.tscn")
const HOTBAR_SCENE := preload("res://scenes/ui/HotbarUI.tscn")
const SHOP_SCENE := preload("res://scenes/ui/ShopUI.tscn")
const BAG_SCRIPT := preload("res://scenes/ui/panels/BagPanel.gd")
const COOKING_SCRIPT := preload("res://scenes/ui/panels/CookingPanel.gd")
const SHIPPING_SCRIPT := preload("res://scenes/ui/panels/ShippingBinPanel.gd")
const InteractionHandler := preload("res://scenes/main/InteractionHandler.gd")

func before_each() -> void:
	SaveManager.reset_all_managers()

func after_each() -> void:
	SaveManager.reset_all_managers()

func _collect_texture_rects(node: Node, out: Array[TextureRect]) -> void:
	if node is TextureRect:
		out.append(node as TextureRect)
	for c in node.get_children():
		_collect_texture_rects(c, out)

func _find_button_by_text(node: Node, target_text: String) -> Button:
	if node is Button and (node as Button).text == target_text:
		return node as Button
	for c in node.get_children():
		var found := _find_button_by_text(c, target_text)
		if found != null:
			return found
	return null

func test_hotbar_icons_badges_and_selected_label() -> void:
	InventoryManager.slots.resize(24)
	for i in range(24):
		InventoryManager.slots[i] = {}
	InventoryManager.slots[0] = { "item_id": "tool_hoe", "qty": 1, "quality": 0 }
	InventoryManager.slots[1] = { "item_id": "seed_parsnip", "qty": 12, "quality": 0 }
	InventoryManager.slots[2] = { "item_id": "crop_parsnip", "qty": 3, "quality": 2 }
	InventoryManager.set_active_slot(1)

	var hb := HOTBAR_SCENE.instantiate()
	add_child_autofree(hb)
	await get_tree().process_frame

	var buttons: Array = hb.get("_buttons")
	assert_eq(buttons.size(), InventoryManager.HOTBAR_SIZE)

	# Slot 1: seed_parsnip x12
	var btn1: Button = buttons[1]
	assert_eq(btn1.text, "", "Occupied hotbar slot must not display truncated 5-char text")
	var icon1 := btn1.get_node_or_null("SlotIcon") as TextureRect
	assert_not_null(icon1)
	assert_true(icon1.visible)
	assert_eq(icon1.texture_filter, CanvasItem.TEXTURE_FILTER_NEAREST)
	assert_eq(icon1.stretch_mode, TextureRect.STRETCH_KEEP_ASPECT_CENTERED)
	assert_eq(icon1.texture, ItemIconAtlas.get_icon("seed_parsnip"))
	var qty1 := btn1.get_node_or_null("QtyLabel") as Label
	assert_not_null(qty1)
	assert_true(qty1.visible)
	assert_eq(qty1.text, "x12")

	# Slot 2: crop_parsnip quality 2 (★★)
	var btn2: Button = buttons[2]
	var qual2 := btn2.get_node_or_null("QualityLabel") as Label
	assert_not_null(qual2)
	assert_true(qual2.visible)
	assert_eq(qual2.text, "★★")

	# Empty slot 3: icon hidden
	var btn3: Button = buttons[3]
	var icon3 := btn3.get_node_or_null("SlotIcon") as TextureRect
	assert_not_null(icon3)
	assert_false(icon3.visible)

	# Selected item label updates to full Indonesian name
	var sel_lbl := hb.get_node_or_null("SelectedItemLabel") as Label
	assert_not_null(sel_lbl)
	assert_true(sel_lbl.visible)
	assert_eq(sel_lbl.text, "Benih Parsnip")

	InventoryManager.set_active_slot(2)
	assert_eq(sel_lbl.text, "Parsnip ★★")

	InventoryManager.set_active_slot(4)
	assert_false(sel_lbl.visible, "SelectedItemLabel hides on empty slot")

func test_bag_shop_cooking_and_shipping_panels_prepend_nearest_icons() -> void:
	InventoryManager.slots.resize(24)
	for i in range(24):
		InventoryManager.slots[i] = {}
	InventoryManager.slots[0] = { "item_id": "tool_hoe", "qty": 1, "quality": 0 }
	InventoryManager.slots[1] = { "item_id": "crop_parsnip", "qty": 4, "quality": 1 }

	# BagPanel
	var bag := BAG_SCRIPT.new()
	add_child_autofree(bag)
	bag.rebuild()
	var bag_icons: Array[TextureRect] = []
	_collect_texture_rects(bag, bag_icons)
	assert_gte(bag_icons.size(), 2, "BagPanel must render 16x16 TextureRect icons for occupied slots")
	for tr in bag_icons:
		assert_eq(tr.texture_filter, CanvasItem.TEXTURE_FILTER_NEAREST)
		assert_not_null(tr.texture)

	# ShopUI
	var shop := SHOP_SCENE.instantiate()
	add_child_autofree(shop)
	await get_tree().process_frame
	shop.call("_rebuild_list")
	var shop_icons: Array[TextureRect] = []
	_collect_texture_rects(shop, shop_icons)
	assert_gte(shop_icons.size(), 6, "ShopUI must render 16x16 TextureRect icons for shop items")
	for tr in shop_icons:
		assert_eq(tr.texture_filter, CanvasItem.TEXTURE_FILTER_NEAREST)
		assert_not_null(tr.texture)

	# CookingPanel
	var cook := COOKING_SCRIPT.new()
	add_child_autofree(cook)
	cook.open_kitchen()
	var cook_icons: Array[TextureRect] = []
	_collect_texture_rects(cook, cook_icons)
	assert_eq(cook_icons.size(), 18, "CookingPanel must render 16x16 TextureRect icons for all 18 cooking dishes")
	for tr in cook_icons:
		assert_eq(tr.texture_filter, CanvasItem.TEXTURE_FILTER_NEAREST)
		assert_not_null(tr.texture)

	# ShippingBinPanel
	var bin: Node = load("res://scenes/objects/ShippingBin.gd").new()
	add_child_autofree(bin)
	bin.queued_items.append({ "item_id": "fish_carp", "qty": 2, "quality": 0 })
	var ship_panel := SHIPPING_SCRIPT.new()
	add_child_autofree(ship_panel)
	ship_panel.open(bin)
	var ship_icons: Array[TextureRect] = []
	_collect_texture_rects(ship_panel, ship_icons)
	assert_gte(ship_icons.size(), 2, "ShippingBinPanel must render icons for bag and queued rows")
	for tr in ship_icons:
		assert_eq(tr.texture_filter, CanvasItem.TEXTURE_FILTER_NEAREST)
		assert_not_null(tr.texture)

func test_notice_board_collider_exclusion_modal_and_orders() -> void:
	var main := MAIN_SCENE.instantiate()
	add_child_autofree(main)
	await get_tree().process_frame

	# 1. Collider & farm tile exclusion
	var nb: Node2D = main.find_child("NoticeBoard", true, false) as Node2D
	assert_not_null(nb, "Main.tscn must have NoticeBoard")
	var nb_body: StaticBody2D = nb.get_node_or_null("NoticeBody") as StaticBody2D
	assert_not_null(nb_body, "NoticeBoard must have StaticBody2D collider at NoticeBoard/NoticeBody")
	var nb_grid := Vector2i(floori(nb.position.x / 16.0), floori(nb.position.y / 16.0))
	assert_eq(nb_grid, Vector2i(9, 3))
	assert_false(main.farm_tiles.is_valid_farm_spawn_tile(nb_grid), "NoticeBoard tile (9,3) must be excluded from farm spawn")
	assert_false(main.farm_tiles.is_valid_decoration_tile(nb_grid), "NoticeBoard tile (9,3) must be excluded from decoration placement")

	# 2. Interaction context label & modal open
	main.player.global_position = nb.global_position + Vector2(0, 14)
	assert_eq(InteractionHandler.get_context_action_label(main), "Papan")
	InteractionHandler.handle_action_pressed(main)
	assert_true(main.hud.is_modal_open(), "NoticeBoardPanel must register in HUD.is_modal_open()")
	assert_true(TimeManager.is_paused, "Opening NoticeBoardPanel must pause game clock")
	assert_has(main.hud.get_interactive_controls(), main.hud._notice_board_panel, "HUD.get_interactive_controls() must include NoticeBoardPanel")
	assert_true(main.touch_controls.is_ui_blocking_world(), "TouchControls must block world taps while NoticeBoardPanel is open")

	# 3. Daily Order turn-in via NoticeBoardPanel
	TimeManager.season_index = 0
	TimeManager.day = 1
	InventoryManager.generate_daily_orders(0)
	var o0: Dictionary = InventoryManager.daily_orders[0]
	var req_item: String = str(o0["item_id"])
	var req_qty: int = int(o0["required"])
	var npc_id: String = str(o0["npc_id"])
	InventoryManager.add_item(req_item, req_qty)
	main.hud._notice_board_panel.open_board("daily")

	var nb_icons: Array[TextureRect] = []
	_collect_texture_rects(main.hud._notice_board_panel, nb_icons)
	assert_gte(nb_icons.size(), 2, "NoticeBoardPanel Daily Orders tab must show 16x16 item icons")

	var gold_before: int = InventoryManager.gold
	var pts_before: int = int(FriendshipManager._ensure_npc(npc_id)["points"])
	var turn_in_btn := _find_button_by_text(main.hud._notice_board_panel, "Serahkan")
	assert_not_null(turn_in_btn, "Daily Order Serahkan button must exist")
	assert_false(turn_in_btn.disabled, "Daily Order Serahkan button must be enabled when player owns required items")
	turn_in_btn.pressed.emit()
	await get_tree().process_frame

	assert_true(bool(InventoryManager.daily_orders[0]["completed"]), "Daily Order must be marked completed")
	assert_eq(InventoryManager.gold, gold_before + int(o0["reward_gold"]), "Daily Order reward gold must be credited")
	assert_eq(int(FriendshipManager._ensure_npc(npc_id)["points"]), pts_before + 25, "Daily Order must credit +25 friendship to %s" % npc_id)

	# 4. Back closes NoticeBoardPanel cleanly and resumes
	assert_true(main.hud.handle_back_request(), "HUD.handle_back_request() must close NoticeBoardPanel")
	assert_false(main.hud.is_modal_open())
	assert_false(TimeManager.is_paused, "Closing NoticeBoardPanel must unpause game clock")

func test_weekly_quest_strict_idempotency_across_board_and_npc() -> void:
	var main := MAIN_SCENE.instantiate()
	add_child_autofree(main)
	await get_tree().process_frame

	TimeManager.season_index = 0 # spring: npc_aria wants 2x crop_parsnip, npc_bima wants 3x ore_copper
	var wq_aria: Dictionary = FriendshipManager.get_weekly_quest("npc_aria", "spring")
	var wq_bima: Dictionary = FriendshipManager.get_weekly_quest("npc_bima", "spring")

	# Case A: Complete Aria quest via NoticeBoardPanel (even from bag slot 15), then verify NPCBase.interact() cannot double-claim
	InventoryManager.slots[15] = { "item_id": str(wq_aria["item_id"]), "qty": int(wq_aria["qty"]) * 2, "quality": 0 }
	main.hud.show_notice_board("weekly")
	var aria_gold_before: int = InventoryManager.gold
	var aria_pts_before: int = int(FriendshipManager._ensure_npc("npc_aria")["points"])
	var aria_btn := _find_button_by_text(main.hud._notice_board_panel, "Serahkan")
	assert_not_null(aria_btn)
	assert_false(aria_btn.disabled)
	aria_btn.pressed.emit()
	await get_tree().process_frame

	assert_true(bool(FriendshipManager.get_weekly_quest("npc_aria").get("completed", false)))
	assert_eq(InventoryManager.gold, aria_gold_before + int(wq_aria["gold"]))
	assert_eq(int(FriendshipManager._ensure_npc("npc_aria")["points"]), aria_pts_before + int(wq_aria["points"]))
	assert_eq(InventoryManager.count_item(str(wq_aria["item_id"])), int(wq_aria["qty"]), "NoticeBoard must deduct exactly 1x quest qty")

	# Now hold remaining parsnips and talk to Aria -> MUST NOT double-claim!
	InventoryManager.slots[0] = { "item_id": str(wq_aria["item_id"]), "qty": int(wq_aria["qty"]), "quality": 0 }
	InventoryManager.set_active_slot(0)
	FriendshipManager.talk_to_npc("npc_aria")
	FriendshipManager.mark_gifted_today("npc_aria")
	var gold_after_board: int = InventoryManager.gold
	var pts_after_board: int = int(FriendshipManager._ensure_npc("npc_aria")["points"])
	var item_count_before_dup: int = InventoryManager.count_item(str(wq_aria["item_id"]))
	main.hud.handle_back_request()
	main.npc_aria.interact()
	assert_eq(InventoryManager.gold, gold_after_board, "NPCBase.interact() must NOT double-claim Aria weekly quest")
	assert_eq(int(FriendshipManager._ensure_npc("npc_aria")["points"]), pts_after_board, "NPCBase.interact() must NOT double-credit friendship")
	assert_eq(InventoryManager.count_item(str(wq_aria["item_id"])), item_count_before_dup, "NPCBase.interact() must NOT consume items for already-completed weekly quest")
	assert_false(FriendshipManager.try_complete_weekly_quest("npc_aria", true), "Direct try_complete_weekly_quest must stay idempotent")

	# Case B: Complete Bima quest via NPCBase.interact(), then verify NoticeBoardPanel disables button & cannot double-claim
	InventoryManager.slots[1] = { "item_id": str(wq_bima["item_id"]), "qty": int(wq_bima["qty"]) * 2, "quality": 0 }
	InventoryManager.set_active_slot(1)
	var bima_gold_before: int = InventoryManager.gold
	main.npc_bima.interact()
	assert_true(bool(FriendshipManager.get_weekly_quest("npc_bima").get("completed", false)))
	assert_eq(InventoryManager.gold, bima_gold_before + int(wq_bima["gold"]))

	main.hud.show_notice_board("weekly")
	await get_tree().process_frame
	var remaining_turn_in := _find_button_by_text(main.hud._notice_board_panel, "Serahkan")
	assert_null(remaining_turn_in, "Once Aria & Bima quests are completed, NoticeBoard Weekly tab must have no active Serahkan button")
	assert_false(FriendshipManager.try_complete_weekly_quest("npc_bima", true), "NoticeBoard must NOT double-claim Bima weekly quest")

	# Badge '!' visibility check: pending when daily orders still open -> hidden only when all daily orders AND weekly quests are done
	var badge := main.notice_board.get_node("NoticeBadge") as Sprite2D
	assert_true(badge.visible, "NoticeBadge must stay visible while daily orders are uncompleted")
	for o in InventoryManager.daily_orders:
		o["completed"] = true
	main.update_notice_board_badge()
	assert_false(badge.visible, "NoticeBadge must hide when all daily orders and weekly quests are completed")
	main.hud.handle_back_request()
