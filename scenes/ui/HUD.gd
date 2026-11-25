extends CanvasLayer

@onready var top_bar: Control = $TopBar
@onready var date_label: Label = $TopBar/DateLabel
@onready var time_label: Label = $TopBar/TimeLabel
@onready var gold_label: Label = $TopBar/GoldLabel

var _mute_btn: Button
var _bag_btn: Button
var _bag_panel: PanelContainer
var _bag_list: VBoxContainer
var _craft_btn: Button
var _craft_panel: PanelContainer
var _craft_list: VBoxContainer
var _catalog_btn: Button
var _catalog_panel: PanelContainer
var _catalog_list: VBoxContainer
var _rain_btn: Button
var _bloom_btn: Button
var _return_btn: Button
var _tree_btn: Button
var _tree_panel: PanelContainer
var _tree_list: VBoxContainer
var _save_btn: Button
var _save_panel: PanelContainer
var _save_list: VBoxContainer
var _elevator_panel: PanelContainer
var _elevator_list: VBoxContainer
var _sleep_fade: ColorRect
var _recap_panel: PanelContainer
var _recap_list: VBoxContainer
var _stamina_bar: ProgressBar
var _stamina_label: Label
var _mana_bar: ProgressBar
var _mana_label: Label
var _toast_label: Label
var _toast_tween: Tween
var _minimap_panel: PanelContainer
var _player_dot: ColorRect
var _quest_label: Label
var _quest_progress: int = 0
const QUEST_TARGET: int = 2
const QUEST_REWARD: int = 50
var _quest_done: bool = false
var _craft_filter: String = "all"

func _ready() -> void:
	_apply_style()
	_setup_hud_extras()
	EventBus.minute_changed.connect(_on_minute_changed)
	EventBus.gold_changed.connect(_on_gold_changed)
	EventBus.day_started.connect(_on_day_started)
	EventBus.item_shipped.connect(_on_item_shipped)
	EventBus.sleep_recap_ready.connect(_on_sleep_recap_ready)
	EventBus.stamina_changed.connect(_on_stamina_changed)
	EventBus.mana_changed.connect(_on_mana_changed)
	EventBus.toast_requested.connect(_show_toast)
	_on_minute_changed(TimeManager.year, TimeManager.get_season(), TimeManager.day, TimeManager.minute_of_day)
	_on_gold_changed(InventoryManager.gold, 0)
	_on_stamina_changed(InventoryManager.stamina, InventoryManager.max_stamina)
	_update_mana_bar()

func _apply_style() -> void:
	if top_bar is PanelContainer:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.16, 0.12, 0.09, 0.85)
		sb.border_color = Color(0.75, 0.58, 0.35, 0.9)
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(6)
		sb.set_content_margin_all(6)
		top_bar.add_theme_stylebox_override("panel", sb)

func _on_minute_changed(year: int, season: String, day: int, _minute: int) -> void:
	var fest: String = TimeManager.get_today_festival()
	var fest_tag: String = " ★ %s" % fest if fest != "" else ""
	date_label.text = "%s %d, Y%d (%s | Besok:%s)%s" % [season.capitalize(), day, year, TimeManager.weather_today, TimeManager.weather_tomorrow, fest_tag]
	time_label.text = TimeManager.format_time()

func _on_gold_changed(new_gold: int, _delta: int) -> void:
	gold_label.text = "%dg" % new_gold

