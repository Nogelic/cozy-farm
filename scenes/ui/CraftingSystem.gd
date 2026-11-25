extends Node

func can_craft(recipe: Dictionary) -> bool:
	for ing in recipe.get("ingredients", []):
		if _count_item(ing["item_id"]) < ing["qty"]:
			return false
	return true

func craft(recipe: Dictionary) -> bool:
	if not can_craft(recipe):
		return false
	for ing in recipe.get("ingredients", []):
		_consume_item(ing["item_id"], ing["qty"])
	return InventoryManager.add_item(recipe["output_item_id"], recipe.get("output_qty", 1))

func _count_item(item_id: String) -> int:
	var total: int = 0
	for slot in InventoryManager.slots:
		if slot.get("item_id", "") == item_id:
			total += slot.get("quantity", slot.get("qty", 0))
	return total

func _consume_item(item_id: String, qty: int) -> void:
	var remaining: int = qty
	for i in range(InventoryManager.slots.size()):
		if InventoryManager.slots[i].get("item_id", "") == item_id:
			var slot_qty: int = InventoryManager.slots[i].get("quantity", InventoryManager.slots[i].get("qty", 0))
			var take: int = mini(remaining, slot_qty)
			InventoryManager.remove_item_at(i, take)
			remaining -= take
			if remaining <= 0:
				return
