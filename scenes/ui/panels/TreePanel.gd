extends PanelContainer

signal closed

var _list: VBoxContainer

func _ready() -> void:
	visible = false
	set_anchors_preset(Control.PRESET_CENTER)
	custom_minimum_size = Vector2(300, 230)
	position = Vector2(-150, -115)
	var vbox := VBoxContainer.new()
	var title := Label.new()
	title.text = "Pohon Induk (Ancient Tree)"
	vbox.add_child(title)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(280, 165)
	_list = VBoxContainer.new()
	scroll.add_child(_list)
	vbox.add_child(scroll)
	var close_btn := Button.new()
	close_btn.text = "Tutup"
	close_btn.pressed.connect(func():
		AudioManager.play_sfx_named("ui_click")
		visible = false
		closed.emit()
	)
	vbox.add_child(close_btn)
	add_child(vbox)

func rebuild() -> void:
	for c in _list.get_children():
		c.queue_free()
	var lvl: int = int(InventoryManager.get_meta("ancient_tree_level", 0))
	var xp: int = int(InventoryManager.get_meta("ancient_tree_xp", 0))
	var req: int = (lvl + 1) * 3
	var info := Label.new()
	if lvl >= 5:
		info.text = "Level %d (MAKS) | Max Mana: %d" % [lvl, InventoryManager.max_mana]
	else:
		info.text = "Level %d (XP: %d/%d) | Max Mana: %d" % [lvl, xp, req, InventoryManager.max_mana]
	_list.add_child(info)
	if lvl >= 5:
		var max_lbl := Label.new()
		max_lbl.text = "(Pohon Induk sudah mencapai level maksimal!)"
		_list.add_child(max_lbl)
		return
	var added: int = 0
	for i in range(InventoryManager.slots.size()):
		var slot: Dictionary = InventoryManager.slots[i]
		if slot.is_empty():
			continue
		var item_id: String = slot.get("item_id", "")
		var item_def := GameData.get_item(item_id)
		var cat: String = item_def.get("category", "")
		if cat in ["crop", "fish", "food", "animal_product"]:
			var btn := Button.new()
			btn.text = "Persembahkan %s (x%d)" % [item_def.get("name", item_id), slot.get("qty", 1)]
			btn.pressed.connect(func():
				if InventoryManager.remove_item_at(i, 1):
					var cur_lvl: int = int(InventoryManager.get_meta("ancient_tree_level", 0))
					var cur_xp: int = int(InventoryManager.get_meta("ancient_tree_xp", 0)) + 1
					var need: int = (cur_lvl + 1) * 3
					if cur_xp >= need and cur_lvl < 5:
						cur_xp -= need
						cur_lvl += 1
						InventoryManager.max_mana = mini(200, InventoryManager.max_mana + 20)
						InventoryManager.restore_mana(20)
						AudioManager.play_sfx_named("quest_complete")
						EventBus.toast_requested.emit("Pohon Induk naik ke Level %d! Max Mana +20" % cur_lvl)
					else:
						AudioManager.play_tone(620.0, 0.08)
					InventoryManager.set_meta("ancient_tree_level", cur_lvl)
					InventoryManager.set_meta("ancient_tree_xp", cur_xp)
					rebuild())
			_list.add_child(btn)
			added += 1
	if added == 0:
		var empty_lbl := Label.new()
		empty_lbl.text = "(Bawa hasil panen/ikan/masakan untuk dipersembahkan)"
		_list.add_child(empty_lbl)