func _setup_hud_extras() -> void:
	_mute_btn = Button.new()
	_mute_btn.text = "SFX: ON"
	_mute_btn.custom_minimum_size = Vector2(64, 24)
	_mute_btn.pressed.connect(func():
		AudioManager.set_muted(not AudioManager.muted)
		_mute_btn.text = "SFX: OFF" if AudioManager.muted else "SFX: ON"
		if not AudioManager.muted:
			AudioManager.play_sfx_named("ui_click"))
	top_bar.add_child(_mute_btn)

	_bag_btn = Button.new()
	_bag_btn.text = "Tas"
	_bag_btn.custom_minimum_size = Vector2(44, 24)
	_bag_btn.pressed.connect(_toggle_bag)
	top_bar.add_child(_bag_btn)

	_craft_btn = Button.new()
	_craft_btn.text = "Masak"
	_craft_btn.custom_minimum_size = Vector2(54, 24)
	_craft_btn.pressed.connect(_toggle_craft)
	top_bar.add_child(_craft_btn)

	_catalog_btn = Button.new()
	_catalog_btn.text = "Koleksi"
	_catalog_btn.custom_minimum_size = Vector2(56, 24)
	_catalog_btn.pressed.connect(_toggle_catalog)
	top_bar.add_child(_catalog_btn)

	_rain_btn = Button.new()
	_rain_btn.text = "Hujan"
	_rain_btn.custom_minimum_size = Vector2(48, 24)
	_rain_btn.pressed.connect(_cast_rain_chant)
	top_bar.add_child(_rain_btn)

	_bloom_btn = Button.new()
	_bloom_btn.text = "Mekar"
	_bloom_btn.custom_minimum_size = Vector2(48, 24)
	_bloom_btn.pressed.connect(_cast_bloom_song)
	top_bar.add_child(_bloom_btn)

	_return_btn = Button.new()
	_return_btn.text = "Pulang"
	_return_btn.custom_minimum_size = Vector2(52, 24)
	_return_btn.pressed.connect(_cast_forest_return)
	top_bar.add_child(_return_btn)

	_tree_btn = Button.new()
	_tree_btn.text = "Pohon"
	_tree_btn.custom_minimum_size = Vector2(48, 24)
	_tree_btn.pressed.connect(_toggle_tree)
	top_bar.add_child(_tree_btn)

	_save_btn = Button.new()
	_save_btn.text = "Save"
	_save_btn.custom_minimum_size = Vector2(46, 24)
	_save_btn.pressed.connect(_toggle_save)
	top_bar.add_child(_save_btn)

	_setup_bag_panel()
	_setup_craft_panel()
	_setup_catalog_panel()
	_setup_tree_panel()
	_setup_save_panel()
	_setup_elevator_panel()
	_setup_sleep_recap_ui()
	_setup_minimap()

	_quest_label = Label.new()
	_quest_label.position = Vector2(10, 44)
	_quest_label.add_theme_font_size_override("font_size", 11)
	_quest_label.add_theme_color_override("font_color", Color(1.0, 0.94, 0.72))
	add_child(_quest_label)
	_quest_progress = int(InventoryManager.get_meta("quest_progress", 0))
	_quest_done = bool(InventoryManager.get_meta("quest_done", false))
	_update_quest_text()

	_stamina_bar = ProgressBar.new()
	_stamina_bar.position = Vector2(10, 62)
	_stamina_bar.custom_minimum_size = Vector2(120, 14)
	_stamina_bar.show_percentage = false
	add_child(_stamina_bar)

	_stamina_label = Label.new()
	_stamina_label.position = Vector2(136, 60)
	_stamina_label.add_theme_font_size_override("font_size", 10)
	_stamina_label.add_theme_color_override("font_color", Color(0.75, 0.98, 0.72))
	add_child(_stamina_label)

	_mana_bar = ProgressBar.new()
	_mana_bar.position = Vector2(10, 80)
	_mana_bar.custom_minimum_size = Vector2(120, 12)
	_mana_bar.show_percentage = false
	_mana_bar.modulate = Color(0.45, 0.75, 1.0)
	add_child(_mana_bar)

	_mana_label = Label.new()
	_mana_label.position = Vector2(136, 77)
	_mana_label.add_theme_font_size_override("font_size", 10)
	_mana_label.add_theme_color_override("font_color", Color(0.55, 0.85, 1.0))
	add_child(_mana_label)

	_toast_label = Label.new()
	_toast_label.position = Vector2(180, 82)
	_toast_label.visible = false
	_toast_label.add_theme_font_size_override("font_size", 12)
	_toast_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.45))
	add_child(_toast_label)

