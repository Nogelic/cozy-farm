extends Node

const HOTBAR_SIZE: int = 12
const MAX_SLOTS: int = 24
const BASE_WATER_CAPACITY: int = 20

var gold: int = 500
var stamina: int = 270
var max_stamina: int = 270
var mana: int = 100
var max_mana: int = 100
var water_charge: int = BASE_WATER_CAPACITY
var house_level: int = 1
var smart_auto_tool: bool = true
var active_slot: int = 0
var slots: Array[Dictionary] = [] # [{ "item_id": String, "qty": int }]
var discovered_items: Dictionary = {}
var almanac: Dictionary = {} # item_id -> total count harvested/caught/foraged
var claimed_almanac_rewards: Array[String] = []
var ancient_tree_restored: bool = false
var daily_orders: Array[Dictionary] = []
var festival_trophies: Dictionary = {}
var festival_entered_season: String = ""
var unlocked_recipes: Array[String] = []

func _ready() -> void:
	slots.resize(MAX_SLOTS)
	for i in range(MAX_SLOTS):
		slots[i] = {}
	# Starter kit
	add_item("tool_hoe", 1)
	add_item("tool_watering_can", 1)
	add_item("tool_scythe", 1)
	add_item("tool_axe", 1)
	add_item("tool_pickaxe", 1)
	add_item("tool_rod", 1)
	add_item("seed_parsnip", 15)
	if EventBus.has_signal("day_started"):
		EventBus.day_started.connect(_on_day_started)
		EventBus.day_started.connect(func(_y, _s, _d, _w): generate_daily_orders())
	if EventBus.has_signal("minute_changed"):
		EventBus.minute_changed.connect(_on_minute_changed_buff)
	generate_daily_orders()

func _on_day_started(_year: int, _season: String, _day: int, _weather: String = "") -> void:
	if has_meta("active_buff"):
		remove_meta("active_buff")
		if EventBus.has_signal("buff_changed"):
			EventBus.buff_changed.emit({})

func _on_minute_changed_buff(_year: int, _season: String, _day: int, minute: int) -> void:
	if not has_meta("active_buff"):
		return
	var b: Variant = get_meta("active_buff", {})
	if typeof(b) == TYPE_DICTIONARY:
		var exp_min: int = int((b as Dictionary).get("expires_at_minute", 0))
		if exp_min > 0 and minute >= exp_min:
			remove_meta("active_buff")
			if EventBus.has_signal("buff_changed"):
				EventBus.buff_changed.emit({})
			EventBus.toast_requested.emit("Efek buff makanan habis.")

func reset_state() -> void:
	gold = 500
	max_stamina = 270
	stamina = 270
	max_mana = 100
	mana = 100
	water_charge = BASE_WATER_CAPACITY
	house_level = 1
	active_slot = 0
	slots.resize(MAX_SLOTS)
	for i in range(MAX_SLOTS):
		slots[i] = {}
	discovered_items.clear()
	almanac.clear()
	claimed_almanac_rewards.clear()
	ancient_tree_restored = false
	festival_trophies.clear()
	festival_entered_season = ""
	unlocked_recipes.clear()
	if is_instance_valid(SaveManager) and SaveManager.has_method("_reset_player_meta_for_load"):
		SaveManager._reset_player_meta_for_load()
	add_item("tool_hoe", 1)
	add_item("tool_watering_can", 1)
	add_item("tool_scythe", 1)
	add_item("tool_axe", 1)
	add_item("tool_pickaxe", 1)
	add_item("tool_rod", 1)
	add_item("seed_parsnip", 15)
	generate_daily_orders()
	EventBus.inventory_updated.emit()
	EventBus.active_hotbar_changed.emit(active_slot)
	EventBus.gold_changed.emit(gold, 0)
	EventBus.stamina_changed.emit(stamina, max_stamina)
	EventBus.mana_changed.emit(mana, max_mana)
	EventBus.water_charge_changed.emit(get_watering_can_charge(), get_watering_can_max())
	EventBus.house_upgraded.emit(house_level)

func set_house_level(lvl: int) -> void:
	house_level = clampi(lvl, 1, 3)
	if house_level == 2:
		max_stamina = maxi(max_stamina, 300)
		stamina = max_stamina
	elif house_level >= 3:
		max_stamina = maxi(max_stamina, 350)
		stamina = max_stamina
	EventBus.stamina_changed.emit(stamina, max_stamina)
	EventBus.house_upgraded.emit(house_level)

