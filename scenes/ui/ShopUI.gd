extends CanvasLayer

const CozyTheme = preload("res://scenes/ui/CozyTheme.gd")
const SafeAreaHelper = preload("res://scenes/ui/SafeAreaHelper.gd")

@onready var panel: PanelContainer = $Panel
@onready var scroll_container: ScrollContainer = $Panel/VBox/Scroll
@onready var list_container: VBoxContainer = $Panel/VBox/Scroll/List

var shop_items: Array[String] = ["seed_parsnip", "seed_strawberry", "seed_melon", "seed_pumpkin", "seed_moonberry", "seed_glowshroom"]

func _ready() -> void:
	if panel:
		CozyTheme.apply_to_control(panel)
		if scroll_container != null:
			CozyTheme.configure_touch_scroll(scroll_container)
		var close_btn := panel.get_node_or_null("VBox/CloseButton") as Button
		if close_btn != null:
			close_btn.custom_minimum_size.y = maxf(close_btn.custom_minimum_size.y, 40.0)
		var title_lbl := panel.get_node_or_null("VBox/Title") as Label
		if title_lbl != null:
			title_lbl.theme_type_variation = &"WoodLabel"
			title_lbl.add_theme_color_override("font_color", Color(0.97, 0.87, 0.52))
		panel.visible = false
		_apply_safe_area()
	EventBus.shop_requested.connect(_on_shop_requested)

func _apply_safe_area() -> void:
	if panel == null or not is_inside_tree() or get_viewport() == null:
		return
	var m: Dictionary = SafeAreaHelper.get_viewport_safe_margins(get_viewport())
	SafeAreaHelper.center_panel_in_viewport(panel, Vector2(380.0, 240.0), m, get_viewport().get_visible_rect().size)

func _find_hud() -> Node:
	if not is_inside_tree():
		return null
	var tree: SceneTree = get_tree()
	if tree and tree.current_scene:
		var scene_hud: Node = tree.current_scene.get_node_or_null("HUD")
		if scene_hud:
			return scene_hud
	var p: Node = get_parent()
	while p != null:
		var sibling_hud: Node = p.get_node_or_null("HUD")
		if sibling_hud:
			return sibling_hud
		p = p.get_parent()
	return null

func _on_shop_requested(_shop_id: String) -> void:
	var hud: Node = _find_hud()
	if hud and hud.has_method("_close_all_panels"):
		hud._close_all_panels()
	_rebuild_list()
	_apply_safe_area()
	if panel:
		CozyTheme.animate_panel_open(panel)
	TimeManager.is_paused = true
	if hud and hud.has_method("_sync_pause_state"):
		hud._sync_pause_state()

func close_shop() -> void:
	if panel:
		panel.visible = false
	var hud: Node = _find_hud()
	if hud and hud.has_method("_sync_pause_state"):
		hud._sync_pause_state()
	else:
		TimeManager.is_paused = false

func _add_icon_button_row(item_id: String, btn: Button) -> void:
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(ItemIconAtlas.create_icon_rect(item_id, 16))
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.custom_minimum_size.y = maxf(btn.custom_minimum_size.y, 40.0)
	btn.add_theme_font_size_override("font_size", 10)
	row.add_child(btn)
	list_container.add_child(row)