func _show_toast(msg: String) -> void:
	if _toast_label == null:
		return
	if _toast_tween and _toast_tween.is_valid():
		_toast_tween.kill()
	_toast_label.text = msg
	_toast_label.modulate.a = 1.0
	_toast_label.visible = true
	_toast_tween = create_tween()
	_toast_tween.tween_interval(1.6)
	_toast_tween.tween_property(_toast_label, "modulate:a", 0.0, 0.4)
	_toast_tween.tween_callback(func(): _toast_label.visible = false)

func _on_stamina_changed(current: int, max_val: int) -> void:
	if _stamina_bar:
		_stamina_bar.max_value = max_val
		_stamina_bar.value = current
	if _stamina_label:
		_stamina_label.text = "⚡ %d/%d" % [current, max_val]
	_update_mana_bar()

func _on_mana_changed(_current: int, _max_val: int) -> void:
	_update_mana_bar()

func _update_mana_bar() -> void:
	if _mana_bar:
		_mana_bar.max_value = InventoryManager.max_mana
		_mana_bar.value = InventoryManager.mana
	if _mana_label:
		_mana_label.text = "✦ %d/%d" % [InventoryManager.mana, InventoryManager.max_mana]

func _on_day_started(_y: int, _s: String, _d: int, _w: String) -> void:
	_quest_progress = 0
	_quest_done = false
	_quest_progress = int(InventoryManager.get_meta("quest_progress", 0))
	_quest_done = bool(InventoryManager.get_meta("quest_done", false))
	_update_quest_text()

func _on_item_shipped(_item_id: String, qty: int, _val: int) -> void:
	if _quest_done:
		return
	_quest_progress = mini(_quest_progress + qty, QUEST_TARGET)
	if _quest_progress >= QUEST_TARGET:
		_quest_done = true
		InventoryManager.add_gold(QUEST_REWARD)
		AudioManager.play_sfx_named("quest_complete")
	_quest_progress = int(InventoryManager.get_meta("quest_progress", 0))
	_quest_done = bool(InventoryManager.get_meta("quest_done", false))
	_update_quest_text()

func _update_quest_text() -> void:
	if _quest_label == null:
		return
	if _quest_done:
		_quest_label.text = "Quest Harian: Selesai! (+%dg)" % QUEST_REWARD
	else:
		_quest_label.text = "Quest: Kirim %d/%d hasil (+%dg)" % [_quest_progress, QUEST_TARGET, QUEST_REWARD]

func _setup_bag_panel() -> void:
	_bag_panel = PanelContainer.new()
	_bag_panel.visible = false
	_bag_panel.position = Vector2(180, 54)
	_bag_panel.custom_minimum_size = Vector2(280, 210)
	var wrapper := VBoxContainer.new()
	var close_btn := Button.new()
	close_btn.text = "Tutup Tas (X)"
	close_btn.pressed.connect(func():
		_bag_panel.visible = false
		_sync_pause_state())
	wrapper.add_child(close_btn)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(260, 175)
	_bag_list = VBoxContainer.new()
	scroll.add_child(_bag_list)
	wrapper.add_child(scroll)
	_bag_panel.add_child(wrapper)
	add_child(_bag_panel)

func _sync_pause_state() -> void:
	TimeManager.is_paused = _bag_panel.visible or _craft_panel.visible or _catalog_panel.visible or (_tree_panel != null and _tree_panel.visible) or (_save_panel != null and _save_panel.visible) or (_elevator_panel != null and _elevator_panel.visible) or (_recap_panel != null and _recap_panel.visible)

func _close_all_panels() -> void:
	_bag_panel.visible = false
	_craft_panel.visible = false
	_catalog_panel.visible = false
	if _tree_panel:
		_tree_panel.visible = false
	if _save_panel:
		_save_panel.visible = false
	if _elevator_panel:
		_elevator_panel.visible = false

