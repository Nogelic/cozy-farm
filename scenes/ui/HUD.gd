extends CanvasLayer

const SafeAreaHelper = preload("res://scenes/ui/SafeAreaHelper.gd")
const CozyTheme = preload("res://scenes/ui/CozyTheme.gd")

@onready var top_bar: Control = $TopBar
@onready var date_label: Label = $TopBar/TopBarHBox/DateLabel
@onready var time_label: Label = $TopBar/TopBarHBox/TimeLabel
@onready var gold_label: Label = $TopBar/TopBarHBox/GoldLabel

var _mute_btn: Button
var _bag_btn: Button
var _bag_panel: PanelContainer
var _craft_btn: Button
var _craft_panel: PanelContainer
var _catalog_btn: Button
var _catalog_panel: PanelContainer
var _magic_chants: Node
var _chant_bar: HBoxContainer
var _rain_btn: Button
var _bloom_btn: Button
var _return_btn: Button
var _tree_btn: Button
var _tree_panel: PanelContainer
var _save_btn: Button
var _save_panel: PanelContainer
var _cal_btn: Button
var _elevator_panel: PanelContainer
var _sleep_fade: ColorRect
var _recap_panel: PanelContainer
var _stamina_bar: ProgressBar
var _stamina_label: Label
var _mana_bar: ProgressBar
var _mana_label: Label
var _buff_label: Label
var _last_buff_text: String = "__init__"
var _minimap_panel: PanelContainer
var _shipping_panel: PanelContainer
var _quest_label: Label
var _quest_toast: Node
var _tile_info_label: Label
var _harvest_all_btn: Button
var _daily_btn: Button
var _last_ready_count: int = -1
var _pause_panel: PanelContainer
var _festival_panel: PanelContainer
var _festival_list: VBoxContainer
var _cooking_panel: PanelContainer
var _house_modal: PanelContainer
var _notice_board_panel: PanelContainer
var _heart_event_panel: PanelContainer
var _npc_gift_modal: PanelContainer
var _npc_gift_label: Label
var _npc_gift_give_btn: Button
var _pending_gift_npc: Node = null
var _pending_gift_item_id: String = ""
var _pending_gift_slot: int = -1
var _tutorial_card: PanelContainer
var _tutorial_title_lbl: Label
var _tutorial_desc_lbl: Label
var _tutorial_skip_btn: Button
var _safe_margins: Dictionary = { "left": 0.0, "top": 0.0, "right": 0.0, "bottom": 0.0 }

func _enter_tree() -> void:
	if not AudioManager.audio_settings_changed.is_connected(sync_audio_controls):
		AudioManager.audio_settings_changed.connect(sync_audio_controls)

func _exit_tree() -> void:
	if AudioManager.audio_settings_changed.is_connected(sync_audio_controls):
		AudioManager.audio_settings_changed.disconnect(sync_audio_controls)
	if EventBus.minute_changed.is_connected(_on_minute_changed):
		EventBus.minute_changed.disconnect(_on_minute_changed)
	if EventBus.gold_changed.is_connected(_on_gold_changed):
		EventBus.gold_changed.disconnect(_on_gold_changed)
	if EventBus.day_started.is_connected(_on_day_started):
		EventBus.day_started.disconnect(_on_day_started)
	if EventBus.item_shipped.is_connected(_on_item_shipped):
		EventBus.item_shipped.disconnect(_on_item_shipped)
	if EventBus.sleep_recap_ready.is_connected(_on_sleep_recap_ready):
		EventBus.sleep_recap_ready.disconnect(_on_sleep_recap_ready)
	if EventBus.stamina_changed.is_connected(_on_stamina_changed):
		EventBus.stamina_changed.disconnect(_on_stamina_changed)
	if EventBus.mana_changed.is_connected(_on_mana_changed):
		EventBus.mana_changed.disconnect(_on_mana_changed)
	if EventBus.inventory_updated.is_connected(_update_buff_badge):
		EventBus.inventory_updated.disconnect(_update_buff_badge)
	if EventBus.has_signal("buff_changed") and EventBus.buff_changed.is_connected(_on_buff_changed):
		EventBus.buff_changed.disconnect(_on_buff_changed)
	if EventBus.toast_requested.is_connected(_show_toast):
		EventBus.toast_requested.disconnect(_show_toast)
	if EventBus.has_signal("heart_event_requested") and EventBus.heart_event_requested.is_connected(show_heart_event):
		EventBus.heart_event_requested.disconnect(show_heart_event)
	if EventBus.has_signal("tutorial_updated") and EventBus.tutorial_updated.is_connected(_on_tutorial_updated):
		EventBus.tutorial_updated.disconnect(_on_tutorial_updated)
	var vp: Viewport = get_viewport()
	if vp != null and vp.size_changed.is_connected(_apply_safe_area):
		vp.size_changed.disconnect(_apply_safe_area)

func _on_buff_changed(_b: Variant = null) -> void:
	_update_buff_badge()

func _on_tutorial_updated(_s: int = 0, _c: bool = false) -> void:
	refresh_tutorial()

func sync_audio_controls() -> void:
	if _mute_btn != null:
		_mute_btn.text = "Audio: OFF" if AudioManager.muted else "Audio: ON"
	if _save_panel != null and _save_panel.has_method("sync_mute_button"):
		_save_panel.sync_mute_button()
	if _pause_panel != null:
		var bgm_btn := _pause_panel.find_child("BgmMuteButton", true, false) as Button
		if bgm_btn != null:
			bgm_btn.text = "BGM: OFF" if AudioManager.bgm_muted else "BGM: ON"
		var sfx_btn := _pause_panel.find_child("SfxMuteButton", true, false) as Button
		if sfx_btn != null:
			sfx_btn.text = "SFX: OFF" if AudioManager.sfx_muted else "SFX: ON"
		var bgm_sl := _pause_panel.find_child("BgmSlider", true, false) as HSlider
		if bgm_sl != null:
			bgm_sl.set_value_no_signal(AudioManager.bgm_volume)
		var sfx_sl := _pause_panel.find_child("SfxSlider", true, false) as HSlider
		if sfx_sl != null:
			sfx_sl.set_value_no_signal(AudioManager.sfx_volume)

func _ready() -> void:
	_apply_style()
	_setup_hud_extras()
	var cozy_theme: Theme = load("res://scenes/ui/CozyTheme.gd").get_theme()
	for child in get_children():
		if child is Control:
			child.theme = cozy_theme
	EventBus.minute_changed.connect(_on_minute_changed)
	EventBus.gold_changed.connect(_on_gold_changed)
	EventBus.day_started.connect(_on_day_started)
	EventBus.item_shipped.connect(_on_item_shipped)
	EventBus.sleep_recap_ready.connect(_on_sleep_recap_ready)
	EventBus.stamina_changed.connect(_on_stamina_changed)
	EventBus.mana_changed.connect(_on_mana_changed)
	EventBus.inventory_updated.connect(_update_buff_badge)
	if EventBus.has_signal("buff_changed"):
		EventBus.buff_changed.connect(_on_buff_changed)
	EventBus.toast_requested.connect(_show_toast)
	if EventBus.has_signal("heart_event_requested"):
		EventBus.heart_event_requested.connect(show_heart_event)
	if EventBus.has_signal("tutorial_updated"):
		EventBus.tutorial_updated.connect(_on_tutorial_updated)
	_on_minute_changed(TimeManager.year, TimeManager.get_season(), TimeManager.day, TimeManager.minute_of_day)
	_on_gold_changed(InventoryManager.gold, 0)
	_on_stamina_changed(InventoryManager.stamina, InventoryManager.max_stamina)
	_update_mana_bar()
	_update_buff_badge()
	_apply_safe_area()
	if get_viewport() and not get_viewport().size_changed.is_connected(_apply_safe_area):
		get_viewport().size_changed.connect(_apply_safe_area)