func get_active_item() -> Dictionary:
	if active_slot < 0 or active_slot >= slots.size():
		return {}
	return slots[active_slot]

func set_active_slot(index: int) -> void:
	if index >= 0 and index < HOTBAR_SIZE:
		active_slot = index
		EventBus.active_hotbar_changed.emit(active_slot)

func can_add_item(item_id: String, qty: int, quality: int = 0, sell_price_override: int = 0) -> bool:
	var item_def: Dictionary = GameData.get_item(item_id)
	if item_def.is_empty() or qty <= 0:
		return false
	var stack_max: int = int(item_def.get("stack_max", 99))
	var remaining: int = qty
	for slot in slots:
		if slot.is_empty():
			remaining -= stack_max
		elif slot.get("item_id", "") == item_id and int(slot.get("quality", 0)) == quality and int(slot.get("sell_price_override", 0)) == sell_price_override:
			var cur_qty: int = int(slot.get("qty", slot.get("quantity", 0)))
			if cur_qty < stack_max:
				remaining -= (stack_max - cur_qty)
		if remaining <= 0:
			return true
	return remaining <= 0

func count_item(item_id: String) -> int:
	var total: int = 0
	for slot in slots:
		if slot.get("item_id", "") == item_id:
			total += int(slot.get("qty", slot.get("quantity", 0)))
	return total

func remove_item(item_id: String, qty: int = 1) -> bool:
	if qty <= 0 or count_item(item_id) < qty:
		return false
	var remaining: int = qty
	# Consume lowest quality first so starred items are preserved
	for q in range(3):
		for i in range(slots.size()):
			var slot: Dictionary = slots[i]
			if slot.get("item_id", "") == item_id and int(slot.get("quality", 0)) == q:
				var slot_qty: int = int(slot.get("qty", slot.get("quantity", 0)))
				var take: int = mini(remaining, slot_qty)
				if take > 0:
					slots[i]["qty"] = slot_qty - take
					if slots[i]["qty"] <= 0:
						slots[i] = {}
					remaining -= take
					if remaining <= 0:
						EventBus.inventory_updated.emit()
						return true
	EventBus.inventory_updated.emit()
	return remaining <= 0

func add_item(item_id: String, qty: int, quality: int = 0, sell_price_override: int = 0) -> bool:
	if not can_add_item(item_id, qty, quality, sell_price_override):
		return false
	var item_def: Dictionary = GameData.get_item(item_id)
	discovered_items[item_id] = true
	var stack_max: int = item_def.get("stack_max", 99)

	# Stack onto existing slots first
	for i in range(slots.size()):
		if slots[i].get("item_id", "") == item_id and int(slots[i].get("quality", 0)) == quality and int(slots[i].get("sell_price_override", 0)) == sell_price_override and slots[i].get("qty", 0) < stack_max:
			var space: int = stack_max - slots[i]["qty"]
			var to_add: int = mini(space, qty)
			slots[i]["qty"] += to_add
			qty -= to_add
			if qty == 0:
				EventBus.inventory_updated.emit()
				return true

	# Place in empty slots
	for i in range(slots.size()):
		if slots[i].is_empty():
			var to_add: int = mini(stack_max, qty)
			var entry: Dictionary = { "item_id": item_id, "qty": to_add, "quality": quality }
			if sell_price_override > 0:
				entry["sell_price_override"] = sell_price_override
			slots[i] = entry
			qty -= to_add
			if qty == 0:
				EventBus.inventory_updated.emit()
				return true

	EventBus.inventory_updated.emit()
	return qty == 0

func remove_item_at(slot_index: int, qty: int = 1) -> bool:
	if slot_index < 0 or slot_index >= slots.size() or slots[slot_index].is_empty():
		return false
	if slots[slot_index]["qty"] < qty:
		return false
	slots[slot_index]["qty"] -= qty
	if slots[slot_index]["qty"] <= 0:
		slots[slot_index] = {}
	EventBus.inventory_updated.emit()
	return true

func consume_stamina(amount: int) -> bool:
	if stamina < amount:
		return false
	stamina = maxi(0, stamina - amount)
	EventBus.stamina_changed.emit(stamina, max_stamina)
	return true

func restore_stamina(amount: int) -> void:
	stamina = mini(max_stamina, stamina + amount)
	EventBus.stamina_changed.emit(stamina, max_stamina)

