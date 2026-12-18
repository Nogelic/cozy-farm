extends GutTest

const MAIN_SCENE := preload("res://scenes/main/Main.tscn")
const TITLE_SCENE := preload("res://scenes/ui/TitleScreen.tscn")
const FISHING_SCENE := preload("res://scenes/minigames/FishingMinigame.tscn")
const AnimalEntityScript := preload("res://scenes/animals/AnimalEntity.gd")
const CatalogPanelScript := preload("res://scenes/ui/panels/CatalogPanel.gd")
const FishingScript := preload("res://scenes/minigames/FishingMinigame.gd")

func _count_point_lights(node: Node) -> int:
	var count: int = 1 if node is PointLight2D else 0
	for c in node.get_children():
		count += _count_point_lights(c)
	return count

func test_fishing_minigame_icon_speed_quality_and_localized_toast() -> void:
	SaveManager.reset_all_managers()
	var main := MAIN_SCENE.instantiate() as Node2D
	add_child_autofree(main)
	await get_tree().process_frame

	var fsh: Node = main.fishing_logic
	assert_not_null(fsh, "Main must have FishingMinigame/Logic")
	fsh.start_minigame("fish_catfish")
	assert_true(fsh._fish_icon is TextureRect, "Fishing fish icon must be a TextureRect")
	assert_not_null(fsh._fish_icon.texture, "Fishing fish icon must use ItemIconAtlas texture")

	var carp_prof: Dictionary = FishingScript.get_fish_profile("fish_carp")
	var legend_prof: Dictionary = FishingScript.get_fish_profile("fish_legend_spring")
	assert_gt(float(legend_prof["speed"]), float(carp_prof["speed"]), "Legendary fish must move faster than carp")

	assert_eq(FishingScript.compute_catch_quality(0.95, 4.0), 2, "High overlap & fast catch must yield 2-star quality")
	assert_eq(FishingScript.compute_catch_quality(0.75, 8.0), 1, "Good overlap must yield 1-star quality")

	var dialog_msgs: Array = []
	var cb := func(_speaker: String, lines: Array): dialog_msgs.append(lines)
	EventBus.dialog_requested.connect(cb)
	fsh.last_catch_quality = 1
	fsh.fish_caught.emit("fish_catfish")
	EventBus.dialog_requested.disconnect(cb)

	assert_gt(dialog_msgs.size(), 0, "Catching fish must emit localized dialog")
	var msg: String = str(dialog_msgs[0][0])
	assert_false(msg.contains("fish_catfish"), "Catch toast must not print raw fish_catfish ID")
	assert_true(msg.contains("Lele Hujan") and msg.contains("★"), "Catch toast must show localized Indonesian name + star")
	fsh.cancel_minigame()

func test_spirit_fox_slime_regions_and_mood_bubbles() -> void:
	var fox_r0: Rect2 = AnimalEntityScript.get_sprite_region("spirit_fox", 0)
	var chicken_r0: Rect2 = AnimalEntityScript.get_sprite_region("chicken", 0)
	assert_ne(fox_r0, chicken_r0, "spirit_fox must use dedicated non-chicken sprite region")

	var slime_r0: Rect2 = AnimalEntityScript.get_sprite_region("slime", 0)
	var slime_r1: Rect2 = AnimalEntityScript.get_sprite_region("slime", 1)
	var slime_r2: Rect2 = AnimalEntityScript.get_sprite_region("slime", 2)
	assert_ne(slime_r0, slime_r1, "slime frame 0 and 1 must differ")
	assert_ne(slime_r1, slime_r2, "slime frame 1 and 2 must differ")

	var ent := AnimalEntityScript.new()
	add_child_autofree(ent)
	ent.setup(0, "spirit_fox", Rect2(-100, -50, 50, 50))
	await get_tree().process_frame

	ent.set_mood("hungry")
	assert_true(ent._mood_bubble.visible, "Mood bubble must be visible when hungry")
	ent.set_mood("pet")
	assert_true(ent._mood_bubble.visible, "Mood bubble must be visible when needing pet")
	ent.set_mood("produce")
	assert_true(ent._mood_bubble.visible, "Mood bubble must be visible when produce ready")
	ent.set_mood("")
	assert_false(ent._mood_bubble.visible, "Mood bubble must hide when mood cleared")

