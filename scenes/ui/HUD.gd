extends CanvasLayer

@onready var top_bar: Control = $TopBar
@onready var date_label: Label = $TopBar/DateLabel
@onready var time_label: Label = $TopBar/TimeLabel
@onready var gold_label: Label = $TopBar/GoldLabel

var _mute_btn: Button
var _bag_btn: Button
var _bag_panel: PanelContainer
var _craft_btn: Button
var _craft_panel: PanelContainer
var _catalog_btn: Button
var _catalog_panel: PanelContainer
var _magic_chants: Node
var _rain_btn: Button
var _bloom_btn: Button
var _return_btn: Button
var _tree_btn: Button
var _tree_panel: PanelContainer
var _save_btn: Button
var _save_panel: PanelContainer
var _elevator_panel: PanelContainer
var _sleep_fade: ColorRect
var _recap_panel: PanelContainer
var _stamina_bar: ProgressBar
var _stamina_label: Label
var _mana_bar: ProgressBar
var _mana_label: Label
var _minimap_panel: PanelContainer
var _quest_label: Label
var _quest_toast: Node
var _tile_info_label: Label
var _harvest_all_btn: Button
var _daily_btn: Button
var _last_ready_count: int = -1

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
	if top_bar is HBoxContainer:
		top_bar.add_theme_constant_override("separation", 4)
	for lbl in [date_label, time_label, gold_label]:
		if lbl:
			lbl.add_theme_font_size_override("font_size", 10)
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
	_mute_btn.custom_minimum_size = Vector2(64, 30)
	_mute_btn.pressed.connect(func():
		AudioManager.set_muted(not AudioManager.muted)
		_mute_btn.text = "SFX: OFF" if AudioManager.muted else "SFX: ON"
		if not AudioManager.muted:
			AudioManager.play_sfx_named("ui_click"))
	top_bar.add_child(_mute_btn)

	_bag_btn = Button.new()
	_bag_btn.text = "Tas"
	_bag_btn.custom_minimum_size = Vector2(48, 30)
	_bag_btn.pressed.connect(_toggle_bag)
	top_bar.add_child(_bag_btn)

	_craft_btn = Button.new()
	_craft_btn.text = "Masak"
	_craft_btn.custom_minimum_size = Vector2(56, 30)
	_craft_btn.pressed.connect(_toggle_craft)
	top_bar.add_child(_craft_btn)

	_catalog_btn = Button.new()
	_catalog_btn.text = "Koleksi"
	_catalog_btn.custom_minimum_size = Vector2(58, 30)
	_catalog_btn.pressed.connect(_toggle_catalog)
	top_bar.add_child(_catalog_btn)

	_rain_btn = Button.new()
	_rain_btn.text = "Hujan"
	_rain_btn.custom_minimum_size = Vector2(50, 30)
	_rain_btn.pressed.connect(_cast_rain_chant)
	top_bar.add_child(_rain_btn)

	_bloom_btn = Button.new()
	_bloom_btn.text = "Mekar"
	_bloom_btn.custom_minimum_size = Vector2(50, 30)
	_bloom_btn.pressed.connect(_cast_bloom_song)
	top_bar.add_child(_bloom_btn)

	_return_btn = Button.new()
	_return_btn.text = "Pulang"
	_return_btn.custom_minimum_size = Vector2(54, 30)
	_return_btn.pressed.connect(_cast_forest_return)
	top_bar.add_child(_return_btn)

	_tree_btn = Button.new()
	_tree_btn.text = "Pohon"
	_tree_btn.custom_minimum_size = Vector2(50, 30)
	_tree_btn.pressed.connect(_toggle_tree)
	top_bar.add_child(_tree_btn)

	_save_btn = Button.new()
	_save_btn.text = "Save"
	_save_btn.custom_minimum_size = Vector2(48, 30)
	_save_btn.pressed.connect(_toggle_save)
	top_bar.add_child(_save_btn)

	var cal_btn := Button.new()
	cal_btn.text = "Kalender"
	cal_btn.custom_minimum_size = Vector2(64, 30)
	cal_btn.pressed.connect(_show_calendar)
	top_bar.add_child(cal_btn)
	_setup_onboarding_banner()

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

	_quest_toast = load("res://scenes/ui/HUDQuestToast.gd").new()
	add_child(_quest_toast)
	_quest_toast.setup(self, _quest_label)

	for child in top_bar.get_children():
		if child is Button:
			child.add_theme_font_size_override("font_size", 10)
			child.custom_minimum_size.x = maxf(38.0, child.custom_minimum_size.x - 10.0)

	_tile_info_label = Label.new()
	_tile_info_label.position = Vector2(215, 44)
	_tile_info_label.add_theme_font_size_override("font_size", 10)
	_tile_info_label.add_theme_color_override("font_color", Color(0.88, 0.98, 0.82))
	add_child(_tile_info_label)

	_harvest_all_btn = Button.new()
	_harvest_all_btn.text = "Panen Semua"
	_harvest_all_btn.position = Vector2(546, 104)
	_harvest_all_btn.custom_minimum_size = Vector2(84, 26)
	_harvest_all_btn.add_theme_font_size_override("font_size", 10)
	_harvest_all_btn.pressed.connect(_on_harvest_all_pressed)
	add_child(_harvest_all_btn)

	_daily_btn = Button.new()
	_daily_btn.position = Vector2(546, 134)
	_daily_btn.custom_minimum_size = Vector2(84, 24)
	_daily_btn.add_theme_font_size_override("font_size", 10)
	_daily_btn.pressed.connect(_on_daily_reward_pressed)
	add_child(_daily_btn)
	_sync_daily_btn()
	update_farm_hud("", 0)