func eat_item_at(slot_index: int) -> bool:
	if slot_index < 0 or slot_index >= slots.size() or slots[slot_index].is_empty():
		return false
	var item_id: String = slots[slot_index].get("item_id", "")
	var item_def: Dictionary = GameData.get_item(item_id)
	if not item_def.get("edible", false):
		return false
	var energy: int = item_def.get("energy_restore", 0)
	var mana_gain: int = item_def.get("mana_restore", 0)
	var quality: int = int(slots[slot_index].get("quality", 0))
	var mult: float = 1.5 if quality >= 2 else (1.25 if quality == 1 else 1.0)
	energy = int(round(energy * mult))
	mana_gain = int(round(mana_gain * mult))
	var buff: Dictionary = item_def.get("buff", {})
	if buff.is_empty() and (energy <= 0 or stamina >= max_stamina) and (mana_gain <= 0 or mana >= max_mana):
		EventBus.toast_requested.emit("Stamina sudah penuh!")
		return false
	if remove_item_at(slot_index, 1):
		if energy > 0:
			restore_stamina(energy)
		if mana_gain > 0:
			restore_mana(mana_gain)
		AudioManager.play_sfx_named("eat_food")
		if not buff.is_empty():
			var new_buff: Dictionary = buff.duplicate(true)
			var dur: int = int(new_buff.get("duration", 180))
			new_buff["expires_at_minute"] = TimeManager.minute_of_day + dur
			set_meta("active_buff", new_buff)
			if EventBus.has_signal("buff_changed"):
				EventBus.buff_changed.emit(new_buff)
			EventBus.toast_requested.emit("Buff aktif: %s!" % str(new_buff.get("label", new_buff.get("type", "Boost"))))
		return true
	return false

func has_active_buff(buff_type: String) -> bool:
	var b: Variant = get_meta("active_buff", {})
	if typeof(b) != TYPE_DICTIONARY or (b as Dictionary).is_empty():
		return false
	var t: String = str((b as Dictionary).get("type", ""))
	if buff_type == "speed_boost" or buff_type == "speed":
		return t == "speed_boost" or t == "speed"
	if buff_type == "mine_luck" or buff_type == "mining":
		return t == "mine_luck" or t == "mining"
	return t == buff_type

func get_effective_stamina_cost(base_cost: int) -> int:
	if has_active_buff("energy_saver"):
		return maxi(1, int(ceil(float(base_cost) * 0.5)))
	return base_cost

func unlock_recipe(recipe_id: String) -> bool:
	if recipe_id == "" or recipe_id in unlocked_recipes:
		return false
	unlocked_recipes.append(recipe_id)
	return true

func is_recipe_unlocked(recipe_id: String, unlock_rule: String = "starter") -> bool:
	if unlock_rule == "starter":
		return true
	if recipe_id in unlocked_recipes:
		return true
	if unlock_rule == "npc_aria":
		return FriendshipManager.get_hearts("npc_aria") >= 2
	if unlock_rule == "npc_bima":
		return FriendshipManager.get_hearts("npc_bima") >= 2
	return false

func restore_full_stamina() -> void:
	stamina = max_stamina
	mana = max_mana
	EventBus.stamina_changed.emit(stamina, max_stamina)
	EventBus.mana_changed.emit(mana, max_mana)

func consume_mana(amount: int) -> bool:
	if mana < amount:
		return false
	mana = maxi(0, mana - amount)
	EventBus.mana_changed.emit(mana, max_mana)
	return true

func restore_mana(amount: int) -> void:
	mana = mini(max_mana, mana + amount)
	EventBus.mana_changed.emit(mana, max_mana)

func add_gold(delta: int) -> void:
	gold = maxi(0, gold + delta)
	EventBus.gold_changed.emit(gold, delta)

func get_watering_can_max() -> int:
	if get_meta("watering_lv3", false):
		return 40
	if get_meta("watering_lv2", false):
		return 30
	return BASE_WATER_CAPACITY

func get_watering_can_charge() -> int:
	return clampi(water_charge, 0, get_watering_can_max())

func use_water_charge(amount: int = 1) -> bool:
	if amount <= 0:
		return true
	if water_charge < amount:
		return false
	water_charge = maxi(0, water_charge - amount)
	EventBus.water_charge_changed.emit(water_charge, get_watering_can_max())
	return true

func refill_watering_can() -> void:
	water_charge = get_watering_can_max()
	EventBus.water_charge_changed.emit(water_charge, water_charge)
	EventBus.inventory_updated.emit()

