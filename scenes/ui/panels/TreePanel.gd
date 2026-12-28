extends PanelContainer

signal closed

const CozyTheme = preload("res://scenes/ui/CozyTheme.gd")
const SafeAreaHelper = preload("res://scenes/ui/SafeAreaHelper.gd")

var _list: VBoxContainer

func _ready() -> void:
	visible = false
	CozyTheme.apply_to_control(self)
	var vp: Viewport = get_viewport() if is_inside_tree() else null
	var m: Dictionary = SafeAreaHelper.get_viewport_safe_margins(vp)
	var vp_size: Vector2 = vp.get_visible_rect().size if vp != null else Vector2(640.0, 360.0)
	SafeAreaHelper.center_panel_in_viewport(self, Vector2(300.0, 230.0), m, vp_size)
	var vbox := VBoxContainer.new()
	var title := Label.new()
	title.text = "Pohon Induk Kuno"
	title.theme_type_variation = &"WoodLabel"
	title.add_theme_color_override("font_color", Color(0.97, 0.87, 0.52))
	vbox.add_child(title)
	var scroll := ScrollContainer.new()
	CozyTheme.configure_touch_scroll(scroll)
	scroll.custom_minimum_size = Vector2(280, 152)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)
	vbox.add_child(scroll)
	var close_btn := Button.new()
	close_btn.text = "Tutup"
	close_btn.custom_minimum_size = Vector2(0, 40)
	close_btn.pressed.connect(func():
		AudioManager.play_sfx_named("ui_click")
		visible = false
		closed.emit()
	)
	vbox.add_child(close_btn)
	add_child(vbox)

func try_restore_ancient_tree() -> Dictionary:
	if InventoryManager.ancient_tree_restored:
		return { "ok": false, "reason": "already_restored" }
	if InventoryManager.house_level < 3:
		return { "ok": false, "reason": "house_level" }
	if int(InventoryManager.get_meta("mine_deepest_floor", 0)) < 15:
		return { "ok": false, "reason": "mine_floor" }
	if InventoryManager.gold < 5000:
		return { "ok": false, "reason": "gold" }
	if not (InventoryManager.count_item("artisan_berry_jam") >= 1 and InventoryManager.count_item("artisan_aged_cheese") >= 1 and InventoryManager.count_item("gem_emerald") >= 1):
		return { "ok": false, "reason": "items" }
	InventoryManager.add_gold(-5000)
	InventoryManager.remove_item("artisan_berry_jam", 1)
	InventoryManager.remove_item("artisan_aged_cheese", 1)
	InventoryManager.remove_item("gem_emerald", 1)
	InventoryManager.ancient_tree_restored = true
	if is_instance_valid(AudioManager):
		AudioManager.play_sfx_named("quest_complete")
	if is_instance_valid(EventBus):
		EventBus.toast_requested.emit("Berkah Pohon Kuno aktif! Tanaman abadi lintas musim & +15% Kualitas Panen!")
	return { "ok": true }

func rebuild() -> void:
	for c in _list.get_children():
		c.queue_free()
	var finale_lbl := Label.new()
	finale_lbl.name = "AncientTreeFinaleLabel"
	finale_lbl.theme_type_variation = &"WoodLabel"
	finale_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	finale_lbl.add_theme_font_size_override("font_size", 9)
	if InventoryManager.ancient_tree_restored:
		finale_lbl.text = "★ Berkah Pohon Kuno AKTIF! Tanaman tidak layu ganti musim & +15% Kualitas ★/★★"
		_list.add_child(finale_lbl)
	else:
		var h_ok: bool = InventoryManager.house_level >= 3
		var m_ok: bool = int(InventoryManager.get_meta("mine_deepest_floor", 0)) >= 15
		var g_ok: bool = InventoryManager.gold >= 5000
		var i_ok: bool = InventoryManager.count_item("artisan_berry_jam") >= 1 and InventoryManager.count_item("artisan_aged_cheese") >= 1 and InventoryManager.count_item("gem_emerald") >= 1
		finale_lbl.text = "Kebangkitan Pohon Kuno: Rumah Lv3 (%s), Tambang Lt.15 (%s), 5000G (%s), Selai Beri+Keju Tua+Zamrud (%s)" % ["OK" if h_ok else "Belum", "OK" if m_ok else "Belum", "OK" if g_ok else "Belum", "OK" if i_ok else "Belum"]
		_list.add_child(finale_lbl)
		var restore_btn := Button.new()
		restore_btn.name = "AncientTreeRestoreBtn"
		restore_btn.text = "Bangkitkan Pohon Kuno"
		restore_btn.custom_minimum_size = Vector2(0, 40)
		restore_btn.disabled = not (h_ok and m_ok and g_ok and i_ok)
		restore_btn.pressed.connect(func():
			var res: Dictionary = try_restore_ancient_tree()
			if res.get("ok", false):
				rebuild()
		)
		_list.add_child(restore_btn)
	var lvl: int = int(InventoryManager.get_meta("ancient_tree_level", 0))
	var xp: int = int(InventoryManager.get_meta("ancient_tree_xp", 0))
	var req: int = (lvl + 1) * 3
	var info := Label.new()
	info.theme_type_variation = &"WoodLabel"
	if lvl >= 5:
		info.text = "Level %d (MAKS) | Mana Maks: %d" % [lvl, InventoryManager.max_mana]
	else:
		info.text = "Level %d (XP: %d/%d) | Mana Maks: %d" % [lvl, xp, req, InventoryManager.max_mana]
	_list.add_child(info)
	if lvl >= 5:
		var max_lbl := Label.new()
		max_lbl.theme_type_variation = &"WoodLabel"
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
		empty_lbl.theme_type_variation = &"WoodLabel"
		empty_lbl.text = "(Bawa hasil panen/ikan/masakan untuk dipersembahkan)"
		_list.add_child(empty_lbl)
