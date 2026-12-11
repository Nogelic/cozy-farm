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
var smart_auto_tool: bool = true
var active_slot: int = 0
var slots: Array[Dictionary] = [] # [{ "item_id": String, "qty": int }]
var discovered_items: Dictionary = {}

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

func _on_day_started(_year: int, _season: String, _day: int, _weather: String = "") -> void:
	if has_meta("active_buff"):
		remove_meta("active_buff")

func get_active_item() -> Dictionary:
	if active_slot < 0 or active_slot >= slots.size():
		return {}
	return slots[active_slot]

func set_active_slot(index: int) -> void:
	if index >= 0 and index < HOTBAR_SIZE:
		active_slot = index
		EventBus.active_hotbar_changed.emit(active_slot)

func can_add_item(item_id: String, qty: int, quality: int = 0) -> bool:
	var item_def: Dictionary = GameData.get_item(item_id)
	if item_def.is_empty() or qty <= 0:
		return false
	var stack_max: int = int(item_def.get("stack_max", 99))
	var remaining: int = qty
	for slot in slots:
		if slot.is_empty():
			remaining -= stack_max
		elif slot.get("item_id", "") == item_id and int(slot.get("quality", 0)) == quality:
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

func add_item(item_id: String, qty: int, quality: int = 0) -> bool:
	if not can_add_item(item_id, qty, quality):
		return false
	var item_def: Dictionary = GameData.get_item(item_id)
	discovered_items[item_id] = true
	var stack_max: int = item_def.get("stack_max", 99)

	# Stack onto existing slots first
	for i in range(slots.size()):
		if slots[i].get("item_id", "") == item_id and slots[i].get("quality", 0) == quality and slots[i].get("qty", 0) < stack_max:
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
			slots[i] = { "item_id": item_id, "qty": to_add, "quality": quality }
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
		EventBus.toast_requested.emit("Stamina & Mana sudah penuh!")
		return false
	if remove_item_at(slot_index, 1):
		if energy > 0:
			restore_stamina(energy)
		if mana_gain > 0:
			restore_mana(mana_gain)
		if not buff.is_empty():
			set_meta("active_buff", buff.duplicate())
			EventBus.toast_requested.emit("Buff aktif: %s!" % str(buff.get("label", buff.get("type", "Boost"))))
		return true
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
	EventBus.inventory_updated.emit()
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