func _apply_style() -> void:
	var top_hbox := top_bar.get_node_or_null("TopBarHBox") as HBoxContainer
	if top_hbox:
		top_hbox.add_theme_constant_override("separation", 3)
	elif top_bar is HBoxContainer:
		top_bar.add_theme_constant_override("separation", 3)
	for lbl in [date_label, time_label, gold_label]:
		if lbl:
			lbl.add_theme_font_size_override("font_size", 8)
			lbl.add_theme_color_override("font_color", Color(0.99, 0.96, 0.88))
	if top_bar is PanelContainer:
		var sb: StyleBoxFlat = StyleBoxFlat.new()
		sb.bg_color = Color(0.16, 0.12, 0.09, 0.85)
		sb.border_color = Color(0.75, 0.58, 0.35, 0.9)
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(6)
		sb.content_margin_left = 4.0
		sb.content_margin_right = 4.0
		sb.content_margin_top = 3.0
		sb.content_margin_bottom = 3.0
		top_bar.add_theme_stylebox_override("panel", sb)

func _on_minute_changed(year: int, season: String, day: int, _minute: int) -> void:
	var s_lbl: String = TimeManager.season_label_id(season)
	var w_today: String = TimeManager.weather_label_id(TimeManager.weather_today)
	var w_tom: String = TimeManager.weather_label_id(TimeManager.weather_tomorrow)
	var fest: String = TimeManager.get_today_festival()
	if fest != "":
		var short_fest: String = fest if fest.length() <= 14 else (fest.substr(0, 13) + "…")
		date_label.text = "%s %d, Th%d (%s) ★ %s" % [s_lbl, day, year, w_today, short_fest]
	else:
		date_label.text = "%s %d, Th%d (%s | Besok:%s)" % [s_lbl, day, year, w_today, w_tom]
	time_label.text = TimeManager.format_time()

func _on_gold_changed(new_gold: int, _delta: int) -> void:
	gold_label.text = "%dG" % new_gold

func _make_compact_btn_style(bg: Color, border: Color) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 3.0
	sb.content_margin_right = 3.0
	sb.content_margin_top = 2.0
	sb.content_margin_bottom = 2.0
	return sb

func _setup_hud_extras() -> void:
	var top_hbox: Container = top_bar.get_node_or_null("TopBarHBox") as Container
	if top_hbox == null:
		top_hbox = top_bar as Container

	_mute_btn = Button.new()
	_mute_btn.custom_minimum_size = Vector2(44, 34)
	_mute_btn.pressed.connect(AudioManager.toggle_mute_and_save)
	top_hbox.add_child(_mute_btn)
	sync_audio_controls()

	_bag_btn = Button.new()
	_bag_btn.text = "Tas"
	_bag_btn.custom_minimum_size = Vector2(28, 34)
	_bag_btn.pressed.connect(_toggle_bag)
	top_hbox.add_child(_bag_btn)

	_craft_btn = Button.new()
	_craft_btn.text = "Craft"
	_craft_btn.custom_minimum_size = Vector2(34, 34)
	_craft_btn.pressed.connect(_toggle_craft)
	top_hbox.add_child(_craft_btn)

	_catalog_btn = Button.new()
	_catalog_btn.text = "Koleksi"
	_catalog_btn.custom_minimum_size = Vector2(42, 34)
	_catalog_btn.pressed.connect(_toggle_catalog)
	top_hbox.add_child(_catalog_btn)

	_tree_btn = Button.new()
	_tree_btn.text = "Pohon"
	_tree_btn.custom_minimum_size = Vector2(36, 34)
	_tree_btn.pressed.connect(_toggle_tree)
	top_hbox.add_child(_tree_btn)

	_save_btn = Button.new()
	_save_btn.text = "Simpan"
	_save_btn.custom_minimum_size = Vector2(40, 34)
	_save_btn.pressed.connect(_toggle_save)
	top_hbox.add_child(_save_btn)

	_cal_btn = Button.new()
	_cal_btn.text = "Kalender"
	_cal_btn.custom_minimum_size = Vector2(46, 34)
	_cal_btn.pressed.connect(_show_calendar)
	top_hbox.add_child(_cal_btn)
	_setup_onboarding_banner()

	_setup_bag_panel()
	_setup_craft_panel()
	_setup_catalog_panel()
	_setup_tree_panel()
	_setup_save_panel()
	_setup_elevator_panel()
	_setup_cooking_panel()
	_setup_house_modal()
	_setup_notice_board_panel()
	_setup_heart_event_panel()
	_setup_npc_gift_modal()
	_setup_shipping_bin_panel()
	_setup_sleep_recap_ui()
	_setup_pause_panel()
	_setup_minimap()

	_quest_label = Label.new()
	_quest_label.position = Vector2(10, 50)
	_quest_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_quest_label.add_theme_font_size_override("font_size", 10)
	_quest_label.add_theme_color_override("font_color", Color(1.0, 0.94, 0.72))
	add_child(_quest_label)

	_stamina_bar = ProgressBar.new()
	_stamina_bar.position = Vector2(10, 68)
	_stamina_bar.custom_minimum_size = Vector2(120, 14)
	_stamina_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stamina_bar.show_percentage = false
	add_child(_stamina_bar)

	_stamina_label = Label.new()
	_stamina_label.position = Vector2(136, 67)
	_stamina_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stamina_label.add_theme_font_size_override("font_size", 10)
	_stamina_label.add_theme_color_override("font_color", Color(0.75, 0.98, 0.72))
	add_child(_stamina_label)

	_mana_bar = ProgressBar.new()
	_mana_bar.position = Vector2(10, 86)
	_mana_bar.custom_minimum_size = Vector2(120, 12)
	_mana_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mana_bar.show_percentage = false
	_mana_bar.modulate = Color(0.45, 0.75, 1.0)
	add_child(_mana_bar)

	_mana_label = Label.new()
	_mana_label.position = Vector2(136, 84)
	_mana_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mana_label.add_theme_font_size_override("font_size", 10)
	_mana_label.add_theme_color_override("font_color", Color(0.55, 0.85, 1.0))
	add_child(_mana_label)

	_buff_label = Label.new()
	_buff_label.name = "BuffBadge"
	_buff_label.position = Vector2(206, 76)
	_buff_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_buff_label.add_theme_font_size_override("font_size", 10)
	_buff_label.add_theme_color_override("font_color", Color(1.0, 0.94, 0.55))
	var buff_sb: StyleBoxFlat = StyleBoxFlat.new()
	buff_sb.bg_color = Color(0.18, 0.14, 0.08, 0.88)
	buff_sb.border_color = Color(0.95, 0.78, 0.32, 0.95)
	buff_sb.set_border_width_all(1)
	buff_sb.set_corner_radius_all(4)
	buff_sb.content_margin_left = 5.0
	buff_sb.content_margin_right = 5.0
	buff_sb.content_margin_top = 1.0
	buff_sb.content_margin_bottom = 1.0
	_buff_label.add_theme_stylebox_override("normal", buff_sb)
	_buff_label.visible = false
	add_child(_buff_label)

	_chant_bar = HBoxContainer.new()
	_chant_bar.name = "ChantBar"
	_chant_bar.position = Vector2(10, 102)
	_chant_bar.add_theme_constant_override("separation", 4)
	add_child(_chant_bar)

	_rain_btn = Button.new()
	_rain_btn.text = "Hujan"
	_rain_btn.custom_minimum_size = Vector2(46, 34)
	_rain_btn.pressed.connect(_cast_rain_chant)
	_chant_bar.add_child(_rain_btn)

	_bloom_btn = Button.new()
	_bloom_btn.text = "Mekar"
	_bloom_btn.custom_minimum_size = Vector2(46, 34)
	_bloom_btn.pressed.connect(_cast_bloom_song)
	_chant_bar.add_child(_bloom_btn)

	_return_btn = Button.new()
	_return_btn.text = "Pulang"
	_return_btn.custom_minimum_size = Vector2(50, 34)
	_return_btn.pressed.connect(_cast_forest_return)
	_chant_bar.add_child(_return_btn)

	var chant_sb_normal: StyleBoxFlat = _make_compact_btn_style(Color(0.12, 0.20, 0.30, 0.88), Color(0.42, 0.72, 0.98, 0.85))
	var chant_sb_hover: StyleBoxFlat = _make_compact_btn_style(Color(0.18, 0.28, 0.42, 0.94), Color(0.58, 0.84, 1.0, 0.95))
	for cbtn in [_rain_btn, _bloom_btn, _return_btn]:
		cbtn.focus_mode = Control.FOCUS_NONE
		cbtn.add_theme_font_size_override("font_size", 9)
		cbtn.add_theme_stylebox_override("normal", chant_sb_normal)
		cbtn.add_theme_stylebox_override("hover", chant_sb_hover)
		cbtn.add_theme_stylebox_override("pressed", chant_sb_hover)

	_quest_toast = load("res://scenes/ui/HUDQuestToast.gd").new()
	add_child(_quest_toast)
	_quest_toast.setup(self, _quest_label)

	var top_sb_normal: StyleBoxFlat = _make_compact_btn_style(Color(0.20, 0.15, 0.11, 0.90), Color(0.65, 0.50, 0.32, 0.88))
	var top_sb_hover: StyleBoxFlat = _make_compact_btn_style(Color(0.28, 0.21, 0.15, 0.95), Color(0.85, 0.68, 0.42, 0.95))
	for child in top_hbox.get_children():
		if child is Button:
			var top_btn: Button = child
			top_btn.focus_mode = Control.FOCUS_NONE
			top_btn.add_theme_font_size_override("font_size", 8)
			top_btn.add_theme_stylebox_override("normal", top_sb_normal)
			top_btn.add_theme_stylebox_override("hover", top_sb_hover)
			top_btn.add_theme_stylebox_override("pressed", top_sb_hover)

	_tile_info_label = Label.new()
	_tile_info_label.position = Vector2(10, 142)
	_tile_info_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tile_info_label.add_theme_font_size_override("font_size", 10)
	_tile_info_label.add_theme_color_override("font_color", Color(0.92, 0.98, 0.84))
	_tile_info_label.add_theme_color_override("font_outline_color", Color(0.10, 0.06, 0.03, 0.95))
	_tile_info_label.add_theme_constant_override("outline_size", 1)
	add_child(_tile_info_label)

	_harvest_all_btn = Button.new()
	_harvest_all_btn.text = "Panen Semua"
	_harvest_all_btn.position = Vector2(546, 106)
	_harvest_all_btn.custom_minimum_size = Vector2(84, 34)
	_harvest_all_btn.add_theme_font_size_override("font_size", 10)
	_harvest_all_btn.pressed.connect(_on_harvest_all_pressed)
	add_child(_harvest_all_btn)

	_daily_btn = Button.new()
	_daily_btn.position = Vector2(546, 144)
	_daily_btn.custom_minimum_size = Vector2(84, 34)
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
	_update_buff_badge()
	if _quest_toast:
		_quest_toast.show_toast(msg)

