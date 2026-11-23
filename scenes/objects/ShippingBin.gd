extends Node

var queued_items: Array[Dictionary] = [] # [{ "item_id": String, "qty": int, "quality": int }]

func _ready() -> void:
	EventBus.item_shipped.connect(_on_item_shipped)

func _on_item_shipped(item_id: String, qty: int, quality: int) -> void:
	queued_items.append({ "item_id": item_id, "qty": qty, "quality": quality })

func process_overnight_sales() -> int:
	var total: int = 0
	for entry in queued_items:
		var item_def := GameData.get_item(entry["item_id"])
		var base_price: int = item_def.get("sell_price", 0)
		var mult: float = 1.0
		match entry.get("quality", 0):
			1: mult = 1.25
			2: mult = 1.5
		total += int(floor(base_price * mult)) * entry.get("qty", 1)
	queued_items.clear()
	if total > 0:
		InventoryManager.add_gold(total)
	return total
