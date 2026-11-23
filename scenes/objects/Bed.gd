extends Node

@export var shipping_bin_path: NodePath
@export var farm_tile_manager_path: NodePath

func _ready() -> void:
	EventBus.sleep_requested.connect(_on_sleep_requested)

func _on_sleep_requested() -> void:
	var bin := get_node_or_null(shipping_bin_path)
	if bin and bin.has_method("process_overnight_sales"):
		bin.process_overnight_sales()

	InventoryManager.restore_full_stamina()
	TimeManager.advance_day(false)

	var farm := get_node_or_null(farm_tile_manager_path)
	var tiles_data: Dictionary = farm.tiles if farm else {}
	SaveManager.save_game(tiles_data, [])