func _on_stamina_changed(current: int, max_val: int) -> void:
	if _stamina_bar:
		_stamina_bar.max_value = max_val
		_stamina_bar.value = current
		if current <= 20 and is_inside_tree():
			var tw := create_tween()
			tw.tween_property(_stamina_bar, "modulate", Color(1.0, 0.45, 0.35), 0.14)
			tw.tween_property(_stamina_bar, "modulate", Color(1.0, 0.78, 0.72), 0.18)
		else:
			_stamina_bar.modulate = Color.WHITE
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
	_update_buff_badge()

func _update_buff_badge() -> void:
	if _buff_label == null:
		return
	var buff_text: String = ""
	if InventoryManager.has_meta("active_buff"):
		var buff_raw: Variant = InventoryManager.get_meta("active_buff", {})
		if typeof(buff_raw) == TYPE_DICTIONARY:
			var buff_dict: Dictionary = buff_raw
			if not buff_dict.is_empty():
				var lbl_str: String = str(buff_dict.get("label", "")).strip_edges()
				if lbl_str == "":
					var t_str: String = str(buff_dict.get("type", "")).strip_edges()
					if t_str != "":
						lbl_str = "+" + t_str.capitalize()
				if lbl_str != "":
					buff_text = "Buff: %s" % lbl_str
	if buff_text == _last_buff_text:
		return
	_last_buff_text = buff_text
	_buff_label.text = buff_text
	_buff_label.visible = buff_text != ""

func _on_day_started(_y: int, _s: String, _d: int, _w: String) -> void:
	if _quest_toast:
		_quest_toast.on_day_started()
	_sync_daily_btn()
	_update_buff_badge()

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
	_update_buff_badge()

func _get_scene_containers() -> Array[Node]:
	var containers: Array[Node] = []
	if is_inside_tree():
		var tree: SceneTree = get_tree()
		if tree and tree.current_scene:
			containers.append(tree.current_scene)
	var parent_node: Node = get_parent()
	if parent_node and not (parent_node in containers):
		containers.append(parent_node)
	return containers

func _find_main_scene() -> Node:
	for c in _get_scene_containers():
		if c.get_node_or_null("Player") != null or c.get_node_or_null("FarmTileManager") != null:
			return c
	return null

func _find_dialog_ui() -> Node:
	for container in _get_scene_containers():
		var dlg: Node = container.get_node_or_null("DialogUI")
		if dlg:
			return dlg
	return null

func _find_shop_ui() -> Node:
	for container in _get_scene_containers():
		var shp: Node = container.get_node_or_null("ShopUI")
		if shp:
			return shp
		for ch in container.get_children():
			if ch.has_method("close_shop"):
				return ch
	return null

func _find_fishing_logic() -> Node:
	for container in _get_scene_containers():
		var fsh_node: Node = container.get_node_or_null("FishingMinigame")
		if fsh_node:
			var fsh_logic: Node = fsh_node.get_node_or_null("Logic")
			return fsh_logic if fsh_logic != null else fsh_node
		for ch in container.get_children():
			if ch.get("is_active") == true:
				return ch
	return null

func is_modal_open() -> bool:
	var dlg: Node = _find_dialog_ui()
	if dlg:
		var dlg_panel: Control = dlg.get_node_or_null("Panel") as Control
		if dlg_panel != null and dlg_panel.visible:
			return true
	var shp: Node = _find_shop_ui()
	if shp:
		var shp_panel: Control = shp.get_node_or_null("Panel") as Control
		if shp_panel == null:
			var pv: Variant = shp.get("panel")
			if pv is Control:
				shp_panel = pv as Control
		if shp_panel != null and shp_panel.visible:
			return true
	var fsh: Node = _find_fishing_logic()
	if fsh:
		var fsh_ui: Variant = fsh.get("_ui_root")
		if fsh.get("is_active") == true or (fsh_ui is Control and (fsh_ui as Control).visible):
			return true
	return (_bag_panel != null and _bag_panel.visible) or (_craft_panel != null and _craft_panel.visible) or (_catalog_panel != null and _catalog_panel.visible) or (_tree_panel != null and _tree_panel.visible) or (_save_panel != null and _save_panel.visible) or (_elevator_panel != null and _elevator_panel.visible) or (_cooking_panel != null and _cooking_panel.visible) or (_house_modal != null and _house_modal.visible) or (_notice_board_panel != null and _notice_board_panel.visible) or (_heart_event_panel != null and _heart_event_panel.visible) or (_npc_gift_modal != null and _npc_gift_modal.visible) or (_recap_panel != null and _recap_panel.visible) or (_shipping_panel != null and _shipping_panel.visible) or (_pause_panel != null and _pause_panel.visible) or (_festival_panel != null and _festival_panel.visible)

