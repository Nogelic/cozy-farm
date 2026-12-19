extends Node

var queued_items: Array[Dictionary] = [] # [{ "item_id": String, "qty": int, "quality": int }]

func _ready() -> void:
	EventBus.item_shipped.connect(_on_item_shipped)

func _on_item_shipped(item_id: String, qty: int, quality: int) -> void:
	queued_items.append({ "item_id": item_id, "qty": qty, "quality": quality })

func process_overnight_sales() -> int:
	var result: Dictionary = process_overnight_sales_detailed()
	return result["total"]

func process_overnight_sales_detailed() -> Dictionary:
	var total: int = 0
	var grouped: Dictionary = {}
	for entry in queued_items:
		var item_id: String = entry["item_id"]
		var item_def := GameData.get_item(item_id)
		var base_price: int = item_def.get("sell_price", 0)
		var mult: float = 1.0
		match entry.get("quality", 0):
			1: mult = 1.25
			2: mult = 1.5
		var qty: int = int(entry.get("qty", 1))
		var sell_bonus: float = InventoryManager.get_sell_price_multiplier() if is_instance_valid(InventoryManager) else 1.0
		var subtotal: int = int(floor(base_price * mult * sell_bonus)) * qty
		total += subtotal
		var item_name: String = item_def.get("name", item_id)
		if not grouped.has(item_name):
			grouped[item_name] = { "name": item_name, "qty": 0, "subtotal": 0 }
		grouped[item_name]["qty"] += qty
		grouped[item_name]["subtotal"] += subtotal
	var sold_items: Array = grouped.values()
	queued_items.clear()
	if total > 0:
		InventoryManager.add_gold(total)
	return { "total": total, "items": sold_items }