func find_hotbar_slot(item_id: String) -> int:
	var limit: int = mini(HOTBAR_SIZE, slots.size())
	for i in range(limit):
		if slots[i].get("item_id", "") == item_id:
			return i
	return -1

func record_almanac(item_id: String, qty: int = 1) -> void:
	if item_id == "" or qty <= 0:
		return
	almanac[item_id] = int(almanac.get(item_id, 0)) + qty
	discovered_items[item_id] = true

func get_almanac_count(item_id: String) -> int:
	return int(almanac.get(item_id, 0))

const ALMANAC_MILESTONES: Array[Dictionary] = [
	{ "id": "25", "pct": 25, "title": "Penjelajah Pemula", "gold": 500, "items": [{ "id": "seed_strawberry", "qty": 3 }], "desc": "500g + 3x Bibit Stroberi" },
	{ "id": "50", "pct": 50, "title": "Kolektor Desa", "gold": 1500, "items": [{ "id": "sprinkler_lv2", "qty": 1 }], "desc": "1500g + 1x Sprinkler Lv2" },
	{ "id": "75", "pct": 75, "title": "Ahli Panen", "gold": 3000, "items": [{ "id": "artisan_preserves_jar", "qty": 1 }, { "id": "artisan_cheese_press", "qty": 1 }], "desc": "3000g + Preserves Jar + Cheese Press" },
	{ "id": "100", "pct": 100, "title": "Master Almanac", "gold": 10000, "items": [{ "id": "trophy_ancient_tree", "qty": 1 }], "desc": "10000g + Piala Pohon Kuno + +10% Harga Jual" }
]

func get_almanac_progress() -> Dictionary:
	var total: int = 0
	var discovered: int = 0
	for item_id in GameData.items.keys():
		var item_def: Dictionary = GameData.items[item_id]
		if str(item_def.get("category", "")) == "trophy":
			continue
		total += 1
		if discovered_items.has(item_id):
			discovered += 1
	var pct: int = int(floor(float(discovered) * 100.0 / float(maxi(1, total))))
	return { "discovered": discovered, "total": total, "pct": pct }

func get_next_almanac_milestone() -> Dictionary:
	for m in ALMANAC_MILESTONES:
		if not (str(m["id"]) in claimed_almanac_rewards):
			return m
	return {}

func can_fit_items(items: Array) -> bool:
	var sim_slots: Array[Dictionary] = []
	sim_slots.resize(slots.size())
	for i in range(slots.size()):
		sim_slots[i] = slots[i].duplicate(true)
	for it in items:
		if typeof(it) != TYPE_DICTIONARY:
			continue
		var iid: String = str(it.get("id", it.get("item_id", "")))
		var qty: int = int(it.get("qty", 1))
		var quality: int = int(it.get("quality", 0))
		if iid == "" or qty <= 0:
			continue
		var item_def: Dictionary = GameData.get_item(iid)
		if item_def.is_empty():
			return false
		var stack_max: int = maxi(1, int(item_def.get("stack_max", 99)))
		var remaining: int = qty
		for i in range(sim_slots.size()):
			var s: Dictionary = sim_slots[i]
			if not s.is_empty() and str(s.get("item_id", "")) == iid and int(s.get("quality", 0)) == quality:
				var cur_qty: int = int(s.get("qty", s.get("quantity", 0)))
				if cur_qty < stack_max:
					var add_n: int = mini(stack_max - cur_qty, remaining)
					s["qty"] = cur_qty + add_n
					remaining -= add_n
					if remaining <= 0:
						break
		if remaining > 0:
			for i in range(sim_slots.size()):
				if sim_slots[i].is_empty():
					var add_n: int = mini(stack_max, remaining)
					sim_slots[i] = { "item_id": iid, "qty": add_n, "quality": quality }
					remaining -= add_n
					if remaining <= 0:
						break
		if remaining > 0:
			return false
	return true