func get_interactive_controls() -> Array[Control]:
	var ctrls: Array[Control] = []
	for c in [top_bar, _chant_bar, _harvest_all_btn, _daily_btn, _minimap_panel, _tutorial_card, _bag_panel, _craft_panel, _catalog_panel, _tree_panel, _save_panel, _elevator_panel, _cooking_panel, _house_modal, _notice_board_panel, _heart_event_panel, _npc_gift_modal, _recap_panel, _shipping_panel, _pause_panel, _festival_panel]:
		if c is Control:
			ctrls.append(c as Control)
	return ctrls

func _sync_pause_state() -> void:
	TimeManager.is_paused = is_modal_open()

func _close_all_panels() -> void:
	if _bag_panel:
		_bag_panel.visible = false
	if _craft_panel:
		_craft_panel.visible = false
	if _catalog_panel:
		_catalog_panel.visible = false
	if _tree_panel:
		_tree_panel.visible = false
	if _save_panel:
		_save_panel.visible = false
	if _elevator_panel:
		_elevator_panel.visible = false
	if _cooking_panel:
		_cooking_panel.visible = false
	if _house_modal:
		_house_modal.visible = false
	if _notice_board_panel:
		_notice_board_panel.visible = false
	if _heart_event_panel:
		_heart_event_panel.visible = false
	if _npc_gift_modal:
		_npc_gift_modal.visible = false
		_pending_gift_npc = null
		_pending_gift_item_id = ""
		_pending_gift_slot = -1
	if _shipping_panel:
		_shipping_panel.visible = false
	if _pause_panel:
		_pause_panel.visible = false
	if _festival_panel:
		_festival_panel.visible = false

func handle_back_request() -> bool:
	var fsh: Node = _find_fishing_logic()
	if fsh and fsh.get("is_active") == true:
		if fsh.has_method("cancel_minigame"):
			fsh.cancel_minigame()
		elif fsh.has_method("_finish"):
			fsh.call("_finish", false)
		return true

	var dlg: Node = _find_dialog_ui()
	if dlg:
		var dlg_panel: Control = dlg.get_node_or_null("Panel") as Control
		if dlg_panel != null and dlg_panel.visible:
			if dlg.has_method("close_dialog"):
				dlg.close_dialog()
			elif dlg.has_method("_close_dialog"):
				dlg.call("_close_dialog")
			else:
				dlg_panel.visible = false
				_sync_pause_state()
			return true

	var shp: Node = _find_shop_ui()
	if shp:
		var shp_panel: Control = shp.get_node_or_null("Panel") as Control
		if shp_panel == null:
			var pv: Variant = shp.get("panel")
			if pv is Control:
				shp_panel = pv as Control
		if shp_panel != null and shp_panel.visible:
			if shp.has_method("close_shop"):
				shp.close_shop()
			else:
				shp_panel.visible = false
				_sync_pause_state()
			return true

	if _recap_panel != null and _recap_panel.visible:
		_recap_panel.visible = false
		_recap_panel.closed.emit()
		_sync_pause_state()
		return true

	var has_hud_modal: bool = (_bag_panel != null and _bag_panel.visible) or (_craft_panel != null and _craft_panel.visible) or (_catalog_panel != null and _catalog_panel.visible) or (_tree_panel != null and _tree_panel.visible) or (_save_panel != null and _save_panel.visible) or (_elevator_panel != null and _elevator_panel.visible) or (_cooking_panel != null and _cooking_panel.visible) or (_house_modal != null and _house_modal.visible) or (_notice_board_panel != null and _notice_board_panel.visible) or (_heart_event_panel != null and _heart_event_panel.visible) or (_npc_gift_modal != null and _npc_gift_modal.visible) or (_shipping_panel != null and _shipping_panel.visible) or (_festival_panel != null and _festival_panel.visible)
	if has_hud_modal:
		_close_all_panels()
		_sync_pause_state()
		return true

	if _pause_panel != null:
		var will_show: bool = not _pause_panel.visible
		if will_show:
			if is_inside_tree() and get_viewport() != null:
				SafeAreaHelper.center_panel_in_viewport(_pause_panel, Vector2(260.0, 250.0), _safe_margins, get_viewport().get_visible_rect().size)
			CozyTheme.animate_panel_open(_pause_panel)
		else:
			_pause_panel.visible = false
		_sync_pause_state()
		return true
	return false

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel", false):
		if handle_back_request():
			var vp: Viewport = get_viewport()
			if vp:
				vp.set_input_as_handled()

func _toggle_bag() -> void:
	AudioManager.play_sfx_named("ui_click")
	var show: bool = not _bag_panel.visible
	_close_all_panels()
	if show:
		_bag_panel.rebuild()
		CozyTheme.animate_panel_open(_bag_panel)
	else:
		_bag_panel.visible = false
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
	if show:
		_tree_panel.rebuild()
		if get_viewport() != null:
			SafeAreaHelper.center_panel_in_viewport(_tree_panel, Vector2(300.0, 230.0), _safe_margins, get_viewport().get_visible_rect().size)
		CozyTheme.animate_panel_open(_tree_panel)
	else:
		_tree_panel.visible = false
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
	if show:
		_craft_panel.rebuild()
		CozyTheme.animate_panel_open(_craft_panel)
	else:
		_craft_panel.visible = false
	_sync_pause_state()

func _setup_catalog_panel() -> void:
	_catalog_panel = load("res://scenes/ui/panels/CatalogPanel.gd").new()
	_catalog_panel.closed.connect(_sync_pause_state)
	add_child(_catalog_panel)

func _toggle_catalog() -> void:
	AudioManager.play_sfx_named("ui_click")
	var show: bool = not _catalog_panel.visible
	_close_all_panels()
	if show:
		_catalog_panel.rebuild()
		CozyTheme.animate_panel_open(_catalog_panel)
	else:
		_catalog_panel.visible = false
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
	_close_all_panels()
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
	if show:
		_save_panel.rebuild()
		CozyTheme.animate_panel_open(_save_panel)
	else:
		_save_panel.visible = false
	_sync_pause_state()

func _setup_elevator_panel() -> void:
	_elevator_panel = load("res://scenes/ui/panels/MineElevatorPanel.gd").new()
	_elevator_panel.closed.connect(_sync_pause_state)
	add_child(_elevator_panel)

func _setup_cooking_panel() -> void:
	_cooking_panel = load("res://scenes/ui/panels/CookingPanel.gd").new()
	_cooking_panel.closed.connect(_sync_pause_state)
	add_child(_cooking_panel)

func show_cooking_panel() -> void:
	if _cooking_panel == null:
		return
	_close_all_panels()
	if _cooking_panel.has_method("open_kitchen"):
		_cooking_panel.open_kitchen()
	else:
		_cooking_panel.visible = true
	_sync_pause_state()

