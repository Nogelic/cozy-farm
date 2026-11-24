extends CanvasLayer

@onready var panel: PanelContainer = $Panel
@onready var list_container: VBoxContainer = $Panel/VBox/Scroll/List

var shop_items: Array[String] = ["seed_parsnip", "seed_strawberry", "seed_melon", "seed_pumpkin"]

func _ready() -> void:
	panel.visible = false
	EventBus.shop_requested.connect(_on_shop_requested)

func _on_shop_requested(_shop_id: String) -> void:
	_rebuild_list()
	panel.visible = true
	TimeManager.is_paused = true

func close_shop() -> void:
	panel.visible = false
	TimeManager.is_paused = false

func _rebuild_list() -> void:
	for child in list_container.get_children():
		child.queue_free()

	for item_id in shop_items:
		var item_def := GameData.get_item(item_id)
		var price: int = item_def.get("buy_price", 0)
		var btn := Button.new()
		btn.text = "%s - %dg" % [item_def.get("name", item_id), price]
		btn.pressed.connect(func(): _buy_item(item_id, price))
		list_container.add_child(btn)

func _buy_item(item_id: String, price: int) -> void:
	if InventoryManager.gold >= price:
		if InventoryManager.add_item(item_id, 1):
			InventoryManager.add_gold(-price)
			AudioManager.play_tone(587.33, 0.08, 0.2)