func _rebuild_list() -> void:
	if list_container == null:
		return
	var saved_scroll: int = scroll_container.scroll_vertical if scroll_container != null else 0
	for child in list_container.get_children():
		child.queue_free()

	if TimeManager.get_today_festival() != "":
		var fest_lbl := Label.new()
		fest_lbl.text = "★ Diskon Festival 20% Aktif!"
		fest_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.35))
		list_container.add_child(fest_lbl)

	var greenhouse_blessing: bool = is_instance_valid(InventoryManager) and InventoryManager.ancient_tree_restored
	if greenhouse_blessing:
		var gh_lbl := Label.new()
		gh_lbl.text = "★ Berkah Pohon Kuno: Semua Benih Lintas Musim Terbuka!"
		gh_lbl.theme_type_variation = &"WoodLabel"
		gh_lbl.add_theme_color_override("font_color", Color(0.75, 0.98, 0.65))
		gh_lbl.add_theme_font_size_override("font_size", 9)
		list_container.add_child(gh_lbl)

	for item_id in shop_items:
		var item_def := GameData.get_item(item_id)
		var base_price: int = item_def.get("buy_price", 0)
		var eff_price: int = _get_effective_price(base_price)
		var season_tag: String = ""
		var in_season: bool = true
		var hint_text: String = ""
		if item_id.begins_with("seed_"):
			for cid in GameData.crops.keys():
				if GameData.crops[cid].get("seed_item_id", "") == item_id:
					var crop_def: Dictionary = GameData.crops[cid]
					var s_list: Array = crop_def.get("seasons", [])
					var native_season: bool = TimeManager.get_season() in s_list
					in_season = native_season or greenhouse_blessing
					var s_names: Array[String] = []
					for s in s_list:
						s_names.append(TimeManager.season_label_id(str(s)))
					var tag_mark: String = "✓" if native_season else ("★" if greenhouse_blessing else "✗")
					season_tag = " [%s %s]" % ["/".join(s_names), tag_mark]
					var days: int = int(crop_def.get("total_days", 0))
					var harvest_id: String = str(crop_def.get("harvest_item_id", ""))
					var h_sell: int = int(GameData.get_item(harvest_id).get("sell_price", 0))
					if days > 0 and h_sell > 0:
						hint_text = "  %dh • Jual %dG" % [days, h_sell]
					break
		var item_box := VBoxContainer.new()
		item_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		item_box.add_theme_constant_override("separation", 1)
		var row := HBoxContainer.new()
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(ItemIconAtlas.create_icon_rect(item_id, 16))
		var btn := Button.new()
		btn.text = "%s%s - %dG" % [item_def.get("name", item_id), season_tag, eff_price]
		btn.custom_minimum_size.y = 40.0
		btn.add_theme_font_size_override("font_size", 10)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.pressed.connect(func(): _buy_item(item_id, base_price, 1, in_season))
		row.add_child(btn)
		var btn5 := Button.new()
		btn5.text = "x5 (%dG)" % (eff_price * 5)
		btn5.custom_minimum_size.y = 40.0
		btn5.add_theme_font_size_override("font_size", 10)
		btn5.pressed.connect(func(): _buy_item(item_id, base_price, 5, in_season))
		row.add_child(btn5)
		var btn10 := Button.new()
		btn10.text = "x10 (%dG)" % (eff_price * 10)
		btn10.custom_minimum_size.y = 40.0
		btn10.add_theme_font_size_override("font_size", 10)
		btn10.pressed.connect(func(): _buy_item(item_id, base_price, 10, in_season))
		row.add_child(btn10)
		item_box.add_child(row)
		if hint_text != "":
			var hint_lbl := Label.new()
			hint_lbl.text = hint_text
			hint_lbl.add_theme_font_size_override("font_size", 8)
			hint_lbl.add_theme_color_override("font_color", Color(0.86, 0.80, 0.66))
			item_box.add_child(hint_lbl)
		list_container.add_child(item_box)

	var upg_header := Label.new()
	upg_header.text = "── Upgrade Alat & Tas ──"
	upg_header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	upg_header.add_theme_color_override("font_color", Color(0.97, 0.87, 0.52))
	list_container.add_child(upg_header)

	if not InventoryManager.get_meta("watering_lv2", false):
		var upg_btn := Button.new()
		upg_btn.text = "Upgrade Penyiram Lv.2 (3 petak) - 150G + 2x Batang Tembaga"
		upg_btn.pressed.connect(func(): _try_buy_upgrade("watering_lv2", 150, Callable(), "bar_copper", 2))
		_add_icon_button_row("tool_watering_can", upg_btn)
	elif not InventoryManager.get_meta("watering_lv3", false):
		var upg3_btn := Button.new()
		upg3_btn.text = "Upgrade Penyiram Lv.3 (Hemat Stamina) - 400G + 2x Batang Besi"
		upg3_btn.pressed.connect(func(): _try_buy_upgrade("watering_lv3", 400, Callable(), "bar_iron", 2))
		_add_icon_button_row("tool_watering_can", upg3_btn)

	if not InventoryManager.get_meta("hoe_lv2", false):
		var hoe_btn := Button.new()
		hoe_btn.text = "Upgrade Cangkul Lv.2 (3 petak) - 200G + 2x Batang Tembaga"
		hoe_btn.pressed.connect(func(): _try_buy_upgrade("hoe_lv2", 200, Callable(), "bar_copper", 2))
		_add_icon_button_row("tool_hoe", hoe_btn)
	elif not InventoryManager.get_meta("hoe_lv3", false):
		var hoe3_btn := Button.new()
		hoe3_btn.text = "Upgrade Cangkul Lv.3 (Hemat Stamina) - 450G + 2x Batang Besi"
		hoe3_btn.pressed.connect(func(): _try_buy_upgrade("hoe_lv3", 450, Callable(), "bar_iron", 2))
		_add_icon_button_row("tool_hoe", hoe3_btn)

	if not InventoryManager.get_meta("bag_lv2", false):
		var bag_btn := Button.new()
		bag_btn.text = "Upgrade Tas (+12 Slot) - 250G"
		bag_btn.custom_minimum_size.y = 40.0
		bag_btn.add_theme_font_size_override("font_size", 10)
		bag_btn.pressed.connect(func():
			_try_buy_upgrade("bag_lv2", 250, func():
				for _k in range(12):
					InventoryManager.slots.append({})
				EventBus.inventory_updated.emit()))
		list_container.add_child(bag_btn)

	if not InventoryManager.get_meta("coop_lv2", false):
		var coop_btn := Button.new()
		coop_btn.text = "Perluas Kandang Lv.2 - 300G"
		coop_btn.custom_minimum_size.y = 40.0
		coop_btn.add_theme_font_size_override("font_size", 10)
		coop_btn.pressed.connect(func(): _try_buy_upgrade("coop_lv2", 300))
		list_container.add_child(coop_btn)

	if not InventoryManager.get_meta("pickaxe_lv2", false):
		var pick_btn := Button.new()
		pick_btn.text = "Upgrade Beliung Lv.2 (Tambang++) - 250G + 2x Batang Tembaga"
		pick_btn.pressed.connect(func(): _try_buy_upgrade("pickaxe_lv2", 250, Callable(), "bar_copper", 2))
		_add_icon_button_row("tool_pickaxe", pick_btn)
	elif not InventoryManager.get_meta("pickaxe_lv3", false):
		var pick3_btn := Button.new()
		pick3_btn.text = "Upgrade Beliung Lv.3 (Tambang+++) - 450G + 2x Batang Emas"
		pick3_btn.pressed.connect(func(): _try_buy_upgrade("pickaxe_lv3", 450, Callable(), "bar_gold", 2))
		_add_icon_button_row("tool_pickaxe", pick3_btn)

	if not InventoryManager.get_meta("rod_lv2", false):
		var rod_btn := Button.new()
		rod_btn.text = "Upgrade Joran Lv.2 (Pancing++) - 250G + 2x Batang Tembaga"
		rod_btn.pressed.connect(func(): _try_buy_upgrade("rod_lv2", 250, Callable(), "bar_copper", 2))
		_add_icon_button_row("tool_rod", rod_btn)
	elif not InventoryManager.get_meta("rod_lv3", false):
		var rod3_btn := Button.new()
		rod3_btn.text = "Upgrade Joran Lv.3 (Pancing+++) - 450G + 2x Batang Emas"
		rod3_btn.pressed.connect(func(): _try_buy_upgrade("rod_lv3", 450, Callable(), "bar_gold", 2))
		_add_icon_button_row("tool_rod", rod3_btn)

	var main_node := get_tree().current_scene
	var animal_mgr := main_node.get_node_or_null("AnimalManager") if main_node else null
	if animal_mgr:
		var anim_header := Label.new()
		anim_header.text = "── Ternak & Kandang ──"
		anim_header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		anim_header.add_theme_color_override("font_color", Color(0.97, 0.87, 0.52))
		list_container.add_child(anim_header)

		var hay_def := GameData.get_item("item_hay")
		var hay_price: int = _get_effective_price(int(hay_def.get("buy_price", 15)))
		var hay_row := HBoxContainer.new()
		hay_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hay_row.add_child(ItemIconAtlas.create_icon_rect("item_hay", 16))
		var hay_btn := Button.new()
		hay_btn.text = "%s - %dG" % [hay_def.get("name", "Jerami"), hay_price]
		hay_btn.custom_minimum_size.y = 40.0
		hay_btn.add_theme_font_size_override("font_size", 10)
		hay_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hay_btn.pressed.connect(func(): _buy_item("item_hay", int(hay_def.get("buy_price", 15)), 1, true))
		hay_row.add_child(hay_btn)
		var hay_btn5 := Button.new()
		hay_btn5.text = "x5 (%dG)" % (hay_price * 5)
		hay_btn5.custom_minimum_size.y = 40.0
		hay_btn5.add_theme_font_size_override("font_size", 10)
		hay_btn5.pressed.connect(func(): _buy_item("item_hay", int(hay_def.get("buy_price", 15)), 5, true))
		hay_row.add_child(hay_btn5)
		list_container.add_child(hay_row)

		var max_animals: int = animal_mgr.get_max_animals() if animal_mgr.has_method("get_max_animals") else (8 if InventoryManager.get_meta("coop_lv2", false) else 6)
		var max_chickens: int = animal_mgr.get_max_chickens() if animal_mgr.has_method("get_max_chickens") else (6 if InventoryManager.get_meta("coop_lv2", false) else 4)
		var max_cows: int = animal_mgr.get_max_cows() if animal_mgr.has_method("get_max_cows") else (4 if InventoryManager.get_meta("coop_lv2", false) else 2)
		var cur_count: int = animal_mgr.animals.size()
		for a_def in [
			{ "type": "chicken", "label": "Beli Ayam", "price": 120, "cap": max_chickens },
			{ "type": "cow", "label": "Beli Sapi", "price": 250, "cap": max_cows },
			{ "type": "spirit_fox", "label": "Beli Rubah Roh", "price": 400, "cap": max_animals },
			{ "type": "slime", "label": "Beli Slime", "price": 320, "cap": max_animals }
		]:
			var type_count: int = animal_mgr.get_animal_count_by_type(a_def["type"]) if animal_mgr.has_method("get_animal_count_by_type") else cur_count
			var can_buy: bool = animal_mgr.can_buy_animal(a_def["type"]) if animal_mgr.has_method("can_buy_animal") else (cur_count < max_animals)
			var abtn := Button.new()
			abtn.text = "%s (%d/%d) - %dG" % [a_def["label"], type_count, a_def["cap"], a_def["price"]]
			abtn.custom_minimum_size.y = 40.0
			abtn.add_theme_font_size_override("font_size", 10)
			abtn.disabled = not can_buy
			abtn.pressed.connect(func():
				if not can_buy:
					EventBus.toast_requested.emit("Kandang penuh atau batas jenis tercapai!")
					return
				if InventoryManager.gold < int(a_def["price"]):
					EventBus.toast_requested.emit("Emas tidak cukup!")
					return
				if animal_mgr.add_animal(a_def["type"], "%s #%d" % [a_def["type"].capitalize(), animal_mgr.animals.size() + 1]):
					InventoryManager.add_gold(-int(a_def["price"]))
					AudioManager.play_sfx_named("animal_happy")
					EventBus.toast_requested.emit("%s ditambahkan ke kandang!" % a_def["label"])
				_rebuild_list())
			list_container.add_child(abtn)

	var deco_header := Label.new()
	deco_header.text = "── Dekorasi Kebun ──"
	deco_header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	deco_header.add_theme_color_override("font_color", Color(0.97, 0.87, 0.52))
	list_container.add_child(deco_header)
	for deco_id in ["deco_lantern", "deco_stone_path", "deco_fence", "deco_flower_pot", "deco_bench"]:
		var d_def := GameData.get_item(deco_id)
		var d_base: int = int(d_def.get("buy_price", 20))
		var d_eff: int = _get_effective_price(d_base)
		var d_row := HBoxContainer.new()
		d_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		d_row.add_child(ItemIconAtlas.create_icon_rect(deco_id, 16))
		var d_btn := Button.new()
		d_btn.text = "%s - %dG" % [d_def.get("name", deco_id), d_eff]
		d_btn.custom_minimum_size.y = 40.0
		d_btn.add_theme_font_size_override("font_size", 10)
		d_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		d_btn.pressed.connect(func(): _buy_item(deco_id, d_base, 1, true))
		d_row.add_child(d_btn)
		if deco_id in ["deco_fence", "deco_stone_path"]:
			var d_btn5 := Button.new()
			d_btn5.text = "x5 (%dG)" % (d_eff * 5)
			d_btn5.custom_minimum_size.y = 40.0
			d_btn5.add_theme_font_size_override("font_size", 10)
			d_btn5.pressed.connect(func(): _buy_item(deco_id, d_base, 5, true))
			d_row.add_child(d_btn5)
		list_container.add_child(d_row)

	if not InventoryManager.get_meta("wisp_helper", false):
		var wisp_btn := Button.new()
		wisp_btn.text = "Panggil Roh Wisp (Siram Otomatis) - 400G"
		wisp_btn.custom_minimum_size.y = 40.0
		wisp_btn.add_theme_font_size_override("font_size", 10)
		wisp_btn.pressed.connect(func(): _try_buy_upgrade("wisp_helper", 400))
		list_container.add_child(wisp_btn)

	var mat_header := Label.new()
	mat_header.text = "── Bahan Bangunan ──"
	mat_header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mat_header.add_theme_color_override("font_color", Color(0.97, 0.87, 0.52))
	list_container.add_child(mat_header)
	for mat_id in ["res_wood", "res_stone"]:
		var m_def := GameData.get_item(mat_id)
		var m_base: int = int(m_def.get("buy_price", 10))
		var m_eff: int = _get_effective_price(m_base)
		var m_row := HBoxContainer.new()
		m_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		m_row.add_child(ItemIconAtlas.create_icon_rect(mat_id, 16))
		var m_btn := Button.new()
		m_btn.text = "%s - %dG" % [m_def.get("name", mat_id), m_eff]
		m_btn.custom_minimum_size.y = 40.0
		m_btn.add_theme_font_size_override("font_size", 10)
		m_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		m_btn.pressed.connect(func(): _buy_item(mat_id, m_base, 1, true))
		m_row.add_child(m_btn)
		var m_btn5 := Button.new()
		m_btn5.text = "x5 (%dG)" % (m_eff * 5)
		m_btn5.custom_minimum_size.y = 40.0
		m_btn5.add_theme_font_size_override("font_size", 10)
		m_btn5.pressed.connect(func(): _buy_item(mat_id, m_base, 5, true))
		m_row.add_child(m_btn5)
		list_container.add_child(m_row)

	var house_header := Label.new()
	house_header.text = "── Upgrade Rumah ──"
	house_header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	house_header.add_theme_color_override("font_color", Color(0.97, 0.87, 0.52))
	list_container.add_child(house_header)
	if InventoryManager.house_level < 2:
		var h2_btn := Button.new()
		h2_btn.text = "Rumah Dapur Lv.2 (Stamina 300) - 1500G + 20 Kayu + 15 Batu"
		h2_btn.custom_minimum_size.y = 40.0
		h2_btn.add_theme_font_size_override("font_size", 10)
		h2_btn.pressed.connect(func():
			_try_buy_multi_upgrade(1500, {"res_wood": 20, "res_stone": 15}, func():
				InventoryManager.set_house_level(2)
				EventBus.toast_requested.emit("Rumah Dapur Lv.2 selesai! Dapur terbuka & Stamina 300.")
			))
		list_container.add_child(h2_btn)
	elif InventoryManager.house_level < 3:
		var h3_btn := Button.new()
		h3_btn.text = "Vila Kebun Lv.3 (Stamina 350, 100%% Pulih) - 4000G + 30 Kayu + 10 Besi + 5 Emas"
		h3_btn.custom_minimum_size.y = 40.0
		h3_btn.add_theme_font_size_override("font_size", 10)
		h3_btn.pressed.connect(func():
			_try_buy_multi_upgrade(4000, {"res_wood": 30, "ore_iron": 10, "ore_gold": 5}, func():
				InventoryManager.set_house_level(3)
				EventBus.toast_requested.emit("Vila Kebun Lv.3 selesai! Stamina 350 & Pulih 100%.")
			))
		list_container.add_child(h3_btn)
	else:
		var hmax := Label.new()
		hmax.text = "Vila Kebun Lv.3 (Maksimal)"
		hmax.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hmax.theme_type_variation = &"WoodLabel"
		list_container.add_child(hmax)

	var rec_header := Label.new()
	rec_header.text = "── Resep Masakan ──"
	rec_header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rec_header.add_theme_color_override("font_color", Color(0.97, 0.87, 0.52))
	list_container.add_child(rec_header)
	for rec in GameData.recipes:
		if str(rec.get("unlock", "")) == "shop":
			var rid: String = str(rec.get("id", ""))
			var out_id: String = str(rec.get("output_item_id", ""))
			var out_name: String = str(GameData.get_item(out_id).get("name", rid))
			var rprice: int = _get_effective_price(int(rec.get("shop_price", 150)))
			var rbtn := Button.new()
			if InventoryManager.is_recipe_unlocked(rid, "shop"):
				rbtn.text = "✓ Resep %s (Sudah Dibuka)" % out_name
				rbtn.disabled = true
			else:
				rbtn.text = "Buka Resep: %s - %dG" % [out_name, rprice]
				rbtn.pressed.connect(func():
					if InventoryManager.gold < rprice:
						EventBus.toast_requested.emit("Emas tidak cukup!")
						return
					InventoryManager.add_gold(-rprice)
					InventoryManager.unlock_recipe(rid)
					AudioManager.play_sfx_named("quest_complete")
					EventBus.toast_requested.emit("Resep %s terbuka!" % out_name)
					_rebuild_list())
			_add_icon_button_row(out_id, rbtn)
	if scroll_container != null:
		scroll_container.set_deferred("scroll_vertical", saved_scroll)