func update_farm_hud(tile_text: String, ready_count: int) -> void:
	if _tile_info_label and _tile_info_label.text != tile_text:
		_tile_info_label.text = tile_text
	if _harvest_all_btn and ready_count != _last_ready_count:
		_last_ready_count = ready_count
		if ready_count > 0:
			_harvest_all_btn.text = "Panen (%d)" % ready_count
			_harvest_all_btn.modulate = Color(1.0, 0.92, 0.45)
		else:
			_harvest_all_btn.text = "Panen Semua"
			_harvest_all_btn.modulate = Color(0.88, 0.88, 0.88, 0.85)

func _on_harvest_all_pressed() -> void:
	if TimeManager.is_paused:
		return
	var scene := get_tree().current_scene
	var farm_tiles := scene.get_node_or_null("FarmTileManager") if scene else null
	if farm_tiles and farm_tiles.has_method("harvest_all_ready"):
		farm_tiles.harvest_all_ready()

func _show_toast(msg: String) -> void:
	if _quest_toast:
		_quest_toast.show_toast(msg)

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
	if _quest_toast:
		_quest_toast.on_day_started()
	_sync_daily_btn()

func _sync_daily_btn() -> void:
	if _daily_btn == null or _quest_toast == null:
		return
	var claimed: bool = _quest_toast.is_daily_reward_claimed()
	_daily_btn.disabled = claimed
	_daily_btn.text = "✓ Bekal" if claimed else "🎁 Bekal"
	_daily_btn.modulate = Color(0.75, 0.75, 0.75, 0.8) if claimed else Color(1.0, 0.92, 0.45)

func _on_daily_reward_pressed() -> void:
	if TimeManager.is_paused or _quest_toast == null:
		return
	_quest_toast.claim_daily_reward()
	_sync_daily_btn()

func _on_item_shipped(_item_id: String, qty: int, _val: int) -> void:
	if _quest_toast:
		_quest_toast.on_item_shipped(qty)

func _setup_bag_panel() -> void:
	_bag_panel = load("res://scenes/ui/panels/BagPanel.gd").new()
	_bag_panel.closed.connect(_sync_pause_state)
	add_child(_bag_panel)

func refresh_quest_toast() -> void:
	if _quest_toast and _quest_toast.has_method("refresh_from_meta"):
		_quest_toast.refresh_from_meta()
	_sync_daily_btn()