func _setup_house_modal() -> void:
	_house_modal = PanelContainer.new()
	_house_modal.visible = false
	_house_modal.custom_minimum_size = Vector2(240, 178)
	CozyTheme.apply_to_control(_house_modal)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	var title := Label.new()
	title.text = "Rumah Kebun"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.theme_type_variation = &"WoodLabel"
	title.add_theme_color_override("font_color", Color(0.97, 0.87, 0.52))
	vb.add_child(title)
	var cook_btn := Button.new()
	cook_btn.text = "Masak di Dapur"
	cook_btn.custom_minimum_size = Vector2(0, 40)
	cook_btn.pressed.connect(func():
		_house_modal.visible = false
		show_cooking_panel()
	)
	vb.add_child(cook_btn)
	var sleep_btn := Button.new()
	sleep_btn.text = "Tidur"
	sleep_btn.custom_minimum_size = Vector2(0, 40)
	sleep_btn.pressed.connect(func():
		_house_modal.visible = false
		_sync_pause_state()
		EventBus.sleep_requested.emit()
	)
	vb.add_child(sleep_btn)
	var cancel_btn := Button.new()
	cancel_btn.text = "Batal"
	cancel_btn.custom_minimum_size = Vector2(0, 40)
	cancel_btn.pressed.connect(func():
		_house_modal.visible = false
		_sync_pause_state()
	)
	vb.add_child(cancel_btn)
	_house_modal.add_child(vb)
	add_child(_house_modal)

func show_house_choice_modal() -> void:
	if _house_modal == null:
		EventBus.sleep_requested.emit()
		return
	_close_all_panels()
	if is_inside_tree() and get_viewport() != null:
		var m: Dictionary = SafeAreaHelper.get_viewport_safe_margins(get_viewport())
		SafeAreaHelper.center_panel_in_viewport(_house_modal, Vector2(240.0, 178.0), m, get_viewport().get_visible_rect().size)
	CozyTheme.animate_panel_open(_house_modal)
	_sync_pause_state()

func _setup_npc_gift_modal() -> void:
	_npc_gift_modal = PanelContainer.new()
	_npc_gift_modal.name = "NpcGiftPromptModal"
	_npc_gift_modal.visible = false
	_npc_gift_modal.custom_minimum_size = Vector2(280, 168)
	CozyTheme.apply_to_control(_npc_gift_modal)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	_npc_gift_label = Label.new()
	_npc_gift_label.name = "NpcGiftPromptLabel"
	_npc_gift_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_npc_gift_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_npc_gift_label.theme_type_variation = &"WoodLabel"
	_npc_gift_label.add_theme_color_override("font_color", Color(0.99, 0.96, 0.88))
	vb.add_child(_npc_gift_label)
	_npc_gift_give_btn = Button.new()
	_npc_gift_give_btn.name = "ConfirmGiveGiftButton"
	_npc_gift_give_btn.text = "Berikan Hadiah"
	_npc_gift_give_btn.custom_minimum_size = Vector2(0, 40)
	_npc_gift_give_btn.pressed.connect(func():
		AudioManager.play_sfx_named("ui_click")
		var npc_ref: Node = _pending_gift_npc
		var item_ref: String = _pending_gift_item_id
		var slot_ref: int = _pending_gift_slot
		_npc_gift_modal.visible = false
		_pending_gift_npc = null
		_pending_gift_item_id = ""
		_pending_gift_slot = -1
		_sync_pause_state()
		if npc_ref != null and is_instance_valid(npc_ref) and npc_ref.has_method("confirm_give_gift"):
			npc_ref.confirm_give_gift(item_ref, slot_ref)
	)
	vb.add_child(_npc_gift_give_btn)
	var talk_btn := Button.new()
	talk_btn.name = "TalkOnlyButton"
	talk_btn.text = "Hanya Mengobrol"
	talk_btn.custom_minimum_size = Vector2(0, 40)
	talk_btn.pressed.connect(func():
		AudioManager.play_sfx_named("ui_click")
		var npc_ref: Node = _pending_gift_npc
		_npc_gift_modal.visible = false
		_pending_gift_npc = null
		_pending_gift_item_id = ""
		_pending_gift_slot = -1
		_sync_pause_state()
		if npc_ref != null and is_instance_valid(npc_ref) and npc_ref.has_method("talk_only"):
			npc_ref.talk_only()
	)
	vb.add_child(talk_btn)
	_npc_gift_modal.add_child(vb)
	add_child(_npc_gift_modal)

func show_npc_gift_prompt(npc: Node, item_id: String, slot_index: int) -> void:
	if _npc_gift_modal == null or npc == null:
		return
	_close_all_panels()
	_pending_gift_npc = npc
	_pending_gift_item_id = item_id
	_pending_gift_slot = slot_index
	var npc_name: String = str(GameData.get_npc(str(npc.get("npc_id"))).get("name", "Warga"))
	var item_name: String = str(GameData.get_item(item_id).get("name", item_id))
	_npc_gift_label.text = "Berikan %s sebagai hadiah untuk %s?" % [item_name, npc_name]
	_npc_gift_give_btn.text = "Berikan Hadiah (%s)" % item_name
	if is_inside_tree() and get_viewport() != null:
		var m: Dictionary = SafeAreaHelper.get_viewport_safe_margins(get_viewport())
		SafeAreaHelper.center_panel_in_viewport(_npc_gift_modal, Vector2(280.0, 168.0), m, get_viewport().get_visible_rect().size)
	CozyTheme.animate_panel_open(_npc_gift_modal)
	_sync_pause_state()

func _setup_shipping_bin_panel() -> void:
	_shipping_panel = load("res://scenes/ui/panels/ShippingBinPanel.gd").new()
	_shipping_panel.closed.connect(_sync_pause_state)
	add_child(_shipping_panel)

func _setup_notice_board_panel() -> void:
	_notice_board_panel = load("res://scenes/ui/panels/NoticeBoardPanel.gd").new()
	_notice_board_panel.name = "NoticeBoardPanel"
	_notice_board_panel.closed.connect(_sync_pause_state)
	add_child(_notice_board_panel)

func _setup_heart_event_panel() -> void:
	_heart_event_panel = load("res://scenes/ui/panels/HeartEventPanel.gd").new()
	_heart_event_panel.name = "HeartEventPanel"
	_heart_event_panel.closed.connect(_sync_pause_state)
	add_child(_heart_event_panel)

func show_heart_event(npc_id: String, event_data: Dictionary) -> void:
	if _heart_event_panel == null:
		return
	_close_all_panels()
	_heart_event_panel.open_event(npc_id, event_data)
	_sync_pause_state()

func show_notice_board(tab_key: String = "") -> void:
	if _notice_board_panel == null:
		return
	_close_all_panels()
	if _notice_board_panel.has_method("open_board"):
		_notice_board_panel.open_board(tab_key)
	else:
		_notice_board_panel.visible = true
	_sync_pause_state()

func show_shipping_bin(bin: Node) -> void:
	_close_all_panels()
	_shipping_panel.open(bin)
	_sync_pause_state()

func show_mine_elevator(max_floor: int, current_floor: int, on_select: Callable) -> void:
	_close_all_panels()
	_elevator_panel.open_floors(max_floor, current_floor, on_select)
	_sync_pause_state()

