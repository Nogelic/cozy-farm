extends PanelContainer

signal closed

var _list: VBoxContainer
var _craft_filter: String = "all"

func _ready() -> void:
	visible = false
	set_anchors_preset(Control.PRESET_CENTER)
	custom_minimum_size = Vector2(340, 220)
	offset_left = -170.0
	offset_top = -110.0
	offset_right = 170.0
	offset_bottom = 110.0
	var wrapper := VBoxContainer.new()
	var close_btn := Button.new()
	close_btn.text = "Tutup Masak/Craft (X)"
	close_btn.pressed.connect(func():
		visible = false
		closed.emit()
	)
	wrapper.add_child(close_btn)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(320, 185)
	_list = VBoxContainer.new()
	scroll.add_child(_list)
	wrapper.add_child(scroll)
	add_child(wrapper)

func rebuild() -> void:
	for c in _list.get_children():
		c.queue_free()
	var title := Label.new()
	title.text = "Masak & Craft (Klik untuk buat)"
	_list.add_child(title)
	var tabs := HBoxContainer.new()
	for tab_info in [["Semua", "all"], ["Masakan", "food"], ["Alat", "craft"], ["Lebur", "smelt"]]:
		var tbtn := Button.new()
		tbtn.text = tab_info[0]
		tbtn.disabled = (_craft_filter == tab_info[1])
		var f_key: String = tab_info[1]
		tbtn.pressed.connect(func():
			_craft_filter = f_key
			rebuild())
		tabs.add_child(tbtn)
	_list.add_child(tabs)
	var crafter := preload("res://scenes/ui/CraftingSystem.gd").new()
	for recipe in GameData.recipes:
		var out_id: String = recipe.get("output_item_id", "")
		if _craft_filter == "food" and not out_id.begins_with("food_"):
			continue
		if _craft_filter == "craft" and (out_id.begins_with("food_") or out_id.begins_with("bar_")):
			continue
		if _craft_filter == "smelt" and not out_id.begins_with("bar_"):
			continue
		var out_def := GameData.get_item(out_id)
		var ing_parts: Array[String] = []
		for ing in recipe.get("ingredients", []):
			var ing_def := GameData.get_item(ing["item_id"])
			ing_parts.append("%s x%d" % [ing_def.get("name", ing["item_id"]), ing["qty"]])
		var btn := Button.new()
		var can_make: bool = crafter.can_craft(recipe)
		btn.text = "%s (%s)" % [out_def.get("name", out_id), ", ".join(ing_parts)]
		btn.disabled = not can_make
		var r: Dictionary = recipe
		btn.pressed.connect(func():
			var c_node := preload("res://scenes/ui/CraftingSystem.gd").new()
			if c_node.craft(r):
				AudioManager.play_sfx_named("quest_complete")
				rebuild()
			c_node.free())
		_list.add_child(btn)
	crafter.free()