func _toggle_bag() -> void:
	AudioManager.play_sfx_named("ui_click")
	var show: bool = not _bag_panel.visible
	_close_all_panels()
	_bag_panel.visible = show
	if _bag_panel.visible:
		_rebuild_bag()
	_sync_pause_state()

func _cast_rain_chant() -> void:
	if TimeManager.is_paused:
		return
	if not InventoryManager.consume_mana(20):
		AudioManager.play_tone(220.0, 0.1)
		EventBus.toast_requested.emit("Mana tidak cukup! (%d/%d, butuh 20)" % [InventoryManager.mana, InventoryManager.max_mana])
		return
	var scene := get_tree().current_scene
	var player := scene.get_node_or_null("Player")
	var farm_tiles := scene.get_node_or_null("FarmTileManager")
	if not player or not farm_tiles:
		return
	var center: Vector2i = player.get_target_grid_pos()
	var count: int = 0
	for dx in range(-1, 2):
		for dy in range(-1, 2):
			var k := "%d,%d" % [center.x + dx, center.y + dy]
			if farm_tiles.tiles.has(k):
				var t: Dictionary = farm_tiles.tiles[k]
				if typeof(t) == TYPE_DICTIONARY and t.get("tilled", false):
					t["watered"] = true
					count += 1
	farm_tiles.queue_redraw()
	_update_mana_bar()
	AudioManager.play_sfx_named("water")
	EventBus.toast_requested.emit("Mantra Hujan! %d petak tersiram (Mana: %d/%d)" % [count, InventoryManager.mana, InventoryManager.max_mana])

func _cast_bloom_song() -> void:
	if TimeManager.is_paused:
		return
	if not InventoryManager.consume_mana(30):
		AudioManager.play_tone(220.0, 0.1)
		EventBus.toast_requested.emit("Mana tidak cukup! (%d/%d, butuh 30)" % [InventoryManager.mana, InventoryManager.max_mana])
		return
	var scene := get_tree().current_scene
	var player := scene.get_node_or_null("Player")
	var farm_tiles := scene.get_node_or_null("FarmTileManager")
	if not player or not farm_tiles:
		return
	var center: Vector2i = player.get_target_grid_pos()
	var count: int = 0
	for dx in range(-1, 2):
		for dy in range(-1, 2):
			var k := "%d,%d" % [center.x + dx, center.y + dy]
			if farm_tiles.tiles.has(k):
				var t: Dictionary = farm_tiles.tiles[k]
				if typeof(t) == TYPE_DICTIONARY and t.get("crop_id", "") != "" and not t.get("withered", false) and not t.get("ready", false):
					t["days_grown"] = int(t.get("days_grown", 0)) + 1
					var crop_def := GameData.get_crop(t["crop_id"])
					if t["days_grown"] >= crop_def.get("total_days", 4):
						t["ready"] = true
					count += 1
	farm_tiles.queue_redraw()
	_update_mana_bar()
	AudioManager.play_sfx_named("plant")
	EventBus.toast_requested.emit("Bloom Song! %d tanaman tumbuh lebih cepat (Mana: %d/%d)" % [count, InventoryManager.mana, InventoryManager.max_mana])

func _cast_forest_return() -> void:
	if TimeManager.is_paused:
		return
	if not InventoryManager.consume_mana(15):
		AudioManager.play_tone(220.0, 0.1)
		EventBus.toast_requested.emit("Mana tidak cukup! (%d/%d, butuh 15)" % [InventoryManager.mana, InventoryManager.max_mana])
		return
	var scene := get_tree().current_scene
	var player := scene.get_node_or_null("Player")
	if not player:
		return
	var bed_spot := scene.get_node_or_null("BedSpot")
	if bed_spot:
		player.global_position = bed_spot.global_position + Vector2(0, 20)
	else:
		player.global_position = Vector2(160, 120)
	AudioManager.play_sfx_named("ui_click")
	EventBus.toast_requested.emit("Forest Return! Kembali ke rumah (Mana: %d/%d)" % [InventoryManager.mana, InventoryManager.max_mana])

