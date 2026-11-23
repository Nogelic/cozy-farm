extends Node

const HOTBAR_SIZE: int = 12
const MAX_SLOTS: int = 24

var gold: int = 500
var stamina: int = 270
var max_stamina: int = 270
var active_slot: int = 0
var slots: Array[Dictionary] = [] # [{ "item_id": String, "qty": int }]

func _ready() -> void:
	slots.resize(MAX_SLOTS)
	for i in range(MAX_SLOTS):
		slots[i] = {}
	# Starter kit
	add_item("tool_hoe", 1)
	add_item("tool_watering_can", 1)
	add_item("tool_scythe", 1)
	add_item("seed_parsnip", 15)

func get_active_item() -> Dictionary:
	if active_slot < 0 or active_slot >= slots.size():
		return {}
	return slots[active_slot]

func set_active_slot(index: int) -> void:
	if index >= 0 and index < HOTBAR_SIZE:
		active_slot = index
		EventBus.active_hotbar_changed.emit(active_slot)

func add_item(item_id: String, qty: int) -> bool:
	var item_def: Dictionary = GameData.get_item(item_id)
	if item_def.is_empty() or qty <= 0:
		return false
	var stack_max: int = item_def.get("stack_max", 99)

	# Stack onto existing slots first
	for i in range(MAX_SLOTS):
		if slots[i].get("item_id", "") == item_id and slots[i].get("qty", 0) < stack_max:
			var space: int = stack_max - slots[i]["qty"]
			var to_add: int = mini(space, qty)
			slots[i]["qty"] += to_add
			qty -= to_add
			if qty == 0:
				EventBus.inventory_updated.emit()
				return true

	# Place in empty slots
	for i in range(MAX_SLOTS):
		if slots[i].is_empty():
			var to_add: int = mini(stack_max, qty)
			slots[i] = { "item_id": item_id, "qty": to_add }
			qty -= to_add
			if qty == 0:
				EventBus.inventory_updated.emit()
				return true

	EventBus.inventory_updated.emit()
	return qty == 0

func remove_item_at(slot_index: int, qty: int = 1) -> bool:
	if slot_index < 0 or slot_index >= MAX_SLOTS or slots[slot_index].is_empty():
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

func restore_full_stamina() -> void:
	stamina = max_stamina
	EventBus.stamina_changed.emit(stamina, max_stamina)

func add_gold(delta: int) -> void:
	gold = maxi(0, gold + delta)
	EventBus.gold_changed.emit(gold, delta)