func _sync_pause_state() -> void:
	var containers: Array[Node] = []
	if is_inside_tree():
		var tree: SceneTree = get_tree()
		if tree and tree.current_scene:
			containers.append(tree.current_scene)
	var parent_node: Node = get_parent()
	if parent_node and not (parent_node in containers):
		containers.append(parent_node)
	var dialog_open: bool = false
	var shop_open: bool = false
	var fish_open: bool = false
	for container in containers:
		var dlg: Control = container.get_node_or_null("DialogUI/Panel") as Control
		if dlg != null and dlg.visible:
			dialog_open = true
		var shp_node: Node = container.get_node_or_null("ShopUI")
		if shp_node:
			var shp_panel: Control = shp_node.get_node_or_null("Panel") as Control
			if shp_panel != null and shp_panel.visible:
				shop_open = true
		if not shop_open:
			for ch in container.get_children():
				if ch.has_method("close_shop"):
					var ch_panel: Variant = ch.get("panel")
					if ch_panel is Control and (ch_panel as Control).visible:
						shop_open = true
						break
		var fsh_node: Node = container.get_node_or_null("FishingMinigame")
		if fsh_node:
			var fsh_logic: Node = fsh_node.get_node_or_null("Logic")
			if fsh_logic != null:
				var fsh_ui: Variant = fsh_logic.get("_ui_root")
				if fsh_logic.get("is_active") == true or (fsh_ui is Control and (fsh_ui as Control).visible):
					fish_open = true
			else:
				var direct_ui: Variant = fsh_node.get("_ui_root")
				if fsh_node.get("is_active") == true or (direct_ui is Control and (direct_ui as Control).visible):
					fish_open = true
		if not fish_open:
			for ch in container.get_children():
				if ch.get("is_active") == true:
					fish_open = true
					break
	var hud_panel_open: bool = (_bag_panel != null and _bag_panel.visible) or (_craft_panel != null and _craft_panel.visible) or (_catalog_panel != null and _catalog_panel.visible) or (_tree_panel != null and _tree_panel.visible) or (_save_panel != null and _save_panel.visible) or (_elevator_panel != null and _elevator_panel.visible) or (_recap_panel != null and _recap_panel.visible)
	TimeManager.is_paused = dialog_open or shop_open or fish_open or hud_panel_open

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
		_bag_panel.rebuild()
	_sync_pause_state()

func _cast_rain_chant() -> void:
	_ensure_magic_chants().cast_rain_chant()

func _cast_bloom_song() -> void:
	_ensure_magic_chants().cast_bloom_song()

func _cast_forest_return() -> void:
	_ensure_magic_chants().cast_forest_return()

func _ensure_magic_chants() -> Node:
	if _magic_chants == null:
		_magic_chants = load("res://scenes/ui/MagicChants.gd").new()
		_magic_chants.mana_changed.connect(_update_mana_bar)
		add_child(_magic_chants)
	return _magic_chants

func _setup_tree_panel() -> void:
	_tree_panel = load("res://scenes/ui/panels/TreePanel.gd").new()
	_tree_panel.closed.connect(_sync_pause_state)
	add_child(_tree_panel)

func _toggle_tree() -> void:
	AudioManager.play_sfx_named("ui_click")
	var show: bool = not _tree_panel.visible
	_close_all_panels()
	_tree_panel.visible = show
	if _tree_panel.visible:
		_tree_panel.rebuild()
	_sync_pause_state()

func _setup_minimap() -> void:
	_minimap_panel = load("res://scenes/ui/panels/MinimapPanel.gd").new()
	add_child(_minimap_panel)

func _setup_craft_panel() -> void:
	_craft_panel = load("res://scenes/ui/panels/CraftPanel.gd").new()
	_craft_panel.closed.connect(_sync_pause_state)
	add_child(_craft_panel)

func _toggle_craft() -> void:
	AudioManager.play_sfx_named("ui_click")
	var show: bool = not _craft_panel.visible
	_close_all_panels()
	_craft_panel.visible = show
	if _craft_panel.visible:
		_craft_panel.rebuild()
	_sync_pause_state()