func _setup_tree_panel() -> void:
	_tree_panel = PanelContainer.new()
	_tree_panel.visible = false
	_tree_panel.set_anchors_preset(Control.PRESET_CENTER)
	_tree_panel.custom_minimum_size = Vector2(300, 230)
	_tree_panel.position = Vector2(-150, -115)
	var vbox := VBoxContainer.new()
	var title := Label.new()
	title.text = "Pohon Induk (Ancient Tree)"
	vbox.add_child(title)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(280, 165)
	_tree_list = VBoxContainer.new()
	scroll.add_child(_tree_list)
	vbox.add_child(scroll)
	var close_btn := Button.new()
	close_btn.text = "Tutup"
	close_btn.pressed.connect(_toggle_tree)
	vbox.add_child(close_btn)
	_tree_panel.add_child(vbox)
	add_child(_tree_panel)

func _toggle_tree() -> void:
	AudioManager.play_sfx_named("ui_click")
	_tree_panel.visible = not _tree_panel.visible
	if _tree_panel.visible:
		_bag_panel.visible = false
		_craft_panel.visible = false
		_catalog_panel.visible = false
		_rebuild_tree()
	_sync_pause_state()

func _rebuild_tree() -> void:
	for c in _tree_list.get_children():
		c.queue_free()
	var lvl: int = int(InventoryManager.get_meta("ancient_tree_level", 0))
	var xp: int = int(InventoryManager.get_meta("ancient_tree_xp", 0))
	var req: int = (lvl + 1) * 3
	var info := Label.new()
	info.text = "Level %d (XP: %d/%d) | Max Mana: %d" % [lvl, xp, req, InventoryManager.max_mana]
	_tree_list.add_child(info)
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
					if cur_xp >= need:
						cur_xp -= need
						cur_lvl += 1
						InventoryManager.max_mana += 20
						InventoryManager.restore_mana(20)
						AudioManager.play_sfx_named("quest_complete")
						EventBus.toast_requested.emit("Pohon Induk naik ke Level %d! Max Mana +20" % cur_lvl)
					else:
						AudioManager.play_tone(620.0, 0.08)
					InventoryManager.set_meta("ancient_tree_level", cur_lvl)
					InventoryManager.set_meta("ancient_tree_xp", cur_xp)
					_rebuild_tree())
			_tree_list.add_child(btn)
			added += 1
	if added == 0:
		var empty_lbl := Label.new()
		empty_lbl.text = "(Bawa hasil panen/ikan/masakan untuk dipersembahkan)"
		_tree_list.add_child(empty_lbl)

func _rebuild_bag() -> void:
	for c in _bag_list.get_children():
		c.queue_free()
	var title := Label.new()
	title.text = "Isi Tas (Klik untuk jual 1)"
	_bag_list.add_child(title)
	for i in range(InventoryManager.slots.size()):
		var slot: Dictionary = InventoryManager.slots[i]
		var item_id: String = slot.get("item_id", "")
		var qty: int = slot.get("qty", slot.get("quantity", 0))
		if item_id == "" or qty <= 0:
			continue
		var item_def := GameData.get_item(item_id)
		var q: int = slot.get("quality", 0)
		var q_tag: String = " ★★" if q == 2 else (" ★" if q == 1 else "")
		var base_price: int = item_def.get("sell_price", 0)
		var mult: float = 1.5 if q == 2 else (1.25 if q == 1 else 1.0)
		var sell_price: int = int(floor(base_price * mult))
		var btn := Button.new()
		if item_id.begins_with("tool_") or sell_price <= 0:
			btn.text = "%s%s x%d" % [item_def.get("name", item_id), q_tag, qty]
			btn.disabled = true
			_bag_list.add_child(btn)
		else:
			var row := HBoxContainer.new()
			if item_def.get("edible", false):
				var eat_btn := Button.new()
				var energy: int = item_def.get("energy_restore", 0)
				eat_btn.text = "Makan %s%s (+%d⚡)" % [item_def.get("name", item_id), q_tag, energy]
				var e_idx := i
				eat_btn.pressed.connect(func():
					if InventoryManager.eat_item_at(e_idx):
						AudioManager.play_tone(540.0, 0.08, 0.15)
						_rebuild_bag())
				row.add_child(eat_btn)
			btn.text = "Jual %s%s x%d (+%dg)" % [item_def.get("name", item_id), q_tag, qty, sell_price]
			var idx := i
			btn.pressed.connect(func():
				if InventoryManager.remove_item_at(idx, 1):
					InventoryManager.add_gold(sell_price)
					AudioManager.play_sfx_named("coin")
					_rebuild_bag())
			row.add_child(btn)
			_bag_list.add_child(row)

