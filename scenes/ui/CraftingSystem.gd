extends Node

func can_craft(recipe: Dictionary) -> bool:
	for ing in recipe.get("ingredients", []):
		if InventoryManager.count_item(str(ing["item_id"])) < int(ing["qty"]):
			return false
	return true

func craft(recipe: Dictionary) -> bool:
	if not can_craft(recipe):
		return false
	var backup: Array[Dictionary] = []
	for slot in InventoryManager.slots:
		backup.append(slot.duplicate(true))
	for ing in recipe.get("ingredients", []):
		if not InventoryManager.remove_item(str(ing["item_id"]), int(ing["qty"])):
			InventoryManager.slots = backup
			EventBus.inventory_updated.emit()
			return false
	var out_id: String = str(recipe.get("output_item_id", ""))
	var out_qty: int = int(recipe.get("output_qty", 1))
	if not InventoryManager.add_item(out_id, out_qty):
		InventoryManager.slots = backup
		EventBus.inventory_updated.emit()
		EventBus.toast_requested.emit("Tas penuh! Kosongkan slot terlebih dahulu.")
		return false
	return true