func show_festival_modal() -> void:
	_close_all_panels()
	if _festival_panel == null:
		_festival_panel = PanelContainer.new()
		_festival_panel.set_anchors_preset(Control.PRESET_CENTER)
		_festival_panel.custom_minimum_size = Vector2(300, 210)
		_festival_panel.offset_left = -150.0
		_festival_panel.offset_top = -105.0
		_festival_panel.offset_right = 150.0
		_festival_panel.offset_bottom = 105.0
		var cozy_theme: Theme = load("res://scenes/ui/CozyTheme.gd").get_theme()
		_festival_panel.theme = cozy_theme
		var vb := VBoxContainer.new()
		var hdr := Label.new()
		hdr.text = "★ Pameran Panen Musim ★"
		hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hdr.theme_type_variation = &"WoodLabel"
		hdr.add_theme_color_override("font_color", Color(0.97, 0.87, 0.52))
		vb.add_child(hdr)
		var scroll := ScrollContainer.new()
		CozyTheme.configure_touch_scroll(scroll)
		scroll.custom_minimum_size = Vector2(280, 130)
		_festival_list = VBoxContainer.new()
		_festival_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.add_child(_festival_list)
		vb.add_child(scroll)
		var close_btn := Button.new()
		close_btn.text = "Tutup"
		close_btn.custom_minimum_size = Vector2(0, 40)
		close_btn.pressed.connect(func():
			_festival_panel.visible = false
			_sync_pause_state()
		)
		vb.add_child(close_btn)
		_festival_panel.add_child(vb)
		add_child(_festival_panel)
	if is_inside_tree() and get_viewport():
		SafeAreaHelper.center_panel_in_viewport(_festival_panel, Vector2(300.0, 210.0), _safe_margins, get_viewport().get_visible_rect().size)
	for c in _festival_list.get_children():
		c.queue_free()
	var season_key: String = "%s_%d" % [TimeManager.get_season(), TimeManager.year]
	if InventoryManager.festival_entered_season == season_key:
		var done_lbl := Label.new()
		done_lbl.theme_type_variation = &"WoodLabel"
		done_lbl.text = "Kamu sudah mengikuti Pameran Panen musim ini!\nCek trofimu di menu Koleksi."
		_festival_list.add_child(done_lbl)
	else:
		var shown_any: bool = false
		for slot_idx in range(InventoryManager.slots.size()):
			var slot: Dictionary = InventoryManager.slots[slot_idx]
			if slot.is_empty():
				continue
			var iid: String = str(slot.get("item_id", ""))
			var qual: int = int(slot.get("quality", 0))
			var def := GameData.get_item(iid)
			var cat: String = str(def.get("category", ""))
			if cat in ["crop", "forage", "fish", "animal_product", "food", "artisan"]:
				shown_any = true
				var q_tag: String = " ★★" if qual == 2 else (" ★" if qual == 1 else "")
				var b := Button.new()
				b.text = "Kirim %s%s (Nilai %dG)" % [str(def.get("name", iid)), q_tag, int(def.get("sell_price", 0))]
				b.custom_minimum_size.y = 40.0
				var s_idx: int = slot_idx
				b.pressed.connect(func():
					var res: Dictionary = InventoryManager.submit_festival_entry(iid, qual, s_idx)
					if res.get("ok", false):
						_festival_panel.visible = false
						_sync_pause_state()
						EventBus.dialog_requested.emit("Hasil Pameran Panen", [
							"Selamat! Kamu meraih Trofi %s!" % str(res.get("rank", "Perunggu")),
							"Hadiah: +%dG & +40 Persahabatan Aria & Bima!" % int(res.get("gold", 75))
						])
				)
				_festival_list.add_child(b)
		if not shown_any:
			var none_lbl := Label.new()
			none_lbl.theme_type_variation = &"WoodLabel"
			none_lbl.text = "Tas tidak punya hasil panen, ternak, ikan, atau hasil hutan."
			_festival_list.add_child(none_lbl)
	CozyTheme.animate_panel_open(_festival_panel)
	_sync_pause_state()

func _show_calendar() -> void:
	_close_all_panels()
	var season: String = TimeManager.get_season()
	var s_lbl: String = TimeManager.season_label_id(season)
	var lines: Array[String] = [
		"%s Hari %d, Tahun %d" % [s_lbl, TimeManager.day, TimeManager.year],
		"Cuaca hari ini: %s | Ramalan besok: %s" % [TimeManager.weather_label_id(TimeManager.weather_today), TimeManager.weather_label_id(TimeManager.weather_tomorrow)]
	]
	var fests: Array[String] = TimeManager.get_season_festivals(season)
	if fests.is_empty():
		lines.append("Tidak ada festival di musim ini.")
	else:
		lines.append("Festival musim %s: %s" % [s_lbl, ", ".join(fests)])
	EventBus.dialog_requested.emit("Kalender & Cuaca", lines)

func _save_active_game() -> bool:
	var main_node := _find_main_scene()
	if main_node and main_node.has_method("_get_save_extra") and main_node.get("farm_tiles") and main_node.get("shipping_bin"):
		return SaveManager.save_game(main_node.farm_tiles.tiles, main_node.shipping_bin.queued_items, main_node._get_save_extra())
	return SaveManager.save_game()