func _setup_minimap() -> void:
	_minimap_panel = PanelContainer.new()
	_minimap_panel.position = Vector2(560, 44)
	_minimap_panel.custom_minimum_size = Vector2(70, 56)
	var bg := ColorRect.new()
	bg.color = Color(0.12, 0.22, 0.14, 0.85)
	bg.custom_minimum_size = Vector2(66, 52)
	_minimap_panel.add_child(bg)
	_player_dot = ColorRect.new()
	_player_dot.color = Color(1.0, 0.95, 0.3)
	_player_dot.size = Vector2(4, 4)
	bg.add_child(_player_dot)
	add_child(_minimap_panel)

func _process(_delta: float) -> void:
	if _player_dot == null:
		return
	var player := get_tree().current_scene.get_node_or_null("Player") as Node2D
	if player:
		var nx: float = clampf(player.global_position.x / 640.0, 0.0, 1.0)
		var ny: float = clampf(player.global_position.y / 360.0, 0.0, 1.0)
		_player_dot.position = Vector2(nx * 60.0, ny * 46.0)

func _setup_craft_panel() -> void:
	_craft_panel = PanelContainer.new()
	_craft_panel.visible = false
	_craft_panel.position = Vector2(150, 54)
	_craft_panel.custom_minimum_size = Vector2(340, 220)
	var wrapper := VBoxContainer.new()
	var close_btn := Button.new()
	close_btn.text = "Tutup Masak/Craft (X)"
	close_btn.pressed.connect(func():
		_craft_panel.visible = false
		_sync_pause_state())
	wrapper.add_child(close_btn)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(320, 185)
	_craft_list = VBoxContainer.new()
	scroll.add_child(_craft_list)
	wrapper.add_child(scroll)
	_craft_panel.add_child(wrapper)
	add_child(_craft_panel)

func _toggle_craft() -> void:
	AudioManager.play_sfx_named("ui_click")
	var show: bool = not _craft_panel.visible
	_close_all_panels()
	_craft_panel.visible = show
	if _craft_panel.visible:
		_rebuild_craft()
	_sync_pause_state()

func _setup_catalog_panel() -> void:
	_catalog_panel = PanelContainer.new()
	_catalog_panel.visible = false
	_catalog_panel.position = Vector2(160, 54)
	_catalog_panel.custom_minimum_size = Vector2(320, 220)
	var wrapper := VBoxContainer.new()
	var close_btn := Button.new()
	close_btn.text = "Tutup Koleksi (X)"
	close_btn.pressed.connect(func():
		_catalog_panel.visible = false
		_sync_pause_state())
	wrapper.add_child(close_btn)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(300, 185)
	_catalog_list = VBoxContainer.new()
	scroll.add_child(_catalog_list)
	wrapper.add_child(scroll)
	_catalog_panel.add_child(wrapper)
	add_child(_catalog_panel)

func _toggle_catalog() -> void:
	AudioManager.play_sfx_named("ui_click")
	var show: bool = not _catalog_panel.visible
	_close_all_panels()
	_catalog_panel.visible = show
	if _catalog_panel.visible:
		_rebuild_catalog()
	_sync_pause_state()

