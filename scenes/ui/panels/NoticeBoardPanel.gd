extends PanelContainer

signal closed

const CozyTheme = preload("res://scenes/ui/CozyTheme.gd")
const SafeAreaHelper = preload("res://scenes/ui/SafeAreaHelper.gd")

const BASE_SIZE := Vector2(360.0, 230.0)

var _active_tab: String = "daily"
var _daily_tab_btn: Button
var _weekly_tab_btn: Button
var _list: VBoxContainer

func _ready() -> void:
	visible = false
	CozyTheme.apply_to_control(self)
	custom_minimum_size = BASE_SIZE

	var wrapper := VBoxContainer.new()
	wrapper.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wrapper.add_theme_constant_override("separation", 6)

	var header := HBoxContainer.new()
	header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var title := Label.new()
	title.text = "Papan Pengumuman Desa"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.theme_type_variation = &"WoodLabel"
	title.add_theme_color_override("font_color", Color(0.97, 0.87, 0.52))
	header.add_child(title)

	var close_btn := Button.new()
	close_btn.name = "CloseButton"
	close_btn.text = "Tutup"
	close_btn.custom_minimum_size = Vector2(68, 40)
	close_btn.pressed.connect(func():
		visible = false
		closed.emit()
	)
	header.add_child(close_btn)
	wrapper.add_child(header)

	var tabs := HBoxContainer.new()
	tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs.add_theme_constant_override("separation", 6)

	_daily_tab_btn = Button.new()
	_daily_tab_btn.name = "DailyTabButton"
	_daily_tab_btn.text = "Pesanan Harian"
	_daily_tab_btn.custom_minimum_size = Vector2(0, 40)
	_daily_tab_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_daily_tab_btn.pressed.connect(func(): set_tab("daily"))
	tabs.add_child(_daily_tab_btn)

	_weekly_tab_btn = Button.new()
	_weekly_tab_btn.name = "WeeklyTabButton"
	_weekly_tab_btn.text = "Misi Mingguan"
	_weekly_tab_btn.custom_minimum_size = Vector2(0, 40)
	_weekly_tab_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_weekly_tab_btn.pressed.connect(func(): set_tab("weekly"))
	tabs.add_child(_weekly_tab_btn)
	wrapper.add_child(tabs)

	var scroll := ScrollContainer.new()
	CozyTheme.configure_touch_scroll(scroll)
	scroll.custom_minimum_size = Vector2(336, 130)
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 6)
	scroll.add_child(_list)
	wrapper.add_child(scroll)
	add_child(wrapper)

func open_board(tab_key: String = "") -> void:
	if tab_key == "daily" or tab_key == "weekly":
		_active_tab = tab_key
	rebuild()
	if is_inside_tree() and get_viewport() != null:
		var m: Dictionary = SafeAreaHelper.get_viewport_safe_margins(get_viewport())
		SafeAreaHelper.center_panel_in_viewport(self, BASE_SIZE, m, get_viewport().get_visible_rect().size)
	CozyTheme.animate_panel_open(self)

func set_tab(tab_key: String) -> void:
	_active_tab = "weekly" if tab_key == "weekly" else "daily"
	AudioManager.play_sfx_named("ui_click")
	rebuild()

func get_active_tab() -> String:
	return _active_tab

func _npc_display_name(npc_id: String) -> String:
	if npc_id == "npc_aria" or npc_id == "aria":
		return "Aria"
	if npc_id == "npc_bima" or npc_id == "bima":
		return "Bima"
	return npc_id.capitalize()

func rebuild() -> void:
	if _daily_tab_btn != null:
		_daily_tab_btn.disabled = (_active_tab == "daily")
	if _weekly_tab_btn != null:
		_weekly_tab_btn.disabled = (_active_tab == "weekly")
	if _list == null:
		return
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()

	if _active_tab == "weekly":
		_build_weekly_tab()
	else:
		_build_daily_tab()

func _build_daily_tab() -> void:
	if InventoryManager.daily_orders.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.theme_type_variation = &"WoodLabel"
		empty_lbl.text = "Belum ada pesanan harian hari ini."
		_list.add_child(empty_lbl)
		return
	for i in range(InventoryManager.daily_orders.size()):
		var o: Dictionary = InventoryManager.daily_orders[i]
		var iid: String = str(o.get("item_id", ""))
		var item_name: String = str(o.get("item_name", GameData.get_item(iid).get("name", iid)))
		var req: int = int(o.get("required", 1))
		var have: int = InventoryManager.count_item(iid)
		var reward_g: int = int(o.get("reward_gold", 50))
		var reward_h: int = int(o.get("reward_hearts", 1))
		var npc_label: String = _npc_display_name(str(o.get("npc_id", "npc_aria")))
		var done: bool = bool(o.get("completed", false))

		var row := HBoxContainer.new()
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_theme_constant_override("separation", 6)
		row.add_child(ItemIconAtlas.create_icon_rect(iid, 16))

		var info := Label.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info.theme_type_variation = &"WoodLabel"
		info.add_theme_font_size_override("font_size", 10)
		var reward_pts_daily: int = reward_h * 25
		info.text = "%s • %s\nMilik: %d/%d  |  +%dG +%d Poin ♥" % [npc_label, item_name, have, req, reward_g, reward_pts_daily]
		row.add_child(info)

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(82, 40)
		btn.add_theme_font_size_override("font_size", 10)
		if done:
			btn.text = "✓ Selesai"
			btn.disabled = true
		else:
			btn.text = "Serahkan"
			btn.disabled = (have < req)
			var idx: int = i
			btn.pressed.connect(func():
				if InventoryManager.fulfill_daily_order(idx):
					rebuild()
			)
		row.add_child(btn)
		_list.add_child(row)

func _build_weekly_tab() -> void:
	for npc_id in ["npc_aria", "npc_bima"]:
		var wq: Dictionary = FriendshipManager.get_weekly_quest(npc_id)
		var iid: String = str(wq.get("item_id", ""))
		var item_name: String = str(GameData.get_item(iid).get("name", iid))
		var req: int = int(wq.get("qty", 1))
		var have: int = InventoryManager.count_item(iid)
		var reward_g: int = int(wq.get("gold", 0))
		var reward_pts: int = int(wq.get("points", 0))
		var npc_label: String = _npc_display_name(npc_id)
		var done: bool = bool(wq.get("completed", false))

		var row := HBoxContainer.new()
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_theme_constant_override("separation", 6)
		row.add_child(ItemIconAtlas.create_icon_rect(iid, 16))

		var info := Label.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info.theme_type_variation = &"WoodLabel"
		info.add_theme_font_size_override("font_size", 10)
		info.text = "%s • %s\nMilik: %d/%d  |  +%dG +%d Poin ♥" % [npc_label, item_name, have, req, reward_g, reward_pts]
		row.add_child(info)

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(82, 40)
		btn.add_theme_font_size_override("font_size", 10)
		if done:
			btn.text = "✓ Selesai"
			btn.disabled = true
		else:
			btn.text = "Serahkan"
			btn.disabled = (have < req)
			var nid: String = npc_id
			btn.pressed.connect(func():
				if FriendshipManager.try_complete_weekly_quest(nid, true):
					AudioManager.play_sfx_named("quest_complete")
					rebuild()
			)
		row.add_child(btn)
		_list.add_child(row)