func claim_almanac_milestone(milestone_id: String) -> Dictionary:
	var target: Dictionary = {}
	for m in ALMANAC_MILESTONES:
		if str(m["id"]) == milestone_id:
			target = m
			break
	if target.is_empty():
		return { "ok": false, "reason": "invalid_milestone" }
	if milestone_id in claimed_almanac_rewards:
		return { "ok": false, "reason": "already_claimed" }
	var prog: Dictionary = get_almanac_progress()
	if int(prog.get("pct", 0)) < int(target.get("pct", 0)):
		return { "ok": false, "reason": "not_reached" }
	var items: Array = target.get("items", [])
	if not can_fit_items(items):
		if is_instance_valid(EventBus):
			EventBus.toast_requested.emit("Tas penuh! Kosongkan slot untuk klaim hadiah Almanac.")
		return { "ok": false, "reason": "bag_full" }
	var added_items: Array[Dictionary] = []
	for it in items:
		var iid: String = str(it.get("id", ""))
		var iqty: int = int(it.get("qty", 1))
		var iqual: int = int(it.get("quality", 0))
		if iid == "" or iqty <= 0:
			continue
		if not add_item(iid, iqty, iqual):
			for prev in added_items:
				remove_item(str(prev["id"]), int(prev["qty"]))
			if is_instance_valid(EventBus):
				EventBus.toast_requested.emit("Tas penuh! Kosongkan slot untuk klaim hadiah Almanac.")
			return { "ok": false, "reason": "bag_full" }
		added_items.append({ "id": iid, "qty": iqty })
	add_gold(int(target.get("gold", 0)))
	claimed_almanac_rewards.append(milestone_id)
	if is_instance_valid(EventBus):
		EventBus.toast_requested.emit("Almanac %s%%: %s!" % [milestone_id, str(target.get("title", ""))])
	return { "ok": true, "milestone": target }

func get_sell_price_multiplier() -> float:
	return 1.1 if ("100" in claimed_almanac_rewards) else 1.0

func generate_daily_orders(seed_val: int = -1) -> void:
	var season: String = TimeManager.get_season() if is_instance_valid(TimeManager) else "spring"
	var day_num: int = TimeManager.day if is_instance_valid(TimeManager) else 1
	var s: int = seed_val if seed_val >= 0 else (day_num * 31 + TimeManager.season_index * 7)
	var pool: Array[Dictionary] = []
	match season:
		"summer":
			pool = [
				{ "item_id": "crop_melon", "required": 2, "reward_gold": 260, "npc_id": "npc_aria" },
				{ "item_id": "forage_berry", "required": 2, "reward_gold": 80, "npc_id": "npc_bima" },
				{ "item_id": "fish_tuna", "required": 2, "reward_gold": 190, "npc_id": "npc_bima" },
				{ "item_id": "ore_iron", "required": 3, "reward_gold": 90, "npc_id": "npc_bima" },
				{ "item_id": "gem_amethyst", "required": 1, "reward_gold": 120, "npc_id": "npc_aria" },
				{ "item_id": "forage_mushroom", "required": 2, "reward_gold": 95, "npc_id": "npc_aria" }
			]
		"fall":
			pool = [
				{ "item_id": "crop_pumpkin", "required": 2, "reward_gold": 280, "npc_id": "npc_bima" },
				{ "item_id": "forage_mushroom", "required": 2, "reward_gold": 95, "npc_id": "npc_aria" },
				{ "item_id": "fish_salmon", "required": 2, "reward_gold": 160, "npc_id": "npc_bima" },
				{ "item_id": "ore_gold", "required": 2, "reward_gold": 140, "npc_id": "npc_bima" },
				{ "item_id": "gem_ruby", "required": 1, "reward_gold": 200, "npc_id": "npc_aria" },
				{ "item_id": "fish_carp", "required": 2, "reward_gold": 120, "npc_id": "npc_aria" }
			]
		"winter":
			pool = [
				{ "item_id": "crop_glowshroom", "required": 2, "reward_gold": 260, "npc_id": "npc_aria" },
				{ "item_id": "fish_ice_perch", "required": 2, "reward_gold": 200, "npc_id": "npc_bima" },
				{ "item_id": "gem_emerald", "required": 1, "reward_gold": 240, "npc_id": "npc_aria" },
				{ "item_id": "ore_iron", "required": 3, "reward_gold": 90, "npc_id": "npc_bima" },
				{ "item_id": "fish_carp", "required": 2, "reward_gold": 120, "npc_id": "npc_bima" }
			]
		_:
			pool = [
				{ "item_id": "crop_parsnip", "required": 3, "reward_gold": 135, "npc_id": "npc_aria" },
				{ "item_id": "forage_berry", "required": 2, "reward_gold": 80, "npc_id": "npc_bima" },
				{ "item_id": "ore_copper", "required": 3, "reward_gold": 60, "npc_id": "npc_bima" },
				{ "item_id": "gem_quartz", "required": 1, "reward_gold": 75, "npc_id": "npc_aria" },
				{ "item_id": "fish_carp", "required": 2, "reward_gold": 120, "npc_id": "npc_bima" },
				{ "item_id": "crop_strawberry", "required": 2, "reward_gold": 210, "npc_id": "npc_aria" }
			]
	daily_orders.clear()
	for i in range(2):
		var pick: Dictionary = pool[(s + i * 2) % pool.size()].duplicate()
		var item_def := GameData.get_item(str(pick["item_id"]))
		pick["id"] = "order_%d_%d" % [day_num, i]
		pick["item_name"] = str(item_def.get("name", pick["item_id"]))
		pick["reward_hearts"] = 1
		pick["completed"] = false
		daily_orders.append(pick)