func _try_buy_upgrade(meta_key: String, cost: int, on_success: Callable = Callable(), req_item: String = "", req_qty: int = 0) -> void:
	if InventoryManager.gold < cost:
		AudioManager.play_tone(220.0, 0.1)
		EventBus.toast_requested.emit("Emas tidak cukup!")
		return
	if req_item != "" and req_qty > 0:
		if InventoryManager.count_item(req_item) < req_qty:
			var item_name: String = GameData.get_item(req_item).get("name", req_item)
			AudioManager.play_tone(220.0, 0.1)
			EventBus.toast_requested.emit("Butuh %dx %s!" % [req_qty, item_name])
			return
		InventoryManager.remove_item(req_item, req_qty)
	InventoryManager.add_gold(-cost)
	InventoryManager.set_meta(meta_key, true)
	if on_success.is_valid():
		on_success.call()
	AudioManager.play_sfx_named("quest_complete")
	_rebuild_list()

func _try_buy_multi_upgrade(cost: int, reqs: Dictionary, on_success: Callable) -> void:
	if InventoryManager.gold < cost:
		AudioManager.play_tone(220.0, 0.1)
		EventBus.toast_requested.emit("Emas tidak cukup!")
		return
	for item_id in reqs.keys():
		var need: int = int(reqs[item_id])
		if InventoryManager.count_item(str(item_id)) < need:
			var item_name: String = GameData.get_item(str(item_id)).get("name", str(item_id))
			AudioManager.play_tone(220.0, 0.1)
			EventBus.toast_requested.emit("Butuh %dx %s!" % [need, item_name])
			return
	for item_id in reqs.keys():
		InventoryManager.remove_item(str(item_id), int(reqs[item_id]))
	InventoryManager.add_gold(-cost)
	if on_success.is_valid():
		on_success.call()
	AudioManager.play_sfx_named("quest_complete")
	_rebuild_list()

func _get_effective_price(price: int) -> int:
	var is_fest: bool = TimeManager.get_today_festival() != ""
	return int(round(price * 0.8)) if is_fest else price

func _buy_item(item_id: String, price: int, qty: int = 1, in_season: bool = true) -> void:
	var greenhouse_blessing: bool = is_instance_valid(InventoryManager) and InventoryManager.ancient_tree_restored
	if item_id.begins_with("seed_") and not in_season and not greenhouse_blessing:
		AudioManager.play_tone(220.0, 0.1)
		EventBus.toast_requested.emit("Benih ini tidak cocok untuk musim sekarang!")
		return
	var unit_price: int = _get_effective_price(price)
	var total_cost: int = unit_price * qty
	if InventoryManager.gold < total_cost:
		AudioManager.play_tone(220.0, 0.1)
		EventBus.toast_requested.emit("Emas tidak cukup!")
		return
	if InventoryManager.add_item(item_id, qty):
		InventoryManager.add_gold(-total_cost)
		AudioManager.play_sfx_named("coin")
		var item_name: String = GameData.get_item(item_id).get("name", item_id)
		EventBus.toast_requested.emit("Beli: %s x%d" % [item_name, qty])
	else:
		EventBus.toast_requested.emit("Tas penuh!")
