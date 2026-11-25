extends CanvasLayer

@onready var panel: PanelContainer = $Panel
@onready var list_container: VBoxContainer = $Panel/VBox/Scroll/List

var shop_items: Array[String] = ["seed_parsnip", "seed_strawberry", "seed_melon", "seed_pumpkin", "seed_moonberry", "seed_glowshroom"]
var _was_paused_before: bool = false

func _ready() -> void:
	panel.visible = false
	EventBus.shop_requested.connect(_on_shop_requested)

func _on_shop_requested(_shop_id: String) -> void:
	_was_paused_before = TimeManager.is_paused
	_rebuild_list()
	panel.visible = true
	TimeManager.is_paused = true

func close_shop() -> void:
	panel.visible = false
	TimeManager.is_paused = _was_paused_before

func _rebuild_list() -> void:
	for child in list_container.get_children():
		child.queue_free()

	if TimeManager.get_today_festival() != "":
		var fest_lbl := Label.new()
		fest_lbl.text = "★ Diskon Festival 20% Aktif!"
		fest_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.35))
		list_container.add_child(fest_lbl)

	for item_id in shop_items:
		var item_def := GameData.get_item(item_id)
		var price: int = item_def.get("buy_price", 0)
		var season_tag: String = ""
		if item_id.begins_with("seed_"):
			for cid in GameData.crops.keys():
				if GameData.crops[cid].get("seed_item_id", "") == item_id:
					var ok: bool = TimeManager.get_season() in GameData.crops[cid].get("seasons", [])
					season_tag = " [Musim ini]" if ok else " [Beda musim]"
					break
		var row := HBoxContainer.new()
		var btn := Button.new()
		btn.text = "%s%s - %dg" % [item_def.get("name", item_id), season_tag, price]
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.pressed.connect(func(): _buy_item(item_id, price, 1))
		row.add_child(btn)
		var btn5 := Button.new()
		btn5.text = "x5 (%dg)" % (price * 5)
		btn5.pressed.connect(func(): _buy_item(item_id, price, 5))
		row.add_child(btn5)
		list_container.add_child(row)

	if not InventoryManager.get_meta("watering_lv2", false):
		var upg_btn := Button.new()
		upg_btn.text = "Upgrade Penyiram Lv.2 (3 petak) - 150g + 2x Copper Bar"
		upg_btn.pressed.connect(func(): _try_buy_upgrade("watering_lv2", 150, Callable(), "bar_copper", 2))
		list_container.add_child(upg_btn)
	elif not InventoryManager.get_meta("watering_lv3", false):
		var upg3_btn := Button.new()
		upg3_btn.text = "Upgrade Penyiram Lv.3 (Hemat Stamina) - 400g + 2x Iron Bar"
		upg3_btn.pressed.connect(func(): _try_buy_upgrade("watering_lv3", 400, Callable(), "bar_iron", 2))
		list_container.add_child(upg3_btn)

	if not InventoryManager.get_meta("hoe_lv2", false):
		var hoe_btn := Button.new()
		hoe_btn.text = "Upgrade Cangkul Lv.2 (3 petak) - 200g + 2x Copper Bar"
		hoe_btn.pressed.connect(func(): _try_buy_upgrade("hoe_lv2", 200, Callable(), "bar_copper", 2))
		list_container.add_child(hoe_btn)
	elif not InventoryManager.get_meta("hoe_lv3", false):
		var hoe3_btn := Button.new()
		hoe3_btn.text = "Upgrade Cangkul Lv.3 (Hemat Stamina) - 450g + 2x Iron Bar"
		hoe3_btn.pressed.connect(func(): _try_buy_upgrade("hoe_lv3", 450, Callable(), "bar_iron", 2))
		list_container.add_child(hoe3_btn)

	if not InventoryManager.get_meta("bag_lv2", false):
		var bag_btn := Button.new()
		bag_btn.text = "Upgrade Tas (+12 Slot) - 250g"
		bag_btn.pressed.connect(func():
			_try_buy_upgrade("bag_lv2", 250, func():
				for _k in range(12):
					InventoryManager.slots.append({})
				EventBus.inventory_updated.emit()))
		list_container.add_child(bag_btn)

	if not InventoryManager.get_meta("coop_lv2", false):
		var coop_btn := Button.new()
		coop_btn.text = "Perluas Kandang Lv.2 - 300g"
		coop_btn.pressed.connect(func(): _try_buy_upgrade("coop_lv2", 300))
		list_container.add_child(coop_btn)

	if not InventoryManager.get_meta("pickaxe_lv2", false):
		var pick_btn := Button.new()
		pick_btn.text = "Upgrade Beliung Lv.2 (Tambang++) - 250g + 2x Copper Bar"
		pick_btn.pressed.connect(func(): _try_buy_upgrade("pickaxe_lv2", 250, Callable(), "bar_copper", 2))
		list_container.add_child(pick_btn)
	elif not InventoryManager.get_meta("pickaxe_lv3", false):
		var pick3_btn := Button.new()
		pick3_btn.text = "Upgrade Beliung Lv.3 (Tambang+++) - 450g + 2x Gold Bar"
		pick3_btn.pressed.connect(func(): _try_buy_upgrade("pickaxe_lv3", 450, Callable(), "bar_gold", 2))
		list_container.add_child(pick3_btn)

	if not InventoryManager.get_meta("rod_lv2", false):
		var rod_btn := Button.new()
		rod_btn.text = "Upgrade Joran Lv.2 (Pancing++) - 250g + 2x Copper Bar"
		rod_btn.pressed.connect(func(): _try_buy_upgrade("rod_lv2", 250, Callable(), "bar_copper", 2))
		list_container.add_child(rod_btn)
	elif not InventoryManager.get_meta("rod_lv3", false):
		var rod3_btn := Button.new()
		rod3_btn.text = "Upgrade Joran Lv.3 (Pancing+++) - 450g + 2x Gold Bar"
		rod3_btn.pressed.connect(func(): _try_buy_upgrade("rod_lv3", 450, Callable(), "bar_gold", 2))
		list_container.add_child(rod3_btn)

	var main_node := get_tree().current_scene
	var animal_mgr := main_node.get_node_or_null("AnimalManager") if main_node else null
	if animal_mgr:
		var max_animals: int = 8 if InventoryManager.get_meta("coop_lv2", false) else 4
		var cur_count: int = animal_mgr.animals.size()
		for a_def in [
			{ "type": "chicken", "label": "Beli Ayam", "price": 120 },
			{ "type": "cow", "label": "Beli Sapi", "price": 250 },
			{ "type": "spirit_fox", "label": "Beli Spirit Fox", "price": 400 },
			{ "type": "slime", "label": "Beli Slime", "price": 320 }
		]:
			var abtn := Button.new()
			abtn.text = "%s (%d/%d) - %dg" % [a_def["label"], cur_count, max_animals, a_def["price"]]
			abtn.disabled = cur_count >= max_animals
			abtn.pressed.connect(func():
				if animal_mgr.animals.size() >= max_animals:
					EventBus.toast_requested.emit("Kandang penuh! Upgrade Kandang Lv.2.")
					return
				if InventoryManager.gold < int(a_def["price"]):
					EventBus.toast_requested.emit("Gold tidak cukup!")
					return
				InventoryManager.add_gold(-int(a_def["price"]))
				animal_mgr.add_animal(a_def["type"], "%s #%d" % [a_def["type"].capitalize(), animal_mgr.animals.size() + 1])
				AudioManager.play_sfx_named("quest_complete")
				EventBus.toast_requested.emit("%s ditambahkan ke kandang!" % a_def["label"])
				_rebuild_list())
			list_container.add_child(abtn)

	if not InventoryManager.get_meta("wisp_helper", false):
		var wisp_btn := Button.new()
		wisp_btn.text = "Panggil Roh Wisp (Siram Otomatis) - 400g"
		wisp_btn.pressed.connect(func(): _try_buy_upgrade("wisp_helper", 400))
		list_container.add_child(wisp_btn)

	var animal_mgr := get_tree().current_scene.get_node_or_null("AnimalManager")
	if animal_mgr:
		var max_animals: int = 6 if InventoryManager.get_meta("coop_lv2", false) else 2
		var cur_count: int = animal_mgr.animals.size()
		var can_buy_animal: bool = cur_count < max_animals
		var chicken_btn := Button.new()
		chicken_btn.text = "Beli Ayam (%d/%d) - 150g" % [cur_count, max_animals]
		chicken_btn.disabled = not can_buy_animal
		chicken_btn.pressed.connect(func():
			if InventoryManager.gold >= 150 and animal_mgr.animals.size() < max_animals:
				InventoryManager.add_gold(-150)
				animal_mgr.add_animal("chicken", "Ayam-%d" % (animal_mgr.animals.size() + 1))
				AudioManager.play_sfx_named("quest_complete")
				_rebuild_list())
		list_container.add_child(chicken_btn)

		var cow_btn := Button.new()
		cow_btn.text = "Beli Sapi (%d/%d) - 300g" % [cur_count, max_animals]
		cow_btn.disabled = not can_buy_animal
		cow_btn.pressed.connect(func():
			if InventoryManager.gold >= 300 and animal_mgr.animals.size() < max_animals:
				InventoryManager.add_gold(-300)
				animal_mgr.add_animal("cow", "Sapi-%d" % (animal_mgr.animals.size() + 1))
				AudioManager.play_sfx_named("quest_complete")
				_rebuild_list())
		list_container.add_child(cow_btn)

		var fox_btn := Button.new()
		fox_btn.text = "Beli Rubah Roh (%d/%d) - 350g" % [cur_count, max_animals]
		fox_btn.disabled = not can_buy_animal
		fox_btn.pressed.connect(func():
			if InventoryManager.gold >= 350 and animal_mgr.animals.size() < max_animals:
				InventoryManager.add_gold(-350)
				animal_mgr.add_animal("spirit_fox", "Rubah-%d" % (animal_mgr.animals.size() + 1))
				AudioManager.play_sfx_named("quest_complete")
				_rebuild_list())
		list_container.add_child(fox_btn)

		var slime_btn := Button.new()
		slime_btn.text = "Beli Slime Jinak (%d/%d) - 220g" % [cur_count, max_animals]
		slime_btn.disabled = not can_buy_animal
		slime_btn.pressed.connect(func():
			if InventoryManager.gold >= 220 and animal_mgr.animals.size() < max_animals:
				InventoryManager.add_gold(-220)
				animal_mgr.add_animal("slime", "Slime-%d" % (animal_mgr.animals.size() + 1))
				AudioManager.play_sfx_named("quest_complete")
				_rebuild_list())
		list_container.add_child(slime_btn)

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

func _buy_item(item_id: String, price: int, qty: int = 1) -> void:
	var is_fest: bool = TimeManager.get_today_festival() != ""
	var unit_price: int = int(round(price * 0.8)) if is_fest else price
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