func _setup_pause_panel() -> void:
	_pause_panel = PanelContainer.new()
	_pause_panel.name = "PausePanel"
	_pause_panel.visible = false
	_pause_panel.set_anchors_preset(Control.PRESET_CENTER)
	_pause_panel.custom_minimum_size = Vector2(260, 250)
	_pause_panel.offset_left = -130.0
	_pause_panel.offset_top = -125.0
	_pause_panel.offset_right = 130.0
	_pause_panel.offset_bottom = 125.0
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.14, 0.11, 0.08, 0.96)
	sb.border_color = Color(0.85, 0.68, 0.40, 1.0)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(10)
	_pause_panel.add_theme_stylebox_override("panel", sb)

	var scroll := ScrollContainer.new()
	scroll.name = "PauseScroll"
	CozyTheme.configure_touch_scroll(scroll)
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(236, 226)

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 6)
	var title := Label.new()
	title.name = "PauseTitleLabel"
	title.text = "Game Dijeda"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.theme_type_variation = &"WoodLabel"
	title.add_theme_font_size_override("font_size", 13)
	title.add_theme_color_override("font_color", Color(0.97, 0.87, 0.52))
	vbox.add_child(title)

	var resume_btn := Button.new()
	resume_btn.name = "ResumeButton"
	resume_btn.text = "Lanjutkan"
	resume_btn.custom_minimum_size = Vector2(0, 40)
	resume_btn.pressed.connect(func():
		AudioManager.play_sfx_named("ui_click")
		_pause_panel.visible = false
		_sync_pause_state()
	)
	vbox.add_child(resume_btn)

	var save_now_btn := Button.new()
	save_now_btn.name = "SaveNowButton"
	save_now_btn.text = "Simpan Game"
	save_now_btn.custom_minimum_size = Vector2(0, 40)
	save_now_btn.pressed.connect(func():
		AudioManager.play_sfx_named("ui_click")
		_save_active_game()
		EventBus.toast_requested.emit("Game tersimpan!")
	)
	vbox.add_child(save_now_btn)

	var copy_bak_btn := Button.new()
	copy_bak_btn.name = "CopyBackupButton"
	copy_bak_btn.text = "Salin Backup"
	copy_bak_btn.custom_minimum_size = Vector2(0, 40)
	copy_bak_btn.pressed.connect(func():
		AudioManager.play_sfx_named("ui_click")
		_save_active_game()
		var code: String = SaveManager.export_slot_code(SaveManager.active_slot)
		if code != "":
			DisplayServer.clipboard_set(code)
			EventBus.toast_requested.emit("Kode backup COZYFARM1 disalin!")
		else:
			EventBus.toast_requested.emit("Gagal membuat kode backup.")
	)
	vbox.add_child(copy_bak_btn)

	var bgm_row := HBoxContainer.new()
	bgm_row.add_theme_constant_override("separation", 6)
	var bgm_mute_btn := Button.new()
	bgm_mute_btn.name = "BgmMuteButton"
	bgm_mute_btn.text = "BGM: OFF" if AudioManager.bgm_muted else "BGM: ON"
	bgm_mute_btn.custom_minimum_size = Vector2(72, 40)
	var bgm_slider := HSlider.new()
	bgm_slider.name = "BgmSlider"
	bgm_slider.min_value = 0.0
	bgm_slider.max_value = 1.0
	bgm_slider.step = 0.05
	bgm_slider.value = AudioManager.bgm_volume
	bgm_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bgm_mute_btn.pressed.connect(func():
		AudioManager.set_bgm_muted(not AudioManager.bgm_muted)
		AudioManager.save_audio_settings()
		bgm_mute_btn.text = "BGM: OFF" if AudioManager.bgm_muted else "BGM: ON"
		AudioManager.play_sfx_named("ui_click")
	)
	bgm_slider.value_changed.connect(func(v: float):
		AudioManager.set_bgm_volume(v)
	)
	bgm_slider.drag_ended.connect(func(_changed: bool):
		AudioManager.save_audio_settings()
	)
	bgm_row.add_child(bgm_mute_btn)
	bgm_row.add_child(bgm_slider)
	vbox.add_child(bgm_row)

	var sfx_row := HBoxContainer.new()
	sfx_row.add_theme_constant_override("separation", 6)
	var sfx_mute_btn := Button.new()
	sfx_mute_btn.name = "SfxMuteButton"
	sfx_mute_btn.text = "SFX: OFF" if AudioManager.sfx_muted else "SFX: ON"
	sfx_mute_btn.custom_minimum_size = Vector2(72, 40)
	var sfx_slider := HSlider.new()
	sfx_slider.name = "SfxSlider"
	sfx_slider.min_value = 0.0
	sfx_slider.max_value = 1.0
	sfx_slider.step = 0.05
	sfx_slider.value = AudioManager.sfx_volume
	sfx_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sfx_mute_btn.pressed.connect(func():
		AudioManager.set_sfx_muted(not AudioManager.sfx_muted)
		AudioManager.save_audio_settings()
		sfx_mute_btn.text = "SFX: OFF" if AudioManager.sfx_muted else "SFX: ON"
		if not AudioManager.sfx_muted:
			AudioManager.play_sfx_named("ui_click")
	)
	sfx_slider.value_changed.connect(func(v: float):
		AudioManager.set_sfx_volume(v)
	)
	sfx_slider.drag_ended.connect(func(_changed: bool):
		AudioManager.save_audio_settings()
	)
	sfx_row.add_child(sfx_mute_btn)
	sfx_row.add_child(sfx_slider)
	vbox.add_child(sfx_row)

	var auto_tool_btn := Button.new()
	auto_tool_btn.name = "SmartAutoToolButton"
	auto_tool_btn.text = "Auto-Alat: ON" if InventoryManager.smart_auto_tool else "Auto-Alat: OFF"
	auto_tool_btn.custom_minimum_size = Vector2(0, 40)
	auto_tool_btn.pressed.connect(func():
		InventoryManager.smart_auto_tool = not InventoryManager.smart_auto_tool
		AudioManager.save_audio_settings()
		auto_tool_btn.text = "Auto-Alat: ON" if InventoryManager.smart_auto_tool else "Auto-Alat: OFF"
		AudioManager.play_sfx_named("ui_click")
	)
	vbox.add_child(auto_tool_btn)

	var fps_btn := Button.new()
	fps_btn.name = "FpsCapButton"
	fps_btn.custom_minimum_size = Vector2(0, 44)
	fps_btn.text = AudioManager.get_max_fps_label(AudioManager.max_fps)
	fps_btn.pressed.connect(func():
		AudioManager.cycle_max_fps()
		fps_btn.text = AudioManager.get_max_fps_label(AudioManager.max_fps)
		AudioManager.play_sfx_named("ui_click")
	)
	vbox.add_child(fps_btn)

	var card_btn := Button.new()
	card_btn.name = "FarmCardButton"
	card_btn.text = "Kartu Kebun (PNG)"
	card_btn.custom_minimum_size = Vector2(0, 40)
	card_btn.pressed.connect(func():
		AudioManager.play_sfx_named("ui_click")
		FarmCardExporter.export_and_notify()
	)
	vbox.add_child(card_btn)

	var return_title_btn := Button.new()
	return_title_btn.name = "ReturnToTitleButton"
	return_title_btn.text = "Simpan & Ke Menu Utama"
	return_title_btn.custom_minimum_size = Vector2(0, 40)
	return_title_btn.pressed.connect(func():
		AudioManager.play_sfx_named("ui_click")
		_save_active_game()
		var main_node := _find_main_scene()
		if main_node != null:
			var mine_ctrl: Variant = main_node.get("mine_controller")
			if mine_ctrl != null and bool(mine_ctrl.get("active")):
				var ret_pos: Vector2 = main_node.get_mine_return_pos() if main_node.has_method("get_mine_return_pos") else Vector2.ZERO
				mine_ctrl.exit_mine(main_node.get("player"), ret_pos)
		AudioManager.set_mine_context(false)
		_pause_panel.visible = false
		TimeManager.is_paused = false
		if is_inside_tree() and get_tree():
			get_tree().change_scene_to_file("res://scenes/ui/TitleScreen.tscn")
	)
	vbox.add_child(return_title_btn)

	var quit_btn := Button.new()
	quit_btn.name = "QuitButton"
	quit_btn.text = "Keluar Game"
	quit_btn.custom_minimum_size = Vector2(0, 40)
	quit_btn.pressed.connect(func():
		_save_active_game()
		if is_inside_tree() and get_tree():
			get_tree().quit()
	)
	vbox.add_child(quit_btn)

	scroll.add_child(vbox)
	_pause_panel.add_child(scroll)
	add_child(_pause_panel)

func _apply_safe_area() -> void:
	if not is_inside_tree() or get_viewport() == null:
		return
	var m: Dictionary = SafeAreaHelper.get_viewport_safe_margins(get_viewport())
	apply_safe_area_margins(m, get_viewport().get_visible_rect().size)

