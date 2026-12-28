extends PanelContainer

signal closed

const CozyTheme = preload("res://scenes/ui/CozyTheme.gd")
const SafeAreaHelper = preload("res://scenes/ui/SafeAreaHelper.gd")

var _npc_id: String = ""
var _event_data: Dictionary = {}
var _portrait_rect: TextureRect
var _portrait_atlas: AtlasTexture = null
var _title_lbl: Label
var _story_lbl: Label
var _choices_box: VBoxContainer

func _ready() -> void:
	visible = false
	name = "HeartEventPanel"
	CozyTheme.apply_to_control(self)
	var vp: Viewport = get_viewport() if is_inside_tree() else null
	var m: Dictionary = SafeAreaHelper.get_viewport_safe_margins(vp)
	var vp_size: Vector2 = vp.get_visible_rect().size if vp != null else Vector2(640.0, 360.0)
	SafeAreaHelper.center_panel_in_viewport(self, Vector2(360.0, 240.0), m, vp_size)

	var root_vbox := VBoxContainer.new()
	root_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vbox.add_theme_constant_override("separation", 6)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)

	_portrait_rect = TextureRect.new()
	_portrait_rect.name = "NPCPortrait"
	_portrait_rect.custom_minimum_size = Vector2(28, 42)
	_portrait_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_portrait_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	header.add_child(_portrait_rect)

	_title_lbl = Label.new()
	_title_lbl.name = "EventTitleLabel"
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title_lbl.add_theme_font_size_override("font_size", 11)
	_title_lbl.theme_type_variation = &"WoodLabel"
	_title_lbl.add_theme_color_override("font_color", Color(0.97, 0.87, 0.52))
	header.add_child(_title_lbl)

	root_vbox.add_child(header)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(320, 88)
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED

	_story_lbl = Label.new()
	_story_lbl.name = "StoryTextLabel"
	_story_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_story_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_story_lbl.add_theme_font_size_override("font_size", 10)
	_story_lbl.theme_type_variation = &"WoodLabel"
	_story_lbl.add_theme_color_override("font_color", Color(0.99, 0.96, 0.88))
	scroll.add_child(_story_lbl)
	root_vbox.add_child(scroll)

	_choices_box = VBoxContainer.new()
	_choices_box.name = "ChoicesBox"
	_choices_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_choices_box.add_theme_constant_override("separation", 6)
	root_vbox.add_child(_choices_box)

	add_child(root_vbox)

func _exit_tree() -> void:
	_clear_portrait()

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		_clear_portrait()

func _clear_portrait() -> void:
	if _portrait_rect != null and is_instance_valid(_portrait_rect):
		_portrait_rect.texture = null
	if _portrait_atlas != null:
		_portrait_atlas.atlas = null
		_portrait_atlas = null

func open_event(npc_id: String, event_data: Dictionary) -> void:
	_npc_id = npc_id
	_event_data = event_data.duplicate(true)
	var npc_def: Dictionary = GameData.get_npc(npc_id)
	var npc_name: String = str(npc_def.get("name", npc_id))
	var req_hearts: int = int(event_data.get("hearts", 2))
	var title: String = str(event_data.get("title", "Kenangan Desa"))
	_title_lbl.text = "♥%d • %s\n%s" % [req_hearts, npc_name, title]

	_clear_portrait()
	var sheet_path := "res://assets/sprites/npc_bima_sheet.png" if npc_id == "npc_bima" else "res://assets/sprites/npc_aria_sheet.png"
	if ResourceLoader.exists(sheet_path):
		var tex := load(sheet_path) as Texture2D
		if tex != null:
			_portrait_atlas = AtlasTexture.new()
			_portrait_atlas.atlas = tex
			_portrait_atlas.region = Rect2(0, 0, 16, 24)
			_portrait_rect.texture = _portrait_atlas

	var raw_beats: Variant = event_data.get("beats", [])
	var beat_lines: Array[String] = []
	if typeof(raw_beats) == TYPE_ARRAY:
		for b in raw_beats:
			beat_lines.append(str(b))
	_story_lbl.text = "\n\n".join(beat_lines)

	for c in _choices_box.get_children():
		_choices_box.remove_child(c)
		c.queue_free()

	var raw_choices: Variant = event_data.get("choices", [])
	var choices: Array = raw_choices if typeof(raw_choices) == TYPE_ARRAY else []
	for idx in range(choices.size()):
		var ch: Variant = choices[idx]
		if typeof(ch) != TYPE_DICTIONARY:
			continue
		var btn := Button.new()
		btn.name = "ChoiceButton%d" % idx
		btn.custom_minimum_size = Vector2(310, 36)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.add_theme_font_size_override("font_size", 9)
		btn.text = str((ch as Dictionary).get("label", "Pilih %d" % (idx + 1)))
		var chosen_idx: int = idx
		btn.pressed.connect(func(): _on_choice_selected(chosen_idx))
		_choices_box.add_child(btn)

	visible = true
	if is_inside_tree() and get_viewport() != null:
		var m: Dictionary = SafeAreaHelper.get_viewport_safe_margins(get_viewport())
		SafeAreaHelper.center_panel_in_viewport(self, Vector2(360.0, 240.0), m, get_viewport().get_visible_rect().size)

func _on_choice_selected(choice_index: int) -> void:
	var res: Dictionary = FriendshipManager.complete_heart_event(_npc_id, _event_data, choice_index)
	visible = false
	closed.emit()
	if not bool(res.get("ok", false)):
		if bool(res.get("bag_full", false)):
			var r_item_full: String = str(res.get("reward_item", ""))
			var r_name_full: String = str(GameData.get_item(r_item_full).get("name", r_item_full))
			EventBus.toast_requested.emit("Tas penuh! Kosongkan 1 slot tas lalu bicara lagi untuk menerima %s." % r_name_full)
		return
	AudioManager.play_sfx_named("quest_complete")
	var pts: int = int(res.get("points", 0))
	var reply: String = str(res.get("reply", ""))
	var r_item: String = str(res.get("reward_item", ""))
	var r_qty: int = int(res.get("reward_qty", 1))
	var r_name: String = str(GameData.get_item(r_item).get("name", r_item))
	if bool(res.get("reward_granted", false)):
		EventBus.toast_requested.emit("%s (+%d Poin, +%dx %s)" % [reply, pts, r_qty, r_name])
	elif bool(res.get("bag_full", false)):
		EventBus.toast_requested.emit("%s (+%d Poin) • Tas penuh, hadiah tidak muat!" % [reply, pts])
	else:
		EventBus.toast_requested.emit("%s (+%d Poin)" % [reply, pts])
