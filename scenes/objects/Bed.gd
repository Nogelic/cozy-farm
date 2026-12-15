extends Node

@export var shipping_bin_path: NodePath
@export var farm_tile_manager_path: NodePath

func _ready() -> void:
	EventBus.sleep_requested.connect(_on_sleep_requested)
	EventBus.passed_out_overnight.connect(_on_passed_out_overnight)

func _on_sleep_requested() -> void:
	_process_sleep(false)

func _on_passed_out_overnight() -> void:
	_process_sleep(true)

func _process_sleep(passed_out: bool) -> void:
	var recap: Dictionary = { "total": 0, "items": [] }
	var bin := get_node_or_null(shipping_bin_path)
	if bin and bin.has_method("process_overnight_sales_detailed"):
		recap = bin.process_overnight_sales_detailed()
	elif bin and bin.has_method("process_overnight_sales"):
		recap["total"] = bin.process_overnight_sales()

	if not passed_out:
		InventoryManager.restore_full_stamina()
	EventBus.tutorial_action.emit("slept")
	TimeManager.advance_day(passed_out)

	EventBus.sleep_recap_ready.emit(recap["total"], recap["items"])
	if passed_out:
		if InventoryManager.house_level >= 3:
			EventBus.toast_requested.emit("Pingsan kemalaman! Vila Lv3 memulihkan 100% stamina.")
		else:
			EventBus.toast_requested.emit("Pingsan kemalaman! Biaya klinik dipotong & stamina 50%.")