func _rebuild_catalog() -> void:
	for c in _catalog_list.get_children():
		c.queue_free()
	var total: int = GameData.items.size()
	var found: int = InventoryManager.discovered_items.size()
	var title := Label.new()
	title.text = "Koleksi Item (%d / %d)" % [found, total]
	_catalog_list.add_child(title)
	for item_id in GameData.items.keys():
		var item_def: Dictionary = GameData.items[item_id]
		var known: bool = InventoryManager.discovered_items.has(item_id)
		var lbl := Label.new()
		lbl.text = ("[✓] %s" % item_def.get("name", item_id)) if known else "[ ] ???"
		_catalog_list.add_child(lbl)

func _rebuild_craft() -> void:
	for c in _craft_list.get_children():
		c.queue_free()
	var title := Label.new()
	title.text = "Masak & Craft (Klik untuk buat)"
	_craft_list.add_child(title)
	var tabs := HBoxContainer.new()
	for tab_info in [["Semua", "all"], ["Masakan", "food"], ["Alat", "craft"]]:
		var tbtn := Button.new()
		tbtn.text = tab_info[0]
		tbtn.disabled = (_craft_filter == tab_info[1])
		var f_key: String = tab_info[1]
		tbtn.pressed.connect(func():
			_craft_filter = f_key
			_rebuild_craft())
		tabs.add_child(tbtn)
	_craft_list.add_child(tabs)
	var crafter := preload("res://scenes/ui/CraftingSystem.gd").new()
	for recipe in GameData.recipes:
		var out_id: String = recipe.get("output_item_id", "")
		if _craft_filter == "food" and not out_id.begins_with("food_"):
			continue
		if _craft_filter == "craft" and out_id.begins_with("food_"):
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
				_rebuild_craft()
			c_node.free())
		_craft_list.add_child(btn)
	crafter.free()

func _setup_sleep_recap_ui() -> void:
	_sleep_fade = ColorRect.new()
	_sleep_fade.color = Color(0.02, 0.02, 0.05, 0.0)
	_sleep_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sleep_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sleep_fade.visible = false
	add_child(_sleep_fade)

	_recap_panel = PanelContainer.new()
	_recap_panel.visible = false
	_recap_panel.position = Vector2(170, 70)
	_recap_panel.custom_minimum_size = Vector2(300, 200)
	var vbox := VBoxContainer.new()
	_recap_list = VBoxContainer.new()
	vbox.add_child(_recap_list)
	var ok_btn := Button.new()
	ok_btn.text = "Mulai Hari Baru"
	ok_btn.pressed.connect(func():
		AudioManager.play_sfx_named("ui_click")
		_recap_panel.visible = false
		_sync_pause_state())
	vbox.add_child(ok_btn)
	_recap_panel.add_child(vbox)
	add_child(_recap_panel)

func _on_sleep_recap_ready(total_gold: int, items: Array) -> void:
	_sleep_fade.visible = true
	_sleep_fade.color.a = 0.0
	var tw := create_tween()
	tw.tween_property(_sleep_fade, "color:a", 0.92, 0.35)
	tw.tween_interval(0.25)
	tw.tween_property(_sleep_fade, "color:a", 0.0, 0.4)
	tw.tween_callback(func(): _sleep_fade.visible = false)

	for c in _recap_list.get_children():
		c.queue_free()
	var header := Label.new()
	header.text = "Rekap Penjualan Semalam (Hari %d)" % TimeManager.day
	_recap_list.add_child(header)
	if items.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "Tidak ada barang terjual semalam."
		_recap_list.add_child(empty_lbl)
	else:
		for entry in items:
			var row := Label.new()
			row.text = "- %s x%d : +%dg" % [entry.get("name", "?"), entry.get("qty", 1), entry.get("subtotal", 0)]
			_recap_list.add_child(row)
	var total_lbl := Label.new()
	total_lbl.text = "Total Pendapatan: +%dg" % total_gold
	_recap_list.add_child(total_lbl)
	_recap_panel.visible = true
	_sync_pause_state()