func fulfill_daily_order(order_index: int) -> bool:
	if order_index < 0 or order_index >= daily_orders.size():
		return false
	var order: Dictionary = daily_orders[order_index]
	if bool(order.get("completed", false)):
		return false
	var item_id: String = str(order.get("item_id", ""))
	var req: int = int(order.get("required", 1))
	if count_item(item_id) < req:
		EventBus.toast_requested.emit("Butuh %dx %s!" % [req, str(order.get("item_name", item_id))])
		return false
	if not remove_item(item_id, req):
		return false
	var gold_reward: int = int(order.get("reward_gold", 50))
	add_gold(gold_reward)
	var npc_id: String = str(order.get("npc_id", "npc_aria"))
	if npc_id == "aria":
		npc_id = "npc_aria"
	elif npc_id == "bima":
		npc_id = "npc_bima"
	if is_instance_valid(FriendshipManager) and FriendshipManager.has_method("add_points"):
		FriendshipManager.add_points(npc_id, 25)
		if FriendshipManager.has_method("check_and_grant_milestone"):
			var milestone: Dictionary = FriendshipManager.check_and_grant_milestone(npc_id)
			if not milestone.is_empty():
				EventBus.toast_requested.emit(str(milestone.get("reward_text", "")))
	order["completed"] = true
	AudioManager.play_sfx_named("coin")
	var npc_label: String = "Aria" if npc_id == "npc_aria" else ("Bima" if npc_id == "npc_bima" else npc_id.capitalize())
	EventBus.toast_requested.emit("Pesanan selesai! +%dg & +❤️ %s" % [gold_reward, npc_label])
	return true

func submit_festival_entry(item_id: String, quality: int = 0, slot_index: int = -1) -> Dictionary:
	var season_key: String = "%s_%d" % [TimeManager.get_season(), TimeManager.year]
	if festival_entered_season == season_key:
		return { "ok": false, "reason": "already_entered" }
	var item_def := GameData.get_item(item_id)
	var cat: String = str(item_def.get("category", ""))
	if not (cat in ["crop", "forage", "fish", "animal_product", "food", "artisan"]):
		return { "ok": false, "reason": "invalid_category" }
	var removed: bool = false
	if slot_index >= 0 and slot_index < slots.size() and str(slots[slot_index].get("item_id", "")) == item_id:
		quality = int(slots[slot_index].get("quality", quality))
		removed = remove_item_at(slot_index, 1)
	else:
		removed = remove_item(item_id, 1)
	if not removed:
		return { "ok": false, "reason": "missing_item" }
	var base_val: int = int(item_def.get("sell_price", 0))
	var score: int = base_val + quality * 60 + (45 if item_id.begins_with("prod_golden_") else 0)
	var rank: String = "Gold" if score >= 180 else ("Silver" if score >= 80 else "Bronze")
	var reward_gold: int = 250 if rank == "Gold" else (140 if rank == "Silver" else 75)
	add_gold(reward_gold)
	if is_instance_valid(FriendshipManager):
		FriendshipManager.add_points("npc_aria", 40)
		FriendshipManager.add_points("npc_bima", 40)
	festival_entered_season = season_key
	festival_trophies[season_key] = {
		"season": TimeManager.get_season(),
		"year": TimeManager.year,
		"rank": rank,
		"item_id": item_id,
		"item_name": str(item_def.get("name", item_id)),
		"score": score
	}
	AudioManager.play_sfx_named("festival_fanfare")
	EventBus.toast_requested.emit("Trofi %s! +%dg & +❤️ Warga!" % [rank, reward_gold])
	return { "ok": true, "rank": rank, "gold": reward_gold, "score": score }
