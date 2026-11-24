extends Node2D

const INTERACT_RANGE: float = 28.0

@onready var player: CharacterBody2D = $Player
@onready var farm_tiles: Node2D = $FarmTileManager
@onready var bed: Node2D = $Bed
@onready var shipping_bin: Node2D = $ShippingBin
@onready var shop_counter: Node2D = $ShopCounter
@onready var npc_aria: CharacterBody2D = $NPCAria

func _ready() -> void:
	EventBus.action_button_pressed.connect(_on_action_pressed)
	var saved: Dictionary = SaveManager.load_game()
	if not saved.is_empty():
		farm_tiles.set_tiles_data(saved.get("farm_tiles", {}))
		var bin_items: Array = saved.get("shipping_bin", [])
		for entry in bin_items:
			if typeof(entry) == TYPE_DICTIONARY:
				shipping_bin.queued_items.append(entry)

func _process(_delta: float) -> void:
	if player and farm_tiles:
		farm_tiles.set_target_grid_pos(player.get_target_grid_pos())

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		SaveManager.save_game(farm_tiles.tiles, shipping_bin.queued_items)

func _on_action_pressed() -> void:
	if player.global_position.distance_to(bed.global_position) <= INTERACT_RANGE:
		EventBus.sleep_requested.emit()
		return

	if npc_aria and player.global_position.distance_to(npc_aria.global_position) <= INTERACT_RANGE:
		npc_aria.interact()
		return

	if shop_counter and player.global_position.distance_to(shop_counter.global_position) <= INTERACT_RANGE:
		EventBus.shop_requested.emit("seed_shop")
		return

	var active_item: Dictionary = InventoryManager.get_active_item()
	var item_id: String = active_item.get("item_id", "")

	if player.global_position.distance_to(shipping_bin.global_position) <= INTERACT_RANGE:
		if item_id != "" and not item_id.begins_with("tool_"):
			if InventoryManager.remove_item_at(InventoryManager.active_slot, 1):
				EventBus.item_shipped.emit(item_id, 1, 0)
		return

	var grid_pos: Vector2i = player.get_target_grid_pos()
	EventBus.tile_interacted.emit(grid_pos, item_id)
	farm_tiles.queue_redraw()