func test_seasonal_palettes_fade_overlay_and_zero_point_lights() -> void:
	SaveManager.reset_all_managers()
	var main := MAIN_SCENE.instantiate() as Node2D
	add_child_autofree(main)
	await get_tree().process_frame

	var cols: Dictionary = {}
	for s in ["spring", "summer", "fall", "winter"]:
		main.apply_seasonal_palette(s)
		cols[s] = main.ground_layer.modulate
	assert_ne(cols["spring"], cols["fall"], "Spring and Fall terrain palettes must differ")
	assert_ne(cols["fall"], cols["winter"], "Fall and Winter terrain palettes must differ")
	assert_ne(cols["summer"], cols["winter"], "Summer and Winter terrain palettes must differ")

	assert_not_null(main._fade_rect, "Main must have FadeRect overlay")
	assert_eq(main._fade_rect.mouse_filter, Control.MOUSE_FILTER_IGNORE, "FadeRect must ignore mouse when idle")
	main.play_fade_transition()
	assert_eq(main._fade_rect.mouse_filter, Control.MOUSE_FILTER_IGNORE, "FadeRect must remain MOUSE_FILTER_IGNORE after headless transition")

	main.enter_mine(1)
	assert_eq(_count_point_lights(main), 0, "Zero PointLight2D nodes allowed in Main + MineController")
	main.exit_mine()

func test_catalog_panel_icons_filters_and_titlescreen_back_stack() -> void:
	SaveManager.reset_all_managers()
	InventoryManager.record_almanac("fish_carp", 2)

	var cat := CatalogPanelScript.new()
	add_child_autofree(cat)
	await get_tree().process_frame
	cat.rebuild()

	var grid := cat.find_child("AlmanacGrid", true, false) as GridContainer
	assert_not_null(grid, "CatalogPanel must contain AlmanacGrid")
	assert_eq(grid.columns, 3, "AlmanacGrid must use 3 columns")
	assert_gt(grid.get_child_count(), 10, "All filter must show catalog items")

	cat.set_category_filter("Ikan")
	var fish_grid := cat.find_child("AlmanacGrid", true, false) as GridContainer
	var fish_count: int = fish_grid.get_child_count()
	assert_gt(fish_count, 0, "Ikan filter must show fish items")
	assert_lt(fish_count, 20, "Ikan filter must narrow items to fish only")

	var first_icon := fish_grid.find_child("ItemIcon", true, false) as TextureRect
	assert_not_null(first_icon, "Catalog entries must render TextureRect icons")

	var title := TITLE_SCENE.instantiate() as Control
	add_child_autofree(title)
	await get_tree().process_frame

	var vista_cow := title.get_node_or_null("VistaLayer/VistaCow") as Control
	assert_not_null(vista_cow, "VistaCow must be a Control anchored for 20:9")
	assert_eq(vista_cow.anchor_left, 1.0, "VistaCow must anchor to right edge")
	assert_eq(vista_cow.anchor_right, 1.0, "VistaCow must anchor to right edge")

	title._open_slots_modal()
	title._open_import_modal(1)
	assert_true(title._import_modal.visible, "ImportCodeModal should open")
	title.handle_back_request()
	assert_false(title._import_modal.visible, "Back from ImportCodeModal should close it")
	assert_true(title._slots_modal.visible, "Back from ImportCodeModal should return to SlotsModal")

	title._open_new_farm_modal(1)
	assert_true(title._new_farm_modal.visible, "NewFarmModal should open")
	title.handle_back_request()
	assert_false(title._new_farm_modal.visible, "Back from NewFarmModal should close it")
	assert_true(title._slots_modal.visible, "Back from NewFarmModal should return to SlotsModal")
