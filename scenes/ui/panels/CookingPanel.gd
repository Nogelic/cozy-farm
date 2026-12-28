extends PanelContainer

signal closed

const CozyTheme = preload("res://scenes/ui/CozyTheme.gd")
const SafeAreaHelper = preload("res://scenes/ui/SafeAreaHelper.gd")

var _list: VBoxContainer

func _ready() -> void:
	visible = false
	CozyTheme.apply_to_control(self)
	custom_minimum_size = Vector2(360, 240)
	var wrapper := VBoxContainer.new()
	wrapper.add_theme_constant_override("separation", 6)

	var header := HBoxContainer.new()
	var title := Label.new()
	title.text = "Dapur Rumah (Masak)"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.theme_type_variation = &"WoodLabel"
	title.add_theme_color_override("font_color", Color(0.97, 0.87, 0.52))
	header.add_child(title)

	var close_btn := Button.new()
	close_btn.text = "Tutup"
	close_btn.custom_minimum_size = Vector2(68, 40)
	close_btn.pressed.connect(func():
		visible = false
		closed.emit()
	)
	header.add_child(close_btn)
	wrapper.add_child(header)

	var scroll := ScrollContainer.new()
	CozyTheme.configure_touch_scroll(scroll)
	scroll.custom_minimum_size = Vector2(340, 180)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)
	wrapper.add_child(scroll)
	add_child(wrapper)

func open_kitchen() -> void:
	rebuild()
	if is_inside_tree() and get_viewport() != null:
		var m: Dictionary = SafeAreaHelper.get_viewport_safe_margins(get_viewport())
		SafeAreaHelper.center_panel_in_viewport(self, Vector2(360.0, 240.0), m, get_viewport().get_visible_rect().size)
	CozyTheme.animate_panel_open(self)

func rebuild() -> void:
	for c in _list.get_children():
		c.queue_free()
	var crafter := preload("res://scenes/ui/CraftingSystem.gd").new()
	for recipe in GameData.recipes:
		if str(recipe.get("type", "")) != "cooking":
			continue
		var rid: String = str(recipe.get("id", ""))
		var out_id: String = str(recipe.get("output_item_id", ""))
		var out_def: Dictionary = GameData.get_item(out_id)
		var unlock_rule: String = str(recipe.get("unlock", "starter"))
		var unlocked: bool = InventoryManager.is_recipe_unlocked(rid, unlock_rule)

		var row := HBoxContainer.new()
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(ItemIconAtlas.create_icon_rect(out_id, 16))

		var ing_parts: Array[String] = []
		for ing in recipe.get("ingredients", []):
			var iid: String = str(ing["item_id"])
			var need: int = int(ing["qty"])
			var have: int = InventoryManager.count_item(iid)
			var iname: String = str(GameData.get_item(iid).get("name", iid))
			ing_parts.append("%s %d/%d" % [iname, have, need])

		var info := Label.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info.theme_type_variation = &"WoodLabel"
		var buff_lbl: String = str(out_def.get("buff", {}).get("label", ""))
		var stat_str: String = "⚡+%d%s" % [int(out_def.get("energy_restore", 0)), (" " + buff_lbl) if buff_lbl != "" else ""]
		info.text = "%s (%s)\n%s" % [str(out_def.get("name", out_id)), stat_str, ", ".join(ing_parts)]
		info.add_theme_font_size_override("font_size", 10)
		row.add_child(info)

		var cook_btn := Button.new()
		cook_btn.custom_minimum_size = Vector2(72, 40)
		if not unlocked:
			cook_btn.text = "Terkunci"
			cook_btn.disabled = true
		else:
			var can_cook: bool = crafter.can_craft(recipe)
			cook_btn.text = "Masak"
			cook_btn.disabled = not can_cook
			var r: Dictionary = recipe
			cook_btn.pressed.connect(func():
				var c_node := preload("res://scenes/ui/CraftingSystem.gd").new()
				if c_node.craft(r):
					InventoryManager.record_almanac(out_id, int(r.get("output_qty", 1)))
					AudioManager.play_sfx_named("cook_done")
					EventBus.toast_requested.emit("Selesai masak: %s!" % str(out_def.get("name", out_id)))
					rebuild()
				c_node.free()
			)
		row.add_child(cook_btn)
		_list.add_child(row)
	crafter.free()