func _setup_save_panel() -> void:
	_save_panel = PanelContainer.new()
	_save_panel.visible = false
	_save_panel.position = Vector2(130, 56)
	_save_panel.custom_minimum_size = Vector2(360, 210)
	var wrapper := VBoxContainer.new()
	var header := HBoxContainer.new()
	var title := Label.new()
	title.text = "Simpan / Muat Slot (1-3)"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close_btn := Button.new()
	close_btn.text = "Tutup"
	close_btn.pressed.connect(_toggle_save)
	header.add_child(close_btn)
	wrapper.add_child(header)
	_save_list = VBoxContainer.new()
	wrapper.add_child(_save_list)
	_save_panel.add_child(wrapper)
	add_child(_save_panel)

func _toggle_save() -> void:
	AudioManager.play_sfx_named("ui_click")
	var show: bool = not _save_panel.visible
	_close_all_panels()
	_save_panel.visible = show
	if _save_panel.visible:
		_rebuild_save_panel()
	_sync_pause_state()

func _rebuild_save_panel() -> void:
	for c in _save_list.get_children():
		c.queue_free()
	for slot in [1, 2, 3]:
		var row := HBoxContainer.new()
		var info: Dictionary = SaveManager.get_slot_summary(slot)
		var lbl := Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if info.get("exists", false):
			lbl.text = "Slot %d: Th %d %s Hr %d (%dG)" % [slot, int(info.get("year", 1)), str(info.get("season", "spring")), int(info.get("day", 1)), int(info.get("gold", 0))]
		else:
			lbl.text = "Slot %d: Kosong" % slot
		row.add_child(lbl)
		var save_btn := Button.new()
		save_btn.text = "Simpan"
		save_btn.pressed.connect(func():
			SaveManager.save_game(slot)
			_rebuild_save_panel()
		)
		row.add_child(save_btn)
		var load_btn := Button.new()
		load_btn.text = "Muat"
		load_btn.disabled = not info.get("exists", false)
		load_btn.pressed.connect(func():
			if SaveManager.load_game(slot):
				_close_all_panels()
				_sync_pause_state()
		)
		row.add_child(load_btn)
		_save_list.add_child(row)

func _setup_elevator_panel() -> void:
	_elevator_panel = PanelContainer.new()
	_elevator_panel.visible = false
	_elevator_panel.position = Vector2(180, 70)
	_elevator_panel.custom_minimum_size = Vector2(260, 190)
	var wrapper := VBoxContainer.new()
	var header := HBoxContainer.new()
	var title := Label.new()
	title.text = "Elevator Tambang"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close_btn := Button.new()
	close_btn.text = "Tutup"
	close_btn.pressed.connect(func():
		_elevator_panel.visible = false
		_sync_pause_state()
	)
	header.add_child(close_btn)
	wrapper.add_child(header)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(240, 140)
	_elevator_list = VBoxContainer.new()
	scroll.add_child(_elevator_list)
	wrapper.add_child(scroll)
	_elevator_panel.add_child(wrapper)
	add_child(_elevator_panel)

func show_mine_elevator(max_floor: int, current_floor: int, on_select: Callable) -> void:
	_close_all_panels()
	for c in _elevator_list.get_children():
		c.queue_free()
	var floors: Array[int] = [1]
	var f: int = 5
	while f <= max_floor:
		floors.append(f)
		f += 5
	for fl in floors:
		var btn := Button.new()
		btn.text = "Lantai %d%s" % [fl, " (Saat ini)" if fl == current_floor else ""]
		btn.pressed.connect(func():
			_elevator_panel.visible = false
			_sync_pause_state()
			on_select.call(fl)
		)
		_elevator_list.add_child(btn)
	_elevator_panel.visible = true
	_sync_pause_state()