func apply_safe_area_margins(m: Dictionary, vp_size: Vector2) -> void:
	_safe_margins = m
	var left_m: float = float(m.get("left", 0.0))
	var top_m: float = float(m.get("top", 0.0))
	var right_m: float = float(m.get("right", 0.0))
	var bottom_m: float = float(m.get("bottom", 0.0))
	if top_bar:
		top_bar.offset_left = 14.0 + left_m
		top_bar.offset_top = 6.0 + top_m
		top_bar.offset_right = -14.0 - right_m
		top_bar.offset_bottom = 46.0 + top_m
	if _quest_label:
		_quest_label.position = Vector2(10.0 + left_m, 50.0 + top_m)
	if _stamina_bar:
		_stamina_bar.position = Vector2(10.0 + left_m, 68.0 + top_m)
	if _stamina_label:
		_stamina_label.position = Vector2(136.0 + left_m, 67.0 + top_m)
	if _mana_bar:
		_mana_bar.position = Vector2(10.0 + left_m, 86.0 + top_m)
	if _mana_label:
		_mana_label.position = Vector2(136.0 + left_m, 84.0 + top_m)
	if _buff_label:
		_buff_label.position = Vector2(206.0 + left_m, 76.0 + top_m)
	if _chant_bar:
		_chant_bar.position = Vector2(10.0 + left_m, 102.0 + top_m)
	if _tile_info_label:
		_tile_info_label.position = Vector2(10.0 + left_m, 142.0 + top_m)
	var right_edge: float = maxf(320.0, vp_size.x - right_m)
	if _minimap_panel:
		_minimap_panel.position = Vector2(right_edge - 80.0, 50.0 + top_m)
	if _harvest_all_btn:
		_harvest_all_btn.position = Vector2(right_edge - 94.0, 106.0 + top_m)
	if _daily_btn:
		_daily_btn.position = Vector2(right_edge - 94.0, 144.0 + top_m)
	if _tutorial_card and is_instance_valid(_tutorial_card):
		_tutorial_card.position = Vector2(maxf(212.0 + left_m, right_edge - 328.0), 78.0 + top_m)
	SafeAreaHelper.center_panel_in_viewport(_bag_panel, Vector2(340.0, 226.0), m, vp_size)
	SafeAreaHelper.center_panel_in_viewport(_craft_panel, Vector2(340.0, 226.0), m, vp_size)
	SafeAreaHelper.center_panel_in_viewport(_catalog_panel, Vector2(320.0, 220.0), m, vp_size)
	SafeAreaHelper.center_panel_in_viewport(_save_panel, Vector2(390.0, 224.0), m, vp_size)
	SafeAreaHelper.center_panel_in_viewport(_shipping_panel, Vector2(340.0, 240.0), m, vp_size)
	SafeAreaHelper.center_panel_in_viewport(_notice_board_panel, Vector2(360.0, 230.0), m, vp_size)
	SafeAreaHelper.center_panel_in_viewport(_heart_event_panel, Vector2(360.0, 240.0), m, vp_size)
	SafeAreaHelper.center_panel_in_viewport(_npc_gift_modal, Vector2(280.0, 168.0), m, vp_size)
	SafeAreaHelper.center_panel_in_viewport(_recap_panel, Vector2(300.0, 210.0), m, vp_size)
	SafeAreaHelper.center_panel_in_viewport(_festival_panel, Vector2(300.0, 210.0), m, vp_size)
	SafeAreaHelper.center_panel_in_viewport(_tree_panel, Vector2(300.0, 230.0), m, vp_size)
	SafeAreaHelper.center_panel_in_viewport(_cooking_panel, Vector2(360.0, 240.0), m, vp_size)
	SafeAreaHelper.center_panel_in_viewport(_elevator_panel, Vector2(260.0, 200.0), m, vp_size)
	SafeAreaHelper.center_panel_in_viewport(_house_modal, Vector2(240.0, 178.0), m, vp_size)
	SafeAreaHelper.center_panel_in_viewport(_pause_panel, Vector2(260.0, 250.0), m, vp_size)
	if _quest_toast and _quest_toast.has_method("position_toast"):
		_quest_toast.position_toast(vp_size, m)
	elif _quest_toast and _quest_toast.get("_toast_label") != null:
		var tl: Label = _quest_toast.get("_toast_label") as Label
		if tl:
			tl.position = Vector2(maxf(140.0 + left_m, vp_size.x * 0.5 - 140.0), 48.0 + top_m)

func _setup_onboarding_banner() -> void:
	_tutorial_card = PanelContainer.new()
	_tutorial_card.name = "TutorialCard"
	_tutorial_card.custom_minimum_size = Vector2(226, 38)
	_tutorial_card.position = Vector2(312, 78)
	_tutorial_card.mouse_filter = Control.MOUSE_FILTER_STOP
	var card_sb := StyleBoxFlat.new()
	card_sb.bg_color = Color(0.14, 0.10, 0.07, 0.90)
	card_sb.border_color = Color(0.86, 0.70, 0.36, 0.95)
	card_sb.set_border_width_all(1)
	card_sb.set_corner_radius_all(5)
	card_sb.content_margin_left = 6.0
	card_sb.content_margin_right = 6.0
	card_sb.content_margin_top = 4.0
	card_sb.content_margin_bottom = 4.0
	_tutorial_card.add_theme_stylebox_override("panel", card_sb)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 6)
	hbox.mouse_filter = Control.MOUSE_FILTER_PASS

	var text_col := VBoxContainer.new()
	text_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_col.add_theme_constant_override("separation", 1)
	text_col.mouse_filter = Control.MOUSE_FILTER_IGNORE

	_tutorial_title_lbl = Label.new()
	_tutorial_title_lbl.name = "TutorialTitleLabel"
	_tutorial_title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tutorial_title_lbl.add_theme_font_size_override("font_size", 9)
	_tutorial_title_lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.52))
	text_col.add_child(_tutorial_title_lbl)

	_tutorial_desc_lbl = Label.new()
	_tutorial_desc_lbl.name = "TutorialDescLabel"
	_tutorial_desc_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tutorial_desc_lbl.add_theme_font_size_override("font_size", 8)
	_tutorial_desc_lbl.add_theme_color_override("font_color", Color(0.95, 0.93, 0.85))
	text_col.add_child(_tutorial_desc_lbl)
	hbox.add_child(text_col)

	_tutorial_skip_btn = Button.new()
	_tutorial_skip_btn.name = "TutorialSkipButton"
	_tutorial_skip_btn.text = "Lewati"
	_tutorial_skip_btn.focus_mode = Control.FOCUS_NONE
	_tutorial_skip_btn.custom_minimum_size = Vector2(42, 22)
	_tutorial_skip_btn.add_theme_font_size_override("font_size", 8)
	var skip_sb := _make_compact_btn_style(Color(0.28, 0.18, 0.12, 0.95), Color(0.82, 0.64, 0.36, 0.9))
	_tutorial_skip_btn.add_theme_stylebox_override("normal", skip_sb)
	_tutorial_skip_btn.add_theme_stylebox_override("hover", skip_sb)
	_tutorial_skip_btn.add_theme_stylebox_override("pressed", skip_sb)
	_tutorial_skip_btn.pressed.connect(_on_tutorial_skip_pressed)
	hbox.add_child(_tutorial_skip_btn)

	_tutorial_card.add_child(hbox)
	add_child(_tutorial_card)
	refresh_tutorial()

func _on_tutorial_skip_pressed() -> void:
	AudioManager.play_sfx_named("ui_click")
	SaveManager.skip_tutorial()
	_save_active_game()
	refresh_tutorial()
	EventBus.toast_requested.emit("Tutorial dilewati.")

func refresh_tutorial() -> void:
	if _tutorial_card == null:
		return
	if SaveManager.tutorial_completed:
		_tutorial_card.visible = false
		return
	_tutorial_card.visible = true
	match SaveManager.tutorial_step:
		1:
			_tutorial_title_lbl.text = "1/4 Mulai Berkebun"
			var c_flag: String = "✓" if SaveManager.tutorial_tilled else "○"
			var t_flag: String = "✓" if SaveManager.tutorial_planted else "○"
			_tutorial_desc_lbl.text = "%s Cangkul  %s Tanam 1 benih" % [c_flag, t_flag]
		2:
			_tutorial_title_lbl.text = "2/4 Siram & Kolam"
			_tutorial_desc_lbl.text = "Siram tanaman (isi air di Kolam)"
		3:
			_tutorial_title_lbl.text = "3/4 Jelajah Kebun"
			_tutorial_desc_lbl.text = "Petik buah liar / bicara Aria & Bima"
		4:
			_tutorial_title_lbl.text = "4/4 Jual & Istirahat"
			var j_flag: String = "✓" if SaveManager.tutorial_shipped else "○"
			_tutorial_desc_lbl.text = "%s Jual 1 item • Tidur di Kasur" % j_flag
		_:
			_tutorial_card.visible = false