func _setup_catalog_panel() -> void:
	_catalog_panel = load("res://scenes/ui/panels/CatalogPanel.gd").new()
	_catalog_panel.closed.connect(_sync_pause_state)
	add_child(_catalog_panel)

func _toggle_catalog() -> void:
	AudioManager.play_sfx_named("ui_click")
	var show: bool = not _catalog_panel.visible
	_close_all_panels()
	_catalog_panel.visible = show
	if _catalog_panel.visible:
		_catalog_panel.rebuild()
	_sync_pause_state()

func _setup_sleep_recap_ui() -> void:
	_sleep_fade = ColorRect.new()
	_sleep_fade.color = Color(0.02, 0.02, 0.05, 0.0)
	_sleep_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sleep_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sleep_fade.visible = false
	add_child(_sleep_fade)

	_recap_panel = load("res://scenes/ui/panels/SleepRecapPanel.gd").new()
	_recap_panel.closed.connect(_sync_pause_state)
	add_child(_recap_panel)

func _on_sleep_recap_ready(total_gold: int, items: Array) -> void:
	_sleep_fade.visible = true
	_sleep_fade.color.a = 0.0
	var tw := create_tween()
	tw.tween_property(_sleep_fade, "color:a", 0.92, 0.35)
	tw.tween_interval(0.25)
	tw.tween_property(_sleep_fade, "color:a", 0.0, 0.4)
	tw.tween_callback(func(): _sleep_fade.visible = false)

	_recap_panel.show_recap(total_gold, items)
	_sync_pause_state()

func _setup_save_panel() -> void:
	_save_panel = load("res://scenes/ui/panels/SavePanel.gd").new()
	_save_panel.closed.connect(_sync_pause_state)
	_save_panel.loaded.connect(func():
		_close_all_panels()
		_sync_pause_state()
	)
	add_child(_save_panel)

func _toggle_save() -> void:
	AudioManager.play_sfx_named("ui_click")
	var show: bool = not _save_panel.visible
	_close_all_panels()
	_save_panel.visible = show
	if _save_panel.visible:
		_save_panel.rebuild()
	_sync_pause_state()

func _setup_elevator_panel() -> void:
	_elevator_panel = load("res://scenes/ui/panels/MineElevatorPanel.gd").new()
	_elevator_panel.closed.connect(_sync_pause_state)
	add_child(_elevator_panel)

func show_mine_elevator(max_floor: int, current_floor: int, on_select: Callable) -> void:
	_close_all_panels()
	_elevator_panel.open_floors(max_floor, current_floor, on_select)
	_sync_pause_state()

func _show_calendar() -> void:
	var season: String = TimeManager.get_season()
	var lines: Array[String] = [
		"%s Hari %d, Tahun %d" % [season.capitalize(), TimeManager.day, TimeManager.year],
		"Cuaca hari ini: %s | Ramalan besok: %s" % [TimeManager.weather_today, TimeManager.weather_tomorrow]
	]
	var fests: Array[String] = TimeManager.get_season_festivals(season)
	if fests.is_empty():
		lines.append("Tidak ada festival di musim ini.")
	else:
		lines.append("Festival musim %s: %s" % [season.capitalize(), ", ".join(fests)])
	EventBus.dialog_requested.emit("Kalender & Cuaca", lines)

func _setup_onboarding_banner() -> void:
	if TimeManager.day != 1 or TimeManager.year != 1 or TimeManager.get_season() != "spring":
		return
	var banner := PanelContainer.new()
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	banner.offset_left = 100.0
	banner.offset_right = -100.0
	banner.offset_top = -74.0
	banner.offset_bottom = -48.0
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.10, 0.08, 0.06, 0.82)
	style.set_corner_radius_all(6)
	banner.add_theme_stylebox_override("panel", style)
	var lbl := Label.new()
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.text = "Tips Hari 1: 1) Cangkul tanah  2) Pilih Benih & Tanam  3) Siram / Tidur di Kasur"
	banner.add_child(lbl)
	add_child(banner)
	var t := get_tree().create_timer(18.0)
	t.timeout.connect(func():
		if is_instance_valid(banner):
			banner.queue_free())
